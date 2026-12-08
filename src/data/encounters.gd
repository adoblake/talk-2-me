class_name Encounters
extends RefCounted
## Every encounter in the game, by id. `mode` picks the screen:
##   duel  = Trainer Duel     (Discussion)  phases of Concern ids
##   case  = Evidence Case    (Discussion)  phases of statements
##   clash = Party Clash      (Discussion)  enemy group with Stubbornness
##   brawl = Brawl            (Battle)      one opponent with Resolve
##   run   = Clock-Out Run    (Battle)      an office maze and a deadline
## Story (src/autoload/story.gd) decides what each win or loss changes.

const JOBS := {
	"barista": {"name": "Barista", "place": "Tidewater Café", "district": "old_market", "location": "cafe",
		"wage": 60, "interviewer": "Bea, café owner", "concerns": ["culture_fit", "availability"],
		"promo_title": "Shift Lead", "promo_concerns": ["team_player", "salary_ask", "budget_freeze"]},
	"warehouse": {"name": "Warehouse picker", "place": "Halden Freight", "district": "the_wharf", "location": "freight",
		"wage": 70, "interviewer": "Gus, floor manager", "concerns": ["availability", "team_player"],
		"promo_title": "Team Lead", "promo_concerns": ["overqualified", "salary_ask", "budget_freeze"]},
	"office_temp": {"name": "Office temp", "place": "Brightline Office", "district": "old_market", "location": "offices",
		"wage": 80, "interviewer": "Ms. Okafor", "concerns": ["not_enough_experience", "culture_fit"],
		"promo_title": "Coordinator", "promo_concerns": ["not_enough_experience", "salary_ask", "budget_freeze"]},
}

const LISTINGS := {
	"campus_room": {"name": "Room in a shared flat", "district": "campus_hill", "landlord": "haldane", "rent": 400},
	"campus_studio": {"name": "Campus Hill studio", "district": "campus_hill", "landlord": "haldane", "rent": 600},
	"wharf_onebed": {"name": "Wharf one-bed", "district": "the_wharf", "landlord": "vance", "rent": 750},
	"market_loft": {"name": "Old Market loft", "district": "old_market", "landlord": "vance", "rent": 900},
}

const DATE_CONCERNS := [
	["nerves", "awkward_silence"],
	["phone_check", "nerves"],
	["ex_talk"],
	["awkward_silence", "ex_talk"],
	["big_question"],
]
const DATE_SPOTS := ["the taco truck", "the boardwalk arcade", "the night market", "the pier at sunset", "the rooftop"]

const OFFICE_MAP := [
	"################",
	"#S..c....#....k#",
	"#.##.###.#.##..#",
	"#.#....#...#...#",
	"#.#.##.#####.#.#",
	"#...#m.....p.#.#",
	"###.#.#####..#.#",
	"#k..#.....#b.#.#",
	"#.###.###.#..#.#",
	"#.....#c....b.E#",
	"################",
]

const TOWER_MAP := [
	"##################",
	"#S...#......c...k#",
	"#.##.#.####.###..#",
	"#.#..p....#...#..#",
	"#.#.####..###.#.##",
	"#.#....#b...m...b#",
	"#.####.#.######..#",
	"#....c.#......#..#",
	"####.#.####.#.#.##",
	"#k...#......#...E#",
	"##################",
]


## The encounter definition for `id`, or {} if unknown.
static func get_encounter(id: String) -> Dictionary:
	if STATIC.has(id):
		return STATIC[id]
	var parts := id.split(":")
	match parts[0]:
		"interview":
			var job: Dictionary = JOBS[parts[1]]
			return {"mode": "duel", "title": "Interview: %s" % job["name"], "opponent_name": job["interviewer"],
				"opponent_look": Characters.look("okafor") if parts[1] == "office_temp" else {"body": 1, "skin": 5, "hair": 2, "hair_color": 5, "face": 4, "outfit": 1},
				"phases": [job["concerns"]], "interview": true}
		"promotion":
			var job: Dictionary = JOBS[parts[1]]
			return {"mode": "duel", "title": "Asking for a promotion", "opponent_name": "Your boss",
				"opponent_look": Characters.look("okafor"), "phases": [job["promo_concerns"]], "interview": true}
		"date":
			var who := parts[1]
			var n := int(parts[2])
			return {"mode": "duel", "title": "Date %d with %s: %s" % [n, Characters.display_name(who), DATE_SPOTS[n - 1]],
				"opponent_name": Characters.display_name(who), "opponent_look": Characters.look(who),
				"phases": [DATE_CONCERNS[n - 1]], "date": true}
		"hearing":
			return _hearing(parts[1])
		"heart":
			return _heart_to_heart(parts[1], false)
		"trust":
			return _heart_to_heart(parts[1], true)
	return {}


static func _hearing(listing_id: String) -> Dictionary:
	var listing: Dictionary = LISTINGS[listing_id]
	var landlord := Characters.display_name(listing["landlord"])
	return {"mode": "case", "boss": true, "title": "Hearing: %s ($%d/mo)" % [listing["name"], listing["rent"]],
		"opponent_name": landlord, "opponent_look": Characters.look(listing["landlord"]),
		"phases": [
			{"speaker": landlord, "look": Characters.look(listing["landlord"]), "statements": [
				{"text": "We need 3x the rent in savings.", "press": "Three months' rent, in the bank. Can you show me that?", "weak_to": "bank_statement"},
				{"text": "I only rent to people with steady work.", "press": "Steady. As in a regular paycheck.", "weak_to": "pay_stub"},
				{"text": "The place gets great light in the morning.", "press": "It faces east. That's all I meant."},
				{"text": "The last tenant was a nightmare. Loud, messy.", "press": "I need to know you're different.", "weak_to": "home_reference"},
			]},
			{"speaker": "Preston (rival applicant)", "look": Characters.look("preston"), "intro": "Another applicant bursts in. It's a bidding war!", "statements": [
				{"text": "I've never been late on rent. Not once.", "press": "As Preston waves his folder, a paper slips out...", "reveals": "rival_late_notice", "weak_to": "rival_late_notice"},
				{"text": "I've already measured for curtains.", "press": "He really has. They're beige."},
				{"text": "I can move in this weekend.", "press": "Well, the weekend after my current lease ends. Whenever that is.", "reveals": "rival_lease_end", "weak_to": "rival_lease_end"},
			]},
		]}


static func _heart_to_heart(who: String, repair: bool) -> Dictionary:
	var name := Characters.display_name(who)
	var mem: Array = Characters.get_character(who)["memories"]
	return {"mode": "case", "memories": true, "partner": who,
		"title": ("Winning back %s's trust" if repair else "A heart-to-heart with %s") % name,
		"opponent_name": name, "opponent_look": Characters.look(who),
		"phases": [{"speaker": name, "look": Characters.look(who), "statements": [
			{"text": "You never really listen to me.", "press": "Like, really listen. Do you remember anything I tell you?", "weak_to": mem[0]["id"]},
			{"text": "You don't even know what I like.", "press": "Name one thing. Go on.", "weak_to": mem[1]["id"]},
			{"text": "I'm not sure you're serious about us.", "press": "Show me it matters to you.", "weak_to": mem[2]["id"]},
		]}]}


const STATIC := {
	# --- Trainer Duels -------------------------------------------------------------
	"tutorial_duel": {"mode": "duel", "title": "Practice interview", "opponent_name": "Cousin Dee",
		"opponent_look": {"body": 0, "skin": 2, "hair": 5, "hair_color": 1, "face": 1, "outfit": 2},
		"phases": [["availability", "culture_fit"]], "cant_lose": true, "tutorial": true},
	"panel_interview": {"mode": "duel", "boss": true, "title": "Final panel interview", "opponent_name": "The panel",
		"opponent_look": {"body": 1, "skin": 6, "hair": 8, "hair_color": 0, "face": 4, "outfit": 5},
		"phases": [["not_enough_experience", "panel_doubt"], ["salary_ask", "big_picture"]], "interview": true},
	"grocery_haggle": {"mode": "duel", "quick": true, "title": "Grocery prices jump", "opponent_name": "Store manager",
		"opponent_look": {"body": 2, "skin": 1, "hair": 0, "hair_color": 6, "face": 4, "outfit": 0},
		"phases": [["price_hike"]]},
	"rent_renewal": {"mode": "duel", "quick": true, "title": "Rent renewal", "opponent_name": "Your landlord",
		"opponent_look": {"body": 1, "skin": 1, "hair": 8, "hair_color": 3, "face": 4, "outfit": 5},
		"phases": [["rent_raise"]]},

	# --- Evidence Cases --------------------------------------------------------------
	"car_case": {"mode": "case", "title": "Buying your first car", "opponent_name": "Dex",
		"opponent_look": {"body": 2, "skin": 2, "hair": 1, "hair_color": 1, "face": 5, "outfit": 0},
		"phases": [{"speaker": "Dex", "look": {"body": 2, "skin": 2, "hair": 1, "hair_color": 1, "face": 5, "outfit": 0}, "statements": [
			{"text": "This car has never been in an accident.", "press": "Never! Clean as a whistle. Mostly.", "weak_to": "vehicle_report"},
			{"text": "The engine's perfect. Purrs like a kitten.", "press": "A kitten with a little cough, maybe.", "weak_to": "mechanic_note"},
			{"text": "Two grand. That's my final price.", "press": "I'd never list it for less. Anywhere. Online, say.", "reveals": "online_ad", "weak_to": "online_ad"},
		]}]},

	# --- Party Clashes ---------------------------------------------------------------
	"stadium_seats": {"mode": "clash", "title": "Someone's in your stadium seats", "key_item": "Show ticket",
		"help": "Call the usher", "foe_attack": 5, "enemies": [
			{"name": "Seat Squatter", "stubbornness": 30, "weak": "item", "line": "Seats are seats, pal."},
			{"name": "Their Buddy", "stubbornness": 24, "weak": "persuade", "line": "We were here first!"},
		]},
	"line_cutters": {"mode": "clash", "title": "Line cutters at the food stalls", "key_item": "Point at the line",
		"help": "Call the stall manager", "foe_attack": 4, "enemies": [
			{"name": "Crew Boss", "stubbornness": 28, "weak": "argue", "line": "We're with them. Totally."},
			{"name": "Crew Kid", "stubbornness": 18, "weak": "persuade", "line": "It's my birthday though."},
			{"name": "Crew Pal", "stubbornness": 22, "weak": "item", "line": "What line?"},
		]},
	"chore_war": {"mode": "clash", "title": "Roommate chore war", "key_item": "Show the chore chart",
		"help": "Text the landlord", "foe_attack": 5, "enemies": [
			{"name": "Roommate", "stubbornness": 48, "weak": "item", "line": "Those dishes are soaking. For a week. It's a process."},
		]},
	"dinner_friends": {"mode": "clash", "boss": true, "title": "\"Meet my friends\" dinner", "key_item": "Share a photo of you two",
		"help": "Your partner steps in", "foe_attack": 6, "enemies": [
			{"name": "Skeptical Bestie", "stubbornness": 32, "weak": "persuade", "line": "So what are your intentions, exactly?"},
			{"name": "Protective Brother", "stubbornness": 32, "weak": "argue", "line": "I've got my eye on you."},
			{"name": "Gossip Friend", "stubbornness": 26, "weak": "item", "line": "I heard you two met at a bus stop?"},
		]},

	# --- Brawls ----------------------------------------------------------------------
	"wharf_hassler": {"mode": "brawl", "title": "Someone hassles your partner", "enemy": "Boardwalk Creep",
		"resolve": 60, "attack_every": 1.6, "damage": 8, "stage": "boardwalk"},
	"car_thief": {"mode": "brawl", "title": "A thief goes for your car", "enemy": "Car Thief",
		"resolve": 55, "attack_every": 1.4, "damage": 7, "stage": "street"},
	"rival_brawl": {"mode": "brawl", "title": "A rival goes after your partner", "enemy": "Lance the Rival",
		"resolve": 80, "attack_every": 1.25, "damage": 9, "stage": "boardwalk"},
	"dinner_ex": {"mode": "brawl", "boss": true, "title": "The ex shows up at dinner", "enemy": "The Ex",
		"resolve": 75, "attack_every": 1.3, "damage": 9, "stage": "rooftop"},

	# --- Clock-Out Runs --------------------------------------------------------------
	"clockout_first": {"mode": "run", "title": "Clock-Out Run: your first day", "map": OFFICE_MAP, "deadline": 90.0, "tutorial": true},
	"clockout_run": {"mode": "run", "title": "Clock-Out Run: leaving on time", "map": OFFICE_MAP, "deadline": 70.0},
	"clockout_early": {"mode": "run", "title": "Clock-Out Run: sneaking out early", "map": TOWER_MAP, "deadline": 60.0},
}
