class_name ThemeBuilder
extends RefCounted
## Builds the game's UI Theme from Tokens, so every screen shares one look:
## navy game windows with a gold pixel frame, tomato for the main action.
## Rebuilt when the player changes text size.
##
## Theme type variations (set `theme_type_variation` on a control):
##   Labels:  DisplayLabel, HeadingLabel, CaptionLabel, MutedLabel
##   Buttons: PrimaryButton (tomato), MashButton (big round-ish Battle button)
##   Panels:  ToastPanel, SelectedPanel, PortraitPanel

const PIXEL_FONT := "res://assets/fonts/PixelifySans.ttf"
const BODY_FONT := "res://assets/fonts/AtkinsonHyperlegible-Regular.ttf"
const BODY_BOLD_FONT := "res://assets/fonts/AtkinsonHyperlegible-Bold.ttf"


static func build(text_scale: float = 1.0) -> Theme:
	var theme := Theme.new()
	var body_font := _load_font(BODY_FONT, false)
	var bold_font := _load_font(BODY_BOLD_FONT, false)
	var pixel_font := _load_font(PIXEL_FONT, true)
	# Until the font files are added, fall back to Godot's built-in font.
	if body_font == null:
		body_font = ThemeDB.fallback_font
	if bold_font == null:
		bold_font = body_font
	if pixel_font == null:
		pixel_font = bold_font

	theme.default_font = body_font
	theme.default_font_size = Tokens.body_size(text_scale)

	_labels(theme, text_scale, pixel_font, bold_font)
	_buttons(theme, text_scale, bold_font)
	_panels(theme)
	_inputs(theme)
	return theme


# --- Labels --------------------------------------------------------------------

static func _labels(theme: Theme, text_scale: float, pixel_font: Font, bold_font: Font) -> void:
	theme.set_color("font_color", "Label", Tokens.INK)
	theme.set_constant("line_spacing", "Label", 2)

	_label_variation(theme, "DisplayLabel", pixel_font, Tokens.scaled(Tokens.TYPE_DISPLAY, text_scale), Tokens.GOLD)
	_label_variation(theme, "HeadingLabel", pixel_font, Tokens.scaled(Tokens.TYPE_HEADING, text_scale), Tokens.GOLD)
	_label_variation(theme, "CaptionLabel", bold_font, Tokens.scaled(Tokens.TYPE_CAPTION, text_scale), Tokens.INK)
	_label_variation(theme, "MutedLabel", null, Tokens.scaled(Tokens.TYPE_CAPTION, text_scale), Tokens.INK_MUTED)


static func _label_variation(theme: Theme, type_name: String, font: Font, size: int, color: Color) -> void:
	theme.set_type_variation(type_name, "Label")
	if font != null:
		theme.set_font("font", type_name, font)
	theme.set_font_size("font_size", type_name, size)
	theme.set_color("font_color", type_name, color)


# --- Buttons -------------------------------------------------------------------

static func _buttons(theme: Theme, text_scale: float, bold_font: Font) -> void:
	var t := "Button"
	theme.set_font("font", t, bold_font)
	theme.set_font_size("font_size", t, Tokens.body_size(text_scale))
	theme.set_stylebox("normal", t, _box(Tokens.NAVY, Tokens.GOLD))
	theme.set_stylebox("hover", t, _box(Tokens.NAVY_RAISED, Tokens.GOLD))
	theme.set_stylebox("pressed", t, _box(Tokens.NAVY_RAISED, Tokens.ACCENT))
	theme.set_stylebox("hover_pressed", t, _box(Tokens.NAVY_RAISED, Tokens.ACCENT))
	theme.set_stylebox("disabled", t, _box(Tokens.DISABLED_FILL, Tokens.INK_MUTED.darkened(0.3)))
	theme.set_stylebox("focus", t, _focus_ring())
	theme.set_color("font_color", t, Tokens.INK)
	theme.set_color("font_hover_color", t, Tokens.INK)
	theme.set_color("font_pressed_color", t, Tokens.INK)
	theme.set_color("font_hover_pressed_color", t, Tokens.INK)
	theme.set_color("font_focus_color", t, Tokens.INK)
	theme.set_color("font_disabled_color", t, Tokens.INK_MUTED)
	theme.set_constant("h_separation", t, Tokens.SPACE_2)

	# Primary: the one main action on a screen. Navy text keeps 5:1 contrast.
	var p := "PrimaryButton"
	theme.set_type_variation(p, "Button")
	theme.set_stylebox("normal", p, _box(Tokens.ACCENT, Tokens.GOLD))
	theme.set_stylebox("hover", p, _box(Tokens.ACCENT.lightened(0.08), Tokens.GOLD))
	theme.set_stylebox("pressed", p, _box(Tokens.ACCENT_PRESSED, Tokens.INK))
	theme.set_stylebox("hover_pressed", p, _box(Tokens.ACCENT_PRESSED, Tokens.INK))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(key, p, Tokens.NAVY)

	# Mash: the big Battle Hit button. Same colours as primary, bigger type.
	var m := "MashButton"
	theme.set_type_variation(m, "PrimaryButton")
	theme.set_font_size("font_size", m, Tokens.scaled(Tokens.TYPE_HEADING, text_scale))
	var round_box := _box(Tokens.ACCENT, Tokens.GOLD)
	round_box.set_corner_radius_all(Tokens.TAP_MASH / 2)
	theme.set_stylebox("normal", m, round_box)
	var round_pressed := _box(Tokens.ACCENT_PRESSED, Tokens.INK)
	round_pressed.set_corner_radius_all(Tokens.TAP_MASH / 2)
	theme.set_stylebox("pressed", m, round_pressed)
	theme.set_stylebox("hover_pressed", m, round_pressed)
	theme.set_stylebox("hover", m, round_box)

	# Toggles reuse the button look so settings rows feel like menu rows.
	for toggle in ["CheckButton", "CheckBox"]:
		theme.set_stylebox("normal", toggle, _box(Tokens.NAVY, Tokens.GOLD))
		theme.set_stylebox("hover", toggle, _box(Tokens.NAVY_RAISED, Tokens.GOLD))
		theme.set_stylebox("pressed", toggle, _box(Tokens.NAVY, Tokens.GOLD))
		theme.set_stylebox("hover_pressed", toggle, _box(Tokens.NAVY_RAISED, Tokens.GOLD))
		theme.set_stylebox("focus", toggle, _focus_ring())
		theme.set_color("font_color", toggle, Tokens.INK)
		theme.set_color("font_pressed_color", toggle, Tokens.INK)
		theme.set_color("font_hover_color", toggle, Tokens.INK)
		theme.set_color("font_hover_pressed_color", toggle, Tokens.INK)
		theme.set_color("font_focus_color", toggle, Tokens.INK)


# --- Panels --------------------------------------------------------------------

static func _panels(theme: Theme) -> void:
	# Every PanelContainer is a game window by default.
	var window := _box(Tokens.NAVY, Tokens.GOLD)
	window.set_content_margin_all(Tokens.SPACE_2)
	window.content_margin_left = Tokens.SPACE_3
	window.content_margin_right = Tokens.SPACE_3
	theme.set_stylebox("panel", "PanelContainer", window)
	theme.set_stylebox("panel", "Panel", window)

	var selected := _box(Tokens.NAVY_RAISED, Tokens.ACCENT)
	selected.set_border_width_all(Tokens.BORDER + 1)
	selected.set_content_margin_all(Tokens.SPACE_3)
	theme.set_type_variation("SelectedPanel", "PanelContainer")
	theme.set_stylebox("panel", "SelectedPanel", selected)

	var toast := _box(Tokens.NAVY_DEEP, Tokens.GOLD)
	toast.set_content_margin_all(Tokens.SPACE_2)
	toast.content_margin_left = Tokens.SPACE_3
	toast.content_margin_right = Tokens.SPACE_3
	theme.set_type_variation("ToastPanel", "PanelContainer")
	theme.set_stylebox("panel", "ToastPanel", toast)

	var portrait := _box(Tokens.NAVY_RAISED, Tokens.GOLD)
	portrait.set_content_margin_all(0)
	theme.set_type_variation("PortraitPanel", "PanelContainer")
	theme.set_stylebox("panel", "PortraitPanel", portrait)


static func _inputs(theme: Theme) -> void:
	theme.set_stylebox("normal", "LineEdit", _box(Tokens.NAVY_DEEP, Tokens.GOLD))
	theme.set_stylebox("focus", "LineEdit", _focus_ring())
	theme.set_color("font_color", "LineEdit", Tokens.INK)
	# Thicker scroll bar so it can be grabbed with a thumb.
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Tokens.GOLD
	grabber.set_corner_radius_all(Tokens.RADIUS)
	grabber.content_margin_left = 3
	grabber.content_margin_right = 3
	theme.set_stylebox("grabber", "VScrollBar", grabber)
	theme.set_stylebox("grabber_highlight", "VScrollBar", grabber)
	theme.set_stylebox("grabber_pressed", "VScrollBar", grabber)
	var track := StyleBoxFlat.new()
	track.bg_color = Tokens.NAVY_DEEP
	track.content_margin_left = 3
	track.content_margin_right = 3
	theme.set_stylebox("scroll", "VScrollBar", track)


# --- Helpers -------------------------------------------------------------------

static func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(Tokens.BORDER)
	box.set_corner_radius_all(Tokens.RADIUS)
	box.anti_aliasing = false  # crisp pixel edges
	box.set_content_margin_all(Tokens.SPACE_2)
	box.content_margin_left = Tokens.SPACE_3
	box.content_margin_right = Tokens.SPACE_3
	return box


## Visible keyboard / controller / switch-access focus, drawn outside the control.
static func _focus_ring() -> StyleBoxFlat:
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Tokens.INK
	ring.set_border_width_all(Tokens.FOCUS_RING)
	ring.set_corner_radius_all(Tokens.RADIUS + 2)
	ring.set_expand_margin_all(Tokens.FOCUS_RING + 1)
	ring.anti_aliasing = false
	return ring


static func _load_font(path: String, pixel: bool) -> Font:
	if not ResourceLoader.exists(path):
		return null
	var font := load(path) as FontFile
	if font == null:
		return null
	if pixel:
		# Pixel fonts must stay sharp: no smoothing, no sub-pixel placement.
		font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		font.hinting = TextServer.HINTING_NONE
		font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return font
