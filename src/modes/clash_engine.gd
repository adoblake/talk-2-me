class_name ClashEngine
extends RefCounted
## Party Clash rules (group standoffs). No UI.
## You plus up to 3 Bonded friends, each with a role, wear down the other
## group's Stubbornness. Each round every member picks an action from the menu:
## Argue, Persuade, Item, Call for Help, Run. Two friends acting together can
## combo for bonus damage. Then the other group pushes back on your Patience.

const ACTIONS := ["argue", "persuade", "item", "help", "run"]
const ACTION_NAMES := {"argue": "Argue", "persuade": "Persuade", "item": "Item", "help": "Call for Help", "run": "Run"}
const ROLE_BOOST := {"Talker": "argue", "Charmer": "persuade", "Planner": "item", "Tough": "argue"}
## Pairs of (role or "", action) that combo when both happen in one round.
const COMBOS := [
	{"name": "Show Ticket + Group Stare", "a": ["", "item"], "b": ["Tough", "argue"]},
	{"name": "Good Cop, Bad Cop", "a": ["", "argue"], "b": ["Charmer", "persuade"]},
	{"name": "Fine Print", "a": ["Planner", "item"], "b": ["Talker", "argue"]},
]

var party: Array[Dictionary] = []     # {id, name, role, patience, max, power}
var enemies: Array[Dictionary] = []   # {name, stub, max, weak, line}
var plan := {}                        # member index -> {"action", "target"}
var help_used := false
var key_item := "Item"
var help_name := "Call for Help"
var foe_attack := 5
var round_number := 1
var outcome := ""                     # "", "won", "lost", "ran"
var last := {}
var history: Array[String] = []


static func from_game(encounter: Dictionary) -> ClashEngine:
	var engine := ClashEngine.new()
	var friends := []
	for id: String in Characters.PARTY_FRIENDS:
		if GameState.bond(id) >= 2:
			friends.append({"id": id, "bond": GameState.bond(id)})
	if GameState.partner != "":
		friends.append({"id": GameState.partner, "bond": GameState.bond(GameState.partner)})
	engine.setup(encounter, GameState.player_name, GameState.stats, friends)
	return engine


func setup(encounter: Dictionary, player_name: String, player_stats: Dictionary, friends: Array) -> void:
	key_item = encounter.get("key_item", "Item")
	help_name = encounter.get("help", "Call for Help")
	foe_attack = encounter.get("foe_attack", 5)
	party.clear()
	var you_power := (int(player_stats.get("charm", 3)) + int(player_stats.get("wits", 3))) / 2
	var you_patience := Balance.PATIENCE_BASE + int(player_stats.get("poise", 3)) * 2
	party.append({"id": "you", "name": player_name, "role": "", "patience": you_patience,
		"max": you_patience, "power": you_power})
	for f: Dictionary in friends.slice(0, Balance.PARTY_MAX - 1):
		var c := Characters.get_character(f["id"])
		var patience := Balance.PATIENCE_BASE + 2 * int(f["bond"])
		party.append({"id": f["id"], "name": c["name"], "role": c.get("party_role", "Talker"),
			"patience": patience, "max": patience, "power": 4 + int(f["bond"])})
	enemies.clear()
	for e: Dictionary in encounter.get("enemies", []):
		enemies.append({"name": e["name"], "stub": e["stubbornness"], "max": e["stubbornness"],
			"weak": e["weak"], "line": e["line"]})


# --- Queries -------------------------------------------------------------------

func can_act(member: int) -> bool:
	return member >= 0 and member < party.size() and party[member]["patience"] > 0


func living_enemies() -> Array[int]:
	var out: Array[int] = []
	for i in enemies.size():
		if enemies[i]["stub"] > 0:
			out.append(i)
	return out


func next_to_choose() -> int:
	for i in party.size():
		if can_act(i) and not plan.has(i):
			return i
	return -1


func is_ready() -> bool:
	return outcome == "" and next_to_choose() == -1


func action_label(action: String) -> String:
	match action:
		"item":
			return key_item
		"help":
			return help_name
	return ACTION_NAMES[action]


## Why an action can't be chosen right now, or "".
func unavailable_reason(member: int, action: String) -> String:
	if action == "help" and help_used:
		return "Used"
	if action == "run" and member != 0:
		return "Only you"
	return ""


# --- Actions -------------------------------------------------------------------

func choose(member: int, action: String, target: int = -1) -> bool:
	if outcome != "" or not can_act(member) or not action in ACTIONS or unavailable_reason(member, action) != "":
		return false
	if action == "run":
		outcome = "ran"
		history.append("You back off. Not worth it today.")
		return true
	var targets := living_enemies()
	if not target in targets:
		target = targets[0] if not targets.is_empty() else -1
	plan[member] = {"action": action, "target": target}
	return true


func clear_plan() -> void:
	plan.clear()


## Resolve the round: your party acts, combos fire, then they push back.
func resolve() -> void:
	if not is_ready():
		return
	last = {"combos": [], "hits": [], "pushback": []}
	var combo_mult := _find_combos()
	for member: int in plan.keys():
		var choice: Dictionary = plan[member]
		var m: Dictionary = party[member]
		if choice["action"] == "help":
			help_used = true
			for i in living_enemies():
				_damage_enemy(i, 14, m["name"] + ": " + help_name)
			continue
		var target: int = choice["target"]
		if target < 0 or enemies[target]["stub"] <= 0:
			var alive := living_enemies()
			if alive.is_empty():
				break
			target = alive[0]
		var base: float = 6.0 + float(m["power"])
		if choice["action"] == "item":
			base += 4.0
		if ROLE_BOOST.get(m["role"], "") == choice["action"]:
			base *= 1.3
		if enemies[target]["weak"] == choice["action"]:
			base *= Balance.TONE_MATCH
		base *= combo_mult.get(member, 1.0)
		_damage_enemy(target, roundi(base), "%s: %s" % [m["name"], _label_for(m, choice["action"])])
	plan.clear()
	if living_enemies().is_empty():
		outcome = "won"
		history.append("They give up. You win the standoff!")
		return
	_push_back()
	round_number += 1


func _label_for(member: Dictionary, action: String) -> String:
	if action == "argue" and member["role"] == "Tough":
		return "Group Stare"
	return action_label(action)


func _find_combos() -> Dictionary:
	var mult := {}
	for combo: Dictionary in COMBOS:
		var a := _member_matching(combo["a"])
		var b := _member_matching(combo["b"], a)
		if a != -1 and b != -1:
			mult[a] = Balance.COMBO_MULT
			mult[b] = Balance.COMBO_MULT
			last["combos"].append(combo["name"])
			history.append("Combo! %s" % combo["name"])
	return mult


func _member_matching(spec: Array, exclude: int = -1) -> int:
	for member: int in plan.keys():
		if member == exclude:
			continue
		var role_ok: bool = spec[0] == "" or party[member]["role"] == spec[0]
		if role_ok and plan[member]["action"] == spec[1]:
			return member
	return -1


func _damage_enemy(i: int, amount: int, label: String) -> void:
	var e := enemies[i]
	var applied := mini(amount, e["stub"])
	e["stub"] -= applied
	last["hits"].append({"enemy": i, "amount": applied})
	history.append("%s (%d)" % [label, applied])
	if e["stub"] <= 0:
		history.append("%s gives up." % e["name"])


func _push_back() -> void:
	var living := []
	for i in party.size():
		if can_act(i):
			living.append(i)
	var enemy_list := living_enemies()
	for n in enemy_list.size():
		if living.is_empty():
			break
		var target: int = living[(round_number + n) % living.size()]
		var e := enemies[enemy_list[n]]
		party[target]["patience"] = maxi(0, party[target]["patience"] - foe_attack)
		last["pushback"].append({"member": target, "amount": foe_attack})
		history.append("%s: \"%s\" %s loses patience." % [e["name"], e["line"], party[target]["name"]])
	if party[0]["patience"] <= 0:
		outcome = "lost"
		history.append("You've had enough. You walk away.")
