extends Node
## Story director. Decides what you can do at each place, runs the first hour,
## starts encounters on the right screen, and applies every win and loss from
## the design doc's Story paths. Losing is never game over: each loss opens a
## recovery route and a retry after a short cooldown.
##
## Screens talk to it through:
##   actions_at(location) -> list of actions to show in the location menu
##   do_action(action)    -> runs it; may return lines to show or start an encounter
##   start_encounter(id), finish_encounter(id, outcome, details)
##   take_pending_lines() -> lines the city shows when it opens

const MODE_SCREENS := {"duel": "duel", "case": "case", "clash": "clash", "brawl": "brawl", "run": "run"}

var pending_lines: Array = []
var last_location := ""   # the door the player last used, so the city reopens there   # [{"who": String, "text": String}] shown by the city


func _ready() -> void:
	GameState.day_ended.connect(_on_day_started)
	GameState.leveled_up.connect(_on_level_up)


# --- New game and the first hour ----------------------------------------------------

func start_new_game(background: String, name_text: String, pronoun_text: String, look: Dictionary) -> void:
	GameState.new_game(background, name_text, pronoun_text, look)
	last_location = ""
	var roommate := background != "hometown_kid"
	pending_lines = [
		{"who": "", "text": "Day 1. Port Halden. Your alarm goes off for the third time."},
		{"who": "Roommate" if roommate else "Mom",
			"text": "Rent's going up, and so is my patience." if not roommate else "Bills are going up. Your share too."},
		{"who": "", "text": "Your phone buzzes. Three goals light up: Land a job. Move out. Find someone."},
		{"who": "Cousin Dee", "text": "Hey! Before you go job hunting, let's practise. Act at your door and pick Practice interview."},
	]
	for goal in ["job", "home", "relationship"]:
		GameState.set_goal(goal, GameState.Goal.IN_PROGRESS)
	GameState.send_message("Cousin Dee", "Practice interview at yours whenever you're ready. Bring your best answers.")


func take_pending_lines() -> Array:
	var lines := pending_lines
	pending_lines = []
	return lines


func _say(who: String, text: String) -> void:
	pending_lines.append({"who": who, "text": text})


## What to do next, per goal. The quest list in the phone shows these; if a
## player can't say what they want to do next, the first hour needs work.
func next_steps() -> Array[String]:
	var s: Array[String] = []
	var gs := GameState
	if not gs.has_flag("tutorial_done"):
		s.append("Practise with Cousin Dee at home.")
	# Job
	if gs.goals["job"] == GameState.Goal.DONE:
		s.append("Job: done! Ask for a promotion once you've worked 8 shifts." if not gs.has_flag("promoted") else "Job: done, and promoted.")
	elif gs.job.is_empty():
		s.append("Job: pick a post at the Old Market job centre and win the interview.")
	elif not gs.job.get("permanent", false):
		s.append("Job: work shifts at %s (%d/5 before the final panel)." % [Encounters.JOBS[gs.job["id"]]["place"], mini(5, int(gs.job.get("shifts", 0)))])
	else:
		s.append("Job: survive your first week as permanent staff (%d/5 shifts)." % int(gs.job.get("week_shifts", 0)))
	# Home
	if gs.goals["home"] == GameState.Goal.DONE:
		s.append("Home: you've moved out.")
	elif not gs.has_flag("viewing_preview"):
		s.append("Home: check the listings and see a place.")
	else:
		var missing := []
		for ev in ["bank_statement", "pay_stub", "home_reference"]:
			if not gs.has_evidence(ev):
				missing.append(Items.EVIDENCE[ev]["name"])
		if missing.is_empty():
			s.append("Home: you have the Evidence. Apply for a listing (first month + deposit needed).")
		else:
			s.append("Home: gather Evidence for a hearing: %s." % ", ".join(missing))
	# Relationship
	if gs.goals["relationship"] == GameState.Goal.DONE:
		s.append("Love: you're official with %s." % Characters.display_name(gs.partner))
	elif _met().is_empty():
		s.append("Love: say yes when a friend invites you out to The Wharf.")
	else:
		s.append("Love: go on dates at the Wharf boardwalk in the evening.")
	if gs.unspent_points > 0 or not gs.pending_move_levels.is_empty():
		s.append("Level up waiting: open Phone > Me.")
	return s


# --- Day flow ---------------------------------------------------------------------

func _on_day_started(new_day: int) -> void:
	var gs := GameState
	if gs.is_rent_day():
		if gs.pay_rent():
			gs.send_message("Bills", "Rent day: paid $%d." % gs.weekly_rent())
		elif gs.lives_with_others():
			gs.send_message("Mom" if gs.background_id == "hometown_kid" else "Roommate",
				"You missed your share this week. Things are getting tense around here.")
		else:
			gs.send_message("Landlord", "Rent is late. That won't look good on your record.")
	if gs.has_flag("first_shift_done") and not gs.has_flag("invite_wharf"):
		gs.set_flag("invite_wharf")
		gs.send_message("Marco", "Boardwalk tonight? Come to The Wharf in the evening. Bring yourself.")
	if gs.has_flag("met_first_date") and not gs.has_flag("listing_sent"):
		gs.set_flag("listing_sent")
		gs.send_message("Listings", "New: Room in a shared flat, Campus Hill, $400/mo. Viewings at the Shared flats.")
	if new_day % 14 == 0:
		gs.set_flag("grocery_due")
		gs.send_message("Corner store", "Price changes this week. Everything's up again.")
	if not gs.home.is_empty() and gs.count("moved_day") > 0 and new_day - gs.count("moved_day") == 28:
		gs.set_flag("renewal_due")
		gs.send_message("Landlord", "Time to talk about your lease renewal. Come find me at home.")
	if gs.partner != "" and gs.count("official_day") > 0 and new_day - gs.count("official_day") == 7 and not gs.has_flag("rival_done"):
		gs.set_flag("rival_due")
		gs.send_message(Characters.display_name(gs.partner), "Someone named Lance keeps texting me. He'll be at the boardwalk tonight...")
	if gs.has_car and gs.count("car_day") > 0 and new_day - gs.count("car_day") == 5 and not gs.has_flag("thief_done"):
		gs.set_flag("thief_due")
		gs.send_message("Neighbour", "Someone's been eyeing your car in Old Market. Might want to check on it tonight.")
	if gs.lives_with_others() and gs.background_id != "hometown_kid" and new_day == 10 and not gs.has_flag("chore_war_done"):
		gs.set_flag("chore_war_due")
		gs.send_message("Roommate", "The dishes are your turn. I'm not discussing this. (We're discussing this.)")
	if gs.is_year_over():
		gs.set_flag("year_over")


func _on_level_up(new_level: int) -> void:
	_say("", "Level %d! You have stat points to spend in Phone > Me." % new_level)
	if new_level in Balance.MOVE_LEVELS:
		_say("", "A new signature Move is ready to choose in Phone > Me.")


# --- Location actions -----------------------------------------------------------------

## Actions at a place: {id, arg, label, detail, time, energy, cash, reason}.
## `reason` non-empty = shown greyed out with that reason (closed, can't afford...).
func actions_at(location: String) -> Array[Dictionary]:
	var gs := GameState
	var out: Array[Dictionary] = []
	var block := gs.block

	if location == gs.home_location() and gs.district == gs.home_district():
		out.append(_act("sleep", "", "Sleep", "End the day. Energy refills.", 0, 0, 0))
		if not gs.has_flag("tutorial_done"):
			out.append(_act("encounter", "tutorial_duel", "Practice interview with Dee", "Trainer Duel tutorial. Can't be lost.", 0, 0, 0))
		if gs.lives_with_others():
			out.append(_act("chores", "", "Help with chores", "Eases household tension.", 1, 1, 0))
		if gs.has_flag("chore_war_due") and not gs.has_flag("chore_war_done"):
			out.append(_act("encounter", "chore_war", "Settle the chore war", "Party Clash.", 1, 1, 0))
		if gs.has_flag("renewal_due"):
			out.append(_act("encounter", "rent_renewal", "Talk about your lease renewal", "Quick Trainer Duel.", 0, 1, 0))
	match location:
		"home":
			if gs.district == "maple_row":
				out.append(_act("hang", "mom", "Talk with Mom", "Bond with Mom.", 1, 0, 0, _hang_reason("mom")))
				if gs.bond("mom") >= 2 and not gs.has_evidence("home_reference"):
					out.append(_act("evidence", "home_reference", "Ask Mom for a reference", "Evidence for landlords.", 0, 0, 0))
				if gs.has_flag("tutorial_done") and gs.home_location() != "home":
					out.append(_act("encounter", "tutorial_duel", "Practise with Dee", "A friendly warm-up.", 1, 1, 0))
		"corner_store":
			out.append(_act("buy", "coffee", "Buy coffee", "+15 Confidence in a Duel; more Stamina in a Run.", 0, 0, 3))
			out.append(_act("buy", "gift", "Buy a small gift", "Helps on dates.", 0, 0, 15))
			if gs.has_flag("grocery_due"):
				out.append(_act("encounter", "grocery_haggle", "Haggle over prices", "Quick Trainer Duel.", 0, 1, 0))
		"bus_stop":
			for d: String in Districts.MVP:
				if d != gs.district:
					out.append(_act("travel", d, "Bus to %s" % Districts.display_name(d), Districts.ALL[d]["tip"], 1, 0, 0))
			for d in ["ironworks", "summit_heights"]:
				out.append(_act("travel", d, "Bus to %s" % Districts.display_name(d), "", 1, 0, 0, "Coming later"))
		"library":
			out.append(_act("train", "course", "Take a course", "+1 Skill. 3 courses teach a new Talent.", 1, 2, 10))
			out.append(_act("buy", "resume", "Print a resume", "An Item for interviews.", 0, 0, 2))
			out.append(_act("hang", "ren", "Study with Ren", "Bond with Ren.", 1, 1, 0, _hang_reason("ren")))
		"quad":
			out.append(_act("train", "run", "Go for a run", "+1 Grit.", 1, 2, 0))
			_add_dateable(out, "kai", 0)
		"job_centre":
			if gs.job.is_empty():
				for job_id: String in Encounters.JOBS.keys():
					var job: Dictionary = Encounters.JOBS[job_id]
					var key := "interview:%s" % job_id
					var reason := "Try again in %d days" % gs.cooldown_days_left(key) if gs.on_cooldown(key) else ""
					out.append(_act("encounter", key, "Interview: %s" % job["name"],
						"%s, $%d a shift. Concerns: %s." % [job["place"], job["wage"], _concern_names(job["concerns"])], 1, 2, 0, reason))
			else:
				out.append(_act("none", "", "You already have a job", "Work shifts at %s." % Encounters.JOBS[gs.job["id"]]["place"], 0, 0, 0, "Hired"))
		"cafe":
			out.append(_act("train", "socialise", "Socialise", "+1 Charm. 3 visits teach a new Talent.", 1, 1, 5))
			out.append(_act("hang", "jules", "Catch up with Jules", "Bond with Jules.", 1, 1, 0, _hang_reason("jules")))
			if gs.bond("jules") >= 2:
				var cd := "jules_letter"
				out.append(_act("perk", "jules_letter", "Ask Jules for a reference letter", "An Item for interviews.", 0, 0, 0,
					"Ask again in %d days" % gs.cooldown_days_left(cd) if gs.on_cooldown(cd) else ""))
			_add_dateable(out, "noor", 2)
		"gym":
			out.append(_act("train", "gym", "Take a gym class", "+1 Brawn; Poise every other class. 3 classes teach a Talent.", 1, 3, 8))
		"bank":
			if not gs.has_evidence("bank_statement"):
				out.append(_act("evidence", "bank_statement", "Print a bank statement", "Evidence of savings.", 0, 0, 0,
					"" if gs.cash >= 1000 else "Save $1,000 first"))
		"clothes_shop":
			for gear_id: String in Items.GEAR.keys():
				var g: Dictionary = Items.GEAR[gear_id]
				if gear_id in gs.gear:
					out.append(_act("equip", gear_id, "Wear the %s" % g["name"], g["text"], 0, 0, 0,
						"Wearing" if gs.outfit == gear_id else ""))
				else:
					out.append(_act("buy_gear", gear_id, "Buy the %s" % g["name"], g["text"], 0, 0, g["price"]))
		"car_lot":
			if not gs.has_car:
				if not gs.has_evidence("vehicle_report"):
					out.append(_act("evidence", "vehicle_report", "Buy a vehicle history report", "Evidence about the car.", 0, 0, 20))
				var reason := ""
				if gs.on_cooldown("car_case"):
					reason = "Dex is busy for %d days" % gs.cooldown_days_left("car_case")
				elif gs.cash < 1500:
					reason = "Save $1,500 first"
				out.append(_act("encounter", "car_case", "Negotiate for the blue hatchback", "Evidence Case.", 1, 2, 0, reason))
				if gs.has_flag("car_case_lost"):
					out.append(_act("buy_car", "", "Just pay Dex's price", "Overpay: $2,000.", 0, 0, 2000))
		"food_stalls":
			out.append(_act("eat", "", "Grab lunch", "+2 Energy.", 0, 0, 6, "" if block <= 2 else "Closed until morning"))
			if gs.day >= 4 and not gs.has_flag("line_cutters_done"):
				out.append(_act("encounter", "line_cutters", "Someone cut the line!", "Party Clash.", 0, 1, 0))
			if gs.has_flag("thief_due"):
				out.append(_act("encounter", "car_thief", "Check on your car", "Brawl.", 0, 1, 0,
					"" if block >= 2 else "Come back in the evening"))
		"stadium":
			var friends := 0
			for f: String in Characters.PARTY_FRIENDS:
				if gs.bond(f) >= 2:
					friends += 1
			var reason := ""
			if friends == 0:
				reason = "Bond 2 with a friend first"
			elif not gs.is_weekend():
				reason = "Games are on weekends"
			elif gs.on_cooldown("stadium_seats"):
				reason = "Next game in %d days" % gs.cooldown_days_left("stadium_seats")
			out.append(_act("encounter", "stadium_seats", "Game night with friends", "Party Clash.", 1, 1, 10, reason))
		"bars":
			out.append(_act("train", "socialise", "Socialise", "+1 Charm.", 1, 1, 8, "" if block >= 2 else "Opens in the evening"))
			if gs.bond("marco") >= 1:
				out.append(_act("hang", "marco", "Drinks with Marco", "Bond with Marco.", 1, 1, 6, _hang_reason("marco", block >= 2)))
			if gs.bond("marco") >= 3 and not gs.has_evidence("mechanic_note"):
				out.append(_act("evidence", "mechanic_note", "Ask Marco to check a car", "Evidence about the car.", 0, 0, 0))
		"park":
			out.append(_act("train", "run", "Go for a run", "+1 Grit.", 1, 2, 0))
		"boardwalk":
			_boardwalk(out)
	# Workplaces
	if not gs.job.is_empty() and location == Encounters.JOBS[gs.job["id"]]["location"]:
		_workplace(out)
	# Listings
	for listing_id: String in Encounters.LISTINGS.keys():
		if _listing_location(listing_id) == location and gs.home.is_empty():
			_listing(out, listing_id)
	if out.is_empty():
		out.append(_act("none", "", "Nothing to do here right now", "", 0, 0, 0, "Try another time"))
	return out


func _act(id: String, arg: String, label: String, detail: String, time: int, energy: int, cash: int, reason: String = "") -> Dictionary:
	var gs := GameState
	var final_reason := reason
	if final_reason == "" and id != "sleep" and id != "none":
		if time > gs.blocks_left():
			final_reason = "Too late today"
		elif energy > gs.energy:
			final_reason = "Not enough Energy"
		elif cash > gs.cash:
			final_reason = "Can't afford ($%d)" % cash
	return {"id": id, "arg": arg, "label": label, "detail": detail, "time": time, "energy": energy,
		"cash": cash, "reason": final_reason}


func _hang_reason(who: String, open: bool = true) -> String:
	if not open:
		return "Evenings only"
	if GameState.on_cooldown("hang_" + who):
		return "Already saw them today"
	if GameState.bond(who) >= 5:
		return "Best friends"
	return ""


func _concern_names(ids: Array) -> String:
	var names := []
	for id: String in ids:
		names.append(Concerns.get_concern(id)["name"])
	return ", ".join(names)


func _met() -> Array:
	var out := []
	for who: String in Characters.DATEABLE:
		if GameState.has_flag("met_" + who):
			out.append(who)
	return out


func _add_dateable(out: Array[Dictionary], who: String, min_block: int) -> void:
	var gs := GameState
	if gs.has_flag("met_" + who) or gs.partner != "":
		return
	if gs.day < 3:
		return
	out.append(_act("meet", who, "Say hi to %s" % Characters.display_name(who), "Someone new.", 0, 0, 0,
		"" if gs.block >= min_block else "Not around right now"))


func _boardwalk(out: Array[Dictionary]) -> void:
	var gs := GameState
	var evening := gs.block >= 2
	if gs.has_flag("invite_wharf") and not gs.has_flag("met_first_date"):
		out.append(_act("story", "wharf_spark", "Meet Marco on the boardwalk", "He's waving you over.", 0, 0, 0,
			"" if evening else "Marco said evening"))
	if gs.has_flag("rival_due"):
		out.append(_act("encounter", "rival_brawl", "Lance is here", "Brawl.", 0, 1, 0, "" if evening else "Come back tonight"))
	if gs.has_flag("trust_broken") and gs.partner != "":
		var key := "trust:%s" % gs.partner
		out.append(_act("encounter", key, "Win back %s's trust" % Characters.display_name(gs.partner), "Evidence Case heart-to-heart.", 1, 1, 0,
			"Give it %d days" % gs.cooldown_days_left(key) if gs.on_cooldown(key) else ""))
	for who in _met():
		var n := int(gs.dates.get(who, 0))
		var who_name := Characters.display_name(who)
		if gs.partner != "" and gs.partner != who:
			continue
		if n < 5:
			var key := "date:%s:%d" % [who, n + 1]
			var reason := ""
			if not evening:
				reason = "Dates are in the evening"
			elif gs.on_cooldown("date:" + who):
				reason = "%s is busy for %d days" % [who_name, gs.cooldown_days_left("date:" + who)]
			out.append(_act("encounter", key, "Date %d with %s" % [n + 1, who_name], "Trainer Duel at %s." % Encounters.DATE_SPOTS[n], 1, 2, 20, reason))
		if gs.partner == "" and n >= 3 and gs.bond(who) >= 3 and not gs.has_flag("dinner_done_" + who):
			var key := "dinner_friends"
			out.append(_act("dinner", who, "Meet %s's friends" % who_name, "Boss: Party Clash, then maybe a Brawl.", 1, 2, 30,
				"Give it %d days" % gs.cooldown_days_left(key) if gs.on_cooldown(key) else ("" if evening else "Dinner is in the evening")))
		if gs.partner == "" and gs.has_flag("dinner_done_" + who):
			var key := "heart:%s" % who
			out.append(_act("encounter", key, "Make it official with %s" % who_name, "Evidence Case heart-to-heart.", 1, 1, 0,
				"Give it %d days" % gs.cooldown_days_left(key) if gs.on_cooldown(key) else ""))


func _workplace(out: Array[Dictionary]) -> void:
	var gs := GameState
	var job_data: Dictionary = Encounters.JOBS[gs.job["id"]]
	var shift_reason := "" if gs.block <= 1 else "Shifts start before the afternoon"
	if gs.has_flag("shift_today"):
		shift_reason = "You already worked today"
	out.append(_act("shift", "day", "Work a shift", "$%d. Ends with a Clock-Out Run." % int(gs.job["wage"]), 2, 3, 0, shift_reason))
	if gs.job["id"] != "office_temp":
		out.append(_act("shift", "night", "Work a night shift", "$%d + night pay." % (int(gs.job["wage"]) + 15), 2, 3, 0,
			"Night shifts start in the evening" if gs.block != 2 else ("You already worked today" if gs.has_flag("shift_today") else "")))
	if gs.bond("marco") >= 2 and not gs.has_flag("shift_today"):
		out.append(_act("perk", "marco_cover", "Ask Marco to cover your shift", "Half pay, no time spent. Once a week.", 0, 0, 0,
			"Again in %d days" % gs.cooldown_days_left("marco_cover") if gs.on_cooldown("marco_cover") else ""))
	if not gs.job.get("permanent", false) and int(gs.job.get("shifts", 0)) >= 5:
		out.append(_act("encounter", "panel_interview", "Final panel interview", "Boss: Trainer Duel, two phases.", 1, 2, 0,
			"Retry in %d days" % gs.cooldown_days_left("panel_interview") if gs.on_cooldown("panel_interview") else ""))
	if gs.goals["job"] == GameState.Goal.DONE and not gs.has_flag("promoted") and int(gs.job.get("shifts", 0)) >= 8:
		var key := "promotion:%s" % gs.job["id"]
		out.append(_act("encounter", key, "Ask for a promotion to %s" % job_data["promo_title"], "Trainer Duel.", 1, 2, 0,
			"Retry in %d days" % gs.cooldown_days_left(key) if gs.on_cooldown(key) else ""))


func _listing(out: Array[Dictionary], listing_id: String) -> void:
	var gs := GameState
	var listing: Dictionary = Encounters.LISTINGS[listing_id]
	var needed := int(listing["rent"]) * 2
	if listing_id == "campus_room" and not gs.has_flag("viewing_preview"):
		out.append(_act("story", "viewing_preview", "See the room ($%d/mo)" % listing["rent"], "Your first viewing.", 1, 1, 0,
			"" if gs.has_flag("listing_sent") else "Not listed yet"))
		return
	var key := "hearing:%s" % listing_id
	var reason := ""
	if gs.on_cooldown(key):
		reason = "Retry in %d days" % gs.cooldown_days_left(key)
	elif gs.cash < needed:
		reason = "Need $%d (first month + deposit)" % needed
	out.append(_act("encounter", key, "Apply: %s ($%d/mo)" % [listing["name"], listing["rent"]],
		"Boss: Evidence Case hearing. Bring your binder.", 1, 2, 0, reason))


func _listing_location(listing_id: String) -> String:
	match listing_id:
		"campus_room", "campus_studio":
			return "shared_flats"
		"wharf_onebed":
			return "apartments"
		"market_loft":
			return "lofts"
	return ""


# --- Doing an action ----------------------------------------------------------------------

## Perform an action from actions_at(). Returns {"lines": Array, "started": bool}.
## "started" means an encounter or another screen took over.
func do_action(action: Dictionary) -> Dictionary:
	var gs := GameState
	var result := {"lines": [], "started": false}
	if action.get("reason", "") != "":
		return result
	var id: String = action["id"]
	var arg: String = action["arg"]
	var cash: int = action["cash"]
	if id == "sleep":
		sleep()
		return result
	if id == "encounter":
		if not gs.try_activity(action["time"], action["energy"]):
			return result
		if cash > 0:
			gs.try_spend(cash)
		start_encounter(arg)
		result["started"] = true
		return result
	if id == "dinner":
		if not gs.try_activity(action["time"], action["energy"]) or not gs.try_spend(cash):
			return result
		gs.set_flag("dinner_with", arg)
		start_encounter("dinner_friends")
		result["started"] = true
		return result
	if id == "shift":
		if not gs.try_activity(action["time"], action["energy"]):
			return result
		gs.set_flag("shift_today")
		Router.go("shift", {"kind": arg}, false, true)
		result["started"] = true
		return result
	if not gs.try_activity(action["time"], action["energy"]):
		return result
	if cash > 0 and not gs.try_spend(cash):
		return result
	var lines: Array = result["lines"]
	match id:
		"travel":
			gs.district = arg
			lines.append({"who": "", "text": "You ride to %s." % Districts.display_name(arg)})
		"chores":
			gs.tension = maxi(0, gs.tension - 1)
			gs.add_xp(5)
			lines.append({"who": "", "text": "Dishes done. The house feels calmer."})
		"hang":
			gs.set_cooldown("hang_" + arg, 1)
			gs.add_bond(arg)
			gs.add_xp(10)
			lines.append({"who": Characters.display_name(arg), "text": _hang_line(arg)})
			lines.append({"who": "", "text": "Bond with %s is now %d." % [Characters.display_name(arg), gs.bond(arg)]})
			_check_bond_perks(arg, lines)
		"evidence":
			gs.add_evidence(arg)
			lines.append({"who": "", "text": "Added to your binder: %s." % Items.EVIDENCE[arg]["name"]})
		"buy":
			gs.add_item(arg)
			lines.append({"who": "", "text": "Bought: %s." % Items.ALL[arg]["name"]})
		"buy_gear":
			gs.add_gear(arg)
			gs.outfit = arg
			lines.append({"who": "", "text": "You're wearing the %s." % Items.GEAR[arg]["name"]})
		"equip":
			gs.outfit = arg
			gs.changed.emit()
			lines.append({"who": "", "text": "You change into the %s." % Items.GEAR[arg]["name"]})
		"buy_car":
			gs.has_car = true
			gs.set_flag("car_day", gs.day)
			gs.add_trophy("First car (paid full price)")
			lines.append({"who": "Dex", "text": "Pleasure doing business! No refunds."})
		"eat":
			gs.gain_energy(2)
			lines.append({"who": "", "text": "Noodles from the stall. +2 Energy."})
		"train":
			_train(arg, lines)
		"perk":
			_perk(arg, lines)
		"meet":
			gs.set_flag("met_" + arg)
			gs.add_bond(arg)
			lines.append({"who": Characters.display_name(arg), "text": _meet_line(arg)})
			lines.append({"who": "", "text": "You swap numbers. Date them at the Wharf boardwalk in the evening."})
		"story":
			_story_beat(arg, lines)
	return result


## Go home and sleep: the day ends and Energy refills.
func sleep() -> void:
	var gs := GameState
	gs.set_flag("shift_today", false)
	gs.district = gs.home_district()
	gs.end_day()
	_say("", "You sleep. Day %d." % gs.day)
	if gs.is_year_over() and gs.has_flag("year_over"):
		Router.go("ending", {}, false, true)


func _train(kind: String, lines: Array) -> void:
	var gs := GameState
	gs.add_xp(10)
	match kind:
		"course":
			gs.add_stat("skill", 1)
			var n := gs.bump("courses")
			lines.append({"who": "", "text": "Course done. +1 Skill."})
			if n == 3:
				_unlock_talent("spreadsheet_pro" if not gs.talents.has("spreadsheet_pro") else "quick_learner", lines)
			elif n == 6:
				_unlock_talent("storyteller", lines)
		"socialise":
			gs.add_stat("charm", 1)
			var n := gs.bump("socials")
			lines.append({"who": "", "text": "Good conversation. +1 Charm."})
			if n == 3:
				_unlock_talent("people_person", lines)
		"gym":
			gs.add_stat("brawn", 1)
			var n := gs.bump("gym")
			if n % 2 == 0:
				gs.add_stat("poise", 1)
				lines.append({"who": "", "text": "Gym class. +1 Brawn, +1 Poise."})
			else:
				lines.append({"who": "", "text": "Gym class. +1 Brawn."})
			if n == 3:
				_unlock_talent("calm_under_fire", lines)
		"run":
			gs.add_stat("grit", 1)
			lines.append({"who": "", "text": "A good run. +1 Grit."})


func _unlock_talent(id: String, lines: Array) -> void:
	if GameState.add_talent(id):
		lines.append({"who": "", "text": "New Talent card: %s! Manage your team in Phone > Talents." % Talents.get_talent(id)["name"]})


func _perk(kind: String, lines: Array) -> void:
	var gs := GameState
	match kind:
		"jules_letter":
			gs.set_cooldown("jules_letter", 7)
			gs.add_item("reference_letter")
			lines.append({"who": "Jules", "text": "Here. I said you're brilliant, which is only a slight exaggeration."})
		"marco_cover":
			gs.set_cooldown("marco_cover", 7)
			gs.set_flag("shift_today")
			gs.earn(int(gs.job["wage"]) / 2)
			lines.append({"who": "Marco", "text": "Go. I've got your shift. You owe me a coffee."})


func _check_bond_perks(who: String, lines: Array) -> void:
	var gs := GameState
	if who == "marco" and gs.bond("marco") >= 3:
		_unlock_talent("fixer", lines)
	if who in Characters.PARTY_FRIENDS and gs.bond(who) == 2:
		lines.append({"who": "", "text": "%s will back you up in Party Clashes now." % Characters.display_name(who)})


func _hang_line(who: String) -> String:
	match who:
		"mom":
			return "You were such a stubborn baby. Good. You'll need it."
		"marco":
			return "Did you see the boss's face in the meeting? Legendary."
		"jules":
			return "Okay, so, the café gossip this week is unreal."
		"ren":
			return "I made a spreadsheet of our study plan. Colour-coded."
	return "Good to see you."


func _meet_line(who: String) -> String:
	match who:
		"ava":
			return "Hi! Marco's told me nothing about you, which is suspicious."
		"kai":
			return "You run too? Nobody runs at this hour. Respect."
		"noor":
			return "Is this seat taken? Everywhere else is full of laptops."
	return "Hi."


func _story_beat(beat: String, lines: Array) -> void:
	var gs := GameState
	match beat:
		"wharf_spark":
			gs.set_flag("met_first_date")
			gs.set_flag("met_ava")
			gs.add_bond("marco")
			gs.add_bond("ava")
			lines.append({"who": "Marco", "text": "Glad you came! This is Ava. She's the reason I know every taco truck in town."})
			lines.append({"who": "Ava", "text": "Hi! Marco's told me nothing about you, which is suspicious."})
			lines.append({"who": "", "text": "You talk until the boardwalk lights come on. You swap numbers."})
			lines.append({"who": "", "text": "Love: ask Ava out here at the boardwalk any evening."})
		"viewing_preview":
			gs.set_flag("viewing_preview")
			lines.append({"who": "Mr. Haldane", "text": "Nice, isn't it? We need 3x the rent in savings."})
			lines.append({"who": "", "text": "You open your binder. It's empty. You have no Evidence to answer that yet."})
			lines.append({"who": "Mr. Haldane", "text": "Come back when you can show me. And a pay stub. And a reference."})
			lines.append({"who": "", "text": "Home: gather a bank statement, a pay stub and a reference, then apply for a hearing."})


# --- Encounters -------------------------------------------------------------------

func start_encounter(id: String) -> void:
	var encounter := Encounters.get_encounter(id)
	assert(not encounter.is_empty(), "Unknown encounter: %s" % id)
	Router.go(MODE_SCREENS[encounter["mode"]], {"encounter": id}, false, true)


## Apply a finished encounter. outcome: "won", "lost" or "ran" (Party Clash).
## details: mode extras (used talents, missing evidence...). Routes onward.
func finish_encounter(id: String, outcome: String, details: Dictionary = {}) -> void:
	var gs := GameState
	var encounter := Encounters.get_encounter(id)
	var won := outcome == "won"
	var mode: String = encounter["mode"]
	var boss: bool = encounter.get("boss", false)
	var discussion := mode in ["duel", "case", "clash"]

	# Shared rewards and soft losses.
	if won:
		gs.add_xp(60 if boss else 30)
		if discussion:
			gs.smooth += 2 if boss else 1
		else:
			gs.tough += 2 if boss else 1
	else:
		gs.add_xp(10)
		if discussion and outcome != "ran":
			gs.lose_energy(Balance.LOSS_ENERGY)
			gs.rep = maxi(0, gs.rep - Balance.LOSS_REP)
	for talent_id: String in details.get("used_talents", {}).keys():
		if gs.train_talent(talent_id, int(details["used_talents"][talent_id])):
			_say("", "%s levelled up to %d!" % [Talents.get_talent(talent_id)["name"], gs.talent_level(talent_id)])

	var next := _apply_story_result(id, won, details)
	gs.changed.emit()
	if next != "":
		start_encounter(next)
	elif not gs.has_flag("ending_seen") and gs.goals_done() == 3:
		gs.set_flag("ending_seen")
		Router.go("ending", {"all_goals": true}, false, true)
	else:
		Router.go("city", {}, false, true)


## Story consequences of an encounter. Returns the id of an encounter that
## follows straight on (a chained boss phase), or "".
func _apply_story_result(id: String, won: bool, details: Dictionary) -> String:
	var gs := GameState
	var parts := id.split(":")
	match parts[0]:
		"tutorial_duel":
			if not gs.has_flag("tutorial_done"):
				gs.set_flag("tutorial_done")
				_say("Cousin Dee", "See? You're a natural. Now take the bus to Old Market and try the job centre.")
				_say("", "Tip: Read reveals what a Concern wants. Match the tone to their mood for x1.5.")
			else:
				_say("Cousin Dee", "Sharp as ever.")
		"interview":
			var job: Dictionary = Encounters.JOBS[parts[1]]
			if won:
				gs.job = {"id": parts[1], "title": job["name"], "wage": job["wage"], "shifts": 0, "permanent": false, "week_shifts": 0}
				gs.add_evidence("offer_letter")
				gs.add_trophy("Hired: %s at %s" % [job["name"], job["place"]])
				_say(job["interviewer"], "You're hired! Start whenever you like. Come by %s in the morning." % job["place"])
				_say("", "Job offer letter added to your binder. Added to your Collection.")
			else:
				gs.set_cooldown(id, 1)
				_say("", "They went with someone else. Try another post, or this one again tomorrow.")
				_say("", "Hint: Read their Concerns and match tones. Bring a printed resume from the library.")
		"panel_interview":
			if won:
				gs.job["permanent"] = true
				gs.job["week_shifts"] = 0
				gs.add_trophy("Permanent position")
				_say("Ms. Okafor", "Welcome aboard, properly this time. Survive your first week and you're one of us.")
			else:
				gs.set_cooldown(id, Balance.RETRY_DAYS)
				_say("", "The panel wants to see more. Keep working, level your Talents, and try again in %d days." % Balance.RETRY_DAYS)
		"promotion":
			if won:
				var job: Dictionary = Encounters.JOBS[parts[1]]
				gs.set_flag("promoted")
				gs.job["title"] = job["promo_title"]
				gs.job["wage"] = int(gs.job["wage"]) + 20
				gs.add_trophy("Promoted to %s" % job["promo_title"])
				_unlock_talent_say("negotiator")
				_say("Your boss", "Fine. You've earned it. Raise and new title.")
			else:
				gs.set_cooldown(id, 14)
				_say("", "Same pay for now. You can ask again in 2 weeks.")
		"grocery_haggle":
			gs.set_flag("grocery_due", false)
			if won:
				_say("Store manager", "Fine, fine. Old prices for regulars.")
			else:
				gs.cash = maxi(0, gs.cash - 20)
				_say("", "Groceries cost you $20 more this week. Less cash for dates and savings.")
		"rent_renewal":
			gs.set_flag("renewal_due", false)
			if won:
				_say("Your landlord", "Alright. Same rent. You're a good tenant.")
			else:
				gs.home["rent"] = int(gs.home["rent"]) + 50
				_say("", "Your rent goes up $50 a month.")
		"date":
			_date_result(parts[1], int(parts[2]), won)
			if won and int(parts[2]) == 2 and not gs.has_flag("hassler_done"):
				gs.set_flag("hassler_done")
				gs.set_flag("hassler_with", parts[1])
				_say("", "On the way back, someone starts hassling %s..." % Characters.display_name(parts[1]))
				return "wharf_hassler"
		"hearing":
			_hearing_result(parts[1], won, details)
		"car_case":
			if won:
				gs.cash -= 1500
				gs.has_car = true
				gs.set_flag("car_day", gs.day)
				gs.add_trophy("First car, at a fair price")
				_say("Dex", "Okay, okay. Fifteen hundred. You drive a hard bargain.")
			else:
				gs.set_cooldown("car_case", Balance.RETRY_DAYS)
				gs.set_flag("car_case_lost")
				_say("", "Dex won't budge. Overpay, or keep taking the bus. Evidence you were missing: %s." % _names(details.get("missing", [])))
		"heart", "trust":
			var who := parts[1]
			if won:
				gs.partner = who
				gs.set_flag("trust_broken", false)
				if parts[0] == "heart":
					gs.set_flag("official_day", gs.day)
					gs.set_goal("relationship", GameState.Goal.DONE)
					gs.add_trophy("Official with %s" % Characters.display_name(who))
					_say(Characters.display_name(who), "Okay. Yes. Let's make it official.")
				else:
					_say(Characters.display_name(who), "Okay. I believe you. We're good.")
			else:
				gs.set_cooldown(id, Balance.RETRY_DAYS)
				_say("", "It didn't land. Think about what they've told you on dates, and try again in %d days." % Balance.RETRY_DAYS)
		"stadium_seats":
			gs.set_cooldown("stadium_seats", 7)
			_party_result(won, "Seats back! The usher even brings popcorn.", "You watch from the aisle. Your friends are annoyed.")
		"line_cutters":
			gs.set_flag("line_cutters_done")
			_party_result(won, "The crew shuffles to the back. The stall owner gives you extra noodles.", "You let it go. Lunch is late.")
		"chore_war":
			gs.set_flag("chore_war_due", false)
			if won:
				gs.set_flag("chore_war_done")
				gs.tension = maxi(0, gs.tension - 2)
				_say("Roommate", "Fine. I'll do the dishes. And the bins. Ugh.")
			else:
				gs.tension += 1
				gs.set_flag("chore_war_done")
				_say("", "You end up doing the dishes. Again. Moving out is looking better every day.")
		"dinner_friends":
			var who: String = str(gs.flag("dinner_with"))
			if won:
				_say("", "The friends are won over. Then the door opens. It's %s's ex." % Characters.display_name(who))
				return "dinner_ex"
			gs.set_cooldown("dinner_friends", Balance.RETRY_DAYS)
			_say("", "Dinner was rough. %s says to give it a few days." % Characters.display_name(who))
		"dinner_ex":
			var who: String = str(gs.flag("dinner_with"))
			if won:
				gs.set_flag("dinner_done_" + who)
				gs.add_bond(who)
				gs.add_trophy("Survived the \"meet my friends\" dinner")
				_say(Characters.display_name(who), "You stood up for me. I think... we should talk. Properly.")
			else:
				gs.set_cooldown("dinner_friends", Balance.RETRY_DAYS)
				_say("", "The ex storms off, and so does the mood. Try the dinner again in a few days.")
		"wharf_hassler":
			var who: String = str(gs.flag("hassler_with"))
			if won:
				gs.add_bond(who)
				_say(Characters.display_name(who), "My hero. Seriously, thank you.")
			else:
				gs.add_bond(who, -1)
				_say("", "The creep wanders off eventually, but %s is shaken." % Characters.display_name(who))
		"car_thief":
			gs.set_flag("thief_due", false)
			gs.set_flag("thief_done")
			if won:
				gs.rep += 1
				_say("", "The thief runs off. Your car stays put. The neighbours cheer. Rep up.")
			else:
				gs.has_car = false
				_say("", "The car is gone. Back to the bus until you can replace it.")
		"rival_brawl":
			gs.set_flag("rival_due", false)
			gs.set_flag("rival_done")
			if won:
				_say("", "Lance backs off for good.")
			else:
				gs.set_flag("trust_broken")
				_say("", "Lance gets in your partner's head. Your relationship is at risk: win back their trust at the boardwalk.")
		"clockout_first", "clockout_run", "clockout_early":
			_run_result(id, won)
	return ""


func _unlock_talent_say(id: String) -> void:
	if GameState.add_talent(id):
		_say("", "New Talent card: %s!" % Talents.get_talent(id)["name"])


func _names(ids: Array) -> String:
	if ids.is_empty():
		return "none"
	var names := []
	for id in ids:
		names.append(Items.item_name(str(id)))
	return ", ".join(names)


func _party_result(won: bool, win_text: String, lose_text: String) -> void:
	_say("", win_text if won else lose_text)
	for f: String in Characters.PARTY_FRIENDS:
		if GameState.bond(f) >= 2:
			GameState.add_bond(f, 1 if won else 0)
	if won:
		_say("", "Bond up with your friends.")


func _date_result(who: String, n: int, won: bool) -> void:
	var gs := GameState
	var who_name := Characters.display_name(who)
	if won:
		gs.dates[who] = n
		gs.add_bond(who)
		var memories: Array = Characters.get_character(who)["memories"]
		if n <= memories.size():
			var memory: Dictionary = memories[n - 1]
			gs.add_evidence(memory["id"])
			_say("", "You learned something: %s. (Saved to your binder.)" % memory["name"])
		_say(who_name, "I had a really good time.")
		if n == 3:
			_say("", "Things are getting serious. With Bond 3, %s might want you to meet their friends." % who_name)
	else:
		gs.set_cooldown("date:" + who, Balance.RETRY_DAYS)
		_say(who_name, "That was... fine. Maybe another time.")


func _hearing_result(listing_id: String, won: bool, details: Dictionary) -> void:
	var gs := GameState
	var listing: Dictionary = Encounters.LISTINGS[listing_id]
	if won:
		var rent := int(listing["rent"])
		gs.cash -= rent * 2
		gs.home = {"listing": listing_id, "location": _listing_location(listing_id), "district": listing["district"], "rent": rent}
		gs.set_flag("moved_day", gs.day)
		gs.set_goal("home", GameState.Goal.DONE)
		gs.add_trophy("Lease signed: %s" % listing["name"])
		_say(Characters.display_name(listing["landlord"]), "Here are your keys. Welcome home.")
		_say("", "You paid $%d (first month + deposit). Your new place is in %s." % [rent * 2, Districts.display_name(listing["district"])])
	else:
		gs.set_cooldown("hearing:" + listing_id, Balance.RETRY_DAYS)
		_say("", "The application falls through for now. Evidence you were missing: %s." % _names(details.get("missing", [])))


func _run_result(id: String, won: bool) -> void:
	var gs := GameState
	var pay := gs.count("pending_pay")
	gs.set_flag("pending_pay", false)
	if pay > 0:
		gs.earn(pay)
	if won:
		gs.gain_energy(3 if id == "clockout_early" else 2)
		_say("", "You made it out! Free evening, bonus Energy.%s" % (" Paid $%d." % pay if pay > 0 else ""))
	else:
		gs.rep += 1
		gs._advance_blocks(1)
		_say("", "Caught. You stay late: less evening, but the boss noticed. +1 Rep.%s" % (" Paid $%d." % pay if pay > 0 else ""))
	_after_shift()


## Called when a shift (and its run) is over: progress, first-shift beats.
func _after_shift() -> void:
	var gs := GameState
	if gs.job.is_empty():
		return
	gs.job["shifts"] = int(gs.job.get("shifts", 0)) + 1
	if gs.job.get("permanent", false):
		gs.job["week_shifts"] = int(gs.job.get("week_shifts", 0)) + 1
		if int(gs.job["week_shifts"]) >= 5 and gs.goals["job"] != GameState.Goal.DONE:
			gs.set_goal("job", GameState.Goal.DONE)
			gs.add_trophy("Landed the job: %s" % gs.job["title"])
			_say("Ms. Okafor", "One week down. You're officially part of the team.")
	if int(gs.job["shifts"]) == 5 and not gs.job.get("permanent", false):
		gs.send_message("Ms. Okafor", "We're hiring permanent staff. Final panel interview at your workplace whenever you're ready.")
	if gs.count("shifts_total") == 0:
		gs.add_evidence("pay_stub")
		gs.add_bond("marco")
		gs.set_flag("first_shift_done")
		_say("Marco", "First day survived! I'm Marco. Stick with me, I know where the good snacks are.")
		_say("", "Pay stub added to your binder.")
	var total := gs.bump("shifts_total")
	if total == 5:
		_unlock_talent_say("hustle")


## Called by the shift screen. score 0..3 = correct orders; leave = "run", "early" or "late".
func finish_shift(kind: String, score: int, leave: String) -> void:
	var gs := GameState
	var wage := int(gs.job.get("wage", 0)) + (15 if kind == "night" else 0)
	var tips := score * 4
	gs.add_xp(15)
	gs.add_stat("skill", 1 if score == 3 else 0)
	if kind == "night":
		_unlock_talent_say("night_owl")
	gs.set_flag("pending_pay", wage + tips)
	if gs.count("shifts_total") == 0:
		start_encounter("clockout_first")
		return
	match leave:
		"run":
			start_encounter("clockout_run")
		"early":
			start_encounter("clockout_early")
		_:
			gs.earn(wage + tips)
			gs.set_flag("pending_pay", false)
			gs.rep += 1
			gs._advance_blocks(1)
			_say("", "You stay late and finish everything. Paid $%d. +1 Rep." % (wage + tips))
			_after_shift()
			Router.go("city", {}, false, true)


## Which ending the year's reputations earn.
func ending_id() -> String:
	var gs := GameState
	var smooth_high := gs.smooth >= Balance.ENDING_SMOOTH
	var tough_high := gs.tough >= Balance.ENDING_TOUGH
	if smooth_high and tough_high:
		return "city_legend"
	if smooth_high:
		return "dealmaker"
	if tough_high:
		return "protector"
	return "late_bloomer"


const ENDINGS := {
	"city_legend": {"name": "City Legend", "text": "Talker and protector both. Port Halden knows your name."},
	"dealmaker": {"name": "Dealmaker", "text": "You talked your way into the life you wanted. Every deal, closed."},
	"protector": {"name": "Protector", "text": "When it mattered, you stepped in. The people you love feel safe."},
	"late_bloomer": {"name": "Late Bloomer", "text": "Not everything landed this year. But next year? Next year is yours."},
}
