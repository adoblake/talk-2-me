class_name Chibi
extends Control
## Procedural chibi sprite, drawn in code until real pixel art exists.
## Big head, small body (head is about half the height), 40 x 60 at 1x.
## `look` holds indices into the palettes below (see OPTION_COUNTS).
## The player gets a tomato marker above the head: the accent marks the player
## only, so outfits never use it.

const OPTION_COUNTS := {"body": 3, "skin": 8, "hair": 10, "hair_color": 8, "face": 6, "outfit": 6}
const OPTION_NAMES := {"body": "Build", "skin": "Skin", "hair": "Hair", "hair_color": "Hair colour",
	"face": "Face", "outfit": "Outfit"}
const BODY_NAMES := ["Slim", "Average", "Broad"]
const HAIR_NAMES := ["Short", "Spiky", "Long", "Bun", "Curly", "Ponytail", "Bob", "Wavy", "Side part", "Buzz"]
const FACE_NAMES := ["Bright", "Wide-eyed", "Cheerful", "Glasses", "Serious", "Sly"]
const OUTFIT_NAMES := ["Hoodie", "Shirt", "Sweater", "Jacket", "Cardigan", "Suit"]

# Art palettes (character art, not UI colour, so they live with the art).
const SKIN := [Color("#ffe0c4"), Color("#f6c9a0"), Color("#e8b088"), Color("#d39a6a"),
	Color("#b97c50"), Color("#9a6440"), Color("#7a4c30"), Color("#5a3622")]
const HAIR_COLORS := [Color("#2a2030"), Color("#5a3a26"), Color("#8a5a30"), Color("#c89a50"),
	Color("#e8d8a0"), Color("#b04a3a"), Color("#9aa0b0"), Color("#5a7ad0")]
const OUTFITS := [Color("#4a7a5a"), Color("#5a8ac0"), Color("#c09050"), Color("#6a5a9a"),
	Color("#a06a7a"), Color("#3a4058")]
const BODY_WIDTH := [0.85, 1.0, 1.2]
const LINE := Tokens.NAVY_DEEP  # outline

@export var look := {}:
	set(value):
		look = value
		queue_redraw()
var player := false:
	set(value):
		player = value
		queue_redraw()
var flip := false:
	set(value):
		flip = value
		queue_redraw()
var pose := "idle":  # idle, hit, hurt, block, windup
	set(value):
		pose = value
		queue_redraw()
## Portrait mode: crop to the head and shoulders and fill the control.
var portrait := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Tokens.SPRITE_WORLD
	clip_contents = true


func _draw() -> void:
	if portrait:
		var s := size.x / 36.0
		draw_figure(self, Vector2(size.x / 2.0, size.y + 22.0 * s), look, s, false, flip, pose)
	else:
		var s := minf(size.x / Tokens.SPRITE_WORLD.x, size.y / Tokens.SPRITE_WORLD.y)
		draw_figure(self, Vector2(size.x / 2.0, size.y - 1.0), look, s, player, flip, pose)


static func pick(look_dict: Dictionary, key: String) -> int:
	return posmod(int(look_dict.get(key, 0)), OPTION_COUNTS[key])


## A random look, used for crowds and the creator's "Shuffle".
static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	for key: String in OPTION_COUNTS.keys():
		out[key] = rng.randi_range(0, OPTION_COUNTS[key] - 1)
	return out


## Draw a chibi with its feet at `feet`, `scale` x the 40 x 60 base size.
static func draw_figure(ci: CanvasItem, feet: Vector2, look_dict: Dictionary, scale: float,
		is_player: bool = false, flipped: bool = false, figure_pose: String = "idle") -> void:
	var skin: Color = SKIN[pick(look_dict, "skin")]
	var hair: Color = HAIR_COLORS[pick(look_dict, "hair_color")]
	var cloth: Color = OUTFITS[pick(look_dict, "outfit")]
	var bw: float = 18.0 * BODY_WIDTH[pick(look_dict, "body")]
	var style := pick(look_dict, "hair")
	var face := pick(look_dict, "face")
	ci.draw_set_transform(feet, 0.0, Vector2(-scale if flipped else scale, scale))

	# Shadow
	ci.draw_rect(Rect2(-14, -2, 28, 4), Color(0, 0, 0, 0.25))
	# Legs
	_part(ci, Rect2(-bw / 2.0 + 2, -9, 5, 9), cloth.darkened(0.45))
	_part(ci, Rect2(bw / 2.0 - 7, -9, 5, 9), cloth.darkened(0.45))
	# Arms (an extended arm for a punch, raised for a block)
	match figure_pose:
		"hit":
			_part(ci, Rect2(bw / 2.0, -26, 16, 5), skin)
			_part(ci, Rect2(-bw / 2.0 - 4, -26, 4, 12), skin)
		"block":
			_part(ci, Rect2(bw / 2.0 - 2, -34, 6, 14), skin)
			_part(ci, Rect2(-bw / 2.0 - 4, -26, 4, 12), skin)
		"windup":
			_part(ci, Rect2(-bw / 2.0 - 10, -30, 10, 5), skin)
			_part(ci, Rect2(bw / 2.0, -26, 4, 12), skin)
		_:
			_part(ci, Rect2(-bw / 2.0 - 4, -26, 4, 12), skin)
			_part(ci, Rect2(bw / 2.0, -26, 4, 12), skin)
	# Body
	_part(ci, Rect2(-bw / 2.0, -30, bw, 22), cloth)
	if pick(look_dict, "outfit") == 5:  # suit: a tie
		ci.draw_rect(Rect2(-1.5, -29, 3, 10), Tokens.GOLD)
	elif pick(look_dict, "outfit") == 0:  # hoodie: a pocket
		ci.draw_rect(Rect2(-5, -16, 10, 4), cloth.darkened(0.25))
	# Long hair behind the head
	if style in [2, 5, 7]:
		_part(ci, Rect2(-17, -56, 34, 28 if style != 5 else 12), hair)
		if style == 5:
			_part(ci, Rect2(14, -50, 6, 20), hair)
	# Head
	_part(ci, Rect2(-16, -60, 32, 30), skin)
	_hair(ci, style, hair)
	_face(ci, face, figure_pose)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if is_player:
		# Tomato marker over the player's head (drawn unflipped).
		var top := feet + Vector2(0, -66 * scale)
		ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-5, -6), top + Vector2(5, -6), top]), Tokens.ACCENT)


static func _part(ci: CanvasItem, rect: Rect2, color: Color) -> void:
	ci.draw_rect(rect.grow(1.0), LINE)
	ci.draw_rect(rect, color)


static func _hair(ci: CanvasItem, style: int, hair: Color) -> void:
	match style:
		0:  # short
			ci.draw_rect(Rect2(-16, -61, 32, 9), hair)
			ci.draw_rect(Rect2(-16, -52, 4, 6), hair)
		1:  # spiky
			ci.draw_rect(Rect2(-16, -60, 32, 7), hair)
			for x in [-14, -6, 2, 10]:
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x, -59), Vector2(x + 6, -59), Vector2(x + 3, -66)]), hair)
		2, 7:  # long / wavy
			ci.draw_rect(Rect2(-17, -62, 34, 10), hair)
			if style == 7:
				for y in [-48, -40, -32]:
					ci.draw_rect(Rect2(-19, y, 3, 4), hair)
					ci.draw_rect(Rect2(16, y, 3, 4), hair)
		3:  # bun
			ci.draw_rect(Rect2(-16, -61, 32, 8), hair)
			ci.draw_circle(Vector2(0, -64), 6.0, hair)
		4:  # curly
			for x in [-12, -4, 4, 12]:
				ci.draw_circle(Vector2(x, -59), 6.0, hair)
		5:  # ponytail (tail drawn behind)
			ci.draw_rect(Rect2(-16, -61, 32, 8), hair)
		6:  # bob
			ci.draw_rect(Rect2(-17, -62, 34, 9), hair)
			ci.draw_rect(Rect2(-18, -54, 5, 16), hair)
			ci.draw_rect(Rect2(13, -54, 5, 16), hair)
		8:  # side part
			ci.draw_rect(Rect2(-16, -61, 32, 7), hair)
			ci.draw_rect(Rect2(-16, -54, 14, 4), hair)
		9:  # buzz
			ci.draw_rect(Rect2(-15, -60, 30, 4), hair)


static func _face(ci: CanvasItem, face: int, figure_pose: String) -> void:
	var eye := LINE
	if figure_pose == "hurt":
		for x in [-9, 5]:
			ci.draw_line(Vector2(x, -46), Vector2(x + 4, -42), eye, 1.5)
			ci.draw_line(Vector2(x + 4, -46), Vector2(x, -42), eye, 1.5)
		ci.draw_rect(Rect2(-3, -37, 6, 2), eye)
		return
	match face:
		0:
			ci.draw_rect(Rect2(-9, -47, 4, 5), eye)
			ci.draw_rect(Rect2(5, -47, 4, 5), eye)
		1:
			ci.draw_rect(Rect2(-10, -48, 5, 7), eye)
			ci.draw_rect(Rect2(5, -48, 5, 7), eye)
			ci.draw_rect(Rect2(-9, -47, 2, 2), Color.WHITE)
			ci.draw_rect(Rect2(6, -47, 2, 2), Color.WHITE)
		2:
			ci.draw_line(Vector2(-10, -43), Vector2(-7, -46), eye, 1.5)
			ci.draw_line(Vector2(-7, -46), Vector2(-4, -43), eye, 1.5)
			ci.draw_line(Vector2(4, -43), Vector2(7, -46), eye, 1.5)
			ci.draw_line(Vector2(7, -46), Vector2(10, -43), eye, 1.5)
		3:
			ci.draw_rect(Rect2(-11, -48, 8, 6), eye, false, 1.0)
			ci.draw_rect(Rect2(3, -48, 8, 6), eye, false, 1.0)
			ci.draw_line(Vector2(-3, -45), Vector2(3, -45), eye, 1.0)
			ci.draw_rect(Rect2(-8, -46, 2, 3), eye)
			ci.draw_rect(Rect2(6, -46, 2, 3), eye)
		4:
			ci.draw_rect(Rect2(-9, -46, 4, 4), eye)
			ci.draw_rect(Rect2(5, -46, 4, 4), eye)
			ci.draw_line(Vector2(-11, -50), Vector2(-4, -48), eye, 1.5)
			ci.draw_line(Vector2(11, -50), Vector2(4, -48), eye, 1.5)
		5:
			ci.draw_rect(Rect2(-9, -46, 4, 4), eye)
			ci.draw_line(Vector2(4, -44), Vector2(10, -44), eye, 1.5)
	# Mouth
	if figure_pose == "hit" or figure_pose == "windup":
		ci.draw_rect(Rect2(-3, -39, 6, 4), eye)
	else:
		ci.draw_line(Vector2(-3, -37), Vector2(3, -37), eye, 1.5)
