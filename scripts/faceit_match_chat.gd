extends RefCounted

# Match-owned fictional conversation. No calls to the combat RNG or career
# settlement, no network, no ownership disclosure, no fabricated friend action.
const Voice = preload("res://scripts/faceit_match_chat_voice.gd")
const Context = preload("res://scripts/faceit_match_chat_context.gd")
const Delivery = preload("res://scripts/faceit_match_chat_delivery.gd")
const Persona = preload("res://scripts/faceit_match_chat_personas.gd")
const Speech = preload("res://scripts/faceit_match_chat_speech.gd")
const AdvancedVoice = preload("res://scripts/faceit_match_chat_public_voices.gd")
const PressureVoice = preload("res://scripts/faceit_match_chat_pressure_voice.gd")
const SocialVoice = preload("res://scripts/faceit_match_chat_social_voice.gd")
const CatalogVoice = preload("res://scripts/faceit_match_chat_catalog_voice.gd")
const Format = preload("res://scripts/match_score_rules.gd")
const Personality = preload("res://scripts/npc_chat_personality.gd")
const Conversation = preload("res://scripts/match_conversation.gd")
const MatchVoice = preload("res://scripts/match_voice.gd")
const KEY := "_faceit_chat_v1"
const VERSION := 1
const MAX_MESSAGES := 10
# Confirmed sabotage gets a direct, match-owned exchange instead of relying on
# the ordinary low-frequency commentary lottery.
const GRIEF_LINES := [
	"Да, я специально не стал помогать, {name}. И что?",
	"Не собираюсь вытаскивать этот раунд, {name}. Делайте что хотите.",
	"Не командуй мной, {name}, я сам решу, как играть.",
	"Мне плевать на этот раунд. Дальше сами.",
	"Я не буду помогать после таких коллов, {name}.",
	"Пусть раунд уходит, мне всё равно."
]
const GRIEF_REPLY_LINES := [
	"Ты зачем специально раунд сливаешь, {name}?",
	"Ты вообще за нас играешь, {name}? Что это было?",
	"Хватит руинить, раунд ещё можно было забрать.",
	"Ты сейчас специально это сделал, {name}?",
	"С таким саботажем матч не выиграть.",
	"Объясни, зачем ты только что отдал этот раунд, {name}."
]
const ACK_WORDS := ["gl","hf","glhf","gl hf","hi","hello","hey","thanks","thank you","ty","nt","nice","sorry","ку","привет","спасибо","спс","сорян","извини","хорош","найс","удачи"]

static func _rng(state: Dictionary,round_no: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/%d/faceit-chat-v1"%[int(state["seed"]),round_no]).hash()
	return rng

static func _clean(raw: String,limit: int) -> String:
	var out := ""
	for i in range(mini(raw.length(),limit)):
		var ch := raw.unicode_at(i)
		if ch<32 or ch in [127,0x2028,0x2029,0x202d,0x202e,0x2066,0x2067,0x2068,0x2069]: continue
		out+=raw.substr(i,1)
	return out.strip_edges()

static func begin(result: Dictionary,lobby: Dictionary,seed_value: int) -> Dictionary:
	# Old LIVE matches must not acquire invented historic messages on replay.
	if not bool(lobby.get("ranked_grief_v1",false)) or not str(lobby.get("pro_tier","")).is_empty() or bool(lobby.get("pro_trial",false)): return {}
	var frozen: Variant=lobby.get(KEY)
	var board: Array=result.get("scoreboard",[])
	if not frozen is Dictionary or frozen.size()!=10 or board.size()!=10: return {}
	var roster: Array=[]
	var seen := {}
	var human := -1
	var revision := clampi(int(lobby.get("_faceit_chat_revision",1)),1,19)
	for i in range(10):
		var p: Dictionary=board[i]
		var id := str(p.get("id",""))
		var stamp: Variant=frozen.get(id)
		if not stamp is Dictionary or not stamp.has("pro") or not stamp.has("public_pro"): return {}
		if id.is_empty() or seen.has(id) or int(p.get("team",-1))!=int(i>=5): return {}
		seen[id]=true
		if id=="you": human=i
		roster.append({"id":id,"name":_clean(str(p.get("name","")),32),"side":int(p.get("team",-1)),"elo":int(stamp.get("elo",0)),"pro":bool(stamp["pro"]),"public_pro":bool(stamp["public_pro"])})
		if revision>=2 and stamp.get("voice") is Dictionary: roster.back()["voice"]=stamp["voice"].duplicate(true)
		if revision>=3: roster.back()["role"]=str(p.get("role",""))
		if roster.back()["name"].is_empty() or int(roster.back()["side"]) not in [0,1]: return {}
	var state := {"seed":seed_value,"roster":roster,"human":human,"rows":[],"traits":{},"party_groups":lobby.get("party_groups",[]),"party_ids":lobby.get("party_ids",[])}
	state["revision"]=revision
	var rng := _rng(state,0)
	state["limit"]=rng.randi_range(8,MAX_MESSAGES)
	result["match_chat_version"]=VERSION
	if revision>=2: result["match_chat_revision"]=revision
	result["match_chat_limit"]=state["limit"]
	result["match_chat"]=state["rows"]
	_warmup(state,rng)
	return state

static func _traits(state: Dictionary,actor: int) -> Dictionary:
	var cache: Dictionary=state["traits"]
	if not cache.has(actor):
		var p: Dictionary=state["roster"][actor]
		cache[actor]=p["voice"] if p.get("voice") is Dictionary else Personality.traits(str(p["id"]))
	return cache[actor]

static func _same_party(state: Dictionary,a: int,b: int) -> bool:
	var first: String=state["roster"][a]["id"]
	var second: String=state["roster"][b]["id"]
	for group in state["party_groups"]:
		if group is Array and first in group and second in group: return true
	return (first=="you" and second in state["party_ids"]) or (second=="you" and first in state["party_ids"])

static func _available(state: Dictionary,actor: int,round_no: int,quoted_serial: int=0) -> bool:
	if actor==int(state["human"]): return false
	var count := 0
	var id: String=state["roster"][actor]["id"]
	for raw in state["rows"]:
		if raw["speaker_id"]!=id: continue
		count+=1
		# A human can ask about a fresh remark. Never chain exceptions for replies.
		if quoted_serial>0 and raw.serial==quoted_serial and raw.kind!="ACK" and round_no>raw.round: continue
		if round_no-int(raw["round"])<4: return false
	return count<3

static func _recent_topic(state: Dictionary,topic: String,round_no: int) -> bool:
	for raw in state["rows"]:
		if raw["kind"]==topic and round_no-int(raw["round"])<5: return true
	return false

static func _speaker(state: Dictionary,target: int,channel: String,topic: String,round_no: int,rng: RandomNumberGenerator) -> int:
	var roster: Array=state["roster"]
	var candidates: Array[int]=[]
	var weights: Array[float]=[]
	var total := 0.0
	for i in range(10):
		if i==target or not _available(state,i,round_no): continue
		if channel=="TEAM" and roster[i]["side"]!=roster[target]["side"]: continue
		if int(state.get("revision",1))>=18 and topic in ["FINISH_WIN","FINISH_LOSS"] and roster[i].side!=roster[target].side: continue
		if topic=="FAN" and (bool(roster[i]["pro"]) or _same_party(state,i,target)): continue
		if int(state.get("revision",1))>=2 and topic=="FAN" and not bool(roster[target]["public_pro"]): continue
		var traits := _traits(state,i)
		var style := str(traits["style"])
		var weight := 0.20+float(traits["sociability"])*0.012
		if style=="RESERVED": weight*=0.45
		if topic in ["LOSS","CLOSE"] and style=="IMPULSIVE": weight*=1.6
		if topic in ["FLASH","TRADE","SAVE"] and style in ["ANALYTICAL","LOYAL"]: weight*=1.5
		if topic=="FAN":
			weight*=0.5+float(traits["ambition"])*0.012
			if int(roster[target]["elo"])-int(roster[i]["elo"])>800: weight*=1.5
		if topic in ["CLUTCH","ACE","MULTI"] and roster[i]["side"]==roster[target]["side"]: weight*=1.5
		if int(state.get("revision",1))>=3:
			weight*=Delivery.weight(roster[i],traits,topic,channel,roster[i]["side"]==roster[target]["side"])
			if topic in ["LOSS","DRY"]: weight*=lerpf(1.25,0.75,float(traits.get("patience",50))/100.0)
			if _same_party(state,i,target) and topic!="FAN": weight*=1.35
		if int(state.get("revision",1))>=4: weight*=Persona.weight(traits,topic,channel,_same_party(state,i,target))
		if int(state.get("revision",1))>=9: weight*=SocialVoice.weight(traits,topic,roster[i]["side"]==roster[target]["side"],_same_party(state,i,target))
		if int(state.revision)>=19: weight*=MatchVoice.interest(traits,topic,roster[i].side==roster[target].side)
		candidates.append(i)
		weights.append(weight)
		total+=weight
	if candidates.is_empty(): return -1
	var roll := rng.randf()*total
	for i in range(candidates.size()):
		roll-=weights[i]
		if roll<=0.0: return candidates[i]
	return candidates.back()

static func _append(state: Dictionary,actor: int,target: int,channel: String,kind: String,round_no: int,words: Dictionary,reply_to: int=0) -> bool:
	var rows: Array=state["rows"]
	if rows.size()>=int(state["limit"]): return false
	for row in rows:
		if row.get("ru","")==words["ru"]:
			# Human messages may repeat in a later round; NPC phrases still
			# deduplicate. Older revisions retain their original semantics.
			if int(state.get("revision",1))<17 or kind!="PLAYER": return false
	var p: Dictionary=state["roster"][actor]
	var other: String="" if target<0 else str(state["roster"][target]["id"])
	rows.append({"serial":rows.size()+1,"round":round_no,"speaker_id":p["id"],"name":p["name"],"side":p["side"],"channel":channel,"kind":kind,"target_id":other,"reply_to":reply_to,"ru":words["ru"],"en":words["ru"]})
	return true

static func _append_grief_line(state: Dictionary,actor: int,target: int,kind: String,round_no: int,recipient: String,lines: Array,rng: RandomNumberGenerator,reply_to: int=0) -> int:
	if lines.is_empty(): return -1
	var start := rng.randi_range(0,lines.size()-1)
	for offset in range(lines.size()):
		var line := str(lines[(start+offset)%lines.size()]).replace("{name}",recipient)
		var serial: int = state["rows"].size()+1
		if _append(state,actor,target,"ALL",kind,round_no,{"ru":line,"en":line},reply_to):
			return serial
	return -1


static func _record_grief_event(state: Dictionary,result: Dictionary,entry: Dictionary,event: Dictionary,final: bool) -> bool:
	if state.is_empty() or bool(state.get("grief_recorded",false)): return false
	var roster: Array=state.get("roster",[])
	if roster.size()!=10: return false
	var actor := int(event.get("actor",-1))
	var target := int(event.get("target",-1))
	if actor<0 or actor>=10 or target<0 or target>=10 or actor==target: return false
	var speaker: Dictionary=roster[actor]
	var victim: Dictionary=roster[target]
	if str(speaker.get("id","")) in ["","you"] or str(victim.get("id","")) in ["","you"]: return false
	if int(speaker.get("side",-1))!=int(victim.get("side",-2)): return false
	var number := int(entry.get("number",0))
	if number<1: return false
	var rows: Array=state["rows"]
	# Preserve a final-round reaction. If the ordinary 8–10 line budget is full,
	# a confirmed incident expands it rather than silently disappearing.
	var required_limit := rows.size()+2+int(not final)
	var limit := maxi(int(state.get("limit",MAX_MESSAGES)),required_limit)
	state["limit"]=limit
	result["match_chat_limit"]=limit
	var rng := _rng(state,number)
	var speaker_name := str(speaker.get("name",""))
	var victim_name := str(victim.get("name",""))
	var modern := int(state.get("revision",1))>=18
	var first_serial := _append_grief_line(state,actor,target,"GRIEF",number,victim_name,Conversation.GRIEF if modern else GRIEF_LINES,rng)
	if first_serial<0:
		var fallback := "Да, %s, я специально не стал помогать. И что?"%victim_name
		first_serial=rows.size()+1
		if not _append(state,actor,target,"ALL","GRIEF",number,{"ru":fallback,"en":fallback}): return false
	var reply_serial := _append_grief_line(state,target,actor,"GRIEF_REPLY",number,speaker_name,Conversation.OBJECTION if modern else GRIEF_REPLY_LINES,rng,first_serial)
	if reply_serial<0:
		var fallback_reply := "Ты специально сливаешь раунд, %s? Я всё видел."%speaker_name
		reply_serial=rows.size()+1
		if not _append(state,target,actor,"ALL","GRIEF_REPLY",number,{"ru":fallback_reply,"en":fallback_reply},first_serial): return false
	state["grief_recorded"]=true
	result["match_chat_grief_recorded"]=true
	result["match_chat_grief_round"]=number
	event["chat_serial"]=first_serial
	event["chat_reply_serial"]=reply_serial
	return true


static func _say(state: Dictionary,target: int,channel: String,topic: String,round_no: int,rng: RandomNumberGenerator,reply_to: int=0,facts: Dictionary={}) -> bool:
	if target<0 or target>=10 or _recent_topic(state,topic,round_no): return false
	var actor := _speaker(state,target,channel,topic,round_no,rng)
	if actor<0: return false
	var style := str(_traits(state,actor)["style"])
	var name: String=state["roster"][target]["name"]
	if int(state.get("revision",1))>=18:
		var speaker: Dictionary=state.roster[actor]
		var teammate: bool=speaker.side==state.roster[target].side
		if not teammate and topic in ["HALF","CLOSE"]:
			facts=facts.duplicate()
			var score := str(facts.get("score","")).split(":")
			score.reverse()
			facts.score=":".join(score)
		for attempt in 3:
			var line := Conversation.moment(_traits(state,actor),topic,name,facts,teammate,_same_party(state,actor,target),speaker.role,rng,int(state.revision)>=19,channel=="TEAM")
			if _append(state,actor,target,channel,topic,round_no,line,reply_to): return true
		return false
	# V6 chooses the actual core sentence from the frozen individual lexicon.
	# Older replays retain the old RNG and composition paths.
	if int(state.get("revision",1))>=10:
		var teammate: bool=state["roster"][actor]["side"]==state["roster"][target]["side"]
		var catalog_words := CatalogVoice.moment(_traits(state,actor),topic,channel,name,rng,facts,_same_party(state,actor,target),teammate,int(state["roster"][actor]["side"]),state.get("voice_context",{}))
		return _append(state,actor,target,channel,topic,round_no,catalog_words,reply_to)
	if int(state.get("revision",1))>=9:
		var same_side: bool=state["roster"][actor]["side"]==state["roster"][target]["side"]
		var social_words := SocialVoice.moment(_traits(state,actor),topic,channel,name,rng,facts,_same_party(state,actor,target),same_side,int(state["roster"][actor]["side"]),state.get("voice_context",{}))
		return _append(state,actor,target,channel,topic,round_no,social_words,reply_to)
	if int(state.get("revision",1))>=8:
		var pressure_words := PressureVoice.moment(_traits(state,actor),topic,channel,name,rng,facts,_same_party(state,actor,target),int(state["roster"][actor]["side"]),state.get("voice_context",{}))
		return _append(state,actor,target,channel,topic,round_no,pressure_words,reply_to)
	if int(state.get("revision",1))>=7:
		var advanced_words := AdvancedVoice.moment(_traits(state,actor),topic,channel,name,rng,facts,_same_party(state,actor,target))
		return _append(state,actor,target,channel,topic,round_no,advanced_words,reply_to)
	if int(state.get("revision",1))>=6:
		var spoken := Speech.moment(_traits(state,actor),topic,channel,name,rng,facts,_same_party(state,actor,target))
		return _append(state,actor,target,channel,topic,round_no,spoken,reply_to)
	var words := Context.moment(topic,style,name,rng,channel,facts) if int(state.get("revision",1))>=2 else Voice.render(topic,style,name,rng,channel)
	if int(state.get("revision",1))>=3 and topic=="FAN": words=Delivery.fan(name,_traits(state,actor),rng)
	if int(state.get("revision",1))>=3:
		words=Delivery.decorate(words,state["roster"][actor],_traits(state,actor),topic,channel,rng)
	if int(state.get("revision",1))>=5:
		words=Persona.render_v5(words,_traits(state,actor),topic,channel,name,rng,_same_party(state,actor,target))
	elif int(state.get("revision",1))>=4: words=Persona.render(words,_traits(state,actor),topic,channel,name,rng,_same_party(state,actor,target))
	return _append(state,actor,target,channel,topic,round_no,words,reply_to)

static func _warmup(state: Dictionary,rng: RandomNumberGenerator) -> void:
	var targets: Array[int]=[]
	for i in range(10):
		if bool(state["roster"][i]["public_pro"]): targets.append(i)
	var chance := 0.68 if int(state.get("revision",1))<3 else 0.45
	if int(state.get("revision",1))>=17: chance=0.20
	if not targets.is_empty() and rng.randf()<chance:
		var target := targets[rng.randi_range(0,targets.size()-1)]
		if _say(state,target,"ALL","FAN",0,rng): return
	if rng.randf()<0.36:
		_say(state,rng.randi_range(0,9),"ALL","HELLO",0,rng)

# A named recipient may reply to an actual earlier message. The reply never
# fabricates a friend request or assumes an unseen opponent team conversation.
static func _reply_to_npc(state: Dictionary,last: Dictionary,number: int,rng: RandomNumberGenerator) -> bool:
	if last.get("kind") not in ["FAN","HELLO","CLUTCH","ACE","MULTI","FLASH","TRADE","DEFUSE","GG"]: return false
	if number-int(last.get("round",0))>3 or _recent_topic(state,"ACK",number): return false
	var roster: Array=state["roster"]
	var actor := -1
	var target := -1
	for i in range(roster.size()):
		if roster[i]["id"]==last.get("target_id"): actor=i
		if roster[i]["id"]==last.get("speaker_id"): target=i
	if actor<0 or target<0 or not _available(state,actor,number): return false
	var channel := str(last["channel"])
	if channel=="TEAM" and roster[actor]["side"]!=roster[target]["side"]: return false
	var traits := _traits(state,actor)
	var chance := 0.18+float(traits["sociability"])*0.004
	if last["kind"]=="FAN": chance*=0.80
	if rng.randf()>=chance: return false
	var words := Voice.render("ACK",str(traits["style"]),str(roster[target]["name"]),rng,channel)
	return _append(state,actor,target,channel,"ACK",number,words,int(last["serial"]))

static func _add_candidate(candidates: Array,topic: String,target: int,channel: String) -> void:
	if target>=0 and target<10: candidates.append([topic,target,channel])

static func _side_target(side: int,rng: RandomNumberGenerator) -> int:
	return side*5+rng.randi_range(0,4)

static func _acknowledgeable(text: String) -> bool:
	var normalized := text.to_lower().strip_edges().trim_suffix("!").trim_suffix(".").trim_suffix(")")
	return normalized in ACK_WORDS

# A mention is a literal account nickname, never a hidden physical identity.
# Ambiguous identical handles and unmatched explicit @mentions are not guessed.
static func _mention(state: Dictionary,text: String,channel: String) -> int:
	var normalized := text.to_lower()
	var roster: Array=state["roster"]
	var human := int(state["human"])
	var found := -1
	for i in range(roster.size()):
		if i==human: continue
		if channel=="TEAM" and roster[i]["side"]!=roster[human]["side"]: continue
		var token := "@"+str(roster[i]["name"]).to_lower()
		var at := normalized.find(token)
		if at<0: continue
		if at>0 and normalized.substr(at-1,1) not in [" ","(",",",":",";"]: continue
		var end := at+token.length()
		if end<normalized.length() and normalized.substr(end,1) not in [" ","!",".",",","?",":",";",")"]: continue
		if found>=0: return -2
		found=i
	return -2 if found<0 and normalized.contains("@") else found

static func _intent(raw: String) -> String:
	var normalized := raw.to_lower()
	for mark in [".",",","!","?",";",":","(",")","-"]:
		normalized=normalized.replace(mark," ")
	# Ignore addressed nickname tokens, so a nickname alone cannot be a topic.
	var words := PackedStringArray()
	for token in normalized.split(" ",false):
		if not token.begins_with("@"): words.append(token)
	var text := " "+" ".join(words)+" "
	var topics := {
		"FRIEND":["в друзья","добавь","add me","friend request"],
		"APOLOGY":["сорян","извини","прости","sorry","my bad"],
		"THANKS":["спасибо","спс","thanks","thank you","ty"],
		"PRAISE":["найс","nice","красава","красавчик","хорош","респект","well played","wp","nt"],
		"HELLO":["ку","привет","hello","hi","hey","gl hf","glhf","удачи"],
		"ENCOURAGE":["не сдаёмся","не сдаемся","играем дальше","не тильтуем","keep going","don't give up"]
	}
	# Do not convert an insult or arbitrary tactical request into a fake positive reply.
	for word in ["дебил","идиот","лох","заткнись","мразь","бот","idiot","stupid","shut up","trash","moron","ez"]:
		if text.contains(" "+word+" "): return ""
	for topic in topics:
		for phrase in topics[topic]:
			if text.contains(" "+str(phrase)+" "): return topic
	return ""


# Revision 17: resolve a single literal nickname, including spaces, dots,
# dashes and Cyrillic. Ambiguous, multiple or unknown explicit mentions
# must not accidentally summon a different NPC. No regex or hidden IDs.
static func _mention_v17(state: Dictionary,raw: String,channel: String) -> Dictionary:
	var text := raw.to_lower()
	var at := text.find("@")
	if at<0: return {"actor":-1,"body":raw}
	if at>0 and text.substr(at-1,1) not in [" ","(",",",":",";"]: return {"actor":-2,"body":raw}
	var roster: Array=state["roster"]
	var human := int(state["human"])
	if human<0 or human>=roster.size(): return {"actor":-2,"body":raw}
	var actor := -1
	var length := 0
	var ambiguous := false
	for j in range(roster.size()):
		if j==human: continue
		if channel=="TEAM" and roster[j]["side"]!=roster[human]["side"]: continue
		var token := "@"+str(roster[j]["name"]).to_lower()
		if not text.substr(at).begins_with(token): continue
		var end := at+token.length()
		if end<text.length() and text.substr(end,1) not in [" ","!",".",",","?",":",";",")"]: continue
		if token.length()>length:
			actor=j
			length=token.length()
			ambiguous=false
		elif token.length()==length:
			ambiguous=true
	if actor<0 or ambiguous: return {"actor":-2,"body":raw}
	var body := raw.substr(0,at)+" "+raw.substr(at+length)
	if body.contains("@"): return {"actor":-2,"body":raw}
	return {"actor":actor,"body":body.strip_edges()}

static func _intent_v17(raw: String) -> String:
	# Strip punctuation after the literal mention was removed, not before.
	# Avoid optimistic acknowledgements of arbitrary, mixed or negative text.
	var normalized := raw.to_lower()
	for mark in [".",",","!","?",";",":","(",")","-"]:
		normalized=normalized.replace(mark," ")
	var text := " "+" ".join(normalized.split(" ",false))+" "
	for word in ["дебил","идиот","лох","заткнись","мразь","бот","idiot","stupid","shut up","trash","moron","ez","блять","бля","нахуй","fuck","fucking","shit"]:
		if text.contains(" "+word+" "): return ""
	# These exact idioms contain a negation but are positive by construction.
	for phrase in ["не сдаёмся","не сдаемся","не тильтуем","don't give up","dont give up"]:
		if text.strip_edges()==phrase: return "ENCOURAGE"
	for negation in ["не","нет","никакой","никогда","not","no","never","don't","dont","but","но","хотя","without","без"]:
		if text.contains(" "+negation+" "): return ""
	return _intent(text)

static func _already_replied(rows: Array,serial: int) -> bool:
	for row in rows:
		if int(row.get("reply_to",0))==serial: return true
	return false

static func _reply_v2(state: Dictionary,number: int,rng: RandomNumberGenerator,quoted_only: bool=false) -> bool:
	var rows: Array=state["rows"]
	var modern := int(state.get("revision",1))>=18
	var recent := _recent_topic(state,"ACK",number)
	if recent and not modern: return false
	var roster: Array=state["roster"]
	for i in range(rows.size()-1,-1,-1):
		var last: Dictionary=rows[i]
		var age := number-int(last["round"])
		if age>3: break
		if age<1 or _already_replied(rows,int(last["serial"])): continue
		var kind := str(last["kind"])
		var quoted := int(last.get("reply_to",0)) if modern and kind=="PLAYER" else 0
		if quoted_only and (quoted<=0 or age!=1): continue
		if modern and kind!="PLAYER" and (recent or _recent_topic(state,"PLAYER",number)): continue
		var channel := str(last["channel"])
		var actor := -1
		var target := -1
		var topic := ""
		for j in range(roster.size()):
			if roster[j]["id"]==last["speaker_id"]: target=j
			if roster[j]["id"]==last.get("target_id",""): actor=j
		if target<0: continue
		if kind=="PLAYER":
			if int(state.get("revision",1))>=17:
				var addressed := _mention_v17(state,str(last["ru"]),channel)
				if int(addressed["actor"])==-2: continue
				topic=Conversation.intent(addressed.body,channel) if modern else _intent_v17(str(addressed["body"]))
			else:
				topic=_intent(str(last["ru"]))
			if topic.is_empty(): continue
			if modern and age>1 and topic in ["DROP","FLASH_CALL","PLAN","CHECK"]: continue
			if bool(last.get("ambiguous_mention",false)): continue
			# A private friendship request requires a specific recipient.
			if actor<0 and topic=="FRIEND": continue
			if actor<0: actor=_speaker(state,target,channel,"ACK",number,rng)
		elif kind=="FAN": topic="FAN"
		elif kind=="HELLO": topic="HELLO"
		elif kind in ["CLUTCH","ACE","MULTI","EXACT_MULTI","DEFUSE","AWP_MULTI","HS_MULTI","PLANT"]: topic="PRAISE"
		elif kind in ["FLASH","TRADE"]: topic="HELP"
		elif kind in ["LOSS","DRY","COMEBACK"] and not modern: topic="ENCOURAGE"
		if topic.is_empty() or actor<0 or actor==target or not _available(state,actor,number,quoted): continue
		if channel=="TEAM" and roster[actor]["side"]!=roster[target]["side"]: continue
		var traits := _traits(state,actor)
		var chance := 0.18+float(traits["sociability"])*0.004
		if kind=="PLAYER": chance=0.56+float(traits["sociability"])*0.003
		if str(traits["style"])=="RESERVED": chance*=0.65
		if int(state.get("revision",1))>=4: chance*=Persona.response_factor(traits)
		if rng.randf()>=chance: continue
		var words: Dictionary
		if modern:
			words=Conversation.reply(traits,topic,kind,roster[target].name,roster[actor].side==roster[target].side,_same_party(state,actor,target),rng,roster[actor].role,channel=="TEAM",int(state.revision)>=19)
		elif int(state.get("revision",1))>=10:
			words=CatalogVoice.reply(traits,topic,channel,str(roster[target]["name"]),rng,_same_party(state,actor,target),roster[actor]["side"]==roster[target]["side"])
		elif int(state.get("revision",1))>=9:
			words=SocialVoice.reply(traits,topic,channel,str(roster[target]["name"]),rng,_same_party(state,actor,target),roster[actor]["side"]==roster[target]["side"])
		elif int(state.get("revision",1))>=8:
			words=PressureVoice.reply(traits,topic,channel,str(roster[target]["name"]),rng,_same_party(state,actor,target))
		elif int(state.get("revision",1))>=7:
			words=AdvancedVoice.reply(traits,topic,channel,str(roster[target]["name"]),rng,_same_party(state,actor,target))
		elif int(state.get("revision",1))>=6:
			words=Speech.reply(traits,topic,channel,str(roster[target]["name"]),rng,_same_party(state,actor,target))
		else:
			words=Context.reply(topic,str(traits["style"]),str(roster[target]["name"]),rng,channel)
			if int(state.get("revision",1))>=5:
				words=Persona.reply_v5(words,traits,topic,channel,str(roster[target]["name"]),rng,_same_party(state,actor,target))
		if _append(state,actor,target,channel,"ACK",number,words,int(last["serial"])): return true
	return false

static func can_send(result: Dictionary) -> bool:
	if int(result.get("match_chat_version",0))!=VERSION: return false
	var rows: Array=result.get("match_chat",[])
	var human_present := false
	for p in result.get("scoreboard",[]):
		if p is Dictionary and p.get("id")=="you":
			human_present=true
			break
	if not human_present: return false
	if rows.size()>=int(result.get("match_chat_limit",MAX_MESSAGES)): return false
	var number: int=result.get("rounds",[]).size()
	for row in rows:
		if row.get("kind")=="PLAYER" and int(row.get("round",-1))==number: return false
	return true

static func player_message(state: Dictionary,result: Dictionary,raw: String,channel: String,reply_to: int=0) -> bool:
	if state.is_empty() or int(state["human"])<0 or channel not in ["ALL","TEAM"]: return false
	var text := _clean(raw,120)
	if text.is_empty(): return false
	var round_no: int=result.get("rounds",[]).size()
	for row in state["rows"]:
		if row["kind"]=="PLAYER" and int(row["round"])==round_no: return false
	if int(state.get("revision",1))>=2:
		var mention := int(_mention_v17(state,text,channel)["actor"]) if int(state.get("revision",1))>=17 else _mention(state,text,channel)
		if reply_to!=0:
			if reply_to<1 or reply_to>state.rows.size() or mention<0: return false
			var parent: Dictionary=state.rows[reply_to-1]
			if parent.serial!=reply_to or parent.channel!=channel or parent.speaker_id!=state.roster[mention].id: return false
			if channel=="TEAM" and parent.side!=state.roster[state.human].side: return false
		if not _append(state,int(state["human"]),mention if mention>=0 else -1,channel,"PLAYER",round_no,{"ru":text,"en":text},reply_to): return false
		if mention==-2: state["rows"].back()["ambiguous_mention"]=true
		return true
	return _append(state,int(state["human"]),-1,channel,"PLAYER",round_no,{"ru":text,"en":text})

# An entry is already settled: the native and GDScript combat paths produce
# the same event ledger. The chat observes it, never inserts combat events.
static func advance(state: Dictionary,result: Dictionary,entry: Dictionary,final: bool) -> void:
	if state.is_empty(): return
	for raw in entry.get("events",[]):
		if raw is Dictionary and str(raw.get("type",""))=="grief":
			if _record_grief_event(state,result,entry,raw,final): return
			break
	if int(state.get("revision",1))>=2:
		_advance_v2(state,result,entry,final)
		return
	var rows: Array=state["rows"]
	var cap := int(state["limit"])
	if rows.size()>=cap: return
	var number := int(entry.get("number",0))
	if number<1: return
	# Keep one slot free for the human's own message until the final round.
	if not final and int(state["human"])>=0 and rows.size()>=cap-1: return
	for raw in rows:
		if raw["kind"]!="PLAYER" and number-int(raw["round"])<(1 if final else 2): return
	var rng := _rng(state,number)
	if final:
		_say(state,rng.randi_range(0,9),"ALL","GG",number,rng)
		return
	if not rows.is_empty():
		var last: Dictionary=rows.back()
		if last["kind"]=="PLAYER" and number-int(last["round"])<=2 and _acknowledgeable(str(last["ru"])) and rng.randf()<0.75:
			if _say(state,int(state["human"]),str(last["channel"]),"ACK",number,rng,int(last["serial"])): return
		if _reply_to_npc(state,last,number,rng): return
	var candidates: Array=[]
	var delta: Array=entry.get("player_rounds",[])
	for i in range(mini(10,delta.size())):
		if not delta[i] is Dictionary: continue
		var kills := int(delta[i].get("kills",0))
		if kills>=5: _add_candidate(candidates,"ACE",i,"ALL")
	for e in entry.get("events",[]):
		var actor := int(e.get("actor",-1))
		if e.get("type")=="clutch": _add_candidate(candidates,"CLUTCH",actor,"ALL")
	for i in range(mini(10,delta.size())):
		if delta[i] is Dictionary and int(delta[i].get("kills",0)) in [3,4]: _add_candidate(candidates,"MULTI",i,"ALL" if rng.randf()<0.4 else "TEAM")
	var winner := 0 if entry.get("winner")=="YOU" else 1
	var loser := 1-winner
	if str(entry.get("note","")).contains("ECO UPSET"): _add_candidate(candidates,"ECO",_side_target(winner,rng),"TEAM")
	for e in entry.get("events",[]):
		var actor := int(e.get("actor",-1))
		match str(e.get("type","")):
			"defuse": _add_candidate(candidates,"DEFUSE",actor,"ALL" if rng.randf()<0.3 else "TEAM")
			"flash": _add_candidate(candidates,"FLASH",actor,"TEAM")
			"kill":
				if bool(e.get("trade",false)): _add_candidate(candidates,"TRADE",actor,"TEAM")
			"save": _add_candidate(candidates,"SAVE",actor,"TEAM")
	var rounds: Array=result.get("rounds",[])
	if rounds.size()>=3 and rounds[-2].get("winner")==entry.get("winner") and rounds[-3].get("winner")==entry.get("winner"):
		_add_candidate(candidates,"STREAK",_side_target(winner,rng),"TEAM")
	if number>=8 and absi(int(entry.get("our_score",0))-int(entry.get("enemy_score",0)))<=1:
		_add_candidate(candidates,"CLOSE",rng.randi_range(0,9),"ALL")
	_add_candidate(candidates,"LOSS",_side_target(loser,rng),"TEAM")
	if rng.randf()>(0.72 if candidates.size()>1 else 0.40): return
	# Prefer a concrete noteworthy moment over generic reactions. A cooldown
	# on topics prevents repeating the same motif every eligible round.
	for candidate in candidates:
		if _say(state,int(candidate[1]),str(candidate[2]),str(candidate[0]),number,rng): return

# Revision 2 only. Preserve revision-1 LIVE replay without retroactive text.
static func _fact_candidate(candidates: Array,topic: String,target: int,channel: String,score_text: String,extra: Dictionary={}) -> void:
	if target<0 or target>=10: return
	var facts := {"score":score_text}
	facts.merge(extra)
	candidates.append([topic,target,channel,facts])

static func _score(entry: Dictionary,side: int) -> String:
	var a := int(entry.get("our_score",0))
	var b := int(entry.get("enemy_score",0))
	return "%d:%d"%[a,b] if side==0 else "%d:%d"%[b,a]

static func _advance_v2(state: Dictionary,result: Dictionary,entry: Dictionary,final: bool) -> void:
	var rows: Array=state["rows"]
	var cap := int(state["limit"])
	var number := int(entry.get("number",0))
	if number<1 or rows.size()>=cap: return
	# Keep one slot for the human and one for the end-game reaction whenever possible.
	var reserve := 0 if final else (2 if int(state["human"])>=0 else 1)
	if rows.size()>=cap-reserve: return
	var rng := _rng(state,number)
	var winner := 0 if entry.get("winner")=="YOU" else 1
	var loser := 1-winner
	var winner_score := _score(entry,winner)
	var loser_score := _score(entry,loser)
	var rounds: Array=result.get("rounds",[])
	if int(state.get("revision",1))>=8: state["voice_context"]=PressureVoice.context(rounds,entry)
	var delta: Array=entry.get("player_rounds",[])
	var candidates: Array=[]
	var critical := false
	for i in range(mini(10,delta.size())):
		if delta[i] is Dictionary and int(delta[i].get("kills",0))>=5:
			_fact_candidate(candidates,"ACE",i,"ALL",_score(entry,int(i>=5)))
			critical=true
	for e in entry.get("events",[]):
		var actor := int(e.get("actor",-1))
		if e.get("type")=="clutch" and actor>=0 and actor<10:
			_fact_candidate(candidates,"CLUTCH",actor,"ALL",winner_score)
			critical=true
	for raw in rows:
		if raw["kind"]!="PLAYER" and number-int(raw["round"])<(1 if final or critical else 2):
			if int(state.revision)>=18 and number-int(raw["round"])==1:
				_reply_v2(state,number,rng,true)
			return
	# An actual deciding ace or clutch takes priority over a generic GG.
	if final:
		for candidate in candidates:
			if _say(state,int(candidate[1]),str(candidate[2]),str(candidate[0]),number,rng,0,candidate[3]): return
		var side := winner if rng.randf()<0.65 else loser
		var topic := "FINISH_WIN" if side==winner else "FINISH_LOSS"
		var scope := "ALL" if int(state.revision)>=18 else "TEAM"
		_say(state,_side_target(side,rng),scope,topic,number,rng,0,{"score":_score(entry,side)})
		return
	if not critical and _reply_v2(state,number,rng): return
	for i in range(mini(10,delta.size())):
		if not delta[i] is Dictionary: continue
		var kills := int(delta[i].get("kills",0))
		if kills in [3,4]: _fact_candidate(candidates,"EXACT_MULTI",i,"ALL" if rng.randf()<0.3 else "TEAM",_score(entry,int(i>=5)),{"kills":kills})
	if int(state.get("revision",1))>=3:
		# Only actual weapon/headshot events from this round; no assumptions
		# about where a player stood or what an opponent privately knew.
		var awp := [0,0,0,0,0,0,0,0,0,0]
		var headshots := [0,0,0,0,0,0,0,0,0,0]
		for e in entry.get("events",[]):
			var actor := int(e.get("actor",-1))
			if actor<0 or actor>=10: continue
			if e.get("type")=="kill":
				if e.get("weapon")=="AWP": awp[actor]+=1
				if bool(e.get("headshot",false)): headshots[actor]+=1
			elif e.get("type")=="plant":
				_fact_candidate(candidates,"PLANT",actor,"TEAM",_score(entry,int(actor>=5)))
		for i in range(10):
			if awp[i]>=2: _fact_candidate(candidates,"AWP_MULTI",i,"ALL",_score(entry,int(i>=5)),{"kills":awp[i]})
			if headshots[i]>=2: _fact_candidate(candidates,"HS_MULTI",i,"ALL",_score(entry,int(i>=5)),{"kills":headshots[i]})
	var version := Format.version_of(result)
	var half := Format.half(version)
	if number==Format.regulation(version) and int(entry.get("our_score",0))==int(entry.get("enemy_score",0)):
		var target := rng.randi_range(0,9)
		_fact_candidate(candidates,"OVERTIME",target,"ALL",_score(entry,int(target>=5)))
	if number==half:
		var target := rng.randi_range(0,9)
		_fact_candidate(candidates,"HALF",target,"ALL",_score(entry,int(target>=5)))
	# Only an actual first transition to a match point, not every leading round.
	if rounds.size()>=2:
		var old: Dictionary=rounds[-2]
		var lead := int(entry.get("our_score",0)) if winner==0 else int(entry.get("enemy_score",0))
		var trailing := int(entry.get("enemy_score",0)) if winner==0 else int(entry.get("our_score",0))
		var old_lead := int(old.get("our_score",0)) if winner==0 else int(old.get("enemy_score",0))
		var old_trailing := int(old.get("enemy_score",0)) if winner==0 else int(old.get("our_score",0))
		if Format.finished(lead+1,trailing,version) and not Format.finished(old_lead+1,old_trailing,version):
			_fact_candidate(candidates,"MATCH_POINT",_side_target(winner,rng),"TEAM",winner_score)
	if str(entry.get("note","")).contains("ECO UPSET"):
		_fact_candidate(candidates,"ECO",_side_target(winner,rng),"TEAM",winner_score)
	# A comeback needs a real >=4-round deficit within the last eight rounds.
	if int(entry.get("our_score",0))==int(entry.get("enemy_score",0)) and rounds.size()>=5:
		for j in range(rounds.size()-2,maxi(-1,rounds.size()-9),-1):
			var old: Dictionary=rounds[j]
			var deficit := int(old.get("enemy_score",0))-int(old.get("our_score",0))
			if winner==1: deficit=-deficit
			if deficit>=4:
				_fact_candidate(candidates,"COMEBACK",_side_target(winner,rng),"TEAM",winner_score,{"previous":_score(old,winner)})
				break
	for e in entry.get("events",[]):
		var actor := int(e.get("actor",-1))
		if actor<0 or actor>=10: continue
		var actor_score := winner_score if int(actor>=5)==winner else loser_score
		match str(e.get("type","")):
			"defuse": _fact_candidate(candidates,"DEFUSE",actor,"TEAM",actor_score)
			"flash": _fact_candidate(candidates,"FLASH",actor,"TEAM",actor_score)
			"kill":
				if bool(e.get("trade",false)): _fact_candidate(candidates,"TRADE",actor,"TEAM",actor_score)
			"save": _fact_candidate(candidates,"SAVE",actor,"TEAM",actor_score)
	if rounds.size()>=3 and rounds[-2].get("winner")==entry.get("winner") and rounds[-3].get("winner")==entry.get("winner"):
		if rounds.size()==3 or rounds[-4].get("winner")!=entry.get("winner"):
			if rng.randf()<0.5: _fact_candidate(candidates,"STREAK",_side_target(winner,rng),"TEAM",winner_score)
			else: _fact_candidate(candidates,"DRY",_side_target(loser,rng),"TEAM",loser_score)
	if Format.pistol(number-1,version): _fact_candidate(candidates,"PISTOL",_side_target(winner,rng),"TEAM",winner_score)
	if number>=8 and absi(int(entry.get("our_score",0))-int(entry.get("enemy_score",0)))<=1:
		var target := rng.randi_range(0,9)
		_fact_candidate(candidates,"CLOSE",target,"ALL",_score(entry,int(target>=5)))
	_fact_candidate(candidates,"LOSS",_side_target(loser,rng),"TEAM",loser_score)
	# Pace low-value commentary; rare highlights can still be noticed.
	var chance := 0.9 if critical else (0.53 if candidates.size()>1 else 0.22)
	if rng.randf()>chance: return
	if int(state.revision)>=18:
		Conversation.prioritize(candidates,state)
	for candidate in candidates:
		if _say(state,int(candidate[1]),str(candidate[2]),str(candidate[0]),number,rng,0,candidate[3]): return

# The spectator is never a team member. Private tactical chat does not
# become public merely because the match has finished.
static func visible(result: Dictionary,spectator: bool=false) -> Array:
	var side := -1
	if not spectator:
		for p in result.get("scoreboard",[]):
			if p.get("id")=="you": side=int(p.get("team",-1))
	var out: Array=[]
	var rows: Variant=result.get("match_chat",[])
	if not rows is Array: return out
	var visible_limit := maxi(MAX_MESSAGES,int(result.get("match_chat_limit",MAX_MESSAGES)))
	for raw in rows.slice(0,visible_limit):
		if not raw is Dictionary: continue
		if raw.get("channel")=="ALL" or (side>=0 and raw.get("channel")=="TEAM" and int(raw.get("side",-2))==side):
			out.append(raw)
	return out
