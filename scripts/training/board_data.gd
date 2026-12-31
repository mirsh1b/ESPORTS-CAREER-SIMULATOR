extends RefCounted
## Convert the projection to the existing board and analytics data format.

const Forecast = preload("res://scripts/training/forecast.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")

const DRILLS := {
	"AIM": ["Тренировка AIM", "Первый выстрел, контроль спрея и положение прицела"],
	"UTILITY": ["Тренировка гранат", "Дымовые и световые гранаты, контроль карты и командные заготовки."],
	"MOVEMENT": ["Тренировка движения", "Движение, положение прицела и реакция."],
	"GAME SENSE": ["Разбор демо", "Решения, перемещения, размены и игра в клатче."],
	"CLUTCH": ["Тренировка клатчей", "Ретейки, дуэли и решения в концовке раунда."],
	"TEAM PLAY": ["Командная тренировка", "Размены, коммуникация, дистанция и совместная раскидка."],
}


static func build(career: Dictionary, development: Dictionary, busy: bool, selected: String) -> Dictionary:
	var forecast := Forecast.new(career, development, busy)
	var exhausted := InterfaceUI.translate("Daily learning budget exhausted.")
	var status := InterfaceUI.translate(forecast.reason)
	if status.is_empty():
		if forecast.busy:
			status = "Текущая активность ещё не завершена."
		elif forecast.exhausted:
			status = exhausted
		else:
			status = "Тренировка доступна"
	var rows := []
	for drill in forecast.drills:
		var reason := "" if drill.available else (exhausted if forecast.ready() else status)
		rows.append(_row(drill, development["attributes"], forecast.remaining_energy, reason))
	var week := []
	for day in forecast.week:
		week.append({
			"day": day.number, "date": Calendar.date_text(day.number).left(5) if day.number >= 1 else "—",
			"count": day.count, "today": day == forecast.week.back(), "known": day.known,
		})
	var last_session := "Нет записей о тренировках"
	if forecast.last_day > 0:
		var kind := forecast.last_kind
		var title := str(DRILLS[kind][0]) if DRILLS.has(kind) else InterfaceUI.translate(kind)
		last_session = "Последняя: %s · %s" % [title, Calendar.date_text(forecast.last_day)]
	return {
		"embedded": true, "selected_kind": selected, "ready": forecast.ready(), "reason": status,
		"load": ("%.2f / %.1f" % [forecast.used, Attributes.DAILY_PRACTICE_LIMIT]).replace(".",","),
		"load_ratio": clampf(forecast.used / Attributes.DAILY_PRACTICE_LIMIT, 0.0, 1.0),
		"efficiency": ("%.1f%%" % (forecast.efficiency * 100.0)).replace(".",","),
		"duration": "%d мин" % Calendar.TRAIN_MINUTES, "energy_cost": "−%d" % Calendar.TRAIN_ENERGY,
		"drills": rows, "week": week, "week_total": forecast.week_total, "week_max": forecast.week_max,
		"week_partial": forecast.week_partial, "last_session": last_session, "has_previous_session": forecast.last_day>0,
	}


static func _row(drill: Forecast.Drill, attributes: Dictionary, energy: int, reason: String) -> Dictionary:
	var targets := []
	for key in Attributes.FOCUS[drill.kind]:
		targets.append({
			"name": InterfaceUI.translate(str(Attributes.LABELS[key])),
			"current": float(attributes.get(key, 0.0)),
			"delta": float(drill.deltas.get(key, 0.0)) if drill.available else null,
		})
	return {
		"kind": drill.kind, "title": DRILLS[drill.kind][0], "description": DRILLS[drill.kind][1],
		"skill_rows": targets, "attribute_gains": drill.deltas,
		"ovr": "+%.3f" % drill.gain if drill.available else "—",
		"xp": "%.2f" % drill.units if drill.available else "—",
		"after_energy": "%d / 100" % energy if drill.available else "—",
		"after_budget": "%.2f" % drill.remaining_budget if drill.available else "—",
		"available": drill.available, "reason": reason,
	}
