class_name Tokens
extends RefCounted
## Design tokens: the single source of truth for spacing, sizes, type and colour.
## Values come from the "Layout tokens" table in the design doc (Mobile layout tab).
## 1 game px is about 1 pt on device (see project.godot), so pt values map 1:1.
## Values marked GUESS in the doc are starting points to tune in playtests.

# --- Spacing: 8 pt grid with a 4 pt half-step -------------------------------
const SPACE_1 := 4   # icon to label, meter to its number
const SPACE_2 := 8   # inside buttons, between list rows
const SPACE_3 := 16  # screen side margins, between buttons
const SPACE_4 := 24  # between panels; also the edge-gesture inset
const SPACE_5 := 32  # above the bottom safe area, around big Battle buttons

## Keep every button this far from the side and bottom edges so a thumb never
## triggers the Android back gesture or the iOS home swipe.
const EDGE_GESTURE_INSET := SPACE_4

# --- Tap targets -------------------------------------------------------------
const TAP_MIN := 44      # smallest tappable thing anywhere (44 pt iOS / ~48 dp Android)
const TAP_ACTION := 64   # Discussion actions, menu rows
const TAP_MASH := 96     # Battle Hit button

# --- Type scale (pt) ---------------------------------------------------------
const TYPE_DISPLAY := 28  # title screen, "K.O.!" and "Deal!" stamps (pixel font)
const TYPE_HEADING := 20  # panel titles, names over dialogue
const TYPE_BODY := 17     # dialogue and reply choices
const TYPE_BODY_MIN := 16 # body text never goes below this, at any setting
const TYPE_CAPTION := 13  # stat labels, meter numbers

# --- Shape -------------------------------------------------------------------
const RADIUS := 2         # 0 to 4 pt: near-square corners for the pixel look
const BORDER := 2         # gold pixel frame thickness
const FOCUS_RING := 2

# --- Sprites -----------------------------------------------------------------
const SPRITE_WORLD := Vector2i(40, 60)  # chibi sprite on the city map
const PORTRAIT := Vector2i(72, 72)      # anime pixel portrait
const FIGHTER_SCALE := 2                # same sprite at 2x in Battles

# --- Colour ------------------------------------------------------------------
# Neutral navy surfaces dominate; tomato is reserved for the main action,
# the selected item and the player's character. Contrast ratios checked:
#   INK on NAVY 13.7:1, GOLD on NAVY 8.9:1, NAVY on ACCENT 5.1:1,
#   INK_MUTED on NAVY 5.8:1. White on ACCENT is only 2.95:1, so accent
#   buttons always use NAVY text.
const NAVY := Color("#1b2350")        # game window fill
const NAVY_DEEP := Color("#12183a")   # screen background behind windows
const NAVY_RAISED := Color("#2b3570") # hovered / pressed secondary surfaces
const GOLD := Color("#e8c45a")        # window frame, focus ring, headings
const ACCENT := Color("#ff6347")      # tomato: main action, selection, player
const ACCENT_PRESSED := Color("#d9503a")
const INK := Color("#fff4dc")         # body text on navy
const INK_MUTED := Color("#9aa0c0")   # secondary text, disabled labels
const DISABLED_FILL := Color("#262c52")

# Status colours are never the only signal: each pairs with an icon or label.
const GOOD := Color("#7fd18b")
const WARN := Color("#e8c45a")
const BAD := Color("#ff8a75")

# Discussion tones (colour + text label, so colour-blind players can tell them apart).
const TONE_COLORS := {
	"warm": Color("#ffb070"),
	"sharp": Color("#7fc8ff"),
	"bold": Color("#ff8a75"),
}

# Meters
const METER_IMPRESSION := Color("#e8c45a")
const METER_COMPOSURE := Color("#7fc8ff")
const METER_STAMINA := Color("#7fd18b")
const METER_POWER := ACCENT
const METER_ENERGY := Color("#7fd18b")

# --- Motion ------------------------------------------------------------------
const FADE_TIME := 0.18
const PRESS_SCALE := 0.94
const TOAST_SECONDS := 2.0


## Body text size after the player's text-size setting, never below the minimum.
static func body_size(text_scale: float) -> int:
	return maxi(TYPE_BODY_MIN, roundi(TYPE_BODY * text_scale))


static func scaled(size: int, text_scale: float) -> int:
	return roundi(size * text_scale)
