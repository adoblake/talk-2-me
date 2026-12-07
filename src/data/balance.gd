class_name Balance
extends RefCounted
## Tunable numbers. Everything here is a GUESS from design doc v0.1, kept in one
## file so playtest tuning never means hunting through code.

const STATS := ["charm", "wits", "skill", "poise", "grit", "brawn"]
const STAT_BASE := 3          # every stat starts here before the Background lean
const STAT_LEAN_BONUS := 2    # each "+Stat" in a Background adds this
const STAT_CAP := 50          # MVP cap

const TIME_BLOCKS := ["morning", "afternoon", "evening", "night"]
const DAYS_PER_WEEK := 7
const DAYS_PER_YEAR := 365    # one in-game year

const ENERGY_BASE := 8        # max Energy = base + grit
const LEVEL_CAP := 20
const POINTS_PER_LEVEL := 3

const SAVE_SLOTS := 3


## XP needed to go from `level` to `level + 1`.
static func xp_to_next(level: int) -> int:
	return 50 + 25 * (level - 1)


static func max_energy(grit: int) -> int:
	return ENERGY_BASE + grit
