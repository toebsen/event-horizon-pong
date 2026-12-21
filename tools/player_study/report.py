"""Turns the files of a study into timelines and report.md."""

from __future__ import annotations

from pathlib import Path

from .grading import Grade, concepts
from .records import GAME_LOG, TRANSCRIPT, read_jsonl, said_before_each_tool, study_cost

LESSONS = ("steer", "slingshot", "spit")
SHOWN = ("scene", "step", "card", "score", "events")
MODE_VS_AI = 0  # MatchSetup.Mode.VS_AI


def write_timeline(out: Path) -> None:
    """Pairs what the player said before each touch with what the game really did."""
    lines = []
    # The transcript can be longer: touches after the phone was taken away never reached the game.
    touches = zip(said_before_each_tool(out / TRANSCRIPT), read_jsonl(out / GAME_LOG))
    for i, (said, row) in enumerate(touches, start=1):
        state = {key: row["log"][key] for key in SHOWN if row["log"].get(key) not in (None, [])}
        lines.append(f"{i}. {said}\n   > {row['op']} {row['args']}\n   = {state}")
    (out / "timeline.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")


def lesson_numbers(log: list[dict], step: int) -> str:
    """Touches, seconds and the player's catches during one tutorial lesson."""
    touches = catches = frames = before = active = 0  # active: the lesson running when a touch began
    passed = False
    for row in log:
        state = row["log"]
        if active == step and not passed:
            touches += 1
            frames += state["frame"] - before
            catches += sum(event[1:] == ["captured", 0] for event in state["events"])
            passed = state.get("step", -1) > step
        before, active = state["frame"], state.get("step", -1)
    return f"{touches} touches, {frames / 60:.0f} s, {catches} catches" + ("" if passed else ", not passed")


def match_result(log: list[dict]) -> str:
    states = [row["log"] for row in log if row["log"].get("mode") == MODE_VS_AI]
    if not states:
        return "not started"
    ended = any(event[1] == "match_ended" for state in states for event in state["events"])
    return "{}:{}".format(*states[-1]["score"]) + (" finished" if ended else " unfinished")


def play_numbers(log: list[dict]) -> list[object]:
    """The cells of a player's row in the report."""
    stray = sum(event[1] == "stray_pause" for row in log for event in row["log"]["events"])
    return [*(lesson_numbers(log, step) for step in range(len(LESSONS))), match_result(log), stray]


def write_report(study: Path, grades: dict[str, Grade]) -> Path:
    names = list(grades)
    logs = {name: study / name / GAME_LOG for name in names}
    lines = [f"# Player study: {study.name}", ""]
    lines += ["0 = wrong or missing, 1 = partly, 2 = right. A concept is taught when players score 2 and the"]
    lines += ["`glance` controls, who only saw one screenshot, don't.", ""]
    lines += _table(
        ["Concept", *names],
        [[f"{key} {name}", *(grades[n].scores[key] for n in names)] for key, name in concepts().items()],
    )
    lines += _table(
        ["Player", *(f"{lesson} lesson" for lesson in LESSONS), "Match", "Stray pauses"],
        [[name, *play_numbers(read_jsonl(log))] for name, log in logs.items() if log.exists()],
    )
    lines += ["## What was missing", ""]
    lines += [f"- {name} {key}: {lacks}" for name in names for key, lacks in grades[name].missing.items()]
    lines += [
        "",
        f"Cost at API prices: about ${study_cost(study):.2f}. The scores are leads, not rates. Read each",
    ]
    lines += ["player's `timeline.txt` (their words beside what really happened) before acting on them."]
    report = study / "report.md"
    report.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return report


def _table(head: list[str], rows: list[list[object]]) -> list[str]:
    cells = [head, ["---"] * len(head), *rows]
    return ["| " + " | ".join(map(str, row)) + " |" for row in cells] + [""]
