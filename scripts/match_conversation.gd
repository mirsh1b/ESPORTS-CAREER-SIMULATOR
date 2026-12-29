extends RefCounted

const MatchVoice = preload("res://scripts/match_voice.gd")

# Revision 18. Fictional, original lines. Only verified public handles may
# supply a personal set. The saved voice contains no name or owner identifier.
# Each set is a greeting, a teammate highlight, a reset and a reply to praise.
const PUBLIC := {
	"s1mple":["ну что, играем?","вот так и надо, {n}","отдали один, не отдаём второй","спс, ещё не закончили"],
	"m0nesy":["ку всем, хорошей катки)","{n}, я хочу это в демке посмотреть ахах","го ещё раз, только я чуть позже выйду","спасибо) сам хочу глянуть повтор"],
	"donk":["ку, погнали уже","{n}, да ты их вообще не пустил играть","давайте я первый, вы сразу за мной","ахах спс, го дальше"],
	"zywoo":["привет, удачной игры","очень чисто, {n}","всё хорошо, времени на камбэк хватит","спасибо, приятно)"],
	"sh1ro":["всем ку","{n}, всё правильно сделал","не спешим, пусть сами откроются","спс, просто дождался"],
	"jame":["доброй игры","{n}, дорого им этот раунд обошёлся","гляньте деньги перед закупом","спасибо, обошлось без лишних затрат"],
	"deko":["ку, я тут","{n}, ну ты жёсткий конечно","да ну этот раунд, забыли","да я сам в шоке"],
	"niko":["ку, давайте красивую","{n}, вот это контроль","по одному больше не выходим","спасибо, поймал ритм"],
	"ropz":["ку","чисто, {n}","я на краю подожду","спс"],
	"device":["привет всем, удачи","{n}, спокойно и точно","сыграем от позиций, без лишних пиков","спасибо, хороший раунд"],
	"karrigan":["привет, кто готов к долгой карте?","{n}, теперь я знаю, вокруг кого играть","у меня есть идея, давайте сменим темп","ахах, иногда и капитан попадает"],
	"kyxsan":["ку всем, микрофоны есть?","{n}, отлично, теперь можно выдохнуть","разбейтесь по парам, дайте короткую инфу","спс, все на связи и это главное"],
	"aleksib":["привет, давайте с инфой","{n}, отлично прочитал","на следующий хочу запасной вариант","спасибо, так проще коллить"],
	"chopper":["здорово, парни","{n}, красавец, забрал своё","всё, собрались, слушаем друг друга","спасибо, работаем дальше"],
	"apex":["ну что, готовы?","{n} ДААА","всё, хватит им подарков!","ахах да, живой ещё!"],
	"b1t":["ку, удачи","{n}, красиво попал","я за вторым номером","спасибо, полетело"],
	"molodoy":["салам, хорошей игры","{n}, вот это скорость!","го на следующем сыграем быстрее","спс, поймал тайминг)"],
	"yekindar":["ку, сыграем активно?","{n}, сколько места ты нам дал","давайте раньше соберём инфу","спс, дальше по темпу"],
	"kyousuke":["ку, го го","{n}, а мне кого оставил?","го сразу вместе, не стойте за мной","спс, хочу ещё такой"],
	"frame tamer":["ку, ловим тайминги","{n}, это надо по кадрам смотреть","попробую на полсекунды позже","спс, ровно в тайминг"],
	"strogo":["о, какие люди, всем ку","{n}, родной, ты что творишь","братва, вдохнули, выдохнули, го","спасибо, родной)"],
	"buster":["здарова, кто меня сегодня тащит?","{n}, всё, я твой фанат","ладно, сделаем вид что это разминка","ахах, запиши, второй раз не покажу"],
	"skywhywalker":["так, я на месте, начинайте","{n}, ЧЕГО АХАХ","всё, этот раунд вырезаем","да я сам не понял как"],
	"evelone":["здорово, только сильно не бейте","{n}, научишь так же за пять минут?","пацаны, ещё один дубль давайте","вот, а вы сомневались ахах"],
	"evilarthas":["ну, поиграем","{n}, нормально так","всё, забыли","ну да, получилось"],
	"overdrive":["ку, интересно будет посмотреть","{n}, такую демку не стыдно показать","давайте другие пары попробуем","спасибо, есть ещё порох"],
	"magisk":["привет, кому нужны флешки?","{n}, вот за это я люблю играть в команде","оставлю смок на конец","спс, с вами легко"]
}

# One complete thought per message. Scores and counts come exclusively
# from settled rounds. No inferred positions, enemy plans or hidden purchases.
const MOMENTS := {
	"HELLO":["ку всем","всем удачи","хорошей игры, ребят","здарова)","ку, погнали","привет, красивой катки всем"],
	"FAN":["{n}, серьёзно ты?","{n}, вот это встреча)","мам, я с {n} на одной карте","{n}, давно хотел попасть с тобой в лобби"],
	"ACE":["{n}, мог бы хоть одного оставить))","ЭЙС, {n}!","{n}, пятерых в соло, жесть","{n}, все пять твои, красавец"],
	"CLUTCH":["{n}, я уже не верил","{n}, ну и нервы у тебя","вот это клатч, {n}","{n}, я аж дышать перестал"],
	"EXACT_MULTI":["{n}, минус {k}, сильно","{n}, ты там за всех? уже {k} за раунд","{n}, {k} фрага, хорош"],
	"AWP_MULTI":["{n}, {k} с авика за раунд, красиво","{n}, ну и авик у тебя","{n}, с AWP сегодня летит"],
	"HS_MULTI":["{n}, {k} в голову за раунд?","{n}, ты только в голову бьёшь?)","{n}, чисто по головам, жесть"],
	"TRADE":["спс за размен, {n}","{n}, сразу по трейду, найс","{n}, вот так и меняемся","{n}, хорошо подхватил"],
	"FLASH":["{n}, флешка топ","вот такую же флешку ещё, {n}","{n}, идеальный тайминг на флешке","{n}, спасибо за флеш"],
	"DEFUSE":["{n}, хорош, разминировал","{n}, спс за дефьюз","выдохнули, {n}, спасибо за разминирование"],
	"PLANT":["{n}, хорошо что поставил","успели поставить, {n}, уже плюс","{n}, за установку спасибо"],
	"SAVE":["{n}, правильно что сохранил","норм сейв, {n}","{n}, хорошо что оружие осталось"],
	"LOSS":["забыли, следующий","давайте поближе друг к другу","обидный раунд","не спорим, ещё играем","по одному не пикаем, ок?"],
	"DRY":["три отдали подряд, нужен другой темп","парни, третий подряд, давайте проще","давайте соберёмся, три уже отдали"],
	"STREAK":["три подряд, пошло дело","уже три забрали, так держать","третий наш, не расслабляемся"],
	"COMEBACK":["с {prev} до {score}, вот это вернулись","сравняли! а было {prev}","{score}, мы снова в игре"],
	"PISTOL":["хорошая пистолетка","пистолетка наша, не дарим следующий","отличный старт, парни"],
	"ECO":["ахах, вот это эко","с таким закупом и забрали, хорош","эко наше, теперь аккуратно"],
	"HALF":["{score}, меняемся","ну что, посмотрим вторую сторону","половина позади, {score}"],
	"CLOSE":["ну и качели","{score}, далеко не отпускаете)","нервная карта получается"],
	"OVERTIME":["допы, кто там хотел спать?","{score}, ну ещё чуть-чуть)","на допы так на допы"],
	"MATCH_POINT":["один остался, без геройства","матчпоинт, вместе до конца","{score}, давайте закрывать"],
	"FINISH_WIN":["гг, забрали!","спасибо за игру, {score}","всё, наша! гг","гг, хорошо сыграли"],
	"FINISH_LOSS":["гг, спасибо за игру","гг, вы сильнее сегодня","{score}, обидно. гг","гг, в следующий раз"]
}
const OPPONENT := {
	"ACE":["{n}, ну зачем всех пятерых-то","{n}, за эйс респект","{n}, можно мы тоже поиграем?))"],
	"CLUTCH":["{n}, признаю, клатч красивый","{n}, как ты это вытащил?","да ладно, {n}, ещё и этот забрал"],
	"EXACT_MULTI":["{n}, полегче, {k} за раунд уже","{n}, {k} фрага, сильно"],
	"AWP_MULTI":["{n}, убери авик, страшно выходить","{n}, {k} с AWP, неплохо"],
	"HS_MULTI":["{n}, а по корпусу умеешь?","{n}, {k} в голову, ну хорош уже)"]
}
const ANSWERS := {
	"HELLO":["ку","и тебе удачи","здарова","привет)","салют, хорошей игры"],
	"FAN":["ку) давай играть","ага, привет","приятно встретить, удачи)"],
	"APOLOGY":["ничего, бывает","забей, всё нормально","проехали, играем","да ладно, с кем не бывает"],
	"THANKS":["да не за что","всегда пожалуйста)","обращайся","без проблем"],
	"PRAISE":["спс","спасибо)","сам не ожидал","приятно, спасибо","ахах, получилось"],
	"HELP":["не за что, играем","всегда рядом","для этого и здесь)"],
	"ENCOURAGE":["согласен, играем","да, до конца","го, ещё поборемся","я в игре"],
	"FRIEND":["кинь заявку после игры","давай после катки решим","напиши потом в личку"],
	"RESET":["да, давай вместе","ок, без соло","согласен, не торопимся"],
	"CALM":["давайте спокойно","ок, без споров","понял, играем"],
	"DROP":["гляну деньги на закупе","сколько тебе не хватает?","давай на закупе решим"],
	"FLASH_CALL":["под какую позицию?","скажи когда выходишь","давай по отсчёту"],
	"PLAN":["предлагаю парой, под размен","давайте от первого контакта","можем сыграть медленнее"],
	"CHECK":["слышу","я тут","на связи"],
	"GG":["гг","спасибо за игру","гг, удачи дальше"]
}
const CHARACTER := {
	"CALM":["ку, хорошей игры","{n}, спокойно и чисто","без паники, дальше","спасибо, всё хорошо"],
	"COMPETITIVE":["ку, давайте без лёгких раундов","{n}, сильно сыграл","не отдаём ещё один","спс, играем до конца"],
	"WARM":["ку всем, удачи вам)","{n}, красота, дружище","бывает, ребят, забыли","спасибо тебе)"],
	"RESERVED":["ку","{n}, хорош","дальше","спс"],
	"ANALYTICAL":["привет, кто на связи?","{n}, хорошо прочитал","давайте сменим темп","спасибо, по таймингу вышло"],
	"IMPULSIVE":["ку, погнали уже!","{n}, ДА КАК АХАХ","да блин, го ещё","ахах спс!"],
	"LOYAL":["ку, прикроем друг друга","{n}, ты нас выручил","не ищем виноватых, го вместе","без вас бы не вышло"],
	"AMBITIOUS":["ку, хочу красивую катку","{n}, теперь моя очередь)","дайте ещё попытку","спс, могу ещё лучше"]
}

static func freeze(handle: String) -> Array:
	return PUBLIC.get(handle,[])

# Replies to a teammate are deliberately different from public small talk.
const TEAM_REPLIES := {
	"CALM":{"CALM":"всё спокойно, я здесь","APOLOGY":"ничего страшного, один раунд","PLAN":"давайте без спешки, сначала послушаем"},
	"WARM":{"THANKS":"обращайся, бро)","APOLOGY":"да ладно тебе, все ошибаются)","ENCOURAGE":"вместе вывезем, ребят"},
	"LOYAL":{"RESET":"я с тобой, не отстану","APOLOGY":"мы вдвоём могли лучше, не грузи себя","PLAN":"давай я с тобой в паре"},
	"AMBITIOUS":{"FLASH_CALL":"а можно я за ней первым?","ENCOURAGE":"дайте ещё шанс, я покажу","PLAN":"давайте я попробую открыть"},
	"IMPULSIVE":{"CALM":"всё, выдохнул, играем","CHECK":"да тут я, тут!","ENCOURAGE":"давай, сейчас перевернём!"},
	"COMPETITIVE":{"RESET":"вместе на размен, без подарков","APOLOGY":"окей, просто не повторяй","ENCOURAGE":"до последнего, само собой"},
	"ANALYTICAL":{"FLASH_CALL":"давай по счёту, на три","DROP":"сначала весь закуп глянем","PLAN":"предлагаю парами, чтобы был размен"},
	"RESERVED":{"CHECK":"тут","RESET":"вместе","APOLOGY":"бывает","DROP":"гляну","THANKS":"ок"}
}
const ROLE_PLANS := {
	"AWP":"предлагаю дать мне первый пик с авиком",
	"RIFLER":"давай я вторым на размен",
	"ENTRY":"могу первым, дайте флешку",
	"SUPPORT":"кого флешкой поддержать на выходе?",
	"IGL":"дайте инфу по краям, потом решим"
}

const GRIEF := ["да, специально. сами играйте","{name}, я вам этот раунд тащить не буду","мне уже всё равно, сами разбирайтесь","да, отдал. дальше без меня"]
const OBJECTION := ["{name}, ты зачем нам раунд ломаешь?","ну и зачем ты это сделал, {name}?","{name}, мы вообще-то ещё играем","хватит руинить, {name}, можно же выиграть"]
const PRIORITY := {
	"ACE":120,"CLUTCH":115,"OVERTIME":100,"COMEBACK":95,"MATCH_POINT":90,
	"ECO":86,"EXACT_MULTI":80,"AWP_MULTI":77,"HS_MULTI":76,"HALF":73,
	"STREAK":65,"DRY":65,"PISTOL":60,"DEFUSE":56,"CLOSE":52,"TRADE":48,
	"FLASH":45,"SAVE":42,"PLANT":36,"LOSS":18
}

static func prioritize(candidates: Array, state: Dictionary) -> void:
	# Don't let the order of the kill feed decide what a player notices.
	# A private line from the other team stays private.
	for item in candidates:
		var rank: int=PRIORITY[item[0]]
		if state.human>=0:
			if item[1]==state.human: rank+=8
			if item[2]=="TEAM" and state.roster[item[1]].side!=state.roster[state.human].side: rank-=28
		item.append(rank)
	candidates.sort_custom(func(a,b): return a[4]>b[4])

# Exact utterances after @mention resolution. A keyword inside a longer
# sentence is not consent, a compliment or an instruction to a teammate.
const PUBLIC_INTENTS := {
	"HELLO":["ку","ку всем","всем ку","привет","привет всем","здарова","салам","удачи","gl hf","glhf","hi","hello","hey"],
	"PRAISE":["хорош","хороши","хорош брат","красавчик","красава","красиво","найс","найс клатч","хороший клатч","мощно","респект","nice","wp","well played","nt"],
	"APOLOGY":["извините","извини","прости","сорян","сорри","мой косяк","моя вина","виноват","my bad","sorry"],
	"THANKS":["спасибо","спс","спасибо брат","спасибо за флешку","спс за размен","спасибо за размен","thanks","thank you","ty"],
	"FRIEND":["добавь","добавь в друзья","добавишь в друзья","можно в друзья","в друзья","add me","friend request"],
	"GG":["гг","гг вп","спасибо за игру","gg","gg wp","ggwp"]
}
const TEAM_INTENTS := {
	"ENCOURAGE":["го дальше","ещё играем","играем дальше","не сдаёмся","не сдаемся","до конца","не тильтуем","собрались","keep going","don't give up"],
	"RESET":["го вместе","вместе","сыграем вместе","играем вместе","давайте вместе","го под размен","по двое","не пикаем по одному"],
	"CALM":["спокойно","без тильта","не горим","без срача","тише","без споров"],
	"PLAN":["какой план","что делаем","что играем","куда идём","куда идем","куда пойдём","куда пойти","как сыграем"],
	"DROP":["дроп","дашь дроп","дайте дроп","скинешь","кинь дроп","можно дроп","нужен дроп","drop"],
	"FLASH_CALL":["флеш","дай флешку","кинь флешку","дашь флешку","флешку под меня","дай флеш","флешку","дайте флешку"],
	"CHECK":["слышно","меня слышно","кто на связи","ты тут","вы тут","есть микро"]
}

static func intent(raw: String, channel: String) -> String:
	var clean := raw.to_lower()
	for mark in [".",",","!","?",";",":","(",")","-"]:
		clean=clean.replace(mark," ")
	clean=" ".join(clean.split(" ",false))
	for key in PUBLIC_INTENTS:
		if clean in PUBLIC_INTENTS[key]: return key
	if channel=="TEAM":
		for key in TEAM_INTENTS:
			if clean in TEAM_INTENTS[key]: return key
	return ""

static func _personal(voice: Dictionary, slot: int, rng: RandomNumberGenerator) -> String:
	var lines: Array=voice.get("match_lines",[])
	if lines.size()==4 and rng.randf()<0.72: return lines[slot]
	if rng.randf()<0.52: return CHARACTER.get(voice.get("style",""),CHARACTER.CALM)[slot]
	return ""

static func _format(line: String, nick: String, facts: Dictionary) -> Dictionary:
	var text := line.replace("{k}",str(facts.get("kills",""))).replace("{score}",str(facts.get("score",""))).replace("{prev}",str(facts.get("previous","")))
	return {"ru":text.replace("{n}",nick)}

static func moment(voice: Dictionary, topic: String, nick: String, facts: Dictionary, same_side: bool, party: bool, role: String, rng: RandomNumberGenerator,personal: bool=false,team_channel: bool=false) -> Dictionary:
	if personal:
		var custom:=MatchVoice.select(voice,topic,same_side,team_channel,rng)
		if not custom.is_empty(): return _format(custom,nick,facts)
	var bank: Array=MOMENTS[topic] if same_side else OPPONENT.get(topic,MOMENTS[topic])
	var line := ""
	if topic=="HELLO": line=_personal(voice,0,rng)
	elif same_side and topic in ["ACE","CLUTCH","EXACT_MULTI","AWP_MULTI","HS_MULTI"]:
		line=_personal(voice,1,rng)
		if line.is_empty() and party and rng.randf()<0.35: line="вот за это и люблю с тобой играть, {n}"
	elif topic in ["LOSS","DRY"]:
		line=_personal(voice,2,rng)
		if line.is_empty() and role=="IGL": line="давайте по моему коллу, без спешки"
	elif topic=="TRADE" and role=="ENTRY" and rng.randf()<0.4: line="{n}, такие размены нам и нужны"
	if not personal and line.is_empty() and same_side and topic in ["LOSS","TRADE"] and rng.randf()<0.5:
		line=_catalog(voice,0 if topic=="LOSS" else 1)
	if line.is_empty(): line=bank[rng.randi_range(0,bank.size()-1)]
	return _format(line,nick,facts)

static func _catalog(voice: Dictionary, index: int) -> String:
	var pack: Array=voice.get("catalog_voice",{}).get("pack",[])
	if pack.size()!=3 or not pack[index] is Array or pack[index].is_empty(): return ""
	var line := str(pack[index][0]).replace("{name}","{n}")
	return line if line.length()<=90 and not line.replace("{n}","").contains("{") else ""

static func reply(voice: Dictionary, topic: String, prior: String, nick: String, same_side: bool, party: bool, rng: RandomNumberGenerator, role: String="", team_channel: bool=false,personal: bool=false) -> Dictionary:
	if personal:
		# A teammate can thank the planter or defuser without praising their aim.
		if topic=="PRAISE" and prior in ["PLANT","DEFUSE"]:
			if voice.get("style")=="RESERVED": return {"ru":"спс"}
			var objective:=["спс, главное бомба встала","спасибо, успел поставить"] if prior=="PLANT" else ["спс, успел всё-таки","сам выдохнул как разминировал)"]
			return {"ru":objective[rng.randi_range(0,objective.size()-1)]}
		var custom:=MatchVoice.select(voice,topic,same_side,team_channel,rng)
		if not custom.is_empty(): return _format(custom,nick,{})
	var line := ""
	if team_channel and same_side:
		var responses: Dictionary=TEAM_REPLIES.get(voice.get("style",""),{})
		if responses.has(topic) and rng.randf()<0.65: line=responses[topic]
		elif topic=="PLAN" and ROLE_PLANS.has(role) and rng.randf()<0.7: line=ROLE_PLANS[role]
		if not line.is_empty(): return _format(line,nick,{})
	if topic=="HELLO": line=_personal(voice,0,rng)
	elif topic=="PRAISE":
		if not same_side: line="спс, вы тоже хорошо стреляете" if rng.randf()<0.5 else "спасибо, соперник достойный)"
		else: line=_personal(voice,3,rng)
	elif topic=="APOLOGY" and same_side and team_channel:
		if party: line="забей, мы же вместе, всё ок"
		elif not personal and rng.randf()<0.45: line=_catalog(voice,2)
	if line.is_empty() and prior=="FLASH": line="под твой выход и кидал)"
	if line.is_empty() and prior=="TRADE": line="старался не отставать"
	if line.is_empty():
		var bank: Array=ANSWERS[topic]
		line=bank[rng.randi_range(0,bank.size()-1)]
	return _format(line,nick,{})
