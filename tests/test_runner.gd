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
	for key in ["city", "discussion_lab", "battle_lab"]:
		var screen := (load(Router.SCREENS[key]) as PackedScene).instantiate()
		add_child(screen)
		remove_child(screen)
		screen.free()
	Settings.set_value("left_handed", false)
	GameState.reset()
