class_name RunView
extends Control
## First-person office view for the Clock-Out Run: a simple grid raycaster
## (walls), billboards for coworkers, meetings, the printer, coffee, the boss
## and the EXIT sign, and a minimap in the top-right corner so the maze is
## readable on a small screen.

const COLUMNS := 160
const FOV := 1.15  # radians, about 66 degrees
const CEILING := Color("#c8c0b0")
const FLOOR := Color("#6a6458")
const WALL := Color("#e8dcc0")
const WALL_SIDE := Color("#c8b898")
const MINI_CELL := 5

var engine: RunEngine
var player_look := {}
var _zbuf := PackedFloat32Array()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zbuf.resize(COLUMNS)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if engine == null:
		return
	draw_rect(Rect2(0, 0, size.x, size.y / 2.0), CEILING)
	draw_rect(Rect2(0, size.y / 2.0, size.x, size.y / 2.0), FLOOR)
	_draw_walls()
	_draw_sprites()
	_draw_minimap()


func _draw_walls() -> void:
	var dir := engine.facing()
	var plane := Vector2(-dir.y, dir.x) * tan(FOV / 2.0)
	var col_w := size.x / COLUMNS
	for c in COLUMNS:
		var cam := 2.0 * (c + 0.5) / COLUMNS - 1.0
		var ray := dir + plane * cam
		var map := Vector2i(engine.pos.floor())
		var delta := Vector2(absf(1.0 / ray.x) if ray.x != 0.0 else 1e30, absf(1.0 / ray.y) if ray.y != 0.0 else 1e30)
		var step := Vector2i(1 if ray.x >= 0.0 else -1, 1 if ray.y >= 0.0 else -1)
		var side_dist := Vector2(
			(map.x + 1.0 - engine.pos.x) * delta.x if ray.x >= 0.0 else (engine.pos.x - map.x) * delta.x,
			(map.y + 1.0 - engine.pos.y) * delta.y if ray.y >= 0.0 else (engine.pos.y - map.y) * delta.y)
		var side := 0
		for i in 64:
			if side_dist.x < side_dist.y:
				side_dist.x += delta.x
				map.x += step.x
				side = 0
			else:
				side_dist.y += delta.y
				map.y += step.y
				side = 1
			if engine.is_wall(map):
				break
		var perp := maxf(0.05, (side_dist.x - delta.x) if side == 0 else (side_dist.y - delta.y))
		_zbuf[c] = perp
		var h := size.y / perp
		var color := WALL if side == 0 else WALL_SIDE
		color = color.darkened(clampf(perp / 12.0, 0.0, 0.6))
		draw_rect(Rect2(c * col_w, (size.y - h) / 2.0, col_w + 1.0, h), color)


func _draw_sprites() -> void:
	var dir := engine.facing()
	var right := Vector2(-dir.y, dir.x)
	var half_tan := tan(FOV / 2.0)
	var sprites: Array[Dictionary] = []
	for h: Dictionary in engine.hazards:
		if h["active"]:
			sprites.append({"pos": Vector2(h["cell"]) + Vector2(0.5, 0.5), "type": h["type"]})
	if not engine.boss.is_empty():
		sprites.append({"pos": engine.boss["pos"], "type": "boss"})
	var exit := engine.exit_cell()
	if exit.x >= 0:
		sprites.append({"pos": Vector2(exit) + Vector2(0.5, 0.5), "type": "exit"})
	for s: Dictionary in sprites:
		var rel: Vector2 = s["pos"] - engine.pos
		s["depth"] = rel.dot(dir)
		s["lateral"] = rel.dot(right)
	sprites.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["depth"] > b["depth"])
	var font := get_theme_default_font()
	for s: Dictionary in sprites:
		var depth: float = s["depth"]
		if depth < 0.25:
			continue
		var sx: float = size.x / 2.0 * (1.0 + s["lateral"] / (depth * half_tan))
		var col := clampi(int(sx / size.x * COLUMNS), 0, COLUMNS - 1)
		if sx < -40.0 or sx > size.x + 40.0 or _zbuf[col] < depth:
			continue
		var h := size.y / depth
		var floor_y := (size.y + h) / 2.0
		var label := ""
		var tint := Tokens.INK
		match s["type"]:
			"coworker":
				Chibi.draw_figure(self, Vector2(sx, floor_y), {"hair": 2, "outfit": 1, "skin": 3, "face": 2}, h / 64.0)
				label = "Quick question?"
			"boss":
				Chibi.draw_figure(self, Vector2(sx, floor_y), {"hair": 8, "outfit": 5, "skin": 1, "face": 4, "body": 2}, h / 60.0)
				label = "BOSS"
				tint = Tokens.BAD
			"meeting":
				draw_rect(Rect2(sx - h * 0.45, floor_y - h * 0.45, h * 0.9, h * 0.3), Tokens.NAVY_RAISED)
				for k in 3:
					Chibi.draw_figure(self, Vector2(sx + (k - 1) * h * 0.3, floor_y - h * 0.1), {"outfit": k, "hair": k * 3, "skin": k + 2}, h / 110.0)
				label = "MEETING"
			"printer":
				draw_rect(Rect2(sx - h * 0.2, floor_y - h * 0.35, h * 0.4, h * 0.35), Color("#9aa0b0"))
				label = "Printer"
			"coffee":
				draw_rect(Rect2(sx - h * 0.08, floor_y - h * 0.18, h * 0.16, h * 0.18), Color("#8a5a30"))
				label = "Coffee"
				tint = Tokens.GOOD
			"exit":
				draw_rect(Rect2(sx - h * 0.3, floor_y - h * 0.95, h * 0.6, h * 0.25), Tokens.GOOD)
				label = "EXIT"
				tint = Tokens.NAVY
		if label != "" and h > 24.0:
			var font_size := clampi(int(h / 6.0), Tokens.TYPE_CAPTION, Tokens.TYPE_HEADING)
			var y := floor_y - h * 0.82 if s["type"] == "exit" else floor_y - h * 0.9
			draw_string_outline(font, Vector2(sx - 60, y), label, HORIZONTAL_ALIGNMENT_CENTER, 120, font_size, 3, Tokens.NAVY_DEEP)
			draw_string(font, Vector2(sx - 60, y), label, HORIZONTAL_ALIGNMENT_CENTER, 120, font_size, tint)


func _draw_minimap() -> void:
	var rows := engine.rows
	var w := String(rows[0]).length() * MINI_CELL
	var origin := Vector2(size.x - w - Tokens.EDGE_GESTURE_INSET, 56)
	draw_rect(Rect2(origin - Vector2(2, 2), Vector2(w + 4, rows.size() * MINI_CELL + 4)), Color(Tokens.NAVY_DEEP, 0.8))
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] == "#":
				draw_rect(Rect2(origin + Vector2(x, y) * MINI_CELL, Vector2(MINI_CELL, MINI_CELL)), Tokens.INK_MUTED)
	var exit := engine.exit_cell()
	draw_rect(Rect2(origin + Vector2(exit) * MINI_CELL, Vector2(MINI_CELL, MINI_CELL)), Tokens.GOOD)
	if not engine.boss.is_empty():
		draw_circle(origin + Vector2(engine.boss["pos"]) * MINI_CELL, 2.5, Tokens.BAD)
	var p := origin + engine.pos * MINI_CELL
	draw_circle(p, 2.5, Tokens.ACCENT)
	draw_line(p, p + engine.facing() * 6.0, Tokens.ACCENT, 1.0)
