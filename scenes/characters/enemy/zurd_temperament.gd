class_name ZurdTemperament
extends RefCounted

## One Zurd's character (Zurd Core Design Doc §12.3), rolled within its role's ranges when it
## spawns, so two Zurds of the same role behave differently.

## Multiplies the anger it gains.
var temper: float = 1.0
## Multiplies how fast its anger falls.
var patience: float = 1.0
## 0 to 1: how close a Shadow or Pursuit Zurd keeps to the ship.
var boldness: float = 0.5
## Multiplies its speeds.
var pace: float = 1.0
## Its size at spawn, before it grows by eating.
var body: float = 1.0


## Traits rolled between each range's min and max in [param role].
static func roll(role: ZurdRole, rng: RandomNumberGenerator) -> ZurdTemperament:
	var temperament := ZurdTemperament.new()
	temperament.temper = rng.randf_range(role.temper.x, role.temper.y)
	temperament.patience = rng.randf_range(role.patience.x, role.patience.y)
	temperament.boldness = rng.randf_range(role.boldness.x, role.boldness.y)
	temperament.pace = rng.randf_range(role.pace.x, role.pace.y)
	temperament.body = rng.randf_range(role.body.x, role.body.y)
	return temperament
