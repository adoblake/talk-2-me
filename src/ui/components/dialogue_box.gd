class_name DialogueBox
extends Control
## Story lines at the bottom of the screen, one at a time, with a typewriter
## effect that follows the Text speed setting (or Instant text). Tap anywhere,
## or press Act / Enter, to finish the line, then again for the next one.
## While open it covers the screen, so a tap meant for "next" never walks the
## player or presses a button underneath.

signal finished

const SPEEDS := {"slow": 30.0, "normal": 60.0, "fast": 120.0}

var _lines: Array = []
var _name: Label
var _text: Label
var _hint: Label
var _shown := 0.0
var _portrait: Chibi


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	z_index = 30
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = Tokens.EDGE_GESTURE_INSET
	panel.offset_right = -Tokens.EDGE_GESTURE_INSET
	panel.offset_bottom = -Tokens.EDGE_GESTURE_INSET
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(panel)
	var row := UI.hbox(Tokens.SPACE_3)
	panel.add_child(row)
	_portrait = Chibi.new()
	_portrait.portrait = true
	_portrait.custom_minimum_size = Vector2(Tokens.PORTRAIT)
	row.add_child(_portrait)
	var column := UI.vbox(Tokens.SPACE_1)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	_name = UI.label("", "HeadingLabel")
	column.add_child(_name)
	_text = UI.label("", "", true)
	_text.custom_minimum_size = Vector2(200, Tokens.TYPE_BODY * 3)
	column.add_child(_text)
	_hint = UI.label("Tap to continue", "MutedLabel")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_hint)


## Lines: [{"who": String, "text": String, "look": Dictionary (optional)}].
func play(lines: Array) -> void:
	_lines = lines.duplicate()
	if _lines.is_empty():
		finished.emit()
		return
	visible = true
	_next()


func is_playing() -> bool:
	return visible


func _next() -> void:
	if _lines.is_empty():
		visible = false
		finished.emit()
		return
	var line: Dictionary = _lines.pop_front()
	var who: String = line.get("who", "")
	_name.text = who
	_name.visible = who != ""
	var look: Dictionary = line.get("look", _look_for(who))
	_portrait.visible = not look.is_empty()
	_portrait.look = look
	_text.text = line.get("text", "")
	_shown = 0.0
	_text.visible_characters = 0
	if Settings.get_value("instant_text"):
		_text.visible_characters = -1
	_update_hint()


func _look_for(who: String) -> Dictionary:
	for id: String in Characters.ALL.keys():
		if Characters.display_name(id) == who:
			return Characters.look(id)
	return {}


func _process(delta: float) -> void:
	if not visible or _text.visible_characters == -1:
		return
	_shown += delta * float(SPEEDS.get(Settings.get_value("text_speed"), 60.0))
	if _shown >= _text.text.length():
		_text.visible_characters = -1
		_update_hint()
	else:
		_text.visible_characters = int(_shown)


func _update_hint() -> void:
	_hint.text = "Tap to continue" if _text.visible_characters == -1 else "Tap to skip"


func advance() -> void:
	if _text.visible_characters != -1:
		_text.visible_characters = -1
		_update_hint()
	else:
		_next()


func _gui_input(event: InputEvent) -> void:
	var tapped := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		tapped = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		tapped = touch.pressed and touch.index > 0
	if tapped:
		advance()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("act") or event.is_action_pressed("ui_accept")):
		advance()
		get_viewport().set_input_as_handled()
