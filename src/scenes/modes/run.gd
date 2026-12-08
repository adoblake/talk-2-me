extends EncounterScreen
## Clock-Out Run: dash through the office to the exit before the deadline.
## Mobile layout: floating stick on the left thumb (forward, back, strafe);
## drag on the right half to turn; Throw Excuse on the right thumb; the clock
## top centre. Keys: up / down move, left / right turn, Act throws an Excuse.

const TURN_PER_PX := 0.008

var engine: RunEngine
var _view: RunView
var _pad: MovementPad
var _turn_zone: Control
var _clock: Label
var _stamina: Meter
var _cue: Label
var _excuse: ActionButton
var _running := false


func default_encounter() -> String:
	return "clockout_run"


func build_encounter() -> void:
	is_battle = true
	var coffee := GameState.item_count("coffee") > 0
	engine = RunEngine.from_game(encounter)
	if coffee and not params.get("lab", false):
		GameState.use_item("coffee")
	_view = RunView.new()
	_view.engine = engine
	add_child(_view)
	move_child(_view, 1)

	_turn_zone = Control.new()
	_turn_zone.mouse_filter = Control.MOUSE_FILTER_STOP
	_turn_zone.gui_input.connect(_on_turn_input)
	add_child(_turn_zone)
	move_child(_turn_zone, 2)
	_pad = MovementPad.new()
	add_child(_pad)
	move_child(_pad, 3)
	_place_zones()

	var column := UI.vbox(Tokens.SPACE_2)
	safe.add_child(column)
	_clock = UI.label("", "DisplayLabel")
	_clock.add_theme_color_override("font_outline_color", Tokens.NAVY_DEEP)
	_clock.add_theme_constant_override("outline_size", Tokens.SPACE_1)
	column.add_child(header(_clock))
	var row := UI.hbox(Tokens.SPACE_3)
	_stamina = Meter.new()
	_stamina.title = "Stamina"
	_stamina.bar_color = Tokens.METER_STAMINA
	_stamina.custom_minimum_size.x = 150
	row.add_child(_stamina)
	column.add_child(row)
	_cue = UI.label("", "HeadingLabel", true)
	_cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cue.add_theme_color_override("font_outline_color", Tokens.NAVY_DEEP)
	_cue.add_theme_constant_override("outline_size", Tokens.SPACE_1)
	column.add_child(_cue)
	column.add_child(UI.spacer())
	var controls := UI.hbox(Tokens.SPACE_3)
	column.add_child(controls)
	_excuse = UI.button("Throw Excuse", _on_excuse, ActionButton.Variant.PRIMARY, Tokens.TAP_ACTION)
	_excuse.custom_minimum_size.x = 170
	if Settings.left_handed:
		controls.add_child(_excuse)
		controls.add_child(UI.spacer())
	else:
		controls.add_child(UI.spacer())
		controls.add_child(_excuse)
	_refresh()


func _place_zones() -> void:
	# Stick on the dominant-thumb side's opposite half; turning on the other.
	var stick_left := not Settings.left_handed
	_pad.anchor_left = 0.0 if stick_left else 0.5
	_pad.anchor_right = 0.5 if stick_left else 1.0
	_pad.anchor_top = 0.3
	_pad.anchor_bottom = 1.0
	_turn_zone.anchor_left = 0.5 if stick_left else 0.0
	_turn_zone.anchor_right = 1.0 if stick_left else 0.5
	_turn_zone.anchor_top = 0.3
	_turn_zone.anchor_bottom = 1.0


func intro_lines() -> Array:
	var lines: Array = [{"who": "", "text": str(encounter.get("title", ""))}]
	if encounter.get("tutorial", false):
		lines.append({"who": "Marco", "text": "First day? Here's the trick: get to the EXIT before the clock runs out, and dodge the boss."})
		lines.append({"who": "Marco", "text": "Left thumb walks, drag on the right to turn. If someone corners you with a \"quick question\", throw an Excuse."})
	lines.append({"who": "", "text": "Deadline: %d seconds. You have %d Excuses." % [roundi(engine.deadline), engine.excuses]})
	return lines


func begin() -> void:
	Stamp.show_on(self, "Go!", Tokens.GOLD, 0.3)
	_running = true


func _process(delta: float) -> void:
	if not _running or finished:
		return
	var move := Vector2(_pad.vector.x, -_pad.vector.y)
	var keys := InputActions.move_vector()
	move.y += -keys.y
	var turn := keys.x
	engine.tick(delta, move.limit_length(1.0), turn)
	match engine.last_event:
		"grabbed":
			_cue.text = "\"Got a quick question...\" Throw an Excuse!"
			Settings.buzz(20)
		"printer":
			_cue.text = "Printer jam! Stuck for a moment."
		"coffee":
			_cue.text = "Coffee! Stamina up."
	if engine.frozen <= 0.0 and _cue.text.begins_with("\"Got"):
		_cue.text = ""
	_refresh()
	if engine.outcome != "":
		_running = false
		if engine.outcome == "won":
			Stamp.show_on(self, "Clocked out!", Tokens.GOOD, 0.6)
			finish("won", {}, ["Out with %d seconds to spare." % roundi(engine.time_left)])
		else:
			finish("lost", {}, [engine.lost_reason])


func _refresh() -> void:
	var t := ceili(engine.time_left)
	_clock.text = "%d:%02d" % [t / 60, t % 60]
	_clock.add_theme_color_override("font_color", Tokens.BAD if engine.time_left < 15.0 else Tokens.GOLD)
	_stamina.max_value = roundi(Balance.RUN_STAMINA + Balance.RUN_COFFEE)
	_stamina.value = roundi(engine.stamina)
	_excuse.restore()
	_excuse.text = "Throw Excuse (%d)" % engine.excuses
	if engine.excuses <= 0:
		_excuse.set_unavailable("None left")


func _on_excuse() -> void:
	if not _running or finished:
		return
	var message := engine.throw_excuse()
	if message == "":
		toast("Nobody close enough. Face them first." if engine.excuses > 0 else "No Excuses left.", Toast.Kind.ERROR)
	else:
		Stamp.show_on(self, "Excuse!", Tokens.GOLD, 0.3)
		_cue.text = message
	_refresh()


func _on_turn_input(event: InputEvent) -> void:
	if not _running or finished:
		return
	if event is InputEventScreenDrag:
		engine.angle = wrapf(engine.angle + (event as InputEventScreenDrag).relative.x * TURN_PER_PX, -PI, PI)
	elif event is InputEventMouseMotion and ((event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT):
		engine.angle = wrapf(engine.angle + (event as InputEventMouseMotion).relative.x * TURN_PER_PX, -PI, PI)


func _unhandled_input(event: InputEvent) -> void:
	if _running and not finished and event.is_action_pressed("act"):
		_on_excuse()
		get_viewport().set_input_as_handled()
		return
	super(event)


func give_up() -> void:
	_running = false
	finish("lost", {}, ["You decide to stay late."])
