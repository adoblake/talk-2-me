class_name MovementPad
extends Control
## Floating movement pad: it appears wherever the thumb lands inside this
## control's area, and the knob follows the thumb. `vector` is -1..1 on each axis.
## Place it over the lower-left zone (lower-right in left-handed mode).

signal moved(vector: Vector2)

const RADIUS := 40.0
const KNOB_RADIUS := 18.0
const DEAD_ZONE := 0.15

var vector := Vector2.ZERO
var _touch_index := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _touch_index == -1:
			_touch_index = touch.index
			_origin = touch.position
			_knob = _origin
			_set_vector(Vector2.ZERO)
			accept_event()
		elif not touch.pressed and touch.index == _touch_index:
			release()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index != _touch_index:
			return
		var offset := (drag.position - _origin).limit_length(RADIUS)
		_knob = _origin + offset
		var v := offset / RADIUS
		_set_vector(Vector2.ZERO if v.length() < DEAD_ZONE else v)
		accept_event()


func release() -> void:
	_touch_index = -1
	_set_vector(Vector2.ZERO)


func is_active() -> bool:
	return _touch_index != -1


func _notification(what: int) -> void:
	# Losing focus mid-drag (call, app switch) must not leave the player walking.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_VISIBILITY_CHANGED:
		release()


func _set_vector(v: Vector2) -> void:
	vector = v
	moved.emit(v)
	queue_redraw()


func _draw() -> void:
	if not is_active():
		return
	draw_circle(_origin, RADIUS, Color(Tokens.NAVY, 0.7))
	draw_arc(_origin, RADIUS, 0.0, TAU, 48, Tokens.GOLD, 2.0)
	draw_circle(_knob, KNOB_RADIUS, Tokens.INK)
