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
	# The settled spell is read-only here: the original duplicated history
	# but never published it on these two no-op branches. Test the live row
	# again each call; a real join, transfer or legacy repair takes the
	# unchanged path below, with the original deep-copy boundary.
	if not link.is_empty():
		var history: Variant=link.get("team_spells")
		if history is Array and not history.is_empty():
			var last: Variant=history.back()
			if last is Dictionary and not last.is_empty():
				var left: Variant=last.get("left_day",-1)
				if (left is int or left is float) and is_finite(float(left)):
					if is_current and int(left)<0 and str(last.get("club",""))==club: return
					if not is_current and int(left)>=0: return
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

const ScoutChat = preload("res://scripts/club_scout_chat.gd")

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
