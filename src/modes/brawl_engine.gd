class_name BrawlEngine
extends RefCounted
## Brawl rules: a short, real-time, side-on beat-'em-up. No UI; the screen
## calls tick() every frame. Mash Hit, hold Block, swipe to dodge. The enemy
## winds up (a visible telegraph) before every swing. A Power meter fills as you
## land hits; Power is a Stare down that scares off a weak enough opponent.
## Brawn sets damage, Grit sets Stamina, Wits widens the dodge, Charm powers Stare.

var stamina := 0.0
var max_stamina := 0.0
var resolve := 0.0
var max_resolve := 0.0
var power := 0
var blocking := false
var dodge_left := 0.0
var windup_left := 0.0
var outcome := ""          # "", "won", "lost"
var enemy_name := ""

var hit_damage := 0.0
var enemy_damage := 0.0
var attack_every := 1.5
var dodge_window := 0.25
var stare_threshold := 0.0

var _timer := 0.0


static func from_game(encounter: Dictionary) -> BrawlEngine:
	var engine := BrawlEngine.new()
	engine.setup(encounter, GameState.stats, int(GameState.gear_bonus("brawl_stamina")))
	return engine


func setup(encounter: Dictionary, player_stats: Dictionary, extra_stamina: int = 0) -> void:
	var grit := int(player_stats.get("grit", 3))
	var brawn := int(player_stats.get("brawn", 3))
	var wits := int(player_stats.get("wits", 3))
	var charm := int(player_stats.get("charm", 3))
	max_stamina = Balance.BRAWL_STAMINA_BASE + grit * 4 + extra_stamina
	stamina = max_stamina
	max_resolve = float(encounter.get("resolve", 60))
	resolve = max_resolve
	enemy_name = encounter.get("enemy", "Opponent")
	hit_damage = Balance.BRAWL_HIT_BASE + brawn * 0.5
	enemy_damage = float(encounter.get("damage", 8))
	attack_every = float(encounter.get("attack_every", 1.5))
	dodge_window = Balance.BRAWL_DODGE_BASE + wits * 0.015
	stare_threshold = charm * 3.0


func is_winding_up() -> bool:
	return windup_left > 0.0


func is_dodging() -> bool:
	return dodge_left > 0.0


func power_ready() -> bool:
	return power >= 100


## Advance time. Returns events for the screen: "windup", "hit_you", "blocked", "dodged".
func tick(delta: float) -> Array[String]:
	var events: Array[String] = []
	if outcome != "":
		return events
	dodge_left = maxf(0.0, dodge_left - delta)
	if windup_left > 0.0:
		windup_left -= delta
		if windup_left <= 0.0:
			events.append(_strike())
		return events
	_timer += delta
	if _timer >= attack_every:
		_timer = 0.0
		windup_left = Balance.BRAWL_WINDUP
		events.append("windup")
	return events


## A landed punch. Blocking or dodging means you can't punch.
func hit() -> bool:
	if outcome != "" or blocking or is_dodging():
		return false
	resolve = maxf(0.0, resolve - hit_damage)
	power = mini(100, power + Balance.BRAWL_POWER_PER_HIT)
	if resolve <= 0.0:
		outcome = "won"
	return true


func set_block(on: bool) -> void:
	blocking = on


func dodge() -> bool:
	if outcome != "" or is_dodging():
		return false
	dodge_left = dodge_window
	return true


## Power: a Stare down. Scares them off outright if their Resolve is low
## enough for your Charm; otherwise a big hit. Returns "stare_win", "big_hit" or "".
func use_power() -> String:
	if outcome != "" or not power_ready():
		return ""
	power = 0
	if resolve <= stare_threshold:
		resolve = 0.0
		outcome = "won"
		return "stare_win"
	resolve = maxf(0.0, resolve - 22.0)
	if resolve <= 0.0:
		outcome = "won"
	return "big_hit"


func _strike() -> String:
	if is_dodging():
		return "dodged"
	var dmg := enemy_damage * (0.25 if blocking else 1.0)
	stamina = maxf(0.0, stamina - dmg)
	if stamina <= 0.0:
		outcome = "lost"
	return "blocked" if blocking else "hit_you"
