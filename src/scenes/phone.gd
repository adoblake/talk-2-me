extends Screen
## The phone: tabs down the left, content on the right. Messages, Goals (what
## to do next), Jobs, Listings, Binder (Evidence), Talents (team), Collection
## (trophies) and Me (stats, level-up points, signature Moves, outfit).
## Every list has an empty state that says how to fill it.

const TABS := ["messages", "goals", "jobs", "listings", "binder", "talents", "collection", "me"]
const TAB_NAMES := {"messages": "Messages", "goals": "Goals", "jobs": "Jobs", "listings": "Listings",
	"binder": "Binder", "talents": "Talents", "collection": "Collection", "me": "Me"}

var _tab := "messages"
var _tab_buttons := {}
var _content: VBoxContainer


func setup(p: Dictionary) -> void:
	super(p)
	_tab = str(p.get("tab", "goals" if GameState.unread_messages() == 0 else "messages"))


func build() -> void:
	if not GameState.active:
		GameState.new_game("hometown_kid")
		SaveManager.current_slot = -1
	var row := UI.hbox(Tokens.SPACE_3)
	safe.add_child(row)
	var tabs := UI.vbox(Tokens.SPACE_1)
	tabs.custom_minimum_size.x = 132
	tabs.add_child(back_button())
	var tab_scroll := ScrollContainer.new()
	tab_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var tab_list := UI.vbox(Tokens.SPACE_1)
	tab_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_scroll.add_child(tab_list)
	tabs.add_child(tab_scroll)
	for id: String in TABS:
		var b := UI.button(TAB_NAMES[id], _show.bind(id), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_list.add_child(b)
		_tab_buttons[id] = b
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_content = UI.vbox(Tokens.SPACE_2)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	if Settings.left_handed:
		row.add_child(panel)
		row.add_child(tabs)
	else:
		row.add_child(tabs)
		row.add_child(panel)
	_show(_tab)


func _show(id: String) -> void:
	_tab = id
	for key: String in _tab_buttons.keys():
		var b: ActionButton = _tab_buttons[key]
		b.variant = ActionButton.Variant.PRIMARY if key == id else ActionButton.Variant.SECONDARY
		var label: String = TAB_NAMES[key]
		if key == "messages" and GameState.unread_messages() > 0:
			label += " (%d)" % GameState.unread_messages()
		if key == "me" and (GameState.unspent_points > 0 or not GameState.pending_move_levels.is_empty()):
			label += " (!)"
		b.text = label
	for child in _content.get_children():
		child.queue_free()
	_content.add_child(UI.label(TAB_NAMES[id], "HeadingLabel"))
	call("_tab_" + id)


func _empty(text_value: String) -> void:
	_content.add_child(UI.label(text_value, "MutedLabel", true))


func _item(title: String, detail: String = "", variation: String = "CaptionLabel") -> void:
	_content.add_child(UI.label(title, variation, true))
	if detail != "":
		_content.add_child(UI.label(detail, "MutedLabel", true))


# --- Tabs ------------------------------------------------------------------------

func _tab_messages() -> void:
	if GameState.messages.is_empty():
		_empty("No messages yet. People text you as the story moves on.")
		return
	for m: Dictionary in GameState.messages:
		var flag := "" if m.get("read", false) else "NEW · "
		_item("%s%s · Day %d" % [flag, m["from"], m["day"]], "")
		_content.add_child(UI.label(m["text"], "", true))
	GameState.mark_messages_read()


func _tab_goals() -> void:
	var names := {"job": "Land a job", "home": "Move out", "relationship": "Find someone"}
	var states := {GameState.Goal.NOT_STARTED: "Not started", GameState.Goal.IN_PROGRESS: "In progress", GameState.Goal.DONE: "Done"}
	for goal: String in ["job", "home", "relationship"]:
		_item("%s: %s" % [names[goal], states[int(GameState.goals[goal])]])
	_content.add_child(UI.label("What to do next", "HeadingLabel"))
	for step: String in Story.next_steps():
		_content.add_child(UI.label("- " + step, "", true))
	_item("Day %d of %d · Smooth %d · Tough %d" % [GameState.day, Balance.DAYS_PER_YEAR, GameState.smooth, GameState.tough], "", "MutedLabel")
	if GameState.goals_done() == 3:
		_content.add_child(UI.button("See your ending now", func() -> void: Router.go("ending", {"all_goals": true}),
			ActionButton.Variant.SECONDARY, Tokens.TAP_MIN))


func _tab_jobs() -> void:
	if not GameState.job.is_empty():
		var j: Dictionary = GameState.job
		_item("%s at %s" % [j["title"], Encounters.JOBS[j["id"]]["place"]],
			"$%d a shift · %d shifts worked · %s" % [j["wage"], j["shifts"], "Permanent" if j.get("permanent", false) else "Trial period"])
		_content.add_child(UI.label("Open posts", "HeadingLabel"))
	for id: String in Encounters.JOBS.keys():
		var job: Dictionary = Encounters.JOBS[id]
		var concerns: Array[String] = []
		for c: String in job["concerns"]:
			concerns.append(Concerns.get_concern(c)["name"])
		_item("%s · %s · $%d a shift" % [job["name"], job["place"], job["wage"]],
			"Interview at the Old Market job centre. They worry about: %s." % ", ".join(concerns))


func _tab_listings() -> void:
	if not GameState.has_flag("listing_sent"):
		_empty("No listings yet. Get your first shift done, then check back.")
		return
	if not GameState.home.is_empty():
		_item("You live at: %s" % Encounters.LISTINGS[GameState.home["listing"]]["name"],
			"$%d a month." % GameState.home["rent"])
	for id: String in Encounters.LISTINGS.keys():
		var l: Dictionary = Encounters.LISTINGS[id]
		_item("%s · $%d/mo · %s" % [l["name"], l["rent"], Districts.display_name(l["district"])],
			"Landlord: %s. Bring a bank statement, a pay stub and a reference. You'll need $%d up front." % [
				Characters.display_name(l["landlord"]), int(l["rent"]) * 2])


func _tab_binder() -> void:
	if GameState.evidence.is_empty():
		_empty("Your binder is empty. Evidence comes from work, the bank, friends and dates. Bring it to Evidence Cases.")
	for id: String in GameState.evidence:
		if Items.EVIDENCE.has(id):
			_item(Items.item_name(id), Items.EVIDENCE[id]["text"])
		else:
			_item(Items.item_name(id), Characters.memory(id).get("text", ""))
	var missing: Array[String] = []
	for id: String in Items.EVIDENCE.keys():
		if not GameState.has_evidence(id) and not id.begins_with("rival") and id != "online_ad":
			missing.append("%s: %s" % [Items.EVIDENCE[id]["name"], Items.EVIDENCE[id]["how"]])
	if not missing.is_empty():
		_content.add_child(UI.label("Still to find", "HeadingLabel"))
		for line in missing:
			_content.add_child(UI.label(line, "MutedLabel", true))
	_content.add_child(UI.label("Bag", "HeadingLabel"))
	var any := false
	for id: String in Items.ALL.keys():
		if GameState.item_count(id) > 0:
			any = true
			_item("%s x%d" % [Items.item_name(id), GameState.item_count(id)], Items.ALL[id]["text"])
	if not any:
		_empty("No items. Buy coffee at the corner store or print a resume at the library.")


func _tab_talents() -> void:
	_content.add_child(UI.label("Your team leads in Trainer Duels, in this order. Up to %d." % Balance.TEAM_MAX, "MutedLabel", true))
	for id: String in GameState.talents.keys():
		var t := Talents.get_talent(id)
		var in_team := id in GameState.team
		var moves: Array[String] = []
		for m: Dictionary in t["moves"]:
			moves.append(m["name"])
		var progress: Dictionary = GameState.talents[id]
		_item("%s · Lv %d · %s%s" % [t["name"], progress["level"], String(t["tone"]).capitalize(), " · In team" if in_team else ""],
			"Moves: %s. XP %d/%d." % [", ".join(moves), progress["xp"], Balance.TALENT_XP_PER_LEVEL])
		var b := UI.button("Take out of team" if in_team else "Add to team", _toggle_team.bind(id),
			ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if in_team and GameState.team.size() <= 1:
			b.set_unavailable("Need at least 1")
		elif not in_team and GameState.team.size() >= Balance.TEAM_MAX:
			b.set_unavailable("Team full")
		_content.add_child(b)
	_content.add_child(UI.label("More Talents", "HeadingLabel"))
	for id: String in Talents.ALL.keys():
		if not GameState.talents.has(id):
			_item(Talents.get_talent(id)["name"], "Unlock: %s" % Talents.SOURCES.get(id, "?"), "MutedLabel")


func _toggle_team(id: String) -> void:
	var team := GameState.team.duplicate()
	if id in team:
		team.erase(id)
	else:
		team.append(id)
	GameState.set_team(team)
	_show("talents")


func _tab_collection() -> void:
	if GameState.collection.is_empty():
		_empty("Nothing yet. Firsts and wins land here: your first job, your first place, your first car.")
	for c: Dictionary in GameState.collection:
		_item(c["title"], "Day %d" % c["day"])
	_content.add_child(UI.label("Friends", "HeadingLabel"))
	for id: String in GameState.bonds.keys():
		if GameState.bond(id) > 0:
			var c := Characters.get_character(id)
			_item("%s · Bond %d/5" % [c["name"], GameState.bond(id)], str(c.get("perk", "")))


func _tab_me() -> void:
	var gs := GameState
	_item("%s (%s) · Level %d · XP %d/%d" % [gs.player_name, gs.pronouns, gs.level, gs.xp, Balance.xp_to_next(gs.level)],
		"%s · Rep %d · Smooth %d · Tough %d" % [Backgrounds.get_background(gs.background_id)["name"], gs.rep, gs.smooth, gs.tough])
	if gs.unspent_points > 0:
		_content.add_child(UI.label("%d stat points to spend" % gs.unspent_points, "HeadingLabel"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", Tokens.SPACE_3)
	grid.add_theme_constant_override("v_separation", Tokens.SPACE_1)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for stat: String in Balance.STATS:
		var l := UI.label("%s %d" % [stat.capitalize(), gs.stat(stat)])
		l.custom_minimum_size.x = 120
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(l)
		var b := UI.button("+1", _spend.bind(stat), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
		if gs.unspent_points <= 0:
			b.set_unavailable("No points")
		grid.add_child(b)
	_content.add_child(grid)
	for milestone in gs.pending_move_levels:
		_content.add_child(UI.label("Level %d: choose a signature Move" % int(milestone), "HeadingLabel"))
		for move: Dictionary in Talents.SIGNATURE_MOVES.get(int(milestone), []):
			var b := UI.button("%s · %s" % [move["name"], move["text"]], _choose_move.bind(int(milestone), move["id"]),
				ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_content.add_child(b)
	if not gs.moves.is_empty():
		var names: Array[String] = []
		for id: String in gs.moves:
			names.append(Talents.signature_move(id).get("name", id))
		_item("Signature Moves: %s" % ", ".join(names))
	_content.add_child(UI.label("Outfit", "HeadingLabel"))
	if gs.gear.is_empty():
		_empty("No gear yet. The Old Market clothes shop sells outfits with small perks.")
	for id: String in gs.gear:
		var g: Dictionary = Items.GEAR[id]
		var b := UI.button("Wear the %s · %s" % [g["name"], g["text"]], _wear.bind(id), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if gs.outfit == id:
			b.set_unavailable("Wearing")
		_content.add_child(b)


func _spend(stat: String) -> void:
	GameState.spend_point(stat)
	_show("me")


func _choose_move(milestone: int, move_id: String) -> void:
	if GameState.choose_move(milestone, move_id):
		toast("Learned %s!" % Talents.signature_move(move_id)["name"], Toast.Kind.SUCCESS)
	_show("me")


func _wear(id: String) -> void:
	GameState.outfit = id
	GameState.changed.emit()
	_show("me")
