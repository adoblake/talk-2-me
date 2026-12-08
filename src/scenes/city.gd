extends Screen
## The city: walk a district's tile map, go up to a door and press Act to see
## what you can do there. Each place lists its actions with their cost in Time,
## Energy and Cash, and greys out (with a reason) what you can't do right now.
## The phone holds messages, goals, the binder, Talents and your stats.

const SPEED := 110.0
const NPC_SPOTS := {
	# character id: [district, location they stand by, condition]
	"mom": ["maple_row", "home", ""],
	"dee": ["maple_row", "home", "no_tutorial"],
	"priya": ["old_market", "job_centre", ""],
	"jules": ["old_market", "cafe", ""],
	"dex": ["old_market", "car_lot", ""],
	"ren": ["campus_hill", "library", ""],
	"kai": ["campus_hill", "quad", "dateable"],
	"noor": ["old_market", "cafe", "dateable"],
	"marco": ["the_wharf", "bars", "bonded"],
	"ava": ["the_wharf", "boardwalk", "met"],
}

var _field: CityField
var _pad: MovementPad
var _act: ActionButton
var _phone: ActionButton
var _hud: Hud
var _pause: PauseMenu
var _menu: PanelContainer
var _card: PanelContainer
var _dialogue: DialogueBox
var _near := "-"


func build() -> void:
	if not GameState.active:
		# Opened straight from the editor or the lab: use a throwaway game.
		GameState.new_game("hometown_kid")
		SaveManager.current_slot = -1

	_field = CityField.new()
	add_child(_field)
	move_child(_field, 1)
	_pad = MovementPad.new()
	add_child(_pad)
	move_child(_pad, 2)
	_place_pad()

	var column := UI.vbox(0)
	safe.add_child(column)
	_hud = Hud.new()
	_hud.pause_pressed.connect(_open_pause)
	column.add_child(_hud)
	column.add_child(UI.spacer())
	var controls := UI.hbox(Tokens.SPACE_3)
	column.add_child(controls)
	_phone = UI.button("Phone", func() -> void: Router.go("phone"), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN + Tokens.SPACE_2)
	_phone.size_flags_vertical = Control.SIZE_SHRINK_END
	_act = UI.button("Act", _on_act, ActionButton.Variant.PRIMARY)
	_act.custom_minimum_size.x = 200
	# Right-handed: the pad zone on the left, Phone + Act lower right.
	if Settings.left_handed:
		controls.add_child(_act)
		controls.add_child(_phone)
		controls.add_child(UI.spacer())
	else:
		controls.add_child(UI.spacer())
		controls.add_child(_phone)
		controls.add_child(_act)

	_build_pause()
	_card = UI.window()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visible = false
	add_child(_card)
	_dialogue = DialogueBox.new()
	add_child(_dialogue)

	_load_district(Story.last_location if Story.last_location != "" else GameState.home_location())
	GameState.changed.connect(_update_phone)
	GameState.day_ended.connect(_on_day_ended)
	SaveManager.save_failed.connect(_on_save_failed)
	_update_phone()
	var lines: Array = Story.take_pending_lines()
	if not lines.is_empty():
		_dialogue.play(lines)


func _load_district(at_location: String) -> void:
	_field.load_district(GameState.district, at_location)
	_field.npcs = _npcs_for(GameState.district)
	_near = "-"
	_show_district_card()


func _npcs_for(district: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in NPC_SPOTS.keys():
		var spot: Array = NPC_SPOTS[id]
		if spot[0] != district:
			continue
		var visible_now := true
		match spot[2]:
			"no_tutorial":
				visible_now = not GameState.has_flag("tutorial_done")
			"dateable":
				visible_now = GameState.day >= 3 and GameState.partner in ["", id]
			"bonded":
				visible_now = GameState.bond(id) >= 1
			"met":
				visible_now = GameState.has_flag("met_" + id) or GameState.has_flag("invite_wharf")
		if id == "mom" and GameState.background_id != "hometown_kid":
			visible_now = GameState.bond("mom") >= 2
		if not visible_now:
			continue
		var door := Districts.cell_of(district, spot[1])
		for offset: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(2, 1)]:
			var cell := door + offset
			if Districts.is_walkable(district, cell) and Districts.location_at(district, cell) == "":
				out.append({"look": Characters.look(id), "pos": (Vector2(cell) + Vector2(0.5, 0.85)) * CityField.TILE})
				break
	return out


func _process(delta: float) -> void:
	if _menu != null or _dialogue.is_playing():
		return
	var direction := _pad.vector + InputActions.move_vector()
	_field.move_player(direction.limit_length(1.0) * SPEED * delta)
	_update_act()


func _place_pad() -> void:
	# The pad catches thumbs anywhere in the lower part of the thumb's side,
	# below the HUD and clear of the Act / Phone buttons.
	if Settings.left_handed:
		_pad.anchor_left = 0.55
		_pad.anchor_right = 1.0
	else:
		_pad.anchor_left = 0.0
		_pad.anchor_right = 0.45
	_pad.anchor_top = 0.25
	_pad.anchor_bottom = 1.0


func _update_act() -> void:
	var spot := "!spent" if GameState.is_day_spent() else _field.location_near()
	if spot == _near:
		return
	_near = spot
	_act.restore()
	if spot == "!spent":
		_act.text = "Head home and sleep"
	elif spot != "":
		_act.text = Districts.place_name(spot)
	else:
		_act.text = "Act"
		_act.set_unavailable("Walk to a door")


func _on_act() -> void:
	if _near == "!spent":
		Story.sleep()
		_after_sleep()
		return
	if _near == "" or _near == "-":
		return
	Story.last_location = _near
	_open_location(_near)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("act") and _menu == null and not _dialogue.is_playing() and not _pause.is_open():
		_on_act()
		get_viewport().set_input_as_handled()
		return
	super(event)


# --- Location menu ---------------------------------------------------------------

func _open_location(location: String) -> void:
	_close_menu()
	_pad.release()
	_menu = UI.window(Districts.place_name(location))
	_menu.custom_minimum_size = Vector2(460, 0)
	_menu.z_index = 20
	var body := UI.window_body(_menu)
	body.add_child(UI.label("%s · Energy %d/%d · $%d" % [GameState.clock_label(), GameState.energy, GameState.max_energy(), GameState.cash], "MutedLabel"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 200
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := UI.vbox(Tokens.SPACE_2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	body.add_child(scroll)
	var first: Control = null
	for action: Dictionary in Story.actions_at(location):
		var b := UI.button(_action_text(action), _do.bind(action), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if action["reason"] != "":
			b.set_unavailable(action["reason"])
		elif first == null:
			first = b
		list.add_child(b)
	var close := UI.button("Leave", _close_menu, ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
	body.add_child(close)
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	(first if first != null else close).grab_focus.call_deferred()


## "Take a course — 1 block · 2 Energy · $10\n+1 Skill."
func _action_text(action: Dictionary) -> String:
	var costs: Array[String] = []
	if action["time"] > 0:
		costs.append("%d block%s" % [action["time"], "" if action["time"] == 1 else "s"])
	if action["energy"] > 0:
		costs.append("%d Energy" % action["energy"])
	if action["cash"] > 0:
		costs.append("$%d" % action["cash"])
	var text_value: String = action["label"]
	if not costs.is_empty():
		text_value += "  (%s)" % ", ".join(costs)
	if action["detail"] != "" and action["reason"] == "":
		text_value += "\n" + action["detail"]
	return text_value


func _do(action: Dictionary) -> void:
	var district_before := GameState.district
	var was_sleep: bool = action["id"] == "sleep"
	var result: Dictionary = Story.do_action(action)
	if result["started"]:
		return
	_close_menu()
	if was_sleep:
		_after_sleep()
		return
	if GameState.district != district_before:
		Story.last_location = "bus_stop"
		_load_district("bus_stop")
	var lines: Array = result["lines"]
	lines.append_array(Story.take_pending_lines())
	if not lines.is_empty():
		_dialogue.play(lines)
	_near = "-"


func _after_sleep() -> void:
	if Router.current_key != "city":
		return  # the year ended: Story moved on to the ending
	Story.last_location = GameState.home_location()
	_load_district(GameState.home_location())
	var lines: Array = Story.take_pending_lines()
	if not lines.is_empty():
		_dialogue.play(lines)


func _close_menu() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null


func _show_district_card() -> void:
	var body := UI.window_body(_card)
	for child in body.get_children():
		child.queue_free()
	body.add_child(UI.label(Districts.display_name(GameState.district), "HeadingLabel"))
	body.add_child(UI.label(str(Districts.ALL.get(GameState.district, {}).get("tip", "")), "MutedLabel"))
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, Tokens.SPACE_5 * 2)
	_card.visible = true
	_card.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(1.6)
	tween.tween_property(_card, "modulate:a", 0.0, 0.0 if Settings.reduce_motion else 0.3)
	tween.tween_callback(func() -> void: _card.visible = false)


func _update_phone() -> void:
	var unread := GameState.unread_messages()
	var points := GameState.unspent_points > 0 or not GameState.pending_move_levels.is_empty()
	_phone.text = "Phone (%d new)" % unread if unread > 0 else ("Phone (level up!)" if points else "Phone")


# --- Pause ---------------------------------------------------------------------

func _build_pause() -> void:
	_pause = PauseMenu.new()
	_pause.add_option("Resume", func() -> void: _pause.close(), true)
	_pause.add_option("Settings", func() -> void: Router.go("settings"))
	_pause.add_option("Save and quit", _save_and_quit)
	add_child(_pause)


func _open_pause() -> void:
	_pad.release()
	_pause.open()


func _save_and_quit() -> void:
	SaveManager.autosave()
	Router.go("title", {}, false, true)


func on_back() -> bool:
	if _dialogue.is_playing():
		_dialogue.advance()
	elif _menu != null:
		_close_menu()
	elif _pause.is_open():
		_pause.close()
	else:
		_open_pause()
	return true


func _on_day_ended(new_day: int) -> void:
	var message := "Day %d. Energy refilled." % new_day
	if GameState.is_rent_day():
		message += " Rent day."
	toast(message, Toast.Kind.SUCCESS)


func _on_save_failed(_slot: int, message: String) -> void:
	toast(message, Toast.Kind.ERROR)
