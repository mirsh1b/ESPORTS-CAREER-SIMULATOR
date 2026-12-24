extends RefCounted

# A conversation may explain a real decision but never requests one. This
# script does not call market, invitation, party, disclosure or payment APIs.
const Staff = preload("res://scripts/club_scout_staff.gd")
const Desk = preload("res://scripts/club_scout_record.gd")
const Vacancy = preload("res://scripts/club_scout_vacancy.gd")
const TOPICS := [
	{"title":"Знакомство","icon":"MESSAGES","rows":[
		{"title":"Представиться","text":"Привет! Можно познакомиться?"},
		{"title":"Работа в клубе","text":"Чем ты занимаешься в клубе?"},
		{"title":"На связи","text":"Когда тебе удобнее писать?"},
		{"title":"Критерии","text":"Что важнее всего при отборе?"},
		{"title":"Подружиться","text":"Давай дружить здесь, в LINK?"},
		{"title":"Знакомство в LINK","text":"Мы давно знакомы?"},
		{"title":"Твой подход","text":"Что проверяешь во вторую очередь?"},
		{"title":"Практика","text":"Что посоветуете для тренировки?"},
	]},
	{"title":"Отбор в состав","icon":"LINK_PROFILE","rows":[
		{"title":"Вакансии","text":"Кого вы ищете в состав сейчас?"},
		{"title":"Причина поиска","text":"Почему клуб ищет усиление именно сейчас?"},
		{"title":"Когда решение","text":"Когда вы снова проверите состав?"},
		{"title":"Что ждут на просмотре","text":"Что именно покажет просмотр на позиции?"},
		{"title":"Последний обзор","text":"Как прошёл последний обзор кандидатов?"},
		{"title":"Недавнее подписание","text":"Кого вы недавно подписали и какие карты смотрели?"},
		{"title":"Моя кандидатура","text":"Вы уже оценивали мою игру?"},
		{"title":"Что подтянуть","text":"Что мне стоит подтянуть?"},
		{"title":"Просмотр","text":"Как попасть на просмотр и что дальше?"},
		{"title":"Уровень FACEIT","text":"Насколько важен ELO для клуба?"},
		{"title":"Один хороший матч","text":"Хватит одной удачной карты?"},
		{"title":"Конкуренция","text":"Кто ещё в вашем списке кандидатов?"}
	]},
	{"title":"Личный разбор","icon":"LINK_PROFILE","rows":[
		{"title":"Моя заявка","text":"Как сейчас обстоят дела с моей заявкой?"},
		{"title":"Моя вакансия","text":"За какое место вы меня рассматривали?"},
		{"title":"Сравнение","text":"Я прошёл в тройку на эту роль?"},
		{"title":"Срок ожидания","text":"Почему вы ждёте ещё карты?"},
		{"title":"Конкретная карта","text":"Какую мою карту ты разбираешь?"},
		{"title":"Две игры для сравнения","text":"Какие две игры мне пересмотреть?"},
		{"title":"Моя позиция","text":"Сколько игр на моей роли ты учитываешь?"},
		{"title":"Оппозиция","text":"Насколько сильные соперники были у меня?"},
		{"title":"Сильная сторона","text":"Что у меня получается лучше всего?"},
		{"title":"Сомнения","text":"Где у тебя сомнения по моей игре?"},
		{"title":"Вторая проверка","text":"Что показала твоя проверка моих игр?"},
		{"title":"Пример по методу","text":"Покажи карту из твоей второй проверки."},
		{"title":"Динамика","text":"Моя оценка изменилась с прошлого раза?"},
		{"title":"После отказа","text":"Когда вы снова рассмотрите меня?"},
		{"title":"Мой просмотр","text":"Что показали три карты моего просмотра?"}
	]},
	{"title":"За пределами работы","icon":"MESSAGES","rows":[
		{"title":"Настроение","text":"Как проходит твой день?"},
		{"title":"Личный взгляд","text":"Что тебе больше всего нравится в работе?"},
		{"title":"Знакомство и отбор","text":"Знакомство может помочь с контрактом?"},
		{"title":"Благодарность","text":"Спасибо за совет, было полезно!"},
		{"title":"Только работа","text":"Давай останемся просто знакомыми."}
	]}
]
const ROLE_NAMES := Vacancy.ROLES

static func _has(value: String,parts: Array) -> bool:
	for phrase in parts:
		if value.contains(str(phrase)): return true
	return false

static func _reply(line: String) -> Dictionary:
	# Legacy LINK recall needs both keys even in the Russian-only UI.
	return {"ru":line,"en":line}

static func needs(c: Dictionary,tag: String,details: bool=false) -> String:
	var b:=Vacancy.club(c,tag)
	var day:=int(c.get("day",1))
	var roster:=Vacancy.seats(c,b,day)
	if roster.is_empty(): return "Сейчас сверяем состав с тренером. Не хочу называть вакансию раньше времени."
	var rows:=Vacancy.plan(c,b,day)
	var options:=Desk.role_names(rows)
	if options.is_empty():
		if not rows.is_empty():
			return "Свободного места на эту роль пока нет. Сначала пересмотрим действующий договор: %s. Это не объявление набора."%ROLE_NAMES[rows[0]["role"]]
		return "Сейчас набор не открыт. По действующим договорам занято мест: %d из %d."%[int(roster["occupied"]),Vacancy.LIMIT]
	var top: Dictionary=rows[0]
	var role:=str(top["role"])
	var line:="Сейчас ищем: %s. "%options
	if int(roster["seats"])==1 and not Desk.role_names(rows,role).is_empty():
		line="Есть одно место. Сравниваем варианты: %s. "%options
	line+="Сначала смотрим позицию «%s». "%ROLE_NAMES[role]+Vacancy.question(top)
	if details:
		if int(top.get("due",0))>day: line+=" Срок договора до %s включительно."%Desk.date(int(top["due"])-1)
		var stage:=Desk.public_round(c,b,top)
		if not stage.is_empty(): line+=" "+stage
	return line

static func expectations(c: Dictionary,tag: String) -> String:
	var tier:=Staff.division(c,tag)
	var approach:="Нас интересуют повторяемые результаты на нужной роли."
	if tier=="T3": approach="Для начала подойдёт серия на нужной роли в FACEIT."
	elif tier=="T2": approach="Кроме игры в рейтинге, смотрим, как ты выдерживаешь официальный матч на той же позиции."
	elif tier=="T1": approach="Здесь особенно важны игры на сцене и повторяемый результат против сильной оппозиции."
	return approach+" На просмотре три карты. Ждём хотя бы две на заявленной позиции, затем проверим состав и бюджет ещё раз."

static func meeting(c: Dictionary,tag: String) -> String:
	var b:=Vacancy.club(c,tag)
	var next:=Desk.next_meeting(c)
	if b.is_empty() or next<=0: return "Пока нет подтверждённой даты следующего обзора. Набор не идёт по расписанию."
	return "Ближайшая плановая проверка состава — %s. Это не срок ответа на личную заявку. Состав и бюджет могли измениться."%Desk.date(next)

static func activity(c: Dictionary,tag: String) -> String:
	var report: Variant=c.get("club_market",{}).get("clubs",{}).get(tag,{}).get("scout_activity_v1")
	if not report is Dictionary or Desk._day(report.get("day"))<1 or int(report["day"])>int(c.get("day",1)):
		return "Свежего обзора ещё нет. Сначала сверим состав и контракты с тренером."
	for key in ["candidates","with_maps","with_official","shortlist"]:
		if report.has(key) and not Desk._number(report[key]): return "Не удаётся подтвердить числа по последнему отбору."
	var n:=int(report.get("candidates",0))
	if n==0: return "%s. Сверили состав, но на этом обзоре отдельных кандидатов не сравнивали."%Desk.date(int(report["day"]))
	var roles:=PackedStringArray()
	if report.get("roles") is Array:
		for role in report["roles"]:
			if ROLE_NAMES.has(role): roles.append(ROLE_NAMES[role])
	var focus:=" Позиции: %s." % ", ".join(roles) if not roles.is_empty() else ""
	var recap:="%s. Сравнили кандидатов: %d. С картами за 56 дней: %d, из них с официальными: %d."%[Desk.date(int(report["day"])),n,int(report.get("with_maps",0)),int(report.get("with_official",0))]
	if report.has("shortlist"): recap+=" В коротком списке: %d."%int(report["shortlist"])
	return recap+focus

static func _signed(c: Dictionary,tag: String) -> String:
	var hired:=Desk.signing(c,tag)
	if hired.is_empty(): return "В обзоре пока нет подтверждённого подписания. Кандидатов до объявления я не называю."
	var name:=Desk.signing_line(hired)
	for card in Desk._list(hired.get("official")).slice(0,3):
		if Desk.card_valid(card): return name+" Например, смотрели эту официальную карту: "+Desk.card_text(card)+"."
	return name+" В разборе не осталось публичных официальных карт на этой позиции. Закрытые матчи не обсуждаю."

static func _my_review(c: Dictionary,s: Dictionary,tag: String,question: String="overview") -> String:
	if s.get("owner_uid")!="link:you": return "Личные оценки обсуждаем только с самим кандидатом."
	var main:=Desk.account(c)
	var p:=Staff.for_club(tag)
	var access=load("res://scripts/link_faceit_connections.gd")
	if not access.own_public(main) or not access.own_connected(c,"main"):
		if question=="advice": return "Без открытой привязки могу дать только общий совет. "+str(p["method_tip"])
		return "Не вижу подтверждённой публичной привязки основного FACEIT к LINK. Личный отчёт доступен тебе в карьере. Для самого отбора открывать профиль не нужно."
	var career: Dictionary=c.get("pro_career",{})
	var fit:=Desk.note(career,tag)
	var day:=int(c.get("day",1))
	var current:=Desk.status(c,tag,fit)
	if fit.is_empty() or int(fit["day"])>day:
		if bool(current["live"]): return str(current["line"])
		if question=="advice": return "Личного разбора пока нет. Общий совет: "+str(p["method_tip"])
		return "У нашего клуба твоей оценки пока нет. Мы смотрим завершённые матчи и потребности состава, а не количество сообщений в личке."
	if not Desk.same_binding(c,fit):
		return "Не могу подтвердить эту оценку для текущей привязки. Свои сохранённые отчёты можно открыть в карьере, в разделе «Прогресс и репутация»."
	var stamp:="Разбор %s. "%Desk.date(int(fit["day"]))
	var stale:=Desk.stale(c,tag,fit)
	if question=="status" or question=="retry":
		if question=="retry" and not bool(current["live"]) and not str(fit.get("stage","")) in Desk.CLOSED:
			return stamp+"Следующий раз сверим результаты с потребностями клуба. Новые карты полезнее повторных просьб. Точной даты приглашения нет."
		return stamp+str(current["line"])
	if not stale.is_empty():
		var last:=str(current["line"])
		var warning:=stale+" " if not last.contains(stale) else ""
		return stamp+warning+last+" По старым картам не буду судить о твоей игре сегодня."
	match question:
		"vacancy":
			var assignment:=Desk.position_line(fit)
			if assignment.is_empty(): return stamp+"В этом разборе потребность клуба ещё не записывали. "+needs(c,tag)
			return stamp+"Роль «%s». "%Desk.role_name(str(fit["role"]))+assignment+" "+str(current["line"])
		"field":
			var comparison:=Desk.comparison(fit)
			if comparison.is_empty(): return stamp+str(current["line"])
			return stamp+comparison+" "+str(current["line"])
		"follow":
			if fit.get("stage")=="FOLLOW": return stamp+str(fit.get("reason",current["line"]))+" "+Desk.role_line(fit)
			return stamp+str(current["line"])+" "+Desk.concern(fit)
		"contrast":
			var exercise:=Desk.contrast(Desk.rows(career,fit),fit)
			if not exercise.is_empty(): return exercise
			return stamp+"Не нашлось двух заметно разных результатов на одной карте и роли в одном режиме. "+str(p["method_tip"])
		"example":
			var examples:=Desk.Method.subset(Desk.rows(career,fit),fit)
			if examples.is_empty(): return stamp+"Нет примеров для проверки «%s». "%str(p["method_title"])+str(p["method_note"])
			return "Вот что вошло в проверку «%s»: %s. %s"%[p["method_title"],Desk.card_text(examples[0]),Desk.method(fit)]
		"card":
			var rows:=Desk.rows(career,fit)
			if rows.is_empty(): return stamp+"Свежих подтверждённых карт тогда не было."
			for row in rows:
				if row is Dictionary and row.get("role")==fit.get("role"): return "Вот пример на твоей позиции: "+Desk.card_text(row)+". Полный список в карьере."
			if rows[0] is Dictionary: return "Из последнего: "+Desk.card_text(rows[0])+". На самой позиции примеров пока нет."
		"role":
			var n:=int(fit.get("on_role",0))
			var text:=Desk.evidence(fit)
			if n>0: text+=" Рейтинг на этой роли — %.2f."%float(fit["role_rating"])
			return text
		"opposition":
			var elo:=int(fit.get("opposition",0))
			if elo<=0: return stamp+"Надёжных данных об уровне соперников на момент игры нет. Их нынешний ELO подставлять не буду."
			return stamp+"Взвешенный уровень соперников по известным составам — %d ELO. Беру рейтинг до матча, официальные встречи весят больше."%elo
		"strong": return stamp+Desk.strength(fit)
		"risk": return stamp+Desk.concern(fit)
		"advice": return stamp+Desk.advice(fit,p)
		"method": return stamp+Desk.method(fit)
		"previous":
			var change:=Desk.previous(fit)
			return change if not change.is_empty() else "На этой позиции и в этом тире у меня нет двух сопоставимых разборов твоей игры."
		"trial":
			if fit.has("trial_rating"):
				var result:="За три карты: %.2f, побед — %d. "%[float(fit["trial_rating"]),int(fit.get("trial_wins",0))]
				var detail:=Desk.trial_line(fit)
				if not detail.is_empty(): result+=detail+" "
				return stamp+result+(str(current["line"]) if current["key"]=="CLOSED" else str(fit.get("reason",current["line"])))
			return str(current["line"]) if current["key"]=="TRIAL" else "Итогов трёх карт в последнем разборе нет."
	if bool(current["live"]): return str(current["line"])+" "+stamp+str(fit.get("reason",""))
	return stamp+str(current["line"])+" "+str(fit.get("reason",""))

# Count confirmed, reciprocal discussions. Punctuation, spam, mere friendship
# requests and undelivered/deferred messages never turn into extra days.
static func rapport(s: Dictionary,p: Dictionary,day: int) -> Dictionary:
	var id:=str(p["id"])
	var relation: Dictionary=s.get("bonds",{}).get(id,{})
	var since:=int(relation.get("scout_friend_since",0))
	var needed:=2+int(int(p["style"])==0 or int(p["method"]) in [3,5])
	var days: Dictionary={}
	var questions: Dictionary={}
	var thread: Array=s.get("dm_threads",{}).get(id,[])
	for msg in thread:
		if not msg is Dictionary or msg.get("source")!="PLAYER" or msg.get("delivery")!="READ": continue
		if msg.get("author_link_uid")!=s.get("owner_uid") or msg.get("recipient_link_uid")!="link:"+id: continue
		if not Desk._number(msg.get("serial")) or int(msg["serial"])<=0: continue
		var text:=str(msg.get("text","")).strip_edges().to_lower().replace("ё","е")
		for ch in [".",",","!","?"," ","…",":","-"]: text=text.replace(ch,"")
		if text.length()>=5: questions[int(msg.get("serial",-1))]=text
	var subjects: Dictionary={}
	for msg in thread:
		if not msg is Dictionary or msg.get("source")!="DIRECT" or not bool(msg.get("discussion_answer",false)) or not msg.has("reply_to_serial"): continue
		if msg.get("topic") in ["INSULT","APOLOGY","FRIEND"]: continue
		if msg.get("author_link_uid")!="link:"+id or msg.get("recipient_link_uid")!=s.get("owner_uid"): continue
		if not Desk._number(msg.get("reply_to_serial")) or not Desk._number(msg.get("minute")): continue
		if not bool(msg.get("owner_seen",false)) and int(msg.get("serial",0))>int(s.get("link_seen",{}).get(id,0)): continue
		var raw:=str(questions.get(int(msg["reply_to_serial"]),""))
		if raw.is_empty() or _has(raw,["дружи","друзь","дружб","поблату","заплачу","взятк","давнознакомы"]): continue
		var at:=floori(float(msg.get("minute",-1))/1440.0)+1
		if at>0 and at<=day:
			days[at]=true
			subjects[raw]=true
	var title:="Знакомство"
	var note:="Дней общения: %d из %d. Разных вопросов: %d из 2."%[mini(needed,days.size()),needed,mini(2,subjects.size())]
	if since>0 and since<=day:
		title="Друзья в LINK"
		note="Дружим с %s. Можем говорить и не о работе."%Desk.date(since)
	elif int(relation.get("tension",0))>=25 or int(relation.get("trust",40))<40:
		title="Только по работе"
		note="Давай пока общаться спокойно, без давления."
	elif days.size()>=needed and subjects.size()>=2:
		title="Хорошо знакомы"
		note="Уже не первый разговор. Можно предложить дружбу, если мы оба прочитали переписку."
	elif not days.is_empty(): title="На связи"
	return {"days":days.size(),"subjects":subjects.size(),"needed":needed,"since":since,"title":title,"note":note}

static func _friendship(s: Dictionary,p: Dictionary,relation: Dictionary,context: Dictionary,day: int) -> Dictionary:
	if int(relation.get("scout_friend_since",0))>0: return _reply("Так мы уже друзья. Что у тебя нового?")
	if int(relation.get("tension",0))>=25 or int(relation.get("trust",40))<40: return _reply("Давай пока останемся на связи только по работе.")
	var progress:=rapport(s,p,day)
	if int(progress["days"])<int(progress["needed"]) or int(progress["subjects"])<2:
		return _reply("Давай сначала познакомимся поближе. Поговорим в разные дни, не только о контракте.")
	if int(context.get("encounters",0))<int(progress["needed"]):
		return _reply("Давай сначала дочитаем переписку, потом вернёмся к этому.")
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
	if _has(text,["давно знакомы","сколько знакомы","давно друзья","давно дружим"]):
		var progress:=rapport(s,p,int(c.get("day",1)))
		if friend: return _reply(str(progress["note"]))
		return _reply("Общались в разные дни: %d. Приятно, что заглядываешь и без повода."%int(progress["days"]) if int(progress["days"])>0 else "Похоже, сейчас как раз знакомимся. Я из %s. Чем ты увлекаешься?"%club)
	if _has(text,["проверяешь во вторую","твой подход","твоя методика","твой метод","что еще проверяешь"]): return _reply(str(p["method_note"]))
	if _has(text,["что важнее всего при отборе"]): return _reply(str(p["work"]))
	if _has(text,["что посоветуете для тренировки"]): return _reply(str(p["tip"]))
	if _has(text,["еще о своем хобби","еще о хобби","еще про хобби","как там твое хобби"]):
		return _reply("Здесь обсуждаем отбор в команду. Можем разобрать твои последние карты.")
	if _has(text,["за какое место","моя вакансия","на какую роль меня","куда меня рассматрив"]): return _reply(_my_review(c,s,tag,"vacancy"))
	if _has(text,["в тройку","я в списке","мое место в списке","меня сравнивали"]): return _reply(_my_review(c,s,tag,"field"))
	if _has(text,["ждете еще карты","ждете еще матч","почему ждем","почему ждете"]): return _reply(_my_review(c,s,tag,"follow"))
	if _has(text,["снова проверите состав","пересмотр состава","следующий обзор","когда решит клуб"]): return _reply(meeting(c,tag))
	if _has(text,["ищет усиление","почему ищете","причина поиска","почему у вас набор"]): return _reply(needs(c,tag,true))
	if _has(text,["покажет просмотр","ожидаете на просмотре","требования к просмотру","что ждете на просмотре"]): return _reply(expectations(c,tag))
	if _has(text,["недавно подписали","кого подписали","новое подписание","последнее подписание","кого взяли в состав"]): return _reply(_signed(c,tag))
	if _has(text,["моей заявк","мой статус","что с заявкой","ждать приглашения"]): return _reply(_my_review(c,s,tag,"status"))
	if _has(text,["какие две игры","какие две карты","пару карт","пересмотреть","что сравнить"]): return _reply(_my_review(c,s,tag,"contrast"))
	if _has(text,["какую мою карту","какие мои карты","какие карты смотр","приведи пример карты","какую карту разбира"]): return _reply(_my_review(c,s,tag,"card"))
	if _has(text,["на моей роли","на моей позиции","на мою позицию","моей роли","сколько моих карт"]): return _reply(_my_review(c,s,tag,"role"))
	if _has(text,["сильные соперники","мои соперники","уровень моих соперников","с кем я играл"]): return _reply(_my_review(c,s,tag,"opposition"))
	if _has(text,["у меня получается","моя сильная","мои сильные","в чем я хорош","что я делаю хорошо"]): return _reply(_my_review(c,s,tag,"strong"))
	if _has(text,["сомнения","не хватает мне","мне не хватает","мои слабые","почему не позвали","что у меня плохо"]): return _reply(_my_review(c,s,tag,"risk"))
	if _has(text,["из твоей второй проверк","пример по методу","пример по проверке","карты из второй проверк","что вошло в проверку"]): return _reply(_my_review(c,s,tag,"example"))
	if _has(text,["проверка моих","вторая проверка","результаты проверки"]): return _reply(_my_review(c,s,tag,"method"))
	if _has(text,["оценка изменилась","изменилось с прошлого","мой прогресс","что с динамикой"]): return _reply(_my_review(c,s,tag,"previous"))
	if _has(text,["снова рассмотрите","после отказа","когда еще позовете","новый отбор"]): return _reply(_my_review(c,s,tag,"retry"))
	if _has(text,["моего просмотра","итог просмотра","результат просмотра","прошел просмотр"]): return _reply(_my_review(c,s,tag,"trial"))
	if _has(text,["чем увлека","вне игры","выходн","вне работы","свободное время","хобби","как отдыха"]): return _reply("Это рабочий чат клуба. Лучше расскажи, как тренируешься и на какой роли играешь.")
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
	if _has(text,["подтянуть","совет","улучшить","стать лучше","над чем работать"]): return _reply(_my_review(c,s,tag,"advice"))
	if _has(text,["elo","эло","ело ","рейтинг фейс","уровень фейс"]): return _reply("Рейтинг помогает понять уровень соперников, но сам по себе места не даёт. Учитываем ещё форму, роль и результаты на официальных картах.")
	if _has(text,["одной удачной","одна карта","один матч","одной карты","хайлайт"]): return _reply("Одной удачной карты мало. Чем короче серия, тем осторожнее вывод. Особенно если соперники были слабее.")
	if _has(text,["просмотр","контракт","отбор","как попасть","возьмешь","возьмете","приглаш"]):
		return _reply("Сначала сверяем последние матчи с тем, какая роль нужна клубу. На просмотре три карты. Дальше важны и результат, и конкуренция в составе.")
	if _has(text,["пати","сыграем","катку","фейсит","фэйсит","faceit"]): return _reply("Здесь я по работе. В пати не захожу, но про отбор могу рассказать.")
	if _has(text,["привет","познаком","здравств","добрый","салют","ку!","хай"]):
		return _reply("Привет! Как ты?" if friend else "Привет! Меня зовут %s, я из %s. Хочешь узнать про состав или про сам отбор?"%[str(p["name"]).get_slice(" ",0),club])
	return _reply("Можешь уточнить, ты про состав %s или про свой прогресс?"%club if not friend else "Расскажи поподробнее, а то не совсем ясно.")

# Replace the wording of an existing eligible check-in only. No extra
# scheduler, mail, prospecting job or automatic disclosure of private data.
static func opener(id: String,day: int=1,friendly: bool=false,c: Dictionary={}) -> String:
	var p:=Staff.person(id)
	if p.is_empty(): return ""
	var hired:=Desk.signing(c,str(p["tag"]))
	if not hired.is_empty() and day-int(hired["day"])<7:
		return "Привет! Из новостей клуба. "+Desk.signing_line(hired)+" Если интересно, спроси про последнее подписание."
	var choice:=posmod(floori(float(day)/7.0)+int(p["method"]),4)
	if choice==0 and friendly: return "Привет! Что изменилось в твоей игре после нашего последнего разговора?"
	if choice==1: return "Если захочешь обсудить выбор карт для разбора, я на связи. "+str(p["method_note"])
	if choice==2: return "Привет! Могу рассказать, какие позиции мы сейчас обсуждаем в %s. Как у тебя дела?"%str(p["club"])
	return str(["Как прошли последние игры? Уже видно, где результат стал стабильнее?",
		"Привет! Как тебе твоя нынешняя роль, есть желание что-нибудь поменять?",
		"Давно не общались. Что у тебя сейчас получается лучше, чем месяц назад?",
		"Привет! Удалось посмотреть что-нибудь интересное на турнирах?"][int(p["style"])])
