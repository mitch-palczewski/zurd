extends "res://tests/test_case.gd"

## The main menu: its controls label follows the live input map, scene entries that point at a
## missing scene are skipped, the Controllers section sets profiles, the Performance section sets the
## Graphics settings, the round's dropdowns above the world buttons (Zurds, cloud size, round length)
## set the next round, the Sculpture targets and Cloud targets checkboxes under them turn each kind of
## target on and off, the Lighting dropdown right above the world buttons picks the next world's
## lighting, and a failed load gives the buttons back.

const MENU_PATH := "res://scenes/ui/menus/main_menu.tscn"
const NOT_A_SCENE := "res://assets/shaders/sculpture_mass.gdshader"
const PAD := 73

## Input map entries a test changed: action -> its events before.
var _saved_events: Dictionary = {}
## The Graphics config file in use before a test switched to its own, or "".
var _run_graphics_config := ""


func after_each() -> void:
	Difficulty.set_level(Difficulty.PROGRESSION)
	Difficulty.set_cloud_size(0)
	Difficulty.set_round_minutes(Difficulty.DEFAULT_ROUND_MINUTES)
	Difficulty.set_shape_targets(false)
	Difficulty.set_cloud_targets(false)
	Lighting.set_choice(Lighting.DEFAULT_CHOICE)
	for action: StringName in _saved_events:
		InputMap.action_erase_events(action)
		for event: InputEvent in _saved_events[action]:
			InputMap.action_add_event(action, event)
	_saved_events.clear()
	if Controllers.get_devices().has(PAD):
		Controllers.disconnect_device(PAD)
	if not _run_graphics_config.is_empty():
		DirAccess.remove_absolute(Graphics.config_path)
		Graphics.set_config_path(_run_graphics_config)
		_run_graphics_config = ""
	for child in get_children():
		child.free()


func test_controls_label_follows_the_input_map() -> void:
	_replace_events(&"launch_station_fire", [_key(KEY_P)])
	_replace_events(&"ship_swat", [])
	_replace_events(&"ship_swat_ahead", [])
	var menu := await _make_menu()
	var text: String = (menu.get(&"controls_label") as Label).text
	check(text.contains("P - launch shown object"), "the label shows the key bound right now")
	check(text.contains("not bound - swat zurd"), "and says when an action has no key or mouse button")


func test_entries_with_a_missing_scene_are_skipped() -> void:
	var entries: Array[SceneEntry] = [_scene_entry("Missing scene", "res://tests/no_such_scene.tscn"), _scene_entry("Real scene", MENU_PATH)]
	var menu := await _make_menu(entries)
	var labels := _button_labels(menu)
	check(labels.has("Real scene"), "an entry whose scene exists gets a button")
	check(not labels.has("Missing scene"), "an entry whose scene is missing is skipped")


func test_controller_list_sets_profiles() -> void:
	var menu := await _make_menu()
	Controllers.connect_device(PAD, "Menu Test Pad", "menu-test-guid")
	await wait_frames(1)
	var option := _find_profile_option(menu, "Menu Test Pad")
	if not check(option != null, "a connected controller gets a row with a profile dropdown"):
		return
	var arcade_name := Controllers.profiles[ControllerProfile.ARCADE_KIT].display_name
	var arcade_index := -1
	for i in option.item_count:
		if option.get_item_text(i) == arcade_name:
			arcade_index = i
	check_equal(option.get_item_text(option.selected), Controllers.profiles[ControllerProfile.STANDARD_GAMEPAD].display_name, "it shows the controller's profile")
	check(arcade_index >= 0, "every profile is offered")
	option.select(arcade_index)
	option.item_selected.emit(arcade_index)
	check_equal(Controllers.get_profile_id(PAD), ControllerProfile.ARCADE_KIT, "picking a profile gives it to the controller")


func test_performance_section_sets_graphics() -> void:
	_run_graphics_config = Graphics.config_path
	Graphics.set_config_path(temp_path("menu_graphics_test.json"))
	Graphics.set_preset(Graphics.HIGH)
	var menu := await _make_menu()
	var panel := menu.get(&"performance_panel") as Control
	if not check(panel != null, "the menu has a Performance section"):
		return
	var preset_option := panel.find_child("preset", true, false) as OptionButton
	check_equal(preset_option.get_item_text(preset_option.selected), Graphics.PRESETS[Graphics.HIGH], "it shows the current preset")

	var low_index := _item_index(preset_option, Graphics.PRESETS[Graphics.LOW])
	preset_option.select(low_index)
	preset_option.item_selected.emit(low_index)
	check_equal(Graphics.get_preset(), Graphics.LOW, "picking a preset sets it")
	for setting: StringName in Graphics.SETTINGS:
		var option := panel.find_child(setting, true, false) as OptionButton
		if not check(option != null, "%s has a dropdown" % setting):
			continue
		var shown: Variant = Graphics.SETTINGS[setting]["choices"][option.selected][0]
		check_equal(shown, Graphics.get_setting(setting), "the %s dropdown shows the preset's value" % setting)

	var resolution := panel.find_child(Graphics.RESOLUTION, true, false) as OptionButton
	var other := (resolution.selected + 1) % resolution.item_count
	resolution.select(other)
	resolution.item_selected.emit(other)
	check_equal(Graphics.get_setting(Graphics.RESOLUTION), Graphics.SETTINGS[Graphics.RESOLUTION]["choices"][other][0], "picking a choice sets it")
	check_equal(preset_option.get_item_text(preset_option.selected), "Custom", "and the preset shows Custom")

	var show_fps := panel.find_child("ShowFps", true, false) as CheckBox
	show_fps.button_pressed = true
	check(Graphics.show_fps, "the Show FPS box shows the frame rate")
	Graphics.set_show_fps(false)
	check(not show_fps.button_pressed, "and follows it when it's turned off elsewhere (F3)")


func test_round_choices_sit_above_the_world_buttons() -> void:
	var menu := await _make_menu()
	var zurds := menu.get(&"difficulty_option") as OptionButton
	var sizes := menu.get(&"cloud_size_option") as OptionButton
	var lengths := menu.get(&"round_length_option") as OptionButton
	if not check(zurds != null and sizes != null and lengths != null, "the menu has Zurds, Cloud size and Round length dropdowns"):
		return
	check_equal(zurds.get_item_text(zurds.selected), "Progression", "the Zurds default to Progression")
	check_equal(sizes.get_item_text(sizes.selected), "Progression", "so does the cloud size")
	check_equal(lengths.get_item_text(lengths.selected), "10 min", "and a round lasts 10 minutes")
	check_equal(zurds.item_count, 5, "Progression and the four levels are offered")
	check_equal(lengths.item_count, 4, "2, 5, 10 and 15 minutes are offered")
	var first_world := _find_button(menu, (menu.get(&"scenes") as Array)[0].label)
	if check(first_world != null, "set-up: the first world's button"):
		var rows := [zurds.get_parent(), sizes.get_parent(), lengths.get_parent()]
		check(rows.all(func(row: Node) -> bool: return row.get_parent() == first_world.get_parent() and row.get_index() < first_world.get_index()),
				"all above the world buttons")
		check(rows[0].get_index() < rows[1].get_index() and rows[1].get_index() < rows[2].get_index(), "in that order")
	_pick(zurds, "Hard")
	check_equal(Difficulty.get_level(), Difficulty.HARD, "picking a level sets it for the next world")
	_pick(sizes, "25 objects")
	check_equal(Difficulty.get_cloud_size(), 25, "picking a size sets it")
	_pick(lengths, "5 min")
	check_equal(Difficulty.get_round_minutes(), 5, "picking a length sets it")


func _pick(option: OptionButton, text: String) -> void:
	var index := _item_index(option, text)
	option.select(index)
	option.item_selected.emit(index)


func test_target_checkboxes_sit_under_the_round_choices() -> void:
	Difficulty.set_cloud_targets(true)
	var menu := await _make_menu()
	var shape_box := menu.get(&"sculpture_targets_box") as CheckBox
	var cloud_box := menu.get(&"cloud_targets_box") as CheckBox
	if not check(shape_box != null and cloud_box != null, "the menu has a Sculpture targets and a Cloud targets checkbox"):
		return
	check(not shape_box.button_pressed and cloud_box.button_pressed, "each shows its saved choice")
	var row := (menu.get(&"round_length_option") as OptionButton).get_parent()
	check(shape_box.get_parent() == row.get_parent() and shape_box.get_index() == row.get_index() + 1, "Sculpture targets right under the Round length row")
	check(cloud_box.get_parent() == row.get_parent() and cloud_box.get_index() == shape_box.get_index() + 1, "and Cloud targets under it")
	shape_box.button_pressed = true
	check(Difficulty.get_shape_targets() and Difficulty.get_cloud_targets(), "ticking Sculpture targets turns them on for the next world, leaving Cloud targets alone")
	cloud_box.button_pressed = false
	check(Difficulty.get_shape_targets() and not Difficulty.get_cloud_targets(), "unticking Cloud targets turns only them off")
	shape_box.button_pressed = false
	check(not Difficulty.get_shape_targets(), "and Sculpture targets go off by themselves too")


func test_lighting_choice_sits_right_above_the_world_buttons() -> void:
	var menu := await _make_menu()
	var lighting := menu.get(&"lighting_option") as OptionButton
	if not check(lighting != null, "the menu has a Lighting dropdown"):
		return
	check_equal(lighting.get_item_text(lighting.selected), "Overcast", "it shows the current choice, Overcast by default")
	check_equal(lighting.item_count, Lighting.get_choices().size(), "World default and every preset are offered")
	check_equal(lighting.get_item_text(0), "World default", "World default first")
	var first_world := _find_button(menu, (menu.get(&"scenes") as Array)[0].label)
	var cloud_box := menu.get(&"cloud_targets_box") as CheckBox
	if check(first_world != null, "set-up: the first world's button"):
		var row := lighting.get_parent()
		check(row.get_parent() == first_world.get_parent() and row.get_index() == first_world.get_index() - 1, "right above the world buttons")
		check(row.get_index() == cloud_box.get_index() + 1, "under the target checkboxes")
	_pick(lighting, "Gloom")
	check_equal(Lighting.get_choice(), Lighting.GLOOM, "picking a preset sets it for the next world")
	_pick(lighting, "World default")
	check_equal(Lighting.get_choice(), Lighting.WORLD_DEFAULT, "and World default too")


func test_failed_load_gives_the_buttons_back() -> void:
	var entries: Array[SceneEntry] = [_scene_entry("Not a scene", NOT_A_SCENE)]
	var menu := await _make_menu(entries)
	var button := _find_button(menu, "Not a scene")
	if not check(button != null, "the entry has a button"):
		return
	allow_error("not a valid PackedScene")
	button.pressed.emit()
	check(button.disabled, "the buttons are disabled while a scene loads")
	var enabled := await wait_until(func() -> bool: return not button.disabled, 5.0)
	check(enabled, "after the load fails, the buttons work again")


## A main menu added under this test. [param entries] replaces its scene list when given.
func _make_menu(entries: Array[SceneEntry] = []) -> Control:
	var menu := (load(MENU_PATH) as PackedScene).instantiate() as Control
	if not entries.is_empty():
		menu.set(&"scenes", entries)
	add_child(menu)
	await wait_frames(1)
	return menu


func _replace_events(action: StringName, events: Array) -> void:
	if not _saved_events.has(action):
		_saved_events[action] = InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	for event: InputEvent in events:
		InputMap.action_add_event(action, event)


func _item_index(option: OptionButton, text: String) -> int:
	for i in option.item_count:
		if option.get_item_text(i) == text:
			return i
	return -1


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	return event


func _scene_entry(label: String, path: String) -> SceneEntry:
	var entry := SceneEntry.new()
	entry.label = label
	entry.path = path
	return entry


func _button_labels(menu: Node) -> Array[String]:
	var labels: Array[String] = []
	for node in menu.find_children("*", "Button", true, false):
		labels.append((node as Button).text)
	return labels


func _find_button(menu: Node, label: String) -> Button:
	for node in menu.find_children("*", "Button", true, false):
		if (node as Button).text == label:
			return node as Button
	return null


func _find_profile_option(menu: Node, controller_name: String) -> OptionButton:
	for row in menu.get(&"controller_list").get_children():
		if row.is_queued_for_deletion() or row.get_child_count() < 2:
			continue
		var name_label := row.get_child(0) as Label
		if name_label and name_label.text == controller_name:
			return row.get_child(1) as OptionButton
	return null
