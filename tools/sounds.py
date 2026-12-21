"""Render the game's sound effects to assets/audio/*.ogg (run via `just sounds`).

Every sound is designed here in code from sines, shaped noise, envelopes, filters and reverb,
so the repo only holds our own renders. Output is deterministic for a given SEED and library
versions, and each sound has its own seeded generator. Loops (the match score, the menu theme and
the hole hum) are built periodic: the hum's partials complete a whole number of cycles per loop and noise is synthesized in the frequency domain. Both
pieces are tables of notes rendered with modulo wrap (render_piece), so note tails cross the loop
end into its start, each drawing from its own seeded rng. Reverb is run over several passes of
every loop so its tail wraps into the start.
"""

from __future__ import annotations

from collections.abc import Callable
from functools import cache
from pathlib import Path
from typing import NamedTuple

import numpy as np
from pedalboard import Chorus, HighpassFilter, Limiter, LowpassFilter, Pedalboard, Plugin, Reverb
from pedalboard.io import AudioFile

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "audio"
SR = 44100
SEED = 7
BITRATE = "96 kbps"

# Each sound draws from its own generator, so editing one never shifts another's noise.
# SEED + 1 and + 2 are the match score and the menu theme (render_piece reseeds music_rng).
HUM_SEED, CHIRP_SEED, SPIT_SEED, GOAL_SEED, WHOOSH_SEED = (SEED + k for k in range(10, 15))
music_rng = np.random.default_rng(SEED + 1)  # the note voices; render_piece reseeds it per piece


# --- building blocks -------------------------------------------------------------------------


def timeline(seconds: float) -> np.ndarray:
    return np.arange(round(seconds * SR)) / SR


def sweep(freq: np.ndarray) -> np.ndarray:
    """Sine whose instantaneous frequency follows `freq` (Hz per sample)."""
    return np.sin(2 * np.pi * np.cumsum(freq) / SR)


def envelope(t: np.ndarray, attack: float, decay60: float) -> np.ndarray:
    """Smooth attack, then exponential decay reaching -60 dB `decay60` s after the peak."""
    rise = np.clip(t / max(attack, 1e-4), 0.0, 1.0)
    rise = rise * rise * (3 - 2 * rise)
    fall = np.exp(-6.91 * np.clip(t - attack, 0.0, None) / decay60)
    return rise * fall


def swept(
    x: np.ndarray, plugin: LowpassFilter | HighpassFilter, cutoff: np.ndarray, block: int = 256
) -> np.ndarray:
    """Runs a filter whose cutoff follows `cutoff` (Hz per sample), keeping filter state."""
    out = np.empty_like(x)
    for i in range(0, len(x), block):
        plugin.cutoff_frequency_hz = float(cutoff[i])
        out[i : i + block] = plugin.process(x[None, i : i + block], SR, reset=(i == 0))[0]
    return out


def periodic_noise(gen: np.random.Generator, frames: int, lo: float, hi: float) -> np.ndarray:
    """Band-limited noise that loops seamlessly (random phases on an exact-period spectrum)."""
    bins = np.fft.rfftfreq(frames, 1 / SR)
    spectrum = np.exp(2j * np.pi * gen.random(len(bins)))
    spectrum[(bins < lo) | (bins > hi)] = 0
    x = np.fft.irfft(spectrum, frames)
    return x / np.max(np.abs(x))


def loop_through(board: Pedalboard, dry: np.ndarray, passes: int = 3) -> np.ndarray:
    """Processes a loop `passes` times in a row and keeps the last, so reverb tails wrap around."""
    wet = board(np.tile(dry, passes)[None, :], SR)[0]
    return wet[-len(dry) :]


def one_shot(dry: np.ndarray, board: Pedalboard, tail: float) -> np.ndarray:
    """Adds `tail` seconds for the reverb, then trims trailing silence and fades the last 20 ms."""
    x = board(np.concatenate([dry, np.zeros(int(tail * SR))])[None, :], SR)[0]
    loud = np.nonzero(np.abs(x) > 10 ** (-66 / 20) * np.max(np.abs(x)))[0]
    x = x[: loud[-1] + 1]
    fade = min(len(x), int(0.02 * SR))
    x[-fade:] *= np.linspace(1, 0, fade)
    return x


def snap(freq: float, seconds: float) -> float:
    """Nearest frequency that completes a whole number of cycles in `seconds`."""
    return max(1.0, round(freq * seconds)) / seconds


def save(name: str, x: np.ndarray, peak_db: float = -1.0) -> None:
    x = x * (10 ** (peak_db / 20) / np.max(np.abs(x)))
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{name}.ogg"
    # pedalboard's stub declares AudioFile.__new__ as an overloaded classmethod, which ty cannot match.
    with AudioFile(str(path), "w", SR, 1, quality=BITRATE) as f:  # ty: ignore[no-matching-overload, invalid-context-manager]
        f.write(x.astype(np.float32)[None, :])
    print(f"{path.relative_to(ROOT)}  {len(x) / SR:5.2f} s  {path.stat().st_size // 1024} KiB")


# --- sounds ----------------------------------------------------------------------------------


# --- the score -------------------------------------------------------------------------------
# A 96 s loop at 60 BPM (1 beat = 1 s): three 32-beat phrases, a chord change every 8 beats.
# The score is a table of Notes; each voice renders one note with its own release tail, and
# render_score() writes the notes into a loop buffer with modulo wrap so tails cross the seam.

BEAT = 1.0  # seconds per beat
PHRASE = 32  # beats
LOOP_BEATS = 3 * PHRASE


class Note(NamedTuple):
    beat: float  # start, in beats from the loop start
    beats: float  # held length in beats (the voice adds its own release)
    midi: int  # ignored by unpitched voices
    voice: str
    vel: float


def hz(midi: int) -> float:
    return 440.0 * 2 ** ((midi - 69) / 12)


def gate(t: np.ndarray, seconds: float, attack: float, release: float) -> np.ndarray:
    """Smooth rise over `attack`, held until `seconds`, then an exponential release (-60 dB in `release`)."""
    rise = np.clip(t / attack, 0.0, 1.0)
    return rise * rise * (3 - 2 * rise) * np.exp(-6.91 * np.clip(t - seconds, 0.0, None) / release)


def phase() -> float:
    return 2 * np.pi * music_rng.random()


def organ_pad(stops: list[tuple[float, float]]) -> Callable[[float, float, float], np.ndarray]:
    def voice(freq: float, seconds: float, vel: float) -> np.ndarray:
        t = timeline(seconds + 3.0)
        x = sum(a * np.sin(2 * np.pi * freq * h * t + phase()) for h, a in stops if freq * h < 5000)
        return vel * gate(t, seconds, 2.0, 2.5) * x

    return voice


def sub_pedal(freq: float, seconds: float, vel: float) -> np.ndarray:
    """Phase-coherent sine: neighbouring pedal notes crossfade over 1 s with no dip."""
    t = timeline(seconds + 1.0)
    rise = np.clip(t, 0.0, 1.0)
    fall = np.clip(t - seconds, 0.0, 1.0)
    smooth = lambda u: u * u * (3 - 2 * u)
    tone = np.sin(2 * np.pi * freq * t) + 0.3 * np.sin(4 * np.pi * freq * t)
    return vel * smooth(rise) * (1 - smooth(fall)) * tone


def piano(freq: float, seconds: float, vel: float) -> np.ndarray:
    """Decaying partials with a slight inharmonic stretch, plus a short hammer thump."""
    t = timeline(seconds + 1.2)
    k = np.arange(1, 13)[:, None]
    fk = freq * k * np.sqrt(1 + 0.0006 * k**2)
    decay = 7.0 / (1 + 0.45 * (k - 1)) * (220.0 / freq) ** 0.3
    phases = 2 * np.pi * music_rng.random((len(k), 1))
    partials = (k**-1.15) * np.exp(-6.91 * t / decay) * np.sin(2 * np.pi * fk * t + phases) * (fk < 9000)
    x = partials.sum(axis=0) * gate(t, seconds, 0.004, 0.5)
    hammer = envelope(t, 0.001, 0.025) * music_rng.standard_normal(len(t))
    hammer = Pedalboard([LowpassFilter(2500)])(hammer[None, :], SR)[0]
    return vel * (x + 0.08 * hammer)


def organ_flute(freq: float, seconds: float, vel: float) -> np.ndarray:
    """8' + 4' flute stops, soft attack: the pulsing ostinato."""
    t = timeline(seconds + 0.4)
    x = (
        np.sin(2 * np.pi * freq * t)
        + 0.45 * np.sin(4 * np.pi * freq * t)
        + 0.08 * np.sin(6 * np.pi * freq * t)
    )
    return vel * gate(t, seconds, 0.03, 0.15) * x


def strings(freq: float, seconds: float, vel: float) -> np.ndarray:
    """Detuned saw-ish additive voices with a slow attack and a gentle, late vibrato."""
    t = timeline(seconds + 2.5)
    vibrato = 1 + 0.003 * np.clip((t - 1.2) / 1.5, 0.0, 1.0) * np.sin(2 * np.pi * 5.1 * t + phase())
    x = np.zeros_like(t)
    for cents in (-9, -3, 3, 9):
        ph = 2 * np.pi * np.cumsum(freq * 2 ** (cents / 1200) * vibrato) / SR + phase()
        x += sum(np.sin(h * ph) * h**-1.1 for h in range(1, 9) if freq * h < 9000)
    return vel * gate(t, seconds, 1.6, 2.2) * x / 4


def brass_swell(freq: float, seconds: float, vel: float) -> np.ndarray:
    """Low brass: additive saw whose brightness opens, then closes (a gentle goal())."""
    t = timeline(seconds + 2.0)
    bump = (t / 1.2) * np.exp(1 - t / 1.2)
    cutoff = 200 + 1300 * bump
    x = np.zeros_like(t)
    for h in range(1, 25):
        x += np.clip((cutoff - freq * h) / 300, 0, 1) * np.sin(2 * np.pi * freq * h * t + phase()) / h
    return vel * gate(t, seconds, 1.3, 2.0) * x


def bell(freq: float, seconds: float, vel: float) -> np.ndarray:
    """High glass/celesta bell: sine partials at inharmonic ratios, long decay."""
    t = timeline(seconds + 4.0)
    x = np.zeros_like(t)
    for ratio, amp, decay in ((1.0, 1.0, 5.0), (2.76, 0.45, 3.0), (5.4, 0.2, 1.8), (8.93, 0.08, 1.0)):
        if freq * ratio < 12000:
            x += amp * envelope(t, 0.002, decay) * np.sin(2 * np.pi * freq * ratio * t + phase())
    return vel * x


@cache
def _tick_wave() -> np.ndarray:
    t = timeline(0.05)
    click = envelope(t, 0.0005, 0.02) * music_rng.standard_normal(len(t))
    click += 0.6 * envelope(t, 0.0005, 0.03) * np.sin(2 * np.pi * 1900 * t)
    return Pedalboard([HighpassFilter(1200), LowpassFilter(4500)])(click[None, :], SR)[0]


def tick(freq: float, seconds: float, vel: float) -> np.ndarray:
    """Unpitched clock tick (pitch is ignored)."""
    return vel * _tick_wave()


def wave(freq: float, seconds: float, vel: float) -> np.ndarray:
    """Unpitched distant wave: low-passed noise whose brightness and loudness rise and fall over `seconds`."""
    t = timeline(seconds)
    u = np.clip(t / seconds, 0.0, 1.0)
    env = np.sin(np.pi * u**1.16) ** 2  # cresting a little past the middle, like a wave arriving
    cutoff = 140 + 1300 * env
    x = swept(music_rng.standard_normal(len(t)), LowpassFilter(1000), cutoff)
    return vel * env * x / np.sqrt(cutoff / 500)


def cello(freq: float, seconds: float, vel: float) -> np.ndarray:
    """Low bowed string for the pulse: soft attack, a few saw harmonics, a short release."""
    t = timeline(seconds + 0.6)
    x = sum(np.sin(2 * np.pi * freq * h * t + phase()) * h**-1.3 for h in range(1, 9))
    return vel * gate(t, seconds, 0.12, 0.5) * x


def drone(freq: float, seconds: float, vel: float) -> np.ndarray:
    """Pedal tone snapped to whole cycles over the note, so a loop-long note joins its own tail."""
    return sub_pedal(snap(freq, seconds), seconds, vel)


ORGAN = [(1, 1.0), (2, 0.5), (3, 0.18), (4, 0.28), (6, 0.08), (8, 0.06)]  # 8', 4', 2 2/3', 2' ...
ORGAN_FULL = [(0.5, 0.5), *ORGAN, (5, 0.05), (10, 0.04), (12, 0.03)]  # adds a 16' and mixtures

VOICES: dict[str, Callable[[float, float, float], np.ndarray]] = {
    "pad": organ_pad(ORGAN),
    "pad_full": organ_pad(ORGAN_FULL),
    "sub": sub_pedal,
    "piano": piano,
    "ostinato": organ_flute,
    "strings": strings,
    "brass": brass_swell,
    "bell": bell,
    "tick": tick,
    "wave": wave,
    "cello": cello,
    "drone": drone,
}
# (level, effects that run on the voice alone before the shared reverb). `dry` voices skip it.
ORGAN_SOFT = [Chorus(rate_hz=1 / 96, depth=0.15, mix=0.3), LowpassFilter(2400)]
MIX: dict[str, tuple[float, list]] = {
    "pad": (0.11, ORGAN_SOFT),
    "pad_full": (0.08, ORGAN_SOFT),
    "sub": (0.14, []),
    "piano": (1.0, [LowpassFilter(5000)]),
    "ostinato": (0.2, [LowpassFilter(2200)]),
    "strings": (0.8, [LowpassFilter(3200)]),
    "brass": (0.5, [LowpassFilter(1500)]),
    "bell": (0.6, []),
    "tick": (1.0, []),
}
DRY_VOICES = {"tick"}


def chord_notes(beat: float, beats: float, midis: list[int], voice: str, vel: float) -> list[Note]:
    return [Note(beat, beats, m, voice, vel) for m in midis]


def melody(start: float, rows: list[tuple[float, float, int]], voice: str, vel: float) -> list[Note]:
    return [Note(start + b, length, m, voice, vel) for b, length, m in rows]


def fade_out(beat: float, start: float, end: float) -> float:
    """1 before `start`, linear to 0 at `end` (beats): the breath before the loop restarts."""
    return float(np.clip((end - beat) / (end - start), 0.0, 1.0))


def ostinato(
    start: float,
    chords: list[tuple[float, list[int]]],
    step: float,
    top: int,
    fade: tuple[float, float] | None = None,
) -> list[Note]:
    """Arpeggio over each chord's triad (three octaves), bouncing up to tone `top` and back down.

    `chords` is (beats, triad); the pulse is accented on every beat.
    """
    notes, beat = [], start
    for beats, triad in chords:
        tones = [triad[i % 3] + 12 * (i // 3) for i in range(top + 1)]
        for i in range(round(beats / step)):
            m = i % (2 * top)
            at = beat + i * step
            vel = (1.0 if at % 1 == 0 else 0.65) * (fade_out(at, *fade) if fade else 1.0)
            notes.append(Note(at, step, tones[m if m <= top else 2 * top - m], "ostinato", vel))
        beat += beats
    return notes


def ticks(start: float, per_beat: int, fade: tuple[float, float] | None = None) -> list[Note]:
    out = []
    for i in range(PHRASE * per_beat):
        at = start + i / per_beat
        out.append(
            Note(at, 0.05, 0, "tick", (1.0 if at % 1 == 0 else 0.6) * (fade_out(at, *fade) if fade else 1.0))
        )
    return out


def build_score() -> list[Note]:
    notes = [Note(PHRASE * p, PHRASE, 33, "sub", 0.9) for p in range(3)]  # A1, 55 Hz: the tonal centre

    # Phrase 1 "Dust": Am(add9) | Fmaj7 | C | Em. Soft pad, piano melody, glass accents.
    p1 = [[45, 52, 57, 59, 60, 64], [41, 48, 53, 57, 60, 64], [48, 55, 60, 64, 67], [47, 52, 59, 64, 67]]
    for i, chord in enumerate(p1):
        notes += chord_notes(8 * i, 8, chord, "pad", 0.55)
    notes += melody(
        0,
        [
            (0, 3, 76),
            (3, 1, 74),
            (4, 2, 72),
            (6, 2, 71),
            (8, 4, 69),
            (12, 2, 72),
            (14, 2, 76),
            (16, 3, 67),
            (19, 1, 72),
            (20, 4, 76),
            (24, 2, 74),
            (26, 2, 71),
            (28, 4, 67),
        ],
        "piano",
        0.8,
    )
    notes += melody(0, [(2, 4, 88), (11, 4, 93), (18, 4, 91), (27, 4, 88)], "bell", 0.7)

    # Phrase 2 "Docking": Am | F | Dm | Esus4 -> E. Ostinato in 8ths, a tick per beat, strings and piano echoes.
    o = PHRASE
    p2 = [
        (0, 8, [45, 52, 57, 60, 64]),
        (8, 8, [41, 48, 53, 57, 60]),
        (16, 8, [50, 57, 62, 65]),
        (24, 4, [40, 47, 52, 57, 59]),
        (28, 4, [40, 47, 52, 56, 59]),
    ]
    for b, beats, chord in p2:
        notes += chord_notes(o + b, beats, chord, "pad", 0.6)
    notes += ostinato(
        o,
        [(8, [57, 60, 64]), (8, [53, 57, 60]), (8, [50, 53, 57]), (4, [52, 57, 59]), (4, [52, 56, 59])],
        0.5,
        4,
    )
    notes += ticks(o, 1)
    notes += melody(
        o,
        [(0, 6, 69), (6, 2, 71), (8, 8, 72), (16, 4, 74), (20, 4, 77), (24, 4, 76), (28, 4, 68)],
        "strings",
        0.85,
    )
    notes += melody(o, [(2, 4, 88), (10, 4, 84), (18, 4, 81), (26, 4, 83)], "piano", 0.55)

    # Phrase 3 "Horizon": F | G | Am | Esus4. 16th ostinato, two ticks a beat, brass swell, strings climb.
    o = 2 * PHRASE
    fade = (o + 28, o + 32)
    p3 = [
        [41, 48, 53, 57, 60, 65],
        [43, 50, 55, 59, 62, 67],
        [45, 52, 57, 60, 64, 69],
        [40, 47, 52, 57, 59, 64],
    ]
    for i, chord in enumerate(p3):
        notes += chord_notes(o + 8 * i, 8, chord, "pad_full", 0.7)
    notes += ostinato(
        o, [(8, [53, 57, 60]), (8, [55, 59, 62]), (8, [57, 60, 64]), (8, [52, 57, 59])], 0.25, 5, fade
    )
    notes += ticks(o, 2, fade)
    notes.append(Note(o, 6, 41, "brass", 0.7))
    notes += melody(
        o,
        [
            (0, 4, 81),
            (4, 2, 79),
            (6, 2, 77),
            (8, 4, 79),
            (12, 4, 74),
            (16, 4, 76),
            (20, 2, 81),
            (22, 2, 83),
            (24, 4, 84),
            (28, 4, 83),
        ],
        "strings",
        0.9,
    )
    return notes


def add_wrapped(buf: np.ndarray, start: int, x: np.ndarray) -> None:
    """Adds `x` at `start`; whatever runs past the end wraps to the beginning."""
    head = min(len(x), len(buf) - start)
    buf[start : start + head] += x[:head]
    buf[: len(x) - head] += x[head:]


def render_score(notes: list[Note], seconds: float, beat: float) -> np.ndarray:
    """Writes the notes into a loop buffer of `seconds`, `beat` seconds per beat."""
    buf = np.zeros(round(seconds * SR))
    for n in notes:
        x = VOICES[n.voice](hz(n.midi), n.beats * beat, n.vel)
        add_wrapped(buf, round(n.beat * beat * SR) % len(buf), x)
    return buf


HALL: list[Plugin] = [
    HighpassFilter(30),
    Reverb(room_size=0.95, damping=0.55, wet_level=0.5, dry_level=0.55, width=0.0),
]


def render_piece(
    notes: list[Note],
    beats: float,
    beat: float,
    mix: dict[str, tuple[float, list]],
    dry_voices: set[str],
    seed: int,
) -> np.ndarray:
    """Renders a looping note table: each voice alone, its fx, then the wet voices through a shared hall.

    The note voices draw from a fresh stream seeded with `seed`, so a piece never depends on what
    was rendered before it.
    """
    global music_rng
    seconds = beats * beat
    music_rng = np.random.default_rng(seed)
    _tick_wave.cache_clear()
    wet, dry = np.zeros(round(seconds * SR)), np.zeros(round(seconds * SR))
    for voice, (level, fx) in mix.items():
        x = render_score([n for n in notes if n.voice == voice], seconds, beat)
        if fx:
            x = loop_through(Pedalboard(fx), x, passes=2)
        (dry if voice in dry_voices else wet)[:] += level * x
    return loop_through(Pedalboard(HALL), wet) + dry


def music() -> np.ndarray:
    """The match score: a 96 s loop in A minor (three 32 s phrases), pipe organ, ostinato, piano, strings."""
    return render_piece(build_score(), LOOP_BEATS, BEAT, MIX, DRY_VOICES, SEED + 1)


# --- the menu theme --------------------------------------------------------------------------
# 64 beats at 50 BPM (1.2 s a beat) = 76.8 s, four 16-beat sections. A clock ticks on every beat
# and never stops: it is the protagonist. Physics: the tick is a distant clock; near a black hole
# one of our ticks costs much more time far away (gravitational time dilation).

MENU_BEAT = 1.2
MENU_BEATS = 64
MENU_SEED = SEED + 2
MENU_ORGAN = [Chorus(rate_hz=1 / (MENU_BEATS * MENU_BEAT), depth=0.15, mix=0.3), LowpassFilter(2400)]
MENU_MIX: dict[str, tuple[float, list]] = {
    "drone": (0.12, []),
    "pad": (0.12, MENU_ORGAN),
    "pad_full": (0.1, MENU_ORGAN),
    "cello": (0.5, [LowpassFilter(1800)]),
    "strings": (0.8, [LowpassFilter(3200)]),
    "brass": (0.5, [LowpassFilter(1500)]),
    "wave": (0.55, []),
    "tick": (1.6, []),
}


def pulse(start: float, chords: list[tuple[int, int]], vel: float) -> list[Note]:
    """Cello eighths alternating each chord's root and fifth/octave; one chord every 4 beats."""
    notes = []
    for i, (root, top) in enumerate(chords):
        for j in range(8):
            notes.append(
                Note(
                    start + 4 * i + 0.5 * j,
                    0.5,
                    top if j % 2 else root,
                    "cello",
                    vel * (1.0 if j % 4 == 0 else 0.75),
                )
            )
    return notes


def build_menu_score() -> list[Note]:
    notes = [Note(b, 0.05, 0, "tick", 1.0 if b % 2 == 0 else 0.85) for b in range(MENU_BEATS)]
    notes += [Note(0, MENU_BEATS, 33, "drone", 0.9), Note(0, MENU_BEATS, 40, "drone", 0.5)]

    # 1 "Arrival" (0-16): ticks, the drone and two distant waves.
    notes += [Note(4, 7, 0, "wave", 0.55), Note(12, 7, 0, "wave", 0.7)]

    # 2 "Tide" (16-32): the cello pulse and organ on Am | Am/G | Fmaj7 | Dm(add9).
    for i, chord in enumerate(
        [[45, 52, 57, 60, 64], [43, 52, 57, 60, 64], [41, 48, 52, 57, 64], [38, 50, 57, 62, 64, 65]]
    ):
        notes += chord_notes(16 + 4 * i, 4, chord, "pad", 0.6)
    notes += pulse(16, [(45, 52), (43, 50), (41, 48), (38, 45)], 0.8)
    notes.append(Note(28, 6, 0, "wave", 0.6))

    # 3 "The wave" (32-48): full organ on Am(add9) | C | Dm | F, the strings climb A-B-C-D-E-F to the
    # crest at beat 44, a big wave crests with them and a brass swell opens just before.
    for i, chord in enumerate(
        [
            [33, 45, 52, 57, 59, 64],
            [36, 48, 55, 60, 64, 67],
            [38, 50, 57, 62, 65, 69],
            [41, 48, 57, 60, 65, 69],
        ]
    ):
        notes += chord_notes(32 + 4 * i, 4, chord, "pad_full", 0.8)
    notes += pulse(32, [(45, 52), (48, 55), (50, 57), (41, 48)], 0.9)
    notes += melody(
        32,
        [(0, 3, 69), (3, 1, 71), (4, 3, 72), (7, 1, 74), (8, 4, 76), (12, 3, 77), (15, 1, 76)],
        "strings",
        0.95,
    )
    notes.append(Note(36.3, 14, 0, "wave", 1.0))
    notes.append(Note(41, 6, 41, "brass", 0.8))

    # 4 "Receding" (48-64): the layers drop out one by one, leaving ticks and drone.
    notes += chord_notes(48, 6, [45, 52, 57, 59, 64], "pad", 0.55)
    notes += melody(48, [(0, 4, 69)], "strings", 0.6)
    notes += pulse(48, [(45, 52)], 0.5)
    notes.append(Note(56, 7, 0, "wave", 0.6))
    return notes


def menu_theme() -> np.ndarray:
    """The menu theme: a 76.8 s loop in A minor, a steady clock tick under a slow build and swell."""
    return render_piece(build_menu_score(), MENU_BEATS, MENU_BEAT, MENU_MIX, DRY_VOICES, MENU_SEED)


def hole_hum() -> np.ndarray:
    """A black hole's ringdown, soft, for one hole (pitched by mass in game): a 4 s loop at 110 Hz (A2).

    Layers: the fundamental with a few harmonics and a sub; two slow beat pairs (a spinning, flickering
    orbit), quasi-normal overtones that sit far below the fundamental, a breath, a faint accretion-disk
    shimmer whose brightness flutters once an orbit and a low rumble. Every partial completes a whole
    number of cycles and the noise is periodic, so the loop is seamless.
    """
    seconds = 4.0
    gen = np.random.default_rng(HUM_SEED)
    t = timeline(seconds)
    f = snap(110.0, seconds)

    def tone(freq: float, amp: float = 1.0) -> np.ndarray:
        return amp * np.sin(2 * np.pi * snap(freq, seconds) * t + 2 * np.pi * gen.random())

    x = tone(f) + 0.35 * tone(2 * f) + 0.1 * tone(3 * f) + 0.3 * tone(f / 2)
    x += 0.35 * tone(f + 0.5) + 0.12 * tone(2 * f + 0.75)  # slow beats: a spinning orbit
    x += 0.025 * (
        tone(2.76 * f) + tone(5.4 * f + 0.25) * 0.6
    )  # faint quasi-normal overtones, far below the pitch
    x *= 0.8 + 0.2 * np.sin(2 * np.pi * t / seconds)  # one slow breath per loop
    x += 0.15 * periodic_noise(gen, len(t), 40, 220)  # low gravitational rumble
    flutter = 0.6 + 0.4 * np.sin(2 * np.pi * 2 * t / seconds + 2 * np.pi * gen.random())
    x += 0.05 * flutter * periodic_noise(gen, len(t), 1500, 5500)  # accretion-disk hiss
    board = Pedalboard(
        [LowpassFilter(2800), Reverb(room_size=0.85, damping=0.65, wet_level=0.4, dry_level=0.65, width=1.0)]
    )
    return loop_through(board, x)


def chirp() -> np.ndarray:
    """Capture: an inspiral and a layered ringdown.

    The inspiral follows f ∝ (t_c - t)^(-3/8) with amplitude ∝ f^(2/3). Each partial (a sub an octave
    down, the tone, two harmonics and an inharmonic quasi-normal overtone) keeps the inspiral's phase
    into the ringdown, so there is no click, and higher modes die faster. The merger adds a thump and a
    filtered noise bloom, and a shimmering glassy tail rings out through a big hall.
    """
    gen = np.random.default_rng(CHIRP_SEED)
    tc, f0, f_merge = 0.55, 55.0, 520.0
    t = timeline(tc)
    f = np.minimum(f0 * (1 - t / tc + 1e-4) ** (-3 / 8), f_merge)
    amp = (f / f_merge) ** (2 / 3)
    tr = timeline(0.6)
    # The ringdown continues the inspiral's phase at the merger frequency: no click.
    phase = 2 * np.pi * np.cumsum(np.concatenate([f, np.full(len(tr), f_merge)])) / SR
    modes = (
        (0.5, 0.45, 0.2),
        (1.0, 1.0, 0.1),
        (2.0, 0.3, 0.06),
        (3.0, 0.12, 0.04),
        (1.53, 0.1, 0.05),
    )  # ratio, amp, decay
    tone = np.zeros(len(t) + len(tr))
    for ratio, a, tau in modes:
        level = np.concatenate([amp, np.exp(-tr / tau)])
        tone += a * level * np.sin(ratio * phase)
    inspiral, ring = tone[: len(t)], tone[len(t) :]
    thump = 0.6 * envelope(tr, 0.004, 0.4) * sweep(np.linspace(90, 38, len(tr)))
    bloom = swept(
        gen.standard_normal(len(tr)) * envelope(tr, 0.01, 0.3),
        LowpassFilter(1000),
        3000 * np.exp(-tr / 0.1) + 200,
    )
    glass = sum(
        a
        * envelope(tr, 0.01, d)
        * (1 + 0.4 * np.sin(2 * np.pi * lfo * tr + gen.random() * 6.28))
        * np.sin(2 * np.pi * fr * tr + gen.random() * 6.28)
        for fr, a, d, lfo in ((1040.0, 0.05, 0.9, 5.0), (1560.0, 0.035, 0.7, 6.5), (2650.0, 0.02, 0.5, 8.0))
    )
    x = np.concatenate([inspiral, ring + thump + 0.08 * bloom + glass])
    board = Pedalboard(
        [
            HighpassFilter(30),
            LowpassFilter(4000),
            Reverb(room_size=0.85, damping=0.45, wet_level=0.42, dry_level=0.75),
        ]
    )
    return one_shot(x, board, tail=1.5)


def spit() -> np.ndarray:
    """A black hole spitting the comet out of its jet: a soft 'ptoo' with a punch.

    A bright noise burst sweeps down (the jet), a round body tone falls in pitch (the comet leaving the
    well), a small sub kick gives it weight, and a few glints sparkle in the tail.
    """
    gen = np.random.default_rng(SPIT_SEED)
    t = timeline(0.45)
    body = envelope(t, 0.008, 0.35) * sweep(260 * (70 / 260) ** np.clip(t / 0.2, 0, 1))
    body += 0.3 * envelope(t, 0.008, 0.25) * sweep(520 * (140 / 520) ** np.clip(t / 0.2, 0, 1))
    puff = envelope(t, 0.002, 0.06) * gen.standard_normal(len(t))
    puff = Pedalboard([HighpassFilter(500), LowpassFilter(2500)])(puff[None, :], SR)[0]
    jet = envelope(t, 0.004, 0.14) * gen.standard_normal(len(t))
    centre = 7000 * (1500 / 7000) ** np.clip(t / 0.18, 0, 1)
    jet = swept(swept(jet, LowpassFilter(1000), centre * 1.5), HighpassFilter(500), centre * 0.6)
    kick = envelope(t, 0.003, 0.16) * sweep(90 * (34 / 90) ** np.clip(t / 0.1, 0, 1))
    sparkle = np.zeros_like(t)
    for _ in range(5):
        at = 0.04 + 0.2 * gen.random()
        freq = 3000 + 4000 * gen.random()
        sparkle += (
            gen.uniform(0.3, 1.0)
            * envelope(np.clip(t - at, 0, None), 0.002, 0.12)
            * (t >= at)
            * np.sin(2 * np.pi * freq * t)
        )
    x = body + 0.5 * puff + 0.35 * jet + 0.6 * kick + 0.05 * sparkle
    board = Pedalboard(
        [LowpassFilter(6000), Reverb(room_size=0.7, damping=0.5, wet_level=0.3, dry_level=0.8)]
    )
    return one_shot(x, board, tail=1.0)


def goal() -> np.ndarray:
    """Cinematic impact: sub drop, a low brass-like swell whose brightness closes, rumble."""
    gen = np.random.default_rng(GOAL_SEED)
    t = timeline(3.0)
    sub = envelope(t, 0.005, 2.2) * sweep(70 * (30 / 70) ** np.clip(t / 1.2, 0, 1))
    # Additive saw on A1: partial k fades as the "filter" closes from 2.2 kHz to 180 Hz.
    cutoff = 180 + 2000 * np.exp(-t / 0.5)
    brass = np.zeros_like(t)
    for k in range(1, 30):
        fk = 55.0 * k
        brass += np.clip((cutoff - fk) / 300, 0, 1) * np.sin(2 * np.pi * fk * t + gen.random() * 6.28) / k
    brass *= envelope(t, 0.06, 2.8)
    rumble = swept(
        gen.standard_normal(len(t)) * envelope(t, 0.003, 1.2), LowpassFilter(800), 60 + 900 * np.exp(-t / 0.2)
    )
    x = sub + 0.45 * brass + 0.6 * rumble
    board = Pedalboard([Reverb(room_size=0.9, damping=0.55, wet_level=0.4, dry_level=0.8), Limiter(-3)])
    return one_shot(x, board, tail=2.5)


def whoosh() -> np.ndarray:
    """Gravitational-wave pass: a dark noise band sweeping down under a swept low tone.

    The + polarization alternately stretches and squeezes space, so two tones (a fifth apart) are
    amplitude-modulated in antiphase at the passing wave's frequency, under the swell.
    """
    gen = np.random.default_rng(WHOOSH_SEED)
    t = timeline(1.0)
    swell = envelope(t, 0.3, 1.2)
    noise = gen.standard_normal(len(t)) * swell
    centre = 1400 * (180 / 1400) ** t
    x = swept(swept(noise, LowpassFilter(1000), centre * 1.6), HighpassFilter(500), centre * 0.6)
    wobble = np.sin(2 * np.pi * np.cumsum(9 - 4 * t) / SR)  # the wave's own frequency falls as it passes
    low = sweep(190 * (75 / 190) ** t)
    fifth = sweep(285 * (112 / 285) ** t)
    tonal = swell * ((1 + 0.5 * wobble) * low + 0.5 * (1 - 0.5 * wobble) * fifth)
    shimmer = swell * (1 + 0.6 * wobble) * swept(gen.standard_normal(len(t)), LowpassFilter(1000), centre * 3)
    x = x + 0.45 * tonal + 0.12 * shimmer
    board = Pedalboard([Reverb(room_size=0.88, damping=0.55, wet_level=0.42, dry_level=0.7)])
    return one_shot(x, board, tail=1.5)


def main() -> None:
    save("music", music())
    save("menu_theme", menu_theme())
    save("hole_hum", hole_hum())
    save("chirp", chirp())
    save("spit", spit())
    save("goal", goal())
    save("whoosh", whoosh())


if __name__ == "__main__":
    main()
