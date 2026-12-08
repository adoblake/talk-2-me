class_name DuelEngine
extends RefCounted
## Trainer Duel rules (jobs, promotions, dates, everyday deals). No UI.
## Your team of Talent cards faces their Concerns one at a time, phase by phase.
## Each turn: a move, switch Talent, Read, Steady, an Item or a signature Move.
## The tone triangle decides how hard a move lands. When the last Concern is
## low, play the Closer: a weak close lets the Concern recover.

var team: Array[Dictionary] = []      # {id, name, tone, level, conf, max_conf, moves}
var active := 0
var phases: Array = []                # arrays of concern ids
var phase := 0
var concerns: Array[Dictionary] = []  # current phase: {id, name, mood, hp, max_hp, attack, line, want}
var current := 0
var outcome := ""                     # "", "won", "lost"
var cant_lose := false
var revealed := {}                    # concern id -> true once Read
var mirror_turns := 0
var used_once := {}
var turns := 0
var used_talents := {}                # talent id -> uses (for leveling after)
var last := {}                        # summary of the last turn for the UI
var history: Array[String] = []

var _stats := {}
var _rep := 0
var _total_hp := 0
var _dealt := 0


## Build from an encounter definition and the player's current state.
static func from_game(encounter: Dictionary) -> DuelEngine:
	var engine := DuelEngine.new()
	var extra := 0
	if encounter.get("interview", false):
		extra += int(GameState.gear_bonus("interview_confidence"))
	if GameState.partner != "":
		extra += 5  # partner perk: boosts Composure
	var levels := {}
	for id: String in GameState.team:
		levels[id] = GameState.talent_level(id)
	engine.setup(encounter, GameState.stats, GameState.team, levels, extra, GameState.rep)
	return engine


func setup(encounter: Dictionary, player_stats: Dictionary, team_ids: Array, levels: Dictionary,
		extra_confidence: int = 0, rep_value: int = 0) -> void:
	_stats = player_stats
	_rep = rep_value
	cant_lose = encounter.get("cant_lose", false)
	phases = encounter.get("phases", [])
	team.clear()
	for id: String in team_ids:
		var data := Talents.get_talent(id)
		var lvl := maxi(1, int(levels.get(id, 1)))
		var max_conf := Talents.max_confidence(lvl) + extra_confidence
		team.append({"id": id, "name": data["name"], "tone": data["tone"], "level": lvl,
			"conf": max_conf, "max_conf": max_conf, "moves": data["moves"]})
	_total_hp = 0
	for ids: Array in phases:
		for c: String in ids:
			_total_hp += int(Concerns.get_concern(c)["hp"])
	_load_phase(0)


# --- Queries ---------------------------------------------------------------------

func talent() -> Dictionary:
	return team[active]


func concern() -> Dictionary:
	return concerns[current]


func next_concern() -> Dictionary:
	if current + 1 < concerns.size():
		return concerns[current + 1]
	if phase + 1 < phases.size():
		return Concerns.get_concern(phases[phase + 1][0])
	return {}


func is_last_concern() -> bool:
	return phase == phases.size() - 1 and current == concerns.size() - 1


func can_close() -> bool:
	return outcome == "" and is_last_concern() \
		and concern()["hp"] <= ceili(concern()["max_hp"] * Balance.CLOSER_THRESHOLD)


## 0..100: how much of the other side's total resistance you've worn down.
func impression() -> int:
	return 0 if _total_hp == 0 else clampi(roundi(100.0 * _dealt / _total_hp), 0, 100)


func alive_talents() -> Array[int]:
	var out: Array[int] = []
	for i in team.size():
		if team[i]["conf"] > 0:
			out.append(i)
	return out


func is_known(c: Dictionary) -> bool:
	return revealed.has(c["id"])


## How a move would land on the current Concern: "match", "normal".
func effectiveness(tone: String) -> String:
	if mirror_turns > 0:
		return "match"
	return "match" if Balance.tone_multiplier(tone, concern()["mood"]) > 1.0 else "normal"


# --- Actions (each one is a full turn) ---------------------------------------------

func use_move(index: int) -> void:
	if outcome != "":
		return
	var move: Dictionary = talent()["moves"][index]
	_begin_turn(move["name"])
	used_talents[talent()["id"]] = int(used_talents.get(talent()["id"], 0)) + 1
	if move["kind"] == "heal":
		var amount := roundi(move["power"] * Balance.stat_factor(_stat(move["stat"])))
		_heal(amount)
		history.append("%s recovers %d Confidence." % [talent()["name"], amount])
	else:
		var dmg := _damage(move["power"], move["tone"], _stat(move["stat"]))
		_hit_concern(dmg, effectiveness(move["tone"]) == "match")
	_end_turn()


func switch_to(index: int) -> void:
	if outcome != "" or index == active or index < 0 or index >= team.size() or team[index]["conf"] <= 0:
		return
	_begin_turn("Switch")
	active = index
	history.append("You lead with %s." % talent()["name"])
	_end_turn()


## Read: reveal the current Concern's mood and hidden Want, and the next one's name.
func read() -> void:
	if outcome != "":
		return
	_begin_turn("Read")
	revealed[concern()["id"]] = true
	var hint := "%s is %s: %s works best. They want: %s" % [
		concern()["name"], concern()["mood"].capitalize(), Balance.tone_for_mood(concern()["mood"]).capitalize(), concern()["want"]]
	var upcoming := next_concern()
	if not upcoming.is_empty():
		hint += " Next up: %s." % upcoming["name"]
	history.append(hint)
	last["read"] = hint
	_end_turn()


func steady() -> void:
	if outcome != "":
		return
	_begin_turn("Steady")
	var amount := roundi(Balance.STEADY_BASE * Balance.stat_factor(_stat("poise")))
	_heal(amount)
	history.append("Deep breath. +%d Confidence." % amount)
	_end_turn()


## Items: returns false if the item does nothing here (no turn spent).
func use_item(id: String) -> bool:
	if outcome != "" or not id in ["resume", "reference_letter", "gift", "coffee"]:
		return false
	_begin_turn(Items.item_name(id))
	match id:
		"resume":
			var dmg := 30 if concern()["id"] == "not_enough_experience" else 15
			_hit_concern(dmg, false, true)
		"reference_letter":
			_hit_concern(ceili(concern()["max_hp"] * 0.4), false, true)
		"gift":
			_hit_concern(20, false, true)
		"coffee":
			_heal(15)
			history.append("Coffee. +15 Confidence.")
	_end_turn()
	return true


## Signature Moves chosen at levels 3, 6, 10, 15. Returns false if unusable now.
func use_signature(id: String) -> bool:
	var move := Talents.signature_move(id)
	if outcome != "" or move.is_empty():
		return false
	if (move.has("heal_full") or move.has("revive")) and used_once.has(id):
		return false
	if move.has("revive") and alive_talents().size() == team.size():
		return false
	_begin_turn(move["name"])
	if move.has("mirror_turns"):
		mirror_turns = move["mirror_turns"] + 1  # +1: this turn doesn't count
		history.append("You mirror their mood.")
	elif move.has("heal_full"):
		used_once[id] = true
		_heal(talent()["max_conf"])
		history.append("A perfect pause. Fully composed.")
	elif move.has("revive"):
		used_once[id] = true
		for i in team.size():
			if team[i]["conf"] <= 0:
				team[i]["conf"] = team[i]["max_conf"] / 2
				history.append("%s is back in it." % team[i]["name"])
				break
	else:
		var power: int = move["power"]
		if move.get("rep_bonus", false):
			power += _rep * 2
		if move.has("self_cost"):
			talent()["conf"] = maxi(1, talent()["conf"] - move["self_cost"])
		var tone: String = move.get("tone", "")
		var dmg := _damage(power, tone, _stat("charm"))
		if id == "elevator_pitch" and not is_last_concern():
			dmg = _damage(12, tone, _stat("charm"))
		if move.get("ready_close", false) and is_last_concern():
			dmg = maxi(dmg, concern()["hp"] - ceili(concern()["max_hp"] * Balance.CLOSER_THRESHOLD))
		_hit_concern(dmg, tone != "" and effectiveness(tone) == "match")
		if move.get("splash", false) and outcome == "" and current + 1 < concerns.size():
			var other: Dictionary = concerns[current + 1]
			other["hp"] = maxi(1, other["hp"] - dmg / 2)
			_dealt += dmg / 2
	_end_turn()
	return true


## Closer strength with the current Talent leading. Matching tone lands harder.
func closer_power() -> int:
	var mult := Balance.TONE_MATCH if effectiveness(talent()["tone"]) == "match" else 1.0
	return roundi((Balance.CLOSER_BASE + _stat("charm")) * Balance.stat_factor(_stat("poise")) * mult)


## The Closer. A strong close wins; a weak one lets the Concern recover.
func close() -> void:
	if not can_close():
		return
	_begin_turn("Closer")
	var power := closer_power()
	var c := concern()
	if power >= c["hp"]:
		_dealt += c["hp"]
		c["hp"] = 0
		last["closed"] = true
		history.append("You close the deal!")
		outcome = "won"
		return
	var recover := ceili(c["max_hp"] * Balance.CLOSER_RECOVER)
	c["hp"] = mini(c["max_hp"], c["hp"] + recover)
	last["weak_close"] = true
	history.append("Too soon. %s recovers." % c["name"])
	_end_turn()


# --- Internals ---------------------------------------------------------------------

func _load_phase(index: int) -> void:
	phase = index
	current = 0
	concerns.clear()
	for id: String in phases[index]:
		var data := Concerns.get_concern(id)
		concerns.append({"id": id, "name": data["name"], "mood": data["mood"], "hp": data["hp"],
			"max_hp": data["hp"], "attack": data["attack"], "line": data["line"], "want": data["want"]})


func _begin_turn(action: String) -> void:
	turns += 1
	last = {"action": action, "player_dmg": 0, "enemy_dmg": 0, "effective": false}


func _end_turn() -> void:
	if outcome != "":
		return
	if mirror_turns > 0:
		mirror_turns -= 1
	_concern_attacks()


func _stat(id: String) -> int:
	return int(_stats.get(id, 0))


func _damage(power: int, tone: String, stat_value: int) -> int:
	var mult := Balance.TONE_MATCH if tone != "" and effectiveness(tone) == "match" else 1.0
	var level_mult: float = 1.0 + 0.1 * (int(talent()["level"]) - 1)
	return maxi(1, roundi(power * Balance.stat_factor(stat_value) * mult * level_mult))


func _heal(amount: int) -> void:
	talent()["conf"] = mini(talent()["max_conf"], talent()["conf"] + amount)


func _hit_concern(dmg: int, effective: bool, from_item: bool = false) -> void:
	var c := concern()
	# The last Concern can't be knocked out by a normal move: you have to close.
	var floor_hp := 1 if is_last_concern() else 0
	var applied := mini(dmg, c["hp"] - floor_hp)
	applied = maxi(applied, 0)
	c["hp"] -= applied
	_dealt += applied
	last["player_dmg"] = applied
	last["effective"] = effective
	if effective:
		history.append("It lands! %s takes %d." % [c["name"], applied])
	elif not from_item:
		history.append("%s takes %d." % [c["name"], applied])
	else:
		history.append("%s: %s takes %d." % [last["action"], c["name"], applied])
	if is_last_concern() and c["hp"] <= 1 and floor_hp == 1:
		history.append("They're wavering. Time to close!")
	if c["hp"] <= 0:
		last["ko_concern"] = true
		history.append("%s is handled." % c["name"])
		_advance_concern()


func _advance_concern() -> void:
	if current + 1 < concerns.size():
		current += 1
		history.append("Next: %s. \"%s\"" % [concern()["name"], concern()["line"]])
	elif phase + 1 < phases.size():
		_load_phase(phase + 1)
		last["new_phase"] = true
		history.append("Phase 2! %s. \"%s\"" % [concern()["name"], concern()["line"]])


func _concern_attacks() -> void:
	var c := concern()
	var reduce := minf(0.4, _stat("poise") * 0.02)
	var dmg := maxi(1, roundi(c["attack"] * (1.0 + 0.15 * phase) * (1.0 - reduce)))
	var t := talent()
	t["conf"] = maxi(0, t["conf"] - dmg)
	last["enemy_dmg"] = dmg
	if t["conf"] > 0:
		return
	if cant_lose:
		t["conf"] = 1
		history.append("%s wobbles, but Dee gives you a moment." % t["name"])
		return
	last["ko_talent"] = true
	history.append("%s is rattled out." % t["name"])
	var alive := alive_talents()
	if alive.is_empty():
		outcome = "lost"
		history.append("You've run out of answers.")
	else:
		active = alive[0]
		history.append("%s steps up." % talent()["name"])
