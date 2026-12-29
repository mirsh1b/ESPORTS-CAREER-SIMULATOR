extends RefCounted
## One projection for the training and skills tabs. Never stored in the save.

const Attributes = preload("res://scripts/player_attributes.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const DynamicCareer = preload("res://scripts/dynamic_career.gd")

const KINDS := ["AIM", "UTILITY", "MOVEMENT", "GAME SENSE", "CLUTCH", "TEAM PLAY"]
const EPSILON := 0.00001

class Drill:
	var kind: String
	var available := false
	var gain := 0.0
	var units := 0.0
	var deltas: Dictionary = {}
	var remaining_budget := 0.0

class Day:
	var number: int
	var count: int
	var known: bool

var reason: String
var busy: bool
var exhausted: bool
var used: float
var efficiency: float
var remaining_energy: int
var drills: Array[Drill] = []
var week: Array[Day] = []
var week_total := 0
var week_max := 1
var week_partial := false
var last_day := 0
var last_kind := ""


func _init(career: Dictionary, development: Dictionary, activity_pending: bool) -> void:
	var ledger := Attributes.progress_state(development)
	reason = Calendar.reason(career, "TRAINING", false, -1, true)
	busy = activity_pending
	used = float(ledger["used"])
	exhausted = used >= Attributes.DAILY_PRACTICE_LIMIT - EPSILON
	var factor := DynamicCareer.training_factor(career)
	var cal := Calendar.state(career)
	remaining_energy = maxi(0, int(cal["energy"]) - Calendar.TRAIN_ENERGY)
	for kind in KINDS:
		var drill := Drill.new()
		drill.kind = kind
		if ready():
			var estimate := Attributes.preview_training(career, kind, factor)
			drill.units = float(estimate.get("units", 0.0))
			drill.available = drill.units > EPSILON
			if drill.available:
				drill.gain = float(estimate.get("gain", 0.0))
				drill.deltas = estimate.get("attributes", {})
				# The full drill consumes load even when the earned XP is reduced.
				drill.remaining_budget = maxf(0.0, Attributes.DAILY_PRACTICE_LIMIT - used - float(Attributes.SOURCE_UNITS["FOCUS"]))
		drills.append(drill)
	_read_week(cal.get("history", []), int(career.get("day", 1)))
	efficiency = Attributes.practice_efficiency(career,used)


func ready() -> bool:
	return reason.is_empty() and not busy and not exhausted


func _read_week(history: Array, today: int) -> void:
	var counts := {}
	var oldest := today
	for entry in history:
		if not entry is Dictionary: continue
		var number := int(entry.get("day", 0))
		if number < 1 or number > today: continue
		oldest = mini(oldest, number)
		if entry.get("activity", "") != "TRAINING": continue
		if last_day == 0:
			last_day = number
			last_kind = str(entry.get("detail", ""))
		if number >= today - 6:
			counts[number] = int(counts.get(number, 0)) + 1
	for number in range(today - 6, today + 1):
		var day := Day.new()
		day.number = number
		day.count = int(counts.get(number, 0))
		# A full journal can lose the beginning of its oldest day.
		day.known = number >= 1 and (history.size() < 100 or number > oldest)
		week_partial = week_partial or (number >= 1 and not day.known)
		week_total += day.count
		week_max = maxi(week_max, day.count)
		week.append(day)
