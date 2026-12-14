extends CanvasLayer

## Playtest-only readout of the Zurds (Zurd Core Design Doc §12.1): the Zurds nearest the ship with
## their role and state, the wanted level and what it unlocks, how many of each role there are
## and how many are Hostile, and how many clouds the players have made. The [ZurdDirector] adds
## it as its child when its show_testing_hud is on.

const BAR_LENGTH := 10
## How many of the nearest Zurds are listed.
const NEARBY := 5

@onready var _readout: Label = $Readout

var _director: ZurdDirector
## The director's sibling in GameSystems, for the next cloud's threshold. Null if there's none.
var _mass_manager: MassManager


func _ready() -> void:
	_director = get_parent() as ZurdDirector
	if _director and _director.get_parent():
		_mass_manager = _director.get_parent().get_node_or_null(^"MassManager") as MassManager


func _process(_delta: float) -> void:
	if _director == null:
		return
	var zurds := _director.get_zurds()
	var ship := get_tree().get_first_node_in_group(PlayerShip.GROUP) as Node3D
	var near: Array[Zurd] = zurds.duplicate()
	if ship:
		var from := ship.global_position
		near.sort_custom(func(a: Zurd, b: Zurd) -> bool: return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	near = near.slice(0, NEARBY)

	var hostile := zurds.filter(func(zurd: Zurd) -> bool: return zurd.is_hostile).size()
	var cast := zurds.filter(func(zurd: Zurd) -> bool: return not zurd.is_pursuit()).size()
	var respawning := _director.get_respawns_due()
	var respawn_note := ""
	if respawning > 0:
		respawn_note = "   respawning %d, next in %d s" % [respawning, ceili(_director.get_next_respawn_time())]
	var roles: Dictionary[String, int] = {}
	for zurd in zurds:
		roles[zurd.get_role_name()] = roles.get(zurd.get_role_name(), 0) + 1
	var role_counts := PackedStringArray()
	for role_name in roles:
		role_counts.append("%s %d" % [role_name.to_lower(), roles[role_name]])

	var lines := PackedStringArray([
		"ZURDS (testing)   difficulty %s" % (_director.difficulty.level_name if _director.difficulty else "Normal"),
		"threat  %s %d/%d   floor %d   score %d   pursuit %d/%d" % [
			_bar(_director.get_threat_level() / float(ZurdThreat.MAX_LEVEL)),
			_director.get_threat_level(), ZurdThreat.MAX_LEVEL, _director.get_threat_floor(),
			roundi(_director.get_threat_score()),
			_director.get_pursuit_zurds().size(), _director.get_pursuit_cap()],
		_stamina_line(ship as PlayerShip),
		_arsenal_line(ship as PlayerShip),
		_dispatch_line(),
		"unlocked  %s" % _unlocks_text(),
		"hostile  %d of %d" % [hostile, zurds.size()],
		"cast  %d/%d%s" % [cast, _director.get_cast_count(), respawn_note],
		"   ".join(role_counts),
		"clouds made  %d%s" % [_director.clouds_made,
			"   next cloud  %d objects" % _mass_manager.get_cloud_threshold() if _mass_manager else ""],
		"",
	])
	# Packs lured by half-built sculptures (plan 2026-12-13-sculpture-lure).
	for lured in _director.get_lured_packs():
		lines.insert(lines.size() - 1, "zurds alerted  pack %d -> sculpture %d%%  %s" % [
			lured.index + 1, roundi(lured.progress * 100.0),
			"arrived" if lured.arrived else "%d m" % roundi(lured.distance)])
	if _director.is_post_blast_calm():
		lines.insert(3, "calm after cloud blast  %d s" % ceili(_director.get_post_blast_calm_left()))
	# Plan 2026-12-13-dash-loses-zurds.
	if _director.is_ship_lost():
		lines.insert(3, "ship lost  %d s" % ceili(_director.get_ship_lost_left()))
	for zurd in near:
		var distance := zurd.global_position.distance_to(ship.global_position) if ship else 0.0
		lines.append("%s  %s  %d m" % [zurd.get_role_name(), _state(zurd), roundi(distance)])
	_readout.text = "\n".join(lines)


func _stamina_line(ship: PlayerShip) -> String:
	if ship == null or ship.stamina == null:
		return "stamina  -"
	var stamina := ship.stamina
	return "stamina  %s %d/%d%s" % [
		_bar(stamina.display_value / stamina.max_stamina), floori(stamina.display_value), roundi(stamina.max_stamina),
		"   EXHAUSTED" if stamina.is_exhausted else ""]


## Zurds dispatched, and the count the next stamina reward comes at (plan
## 2026-12-12-dispatch-stamina-reward).
func _dispatch_line() -> String:
	var next := _director.get_next_dispatch_reward()
	if next < 0:
		return "dispatched  %d   stamina rewards all won" % _director.zurds_dispatched
	return "dispatched  %d/%d   then stamina +%d" % [_director.zurds_dispatched, next, roundi(_director.dispatch_reward_stamina)]


func _bar(value: float) -> String:
	var filled := clampi(roundi(value * BAR_LENGTH), 0, BAR_LENGTH)
	return "█".repeat(filled) + "░".repeat(BAR_LENGTH - filled)


func _state(zurd: Zurd) -> String:
	if zurd.is_leaving():
		return "leaving"
	if zurd.is_driven_off():
		return "dispatched"
	return "HOSTILE" if zurd.is_hostile else "passive"


## What the wanted level lets Hostile Zurds do now (plan 2026-12-12-zurd-wanted-level).
func _unlocks_text() -> String:
	var threat := _director.threat
	if threat == null or not threat.is_hostile():
		return "nothing (all calm)"
	var unlocked := PackedStringArray(["hunt"])
	if threat.can_steal():
		unlocked.append("steal")
	if threat.can_charge():
		unlocked.append("charge")
	if threat.can_latch():
		unlocked.append("latch")
	if threat.level >= ZurdThreat.MAX_LEVEL:
		unlocked.append("full speed")
	return ", ".join(unlocked)


## The objects the ship can launch now and how many latched Zurds have eaten (plan
## 2026-12-13-latch-drains-arsenal).
func _arsenal_line(ship: PlayerShip) -> String:
	var launcher := ship.get_node_or_null(^"LaunchMuzzle") as LaunchObjectComponent if ship else null
	if launcher == null:
		return "arsenal  -"
	return "arsenal  %d   (%d eaten)" % [launcher.get_object_count(), launcher.get_removed_count()]
