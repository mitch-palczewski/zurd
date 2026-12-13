class_name DifficultyLevel
extends Resource

## How intense the Zurds are at one difficulty (plan 2026-12-01-difficulty-setting): multipliers and
## caps on the Zurds' own numbers, applied by the [ZurdDirector] as a world starts. The levels live in
## data/difficulty/. Every default here is neutral (×1, +0, no cap), so a level that leaves them, as
## Normal does, changes nothing.

@export var level_name: String = "Normal"

@export_group("Threat")
## Multiplies the Threat score every provocation adds.
@export var threat_gain: float = 1.0
## The highest Threat Level (the wanted level) the world reaches (0 to 5). 0: Zurds never turn Hostile
## (Peaceful); they still graze and can be swatted.
@export_range(0, 5) var max_threat_level: int = 5
## Added to the Pursuit Zurds allowed at each Threat Level that sends them.
@export var extra_pursuit_zurds: int = 0

@export_group("Cast")
## Multiplies the director's Grazer count (rounded).
@export var grazer_count_scale: float = 1.0

@export_group("Hostile Zurds")
## Multiplies how fast a Hostile Zurd hunts and bites.
@export var hostile_speed_scale: float = 1.0
