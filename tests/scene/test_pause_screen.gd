extends "res://tests/test_case.gd"

## The pause screen (plan 2026-12-07-pause-screen): Start / Escape pauses the game, hides the HUDs and
## shows a pulsing PAUSED; again carries on. It and the progress overlay never stack.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const AREA := Vector3(0.0, 100.0, 300.0)

var world: Node3D
var pause_screen: PauseScreen
var overlay: ProgressOverlay


func before_each() -> void:
	world = await load_world(false)
	pause_screen = world.get_node(^"PauseScreen") as PauseScreen
	overlay = world.get_node(^"ProgressOverlay") as ProgressOverlay


func after_each() -> void:
	if pause_screen and is_instance_valid(pause_screen):
		pause_screen.close()
	if overlay and is_instance_valid(overlay):
		overlay.close()
	get_tree().paused = false


func test_the_pause_button_pauses_and_carries_on() -> void:
	var ship_hud := world.find_child("ShipHud", true, false) as CanvasLayer
	check(ship_hud != null and ship_hud.visible, "set-up: the ship HUD shows")
	var body := spawn_object(SLAB, AREA, 1.0, Vector3(0.0, 0.0, 20.0))
	await wait_physics(2)
	await tap(PauseScreen.PAUSE_ACTION)
	await wait_frames(2)
	check(pause_screen.is_open() and pause_screen.visible, "the button opens the pause screen")
	check(get_tree().paused, "the game pauses")
	check(not ship_hud.visible, "and the ship HUD is hidden")
	check_equal(pause_screen.get_label().text, "PAUSED", "it says so")
	var at := body.global_position
	await wait_physics(5)
	check(body.global_position.is_equal_approx(at), "the world stands still")
	await tap(PauseScreen.PAUSE_ACTION)
	await wait_frames(2)
	check(not pause_screen.is_open() and not pause_screen.visible, "again closes it")
	check(not get_tree().paused and ship_hud.visible, "the game carries on, with its HUD")
	await wait_physics(5)
	check(not body.global_position.is_equal_approx(at), "and the world moves again")


func test_the_text_pulses_while_paused() -> void:
	pause_screen.pulse_period = 0.4
	pause_screen.open()
	var label := pause_screen.get_label()
	var lowest := 1.0
	var highest := 0.0
	for i in 12:
		await get_tree().create_timer(0.05, true, false, true).timeout
		lowest = minf(lowest, label.modulate.a)
		highest = maxf(highest, label.modulate.a)
	check(highest - lowest > 0.3, "its opacity rises and falls (%.2f to %.2f)" % [lowest, highest])
	check(lowest >= pause_screen.pulse_min_alpha - 0.001 and highest <= 1.0, "between its dimmest and full")


func test_the_pause_screen_and_progress_overlay_never_stack() -> void:
	await overlay.open()
	await tap(PauseScreen.PAUSE_ACTION)
	await wait_frames(2)
	check(not pause_screen.is_open(), "the pause button does nothing while the progress overlay is open")
	overlay.close()
	await tap(PauseScreen.PAUSE_ACTION)
	await wait_frames(2)
	check(pause_screen.is_open(), "set-up: paused")
	await tap(ProgressOverlay.OPEN_ACTION)
	await wait_frames(2)
	check(not overlay.is_open(), "the progress button does nothing while paused")
	check(pause_screen.is_open() and get_tree().paused, "and it stays paused")
