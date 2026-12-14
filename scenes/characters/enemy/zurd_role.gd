class_name ZurdRole
extends Resource

## One kind of Zurd (Zurd Core Design Doc §12.2): where it spends its calm time, how fast it gets
## around, and the ranges its temperament is rolled from (§12.3). Its mood is the world's wanted level
## (plan 2026-12-12-zurd-wanted-level), the same for every role. The [ZurdDirector] spawns Zurds by
## role; the roles live in data/zurd_roles/.

## Each home keeps its number: the roles in data/zurd_roles/ store their home as one. (2 was WATCH,
## the Sentinels' landmark or sculpture, removed on 2026-12-01.)
enum Home {
	## Its own spot around the ship, in the players' view (Shadow).
	SHIP = 0,
	## Its pack, which roams the map and vacuums up loose objects (Grazer).
	PACK = 1,
	## The ship itself (Pursuit): a reinforcement sent by the Threat Level. Always Hostile, it goes
	## after what it sees, and with nothing to eat sweeps across the players' view. It uses the Shadow
	## settings below for its distance, height and arc.
	PURSUIT = 3,
}

@export var role_name: String = "Zurd"
@export var home: Home = Home.PACK

@export_group("Sight")
## Radius of its sight cylinder (Zurd Core Design Doc §4).
@export var sight_radius: float = 150.0

@export_group("Getting Around")
## Speed it heads home at when it's far away; 0 keeps its wander speed.
@export var travel_speed: float = 0.0
## How far around its home it roams: a Shadow's or a Pursuit Zurd's spot. A Grazer roams around its
## pack's middle, as far as the director's pack_radius.
@export var home_radius: float = 40.0
## Its hunting speed at Threat 5, as a multiple of its own; it rises with the Threat Level from ×1 at
## Threat 0 (plan 2026-11-28-tougher-zurds-variants, Blend 1).
@export var full_threat_hunt_boost: float = 1.5
## Once latching is unlocked (wanted level 4), the chance each look for food skips it, so it may go for
## the ship instead (plan 2026-12-14-more-latches): a latch can come mid-build, not only once the area
## is eaten clean. 0 keeps food always first.
@export_range(0.0, 1.0) var ship_over_food_chance: float = 0.0

@export_group("Shadow")
## How far from the ship its spot is (min, max): the boldest nearest.
@export var ship_distance: Vector2 = Vector2(150.0, 300.0)
## Its spot's height above (or below) the ship (min, max).
@export var ship_height: Vector2 = Vector2(-5.0, 15.0)
## The Shadows' spots spread over this angle to each side of the ship's heading (degrees), so they
## stay in the players' view.
@export_range(0.0, 90.0, 1.0) var view_arc: float = 50.0

@export_group("Own Height")
## A Shadow or Pursuit Zurd picks its own height within this many metres of the ship's.
@export var height_range: float = 70.0
## Once the height it's heading for is this far from the ship's, it picks a new one early.
@export var height_limit: float = 120.0
## Seconds between picking heights (min, max).
@export var height_interval: Vector2 = Vector2(6.0, 14.0)
## How fast it changes height (metres per second; min, max, rolled per Zurd).
@export var height_speed: Vector2 = Vector2(4.0, 10.0)

@export_group("Temperament")
## Each trait is rolled between min and max (ZurdTemperament).
@export var boldness: Vector2 = Vector2(0.0, 1.0)
@export var pace: Vector2 = Vector2(0.9, 1.1)
## Its size at spawn, before it grows by eating (Zurd Core Design Doc §12.4).
@export var body: Vector2 = Vector2(0.9, 1.1)
