extends Screen
## City test screen: the shell every district will use. A placeholder district
## is drawn in code; walk with the floating pad (or WASD / arrows), and Act on
## the three marked spots to exercise time, Energy, day-end, autosave and the
## loading / empty / error states from the design doc.

const SPEED := 110.0
const REACH := 56.0

var _field: CityField
var _pad: MovementPad
var _act: ActionButton
var _hud: Hud
var _pause: PauseMenu
var _phone: PanelContainer
var _card: PanelContainer
var _near := "-"  # forces the first Act-button update


func build() -> void:
	if not GameState.active:
		# Opened straight from the editor or the lab: use a throwaway game.
		GameState.new_game("hometown_kid")
		SaveManager.current_slot = -1

	_field = CityField.new()
	add_child(_field)
	move_child(_field, 1)  # behind the safe area, above the background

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
	var phone := UI.button("Phone", _toggle_phone, ActionButton.Variant.SECONDARY, Tokens.TAP_MIN + Tokens.SPACE_2)
	phone.size_flags_vertical = Control.SIZE_SHRINK_END
	_act = UI.button("Act", _on_act, ActionButton.Variant.PRIMARY)
	_act.custom_minimum_size.x = 160
	# Right-handed: empty space (pad zone) on the left, Phone + Act lower right.
	# Left-handed mode mirrors it.
	if Settings.left_handed:
		controls.add_child(_act)
		controls.add_child(phone)
		controls.add_child(UI.spacer())
	else:
		controls.add_child(UI.spacer())
		controls.add_child(phone)
		controls.add_child(_act)

	_build_phone()
	_build_pause()
	_card = UI.window()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visible = false
	add_child(_card)

	GameState.day_ended.connect(_on_day_ended)
	SaveManager.saved.connect(_on_saved)
	SaveManager.save_failed.connect(_on_save_failed)
	_show_district_card()


func _process(delta: float) -> void:
	var direction := _pad.vector + InputActions.move_vector()
	_field.move_player(direction.limit_length(1.0) * SPEED * delta)
	_update_act()


func _place_pad() -> void:
	# The pad catches thumbs anywhere in the lower ~45% of the screen on the
	# thumb's side, below the HUD and clear of the Act / Phone buttons.
	if Settings.left_handed:
		_pad.anchor_left = 0.55
		_pad.anchor_right = 1.0
	else:
		_pad.anchor_left = 0.0
		_pad.anchor_right = 0.45
	_pad.anchor_top = 0.25
	_pad.anchor_bottom = 1.0


func _update_act() -> void:
	var spot := _field.spot_near_player(REACH)
	if spot == _near:
		return
	_near = spot
	_act.restore()
	match spot:
		"home":
			_act.text = "Sleep"
		"bus_stop":
			_act.text = "Ride bus"
		"job_centre":
			_act.text = "Job centre"
		_:
			_act.text = "Act"
			_act.set_unavailable("Nothing here")


func _on_act() -> void:
	match _near:
		"home":
			GameState.end_day()
		"bus_stop":
			if GameState.try_activity(1, 0):
				var mvp := Districts.ALL.keys().filter(func(id: String) -> bool: return Districts.ALL[id]["mvp"])
				var index := mvp.find(GameState.district)
				GameState.district = mvp[(index + 1) % mvp.size()]
				_field.queue_redraw()
				_show_district_card()
			else:
				toast("No more buses today. Go home and sleep.", Toast.Kind.ERROR)
		"job_centre":
			if GameState.block >= 2:
				toast("Closed until 9 AM", Toast.Kind.ERROR)
			else:
				toast("The job board arrives in a later build.")


func _show_district_card() -> void:
	var body := UI.window_body(_card)
	for child in body.get_children():
		child.queue_free()
	var info: Dictionary = Districts.ALL.get(GameState.district, {})
	body.add_child(UI.label(Districts.display_name(GameState.district), "HeadingLabel"))
	body.add_child(UI.label(str(info.get("tip", "")), "MutedLabel"))
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, Tokens.SPACE_5 * 2)
	_card.visible = true
	_card.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(1.6)
	tween.tween_property(_card, "modulate:a", 0.0, 0.0 if Settings.reduce_motion else 0.3)
	tween.tween_callback(func() -> void: _card.visible = false)


# --- Phone (empty state demo) ---------------------------------------------------

func _build_phone() -> void:
	_phone = UI.window("Phone")
	_phone.visible = false
	_phone.custom_minimum_size = Vector2(280, 0)
	var body := UI.window_body(_phone)
	body.add_child(UI.label("Quiet day. Go explore.", "", true))
	body.add_child(UI.button("Open map", func() -> void: toast("The map arrives in a later build."),
		ActionButton.Variant.SECONDARY, Tokens.TAP_MIN))
	body.add_child(UI.button("Close", _toggle_phone, ActionButton.Variant.PRIMARY, Tokens.TAP_MIN))
	add_child(_phone)


func _toggle_phone() -> void:
	_phone.visible = not _phone.visible
	if _phone.visible:
		_phone.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
		UI.window_body(_phone).get_child(2).grab_focus()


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
	if _phone.visible:
		_toggle_phone()
	elif _pause.is_open():
		_pause.close()
	else:
		_open_pause()
	return true


# --- Feedback ------------------------------------------------------------------

func _on_day_ended(new_day: int) -> void:
	var message := "Day %d. Energy refilled." % new_day
	if GameState.is_rent_day():
		message += " Rent is due today."
	toast(message, Toast.Kind.SUCCESS)


func _on_saved(_slot: int) -> void:
	pass  # quiet on purpose: the day-end toast already confirms progress


func _on_save_failed(_slot: int, message: String) -> void:
	toast(message, Toast.Kind.ERROR)
