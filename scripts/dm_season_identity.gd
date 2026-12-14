extends RefCounted

# A season freezes points and combat totals, not a person's FACEIT account
# or employer. Resolve these once per displayed person in the current render.
const Clubs = preload("res://scripts/professional_club_badge.gd")
const Marks = preload("res://scripts/club_marks.gd")
const World = preload("res://scripts/faceit_world.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Level = preload("res://scripts/faceit_level_badge.gd")
const MEDALS := [
	preload("res://assets/aim/monthly_medal_gold.svg"),
	preload("res://assets/aim/monthly_medal_silver.svg"),
	preload("res://assets/aim/monthly_medal_bronze.svg")
]
const INKS := [Color("#ffce78"),Color("#cddff4"),Color("#efa57e")]
const NAMES := ["Золото","Серебро","Бронза"]
static var _marks := {}
var _rosters := {}
var _people := {}

static func _club_mark(tag: String) -> Texture2D:
	# Bounded by the game's mark catalogue. Art.logo's generic shield would
	# otherwise look like a real logo for clubs without supplied artwork.
	if not Marks.MARKS.has(tag): return null
	if not _marks.has(tag): _marks[tag]=Marks.texture(tag)
	return _marks[tag] as Texture2D

static func counter(row: Dictionary,index: int) -> int:
	var totals: Variant=row.get("total")
	if not totals is Array or totals.size()<=index: return -1
	var value: Variant=totals[index]
	if not (value is int or value is float) or not is_finite(float(value)) or float(value)<0 or floor(float(value))!=float(value): return -1
	return int(value)

static func _rating(c: Dictionary,id: String,person: Dictionary) -> int:
	if person.is_empty() or person.has("retired_day") or bool(person.get("retired",false)) or bool(person.get("faceit_no_account",false)): return 0
	if id=="you":
		# The top-level Elo belongs to the active slot, not the DM identity.
		var accounts: Variant=c.get("faceit_accounts")
		if not accounts is Dictionary or not accounts.get("own") is Dictionary: return 0
		var active := str(accounts.get("active",""))
		if active.is_empty() or not accounts["own"].get(active) is Dictionary: return 0
	var elo: Variant=person.get("elo")
	if not (elo is int or elo is float) or not is_finite(float(elo)) or float(elo)<1 or floor(float(elo))!=float(elo): return 0
	return int(elo)

func entry(ui,id: String) -> Dictionary:
	if _people.has(id): return _people[id]
	var c: Dictionary=ui.career
	var person: Dictionary=c if id=="you" else World.profile(c,id)
	if _rosters.is_empty(): _rosters=Clubs.ui_context(c,false)
	# The DM leaderboard ranks physical players, not FACEIT aliases.
	var tag := Clubs.current(ui,id,true,_rosters)
	var elo := _rating(c,id,person)
	var member := DM.display_status(c,person,DM.stamp(c)) if not person.is_empty() else "—"
	var data := {
		"status":member, "club":Clubs.title(tag), "logo":_club_mark(tag),
		"elo":str(elo) if elo>0 else "—", "badge":Level.texture(elo) if elo>0 else null,
		"hint":("FACEIT сейчас · "+Level.description(elo,true)) if elo>0 else "Нет данных FACEIT"
	}
	_people[id]=data
	return data
