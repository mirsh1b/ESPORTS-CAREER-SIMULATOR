extends RefCounted

const Lines = preload("res://scripts/match_voice_lines.gd")

# Only the account check in IdentityMatchSession can grant a public voice.
# Store the actual lines, never an identity, lookup key, URL or team name.
static func freeze(handle: String) -> Dictionary:
	var lines: Array=Lines.TACTICS.get(handle,[])
	if not lines.is_empty():
		return {"PLAN":lines[0],"CLUTCH":lines[1],"LOSS":lines[2],"PRAISE":lines[3],"FLASH_CALL":lines[4]}
	if Lines.HIGHLIGHTS.has(handle):
		lines=Lines.HIGHLIGHTS[handle]
		return {"CLUTCH":lines[0],"PLAN":lines[1]}
	lines=Lines.GUESTS.get(handle,Lines.CROSSOVER.get(handle,[]))
	if lines.is_empty(): return {}
	return {"CLUTCH":lines[0],"LOSS":lines[1],"PLAN":lines[2]}

# Earlier packs have different slot orders. Keep the original meaning of
# each slot. Only the Russian part of a frozen pair is eligible.
const SLOTS := {
	"speech":{"HELLO":0,"LOSS":1,"PRAISE":2,"APOLOGY":3},
	"advanced_voice":{"LOSS":0,"FLASH":1,"CLOSE":2,"APOLOGY":3},
	"pressure_voice":{"LOSS":0,"TRADE":1,"DRY":2,"PRAISE":3},
	"social_voice":{"LOSS":0,"APOLOGY":1,"PRAISE":2,"RIVAL_CLUTCH":3},
	"catalog_voice":{"LOSS":0,"TRADE":1,"APOLOGY":2}
}
const BASIC := {"HELLO":0,"CLUTCH":1,"LOSS":2,"PRAISE":3}

# Normalize only old authored text. Substitution happens before inserting a nickname.
const LEGACY_RU := {
	"gl hf":"удачи","gl,":"ку,","nice trade":"хороший размен","nice play":"красиво сыграл",
	"clean trade":"чистый размен","solid trade":"уверенный размен","nice":"найс","well played":"хорошо сыграл",
	"wp":"хорош","ok,":"ок,","next":"дальше","ty,":"спс,","thanks":"спасибо","np,":"забей,",
	"all good":"всё норм","play on":"играем","reset":"выдохнули","steady":"спокойно",
	"damn":"блин","YOO":"ООО","yooo":"ого"
}

static func choices(voice: Dictionary,topic: String) -> Array:
	var choices_for_topic: Array=[]
	if not voice.has("match_personal"): return choices_for_topic
	var current: Dictionary=voice.match_personal
	if current.has(topic): choices_for_topic.append(current[topic])
	var base: Array=voice.get("match_lines",[])
	if base.size()==4 and BASIC.has(topic): choices_for_topic.append(base[BASIC[topic]])
	for key in SLOTS:
		if not SLOTS[key].has(topic): continue
		var pack: Array=voice.get(key,{}).get("lines" if key=="speech" else "pack",[])
		var index: int=SLOTS[key][topic]
		if index>=pack.size() or not pack[index] is Array or pack[index].is_empty(): continue
		var line:=str(pack[index][0]).replace("{name}","{n}")
		for phrase in LEGACY_RU:
			if line.contains(phrase): line=line.replace(phrase,LEGACY_RU[phrase])
		if line.is_empty() or line.length()>90 or line.replace("{n}","").contains("{"): continue
		if line not in choices_for_topic: choices_for_topic.append(line)
	return choices_for_topic

# Public reactions are separate from private calls. Every row has a friendly
# clutch reaction, a rival reaction, a fan reply and a sign-off.
const TONE := {
	"ANALYTICAL":["{n}, красиво разделил их по одному","{n}, ты по звуку понял или читал?","ку, потом скажешь как тебе игра","гг, концовки надо пересмотреть"],
	"RESERVED":["{n}, чётко","{n}, сильно","привет","гг"],
	"WARM":["{n}, ну как же я за тебя рад)","{n}, за такой клатч даже не обидно)","о, привет! хорошей игры)","спасибо за катку, удачи дальше)"],
	"COMPETITIVE":["{n}, вот так и закрываем","{n}, ладно, этот твой","ку, давай покажи что умеешь","гг, ещё бы одну с вами"],
	"LOYAL":["{n}, спасибо что вытащил нас","{n}, твоим с тобой повезло","привет, рад что попали вместе в лобби","гг, спасибо своим за игру"],
	"CALM":["{n}, сколько терпения у тебя","{n}, уверенно доиграл, уважаю","привет, давай спокойно поиграем","гг, хорошая карта вышла"],
	"IMPULSIVE":["{n} ДА ЛАДНО ТЫ ЗАБРАЛ","{n}, ну каааак ахах","ахах ку, да это я","ну и катка, уф! гг"],
	"AMBITIOUS":["{n}, теперь мне нужен такой клатч","{n}, хочу с тобой один в один теперь)","привет, постараюсь удивить)","гг, в следующий раз хочу ещё лучше"]
}
const TONE_SLOT := {"CLUTCH":0,"RIVAL_CLUTCH":1,"FAN":2,"FINISH_WIN":3,"FINISH_LOSS":3}

# What the speaker notices about a teammate's highlight. No assumptions
# about the winner of a multi-kill round, or which weapon the speaker owns.
const HIGHLIGHT := {
	"ENTRY":["{n}, я бы за таким первым номером пошёл","{n}, научишь так же наводиться на ходу?","{n}, можно мне с тобой в пару?"],
	"INITIATIVE":["{n}, а можно я попробую так же?)","{n}, теперь тоже хочу рискнуть","{n}, самому захотелось выйти пострелять"],
	"COORDINATION":["{n}, с тобой легко вторым идти","{n}, я за тобой не успеваю)","{n}, как ты всё успеваешь?"],
	"DISCIPLINE":["{n}, как по учебнику","{n}, лишний раз даже не дёрнулся","{n}, очень собранно сыграл"],
	"FEEDBACK":["{n}, как ты прицел так держишь?","{n}, а ты последнего слышал?","{n}, мне бы твой повтор с рук глянуть"],
	"SUPPORT":["{n}, ради такого все флешки тебе отдам)","{n}, буду тебя прикрывать чаще","{n}, тебе даже помогать не надо было)"],
	"COMPOSURE":["{n}, у тебя пульс хоть поднялся?)","{n}, на полном спокойствии","{n}, я пока смотрел больше нервничал"],
	"READING":["{n}, у тебя какая-то своя инфа?)","{n}, ты заранее знал что ли?","{n}, я такого вообще не ждал"],
	"MOMENTUM":["{n}, не останавливайся!","{n}, о, попёрло!","{n}, вот это разогнался"],
	"ACCOUNTABILITY":["{n}, спасибо что взял на себя","{n}, вовремя включился","{n}, с тобой надёжно"]
}

static func _preferred(voice: Dictionary,groups: Dictionary,axis: String,rng: RandomNumberGenerator) -> String:
	var lines: Array=groups.get(voice.get("persona",{}).get("theme",""),[])
	if lines.is_empty(): return ""
	var preferred:=int(voice.get("speech",{}).get(axis,0))%lines.size()
	return lines[preferred] if rng.randf()<0.65 else lines[rng.randi_range(0,lines.size()-1)]

const PLANS := {
	"ENTRY":["я проверю ближний, второй сразу за мной","закиньте мне за спину, выйду на взрыве","дайте место разогнаться, попробую открыть"],
	"INITIATIVE":["могу забрать первый контакт, кто со мной?","а если сразу двоих на поджим?","давайте я покажусь и вы выйдете на меня"],
	"COORDINATION":["по парам, только спину не забудьте","давайте сначала решим кто кого меняет","один смотрит близко, второй ведёт дальний"],
	"DISCIPLINE":["не тратим всё сразу, оставьте дым на конец","сначала остановим пуш, потом уже сами","по одному углу за раз, успеем"],
	"FEEDBACK":["у кого какой спавн? решим по нему","где видели меньше всего гранат? туда и пойдём","у кого получалось открыть, повторим?"],
	"SUPPORT":["пойду вторым, первую флешку беру на себя","могу подержать спину пока вы проходите","кому дым на выход? кинуть могу издалека"],
	"COMPOSURE":["давайте паузу в начале, без шагов","не ищем дуэль, дождёмся их","сначала дадим им откидать гранаты"],
	"READING":["пошумим и послушаем куда побегут","давайте проверим кто из них пушит","попробуем их на перетяжке поймать"],
	"MOMENTUM":["без паузы, под первую флеш","заберём первый контакт и сразу за ним","сначала быстро, потом полная тишина"],
	"ACCOUNTABILITY":["я начну, вам только разменять","моя задача закрыть спину, куда остальные?","если что, колл по ходу дам я"]
}

static func select(voice: Dictionary,topic: String,same_side: bool,team_channel: bool,rng: RandomNumberGenerator) -> String:
	if not voice.has("match_personal"): return ""
	if topic=="CLUTCH" and not same_side: topic="RIVAL_CLUTCH"
	if topic in ["PLAN","FLASH_CALL","LOSS","TRADE","FLASH","DRY","APOLOGY"] and not (same_side and team_channel): return ""
	if topic=="PRAISE" and not same_side: return ""
	var bank:=choices(voice,topic)
	if not bank.is_empty() and rng.randf()<0.78:
		return bank[rng.randi_range(0,bank.size()-1)]
	if same_side and topic in ["CLUTCH","ACE","EXACT_MULTI","AWP_MULTI","HS_MULTI"] and rng.randf()<0.44:
		return _preferred(voice,HIGHLIGHT,"positive",rng)
	if topic=="PLAN" and rng.randf()<0.68:
		return _preferred(voice,PLANS,"reply",rng)
	if TONE_SLOT.has(topic) and rng.randf()<0.52:
		return TONE.get(voice.get("style",""),TONE.CALM)[TONE_SLOT[topic]]
	return ""

# Prefer interested speakers among eligible accounts, without bypassing
# muting, channel checks, per-player cooldowns or the global message cap.
static func interest(voice: Dictionary,topic: String,same_side: bool) -> float:
	if not voice.has("match_personal"): return 1.0
	var theme: String=voice.get("persona",{}).get("theme","")
	if topic in ["FLASH","TRADE","DEFUSE"] and theme in ["SUPPORT","COORDINATION"]: return 1.65
	if topic in ["DRY","LOSS","MATCH_POINT"] and theme in ["DISCIPLINE","ACCOUNTABILITY","COMPOSURE"]: return 1.6
	if topic in ["AWP_MULTI","SAVE"] and voice.get("catalog_voice",{}).get("role")=="AWP": return 1.65
	if topic in ["ACE","EXACT_MULTI","HS_MULTI"] and theme in ["ENTRY","MOMENTUM","INITIATIVE"]: return 1.5
	if topic=="CLUTCH" and not same_side and theme=="READING": return 1.6
	return 1.0
