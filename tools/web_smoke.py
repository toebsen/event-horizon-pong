#!/usr/bin/env python3
"""Smoke test of the exported web build in a real browser, as a phone would open it.

Plays a first visit and a second one in headless Chromium: the page loads without errors, touches
reach the game, the save survives a reload, and the canvas fills common phone screens. The game is
one canvas, so there are no buttons to query: it taps where the menu's buttons are and reads the
result from the save file (IndexedDB). Screenshots go to build/web-smoke/.

    just web-smoke      (after just build-web or just pages)
"""

from __future__ import annotations

import functools
import threading
import time
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

from dev import BUILD, fail
from playwright.sync_api import BrowserContext, Page, ViewportSize, sync_playwright

SITE = BUILD / "web"
SHOTS = BUILD / "web-smoke"
PHONE: ViewportSize = {"width": 390, "height": 844}
OTHER_SCREENS: list[ViewportSize] = [
    {"width": 360, "height": 640},
    {"width": 430, "height": 932},
    {"width": 844, "height": 390},
]
# The project's viewport width. Menus are centred, so a button is an offset from the middle of the
# screen in these units (main_menu.tscn). A moved button fails the "Hard was saved" check.
DESIGN_WIDTH = 720
PLAY, VS_AI, HARD = -28, -78, 172
LOAD_SECONDS = 90
SOFTWARE_GL = ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"]

# Godot keeps user:// in IndexedDB: database "/userfs", store "FILE_DATA", keyed by path.
READ_SETTINGS = """() => new Promise((resolve, reject) => {
  const open = indexedDB.open('/userfs');
  open.onerror = () => reject(open.error);
  open.onsuccess = () => {
    const db = open.result;
    if (!db.objectStoreNames.contains('FILE_DATA')) { db.close(); resolve(''); return; }
    const store = db.transaction('FILE_DATA').objectStore('FILE_DATA');
    const keys = store.getAllKeys(), files = store.getAll();
    store.transaction.oncomplete = () => {
      db.close();
      const i = keys.result.findIndex((key) => String(key).endsWith('/settings.cfg'));
      resolve(i < 0 ? '' : new TextDecoder().decode(files.result[i].contents));
    };
  };
})"""


class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, format: str, *args: object) -> None:
        pass


def wait_for_save(page: Page, line: str, what: str) -> None:
    deadline = time.monotonic() + 20
    saved = ""
    while time.monotonic() < deadline:
        saved = page.evaluate(READ_SETTINGS)
        if line in saved:
            return
        page.wait_for_timeout(250)
    page.screenshot(path=SHOTS / "failed.png")
    fail(f"{what}: settings.cfg never had `{line}`. It holds:\n{saved or '(nothing)'}")


def wait_for_game(page: Page) -> None:
    """The export's HTML shell removes its loading overlay once the engine has started."""
    page.wait_for_function("() => !document.querySelector('#status')", timeout=LOAD_SECONDS * 1000)
    page.wait_for_timeout(2000)  # the first frames compile shaders


def tap(page: Page, offset: int) -> None:
    size = page.viewport_size or PHONE
    scale = size["width"] / DESIGN_WIDTH
    page.touchscreen.tap(size["width"] / 2, size["height"] / 2 + offset * scale)
    page.wait_for_timeout(700)


def check_canvas_fits(page: Page) -> None:
    for screen in [*OTHER_SCREENS, PHONE]:
        page.set_viewport_size(screen)
        page.wait_for_timeout(500)
        box = page.locator("#canvas").bounding_box()
        got = (box["x"], box["y"], box["width"], box["height"]) if box else None
        wanted = (0, 0, screen["width"], screen["height"])
        if got is None or any(abs(g - w) > 1 for g, w in zip(got, wanted)):
            fail(f"the canvas does not fill a {screen['width']}x{screen['height']} screen: {box}")


def visit(context: BrowserContext, url: str) -> None:
    problems: list[str] = []
    page = context.new_page()
    page.on("console", lambda m: problems.append(f"console: {m.text}") if m.type == "error" else None)
    page.on("pageerror", lambda e: problems.append(f"exception: {e}"))
    page.on("requestfailed", lambda r: problems.append(f"failed request: {r.url}"))
    page.on("response", lambda r: problems.append(f"HTTP {r.status}: {r.url}") if r.status >= 400 else None)

    page.goto(url)
    wait_for_game(page)
    page.screenshot(path=SHOTS / "1-first-visit.png")
    wait_for_save(page, "tutorial_seen=true", "the first visit should start the tutorial")
    check_canvas_fits(page)

    # Only a kept save opens the menu now: without it the tutorial would start again and eat the taps.
    page.reload()
    wait_for_game(page)
    page.screenshot(path=SHOTS / "2-second-visit.png")
    for offset in (PLAY, VS_AI, HARD):
        tap(page, offset)
    page.screenshot(path=SHOTS / "3-match.png")
    wait_for_save(page, 'difficulty="hard"', "tapping Play, vs AI, Hard should start a Hard match")
    if problems:
        fail("the page reported problems:\n" + "\n".join(problems))


def main() -> None:
    if not (SITE / "index.html").exists():
        fail("no web build in build/web: run `just build-web` first")
    SHOTS.mkdir(parents=True, exist_ok=True)
    # Served from a sub-folder, like GitHub Pages, so an absolute asset path fails here too.
    server = ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=str(BUILD)))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    with sync_playwright() as p:
        browser = p.chromium.launch(args=SOFTWARE_GL)
        context = browser.new_context(viewport=PHONE, has_touch=True, is_mobile=True, device_scale_factor=1)
        visit(context, f"http://127.0.0.1:{server.server_port}/web/index.html")
        browser.close()
    print("Web build OK: loads cleanly, takes touches, keeps its save, fits phone screens.")


if __name__ == "__main__":
    main()
