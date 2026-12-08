extends Screen
## The year in review. Which ending you get depends on your two reputations:
## Smooth (won Discussions) and Tough (won Battles). Reached at the end of the
## year, or early once all three goals are done (you can keep playing).


func build() -> void:
	if not GameState.active:
		GameState.new_game("hometown_kid")
		SaveManager.current_slot = -1
	var gs := GameState
	var id: String = Story.ending_id()
	var ending: Dictionary = Story.ENDINGS[id]
	var row := UI.hbox(Tokens.SPACE_5)
	safe.add_child(row)
	var figure := Chibi.new()
	figure.look = gs.look
	figure.player = true
	figure.custom_minimum_size = Vector2(Tokens.SPRITE_WORLD) * 3
	figure.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(figure)
	var column := UI.vbox(Tokens.SPACE_2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(column)
	column.add_child(UI.label("Ending: %s" % ending["name"], "DisplayLabel", true))
	column.add_child(UI.label(ending["text"], "", true))
	column.add_child(UI.label("Day %d · Goals done %d/3 · Smooth %d · Tough %d · %d keepsakes" % [
		gs.day, gs.goals_done(), gs.smooth, gs.tough, gs.collection.size()], "MutedLabel", true))
	var buttons := UI.hbox(Tokens.SPACE_3)
	var keep := UI.button("Keep playing", func() -> void: Router.go("city", {}, false, true), ActionButton.Variant.PRIMARY, Tokens.TAP_MIN + Tokens.SPACE_2)
	if gs.is_year_over():
		keep.set_unavailable("The year is over")
	buttons.add_child(keep)
	buttons.add_child(UI.button("Back to title", _to_title, ActionButton.Variant.SECONDARY, Tokens.TAP_MIN + Tokens.SPACE_2))
	column.add_child(buttons)
	if not gs.is_year_over():
		keep.grab_focus.call_deferred()


func _to_title() -> void:
	SaveManager.autosave()
	Router.go("title", {}, false, true)


func on_back() -> bool:
	return true  # choose a button
