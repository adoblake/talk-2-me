extends Node
## Local saves: 3 slots of JSON in user://saves. Writes go to a temp file first
## and are then renamed over the slot, so a crash mid-save never corrupts it.
## Autosaves at each day-end and whenever the app is backgrounded or closed.

signal saved(slot: int)
signal save_failed(slot: int, message: String)

enum SlotStatus { EMPTY, OK, DAMAGED }

const FILE_VERSION := 1

var save_dir := "user://saves"
var current_slot := -1   # slot the running game saves into; -1 = none


func _ready() -> void:
	GameState.day_ended.connect(func(_day: int) -> void: autosave())


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			autosave()
		NOTIFICATION_WM_CLOSE_REQUEST:
			# Quit-on-close is off in project.godot so we can save first.
			# (The Android back button is handled by Router, not here.)
			autosave()
			get_tree().quit()


func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [save_dir, slot + 1]


func autosave() -> void:
	if GameState.active and current_slot >= 0:
		save_to(current_slot)


func save_to(slot: int) -> bool:
	assert(slot >= 0 and slot < Balance.SAVE_SLOTS)
	DirAccess.make_dir_recursive_absolute(save_dir)
	var payload := {
		"version": FILE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"game": GameState.to_dict(),
	}
	var final_path := slot_path(slot)
	var temp_path := final_path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return _fail(slot, "Couldn't write the save (%s)." % error_string(FileAccess.get_open_error()))
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	var err := DirAccess.rename_absolute(temp_path, final_path)
	if err != OK:
		return _fail(slot, "Couldn't finish the save (%s)." % error_string(err))
	current_slot = slot
	saved.emit(slot)
	return true


func load_from(slot: int) -> bool:
	var info := read_slot(slot)
	if info["status"] != SlotStatus.OK:
		return false
	if not GameState.from_dict(info["game"]):
		return false
	current_slot = slot
	return true


func delete_slot(slot: int) -> void:
	var path := slot_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if current_slot == slot:
		current_slot = -1


## Summary of a slot for the save screen: status, plus game data when readable.
func read_slot(slot: int) -> Dictionary:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return {"status": SlotStatus.EMPTY}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary or not parsed.get("game") is Dictionary:
		return {"status": SlotStatus.DAMAGED}
	if int(parsed.get("version", 0)) > FILE_VERSION:
		return {"status": SlotStatus.DAMAGED}  # saved by a newer build
	var game: Dictionary = parsed["game"]
	return {
		"status": SlotStatus.OK,
		"saved_at": str(parsed.get("saved_at", "")),
		"game": game,
		"label": "%s · Day %d · $%d" % [
			str(game.get("player_name", "?")), int(game.get("day", 1)), int(game.get("cash", 0))],
	}


func has_any_save() -> bool:
	for slot in Balance.SAVE_SLOTS:
		if read_slot(slot)["status"] == SlotStatus.OK:
			return true
	return false


## Most recently saved readable slot, or -1.
func latest_slot() -> int:
	var best := -1
	var best_time := ""
	for slot in Balance.SAVE_SLOTS:
		var info := read_slot(slot)
		if info["status"] == SlotStatus.OK and str(info["saved_at"]) > best_time:
			best = slot
			best_time = info["saved_at"]
	return best


func _fail(slot: int, message: String) -> bool:
	push_warning(message)
	save_failed.emit(slot, message)
	return false
