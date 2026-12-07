class_name CityField
extends Control
## Placeholder district, drawn in code until real tiles exist: a tinted tile
## grid, three labelled spots and the player as a chibi-proportioned block in
## the accent colour (the accent always marks the player's character).

const TILE := 16
const SPOTS := {
	# id: [label, centre as a fraction of the field, size in px]
	"home": ["Home", Vector2(0.18, 0.38), Vector2(72, 56)],
	"bus_stop": ["Bus stop", Vector2(0.5, 0.3), Vector2(56, 32)],
	"job_centre": ["Job centre", Vector2(0.82, 0.38), Vector2(80, 64)],
}

var player := Vector2(-1, -1)


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_on_resized)


func _on_resized() -> void:
	if player.x < 0:
		player = Vector2(size.x * 0.5, size.y * 0.62)
	player = _clamped(player)
	queue_redraw()


func move_player(delta: Vector2) -> void:
	if delta == Vector2.ZERO:
		return
	player = _clamped(player + delta)
	queue_redraw()


func spot_rect(id: String) -> Rect2:
	var entry: Array = SPOTS[id]
	var centre: Vector2 = entry[1] * size
	var spot_size: Vector2 = entry[2]
	return Rect2((centre - spot_size / 2.0).round(), spot_size)


## Id of the spot within `reach` px of the player's feet, or "".
func spot_near_player(reach: float) -> String:
	var best := ""
	var best_distance := reach
	for id: String in SPOTS.keys():
		var rect := spot_rect(id)
		var door := Vector2(rect.get_center().x, rect.end.y)
		var distance := door.distance_to(player)
		if distance <= best_distance:
			best = id
			best_distance = distance
	return best


func _clamped(p: Vector2) -> Vector2:
	# Keep the whole sprite on screen and below the HUD strip.
	var half := Tokens.SPRITE_WORLD.x / 2.0
	return Vector2(
		clampf(p.x, half, maxf(half, size.x - half)),
		clampf(p.y, Tokens.SPRITE_WORLD.y + 48.0, maxf(Tokens.SPRITE_WORLD.y + 48.0, size.y - 8.0)))


func _draw() -> void:
	var tint: Color = Districts.ALL.get(GameState.district, {}).get("tint", Tokens.NAVY_RAISED)
	draw_rect(Rect2(Vector2.ZERO, size), tint.darkened(0.35))
	var light := tint.darkened(0.25)
	for y in range(0, ceili(size.y / TILE)):
		for x in range(0, ceili(size.x / TILE)):
			if (x + y) % 2 == 0:
				draw_rect(Rect2(x * TILE, y * TILE, TILE, TILE), light)

	var font := get_theme_default_font()
	var font_size := Tokens.TYPE_CAPTION
	for id: String in SPOTS.keys():
		var rect := spot_rect(id)
		draw_rect(rect, Tokens.NAVY)
		draw_rect(rect, Tokens.GOLD, false, 2.0)
		draw_rect(Rect2(rect.get_center().x - 8, rect.end.y - 18, 16, 18), Tokens.NAVY_DEEP)  # door
		draw_string(font, Vector2(rect.position.x, rect.position.y - 4), SPOTS[id][0],
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, Tokens.INK)

	_draw_player()


func _draw_player() -> void:
	# 40 x 60 chibi block: head about half the height. `player` is the feet.
	var w := float(Tokens.SPRITE_WORLD.x)
	var h := float(Tokens.SPRITE_WORLD.y)
	var top_left := (player - Vector2(w / 2.0, h)).round()
	draw_ellipse_shadow(Vector2(player.x, player.y - 1), w * 0.4)
	var head := Rect2(top_left + Vector2(4, 0), Vector2(w - 8, h * 0.5))
	var body := Rect2(top_left + Vector2(10, h * 0.5), Vector2(w - 20, h * 0.5 - 2))
	for part: Rect2 in [body, head]:
		draw_rect(part.grow(1), Tokens.NAVY_DEEP)
		draw_rect(part, Tokens.ACCENT)
	# Eyes, so it reads as a face.
	draw_rect(Rect2(head.position + Vector2(8, 14), Vector2(4, 6)), Tokens.NAVY_DEEP)
	draw_rect(Rect2(head.position + Vector2(head.size.x - 12, 14), Vector2(4, 6)), Tokens.NAVY_DEEP)


func draw_ellipse_shadow(centre: Vector2, radius: float) -> void:
	draw_set_transform(centre, 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
