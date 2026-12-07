class_name Districts
extends RefCounted
## Port Halden districts (placeholder city name), from the design doc.
## Colours are GUESS district tints for placeholder art.

const ALL := {
	"maple_row": {"name": "Maple Row", "mvp": true, "tint": Color("#5e8c4a"),
		"tip": "Leafy suburbs. Home, the corner store and the bus stop."},
	"campus_hill": {"name": "Campus Hill", "mvp": true, "tint": Color("#8a6f4e"),
		"tip": "Cheap food, the library and shared flats."},
	"old_market": {"name": "Old Market", "mvp": true, "tint": Color("#6a5a8c"),
		"tip": "Downtown. The job centre is by the transit hub."},
	"the_wharf": {"name": "The Wharf", "mvp": true, "tint": Color("#c9a86a"),
		"tip": "Boardwalk, bars and the ferry. Good for dates."},
	"ironworks": {"name": "Ironworks", "mvp": false, "tint": Color("#7a5a4a"),
		"tip": "Lofts and studios."},
	"summit_heights": {"name": "Summit Heights", "mvp": false, "tint": Color("#4a6a8c"),
		"tip": "Upscale apartments with a view."},
}


static func display_name(id: String) -> String:
	return ALL.get(id, {}).get("name", id.capitalize())
