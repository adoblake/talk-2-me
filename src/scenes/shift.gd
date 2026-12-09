extends Screen
## Work a shift: three quick orders (tap the right answer), then choose how to
## leave. The first shift always ends in the Clock-Out Run tutorial.
## A wrong answer costs tips, never the shift: work is a breather between
## the bigger encounters.

const TASKS := {
	"barista": [
		{"ask": "\"Large oat latte, no foam, please.\"", "options": ["Oat latte, no foam", "Oat latte, extra foam", "Regular latte"], "answer": 0},
		{"ask": "\"Something cold, with caramel?\"", "options": ["Hot chocolate", "Iced caramel latte", "Espresso"], "answer": 1},
		{"ask": "\"Just a black coffee. Small.\"", "options": ["Large americano", "Small cappuccino", "Small filter coffee"], "answer": 2},
	],
	"warehouse": [
		{"ask": "Order 14: three boxes to Bay C.", "options": ["Bay C, 3 boxes", "Bay B, 3 boxes", "Bay C, 4 boxes"], "answer": 0},
		{"ask": "This pallet says FRAGILE.", "options": ["Stack it high", "Forklift, slowly", "Throw it on the belt"], "answer": 1},
		{"ask": "Order 21 is urgent: same day.", "options": ["Leave it for tomorrow", "Put it at the back", "Send it to Dispatch now"], "answer": 2},
	],
	"office_temp": [
		{"ask": "Ms. Okafor needs the 3 PM room booked.", "options": ["Book Room 2 at 3 PM", "Book Room 2 at 4 PM", "Email everyone"], "answer": 0},
		{"ask": "The printer's out of toner.", "options": ["Print it again", "Swap the toner", "Hide it"], "answer": 1},
		{"ask": "A client calls for the manager.", "options": ["Hang up", "Say they've left forever", "Take a message"], "answer": 2},
	],
}

var _kind := "day"
var _job := "barista"
var _index := 0
var _score := 0
var _panel: VBoxContainer
var _progress: Label


func setup(p: Dictionary) -> void:
	super(p)
	_kind = str(p.get("kind", "day"))


func build() -> void:
	if not GameState.active:
		GameState.new_game("hometown_kid")
		SaveManager.current_slot = -1
	if not GameState.job.is_empty():
		_job = GameState.job["id"]
	var column := UI.vbox(Tokens.SPACE_3)
	safe.add_child(column)
	var head := UI.hbox(Tokens.SPACE_3)
	var place: String = Encounters.JOBS[_job]["place"]
	var title := UI.label("%s shift at %s" % ["Night" if _kind == "night" else "Day", place], "HeadingLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_progress = UI.label("", "CaptionLabel")
	_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_progress)
	column.add_child(head)
	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel = UI.vbox(Tokens.SPACE_3)
	card.add_child(_panel)
	column.add_child(card)
	_show_task()


func _show_task() -> void:
	for child in _panel.get_children():
		child.queue_free()
	var tasks: Array = TASKS[_job]
	if _index >= tasks.size():
		_show_leave()
		return
	_progress.text = "Task %d of %d · Tips $%d" % [_index + 1, tasks.size(), _score * 4]
	var task: Dictionary = tasks[_index]
	_panel.add_child(UI.label(task["ask"], "", true))
	var row := UI.hbox(Tokens.SPACE_3)
	for i in task["options"].size():
		var b := UI.button(task["options"][i], _answer.bind(i), ActionButton.Variant.SECONDARY, Tokens.TAP_ACTION)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(b)
	_panel.add_child(row)
	(row.get_child(0) as Control).grab_focus.call_deferred()


func _answer(i: int) -> void:
	var task: Dictionary = TASKS[_job][_index]
	if i == int(task["answer"]):
		_score += 1
		toast("Nice! +$4 tips", Toast.Kind.SUCCESS)
	else:
		toast("Not quite. No tip on that one.", Toast.Kind.ERROR)
	_index += 1
	_show_task()


func _show_leave() -> void:
	_progress.text = "%d of 3 right · Tips $%d" % [_score, _score * 4]
	_panel.add_child(UI.label("Shift's nearly over. How do you leave?", "HeadingLabel"))
	var first := GameState.count("shifts_total") == 0
	if first:
		_panel.add_child(UI.label("It's your first day. Everyone's watching the door...", "", true))
	var run := UI.button("Clock out on time (Clock-Out Run)", _leave.bind("run"), ActionButton.Variant.PRIMARY, Tokens.TAP_ACTION)
	_panel.add_child(run)
	var early := UI.button("Sneak out early (harder Run, more Energy back)", _leave.bind("early"), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
	var late := UI.button("Stay late (+1 Rep, lose your evening)", _leave.bind("late"), ActionButton.Variant.SECONDARY, Tokens.TAP_MIN)
	if first:
		early.set_unavailable("Not on day one")
		late.set_unavailable("Not on day one")
	_panel.add_child(early)
	_panel.add_child(late)
	run.grab_focus.call_deferred()


func _leave(how: String) -> void:
	Story.finish_shift(_kind, _score, how)


func on_back() -> bool:
	toast("Finish the shift first.")
	return true
