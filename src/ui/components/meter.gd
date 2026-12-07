class_name Meter
extends Control
## A labelled bar: Impression, Composure, Stamina, Energy, Power...
## Always shows its name and number as well as its colour, so colour is never
## the only signal. Shakes on a drop (unless the player turned on reduce motion).

@export var title := "Meter"
@export var max_value := 100
@export var bar_color := Tokens.GOLD
@export var show_number := true
@export var bar_height := 8

var value := 0:
	set(v):
		var previous := value
		value = clampi(v, 0, max_value)
		queue_redraw()
		if value < previous and is_inside_tree() and not _silent:
			_shake()

var _shake_x := 0.0
var _silent := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(120, Tokens.TYPE_CAPTION + Tokens.SPACE_1 + 8 + 2)


## Set without the drop shake (e.g. when loading or resetting a meter).
func set_value_silently(v: int) -> void:
	_silent = true
	value = v
	_silent = false


func _draw() -> void:
	var font := get_theme_font("font", "CaptionLabel")
	var font_size := get_theme_font_size("font_size", "CaptionLabel")
	var ascent := font.get_ascent(font_size)
	var x := _shake_x

	draw_string(font, Vector2(x, ascent), title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Tokens.INK)
	if show_number:
		var number := "%d/%d" % [value, max_value]
		draw_string(font, Vector2(x, ascent), number, HORIZONTAL_ALIGNMENT_RIGHT, size.x, font_size, Tokens.INK)

	var bar_top := font.get_height(font_size) + Tokens.SPACE_1
	var frame := Rect2(x, bar_top, size.x, bar_height + 2)
	draw_rect(frame, Tokens.NAVY_DEEP)
	draw_rect(frame, Tokens.GOLD, false, 1.0)
	var ratio := 0.0 if max_value <= 0 else float(value) / max_value
	var fill_w := floorf((size.x - 2) * ratio)
	if fill_w > 0:
		draw_rect(Rect2(x + 1, bar_top + 1, fill_w, bar_height), bar_color)


func _get_minimum_size() -> Vector2:
	var font := get_theme_font("font", "CaptionLabel")
	var font_size := get_theme_font_size("font_size", "CaptionLabel")
	return Vector2(custom_minimum_size.x, font.get_height(font_size) + Tokens.SPACE_1 + bar_height + 2)


func _shake() -> void:
	if Settings.reduce_motion:
		return
	var tween := create_tween()
	var from := 0.0
	for offset: float in [3.0, -3.0, 2.0, -1.0, 0.0]:
		tween.tween_method(_set_shake, from, offset, 0.03)
		from = offset


func _set_shake(x: float) -> void:
	_shake_x = x
	queue_redraw()
