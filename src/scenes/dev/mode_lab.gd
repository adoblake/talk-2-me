extends Screen
## Dev only: jump straight into any encounter or story screen to test it.
## Results come back here and don't touch the save (a throwaway game is used).

const SAMPLES := [
	["Trainer Duel", ["tutorial_duel", "interview:office_temp", "panel_interview", "date:ava:1", "grocery_haggle"]],
	["Evidence Case", ["car_case", "hearing:campus_room", "heart:ava"]],
	["Party Clash", ["stadium_seats", "line_cutters", "dinner_friends"]],
	["Brawl", ["car_thief", "wharf_hassler", "dinner_ex"]],
	["Clock-Out Run", ["clockout_first", "clockout_run", "clockout_early"]],
]


func build() -> void:
	if not GameState.active:
		GameState.new_game("hometown_kid", "Tester")
		SaveManager.current_slot = -1
	# Give the tester something to work with.
	for id: String in ["resume", "coffee", "gift"]:
		if GameState.item_count(id) == 0:
			GameState.add_item(id)
	for id: String in ["bank_statement", "pay_stub", "home_reference", "vehicle_report", "ava_tacos", "ava_lighthouse", "ava_late"]:
		GameState.add_evidence(id)
	for id: String in ["marco", "jules", "ren"]:
		if GameState.bond(id) < 2:
			GameState.add_bond(id, 2)
	var column := UI.vbox(Tokens.SPACE_2)
	safe.add_child(column)
	var head := UI.hbox(Tokens.SPACE_3)
	head.add_child(back_button())
	var title := UI.label("Mode lab (dev)", "HeadingLabel")
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	column.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := UI.vbox(Tokens.SPACE_2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	column.add_child(scroll)
	for group: Array in SAMPLES:
		list.add_child(UI.label(group[0], "CaptionLabel"))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", Tokens.SPACE_2)
		row.add_theme_constant_override("v_separation", Tokens.SPACE_2)
		for id: String in group[1]:
			var b := UI.button(id, _open.bind(id), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
			row.add_child(b)
		list.add_child(row)
	list.add_child(UI.label("Screens", "CaptionLabel"))
	var screens := HFlowContainer.new()
	screens.add_theme_constant_override("h_separation", Tokens.SPACE_2)
	for key: String in ["city", "phone", "shift", "ending", "lab"]:
		screens.add_child(UI.button(key, func() -> void: Router.go(key), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN))
	list.add_child(screens)


func _open(id: String) -> void:
	var mode: String = Encounters.get_encounter(id)["mode"]
	Router.go(Story.MODE_SCREENS[mode], {"encounter": id, "lab": true})
