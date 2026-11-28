class_name ZurdBlends
extends Node

## Which tougher-Zurd blend is on (plans 2026-11-28-tougher-zurds-variants and
## 2026-11-28-blend-menu-buttons): one at a time, set by the main menu's EK Test buttons before the
## world loads. With no blend, every blend option behaves as it did before the blends. Registered as
## the [code]Blends[/code] autoload.

enum Blend { NONE, THIEVES, RAIDERS, DUELISTS }

const NAMES := {
	Blend.NONE: "No blend",
	Blend.THIEVES: "Thieves",
	Blend.RAIDERS: "Raiders",
	Blend.DUELISTS: "Duelists",
}

signal changed(blend: Blend)

var current: Blend = Blend.NONE


func set_blend(blend: Blend) -> void:
	if blend == current:
		return
	current = blend
	changed.emit(blend)


## True while [param blend] is the one on.
func is_on(blend: Blend) -> bool:
	return current == blend


## The blend's name, for the testing HUD.
func get_blend_name() -> String:
	return NAMES.get(current, "No blend")
