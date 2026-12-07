class_name Backgrounds
extends RefCounted
## Starting Backgrounds, from the "Character creation" section of the design doc.

const ALL := {
	"hometown_kid": {
		"name": "Hometown Kid",
		"lives_with": "Parents, in the suburbs",
		"district": "maple_row",
		"lean": ["charm", "poise"],
		"cash": 200,
	},
	"fresh_graduate": {
		"name": "Fresh Graduate",
		"lives_with": "2 roommates, near campus",
		"district": "campus_hill",
		"lean": ["skill", "wits"],
		"cash": 120,
	},
	"night_shift_hustler": {
		"name": "Night-Shift Hustler",
		"lives_with": "1 roommate, downtown",
		"district": "old_market",
		"lean": ["grit", "wits"],
		"cash": 350,
	},
}

const ORDER := ["hometown_kid", "fresh_graduate", "night_shift_hustler"]


static func get_background(id: String) -> Dictionary:
	assert(ALL.has(id), "Unknown background: %s" % id)
	return ALL[id]


static func lean_label(id: String) -> String:
	var parts: Array[String] = []
	for stat: String in ALL[id]["lean"]:
		parts.append("+" + stat.capitalize())
	return ", ".join(parts)
