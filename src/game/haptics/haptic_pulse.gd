class_name HapticPulse
extends Resource
## One vibration: how long and how strong.

@export_range(1, 2000) var duration_ms: int = 50
## 0..1. Only Android honours it; iOS plays every pulse at its default strength.
@export_range(0.0, 1.0) var amplitude: float = 0.5
