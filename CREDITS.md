# Credits

Event Horizon Pong is made by toebsen. The code is [MIT](LICENSE). Assets and branding are reserved
([LICENSE-ASSETS.md](LICENSE-ASSETS.md)). This file lists the third-party software the project uses.

## Shipped with the game

### Godot Engine (MIT)

Every build contains the [Godot Engine](https://godotengine.org) 4.8. Its notice must come with
each copy of the game. The in-game Licenses screen (Settings, then Licenses) shows it, and
`test_licenses` fails if a component listed here is missing from `src/game/menu/license_text.gd`:

```
Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

Godot bundles third-party components under their own licenses. These include FreeType, HarfBuzz,
ICU, Mbed TLS, OggVorbis, libpng, zlib, Zstandard, Jolt Physics, ENet, SDL, and the Open Sans, Noto
Sans and Inter fonts. The full list with every license is in Godot's
[COPYRIGHT.txt](https://github.com/godotengine/godot/blob/4.8-stable/COPYRIGHT.txt). A running build
can read it through `Engine.get_copyright_info()` and `Engine.get_license_text()`. The Licenses
screen prints all of it.

The game uses no other third-party code, fonts, images or sounds. All sounds are rendered from
`tools/sounds.py`.

## Development tools (not shipped)

These run only on developer machines (gdtoolkit, uv and just also in CI). None of their code ends up in a build.

| Tool | Used for | License |
|---|---|---|
| [pedalboard](https://github.com/spotify/pedalboard) (Spotify, built on JUCE) | Effects and OGG encoding in `just sounds` | GPL-3.0 |
| [NumPy](https://numpy.org) | Sound synthesis in `just sounds` | BSD-3-Clause |
| [gdtoolkit](https://github.com/Scony/godot-gdscript-toolkit) | `gdformat` / `gdlint` | MIT |
| [uv](https://github.com/astral-sh/uv) | Python tooling | MIT or Apache-2.0 |
| [just](https://github.com/casey/just) | Task runner | CC0-1.0 |

The web prototype in `prototype/web/` loads [three.js](https://threejs.org) (MIT) from a CDN.
