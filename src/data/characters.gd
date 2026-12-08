class_name Characters
extends RefCounted
## The named cast (~12 NPCs in the MVP). All names and looks are original.
## look = indices into Chibi palettes: body, skin, hair, hair_color, face, outfit.
## party_role: Talker, Tough, Charmer or Planner for Party Clashes.
## Dateable characters carry 3 memories, learned on dates 1 to 3, that work as
## Evidence in the heart-to-heart that makes it official.

const ALL := {
	"mom": {"name": "Mom", "look": {"body": 1, "skin": 2, "hair": 3, "hair_color": 6, "face": 2, "outfit": 4},
		"perk": "Bond 2: writes you a reference for landlords."},
	"dee": {"name": "Cousin Dee", "look": {"body": 0, "skin": 2, "hair": 5, "hair_color": 1, "face": 1, "outfit": 2},
		"perk": "Runs practice interviews at the kitchen table."},
	"priya": {"name": "Priya", "look": {"body": 0, "skin": 4, "hair": 2, "hair_color": 0, "face": 3, "outfit": 1},
		"perk": "Job centre clerk. Posts new jobs every week."},
	"okafor": {"name": "Ms. Okafor", "look": {"body": 1, "skin": 6, "hair": 8, "hair_color": 0, "face": 4, "outfit": 5},
		"perk": "Hiring manager and, later, your boss."},
	"marco": {"name": "Marco", "party_role": "Tough", "look": {"body": 2, "skin": 3, "hair": 1, "hair_color": 0, "face": 0, "outfit": 3},
		"perk": "Bond 2: joins your party. Bond 3: checks a car for you and teaches Fixer."},
	"jules": {"name": "Jules", "party_role": "Talker", "look": {"body": 0, "skin": 1, "hair": 6, "hair_color": 4, "face": 1, "outfit": 0},
		"perk": "Bond 2: joins your party and writes you reference letters."},
	"ren": {"name": "Ren", "party_role": "Planner", "look": {"body": 1, "skin": 5, "hair": 0, "hair_color": 0, "face": 3, "outfit": 1},
		"perk": "Bond 2: joins your party. Always has a plan."},
	"ava": {"name": "Ava", "dateable": true, "party_role": "Charmer", "home": "the_wharf",
		"look": {"body": 0, "skin": 3, "hair": 7, "hair_color": 2, "face": 5, "outfit": 2},
		"memories": [
			{"id": "ava_tacos", "name": "Ava loves tacos", "text": "She lit up talking about the taco truck on the boardwalk."},
			{"id": "ava_lighthouse", "name": "The lighthouse", "text": "Her dad took her to the old lighthouse every summer."},
			{"id": "ava_late", "name": "Ava hates being late", "text": "She said being late feels like being ignored."},
		]},
	"kai": {"name": "Kai", "dateable": true, "party_role": "Charmer", "home": "campus_hill",
		"look": {"body": 1, "skin": 6, "hair": 4, "hair_color": 0, "face": 0, "outfit": 3},
		"memories": [
			{"id": "kai_records", "name": "Kai collects records", "text": "Kai has every album from one band nobody else knows."},
			{"id": "kai_runs", "name": "Kai runs at dawn", "text": "Kai runs the quad at 6 AM, rain or shine."},
			{"id": "kai_sister", "name": "Kai's sister", "text": "Kai's little sister is starting college and Kai worries."},
		]},
	"noor": {"name": "Noor", "dateable": true, "party_role": "Charmer", "home": "old_market",
		"look": {"body": 0, "skin": 4, "hair": 9, "hair_color": 0, "face": 2, "outfit": 5},
		"memories": [
			{"id": "noor_garden", "name": "Noor's balcony garden", "text": "Noor grows chillies on a tiny balcony."},
			{"id": "noor_chess", "name": "Noor plays chess", "text": "Noor plays chess online every night before bed."},
			{"id": "noor_moving", "name": "Noor moved here alone", "text": "Noor moved to Port Halden alone two years ago."},
		]},
	"haldane": {"name": "Mr. Haldane", "look": {"body": 2, "skin": 0, "hair": 3, "hair_color": 7, "face": 4, "outfit": 4},
		"perk": "Landlord in Campus Hill."},
	"vance": {"name": "Ms. Vance", "look": {"body": 1, "skin": 1, "hair": 8, "hair_color": 3, "face": 4, "outfit": 5},
		"perk": "Landlord in Old Market and The Wharf."},
	"dex": {"name": "Dex", "look": {"body": 2, "skin": 2, "hair": 1, "hair_color": 1, "face": 5, "outfit": 0},
		"perk": "Sells used cars. Very friendly. Too friendly."},
	"preston": {"name": "Preston", "look": {"body": 0, "skin": 0, "hair": 6, "hair_color": 3, "face": 5, "outfit": 5},
		"perk": "Rival applicant. Always one step ahead, apparently."},
}

const PARTY_FRIENDS := ["marco", "jules", "ren"]
const DATEABLE := ["ava", "kai", "noor"]


static func get_character(id: String) -> Dictionary:
	return ALL.get(id, {"name": id.capitalize(), "look": {}})


static func display_name(id: String) -> String:
	return get_character(id)["name"]


static func look(id: String) -> Dictionary:
	return get_character(id).get("look", {})


## A memory (date Evidence) by id, or {} if it isn't one.
static func memory(id: String) -> Dictionary:
	for who: String in DATEABLE:
		for m: Dictionary in ALL[who]["memories"]:
			if m["id"] == id:
				return m
	return {}
