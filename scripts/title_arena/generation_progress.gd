extends RefCounted
## Worker updates may omit counters. Keep the last published values and
## convert history days to minutes only for elapsed-time estimates.

var stage := ""
var done := 0
var total := 0
var rounds := 0
var live_done := 0
var live_total := 0
var live_rounds := 0
var percent := 0.0
var phase := 0
var title := ""


func accept(data: Dictionary) -> bool:
	var next_stage := str(data.get("stage", "population"))
	var next_done := int(data.get("done", done))
	var next_total := int(data.get("total", total))
	var next_rounds := int(data.get("rounds", rounds))
	if next_stage == stage and next_done == done and next_total == total and next_rounds == rounds:
		return false
	stage = next_stage
	done = next_done
	total = next_total
	rounds = next_rounds
	if has_live_history():
		var unit := 1440 if stage == "live_history" else 1
		live_total = total * unit
		live_done = maxi(live_done, done * unit)
		live_rounds = maxi(live_rounds, rounds)
	_update_stage()
	return true


func has_live_history() -> bool:
	return stage in ["live_minutes", "live_history"]


func _update_stage() -> void:
	var fraction := clampf(float(done) / maxf(1.0, total), 0.0, 1.0)
	var progress := 2.0
	phase = 0
	title = "Создание персонажей и рейтингов"
	match stage:
		"accounts":
			progress = 5
			title = "Создание команд и аккаунтов"
		"aim_history":
			progress = 5 + floori(4.0*fraction)
			phase = 1
			title = "Симуляция предыстории AIM HUB"
		"live_history", "live_minutes":
			progress = 10.0 + 78.0 * fraction
			phase = 1
			title = "Симуляция жизни NPC · FACEIT, тренировки, турниры"
		"main_matches", "aliases":
			progress = 10 + floori(78.0 * fraction)
			phase = 1 if stage == "main_matches" else 2
			title = "Симуляция основных матчей FACEIT" if phase == 1 else "Симуляция дополнительных аккаунтов"
		"archive":
			progress = 88.0 + 4.0*fraction
			phase = 2
			title = "Сбор и проверка архива матчей"
		"validate":
			progress = 94
			phase = 3
			title = "Проверка архива и состояния мира"
		"save":
			progress = 96
			phase = 3
			title = "Запись нового сохранения"
		"slot_check":
			return
		"enter":
			phase = 4
			return
		"ready":
			phase = 5
			percent = 100.0
			return
		"failed":
			phase = -1
			title = "Не удалось создать мир"
	percent = maxf(percent, progress)


func counts_text() -> String:
	if stage=="live_minutes":
		var completed_days := floori(float(done)/1440.0)
		var total_days := ceili(float(total)/1440.0)
		var within_day := done%1440
		return "Дни: %d / %d · +%02d:%02d · Раунды: %d" % [completed_days,total_days,floori(float(within_day)/60.0),within_day%60,rounds]
	elif stage in ["aim_history","live_history"]:
		return "Дни: %d / %d    •    Раунды: %d" % [done,total,rounds]
	return "Матчи: %d / %d    •    Раунды: %d" % [done, total, rounds] if total > 0 else "Подготовка данных…"
