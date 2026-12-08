class_name RunEngine
extends RefCounted
## Clock-Out Run rules: a first-person dash through the office to the exit
## before the deadline. No UI; the screen calls tick() every frame and draws
## the maze from `rows`.
##
## Map legend: # wall, . floor, S start, E exit, c coworker ("quick question",
## blocks the hall), m surprise meeting (blocks), b boss patrol point,
## p printer jam, k coffee.
## Throw an Excuse to clear a coworker or meeting in front of you, or to stall
## the boss. Get caught by the boss or run out of time and you stay late.

var rows: Array = []
var pos := Vector2.ZERO       # in cells (x, y), centre of a cell is +0.5
var angle := 0.0              # radians, 0 = facing +x
var time_left := 0.0
var deadline := 0.0
var stamina := Balance.RUN_STAMINA
var excuses := Balance.RUN_EXCUSES
var frozen := 0.0             # seconds stuck (a quick question, a printer jam)
var frozen_by := ""
var outcome := ""             # "", "won", "lost"
var lost_reason := ""
var hazards: Array[Dictionary] = []  # {type, cell, active, ...}
var boss := {}                # {pos, path, step, dir, stalled}
var speed_bonus := 0.0
var last_event := ""

const RADIUS := 0.22
const BOSS_SPEED := 1.3
const BOSS_CATCH := 0.65


static func from_game(encounter: Dictionary) -> RunEngine:
	var engine := RunEngine.new()
	engine.setup(encounter, GameState.gear_bonus("run_speed"), GameState.item_count("coffee") > 0)
	return engine


func setup(encounter: Dictionary, bonus_speed: float = 0.0, start_with_coffee: bool = false) -> void:
	rows = encounter["map"]
	deadline = float(encounter.get("deadline", 75.0))
	time_left = deadline
	speed_bonus = bonus_speed
	if start_with_coffee:
		stamina = Balance.RUN_STAMINA + Balance.RUN_COFFEE
	hazards.clear()
	var patrol: Array[Vector2i] = []
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			var cell := Vector2i(x, y)
			match ch:
				"S":
					pos = Vector2(x + 0.5, y + 0.5)
				"c":
					hazards.append({"type": "coworker", "cell": cell, "active": true, "asked": false})
				"m":
					hazards.append({"type": "meeting", "cell": cell, "active": true})
				"p":
					hazards.append({"type": "printer", "cell": cell, "active": true})
				"k":
					hazards.append({"type": "coffee", "cell": cell, "active": true})
				"b":
					patrol.append(cell)
	angle = _open_direction(Vector2i(pos))
	if patrol.size() >= 2:
		var path := _path_between(patrol[0], patrol[1])
		boss = {"pos": Vector2(patrol[0]) + Vector2(0.5, 0.5), "path": path, "step": 0, "dir": 1, "stalled": 0.0}


# --- Queries -------------------------------------------------------------------

func tile(cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size():
		return "#"
	var row: String = rows[cell.y]
	if cell.x < 0 or cell.x >= row.length():
		return "#"
	return row[cell.x]


func is_wall(cell: Vector2i) -> bool:
	return tile(cell) == "#"


func is_blocked(cell: Vector2i) -> bool:
	if is_wall(cell):
		return true
	for h: Dictionary in hazards:
		if h["active"] and h["cell"] == cell and (h["type"] == "coworker" or h["type"] == "meeting"):
			return true
	return false


func facing() -> Vector2:
	return Vector2.from_angle(angle)


func exit_cell() -> Vector2i:
	for y in rows.size():
		var x := String(rows[y]).find("E")
		if x != -1:
			return Vector2i(x, y)
	return Vector2i(-1, -1)


## The blocker an Excuse would hit: the nearest active coworker, meeting or
## boss within 3 cells and roughly in front. Returns {} if none.
func excuse_target() -> Dictionary:
	var best := {}
	var best_d := 3.0
	var candidates: Array[Dictionary] = []
	for h: Dictionary in hazards:
		if h["active"] and (h["type"] == "coworker" or h["type"] == "meeting"):
			candidates.append({"hazard": h, "pos": Vector2(h["cell"]) + Vector2(0.5, 0.5)})
	if not boss.is_empty():
		candidates.append({"boss": true, "pos": boss["pos"]})
	for c: Dictionary in candidates:
		var to: Vector2 = c["pos"] - pos
		var d := to.length()
		if d < best_d and (d < 0.6 or to.normalized().dot(facing()) > 0.5):
			best = c
			best_d = d
	return best


# --- Actions -------------------------------------------------------------------

## move.y = forward/back, move.x = strafe (each -1..1); turn = -1..1.
func tick(delta: float, move: Vector2 = Vector2.ZERO, turn: float = 0.0) -> void:
	last_event = ""
	if outcome != "":
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		_lose("The clock hit the deadline. You're staying late.")
		return
	_tick_boss(delta)
	if outcome != "":
		return
	if frozen > 0.0:
		frozen -= delta
		return
	angle = wrapf(angle + turn * Balance.RUN_TURN * delta, -PI, PI)
	if move == Vector2.ZERO:
		return
	var speed := Balance.RUN_SPEED * (1.0 + speed_bonus)
	if stamina <= 0.0:
		speed *= 0.5
	stamina = maxf(0.0, stamina - Balance.RUN_STAMINA_DRAIN * delta)
	var forward := facing()
	var right := Vector2(-forward.y, forward.x)
	var step := (forward * move.y + right * move.x).limit_length(1.0) * speed * delta
	_move(step)
	_check_cell()


func throw_excuse() -> String:
	if outcome != "" or excuses <= 0:
		return ""
	var target := excuse_target()
	if target.is_empty():
		return ""
	excuses -= 1
	if target.has("boss"):
		boss["stalled"] = 4.0
		last_event = "excuse_boss"
		return "\"I've got a hard stop!\" The boss pauses to check their calendar."
	var h: Dictionary = target["hazard"]
	h["active"] = false
	if frozen_by == "coworker":
		frozen = 0.0
	last_event = "excuse"
	return "\"Let's take this offline!\" The way is clear." if h["type"] == "coworker" \
		else "\"Can we push this?\" The meeting moves to a room."


# --- Internals -------------------------------------------------------------------

func _move(step: Vector2) -> void:
	# Move on each axis separately so you slide along walls.
	var next := pos + Vector2(step.x, 0)
	if not _collides(next):
		pos = next
	next = pos + Vector2(0, step.y)
	if not _collides(next):
		pos = next


func _collides(p: Vector2) -> bool:
	for offset: Vector2 in [Vector2(-RADIUS, -RADIUS), Vector2(RADIUS, -RADIUS), Vector2(-RADIUS, RADIUS), Vector2(RADIUS, RADIUS)]:
		if is_blocked(Vector2i((p + offset).floor())):
			return true
	return false


func _check_cell() -> void:
	var cell := Vector2i(pos.floor())
	if cell == exit_cell():
		outcome = "won"
		last_event = "won"
		return
	for h: Dictionary in hazards:
		if not h["active"]:
			continue
		var near: bool = Vector2(h["cell"]).distance_to(pos - Vector2(0.5, 0.5)) < 1.15
		match h["type"]:
			"printer":
				if h["cell"] == cell:
					h["active"] = false
					frozen = Balance.RUN_JAM_SECONDS
					frozen_by = "printer"
					last_event = "printer"
			"coffee":
				if h["cell"] == cell:
					h["active"] = false
					stamina = minf(Balance.RUN_STAMINA + Balance.RUN_COFFEE, stamina + Balance.RUN_COFFEE)
					last_event = "coffee"
			"coworker":
				if near and not h["asked"]:
					h["asked"] = true
					frozen = Balance.RUN_GRAB_SECONDS
					frozen_by = "coworker"
					last_event = "grabbed"


func _tick_boss(delta: float) -> void:
	if boss.is_empty():
		return
	if boss["stalled"] > 0.0:
		boss["stalled"] = boss["stalled"] - delta
	else:
		var path: Array = boss["path"]
		if path.size() >= 2:
			var target: Vector2 = Vector2(path[boss["step"]]) + Vector2(0.5, 0.5)
			var current: Vector2 = boss["pos"]
			var to := target - current
			var travel := BOSS_SPEED * delta
			if to.length() <= travel:
				boss["pos"] = target
				var next_step: int = boss["step"] + boss["dir"]
				if next_step < 0 or next_step >= path.size():
					boss["dir"] = -boss["dir"]
					next_step = boss["step"] + boss["dir"]
				boss["step"] = next_step
			else:
				boss["pos"] = current + to.normalized() * travel
	if Vector2(boss["pos"]).distance_to(pos) < BOSS_CATCH and boss["stalled"] <= 0.0:
		_lose("\"Got a minute?\" The boss caught you. You're staying late.")


func _lose(reason: String) -> void:
	outcome = "lost"
	lost_reason = reason
	last_event = "lost"


func _open_direction(cell: Vector2i) -> float:
	for dir: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		if not is_wall(cell + dir):
			return Vector2(dir).angle()
	return 0.0


func _path_between(from: Vector2i, to: Vector2i) -> Array:
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell == to:
			break
		for dir: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var n := cell + dir
			if not is_wall(n) and not came.has(n):
				came[n] = cell
				queue.append(n)
	if not came.has(to):
		return [from]
	var path := [to]
	var at := to
	while at != from:
		at = came[at]
		path.push_front(at)
	return path
