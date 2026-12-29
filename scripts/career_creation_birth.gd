extends RefCounted

const Dates = preload("res://scripts/career_dates.gd")
const AgeModel = preload("res://scripts/age_model.gd")
const MIN_AGE := AgeModel.MATURITY_START
const MAX_AGE := 23
# Private creation handoff only. The save keeps the established development.birth_day.
const PENDING_FIELD := "_creation_birth_day"

static func default_date(start_day: int, age: int = MIN_AGE) -> Vector3i:
	var start := Dates.date(start_day)
	var year := int(start["year"])-age
	var month := int(start["month"])
	return Vector3i(year,month,mini(int(start["day"]),Dates.days_in_month(year,month)))

static func player_start_day(profile: Dictionary) -> int:
	var history: Variant = profile.get("world_prehistory")
	var today := maxi(1,int(profile.get("day",1)))
	if history is Dictionary:
		for field in ["end_day","days"]:
			var value: Variant = history.get(field)
			if not (value is int or value is float) or not is_finite(value) or value<1 or value>today or value!=int(value):
				continue
			var start := int(value) if field=="end_day" else Dates.career_start_day(int(value))
			if start<=today: return start
	return 1

# Only the human profile has a career entrance. Old slots used a fixed
# birthday even when the world ran for months before the player arrived.
static func migrate_player(profile: Dictionary, data: Dictionary) -> void:
	if data.has("player_start_day"): return
	var start := player_start_day(profile)
	var today := maxi(1,int(profile.get("day",1)))
	var birth := Dates.day_from_date(default_date(start))
	var born := Dates.date(birth)
	data["player_start_day"]=start
	data["birth_day"]=birth
	data["age_day"]=today
	data["age_exact"]=Dates.exact_years(born,today)
	data["age"]=floori(data["age_exact"])
	if profile.get("career_life") is Dictionary and profile["career_life"].has("birth_day"):
		profile["career_life"]["birth_day"]=birth
	if data.get("training_start_day") is int or data.get("training_start_day") is float:
		data["training_start_day"]=maxi(start,int(data["training_start_day"]))
	var rows: Variant=data.get("history_v1")
	if not rows is Array: return
	for row in rows:
		if not row is Dictionary or not (row.get("day") is int or row.get("day") is float): continue
		var day := int(row["day"])
		if day<start or day>today: continue
		var exact := Dates.exact_years(born,day)
		row["age"]=floori(exact)
		if (row.get("peak_age") is int or row.get("peak_age") is float) and (row.get("potential") is int or row.get("potential") is float):
			row["age_ceiling"]=AgeModel.ceiling({"is_player":true,"age_exact":exact,"peak_age":row["peak_age"],"potential":row["potential"]})

static func resolved_day(value: Variant, start_day: int) -> int:
	var parts: Variant = default_date(start_day) if value==null else value
	if not parts is Vector3i: return Dates.INVALID_DAY
	var day := Dates.day_from_date(parts)
	return day if valid_day(day,start_day) else Dates.INVALID_DAY

static func valid_day(value: Variant, start_day: int) -> bool:
	if not (value is int or value is float) or not is_finite(float(value)):
		return false
	# Check the narrow interval before conversion. JSON may restore a whole day as float.
	if value < start_day-(MAX_AGE+1)*366 or value>=start_day or value!=int(value):
		return false
	var age := Dates.completed_years(Dates.date(int(value)),Dates.date(start_day))
	return age>=MIN_AGE and age<=MAX_AGE
