class_name SafeArea
extends MarginContainer
## Keeps HUD and buttons clear of the notch / Dynamic Island, the home
## indicator and the edge-swipe gesture zones. Art can run edge to edge behind
## it; anything inside this container can't.
##
## Margins = the larger of the OS safe-area inset and our own minimum:
## 24 pt from the sides and bottom (edge gestures), 8 pt from the top.

const MIN_TOP := Tokens.SPACE_2
const MIN_SIDE := Tokens.EDGE_GESTURE_INSET
const MIN_BOTTOM := Tokens.EDGE_GESTURE_INSET


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_update)
	_update()


func _update() -> void:
	var insets := _os_insets()
	add_theme_constant_override("margin_left", maxi(MIN_SIDE, insets[0]))
	add_theme_constant_override("margin_top", maxi(MIN_TOP, insets[1]))
	add_theme_constant_override("margin_right", maxi(MIN_SIDE, insets[2]))
	add_theme_constant_override("margin_bottom", maxi(MIN_BOTTOM, insets[3]))


## [left, top, right, bottom] OS insets in game px. Zero on desktop.
func _os_insets() -> Array[int]:
	if not OS.has_feature("mobile"):
		return [0, 0, 0, 0]
	var screen := Vector2(DisplayServer.screen_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var view := get_viewport_rect().size
	if screen.x <= 0 or screen.y <= 0:
		return [0, 0, 0, 0]
	var to_game := view / screen  # screen px -> game px
	return [
		ceili(safe.position.x * to_game.x),
		ceili(safe.position.y * to_game.y),
		ceili((screen.x - safe.end.x) * to_game.x),
		ceili((screen.y - safe.end.y) * to_game.y),
	]
