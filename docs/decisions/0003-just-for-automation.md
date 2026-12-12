# ADR 0003 — `just` is the single entry point for automation

- **Status:** accepted
- **Date:** 2026-12-12

## Context

Developers, CI and AI coding agents all need to run the same commands: download Godot, test,
lint, export to six platforms, bump versions and deploy. Scattered shell scripts and inline CI
steps drift apart, and agents guess at commands.

## Decision

- All automation lives in the root `justfile`. `just` with no arguments lists every recipe with
  a description, grouped (setup, dev, quality, build, release).
- GitHub Actions workflows only install tools and call recipes (`just ci`, `just pages`,
  `just build-all`, `just package`, `just deploy-itch-all`), so CI is reproducible locally.
- Secrets/machine paths come from environment variables (`.env` locally via `dotenv-load`,
  repository secrets/variables in CI). Nothing sensitive is committed.
- Versioning goes through `just bump`, which updates `project.godot` and every export preset and
  increments the Android version code.

## Consequences

- + One documented command surface for humans and agents (`AGENTS.md` lists it).
- + CI failures can be reproduced with the same recipe on a laptop.
- − Contributors need `just` installed (`pip install rust-just`, `brew install just`, `cargo install just`).
- − Recipes use bash; Windows contributors need Git Bash or WSL.
