"""What a set of tools looks like to a session, independent of any SDK."""

from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass, field
from typing import Protocol


@dataclass(frozen=True)
class Tool:
    """A tool whose parameters are all required numbers."""

    name: str
    description: str
    params: dict[str, str] = field(default_factory=dict)  # name -> description

    def schema(self) -> dict:
        properties = {name: {"type": "number", "description": text} for name, text in self.params.items()}
        return {"type": "object", "properties": properties, "required": list(self.params)}


@dataclass(frozen=True)
class Reply:
    text: str
    jpegs: Sequence[bytes] = ()


class Toolbox(Protocol):
    name: str

    @property
    def tools(self) -> Sequence[Tool]: ...

    def use(self, tool: str, args: dict) -> Reply:
        """Runs a tool. Called from a worker thread, one call at a time, so it may block."""
