extends Screen
## Discussion layout shell, from the Mobile layout wireframe:
## meters along the top, the opponent in the centre, their line in a dialogue
## box along the bottom middle, your portrait lower left, and the 4 actions as
## a 2 x 2 grid under the right thumb. Answer swaps the grid for 3 replies.
## Meter changes here are placeholders to show states, not the real rules.

const LINE := "So, tell me why you want to work here."
const REPLIES := [
	["warm", "Warm", "I love what you make."],
	["sharp", "Sharp", "I can fix your scheduling."],
	["bold", "Bold", "I'd be your best hire."],
]

var _impression: Meter
var _composure: Meter
var _turn_label: Label
var _turn := 1
var _actions: GridContainer
var _replies: VBoxContainer
var _pause: PauseMenu


func build() -> void:
	var column := UI.vbox(Tokens.SPACE_3)
	safe.add_child(column)

	# Top edge: read-only meters + Pause in the top-right corner.
	var top := UI.hbox(Tokens.SPACE_3)
	column.add_child(top)
	_impression = _meter("Impression", Tokens.METER_IMPRESSION, 20)
	_composure = _meter("Composure", Tokens.METER_COMPOSURE, 80)
	top.add_child(_impression)
	top.add_child(_composure)
	_turn_label = UI.label("", "CaptionLabel")
	top.add_child(_turn_label)
	top.add_child(UI.spacer())
	top.add_child(UI.button("Pause", func() -> void: _pause.open(), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN))

	# Centre: the opponent, large.
	var middle := CenterContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(UI.placeholder(Vector2(64, 96), Tokens.INK_MUTED, "Hiring manager"))
	column.add_child(middle)

	# Bottom: your portrait | dialogue box | action grid.
	var bottom := UI.hbox(Tokens.SPACE_3)
	column.add_child(bottom)
	var portrait := PanelContainer.new()
	portrait.theme_type_variation = "PortraitPanel"
	portrait.size_flags_vertical = Control.SIZE_SHRINK_END
	portrait.add_child(UI.placeholder(Vector2(Tokens.PORTRAIT), Tokens.ACCENT, "You"))
	bottom.add_child(portrait)

	var dialogue := UI.window("Ms. Okafor")
	dialogue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue.size_flags_vertical = Control.SIZE_SHRINK_END
	UI.window_body(dialogue).add_child(UI.label(LINE, "", true))
	bottom.add_child(dialogue)

	var right := Control.new()
	right.custom_minimum_size = Vector2(2 * 136 + Tokens.SPACE_2, 2 * Tokens.TAP_ACTION + Tokens.SPACE_2)
	right.size_flags_vertical = Control.SIZE_SHRINK_END
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(right)
	if Settings.left_handed:
		bottom.move_child(right, 0)
		bottom.move_child(portrait, 2)

	_actions = GridContainer.new()
	_actions.columns = 2
	_actions.set_anchors_preset(Control.PRESET_FULL_RECT)
	_actions.add_theme_constant_override("h_separation", Tokens.SPACE_2)
	_actions.add_theme_constant_override("v_separation", Tokens.SPACE_2)
	right.add_child(_actions)
	for entry: Array in [["Answer", _show_replies], ["Read", _on_read], ["Steady", _on_steady], ["Item", Callable()]]:
		var b := ActionButton.new()
		b.text = entry[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if entry[1].is_valid():
			b.pressed.connect(entry[1])
		_actions.add_child(b)
	(_actions.get_child(0) as ActionButton).variant = ActionButton.Variant.PRIMARY
	(_actions.get_child(3) as ActionButton).set_unavailable("No items")  # empty state

	# Replies sit in the same spot, growing upward if large text makes them wrap.
	_replies = UI.vbox(Tokens.SPACE_1)
	_replies.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE)
	_replies.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_replies.visible = false
	right.add_child(_replies)
	for reply: Array in REPLIES:
		var b := UI.button("%s  %s" % [reply[1].to_upper(), reply[2]], _on_reply.bind(reply[0]),
			ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = false
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# Tone = colour AND a text label, so it never relies on colour alone.
		b.add_theme_color_override("font_color", Tokens.TONE_COLORS[reply[0]])
		b.add_theme_color_override("font_hover_color", Tokens.TONE_COLORS[reply[0]])
		_replies.add_child(b)

	_pause = PauseMenu.new()
	_pause.add_option("Resume", func() -> void: _pause.close(), true)
	_pause.add_option("Leave lab", func() -> void: Router.back())
	add_child(_pause)
	_update_turn()
	_actions.get_child(0).grab_focus.call_deferred()


func _meter(title: String, color: Color, start: int) -> Meter:
	var m := Meter.new()
	m.title = title
	m.bar_color = color
	m.custom_minimum_size.x = 140
	m.set_value_silently(start)
	return m


func _show_replies() -> void:
	_actions.visible = false
	_replies.visible = true
	_replies.get_child(0).grab_focus()


func _close_replies() -> void:
	_replies.visible = false
	_actions.visible = true
	_actions.get_child(0).grab_focus()


func _on_reply(tone: String) -> void:
	_close_replies()
	_impression.value += 15 if tone == "warm" else 8
	_composure.value -= 0 if tone == "warm" else 10
	_next_turn()


func _on_read() -> void:
	toast("They want: someone calm under pressure.")
	_next_turn()


func _on_steady() -> void:
	_composure.value += 12
	_next_turn()


func _next_turn() -> void:
	_turn += 1
	_update_turn()
	if _impression.value >= _impression.max_value:
		toast("Deal!", Toast.Kind.SUCCESS)
	elif _composure.value <= 0:
		toast("They didn't like that. Try again later.", Toast.Kind.ERROR)


func _update_turn() -> void:
	_turn_label.text = "Turn %d/6" % mini(_turn, 6)


func on_back() -> bool:
	if _replies.visible:
		_close_replies()  # back out of the reply list first
		return true
	if _pause.is_open():
		_pause.close()
	else:
		_pause.open()  # a Discussion never times out; Back pauses
	return true
