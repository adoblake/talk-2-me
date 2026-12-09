class_name Talents
extends RefCounted
## Talent cards: your team in a Trainer Duel (decided). Each has a tone, its
## own Confidence (health) and 4 moves. Names are GUESS from the design doc.
## Move fields: name, tone, power, stat it scales with, kind ("hit" or "heal").

const ALL := {
	"people_person": {
		"name": "People Person", "tone": "warm",
		"moves": [
			{"name": "Big Smile", "tone": "warm", "power": 11, "stat": "charm", "kind": "hit"},
			{"name": "Team Story", "tone": "warm", "power": 14, "stat": "charm", "kind": "hit"},
			{"name": "Light Joke", "tone": "bold", "power": 9, "stat": "charm", "kind": "hit"},
			{"name": "Good Listener", "tone": "warm", "power": 8, "stat": "poise", "kind": "heal"},
		],
	},
	"calm_under_fire": {
		"name": "Calm Under Fire", "tone": "sharp",
		"moves": [
			{"name": "Measured Answer", "tone": "sharp", "power": 12, "stat": "poise", "kind": "hit"},
			{"name": "Reframe", "tone": "warm", "power": 10, "stat": "poise", "kind": "hit"},
			{"name": "Steady Gaze", "tone": "bold", "power": 10, "stat": "poise", "kind": "hit"},
			{"name": "Deep Breath", "tone": "warm", "power": 10, "stat": "poise", "kind": "heal"},
		],
	},
	"spreadsheet_pro": {
		"name": "Spreadsheet Pro", "tone": "sharp",
		"moves": [
			{"name": "Pivot Table", "tone": "sharp", "power": 13, "stat": "skill", "kind": "hit"},
			{"name": "Quick Math", "tone": "sharp", "power": 9, "stat": "wits", "kind": "hit"},
			{"name": "Clean Report", "tone": "warm", "power": 10, "stat": "skill", "kind": "hit"},
			{"name": "Deadline Push", "tone": "bold", "power": 12, "stat": "skill", "kind": "hit"},
		],
	},
	"quick_learner": {
		"name": "Quick Learner", "tone": "sharp",
		"moves": [
			{"name": "Fast Study", "tone": "sharp", "power": 11, "stat": "wits", "kind": "hit"},
			{"name": "Good Question", "tone": "warm", "power": 9, "stat": "wits", "kind": "hit"},
			{"name": "Bold Pitch", "tone": "bold", "power": 11, "stat": "skill", "kind": "hit"},
			{"name": "Regroup", "tone": "warm", "power": 8, "stat": "wits", "kind": "heal"},
		],
	},
	"hustle": {
		"name": "Hustle", "tone": "bold",
		"moves": [
			{"name": "Go-Getter", "tone": "bold", "power": 14, "stat": "grit", "kind": "hit"},
			{"name": "Side Gig Story", "tone": "bold", "power": 10, "stat": "grit", "kind": "hit"},
			{"name": "Hard Numbers", "tone": "sharp", "power": 10, "stat": "skill", "kind": "hit"},
			{"name": "Can-Do", "tone": "warm", "power": 9, "stat": "grit", "kind": "hit"},
		],
	},
	"night_owl": {
		"name": "Night Owl", "tone": "bold",
		"moves": [
			{"name": "Late Shift Tale", "tone": "bold", "power": 12, "stat": "grit", "kind": "hit"},
			{"name": "Street Smarts", "tone": "sharp", "power": 10, "stat": "wits", "kind": "hit"},
			{"name": "Warm Coffee", "tone": "warm", "power": 9, "stat": "charm", "kind": "hit"},
			{"name": "Second Wind", "tone": "warm", "power": 9, "stat": "grit", "kind": "heal"},
		],
	},
	"storyteller": {
		"name": "Storyteller", "tone": "warm",
		"moves": [
			{"name": "Origin Story", "tone": "warm", "power": 13, "stat": "charm", "kind": "hit"},
			{"name": "Plot Twist", "tone": "bold", "power": 12, "stat": "wits", "kind": "hit"},
			{"name": "The Moral", "tone": "sharp", "power": 11, "stat": "wits", "kind": "hit"},
			{"name": "Pause for Effect", "tone": "warm", "power": 9, "stat": "poise", "kind": "heal"},
		],
	},
	"fixer": {
		"name": "Fixer", "tone": "bold",
		"moves": [
			{"name": "I'll Handle It", "tone": "bold", "power": 14, "stat": "brawn", "kind": "hit"},
			{"name": "Toolbox", "tone": "sharp", "power": 11, "stat": "skill", "kind": "hit"},
			{"name": "Shoulder to Lean On", "tone": "warm", "power": 10, "stat": "grit", "kind": "hit"},
			{"name": "Tighten Up", "tone": "warm", "power": 9, "stat": "grit", "kind": "heal"},
		],
	},
	"negotiator": {
		"name": "Negotiator", "tone": "sharp",
		"moves": [
			{"name": "Anchor High", "tone": "bold", "power": 14, "stat": "wits", "kind": "hit"},
			{"name": "Market Rate", "tone": "sharp", "power": 14, "stat": "skill", "kind": "hit"},
			{"name": "Win-Win", "tone": "warm", "power": 12, "stat": "charm", "kind": "hit"},
			{"name": "Walk-Away Calm", "tone": "sharp", "power": 10, "stat": "poise", "kind": "heal"},
		],
	},
}

## Where each Talent comes from, shown on locked cards in the phone.
const SOURCES := {
	"people_person": "Socialise at the café 3 times",
	"calm_under_fire": "Take 3 gym classes",
	"spreadsheet_pro": "Finish 3 library courses",
	"quick_learner": "Finish 3 library courses",
	"hustle": "Work 5 shifts",
	"night_owl": "Work a night shift",
	"storyteller": "Finish 6 library courses",
	"fixer": "Reach Bond 3 with Marco",
	"negotiator": "Win a promotion",
}

## Signature Moves: at levels 3, 6, 10 and 15 you choose 1 of 2.
## Used from the Bag in any Trainer Duel.
const SIGNATURE_MOVES := {
	3: [
		{"id": "humble_brag", "name": "Humble Brag", "text": "Bold. Big hit, costs a little Confidence.",
			"tone": "bold", "power": 22, "self_cost": 6},
		{"id": "mirror", "name": "Mirror", "text": "Matches their mood for 2 turns: every move lands as a match.",
			"tone": "", "power": 0, "mirror_turns": 2},
	],
	6: [
		{"id": "perfect_pause", "name": "Perfect Pause", "text": "Heals your Talent fully, once per Duel.", "heal_full": true},
		{"id": "name_drop", "name": "Name Drop", "text": "Sharp. Hits harder the more Rep you have.",
			"tone": "sharp", "power": 10, "rep_bonus": true},
	],
	10: [
		{"id": "elevator_pitch", "name": "Elevator Pitch", "text": "Warm. Huge hit on the last Concern.",
			"tone": "warm", "power": 30},
		{"id": "two_birds", "name": "Two Birds", "text": "Hits this Concern and the next one.",
			"tone": "", "power": 12, "splash": true},
	],
	15: [
		{"id": "mic_drop", "name": "Mic Drop", "text": "Bold. Makes the Closer ready at once.",
			"tone": "bold", "power": 8, "ready_close": true},
		{"id": "second_chance", "name": "Second Chance", "text": "Revives a knocked-out Talent at half Confidence.",
			"revive": true},
	],
}


static func get_talent(id: String) -> Dictionary:
	assert(ALL.has(id), "Unknown talent: %s" % id)
	return ALL[id]


static func max_confidence(level: int) -> int:
	return Balance.TALENT_CONFIDENCE + 4 * (level - 1)


static func signature_move(id: String) -> Dictionary:
	for level: int in SIGNATURE_MOVES.keys():
		for move: Dictionary in SIGNATURE_MOVES[level]:
			if move["id"] == id:
				return move
	return {}
