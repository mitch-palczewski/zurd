class_name SceneEntry
extends Resource

@export var label: String
@export_file("*.tscn") var path: String
## The tougher-Zurd blend the button turns on before loading the scene (plan
## 2026-11-28-blend-menu-buttons). No blend for every other scene.
@export var blend: ZurdBlends.Blend = ZurdBlends.Blend.NONE
