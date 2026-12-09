class_name CityField
extends Control
## A district drawn from its tile map (Districts.ALL[id]["map"]), with a
## camera that follows the player. Doors are labelled; townsfolk stand near
## the places they belong to. Tiles are drawn in code until real art exists.
## The player is the only figure with the tomato marker.

const TILE := Districts.TILE
const COLORS := {
	"T": Color("#2f5a3a"), ",": Color("#5e8c4a"), ".": Color("#c8b898"), "=": Color("#4a4a58"),
	":": Color("#a07a50"), "~": Color("#3a6a9a"), "#": Color("#6a5a7a"),
}

var district := ""
var player := Vector2.ZERO   # feet, in map px
var npcs: Array[Dictionary] = []  # {look, pos}
var _map_size := Vector2.ZERO


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func load_district(id: String, at_location: String) -> void:
	district = id
	_map_size = Vector2(Districts.size_of(id) * TILE)
	var door := Districts.cell_of(id, at_location)
	if door.x < 0:
		door = Districts.cell_of(id, "bus_stop")
	var start := door + Vector2i(0, 1)
	if not Districts.is_walkable(id, start):
		start = door
	player = (Vector2(start) + Vector2(0.5, 0.9)) * TILE
	queue_redraw()


func move_player(delta: Vector2) -> void:
	if delta == Vector2.ZERO:
		return
	var next := player + Vector2(delta.x, 0)
	if _walkable(next):
		player = next
	next = player + Vector2(0, delta.y)
	if _walkable(next):
		player = next
	queue_redraw()


func _walkable(feet: Vector2) -> bool:
	# Check both corners of a small foot box.
	for dx: float in [-8.0, 8.0]:
		var cell := Vector2i(((feet + Vector2(dx, -2)) / TILE).floor())
		if not Districts.is_walkable(district, cell):
			return false
	return true


## The door (location id) the player is standing at or just below, or "".
func location_near() -> String:
	var cell := Vector2i((player / TILE).floor())
	for offset: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i(0, -2)]:
		var loc := Districts.location_at(district, cell + offset)
		if loc != "":
			return loc
	# A little sideways reach so the player doesn't need pixel-perfect aim.
	for offset: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i.LEFT, Vector2i.RIGHT]:
		var loc := Districts.location_at(district, cell + offset)
		if loc != "":
			return loc
	return ""


func camera_offset() -> Vector2:
	var off := player - size / 2.0
	var max_off := _map_size - size
	off.x = clampf(off.x, 0.0, maxf(0.0, max_off.x)) if max_off.x > 0 else max_off.x / 2.0
	off.y = clampf(off.y, 0.0, maxf(0.0, max_off.y)) if max_off.y > 0 else max_off.y / 2.0
	return off.round()


func _draw() -> void:
	if district == "":
		return
	draw_rect(Rect2(Vector2.ZERO, size), Tokens.NAVY_DEEP)
	var off := camera_offset()
	var rows: Array = Districts.ALL[district]["map"]
	var doors: Dictionary = Districts.ALL[district]["doors"]
	var tint: Color = Districts.ALL[district]["tint"]
	var font := get_theme_default_font()
	var first := Vector2i((off / TILE).floor())
	var last := Vector2i(((off + size) / TILE).ceil())
	var labels: Array = []
	for y in range(maxi(0, first.y), mini(rows.size(), last.y + 1)):
		var row: String = rows[y]
		for x in range(maxi(0, first.x), mini(row.length(), last.x + 1)):
			var t := row[x]
			var rect := Rect2(Vector2(x, y) * TILE - off, Vector2(TILE, TILE))
			if doors.has(t):
				_draw_door(rect, t, doors[t], tint, rows, x, y)
				labels.append([rect, Districts.place_name(doors[t])])
				continue
			var color: Color = COLORS.get(t, COLORS[","])
			if t == "#":
				color = tint.darkened(0.25)
			elif t == ",":
				color = color.lerp(tint, 0.25)
			draw_rect(rect, color)
			match t:
				"T":
					draw_circle(rect.get_center(), TILE * 0.42, color.lightened(0.15))
				"=":
					if x % 2 == 0:
						draw_rect(Rect2(rect.position + Vector2(4, TILE / 2.0 - 1), Vector2(TILE - 8, 2)), Tokens.GOLD.darkened(0.2))
				"#":
					draw_rect(Rect2(rect.position + Vector2(6, 8), Vector2(8, 8)), Tokens.NAVY_DEEP.lightened(0.2))
					draw_rect(Rect2(rect.position + Vector2(18, 8), Vector2(8, 8)), Tokens.NAVY_DEEP.lightened(0.2))
				":":
					draw_line(rect.position + Vector2(0, TILE / 2.0), rect.position + Vector2(TILE, TILE / 2.0), color.darkened(0.25), 1.0)
				"~":
					draw_line(rect.position + Vector2(6, 14), rect.position + Vector2(14, 10), color.lightened(0.2), 1.0)
	# NPCs then the player, sorted by depth.
	var figures: Array = []
	for npc: Dictionary in npcs:
		figures.append([npc["pos"], npc["look"], false])
	figures.append([player, GameState.look, true])
	figures.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	for f: Array in figures:
		Chibi.draw_figure(self, f[0] - off, f[1], 0.75, f[2])
	# Place names on top so figures never hide them.
	for entry: Array in labels:
		var rect: Rect2 = entry[0]
		var text: String = entry[1]
		var pos := rect.position + Vector2(TILE / 2.0 - 60, -6)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 120, Tokens.TYPE_CAPTION, 4, Tokens.NAVY_DEEP)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 120, Tokens.TYPE_CAPTION, Tokens.INK)


func _draw_door(rect: Rect2, letter: String, _location: String, tint: Color, rows: Array, x: int, y: int) -> void:
	# Doors in a building row look like doors; open-air places (bus stop,
	# quad, boardwalk, park) are marked spots on the ground.
	var above: String = String(rows[y - 1])[x] if y > 0 else ""
	if above == "#":
		draw_rect(rect, tint.darkened(0.25))
		draw_rect(Rect2(rect.position + Vector2(8, 6), Vector2(16, 26)), Tokens.NAVY_DEEP)
		draw_rect(Rect2(rect.position + Vector2(8, 6), Vector2(16, 26)), Tokens.GOLD, false, 2.0)
	else:
		draw_rect(rect, COLORS["."])
		draw_rect(rect.grow(-4), Tokens.GOLD, false, 2.0)
		if letter == "B":
			draw_rect(Rect2(rect.position + Vector2(14, 2), Vector2(4, 28)), Tokens.NAVY_DEEP)
			draw_rect(Rect2(rect.position + Vector2(8, 2), Vector2(16, 10)), Tokens.GOLD)
