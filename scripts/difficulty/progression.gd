class_name Progression
extends RefCounted

## The progression a round follows in Progression mode (plan
## claude/plans/2026-12-05-progression-mode-plan.md): each cloud made makes the next one bigger and,
## in steps, the Zurds harder.
##
## | Clouds made | Next cloud's size           | Zurds    |
## |-------------|-----------------------------|----------|
## | 0           | 5                           | Peaceful |
## | 1–3         | 10, 15, 25                  | Easy     |
## | 4–6         | 40, 60, 80                  | Normal   |
## | 7 and on    | 100, 120, 140, … (+20 each) | Hard     |
##
## Hard is the top. The level names are the `Difficulty` autoload's. A plain class, unit-tested.

## The sizes of the first clouds, in parts; after the last, each is [constant SIZE_STEP] more.
const CLOUD_SIZES: Array[int] = [5, 10, 15, 25, 40, 60, 80, 100]
const SIZE_STEP := 20
## The clouds made from which each level holds, in order: [clouds made, level].
const LEVEL_STEPS: Array = [[0, &"peaceful"], [1, &"easy"], [4, &"normal"], [7, &"hard"]]


## How many parts the next cloud takes after [param clouds_made] clouds.
static func get_cloud_size(clouds_made: int) -> int:
	var made := maxi(clouds_made, 0)
	if made < CLOUD_SIZES.size():
		return CLOUD_SIZES[made]
	return CLOUD_SIZES[-1] + (made - CLOUD_SIZES.size() + 1) * SIZE_STEP


## The Zurds' level after [param clouds_made] clouds: a `Difficulty` level name.
static func get_level(clouds_made: int) -> StringName:
	var level: StringName = LEVEL_STEPS[0][1]
	for step: Array in LEVEL_STEPS:
		if clouds_made >= step[0]:
			level = step[1]
	return level
