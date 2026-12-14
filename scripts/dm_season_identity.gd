extends RefCounted

# A season freezes points and combat totals, not a person's FACEIT account
# or employer. Resolve these once per displayed person in the current render.
const Clubs = preload("res://scripts/professional_club_badge.gd")
const Marks = preload("res://scripts/club_marks.gd")
const Contacts = preload("res://scripts/dm_contact_view.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Level = preload("res://scripts/faceit_level_badge.gd")
const MEDAL_PATHS := [
	"res://assets/aim/monthly_medal_gold.svg",
	"res://assets/aim/monthly_medal_silver.svg",
	"res://assets/aim/monthly_medal_bronze.svg"
]
const INKS := [Color("#ffce78"),Color("#cddff4"),Color("#efa57e")]
const NAMES := ["Золото","Серебро","Бронза"]
static var _marks := {}
var _rosters := {}
var _people := {}

# Decoration must never be a compile-time dependency of the leaderboard.
# Defer texture creation until the podium or a ranked row is actually drawn.
static var _medals: Array[Texture2D] = []
static var MEDALS: Array[Texture2D]:
	get:
		if _medals.is_empty():
			for i in range(MEDAL_PATHS.size()):
				_medals.append(_medal(i))
		return _medals

static func _medal(index: int) -> Texture2D:
	var path := str(MEDAL_PATHS[index])
	if ResourceLoader.exists(path,"Texture2D"):
		var texture := ResourceLoader.load(path,"Texture2D") as Texture2D
		if texture != null: return texture
	if FileAccess.file_exists(path):
		var raw := FileAccess.get_file_as_string(path)
		if raw.strip_edges().begins_with("<svg"):
			var source := Image.new()
			if source.load_svg_from_string(raw)==OK and not source.is_empty():
				return ImageTexture.create_from_image(source)
	# Outlined digits remain distinct without colour or an SVG font.
	var digits := ["M25 35L33 29V49M26 49H40","M24 33Q26 26 34 29Q44 32 35 40L24 49H40","M24 30H39L31 38Q42 38 39 46Q34 53 24 48"]
	var ink: Color=INKS[index]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 64 64"><g stroke="#%s" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"><path d="M11 4H24L32 19L40 4H53L40 26H24Z" fill="#314058"/><circle cx="32" cy="39" r="21" fill="#121d2d"/><path d="%s" fill="none"/></g></svg>' % [ink.to_html(false),digits[index]]
	var fallback := Image.new()
	if fallback.load_svg_from_string(svg)!=OK or fallback.is_empty(): return null
	return ImageTexture.create_from_image(fallback)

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

func entry(ui,id: String,actors: Variant=null) -> Dictionary:
	if _people.has(id): return _people[id]
	var c: Dictionary=ui.career
	var person: Dictionary=actors.get(id,{}) if actors is Dictionary else Contacts.profile(c,id)
	if person.is_empty():
		return {"status":"—","club":"","logo":null,"elo":"—","badge":null,"hint":"Профиль недоступен"}
	if _rosters.is_empty(): _rosters=Clubs.ui_context(c,false)
	# The snapshot already resolved the public character. Reuse the same
	# verified club index instead of looking up each replacement slot again.
	var tag := ""
	if id=="you":
		tag=Clubs.current(ui,id,true,_rosters)
	elif not person.has("retired_day") and not bool(person.get("retired",false)):
		tag=str(_rosters["affiliations"].get(id,""))
	var elo := _rating(c,id,person)
	var member := DM.display_status(c,person,DM.stamp(c)) if not person.is_empty() else "—"
	var data := {
		"status":member, "club":Clubs.title(tag), "logo":_club_mark(tag),
		"elo":str(elo) if elo>0 else "—", "badge":Level.texture(elo) if elo>0 else null,
		"hint":("FACEIT сейчас · "+Level.description(elo,true)) if elo>0 else "Нет данных FACEIT"
	}
	_people[id]=data
	return data
