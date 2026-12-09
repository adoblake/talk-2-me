class_name BrawlField
extends Control
## The Brawl stage: a side-on backdrop with the two fighters at 2x scale.
## The player is on the left (with the tomato marker); the enemy faces them.

var stage: Array = [Color("#2a3048"), Color("#5a5a6a")]  # [sky, ground]
var you_look := {}
var enemy_look := {}
var _you_pose := "idle"
var _enemy_pose := "idle"
var _dodging := false
var _warning := false
var _shake := 0.0
var _punch := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS


func set_state(you_pose: String, enemy_pose: String, dodging: bool, warning: bool) -> void:
	_you_pose = you_pose
	_enemy_pose = enemy_pose
	_dodging = dodging
	_warning = warning
	queue_redraw()


func shake() -> void:
	if not Settings.reduce_motion:
		_shake = 0.2


func punch() -> void:
	_punch = 0.12


func _process(delta: float) -> void:
	if _shake > 0.0 or _punch > 0.0:
		_shake = maxf(0.0, _shake - delta)
		_punch = maxf(0.0, _punch - delta)
		queue_redraw()


func _draw() -> void:
	var sky: Color = stage[0]
	var ground: Color = stage[1]
	var horizon := size.y * 0.5
	draw_rect(Rect2(0, 0, size.x, horizon), sky)
	draw_rect(Rect2(0, horizon, size.x, size.y - horizon), ground)
	for x in range(0, int(size.x), 32):
		draw_line(Vector2(x, horizon), Vector2(x - 40, size.y), ground.darkened(0.2), 1.0)
	var offset := Vector2(sin(_shake * 80.0) * 4.0, 0) if _shake > 0.0 else Vector2.ZERO
	var s := float(Tokens.FIGHTER_SCALE)
	var feet_y := size.y * 0.63
	var you_x := size.x * 0.36 + (-36.0 if _dodging else 0.0)
	var you_pose := "hit" if _punch > 0.0 else _you_pose
	Chibi.draw_figure(self, Vector2(you_x, feet_y) + offset, you_look, s, true, false, you_pose)
	var enemy_x := size.x * 0.64
	Chibi.draw_figure(self, Vector2(enemy_x, feet_y), enemy_look, s, false, true, _enemy_pose)
	if _warning:
		var font := get_theme_default_font()
		draw_string(font, Vector2(enemy_x - 8, feet_y - 140), "!", HORIZONTAL_ALIGNMENT_LEFT, -1,
			Tokens.TYPE_DISPLAY * 2, Tokens.BAD)
