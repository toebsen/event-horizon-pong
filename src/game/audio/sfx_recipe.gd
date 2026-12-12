class_name SfxRecipe
extends Resource
## One synthesized sound described as data: an oscillator with an exponential
## frequency sweep, an attack/release envelope and an optional noise component.
## `Synth` turns a recipe into samples. Looped recipes (drones) are a soft pad instead:
## sine partials of `freq_start`, a detuned second voice and a slow swell, every part
## rounded to whole cycles of the loop so it repeats without a click.

enum Wave { SINE, TRIANGLE, SAW, SQUARE }

@export var wave: Wave = Wave.SINE
@export var freq_start: float = 440.0
@export var freq_end: float = 440.0
@export var duration: float = 0.3
@export var attack: float = 0.005
@export var release: float = 0.05
## Peak amplitude after normalisation (0..1).
@export_range(0.0, 1.0) var gain: float = 0.8
## 0 = pure tone, 1 = pure noise. Noise is low-passed at the sweep frequency.
@export_range(0.0, 1.0) var noise_mix: float = 0.0
## Loops seamlessly; wave, noise, sweep and envelope are ignored.
@export var loop: bool = false

@export_group("Loop pad")
## Relative amplitudes of the sine partials 1·f, 2·f, 3·f, …
@export var harmonics: PackedFloat32Array = PackedFloat32Array([1.0])
## A second voice this many Hz higher; the slow beat between them makes a gentle chorus.
@export var detune_hz: float = 0.0
## How far the volume dips once per loop (0 = steady, 1 = to silence).
@export_range(0.0, 1.0) var swell_depth: float = 0.0
