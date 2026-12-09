class_name CaseEngine
extends RefCounted
## Evidence Case rules (car, apartment, making a relationship official). No UI.
## The other side makes statements. Press one for detail ("Excuse Me!!"), or
## Present Evidence that contradicts it ("Let's Try It!!"). Wrong Evidence
## costs Credibility: 5 strikes in all. Break every weak statement to win.

var phases: Array = []          # [{speaker, look, intro, statements: [...]}]
var phase := 0
var index := 0                  # statement in view
var broken := {}                # "phase:index" -> true
var pressed := {}               # "phase:index" -> true
var binder: Array = []          # evidence ids you can present
var credibility := Balance.CREDIBILITY
var reads_left := Balance.CASE_READS
var steady_left := 1
var outcome := ""               # "", "won", "lost"
var hinted := -1                # statement index Read pointed at, this phase
var last := {}
var history: Array[String] = []
var _total_required := 0
var _found := 0


static func from_game(encounter: Dictionary) -> CaseEngine:
	var engine := CaseEngine.new()
	engine.setup(encounter, GameState.evidence, GameState.stat("poise"))
	return engine


func setup(encounter: Dictionary, evidence: Array, poise: int = 0) -> void:
	phases = encounter.get("phases", [])
	binder = evidence.duplicate()
	steady_left = 1 + int(poise >= 10)
	_total_required = 0
	for p: Dictionary in phases:
		for s: Dictionary in p["statements"]:
			if s.has("weak_to"):
				_total_required += 1


# --- Queries -------------------------------------------------------------------

func statements() -> Array:
	return phases[phase]["statements"]


func statement() -> Dictionary:
	return statements()[index]


func speaker() -> String:
	return phases[phase].get("speaker", "")


func is_broken(i: int) -> bool:
	return broken.has(_key(i))


func is_pressed(i: int) -> bool:
	return pressed.has(_key(i))


## 0..100: share of all weak statements you've broken.
func impression() -> int:
	return 0 if _total_required == 0 else roundi(100.0 * _found / _total_required)


## Evidence the case needs that you don't have (shown after a loss as a hint).
func missing_evidence() -> Array:
	var out := []
	for p: Dictionary in phases:
		for s: Dictionary in p["statements"]:
			if s.has("weak_to") and not s.get("reveals", "") == s["weak_to"] and not s["weak_to"] in binder:
				out.append(s["weak_to"])
	return out


# --- Actions -------------------------------------------------------------------

func next_statement(step: int = 1) -> void:
	index = posmod(index + step, statements().size())


func select(i: int) -> void:
	index = clampi(i, 0, statements().size() - 1)


## "Excuse Me!!" Press the current statement for more detail. Free: no strike.
func press() -> String:
	if outcome != "":
		return ""
	var s := statement()
	pressed[_key(index)] = true
	last = {"action": "press"}
	var text: String = s.get("press", "...")
	if s.has("reveals") and not s["reveals"] in binder:
		binder.append(s["reveals"])
		last["revealed"] = s["reveals"]
		text += " (New Evidence: %s)" % Items.item_name(s["reveals"])
	history.append(text)
	return text


## "Let's Try It!!" Present Evidence against the current statement.
func present(evidence_id: String) -> bool:
	if outcome != "" or not evidence_id in binder or is_broken(index):
		return false
	var s := statement()
	last = {"action": "present", "evidence": evidence_id}
	if s.get("weak_to", "") == evidence_id:
		broken[_key(index)] = true
		_found += 1
		last["correct"] = true
		history.append("Contradiction! %s doesn't hold up." % ("That claim"))
		_check_phase()
		return true
	credibility -= 1
	last["correct"] = false
	history.append("That doesn't prove anything here. Credibility %d/%d." % [credibility, Balance.CREDIBILITY])
	if credibility <= 0:
		outcome = "lost"
		history.append("The deal falls through. For now.")
	return false


## Read the room: points at a shaky statement. Limited uses.
func read() -> int:
	if outcome != "" or reads_left <= 0:
		return -1
	reads_left -= 1
	for i in statements().size():
		if statements()[i].has("weak_to") and not is_broken(i):
			hinted = i
			var s: Dictionary = statements()[i]
			var need := "Press it first." if s.has("reveals") and not s["reveals"] in binder else "Check your binder."
			history.append("\"%s\" sounds shaky. %s" % [s["text"], need])
			return i
	return -1


## Steady: win back one Credibility. Once per case (twice with high Poise).
func steady() -> bool:
	if outcome != "" or steady_left <= 0 or credibility >= Balance.CREDIBILITY:
		return false
	steady_left -= 1
	credibility += 1
	history.append("You collect yourself. Credibility %d/%d." % [credibility, Balance.CREDIBILITY])
	return true


func _check_phase() -> void:
	for i in statements().size():
		if statements()[i].has("weak_to") and not is_broken(i):
			return
	if phase + 1 < phases.size():
		phase += 1
		index = 0
		hinted = -1
		last["new_phase"] = true
		history.append(phases[phase].get("intro", "Phase 2!"))
	else:
		outcome = "won"


func _key(i: int) -> String:
	return "%d:%d" % [phase, i]
