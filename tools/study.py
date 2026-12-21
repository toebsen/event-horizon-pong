#!/usr/bin/env python3
"""Player study: can somebody who knows nothing learn the game from what it shows them?

    just study <name> [runs per model] [touches per player] [player models] [judge model]

See tools/player_study/__init__.py for how it works and where to extend it.
"""

from __future__ import annotations

import argparse
import asyncio

from dev import BUILD, fail
from player_study.runner import Study, StudyFailed

# Opus is left out on purpose: as a player it costs far more than these two.
PLAYER_MODELS = ("haiku", "sonnet")


def player_models(value: str) -> list[str]:
    models = value.split(",")
    unknown = sorted(set(models) - set(PLAYER_MODELS))
    if unknown:
        allowed = ", ".join(PLAYER_MODELS)
        raise argparse.ArgumentTypeError(f"{', '.join(unknown)} can't play; choose from {allowed}")
    return models


def main() -> None:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("name")
    parser.add_argument("--runs", type=int, required=True, help="players per model")
    parser.add_argument("--touches", type=int, required=True, help="touches per player")
    parser.add_argument("--models", type=player_models, required=True, help="player models, comma-separated")
    parser.add_argument("--judge", required=True, help="model that grades the answers (one text-only call)")
    a = parser.parse_args()
    study = Study(BUILD / "study" / a.name, models=a.models, runs=a.runs, touches=a.touches, judge=a.judge)
    try:
        report = asyncio.run(study.run())
    except StudyFailed as error:
        fail(str(error))
    print(f"Report: {report}")


if __name__ == "__main__":
    main()
