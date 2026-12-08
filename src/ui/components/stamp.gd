class_name Stamp
extends Label
## A big full-screen word that slams in and fades: "Excuse Me!!",
## "Let's Try It!!", "K.O.!", "Deal!". With Reduce motion it just appears
## and disappears, with no scaling.


static func show_on(host: Control, text_value: String, color: Color = Tokens.GOLD, hold: float = 0.7) -> Stamp:
	for child in host.get_children():
		if child is Stamp:
			child.queue_free()
	var stamp := Stamp.new()
	stamp.text = text_value
	stamp.theme_type_variation = "DisplayLabel"
	stamp.add_theme_font_size_override("font_size", Tokens.TYPE_DISPLAY * 2)
	stamp.add_theme_color_override("font_color", color)
	stamp.add_theme_color_override("font_outline_color", Tokens.NAVY_DEEP)
	stamp.add_theme_constant_override("outline_size", Tokens.SPACE_2)
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.z_index = 60
	stamp.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(stamp)
	stamp._animate(hold)
	return stamp


func _animate(hold: float) -> void:
	pivot_offset = get_viewport_rect().size / 2.0
	var tween := create_tween()
	if Settings.reduce_motion:
		tween.tween_interval(hold + 0.3)
	else:
		scale = Vector2(1.8, 1.8)
		modulate.a = 0.0
		tween.set_parallel(true)
		tween.tween_property(self, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(self, "modulate:a", 1.0, 0.1)
		tween.set_parallel(false)
		tween.tween_interval(hold)
		tween.tween_property(self, "modulate:a", 0.0, 0.25)
	tween.tween_callback(queue_free)
