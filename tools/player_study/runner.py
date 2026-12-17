"""Plans a study's runs, starts them in parallel and writes the report."""

from __future__ import annotations

import asyncio
import shutil
from pathlib import Path

from dev import ensure_build_dir

from .grading import grade
from .phone import take_match_screenshot
from .records import ANSWERS, GAME_LOG
from .report import write_report, write_timeline
from .roles import Role, Setting, cast
from .session import SessionFailed

PARALLEL = 3


class StudyFailed(Exception):
    """Some runs or the grading failed. Finished runs are kept, so the study can be repeated."""


class Study:
    def __init__(self, folder: Path, models: list[str], runs: int, touches: int, judge: str) -> None:
        self._folder, self._judge = folder, judge
        self._roles = cast(models, runs)
        self._setting = Setting(touches, folder / "match.png")

    async def run(self) -> Path:
        ensure_build_dir()
        self._folder.mkdir(parents=True, exist_ok=True)
        if not self._setting.screenshot.exists():
            take_match_screenshot(self._setting.screenshot)
        slots = asyncio.Semaphore(PARALLEL)
        problems = await asyncio.gather(*(self._take_part(role, slots) for role in self._roles))
        if any(problems):
            failed = "\n".join(filter(None, problems))
            raise StudyFailed(f"some runs failed; the same command retries only those\n{failed}")
        answers = {role.label: self._answers(role).read_text(encoding="utf-8") for role in self._roles}
        try:
            grades = await grade(answers, self._judge, self._folder / "judge")
        except SessionFailed as error:
            raise StudyFailed(f"the grading failed; the same command retries only that\n{error}") from error
        return write_report(self._folder, {role.label: grades[role.label] for role in self._roles})

    def _answers(self, role: Role) -> Path:
        return self._folder / role.label / ANSWERS

    async def _take_part(self, role: Role, slots: asyncio.Semaphore) -> str | None:
        """Returns what went wrong, so one failure doesn't stop the others."""
        done = self._answers(role)
        if done.exists():
            return None
        out = done.parent
        async with slots:
            shutil.rmtree(out, ignore_errors=True)
            out.mkdir()
            try:
                answers = await role.answers(out, self._setting)
            except (SessionFailed, OSError) as error:
                return f"{role.label}: {error}"
        if (out / GAME_LOG).exists():
            write_timeline(out)
        done.write_text(answers, encoding="utf-8")  # last: it marks the run as finished
        print(f"{role.label} done", flush=True)
        return None
