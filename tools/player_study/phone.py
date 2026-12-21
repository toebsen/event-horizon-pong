"""The phone: the real game, moving only while a touch is carried out (tests/study/driver.gd)."""

from __future__ import annotations

import json
import os
import socket
import struct
import subprocess
from pathlib import Path
from typing import final

from dev import ROOT, godot_binary

from .records import GAME_LOG, append_jsonl
from .toolbox import Reply, Tool

WIDTH, HEIGHT = 540, 960
# Off the desktop, so the windows don't get in the way.
WINDOW = ["--path", str(ROOT), "--resolution", f"{WIDTH}x{HEIGHT}", "--position", "6000,100"]
WINDOW += ["--audio-driver", "Dummy"]

_XY = {"x": f"pixels from the left, 0-{WIDTH}", "y": f"pixels from the top, 0-{HEIGHT}"}
_SECONDS = {"seconds": "how long this takes, 0.1 to 3"}


def take_match_screenshot(out: Path) -> None:
    script = ["-s", "res://tests/capture/capture.gd", "--", f"--out={out.as_posix()}", "--frames=150"]
    subprocess.run([str(godot_binary()), *WINDOW, *script], cwd=ROOT, check=True, stdout=subprocess.DEVNULL)


class _Game:
    """A running game and the connection to its driver."""

    def __init__(self, out: Path) -> None:
        save = out / "save"  # an empty user:// folder: a first launch, and the real save is untouched
        save.mkdir()
        homes = {key: str(save) for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "HOME")}
        with socket.create_server(("127.0.0.1", 0)) as server, (out / "godot.log").open("w") as log:
            server.settimeout(90)
            driver = ["--fixed-fps", "60", "--disable-vsync", "-s", "res://tests/study/driver.gd", "--"]
            driver += [f"--port={server.getsockname()[1]}", f"--dir={out.as_posix()}"]
            self._process = subprocess.Popen(
                [str(godot_binary()), *WINDOW, *driver],
                env={**os.environ, **homes},
                stdin=subprocess.DEVNULL,
                stdout=log,
                stderr=subprocess.STDOUT,
            )
            try:
                self._connection, _ = server.accept()
            except OSError:
                self._process.kill()
                raise
        self._connection.settimeout(120)
        self._replies = self._connection.makefile("r", encoding="utf-8")

    def carry_out(self, command: dict) -> dict:
        data = json.dumps(command).encode()
        self._connection.sendall(struct.pack("<I", len(data)) + data)
        return json.loads(self._replies.readline())

    def quit(self) -> None:
        self._replies.close()
        self._connection.close()  # the driver quits the game when the connection drops
        try:
            self._process.wait(10)
        except subprocess.TimeoutExpired:
            self._process.kill()


@final
class Phone:
    """A toolbox for playing. The game starts with the first touch; use it as a context manager."""

    name = "phone"
    tools = (
        Tool("look", "Look at the phone screen."),
        Tool("tap", "Tap the screen once.", _XY),
        Tool(
            "drag",
            "Put your finger on the screen at x,y, or slide it there if it is already on the screen. "
            "The finger stays on the screen afterwards.",
            {**_XY, **_SECONDS},
        ),
        Tool("lift", "Take your finger off the screen, then watch for a while.", _SECONDS),
        Tool("wait", "Leave your finger as it is (on or off the screen) and watch for a while.", _SECONDS),
    )

    def __init__(self, out: Path, touches: int) -> None:
        self._out, self._touches_left = out, touches
        self._game: _Game | None = None

    def __enter__(self) -> Phone:
        return self

    def __exit__(self, *_error: object) -> None:
        self.put_away()

    def put_away(self) -> None:
        self._touches_left = 0
        if self._game is not None:
            self._game.quit()
            self._game = None

    def use(self, tool: str, args: dict) -> Reply:
        if self._touches_left <= 0:
            return Reply("Somebody needs the phone now. You are done playing.")
        if self._game is None:
            self._game = _Game(self._out)
        self._touches_left -= 1
        if "seconds" in args:
            args = {**args, "seconds": min(3.0, max(0.1, float(args["seconds"])))}
        done = self._game.carry_out({"op": tool, **args})
        append_jsonl(self._out / GAME_LOG, {"op": tool, "args": args, **done})
        note = f"Your finger is {'on' if done['finger'] else 'off'} the screen."
        if len(done["files"]) == 2:
            note += " First picture: four moments during this, left to right. Second: the screen now."
        return Reply(note, [Path(file).read_bytes() for file in done["files"]])
