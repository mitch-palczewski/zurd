class_name Progression
extends RefCounted

## The progression a round follows in Progression mode (plan
## claude/plans/2026-12-05-progression-mode-plan.md): each cloud made makes the next one bigger and,
## in steps, the Zurds harder.
##
## | Clouds made | Next cloud's size           | Zurds                   |
## |-------------|-----------------------------|-------------------------|
## | 0           | 5                           | Peaceful (0)            |
## | 1           | 10                          | Easy (1)                |
## | 2           | 15                          | 1.75, nearly Normal     |
## | 3           | 25                          | 2.5, Normal toward Hard |
## | 4 and on    | 40, 60, 80, 100, … (+20)    | Hard (3)                |
##
## Hard is the top. The level names are the `Difficulty` autoload's. A plain class, unit-tested.
##
## The Zurds step up with each cloud (plan claude/plans/2026-12-06-fluid-zurd-progression-plan.md):
## the round's Zurd intensity runs from 0 (Peaceful) to 3 (Hard), each level its index in
## [constant LEVELS], and [constant INTENSITY_STEPS] gives it after each cloud, part-way between two
## levels where it isn't a whole number ([method get_intensity]).

## The sizes of the first clouds, in parts; after the last, each is [constant SIZE_STEP] more.
const CLOUD_SIZES: Array[int] = [5, 10, 15, 25, 40, 60, 80, 100]
const SIZE_STEP := 20
## The levels in order: a Zurd intensity's whole part is its index here.
const LEVELS: Array[StringName] = [&"peaceful", &"easy", &"normal", &"hard"]
## The Zurd intensity after 0, 1, 2, … clouds; after the last, it holds.
const INTENSITY_STEPS: Array[float] = [0.0, 1.0, 1.75, 2.5, 3.0]


## How many parts the next cloud takes after [param clouds_made] clouds.
static func get_cloud_size(clouds_made: int) -> int:
	var made := maxi(clouds_made, 0)
	if made < CLOUD_SIZES.size():
		return CLOUD_SIZES[made]
	return CLOUD_SIZES[-1] + (made - CLOUD_SIZES.size() + 1) * SIZE_STEP


## The Zurd intensity after [param clouds_made] clouds ([constant INTENSITY_STEPS]): 0 Peaceful,
## 1 Easy, 2 Normal, 3 Hard, part-way in between.
static func get_intensity(clouds_made: int) -> float:
	return INTENSITY_STEPS[clampi(clouds_made, 0, INTENSITY_STEPS.size() - 1)]


## The Zurds' level after [param clouds_made] clouds: a `Difficulty` level name (the level reached;
## in between, the Zurds are part-way to the next, see [method get_intensity]).
static func get_level(clouds_made: int) -> StringName:
	return LEVELS[clampi(floori(get_intensity(clouds_made) + 0.0001), 0, LEVELS.size() - 1)]
