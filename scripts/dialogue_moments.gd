extends RefCounted

# A read-only view over the active account's current pair. LINK never learns
# about an account or its games through a matching nickname or player ID.
const Turns = preload("res://scripts/private_dialogue_turns.gd")
const Situations = preload("res://scripts/npc_dialogue_situations.gd")

static func shared(state: Dictionary, id: String) -> Dictionary:
	if state.has("owner_uid") or id.is_empty() or id in state.get("blocked",[]) or id in state.get("muted",[]): return {}
	var record: Variant=state.get("shared_matches",{}).get(id)
	if not record is Dictionary or not record.get("recent") is Array or record["recent"].is_empty(): return {}
	var previous: Variant=record["recent"].back()
	if not previous is Dictionary: return {}
	var arena:=str(previous.get("map","")).strip_edges()
	if arena.is_empty() or arena.length()>32 or arena.contains("\n"): return {}
	var score:=str(previous.get("score",""))
	var halves:=score.split(":")
	if halves.size()!=2 or not halves[0].is_valid_int() or not halves[1].is_valid_int(): score=""
	var result:={"map":arena,"score":score,"won":previous.get("won")}
	var day: Variant=previous.get("day")
	if (day is int or day is float) and is_finite(float(day)) and day>0 and day<3000000 and floorf(float(day))==day: result.day=int(day)
	return result

static func review_prompt(game: Dictionary) -> String:
	# A malformed map label in legacy data must never become an invitation.
	var text:="С чего начнём разбор нашей последней игры на %s?"%str(game.map)
	if Situations.party_intent(text) or Situations.friend_intent(text): return "Как тебе наша последняя игра?"
	return text

static func _prompt(title: String, text: String) -> Dictionary:
	return {"title":title,"text":text,"topic":Situations.classify(text)}

static func _low_trust(state: Dictionary, id: String) -> bool:
	var bond: Dictionary=state.get("bonds",{}).get(id,{})
	return int(bond.get("trust",40))<=22 or int(bond.get("tension",0))>=40

# Show the current thread first, then one practical alternative. A player must
# opt into a suggestion; this list can neither send nor create an invitation.
const OPTIONS := {
	"READY":["Спросить о планах","Есть время на игру или пока занят?"],
	"WAIT":["На потом","Как освободишься, напишешь?"],
	"WARMUP":["Тренировка","Хочешь вместе размяться перед игрой?"],
	"REVIEW":["Повтор","Разберём вместе повтор?"],
	"PLANS":["Планы","Чем хочешь заняться в следующий раз?"],
	"CONTACT":["Связь","Как тебе удобнее договариваться об игре?"],
	"ADVICE":["Совет","Что лучше потренировать перед матчем?"],
	"PEACE":["Помириться","Извини, я погорячился. Давай спокойно обсудим?"],
}
const SHORT := {
	"HELLO":"Знакомство","GOALS":"Цели","ROLE":"Роли","DEMO":"Разбор","FEEDBACK":"Отзыв",
	"COMMUNICATION":"Голосовой чат","SCHEDULE":"Согласовать время","TRAIN":"Подготовка",
	"REST":"Перерыв","TILT":"Настрой","TEAM":"Состав","MAP":"Карты","ELO":"Рейтинг","RANK":"Ладдер",
}

static func _add_option(list: Array,name: String) -> void:
	var pair: Array=OPTIONS[name]
	list.append(_prompt(pair[0],pair[1]))

static func prompts(state: Dictionary, id: String, status: String, link: bool, history: Array, allow_party: bool, now: int=-1) -> Array:
	if id.is_empty() or id in state.get("blocked",[]) or id in state.get("muted",[]): return []
	var recent: Dictionary={}
	var used_topics: Dictionary={}
	var sent:=0
	var latest: Dictionary={}
	for row in history:
		if not row is Dictionary or row.get("id","")!=id: continue
		if latest.is_empty(): latest=row
		if row.get("source")=="PLAYER":
			var phrase:=Situations.normalized_input(str(row.get("text","")))
			if sent<4: recent[phrase]=true
			var topic:=str(row.get("topic","OTHER"))
			used_topics[topic]=int(used_topics.get(topic,0))+1
			sent+=1
			if sent>=8: break
	var current:=Turns.current(state,id,history,now)
	var candidates: Array=[]
	var cold:=_low_trust(state,id)
	var game: Dictionary={} if link else shared(state,id)
	var free:=status=="ONLINE"
	var visible:=Turns.exposed(state,id,latest)
	var old:=int(latest.get("minute",-1)) if latest.get("minute") is int or latest.get("minute") is float else -1
	var fresh:=visible and old>=0 and old<=now and now-old<=Turns.TTL
	var previous:=str(latest.get("topic","OTHER")) if fresh and latest.get("discussion_answer")==true else ""
	if cold and current!="REPAIR":
		current=""
		_add_option(candidates,"PEACE")
	if current in Turns.PAIRS:
		for option in Turns.PAIRS[current]:
			candidates.append(_prompt(str(option.title),str(option.text)))
	if not cold and fresh:
		match latest.get("intent",""):
			"WIN","CARRY","LOSS","STRUGGLE": _add_option(candidates,"REVIEW")
			"CONFLICT": candidates.append(_prompt("Обсудить роли",Situations.TOPICS["ROLE"].ru[1]))
			"BUSY": _add_option(candidates,"WAIT")
		if previous in Situations.ELABORATION and current.is_empty():
			var shown:=history.filter(func(row):return row is Dictionary and (row.get("source")=="PLAYER" or Turns.exposed(state,id,row)))
			if Turns.ContextAudit.last_answered(shown,id,now).get("topic")==previous:
				candidates.append(_prompt("Уточнить","А подробнее?"))
			for topic in Situations.FOLLOWUPS.get(previous,[]):
				if previous==topic or not SHORT.has(topic) or used_topics.has(topic): continue
				candidates.append(_prompt(SHORT[topic],Situations.TOPICS[topic].ru[0]))
				break
	if not cold and current.is_empty() and not game.is_empty():
		candidates.append(_prompt("Разбор · "+str(game.map),review_prompt(game)))
	if not cold and current.is_empty():
		if allow_party and not link and free and not latest.has("action"):
			candidates.append(_prompt("Позвать в пати","Го в пати?"))
		elif free: _add_option(candidates,"READY")
		else: _add_option(candidates,"WAIT")
	var connection: Dictionary=state.get("bonds",{}).get(id,{})
	var acquainted: bool=int(connection.get("trust",40))>=55 or id in state.get("friends",[]) or sent>0
	if not acquainted and current.is_empty() and game.is_empty() and not cold:
		candidates.append(_prompt("Познакомиться",Situations.TOPICS.HELLO.ru[0]))
	if not cold and free and current not in ["QUEUE","DECLINE","LATER","REPAIR"]:
		_add_option(candidates,"WARMUP")
	for key in (["CONTACT","PLANS","ADVICE"] if cold else ["REVIEW","PLANS","CONTACT","ADVICE"]):
		_add_option(candidates,key)
	# Suppress recently sent text, even after punctuation or case edits. A small
	# set of genuinely different fallbacks keeps the bar useful after a long DM.
	for key in ["REST","SCHEDULE","FEEDBACK","TRAIN","GOALS","COMMUNICATION","ROLE"]:
		var slot:=posmod(int(used_topics.get(key,0)),3)
		candidates.append(_prompt(SHORT[key],Situations.TOPICS[key].ru[slot]))
	var result: Array=[]
	var seen: Dictionary={}
	for entry in candidates:
		var key:=Situations.normalized_input(str(entry.text))
		if recent.has(key) or seen.has(key): continue
		seen[key]=true
		result.append(entry)
		if result.size()>=3: break
	return result

# Only exact, non-action questions receive a tailored answer. The caller has
# already checked attention, pacing, permission and spam for this account.
# Never infer a booking, invitation, result, profile grant or a private reason.
static func response(state: Dictionary, id: String, raw: String, status: String, style: String, seed: int, previous: String="") -> Dictionary:
	var follow:=Turns.respond(raw,previous,status,_low_trust(state,id),seed+id.hash())
	if not follow.is_empty(): return follow
	var question:=Situations.normalized_input(raw)
	var key:=""
	match question:
		"есть время на игру или пока занят","ты занят","ты свободен","сейчас занят","ты сейчас свободен","готов играть","есть время на игру","есть время","есть минутка": key="READY"
		"как освободишься напишешь","скоро освободишься","через сколько свободен","когда будешь свободен","напишешь как освободишься": key="LATER"
		"хочешь вместе размяться перед игрой","давай вместе потренируемся","хочешь потренироваться","разомнемся вместе","потренируемся","разомнемся","что лучше потренировать перед матчем": key="WARMUP"
		"разберем вместе повтор","разберем демку","разберем вместе демку","посмотрим повтор","посмотрим демку","разберем повтор": key="REVIEW"
		"чем хочешь заняться в следующий раз","какие планы на вечер","какие планы на завтра": key="PLANS"
		"как тебе удобнее договариваться об игре","где лучше договориться об игре","как тебе удобнее общаться": key="CONTACT"
		"как тебе наша последняя игра","как тебе наш матч","как тебе наша игра","что скажешь про наш матч","как мы сыграли": key="MATCH"
		_:
			if not question.begins_with("с чего начнем разбор нашей последней игры на "): return {}
			key="MATCH"
	if _low_trust(state,id):
		return _choice(["Давай не сейчас. Мне нужна пауза.","Пока не готов это обсуждать.","Сейчас хочу побыть один."],seed,id,"REPAIR")
	if status not in ["ONLINE","PARTY","QUEUED FOR FACEIT"]:
		return _choice(["Сейчас неудобно. Напиши чуть позже?","Ненадолго заглянул, давай обсудим потом.","Пока не могу, вернёмся к этому позже?"],seed,id,"LATER")
	var next:=key
	var brief:=style in ["IMPULSIVE","COMPETITIVE","RESERVED"]
	var direct:=style in ["ANALYTICAL","AMBITIOUS"]
	var pool: Array=[]
	match key:
		"READY","LATER":
			if status=="PARTY" and not state.has("owner_uid"):
				next="QUEUE"
				pool=["Я уже в группе. Давай спишемся потом.","Сейчас с ребятами. Не знаю, когда закончим.","Уже в пати. Если что, поговорим после игры."]
			elif status=="QUEUED FOR FACEIT" and not state.has("owner_uid"):
				next="QUEUE"
				pool=["Я в поиске, игру могут найти в любую минуту.","Пока ищет матч, могу ответить здесь.","Уже стою в очереди. Если пропаду, значит нашло игру."]
			elif key=="LATER":
				next="READY"
				pool=["Я тут, о чём хотел спросить?","Можем поговорить прямо сейчас.","Сейчас есть минутка. Что у тебя?"]
			elif state.has("owner_uid"):
				pool=["Я здесь. Если хочешь сыграть, давай договоримся на FACEIT.","Пару минут есть. Ты про совместную игру или разбор?","Могу пока пообщаться. Во сколько думаешь начать?"]
			elif brief:
				pool=["я тут. на одну?","есть минутка. что хотел?","на связи. какой план?"]
			else:
				pool=["Пока свободен. На сколько игр рассчитываешь?","Сейчас на связи. Хочешь в пати или сначала размяться?","Есть время обсудить. Какой у тебя план?"]
		"WARMUP":
			pool=["я бы начал с короткой разминки. потом решим","давай сначала минут десять в DM?","я за короткую разминку, а ты?"] if brief else ["Давай начнём с короткой разминки. Какой режим предпочитаешь?","Я бы минут десять поиграл в DM. А тебе сколько нужно?","Мне хватает короткой тренировки. Если хочешь, потом сравним ощущения."]
			if direct: pool=["Я бы сначала проверил стабильность в DM. А ты как разминаешься?","Предлагаю короткую разминку, потом посмотрим на форму.","Мне интереснее разобрать, что не получается, чем просто наигрывать часы."]
		"PLANS":
			pool=["Хочу разобрать, как лучше заканчивать игры. А ты?","Думаю заняться формой, потом уже играть.","Пока без точных планов. Хочешь что-то предложить?"]
		"CONTACT":
			pool=["Давай сначала напишем друг другу, кто когда сможет.","Мне проще здесь. Только лучше договориться заранее.","Напиши перед началом. Если не отвечу, значит пока не могу."]
		"REVIEW":
			pool=["Кидай карту и номер раунда.","С какого момента начнём?","Что хочешь пересмотреть?"] if brief else ["Я бы выбрал пару спорных раундов. Какие тебя зацепили?","Давай. Тебе важнее индивидуальные ошибки или взаимодействие?","Сначала решим, на что смотрим. Есть конкретный момент?"]
		"MATCH":
			var game:=shared(state,id)
			# The latest result may change while a queued message ages.
			if game.is_empty() or (question.begins_with("с чего ") and question!=Situations.normalized_input("С чего начнём разбор нашей последней игры на %s?"%game.map)):
				next="REVIEW"
				pool=["Напомни, какую карту имеешь в виду?","Уточни, про какую игру говоришь?","А какой матч хочешь разобрать?"]
			else:
				var where:=str(game.map)
				var result:=" "+str(game.score) if not str(game.score).is_empty() else ""
				if game.won==true:
					next="WIN"
					pool=["На %s мы выиграли%s. Я бы пересмотрел самые близкие раунды."%[where,result],"С %s? Хорошо, что выиграли. С какого раунда хочешь начать?"%where,"Предлагаю начать с %s%s. Даже после победы полезно проверить, где мы теряли темп."%[where,result]]
				elif game.won==false:
					next="LOSS"
					pool=["%s%s обидно отдали. Давай разберём пару проигранных раундов."%[where,result],"После поражения на %s я бы начал с решений всей команды."%where,"Я за разбор %s%s, без поиска виноватых. Есть спорный момент?"%[where,result]]
				else:
					next="REVIEW"
					pool=["Давай начнём с %s%s. Какой момент тебя интересует?"%[where,result],"На %s я бы посмотрел, как мы общались."%where]
	return _choice(pool,seed,id,"CONTACT" if next=="PLANS" else next)

static func _choice(pool: Array, seed: int, id: String,next: String="") -> Dictionary:
	if pool.is_empty(): return {}
	var text:=str(pool[posmod(seed+id.hash(),pool.size())])
	return Turns.line(text,next)
