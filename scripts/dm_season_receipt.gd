extends RefCounted

# Presentation only. Final positions, prizes and payment state belong to
# the published month; never recompute a past prize from today's rules.
const Career = preload("res://scripts/dm_career.gd")
const Profile = preload("res://scripts/dm_profile_view.gd")
const Calendar = preload("res://scripts/career_calendar.gd")

static func cash(amount: int) -> String:
	return "$%d"%amount if amount>=0 else "—"

static func _prize(amount: int,status: String,day: int=0) -> Dictionary:
	var text := cash(amount)
	var note := ""
	var hint := ""
	match status:
		"paid":
			text+=" ✓"
			note="Получено: "+cash(amount)
			hint="Начислено "+Calendar.date_text(day)
		"waiting":
			text+=" …"
			note="Ожидается: "+cash(amount)
			hint="В очереди на выплату"
		"forecast":
			note="Текущий приз: "+cash(amount)
			hint="Приз при сохранении места"
		"unknown":
			note="Приз: "+cash(amount)
			hint="Статус выплаты не сохранился"
		"missing":
			hint="Сумма не сохранилась"
		"zero":
			hint="Приз за место: $0"
	return {"amount":amount,"paid":status=="paid","waiting":status=="waiting","text":text,"hint":hint,"note":note}

static func _status(book: Dictionary,snapshot: Dictionary,key: int,id: String,amount: int,today: int) -> Dictionary:
	if amount<0: return _prize(-1,"missing")
	if amount==0: return _prize(0,"zero")
	var paid: Variant=snapshot.get("paid_days")
	if paid is Dictionary and paid.has(id):
		var day := Career._whole(paid[id])
		if day>=key and day<=today: return _prize(amount,"paid",day)
		return _prize(amount,"unknown")
	var pending := Profile.entry(book,"pending",str(key)+":"+id)
	if pending.get("id")==id and Career._whole(pending.get("month"))==key and Career._whole(pending.get("amount"))==amount:
		return _prize(amount,"waiting")
	return _prize(amount,"unknown")

static func prizes(book: Dictionary,snapshot: Dictionary,key: int,today: int,rows: Array,enabled: bool) -> Dictionary:
	var empty := _prize(-1,"")
	var view := {"fund":"—","hint":"Сезон до введения призовых","pool":[],"entries":{},"empty":empty}
	if not enabled: return view
	var pool: Array=view["pool"]
	var entries: Dictionary=view["entries"]
	if snapshot.is_empty():
		view["fund"]=cash(Career.PRIZE_FUND)
		view["hint"]="%d мест · по итогам месяца"%Career.PRIZES.size()
		for index in Career.PRIZES.size():
			var amount := Career.prize(index+1)
			pool.append(cash(amount))
			if index<rows.size(): entries[str(rows[index]["id"])]=_prize(amount,"forecast")
		return view
	view["fund"]=cash(Career._whole(snapshot.get("fund")))
	var amounts: Variant=snapshot.get("awards")
	var complete := amounts is Dictionary and snapshot.get("rows") is Array
	var credited := 0
	var waiting := 0
	if amounts is Dictionary:
		for id in amounts:
			if not id is String or id.is_empty():
				complete=false
				continue
			var amount := Career._whole(amounts[id])
			var receipt := _status(book,snapshot,key,id,amount,today)
			entries[id]=receipt
			if amount<0: complete=false
			elif receipt["paid"]: credited+=amount
			elif receipt["waiting"]: waiting+=amount
			elif amount>0: complete=false
	for index in Career.PRIZES.size():
		if index>=rows.size():
			pool.append("—")
			continue
		var id := str(rows[index]["id"])
		if not entries.has(id):
			complete=false
			entries[id]=_prize(-1,"missing")
		pool.append(cash(int(entries[id]["amount"])))
	if complete:
		view["hint"]="Выплачено $%d · ожидает $%d"%[credited,waiting] if not rows.is_empty() else "Нет призёров"
	else:
		var pieces := PackedStringArray()
		if credited>0: pieces.append("выплачено $%d"%credited)
		if waiting>0: pieces.append("ожидает $%d"%waiting)
		view["hint"]="Часть данных о выплатах не сохранилась." if pieces.is_empty() else "Известно: "+" · ".join(pieces)
	return view

static func _stat(total: Variant,index: int) -> int:
	if not total is Array or total.size()<=index: return -1
	return Career._whole(total[index])

static func _fraction(title: String,value: int,goal: int) -> String:
	return "%s   %s / %d"%[title,str(value) if value>=0 else "—",goal]

static func qualification(s: Dictionary,key: int,today: int,snapshot: Dictionary,legacy: bool,version: int,ranked: Dictionary,current: bool,banned: bool) -> Dictionary:
	var source := Profile.entry(s,"legacy_career_seasons" if legacy else "career_seasons",str(key))
	var own: Dictionary=source["you"] if source.get("you") is Dictionary else {}
	var frozen := not snapshot.is_empty() and not legacy
	var total: Variant=snapshot.get("own_total") if frozen else own.get("total")
	var days := Career._whole(snapshot.get("own_rank_days") if frozen else own.get("rank_days"))
	# Some archived seasons kept only the player's actual published row.
	# Never fill a legacy month with figures from a different competition.
	if ranked.get("id")=="you":
		if not total is Array or total.size()<3: total=ranked.get("total")
		if days<0: days=Career._whole(ranked.get("rank_days"))
	var minutes := _stat(total,0)
	var kills := _stat(total,1)
	var deaths := _stat(total,2)
	var duels := kills+deaths if kills>=0 and deaths>=0 else -1
	var minute_goal := Career.MIN_RANK_MINUTES if version>=2 else 120
	var duel_goal := Career.MIN_RANK_ENCOUNTERS if version>=2 else 100
	var lines := PackedStringArray(["Квалификация" if current else "Итоги квалификации"])
	var fraction := -1.0
	if current and not source.has("you") and ranked.is_empty():
		lines.append("Пока нет зачётных отрезков. Нужен сервер с 6 и более игроками.")
		fraction=0.0
	else:
		lines.append(_fraction("Минуты",minutes,minute_goal))
		lines.append(_fraction("Контакты",duels,duel_goal))
		if version>=2: lines.append(_fraction("Дни",days,Career.MIN_RANK_DAYS))
		if minutes>=0 and duels>=0 and (version<2 or days>=0):
			fraction=minf(float(minutes)/minute_goal,float(duels)/duel_goal)
			if version>=2: fraction=minf(fraction,float(days)/Career.MIN_RANK_DAYS)
			if not ranked.is_empty(): lines.append("Квалификация пройдена.")
			elif current and not banned and version>=2 and fraction<1.0:
				lines.append(Profile._own_progress(own,today))
		else:
			lines.append("Часть показателей не сохранилась.")
	if current and banned:
		lines.append("Дисквалификация: активный бан")
		fraction=0.0
	return {"text":"\n".join(lines),"progress":fraction}
