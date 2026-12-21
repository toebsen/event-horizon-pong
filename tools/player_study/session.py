"""One isolated conversation with a model. The only module that knows the Claude Agent SDK."""

from __future__ import annotations

import asyncio
import base64
import tempfile
from collections.abc import AsyncIterator
from pathlib import Path
from typing import Any, final

from claude_agent_sdk import (
    AssistantMessage,
    ClaudeAgentOptions,
    ClaudeSDKClient,
    ClaudeSDKError,
    ResultMessage,
    TextBlock,
    ToolUseBlock,
    create_sdk_mcp_server,
    tool,
)

from .records import Transcript
from .toolbox import Tool, Toolbox

MAX_USD = 3.0
# Pictures come back in the message stream and can outgrow the SDK's default of 1 MB a message.
MAX_MESSAGE_BYTES = 20_000_000


class SessionFailed(Exception):
    """The model could not answer: usage limit, budget, sign-in or connection."""


@final
class Session:
    """Use as `async with Session(...) as session`, then `ask` as often as needed."""

    def __init__(
        self,
        model: str,
        persona: str,
        transcript: Transcript,
        toolbox: Toolbox | None = None,
        answer_schema: dict | None = None,
    ) -> None:
        self._model, self._transcript = model, transcript
        self._broken: Exception | None = None  # what a tool raised
        # A neutral folder outside the repo. With no settings, skills or built-in tools, the model
        # sees the persona, the prompt, the toolbox and a few lines Claude Code always adds.
        cwd = Path(tempfile.gettempdir()) / "phone-home"
        cwd.mkdir(exist_ok=True)
        options = ClaudeAgentOptions(
            model=model,
            system_prompt=persona,
            cwd=cwd,
            tools=[],
            setting_sources=[],
            strict_mcp_config=True,
            extra_args={"disable-slash-commands": None},
            max_budget_usd=MAX_USD,
            max_buffer_size=MAX_MESSAGE_BYTES,
        )
        if toolbox is not None:
            options.mcp_servers = {toolbox.name: self._serve(toolbox)}
            options.allowed_tools = [f"mcp__{toolbox.name}"]
        if answer_schema is not None:
            options.output_format = {"type": "json_schema", "schema": answer_schema}
        self._client = ClaudeSDKClient(options)

    async def __aenter__(self) -> Session:
        try:
            await self._client.connect()
        except ClaudeSDKError as error:
            raise SessionFailed(f"{self._model}: {error}") from error
        return self

    async def __aexit__(self, *_error: object) -> None:
        await self._client.disconnect()

    async def ask(self, prompt: str, png: Path | None = None) -> str:
        return (await self._turn(prompt, png)).result or ""

    async def ask_for_data(self, prompt: str) -> Any:
        """The answer as data in the session's `answer_schema`."""
        result = await self._turn(prompt)
        if result.structured_output is None:
            raise SessionFailed(f"{self._model}: no structured answer ({result.subtype})")
        return result.structured_output

    async def _turn(self, prompt: str, png: Path | None = None) -> ResultMessage:
        try:
            await self._client.query(_message(prompt, png))
            async for message in self._client.receive_response():
                if isinstance(message, AssistantMessage):
                    self._record(message)
                elif isinstance(message, ResultMessage):
                    self._transcript.cost(message.total_cost_usd or 0.0)
                    if message.is_error:
                        reason = message.result or message.errors or message.subtype
                        raise SessionFailed(f"{self._model}: {reason}")
                    if self._broken is not None:  # the model only saw an error and talked on
                        raise SessionFailed(f"{self._model}: a tool broke: {self._broken!r}")
                    return message
        except ClaudeSDKError as error:
            raise SessionFailed(f"{self._model}: {error}") from error
        raise SessionFailed(f"{self._model}: the session ended without an answer")

    def _record(self, message: AssistantMessage) -> None:
        for block in message.content:
            if isinstance(block, TextBlock):
                self._transcript.said(block.text.strip())
            elif isinstance(block, ToolUseBlock):
                self._transcript.used(block.name)

    def _serve(self, toolbox: Toolbox) -> Any:
        one_at_a_time = asyncio.Lock()

        def wrap(spec: Tool) -> Any:
            @tool(spec.name, spec.description, spec.schema())
            async def call(args: dict) -> dict:
                async with one_at_a_time:
                    try:  # in a thread, so the other sessions go on meanwhile
                        reply = await asyncio.to_thread(toolbox.use, spec.name, args)
                    except Exception as error:
                        self._broken = error
                        raise
                return {"content": [{"type": "text", "text": reply.text}, *map(_picture, reply.jpegs)]}

            return call

        return create_sdk_mcp_server(toolbox.name, tools=[wrap(spec) for spec in toolbox.tools])


async def _message(prompt: str, png: Path | None) -> AsyncIterator[dict]:
    content: list[dict] = [{"type": "text", "text": prompt}]
    if png is not None:
        source = {"type": "base64", "media_type": "image/png", "data": _base64(png.read_bytes())}
        content.insert(0, {"type": "image", "source": source})
    yield {"type": "user", "message": {"role": "user", "content": content}, "parent_tool_use_id": None}


def _picture(jpeg: bytes) -> dict:
    return {"type": "image", "mimeType": "image/jpeg", "data": _base64(jpeg)}


def _base64(data: bytes) -> str:
    return base64.b64encode(data).decode()
