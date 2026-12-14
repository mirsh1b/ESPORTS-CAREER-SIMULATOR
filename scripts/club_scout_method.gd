extends RefCounted

# A second, independent question on the same record. All 12 questions are
# calculated in one visit to a candidate, not by walking the archive per club.
# Each club has one of the four primary disciplines and one numbered method.
const METHODS := [
	["Концовки","Сверяю карты с разницей до трёх раундов. При равной игре одна ошибка меняет счёт.","Разбери последние близкие карты. Что удавалось повторять до самой концовки?"],
	["Поражения","Отдельно открываю поражения. В них видно, кто продолжает помогать, когда команда отстаёт.","Сравни свои решения в выигранных и проигранных матчах на одной позиции."],
	["Длинные карты","Проверяю матчи от 24 раундов. Мне важно, как человек выдерживает длинную карту.","В длинных матчах сравни начало и конец игры, особенно решения после смены сторон."],
	["Официальная сцена","Отделяю официальные игры от рейтинговых. В команде у игрока другие обязанности.","Покажи ту же роль в официальных матчах, а не только в одиночном поиске."],
	["Свежая форма","Отдельно проверяю последние десять дней. Не хочу замечать прогресс на месяц позже.","В ближайшей серии выбери одну роль и посмотри, удерживается ли форма."],
	["Дистанция","Сначала убираю последние десять дней. Хочу понять, что было до свежей серии.","Сравни две серии с перерывом. Один удачный вечер мало говорит о форме через месяц."],
	["Сильная оппозиция","Выделяю карты, где средний ELO соперников перед игрой был выше твоего. Не ставлю пропускной балл.","Пересмотри пару матчей против более рейтинговых соперников. Отметь, где пришлось менять привычки."],
	["Прямая роль","Отбираю карты именно на рассматриваемой позиции. Нельзя оценивать капитана по его лучшей игре на другой роли.","Сыграй серию на своей позиции: нас интересует, получается ли выполнять одну задачу регулярно."],
	["Карта за картой","Каждой разной карте даю одинаковый вес. Десять матчей на любимой карте не должны спрятать слабую.","Сравни результаты на разных картах. Проверь, что переносится с любимой карты на остальные."],
	["Победы","Разбираю победы отдельно: что сам игрок дал команде в удачных матчах?","Выбери две победы с разным личным рейтингом и сравни, какие задачи удалось выполнить."],
	["Ответ после поражения","Ищу следующую подтверждённую игру после поражения в том же режиме. Мне интересно, как быстро возвращается форма.","После тяжёлого матча посмотри на следующий в том же режиме: повторяются ли ошибки?"],
	["Нижняя планка","Смотрю, как часто личный рейтинг на карте хотя бы 0,90. Единичный рекорд не скрывает провалы.","Разбери матчи ниже 0,90. Выбери одну повторяющуюся ошибку и проверь следующую серию."]
]
const MAX_SHIFT:=1.8

static func start() -> Dictionary:
	var counts:=PackedInt32Array()
	var totals:=PackedFloat64Array()
	counts.resize(METHODS.size())
	totals.resize(METHODS.size())
	return {"n":counts,"sums":totals,"maps":{},"first":0,"last":0,"after":-1.0}

static func _add(data: Dictionary,k: int,value: float) -> int:
	data["n"][k]+=1
	data["sums"][k]+=value
	return 1<<k

# Rows arrive latest first in each queue. The next older defeat qualifies
# the rating that followed it; never infer a turnaround across queue types.
static func observe(data: Dictionary,day: int,played_day: int,value: float,map_name: String,ours: int,theirs: int,official: bool,opposition: float,own: float) -> int:
	data["first"]=played_day if int(data["first"])==0 else mini(played_day,int(data["first"]))
	data["last"]=maxi(played_day,int(data["last"]))
	# The exact same inclusions also drive the owner's "Фокус" filter.
	# Two exceptions: role is selected per vacancy and recovery refers to
	# the adjacent newer row rather than the defeat itself.
	var mask:=_add(data,1 if ours<theirs else 9,value)
	if absi(ours-theirs)<=3: mask|=_add(data,0,value)
	if ours+theirs>=24: mask|=_add(data,2,value)
	if official: mask|=_add(data,3,value)
	mask|=_add(data,4 if played_day>=day-9 else 5,value)
	if own>0.0 and opposition>own: mask|=_add(data,6,value)
	if not map_name.is_empty():
		mask|=1<<8
		var pair: Array=data["maps"].get(map_name,[0,0.0])
		pair[0]+=1
		pair[1]+=value
		data["maps"][map_name]=pair
	if ours<theirs and float(data["after"])>=0.0: _add(data,10,float(data["after"]))
	data["after"]=value
	return mask|_add(data,11,1.0 if value>=0.90 else 0.0)

static func remember(rows: Array,card: Dictionary,mask: int) -> void:
	card["focus"]=mask
	card["order"]=rows.size()
	if not bool(card["won"]) and not rows.is_empty():
		var newer: Dictionary=rows.back()
		if bool(newer.get("official",false))==bool(card.get("official",false)):
			newer["focus"]=int(newer["focus"])|(1<<10)
	rows.append(card)

static func subset(cards: Array,fit: Dictionary) -> Array:
	var result: Array=[]
	var k:=int(fit.get("method",-1))
	if k<0 or k>=METHODS.size(): return result
	for card in cards:
		if not card is Dictionary or not (card.get("focus") is int or card.get("focus") is float): continue
		var used: bool=card.get("role")==fit.get("role") if k==7 else (int(card["focus"])&(1<<k))!=0
		if used: result.append(card)
	return result

static func finish(data: Dictionary) -> void:
	for pair in data["maps"].values():
		_add(data,8,float(pair[1])/float(pair[0]))
	data.erase("maps")
	data.erase("after")

# Supplement, never override, the shared grade. Small samples and incomplete
# coverage are shrunk toward zero, including an isolated exceptional map.
static func reading(r: Dictionary,role: String,k: int) -> Vector2:
	var data: Dictionary=r["signals"]
	var n:=int(data["n"][k]) if k!=7 else int(r["by_role"].get(role,0))
	var total:=float(data["sums"][k]) if k!=7 else float(r["role_sum"].get(role,0.0))
	return Vector2(n,total/float(n) if n>0 else 0.0)

static func shift(r: Dictionary,role: String,k: int) -> float:
	var sample:=reading(r,role,k)
	if sample.x<1.0: return 0.0
	var quality:=(sample.y-0.60)*4.0 if k==11 else (sample.y-1.0)*5.5
	var confidence:=(sample.x/(sample.x+3.0))*float(r["confidence"])
	return clampf(quality,-MAX_SHIFT,MAX_SHIFT)*confidence

static func describe(k: int,n: int,value: float) -> String:
	if k<0 or k>=METHODS.size(): return ""
	var title:=str(METHODS[k][0])
	if n<1: return title+": подходящих карт пока нет. Эта проверка не повлияла на оценку."
	if k==11: return "%s: рейтинг от 0,90 на %d из %d карт."%[title,roundi(value*n),n]
	if k==8: return "%s: разных карт — %d. Среднее по картам: %.2f."%[title,n,value]
	return "%s: карт — %d, средний рейтинг — %.2f."%[title,n,value]
