class_name Items
extends RefCounted
## Prep you bring along (Items), outfits (Gear) and Evidence for the binder.

## Consumable items used from the Bag in Discussions (and coffee in Runs).
const ALL := {
	"resume": {"name": "Printed resume", "price": 2,
		"text": "Hits the current Concern for 15 (double against Not Enough Experience)."},
	"reference_letter": {"name": "Reference letter", "price": 0,
		"text": "Knocks 40% off the current Concern."},
	"gift": {"name": "Small gift", "price": 15,
		"text": "On a date: hits for 20 and calms nerves."},
	"coffee": {"name": "Coffee", "price": 3,
		"text": "Restores 15 Confidence. In a Clock-Out Run, starts you with more Stamina."},
}

## Gear: owned once, equipped one at a time. Small, situational buffs.
const GEAR := {
	"sharp_blazer": {"name": "Sharp Blazer", "price": 80,
		"text": "+5 Confidence in interviews only.", "interview_confidence": 5},
	"comfy_sneakers": {"name": "Comfy Sneakers", "price": 40,
		"text": "Move 10% faster in Clock-Out Runs.", "run_speed": 0.1},
	"lucky_jacket": {"name": "Lucky Jacket", "price": 60,
		"text": "+10 Stamina in Brawls.", "brawl_stamina": 10},
}

## Evidence for Evidence Cases. `how` tells the player where it comes from.
const EVIDENCE := {
	"offer_letter": {"name": "Job offer letter", "how": "Get hired.",
		"text": "Signed offer with your start date and wage."},
	"pay_stub": {"name": "Pay stub", "how": "Get paid for a shift.",
		"text": "Proof of steady work and income."},
	"bank_statement": {"name": "Bank statement", "how": "Print one at the Old Market bank with $1,000 saved.",
		"text": "Shows your savings balance."},
	"home_reference": {"name": "Reference from home", "how": "Ask Mom once your Bond with her is 2.",
		"text": "A letter saying you're tidy, quiet and pay on time."},
	"vehicle_report": {"name": "Vehicle history report", "how": "Buy one for $20 at the car lot.",
		"text": "Lists two past accidents for the blue hatchback."},
	"mechanic_note": {"name": "Mechanic's note", "how": "Ask Marco once your Bond is 3.",
		"text": "Marco says the timing belt is due soon."},
	"online_ad": {"name": "Online ad", "how": "Press the seller about the price.",
		"text": "The same car, listed online for $1,500."},
	"rival_late_notice": {"name": "Late notice", "how": "Press the rival applicant.",
		"text": "A late-rent notice that fell out of Preston's folder."},
	"rival_lease_end": {"name": "Lease end date", "how": "Press the rival applicant.",
		"text": "Preston's current lease runs three more months."},
}


static func item_name(id: String) -> String:
	if ALL.has(id):
		return ALL[id]["name"]
	if GEAR.has(id):
		return GEAR[id]["name"]
	if EVIDENCE.has(id):
		return EVIDENCE[id]["name"]
	var memory := Characters.memory(id)
	if not memory.is_empty():
		return memory["name"]
	return id.capitalize()
