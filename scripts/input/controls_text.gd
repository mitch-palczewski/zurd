class_name ControlsText
extends RefCounted

## The controls as lines of text, for the main menu's controls label and the pause menu's Controls page
## (plan 2026-12-12-object-unlocks). Keyboard keys are read from the live input map, so they follow any
## change to the bindings; the gamepad's come from the built-in standard gamepad profile (the 8BitDo).

## Each line: what it does, then its input actions.
const CONTROL_LINES := [
	["forward / back", &"ship_forward", &"ship_reverse"],
	["turn left / right", &"ship_turn_left", &"ship_turn_right"],
	["strafe left / right", &"ship_strafe_left", &"ship_strafe_right"],
	["rise / sink", &"ship_rise", &"ship_sink"],
	["launch shown object", &"launch_station_fire"],
	["choose object (hold to lock it)", &"launch_station_prev", &"launch_station_next"],
	["swat zurd (at cursor / straight ahead)", &"ship_swat", &"ship_swat_ahead"],
	["show clouds made (pauses)", &"progress_screen"],
	["pause", &"pause"],
	["show frame rate", &"toggle_fps"],
]

const BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_BACK: "Select", JOY_BUTTON_START: "Start",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
}


## A line per control, "keys - what it does", with the keyboard and mouse bindings ("not bound" when an
## action has none).
static func keyboard_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for line: Array in CONTROL_LINES:
		var keys := PackedStringArray()
		for action: StringName in line.slice(1):
			var input_name := get_key_name(action)
			if not input_name.is_empty():
				keys.append(input_name)
		var shown := " / ".join(keys) if not keys.is_empty() else "not bound"
		lines.append("%s - %s" % [shown, line[0]])
	return lines


## A line per control the standard gamepad (the 8BitDo) has, "buttons - what it does", from the first
## binding of each action in the built-in profile. Controls it doesn't have are left out.
static func gamepad_lines() -> PackedStringArray:
	var profile: ControllerProfile = ControllerProfile.create_built_in()[0]
	var lines := PackedStringArray()
	for line: Array in CONTROL_LINES:
		var buttons := PackedStringArray()
		for action: StringName in line.slice(1):
			var bindings: Array = profile.bindings.get(action, [])
			if not bindings.is_empty():
				buttons.append(get_binding_name(bindings[0]))
		if not buttons.is_empty():
			lines.append("%s - %s" % [" / ".join(buttons), line[0]])
	return lines


## The first keyboard key or mouse button bound to [param action], or "" when it has none.
static func get_key_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	for event: InputEvent in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key:
			return OS.get_keycode_string(key.physical_keycode if key.physical_keycode else key.keycode)
		if event is InputEventMouseButton:
			return event.as_text().to_lower()
	return ""


## A short name for a profile binding, such as "Y", "RT" or "Stick up".
static func get_binding_name(binding: Dictionary) -> String:
	if binding.has("button"):
		return BUTTON_NAMES.get(int(binding["button"]), ControllerProfile.describe(binding))
	var positive: bool = float(binding["value"]) > 0.0
	match int(binding["axis"]):
		JOY_AXIS_LEFT_X:
			return "Stick right" if positive else "Stick left"
		JOY_AXIS_LEFT_Y:
			return "Stick down" if positive else "Stick up"
		JOY_AXIS_TRIGGER_LEFT:
			return "LT"
		JOY_AXIS_TRIGGER_RIGHT:
			return "RT"
	return ControllerProfile.describe(binding)
