extends Screen
## Pick one of 3 save slots. params.mode: "new" (start a game in a slot) or
## "load". Occupied slots in new mode need a second tap to overwrite.

var _mode := "load"
var _armed_slot := -1
var _list: VBoxContainer


func setup(p: Dictionary) -> void:
	super(p)
	_mode = str(p.get("mode", "load"))


func build() -> void:
	var column := UI.vbox(Tokens.SPACE_3)
	safe.add_child(column)

	var header := UI.hbox(Tokens.SPACE_3)
	header.add_child(back_button())
	var title := UI.label("Start a new game" if _mode == "new" else "Load a game", "HeadingLabel")
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	column.add_child(header)

	_list = UI.vbox(Tokens.SPACE_2)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_list)
	_refresh()


func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	var first_enabled: Control = null
	for slot in Balance.SAVE_SLOTS:
		var info := SaveManager.read_slot(slot)
		var b := UI.button(_slot_text(slot, info), _on_slot.bind(slot))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if _mode == "load" and info["status"] == SaveManager.SlotStatus.EMPTY:
			b.set_unavailable("Empty")
		elif _mode == "load" and info["status"] == SaveManager.SlotStatus.DAMAGED:
			b.set_unavailable("Can't be read")
		if slot == _armed_slot:
			b.text = "Tap again to overwrite slot %d" % (slot + 1)
			b.variant = ActionButton.Variant.PRIMARY
		_list.add_child(b)
		if first_enabled == null and not b.disabled:
			first_enabled = b
	if first_enabled != null:
		first_enabled.grab_focus.call_deferred()


func _slot_text(slot: int, info: Dictionary) -> String:
	if info["status"] == SaveManager.SlotStatus.OK:
		return "Slot %d   %s" % [slot + 1, info["label"]]
	if info["status"] == SaveManager.SlotStatus.DAMAGED:
		return "Slot %d   Damaged save" % (slot + 1)
	return "Slot %d   Empty" % (slot + 1)


func _on_slot(slot: int) -> void:
	var status: int = SaveManager.read_slot(slot)["status"]
	if _mode == "load":
		if SaveManager.load_from(slot):
			Story.last_location = ""
			Router.go("city", {}, false, true)
		else:
			toast("That save couldn't be read.", Toast.Kind.ERROR)
		return
	# New game: confirm before replacing an existing save.
	if status != SaveManager.SlotStatus.EMPTY and _armed_slot != slot:
		_armed_slot = slot
		_refresh()
		return
	Router.go("new_game", {"slot": slot})
