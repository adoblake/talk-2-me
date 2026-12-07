class_name Screen
extends Control
## Base for every screen: full-screen background, a SafeArea for HUD and
## controls, `setup(params)` before it enters the tree, and `on_back()` for the
## Android back button / Escape.

var safe: SafeArea
var params: Dictionary = {}


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = Tokens.NAVY_DEEP
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)


func _ready() -> void:
	safe = SafeArea.new()
	safe.name = "SafeArea"
	add_child(safe)
	build()


func setup(p: Dictionary) -> void:
	params = p


## Override: build the screen's UI inside `safe`.
func build() -> void:
	pass


## Override: return true if the screen handled Back itself.
func on_back() -> bool:
	return false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		if not on_back():
			Router.back()
		get_viewport().set_input_as_handled()


func toast(message: String, kind: Toast.Kind = Toast.Kind.INFO) -> void:
	Toast.show_on(self, message, kind)


## A back button for the top-left corner of menu screens.
func back_button() -> ActionButton:
	var b := UI.button("Back", func() -> void: Router.back(), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return b
