# ADR 0004: uv runs all Python tooling

- **Status:** accepted
- **Date:** 2026-12-12

## Context

Recipes called `python`/`python3` and `pip install` directly. Launcher names differ per OS
(`python`, `python3`, `py`, the Windows Store stub), and `pip install` went into whatever
environment was active, so gdtoolkit versions differed between machines.

## Decision

- Python dev dependencies live in `pyproject.toml` (dependency group `dev`) with a committed
  `uv.lock`. `just tools` runs `uv sync` into `.venv/`.
- Every recipe runs Python through `uv run` (such as `uv run tools/dev.py` and `uv run gdformat`).
  `tools/dev.py` stays stdlib-only.
- CI installs uv with `astral-sh/setup-uv` (pinned by commit SHA, because it publishes no floating
  major tag) and just with `uv tool install rust-just`.

## Consequences

- + The gdtoolkit version is the same everywhere, launcher names no longer matter, and uv fetches
    Python if it is missing.
- − Contributors need uv installed (one binary).
