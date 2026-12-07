extends Screen
## Battle layout shell, from the Mobile layout wireframe: fighters side-on
## across the full width, HUDs along the top, Block under the left thumb,
## a 96 pt Hit under the right. Power appears above Hit only when full.
## Swipe up or down in the centre to dodge. Numbers are placeholders.
##
## Mobile rules from the doc, implemented here:
##   - "Ready... Fight!" countdown before anything can hurt you
##   - pausing or leaving the app freezes the Battle; resume after 3-2-1
##   - auto-mash: with the setting on, holding Hit attacks at a steady rate

const ENEMY_ATTACK_EVERY := 1.4
const AUTO_MASH_EVERY := 0.18
const SWIPE_MIN := 40.0
const DODGE_TIME := 0.35

enum Phase { COUNTDOWN, FIGHT, OVER }

var _phase := Phase.COUNTDOWN
var _countdown_id := 0
var _stamina: Meter
var _resolve: Meter
var _power: Meter
var _stamp: Label
var _hit: ActionButton
var _power_button: ActionButton
var _pause: PauseMenu
var _blocking := false
var _hit_held := false
var _dodge_left := 0.0
var _enemy_timer := 0.0
var _mash_timer := 0.0
var _swipe_index := -1
var _swipe_start := Vector2.ZERO
var _player_fx: ColorRect
var _enemy_fx: ColorRect


func build() -> void:
	_build_stage()
	var column := UI.vbox(0)
	safe.add_child(column)

	# Top: your HUD left, theirs right, Pause in the corner.
	var top := UI.hbox(Tokens.SPACE_3)
	column.add_child(top)
	_stamina = _meter("You · Stamina", Tokens.METER_STAMINA)
	top.add_child(_stamina)
	_power = _meter("Power", Tokens.METER_POWER)
	_power.set_value_silently(0)
	top.add_child(_power)
	top.add_child(UI.spacer())
	_resolve = _meter("Thief · Resolve", Tokens.BAD)
	top.add_child(_resolve)
	top.add_child(UI.button("Pause", _open_pause, ActionButton.Variant.SECONDARY, Tokens.TAP_MIN))

	column.add_child(UI.spacer())

	# Bottom: Block under one thumb, Hit (+ Power above it) under the other.
	var bottom := UI.hbox(Tokens.SPACE_3)
	column.add_child(bottom)
	var block := UI.button("Block", func() -> void: pass, ActionButton.Variant.SECONDARY, Tokens.TAP_ACTION + Tokens.SPACE_4)
	block.custom_minimum_size.x = Tokens.TAP_ACTION + Tokens.SPACE_4
	block.size_flags_vertical = Control.SIZE_SHRINK_END
	block.button_down.connect(func() -> void: _blocking = true)
	block.button_up.connect(func() -> void: _blocking = false)

	var attack := UI.vbox(Tokens.SPACE_2)
	attack.size_flags_vertical = Control.SIZE_SHRINK_END
	_power_button = UI.button("Power", _on_power, ActionButton.Variant.PRIMARY, Tokens.TAP_MIN)
	_power_button.visible = false  # hidden, not disabled, until the meter is full
	attack.add_child(_power_button)
	_hit = UI.button("Hit", _on_hit_pressed, ActionButton.Variant.MASH)
	_hit.button_down.connect(func() -> void:
		_hit_held = true
		_mash_timer = AUTO_MASH_EVERY)  # auto-mash: first hit lands at once
	_hit.button_up.connect(func() -> void: _hit_held = false)
	attack.add_child(_hit)

	if Settings.left_handed:
		bottom.add_child(attack)
		bottom.add_child(UI.spacer())
		bottom.add_child(block)
	else:
		bottom.add_child(block)
		bottom.add_child(UI.spacer())
		bottom.add_child(attack)

	_stamp = UI.label("", "DisplayLabel")
	_stamp.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_stamp.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_stamp.grow_vertical = Control.GROW_DIRECTION_BOTH
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stamp.z_index = 30
	add_child(_stamp)

	_pause = PauseMenu.new()
	_pause.add_option("Resume", _resume, true)
	_pause.add_option("Leave lab", func() -> void: Router.back())
	add_child(_pause)

	_countdown(["Ready...", "Fight!"])


func _build_stage() -> void:
	# Side-on stage: floor strip and two fighters at 2x sprite size.
	var stage := Control.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	move_child(stage, 1)
	var floor_rect := ColorRect.new()
	floor_rect.color = Color("#c9a86a").darkened(0.4)  # boardwalk placeholder
	floor_rect.anchor_top = 0.72
	floor_rect.anchor_right = 1.0
	floor_rect.anchor_bottom = 1.0
	floor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(floor_rect)
	var fighter := Vector2(Tokens.SPRITE_WORLD * Tokens.FIGHTER_SCALE)
	_player_fx = _fighter(stage, Tokens.ACCENT, fighter, 0.3)
	_enemy_fx = _fighter(stage, Tokens.INK_MUTED, fighter, 0.7)


func _fighter(stage: Control, color: Color, fighter_size: Vector2, x_fraction: float) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.size = fighter_size
	rect.anchor_left = x_fraction
	rect.anchor_right = x_fraction
	rect.anchor_top = 0.72
	rect.anchor_bottom = 0.72
	rect.offset_left = -fighter_size.x / 2.0
	rect.offset_right = fighter_size.x / 2.0
	rect.offset_top = -fighter_size.y
	rect.offset_bottom = 0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(rect)
	return rect


func _meter(title: String, color: Color) -> Meter:
	var m := Meter.new()
	m.title = title
	m.bar_color = color
	m.custom_minimum_size.x = 130
	m.set_value_silently(100)
	return m


# --- Loop ----------------------------------------------------------------------

func _process(delta: float) -> void:
	if _phase != Phase.FIGHT:
		return
	_dodge_left = maxf(0.0, _dodge_left - delta)
	_player_fx.modulate.a = 0.5 if _dodge_left > 0.0 else 1.0

	_enemy_timer += delta
	if _enemy_timer >= ENEMY_ATTACK_EVERY:
		_enemy_timer = 0.0
		_enemy_attack()

	if Settings.auto_mash and _hit_held:
		_mash_timer += delta
		if _mash_timer >= AUTO_MASH_EVERY:
			_mash_timer = 0.0
			_land_hit()


func _enemy_attack() -> void:
	if _dodge_left > 0.0:
		return
	_stamina.value -= 2 if _blocking else 8
	_flash(_player_fx)
	if _stamina.value <= 0:
		_finish("They got away", false)


func _on_hit_pressed() -> void:
	if _phase == Phase.FIGHT and not Settings.auto_mash:
		_land_hit()


func _land_hit() -> void:
	_resolve.value -= 4
	_power.value += 10
	_power_button.visible = _power.value >= _power.max_value
	_flash(_enemy_fx)
	Settings.buzz(10)
	if _resolve.value <= 0:
		_finish("K.O.!", true)


func _on_power() -> void:
	if _phase != Phase.FIGHT:
		return
	_resolve.value -= 25
	_power.value = 0
	_power_button.visible = false
	if _resolve.value <= 0:
		_finish("K.O.!", true)


## Short freeze-frame flash on a landed hit; skipped with reduce motion.
func _flash(target: ColorRect) -> void:
	if Settings.reduce_motion:
		return
	var tween := create_tween()
	tween.tween_property(target, "modulate", Color(2, 2, 2), 0.04)
	tween.tween_property(target, "modulate", Color.WHITE, 0.08)


# --- Dodge: swipe up or down anywhere not on a button -------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _swipe_index == -1:
			_swipe_index = touch.index
			_swipe_start = touch.position
		elif not touch.pressed and touch.index == _swipe_index:
			_swipe_index = -1
			if absf(touch.position.y - _swipe_start.y) >= SWIPE_MIN and _phase == Phase.FIGHT:
				_dodge_left = DODGE_TIME


# --- Countdown, pause, end ----------------------------------------------------

## Show each step for 0.6 s, then fight. Only the newest countdown finishes,
## so pausing mid-count and resuming never runs two at once.
func _countdown(steps: Array) -> void:
	_countdown_id += 1
	var my_id := _countdown_id
	_phase = Phase.COUNTDOWN
	for step: String in steps:
		_stamp.text = step
		await get_tree().create_timer(0.6, false).timeout  # pauses with the game
		if not is_inside_tree() or my_id != _countdown_id:
			return
	_stamp.text = ""
	_phase = Phase.FIGHT


func _open_pause() -> void:
	if _phase == Phase.OVER:
		return
	_hit_held = false
	_blocking = false
	_pause.open()


func _resume() -> void:
	_pause.close()
	_countdown(["3", "2", "1"])


func _notification(what: int) -> void:
	# A Battle never continues while the app is in the background.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_inside_tree() and _pause != null and not _pause.is_open():
			_open_pause()


func on_back() -> bool:
	if _pause.is_open():
		_resume()
	else:
		_open_pause()
	return true


func _finish(stamp: String, won: bool) -> void:
	_phase = Phase.OVER
	_stamp.text = stamp
	_stamp.add_theme_color_override("font_color", Tokens.GOLD if won else Tokens.BAD)
	await get_tree().create_timer(2.0).timeout
	if is_inside_tree():
		Router.back()
