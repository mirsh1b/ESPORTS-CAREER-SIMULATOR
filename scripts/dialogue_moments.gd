extends RefCounted

# A read-only view over the active account's current pair. LINK never learns
# about an account or its games through a matching nickname or player ID.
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

static func prompts(state: Dictionary, id: String, status: String, link: bool, history: Array, allow_party: bool) -> Array:
	var result: Array=[]
	var recent: Array=[]
	var latest: Dictionary={}
	for row in history:
		if row.get("id","")!=id: continue
		if row.get("source")=="PLAYER":
			recent.append(str(row.get("text","")).strip_edges())
			if recent.size()>=4: break
		elif latest.is_empty() and bool(row.get("owner_seen",false)):
			latest=row
	var candidates: Array=[]
	var game: Dictionary={} if link else shared(state,id)
	var online:=status in ["ONLINE","QUEUED FOR FACEIT","PARTY"]
	if _low_trust(state,id):
		candidates.append(_prompt("Помириться","Извини, я погорячился. Давай спокойно обсудим?"))
	elif not game.is_empty():
		candidates.append(_prompt("Разбор · "+str(game.map),review_prompt(game)))
	if latest.get("source")=="DIRECT" and latest.get("discussion_answer")==true and latest.get("topic","OTHER") in Situations.ELABORATION:
		candidates.append(_prompt("Уточнить","А подробнее?"))
	if online:
		if allow_party and not link and not _low_trust(state,id):
			candidates.append(_prompt("Позвать в пати","Го в пати?"))
		else:
			candidates.append(_prompt("Спросить о планах","Есть время на игру или пока занят?"))
	else:
		candidates.append(_prompt("На потом","Как освободишься, напишешь?"))
	candidates.append(_prompt("Тренировка","Хочешь вместе размяться перед игрой?"))
	candidates.append(_prompt("Повтор","Разберём вместе повтор?"))
	candidates.append(_prompt("Планы","Чем хочешь заняться в следующий раз?"))
	candidates.append(_prompt("Связь","Как тебе удобнее договариваться об игре?"))
	candidates.append(_prompt("Совет","Что лучше потренировать перед матчем?"))
	for entry in candidates:
		if entry["text"] in recent: continue
		result.append(entry)
		if result.size()>=3: break
	return result

# Only exact, non-action questions receive a tailored answer. The caller has
# already checked attention, pacing, permission and spam for this account.
# Never infer a booking, invitation, result, profile grant or a private reason.
static func response(state: Dictionary, id: String, raw: String, status: String, style: String, seed: int) -> Dictionary:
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
		return _choice(["Давай не сейчас. Мне нужна пауза.","Пока не готов это обсуждать.","Сейчас хочу побыть один."],seed,id)
	if status not in ["ONLINE","PARTY","QUEUED FOR FACEIT"]:
		return _choice(["Сейчас неудобно. Напиши чуть позже?","Ненадолго заглянул, давай обсудим потом.","Пока не могу, вернёмся к этому позже?"],seed,id)
	var brief:=style in ["IMPULSIVE","COMPETITIVE","RESERVED"]
	var direct:=style in ["ANALYTICAL","AMBITIOUS"]
	var pool: Array=[]
	match key:
		"READY","LATER":
			if status=="PARTY" and not state.has("owner_uid"):
				pool=["Я уже в группе. Давай спишемся потом.","Сейчас с ребятами. Не знаю, когда закончим.","Уже в пати. Если что, поговорим после игры."]
			elif status=="QUEUED FOR FACEIT" and not state.has("owner_uid"):
				pool=["Я в поиске, игру могут найти в любую минуту.","Пока ищет матч, могу ответить здесь.","Уже стою в очереди. Если пропаду, значит нашло игру."]
			elif key=="LATER":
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
				pool=["Напомни, какую карту имеешь в виду?","Уточни, про какую игру говоришь?","А какой матч хочешь разобрать?"]
			else:
				var where:=str(game.map)
				var result:=" "+str(game.score) if not str(game.score).is_empty() else ""
				if game.won==true:
					pool=["На %s мы выиграли%s. Я бы пересмотрел самые близкие раунды."%[where,result],"С %s? Хорошо, что выиграли. С какого раунда хочешь начать?"%where,"Предлагаю начать с %s%s. Даже после победы полезно проверить, где мы теряли темп."%[where,result]]
				elif game.won==false:
					pool=["%s%s обидно отдали. Давай разберём пару проигранных раундов."%[where,result],"После поражения на %s я бы начал с решений всей команды."%where,"Я за разбор %s%s, без поиска виноватых. Есть спорный момент?"%[where,result]]
				else:
					pool=["Давай начнём с %s%s. Какой момент тебя интересует?"%[where,result],"На %s я бы посмотрел, как мы общались."%where]
	return _choice(pool,seed,id)

static func _choice(pool: Array, seed: int, id: String) -> Dictionary:
	if pool.is_empty(): return {}
	var text:=str(pool[posmod(seed+id.hash(),pool.size())])
	return {"ru":text,"en":text}
