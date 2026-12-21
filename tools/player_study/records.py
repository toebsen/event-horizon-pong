"""The files of a study: JSON lines, the prompts, and the transcript of a session."""

from __future__ import annotations

import json
from collections.abc import Iterator
from pathlib import Path

from dev import ROOT

MATERIAL = ROOT / "tests" / "study"
TRANSCRIPT = "transcript.jsonl"
GAME_LOG = "log.jsonl"
ANSWERS = "answers.md"


def material(name: str) -> str:
    return (MATERIAL / name).read_text(encoding="utf-8")


def append_jsonl(path: Path, row: dict) -> None:
    with path.open("a", encoding="utf-8") as file:
        file.write(json.dumps(row) + "\n")


def read_jsonl(path: Path) -> list[dict]:
    return [json.loads(line) for line in path.read_text(encoding="utf-8").splitlines()]


class Transcript:
    """What was said and done in a session: {"said": text}, {"tool": name} and {"cost": usd} rows."""

    def __init__(self, path: Path) -> None:
        self._path = path

    def said(self, text: str) -> None:
        append_jsonl(self._path, {"said": text})

    def used(self, tool: str) -> None:
        append_jsonl(self._path, {"tool": tool})

    def cost(self, usd: float) -> None:
        """The session's running total."""
        append_jsonl(self._path, {"cost": usd})


def said_before_each_tool(path: Path) -> Iterator[str]:
    said = ""
    for row in read_jsonl(path):
        if "said" in row:
            said += " " + row["said"]
        elif "tool" in row:
            yield said.strip()
            said = ""


def study_cost(study: Path) -> float:
    """At API prices."""
    return sum(
        max((row["cost"] for row in read_jsonl(path) if "cost" in row), default=0.0)
        for path in study.rglob(TRANSCRIPT)
    )
