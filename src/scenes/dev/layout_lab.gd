extends Screen
## Dev-only menu (debug builds): jump straight to each screen shell to check
## layout, thumb zones and states on a real phone.


func build() -> void:
	var column := UI.vbox(Tokens.SPACE_3)
	safe.add_child(column)
	var header := UI.hbox(Tokens.SPACE_3)
	header.add_child(back_button())
	var title := UI.label("Layout lab", "HeadingLabel")
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	column.add_child(header)
	column.add_child(UI.label("Layout shells for checking thumb zones, safe areas and states on device. Numbers here are not game rules.", "MutedLabel", true))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", Tokens.SPACE_3)
	grid.add_theme_constant_override("v_separation", Tokens.SPACE_3)
	column.add_child(grid)
	for entry: Array in [["City", "city"], ["Discussion", "discussion_lab"], ["Battle", "battle_lab"]]:
		var b := UI.button(entry[0], func() -> void: Router.go(entry[1]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	grid.get_child(0).grab_focus.call_deferred()
