class_name Districts
extends RefCounted
## Port Halden (placeholder name) districts, from the design doc. The MVP ships
## 4; Ironworks and Summit Heights come later.
##
## Map legend (one tile = 32 px):
##   T tree, # building, ~ water  -> blocked
##   , grass  . path  = road  : boardwalk planks  -> walkable
##   Capital letters are doors / places (walkable; Act on them). `doors` maps
##   each letter to a location id. The player arrives at the bus stop (B).

const TILE := 32

const ALL := {
	"maple_row": {
		"name": "Maple Row", "mvp": true, "tint": Color("#5e8c4a"),
		"tip": "Leafy suburbs. Home, the corner store and the bus stop.",
		"map": [
			"TTTTTTTTTTTTTTTTTTTTTTTT",
			"T,,,,,,,,,,,,,,,,,,,,,,T",
			"T,####,,,,T,,,,,,####,,T",
			"T,####,,,,,,,,,,,####,,T",
			"T,##H#,,,,,,,T,,,#S##,,T",
			"T,,.,,,,,,,,,,,,,,.,,,,T",
			"T======================T",
			"T,,,,,,,,,.,,,,,,,,,,,,T",
			"T,,T,,,,,,B,,,,,,T,,,,,T",
			"T,,,,,,,,,,,,,,,,,,,,,,T",
			"T,,,,T,,,,,,,,,,,,,,T,,T",
			"TTTTTTTTTTTTTTTTTTTTTTTT",
		],
		"doors": {"H": "home", "S": "corner_store", "B": "bus_stop"},
	},
	"campus_hill": {
		"name": "Campus Hill", "mvp": true, "tint": Color("#8a6f4e"),
		"tip": "Cheap food, the library and shared flats.",
		"map": [
			"TTTTTTTTTTTTTTTTTTTTTTTT",
			"T,,,,,,,,,,,,,,,,,,,,,,T",
			"T,######,,,,,,,,,#####,T",
			"T,######,,,,,,,,,#####,T",
			"T,###L##,,,,,,,,,##F##,T",
			"T,,,.,,,,,,,,,,,,,,.,,,T",
			"T,,,.......Q.......,,,,T",
			"T,,,,,,,,,,,,,,,,,,,,,,T",
			"T======================T",
			"T,,,,,,,,,B,,,,,,,,,,,,T",
			"T,,T,,,,,,,,,,,,,,,T,,,T",
			"TTTTTTTTTTTTTTTTTTTTTTTT",
		],
		"doors": {"L": "library", "F": "shared_flats", "Q": "quad", "B": "bus_stop"},
	},
	"old_market": {
		"name": "Old Market", "mvp": true, "tint": Color("#6a5a8c"),
		"tip": "Downtown. The job centre is by the transit hub.",
		"map": [
			"############################",
			"#,,,,,,,,,,,,,,,,,,,,,,,,,,#",
			"#,####,####,####,####,####,#",
			"#,##J#,##C#,##O#,##G#,##K#,#",
			"#,,.,,,,.,,,,.,,,,.,,,,.,,,#",
			"#==========================#",
			"#,,.,,,,.,,,,.,,,,.,,,,,,,,#",
			"#,##W#,##D#,##M#,##Y#,,,,,,#",
			"#,####,####,####,####,,,,,,#",
			"#,,,,,,,,,,,,,,,,,,,,,,B,,,#",
			"############################",
		],
		"doors": {"J": "job_centre", "C": "cafe", "O": "offices", "G": "gym", "K": "bank",
			"W": "clothes_shop", "D": "car_lot", "M": "food_stalls", "Y": "lofts", "B": "bus_stop"},
	},
	"the_wharf": {
		"name": "The Wharf", "mvp": true, "tint": Color("#c9a86a"),
		"tip": "Boardwalk, bars and the stadium. Good for dates.",
		"map": [
			"TTTTTTTTTTTTTTTTTTTTTTTTTT",
			"T,,,,,,,,,,,,,,,,,,,,,,,,T",
			"T,####,,####,,######,####T",
			"T,##A#,,#R##,,##X###,#Y##T",
			"T,,.,,,,,.,,,,,,.,,,,,.,,T",
			"T========================T",
			"T,,,,,,,P,,,,,,,,,,,B,,,,T",
			"T::::::::::::W:::::::::::T",
			"T~~~~~~~~~~~~~~~~~~~~~~~~T",
			"TTTTTTTTTTTTTTTTTTTTTTTTTT",
		],
		"doors": {"A": "stadium", "R": "bars", "X": "freight", "Y": "apartments", "P": "park",
			"W": "boardwalk", "B": "bus_stop"},
	},
	"ironworks": {"name": "Ironworks", "mvp": false, "tint": Color("#7a5a4a"), "tip": "Lofts and studios. Coming later.", "map": [], "doors": {}},
	"summit_heights": {"name": "Summit Heights", "mvp": false, "tint": Color("#4a6a8c"), "tip": "Upscale apartments. Coming later.", "map": [], "doors": {}},
}

## Display names for every place, used by menus and the phone.
const PLACES := {
	"home": "Home", "corner_store": "Corner store", "bus_stop": "Bus stop",
	"library": "Library", "shared_flats": "Shared flats", "quad": "The quad",
	"job_centre": "Job centre", "cafe": "Tidewater Café", "offices": "Brightline Office", "gym": "Gym",
	"bank": "Bank", "clothes_shop": "Clothes shop", "car_lot": "Dex's car lot", "food_stalls": "Food stalls",
	"lofts": "Market Lofts", "stadium": "Stadium", "bars": "Bars", "freight": "Halden Freight",
	"apartments": "Wharf apartments", "park": "Park", "boardwalk": "Boardwalk",
}

const MVP := ["maple_row", "campus_hill", "old_market", "the_wharf"]

const WALKABLE := ",.=:"


static func display_name(id: String) -> String:
	return ALL.get(id, {}).get("name", id.capitalize())


static func place_name(location: String) -> String:
	return PLACES.get(location, location.capitalize())


static func tile(district: String, cell: Vector2i) -> String:
	var rows: Array = ALL[district]["map"]
	if cell.y < 0 or cell.y >= rows.size():
		return "#"
	var row: String = rows[cell.y]
	if cell.x < 0 or cell.x >= row.length():
		return "#"
	return row[cell.x]


static func is_walkable(district: String, cell: Vector2i) -> bool:
	var t := tile(district, cell)
	return WALKABLE.contains(t) or ALL[district]["doors"].has(t)


## Location id at a cell, or "".
static func location_at(district: String, cell: Vector2i) -> String:
	return ALL[district]["doors"].get(tile(district, cell), "")


## Cell of a door letter for a location, or (-1, -1).
static func cell_of(district: String, location: String) -> Vector2i:
	var rows: Array = ALL[district]["map"]
	var doors: Dictionary = ALL[district]["doors"]
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if doors.get(row[x], "") == location:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


static func size_of(district: String) -> Vector2i:
	var rows: Array = ALL[district]["map"]
	return Vector2i(0 if rows.is_empty() else String(rows[0]).length(), rows.size())
