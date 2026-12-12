# Event Horizon Pong — task runner (https://just.systems)
#
#   just              list all recipes
#   just setup        one-time: Python tooling, Godot, export templates
#   just check        everything CI runs (alias: just ci)
#   just build-web    export a build      just deploy-itch    ship it
#
# Secrets and machine paths go in .env (gitignored, see .env.example).

set shell := ["bash", "-euo", "pipefail", "-c"]
set dotenv-load
set positional-arguments

godot_version := env("GODOT_VERSION", "4.8")
root := justfile_directory()
tools := root / ".tools"
build := root / "build"
app := "event-horizon-pong"
version := `sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot`
android_package := env("ANDROID_PACKAGE", "com.example.eventhorizonpong")
release_base := "https://github.com/godotengine/godot/releases/download/" + godot_version + "-stable"

alias ci := check

[private]
default:
    @just --list --unsorted

# ─── setup ────────────────────────────────────────────────────────────────────

# One-time setup: Python tooling, pinned Godot binary, export templates
[group('setup')]
setup: tools templates
    just godot --version

# Install Python dev tools (gdformat / gdlint)
[group('setup')]
tools:
    python3 -m pip install --quiet "gdtoolkit==4.*"

# Install export templates for the pinned Godot version (needed by build-*)
[group('setup')]
templates:
    #!/usr/bin/env bash
    set -euo pipefail
    case "$(uname -s)" in
      Linux)  base="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates" ;;
      Darwin) base="$HOME/Library/Application Support/Godot/export_templates" ;;
      *)      base="${APPDATA}/Godot/export_templates" ;;
    esac
    dest="$base/{{ godot_version }}.stable"
    if [[ -f "$dest/version.txt" ]]; then echo "Export templates present: $dest"; exit 0; fi
    mkdir -p "$dest" "{{ tools }}"
    echo "Downloading export templates {{ godot_version }} ..." >&2
    curl -fsSL "{{ release_base }}/Godot_v{{ godot_version }}-stable_export_templates.tpz" -o "{{ tools }}/templates.tpz"
    rm -rf "{{ tools }}/templates-tmp"
    unzip -q "{{ tools }}/templates.tpz" -d "{{ tools }}/templates-tmp"
    cp -R "{{ tools }}/templates-tmp/templates/." "$dest/"
    rm -rf "{{ tools }}/templates.tpz" "{{ tools }}/templates-tmp"
    echo "Installed to $dest"

# Create a local Android debug keystore (path goes in .env)
[group('setup')]
android-debug-keystore:
    mkdir -p "{{ tools }}"
    keytool -genkeypair -v -keystore "{{ tools }}/debug.keystore" -storepass android -alias androiddebugkey \
        -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
    @echo 'Add to .env: GODOT_ANDROID_KEYSTORE_DEBUG_PATH={{ tools }}/debug.keystore'

# ─── dev ──────────────────────────────────────────────────────────────────────

# Run the pinned Godot with any arguments (downloads it on first use, Linux)
[group('dev')]
godot *args:
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ -n "${GODOT:-}" ]]; then
      bin="$GODOT"
    elif command -v godot >/dev/null 2>&1 && godot --version 2>/dev/null | grep -q "^{{ godot_version }}"; then
      bin="$(command -v godot)"
    else
      dir="{{ tools }}/godot-{{ godot_version }}"
      bin="$dir/Godot_v{{ godot_version }}-stable_linux.x86_64"
      if [[ ! -x "$bin" ]]; then
        if [[ "$(uname -s)" != Linux ]]; then
          echo "Auto-download is Linux-only. Install Godot {{ godot_version }} and set GODOT=/path/to/godot in .env" >&2
          exit 1
        fi
        mkdir -p "$dir"
        echo "Downloading Godot {{ godot_version }} ..." >&2
        curl -fsSL "{{ release_base }}/Godot_v{{ godot_version }}-stable_linux.x86_64.zip" -o "$dir/godot.zip"
        unzip -q -o "$dir/godot.zip" -d "$dir" && rm "$dir/godot.zip"
        chmod +x "$bin"
      fi
    fi
    exec "$bin" "$@"

# Play the game (optionally a specific scene, e.g. res://src/game/match/match.tscn)
[group('dev')]
run scene="":
    just godot --path . {{ scene }}

# Open the Godot editor
[group('dev')]
editor:
    just godot --path . -e

# Import assets / rebuild the class cache (headless)
[group('dev')]
import:
    just godot --headless --path . --import > /dev/null 2>&1 || true

# Render a scene to a PNG so you (or an agent) can look at it; uses Xvfb if there is no display
[group('dev')]
screenshot scene="res://src/game/match/match.tscn" out=(build / "screenshot.png") frames="180": import
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p "{{ build }}" && touch "{{ build }}/.gdignore"
    cmd=(just godot --path . --resolution 720x1280 -s res://tests/capture/capture.gd -- \
        "--scene={{ scene }}" "--out={{ out }}" "--frames={{ frames }}")
    if [[ -z "${DISPLAY:-}" && "$(uname -s)" == Linux ]]; then
      xvfb-run -a -s "-screen 0 720x1280x24" "${cmd[@]}"
    else
      "${cmd[@]}"
    fi

# Serve the original three.js prototype
[group('dev')]
prototype port="8000":
    @echo "Prototype on http://localhost:{{ port }}"
    python3 -m http.server {{ port }} -d prototype/web

# Delete build outputs (and with all=true: Godot cache and downloaded tools)
[group('dev')]
clean all="false":
    rm -rf "{{ build }}" "{{ tools }}/smoke.log"
    {{ if all == "true" { "rm -rf .godot \"" + tools + "\"" } else { "" } }}

# ─── quality ──────────────────────────────────────────────────────────────────

# Auto-format GDScript
[group('quality')]
fmt:
    gdformat --line-length 110 src tests

# Fail if GDScript is not formatted
[group('quality')]
fmt-check:
    gdformat --check --line-length 110 src tests

# Lint GDScript
[group('quality')]
lint:
    gdlint src tests

# Run headless unit tests (optionally filtered: just test gravity)
[group('quality')]
test filter="": import
    just godot --headless --path . -s res://tests/run_tests.gd -- --filter={{ filter }}

# Boot the match scene headless for ~2 s and fail on any engine error
[group('quality')]
smoke: import
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p "{{ tools }}"
    just godot --headless --path . res://src/game/match/match.tscn --quit-after 120 2>&1 | tee "{{ tools }}/smoke.log"
    if grep -E "SCRIPT ERROR|Parse Error|ERROR:" "{{ tools }}/smoke.log"; then
      echo "Smoke run reported errors" >&2
      exit 1
    fi

# Everything CI runs — agents: run before declaring a task done
[group('quality')]
check: fmt-check lint test smoke
    @echo "All checks passed."

# ─── build ────────────────────────────────────────────────────────────────────

[private]
_export preset path mode: import templates
    mkdir -p "$(dirname '{{ path }}')" && touch "{{ build }}/.gdignore"
    just godot --headless --path . --export-{{ mode }} "{{ preset }}" "{{ path }}"

# Web build (single-threaded, works on itch.io / GitHub Pages without special headers)
[group('build')]
build-web mode="release": (_export "Web" (build / "web/index.html") mode)

# Android APK (debug by default; release needs signing env vars, see .env.example)
[group('build')]
build-android mode="debug": (_export "Android" (build / "android" / app + "-" + mode + ".apk") mode)

# Android App Bundle for Google Play (needs the Gradle build template: just android-template)
[group('build')]
build-android-aab: (_export "Android AAB" (build / "android" / app + ".aab") "release")

# Install Godot's Android Gradle build template into ./android (needed for .aab)
[group('build')]
android-template:
    just godot --headless --path . --install-android-build-template --quit

# iOS build (macOS host + Xcode; set application/app_store_team_id in export_presets.cfg)
[group('build')]
build-ios mode="release":
    @[[ "$(uname -s)" == Darwin ]] || { echo "iOS export needs macOS + Xcode" >&2; exit 1; }
    just _export "iOS" "{{ build }}/ios/{{ app }}.ipa" {{ mode }}

# Linux desktop build
[group('build')]
build-linux mode="release": (_export "Linux" (build / "linux" / app + ".x86_64") mode)

# Windows desktop build
[group('build')]
build-windows mode="release": (_export "Windows Desktop" (build / "windows" / app + ".exe") mode)

# macOS desktop build (unsigned zip unless signing is configured)
[group('build')]
build-macos mode="release": (_export "macOS" (build / "macos" / app + ".zip") mode)

# Web + desktop builds (what the release workflow attaches to a GitHub release)
[group('build')]
build-all: build-web build-linux build-windows build-macos

# Zip build outputs into build/dist for distribution
[group('build')]
package:
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p "{{ build }}/dist"
    for d in web linux windows; do
      [[ -d "{{ build }}/$d" ]] && (cd "{{ build }}/$d" && zip -qr "{{ build }}/dist/{{ app }}-{{ version }}-$d.zip" .)
    done
    [[ -f "{{ build }}/macos/{{ app }}.zip" ]] && cp "{{ build }}/macos/{{ app }}.zip" "{{ build }}/dist/{{ app }}-{{ version }}-macos.zip"
    ls -1 "{{ build }}/dist"

# Serve the web build locally
[group('build')]
serve-web port="8060":
    @echo "Web build on http://localhost:{{ port }}"
    python3 -m http.server {{ port }} -d "{{ build }}/web"

# ─── release & deploy ─────────────────────────────────────────────────────────

# Print the game version (project.godot → config/version)
[group('release')]
version:
    @echo {{ version }}

# Set a new version everywhere and bump the Android version code: just bump 0.2.0
[group('release')]
bump new_version:
    #!/usr/bin/env bash
    set -euo pipefail
    sed -i.bak 's/^config\/version=".*"/config\/version="{{ new_version }}"/' project.godot
    sed -i.bak 's/^version\/name=".*"/version\/name="{{ new_version }}"/' export_presets.cfg
    code=$(sed -n 's/^version\/code=\([0-9]*\)/\1/p' export_presets.cfg | head -1)
    sed -i.bak "s/^version\/code=[0-9]*/version\/code=$((code + 1))/" export_presets.cfg
    sed -i.bak 's/^application\/short_version=".*"/application\/short_version="{{ new_version }}"/; s/^application\/version=".*"/application\/version="{{ new_version }}"/' export_presets.cfg
    rm -f project.godot.bak export_presets.cfg.bak
    echo "Version {{ new_version }} (Android version code $((code + 1))). Commit, then: git tag v{{ new_version }} && git push --tags"

# Push the web build to itch.io (needs butler, BUTLER_API_KEY and ITCH_TARGET=user/game)
[group('release')]
deploy-itch channel="html5": build-web
    @[[ -n "${ITCH_TARGET:-}" ]] || { echo "Set ITCH_TARGET=user/game in .env" >&2; exit 1; }
    @command -v butler >/dev/null || { echo "Install butler: https://itch.io/docs/butler/" >&2; exit 1; }
    butler push "{{ build }}/web" "$ITCH_TARGET:{{ channel }}" --userversion "{{ version }}"

# Push web + desktop builds to their itch.io channels
[group('release')]
deploy-itch-all: build-all
    @[[ -n "${ITCH_TARGET:-}" ]] || { echo "Set ITCH_TARGET=user/game in .env" >&2; exit 1; }
    butler push "{{ build }}/web" "$ITCH_TARGET:html5" --userversion "{{ version }}"
    butler push "{{ build }}/linux" "$ITCH_TARGET:linux" --userversion "{{ version }}"
    butler push "{{ build }}/windows" "$ITCH_TARGET:windows" --userversion "{{ version }}"
    butler push "{{ build }}/macos/{{ app }}.zip" "$ITCH_TARGET:mac" --userversion "{{ version }}"

# Prepare the web build for GitHub Pages (the deploy workflow uploads build/web)
[group('release')]
pages: build-web
    touch "{{ build }}/web/.nojekyll"

# Upload the .aab to a Google Play track (needs fastlane + PLAY_JSON_KEY_PATH)
[group('release')]
deploy-play track="internal": build-android-aab
    @[[ -n "${PLAY_JSON_KEY_PATH:-}" ]] || { echo "Set PLAY_JSON_KEY_PATH in .env" >&2; exit 1; }
    @command -v fastlane >/dev/null || { echo "Install fastlane: https://docs.fastlane.tools" >&2; exit 1; }
    fastlane supply --aab "{{ build }}/android/{{ app }}.aab" --track {{ track }} \
        --package_name "{{ android_package }}" --json_key "$PLAY_JSON_KEY_PATH" --release_status draft
