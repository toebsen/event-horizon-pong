class_name GravityWell
extends Resource
## A fixed mass on the field. It pulls the comet and dents the sheet. It never moves, so its
## field is static and its pull has no delay.

## Where it sits: (x, z) on the field.
@export var position: Vector2 = Vector2.ZERO
@export var mass: float = 30.0
## Size of the body: drawn at this radius, and used as softening (radius²) so a close pass
## stays finite.
@export var radius: float = 0.4
