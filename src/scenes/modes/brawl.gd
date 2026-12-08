extends EncounterScreen
## Brawl: a short side-on fight. Mobile layout: Block on the left thumb
## (hold it), Hit and Power on the right; swipe anywhere on the stage to dodge.
## The enemy always winds up before a swing, shown by a "!" and a text cue as
## well as a pose, so it never relies on colour or motion alone.
## Keys: Act = Hit, Block = Block, left / right = dodge.

const STAGES := {
	"boardwalk": [Color("#3a3050"), Color("#8a6a4a")],
	"street": [Color("#2a3048"), Color("#5a5a6a")],
	"rooftop": [Color("#1a2040"), Color("#4a4a5a")],
}

var engine: BrawlEngine
var _field: BrawlField
var _stamina: Meter
var _resolve: Meter
var _power: Meter
var _cue: Label
var _hit: ActionButton
var _power_button: ActionButton
var _block: ActionButton
var _running := false
var _hit_held := false
var _mash_timer := 0.0
var _swipe_from := Vector2.ZERO


func default_encounter() -> String:
	return "car_thief"


func build_encounter() -> void:
	is_battle = true
	engine = BrawlEngine.from_game(encounter)
	_field = BrawlField.new()
	_field.stage = STAGES.get(encounter.get("stage", "street"), STAGES["street"])
	_field.you_look = GameState.look
	_field.enemy_look = {"body": 2, "skin": 4, "hair": 1, "hair_color": 0, "face": 4, "outfit": 3}
	_field.gui_input.connect(_on_field_input)
	add_child(_field)
	move_child(_field, 1)

	var column := UI.vbox(Tokens.SPACE_2)
	safe.add_child(column)
	column.add_child(header())
	var meters := UI.hbox(Tokens.SPACE_3)
	_stamina = _meter("Your Stamina", Tokens.METER_STAMINA)
	_power = _meter("Power", Tokens.METER_POWER)
	_resolve = _meter("%s's Resolve" % engine.enemy_name, Tokens.BAD)
	meters.add_child(_stamina)
	meters.add_child(_power)
	meters.add_child(UI.spacer())
	meters.add_child(_resolve)
	column.add_child(meters)
	_cue = UI.label("", "HeadingLabel")
	_cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_cue)
	column.add_child(UI.spacer())

	var controls := UI.hbox(Tokens.SPACE_3)
	column.add_child(controls)
	_block = UI.button("Block", func() -> void: pass, ActionButton.Variant.SECONDARY, Tokens.TAP_ACTION)
	_block.custom_minimum_size.x = 120
	_block.button_down.connect(func() -> void: engine.set_block(true))
	_block.button_up.connect(func() -> void: engine.set_block(false))
	_block.size_flags_vertical = Control.SIZE_SHRINK_END
	var right := UI.hbox(Tokens.SPACE_3)
	_power_button = UI.button("Power", _on_power, ActionButton.Variant.SECONDARY, Tokens.TAP_ACTION)
	_power_button.size_flags_vertical = Control.SIZE_SHRINK_END
	right.add_child(_power_button)
	_hit = UI.button("Hit", _on_hit, ActionButton.Variant.MASH)
	_hit.button_down.connect(func() -> void: _hit_held = true)
	_hit.button_up.connect(func() -> void: _hit_held = false)
	right.add_child(_hit)
	if Settings.left_handed:
		controls.add_child(right)
		controls.add_child(UI.spacer())
		controls.add_child(_block)
	else:
		controls.add_child(_block)
		controls.add_child(UI.spacer())
		controls.add_child(right)
	_refresh()


func _meter(title: String, color: Color) -> Meter:
	var m := Meter.new()
	m.title = title
	m.bar_color = color
	m.custom_minimum_size.x = 150
	return m


func intro_lines() -> Array:
	var lines: Array = [{"who": "", "text": str(encounter.get("title", ""))}]
	if not GameState.has_flag("brawl_tutorial"):
		GameState.set_flag("brawl_tutorial")
		lines.append({"who": "", "text": "Mash Hit. When they wind up (watch for the \"!\"), hold Block or swipe to dodge."})
		lines.append({"who": "", "text": "Landing hits fills Power. With enough Charm, Power is a Stare that scares them off."})
		if not Settings.auto_mash:
			lines.append({"who": "", "text": "Tip: turn on Auto-mash in Settings to hold Hit instead of tapping."})
	return lines


func begin() -> void:
	Stamp.show_on(self, "Fight!", Tokens.GOLD, 0.4)
	_running = true


func _process(delta: float) -> void:
	if not _running or finished:
		return
	if Settings.auto_mash and _hit_held:
		_mash_timer -= delta
		if _mash_timer <= 0.0:
			_mash_timer = Balance.BRAWL_AUTO_MASH
			_on_hit()
	for event in engine.tick(delta):
		match event:
			"windup":
				_cue.text = "! %s winds up !" % engine.enemy_name
				Settings.buzz(10)
			"hit_you":
				_cue.text = "Ouch!"
				_field.shake()
				Settings.buzz(40)
			"blocked":
				_cue.text = "Blocked!"
			"dodged":
				_cue.text = "Dodged!"
	_refresh()
	_check_end()


func _refresh() -> void:
	_stamina.max_value = roundi(engine.max_stamina)
	_stamina.value = roundi(engine.stamina)
	_resolve.max_value = roundi(engine.max_resolve)
	_resolve.value = roundi(engine.resolve)
	_power.value = engine.power
	_power_button.restore()
	var wanted := ActionButton.Variant.PRIMARY if engine.power_ready() else ActionButton.Variant.SECONDARY
	if _power_button.variant != wanted:
		_power_button.variant = wanted
	if engine.power_ready():
		_power_button.text = "Stare" if engine.resolve <= engine.stare_threshold else "Power"
	else:
		_power_button.text = "Power"
		_power_button.set_unavailable("%d%%" % engine.power)
	var enemy_pose := "windup" if engine.is_winding_up() else "idle"
	var you_pose := "block" if engine.blocking else "idle"
	if engine.outcome == "won":
		enemy_pose = "hurt"
	elif engine.outcome == "lost":
		you_pose = "hurt"
	_field.set_state(you_pose, enemy_pose, engine.is_dodging(), engine.is_winding_up())
	if not engine.is_winding_up() and _cue.text.begins_with("!"):
		_cue.text = ""


func _on_hit() -> void:
	if not _running or finished:
		return
	if engine.hit():
		_field.punch()
	_refresh()
	_check_end()


func _on_power() -> void:
	if not _running or finished:
		return
	var result := engine.use_power()
	if result == "stare_win":
		Stamp.show_on(self, "Stare down!", Tokens.ACCENT, 0.5)
	elif result == "big_hit":
		Stamp.show_on(self, "Big hit!", Tokens.GOLD, 0.4)
		_field.punch()
	_refresh()
	_check_end()


func _dodge() -> void:
	if _running and not finished and engine.dodge():
		_cue.text = "Dodge!"
		_refresh()


func _on_field_input(event: InputEvent) -> void:
	# A quick horizontal swipe on the stage dodges.
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_swipe_from = mb.position
		elif absf(mb.position.x - _swipe_from.x) > 40.0:
			_dodge()


func _unhandled_input(event: InputEvent) -> void:
	if _running and not finished and not is_paused():
		if event.is_action_pressed("act"):
			_on_hit()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("block"):
			engine.set_block(true)
		elif event.is_action_released("block"):
			engine.set_block(false)
		if event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
			_dodge()
	super(event)


func _check_end() -> void:
	if engine.outcome == "" or finished:
		return
	_running = false
	if engine.outcome == "won":
		finish("won", {}, ["%s backs off." % engine.enemy_name])
	else:
		finish("lost", {}, ["You're worn out. Train Grit at the park for more Stamina, or Brawn at the gym for harder hits."])


func give_up() -> void:
	_running = false
	finish("lost")
