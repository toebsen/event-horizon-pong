# ADR 0005: Sound effects are rendered offline into committed OGG files

- **Status:** accepted
- **Date:** 2026-12-12

## Context

The first audio pass synthesized every sound in GDScript at startup. It produced plain
oscillator sounds, and playtesting said they sounded like 8-bit chiptune. Richer sound needs
layering, filters and reverb:

- Godot bus effects such as reverb don't apply on the web export, where players use Sample
  playback by default.
- A reverb written in GDScript would add render time at every match start.

A licensed SFX bundle is out because its license forbids putting the raw files in this public repo.

## Decision

- `tools/sounds.py` designs every sound in code from sines, shaped noise, envelopes, filters
  and reverb. The script uses numpy and Spotify's pedalboard, both in the `sounds` dependency
  group of `pyproject.toml`; CI doesn't install them.
- `just sounds` renders the sounds to `assets/audio/*.ogg` (mono, 96 kbps Vorbis). The OGG
  files are committed. Rendering is seeded, so the same library versions give the same sounds.
- The game plays the files with ordinary `AudioStreamPlayer`s (`GameAudio`). Looping is set
  in the `.ogg.import` files.

## Consequences

- + Reverb and filtering sound the same on every platform, including the web.
- + Nothing is rendered at runtime.
- + About 120 KiB of audio in total.
- + Any sound can be replaced by a hand-made or CC0 file with the same name.
- − Changing a sound means running `just sounds` and committing the binary diff.
- − pedalboard is GPL-3; it is a dev tool only, and its license does not cover the audio it renders.
