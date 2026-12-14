extends RefCounted
const Moments = preload("res://scripts/dialogue_moments.gd")
const Chat = preload("res://scripts/npc_chat_personality.gd")
const Policy = preload("res://scripts/social_message_policy.gd")
const LinkVoice = preload("res://scripts/link_chat_voice.gd")
const LinkMemory = preload("res://scripts/link_dm_memory.gd")
const DialogueContext = preload("res://scripts/identity_dialogue_context.gd")
const Communication = preload("res://scripts/identity_communication.gd")

# Every intent has eight distinct bodies and eight openings/closings per language.
# 12 × 8 × 8 × 8 = 6144 distinct messages per language before NPC names.
const LINES = {"WIN":[["That win felt earned.","We closed it out properly.","Great to get the W.","Our teamwork paid off.","We handled the pressure.","We found the right tempo.","The result speaks for itself.","We deserved those points."],["Эту победу мы заслужили.","Хорошо закрыли игру.","Отлично, что победили.","Командная игра сработала.","Справились с давлением.","Поймали правильный темп.","Результат говорит сам за себя.","Заслужили эти очки."]],"LOSS":[["That loss hurts a bit.","We let that one slip.","We never found our rhythm.","Not our best showing.","We needed better trades.","The last few rounds were rough.","We can learn from that loss.","We had chances and missed them."],["Это поражение неприятное.","Упустили игру.","Так и не поймали ритм.","Не лучшая наша игра.","Надо было лучше разменивать.","Последние раунды вышли тяжёлыми.","Можно многому научиться на этом поражении.","Были шансы, но упустили их."]],"CARRY":[["You made a real difference.","Your impact was huge.","Those entries opened the game up.","You kept us in the match.","Your individual performance stood out.","You delivered under pressure.","You were a big reason we stayed competitive.","Your plays gave us room to work."],["Ты реально повлиял на игру.","У тебя огромный импакт.","Твои выходы открывали раунды.","Ты держал нас в игре.","Твоя индивидуальная игра выделялась.","Ты не растерялся под давлением.","Во многом благодаря тебе мы держались.","Твои действия давали нам пространство."]],"STRUGGLE":[["Your aim looked off today.","You seemed uncomfortable in that game.","A few decisions cost you rounds.","Your timing was a bit late.","You had a difficult match.","Some fights looked forced.","You could use a reset before the next game.","I think your usual level is higher."],["Сегодня стрельба у тебя не шла.","Видно, что тебе было некомфортно.","Несколько решений стоили тебе раундов.","Ты немного опаздывал по таймингам.","У тебя был тяжёлый матч.","Некоторые дуэли были лишними.","Перед следующей игрой лучше перезагрузиться.","Мне кажется, обычно ты играешь сильнее."]],"CONFLICT":[["That role discussion got tense.","We did not agree on the setup.","I felt ignored during the role talk.","We should settle positions earlier.","That disagreement affected our coordination.","I was not happy with how we handled roles.","We needed a clearer compromise.","The argument made it harder to focus."],["Обсуждение ролей вышло напряжённым.","Мы не договорились по расстановке.","В обсуждении ролей меня будто не слышали.","Надо раньше распределять позиции.","Этот спор повлиял на координацию.","Мне не понравилось, как решили вопрос ролей.","Нужен был более чёткий компромисс.","Из-за спора было сложнее сосредоточиться."]],"ADD":[["Thanks for adding me.","Good to have a new contact.","Nice to meet another player.","I am fine with staying in touch.","We can keep each other on the list.","Glad you reached out.","Let's see how our games go.","Happy to stay connected."],["Спасибо, что добавил.","Рад новому контакту.","Приятно познакомиться с ещё одним игроком.","Не против оставаться на связи.","Будем друг у друга в списке.","Рад, что ты написал.","Посмотрим, как пойдут совместные игры.","Рад оставаться на связи."]],"PRAISE":[["I appreciate the kind words.","That means something to me.","Thanks for noticing.","Good to know you value my play.","I needed that encouragement.","I am glad you thought so.","Nice of you to say that.","I'll try to keep that level up."],["Ценю добрые слова.","Для меня это что-то значит.","Спасибо, что заметил.","Приятно, что ты ценишь мою игру.","Мне нужна была эта поддержка.","Рад, что ты так считаешь.","Приятно это слышать.","Постараюсь держать этот уровень."]],"APOLOGY":[["I appreciate the apology.","We can move past it.","Thanks for acknowledging that.","No need to keep arguing.","I would rather reset the mood.","We can try a cleaner start.","It helps that you brought it up.","I'll give it another chance."],["Ценю извинение.","Можем оставить это в прошлом.","Спасибо, что признал это.","Нет смысла продолжать спор.","Лучше перезагрузить настроение.","Можем попробовать начать заново.","Хорошо, что ты поднял эту тему.","Дам этому ещё один шанс."]],"TACTICS":[["We should trade closer together.","Let's make the calls simpler.","I prefer clear positions before the round.","We could coordinate utility better.","I want to work on our timings.","Let's avoid taking isolated fights.","We should agree on a fallback plan.","I think better communication will help."],["Надо держаться ближе для размена.","Давай делать коллы проще.","Я предпочитаю заранее знать позиции.","Можем лучше координировать гранаты.","Хочу поработать над таймингами.","Давай не брать одиночные дуэли.","Надо договориться о запасном плане.","Думаю, поможет общение."]],"ACCEPT":[["I can join your party.","I'm ready for another game.","Count me in for the queue.","I've got time for a match.","Let's play together.","I'm up for a stack.","I can fill a slot.","Sure, invite me in."],["Могу зайти в твоё лобби.","Готов ещё на игру.","Я в деле, запускай поиск.","Есть время на матч.","Давай сыграем вместе.","Готов играть стаком.","Могу занять слот.","Да, приглашай."]],"BUSY":[["I can't join right now.","I need to sit this one out.","Now isn't a good time to queue.","I'm unavailable for the next game.","I'll have to pass on that invite.","I'm not ready to play yet.","I can't commit to another match now.","Better find someone else this time."],["Сейчас не могу присоединиться.","Эту игру пропущу.","Сейчас не время для поиска.","На следующую игру я недоступен.","Пока отклоню приглашение.","Пока не готов играть.","Сейчас не могу обещать ещё матч.","В этот раз лучше найди другого."]],"CHECKIN":[["Things have been going all right lately.","I'm working on my consistency.","I've been trying to improve my game.","I'm taking the career one match at a time.","I have been thinking about my recent games.","I'm focusing on the next step.","I'm still figuring out my best form.","I'm keeping an eye on the ladder."],["В последнее время всё нормально.","Работаю над стабильностью.","Стараюсь улучшить свою игру.","Двигаюсь по карьере от матча к матчу.","Думал о последних играх.","Сосредоточен на следующем шаге.","Пока ищу свою лучшую форму.","Слежу за ладдером."]]}
const OPEN = [["Hey.","Right.","Look.","Well.","Okay.","Honestly,","Listen.","You know,"],["Привет.","Так.","Слушай.","Ну.","Ладно.","Честно,","Смотри.","Знаешь,"]]
const CLOSE = [["That's how I see it.","Just my take.","I wanted to tell you.","Keep that in mind.","That's all from me.","Anyway, that's my view.","We can talk more later.","Thought you should know."],["Я так это вижу.","Это моё мнение.","Хотел тебе сказать.","Имей это в виду.","На этом всё.","В общем, так думаю.","Можем поговорить позже.","Решил, что тебе стоит знать."]]
const INTENTS = ["WIN", "LOSS", "CARRY", "STRUGGLE", "CONFLICT", "ADD", "PRAISE", "APOLOGY", "TACTICS", "ACCEPT", "BUSY", "CHECKIN"]
const STYLES = ["CALM", "COMPETITIVE", "WARM", "RESERVED", "ANALYTICAL", "IMPULSIVE", "LOYAL", "AMBITIOUS"]
const ACTIONS = ["CHECKIN", "PRAISE", "TACTICS", "APOLOGY"]

# The English bank is read only by localize_legacy for old saved log entries.
static func render(intent: String, variant: int, _language: String = "ru") -> String:
	var key := intent if LINES.has(intent) else "CHECKIN"
	var n: int = posmod(variant, 512)
	var a := n % 8
	var mid := floori(float(n) / 8.0) % 8
	var z := floori(float(n) / 64.0) % 8
	return "%s %s %s" % [OPEN[1][a], LINES[key][1][mid], CLOSE[1][z]]

static func style(id: String) -> String:
	return str(Chat.traits(id)["style"])

static func traits(id: String) -> Dictionary:
	return Chat.traits(id)

static func minute(c: Dictionary) -> int:
	return (maxi(1, int(c.get("day", 1))) - 1) * 1440 + int(c.get("calendar", {}).get("minute", 480))

static func bond(s: Dictionary, id: String) -> Dictionary:
	var all: Dictionary = s["bonds"]
	var value: Dictionary = all.get(id, {})
	var defaults := {"trust": 40, "chemistry": 0, "last_contact": -1, "last_action": -10000, "last_intent": "", "last_variant": -1, "favorite": false, "messages": 0, "apologies": 0, "tension": 0}
	for key in defaults:
		if not value.has(key):
			value[key] = defaults[key]
	all[id] = value
	return value

# Friendship age and shared experiences belong to the accepted link, not Elo.
# New links start with a baseline so re-adding a removed contact cannot farm age.
static func new_friend_link(c: Dictionary,s: Dictionary,id: String,source: String) -> Dictionary:
	var day := int(c.get("day",1))
	var raw_shared: Variant = s.get("shared_matches",{})
	var shared: Dictionary = raw_shared if raw_shared is Dictionary else {}
	var record: Variant = shared.get(id,{})
	var matches := int(record.get("played",0)) if record is Dictionary else 0
	var event_key := "FRIENDSHIP_IMPORTED" if source in ["LEGACY_TEAMMATE","LEGACY_FRIEND"] else "FRIEND_ADDED"
	return {"day":day,"source":source,"matches_at_start":matches,"contact_days":0,"last_positive_day":-1,"earned_level":1,"team_spells":[],"milestones":[{"key":event_key,"day":day,"source":source}]}

static func record_friendship_event(s: Dictionary,id: String,key: String,day: int,details: Dictionary = {}) -> void:
	var raw_links: Variant = s.get("friend_links",{})
	var links: Dictionary = raw_links if raw_links is Dictionary else {}
	var raw_link: Variant = links.get(id,{})
	var link: Dictionary = raw_link if raw_link is Dictionary else {}
	if link.is_empty():
		return
	var raw_events: Variant = link.get("milestones",[])
	var events: Array = raw_events.duplicate(true) if raw_events is Array else []
	for existing in events:
		if not existing is Dictionary:
			continue
		if str(existing.get("key","")) == key and int(existing.get("day",-1)) == day and str(existing.get("club","")) == str(details.get("club","")) and int(existing.get("count",-1)) == int(details.get("count",-1)):
			return
	var event: Dictionary = {"key":key,"day":day}
	for detail_key in details:
		event[detail_key] = details[detail_key]
	events.append(event)
	while events.size() > 32:
		events.pop_front()
	link["milestones"] = events
	links[id] = link
	s["friend_links"] = links

static func sync_team_status(c: Dictionary,s: Dictionary,id: String,is_current: bool,club: String = "") -> void:
	var raw_links: Variant = s.get("friend_links",{})
	var links: Dictionary = raw_links if raw_links is Dictionary else {}
	var raw_link: Variant = links.get(id,{})
	var link: Dictionary = raw_link if raw_link is Dictionary else {}
	var raw_team_friends: Variant = s.get("team_friends",[])
	var existing_team_snapshot: bool = false
	if raw_team_friends is Array:
		existing_team_snapshot = raw_team_friends.has(id)
	var raw_friends: Variant = s.get("friends",[])
	var existing_friend_snapshot: bool = false
	if raw_friends is Array:
		existing_friend_snapshot = raw_friends.has(id)
	var created_link := link.is_empty()
	if created_link:
		var source := "LEGACY_TEAMMATE" if existing_team_snapshot else ("LEGACY_FRIEND" if existing_friend_snapshot else "TEAMMATE")
		link = new_friend_link(c,s,id,source)
	var raw_spells: Variant = link.get("team_spells",[])
	var spells: Array = raw_spells.duplicate(true) if raw_spells is Array else []
	var day := int(c.get("day",1))
	if is_current:
		var active_spell: Dictionary = {}
		if not spells.is_empty() and spells.back() is Dictionary:
			active_spell = spells.back()
		var same_spell := not active_spell.is_empty() and int(active_spell.get("left_day",-1)) < 0 and str(active_spell.get("club","")) == club
		if not same_spell:
			if not active_spell.is_empty() and int(active_spell.get("left_day",-1)) < 0:
				active_spell["left_day"] = day
				spells[spells.size()-1] = active_spell
				link["team_spells"] = spells
				links[id] = link
				s["friend_links"] = links
				record_friendship_event(s,id,"TEAM_LEFT",day,{"club":str(active_spell.get("club",""))})
			var event_key := "TEAM_JOINED" if spells.is_empty() else "TEAM_REJOINED"
			if spells.is_empty() and (existing_team_snapshot or (not created_link and str(link.get("source",""))=="TEAMMATE")):
				event_key = "TEAM_HISTORY_IMPORTED"
			spells.append({"club":club,"joined_day":day,"left_day":-1})
			while spells.size() > 20:
				spells.pop_front()
			link["team_spells"] = spells
			links[id] = link
			s["friend_links"] = links
			record_friendship_event(s,id,event_key,day,{"club":club})
	else:
		if not spells.is_empty():
			var active_spell: Dictionary = {}
			if spells.back() is Dictionary:
				active_spell = spells.back()
			if not active_spell.is_empty() and int(active_spell.get("left_day",-1)) < 0:
				active_spell["left_day"] = day
				spells[spells.size()-1] = active_spell
				link["team_spells"] = spells
				links[id] = link
				s["friend_links"] = links
				record_friendship_event(s,id,"TEAM_LEFT",day,{"club":str(active_spell.get("club",""))})
		elif existing_team_snapshot and not bool(link.get("team_history_imported",false)):
			# Older saves kept only a team-friend snapshot, not roster dates.
			# Preserve that fact without inventing a join/leave date.
			link["team_history_imported"] = true
			links[id] = link
			s["friend_links"] = links
			record_friendship_event(s,id,"TEAM_HISTORY_IMPORTED",day)

static func friendship_timeline(s: Dictionary,id: String) -> Array:
	var raw_links: Variant = s.get("friend_links",{})
	var links: Dictionary = raw_links if raw_links is Dictionary else {}
	var raw_link: Variant = links.get(id,{})
	var link: Dictionary = raw_link if raw_link is Dictionary else {}
	var raw: Variant = link.get("milestones",[])
	if raw is Array and not raw.is_empty():
		return raw.duplicate(true)
	if not link.is_empty():
		return [{"key":"FRIENDSHIP_IMPORTED","day":int(link.get("day",0)),"source":str(link.get("source","LEGACY"))}]
	return []

static func friendship(c: Dictionary,s: Dictionary,id: String) -> Dictionary:
	if not id in s.get("friends",[]) or id in s.get("blocked",[]):
		return {"level":0,"days":0,"matches":0,"contact_days":0,"active":false}
	var day := int(c.get("day",1))
	var raw_links: Variant = s.get("friend_links",{})
	var links: Dictionary = raw_links if raw_links is Dictionary else {}
	var raw_link: Variant = links.get(id,{})
	var link: Dictionary = raw_link if raw_link is Dictionary else {}
	var age := maxi(0,day-int(link.get("day",day)))
	var shared := maxi(0,int(s.get("shared_matches",{}).get(id,{}).get("played",0))-int(link.get("matches_at_start",0)))
	var contacts := maxi(0,int(link.get("contact_days",0)))
	var value := bond(s,id)
	var trust := int(value["trust"])
	var tension := int(value["tension"])
	var level := 1
	# Age alone is not enough. Distinct days of reciprocal conversation
	# can substitute for playing together, even after a transfer.
	if age>=7 and (shared>=5 or contacts>=3) and trust>=50:
		level = 2
	if age>=30 and (shared>=12 or contacts>=8) and trust>=65:
		level = 3
	if age>=90 and (shared>=25 or contacts>=15) and trust>=75:
		level = 4
	# Childhood friends have real pre-career history, but still need trust.
	if link.get("source","")=="STARTER" and trust>=65 and age>=30 and (shared>=8 or contacts>=5):
		level = maxi(level,3)
	# Preserve earned history through a temporary argument. The benefits
	# pause while relations are strained; unfriending clears the link.
	level = maxi(level,clampi(int(link.get("earned_level",1)),1,4))
	return {"level":level,"days":age,"matches":shared,"contact_days":contacts,"active":trust>=45 and tension<40,"source":str(link.get("source","")),"team_spells":link.get("team_spells",[]).duplicate(true) if link.get("team_spells",[]) is Array else []}

static func remember_friendship(c: Dictionary,s: Dictionary,id: String,positive: bool = false) -> void:
	if not id in s.get("friends",[]) or id in s.get("blocked",[]):
		return
	var raw_links: Variant = s.get("friend_links",{})
	var links: Dictionary = raw_links if raw_links is Dictionary else {}
	var raw_link: Variant = links.get(id,{})
	var link: Dictionary = raw_link if raw_link is Dictionary else {}
	if link.is_empty():
		link = new_friend_link(c,s,id,"ESTABLISHED")
	var day := int(c.get("day",1))
	if positive and day>int(link.get("last_positive_day",-1)):
		link["contact_days"] = int(link.get("contact_days",0))+1
		link["last_positive_day"] = day
	links[id] = link
	s["friend_links"] = links
	if positive:
		var contact_days := int(link.get("contact_days",0))
		if contact_days == 1:
			record_friendship_event(s,id,"FIRST_POSITIVE_CONTACT",day)
		elif contact_days in [5,10,20,40]:
			record_friendship_event(s,id,"CONTACTS_"+str(contact_days),day,{"count":contact_days})
	var previous_level := int(link.get("earned_level",1))
	var current_level := int(friendship(c,s,id)["level"])
	if current_level > previous_level:
		record_friendship_event(s,id,"FRIENDSHIP_LEVEL_"+str(current_level),day,{"level":current_level})
	link["earned_level"] = maxi(previous_level,current_level)
	links[id] = link
	s["friend_links"] = links

static func relationship(s: Dictionary, id: String) -> String:
	var value := bond(s, id)
	var trust := int(value["trust"])
	if int(value["tension"]) >= 60 or trust <= 20:
		return "STRAINED"
	if trust >= 85 and int(value["chemistry"]) >= 40:
		return "CLOSE FRIEND"
	if trust >= 65:
		return "TRUSTED"
	if trust >= 45:
		return "FAMILIAR"
	return "ACQUAINTANCE"

static func adjust(s: Dictionary, id: String, trust: int, chemistry: int, tension: int) -> void:
	var value := bond(s, id)
	value["trust"] = clampi(int(value["trust"]) + trust, 0, 100)
	value["chemistry"] = clampi(int(value["chemistry"]) + chemistry, 0, 100)
	value["tension"] = clampi(int(value["tension"]) + tension, 0, 100)

static func emit(c: Dictionary, s: Dictionary, id: String, intent: String, source: String) -> Dictionary:
	if id in s["blocked"] or id in s["muted"]:
		return {}
	var value := bond(s, id)
	var serial := int(s["dialogue_serial"]) + 1
	s["dialogue_serial"] = serial
	var variant := absi(("%s:%d:%s:%s" % [id, serial, intent, style(id)]).hash()) % 512
	# Stable temperament influences the opening; all variants remain available across NPCs.
	var tone: int = STYLES.find(style(id))
	variant = (variant - variant % 8) + posmod(variant + tone, 8)
	if value["last_intent"] == intent and int(value["last_variant"]) == variant:
		variant = (variant + 1) % 512
	value["last_intent"] = intent
	value["last_variant"] = variant
	value["last_contact"] = minute(c)
	value["messages"] = int(value["messages"]) + 1
	var msg := {"id": id, "intent": intent, "variant": variant, "source": source, "minute": minute(c), "serial": serial}
	# Compose only on a real event. Never re-render already saved conversations.
	var text:=Moments.Turns.opener(intent,variant,s["dialogue_feed"],id,int(value["tension"])>=40)
	if not text.is_empty():
		msg["voice"]={"ru":text,"en":text,"style":style(id),"event":intent,"length":1}
	elif LinkVoice.EVENTS.has(intent):
		msg["voice"]=LinkVoice.compose(id,intent,str(serial),int(value["trust"]),int(value["tension"]))
	var feed: Array = s["dialogue_feed"]
	feed.push_front(msg)
	while feed.size() > 160:
		feed.pop_back()
	return msg

# Direct text is independent of the relationship-action cooldown.
# Store both sides in the existing account-local, bounded dialogue ledger.
static func can_write(s: Dictionary,id: String) -> bool:
	return not id.is_empty() and id!="you" and not id in s["blocked"] and not id in s["muted"]

static func message_text(msg: Dictionary, _language: String="ru") -> String:
	# Authored responses take precedence. Older imports may store a plain
	# string or just the English fallback instead of a language dictionary.
	for field in ["text","reply","voice"]:
		var value: Variant=msg.get(field)
		if value is String: return value
		if value is Dictionary:
			if value.get("ru") is String: return value["ru"]
			if value.get("en") is String: return value["en"]
		if field=="text" and msg.has("text"): return ""
	return render(str(msg.get("intent","CHECKIN")),int(msg.get("variant",0)),"ru")

# Direct conversations retain their own last 60 messages. The global
# 160-entry feed remains a lightweight recent-activity index.
static func thread_messages(s: Dictionary,id: String) -> Array:
	var entries: Array=[]
	var seen: Dictionary={}
	var ordered := true
	var last := 9223372036854775807
	for item in s.get("dm_threads",{}).get(id,[]):
		if not item is Dictionary: continue
		var serial: int=int(item.get("serial",-1))
		# Preserve conflicting legacy copies for receipt/context validators.
		# Only identical copies are safe to coalesce.
		if seen.has(serial) and seen[serial]==item: continue
		seen[serial]=item
		if serial>last: ordered=false
		last=serial
		entries.append(item)
	for item in s["dialogue_feed"]:
		if not item is Dictionary or item.get("id","")!=id: continue
		var serial: int=int(item.get("serial",-1))
		if seen.has(serial): continue
		seen[serial]=true
		if serial>last: ordered=false
		last=serial
		entries.append(item)
	# Current ledgers are newest-first; only repair the order on legacy merge.
	if not ordered: entries.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a.get("serial",0))>int(b.get("serial",0)))
	if entries.size()>60: entries.resize(60)
	return entries

static func suggestions(c: Dictionary,s: Dictionary,id: String,status: String,authority: float,_language: String="ru") -> Array:
	if not can_write(s,id): return []
	var history:=thread_messages(s,id)
	var visible:=history.filter(func(row):return owner_read(s,id,row))
	var relation: Dictionary=s.get("bonds",{}).get(id,{})
	var result:=Chat.Situations.suggestions(id,status,relation,id in s["friends"],authority,visible,int(c.get("day",1)),"ru")
	if history.is_empty() or not Moments.Turns.exposed(s,id,history[0]): return result
	var latest: Dictionary=history[0]
	var at:=Moments.Turns._serial(latest.get("minute"))
	var now:=minute(c)
	if at<0 or at>now or now-at>Moments.Turns.TTL: return result
	var options: Array=[]
	match latest.get("intent",""):
		"CHECKIN": options=["GOALS","HELLO","TRAIN"]
		"WIN","CARRY": options=["PRAISE","DEMO","CELEBRATE"]
		"LOSS","STRUGGLE": options=["LOSS","FEEDBACK","DEMO"]
		"CONFLICT": options=["APOLOGY","ROLE","COMMUNICATION"]
		"PRAISE","ADD": options=["FRIEND","GOALS","HELLO"]
		"APOLOGY": options=["COMMUNICATION","SCHEDULE","REST"]
		"TACTICS": options=["ROLE","COMMUNICATION","IGL"]
		"BUSY": options=["REST","SCHEDULE","WORK"]
	if options.is_empty(): return result
	var helpful: Array=[]
	for topic in options:
		var texts: Array=Chat.Situations.TOPICS[topic].ru
		helpful.append({"topic":topic,"text":texts[posmod(int(latest.get("serial",0))+helpful.size(),texts.size())]})
	return helpful

# Chat actions must not execute while the NPC is unable to respond, or
# when the player is flooding the conversation.
static func can_chat_action(c: Dictionary,s: Dictionary,id: String,status: String,context: Dictionary = {}) -> bool:
	var now := minute(c)
	var relation := bond(s,id)
	return status in ["ONLINE","PARTY","QUEUED FOR FACEIT"] and Policy.recent_count(thread_messages(s,id),now)<3 and Policy.allow_reply(id,status,now,thread_messages(s,id),relation,context)

# Account facts are supplied only by the caller's authorized current view.
# An unknown value is not a fabricated rating, and no new consent is granted.
static func _account_fact(raw: String,context: Dictionary) -> Dictionary:
	var fact := Chat.Situations.fact_intent(raw)
	if fact.is_empty(): return {}
	var visible: Variant=context.get("dialogue_account_facts",{})
	var value: String="Не хочу обсуждать статистику аккаунта здесь. Можешь посмотреть доступный профиль."
	if visible is Dictionary and visible.has(fact):
		var number: int=int(visible[fact])
		value="Сейчас у меня %d Elo."%number if fact=="ELO" else "На этом аккаунте сыграно %d матчей."%number
	return {"ru":value,"en":value}

static func _conversation_candidate(state: Dictionary,id: String,raw: String,context_text: String,topic: String,status: String,detail: String,relation: Dictionary,authority: float,friend: bool,count: int,seed: int,context: Dictionary,turn: String) -> Dictionary:
	if count<3:
		var fact := _account_fact(raw,context)
		if not fact.is_empty(): return fact
		if Chat.Situations.followup_intent(raw):
			var elaboration := Chat.Situations.elaborate(topic,seed)
			if not elaboration.is_empty(): return elaboration
		elif not topic in ["INSULT","APOLOGY","PRAISE","FRIEND"]:
			var personal:=Moments.response(state,id,raw,status,style(id),seed,turn)
			if not personal.is_empty(): return personal
	return Chat.reply(id,context_text,status,detail,relation,authority,friend,count,seed)

const ScoutChat = preload("res://scripts/club_scout_chat.gd")

static func send_text(c: Dictionary,s: Dictionary,id: String,raw: String,status: String,detail: String,authority: float,action: Dictionary = {},context: Dictionary = {}) -> bool:
	var value := raw.strip_edges().left(300)
	if value.is_empty() or not can_write(s,id):
		return false
	var now := minute(c)
	var relation := bond(s,id)
	var history := thread_messages(s,id)
	var count := Policy.recent_count(history,now)
	var serial := int(s["dialogue_serial"])+1
	var allowed := Policy.allow_reply(id,status,now,history,relation,context)
	var friend: bool = id in s["friends"]
	var removed := false
	if allowed or friend:
		removed = Policy.penalize_spam(relation,count,int(traits(id)["patience"]),friend,allowed or status in ["ONLINE","PARTY","QUEUED FOR FACEIT"],int(context.get("friend_level",1)))
	var answer := {}
	var link_requests=load("res://scripts/link_faceit_connections.gd")
	var link_request: bool=not s.has("owner_uid") and action.is_empty() and link_requests.is_faceit_request(value)
	var staff: bool=s.has("owner_uid") and context.get("club_scout")==true and ScoutChat.Staff.is_scout(id)
	var primary_request: bool=s.has("owner_uid") and not staff and action.is_empty() and link_requests.is_primary_request(value)
	var topic := "OTHER" if link_request or primary_request else Chat.topic(value)
	var recall := not link_request and not primary_request and action.is_empty() and LinkMemory.wants_recall(value)
	var attention=load("res://scripts/npc_chat_attention.gd")
	var closing: bool=action.is_empty() and not recall and (attention.closing(value) or attention.withdraw_previous(value))
	# Only ordinary conversation is paced. Immediate competitive action,
	# spam moderation, apologies and praise keep their established rules.
	# Cold contacts have no delayed-inbox context. Reply immediately rather than
	# marking their first ordinary message unread with nowhere to deliver it.
	var paced: bool=action.is_empty() and not closing and (friend or not context.is_empty()) and topic not in ["INSULT","APOLOGY","PRAISE","PLAY","FRIEND"] and _ordinary_message({"text":value,"topic":topic}) and not attention.active_conversation(history.filter(func(row): return owner_read(s,id,row)),now)
	var deferred: bool=allowed and paced and not removed and count<3
	var context_text := value
	# Explicit follow-up questions inherit the last actual discussion topic,
	# not an invented memory. Action requests are never inferred from context.
	var followup: bool=not recall and not link_request and not primary_request and action.is_empty() and Chat.Situations.followup_intent(value)
	if followup or (recall and topic=="OTHER"):
		var exposed:=history.filter(func(row): return owner_read(s,id,row))
		var previous := DialogueContext.last_answered(exposed,id,now)
		if not previous.is_empty():
			topic=str(previous["topic"])
			if followup: context_text=str(previous["context_text"])
	if removed:
		Policy.end_friendship(s,id,now,relation)
		answer = {"ru":"Хватит. Я удаляю тебя из друзей, не пиши пока."}
		if style(id)=="IMPULSIVE":
			answer = {"ru":"всё, заебал. удаляю, не пиши пока"}
	elif allowed and not deferred and not closing and recall and count<3:
		answer=LinkMemory.recall(s,id,topic,history,now)
	elif allowed and not deferred and not closing and not link_request:
		if primary_request and count<3:
			# LINK resolves the real permission after mirroring the read receipt.
			answer={"ru":"По поводу FACEIT: сейчас не могу поделиться профилем.","en":"По поводу FACEIT: сейчас не могу поделиться профилем."}
		elif staff and count<3:
			answer=ScoutChat.reply(c,s,id,value,topic,relation,context)
		elif staff:
			answer={"ru":"Давай по одному вопросу. Сейчас слишком много сообщений."}
		elif followup and topic=="OTHER" and count<3:
			answer={"ru":"Уточни, какой мой ответ ты имеешь в виду?","en":"Уточни, какой мой ответ ты имеешь в виду?"}
		else:
			var fallback: Dictionary={}
			var turn:=Moments.Turns.current(s,id,history,now)
			for attempt in range(16):
				var candidate := _conversation_candidate(s,id,value,context_text,topic,status,detail,relation,authority,friend,count,serial+attempt,context,turn)
				if not action.is_empty():
					candidate = Chat.party_reply_text(id,str(action["result"]),status,detail,serial+attempt) if action["type"]=="PARTY" else Chat.friend_reply_text(id,str(action["result"]),serial+attempt)
				if fallback.is_empty() and not candidate.is_empty(): fallback=candidate
				if not candidate.is_empty() and (not Policy.recently_replied(history,candidate) or not action.is_empty()):
					answer = candidate
					break
			# Prefer a truthful repeated answer over silently losing a question.
			if answer.is_empty() and count<3 and (attention.asks(value) or followup): answer=fallback
	var feed: Array = s["dialogue_feed"]
	var outgoing := {"id":id,"source":"PLAYER","text":value,"topic":topic,"minute":now,"serial":serial,"delivery":"READ" if (allowed and not deferred) or removed else "UNREAD","deferred_considered":true}
	if outgoing["delivery"]=="READ": outgoing["read_minute"]=now
	var communication_pair: Variant=context.get(Communication.STAMP)
	if Communication.valid_pair(communication_pair): outgoing[Communication.STAMP]=communication_pair.duplicate()
	if link_request and not removed:
		link_requests.capture_faceit_request(c,s,id,outgoing,relation)
		if allowed and not deferred and not closing and count<3:
			answer=link_requests.answer_faceit_request(c,s,id,outgoing,relation,context,now)
	if context_text!=value: outgoing["context_text"]=context_text
	if recall: outgoing["recall"]=true
	if primary_request and not removed and count<3: outgoing["primary_profile_request_v1"]=true
	var threads: Dictionary = s.get("dm_threads",{})
	var thread: Array = threads.get(id,[])
	thread.push_front(outgoing)
	feed.push_front(outgoing)
	s["dialogue_serial"] = serial
	if not answer.is_empty():
		var incoming := {"id":id,"source":"DIRECT","reply":answer,"topic":topic,"minute":now,"serial":serial+1,"reply_to_serial":serial,"discussion_answer":not removed and not recall and not link_request and not primary_request and action.is_empty() and count<3}
		if not action.is_empty() and not removed:
			incoming["action"] = action.duplicate(true)
		elif not removed and not recall and not link_request and not primary_request and count<3: LinkMemory.remember(s,id,topic,answer,now)
		if Communication.valid_pair(communication_pair):
			incoming[Communication.STAMP]=communication_pair.duplicate()
			Communication.exchange(c,outgoing,incoming,communication_pair,false)
		thread.push_front(incoming)
		feed.push_front(incoming)
		s["dialogue_serial"] = serial+1
		if link_request and link_requests.faceit_request_can_wait(outgoing):
			link_requests.finish_faceit_request(s,id,serial,"ANSWERED",now)
	threads[id] = thread.slice(0,60)
	s["dm_threads"] = threads
	# A busy recipient can defer a conversation without losing earlier questions.
	# Admission is decided once using the same public inbox attention model.
	if removed:
		if s.get("delayed_dm") is Dictionary: s["delayed_dm"].erase(id)
	elif outgoing["delivery"]=="READ" and attention.withdraw_previous(value):
		_cancel_previous_question(s,id,serial,now)
	elif not closing and count<3 and action.is_empty() and (not link_request or link_requests.faceit_request_can_wait(outgoing)) and (deferred or (not allowed and status not in ["ONLINE","PARTY","QUEUED FOR FACEIT","RETIRED","BANNED"])):
		var positive:=deferred and friend and not recall and topic not in ["INSULT","APOLOGY","PLAY","OTHER","FRIEND"]
		_queue_delayed(s,id,outgoing,relation,context,authority,now,deferred,positive)
	relation["last_contact"] = now
	relation["messages"] = int(relation["messages"])+1
	# No trust farming from repeated messages, or while the NPC is ignoring chat.
	if count<3 and allowed and not removed and now-int(relation.get("last_action",-10000))>=60:
		if topic=="INSULT":
			adjust(s,id,-3,0,6)
		elif topic=="APOLOGY":
			adjust(s,id,2,0,-6)
		elif topic=="PRAISE" and friend:
			adjust(s,id,1,0,-1)
		relation["last_action"] = now
	# Reward one reciprocal conversation per day, not the number of messages.
	# Insults, apologies, requests and ignored messages do not build history.
	if friend and not removed and not recall and count<3 and not answer.is_empty() and action.is_empty() and not topic in ["INSULT","APOLOGY","PLAY","OTHER","FRIEND"]:
		var link: Dictionary = s.get("friend_links",{}).get(id,{})
		if int(c.get("day",1))>int(link.get("last_positive_day",-1)):
			adjust(s,id,1,0,-1)
		remember_friendship(c,s,id,true)
	while feed.size()>160:
		feed.pop_back()
	return true

static func can_contact(c: Dictionary, s: Dictionary, id: String) -> bool:
	return id in s["friends"] and not id in s["blocked"] and not id in s["muted"] and minute(c) - int(bond(s, id)["last_action"]) >= 60

static func contact(c: Dictionary, s: Dictionary, id: String, action: String) -> bool:
	if not action in ACTIONS or not can_contact(c, s, id):
		return false
	var value := bond(s, id)
	value["last_action"] = minute(c)
	match action:
		"PRAISE":
			adjust(s, id, 2, 0, -1)
		"APOLOGY":
			if int(value["tension"]) > 0:
				adjust(s, id, 4, 0, -12)
				value["apologies"] = int(value["apologies"]) + 1
		"TACTICS":
			adjust(s, id, 1, 2, -2)
		"CHECKIN":
			adjust(s, id, 1, 0, 0)
	emit(c, s, id, action, "DIRECT")
	return true

static func on_match(c: Dictionary, s: Dictionary, id: String, result: Dictionary, reaction: Dictionary, _teammate: Dictionary) -> Dictionary:
	var won := bool(result.get("won", false))
	var rating := float(result.get("player_rating", 1.0))
	var stress := float(reaction.get("stress", 0.0))
	var conflict := bool(reaction.get("role_conflict", false)) and stress > 2.0
	var trust_delta := (3 if won else 0) + (2 if rating >= 1.2 else (-2 if rating < 0.75 else 0))
	var tolerance := int(traits(id)["patience"])
	if conflict:
		trust_delta -= 3 if tolerance >= 65 else 7
	elif int(friendship(c,s,id)["level"])>=3:
		# A poor scoreboard alone does not erase years of friendship.
		trust_delta = maxi(0,trust_delta)
	adjust(s, id, trust_delta, 2 if not conflict else -3, 10 if conflict else -3)
	remember_friendship(c,s,id)
	var link: Dictionary = s.get("friend_links",{}).get(id,{})
	var matches_since_link := maxi(0,int(s.get("shared_matches",{}).get(id,{}).get("played",0))-int(link.get("matches_at_start",0)))
	if matches_since_link == 1:
		record_friendship_event(s,id,"FIRST_MATCH",int(c.get("day",1)),{"count":matches_since_link})
	elif matches_since_link in [5,10,25,50,100]:
		record_friendship_event(s,id,"MATCHES_"+str(matches_since_link),int(c.get("day",1)),{"count":matches_since_link})
	var intent := "CONFLICT" if conflict else ("CARRY" if rating >= 1.25 else ("STRUGGLE" if rating < 0.75 else ("WIN" if won else "LOSS")))
	if id not in s["friends"] and style(id) == "RESERVED" and not conflict:
		return {}
	# Relationship progression above always happens. Only unsolicited text is gated.
	var value := bond(s,id)
	var now := minute(c)
	if now-int(value.get("last_match_message",-10000))<360 or now-int(s.get("last_match_message",-10000))<60: return {}
	var chance := 12+int(traits(id)["sociability"])/5.0
	if conflict or rating>=1.45 or rating<0.6: chance+=30
	if id in s["friends"]: chance+=12
	if posmod((id+str(now)+intent+"/match-chat").hash(),100)>=chance: return {}
	var msg := emit(c,s,id,intent,"MATCH")
	if not msg.is_empty():
		value["last_match_message"]=now
		s["last_match_message"]=now
	return msg

# Bounded account-local FIFO: at most 32 contacts, three pending messages
# per contact. Preserve the existing single-entry save format on first access.
static func _pending_items(raw: Variant) -> Array:
	if raw is Array: return raw
	if raw is Dictionary and raw.has("serial"): return [raw]
	return []

static func _ordinary_message(msg: Dictionary) -> bool:
	var raw := str(msg.get("text",""))
	if raw.is_empty(): return false
	var topic: String=str(msg["topic"]) if msg.has("topic") else Chat.topic(raw)
	if ScoutChat.Staff.is_scout(str(msg.get("id",""))): return topic!="INSULT"
	return topic!="INSULT" and not Chat.Situations.party_intent(raw) and not Chat.Situations.friend_intent(raw)

static func _queue_delayed(s: Dictionary,id: String,msg: Dictionary,relation: Dictionary,context: Dictionary,authority: float,now: int,paced: bool=false,positive: bool=false) -> void:
	if not can_write(s,id) or not _ordinary_message(msg) or now<int(relation.get("silence_until",-1)): return
	var attention=load("res://scripts/npc_chat_attention.gd")
	if attention.closing(str(msg.get("text",""))) or attention.withdraw_previous(str(msg.get("text",""))): return
	if int(relation.get("tension",0))>=60 or int(relation.get("trust",40))<=20: return
	var friend: bool=id in s["friends"]
	if not friend and context.is_empty(): return
	var sent := int(msg.get("minute",now))
	if sent>now or now>=sent+2880 or not Policy.has_attention(id,sent,relation,context): return
	if not s.get("delayed_dm") is Dictionary: s["delayed_dm"]={}
	var pending: Dictionary=s["delayed_dm"]
	if not pending.has(id) and pending.size()>=32: return
	var items := _pending_items(pending.get(id,[]))
	var serial := int(msg.get("serial",-1))
	if serial<0: return
	items=items.filter(func(item): return item is Dictionary and int(item.get("expires",0))>now)
	var by_serial: Dictionary={}
	for old in thread_messages(s,id):
		if old.get("source")=="PLAYER": by_serial[int(old.get("serial",-1))]=old
	for item in items:
		var old_serial:=int(item.get("serial",-2))
		if old_serial==serial: return
		var previous: Dictionary=by_serial.get(old_serial,{})
		if not previous.is_empty() and absi(sent-int(previous.get("minute",sent)))<=15 and str(previous.get("topic",""))==str(msg.get("topic","")) and attention.normalized(str(previous.get("text","")))==attention.normalized(str(msg.get("text",""))):
			# Retain both actual messages, but do not schedule the same question twice.
			pending[id]=items
			return
	if items.size()>=3: return
	var delay:=30+posmod((id+str(serial)+"/delayed").hash(),91)
	if paced: delay=5+posmod((id+str(serial)+"/first-visit").hash(),26)
	items.append({"serial":serial,"due":sent+delay,"expires":sent+2880,"authority":authority,"context":context.duplicate(),"friend_at_send":friend,"positive_at_send":positive})
	items.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a["serial"])<int(b["serial"]))
	pending[id]=items

# One-time migration of recent unanswered legacy messages. Never retry
# deliberately ignored new messages or execute a stale party/friend action.
static func _recover_delayed(c: Dictionary,s: Dictionary,context_for: Callable,now: int) -> void:
	if bool(s.get("delayed_dm_v2",false)) or not context_for.is_valid(): return
	s["delayed_dm_v2"]=true
	var contacts := {}
	for item in s["dialogue_feed"]:
		if item.get("source","")!="PLAYER" or item.get("delivery","")!="UNREAD" or bool(item.get("deferred_considered",false)): continue
		var id := str(item.get("id",""))
		if not can_write(s,id) or now-int(item.get("minute",now))>=2880: continue
		contacts[id]=true
		if contacts.size()>=32: break
	for id in contacts:
		var relation := bond(s,str(id))
		var context: Dictionary=context_for.call(str(id))
		if context.is_empty(): continue
		var history := thread_messages(s,str(id))
		# Prefer the most recent unanswered conversation, not old abandoned chats.
		var candidates: Array=[]
		for msg in history:
			if msg.get("source","")!="PLAYER": continue
			if msg.get("delivery","")!="UNREAD" or now-int(msg.get("minute",now))>=2880: break
			if bool(msg.get("deferred_considered",false)) or not _ordinary_message(msg): continue
			# Unstamped legacy text must not be retroactively turned into consent.
			if load("res://scripts/link_faceit_connections.gd").is_faceit_request(str(msg.get("text",""))): continue
			candidates.append(msg)
			if candidates.size()>=3: break
		candidates.reverse()
		for msg in candidates:
			_queue_delayed(s,str(id),msg,relation,context,float(context.get("authority",0.0)),now)

# Deliver at most one original message per existing social tick. The exact
# serial is resolved in both ledgers; no match actions or trust farming.
static func _deliver_delayed(c: Dictionary,s: Dictionary,status_for: Callable,now: int,context_for: Callable=Callable(),read_for: Callable=Callable()) -> bool:
	if not status_for.is_valid(): return false
	var pending: Dictionary=s.get("delayed_dm",{})
	var ids:=pending.keys()
	if ids.is_empty(): return false
	var cursor:=posmod(int(s.get("reply_visit_cursor",0)),ids.size())
	for offset in range(ids.size()):
		var id=ids[(cursor+offset)%ids.size()]
		s["reply_visit_cursor"]=(cursor+offset+1)%ids.size()
		var items := _pending_items(pending[id])
		if not can_write(s,str(id)):
			pending.erase(id)
			continue
		var relation := bond(s,str(id))
		if int(relation.get("tension",0))>=60 or int(relation.get("trust",40))<=20 or now<int(relation.get("silence_until",-1)):
			pending.erase(id)
			continue
		items=items.filter(func(item): return item is Dictionary and now<int(item.get("expires",0)) and (not bool(item.get("friend_at_send",not item.has("context"))) or id in s["friends"]))
		if items.is_empty():
			pending.erase(id)
			continue
		# No history reconstruction or presence lookup for a future job.
		pending[id]=items
		if not items.any(func(item): return now>=int(item.get("due",0))): continue
		var history := thread_messages(s,str(id))
		var attention=load("res://scripts/npc_chat_attention.gd")
		var by_serial: Dictionary={}
		var answered: Dictionary={}
		for row in history:
			if row.get("source")=="PLAYER": by_serial[int(row.get("serial",-1))]=row
			elif row.get("source")=="DIRECT" and row.has("reply_to_serial"): answered[int(row["reply_to_serial"])]=true
		items=items.filter(func(item):
			var serial:=int(item.get("serial",-1))
			var original: Dictionary=by_serial.get(serial,{})
			return not original.is_empty() and not answered.has(serial) and not attention.closing(str(original.get("text",""))) and not attention.withdraw_previous(str(original.get("text",""))))
		if items.is_empty():
			pending.erase(id)
			continue
		pending[id]=items
		# Select the oldest actionable job, not blindly the first queued job.
		# A reply timer on one question must not prevent reading another.
		var entry: Dictionary={}
		for item in items:
			if now<int(item.get("due",0)): continue
			if entry.is_empty() or int(item.get("due",0))<int(entry.get("due",0)): entry=item
		if entry.is_empty(): continue
		var status := str(status_for.call(str(id)))
		if status in ["RETIRED","BANNED"]:
			pending.erase(id)
			continue
		var outgoing: Dictionary=by_serial.get(int(entry.get("serial",-1)),{})
		if outgoing.get("delivery","") not in ["READ","UNREAD"]:
			items.erase(entry)
			if items.is_empty(): pending.erase(id)
			continue
		var context: Dictionary=entry.get("context",{"friend":true})
		if context_for.is_valid():
			var live_context: Dictionary=context_for.call(str(id))
			if live_context.is_empty() or Policy.attention_chance(live_context,relation)<=0.0:
				pending.erase(id)
				continue
			context=live_context
		var personality:=traits(str(id))
		var scope:=str(context.get("sender_account","main"))
		if outgoing.get("delivery")=="UNREAD":
			if not attention.visit(str(id),scope,status,now,personality,relation) or not attention.mature(str(id),scope,int(outgoing.get("minute",now)),now,int(entry["serial"]),status):
				entry["due"]=now+30
				continue
			if not _mark_outgoing_read(s,str(id),int(entry["serial"]),now):
				entry["due"]=now+60
				continue
			entry["due"]=now+int(attention.reply_delay(str(id),scope,int(entry["serial"]),personality))
			if read_for.is_valid(): read_for.call(str(id),int(entry["serial"]),now)
			return true
		# An independently read message may already be awaiting a reply.
		# Do not reply before its first read + personal response interval.
		var read_at: Variant=outgoing.get("read_minute")
		if (read_at is int or read_at is float) and int(read_at)>=int(outgoing.get("minute",0)):
			var earliest:=int(read_at)+int(attention.reply_delay(str(id),scope,int(entry["serial"]),personality))
			if now<earliest:
				entry["due"]=earliest
				continue
		# A later, explicit withdrawal can arrive while a response is queued.
		# Consider it before generating a reply, but only on a real NPC visit.
		var cancelled:=false
		for row in history:
			if row.get("source")!="PLAYER" or int(row.get("serial",0))<=int(entry["serial"]) or row.get("delivery")!="UNREAD": continue
			if not attention.withdraw_previous(str(row.get("text",""))): continue
			var withdrawal_serial:=int(row["serial"])
			if not attention.visit(str(id),scope,status,now,personality,relation) or not attention.mature(str(id),scope,int(row.get("minute",now)),now,withdrawal_serial,status): continue
			if not _mark_outgoing_read(s,str(id),withdrawal_serial,now): continue
			_cancel_previous_if_withdrawn(s,str(id),withdrawal_serial,now)
			if read_for.is_valid(): read_for.call(str(id),withdrawal_serial,now)
			cancelled=true
			break
		if cancelled: return true
		if not (status in attention.FREE or status in ["PARTY","QUEUED FOR FACEIT"]) or not Policy.allow_deferred_reply(str(id),status,now,history,relation,context):
			entry["due"]=now+30
			continue
		var serial := int(s["dialogue_serial"])+1
		var answer := {}
		var link_requests=load("res://scripts/link_faceit_connections.gd")
		var link_request: bool=not s.has("owner_uid") and outgoing.has(link_requests.FACEIT_REQUEST_FIELD) and link_requests.is_faceit_request(str(outgoing.get("text","")))
		var primary_request: bool=s.has("owner_uid") and bool(outgoing.get("primary_profile_request_v1",false)) and link_requests.is_primary_request(str(outgoing.get("text","")))
		if link_request:
			pass # The permission decision happens only after receipt validation.
		elif primary_request:
			answer={"ru":"По поводу FACEIT: сейчас не могу поделиться профилем.","en":"По поводу FACEIT: сейчас не могу поделиться профилем."}
		elif bool(outgoing.get("recall",false)):
			answer=LinkMemory.recall(s,str(id),str(outgoing.get("topic","OTHER")),history,now)
		elif s.has("owner_uid") and context.get("club_scout")==true and ScoutChat.Staff.is_scout(str(id)):
			answer=ScoutChat.reply(c,s,str(id),str(outgoing["text"]),str(outgoing.get("topic","OTHER")),relation,context)
		elif Chat.Situations.followup_intent(str(outgoing.get("text",""))) and outgoing.get("topic","OTHER")=="OTHER":
			answer={"ru":"Уточни, какой мой ответ ты имеешь в виду?","en":"Уточни, какой мой ответ ты имеешь в виду?"}
		else:
			var fallback: Dictionary={}
			var turn:=Moments.Turns.current(s,str(id),history,now,int(entry["serial"]))
			for attempt in range(16):
				var candidate := _conversation_candidate(s,str(id),str(outgoing["text"]),str(outgoing.get("context_text",outgoing["text"])),str(outgoing.get("topic","OTHER")),status,"",relation,float(context.get("authority",entry.get("authority",0.0))),id in s["friends"],0,serial+attempt+floori(float(now)/60.0)*17,context,turn)
				if fallback.is_empty() and not candidate.is_empty(): fallback=candidate
				if not candidate.is_empty() and not Policy.recently_replied(history,candidate):
					answer=candidate
					break
			if answer.is_empty() and attention.asks(str(outgoing.get("text",""))): answer=fallback
		# Non-question chatter may still wait for a fresh response.
		if answer.is_empty() and not link_request:
			entry["due"]=now+60
			continue
		var thread: Array=s.get("dm_threads",{}).get(id,[])
		if not _mark_outgoing_read(s,str(id),int(entry["serial"]),now):
			entry["due"]=now+60
			continue
		if link_request:
			answer=link_requests.answer_faceit_request(c,s,str(id),outgoing,relation,context,now)
		items.erase(entry)
		if items.is_empty(): pending.erase(id)
		var incoming := {"id":id,"source":"DIRECT","reply":answer,"topic":str(outgoing.get("topic","OTHER")),"minute":now,"serial":serial,"reply_to_serial":int(entry["serial"]),"discussion_answer":not link_request and not primary_request and not bool(outgoing.get("recall",false))}
		if not link_request and not primary_request and not bool(outgoing.get("recall",false)): LinkMemory.remember(s,str(id),str(outgoing.get("topic","OTHER")),answer,now)
		var communication_pair: Variant=context.get(Communication.STAMP)
		if Communication.valid_pair(communication_pair) and Communication.valid_pair(outgoing.get(Communication.STAMP)) and outgoing[Communication.STAMP]==communication_pair:
			incoming[Communication.STAMP]=communication_pair.duplicate()
			Communication.exchange(c,outgoing,incoming,communication_pair,false)
		thread.push_front(incoming)
		s["dm_threads"][id]=thread.slice(0,60)
		s["dialogue_feed"].push_front(incoming)
		s["dialogue_feed"]=s["dialogue_feed"].slice(0,160)
		s["dialogue_serial"]=serial
		if link_request and link_requests.faceit_request_can_wait(outgoing):
			link_requests.finish_faceit_request(s,str(id),int(entry["serial"]),"ANSWERED",now)
		relation["last_contact"]=now
		# A previously eligible positive conversation earns the existing daily
		# friendship credit only after a real reply, never for a silent read.
		if bool(entry.get("positive_at_send",false)) and id in s["friends"]:
			var link: Dictionary=s.get("friend_links",{}).get(id,{})
			if int(c.get("day",1))>int(link.get("last_positive_day",-1)):
				adjust(s,str(id),1,0,-1)
				remember_friendship(c,s,str(id),true)
		return true
	return false

static func unread(s: Dictionary,id: String) -> int:
	var count := 0
	for msg in thread_messages(s,id):
		if not owner_read(s,id,msg): count+=1
	return count

static func mark_read(s: Dictionary,id: String,_c: Dictionary={}) -> void:
	if id.is_empty(): return
	if not s.get("link_seen") is Dictionary: s["link_seen"]={}
	var history := thread_messages(s,id)
	if not history.is_empty():
		s["link_seen"][id]=maxi(int(s["link_seen"].get(id,0)),int(history[0].get("serial",0)))
		# Legacy watermark is not proof of actual message exposure.

static func tick(c: Dictionary, s: Dictionary, status_for: Callable = Callable(), context_for: Callable = Callable(),read_for: Callable=Callable()) -> bool:
	var now := minute(c)
	if now - int(s["last_social_tick"]) < 60:
		return false
	s["last_social_tick"] = now
	_recover_delayed(c,s,context_for,now)
	if _deliver_delayed(c,s,status_for,now,context_for,read_for): return true
	# LINK has a real second inbox; its recipient-side visits are processed
	# there. Account-local FACEIT uses this projection of the NPC inbox.
	var read_changed:=false
	if not s.has("owner_uid"): read_changed=_passive_account_read(s,status_for,context_for,now)
	if now - int(s["last_unsolicited"]) < 1440:
		return read_changed
	# At most one spontaneous check-in per game day, only from an existing friend.
	for id in s["friends"]:
		if id in s["blocked"] or id in s["muted"]:
			continue
		if not status_for.is_valid() or str(status_for.call(str(id))) not in ["ONLINE","PARTY","QUEUED FOR FACEIT"]:
			continue
		var value := bond(s, str(id))
		if now<int(value.get("silence_until",-1)) or now - int(value["last_contact"]) < 2880 or posmod(("%s:%d" % [id, floori(float(now) / 60.0)]).hash(),100) >= 1+int(traits(str(id))["sociability"])/25.0:
			continue
		s["last_unsolicited"] = now
		emit(c, s, str(id), "CHECKIN", "FRIEND")
		return true
	return read_changed

static func party_reply(c: Dictionary, s: Dictionary, id: String, online: bool, busy: bool) -> bool:
	var value := bond(s, id)
	if minute(c) - int(value["last_action"]) < 15:
		return false
	value["last_action"] = minute(c)
	var accepted := online and not busy and int(value["trust"]) > 20 and int(value["tension"]) < 80
	emit(c, s, id, "ACCEPT" if accepted else "BUSY", "PARTY")
	return accepted

static func cohesion(s: Dictionary, ids: Array) -> float:
	var bonus := 0.0
	for id in ids:
		var value := bond(s, str(id))
		bonus += (float(value["chemistry"]) / 100.0 * 0.035) - (float(value["tension"]) / 100.0 * 0.05)
	return clampf(bonus, -0.15, 0.14)


# Old saves contain the rendered English text, not its variant id. Recover
# the exact variant when possible rather than replacing a player's nickname.
static func localize_legacy(value: String, _language: String="ru") -> String:
	var language := "ru"
	var separator := value.find(": ")
	if separator < 0:
		return value
	var body := value.substr(separator+2)
	for opening in range(8):
		var prefix := str(OPEN[0][opening])+" "
		if not body.begins_with(prefix):
			continue
		for ending in range(8):
			var suffix := " "+str(CLOSE[0][ending])
			if not body.ends_with(suffix):
				continue
			var middle := body.substr(prefix.length(),body.length()-prefix.length()-suffix.length())
			for intent in INTENTS:
				var index: int = LINES[intent][0].find(middle)
				if index >= 0:
					return value.substr(0,separator+2)+render(intent,opening+8*index+64*ending,language)
	return value


# Legacy watermark remains a lower bound. New UI receipts are exact per
# message, so scrolling/searching a later message cannot read earlier ones.
static func owner_read(s: Dictionary,id: String,msg: Dictionary) -> bool:
	return msg.get("source","")=="PLAYER" or bool(msg.get("owner_seen",false)) or int(msg.get("serial",0))<=int(s.get("link_seen",{}).get(id,0))

static func mark_visible(s: Dictionary,id: String,serials: Array,now: int,c: Dictionary={},confirmed_out: Variant=null) -> bool:
	if id.is_empty() or serials.is_empty() or now<0: return false
	if id in s.get("blocked",[]) or id in s.get("muted",[]): return false
	var changed:=false
	var confirmed: Array=[]
	var observed: Array=[]
	for ledger in [s.get("dm_threads",{}).get(id,[]),s.get("dialogue_feed",[])]:
		if not ledger is Array: return false
		for row in ledger:
			if row is Dictionary and row.get("id")==id: observed.append(row)
	for raw_serial in serials:
		var serial:=_receipt_int(raw_serial)
		if serial<1 or serial in confirmed: continue
		var copies: Array=[]
		var original: Dictionary={}
		var first_seen:=-1
		var previously_seen:=false
		var valid:=true
		for row in observed:
			if _receipt_int(row.get("serial"))!=serial: continue
			var sent:=_receipt_int(row.get("minute"))
			if row.is_read_only() or row.get("source")=="PLAYER" or sent<0 or sent>now:
				valid=false
				break
			if original.is_empty(): original=row
			else:
				for field in ["source","text","reply","voice","topic","intent","variant","reply_to_serial","action","origin_uid","origin_serial","author_link_uid","recipient_link_uid","author_name","recipient_name"]:
					if row.get(field)!=original.get(field): valid=false
				if sent!=_receipt_int(original.get("minute")) or row.get(Communication.STAMP)!=original.get(Communication.STAMP): valid=false
			if owner_read(s,id,row):
				previously_seen=true
				if row.has("owner_read_minute"):
					var stamp:=_receipt_int(row["owner_read_minute"])
					if stamp<sent or stamp>now or (first_seen>=0 and first_seen!=stamp): valid=false
					else: first_seen=stamp
			copies.append(row)
		if not valid or copies.is_empty(): continue
		if not previously_seen: first_seen=now
		for row in copies:
			if not owner_read(s,id,row):
				row["owner_seen"]=true
				changed=true
			if first_seen>=0 and _receipt_int(row.get("owner_read_minute"))!=first_seen:
				row["owner_read_minute"]=first_seen
				changed=true
		confirmed.append(serial)
		# Report only serials that passed all copy and chronology checks.
		if confirmed_out is Array: confirmed_out.append(serial)
	if changed and not c.is_empty() and not confirmed.is_empty(): Communication.read_thread(c,observed,confirmed,now)
	return changed


static func total_unread(s: Dictionary) -> int:
	var ids: Dictionary={}
	for id in s.get("dm_threads",{}): ids[str(id)]=true
	for row in s.get("dialogue_feed",[]):
		if row is Dictionary: ids[str(row.get("id",""))]=true
	var count:=0
	for id in ids:
		if id.is_empty() or id in s.get("blocked",[]) or id in s.get("muted",[]): continue
		count+=unread(s,id)
	return count


# Silent account-local NPC visits. Only retained outgoing messages, and no
# new competitive actions, replies, name evidence or changes in relationship.
static func _passive_account_read(s: Dictionary,status_for: Callable,context_for: Callable,now: int) -> bool:
	if not status_for.is_valid() or not context_for.is_valid(): return false
	var threads: Dictionary=s.get("dm_threads",{})
	var ids:=threads.keys()
	if ids.is_empty(): return false
	var cursor:=posmod(int(s.get("read_visit_cursor",0)),ids.size())
	var attention=load("res://scripts/npc_chat_attention.gd")
	var changed:=false
	for offset in range(mini(3,ids.size())):
		var id:=str(ids[(cursor+offset)%ids.size()])
		s["read_visit_cursor"]=(cursor+offset+1)%ids.size()
		if not can_write(s,id): continue
		var history:=thread_messages(s,id)
		if not history.any(func(row): return row.get("source")=="PLAYER" and row.get("delivery")=="UNREAD" and _ordinary_message(row) and now-int(row.get("minute",now))<=4320): continue
		var context: Dictionary=context_for.call(id)
		if context.is_empty(): continue
		var relation: Dictionary=s.get("bonds",{}).get(id,{})
		var status:=str(status_for.call(id))
		var personality:=traits(id)
		if not attention.visit(id,str(context.get("sender_account","main")),status,now,personality,relation): continue
		var serials: Array=[]
		for row in history:
			if row.get("source")!="PLAYER" or row.get("delivery")!="UNREAD" or not _ordinary_message(row): continue
			var sent:=int(row.get("minute",now))
			var serial:=int(row.get("serial",-1))
			if serial<1 or not Policy.has_attention(id,sent,relation,context) or not attention.mature(id,"faceit",sent,now,serial,status): continue
			serials.append(serial)
			if serials.size()>=int(attention.budget(status,personality)): break
		if serials.is_empty(): continue
		serials.sort()
		for serial in serials:
			if not _mark_outgoing_read(s,id,int(serial),now): continue
			changed=true
			_cancel_previous_if_withdrawn(s,id,int(serial),now)
	return changed


# Accept only integral, finite timestamps/serials from a JSON save.
static func _receipt_int(value: Variant) -> int:
	if not (value is int or value is float) or not is_finite(float(value)) or float(value)<0.0 or float(value)>9007199254740991.0 or floor(float(value))!=float(value): return -1
	return int(value)

# Return validity (including an already read message), not just a mutation.
# Detached thread/feed copies must agree before a receipt or response is made.
static func _mark_outgoing_read(s: Dictionary,id: String,serial: int,now: int) -> bool:
	if serial<1 or now<0: return false
	var copies: Array=[]
	var first: Dictionary={}
	var first_read:=-1
	var previously_read:=false
	for ledger in [s.get("dm_threads",{}).get(id,[]),s.get("dialogue_feed",[])]:
		if not ledger is Array: return false
		for row in ledger:
			if not row is Dictionary or row.get("id")!=id or _receipt_int(row.get("serial"))!=serial: continue
			if row.get("source")!="PLAYER" or row.is_read_only() or row.get("delivery") not in ["READ","UNREAD"]: return false
			var sent:=_receipt_int(row.get("minute"))
			if sent<0 or sent>now: return false
			if first.is_empty(): first=row
			else:
				for field in ["text","topic","reply","context_text","recall","origin_uid","origin_serial","author_link_uid","recipient_link_uid","author_name","recipient_name","faceit_link_request_v1"]:
					if row.get(field)!=first.get(field): return false
				if sent!=_receipt_int(first.get("minute")) or row.get(Communication.STAMP)!=first.get(Communication.STAMP): return false
			if row.get("delivery")=="READ":
				previously_read=true
				if row.has("read_minute"):
					var stamp:=_receipt_int(row["read_minute"])
					if stamp<sent or stamp>now or (first_read>=0 and first_read!=stamp): return false
					first_read=stamp
			copies.append(row)
	if copies.is_empty(): return false
	if not previously_read: first_read=now
	for row in copies:
		row["delivery"]="READ"
		if first_read>=0: row["read_minute"]=first_read
		else: row.erase("read_minute")
	return true


# Cancellation is effective only when the recipient has actually read the
# explicit withdrawal. Remove the nearest earlier outstanding question,
# preserve every stored message, and never cancel a gameplay action.
static func _cancel_previous_if_withdrawn(s: Dictionary,id: String,serial: int,now: int) -> bool:
	var attention=load("res://scripts/npc_chat_attention.gd")
	for row in thread_messages(s,id):
		if row.get("source")=="PLAYER" and int(row.get("serial",-1))==serial and row.get("delivery")=="READ" and attention.withdraw_previous(str(row.get("text",""))):
			# Idempotent across repeated reads or detached JSON indexes.
			if bool(row.get("withdrawal_processed",false)): return false
			_cancel_previous_question(s,id,serial,now)
			return true
	return false

static func _cancel_previous_question(s: Dictionary,id: String,serial: int,now: int) -> void:
	for ledger in [s.get("dm_threads",{}).get(id,[]),s.get("dialogue_feed",[])]:
		for row in ledger:
			if row is Dictionary and row.get("id")==id and row.get("source")=="PLAYER" and int(row.get("serial",-1))==serial:
				row["withdrawal_processed"]=true
	var pending: Dictionary=s.get("delayed_dm",{})
	var items:=_pending_items(pending.get(id,[]))
	var attention=load("res://scripts/npc_chat_attention.gd")
	var previous_serial:=-1
	var link_requests=load("res://scripts/link_faceit_connections.gd")
	var previous_is_link:=false
	var history:=thread_messages(s,id)
	# "Previous question" refers to the actual latest question, even if it
	# has already been answered. Never fall back to an older pending topic.
	for row in history:
		var candidate:=int(row.get("serial",-1))
		if candidate<1 or candidate>=serial or row.get("source")!="PLAYER": continue
		var explicit_link: bool=not s.has("owner_uid") and row.has(link_requests.FACEIT_REQUEST_FIELD) and link_requests.is_faceit_request(str(row.get("text","")))
		if not _ordinary_message(row) or (not explicit_link and not attention.asks(str(row.get("text","")))): continue
		previous_serial=candidate
		previous_is_link=explicit_link and link_requests.faceit_request_can_wait(row)
		break
	if previous_serial<1: return
	if previous_is_link:
		var answered:=false
		for row in history:
			if row.get("source")=="DIRECT" and int(row.get("reply_to_serial",-2))==previous_serial:
				answered=true
				break
		if not answered: link_requests.finish_faceit_request(s,id,previous_serial,"WITHDRAWN",now)
	var target: Dictionary={}
	for item in items:
		if not item is Dictionary or now>=int(item.get("expires",0)): continue
		if int(item.get("serial",-1))==previous_serial:
			target=item
			break
	if target.is_empty(): return
	items.erase(target)
	if items.is_empty(): pending.erase(id)
	else: pending[id]=items
