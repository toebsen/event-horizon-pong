"""Render the game's sound effects to assets/audio/*.ogg (run via `just sounds`).

Every sound is designed here in code from sines, shaped noise, envelopes, filters and reverb,
so the repo only holds our own renders. Output is deterministic for a given SEED and library
versions. Loops (the organ bed and the hole hum) are built periodic: every partial completes a
whole number of cycles per loop, noise is synthesized in the frequency domain, and reverb is run
over several passes of the loop so its tail wraps into the start.
"""

from __future__ import annotations

from pathlib import Path

import numpy as np
from pedalboard import Chorus, HighpassFilter, Limiter, LowpassFilter, Pedalboard, Reverb
from pedalboard.io import AudioFile

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "audio"
SR = 44100
SEED = 7
BITRATE = "96 kbps"

rng = np.random.default_rng(SEED)


# --- building blocks -------------------------------------------------------------------------


def timeline(seconds: float) -> np.ndarray:
    return np.arange(int(round(seconds * SR))) / SR


def sweep(freq: np.ndarray) -> np.ndarray:
    """Sine whose instantaneous frequency follows `freq` (Hz per sample)."""
    return np.sin(2 * np.pi * np.cumsum(freq) / SR)


def envelope(t: np.ndarray, attack: float, decay60: float) -> np.ndarray:
    """Smooth attack, then exponential decay reaching -60 dB `decay60` s after the peak."""
    rise = np.clip(t / max(attack, 1e-4), 0.0, 1.0)
    rise = rise * rise * (3 - 2 * rise)
    fall = np.exp(-6.91 * np.clip(t - attack, 0.0, None) / decay60)
    return rise * fall


def swept(x: np.ndarray, plugin: LowpassFilter | HighpassFilter, cutoff: np.ndarray, block: int = 256) -> np.ndarray:
    """Runs a filter whose cutoff follows `cutoff` (Hz per sample), keeping filter state."""
    out = np.empty_like(x)
    for i in range(0, len(x), block):
        plugin.cutoff_frequency_hz = float(cutoff[i])
        out[i : i + block] = plugin.process(x[None, i : i + block], SR, reset=(i == 0))[0]
    return out


def periodic_noise(frames: int, lo: float, hi: float) -> np.ndarray:
    """Band-limited noise that loops seamlessly (random phases on an exact-period spectrum)."""
    bins = np.fft.rfftfreq(frames, 1 / SR)
    spectrum = np.exp(2j * np.pi * rng.random(len(bins)))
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
    with AudioFile(str(path), "w", SR, 1, quality=BITRATE) as f:
        f.write(x.astype(np.float32)[None, :])
    print(f"{path.relative_to(ROOT)}  {len(x) / SR:5.2f} s  {path.stat().st_size // 1024} KiB")


# --- sounds ----------------------------------------------------------------------------------


def organ_bed() -> np.ndarray:
    """Slow, wide organ chord in A (sus2 colour) that swells and breathes; a 16 s loop."""
    seconds = 16.0
    t = timeline(seconds)
    stops = [(1, 1.0), (2, 0.5), (3, 0.18), (4, 0.28), (6, 0.08), (8, 0.06)]  # 8', 4', 2 2/3', 2' …
    chord = [(55.0, 0.9), (110.0, 0.8), (164.81, 0.55), (220.0, 0.45), (246.94, 0.3), (329.63, 0.18)]
    x = np.zeros_like(t)
    for n, (note, level) in enumerate(chord):
        # Each note swells on its own whole-cycle LFO, so the chord slowly changes colour.
        lfo_cycles = 1 + n % 3
        swell = 0.6 + 0.4 * np.sin(2 * np.pi * lfo_cycles * t / seconds + n * 1.7)
        for harmonic, amp in stops:
            f = snap(note * harmonic, seconds)
            if f > 5000:
                continue
            x += level * amp * swell * np.sin(2 * np.pi * f * t + rng.random() * 6.28)
    x += 0.04 * periodic_noise(len(t), 60, 900)  # faint air in the pipes
    board = Pedalboard([
        Chorus(rate_hz=1 / seconds, depth=0.15, mix=0.3),
        LowpassFilter(2400),
        Reverb(room_size=0.95, damping=0.6, wet_level=0.55, dry_level=0.45, width=0.0),
    ])
    return loop_through(board, x)


def hole_hum() -> np.ndarray:
    """Soft, round tone for one black hole (pitched by mass in game); a 4 s loop at 110 Hz."""
    seconds = 4.0
    t = timeline(seconds)
    f = snap(110.0, seconds)
    x = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * 2 * f * t) + 0.1 * np.sin(2 * np.pi * 3 * f * t)
    x *= 0.8 + 0.2 * np.sin(2 * np.pi * t / seconds)  # one slow breath per loop
    x += 0.15 * periodic_noise(len(t), 40, 220)  # low gravitational rumble
    board = Pedalboard([LowpassFilter(900), Reverb(room_size=0.8, damping=0.7, wet_level=0.35, dry_level=0.7)])
    return loop_through(board, x)


def chirp() -> np.ndarray:
    """Inspiral: f ∝ (t_c - t)^(-3/8), amplitude ∝ f^(2/3), then a damped ringdown."""
    tc, f0, f_merge = 0.55, 55.0, 520.0
    t = timeline(tc)
    f = np.minimum(f0 * (1 - t / tc + 1e-4) ** (-3 / 8), f_merge)
    amp = (f / f_merge) ** (2 / 3)
    tr = timeline(0.5)
    # The ringdown continues the inspiral's phase at the merger frequency: no click.
    phase = 2 * np.pi * np.cumsum(np.concatenate([f, np.full(len(tr), f_merge)])) / SR
    level = np.concatenate([amp, np.exp(-tr / 0.07)])
    tone = level * (np.sin(phase) + 0.25 * np.sin(2 * phase))
    inspiral, ring = tone[: len(t)], tone[len(t) :]
    thump = 0.6 * envelope(tr, 0.004, 0.35) * sweep(np.linspace(90, 40, len(tr)))
    x = np.concatenate([inspiral, ring + thump])
    board = Pedalboard([LowpassFilter(3000), Reverb(room_size=0.75, damping=0.5, wet_level=0.35, dry_level=0.8)])
    return one_shot(x, board, tail=1.5)


def spit() -> np.ndarray:
    """A soft 'ptoo': plosive air puff, then a round tone that drops in pitch."""
    t = timeline(0.45)
    body = envelope(t, 0.008, 0.35) * sweep(260 * (70 / 260) ** np.clip(t / 0.2, 0, 1))
    body += 0.3 * envelope(t, 0.008, 0.25) * sweep(520 * (140 / 520) ** np.clip(t / 0.2, 0, 1))
    puff = envelope(t, 0.002, 0.06) * rng.standard_normal(len(t))
    puff = Pedalboard([HighpassFilter(500), LowpassFilter(2500)])(puff[None, :], SR)[0]
    board = Pedalboard([LowpassFilter(4000), Reverb(room_size=0.6, damping=0.6, wet_level=0.25, dry_level=0.85)])
    return one_shot(body + 0.5 * puff, board, tail=1.0)


def goal() -> np.ndarray:
    """Cinematic impact: sub drop, a low brass-like swell whose brightness closes, rumble."""
    t = timeline(3.0)
    sub = envelope(t, 0.005, 2.2) * sweep(70 * (30 / 70) ** np.clip(t / 1.2, 0, 1))
    # Additive saw on A1: partial k fades as the "filter" closes from 2.2 kHz to 180 Hz.
    cutoff = 180 + 2000 * np.exp(-t / 0.5)
    brass = np.zeros_like(t)
    for k in range(1, 30):
        fk = 55.0 * k
        brass += np.clip((cutoff - fk) / 300, 0, 1) * np.sin(2 * np.pi * fk * t + rng.random() * 6.28) / k
    brass *= envelope(t, 0.06, 2.8)
    rumble = swept(rng.standard_normal(len(t)) * envelope(t, 0.003, 1.2), LowpassFilter(800), 60 + 900 * np.exp(-t / 0.2))
    x = sub + 0.45 * brass + 0.6 * rumble
    board = Pedalboard([Reverb(room_size=0.9, damping=0.55, wet_level=0.4, dry_level=0.8), Limiter(-3)])
    return one_shot(x, board, tail=2.5)


def whoosh() -> np.ndarray:
    """Gravitational-wave pass: dark noise band sweeping down, swelling in and out."""
    t = timeline(1.0)
    noise = rng.standard_normal(len(t)) * envelope(t, 0.3, 1.2)
    centre = 1400 * (180 / 1400) ** t
    x = swept(swept(noise, LowpassFilter(1000), centre * 1.6), HighpassFilter(500), centre * 0.6)
    board = Pedalboard([Reverb(room_size=0.85, damping=0.6, wet_level=0.4, dry_level=0.7)])
    return one_shot(x, board, tail=1.5)


def main() -> None:
    save("organ_bed", organ_bed())
    save("hole_hum", hole_hum())
    save("chirp", chirp())
    save("spit", spit())
    save("goal", goal())
    save("whoosh", whoosh())


if __name__ == "__main__":
    main()
