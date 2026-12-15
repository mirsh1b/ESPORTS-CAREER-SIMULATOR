extends RefCounted

const Attributes = preload("res://scripts/player_attributes.gd")
const Dates = preload("res://scripts/career_dates.gd")

# Read-only display model. Never initialize or age a character from a UI draw.
static func years(profile: Dictionary, day: int) -> int:
	if bool(profile.get("is_alias",false)) or str(profile.get("id","")).begins_with("npc_alt_"):
		return -1
	var data: Variant = profile.get("development",{})
	if not data is Dictionary:
		return -1
	var birth: Variant = data.get("birth_day")
	if not (birth is int or birth is float) or not is_finite(float(birth)) or float(birth)<-1000000.0 or float(birth)>day:
		return -1
	return maxi(-1,Attributes.age_on_day(data,day))

static func approximate(profile: Dictionary) -> bool:
	var data: Variant = profile.get("development",{})
	return data is Dictionary and str(data.get("birth_reference_quality","")) in ["ESTIMATED AGE","UNVERIFIED AGE"]

static func caption(profile: Dictionary, day: int, _language: String) -> String:
	var age := years(profile,day)
	if age<0:
		return ""
	var prefix := "≈" if approximate(profile) else ""
	return prefix+Dates.years_text(age)

static func birth_text(profile: Dictionary, day: int) -> String:
	if years(profile,day)<0 or approximate(profile):
		return ""
	return Dates.date_text(int(profile["development"]["birth_day"]))

static func hint(profile: Dictionary, day: int, language: String) -> String:
	var value := caption(profile,day,language)
	if value.is_empty(): return ""
	var detail := "Возраст на текущую игровую дату: "+value
	if approximate(profile):
		return detail+"\n"+"Приблизительный игровой возраст; дата рождения не подтверждена."
	return detail+"\n"+"Дата рождения: "+birth_text(profile,day)

static func append_caption(base: String, profile: Dictionary, day: int, language: String) -> String:
	var value := caption(profile,day,language)
	return base if value.is_empty() else base+" · "+value

static func chip(parent: Control, profile: Dictionary, day: int, language: String, accent: Color, font_size: int = 12) -> Label:
	var value := caption(profile,day,language)
	if value.is_empty(): return null
	var badge := Label.new()
	badge.name="PlayerAgeChip"
	badge.text=value
	badge.tooltip_text=hint(profile,day,language)
	badge.add_theme_font_size_override("font_size",font_size)
	badge.add_theme_color_override("font_color",accent)
	var surface := StyleBoxFlat.new()
	surface.bg_color=Color(accent.r,accent.g,accent.b,0.10)
	surface.border_color=Color(accent.r,accent.g,accent.b,0.35)
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(5)
	surface.content_margin_left=6
	surface.content_margin_right=6
	surface.content_margin_top=2
	surface.content_margin_bottom=2
	badge.add_theme_stylebox_override("normal",surface)
	badge.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	badge.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	badge.mouse_filter=Control.MOUSE_FILTER_PASS
	parent.add_child(badge)
	return badge
