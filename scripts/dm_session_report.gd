extends RefCounted

# Small per-visit facts. This module never awards anything, touches the live
# roster or queries today's player to reconstruct an old session.
const Clock = preload("res://scripts/dm_session_clock.gd")

static func read(session: Dictionary) -> Dictionary:
	return session["dm_report"] if session.get("dm_report") is Dictionary else {}

static func mark_end(session: Dictionary,confirmed: bool,block: String,target_met: bool,closing: bool,stopped: bool) -> void:
	var facts := read(session)
	var cause := block
	if cause.is_empty():
		if not confirmed: cause = "SERVER"
		elif target_met: cause = "TARGET"
		elif closing: cause = "CLOSE"
		elif stopped: cause = "LEFT"
	facts["end"] = cause
	session["dm_report"] = facts

# Called after the real record writer has settled a valid window. A first result
# in a map/weapon/level group is not an improvement over an existing record.
static func window_result(session: Dictionary,score: Dictionary,level: int,new_group: bool,updated: bool,personal_best: bool) -> void:
	var facts := read(session)
	facts["windows"] = int(facts.get("windows",0))+1
	if updated:
		var field := "new_groups" if new_group else "improved"
		facts[field] = int(facts.get(field,0))+1
	if personal_best: facts["personal_best"] = true
	var best: Dictionary = facts.get("best",{})
	var stronger := best.is_empty() or int(score["k"])>int(best["k"])
	if not stronger: stronger = int(score["k"])==int(best["k"]) and int(score["d"])<int(best["d"])
	if stronger:
		facts["best"] = {"weapon":str(score["weapon"]),"level":level,"k":int(score["k"]),"d":int(score["d"]),"hs":int(score["hs"])}
	session["dm_report"] = facts

static func seal(session: Dictionary,profile: Dictionary,warmup: float,daily_limit: float) -> void:
	var facts := read(session)
	# A restored legacy visit has no final live signal. Never present missing
	# evidence as proof that no window, bonus or training was earned.
	if facts.is_empty(): return
	if session.has("live_visit") and int(session.get("minutes",0))>0:
		facts["practice_minutes"] = int(session.get("combat_minutes",0))
		facts["warmup_after"] = warmup
	var data: Variant = profile.get("development")
	if data is Dictionary and data.get("practice_v2") is Dictionary:
		var ledger: Dictionary = data["practice_v2"]
		if data.has("age_day") and ledger.has_all(["day","used"]) and int(ledger["day"])==int(data["age_day"]):
			facts["practice_left"] = maxf(0.0,daily_limit-float(ledger["used"]))
	session["dm_report"] = facts

static func end_text(session: Dictionary) -> String:
	match str(read(session).get("end","")):
		"SERVER": return "Сервер не подтвердил продолжение"
		"TARGET": return "Достигнут лимит времени"
		"CLOSE": return "Завершение игры"
		"LEFT": return "Выход с сервера"
		"ENERGY": return "Закончилась энергия"
		"FATIGUE": return "Высокая усталость"
		"INJURED": return "Травма"
		"AIM_CUP": return "Забронирован кубок AIM"
		"CLUB": return "Матч клуба"
		"AMATEUR_CUP": return "Матч любительского кубка"
	return "Причина не указана"

static func splits(session: Dictionary) -> Dictionary:
	if not session.get("weapon_stats") is Dictionary: return {}
	var rows := {}
	for weapon in session["weapon_stats"]:
		var row: Variant = session["weapon_stats"][weapon]
		if not row is Dictionary or str(weapon).is_empty(): continue
		if Clock.split_ticks(session,row)<=0 and int(row.get("k",0))==0 and int(row.get("d",0))==0 and int(row.get("minutes",0))==0: continue
		rows[weapon] = row
	return rows

static func loadout_title(session: Dictionary) -> String:
	var keys := splits(session).keys()
	if keys.is_empty(): return "—"
	if keys.size()==1: return str(keys[0])
	return "%d вида"%keys.size() if keys.size()<=4 else "%d видов"%keys.size()

static func practice_text(session: Dictionary) -> String:
	var facts := read(session)
	if not facts.has("end") and not facts.has("practice_minutes"): return ""
	var minutes := int(session.get("minutes",0))
	if minutes<1 and Clock.measured(session)>0:
		return "Счёт сохранён. Для роста навыков нужна полная минута хотя бы с двумя соперниками."
	if not facts.has("practice_minutes"): return ""
	var effective := int(facts["practice_minutes"])
	if effective==0: return "Счёт сохранён. Для роста навыков на сервере нужны ещё хотя бы два игрока в течение целой минуты."
	var text := "С двумя и более соперниками: %d из %d полных мин."%[effective,minutes]
	if facts.has("practice_left"):
		var left := float(facts["practice_left"])
		text += " Дневной лимит к концу сессии исчерпан." if left<=0.00001 else " Остаток лимита: %.2f ед."%left
	return text

static func record_text(session: Dictionary) -> String:
	var facts := read(session)
	if not facts.has("windows"):
		if not facts.has("end"): return "Сведения о рекордах за эту тренировку не сохранились."
		return "Нет зачётного отрезка. Нужны 15 минут подряд с одним оружием и стилем. На сервере должно быть хотя бы 6 игроков, включая тебя."
	var text := "Зачётных отрезков: %d."%int(facts["windows"])
	if bool(facts.get("personal_best",false)): text += " Зафиксирован лучший личный результат на арене."
	var improved := int(facts.get("improved",0))
	var first := int(facts.get("new_groups",0))
	if first>0: text += " Первых результатов: %d."%first
	if improved>0: text += " Улучшено рекордов: %d."%improved
	if first+improved==0: text += " Прежние рекорды не побиты."
	return text
