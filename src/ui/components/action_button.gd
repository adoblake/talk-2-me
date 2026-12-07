class_name ActionButton
extends Button
## The one button component. Covers every state the doc asks for:
## default, hover, pressed, focus, disabled (with a reason), and loading.
## Also accepts a second finger (multi-touch), so a thumb on the movement pad
## doesn't stop the other thumb pressing Act or Hit.

enum Variant { SECONDARY, PRIMARY, MASH }

@export var variant: Variant = Variant.SECONDARY:
	set(value):
		variant = value
		_apply_variant()
@export var tap_height := Tokens.TAP_ACTION:
	set(value):
		tap_height = maxi(value, Tokens.TAP_MIN)  # never below the minimum tap size
		_apply_size()

var _base_text := ""
var _touch_index := -1


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_text = false
	_apply_variant()
	_apply_size()


func _ready() -> void:
	resized.connect(func() -> void: pivot_offset = size / 2.0)
	button_down.connect(_on_down)
	button_up.connect(_on_up)


## Grey the button out and say why ("Used up", "No items"), never just grey.
func set_unavailable(reason: String) -> void:
	if _base_text == "":
		_base_text = text
	disabled = true
	text = "%s · %s" % [_base_text, reason] if reason != "" else _base_text


func set_loading(loading: bool) -> void:
	if loading:
		if _base_text == "":
			_base_text = text
		text = "…"
		disabled = true
	else:
		restore()


## Back to the normal, enabled state.
func restore() -> void:
	if _base_text != "":
		text = _base_text
		_base_text = ""
	disabled = false


func _gui_input(event: InputEvent) -> void:
	# The first finger arrives as an emulated mouse click and Button handles it.
	# Extra fingers only arrive as touch events, so handle those here.
	if disabled or not event is InputEventScreenTouch:
		return
	var touch := event as InputEventScreenTouch
	if touch.index == 0:
		return
	if touch.pressed and _touch_index == -1:
		_touch_index = touch.index
		button_down.emit()
		accept_event()
	elif not touch.pressed and touch.index == _touch_index:
		_touch_index = -1
		button_up.emit()
		pressed.emit()
		accept_event()


func _on_down() -> void:
	Settings.buzz()
	if not Settings.reduce_motion:
		scale = Vector2.ONE * Tokens.PRESS_SCALE


func _on_up() -> void:
	scale = Vector2.ONE


func _apply_variant() -> void:
	match variant:
		Variant.PRIMARY:
			theme_type_variation = "PrimaryButton"
		Variant.MASH:
			theme_type_variation = "MashButton"
			tap_height = Tokens.TAP_MASH
		_:
			theme_type_variation = ""


func _apply_size() -> void:
	custom_minimum_size.y = tap_height
	if variant == Variant.MASH:
		custom_minimum_size.x = tap_height
	else:
		custom_minimum_size.x = maxi(int(custom_minimum_size.x), Tokens.TAP_MIN)
