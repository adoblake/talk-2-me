extends Screen
## Settings: accessibility first. Every option is a full-width 64 pt row.

const TOGGLES := [
	["left_handed", "Left-handed controls", "Swaps the left and right control sides."],
	["reduce_motion", "Reduce motion", "No screen shake, flashes or fades."],
	["auto_mash", "Auto-mash in Battles", "Hold Hit to attack at a steady rate."],
	["instant_text", "Instant text", "Dialogue appears all at once."],
	["haptics", "Vibration", "A short buzz on button presses."],
]
const TEXT_SIZE_LABELS := ["Standard", "Large", "Largest"]

var _size_buttons: Array[ActionButton] = []


func build() -> void:
	var column := UI.vbox(Tokens.SPACE_3)
	safe.add_child(column)

	var header := UI.hbox(Tokens.SPACE_3)
	header.add_child(back_button())
	var title := UI.label("Settings", "HeadingLabel")
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	header.add_child(UI.spacer())
	header.add_child(UI.button("Reset", _on_reset, ActionButton.Variant.SECONDARY, Tokens.TAP_MIN))
	column.add_child(header)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var rows := UI.vbox(Tokens.SPACE_2)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)

	# Text size: three choices shown side by side, current one highlighted.
	var size_row := UI.hbox(Tokens.SPACE_2)
	var size_label := UI.label("Text size", "CaptionLabel")
	size_label.custom_minimum_size.x = 120
	size_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	size_row.add_child(size_label)
	for i in Settings.TEXT_SCALES.size():
		var b := UI.button(TEXT_SIZE_LABELS[i], _on_text_size.bind(i), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_size_buttons.append(b)
		size_row.add_child(b)
	rows.add_child(size_row)
	_refresh_text_size()

	for entry: Array in TOGGLES:
		var toggle := CheckButton.new()
		toggle.text = "%s  ·  %s" % [entry[1], entry[2]]
		toggle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		toggle.custom_minimum_size.y = Tokens.TAP_ACTION
		toggle.button_pressed = bool(Settings.get_value(entry[0]))
		toggle.toggled.connect(func(on: bool) -> void: Settings.set_value(entry[0], on))
		rows.add_child(toggle)

	rows.get_child(0).get_child(1).grab_focus.call_deferred()


func _on_text_size(index: int) -> void:
	Settings.set_value("text_scale", Settings.TEXT_SCALES[index])
	_refresh_text_size()


func _refresh_text_size() -> void:
	for i in _size_buttons.size():
		var current: bool = is_equal_approx(Settings.text_scale, Settings.TEXT_SCALES[i])
		_size_buttons[i].variant = ActionButton.Variant.PRIMARY if current else ActionButton.Variant.SECONDARY


func _on_reset() -> void:
	Settings.reset_to_defaults()
	Router.go("settings", {}, false)  # rebuild with default values
