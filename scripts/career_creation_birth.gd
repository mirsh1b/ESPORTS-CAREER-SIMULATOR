extends RefCounted

const Dates = preload("res://scripts/career_dates.gd")
const DEFAULT_DATE := Vector3i(2010,12,1)
const MIN_AGE := 16
const MAX_AGE := 23
# Private creation handoff only. The save keeps the established development.birth_day.
const PENDING_FIELD := "_creation_birth_day"

static func default_date(start_day: int) -> Vector3i:
	if valid_day(Dates.day_from_date(DEFAULT_DATE),start_day):
		return DEFAULT_DATE
	var start := Dates.date(start_day)
	var year := int(start["year"])-MIN_AGE
	var month := int(start["month"])
	return Vector3i(year,month,mini(int(start["day"]),Dates.days_in_month(year,month)))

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
