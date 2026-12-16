class_name AudioConfig
extends Resource
## Tunable mix for `GameAudio`. The sounds themselves are rendered offline by
## `tools/sounds.py` (`just sounds`) into `assets/audio/`.

@export_group("Streams")
## The composed score under the whole match: a 96 s loop in A minor (looped).
@export var music: AudioStream
## The menu theme: a 76.8 s loop in A minor under every menu screen (looped; see `MenuMusic`).
@export var menu_theme: AudioStream
## One per hole, retuned by mass (looped).
@export var hole_hum: AudioStream
@export var chirp: AudioStream
@export var spit: AudioStream
@export var goal: AudioStream
@export var whoosh: AudioStream

@export_group("Drone")
## Per-hole pitch_scale offsets. At base mass the player's hum is the score's tonal centre (A) and the
## opponent's its fifth (E); as holes grow they sink below the chord.
@export var player_drone_pitch: float = 1.0
@export var opponent_drone_pitch: float = 1.5
## pitch_scale = hole_pitch * (base_mass / mass) ^ exponent. Ringdown frequency is
## proportional to 1/M (exponent 1); lower keeps it audible on phone speakers.
@export var drone_mass_exponent: float = 0.5
@export var music_volume_db: float = -8.7
## Set so the theme is as loud (RMS) as the match score at `music_volume_db`.
@export var menu_theme_volume_db: float = -4.8
## Seconds the menu theme takes to fade out when a match starts.
@export var menu_theme_fade_seconds: float = 1.5
@export var hum_volume_db: float = -20.0

@export_group("One-shots")
@export var chirp_volume_db: float = -4.0
@export var spit_volume_db: float = -4.0
@export var goal_volume_db: float = -2.0
@export var whoosh_volume_db: float = -8.0
## Wave amplitude at which the whoosh reaches full volume; louder is capped.
@export var whoosh_reference_amplitude: float = 0.9
## Whooshes closer together than this (seconds) are dropped.
@export var whoosh_min_interval: float = 0.15
