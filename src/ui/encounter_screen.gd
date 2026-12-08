class_name EncounterScreen
extends Screen
## Base for the five mode screens (Duel, Case, Clash, Brawl, Run).
## Loads the encounter from params {"encounter": id}, plays its intro lines,
## owns the pause menu and the result card, and hands the outcome to Story.
## Opened from the dev Mode lab (params "lab": true), results go back to the
## lab instead and change nothing in the save.
##
## Battles (Brawl, Run) pause when the app loses focus. Discussions never time
## out, so they don't need to.

var encounter_id := ""
var encounter: Dictionary = {}
var is_battle := false
var finished := false
var dialogue: DialogueBox
var _pause: PauseMenu
var _result: Control


## Override: the encounter used when the screen opens without one (smoke tests).
func default_encounter() -> String:
	return ""


## Override: build the mode's UI inside `safe` (and on the screen itself for fields).
func build_encounter() -> void:
	pass


## Override: called once the intro lines are done. Real-time modes start here.
func begin() -> void:
	pass


## Override: what giving up from the pause menu counts as.
func give_up() -> void:
	finish("lost")


func build() -> void:
	if not GameState.active:
		# Opened from the editor, the lab or a test: play with a throwaway game.
		GameState.new_game("hometown_kid")
		SaveManager.current_slot = -1
	encounter_id = str(params.get("encounter", default_encounter()))
	encounter = Encounters.get_encounter(encounter_id)
	build_encounter()

	_pause = PauseMenu.new()
	_pause.add_option("Resume", func() -> void: _pause.close(), true)
	_pause.add_option("Give up", _on_give_up)
	_pause.add_option("Settings", func() -> void: Router.go("settings"))
	add_child(_pause)

	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.finished.connect(_on_intro_done, CONNECT_ONE_SHOT)
	dialogue.play(intro_lines())


func _on_give_up() -> void:
	_pause.close()
	give_up()


## Lines shown before the encounter starts.
func intro_lines() -> Array:
	return [{"who": "", "text": str(encounter.get("title", ""))}]


func _on_intro_done() -> void:
	begin()


## Title row: encounter name on the left, Pause in the top-right corner.
func header(extra: Control = null) -> HBoxContainer:
	var row := UI.hbox(Tokens.SPACE_3)
	var title := UI.label(str(encounter.get("title", "")), "HeadingLabel")
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.clip_text = true
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	if extra != null:
		row.add_child(extra)
	var pause := UI.button("Pause", open_pause, ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
	pause.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(pause)
	return row


func open_pause() -> void:
	if finished or _pause.is_open():
		return
	_pause.open()


func is_paused() -> bool:
	return _pause != null and _pause.is_open()


func on_back() -> bool:
	if dialogue != null and dialogue.is_playing():
		dialogue.advance()
	elif _pause.is_open():
		_pause.close()
	elif not finished:
		open_pause()
	return true


func _notification(what: int) -> void:
	if not is_battle or finished or _pause == null:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		open_pause()


## End the encounter: stamp, result card, then Continue.
## outcome: "won", "lost" or "ran". details go to Story (used talents, missing Evidence).
func finish(outcome: String, details: Dictionary = {}, lines: Array[String] = []) -> void:
	if finished:
		return
	finished = true
	var won := outcome == "won"
	var stamp_text := ""
	if won:
		stamp_text = "K.O.!" if is_battle else "Deal!"
		Stamp.show_on(self, stamp_text, Tokens.GOLD)
	_result = Control.new()
	_result.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result.z_index = 45
	add_child(_result)
	var dim := ColorRect.new()
	dim.color = Color(Tokens.NAVY_DEEP, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result.add_child(center)
	var heading := "You won!"
	if outcome == "lost":
		heading = "Not this time"
	elif outcome == "ran":
		heading = "You backed off"
	var panel := UI.window(heading)
	panel.custom_minimum_size.x = 360
	center.add_child(panel)
	var body := UI.window_body(panel)
	for line in lines:
		body.add_child(UI.label(line, "", true))
	if not won:
		body.add_child(UI.label("Losing is never game over. You can try again soon.", "MutedLabel", true))
	var go := UI.button("Continue", _continue.bind(outcome, details), ActionButton.Variant.PRIMARY, Tokens.TAP_MIN + Tokens.SPACE_2)
	body.add_child(go)
	go.grab_focus.call_deferred()
	if won and not Settings.reduce_motion:
		_result.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_interval(0.6)
		tween.tween_property(_result, "modulate:a", 1.0, 0.2)


func _continue(outcome: String, details: Dictionary) -> void:
	if params.get("lab", false):
		Router.go("mode_lab", {}, false, true)
	else:
		Story.finish_encounter(encounter_id, outcome, details)


## A short line under the encounter (what just happened).
func say(text_value: String) -> void:
	toast(text_value)
