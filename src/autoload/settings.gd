extends Node
## Player settings (accessibility, controls, audio), saved separately from game
## slots so they survive starting a new game.

signal changed(key: String)

const PATH := "user://settings.cfg"
const SECTION := "settings"
const TEXT_SCALES := [1.0, 1.15, 1.3]
const TEXT_SPEEDS := ["slow", "normal", "fast"]

var defaults := {
	"left_handed": false,
	"reduce_motion": false,
	"text_scale": 1.0,
	"text_speed": "normal",
	"instant_text": false,
	"auto_mash": false,
	"haptics": true,
	"music_volume": 0.8,
	"sfx_volume": 0.8,
}

var _values: Dictionary = {}
var _path := PATH


func _ready() -> void:
	InputActions.register()
	load_from_disk()


func get_value(key: String) -> Variant:
	return _values.get(key, defaults.get(key))


func set_value(key: String, value: Variant) -> void:
	assert(defaults.has(key), "Unknown setting: %s" % key)
	if _values.get(key) == value:
		return
	_values[key] = value
	save_to_disk()
	changed.emit(key)


# Typed shortcuts for the settings read every frame or by many screens.
var left_handed: bool:
	get: return bool(get_value("left_handed"))
var reduce_motion: bool:
	get: return bool(get_value("reduce_motion"))
var text_scale: float:
	get: return float(get_value("text_scale"))
var auto_mash: bool:
	get: return bool(get_value("auto_mash"))


func reset_to_defaults() -> void:
	_values = defaults.duplicate()
	save_to_disk()
	changed.emit("*")


func load_from_disk(path: String = PATH) -> void:
	_path = path
	_values = defaults.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(_path) != OK:
		return  # first launch or unreadable: keep defaults
	for key in defaults.keys():
		var stored: Variant = cfg.get_value(SECTION, key, defaults[key])
		# Ignore values of the wrong type (hand-edited or from an older build).
		if typeof(stored) == typeof(defaults[key]):
			_values[key] = stored


func save_to_disk() -> void:
	var cfg := ConfigFile.new()
	for key in _values.keys():
		cfg.set_value(SECTION, key, _values[key])
	var err := cfg.save(_path)
	if err != OK:
		push_warning("Could not save settings (%s)" % error_string(err))


## Short buzz on supported phones, if the player has haptics on.
func buzz(ms: int = 15) -> void:
	if bool(get_value("haptics")) and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
