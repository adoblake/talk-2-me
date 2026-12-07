extends Node
## The live game: character, stats, resources, clock and goal progress.
## Pure data + rules, no UI. Converts to and from a Dictionary for saving.

signal changed
signal time_advanced(day: int, block: int)
signal day_ended(new_day: int)
signal rent_day(day: int)
signal leveled_up(level: int)

enum Goal { NOT_STARTED, IN_PROGRESS, DONE }

const SCHEMA_VERSION := 1

var active := false   # false until a game is started or loaded

var player_name := ""
var pronouns := "they"
var background_id := ""
var look := {}

var stats := {}
var unspent_points := 0
var level := 1
var xp := 0

var cash := 0
var energy := 0
var rep := 0
var smooth := 0   # reputation from Discussions
var tough := 0    # reputation from Battles

var day := 1                # 1..365
var block := 0              # index into Balance.TIME_BLOCKS; == size() means the day is spent
var district := "maple_row"

var goals := {"job": Goal.NOT_STARTED, "home": Goal.NOT_STARTED, "relationship": Goal.NOT_STARTED}
var bonds := {}             # character id -> 0..5
var flags := {}             # story flags, e.g. {"tutorial_done": true}


func new_game(background: String, name_text: String = "Alex", pronoun_text: String = "they") -> void:
	var bg := Backgrounds.get_background(background)
	reset()
	active = true
	background_id = background
	player_name = name_text.strip_edges().left(16)
	if player_name.is_empty():
		player_name = "Alex"
	pronouns = pronoun_text
	for stat: String in Balance.STATS:
		stats[stat] = Balance.STAT_BASE
	for stat: String in bg["lean"]:
		stats[stat] += Balance.STAT_LEAN_BONUS
	cash = bg["cash"]
	district = bg["district"]
	energy = max_energy()
	changed.emit()


func reset() -> void:
	active = false
	player_name = ""
	pronouns = "they"
	background_id = ""
	look = {}
	stats = {}
	unspent_points = 0
	level = 1
	xp = 0
	cash = 0
	energy = 0
	rep = 0
	smooth = 0
	tough = 0
	day = 1
	block = 0
	district = "maple_row"
	goals = {"job": Goal.NOT_STARTED, "home": Goal.NOT_STARTED, "relationship": Goal.NOT_STARTED}
	bonds = {}
	flags = {}


# --- Derived values ------------------------------------------------------------

func max_energy() -> int:
	return Balance.max_energy(int(stats.get("grit", 0)))


func block_name() -> String:
	if is_day_spent():
		return "late"
	return Balance.TIME_BLOCKS[block]


func blocks_left() -> int:
	return Balance.TIME_BLOCKS.size() - block


func is_day_spent() -> bool:
	return blocks_left() <= 0


func week() -> int:
	return int((day - 1) / Balance.DAYS_PER_WEEK) + 1


func is_rent_day() -> bool:
	return day % Balance.DAYS_PER_WEEK == 0


func is_year_over() -> bool:
	return day > Balance.DAYS_PER_YEAR


func clock_label() -> String:
	return "Day %d · %s" % [day, block_name().capitalize()]


# --- Rules ---------------------------------------------------------------------

## Spend Time blocks and Energy on an activity. Returns false (and changes
## nothing) if the player can't afford it or the day has no blocks left.
func try_activity(time_cost: int, energy_cost: int) -> bool:
	if time_cost < 0 or energy_cost < 0:
		return false
	if time_cost > blocks_left():
		return false
	if energy < energy_cost:
		return false
	energy -= energy_cost
	_advance_blocks(time_cost)
	changed.emit()
	return true


func can_afford(amount: int) -> bool:
	return amount >= 0 and cash >= amount


func try_spend(amount: int) -> bool:
	if not can_afford(amount):
		return false
	cash -= amount
	changed.emit()
	return true


func earn(amount: int) -> void:
	cash += maxi(amount, 0)
	changed.emit()


## Go home and sleep: next day, Energy refilled. Rent falls due every 7th day.
func end_day() -> void:
	day += 1
	block = 0
	energy = max_energy()
	day_ended.emit(day)
	if is_rent_day():
		rent_day.emit(day)
	time_advanced.emit(day, block)
	changed.emit()


func add_xp(amount: int) -> void:
	if amount <= 0 or level >= Balance.LEVEL_CAP:
		return
	xp += amount
	while level < Balance.LEVEL_CAP and xp >= Balance.xp_to_next(level):
		xp -= Balance.xp_to_next(level)
		level += 1
		unspent_points += Balance.POINTS_PER_LEVEL
		leveled_up.emit(level)
	if level >= Balance.LEVEL_CAP:
		xp = 0
	changed.emit()


func spend_point(stat: String) -> bool:
	if unspent_points <= 0 or not stats.has(stat) or stats[stat] >= Balance.STAT_CAP:
		return false
	stats[stat] += 1
	unspent_points -= 1
	changed.emit()
	return true


func _advance_blocks(count: int) -> void:
	# Using the night block spends the day; only sleeping (end_day) moves on.
	block = mini(block + count, Balance.TIME_BLOCKS.size())
	time_advanced.emit(day, block)


# --- Save data -------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"schema": SCHEMA_VERSION,
		"player_name": player_name,
		"pronouns": pronouns,
		"background_id": background_id,
		"look": look,
		"stats": stats,
		"unspent_points": unspent_points,
		"level": level,
		"xp": xp,
		"cash": cash,
		"energy": energy,
		"rep": rep,
		"smooth": smooth,
		"tough": tough,
		"day": day,
		"block": block,
		"district": district,
		"goals": goals,
		"bonds": bonds,
		"flags": flags,
	}


## Load from save data. Returns false if the data is not usable.
## JSON turns every number into a float, so ints are converted back here.
func from_dict(data: Dictionary) -> bool:
	if int(data.get("schema", 0)) != SCHEMA_VERSION:
		return false  # add migrations here when SCHEMA_VERSION goes up
	if not Backgrounds.ALL.has(str(data.get("background_id", ""))):
		return false
	reset()
	player_name = str(data.get("player_name", "Alex"))
	pronouns = str(data.get("pronouns", "they"))
	background_id = str(data["background_id"])
	look = _dict_or_empty(data.get("look"))
	var stored_stats := _dict_or_empty(data.get("stats"))
	for stat: String in Balance.STATS:
		stats[stat] = clampi(int(stored_stats.get(stat, Balance.STAT_BASE)), 1, Balance.STAT_CAP)
	unspent_points = maxi(int(data.get("unspent_points", 0)), 0)
	level = clampi(int(data.get("level", 1)), 1, Balance.LEVEL_CAP)
	xp = maxi(int(data.get("xp", 0)), 0)
	cash = int(data.get("cash", 0))
	energy = clampi(int(data.get("energy", 0)), 0, max_energy())
	rep = int(data.get("rep", 0))
	smooth = int(data.get("smooth", 0))
	tough = int(data.get("tough", 0))
	day = maxi(int(data.get("day", 1)), 1)
	block = clampi(int(data.get("block", 0)), 0, Balance.TIME_BLOCKS.size())
	district = str(data.get("district", "maple_row"))
	var stored_goals := _dict_or_empty(data.get("goals"))
	for goal: String in goals.keys():
		goals[goal] = clampi(int(stored_goals.get(goal, Goal.NOT_STARTED)), Goal.NOT_STARTED, Goal.DONE)
	var stored_bonds := _dict_or_empty(data.get("bonds"))
	for who: String in stored_bonds.keys():
		bonds[who] = clampi(int(stored_bonds[who]), 0, 5)
	flags = _dict_or_empty(data.get("flags"))
	active = true
	changed.emit()
	return true


func _dict_or_empty(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}
