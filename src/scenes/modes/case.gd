extends EncounterScreen
## Evidence Case (car deals, apartment hearings, heart-to-hearts).
## Mobile layout: their statement in the centre; swipe it (or tap the arrows)
## to move between statements. Left thumb: Binder, Read, Steady.
## Right thumb: Press ("Excuse Me!!") and Present ("Let's Try It!!").
## The Credibility meter sits top right: 5 wrong presents and the deal falls through.

var engine: CaseEngine
var _cred: Meter
var _speaker: Label
var _portrait: Chibi
var _statement: Label
var _status: Label
var _counter: Label
var _log: Label
var _press: ActionButton
var _present: ActionButton
var _read: ActionButton
var _steady: ActionButton
var _menu: PanelContainer
var _swipe_from := Vector2.ZERO
var _phase_seen := 0


func default_encounter() -> String:
	return "car_case"


func build_encounter() -> void:
	engine = CaseEngine.from_game(encounter)
	var column := UI.vbox(Tokens.SPACE_2)
	safe.add_child(column)
	_cred = Meter.new()
	_cred.title = "Credibility"
	_cred.bar_color = Tokens.METER_COMPOSURE
	_cred.custom_minimum_size.x = 140
	column.add_child(header(_cred))

	var middle := UI.hbox(Tokens.SPACE_3)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(middle)
	var who := UI.vbox(Tokens.SPACE_1)
	var frame := PanelContainer.new()
	frame.theme_type_variation = "PortraitPanel"
	_portrait = Chibi.new()
	_portrait.portrait = true
	_portrait.custom_minimum_size = Vector2(Tokens.PORTRAIT)
	frame.add_child(_portrait)
	who.add_child(frame)
	_speaker = UI.label("", "CaptionLabel", true)
	_speaker.custom_minimum_size.x = Tokens.PORTRAIT.x
	who.add_child(_speaker)
	middle.add_child(who)

	# The statement card: swipe left / right to move between statements.
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(_on_card_input)
	var card_body := UI.vbox(Tokens.SPACE_2)
	card.add_child(card_body)
	var nav := UI.hbox(Tokens.SPACE_2)
	var prev := UI.button("<", func() -> void: _step(-1), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
	nav.add_child(prev)
	_counter = UI.label("", "CaptionLabel")
	_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nav.add_child(_counter)
	nav.add_child(UI.button(">", func() -> void: _step(1), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN))
	card_body.add_child(nav)
	_statement = UI.label("", "", true)
	_statement.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_body.add_child(_statement)
	_status = UI.label("", "MutedLabel", true)
	card_body.add_child(_status)
	middle.add_child(card)

	_log = UI.label("", "MutedLabel", true)
	_log.custom_minimum_size.y = Tokens.TYPE_CAPTION * 2 + Tokens.SPACE_1
	column.add_child(_log)

	var controls := UI.hbox(Tokens.SPACE_3)
	column.add_child(controls)
	var left := UI.hbox(Tokens.SPACE_2)
	left.add_child(UI.button("Binder", _open_binder.bind(false), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN))
	_read = UI.button("Read", _on_read, ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
	left.add_child(_read)
	_steady = UI.button("Steady", _on_steady, ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
	left.add_child(_steady)
	var right := UI.hbox(Tokens.SPACE_2)
	_press = UI.button("Press", _on_press, ActionButton.Variant.SECONDARY, Tokens.TAP_ACTION)
	_press.custom_minimum_size.x = 120
	right.add_child(_press)
	_present = UI.button("Present", _open_binder.bind(true), ActionButton.Variant.PRIMARY, Tokens.TAP_ACTION)
	_present.custom_minimum_size.x = 140
	right.add_child(_present)
	if Settings.left_handed:
		controls.add_child(right)
		controls.add_child(UI.spacer())
		controls.add_child(left)
	else:
		controls.add_child(left)
		controls.add_child(UI.spacer())
		controls.add_child(right)
	_refresh()


func intro_lines() -> Array:
	var lines: Array = [{"who": "", "text": str(encounter.get("title", ""))}]
	if not GameState.has_flag("case_tutorial"):
		GameState.set_flag("case_tutorial")
		lines.append({"who": "", "text": "They'll make claims. Swipe between them. Press a claim to hear more: sometimes it gives you new Evidence."})
		lines.append({"who": "", "text": "When a claim is shaky, Present the Evidence that proves it wrong. A wrong guess costs Credibility."})
	if encounter.get("memories", false):
		lines.append({"who": "", "text": "Your binder holds what you've learned on dates. Remember what matters to them."})
	return lines


func _refresh() -> void:
	_cred.max_value = Balance.CREDIBILITY
	_cred.value = engine.credibility
	var phase: Dictionary = engine.phases[engine.phase]
	_speaker.text = engine.speaker()
	_portrait.look = phase.get("look", encounter.get("opponent_look", {}))
	var s := engine.statement()
	_counter.text = "Claim %d of %d" % [engine.index + 1, engine.statements().size()]
	_statement.text = "\"%s\"" % s["text"]
	var notes: Array[String] = []
	if engine.is_broken(engine.index):
		notes.append("Broken: you proved it wrong.")
	elif engine.hinted == engine.index:
		notes.append("! Sounds shaky")
	if engine.is_pressed(engine.index) and s.has("press"):
		notes.append("They said: %s" % s["press"])
	_status.text = "\n".join(notes)
	_read.restore()
	_read.text = "Read (%d)" % engine.reads_left
	if engine.reads_left <= 0:
		_read.set_unavailable("Used")
	_steady.restore()
	if engine.steady_left <= 0:
		_steady.set_unavailable("Used")
	elif engine.credibility >= Balance.CREDIBILITY:
		_steady.set_unavailable("Full")
	_present.restore()
	if engine.is_broken(engine.index):
		_present.set_unavailable("Broken")
	elif engine.binder.is_empty():
		_present.set_unavailable("Empty binder")


func _step(direction: int) -> void:
	if finished:
		return
	engine.next_statement(direction)
	_refresh()


func _on_card_input(event: InputEvent) -> void:
	# Swipe the statement card to change statements.
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_swipe_from = mb.position
		else:
			var dx := mb.position.x - _swipe_from.x
			if absf(dx) > 48.0:
				_step(-1 if dx > 0 else 1)


func _on_press() -> void:
	if finished:
		return
	Stamp.show_on(self, "Excuse Me!!", Tokens.GOLD, 0.4)
	var text_value := engine.press()
	_log.text = text_value
	if engine.last.has("revealed"):
		toast("New Evidence: %s" % Items.item_name(engine.last["revealed"]), Toast.Kind.SUCCESS)
	_refresh()


func _on_read() -> void:
	var i := engine.read()
	if i >= 0:
		engine.select(i)
		_log.text = engine.history[-1]
	_refresh()


func _on_steady() -> void:
	if engine.steady():
		_log.text = engine.history[-1]
	_refresh()


func _present_evidence(id: String) -> void:
	_close_menu()
	if finished:
		return
	Stamp.show_on(self, "Let's Try It!!", Tokens.ACCENT, 0.4)
	var phase_before := engine.phase
	var correct := engine.present(id)
	_log.text = engine.history[-1]
	if correct:
		toast("Contradiction!", Toast.Kind.SUCCESS)
	else:
		Settings.buzz(30)
		toast("That doesn't prove anything here.", Toast.Kind.ERROR)
	if engine.phase != phase_before:
		dialogue.play([{"who": "", "text": str(engine.phases[engine.phase].get("intro", "Round two!"))}])
	_refresh()
	if engine.outcome != "":
		var lines: Array[String] = []
		if engine.outcome == "won":
			lines.append("Every shaky claim broken. Impression %d%%." % engine.impression())
		else:
			var missing := engine.missing_evidence()
			if not missing.is_empty():
				var names: Array[String] = []
				for m in missing:
					names.append(Items.item_name(str(m)))
				lines.append("Evidence you could have used: %s." % ", ".join(names))
		finish(engine.outcome, {"missing": engine.missing_evidence()}, lines)


func _open_binder(presenting: bool) -> void:
	if finished:
		return
	_close_menu()
	_menu = UI.window("Present Evidence" if presenting else "Your binder")
	_menu.custom_minimum_size = Vector2(440, 0)
	_menu.z_index = 20
	var body := UI.window_body(_menu)
	if presenting:
		body.add_child(UI.label("Against: \"%s\"" % engine.statement()["text"], "MutedLabel", true))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 180
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := UI.vbox(Tokens.SPACE_2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	body.add_child(scroll)
	if engine.binder.is_empty():
		list.add_child(UI.label("Your binder is empty. Press their claims, or gather Evidence around town before a case.", "", true))
	for id in engine.binder:
		var label := Items.item_name(str(id))
		var detail := _evidence_text(str(id))
		if presenting:
			var b := UI.button("%s · %s" % [label, detail], _present_evidence.bind(str(id)), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			list.add_child(b)
		else:
			list.add_child(UI.label(label, "CaptionLabel"))
			list.add_child(UI.label(detail, "MutedLabel", true))
	var close := UI.button("Cancel" if presenting else "Close", _close_menu, ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
	body.add_child(close)
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	close.grab_focus.call_deferred()


func _evidence_text(id: String) -> String:
	if Items.EVIDENCE.has(id):
		return Items.EVIDENCE[id]["text"]
	var memory := Characters.memory(id)
	return memory.get("text", "")


func _close_menu() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null


func on_back() -> bool:
	if _menu != null:
		_close_menu()
		return true
	return super()
