class_name PauseMenu
extends Control
## Full-screen pause overlay. Pausing freezes the game tree; this menu keeps
## running. Screens add their own options with add_option().

signal opened
signal closed

var _list: VBoxContainer
var _first: Control


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	z_index = 40
	var dim := ColorRect.new()
	dim.color = Color(Tokens.NAVY_DEEP, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)  # also swallows taps meant for the paused scene

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := UI.window("Paused")
	panel.custom_minimum_size.x = 280
	center.add_child(panel)
	_list = UI.window_body(panel)


func add_option(text: String, action: Callable, primary: bool = false) -> ActionButton:
	var b := UI.button(text, action,
		ActionButton.Variant.PRIMARY if primary else ActionButton.Variant.SECONDARY, Tokens.TAP_MIN + Tokens.SPACE_2)
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	_list.add_child(b)
	if _first == null:
		_first = b
	return b


func open() -> void:
	if visible:
		return
	visible = true
	get_tree().paused = true
	if _first != null:
		_first.grab_focus()
	opened.emit()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	closed.emit()


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	# The paused screen can't hear input, so the menu closes itself on Esc / Start.
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		close()
		get_viewport().set_input_as_handled()
