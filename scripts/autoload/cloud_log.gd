extends Node

## Every cloud made since the game started (plan 2026-12-06-progress-screen), for the progress overlay.
## Autoload [code]CloudLog[/code]: it outlives worlds, so going back to the main menu keeps the record.
## Each cloud is recorded the moment it forms ([method CloudRecord.from_mass]). Clouds made by the F10
## dev cheat are recorded too, so the overlay can be looked at quickly.

## Fires after a cloud is recorded.
signal cloud_recorded(record: CloudRecord)

var records: Array[CloudRecord] = []


func _ready() -> void:
	EventBus.cloud_formed.connect(_on_cloud_formed)


## Forgets every cloud (tests).
func clear() -> void:
	records.clear()


func _on_cloud_formed(mass: SculptureMass) -> void:
	if mass == null:
		return
	var record := CloudRecord.from_mass(mass)
	if record == null:
		return
	record.number = records.size() + 1
	records.append(record)
	cloud_recorded.emit(record)
