extends Node

## Every cloud made since the game started (plan 2026-12-06-progress-screen), for the progress overlay.
## Autoload [code]CloudLog[/code]: it outlives worlds, so going back to the main menu keeps the record.
## Each cloud is recorded the moment it forms ([method CloudRecord.from_mass]). Clouds made by the F9
## cheat ([constant DEV_CLOUD_META] on the mass) aren't recorded.

## Meta on a [SculptureMass] the dev cheat turned into a cloud; the log skips it.
const DEV_CLOUD_META := &"dev_cloud"

## Fires after a cloud is recorded.
signal cloud_recorded(record: CloudRecord)

var records: Array[CloudRecord] = []


func _ready() -> void:
	EventBus.cloud_formed.connect(_on_cloud_formed)


## Forgets every cloud (tests).
func clear() -> void:
	records.clear()


func _on_cloud_formed(mass: SculptureMass) -> void:
	if mass == null or mass.has_meta(DEV_CLOUD_META):
		return
	var record := CloudRecord.from_mass(mass)
	if record == null:
		return
	record.number = records.size() + 1
	records.append(record)
	cloud_recorded.emit(record)
