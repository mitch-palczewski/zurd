class_name CarouselLayout
extends RefCounted

## Where the fashion show's clouds stand on its carousel (plan
## claude/plans/2026-12-05-sculpture-fashion-show-plan.md): one scale for every cloud, so they keep
## their true sizes against one another, set so the biggest fills a share of the view; the clouds
## spaced evenly around the rim in order, far enough out that neighbours never touch however they
## turn. Stage units are metres in the show's own world.

## Stage units per real metre, the same for every cloud.
var scale: float = 1.0
## The rim's radius, where the clouds' middles stand.
var ring_radius: float = 0.0
## Each cloud's angle around the carousel (radians, the first at 0), and how high its middle floats
## over the platform so it clears it however it turns.
var angles := PackedFloat32Array()
var lifts := PackedFloat32Array()
## Each cloud's reach on stage: no part of it is further from its middle.
var reaches := PackedFloat32Array()


## A layout for clouds that reach [param reaches_m] (metres, from their middles; see
## [method SculptureStats.get_reach]), the biggest filling [param fit_height] stage units (its
## whole width, as it turns). [param gap] is the least space between neighbours and between a cloud
## and the platform; the ring is never smaller than [param min_radius].
func _init(reaches_m := PackedFloat32Array(), fit_height: float = 1.0, gap: float = 0.0, min_radius: float = 0.0) -> void:
	var count := reaches_m.size()
	var biggest := 0.0
	for reach in reaches_m:
		biggest = maxf(biggest, reach)
	scale = fit_height / (2.0 * biggest) if biggest > 0.0 else 1.0
	for reach in reaches_m:
		reaches.append(reach * scale)
		lifts.append(reach * scale + gap)
	var step := TAU / maxi(count, 1)
	for i in count:
		angles.append(i * step)
	# Neighbours i and i + 1 stand a chord of 2·R·sin(step / 2) apart.
	var radius := maxf(min_radius, biggest * scale + gap)
	if count > 1:
		var chord_share := 2.0 * sin(step * 0.5)
		for i in count:
			var j := (i + 1) % count
			radius = maxf(radius, (reaches[i] + reaches[j] + gap) / chord_share)
	ring_radius = radius


## Where cloud [param index]'s middle stands, in the carousel's own space (its middle on the
## platform's top; angle 0 is toward +Z).
func get_position(index: int) -> Vector3:
	var angle := angles[index]
	return Vector3(sin(angle) * ring_radius, lifts[index], cos(angle) * ring_radius)
