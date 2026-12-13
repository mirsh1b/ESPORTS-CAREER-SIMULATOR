extends RefCounted

# Fictional game writing, not real quotations or psychological assessments.
# Public interviews inform a small set of curated communication styles.
const Names = preload("res://scripts/npc_nicknames.gd")
const Streamers = preload("res://scripts/russian_streamers.gd")
const Situations = preload("res://scripts/npc_dialogue_situations.gd")
const Special = preload("res://scripts/special_npc.gd")
const ARCHETYPES := ["CALM","COMPETITIVE","WARM","RESERVED","ANALYTICAL","IMPULSIVE","LOYAL","AMBITIOUS"]
const CURATED := {
	"evilarthas":["RESERVED",36,12,24],
	"deko":["IMPULSIVE",28,55,78],
	"s1mple":["COMPETITIVE",40,55,98],
	"donk":["AMBITIOUS",64,48,98],
	"m0nesy":["WARM",70,73,95],
	"zywoo":["CALM",92,65,91],
	"karrigan":["ANALYTICAL",84,77,93],
	"strogo":["WARM",66,92,76],
	"jame":["ANALYTICAL",91,48,87],
	"niko":["COMPETITIVE",56,64,96],
	"sh1ro":["ANALYTICAL",78,58,92],
	"ropz":["RESERVED",84,50,94],
	"yekindar":["ANALYTICAL",71,73,93],
	"evgeniy25cm":["COMPETITIVE",48,62,92]
}
# Additional streamer archetypes are fictional gameplay choices, not
# sourced assertions about the real people or their private conduct.
const STREAMER_TONES := {"m3wsu":"RESERVED","ct0m":"COMPETITIVE","aunkere":"AMBITIOUS","kelien":"CALM","evelone":"WARM","buster":"WARM","shadowkek":"ANALYTICAL","skywhywalker":"IMPULSIVE","overdrive":"ANALYTICAL","recrent":"CALM","sl4m":"ANALYTICAL","pch3lk1n":"WARM","baz":"COMPETITIVE"}
static func original_name(id: String) -> String:
	if not id.begins_with("npc_") or not id.trim_prefix("npc_").is_valid_int():
		return ""
	var entry := Streamers.lookup_profile(id)
	if not entry.is_empty():
		return str(entry["name"]).to_lower()
	var slot := int(id.trim_prefix("npc_"))
	return Names.for_index(slot).to_lower() if slot>=0 and slot<Names.NAMES.size() else ""

static func media_goal(id: String) -> Array:
	var profile := Streamers.lookup_profile(id)
	return profile.get("media_goal",[]) if bool(profile.get("media_pack_v1",false)) else []

static func traits(id: String) -> Dictionary:
	var profile := Streamers.lookup_profile(id)
	if bool(profile.get("media_pack_v1",false)):
		var media: Variant = profile.get("media_traits",[])
		if media is Array and media.size()>=4 and str(media[0]) in ARCHETYPES:
			return {"style":str(media[0]),"patience":clampi(int(media[1]),0,100),"sociability":clampi(int(media[2]),0,100),"ambition":clampi(int(media[3]),0,100),"curated":true}
	var name := original_name(id)
	var row: Array = CURATED.get(name,[])
	if not row.is_empty():
		return {"style":row[0],"patience":row[1],"sociability":row[2],"ambition":row[3],"curated":true}
	var tone := str(STREAMER_TONES.get(name,ARCHETYPES[posmod((id+":style").hash(),ARCHETYPES.size())]))
	return {"style":tone,"patience":25+posmod((id+":patience").hash(),76),"sociability":25+posmod((id+":social").hash(),76),"ambition":25+posmod((id+":ambition").hash(),76),"curated":false}

static func _has(text: String, words: Array) -> bool:
	for word in words:
		if text.contains(str(word)):
			return true
	return false

static func topic(raw: String) -> String:
	return Situations.classify(raw)

static func _pair(ru: String,_legacy_en: String="") -> Dictionary:
	return {"ru":ru,"en":ru}

static func _pick(options: Array, seed: int) -> String:
	return str(options[posmod(seed,options.size())])

static func _media_line(id: String,topic_key: String,seed: int) -> Dictionary:
	var profile := Streamers.lookup_profile(id)
	var voices: Variant=profile.get("media_dialogue",{})
	if not voices is Dictionary: return {}
	var row: Variant=voices.get(topic_key,{})
	if not row is Dictionary: return {}
	var ru: Variant=row.get("ru",[])
	var en: Variant=row.get("en",[])
	if not ru is Array or ru.is_empty(): return {}
	if not en is Array or en.is_empty(): en=ru
	return {"ru":_pick(ru,seed),"en":_pick(en,seed)}

# Never generate a positive invitation unless the actual party mutation
# has succeeded. These fictional lines describe a recorded game outcome.
static func friend_reply_text(id: String,result: String,serial: int) -> Dictionary:
	var seed := (id+str(serial)+result).hash()
	if result=="FRIEND REQUEST SENT":
		return _pair(_pick(["Заявка пришла. Для начала расскажи, как обычно играешь.","Вижу запрос. Давай пока пообщаемся здесь.","Получил. Не обещаю, что добавлю сразу."],seed))
	match result:
		"LINK ONLY": return _pair("Давай общаться здесь. В друзья на FACEIT можно добавиться отдельно, через профиль.")
		"ALREADY FRIENDS": return _pair("мы уже в друзьях)")
		"REQUEST ALREADY OPEN": return _pair("заявка уже есть, подожди решения")
		"REQUEST COOLDOWN": return _pair("давай не повторять заявку так скоро")
		"DAILY REQUEST LIMIT": return _pair("у тебя лимит заявок, попробуй в другой день")
		"FRIEND LIST FULL": return _pair("список друзей заполнен")
		_: return _pair("сейчас добавить в друзья не получится")

static func party_reply_text(id: String,result: String,status: String,detail: String,serial: int) -> Dictionary:
	if result=="LINK ONLY": return _pair("Можем обсудить катку здесь, но приглашение в пати отправь на FACEIT.")
	if result=="Ты не капитан этой пати.": return _pair("Попроси капитана своей группы пригласить меня.")
	var tone := str(traits(id)["style"])
	var seed := (id+str(serial)+result).hash()
	if original_name(id)=="evilarthas":
		if result=="PARTY INVITATION ACCEPTED": return Special.voice("ACCEPT",seed)
		if result=="PARTY INVITATION DECLINED": return Special.voice("DECLINE",seed)
	var media_topic := ""
	if result=="PARTY INVITATION ACCEPTED": media_topic="PARTY_ACCEPT"
	elif result=="PARTY INVITATION DECLINED": media_topic="PARTY_DECLINE"
	elif result in Situations.CONTEXTS: media_topic="BUSY"
	if not media_topic.is_empty():
		var authored := _media_line(id,media_topic,seed)
		if not authored.is_empty(): return authored
	var brief:=tone in ["IMPULSIVE","RESERVED","COMPETITIVE"]
	if result=="PARTY INVITATION ACCEPTED":
		var ru := ["я в пати. на сколько карт?","зашёл, какая роль свободна?","я с вами. какой план?"] if brief else ["Я в группе. Обсудим роли перед поиском?","Спасибо за приглашение. Сначала сверим, кто на сколько игр?","Зашёл в пати. Есть пожелания по картам?"]
		if original_name(id)=="m0nesy":
			return _pair(_pick(["го бро, я уже в пати)","давай одну, залетел)","окей брат, я в лобби"],seed))
		return _pair(_pick(ru,seed))
	if result=="ALREADY IN PARTY":
		return _pair("я уже в твоей пати")
	if result=="PARTY INVITE COOLDOWN":
		return _pair("я уже ответил, не спамь инвайтами")
	if result=="PARTY ELO GAP TOO LARGE":
		return _pair("не получится, слишком большая разница в эло")
	if result=="PARTY FULL":
		return _pair("у тебя уже фулл пати, места нет")
	if result=="DUPLICATE PLAYER":
		return _pair("этот игрок уже в лобби, второй аккаунт нельзя")
	if result=="RELATIONSHIP STRAINED":
		return _pair("не хочу пока играть вместе, сначала нормально пообщаемся")
	if result=="PARTY INVITATION DECLINED":
		var ru := ["не, пока соло","пас, сорян","сегодня без пати"] if brief else ["Спасибо за приглашение, но я пропущу. Не держи место.","Сейчас не хочу в пати. Давай в другой раз.","Сегодня хочется поиграть одному. Ничего личного."]
		return _pair(_pick(ru,seed))
	if result in Situations.CONTEXTS:
		var context: Array = Situations.CONTEXTS[result]
		var suffix := " ("+detail+")" if not detail.is_empty() else ""
		if original_name(id)=="deko":
			return _pair(_pick(["да бля, занят щас, ","ёпта, не до каток, ","не могу щас, "],seed)+str(context[0])+suffix)
		return _pair(_pick(["Не могу, ","Не жди меня, ","Спасибо, но я пас: "],seed)+str(context[0])+suffix+".")
	return _pair("сейчас не получится собрать пати")

static func reply(id: String, raw: String, status: String, detail: String, bond: Dictionary, authority: float, friend: bool, repeat_count: int, serial: int) -> Dictionary:
	var traits_row := traits(id)
	var tone := str(traits_row["style"])
	var name := original_name(id)
	var key := topic(raw)
	var seed := (id+":"+str(serial)+":"+key).hash()
	var trust := int(bond.get("trust",40))
	var tension := int(bond.get("tension",0))
	var warmth := float(trust)-float(tension)*0.7+authority*0.25+(15.0 if friend else -12.0)
	var terse := tone in ["RESERVED","COMPETITIVE","IMPULSIVE"] or warmth<30.0
	var hard := tone=="IMPULSIVE" and (warmth<48.0 or repeat_count>=2)
	if repeat_count>=3:
		if hard: return _pair("да хватит спамить, ёпта. потом")
		return _pair("Я увидел. Не закидывай сообщениями, отвечу позже.")
	if key=="INSULT":
		return _pair("нормально общайся, потом поговорим" if terse else "Давай без оскорблений. Так разговор не получится.")
	# EvilArthas is deliberately laconic. Never promise an invitation, a win,
	# or an online action that the real social/account system has not performed.
	if name=="evilarthas" and status=="ONLINE":
		var response := Special.voice(key,seed,warmth>=65.0)
		if not response.is_empty(): return response
	# Keep the named fictional personas, but use the topic-aware engine for
	# every ordinary response, including messages sent while busy.
	if name=="deko" and hard and status not in ["ONLINE","PARTY"] and key=="PLAY":
		var context: Array = Situations.CONTEXTS.get(status,Situations.CONTEXTS["OFFLINE"])
		var reason := str(context[0])+(" ("+detail+")" if not detail.is_empty() else "")
		return _pair(_pick(["да бля, занят щас, "+reason,"ёпта, не до каток, "+reason,"да отстань пока, "+reason],seed))
	# A generic greeting or media slogan should not override a more
	# specific question about preparation, timing or the selected role.
	if Situations.question_slot(key,raw)>0:
		return Situations.compose(key,status,detail,tone,seed,warmth,friend,raw)
	var media_topic := key
	if key=="PLAY" and status not in ["ONLINE","PARTY","QUEUED FOR FACEIT"]:
		media_topic="BUSY"
	var authored := _media_line(id,media_topic,seed)
	if not authored.is_empty(): return authored
	if key=="HELLO" and status=="ONLINE" and warmth>=30.0:
		if name=="m0nesy": return _pair("привет бро) всё норм, ты как?")
		if name=="donk": return _pair("ку, норм, ты как?")
		if name=="deko": return _pair("ку, чё хотел")
		if name=="zywoo": return _pair("Привет! Всё хорошо, спасибо.")
	# Personal aspirations only; do not claim a match, invitation or action.
	if key=="GOALS" and status=="ONLINE" and warmth>=30.0:
		var goal := media_goal(id)
		if goal.size()==2:
			return _pair("Моя цель: "+str(goal[0]).to_lower().substr(0,1)+str(goal[0]).substr(1)+".")
	return Situations.compose(key,status,detail,tone,seed,warmth,friend,raw)
