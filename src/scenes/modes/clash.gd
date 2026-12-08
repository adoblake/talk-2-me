extends EncounterScreen
## Party Clash (group standoffs with Bonded friends).
## Mobile layout: your party on the left, their group on the right.
## Each round, pick an action for every member (tap a member on the left to
## choose for them), tap an enemy to target it, then the round plays out.
## Two members acting together can combo.

var engine: ClashEngine
var _party_box: VBoxContainer
var _enemy_box: VBoxContainer
var _menu_box: VBoxContainer
var _prompt: Label
var _log: Label
var _chooser := 0
var _target := 0
var _revealed := {}   # enemy index -> true once its soft spot is known


func default_encounter() -> String:
	return "stadium_seats"


func build_encounter() -> void:
	engine = ClashEngine.from_game(encounter)
	var column := UI.vbox(Tokens.SPACE_2)
	safe.add_child(column)
	column.add_child(header())
	var middle := UI.hbox(Tokens.SPACE_3)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(middle)

	_party_box = UI.vbox(Tokens.SPACE_1)
	_party_box.custom_minimum_size.x = 170
	var centre := UI.vbox(Tokens.SPACE_2)
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prompt = UI.label("", "CaptionLabel", true)
	centre.add_child(_prompt)
	_menu_box = UI.vbox(Tokens.SPACE_1)
	centre.add_child(_menu_box)
	_log = UI.label("", "MutedLabel", true)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	centre.add_child(_log)
	_enemy_box = UI.vbox(Tokens.SPACE_1)
	_enemy_box.custom_minimum_size.x = 170

	if Settings.left_handed:
		middle.add_child(_enemy_box)
		middle.add_child(centre)
		middle.add_child(_party_box)
	else:
		middle.add_child(_party_box)
		middle.add_child(centre)
		middle.add_child(_enemy_box)
	_refresh()


func intro_lines() -> Array:
	var lines: Array = [{"who": "", "text": str(encounter.get("title", ""))}]
	for e: Dictionary in engine.enemies:
		lines.append({"who": e["name"], "text": e["line"]})
	if engine.party.size() == 1:
		lines.append({"who": "", "text": "No friends with you this time. Raise a Bond to 2 and they'll back you up."})
	elif not GameState.has_flag("clash_tutorial"):
		GameState.set_flag("clash_tutorial")
		lines.append({"who": "", "text": "Pick a move for each friend. Some pairs combo, like Show Ticket plus a Tough friend's Group Stare."})
	return lines


func give_up() -> void:
	engine.choose(0, "run")
	finish("ran", {}, ["You backed off. Nobody gets hurt, but nobody's happy."])


func _refresh() -> void:
	for child in _party_box.get_children():
		child.queue_free()
	for child in _enemy_box.get_children():
		child.queue_free()
	for child in _menu_box.get_children():
		child.queue_free()

	if not engine.can_act(_chooser) or engine.plan.has(_chooser):
		_chooser = engine.next_to_choose()
	var alive := engine.living_enemies()
	if not _target in alive and not alive.is_empty():
		_target = alive[0]

	for i in engine.party.size():
		var m: Dictionary = engine.party[i]
		var panel := PanelContainer.new()
		panel.theme_type_variation = "SelectedPanel" if i == _chooser else ""
		var col := UI.vbox(0)
		panel.add_child(col)
		var role := " (%s)" % m["role"] if m["role"] != "" else ""
		var status := ""
		if not engine.can_act(i):
			status = " · out"
		elif engine.plan.has(i):
			status = " · " + engine.action_label(engine.plan[i]["action"])
		var b := UI.button("%s%s%s" % [m["name"], role, status], _pick_member.bind(i), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
		if not engine.can_act(i):
			b.set_unavailable("Lost patience")
		col.add_child(b)
		var meter := Meter.new()
		meter.title = "Patience"
		meter.bar_color = Tokens.METER_STAMINA
		meter.max_value = m["max"]
		meter.set_value_silently(m["patience"])
		col.add_child(meter)
		_party_box.add_child(panel)

	for i in engine.enemies.size():
		var e: Dictionary = engine.enemies[i]
		var panel := PanelContainer.new()
		panel.theme_type_variation = "SelectedPanel" if i == _target and e["stub"] > 0 else ""
		var col := UI.vbox(0)
		panel.add_child(col)
		var b := UI.button(e["name"], _pick_target.bind(i), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
		if e["stub"] <= 0:
			b.set_unavailable("Gave up")
		col.add_child(b)
		var meter := Meter.new()
		meter.title = "Stubbornness"
		meter.bar_color = Tokens.BAD
		meter.max_value = e["max"]
		meter.set_value_silently(e["stub"])
		col.add_child(meter)
		col.add_child(UI.label("Soft spot: %s" % engine.action_label(e["weak"]) if _revealed.has(i) else "Soft spot: ?", "MutedLabel"))
		_enemy_box.add_child(panel)

	if _chooser < 0:
		_prompt.text = "..."
		return
	var who: Dictionary = engine.party[_chooser]
	var target_name: String = engine.enemies[_target]["name"] if not alive.is_empty() else "-"
	var mover: String = "Your" if _chooser == 0 else "%s's" % who["name"]
	_prompt.text = "%s move. Target: %s (tap them to change)" % [mover, target_name]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", Tokens.SPACE_2)
	grid.add_theme_constant_override("v_separation", Tokens.SPACE_2)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for action: String in ClashEngine.ACTIONS:
		var label := engine.action_label(action)
		if action == "argue" and who["role"] == "Tough":
			label = "Group Stare"
		var primary: bool = ClashEngine.ROLE_BOOST.get(who["role"], "") == action
		var b := UI.button(label, _choose.bind(action),
			ActionButton.Variant.PRIMARY if primary else ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var reason := engine.unavailable_reason(_chooser, action)
		if reason != "":
			b.set_unavailable(reason)
		grid.add_child(b)
	_menu_box.add_child(grid)


func _pick_member(i: int) -> void:
	if finished or not engine.can_act(i):
		return
	engine.plan.erase(i)  # tap again to re-choose
	_chooser = i
	_refresh()


func _pick_target(i: int) -> void:
	if finished or engine.enemies[i]["stub"] <= 0:
		return
	_target = i
	_refresh()


func _choose(action: String) -> void:
	if finished or _chooser < 0:
		return
	if action == "run":
		give_up()
		return
	engine.choose(_chooser, action, _target)
	_chooser = engine.next_to_choose()
	if engine.is_ready():
		_resolve()
	else:
		_refresh()


func _resolve() -> void:
	var log_start := engine.history.size()
	engine.resolve()
	var lines: Array[String] = []
	for line in engine.history.slice(log_start):
		lines.append(line)
	_log.text = "\n".join(lines.slice(maxi(0, lines.size() - 5)))
	for combo in engine.last.get("combos", []):
		Stamp.show_on(self, "Combo!", Tokens.GOLD, 0.5)
		toast(str(combo), Toast.Kind.SUCCESS)
	for hit: Dictionary in engine.last.get("hits", []):
		_revealed[hit["enemy"]] = true
	if not engine.last.get("pushback", []).is_empty():
		Settings.buzz(20)
	_chooser = 0
	_refresh()
	if engine.outcome == "won":
		finish("won", {}, ["They give up. Round %d." % engine.round_number])
	elif engine.outcome == "lost":
		finish("lost", {}, ["You ran out of patience. Try bringing more friends, or hit their soft spots."])

