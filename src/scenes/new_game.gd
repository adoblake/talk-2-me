extends Screen
## Character creator, in 4 short steps with a live preview on the left:
## 1 Look (build, skin, hair, hair colour, face, outfit)
## 2 Name and pronouns (she / he / they, or your own)
## 3 Background (where you start, who you live with, your two Talents)
## 4 Summary, then "Start your year".
## Every step can go Back; nothing is saved until you start.

const STEPS := ["Look", "Name", "Background", "Ready?"]
const PRONOUNS := ["she/her", "he/him", "they/them"]

var _slot := 0
var _step := 0
var _look := {"body": 1, "skin": 2, "hair": 0, "hair_color": 1, "face": 0, "outfit": 0}
var _name := ""
var _pronouns := "they/them"
var _background := "hometown_kid"
var _preview: Chibi
var _step_label: Label
var _body: VBoxContainer
var _next: ActionButton
var _rng := RandomNumberGenerator.new()


func setup(p: Dictionary) -> void:
	super(p)
	_slot = int(p.get("slot", 0))


func build() -> void:
	var row := UI.hbox(Tokens.SPACE_4)
	safe.add_child(row)
	var left := UI.vbox(Tokens.SPACE_2)
	left.custom_minimum_size.x = 150
	var back := UI.button("Back", _on_back_pressed, ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(back)
	var frame := PanelContainer.new()
	frame.theme_type_variation = "PortraitPanel"
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview = Chibi.new()
	_preview.player = true
	_preview.custom_minimum_size = Vector2(Tokens.SPRITE_WORLD) * 2.5
	_preview.look = _look
	frame.add_child(_preview)
	left.add_child(frame)
	row.add_child(left)

	var right := UI.vbox(Tokens.SPACE_2)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_label = UI.label("", "HeadingLabel")
	right.add_child(_step_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body = UI.vbox(Tokens.SPACE_2)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	right.add_child(scroll)
	var footer := UI.hbox(Tokens.SPACE_3)
	footer.add_child(UI.spacer())
	_next = UI.button("Next", _on_next, ActionButton.Variant.PRIMARY, Tokens.TAP_MIN + Tokens.SPACE_2)
	_next.custom_minimum_size.x = 220
	footer.add_child(_next)
	right.add_child(footer)
	row.add_child(right)
	_show_step()


func _show_step() -> void:
	_step_label.text = "Step %d of %d: %s" % [_step + 1, STEPS.size(), STEPS[_step]]
	for child in _body.get_children():
		child.queue_free()
	_next.restore()
	match _step:
		0:
			_step_look()
			_next.text = "Next: name"
		1:
			_step_name()
			_next.text = "Next: background"
		2:
			_step_background()
			_next.text = "Next: summary"
		3:
			_step_summary()
			_next.text = "Start your year"


func _step_look() -> void:
	for key: String in Chibi.OPTION_COUNTS.keys():
		var row := UI.hbox(Tokens.SPACE_2)
		var name_label := UI.label(Chibi.OPTION_NAMES[key], "CaptionLabel")
		name_label.custom_minimum_size.x = 96
		name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(name_label)
		row.add_child(UI.button("<", _cycle.bind(key, -1), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN))
		var value := UI.label(_option_name(key), "")
		value.custom_minimum_size.x = 130
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(value)
		row.add_child(UI.button(">", _cycle.bind(key, 1), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN))
		_body.add_child(row)
	_body.add_child(UI.button("Shuffle", _shuffle, ActionButton.Variant.SECONDARY, Tokens.TAP_MIN))


func _option_name(key: String) -> String:
	var i := Chibi.pick(_look, key)
	match key:
		"body":
			return Chibi.BODY_NAMES[i]
		"hair":
			return Chibi.HAIR_NAMES[i]
		"face":
			return Chibi.FACE_NAMES[i]
		"outfit":
			return Chibi.OUTFIT_NAMES[i]
	return "%d of %d" % [i + 1, Chibi.OPTION_COUNTS[key]]


func _cycle(key: String, direction: int) -> void:
	_look[key] = posmod(int(_look.get(key, 0)) + direction, Chibi.OPTION_COUNTS[key])
	_preview.look = _look.duplicate()
	_show_step()


func _shuffle() -> void:
	_rng.randomize()
	_look = Chibi.random_look(_rng)
	_preview.look = _look.duplicate()
	_show_step()


func _step_name() -> void:
	_body.add_child(UI.label("Your name", "CaptionLabel"))
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "Alex"
	name_edit.max_length = 16
	name_edit.text = _name
	name_edit.custom_minimum_size.y = Tokens.TAP_MIN
	name_edit.text_changed.connect(func(t: String) -> void: _name = t)
	_body.add_child(name_edit)
	_body.add_child(UI.label("Pronouns", "CaptionLabel"))
	var row := UI.hbox(Tokens.SPACE_2)
	for p: String in PRONOUNS:
		var b := UI.button(p, _set_pronouns.bind(p), ActionButton.Variant.PRIMARY if _pronouns == p else ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
		row.add_child(b)
	_body.add_child(row)
	var custom := LineEdit.new()
	custom.placeholder_text = "Or type your own (e.g. xe/xem)"
	custom.max_length = 16
	custom.text = "" if _pronouns in PRONOUNS else _pronouns
	custom.custom_minimum_size.y = Tokens.TAP_MIN
	custom.text_changed.connect(func(t: String) -> void:
		if t.strip_edges() != "":
			_pronouns = t.strip_edges())
	_body.add_child(custom)
	_body.add_child(UI.label("Used in dialogue. You can't change these later in the MVP.", "MutedLabel", true))
	name_edit.grab_focus.call_deferred()


func _set_pronouns(p: String) -> void:
	_pronouns = p
	_show_step()


func _step_background() -> void:
	for id: String in Backgrounds.ORDER:
		var bg := Backgrounds.get_background(id)
		var talents: Array[String] = []
		for t: String in bg["talents"]:
			talents.append(Talents.get_talent(t)["name"])
		var text_value := "%s\n%s · %s · $%d\nTalents: %s" % [bg["name"], bg["lives_with"], Backgrounds.lean_label(id), bg["cash"], ", ".join(talents)]
		var b := UI.button(text_value, _set_background.bind(id),
			ActionButton.Variant.PRIMARY if id == _background else ActionButton.Variant.SECONDARY, Tokens.TAP_ACTION)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_body.add_child(b)


func _set_background(id: String) -> void:
	_background = id
	_show_step()


func _step_summary() -> void:
	var bg := Backgrounds.get_background(_background)
	var shown_name := _name.strip_edges() if _name.strip_edges() != "" else "Alex"
	_body.add_child(UI.label("%s (%s)" % [shown_name, _pronouns], "HeadingLabel"))
	_body.add_child(UI.label("%s. %s, in %s." % [bg["name"], bg["lives_with"], Districts.display_name(bg["district"])], "", true))
	_body.add_child(UI.label("Starts with $%d and %s." % [bg["cash"], Backgrounds.lean_label(_background)], "", true))
	_body.add_child(UI.label("One year in Port Halden. Three goals: land a job, move out, find someone.", "MutedLabel", true))


func _on_next() -> void:
	if _step < STEPS.size() - 1:
		_step += 1
		_show_step()
		return
	_next.set_loading(true)
	Story.start_new_game(_background, _name, _pronouns, _look)
	if not SaveManager.save_to(_slot):
		_next.set_loading(false)
		toast("Couldn't save to that slot. Check your storage space.", Toast.Kind.ERROR)
		return
	Router.go("city", {}, false, true)


func _on_back_pressed() -> void:
	if not on_back():
		Router.back()


func on_back() -> bool:
	if _step > 0:
		_step -= 1
		_show_step()
		return true
	return false
