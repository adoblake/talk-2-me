class_name UI
extends RefCounted
## Small builders so screens read as layout, not boilerplate.


static func label(text: String, variation: String = "", wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Layout boxes ignore taps themselves (their buttons still get them), so a
## full-screen layout never blocks the movement pad or the scene underneath.
static func vbox(separation: int = Tokens.SPACE_2) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


static func hbox(separation: int = Tokens.SPACE_2) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


## A navy-and-gold game window with an optional heading.
static func window(heading: String = "") -> PanelContainer:
	var panel := PanelContainer.new()
	var body := vbox(Tokens.SPACE_2)
	body.name = "Body"
	panel.add_child(body)
	if heading != "":
		body.add_child(label(heading, "HeadingLabel"))
	return panel


static func window_body(panel: PanelContainer) -> VBoxContainer:
	return panel.get_node("Body") as VBoxContainer


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func button(text: String, on_press: Callable, variant: ActionButton.Variant = ActionButton.Variant.SECONDARY,
		height: int = -1) -> ActionButton:
	var b := ActionButton.new()
	b.variant = variant  # MASH sets its own 96 pt size
	if height > 0:
		b.tap_height = height
	b.text = text
	b.pressed.connect(on_press)
	return b


## A placeholder block for art that doesn't exist yet. Labelled, so a
## screenshot never gets mistaken for final art.
static func placeholder(size: Vector2, color: Color, caption: String = "") -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.custom_minimum_size = size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if caption != "":
		var l := label(caption, "MutedLabel")
		l.add_theme_color_override("font_color", Tokens.NAVY)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rect.add_child(l)
	return rect
