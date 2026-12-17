"""Who takes part in a study. A new role is a subclass of Role added to ROLES."""

from __future__ import annotations

from abc import ABC, abstractmethod
from dataclasses import dataclass
from pathlib import Path
from typing import ClassVar

from .phone import Phone
from .records import TRANSCRIPT, Transcript, material
from .session import Session

PERSONA = "You are a person playing a game on your phone. Talk plainly, as you would out loud."


@dataclass(frozen=True)
class Setting:
    """What is the same for everybody in a study."""

    touches: int
    screenshot: Path


@dataclass(frozen=True)
class Role(ABC):
    kind: ClassVar[str]
    # False: one per model is enough.
    repeats: ClassVar[bool] = True

    model: str
    number: int

    @property
    def label(self) -> str:
        return f"{self.kind}-{self.model}-{self.number}"

    @abstractmethod
    async def answers(self, out: Path, setting: Setting) -> str:
        """Takes part and returns the answers to questions.txt. Files go to `out`."""


class Player(Role):
    """Plays from a fresh install, then answers in the same conversation."""

    kind = "play"

    async def answers(self, out: Path, setting: Setting) -> str:
        with Phone(out, setting.touches) as phone:
            async with Session(self.model, PERSONA, Transcript(out / TRANSCRIPT), phone) as session:
                await session.ask(material("prompt_play.txt"))
                phone.put_away()
                return await session.ask(material("prompt_play_done.txt") + material("questions.txt"))


class Onlooker(Role):
    """Never plays: answers from one screenshot. The control group."""

    kind = "glance"
    repeats = False

    async def answers(self, out: Path, setting: Setting) -> str:
        async with Session(self.model, PERSONA, Transcript(out / TRANSCRIPT)) as session:
            return await session.ask(
                material("prompt_glance.txt") + material("questions.txt"), setting.screenshot
            )


ROLES: tuple[type[Role], ...] = (Player, Onlooker)


def cast(models: list[str], runs: int) -> list[Role]:
    return [
        role(model, number)
        for role in ROLES
        for model in models
        for number in range(1, (runs if role.repeats else 1) + 1)
    ]
