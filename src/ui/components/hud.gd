class_name Hud
extends HBoxContainer
## Top-edge HUD for the city: read-only info (clock, Cash, Energy) on the left,
## Pause in the top-right corner. Updates itself from GameState.

signal pause_pressed

var _clock: Label
var _cash: Label
var _energy: Meter


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", Tokens.SPACE_3)

	var info := PanelContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UI.hbox(Tokens.SPACE_3)
	info.add_child(row)
	_clock = UI.label("", "CaptionLabel")
	_clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_clock)
	_cash = UI.label("", "CaptionLabel")
	_cash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_cash)
	_energy = Meter.new()
	_energy.title = "Energy"
	_energy.bar_color = Tokens.METER_ENERGY
	_energy.custom_minimum_size.x = 110
	row.add_child(_energy)
	add_child(info)

	add_child(UI.spacer())
	var pause := UI.button("Pause", func() -> void: pause_pressed.emit(), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
	pause.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_child(pause)

	GameState.changed.connect(refresh)
	refresh()


func refresh() -> void:
	_clock.text = GameState.clock_label()
	_cash.text = "Cash $%d" % GameState.cash
	_energy.max_value = GameState.max_energy()
	_energy.value = GameState.energy
