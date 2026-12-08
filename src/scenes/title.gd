extends Screen
## Title screen. Landscape layout: the name on the left, the menu on the right
## under the right thumb. Continue is the main action when a save exists.


func build() -> void:
	var row := UI.hbox(Tokens.SPACE_5)
	safe.add_child(row)

	var brand := UI.vbox(Tokens.SPACE_2)
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.alignment = BoxContainer.ALIGNMENT_CENTER
	brand.add_child(UI.label("Talk 2 Me", "DisplayLabel"))
	brand.add_child(UI.label("Prototype %s" % ProjectSettings.get_setting("application/config/version", "0.1.0"), "MutedLabel"))
	row.add_child(brand)

	var menu := UI.vbox(Tokens.SPACE_2)
	menu.custom_minimum_size.x = 240
	menu.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(menu)

	var has_save := SaveManager.has_any_save()
	var continue_button := UI.button("Continue", _on_continue,
		ActionButton.Variant.PRIMARY if has_save else ActionButton.Variant.SECONDARY, Tokens.TAP_MIN + Tokens.SPACE_2)
	if not has_save:
		continue_button.set_unavailable("No save yet")
	menu.add_child(continue_button)
	menu.add_child(UI.button("New game", func() -> void: Router.go("saves", {"mode": "new"}),
		ActionButton.Variant.SECONDARY if has_save else ActionButton.Variant.PRIMARY, Tokens.TAP_MIN + Tokens.SPACE_2))
	menu.add_child(UI.button("Load", func() -> void: Router.go("saves", {"mode": "load"}),
		ActionButton.Variant.SECONDARY, Tokens.TAP_MIN + Tokens.SPACE_2))
	menu.add_child(UI.button("Settings", func() -> void: Router.go("settings"),
		ActionButton.Variant.SECONDARY, Tokens.TAP_MIN + Tokens.SPACE_2))
	if OS.is_debug_build():
		menu.add_child(UI.button("Mode lab (dev)", func() -> void: Router.go("mode_lab"),
			ActionButton.Variant.SECONDARY, Tokens.TAP_MIN))

	# Keyboard / controller users start on the main action.
	var first: Control = continue_button
	if not has_save:
		first = menu.get_child(1) as Control
	first.grab_focus.call_deferred()


func _on_continue() -> void:
	var slot := SaveManager.latest_slot()
	if slot >= 0 and SaveManager.load_from(slot):
		Story.last_location = ""
		Router.go("city", {}, false, true)
	else:
		toast("That save couldn't be read.", Toast.Kind.ERROR)


func on_back() -> bool:
	return false  # Router quits from the title screen
