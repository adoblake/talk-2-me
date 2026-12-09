extends Node
## Moves between screens with a short fade (instant with reduce motion),
## keeps a back history for menus, owns the UI theme, and routes the Android
## back button to the current screen.

signal screen_changed(key: String)

const SCREENS := {
	"title": "res://src/scenes/title.tscn",
	"saves": "res://src/scenes/save_slots.tscn",
	"new_game": "res://src/scenes/new_game.tscn",
	"settings": "res://src/scenes/settings_screen.tscn",
	"city": "res://src/scenes/city.tscn",
	"phone": "res://src/scenes/phone.tscn",
	"shift": "res://src/scenes/shift.tscn",
	"ending": "res://src/scenes/ending.tscn",
	"duel": "res://src/scenes/modes/duel.tscn",
	"case": "res://src/scenes/modes/case.tscn",
	"clash": "res://src/scenes/modes/clash.tscn",
	"brawl": "res://src/scenes/modes/brawl.tscn",
	"run": "res://src/scenes/modes/run.tscn",
	"lab": "res://src/scenes/dev/layout_lab.tscn",
	"mode_lab": "res://src/scenes/dev/mode_lab.tscn",
}

var current_key := ""
var _current_params: Dictionary = {}
var _history: Array[Dictionary] = []
var _busy := false
var _layer: CanvasLayer
var _fade: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Tokens.NAVY_DEEP
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	_layer.add_child(_fade)
	apply_theme()
	Settings.changed.connect(_on_setting_changed)


func apply_theme() -> void:
	get_tree().root.theme = ThemeBuilder.build(Settings.text_scale)


## Go to a screen. `remember` adds the current one to the back history;
## `clear_history` starts fresh (e.g. entering the game from the menus).
func go(key: String, params: Dictionary = {}, remember: bool = true, clear_history: bool = false) -> void:
	if _busy:
		return
	assert(SCREENS.has(key), "Unknown screen: %s" % key)
	_busy = true
	get_tree().paused = false
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP  # block taps mid-transition
	await _fade_to(1.0)

	if clear_history:
		_history.clear()
	elif remember and current_key != "":
		_history.append({"key": current_key, "params": _current_params})

	var packed := load(SCREENS[key]) as PackedScene
	var screen := packed.instantiate()
	if screen.has_method("setup"):
		screen.call("setup", params)
	var tree := get_tree()
	var old := tree.current_scene
	if old != null:
		tree.root.remove_child(old)
		old.queue_free()
	tree.root.add_child(screen)
	tree.current_scene = screen
	current_key = key
	_current_params = params
	screen_changed.emit(key)

	await _fade_to(0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false



## Back to the previous screen. Returns false if there is nowhere to go.
func back() -> bool:
	if _busy or _history.is_empty():
		return false
	var entry: Dictionary = _history.pop_back()
	go(entry["key"], entry["params"], false)
	return true


func can_go_back() -> bool:
	return not _history.is_empty()


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	# Android back: the screen gets first say (close a panel, open pause...).
	var screen := get_tree().current_scene
	if screen != null and screen.has_method("on_back") and screen.call("on_back"):
		return
	if back():
		return
	if current_key == "title":
		SaveManager.autosave()
		get_tree().quit()


func _fade_to(alpha: float) -> void:
	if Settings.reduce_motion:
		_fade.modulate.a = alpha
		await get_tree().process_frame
		return
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", alpha, Tokens.FADE_TIME)
	await tween.finished


func _on_setting_changed(key: String) -> void:
	if key == "text_scale" or key == "*":
		apply_theme()
