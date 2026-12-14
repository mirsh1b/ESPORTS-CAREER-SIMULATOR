extends RefCounted

# Read the completed series, not a historical exit receipt or an uncommitted
# slice. No Form.ensure(), writes to the condition, or bonus consumption.
const Form = preload("res://scripts/player_form.gd")
const Model = preload("res://scripts/faceit_round_model.gd")
const RULE := "9–30 мин DM, из них хотя бы 9 боевых. Усталость ниже 35."
const SERIES := "Сессии, завершённые в один игровой день с перерывом до 90 минут включительно, складываются."
const COMBAT := "Боевая минута засчитывается при двух и более соперниках."

static func _whole(value: Variant) -> int:
	if value is int: return value if value>=0 else -1
	if value is float and is_finite(value) and value>=0 and floorf(value)==value: return int(value)
	return -1

static func _state(c: Dictionary) -> Dictionary:
	var missing := {"line":"Разминка · нет данных","badge":"Нет данных","detail":"Не все условия разминки сохранились.","active":false}
	var condition: Variant=c.get("condition")
	if not condition is Dictionary or Model.WARMUP_POLICY!=3: return missing
	if not condition.has("dm_warmup"):
		return {"line":"Разминка · 9–30 мин DM","badge":"Без бонуса","detail":"Нет учтённой серии разминки.","active":false}
	var record: Variant=condition.get("dm_warmup")
	var calendar: Variant=c.get("calendar")
	if not record is Dictionary or not calendar is Dictionary or _whole(c.get("day"))<1: return missing
	var minute := _whole(calendar.get("minute"))
	var fatigue: Variant=condition.get("fatigue")
	if minute<0 or minute>1440 or not (fatigue is float or fatigue is int): return missing
	if not is_finite(float(fatigue)) or fatigue<0 or fatigue>100: return missing
	var stamp := Form.dm_clock(c)
	var end := _whole(record.get("end"))
	var minutes := _whole(record.get("minutes"))
	var combat := _whole(record.get("combat"))
	if end<0 or end>stamp or minutes<1 or combat<0 or combat>minutes: return missing
	# The game model alone determines the amount. Thresholds below only
	# explain the current policy's zero, never decide eligibility or rewards.
	var value := Model.warmup_bonus(condition,stamp)
	var remaining := maxi(0,Model.WARMUP_WINDOW-(stamp-end))
	var fatigue_text := "< 35" if fatigue<35.0 and fatigue>=34.95 else "%.1f"%float(fatigue)
	var stats := "Серия: %d мин, боевых: %d. Усталость: %s."%[minutes,combat,fatigue_text]
	if value>0.0:
		var amount := "+%.2f"%value if value>=0.005 else "< 0,01"
		return {"line":"Разминка %s · ещё до %d мин"%[amount,remaining],"badge":"Сейчас "+amount,
			"detail":"До конца окна: %d мин. "%remaining+stats,"active":true}
	var reason := ""
	if remaining==0: reason="Окно разминки истекло"
	elif minutes>30: reason="Серия дольше 30 мин"
	elif combat<9: reason="В бою %d из 9 мин"%combat
	elif fatigue>=35.0: reason="Нужна усталость ниже 35"
	else: return missing
	return {"line":"Разминка · "+reason,"badge":"Без бонуса","detail":reason+". "+stats,"active":false}

static func describe(c: Dictionary) -> Dictionary:
	var info := _state(c)
	var dm: Variant=c.get("cybershoke")
	var session: Variant=dm.get("session") if dm is Dictionary else null
	var ongoing: bool=session is Dictionary and not session.is_empty()
	if ongoing:
		var minutes := _whole(session.get("minutes"))
		var current := "Идёт тренировка" if minutes<0 else "Текущая тренировка: %d мин"%minutes
		info["detail"]+=" "+current+". Она ещё не учтена."
		if info["badge"]=="Без бонуса": info["line"]="Разминка · расчёт при выходе"
	var rules := RULE+" "+COMBAT+"\n"+SERIES
	rules+="\nБонус к следующему матчу FACEIT: до +%.2f. Убывает в течение %d мин после выхода."%[Model.WARMUP_MAX,Model.WARMUP_WINDOW]
	info["tip"]=str(info["detail"])+"\n"+rules
	return info
