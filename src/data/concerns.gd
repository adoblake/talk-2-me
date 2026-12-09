class_name Concerns
extends RefCounted
## The other side's team in a Trainer Duel. Each Concern has a mood (which tone
## beats it), a health bar, an attack, the line it opens with, and a hidden Want
## that Read reveals.

const ALL := {
	# Interviews
	"not_enough_experience": {"name": "Not Enough Experience", "mood": "skeptical", "hp": 30, "attack": 6,
		"line": "Your resume is a little thin for this.", "want": "Proof you've done the work before."},
	"culture_fit": {"name": "Culture Fit", "mood": "guarded", "hp": 28, "attack": 5,
		"line": "Would you really fit in with our team?", "want": "Someone warm who'll get along."},
	"salary_ask": {"name": "Salary Ask", "mood": "skeptical", "hp": 32, "attack": 7,
		"line": "That number seems high.", "want": "Hard facts about what you're worth."},
	"availability": {"name": "Availability", "mood": "bored", "hp": 22, "attack": 4,
		"line": "Can you actually do weekends?", "want": "A confident, can-do answer."},
	"team_player": {"name": "Team Player", "mood": "guarded", "hp": 26, "attack": 5,
		"line": "We had a lone wolf last time. It didn't go well.", "want": "A story about helping others."},
	"overqualified": {"name": "Overqualified", "mood": "bored", "hp": 24, "attack": 5,
		"line": "Won't you get bored and leave?", "want": "Energy and a bold reason to stay."},
	"big_picture": {"name": "Big Picture", "mood": "bored", "hp": 36, "attack": 7,
		"line": "Where do you see yourself in five years?", "want": "A bold vision, not a safe answer."},
	"budget_freeze": {"name": "Budget Freeze", "mood": "skeptical", "hp": 40, "attack": 8,
		"line": "There's no money for raises this year.", "want": "Numbers showing what you've earned them."},
	"panel_doubt": {"name": "Panel Doubt", "mood": "guarded", "hp": 38, "attack": 8,
		"line": "The panel isn't sure you're ready.", "want": "Warm reassurance and a steady tone."},
	# Everyday deals
	"price_hike": {"name": "Price Hike", "mood": "skeptical", "hp": 20, "attack": 4,
		"line": "Prices went up. Not my call.", "want": "The receipt from last week."},
	"rent_raise": {"name": "Rent Raise", "mood": "guarded", "hp": 24, "attack": 5,
		"line": "Everyone's raising rent this year.", "want": "Reassurance you're a good tenant."},
	# Dates
	"awkward_silence": {"name": "Awkward Silence", "mood": "bored", "hp": 18, "attack": 3,
		"line": "...", "want": "Say something bold. Anything."},
	"nerves": {"name": "First-Date Nerves", "mood": "guarded", "hp": 18, "attack": 3,
		"line": "I'm not great at this, sorry.", "want": "Warmth. Put them at ease."},
	"phone_check": {"name": "Phone Check", "mood": "bored", "hp": 16, "attack": 3,
		"line": "Sorry, one sec, my group chat...", "want": "Something more fun than the phone."},
	"ex_talk": {"name": "Ex Talk", "mood": "skeptical", "hp": 20, "attack": 4,
		"line": "My ex used to say the same thing.", "want": "A sharp, honest answer."},
	"big_question": {"name": "The Big Question", "mood": "guarded", "hp": 24, "attack": 4,
		"line": "So... what are we doing here?", "want": "Warm honesty about how you feel."},
}


static func get_concern(id: String) -> Dictionary:
	assert(ALL.has(id), "Unknown concern: %s" % id)
	return ALL[id]
