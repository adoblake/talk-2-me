extends Node
## The live game: character, stats, resources, clock, Talents, Items, Evidence,
## Bonds, goals and story flags. Pure data + rules, no UI. Converts to and from
## a Dictionary for saving (schema 2; schema-1 saves are migrated on load).

signal changed
signal time_advanced(day: int, block: int)
signal day_ended(new_day: int)
signal rent_day(day: int)
signal leveled_up(level: int)
signal message_received(message: Dictionary)

enum Goal { NOT_STARTED, IN_PROGRESS, DONE }

const SCHEMA_VERSION := 2

var active := false   # false until a game is started or loaded

# --- Character -----------------------------------------------------------------
var player_name := ""
var pronouns := "they"
var background_id := ""
var look := {}
var stats := {}
var unspent_points := 0
var level := 1
var xp := 0
var moves: Array = []            # signature Move ids chosen at levels 3, 6, 10, 15
var pending_move_levels: Array = []  # milestone levels still waiting for a choice

# --- Resources -----------------------------------------------------------------
var cash := 0
var energy := 0
var rep := 0
var smooth := 0   # reputation from Discussions
var tough := 0    # reputation from Battles
var tension := 0  # household tension while living with family / roommates

# --- Clock and place -------------------------------------------------------------
var day := 1                # 1..365
var block := 0              # index into Balance.TIME_BLOCKS; == size() means the day is spent
var district := "maple_row"

# --- Goals and story --------------------------------------------------------------
var goals := {"job": Goal.NOT_STARTED, "home": Goal.NOT_STARTED, "relationship": Goal.NOT_STARTED}
var flags := {}             # story flags and counters, e.g. {"tutorial_done": true, "courses": 2}
var cooldowns := {}         # encounter id -> first day it can be retried
var messages: Array = []    # {from, text, day, read}

# --- Collections -------------------------------------------------------------------
var talents := {}           # talent id -> {"level": int, "xp": int}
var team: Array = []        # up to 4 talent ids, in order
var items := {}             # item id -> count
var gear: Array = []        # owned gear ids
var outfit := ""            # equipped gear id
var evidence: Array = []    # evidence and memory ids in the binder
var collection: Array = []  # trophies: {"title": String, "day": int}
var bonds := {}             # character id -> 0..5

# --- Life ------------------------------------------------------------------------
var job := {}               # {"id", "title", "wage", "shifts", "permanent", "week_shifts"}
var home := {}              # {"listing", "location", "district", "rent"} once moved out
var partner := ""           # character id once official
var dates := {}             # dateable id -> dates won
var has_car := false


func new_game(background: String, name_text: String = "Alex", pronoun_text: String = "they",
		look_choice: Dictionary = {}) -> void:
	var bg := Backgrounds.get_background(background)
	reset()
	active = true
	background_id = background
	player_name = name_text.strip_edges().left(16)
	if player_name.is_empty():
		player_name = "Alex"
	pronouns = pronoun_text.strip_edges().left(16)
	if pronouns.is_empty():
		pronouns = "they"
	look = look_choice.duplicate()
	for stat: String in Balance.STATS:
		stats[stat] = Balance.STAT_BASE
	for stat: String in bg["lean"]:
		stats[stat] += Balance.STAT_LEAN_BONUS
	cash = bg["cash"]
	district = bg["district"]
	for talent: String in bg["talents"]:
		add_talent(talent)
	energy = max_energy()
	bonds = {"mom": 1, "dee": 1}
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
	moves = []
	pending_move_levels = []
	cash = 0
	energy = 0
	rep = 0
	smooth = 0
	tough = 0
	tension = 0
	day = 1
	block = 0
	district = "maple_row"
	goals = {"job": Goal.NOT_STARTED, "home": Goal.NOT_STARTED, "relationship": Goal.NOT_STARTED}
	flags = {}
	cooldowns = {}
	messages = []
	talents = {}
	team = []
	items = {}
	gear = []
	outfit = ""
	evidence = []
	collection = []
	bonds = {}
	job = {}
	home = {}
	partner = ""
	dates = {}
	has_car = false


# --- Derived values ------------------------------------------------------------

func max_energy() -> int:
	return Balance.max_energy(stat("grit"))


func stat(id: String) -> int:
	return int(stats.get(id, 0))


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


func is_weekend() -> bool:
	return day % Balance.DAYS_PER_WEEK in [6, 0]


func is_year_over() -> bool:
	return day > Balance.DAYS_PER_YEAR


func clock_label() -> String:
	return "Day %d · %s" % [day, block_name().capitalize()]


func goals_done() -> int:
	var done := 0
	for goal: String in goals.keys():
		if goals[goal] == Goal.DONE:
			done += 1
	return done


## The place you sleep: your own place once you've moved out, else your Background's home.
func home_location() -> String:
	if not home.is_empty():
		return home["location"]
	return Backgrounds.get_background(background_id).get("home", "home") if background_id != "" else "home"


func home_district() -> String:
	if not home.is_empty():
		return home["district"]
	return Backgrounds.get_background(background_id)["district"] if background_id != "" else "maple_row"


func lives_with_others() -> bool:
	return home.is_empty()


func weekly_rent() -> int:
	if home.is_empty():
		return Balance.HOUSEHOLD_SHARE
	return int(ceil(int(home["rent"]) / 4.0))


# --- Rules: time, energy, money ---------------------------------------------------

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


func lose_energy(amount: int) -> void:
	energy = maxi(0, energy - amount)
	changed.emit()


func gain_energy(amount: int) -> void:
	energy = mini(max_energy(), energy + amount)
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


## Pay this week's rent or household share. Returns false if short.
func pay_rent() -> bool:
	var amount := weekly_rent()
	if cash >= amount:
		cash -= amount
		changed.emit()
		return true
	if lives_with_others():
		tension += 1
	else:
		rep = maxi(0, rep - 1)
	changed.emit()
	return false


func _advance_blocks(amount: int) -> void:
	# Using the night block spends the day; only sleeping (end_day) moves on.
	block = mini(block + amount, Balance.TIME_BLOCKS.size())
	time_advanced.emit(day, block)


# --- Rules: stats and levels ----------------------------------------------------

func add_stat(id: String, amount: int) -> void:
	if not stats.has(id):
		return
	stats[id] = clampi(int(stats[id]) + amount, 1, Balance.STAT_CAP)
	changed.emit()


func add_xp(amount: int) -> void:
	if amount <= 0 or level >= Balance.LEVEL_CAP:
		return
	xp += amount
	while level < Balance.LEVEL_CAP and xp >= Balance.xp_to_next(level):
		xp -= Balance.xp_to_next(level)
		level += 1
		unspent_points += Balance.POINTS_PER_LEVEL
		if level in Balance.MOVE_LEVELS:
			pending_move_levels.append(level)
		leveled_up.emit(level)
	if level >= Balance.LEVEL_CAP:
		xp = 0
	changed.emit()


func spend_point(id: String) -> bool:
	if unspent_points <= 0 or not stats.has(id) or stats[id] >= Balance.STAT_CAP:
		return false
	stats[id] += 1
	unspent_points -= 1
	changed.emit()
	return true


## Choose a signature Move offered at a milestone level.
func choose_move(milestone: int, move_id: String) -> bool:
	if not milestone in pending_move_levels:
		return false
	var options: Array = Talents.SIGNATURE_MOVES.get(milestone, [])
	for option: Dictionary in options:
		if option["id"] == move_id:
			moves.append(move_id)
			pending_move_levels.erase(milestone)
			changed.emit()
			return true
	return false


# --- Rules: Talents, team, items, gear, evidence -------------------------------------

func add_talent(id: String) -> bool:
	if talents.has(id) or not Talents.ALL.has(id):
		return false
	talents[id] = {"level": 1, "xp": 0}
	if team.size() < Balance.TEAM_MAX:
		team.append(id)
	changed.emit()
	return true


func talent_level(id: String) -> int:
	return int(talents.get(id, {}).get("level", 0))


## Record a use; Talents level up with use. Returns true on a level-up.
func train_talent(id: String, amount: int = Balance.TALENT_XP_PER_USE) -> bool:
	if not talents.has(id):
		return false
	var t: Dictionary = talents[id]
	t["xp"] = int(t["xp"]) + amount
	var up := false
	while int(t["xp"]) >= Balance.TALENT_XP_PER_LEVEL * int(t["level"]):
		t["xp"] = int(t["xp"]) - Balance.TALENT_XP_PER_LEVEL * int(t["level"])
		t["level"] = int(t["level"]) + 1
		up = true
	return up


func set_team(ids: Array) -> bool:
	if ids.is_empty() or ids.size() > Balance.TEAM_MAX:
		return false
	for id in ids:
		if not talents.has(id) or ids.count(id) > 1:
			return false
	team = ids.duplicate()
	changed.emit()
	return true


func add_item(id: String, amount: int = 1) -> void:
	items[id] = int(items.get(id, 0)) + amount
	changed.emit()


func item_count(id: String) -> int:
	return int(items.get(id, 0))


func use_item(id: String) -> bool:
	if item_count(id) <= 0:
		return false
	items[id] = item_count(id) - 1
	if items[id] == 0:
		items.erase(id)
	changed.emit()
	return true


func add_gear(id: String) -> void:
	if not id in gear:
		gear.append(id)
	if outfit == "":
		outfit = id
	changed.emit()


func gear_bonus(key: String) -> float:
	if outfit == "":
		return 0.0
	return float(Items.GEAR.get(outfit, {}).get(key, 0))


func add_evidence(id: String) -> bool:
	if id in evidence:
		return false
	evidence.append(id)
	changed.emit()
	return true


func has_evidence(id: String) -> bool:
	return id in evidence


func add_trophy(title: String) -> void:
	collection.append({"title": title, "day": day})
	changed.emit()


# --- Rules: bonds, flags, cooldowns, messages ---------------------------------------

func bond(id: String) -> int:
	return int(bonds.get(id, 0))


func add_bond(id: String, amount: int = 1) -> void:
	bonds[id] = clampi(bond(id) + amount, 0, 5)
	changed.emit()


func flag(id: String) -> Variant:
	return flags.get(id, null)


func has_flag(id: String) -> bool:
	return flags.has(id) and flags[id] != false


func set_flag(id: String, value: Variant = true) -> void:
	flags[id] = value
	changed.emit()


func count(id: String) -> int:
	return int(flags.get(id, 0))


func bump(id: String, amount: int = 1) -> int:
	flags[id] = count(id) + amount
	changed.emit()
	return flags[id]


func set_cooldown(key: String, days: int) -> void:
	cooldowns[key] = day + days


func on_cooldown(key: String) -> bool:
	return int(cooldowns.get(key, 0)) > day


func cooldown_days_left(key: String) -> int:
	return maxi(0, int(cooldowns.get(key, 0)) - day)


func set_goal(goal: String, state: Goal) -> void:
	# Goals only move forward.
	if int(goals.get(goal, Goal.NOT_STARTED)) < state:
		goals[goal] = state
		changed.emit()


func send_message(from: String, text: String) -> void:
	var message := {"from": from, "text": text, "day": day, "read": false}
	messages.push_front(message)
	if messages.size() > 40:
		messages.resize(40)
	message_received.emit(message)
	changed.emit()


func unread_messages() -> int:
	var unread := 0
	for message: Dictionary in messages:
		if not message.get("read", false):
			unread += 1
	return unread


func mark_messages_read() -> void:
	for message: Dictionary in messages:
		message["read"] = true
	changed.emit()


# --- Save data -------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"schema": SCHEMA_VERSION,
		"player_name": player_name, "pronouns": pronouns, "background_id": background_id, "look": look,
		"stats": stats, "unspent_points": unspent_points, "level": level, "xp": xp,
		"moves": moves, "pending_move_levels": pending_move_levels,
		"cash": cash, "energy": energy, "rep": rep, "smooth": smooth, "tough": tough, "tension": tension,
		"day": day, "block": block, "district": district,
		"goals": goals, "flags": flags, "cooldowns": cooldowns, "messages": messages,
		"talents": talents, "team": team, "items": items, "gear": gear, "outfit": outfit,
		"evidence": evidence, "collection": collection, "bonds": bonds,
		"job": job, "home": home, "partner": partner, "dates": dates, "has_car": has_car,
	}


## Load from save data. Returns false if the data is not usable.
## JSON turns every number into a float, so ints are converted back here.
func from_dict(data: Dictionary) -> bool:
	var schema := int(data.get("schema", 0))
	if schema < 1 or schema > SCHEMA_VERSION:
		return false
	if not Backgrounds.ALL.has(str(data.get("background_id", ""))):
		return false
	reset()
	player_name = str(data.get("player_name", "Alex"))
	pronouns = str(data.get("pronouns", "they"))
	background_id = str(data["background_id"])
	look = _int_dict(data.get("look"))
	var stored_stats := _dict_or_empty(data.get("stats"))
	for id: String in Balance.STATS:
		stats[id] = clampi(int(stored_stats.get(id, Balance.STAT_BASE)), 1, Balance.STAT_CAP)
	unspent_points = maxi(int(data.get("unspent_points", 0)), 0)
	level = clampi(int(data.get("level", 1)), 1, Balance.LEVEL_CAP)
	xp = maxi(int(data.get("xp", 0)), 0)
	moves = _array_or_empty(data.get("moves"))
	pending_move_levels = _int_array(data.get("pending_move_levels"))
	cash = int(data.get("cash", 0))
	rep = int(data.get("rep", 0))
	smooth = int(data.get("smooth", 0))
	tough = int(data.get("tough", 0))
	tension = maxi(0, int(data.get("tension", 0)))
	day = maxi(int(data.get("day", 1)), 1)
	block = clampi(int(data.get("block", 0)), 0, Balance.TIME_BLOCKS.size())
	district = str(data.get("district", "maple_row"))
	if not Districts.MVP.has(district):
		district = "maple_row"
	var stored_goals := _dict_or_empty(data.get("goals"))
	for goal: String in goals.keys():
		goals[goal] = clampi(int(stored_goals.get(goal, Goal.NOT_STARTED)), Goal.NOT_STARTED, Goal.DONE)
	flags = _dict_or_empty(data.get("flags"))
	for key: String in flags.keys():
		if flags[key] is float:
			flags[key] = int(flags[key])
	cooldowns = _int_dict(data.get("cooldowns"))
	messages = _dated(data.get("messages"))
	for t: String in _dict_or_empty(data.get("talents")).keys():
		if Talents.ALL.has(t):
			var entry := _dict_or_empty(data["talents"][t])
			talents[t] = {"level": maxi(1, int(entry.get("level", 1))), "xp": maxi(0, int(entry.get("xp", 0)))}
	for t in _array_or_empty(data.get("team")):
		if talents.has(str(t)) and team.size() < Balance.TEAM_MAX and not team.has(str(t)):
			team.append(str(t))
	items = _int_dict(data.get("items"))
	gear = _array_or_empty(data.get("gear"))
	outfit = str(data.get("outfit", ""))
	evidence = _array_or_empty(data.get("evidence"))
	collection = _dated(data.get("collection"))
	var stored_bonds := _dict_or_empty(data.get("bonds"))
	for who: String in stored_bonds.keys():
		bonds[who] = clampi(int(stored_bonds[who]), 0, 5)
	job = _dict_or_empty(data.get("job"))
	for key in ["wage", "shifts", "week_shifts"]:
		if job.has(key):
			job[key] = int(job[key])
	home = _dict_or_empty(data.get("home"))
	if home.has("rent"):
		home["rent"] = int(home["rent"])
	partner = str(data.get("partner", ""))
	dates = _int_dict(data.get("dates"))
	has_car = bool(data.get("has_car", false))
	if schema == 1:
		_migrate_from_1()
	energy = clampi(int(data.get("energy", 0)), 0, max_energy())
	active = true
	changed.emit()
	return true


## Schema 1 (foundation build) had no Talents: give the Background's starters
## and mark the intro done so old saves drop straight into open play.
func _migrate_from_1() -> void:
	for t: String in Backgrounds.get_background(background_id)["talents"]:
		add_talent(t)
	if bonds.is_empty():
		bonds = {"mom": 1, "dee": 1}


func _dict_or_empty(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


func _array_or_empty(value: Variant) -> Array:
	return value if value is Array else []


func _int_dict(value: Variant) -> Dictionary:
	var out := {}
	for key in _dict_or_empty(value).keys():
		out[str(key)] = int(value[key])
	return out


## Arrays of {..., "day": n} records (messages, trophies) with day back to int.
func _dated(value: Variant) -> Array:
	var out := []
	for entry in _array_or_empty(value):
		if entry is Dictionary:
			var record: Dictionary = entry.duplicate()
			record["day"] = int(record.get("day", 1))
			out.append(record)
	return out


func _int_array(value: Variant) -> Array:
	var out := []
	for v in _array_or_empty(value):
		out.append(int(v))
	return out
