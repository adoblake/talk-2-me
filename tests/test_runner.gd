extends Node
## Headless test runner. Run from the project folder:
##   godot --headless --path . res://tests/test_runner.tscn
## Exits with code 0 when every test passes, 1 otherwise (CI reads this).
## Each `test_*` method is one test; `check()` records failures.

const TEST_SAVE_DIR := "user://test_saves"
const TEST_SETTINGS := "user://test_settings.cfg"

var _failures: Array[String] = []
var _checks := 0
var _current := ""


func _ready() -> void:
	SaveManager.save_dir = TEST_SAVE_DIR
	var passed := 0
	var failed := 0
	for method in get_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with("test_"):
			continue
		_current = method_name
		var before := _failures.size()
		_clean_saves()
		GameState.reset()
		Story.pending_lines = []
		Story.last_location = ""
		SaveManager.current_slot = -1
		call(method_name)
		if _failures.size() == before:
			passed += 1
			print("  ok   ", method_name)
		else:
			failed += 1
			print("  FAIL ", method_name)
	_clean_saves()
	DirAccess.remove_absolute(TEST_SETTINGS)
	Settings.load_from_disk(Settings.PATH)  # back to the player's real settings

	print("")
	for failure in _failures:
		print(failure)
	print("%d passed, %d failed, %d checks" % [passed, failed, _checks])
	get_tree().quit(0 if failed == 0 else 1)


func check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append("  %s: %s" % [_current, message])


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s (expected %s, got %s)" % [message, expected, actual])


func _clean_saves() -> void:
	for slot in Balance.SAVE_SLOTS:
		SaveManager.delete_slot(slot)
		DirAccess.remove_absolute(SaveManager.slot_path(slot) + ".tmp")


# --- Tokens --------------------------------------------------------------------

func test_tap_targets_meet_platform_minimum() -> void:
	check(Tokens.TAP_MIN >= 44, "TAP_MIN is at least 44 pt")
	check(Tokens.TAP_ACTION >= Tokens.TAP_MIN, "action buttons are at least TAP_MIN")
	check(Tokens.TAP_MASH >= Tokens.TAP_ACTION, "Hit is the biggest button")


func test_body_text_never_below_16() -> void:
	check(Tokens.body_size(0.5) >= Tokens.TYPE_BODY_MIN, "tiny scale is clamped")
	check_eq(Tokens.body_size(1.0), Tokens.TYPE_BODY, "standard scale")
	check(Tokens.body_size(1.3) > Tokens.TYPE_BODY, "largest scale grows")


func test_spacing_is_on_4pt_grid() -> void:
	for value in [Tokens.SPACE_1, Tokens.SPACE_2, Tokens.SPACE_3, Tokens.SPACE_4, Tokens.SPACE_5]:
		check(value % 4 == 0, "%d is on the 4 pt grid" % value)


# --- New game ------------------------------------------------------------------

func test_new_game_applies_background() -> void:
	GameState.new_game("fresh_graduate", "Sam", "she")
	check(GameState.active, "game is active")
	check_eq(GameState.player_name, "Sam", "name")
	check_eq(GameState.cash, 120, "starting cash")
	check_eq(GameState.district, "campus_hill", "starting district")
	check_eq(GameState.stats["skill"], Balance.STAT_BASE + Balance.STAT_LEAN_BONUS, "lean adds to skill")
	check_eq(GameState.stats["charm"], Balance.STAT_BASE, "other stats at base")
	check_eq(GameState.energy, GameState.max_energy(), "starts with full energy")
	check_eq(GameState.day, 1, "day 1")


func test_new_game_blank_name_falls_back() -> void:
	GameState.new_game("hometown_kid", "   ")
	check_eq(GameState.player_name, "Alex", "blank name replaced")


# --- Time and energy -----------------------------------------------------------

func test_activity_spends_time_and_energy() -> void:
	GameState.new_game("hometown_kid")
	var start_energy := GameState.energy
	check(GameState.try_activity(1, 2), "affordable activity succeeds")
	check_eq(GameState.block, 1, "one block used")
	check_eq(GameState.energy, start_energy - 2, "energy spent")


func test_activity_refused_without_energy() -> void:
	GameState.new_game("hometown_kid")
	GameState.energy = 1
	check(not GameState.try_activity(1, 2), "not enough energy")
	check_eq(GameState.block, 0, "no time spent on refusal")
	check_eq(GameState.energy, 1, "no energy spent on refusal")


func test_day_runs_out_after_four_blocks() -> void:
	GameState.new_game("hometown_kid")
	for i in 4:
		check(GameState.try_activity(1, 0), "block %d usable" % i)
	check(GameState.is_day_spent(), "day spent after 4 blocks")
	check(not GameState.try_activity(1, 0), "nothing more until sleeping")
	check_eq(GameState.block_name(), "late", "clock reads late")


func test_negative_costs_rejected() -> void:
	GameState.new_game("hometown_kid")
	check(not GameState.try_activity(-1, 0), "negative time rejected")
	check(not GameState.try_activity(0, -5), "negative energy rejected")
	check(not GameState.try_spend(-10), "negative spend rejected")


func test_end_day_refills_and_rent_every_seventh_day() -> void:
	GameState.new_game("hometown_kid")
	var rent_days: Array[int] = []
	var on_rent := func(d: int) -> void: rent_days.append(d)
	GameState.rent_day.connect(on_rent)
	GameState.energy = 0
	GameState.try_activity(2, 0)
	GameState.end_day()
	check_eq(GameState.day, 2, "next day")
	check_eq(GameState.block, 0, "morning again")
	check_eq(GameState.energy, GameState.max_energy(), "energy refilled")
	for i in 12:
		GameState.end_day()
	GameState.rent_day.disconnect(on_rent)
	check_eq(rent_days, [7, 14] as Array[int], "rent on days 7 and 14")


func test_spending_cash() -> void:
	GameState.new_game("hometown_kid")
	check(GameState.try_spend(150), "can spend 150 of 200")
	check_eq(GameState.cash, 50, "cash left")
	check(not GameState.try_spend(51), "can't overspend")
	check_eq(GameState.cash, 50, "cash unchanged after refusal")


# --- Progression ---------------------------------------------------------------

func test_level_up_grants_points() -> void:
	GameState.new_game("hometown_kid")
	GameState.add_xp(Balance.xp_to_next(1) + Balance.xp_to_next(2))
	check_eq(GameState.level, 3, "two levels gained")
	check_eq(GameState.unspent_points, 2 * Balance.POINTS_PER_LEVEL, "points granted")
	var before: int = GameState.stats["wits"]
	check(GameState.spend_point("wits"), "point spent")
	check_eq(GameState.stats["wits"], before + 1, "stat raised")
	check(not GameState.spend_point("luck"), "unknown stat refused")


func test_level_cap() -> void:
	GameState.new_game("hometown_kid")
	GameState.add_xp(1_000_000)
	check_eq(GameState.level, Balance.LEVEL_CAP, "stops at the cap")
	check_eq(GameState.xp, 0, "no stored XP at the cap")


# --- Save data -----------------------------------------------------------------

func test_state_survives_json_round_trip() -> void:
	GameState.new_game("night_shift_hustler", "Rae")
	GameState.try_activity(2, 3)
	GameState.bonds["coworker"] = 2
	GameState.goals["job"] = GameState.Goal.IN_PROGRESS
	var expected := GameState.to_dict()
	# JSON turns ints into floats; from_dict must turn them back.
	var through_json: Dictionary = JSON.parse_string(JSON.stringify(expected))
	GameState.reset()
	check(GameState.from_dict(through_json), "loads")
	check_eq(GameState.to_dict(), expected, "identical after round trip")
	check_eq(typeof(GameState.cash), TYPE_INT, "cash is an int again")


func test_from_dict_rejects_bad_data() -> void:
	check(not GameState.from_dict({}), "empty dict rejected")
	check(not GameState.from_dict({"schema": 99, "background_id": "hometown_kid"}), "future schema rejected")
	check(not GameState.from_dict({"schema": 1, "background_id": "wizard"}), "unknown background rejected")


func test_from_dict_clamps_and_tolerates_junk() -> void:
	var ok := GameState.from_dict({
		"schema": 1, "background_id": "hometown_kid",
		"stats": {"charm": 9999, "wits": -4}, "block": 42, "energy": 500,
		"look": "not a dict", "bonds": {"mum": 12},
	})
	check(ok, "loads despite junk")
	check_eq(GameState.stats["charm"], Balance.STAT_CAP, "stat clamped to cap")
	check_eq(GameState.stats["wits"], 1, "stat clamped to 1")
	check_eq(GameState.block, Balance.TIME_BLOCKS.size(), "block clamped")
	check_eq(GameState.energy, GameState.max_energy(), "energy clamped")
	check_eq(GameState.look, {}, "bad look replaced")
	check_eq(GameState.bonds["mum"], 5, "bond clamped to 5")


# --- Save slots ----------------------------------------------------------------

func test_save_and_load_slot() -> void:
	GameState.new_game("fresh_graduate", "Kim")
	GameState.earn(55)
	check(SaveManager.save_to(1), "saved")
	check(FileAccess.file_exists(SaveManager.slot_path(1)), "file exists")
	check(not FileAccess.file_exists(SaveManager.slot_path(1) + ".tmp"), "temp file cleaned up")
	var info := SaveManager.read_slot(1)
	check_eq(info["status"], SaveManager.SlotStatus.OK, "slot readable")
	check_eq(info["label"], "Kim · Day 1 · $175", "slot label")
	GameState.reset()
	check(SaveManager.load_from(1), "loaded")
	check_eq(GameState.cash, 175, "cash restored")
	check_eq(SaveManager.current_slot, 1, "slot remembered for autosave")


func test_empty_and_damaged_slots() -> void:
	check_eq(SaveManager.read_slot(0)["status"], SaveManager.SlotStatus.EMPTY, "missing file is empty")
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir)
	var file := FileAccess.open(SaveManager.slot_path(2), FileAccess.WRITE)
	file.store_string("{ this is not json")
	file.close()
	check_eq(SaveManager.read_slot(2)["status"], SaveManager.SlotStatus.DAMAGED, "broken file is damaged")
	check(not SaveManager.load_from(2), "damaged slot won't load")
	check(not SaveManager.has_any_save(), "no usable saves")


func test_autosave_on_day_end() -> void:
	GameState.new_game("hometown_kid")
	SaveManager.save_to(0)
	GameState.end_day()  # SaveManager listens for day_ended
	var game: Dictionary = SaveManager.read_slot(0)["game"]
	check_eq(int(game["day"]), 2, "day-end autosaved")


func test_no_autosave_without_slot() -> void:
	GameState.new_game("hometown_kid")
	SaveManager.current_slot = -1
	GameState.end_day()
	check(not SaveManager.has_any_save(), "throwaway games are never written")


func test_latest_slot() -> void:
	GameState.new_game("hometown_kid")
	SaveManager.save_to(2)
	check_eq(SaveManager.latest_slot(), 2, "only save is latest")


# --- Settings ------------------------------------------------------------------

func test_settings_ignore_wrong_types() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(Settings.SECTION, "reduce_motion", "yes please")
	cfg.set_value(Settings.SECTION, "text_scale", 1.3)
	cfg.save(TEST_SETTINGS)
	Settings.load_from_disk(TEST_SETTINGS)
	check_eq(Settings.reduce_motion, false, "string for a bool ignored")
	check_eq(Settings.text_scale, 1.3, "valid value kept")


func test_input_actions_registered() -> void:
	for action in InputActions.BINDINGS.keys():
		check(InputMap.has_action(action), "%s exists" % action)


# --- Smoke: every screen builds -------------------------------------------------
# Runtime errors print "SCRIPT ERROR"; CI fails the run if any appear.

func test_every_screen_builds() -> void:
	for key: String in Router.SCREENS.keys():
		var path: String = Router.SCREENS[key]
		check(ResourceLoader.exists(path), "%s scene exists" % key)
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var screen := packed.instantiate()
		add_child(screen)  # runs _ready -> build()
		check(screen.get_child_count() > 1, "%s built its UI" % key)
		remove_child(screen)
		screen.free()
	GameState.reset()


func test_left_handed_layouts_build() -> void:
	Settings.load_from_disk(TEST_SETTINGS)  # don't touch the real settings file
	Settings.set_value("left_handed", true)
	for key in ["city", "new_game", "phone", "duel", "case", "clash", "brawl", "run"]:
		var screen := (load(Router.SCREENS[key]) as PackedScene).instantiate()
		add_child(screen)
		remove_child(screen)
		screen.free()
	Settings.set_value("left_handed", false)
	GameState.reset()


# --- Save data v2 ------------------------------------------------------------------

func test_full_state_survives_json_round_trip() -> void:
	GameState.new_game("fresh_graduate", "Ari", "xe/xem", {"hair": 3, "skin": 5})
	GameState.add_talent("storyteller")
	GameState.train_talent("spreadsheet_pro", 7)
	GameState.add_item("coffee", 2)
	GameState.add_gear("sharp_blazer")
	GameState.add_evidence("pay_stub")
	GameState.add_trophy("Hired: Barista at Tidewater Café")
	GameState.send_message("Marco", "Boardwalk tonight?")
	GameState.job = {"id": "barista", "title": "Barista", "wage": 60, "shifts": 3, "permanent": false, "week_shifts": 0}
	GameState.set_flag("tutorial_done")
	GameState.bump("courses", 2)
	GameState.set_cooldown("interview:barista", 2)
	GameState.dates["ava"] = 1
	GameState.add_xp(Balance.xp_to_next(1) + Balance.xp_to_next(2))
	var expected := GameState.to_dict()
	var through_json: Dictionary = JSON.parse_string(JSON.stringify(expected))
	GameState.reset()
	check(GameState.from_dict(through_json), "loads")
	check_eq(GameState.to_dict(), expected, "identical after round trip")
	check_eq(GameState.talent_level("spreadsheet_pro"), 2, "talent level kept")
	check_eq(GameState.pending_move_levels, [3], "move choice still pending")


func test_schema_1_save_migrates() -> void:
	check(GameState.from_dict({"schema": 1, "background_id": "fresh_graduate", "cash": 50}), "old save loads")
	check(GameState.talents.has("spreadsheet_pro"), "starter Talents added")
	check_eq(GameState.team.size(), 2, "starter team")
	check_eq(GameState.bond("mom"), 1, "starting bonds added")


func test_new_game_gives_talents_and_team() -> void:
	GameState.new_game("night_shift_hustler")
	check_eq(GameState.team, ["hustle", "night_owl"], "background Talents form the team")
	check(not GameState.set_team([]), "empty team refused")
	check(not GameState.set_team(["hustle", "hustle"]), "duplicates refused")
	check(not GameState.set_team(["storyteller"]), "unowned Talent refused")


func test_move_choice_at_level_3() -> void:
	GameState.new_game("hometown_kid")
	GameState.add_xp(Balance.xp_to_next(1) + Balance.xp_to_next(2))
	check_eq(GameState.pending_move_levels, [3], "level 3 offers a Move")
	check(not GameState.choose_move(3, "mic_drop"), "can't pick a level 15 Move")
	check(GameState.choose_move(3, "mirror"), "pick Mirror")
	check(GameState.pending_move_levels.is_empty(), "choice used")


func test_talent_levels_with_use() -> void:
	GameState.new_game("hometown_kid")
	check(not GameState.train_talent("people_person", Balance.TALENT_XP_PER_LEVEL - 1), "not yet")
	check(GameState.train_talent("people_person", 1), "levels up")
	check_eq(GameState.talent_level("people_person"), 2, "level 2")


func test_goals_only_move_forward() -> void:
	GameState.new_game("hometown_kid")
	GameState.set_goal("job", GameState.Goal.DONE)
	GameState.set_goal("job", GameState.Goal.IN_PROGRESS)
	check_eq(GameState.goals["job"], GameState.Goal.DONE, "stays done")


func test_cooldowns_count_down_by_day() -> void:
	GameState.new_game("hometown_kid")
	GameState.set_cooldown("x", 2)
	check(GameState.on_cooldown("x"), "on cooldown today")
	GameState.end_day()
	check_eq(GameState.cooldown_days_left("x"), 1, "one day left")
	GameState.end_day()
	check(not GameState.on_cooldown("x"), "free after 2 days")


# --- Data ------------------------------------------------------------------------

func test_every_encounter_is_defined() -> void:
	var ids: Array = Encounters.STATIC.keys()
	for job: String in Encounters.JOBS.keys():
		ids.append("interview:" + job)
		ids.append("promotion:" + job)
	for listing: String in Encounters.LISTINGS.keys():
		ids.append("hearing:" + listing)
	for who: String in Characters.DATEABLE:
		ids.append("heart:" + who)
		ids.append("trust:" + who)
		for n in range(1, 6):
			ids.append("date:%s:%d" % [who, n])
	for id: String in ids:
		var e := Encounters.get_encounter(id)
		check(not e.is_empty(), "%s exists" % id)
		check(Story.MODE_SCREENS.has(e.get("mode", "")), "%s has a mode" % id)
		if e.get("mode", "") == "duel":
			for phase: Array in e["phases"]:
				for c: String in phase:
					check(Concerns.ALL.has(c), "%s: concern %s exists" % [id, c])


func test_district_doors_are_reachable() -> void:
	for d: String in Districts.MVP:
		var start := Districts.cell_of(d, "bus_stop")
		check(start.x >= 0, "%s has a bus stop" % d)
		var seen := {start: true}
		var queue: Array[Vector2i] = [start]
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_front()
			for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var n := cell + dir
				if not seen.has(n) and Districts.is_walkable(d, n):
					seen[n] = true
					queue.append(n)
		for letter: String in Districts.ALL[d]["doors"].keys():
			var loc: String = Districts.ALL[d]["doors"][letter]
			check(seen.has(Districts.cell_of(d, loc)), "%s: %s reachable" % [d, loc])


func test_run_mazes_are_solvable() -> void:
	for id in ["clockout_first", "clockout_early"]:
		var engine := RunEngine.new()
		engine.setup(Encounters.get_encounter(id))
		var exit := engine.exit_cell()
		check(exit.x >= 0, "%s has an exit" % id)
		var path: Array = engine._path_between(Vector2i(engine.pos.floor()), exit)
		check(path.size() > 1 and path[-1] == exit, "%s: exit reachable" % id)


# --- Trainer Duel ------------------------------------------------------------------

func _stats(value: int) -> Dictionary:
	var out := {}
	for s: String in Balance.STATS:
		out[s] = value
	return out


func _play_duel(engine: DuelEngine) -> void:
	for turn in 300:
		if engine.outcome != "":
			return
		if engine.can_close() and engine.closer_power() >= engine.concern()["hp"]:
			engine.close()
			continue
		var best := 0
		var moves: Array = engine.talent()["moves"]
		for i in moves.size():
			if moves[i]["kind"] == "hit" and engine.effectiveness(moves[i]["tone"]) == "match":
				best = i
		if moves[best]["kind"] != "hit":
			best = 0
		engine.use_move(best)


func test_duel_strong_player_wins_by_closing() -> void:
	var engine := DuelEngine.new()
	engine.setup(Encounters.get_encounter("grocery_haggle"), _stats(20), ["people_person", "calm_under_fire"], {})
	check(not engine.can_close(), "Closer not ready at the start")
	_play_duel(engine)
	check_eq(engine.outcome, "won", "won")
	check(engine.used_talents.size() > 0, "Talent use recorded")


func test_duel_last_concern_needs_the_closer() -> void:
	var engine := DuelEngine.new()
	engine.setup(Encounters.get_encounter("grocery_haggle"), _stats(50), ["people_person"], {"people_person": 10})
	for i in 10:
		engine.use_move(0)
	check_eq(engine.outcome, "", "moves alone never finish the last Concern")
	check(engine.concern()["hp"] >= 1, "floored at 1")
	check(engine.can_close(), "Closer ready")
	engine.close()
	check_eq(engine.outcome, "won", "closed")


func test_duel_weak_player_loses() -> void:
	var engine := DuelEngine.new()
	engine.setup(Encounters.get_encounter("panel_interview"), _stats(1), ["hustle"], {})
	for i in 300:
		if engine.outcome != "":
			break
		engine.read()
	check_eq(engine.outcome, "lost", "ran out of answers")


func test_duel_tutorial_cant_be_lost() -> void:
	var engine := DuelEngine.new()
	engine.setup(Encounters.get_encounter("tutorial_duel"), _stats(1), ["hustle"], {})
	for i in 100:
		engine.read()
	check_eq(engine.outcome, "", "still going")
	check(engine.talent()["conf"] >= 1, "Confidence never hits 0")


func test_duel_read_reveals_mood() -> void:
	var engine := DuelEngine.new()
	engine.setup(Encounters.get_encounter("interview:barista"), _stats(5), ["people_person"], {})
	check(not engine.is_known(engine.concern()), "hidden at first")
	engine.read()
	check(engine.is_known(engine.concern()), "known after Read")


# --- Evidence Case ----------------------------------------------------------------

func test_case_win_with_the_right_evidence() -> void:
	var engine := CaseEngine.new()
	engine.setup(Encounters.get_encounter("car_case"), ["vehicle_report", "mechanic_note"])
	check(engine.present("vehicle_report"), "accident claim broken")
	engine.select(1)
	check(engine.present("mechanic_note"), "engine claim broken")
	engine.select(2)
	check(not "online_ad" in engine.binder, "ad not found yet")
	engine.press()
	check("online_ad" in engine.binder, "pressing revealed the ad")
	check(engine.present("online_ad"), "price claim broken")
	check_eq(engine.outcome, "won", "case won")
	check_eq(engine.credibility, Balance.CREDIBILITY, "no strikes")


func test_case_wrong_evidence_costs_credibility() -> void:
	var engine := CaseEngine.new()
	engine.setup(Encounters.get_encounter("car_case"), ["vehicle_report"])
	engine.select(1)
	for i in Balance.CREDIBILITY:
		engine.present("vehicle_report")
	check_eq(engine.outcome, "lost", "5 strikes lose the case")
	check(engine.missing_evidence().has("mechanic_note"), "loss hint names missing Evidence")


func test_case_hearing_has_two_phases() -> void:
	var engine := CaseEngine.new()
	engine.setup(Encounters.get_encounter("hearing:campus_room"), ["bank_statement", "pay_stub", "home_reference"])
	engine.present("bank_statement")
	engine.select(1)
	engine.present("pay_stub")
	engine.select(3)
	engine.present("home_reference")
	check_eq(engine.phase, 1, "rival applicant phase")
	engine.press()
	engine.present("rival_late_notice")
	engine.select(2)
	engine.press()
	engine.present("rival_lease_end")
	check_eq(engine.outcome, "won", "hearing won")


# --- Party Clash -------------------------------------------------------------------

func test_clash_party_wins() -> void:
	var engine := ClashEngine.new()
	engine.setup(Encounters.get_encounter("stadium_seats"), "You", _stats(8), [{"id": "marco", "bond": 3}])
	check_eq(engine.party.size(), 2, "you + Marco")
	for r in 30:
		if engine.outcome != "":
			break
		engine.choose(0, "item")
		if engine.can_act(1):
			engine.choose(1, "argue")
		engine.resolve()
	check_eq(engine.outcome, "won", "won")
	check(engine.history.has("Combo! Show Ticket + Group Stare"), "combo fired")


func test_clash_run_and_help_once() -> void:
	var engine := ClashEngine.new()
	engine.setup(Encounters.get_encounter("line_cutters"), "You", _stats(3), [])
	check(engine.choose(0, "help"), "help chosen")
	engine.resolve()
	check_eq(engine.unavailable_reason(0, "help"), "Used", "help is once per Clash")
	check(engine.choose(0, "run"), "run")
	check_eq(engine.outcome, "ran", "ran away")


# --- Brawl -------------------------------------------------------------------------

func test_brawl_mash_wins() -> void:
	var engine := BrawlEngine.new()
	engine.setup(Encounters.get_encounter("car_thief"), _stats(10))
	for i in 200:
		if engine.outcome != "":
			break
		engine.hit()
		if engine.power_ready():
			engine.use_power()
	check_eq(engine.outcome, "won", "won")


func test_brawl_block_and_dodge() -> void:
	var engine := BrawlEngine.new()
	engine.setup(Encounters.get_encounter("car_thief"), _stats(3))
	var full := engine.stamina
	engine.set_block(true)
	var events: Array[String] = []
	for i in 40:
		events.append_array(engine.tick(0.05))
	check(events.has("windup"), "telegraphed")
	check(events.has("blocked"), "blocked")
	check(engine.stamina > full - engine.enemy_damage * 0.5, "blocking takes little damage")


func test_brawl_idle_player_loses() -> void:
	var engine := BrawlEngine.new()
	engine.setup(Encounters.get_encounter("rival_brawl"), _stats(1))
	for i in 2000:
		if engine.outcome != "":
			break
		engine.tick(0.05)
	check_eq(engine.outcome, "lost", "worn out")


# --- Clock-Out Run ------------------------------------------------------------------

func test_run_deadline_loses() -> void:
	var engine := RunEngine.new()
	engine.setup(Encounters.get_encounter("clockout_run"))
	engine.tick(engine.deadline + 1.0)
	check_eq(engine.outcome, "lost", "too slow")


func test_run_reaching_exit_wins() -> void:
	var engine := RunEngine.new()
	engine.setup(Encounters.get_encounter("clockout_run"))
	var exit := engine.exit_cell()
	engine.pos = Vector2(exit) + Vector2(-0.5, 0.5)
	engine.angle = 0.0
	for i in 20:
		engine.tick(0.05, Vector2(0, 1))
	check_eq(engine.outcome, "won", "clocked out")


func test_run_walls_block_movement() -> void:
	var engine := RunEngine.new()
	engine.setup(Encounters.get_encounter("clockout_run"))
	engine.angle = PI  # face the outer wall to the west of the start
	var before := engine.pos
	for i in 20:
		engine.tick(0.05, Vector2(0, 1))
	check(engine.pos.x >= 1.0, "can't walk through the outer wall")
	check(engine.pos.distance_to(before) < 1.0, "stopped at the wall")


func test_run_excuse_needs_a_target() -> void:
	var engine := RunEngine.new()
	engine.setup(Encounters.get_encounter("clockout_run"))
	engine.boss = {}
	engine.angle = PI / 2.0  # facing down the west corridor, away from the coworker
	check_eq(engine.throw_excuse(), "", "nobody near the start")
	check_eq(engine.excuses, Balance.RUN_EXCUSES, "no Excuse spent")


# --- Story ---------------------------------------------------------------------

func test_story_new_game_sets_goals_and_lines() -> void:
	Story.start_new_game("hometown_kid", "Jo", "they/them", {})
	check_eq(GameState.goals["job"], GameState.Goal.IN_PROGRESS, "job goal started")
	check(not Story.take_pending_lines().is_empty(), "intro lines queued")
	check(GameState.unread_messages() > 0, "Dee texted")
	var ids: Array[String] = []
	for a: Dictionary in Story.actions_at("home"):
		ids.append(a["arg"])
	check(ids.has("tutorial_duel"), "practice interview offered at home")


func test_story_tutorial_then_interview_hires() -> void:
	Story.start_new_game("hometown_kid", "Jo", "they/them", {})
	Story._apply_story_result("tutorial_duel", true, {})
	check(GameState.has_flag("tutorial_done"), "tutorial done")
	Story._apply_story_result("interview:barista", true, {})
	check_eq(GameState.job.get("id", ""), "barista", "hired")
	check(GameState.has_evidence("offer_letter"), "offer letter in the binder")
	check_eq(GameState.collection.size(), 1, "trophy added")


func test_story_lost_interview_sets_cooldown() -> void:
	Story.start_new_game("hometown_kid", "Jo", "they/them", {})
	Story._apply_story_result("interview:barista", false, {})
	check(GameState.on_cooldown("interview:barista"), "retry tomorrow")
	check(GameState.job.is_empty(), "not hired")


func test_story_first_shift_pays_and_meets_marco() -> void:
	Story.start_new_game("hometown_kid", "Jo", "they/them", {})
	GameState.job = {"id": "barista", "title": "Barista", "wage": 60, "shifts": 0, "permanent": false, "week_shifts": 0}
	var cash := GameState.cash
	GameState.set_flag("pending_pay", 72)
	Story._apply_story_result("clockout_first", true, {})
	check_eq(GameState.cash, cash + 72, "paid")
	check(GameState.has_evidence("pay_stub"), "pay stub")
	check_eq(GameState.bond("marco"), 1, "met Marco")
	check_eq(GameState.job["shifts"], 1, "shift counted")


func test_story_actions_explain_why_not() -> void:
	Story.start_new_game("hometown_kid", "Jo", "they/them", {})
	GameState.energy = 0
	GameState.district = "old_market"
	for a: Dictionary in Story.actions_at("job_centre"):
		check(a["reason"] != "", "%s is greyed out with a reason" % a["label"])


func test_story_course_trains_skill() -> void:
	Story.start_new_game("fresh_graduate", "Jo", "they/them", {})
	var skill := GameState.stat("skill")
	var cash := GameState.cash
	var course: Dictionary = {}
	for a: Dictionary in Story.actions_at("library"):
		if a["arg"] == "course":
			course = a
	check(not course.is_empty(), "course offered")
	Story.do_action(course)
	check_eq(GameState.stat("skill"), skill + 1, "+1 Skill")
	check_eq(GameState.cash, cash - 10, "paid for the course")
	check_eq(GameState.block, 1, "took a block")


func test_story_hearing_win_moves_you_out() -> void:
	Story.start_new_game("hometown_kid", "Jo", "they/them", {})
	GameState.cash = 1000
	Story._apply_story_result("hearing:campus_room", true, {})
	check_eq(GameState.cash, 200, "first month + deposit paid")
	check_eq(GameState.goals["home"], GameState.Goal.DONE, "home goal done")
	check_eq(GameState.home_location(), "shared_flats", "new home")
	check(not GameState.lives_with_others(), "living on your own")


func test_story_dates_teach_memories() -> void:
	Story.start_new_game("hometown_kid", "Jo", "they/them", {})
	Story._apply_story_result("date:ava:1", true, {})
	check(GameState.has_evidence("ava_tacos"), "memory saved as Evidence")
	check_eq(int(GameState.dates["ava"]), 1, "date counted")
	var chained: String = Story._apply_story_result("date:ava:2", true, {})
	check_eq(chained, "wharf_hassler", "the second date leads into a Brawl")


func test_story_heart_to_heart_makes_it_official() -> void:
	Story.start_new_game("hometown_kid", "Jo", "they/them", {})
	Story._apply_story_result("heart:kai", true, {})
	check_eq(GameState.partner, "kai", "partner")
	check_eq(GameState.goals["relationship"], GameState.Goal.DONE, "relationship goal done")


func test_story_endings() -> void:
	GameState.new_game("hometown_kid")
	check_eq(Story.ending_id(), "late_bloomer", "low reputations")
	GameState.smooth = Balance.ENDING_SMOOTH
	check_eq(Story.ending_id(), "dealmaker", "smooth")
	GameState.tough = Balance.ENDING_TOUGH
	check_eq(Story.ending_id(), "city_legend", "both")
	GameState.smooth = 0
	check_eq(Story.ending_id(), "protector", "tough")
