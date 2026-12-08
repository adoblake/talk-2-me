class_name Balance
extends RefCounted
## Tunable numbers. Everything here is a GUESS from the design doc unless the
## doc marks it decided, kept in one file so playtest tuning never means
## hunting through code.

# --- Character ---------------------------------------------------------------
const STATS := ["charm", "wits", "skill", "poise", "grit", "brawn"]
const STAT_BASE := 3          # every stat starts here before the Background lean
const STAT_LEAN_BONUS := 2    # each "+Stat" in a Background adds this
const STAT_CAP := 50          # MVP cap

# --- Time ----------------------------------------------------------------------
const TIME_BLOCKS := ["morning", "afternoon", "evening", "night"]
const DAYS_PER_WEEK := 7
const DAYS_PER_YEAR := 365    # one in-game year

# --- Energy, levels, money -----------------------------------------------------
const ENERGY_BASE := 8        # max Energy = base + grit
const LEVEL_CAP := 20
const POINTS_PER_LEVEL := 3
const MOVE_LEVELS := [3, 6, 10, 15]  # choose 1 of 2 signature Moves at these levels
const HOUSEHOLD_SHARE := 50   # weekly share of bills while living with family / roommates
const SAVE_SLOTS := 3

# --- Discussions (shared by Trainer Duel, Evidence Case, Party Clash) ----------
const TONES := ["warm", "sharp", "bold"]
## Warm beats Guarded moods, Sharp beats Skeptical, Bold beats Bored (decided).
const TONE_BEATS := {"warm": "guarded", "sharp": "skeptical", "bold": "bored"}
const TONE_MATCH := 1.5       # GUESS: x1.5 when tone matches mood
const RETRY_DAYS := 2         # soft loss: retry after 1 to 3 days
const LOSS_ENERGY := 1
const LOSS_REP := 1

# Trainer Duel
const TEAM_MAX := 4           # up to 4 Talents (decided)
const TALENT_CONFIDENCE := 30
const CLOSER_THRESHOLD := 0.35  # Closer is ready when the last Concern is this low
const CLOSER_BASE := 8        # + Charm, x Poise factor, x1.5 if the lead Talent's tone matches
const CLOSER_RECOVER := 0.3   # a weak close lets the Concern recover this share
const TALENT_XP_PER_USE := 1
const TALENT_XP_PER_LEVEL := 6
const STEADY_BASE := 8

# Evidence Case
const CREDIBILITY := 5        # 5 strikes in all (decided)
const CASE_READS := 2

# Party Clash
const PARTY_MAX := 4          # you plus up to 3 friends
const PATIENCE_BASE := 24
const COMBO_MULT := 1.5

# Brawl
const BRAWL_STAMINA_BASE := 60
const BRAWL_HIT_BASE := 3.0
const BRAWL_DODGE_BASE := 0.25  # seconds; Wits widens it
const BRAWL_WINDUP := 0.55      # telegraph before an enemy swing
const BRAWL_POWER_PER_HIT := 9
const BRAWL_AUTO_MASH := 0.18

# Clock-Out Run
const RUN_SPEED := 2.6          # cells per second
const RUN_TURN := 2.4           # radians per second at full stick
const RUN_EXCUSES := 3
const RUN_GRAB_SECONDS := 3.0   # a coworker's "quick question"
const RUN_JAM_SECONDS := 2.0    # the printer jam
const RUN_STAMINA := 100.0
const RUN_STAMINA_DRAIN := 6.0  # per second while moving
const RUN_COFFEE := 40.0

# Reputation and endings
const ENDING_SMOOTH := 10
const ENDING_TOUGH := 6


## XP needed to go from `level` to `level + 1`.
static func xp_to_next(level: int) -> int:
	return 50 + 25 * (level - 1)


static func max_energy(grit: int) -> int:
	return ENERGY_BASE + grit


## How much a stat boosts an action: 1.0 at 0, 1.5 at 10, 3.5 at 50.
static func stat_factor(stat_value: int) -> float:
	return 1.0 + stat_value / 20.0


## Tone multiplier for a move of `tone` against a `mood`.
static func tone_multiplier(tone: String, mood: String) -> float:
	return TONE_MATCH if TONE_BEATS.get(tone, "") == mood else 1.0


## The tone that beats a mood (used by Read hints and UI).
static func tone_for_mood(mood: String) -> String:
	for tone: String in TONE_BEATS.keys():
		if TONE_BEATS[tone] == mood:
			return tone
	return ""
