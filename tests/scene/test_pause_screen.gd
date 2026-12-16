extends "res://tests/test_case.gd"

## The pause menu (plans 2026-12-07-pause-screen, 2026-12-12-object-unlocks): Start / Escape pauses the game,
## hides the HUDs and shows Resume, Reset World, Controls, Main Menu; again carries on. It, the progress
## overlay and the unlock card never stack.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const AREA := Vector3(0.0, 100.0, 300.0)

var world: Node3D
var pause_screen: PauseScreen
var overlay: ProgressOverlay
var card: UnlockCard
## The scene paths the menu asked for, in place of changing scene.
var requested: Array[String] = []


func before_each() -> void:
	world = await load_world(false)
	pause_screen = world.get_node(^"PauseScreen") as PauseScreen
	overlay = world.get_node(^"ProgressOverlay") as ProgressOverlay
	card = world.get_node(^"UnlockCard") as UnlockCard
	requested.clear()
	pause_screen.change_scene = func(path: String) -> void: requested.append(path)


func after_each() -> void:
	if pause_screen and is_instance_valid(pause_screen):
		pause_screen.close()
	if overlay and is_instance_valid(overlay):
		overlay.close()
	if card and is_instance_valid(card):
		card.close()
	get_tree().paused = false




func test_the_pause_button_pauses_and_carries_on() -> void:
	var ship_hud := world.find_child("ShipHud", true, false) as CanvasLayer
	check(ship_hud != null and ship_hud.visible, "set-up: the ship HUD shows")
	var body := spawn_object(SLAB, AREA, 1.0, Vector3(0.0, 0.0, 20.0))
	await wait_physics(2)
	await tap(PauseScreen.PAUSE_ACTION)
	await wait_frames(2)
	check(pause_screen.is_open() and pause_screen.visible, "the button opens the pause menu")
	check(get_tree().paused, "the game pauses")
	check(not ship_hud.visible, "and the ship HUD is hidden")
	var texts := pause_screen.get_item_labels().map(func(label: Label) -> String: return label.text.strip_edges())
	check_equal(texts, ["> Resume", "Reset World", "Controls", "Main Menu"], "it lists the choices, on Resume")
	var at := body.global_position
	await wait_physics(5)
	check(body.global_position.is_equal_approx(at), "the world stands still")
	await tap(PauseScreen.PAUSE_ACTION)
	await wait_frames(2)
	check(not pause_screen.is_open() and not pause_screen.visible, "again closes it")
	check(not get_tree().paused and ship_hud.visible, "the game carries on, with its HUD")
	await wait_physics(5)
	check(not body.global_position.is_equal_approx(at), "and the world moves again")


func test_the_selected_line_pulses_while_paused() -> void:
	pause_screen.pulse_period = 0.4
	pause_screen.open()
	var label := pause_screen.get_item_labels()[0]
	var lowest := 1.0
	var highest := 0.0
	for i in 12:
		await get_tree().create_timer(0.05, true, false, true).timeout
		lowest = minf(lowest, label.modulate.a)
		highest = maxf(highest, label.modulate.a)
	check(highest - lowest > 0.3, "its opacity rises and falls (%.2f to %.2f)" % [lowest, highest])
	check(lowest >= pause_screen.pulse_min_alpha - 0.001 and highest <= 1.0, "between its dimmest and full")
	check_equal(pause_screen.get_item_labels()[1].modulate.a, 1.0, "the others stay put")


func test_up_and_down_move_and_x_resumes() -> void:
	pause_screen.open()
	await tap(&"ship_reverse")
	await wait_frames(1)
	check_equal(pause_screen.get_selected(), PauseScreen.Item.RESET_WORLD, "down moves to Reset World")
	for i in 5:
		await tap(&"ship_reverse")
	await wait_frames(1)
	check_equal(pause_screen.get_selected(), PauseScreen.Item.MAIN_MENU, "and stops at the bottom")
	for i in 5:
		await tap(&"ship_forward")
	await wait_frames(1)
	check_equal(pause_screen.get_selected(), PauseScreen.Item.RESUME, "up stops at the top")
	await tap(PauseScreen.CHOOSE_ACTION)
	await wait_frames(2)
	check(not pause_screen.is_open() and not get_tree().paused, "X on Resume carries on")


func test_reset_world_asks_first_and_starts_on_no() -> void:
	Toolbox.add(&"hurried_zurd")
	pause_screen.open()
	pause_screen.choose(PauseScreen.Item.RESET_WORLD)
	check_equal(pause_screen.get_page(), PauseScreen.Page.CONFIRM, "Reset World asks first")
	check(pause_screen.get_question().contains("Are you sure?"), "are you sure")
	check(not pause_screen.is_yes_picked(), "starting on No")
	await tap(PauseScreen.CHOOSE_ACTION)
	await wait_frames(1)
	check_equal(pause_screen.get_page(), PauseScreen.Page.LIST, "X on No goes back to the list")
	check(requested.is_empty() and pause_screen.is_open(), "with nothing changed")
	pause_screen.choose(PauseScreen.Item.RESET_WORLD)
	await tap(&"ship_turn_left")
	await wait_frames(1)
	check(pause_screen.is_yes_picked(), "left picks Yes")
	await tap(PauseScreen.BACK_ACTION)
	await wait_frames(1)
	check(requested.is_empty() and pause_screen.get_page() == PauseScreen.Page.LIST, "A backs out without resetting")
	pause_screen.choose(PauseScreen.Item.RESET_WORLD)
	pause_screen.pick_yes(true)
	await tap(PauseScreen.CHOOSE_ACTION)
	await wait_frames(2)
	check_equal(requested, [world.scene_file_path], "Yes reloads this world")
	check(not pause_screen.is_open(), "and closes the menu")
	check(Toolbox.get_total() == 0, "and empties the Tool Box, for a fresh run (plan 2026-12-15-powerup-bricks)")


func test_main_menu_asks_and_the_y_key_answers() -> void:
	pause_screen.open()
	pause_screen.choose(PauseScreen.Item.MAIN_MENU)
	check_equal(pause_screen.get_page(), PauseScreen.Page.CONFIRM, "Main Menu asks first")
	var no := InputEventKey.new()
	no.physical_keycode = KEY_N
	no.pressed = true
	Input.parse_input_event(no)
	await wait_frames(2)
	check(requested.is_empty() and pause_screen.get_page() == PauseScreen.Page.LIST, "N says no")
	pause_screen.choose(PauseScreen.Item.MAIN_MENU)
	var yes := InputEventKey.new()
	yes.physical_keycode = KEY_Y
	yes.pressed = true
	Input.parse_input_event(yes)
	await wait_frames(2)
	check_equal(requested, [PauseScreen.MAIN_MENU_PATH], "Y goes to the main menu")
	for event: InputEventKey in [no, yes]:
		event.pressed = false
		Input.parse_input_event(event)


func test_controls_lists_every_controller_and_goes_back() -> void:
	pause_screen.open()
	pause_screen.choose(PauseScreen.Item.CONTROLS)
	check_equal(pause_screen.get_page(), PauseScreen.Page.CONTROLS, "Controls shows the controls")
	var text := pause_screen.get_controls_text()
	for heading in ["8BitDo", "Keyboard", "Xbox controller", "Not mapped yet"]:
		check(text.contains(heading), "it has '%s'" % heading)
	check(text.contains("X - launch shown object"), "the 8BitDo's launch button")
	check(text.contains("Space - launch shown object"), "and the keyboard's")
	var backing := pause_screen.get_controls_backing()
	check(backing != null and backing.is_visible_in_tree() and backing.fill_color.v < 0.2,
			"the text sits on a dark, beveled backing")
	await tap(PauseScreen.BACK_ACTION)
	await wait_frames(1)
	check_equal(pause_screen.get_page(), PauseScreen.Page.LIST, "A goes back to the list")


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


func test_the_pause_menu_and_unlock_card_never_stack() -> void:
	var scene := load(SLAB) as PackedScene
	card.open([scene])
	await tap(PauseScreen.PAUSE_ACTION)
	await wait_frames(2)
	check(not pause_screen.is_open(), "the pause button does nothing while the unlock card is open")
	card.close()
	await wait_frames(2)
	pause_screen.open()
	EventBus.objects_unlocked.emit([scene])
	await wait_seconds(card.open_delay + 0.2)
	check(not card.is_open(), "an unlock waits while paused")
	pause_screen.close()
	var opened := await wait_until(func() -> bool: return card.is_open(), 2.0)
	check(opened, "and shows once the game carries on")
