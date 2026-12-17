"""The answer key and the blind judge."""

from __future__ import annotations

import random
import re
from dataclasses import dataclass
from pathlib import Path

from .records import TRANSCRIPT, Transcript, material
from .session import Session

PERSONA = "You grade written answers against an answer key."


@dataclass(frozen=True)
class Grade:
    scores: dict[str, int]  # concept -> 0, 1 or 2
    missing: dict[str, str]  # concept -> what the answer lacks


def concepts() -> dict[str, str]:
    """Key and name of every row of the rubric's table."""
    return dict(re.findall(r"^\| (C\d+) \| ([^|]+?) \|", material("rubric.md"), re.MULTILINE))


async def grade(answers: dict[str, str], model: str, out: Path) -> dict[str, Grade]:
    """Grades every participant's answers under a shuffled label, so the judge can't tell who is who."""
    names = list(answers)
    random.Random(len(names)).shuffle(names)
    labels = {f"P{i}": name for i, name in enumerate(names, start=1)}
    prompt = material("rubric.md") + "\nThe questions people answered:\n" + material("questions.txt")
    for label, name in labels.items():
        prompt += f"\n\n===== {label} =====\n{answers[name]}"
    prompt += "\n\nGrade each person strictly against the answer key. "
    prompt += "For every score of 0 or 1, say what is missing."
    out.mkdir(exist_ok=True)
    transcript = out / TRANSCRIPT
    transcript.unlink(missing_ok=True)
    async with Session(model, PERSONA, Transcript(transcript), answer_schema=_schema(list(labels))) as judge:
        graded = await judge.ask_for_data(prompt)
    return {
        name: Grade(graded[label]["scores"], {m["concept"]: m["lacks"] for m in graded[label]["missing"]})
        for label, name in labels.items()
    }


def _schema(labels: list[str]) -> dict:
    keys = list(concepts())
    scores = _object({key: {"type": "integer", "enum": [0, 1, 2]} for key in keys})
    lack = _object({"concept": {"type": "string", "enum": keys}, "lacks": {"type": "string"}})
    person = _object({"scores": scores, "missing": {"type": "array", "items": lack}})
    return _object({label: person for label in labels})


def _object(properties: dict) -> dict:
    return {
        "type": "object",
        "properties": properties,
        "required": list(properties),
        "additionalProperties": False,
    }
