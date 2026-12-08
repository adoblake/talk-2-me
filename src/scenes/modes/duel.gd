extends EncounterScreen
## Trainer Duel (interviews, promotions, dates, everyday deals).
## Mobile layout: their Concern top right, your Talent top left, what happened
## in the middle. Left thumb: Switch, Read, Steady, Bag, Special.
## Right thumb: the 4 moves and the Closer. Mirrored in left-handed mode.

var engine: DuelEngine
var _impression: Meter
var _you: Chibi
var _them: Chibi
var _talent_name: Label
var _confidence: Meter
var _concern_name: Label
var _concern_mood: Label
var _concern_want: Label
var _resistance: Meter
var _log: Label
var _moves: Array[ActionButton] = []
var _closer: ActionButton
var _switch: ActionButton
var _read: ActionButton
var _steady: ActionButton
var _bag: ActionButton
var _special: ActionButton
var _menu: PanelContainer


func default_encounter() -> String:
	return "tutorial_duel"


func build_encounter() -> void:
	engine = DuelEngine.from_game(encounter)
	if engine.team.is_empty():
		# Never start a Duel with no Talents: give the starter set.
		GameState.set_team(GameState.talents.keys().slice(0, Balance.TEAM_MAX))
		engine = DuelEngine.from_game(encounter)

	var column := UI.vbox(Tokens.SPACE_2)
	safe.add_child(column)
	_impression = Meter.new()
	_impression.title = "Impression"
	_impression.bar_color = Tokens.METER_IMPRESSION
	_impression.custom_minimum_size.x = 140
	column.add_child(header(_impression))

	var middle := UI.hbox(Tokens.SPACE_3)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(middle)

	# You (left)
	var you_box := UI.hbox(Tokens.SPACE_2)
	you_box.custom_minimum_size.x = 170
	_you = Chibi.new()
	_you.look = GameState.look
	_you.player = true
	_you.custom_minimum_size = Vector2(Tokens.SPRITE_WORLD) * 1.2
	you_box.add_child(_you)
	var you_info := UI.vbox(Tokens.SPACE_1)
	you_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_talent_name = UI.label("", "CaptionLabel", true)
	you_info.add_child(_talent_name)
	_confidence = Meter.new()
	_confidence.title = "Confidence"
	_confidence.bar_color = Tokens.METER_COMPOSURE
	_confidence.custom_minimum_size.x = 100
	you_info.add_child(_confidence)
	you_box.add_child(you_info)

	# What happened (centre)
	_log = UI.label("", "", true)
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	# Them (right)
	var them_box := UI.hbox(Tokens.SPACE_2)
	them_box.custom_minimum_size.x = 190
	var them_info := UI.vbox(Tokens.SPACE_1)
	them_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_concern_name = UI.label("", "CaptionLabel", true)
	them_info.add_child(_concern_name)
	_concern_mood = UI.label("", "MutedLabel", true)
	them_info.add_child(_concern_mood)
	_resistance = Meter.new()
	_resistance.title = "Resistance"
	_resistance.bar_color = Tokens.BAD
	_resistance.custom_minimum_size.x = 100
	them_info.add_child(_resistance)
	_concern_want = UI.label("", "MutedLabel", true)
	them_info.add_child(_concern_want)
	them_box.add_child(them_info)
	var portrait := PanelContainer.new()
	portrait.theme_type_variation = "PortraitPanel"
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_them = Chibi.new()
	_them.portrait = true
	_them.flip = true
	_them.look = encounter.get("opponent_look", {})
	_them.custom_minimum_size = Vector2(Tokens.PORTRAIT)
	portrait.add_child(_them)
	them_box.add_child(portrait)

	middle.add_child(you_box)
	middle.add_child(_log)
	middle.add_child(them_box)

	# Controls
	var controls := UI.hbox(Tokens.SPACE_3)
	column.add_child(controls)
	var left := GridContainer.new()
	left.columns = 2
	left.add_theme_constant_override("h_separation", Tokens.SPACE_2)
	left.add_theme_constant_override("v_separation", Tokens.SPACE_2)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_switch = _small("Switch", _open_switch)
	_read = _small("Read", func() -> void: _act(engine.read))
	_steady = _small("Steady", func() -> void: _act(engine.steady))
	_bag = _small("Bag", _open_bag)
	_special = _small("Special", _open_special)
	for b in [_switch, _read, _steady, _bag, _special]:
		left.add_child(b)

	var right := UI.vbox(Tokens.SPACE_2)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", Tokens.SPACE_2)
	grid.add_theme_constant_override("v_separation", Tokens.SPACE_2)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 4:
		var b := UI.button("", _on_move.bind(i), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_moves.append(b)
		grid.add_child(b)
	right.add_child(grid)
	_closer = UI.button("Closer", _on_close, ActionButton.Variant.PRIMARY, Tokens.TAP_MIN)
	right.add_child(_closer)

	if Settings.left_handed:
		controls.add_child(right)
		controls.add_child(left)
	else:
		controls.add_child(left)
		controls.add_child(right)

	_log.text = "\"%s\"" % engine.concern()["line"]
	_refresh()


func _small(text_value: String, cb: Callable) -> ActionButton:
	var b := UI.button(text_value, cb, ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
	b.custom_minimum_size.x = 96
	return b


func intro_lines() -> Array:
	var who := str(encounter.get("opponent_name", ""))
	var lines: Array = [{"who": "", "text": str(encounter.get("title", ""))}]
	if encounter.get("tutorial", false):
		lines.append({"who": "Cousin Dee", "text": "Okay! I'll play the interviewer. Your Talents are your answers."})
		lines.append({"who": "Cousin Dee", "text": "Each Concern has a mood. Read me to see it. Warm beats guarded, sharp beats skeptical, bold beats bored."})
		lines.append({"who": "Cousin Dee", "text": "Wear me down, then hit Closer when my Resistance is low. Close too early and I bounce back."})
	lines.append({"who": who, "text": engine.concern()["line"], "look": encounter.get("opponent_look", {})})
	return lines


# --- Turns ---------------------------------------------------------------------

func _on_move(i: int) -> void:
	_act(engine.use_move.bind(i))


func _on_close() -> void:
	_act(engine.close)


func _act(action: Callable) -> void:
	if finished or engine.outcome != "":
		return
	_close_menu()
	var phase_before := engine.phase
	action.call()
	var last := engine.last
	var lines: Array[String] = []
	for line in engine.history.slice(maxi(0, engine.history.size() - 3)):
		lines.append(line)
	_log.text = "\n".join(lines)
	if last.get("effective", false):
		Stamp.show_on(self, "Nice!", Tokens.GOOD, 0.35)
	if last.get("weak_close", false):
		toast("Too soon! They recovered. Wear them down more.", Toast.Kind.ERROR)
	if last.get("ko_talent", false):
		Settings.buzz(30)
	if engine.phase != phase_before:
		Stamp.show_on(self, "Phase 2!", Tokens.GOLD)
	_refresh()
	if engine.outcome != "":
		var summary: Array[String] = []
		if engine.outcome == "won":
			summary.append("Impression %d%%. You closed it." % engine.impression())
		else:
			summary.append("You ran out of answers. Read their Concerns and match the tone next time.")
		finish(engine.outcome, {"used_talents": engine.used_talents}, summary)


func _refresh() -> void:
	var t := engine.talent()
	_talent_name.text = "%s · Lv %d · %s" % [t["name"], t["level"], String(t["tone"]).capitalize()]
	_confidence.max_value = t["max_conf"]
	_confidence.value = t["conf"]
	_impression.max_value = 100
	_impression.value = engine.impression()
	var c := engine.concern()
	_concern_name.text = c["name"]
	var known := engine.is_known(c)
	_concern_mood.text = "Mood: %s (use %s)" % [String(c["mood"]).capitalize(), Balance.tone_for_mood(c["mood"]).capitalize()] \
		if known else "Mood: ? (Read to find out)"
	_concern_want.text = "Wants: %s" % c["want"] if known else ""
	_resistance.max_value = c["max_hp"]
	_resistance.value = c["hp"]

	var moves: Array = t["moves"]
	for i in 4:
		var b := _moves[i]
		b.restore()
		var m: Dictionary = moves[i]
		var tag := String(m["tone"]).capitalize() if m["kind"] == "hit" else "Heal"
		var star := ", strong" if m["kind"] == "hit" and known and engine.effectiveness(m["tone"]) == "match" else ""
		b.text = "%s · %s%s" % [m["name"], tag, star]
	_closer.restore()
	if engine.can_close():
		_closer.text = "Closer! (%d vs %d)" % [engine.closer_power(), c["hp"]]
	else:
		_closer.text = "Closer"
		_closer.set_unavailable("Last Concern under %d%%" % roundi(Balance.CLOSER_THRESHOLD * 100) \
			if engine.is_last_concern() else "Handle every Concern first")
	_switch.restore()
	if engine.alive_talents().size() <= 1:
		_switch.set_unavailable("No one")
	_bag.restore()
	if _bag_items().is_empty():
		_bag.set_unavailable("Empty")
	_special.restore()
	if GameState.moves.is_empty():
		_special.set_unavailable("Lv 3")


# --- Menus ---------------------------------------------------------------------

func _bag_items() -> Array[String]:
	var out: Array[String] = []
	for id in ["resume", "reference_letter", "gift", "coffee"]:
		if GameState.item_count(id) > 0:
			out.append(id)
	return out


func _open_switch() -> void:
	var options: Array[Dictionary] = []
	for i in engine.team.size():
		var t: Dictionary = engine.team[i]
		var reason := ""
		if i == engine.active:
			reason = "Leading"
		elif t["conf"] <= 0:
			reason = "Rattled"
		options.append({"label": "%s · %s · %d/%d" % [t["name"], String(t["tone"]).capitalize(), t["conf"], t["max_conf"]],
			"reason": reason, "cb": func() -> void: _act(engine.switch_to.bind(i))})
	_open_menu("Switch Talent (uses your turn)", options)


func _open_bag() -> void:
	var options: Array[Dictionary] = []
	for id in _bag_items():
		options.append({"label": "%s x%d · %s" % [Items.item_name(id), GameState.item_count(id), Items.ALL[id]["text"]],
			"reason": "", "cb": func() -> void: _use_item(id)})
	_open_menu("Bag", options)


func _use_item(id: String) -> void:
	_act(_item_turn.bind(id))


func _item_turn(id: String) -> void:
	if engine.use_item(id):
		GameState.use_item(id)


func _open_special() -> void:
	var options: Array[Dictionary] = []
	for id: String in GameState.moves:
		var move := Talents.signature_move(id)
		if move.is_empty():
			continue
		var reason := ""
		if (move.has("heal_full") or move.has("revive")) and engine.used_once.has(id):
			reason = "Used"
		elif move.has("revive") and engine.alive_talents().size() == engine.team.size():
			reason = "No one to revive"
		options.append({"label": "%s · %s" % [move["name"], move["text"]], "reason": reason,
			"cb": func() -> void: _act(func() -> void: engine.use_signature(id))})
	_open_menu("Signature Moves", options)


func _open_menu(title: String, options: Array[Dictionary]) -> void:
	_close_menu()
	_menu = UI.window(title)
	_menu.custom_minimum_size.x = 420
	_menu.z_index = 20
	var body := UI.window_body(_menu)
	if options.is_empty():
		body.add_child(UI.label("Nothing here yet.", "MutedLabel"))
	for o: Dictionary in options:
		var b := UI.button(o["label"], o["cb"], ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if o["reason"] != "":
			b.set_unavailable(o["reason"])
		body.add_child(b)
	body.add_child(UI.button("Cancel", _close_menu, ActionButton.Variant.SECONDARY, Tokens.TAP_MIN))
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	var first := body.get_child(1) if not options.is_empty() else body.get_child(body.get_child_count() - 1)
	(first as Control).grab_focus.call_deferred()


func _close_menu() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null


func on_back() -> bool:
	if _menu != null:
		_close_menu()
		return true
	return super()
