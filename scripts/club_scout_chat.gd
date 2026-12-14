extends RefCounted

# A conversation may explain a real decision but never requests one. This
# script does not call market, invitation, party, disclosure or payment APIs.
const Staff = preload("res://scripts/club_scout_staff.gd")
const TOPICS := [
	{"title":"Знакомство","icon":"MESSAGES","rows":[
		{"title":"Представиться","text":"Привет! Можно познакомиться?"},
		{"title":"Работа в клубе","text":"Чем ты занимаешься в клубе?"},
		{"title":"На связи","text":"Когда тебе удобнее писать?"},
		{"title":"Свободное время","text":"Чем увлекаешься вне игры?"},
		{"title":"Подружиться","text":"Давай дружить здесь, в LINK?"},
	]},
	{"title":"Отбор в состав","icon":"LINK_PROFILE","rows":[
		{"title":"Вакансии","text":"Кого вы ищете в состав сейчас?"},
		{"title":"Последний обзор","text":"Как прошёл последний обзор кандидатов?"},
		{"title":"Моя кандидатура","text":"Вы уже оценивали мою игру?"},
		{"title":"Что подтянуть","text":"Что мне стоит подтянуть?"},
		{"title":"Просмотр","text":"Как попасть на просмотр и что дальше?"},
		{"title":"Уровень FACEIT","text":"Насколько важен ELO для клуба?"},
		{"title":"Один хороший матч","text":"Хватит одной удачной карты?"},
		{"title":"Конкуренция","text":"Кто ещё в вашем списке кандидатов?"}
	]},
	{"title":"За пределами работы","icon":"MESSAGES","rows":[
		{"title":"Настроение","text":"Как проходит твой день?"},
		{"title":"Личный взгляд","text":"Что тебе больше всего нравится в работе?"},
		{"title":"Знакомство и отбор","text":"Знакомство может помочь с контрактом?"},
		{"title":"Благодарность","text":"Спасибо за совет, было полезно!"}
	]}
]
const ROLE_NAMES := {"ENTRY":"энтри","AWP":"снайпер","SUPPORT":"саппорт","IGL":"капитан","RIFLER":"рифлер"}

static func _has(value: String,parts: Array) -> bool:
	for phrase in parts:
		if value.contains(str(phrase)): return true
	return false

static func _reply(line: String) -> Dictionary:
	# Legacy LINK recall needs both keys even in the Russian-only UI.
	return {"ru":line,"en":line}

static func needs(c: Dictionary,tag: String) -> String:
	var b: Dictionary=c.get("club_market",{}).get("clubs",{}).get(tag,{})
	if b.is_empty(): return "Сейчас сверяем состав с тренером. Не хочу называть вакансию раньше времени."
	var roles: Dictionary={}
	for d in b.get("roster",[]):
		var role:=str(d.get("role",""))
		roles[role]=int(roles.get(role,0))+1
	var active: Dictionary=c.get("pro_career",{}).get("contract",{})
	if active.get("tag")==tag and int(c.get("day",1))<int(active.get("end",0)):
		var role:=str(active.get("role",c.get("preferred_role","")))
		roles[role]=int(roles.get(role,0))+1
	var gaps:=PackedStringArray()
	var no_backup:=PackedStringArray()
	for role in ROLE_NAMES:
		if int(roles.get(role,0))==0: gaps.append(ROLE_NAMES[role])
		elif int(roles[role])==1: no_backup.append(ROLE_NAMES[role])
	if not gaps.is_empty(): return "Без постоянного исполнителя: %s. Начинаем сравнение с этих ролей, но место никому не обещаем." % ", ".join(gaps)
	if not no_backup.is_empty(): return "Основа укомплектована. Без прямой замены пока: %s. Следим за этими позициями." % ", ".join(no_backup)
	return "Все позиции закрыты. Появится возможность усилиться — вернёмся к списку."

static func activity(c: Dictionary,tag: String) -> String:
	var report: Variant=c.get("club_market",{}).get("clubs",{}).get(tag,{}).get("scout_activity_v1")
	if not report is Dictionary or int(report.get("day",0))<1 or int(report["day"])>int(c.get("day",1)):
		return "Свежего обзора ещё нет. Сначала сверим состав и контракты с тренером."
	var n:=int(report.get("candidates",0))
	if n==0: return "День %d. Сверили состав, но на этом обзоре отдельных кандидатов не сравнивали."%int(report["day"])
	var roles:=PackedStringArray()
	if report.get("roles") is Array:
		for role in report["roles"]:
			if ROLE_NAMES.has(role): roles.append(ROLE_NAMES[role])
	var focus:=" Позиции: %s." % ", ".join(roles) if not roles.is_empty() else ""
	return "День %d. Сравнили кандидатов: %d. Со свежими картами: %d, из них с официальными: %d."%[int(report["day"]),n,int(report.get("with_maps",0)),int(report.get("with_official",0))]+focus

static func _my_review(c: Dictionary,s: Dictionary,tag: String) -> String:
	# Don't associate a private LINK nickname with an undisclosed account,
	# or read someone else's personal decisions from a shared career.
	if s.get("owner_uid")!="link:you": return "Личные оценки обсуждаем только с самим кандидатом."
	var account: Variant=c.get("faceit_accounts",{}).get("own",{}).get("main")
	var access=load("res://scripts/link_faceit_connections.gd")
	if not account is Dictionary or not access.own_public(account) or not access.own_connected(c,"main"):
		return "Не вижу публичной привязки основного FACEIT к этому профилю. Отбор идёт и без неё, просто в личке оценки не обсуждаю."
	var career: Dictionary=c.get("pro_career",{})
	var day:=int(c.get("day",1))
	if career.get("contract",{}).get("tag")==tag: return "Ты уже у нас в клубе. По поводу места в стартовой пятёрке лучше поговорить с тренером."
	for offer in career.get("offers",[]):
		if offer.get("tag")==tag and int(offer.get("expires",0))>day: return "У тебя есть действующее предложение от клуба. Условия и срок ответа смотри в почте."
	var trial: Dictionary=career.get("trial",{})
	if trial.get("tag")==tag and int(trial.get("expires",0))>day and not bool(trial.get("offer",false)):
		return "Уже проводится просмотр. Сыграно карт: %d из 3. Сравним всю серию с тем, что нужно составу."%int(trial.get("games",0))
	for invite in career.get("invitations",[]):
		if invite.get("tag")==tag and int(invite.get("expires",0))>day: return "Приглашение на три карты уже в почте. Это ещё не контракт, решим по результатам."
	var notes: Variant=career.get("club_scout_notes_v1",{})
	var review: Variant=notes.get(tag) if notes is Dictionary else null
	if not review is Dictionary or review.get("scout_id")!=Staff.PREFIX+tag or int(review.get("day",0))<1 or int(review.get("day",0))>day:
		return "Твоей оценки пока нет. Смотрим завершённые матчи и потребности состава, а не количество сообщений в личке."
	if day-int(review["day"])>28: return "Последняя оценка уже устарела. Нужен свежий разбор, не хочу судить по старым картам."
	var total:=int(review.get("samples",0))
	var evidence:="В разборе %d карт, из них официальных: %d."%[total,int(review.get("pro",0))] if total>0 else "Свежих подтверждённых карт пока нет."
	return "День %d. %s %s Приглашение, если оно появится, придёт в почту."%[int(review["day"]),evidence,str(review.get("reason","Пока наблюдаем."))]

static func _friendship(s: Dictionary,p: Dictionary,relation: Dictionary,context: Dictionary,day: int) -> Dictionary:
	if int(relation.get("scout_friend_since",0))>0: return _reply("Так мы уже друзья. Что у тебя нового?")
	if int(relation.get("tension",0))>=25 or int(relation.get("trust",40))<40: return _reply("Давай пока останемся на связи только по работе.")
	# Require genuine read exchanges on different days, not a row of clicks.
	var days: Dictionary={}
	var questions: Dictionary={}
	var thread: Array=s.get("dm_threads",{}).get(p["id"],[])
	for msg in thread:
		if msg.get("source")=="PLAYER" and msg.get("delivery")=="READ":
			questions[int(msg.get("serial",-1))]=str(msg.get("text","")).strip_edges().to_lower()
	var subjects: Dictionary={}
	for msg in thread:
		if msg.get("source")!="DIRECT" or not bool(msg.get("discussion_answer",false)) or not msg.has("reply_to_serial"): continue
		if msg.get("topic") in ["INSULT","APOLOGY","FRIEND"]: continue
		if not bool(msg.get("owner_seen",false)) and int(msg.get("serial",0))>int(s.get("link_seen",{}).get(p["id"],0)): continue
		var raw:=str(questions.get(int(msg["reply_to_serial"]),""))
		if raw.is_empty() or _has(raw,["дружи","друзь","дружб","по блату","заплачу","взятк"]): continue
		var at:=floori(float(msg.get("minute",-1))/1440.0)+1
		if at>0 and at<=day:
			days[at]=true
			subjects[raw]=true
	var needed:=2+int(int(p["style"])==0)
	if days.size()<needed or subjects.size()<2 or int(context.get("encounters",0))<needed:
		return _reply("Я за общение, но мы ещё мало знакомы. Давай сначала узнаем друг друга получше, без спешки.")
	var accepted:=_reply("Давай! Теперь можешь писать и не про работу. Только договоримся: состав и дружбу не смешиваем.")
	accepted["scout_friend"]=true
	return accepted

static func reply(c: Dictionary,s: Dictionary,id: String,raw: String,topic: String,relation: Dictionary,context: Dictionary) -> Dictionary:
	var p:=Staff.person(id)
	if p.is_empty(): return {}
	var text:=raw.strip_edges().to_lower().replace("ё","е")
	var tag:=str(p["tag"])
	var club:=str(p["club"])
	var friend:=int(relation.get("scout_friend_since",0))>0
	var style:=int(p["style"])
	if topic=="INSULT": return _reply("В таком тоне общаться не буду.")
	if topic=="APOLOGY": return _reply("Ладно. Давай спокойно и по делу.")
	if _has(text,["взятк","заплачу","за деньги","по знакомству","за дружбу","знакомство может","по блату","замолви","по дружбе"]):
		return _reply("Нет. У всех кандидатов один отбор. Ни знакомство, ни деньги здесь не помогут.")
	if _has(text,["не будем дружить","не хочу дружить","останемся просто знакомыми","только по работе"]):
		var work_only:=_reply("Хорошо, общаемся по делу.")
		if friend: work_only["scout_friend"]=false
		return work_only
	if _has(text,["не добавляй"]): return _reply("Без проблем.")
	if _has(text,["давай дружить","подружимся","стать друзьями","будем друзьями","можно в друзья","хочешь дружить","дружить будем","можно подружиться","добавь в друзья"]):
		return _friendship(s,p,relation,context,int(c.get("day",1)))
	if _has(text,["чем увлека","вне игры","выходн","вне работы","свободное время","хобби","как отдыха"]): return _reply(str(p["interest"]))
	if _has(text,["когда тебе","в какое время","график","на связи","когда работаешь"]): return _reply("Мой обычный график: %s, с перерывом. Во время разбора могу ответить позже."%Staff.hours(p))
	if _has(text,["чем занят","что делаешь","над чем работаешь"]): return _reply(str(p["work"])+" "+activity(c,tag))
	if _has(text,["как проходит","как дела","как день","настроение"]):
		return _reply(str(["Сверяю серию с прошлой неделей. Одни и те же цифры иногда рассказывают совсем разные истории.",
			"Разбираю варианты состава с тренером. Решаем, где нужна подмена, а где уже хватает конкуренции.",
			"Снова смотрю старые записи. Приятно видеть, как кто-то перестаёт повторять одну и ту же ошибку.",
			"Разбираю турнирные карты. У меня до сих пор открыта запись одного очень длинного финала."][style])+(" А ты как?" if friend else ""))
	if _has(text,["нравится в работе","почему скаут","любишь в работе"]):
		return _reply(str(["Когда цифры помогают заметить человека, которого все списали.","Момент, когда с одним новичком начинают лучше играть сразу четверо.",
			"Когда человек спустя полгода играет то, что раньше казалось ему невозможным.","Видеть знакомое имя на сцене после первой маленькой лиги."][style]))
	if _has(text,["чем ты занима","чем занима","за что отвеча","кто ты","кем работа","твоя работа"]):
		return _reply("Я работаю в %s. %s"%[club,str(p["work"])])
	if _has(text,["обзор кандидатов","последний обзор","сколько кандидатов","сколько игроков","сколько человек","сколько посмотр"]): return _reply(activity(c,tag))
	if _has(text,["кто еще","кого еще","списке кандидатов","фамилии","конкурент","чужие оценки"]):
		return _reply("Имена из рабочего списка и чужие оценки не раскрываю. Могу рассказать, какие роли нам нужны.")
	if _has(text,["кого вы ищете","кого ищете","набор","вакан","какие роли","место в состав","кого не хватает"]): return _reply(needs(c,tag))
	if _has(text,["мою игру","мои результаты","обо мне","мои шансы","моя оценка","меня смотр","мной интерес","подхожу","мои матчи","мне ответ","меня в состав"]): return _reply(_my_review(c,s,tag))
	if _has(text,["спасибо за совет","благодар","выручил"]) or text.begins_with("спасибо"): return _reply("Обращайся. Интересно будет узнать, что у тебя получится.")
	if _has(text,["подтянуть","совет","улучшить","стать лучше","над чем работать"]): return _reply(str(p["tip"]))
	if _has(text,["elo","эло","ело ","рейтинг фейс","уровень фейс"]): return _reply("Рейтинг помогает понять уровень соперников, но сам по себе места не даёт. Учитываем ещё форму, роль и результаты на официальных картах.")
	if _has(text,["одной удачной","одна карта","один матч","одной карты","хайлайт"]): return _reply("Одной удачной карты мало. Чем короче серия, тем осторожнее вывод. Особенно если соперники были слабее.")
	if _has(text,["просмотр","контракт","отбор","как попасть","возьмешь","возьмете","приглаш"]):
		return _reply("Сначала сверяем последние матчи с тем, какая роль нужна клубу. На просмотре три карты. Дальше важны и результат, и конкуренция в составе.")
	if _has(text,["пати","сыграем","катку","фейсит","фэйсит","faceit"]): return _reply("Здесь я по работе. В пати не захожу, но про отбор могу рассказать.")
	if _has(text,["привет","познаком","здравств","добрый","салют","ку!","хай"]):
		return _reply("Привет! Как ты?" if friend else "Привет! Меня зовут %s, я из %s. Хочешь узнать про состав или про сам отбор?"%[str(p["name"]).get_slice(" ",0),club])
	return _reply("Можешь уточнить, ты про состав %s или про свой прогресс?"%club if not friend else "Расскажи поподробнее, а то не совсем ясно.")

static func opener(id: String) -> String:
	var p:=Staff.person(id)
	if p.is_empty(): return ""
	return str(["Как прошли последние игры? Уже видно, где результат стал стабильнее?",
		"Привет! Как тебе твоя нынешняя роль, есть желание что-нибудь поменять?",
		"Давно не общались. Что у тебя сейчас получается лучше, чем месяц назад?",
		"Привет! Удалось посмотреть что-нибудь интересное на турнирах?"][int(p["style"])])
