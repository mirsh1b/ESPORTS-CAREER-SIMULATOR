extends RefCounted

const Accounts=preload("res://scripts/faceit_accounts.gd")

# Rotate across consecutive days and map slots without consuming simulation RNG.
static func variant_index(slot: Dictionary) -> int:
	return posmod(int(slot.day)+int(slot.start)/135+str(slot.rival).hash(),3)

static func lineup(slot: Dictionary,home: bool,failure: Dictionary,count: int) -> String:
	var v:=variant_index(slot)
	var team: String="нас" if home else slot.name
	if failure.is_empty():
		return "У %s в заявке %d из 5 игроков."%[team,count] if count<5 else "У %s в заявке больше пяти игроков."%team
	var nick:=str(failure.nick)
	var reason:=str(failure.reason)
	if failure.id=="you":
		if reason=="травма": return "Из-за травмы ты пока не можешь играть."
		if reason=="слишком высокая усталость": return "Ты слишком устал для прака. Отдохни перед следующей картой."
		if reason=="в запасе": return "Ты в запасе и не входишь в стартовую пятёрку."
		if reason=="неполный состав": return "В нашей команде пока нет полной пятёрки."
		if reason=="состав команды изменился": return "Состав нашей команды изменился после записи на прак."
		match reason:
			"командный матч": return "У тебя в это время командный матч."
			"играет матч FACEIT": return "Ты ещё играешь на FACEIT и не успеваешь к старту прака."
			"играет DM": return "К началу прака ты ещё играешь DM."
			"играет дуэль AIM": return "Твоя дуэль AIM не закончилась к началу прака."
			"спит": return "Ты проспал начало прака."
			"на тренировке","на командной тренировке": return "Твоя тренировка пересекается с праком."
			"больше не в команде": return "Ты больше не играешь за эту команду."
		return "К началу прака ты занят другим делом."
	if nick.is_empty(): nick="Игрок из заявки"
	var lead: String=["Мы не соберёмся впятером.","Нам не хватает игрока на эту карту.","Не получается собрать нашу пятёрку."][v] if home else [
		"У %s не собирается пятёрка.","Соперники из %s не смогут выйти впятером.","У %s не хватает игрока на эту карту."][v]%team
	var explanation:=_player(nick,reason,v)
	return explanation+" "+lead if v==1 else lead+" "+explanation

static func _player(nick: String,reason: String,v: int) -> String:
	match reason:
		"травма": return ["%s травмирован.","%s пропустит карту из-за травмы.","%s пока не может играть из-за травмы."][v]%nick
		"слишком высокая усталость": return ["%s слишком устал, ему нужен отдых.","%s не успел восстановиться к началу прака.","%s пропустит карту из-за усталости."][v]%nick
		"больше не в составе клуба","больше не в составе команды":
			return ["%s больше не в составе.","%s уже не играет за эту команду.","%s выбыл из состава после записи на прак."][v]%nick
		"матч FACEIT","играет матч FACEIT": return ["%s ещё играет матч на FACEIT.","%s не успевает к старту из-за матча на FACEIT.","%s сейчас на FACEIT, матч ещё идёт."][v]%nick
		"DM","играет DM": return ["%s сейчас играет DM.","%s к началу прака ещё на сервере DM.","%s занят на DM."][v]%nick
		"дуэль AIM": return "%s сейчас играет дуэль AIM."%nick
		"очередь FACEIT": return "%s стоит в очереди на FACEIT."%nick
		"выходной": return "У %s выходной."%nick
		"работа или учёба": return "%s занят на работе или учёбе."%nick
		"сон": return "%s ещё спит."%nick
		"срочные дела": return "У %s появились срочные дела."%nick
		"другой турнир": return "%s занят на другом турнире."%nick
		"командный матч": return "У %s в это время матч с командой."%nick
		"другая активность": return "%s занят другим делом."%nick
		"тренировка": return "%s сейчас на тренировке."%nick
		"просмотр больше не действует": return "%s больше не может сыграть на просмотре."%nick
		"нет профиля","профиль не найден": return "Не удалось найти профиль игрока из заявки."
	return "%s %s."%[nick,reason]

static func tournament(c: Dictionary,slot: Dictionary,id: String,event: String) -> String:
	if slot.is_empty(): return "В этот день участник состава %s."%event
	if id=="you": return "В этот день ты %s."%event.replace("играет","играешь")
	var home: bool=id in slot.teams[0].ids
	var nick:=str(Accounts.owner(c,id).get("name",""))
	var who: String="Наш игрок" if home else "Игрок из %s"%slot.name
	if not nick.is_empty(): who="Наш игрок "+nick if home else "%s из %s"%[nick,slot.name]
	return ["%s в этот день %s.","Прак не вписывается в расписание. %s в этот день %s.","%s %s в тот же день."][variant_index(slot)]%[who,event]

static func official(slot: Dictionary,home: bool) -> String:
	var team: String="нас" if home else slot.name
	return ["У %s этот день отведён для официального матча. Прак придётся пропустить.",
		"Из-за официального матча у %s нет возможности сыграть прак в этот день.",
		"Прак совпал с датой официального матча у %s. В такие дни команды не играют праки."][variant_index(slot)]%team

static func missed(slot: Dictionary,busy: bool) -> String:
	var v:=variant_index(slot)
	if busy: return ["К началу прака ты был занят другим делом.","Ты не смог подключиться, потому что ещё был занят.","Пока ты был занят, подошло время прака. Ты пропустил старт."][v]
	return ["Ты не подтвердил участие к началу карты.","К старту прака мы не получили от тебя подтверждения.","Время подтверждения истекло. Ты не подтвердил участие в праке."][v]
