# Event Horizon Pong — task runner (https://just.systems, needs just >= 1.39)
#
#   just              list all recipes
#   just setup        one-time: Python tooling (uv), Godot, export templates
#   just check        everything CI runs (alias: just ci)
#   just build-web    export a build      just deploy-itch    ship it
#
# Works on Linux/macOS (sh) and Windows (PowerShell). Rule: every recipe line is a
# plain command that runs in both shells; anything with logic lives in tools/dev.py.
# Secrets and machine paths go in .env (gitignored, see .env.example).

set shell := ["sh", "-cu"]
set windows-shell := ["powershell.exe", "-NoLogo", "-NoProfile", "-NonInteractive", "-Command"]
set dotenv-load

dev := "uv run tools/dev.py"
build := "build"
app := "event-horizon-pong"
version := replace_regex(read(justfile_directory() / "project.godot"), '(?s).*\nconfig/version="([^"]*)".*', '$1')
itch_target := env("ITCH_TARGET", "")
android_package := env("ANDROID_PACKAGE", "de.tobiasbichlmaier.eventhorizonpong")

alias ci := check

[private]
default:
    @just --list --unsorted

# ─── setup ────────────────────────────────────────────────────────────────────

# One-time setup: Python tooling, pinned Godot binary, export templates
[group('setup')]
setup: tools templates
    {{ dev }} godot --version

# Install Python dev tools (gdformat / gdlint, prek, ruff, ty) into .venv via uv
[group('setup')]
tools:
    uv sync

# Install the git pre-commit hooks from prek.toml (whitespace, YAML/TOML, ruff, ty)
[group('setup')]
hooks:
    uv run prek install

# Install export templates for the pinned Godot version (needed by build-*)
[group('setup')]
templates:
    {{ dev }} templates

# Create a local Android debug keystore (prints the .env lines to add)
[group('setup')]
android-debug-keystore:
    {{ dev }} keystore

# ─── dev ──────────────────────────────────────────────────────────────────────

# Run the pinned Godot with any arguments (downloads it on first use)
[group('dev')]
godot *args:
    {{ dev }} godot {{ args }}

# Run butler, the itch.io uploader (PATH, else pinned version downloaded into .tools/)
[group('dev')]
butler *args:
    {{ dev }} butler {{ args }}

# Play the game (optionally a specific scene, e.g. res://src/game/match/match.tscn)
[group('dev')]
run scene="":
    {{ dev }} godot --path . {{ scene }}

# Open the Godot editor
[group('dev')]
editor:
    {{ dev }} godot --path . -e

# Import assets / rebuild the class cache (headless)
[group('dev')]
import:
    {{ dev }} import

# Render a scene to a PNG so you (or an agent) can look at it; uses Xvfb on headless Linux
[group('dev')]
screenshot scene="res://src/game/match/match.tscn" out=(build / "screenshot.png") frames="180": import
    {{ dev }} screenshot {{ scene }} {{ out }} {{ frames }}

# Serve the original three.js prototype
[group('dev')]
prototype port="8000":
    uv run python -m http.server {{ port }} -d prototype/web

# Delete build outputs (all=true also removes the Godot cache and downloaded tools)
[group('dev')]
clean all="false":
    {{ dev }} clean {{ if all == "true" { "--all" } else { "" } }}

# Re-render the sound effects into assets/audio/*.ogg (tools/sounds.py), then commit them
[group('dev')]
sounds:
    uv run --group sounds tools/sounds.py

# ─── quality ──────────────────────────────────────────────────────────────────

# Auto-format GDScript
[group('quality')]
fmt:
    uv run gdformat --line-length 110 src tests

# Fail if GDScript is not formatted
[group('quality')]
fmt-check:
    uv run gdformat --check --line-length 110 src tests

# Lint GDScript (and check the Python helper compiles)
[group('quality')]
lint:
    uv run gdlint src tests
    uv run python -m compileall -q tools

# Run the prek hooks from prek.toml on every file (whitespace, YAML/TOML, ruff, ty)
[group('quality')]
pre-commit:
    uv run prek run --all-files

# Run headless unit tests (optionally filtered: just test gravity)
[group('quality')]
test filter="": import
    {{ dev }} test {{ filter }}

# Boot the match scene headless for ~2 s and fail on any engine error
[group('quality')]
smoke: import
    {{ dev }} smoke

# Open the exported web build (build/web) in headless Chromium as a phone: load, touch, save, fit
[group('quality')]
web-smoke:
    uv run --group web playwright install chromium
    uv run --group web tools/web_smoke.py

# AI-vs-AI series for difficulty tuning (slow, not part of check): just duel hard normal 20
[group('quality')]
duel a="hard" b="normal" games="20" points="7": import
    {{ dev }} duel {{ a }} {{ b }} {{ games }} {{ points }}

# Player study: models play from a fresh install, then answer questions (costs tokens): just study first-run
[group('quality')]
study name runs="3" touches="90" models="haiku,sonnet" judge="opus": import
    uv run --group study tools/study.py {{ name }} --runs {{ runs }} --touches {{ touches }} --models "{{ models }}" --judge {{ judge }}

# Criterion-style micro-benchmarks (machine-dependent, not part of check): just bench planner base
[group('quality')]
bench filter="" save="" compare="": import
    {{ dev }} bench --filter={{ filter }} --save={{ save }} --compare={{ compare }}

# Everything CI runs — agents: run before declaring a task done
[group('quality')]
check: fmt-check lint pre-commit test smoke
    @echo "All checks passed."

# ─── build ────────────────────────────────────────────────────────────────────

[private]
_export preset path mode: import templates
    {{ dev }} export "{{ preset }}" "{{ path }}" {{ mode }}

# Web build (single-threaded: works on itch.io / GitHub Pages without special headers)
[group('build')]
build-web mode="release": (_export "Web" (build / "web/index.html") mode)

# Android APK (debug by default; release needs signing env vars, see .env.example)
[group('build')]
build-android mode="debug": (_export "Android" (build / "android" / app + "-" + mode + ".apk") mode)

# Install the Android APK on the connected phone, over USB or Wi-Fi (see adb-wifi)
[group('build')]
install-android mode="debug" device=env("ANDROID_DEVICE", ""):
    {{ dev }} install-android "{{ build / "android" / app + "-" + mode + ".apk" }}" --device="{{ device }}"

# Copy the debug app's match recordings from the phone to recordings/ (gitignored, kept for analysis)
[group('build')]
pull-recordings device=env("ANDROID_DEVICE", ""):
    {{ dev }} pull-recordings --device="{{ device }}"

# Connect adb to the phone over Wi-Fi: plug it in by USB once (and after each phone reboot)
[group('build')]
adb-wifi address=env("ANDROID_DEVICE", ""):
    {{ dev }} adb-wifi {{ address }}

# Android App Bundle for Google Play (needs the Gradle template: just android-template)
[group('build')]
build-android-aab: (_export "Android AAB" (build / "android" / app + ".aab") "release")

# Install Godot's Android Gradle build template into ./android (needed for .aab)
[group('build')]
android-template:
    {{ dev }} godot --headless --path . --install-android-build-template --quit

# iOS build (macOS + Xcode; set application/app_store_team_id in export_presets.cfg)
[group('build')]
build-ios mode="release": (_require-os "macos") (_export "iOS" (build / "ios" / app + ".ipa") mode)

# Linux desktop build
[group('build')]
build-linux mode="release": (_export "Linux" (build / "linux" / app + ".x86_64") mode)

# Windows desktop build
[group('build')]
build-windows mode="release": (_export "Windows Desktop" (build / "windows" / app + ".exe") mode)

# macOS desktop build (ad-hoc signed zip unless signing is configured)
[group('build')]
build-macos mode="release": (_export "macOS" (build / "macos" / app + ".zip") mode)

# Web + desktop builds (what the release workflow attaches to a GitHub release)
[group('build')]
build-all: build-web build-linux build-windows build-macos

# Zip build outputs into build/dist
[group('build')]
package:
    {{ dev }} package

# Serve the web build locally
[group('build')]
serve-web port="8060":
    uv run python -m http.server {{ port }} -d {{ build }}/web

# ─── release & deploy ─────────────────────────────────────────────────────────

# Print the game version (project.godot → config/version)
[group('release')]
version:
    @echo {{ version }}

# Set a new version everywhere and bump the Android version code: just bump 0.2.0
[group('release')]
bump new_version:
    {{ dev }} bump {{ new_version }}

# Move all tooling to its latest release: Python packages (uv.lock), prek hooks, butler, GitHub Actions.
# Godot stays pinned (GODOT_VERSION). Review the diff and run `just check` before committing.
[group('setup')]
bump-tools:
    uv lock --upgrade
    uv sync
    uv run prek update
    {{ dev }} bump-pins

# Fail if the current version was already released from another commit
[group('release')]
release-check:
    {{ dev }} release-check

# Tag the current commit vX.Y.Z and publish build/dist/*.zip as a GitHub release (needs gh; CI runs it)
[group('release')]
github-release:
    {{ dev }} github-release

# Push the web build to itch.io (needs BUTLER_API_KEY and ITCH_TARGET=user/game; fetches butler)
[group('release')]
deploy-itch channel="html5": _itch-ready build-web
    {{ dev }} butler push {{ build }}/web "{{ itch_target }}:{{ channel }}" --userversion {{ version }}

# Push web + desktop builds to their itch.io channels
[group('release')]
deploy-itch-all: _itch-ready build-all
    {{ dev }} butler push {{ build }}/web "{{ itch_target }}:html5" --userversion {{ version }}
    {{ dev }} butler push {{ build }}/linux "{{ itch_target }}:linux" --userversion {{ version }}
    {{ dev }} butler push {{ build }}/windows "{{ itch_target }}:windows" --userversion {{ version }}
    {{ dev }} butler push {{ build }}/macos/{{ app }}.zip "{{ itch_target }}:mac" --userversion {{ version }}

# Prepare the web build and the privacy policy for GitHub Pages (the deploy workflow uploads build/web)
[group('release')]
pages: build-web
    uv run python -c "open('{{ build }}/web/.nojekyll', 'w').close()"
    uv run python -c "import shutil; shutil.copy('docs/privacy.html', '{{ build }}/web/privacy.html')"

# Upload the .aab to a Google Play track (needs fastlane + PLAY_JSON_KEY_PATH)
[group('release')]
deploy-play track="internal": _play-ready build-android-aab
    fastlane supply --aab {{ build }}/android/{{ app }}.aab --track {{ track }} --package_name {{ android_package }} --json_key "{{ env('PLAY_JSON_KEY_PATH', '') }}" --release_status draft

[private]
_itch-ready:
    {{ dev }} require-env ITCH_TARGET BUTLER_API_KEY
    {{ dev }} butler version

[private]
_play-ready:
    {{ dev }} require-env PLAY_JSON_KEY_PATH
    {{ dev }} require-cmd fastlane "Install: https://docs.fastlane.tools"

[private]
_require-os os:
    {{ dev }} require-os {{ os }}
