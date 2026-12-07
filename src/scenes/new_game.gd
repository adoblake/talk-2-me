extends Screen
## Minimal new-game flow for the foundation: pick a Background, start the year.
## The full character creator (look, name, pronouns) replaces this later.

var _slot := 0
var _selected := "hometown_kid"
var _cards := {}
var _start: ActionButton


func setup(p: Dictionary) -> void:
	super(p)
	_slot = int(p.get("slot", 0))


func build() -> void:
	var column := UI.vbox(Tokens.SPACE_3)
	safe.add_child(column)

	var header := UI.hbox(Tokens.SPACE_3)
	header.add_child(back_button())
	var title := UI.label("Choose your Background", "HeadingLabel")
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	column.add_child(header)

	# Three cards side by side: landscape has the width, not the height.
	var cards := UI.hbox(Tokens.SPACE_3)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(cards)
	for id: String in Backgrounds.ORDER:
		var card := _make_card(id)
		cards.add_child(card)
		_cards[id] = card

	var footer := UI.hbox(Tokens.SPACE_3)
	footer.add_child(UI.spacer())
	_start = UI.button("Start your year", _on_start, ActionButton.Variant.PRIMARY)
	_start.custom_minimum_size.x = 220
	footer.add_child(_start)
	column.add_child(footer)
	_select(_selected)


func _make_card(id: String) -> Button:
	var bg := Backgrounds.get_background(id)
	# The whole card is one big tap target; its text is laid out inside.
	var card := Button.new()
	card.toggle_mode = true
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.focus_mode = Control.FOCUS_ALL
	card.pressed.connect(_select.bind(id))
	var text := UI.vbox(Tokens.SPACE_1)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, Tokens.SPACE_3)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(UI.label(bg["name"], "HeadingLabel", true))
	text.add_child(UI.label(bg["lives_with"], "", true))
	text.add_child(UI.label(Backgrounds.lean_label(id), "CaptionLabel"))
	text.add_child(UI.label("Starts with $%d" % bg["cash"], "MutedLabel"))
	for child in text.get_children():
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(text)
	return card


func _select(id: String) -> void:
	_selected = id
	for key: String in _cards.keys():
		var card: Button = _cards[key]
		# A pressed toggle draws the tomato frame: the accent marks the current choice.
		card.set_pressed_no_signal(key == id)
	_start.text = "Start as %s" % Backgrounds.get_background(id)["name"]


func _on_start() -> void:
	_start.set_loading(true)
	GameState.new_game(_selected)
	if not SaveManager.save_to(_slot):
		_start.set_loading(false)
		toast("Couldn't create the save. Check free space.", Toast.Kind.ERROR)
		return
	Router.go("city", {}, false, true)
