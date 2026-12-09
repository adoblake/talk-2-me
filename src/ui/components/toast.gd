class_name Toast
extends PanelContainer
## A short message that floats above the action buttons and fades away:
## "Can't afford", "Closed until 9 AM", "Saved". Never blocks input.

enum Kind { INFO, SUCCESS, ERROR }

const ICONS := {Kind.INFO: "i", Kind.SUCCESS: "OK", Kind.ERROR: "!"}
const COLORS := {Kind.INFO: Tokens.GOLD, Kind.SUCCESS: Tokens.GOOD, Kind.ERROR: Tokens.BAD}


## Show a toast on `host` (usually the current screen). Only one at a time.
static func show_on(host: Control, message: String, kind: Kind = Kind.INFO) -> Toast:
	for child in host.get_children():
		if child is Toast:
			child.queue_free()
	var toast := Toast.new()
	toast._build(message, kind)
	host.add_child(toast)
	return toast


func _build(message: String, kind: Kind) -> void:
	theme_type_variation = "ToastPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 50
	var row := UI.hbox(Tokens.SPACE_2)
	var icon := UI.label(ICONS[kind], "CaptionLabel")
	icon.add_theme_color_override("font_color", COLORS[kind])
	row.add_child(icon)
	row.add_child(UI.label(message))
	add_child(row)


func _ready() -> void:
	# Bottom centre, above the lower thumb zones.
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	var lift := Tokens.TAP_MASH + Tokens.SPACE_5 + Tokens.EDGE_GESTURE_INSET
	offset_top -= lift
	offset_bottom -= lift
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.0 if Settings.reduce_motion else 0.12)
	tween.tween_interval(Tokens.TOAST_SECONDS)
	tween.tween_property(self, "modulate:a", 0.0, 0.0 if Settings.reduce_motion else 0.25)
	tween.tween_callback(queue_free)
