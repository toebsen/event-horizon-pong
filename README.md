# Event Horizon Pong

Pong where the paddles are black holes. You never touch the ball. You bend spacetime to sling a
comet past your opponent, and your gravity travels at a finite speed, so it lags behind you. Swallow
the comet and spit it back as a jet.

![prototype](docs/media/prototype_reference.jpg)

- **Engine:** Godot 4.8+ (Mobile renderer), GDScript, portrait, iOS/Android first
- **Platforms:** tested on Windows, Linux and Android. The macOS and iOS builds are **untested**.
- **Status:** M0 to M3 done, M4 (polish and release) in progress. See
  [`docs/ROADMAP.md`](docs/ROADMAP.md)

## Quick start

Everything runs through [`just`](https://just.systems) ≥ 1.39 on Linux, macOS and Windows
(PowerShell). Prerequisites: [uv](https://docs.astral.sh/uv/) (it fetches Python itself) and just
(`uv tool install rust-just`, `winget install Casey.Just`, `brew install just` or `cargo install just`):

```sh
just              # list all recipes
just setup        # Python tools (uv sync) + pinned Godot + export templates
just run          # play
just editor       # open in the Godot editor
just check        # everything CI runs: format, lint, unit tests, headless smoke boot
just build-web    # export (also: build-android, build-ios, build-linux, build-windows, build-macos)
```

To release, run `just bump 0.2.0` in a PR and give the PR the `release` label. When it is merged,
the release workflow makes the web and desktop builds, tags the merge commit `v0.2.0`, attaches zips
to a GitHub release and pushes to itch.io if configured. Pushing a `v0.2.0` tag by hand works too.
Every push to `main` deploys the web build to GitHub Pages. Copy `.env.example` to `.env` for local
signing keys and deploy credentials.

## Repository layout

```
config/            SimConfig + AI difficulty resources (.tres): all tuning lives here
docs/              GDD, architecture, roadmap, ADRs, reference media
prototype/web/     Original three.js prototype (behavioural reference)
src/core/          Pure simulation: gravity, comet, swallow/spit, waves, planner AI (no Nodes)
src/game/          Scenes, views, shader, HUD, menu, input
src/autoload/      Events (signal bus), Settings
tests/             Headless test runner + unit tests
justfile          All automation: setup, checks, builds, releases, deploys
export_presets.cfg Web, Android (APK/AAB), iOS, Linux, Windows, macOS
```

## Working with coding agents

The repo is set up for coding agents such as Claude Code and Codex:

- [`AGENTS.md`](AGENTS.md) is the working agreement: commands, architecture rules, conventions,
  definition of done. `CLAUDE.md` imports it.
- [`docs/ROADMAP.md`](docs/ROADMAP.md) is the work queue with acceptance criteria.
- `just check` tells you whether a change is done. It runs the same checks as CI.
- Physics is in `src/core` and its unit tests run headless, so agents can check gameplay changes
  without a screen.

A good first prompt: *"Read AGENTS.md, then do the first unchecked item in docs/ROADMAP.md."*

## Docs

- [Game design document](docs/GDD.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Decisions (ADRs)](docs/decisions/)

## Privacy

The game collects no data. [Privacy policy](https://www.tobiasbichlmaier.de/event-horizon-pong/privacy.html)
(source: [`docs/privacy.html`](docs/privacy.html)).

## License

Code is [MIT](LICENSE). Sounds, icon, media and the name "Event Horizon Pong" are reserved (see
[LICENSE-ASSETS.md](LICENSE-ASSETS.md)). The shipped game also includes the Godot Engine, which is
MIT-licensed. Its notice must come with every build (see [CREDITS.md](CREDITS.md)). The game shows
that notice on its Licenses screen (Settings, then Licenses).
