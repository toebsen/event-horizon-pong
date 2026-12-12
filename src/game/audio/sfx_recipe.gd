class_name SfxRecipe
extends Resource
## One synthesized sound described as data: an oscillator with an exponential
## frequency sweep, an attack/release envelope and an optional noise component.
## `Synth` turns a recipe into samples. Looped recipes (drones) ignore the sweep
## and envelope and are rounded to a whole number of cycles of `freq_start`.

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
## Loops seamlessly; noise, sweep and envelope are ignored.
@export var loop: bool = false
