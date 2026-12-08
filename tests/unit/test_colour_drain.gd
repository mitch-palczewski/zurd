extends "res://tests/test_case.gd"

## The sculpture look's colour drain (plan 2026-12-08-colour-drain), through
## SculptureMass.get_drained_color, the same sum as sculpture_mass.gdshader: a colour drains toward its
## own grey and washes toward white as its sculpture nears a cloud, keeping a hint of colour.


func test_a_colour_drains_evenly_and_keeps_a_hint() -> void:
	var red := Color(0.8, 0.1, 0.1)
	check(SculptureMass.get_drained_color(red, 0.0).is_equal_approx(red), "at the start a colour is itself")
	var half := SculptureMass.get_drained_color(red, 0.5)
	var end := SculptureMass.get_drained_color(red, 1.0)
	check(half.s < red.s and end.s < half.s, "it loses saturation steadily %.2f > %.2f > %.2f" % [red.s, half.s, end.s])
	check(_brightness(half) > _brightness(red) and _brightness(end) > _brightness(half), "and grows paler")
	check(end.s > 0.03, "just before the cloud a hint of colour is left (%.3f)" % end.s)
	check(end.r > end.g and end.r > end.b, "still leaning red")


func test_grey_stays_grey() -> void:
	var grey := Color(0.3, 0.3, 0.3)
	var end := SculptureMass.get_drained_color(grey, 1.0)
	check(is_equal_approx(end.r, end.g) and is_equal_approx(end.g, end.b), "grey only gets lighter")
	check(end.r > grey.r, "lighter")


func _brightness(color: Color) -> float:
	return color.r * 0.299 + color.g * 0.587 + color.b * 0.114
