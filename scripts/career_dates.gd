extends RefCounted

# Simulation day IDs stay relative to career start.
const EPOCH := 1796083200 # 2026-12-01, Tuesday
const WEEKDAY_OFFSET := 1 # Monday = 0
const SECONDS_PER_DAY := 86400
const INVALID_DAY := -2147483648
const WORLD_HISTORY_DAYS := [1, 7, 14, 30, 90, 360]
const DEFAULT_WORLD_HISTORY_DAYS := 14

static func date(day: int) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(EPOCH+(day-1)*SECONDS_PER_DAY)

static func career_start_day(history_days: int) -> int:
	# History runs without the player from the beginning of absolute day 1.
	return history_days+1

static func days_in_month(year: int, month: int) -> int:
	if month<1 or month>12: return 0
	if month==2 and year%4==0 and (year%100!=0 or year%400==0): return 29
	var lengths := [31,28,31,30,31,30,31,31,30,31,30,31]
	return lengths[month-1]

static func day_from_date(parts: Vector3i) -> int:
	# Validate before Time's conversion: an impossible date must not roll over.
	if parts.x<1 or parts.x>9999 or parts.z<1 or parts.z>days_in_month(parts.x,parts.y):
		return INVALID_DAY
	var seconds := Time.get_unix_time_from_datetime_dict({
		"year":parts.x,"month":parts.y,"day":parts.z,"hour":0,"minute":0,"second":0
	})
	return 1+roundi(float(seconds-EPOCH)/float(SECONDS_PER_DAY))

static func date_text(day: int) -> String:
	var parts := date(day)
	return "%02d.%02d.%04d" % [parts["day"],parts["month"],parts["year"]]

static func completed_years(birth: Dictionary, today: Dictionary) -> int:
	var years := int(today["year"])-int(birth["year"])
	# With no 29 February this year, the anniversary is 1 March.
	if int(today["month"])*32+int(today["day"]) < int(birth["month"])*32+int(birth["day"]):
		years-=1
	return years

static func _anniversary_day(birth: Dictionary, year: int) -> int:
	var month := int(birth["month"])
	var day := int(birth["day"])
	if month==2 and day==29 and days_in_month(year,2)==28:
		return day_from_date(Vector3i(year,3,1))
	return day_from_date(Vector3i(year,month,day))

# Interpolate between actual birthdays so leap years never shift the growth curve.
static func exact_years(birth: Dictionary, day: int, today: Dictionary = {}) -> float:
	var years := completed_years(birth,date(day) if today.is_empty() else today)
	var year := int(birth["year"])+years
	var last := _anniversary_day(birth,year)
	var next := _anniversary_day(birth,year+1)
	return years+float(day-last)/float(next-last)

static func is_anniversary(birth: Dictionary, today: Dictionary) -> bool:
	if int(today["month"])==int(birth["month"]) and int(today["day"])==int(birth["day"]):
		return true
	return int(birth["month"])==2 and int(birth["day"])==29 and int(today["month"])==3 and int(today["day"])==1 and days_in_month(int(today["year"]),2)==28

static func years_text(age: int) -> String:
	var ending := "лет"
	if age%100<11 or age%100>14:
		if age%10==1: ending="год"
		elif age%10 in [2,3,4]: ending="года"
	return "%d %s" % [age,ending]

static func weekday(day: int) -> int:
	return posmod(day-1+WEEKDAY_OFFSET,7)

static func week(day: int) -> int:
	return floori(float(day-1+WEEKDAY_OFFSET)/7.0)

static func month_bounds(day: int) -> Vector2i:
	var current := date(maxi(1,day))
	var first := maxi(1,day)-int(current["day"])+1
	var year := int(current["year"])
	var month := int(current["month"])
	return Vector2i(first,first+days_in_month(year,month)-1)

static func month_title(day: int, _language: String = "ru") -> String:
	var current := date(day)
	var names := ["Январь","Февраль","Март","Апрель","Май","Июнь","Июль","Август","Сентябрь","Октябрь","Ноябрь","Декабрь"]
	return "%s %d"%[names[int(current["month"])-1],int(current["year"])]
