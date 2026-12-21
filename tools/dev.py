#!/usr/bin/env python3
"""Cross-platform helpers behind the justfile (Linux, macOS, Windows/PowerShell).

Don't call this directly — use `just` (run `just` to list recipes). Keeping the
logic here (stdlib only) means every recipe line is a plain command that works in
bash, zsh and PowerShell alike.
"""

from __future__ import annotations

import argparse
import json
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request
import zipfile
from pathlib import Path
from typing import NoReturn

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / ".tools"
BUILD = ROOT / "build"
APP = "event-horizon-pong"
GODOT_VERSION = os.environ.get("GODOT_VERSION", "4.8")
RELEASE_BASE = f"https://github.com/godotengine/godot/releases/download/{GODOT_VERSION}-stable"
BUTLER_VERSION = os.environ.get("BUTLER_VERSION", "15.32.0")
SMOKE_ERRORS = re.compile(r"SCRIPT ERROR|Parse Error|ERROR:")


def fail(msg: str, code: int = 1) -> NoReturn:
    print(f"error: {msg}", file=sys.stderr)
    sys.exit(code)


def system() -> str:
    s = platform.system()
    return {"Linux": "linux", "Darwin": "macos", "Windows": "windows"}.get(s, s.lower())


# --- download helpers ---------------------------------------------------------------


def download(url: str, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    print(f"Downloading {url}", file=sys.stderr)
    tmp = dest.with_suffix(dest.suffix + ".part")
    with urllib.request.urlopen(url) as resp, open(tmp, "wb") as out:
        shutil.copyfileobj(resp, out)
    tmp.replace(dest)


def extract(archive: Path, dest: Path) -> None:
    dest.mkdir(parents=True, exist_ok=True)
    if system() in ("linux", "macos") and shutil.which("unzip"):
        # The unzip CLI keeps executable bits and macOS app bundle symlinks.
        subprocess.run(["unzip", "-q", "-o", str(archive), "-d", str(dest)], check=True)
    else:
        with zipfile.ZipFile(archive) as z:
            z.extractall(dest)


# --- Godot binary ---------------------------------------------------------------------


def _cached_godot() -> Path:
    d = TOOLS / f"godot-{GODOT_VERSION}"
    stem = f"Godot_v{GODOT_VERSION}-stable"
    os_name, machine = system(), platform.machine().lower()
    if os_name == "linux":
        if machine not in ("x86_64", "amd64"):
            fail(f"No auto-download for Linux/{machine}. Install Godot {GODOT_VERSION} and set GODOT in .env")
        archive, binary = f"{stem}_linux.x86_64.zip", d / f"{stem}_linux.x86_64"
    elif os_name == "windows":
        # The *_console.exe variant prints to the terminal (needed for headless runs/CI).
        archive, binary = f"{stem}_win64.exe.zip", d / f"{stem}_win64_console.exe"
    elif os_name == "macos":
        # Since 4.8 Godot ships per-architecture macOS builds instead of a universal one.
        arch = "arm64" if machine in ("arm64", "aarch64") else "x86_64"
        archive, binary = f"{stem}_macos.{arch}.zip", d / "Godot.app" / "Contents" / "MacOS" / "Godot"
    else:
        fail(f"Unsupported OS {platform.system()}. Install Godot and set GODOT in .env")
    if not binary.exists():
        zip_path = d / archive
        download(f"{RELEASE_BASE}/{archive}", zip_path)
        extract(zip_path, d)
        zip_path.unlink()
        if os_name != "windows":
            binary.chmod(0o755)
    return binary


def godot_binary() -> Path:
    if os.environ.get("GODOT"):
        return Path(os.environ["GODOT"])
    on_path = shutil.which("godot")
    if on_path:
        try:
            out = subprocess.run(
                [on_path, "--version"], capture_output=True, text=True, timeout=60, check=False
            ).stdout
            if out.startswith(GODOT_VERSION):
                return Path(on_path)
        except OSError, subprocess.TimeoutExpired:
            pass
    return _cached_godot()


# --- butler (itch.io uploader) --------------------------------------------------------


def butler_binary() -> Path:
    """`butler` from PATH if it is the pinned version, else that version downloaded into .tools/."""
    on_path = shutil.which("butler")
    if on_path:
        try:
            out = subprocess.run(
                [on_path, "version"], capture_output=True, text=True, timeout=60, check=False
            )
            version = (out.stdout + out.stderr).strip()
        except OSError, subprocess.SubprocessError:
            version = ""
        if version.startswith(f"v{BUTLER_VERSION},"):
            return Path(on_path)
    os_name, machine = system(), platform.machine().lower()
    arch = "arm64" if machine in ("arm64", "aarch64") else "amd64"
    channel = {"windows": "windows-amd64", "linux": f"linux-{arch}", "macos": f"darwin-{arch}"}.get(os_name)
    if channel is None or channel == "linux-arm64":
        fail(f"No butler download for {os_name}/{machine}. Install it: https://itch.io/docs/butler/")
    d = TOOLS / f"butler-{BUTLER_VERSION}"
    binary = d / ("butler.exe" if os_name == "windows" else "butler")
    if not binary.exists():
        zip_path = d / "butler.zip"
        download(f"https://broth.itch.zone/butler/{channel}/{BUTLER_VERSION}/archive/default", zip_path)
        extract(zip_path, d)
        zip_path.unlink()
        if os_name != "windows":
            binary.chmod(0o755)
    return binary


def run_godot(args: list[str], quiet: bool = False, capture: bool = False) -> subprocess.CompletedProcess:
    cmd = [str(godot_binary()), *args]
    if capture:
        return subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, errors="replace", check=False)
    stream = subprocess.DEVNULL if quiet else None
    return subprocess.run(cmd, cwd=ROOT, stdout=stream, stderr=stream, check=False)


# --- adb (Android device) -------------------------------------------------------------


ADB_PORT = 5555


def adb_binary() -> Path:
    """`$ADB`, then `adb` on PATH, then platform-tools of the SDK Godot or Android Studio uses."""
    if os.environ.get("ADB"):
        return Path(os.environ["ADB"])
    on_path = shutil.which("adb")
    if on_path:
        return Path(on_path)
    exe = "adb.exe" if system() == "windows" else "adb"
    sdks = [os.environ.get("ANDROID_HOME", ""), os.environ.get("ANDROID_SDK_ROOT", "")]
    sdks += _godot_android_sdks()
    home = Path.home()
    sdks += [
        str(Path(os.environ.get("LOCALAPPDATA", home)) / "Android" / "Sdk"),
        str(Path(os.environ.get("APPDATA", home)) / "Godot" / "android-sdk"),
        str(home / "Library" / "Android" / "sdk"),
        str(home / "Android" / "Sdk"),
    ]
    for sdk in sdks:
        candidate = Path(sdk) / "platform-tools" / exe
        if sdk and candidate.exists():
            return candidate
    fail("adb not found: set ADB or ANDROID_HOME in .env, or put adb on PATH")
    raise AssertionError  # unreachable: fail() exits


def _godot_android_sdks() -> list[str]:
    """`export/android/android_sdk_path` from Godot's editor settings, if any."""
    config = {
        "windows": Path(os.environ.get("APPDATA", "")) / "Godot",
        "macos": Path.home() / "Library" / "Application Support" / "Godot",
    }.get(system(), Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "godot")
    found = []
    for settings in sorted(config.glob("editor_settings-4*.tres")):
        m = re.search(
            r'android_sdk_path\s*=\s*"([^"]+)"', settings.read_text(encoding="utf-8", errors="replace")
        )
        if m:
            found.append(m.group(1))
    return found


def adb(args: list[str], serial: str = "", check: bool = True) -> str:
    cmd = [str(adb_binary()), *(["-s", serial] if serial else []), *args]
    res = subprocess.run(cmd, capture_output=True, text=True, errors="replace", check=False)
    out = (res.stdout + res.stderr).strip()
    if check and res.returncode != 0:
        fail(f"{' '.join(args)} failed:\n{out}")
    return out


def adb_devices() -> list[tuple[str, str]]:
    """Connected devices as (serial, model). A Wi-Fi serial is `ip:port`."""
    found = []
    for line in adb(["devices", "-l"]).splitlines()[1:]:
        parts = line.split()
        if len(parts) >= 2 and parts[1] == "device":
            model = next((p.split(":", 1)[1] for p in parts if p.startswith("model:")), "")
            found.append((parts[0], model))
    return found


def cmd_adb_wifi(a: argparse.Namespace) -> int:
    address = a.address
    if not address:
        usb = [serial for serial, _ in adb_devices() if ":" not in serial]
        if len(usb) != 1:
            fail(
                "Plug the phone in by USB once (USB debugging on), or pass its address: just adb-wifi 192.168.x.y"
            )
        route = adb(["shell", "ip", "-f", "inet", "addr", "show", "wlan0"], usb[0])
        m = re.search(r"inet (\d+\.\d+\.\d+\.\d+)", route)
        if not m:
            fail("The phone has no Wi-Fi address: connect it to the same network as this computer")
        adb(["tcpip", str(ADB_PORT)], usb[0])
        address = m.group(1)
    if ":" not in address:
        address = f"{address}:{ADB_PORT}"
    for _ in range(10):  # the phone's adbd restarts after `tcpip`
        out = adb(["connect", address], check=False)
        if out.startswith(("connected", "already connected")):
            print(f"{out}\nUnplug the cable if you like. Next time: just adb-wifi {address.split(':')[0]}")
            print("(after a phone reboot, plug it in once and run `just adb-wifi` again)")
            return 0
        time.sleep(1)
    fail(f"Could not connect to {address}: {out}")
    return 1


def cmd_install_android(a: argparse.Namespace) -> int:
    apk = Path(a.apk)
    if not apk.exists():
        fail(f"{apk} not found: run `just build-android` first")
    devices = adb_devices()
    if a.device:
        serial = a.device if ":" in a.device or a.device in dict(devices) else f"{a.device}:{ADB_PORT}"
        if ":" in serial and serial not in dict(devices):
            # The adb server forgets Wi-Fi devices when it restarts (e.g. after a PC reboot).
            out = adb(["connect", serial], check=False)
            if not out.startswith(("connected", "already connected")):
                fail(
                    f"Could not reach {serial}: {out}\nAfter a phone reboot, plug it in once and run `just adb-wifi`"
                )
    elif not devices:
        fail("No phone connected: plug it in by USB or run `just adb-wifi`")
    elif len({model for _, model in devices}) > 1:
        listed = "\n  ".join(f"{s} ({m})" for s, m in devices)
        fail(f"Several devices connected, pick one: just install-android device=<serial>\n  {listed}")
    else:
        # One phone, possibly over both USB and Wi-Fi: either transport installs the same app.
        serial = devices[0][0]
    print(f"Installing {apk.name} on {serial}...")
    print(adb(["install", "-r", str(apk)], serial).splitlines()[-1])
    return 0


ANDROID_PACKAGE = "de.tobiasbichlmaier.eventhorizonpong"


def cmd_pull_recordings(a: argparse.Namespace) -> int:
    """Copies the match recordings of the debug app (user://recordings) to recordings/. Local copies are never deleted."""
    devices = adb_devices()
    if not devices:
        fail("No phone connected: plug it in by USB or run `just adb-wifi`")
    serial = a.device or devices[0][0]
    if a.device and ":" not in a.device and a.device not in dict(devices):
        serial = f"{a.device}:{ADB_PORT}"
    folder = "files/recordings"
    listing = adb(["shell", "run-as", ANDROID_PACKAGE, "ls", folder], serial, check=False)
    names = [n for n in listing.split() if n.endswith(".csv")]
    if not names:
        reason = (
            "no recordings yet: play a match with the debug build" if "No such file" in listing else listing
        )
        fail(f"Nothing to pull ({reason or 'empty listing'})")
    out = ROOT / "recordings"
    out.mkdir(parents=True, exist_ok=True)
    # Inside the project folder: keeps Godot from importing the CSVs as translations.
    (out / ".gdignore").touch()
    fresh = 0
    for name in names:
        target = out / name
        if target.exists() and a.keep:
            continue
        cmd = [
            str(adb_binary()),
            "-s",
            serial,
            "exec-out",
            "run-as",
            ANDROID_PACKAGE,
            "cat",
            f"{folder}/{name}",
        ]
        res = subprocess.run(cmd, capture_output=True, check=False)
        if res.returncode != 0:
            fail(f"could not read {name}: {res.stderr.decode(errors='replace')}")
        target.write_bytes(res.stdout)
        fresh += 1
    print(f"{fresh} recording(s) copied to {out} ({len(names)} on the phone)")
    return 0


# --- commands -------------------------------------------------------------------------


def cmd_import(_: argparse.Namespace) -> int:
    # Rebuilds .godot/ (class cache, imported resources). Non-zero exit is not fatal here;
    # real errors surface in `test` / `smoke`.
    run_godot(["--headless", "--path", ".", "--import"], quiet=True)
    return 0


def templates_dir() -> Path:
    os_name = system()
    if os_name == "windows":
        base = Path(os.environ["APPDATA"]) / "Godot"
    elif os_name == "macos":
        base = Path.home() / "Library" / "Application Support" / "Godot"
    else:
        base = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share")) / "godot"
    return base / "export_templates" / f"{GODOT_VERSION}.stable"


def cmd_templates(_: argparse.Namespace) -> int:
    dest = templates_dir()
    if (dest / "version.txt").exists():
        print(f"Export templates present: {dest}")
        return 0
    with tempfile.TemporaryDirectory() as tmp:
        tpz = Path(tmp) / "templates.tpz"
        download(f"{RELEASE_BASE}/Godot_v{GODOT_VERSION}-stable_export_templates.tpz", tpz)
        with zipfile.ZipFile(tpz) as z:
            z.extractall(tmp)
        dest.mkdir(parents=True, exist_ok=True)
        shutil.copytree(Path(tmp) / "templates", dest, dirs_exist_ok=True)
    print(f"Installed export templates to {dest}")
    return 0


def cmd_test(a: argparse.Namespace) -> int:
    return run_godot(
        ["--headless", "--path", ".", "-s", "res://tests/run_tests.gd", "--", f"--filter={a.filter}"]
    ).returncode


def cmd_duel(a: argparse.Namespace) -> int:
    """AI-vs-AI series: one Godot process per match, run in parallel, seats alternate."""
    from concurrent.futures import ThreadPoolExecutor

    def one(game: int) -> dict:
        a_seat = game % 2
        seats = [a.a, a.b] if a_seat == 0 else [a.b, a.a]
        res = run_godot(
            [
                "--headless",
                "--path",
                ".",
                "-s",
                "res://tests/duel/run_duel.gd",
                "--",
                f"--seat0={seats[0]}",
                f"--seat1={seats[1]}",
                f"--seed={game + 1}",
                f"--points={a.points}",
            ],
            capture=True,
        )
        line = next((ln for ln in (res.stdout or "").splitlines() if ln.startswith("DUEL ")), None)
        if line is None:
            fail(f"duel game {game} produced no result:\n{res.stdout}\n{res.stderr}")
        r = json.loads(line[5:])
        r["a_seat"] = a_seat
        return r

    workers = a.jobs or max(1, (os.cpu_count() or 2) - 1)
    print(f"{a.a} vs {a.b}: {a.games} games to {a.points}, {workers} in parallel...")
    pool = ThreadPoolExecutor(max_workers=workers)
    try:
        results = list(pool.map(one, range(a.games)))
    except SystemExit:
        # One broken game fails the series: don't wait for the queued ones.
        pool.shutdown(wait=False, cancel_futures=True)
        raise
    pool.shutdown()

    a_wins = sum(1 for r in results if r["winner"] == r["a_seat"])
    timeouts = sum(1 for r in results if r["winner"] < 0)
    b_wins = a.games - a_wins - timeouts
    pts_a = sum(r["score"][r["a_seat"]] for r in results)
    pts_b = sum(r["score"][1 - r["a_seat"]] for r in results)
    print(
        f"{a.a} wins {a_wins}/{a.games} ({100 * a_wins / a.games:.0f} %), {a.b} wins {b_wins}, "
        f"timeouts {timeouts}"
    )
    print(f"points {pts_a} : {pts_b} ({100 * pts_a / max(1, pts_a + pts_b):.0f} % to {a.a})")
    print(
        f"avg match {sum(r['seconds'] for r in results) / a.games:.0f} sim s, "
        f"max AI tick {max(r['max_tick_ms'] for r in results):.1f} ms (both AIs, one physics step)"
    )
    return 0


def _fmt_ns(ns: float) -> str:
    for unit, scale in (("s", 1e9), ("ms", 1e6), ("us", 1e3)):
        if abs(ns) >= scale:
            return f"{ns / scale:.4g} {unit}"
    return f"{ns:.4g} ns"


def _quantile(sorted_xs: list, q: float) -> float:
    pos = (len(sorted_xs) - 1) * q
    lo = int(pos)
    hi = min(lo + 1, len(sorted_xs) - 1)
    return sorted_xs[lo] + (sorted_xs[hi] - sorted_xs[lo]) * (pos - lo)


def bench_stats(samples: list) -> dict:
    """Criterion-like summary of per-iteration nanosecond samples."""
    import random
    import statistics

    xs = sorted(samples)
    med = statistics.median(xs)
    mad = statistics.median(abs(x - med) for x in xs)
    q1, q3 = _quantile(xs, 0.25), _quantile(xs, 0.75)
    iqr = q3 - q1
    rng = random.Random(0)  # seeded: the interval is reproducible for the same samples
    meds = sorted(statistics.median(rng.choices(xs, k=len(xs))) for _ in range(1000))
    outliers = {
        "low_severe": sum(1 for x in xs if x < q1 - 3 * iqr),
        "low_mild": sum(1 for x in xs if q1 - 3 * iqr <= x < q1 - 1.5 * iqr),
        "high_mild": sum(1 for x in xs if q3 + 1.5 * iqr < x <= q3 + 3 * iqr),
        "high_severe": sum(1 for x in xs if x > q3 + 3 * iqr),
    }
    return {
        "median": med,
        "mean": statistics.fmean(xs),
        "stddev": statistics.stdev(xs) if len(xs) > 1 else 0.0,
        "mad": mad,
        "min": xs[0],
        "max": xs[-1],
        "low": _quantile(meds, 0.025),
        "high": _quantile(meds, 0.975),
        "outliers": outliers,
    }


def cmd_bench(a: argparse.Namespace) -> int:
    """Criterion-style benchmarks: Godot times, Python does the statistics."""

    res = run_godot(
        [
            "--headless",
            "--path",
            ".",
            "-s",
            "res://tests/bench/run_bench.gd",
            "--",
            f"--filter={a.filter}",
            f"--samples={a.samples}",
        ],
        capture=True,
    )
    lines = [ln for ln in (res.stdout or "").splitlines() if ln.startswith("BENCH ")]
    log = (res.stdout or "") + (res.stderr or "")
    if res.returncode != 0 or any(SMOKE_ERRORS.search(ln) for ln in log.splitlines()):
        fail(f"bench run failed (exit {res.returncode}):\n{log}")
    if not lines:
        fail(f"no benches matched filter '{a.filter}'")

    results = {}
    for ln in lines:
        r = json.loads(ln[6:])
        results[r["name"]] = r
    base = {}
    if a.compare:
        path = BUILD / "bench" / f"{a.compare}.json"
        if not path.exists():
            fail(f"no baseline '{a.compare}' ({path}); save one with --save {a.compare}")
        base = json.loads(path.read_text(encoding="utf-8"))

    for name, r in results.items():
        st = bench_stats(r["samples_ns"])
        note = f"  ({r['note']})" if r.get("note") else ""
        print(f"{name}{note}")
        print(f"    time:   [{_fmt_ns(st['low'])} {_fmt_ns(st['median'])} {_fmt_ns(st['high'])}]")
        print(
            f"    mean {_fmt_ns(st['mean'])}  stddev {_fmt_ns(st['stddev'])}  MAD {_fmt_ns(st['mad'])}  "
            f"min {_fmt_ns(st['min'])}  max {_fmt_ns(st['max'])}  "
            f"({len(r['samples_ns'])} samples x {r['iters']} iters)"
        )
        o = st["outliers"]
        total = sum(o.values())
        if total:
            print(
                f"    outliers: {total} ({o['low_mild']} low mild, {o['low_severe']} low severe, "
                f"{o['high_mild']} high mild, {o['high_severe']} high severe)"
            )
        if a.compare:
            old = base.get(name)
            if old is None:
                print("    change: new bench (not in baseline)")
                continue
            ost = bench_stats(old["samples_ns"])
            change = (st["median"] - ost["median"]) / ost["median"]
            noise = ((st["mad"] / st["median"]) ** 2 + (ost["mad"] / ost["median"]) ** 2) ** 0.5
            if abs(change) > 0.05 and abs(change) > 2 * noise:
                verdict = "regressed" if change > 0 else "improved"
            else:
                verdict = "no change (within noise)"
            print(f"    change: {change * 100:+.1f} % median (noise ~{noise * 100:.1f} %)  {verdict}")

    if a.save:
        out = BUILD / "bench"
        out.mkdir(parents=True, exist_ok=True)
        data = {n: {k: r[k] for k in ("samples_ns", "iters", "note")} for n, r in results.items()}
        (out / f"{a.save}.json").write_text(json.dumps(data), encoding="utf-8")
        print(f"saved baseline '{a.save}' to {out / (a.save + '.json')}")
    return 0


def cmd_smoke(a: argparse.Namespace) -> int:
    args = ["--headless", "--path", ".", "-s", "res://tests/smoke/smoke.gd", "--"]
    res = run_godot([*args, f"--scene={a.scene}", f"--frames={a.frames}"], capture=True)
    log = (res.stdout or "") + (res.stderr or "")
    TOOLS.mkdir(exist_ok=True)
    (TOOLS / "smoke.log").write_text(log, encoding="utf-8")
    print(log)
    bad = [line for line in log.splitlines() if SMOKE_ERRORS.search(line)]
    if bad:
        print("\n".join(bad), file=sys.stderr)
        fail("smoke run reported errors (full log: .tools/smoke.log)")
    if res.returncode != 0:
        fail(f"Godot exited with {res.returncode}")
    return 0


def ensure_build_dir() -> None:
    BUILD.mkdir(exist_ok=True)
    (BUILD / ".gdignore").touch()  # keep Godot from importing build outputs


def cmd_screenshot(a: argparse.Namespace) -> int:
    ensure_build_dir()
    out = Path(a.out).resolve()
    args = [
        "--path",
        ".",
        "--resolution",
        "720x1280",
        "-s",
        "res://tests/capture/capture.gd",
        "--",
        f"--scene={a.scene}",
        f"--out={out}",
        f"--frames={a.frames}",
    ]
    cmd = [str(godot_binary()), *args]
    if system() == "linux" and not os.environ.get("DISPLAY") and shutil.which("xvfb-run"):
        cmd = ["xvfb-run", "-a", "-s", "-screen 0 720x1280x24", *cmd]
    return subprocess.run(cmd, cwd=ROOT, check=False).returncode


def cmd_export(a: argparse.Namespace) -> int:
    ensure_build_dir()
    path = Path(a.path)
    path.parent.mkdir(parents=True, exist_ok=True)
    rc = run_godot(
        ["--headless", "--path", ".", f"--export-{a.mode}", a.preset, str(path.resolve())]
    ).returncode
    if rc == 0 and not path.exists():
        fail(f"Export reported success but {path} is missing")
    return rc


def project_version() -> str:
    m = re.search(
        r'^config/version="([^"]*)"', (ROOT / "project.godot").read_text(encoding="utf-8"), re.MULTILINE
    )
    return m.group(1) if m else "0.0.0"


def cmd_version(_: argparse.Namespace) -> int:
    print(project_version())
    return 0


def cmd_bump(a: argparse.Namespace) -> int:
    new = a.version
    if not re.fullmatch(r"\d+\.\d+\.\d+", new):
        fail("version must look like 1.2.3")
    proj = ROOT / "project.godot"
    proj.write_text(
        re.sub(
            r'^config/version=".*"$',
            f'config/version="{new}"',
            proj.read_text(encoding="utf-8"),
            flags=re.MULTILINE,
        ),
        encoding="utf-8",
        newline="\n",
    )
    presets = ROOT / "export_presets.cfg"
    text = presets.read_text(encoding="utf-8")
    codes = [int(c) for c in re.findall(r"^version/code=(\d+)$", text, re.MULTILINE)]
    code = (max(codes) if codes else 0) + 1
    text = re.sub(r"^version/code=\d+$", f"version/code={code}", text, flags=re.MULTILINE)
    text = re.sub(r'^version/name=".*"$', f'version/name="{new}"', text, flags=re.MULTILINE)
    text = re.sub(
        r'^application/(short_version|version)=".*"$', rf'application/\1="{new}"', text, flags=re.MULTILINE
    )
    presets.write_text(text, encoding="utf-8", newline="\n")
    print(
        f"Version {new} (Android version code {code}). Commit it in a PR with the `release` label: merging releases it."
    )
    return 0


def git_output(*args: str) -> str:
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True, check=True).stdout.strip()


def release_tag() -> str:
    """The tag for the current version. Fails if the version was already released from another commit."""
    tag = f"v{project_version()}"
    pushed = os.environ.get("GITHUB_REF_NAME") if os.environ.get("GITHUB_REF_TYPE") == "tag" else None
    if pushed and pushed != tag:
        fail(f"tag {pushed} does not match the game version, which needs {tag}")
    # An annotated tag is listed twice; the second line (^{}) is the commit it points to.
    lines = git_output("ls-remote", "origin", f"refs/tags/{tag}", f"refs/tags/{tag}^{{}}").splitlines()
    if lines and lines[-1].split()[0] != git_output("rev-parse", "HEAD"):
        fail(f"{tag} is already released from another commit. Run `just bump X.Y.Z` in the release PR.")
    return tag


def cmd_release_check(_: argparse.Namespace) -> int:
    print(f"{release_tag()} can be released")
    return 0


def cmd_github_release(_: argparse.Namespace) -> int:
    """Creates the tag (if missing) and the release. Safe to rerun: an existing release gets its files replaced."""
    tag = release_tag()
    zips = [str(p) for p in sorted((BUILD / "dist").glob("*.zip"))]
    if not zips:
        fail("no zips in build/dist: run `just build-all` and `just package` first")
    exists = (
        subprocess.run(["gh", "release", "view", tag], cwd=ROOT, capture_output=True, check=False).returncode
        == 0
    )
    if exists:
        cmd = ["gh", "release", "upload", tag, *zips, "--clobber"]
    else:
        cmd = [
            "gh",
            "release",
            "create",
            tag,
            *zips,
            "--target",
            git_output("rev-parse", "HEAD"),
            "--generate-notes",
        ]
    return subprocess.run(cmd, cwd=ROOT, check=False).returncode


def cmd_package(_: argparse.Namespace) -> int:
    dist = BUILD / "dist"
    dist.mkdir(parents=True, exist_ok=True)
    ver = project_version()
    for name in ("web", "linux", "windows"):
        src = BUILD / name
        if src.is_dir():
            shutil.make_archive(str(dist / f"{APP}-{ver}-{name}"), "zip", src)
    mac = BUILD / "macos" / f"{APP}.zip"
    if mac.exists():
        shutil.copy2(mac, dist / f"{APP}-{ver}-macos.zip")
    for f in sorted(dist.iterdir()):
        print(f.relative_to(ROOT))
    return 0


def cmd_clean(a: argparse.Namespace) -> int:
    targets = [BUILD, TOOLS / "smoke.log"]
    if a.all:
        targets += [ROOT / ".godot", TOOLS]
    for t in targets:
        if t.is_dir():
            shutil.rmtree(t)
        elif t.exists():
            t.unlink()
    return 0


def cmd_require_env(a: argparse.Namespace) -> int:
    missing = [n for n in a.names if not os.environ.get(n)]
    if missing:
        fail(f"set {', '.join(missing)} in .env (see .env.example)")
    return 0


# `uses: owner/repo[/path]@ref`, optionally `# vX.Y.Z` after a pinned commit.
WORKFLOW_USES = re.compile(r"uses: ([A-Za-z0-9][\w.-]*/[\w.-]+)(/[^@\s]*)?@(\S+)( # \S+)?")


def fetch_text(url: str) -> str:
    request = urllib.request.Request(url, headers={"Accept": "application/vnd.github+json"})
    if token := os.environ.get("GITHUB_TOKEN"):  # optional: lifts GitHub's 60 requests/hour limit
        request.add_header("Authorization", f"Bearer {token}")
    with urllib.request.urlopen(request, timeout=30) as resp:
        return resp.read().decode()


def latest_action(repo: str) -> tuple[str, str]:
    """The newest release of a GitHub Action as (tag, commit sha)."""
    tag = json.loads(fetch_text(f"https://api.github.com/repos/{repo}/releases/latest"))["tag_name"]
    sha = json.loads(fetch_text(f"https://api.github.com/repos/{repo}/commits/{tag}"))["sha"]
    return tag, sha


def rewrite(path: Path, old: str, new: str) -> None:
    if old != new:
        path.write_text(new, encoding="utf-8", newline="")
        print(f"updated {path.relative_to(ROOT).as_posix()}")


def cmd_bump_pins(a: argparse.Namespace) -> int:
    """Moves the versions pinned outside uv.lock to their latest release: butler and the GitHub Actions.

    An action pinned to a commit gets the newest release's commit, one on a major tag (`@v4`) the newest major.
    """
    butler = fetch_text("https://broth.itch.zone/butler/linux-amd64/LATEST").strip()
    me = Path(__file__)
    text = me.read_text(encoding="utf-8", newline="")
    pin = re.compile(r'(BUTLER_VERSION = os\.environ\.get\("BUTLER_VERSION", ")[^"]+(")')
    rewrite(me, text, pin.sub(rf"\g<1>{butler}\g<2>", text))
    print(f"butler {butler}")

    latest: dict[str, tuple[str, str]] = {}

    def bump(m: re.Match[str]) -> str:
        repo, path, ref = m.group(1), m.group(2) or "", m.group(3)
        if repo not in latest:
            latest[repo] = latest_action(repo)
            print(f"{repo} {latest[repo][0]}")
        tag, sha = latest[repo]
        if re.fullmatch(r"[0-9a-f]{40}", ref):
            return f"uses: {repo}{path}@{sha} # {tag}"
        return f"uses: {repo}{path}@{tag.split('.')[0]}{m.group(4) or ''}"

    for workflow in sorted((ROOT / ".github" / "workflows").glob("*.y*ml")):
        text = workflow.read_text(encoding="utf-8", newline="")
        rewrite(workflow, text, WORKFLOW_USES.sub(bump, text))
    return 0


def cmd_require_cmd(a: argparse.Namespace) -> int:
    if not shutil.which(str(a.name)):
        fail(f"'{a.name}' not found on PATH. {a.hint}".strip())
    return 0


def cmd_require_os(a: argparse.Namespace) -> int:
    if system() != a.os:
        fail(f"this recipe needs {a.os} (you are on {system()})")
    return 0


def cmd_keystore(_: argparse.Namespace) -> int:
    if not shutil.which("keytool"):
        fail("keytool not found — install a JDK (17+) and add it to PATH")
    TOOLS.mkdir(exist_ok=True)
    ks = TOOLS / "debug.keystore"
    if ks.exists():
        print(f"Already exists: {ks}")
    else:
        subprocess.run(
            [
                "keytool",
                "-genkeypair",
                "-v",
                "-keystore",
                str(ks),
                "-storepass",
                "android",
                "-alias",
                "androiddebugkey",
                "-keypass",
                "android",
                "-keyalg",
                "RSA",
                "-keysize",
                "2048",
                "-validity",
                "10000",
                "-dname",
                "CN=Android Debug,O=Android,C=US",
            ],
            check=True,
        )
    print(
        f"Add to .env:\n  GODOT_ANDROID_KEYSTORE_DEBUG_PATH={ks}\n"
        "  GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey\n  GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android"
    )
    return 0


def main() -> int:
    p = argparse.ArgumentParser(prog="tools/dev.py", description=__doc__)
    sub = p.add_subparsers(dest="command", required=True)

    # `godot` passes everything through untouched (handled before argparse, see below).
    sub.add_parser("godot", help="run the pinned Godot with any arguments (downloads on first use)")
    sub.add_parser("butler", help="run butler (itch.io uploader) with any arguments (downloads on first use)")
    sub.add_parser("import").set_defaults(fn=cmd_import)
    sub.add_parser("templates").set_defaults(fn=cmd_templates)
    s = sub.add_parser("test")
    s.add_argument("filter", nargs="?", default="")
    s.set_defaults(fn=cmd_test)
    s = sub.add_parser("duel")
    s.add_argument("a")
    s.add_argument("b")
    s.add_argument("games", type=int)
    s.add_argument("points", type=int)
    s.add_argument("--jobs", type=int, default=0)
    s.set_defaults(fn=cmd_duel)
    s = sub.add_parser("bench")
    s.add_argument("--filter", default="")
    s.add_argument("--samples", type=int, default=50)
    s.add_argument("--save", default="")
    s.add_argument("--compare", default="")
    s.set_defaults(fn=cmd_bench)
    s = sub.add_parser("smoke")
    s.add_argument("--scene", default="res://src/game/match/match.tscn")
    s.add_argument("--frames", type=int, default=120)
    s.set_defaults(fn=cmd_smoke)
    s = sub.add_parser("screenshot")
    s.add_argument("scene")
    s.add_argument("out")
    s.add_argument("frames")
    s.set_defaults(fn=cmd_screenshot)
    s = sub.add_parser("export")
    s.add_argument("preset")
    s.add_argument("path")
    s.add_argument("mode", choices=["debug", "release"])
    s.set_defaults(fn=cmd_export)
    sub.add_parser("version").set_defaults(fn=cmd_version)
    s = sub.add_parser("bump")
    s.add_argument("version")
    s.set_defaults(fn=cmd_bump)
    sub.add_parser("release-check").set_defaults(fn=cmd_release_check)
    sub.add_parser("github-release").set_defaults(fn=cmd_github_release)
    sub.add_parser("package").set_defaults(fn=cmd_package)
    s = sub.add_parser("clean")
    s.add_argument("--all", action="store_true")
    s.set_defaults(fn=cmd_clean)
    s = sub.add_parser("require-env")
    s.add_argument("names", nargs="+")
    s.set_defaults(fn=cmd_require_env)
    sub.add_parser("bump-pins").set_defaults(fn=cmd_bump_pins)
    s = sub.add_parser("require-cmd")
    s.add_argument("name")
    s.add_argument("hint", nargs="?", default="")
    s.set_defaults(fn=cmd_require_cmd)
    s = sub.add_parser("require-os")
    s.add_argument("os", choices=["linux", "macos", "windows"])
    s.set_defaults(fn=cmd_require_os)
    sub.add_parser("keystore").set_defaults(fn=cmd_keystore)
    s = sub.add_parser("adb-wifi")
    s.add_argument("address", nargs="?", default="")
    s.set_defaults(fn=cmd_adb_wifi)
    s = sub.add_parser("install-android")
    s.add_argument("apk")
    s.add_argument("--device", default="")
    s.set_defaults(fn=cmd_install_android)
    s = sub.add_parser("pull-recordings")
    s.add_argument("--device", default="")
    s.add_argument("--keep", action="store_true", help="skip files already copied")
    s.set_defaults(fn=cmd_pull_recordings)

    if len(sys.argv) > 1 and sys.argv[1] == "godot":
        return run_godot(sys.argv[2:]).returncode
    if len(sys.argv) > 1 and sys.argv[1] == "butler":
        return subprocess.run([str(butler_binary()), *sys.argv[2:]], check=False).returncode
    a = p.parse_args()
    return a.fn(a)


if __name__ == "__main__":
    sys.exit(main())
