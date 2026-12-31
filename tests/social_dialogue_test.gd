extends SceneTree

const Data = preload("res://scripts/game_data.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const D = preload("res://scripts/social_dialogue.gd")
const Chat = preload("res://scripts/npc_chat_personality.gd")
const Situations = preload("res://scripts/npc_dialogue_situations.gd")
const Policy = preload("res://scripts/social_message_policy.gd")

func _initialize() -> void:
	for lang in ["ru"]:
		var seen := {}
		for intent in D.INTENTS:
			for variant in range(512):
				var line := D.render(intent, variant, lang)
				assert(not seen.has(line), "Duplicate dialogue: " + line)
				seen[line] = true
		assert(seen.size() == 6144)
	# Exhaustively exercise each authored topic / real presence / tone.
	var situations := 0
	var unique_ru := {}
	for key in Situations.TOPICS:
		assert(not Situations.TOPICS[key].has("en") and not Situations.TOPICS[key].has("answer_en"),"English topic bank retained")
		for phrase in Situations.TOPICS[key]["ru"]:
			assert(Situations.classify(phrase)==key,"Wrong topic: "+str(phrase))
		for status in Situations.CONTEXTS:
			for tone in Situations.TONES:
				for variant in range(Situations.ANSWER_VARIANTS):
					var answer := Situations.compose(key,status,"",tone,variant,50.0,true)
					assert(not str(answer["ru"]).is_empty() and answer["en"]==answer["ru"])
					assert(not str(answer["ru"]).begins_with(str(Situations.TONES[tone][0])+" "+str(Situations.CONTEXTS[status][0])))
					if key not in ["PLAY","SCHEDULE"] or status in ["ONLINE","PARTY"]:
						assert(not str(answer["ru"]).contains(str(Situations.CONTEXTS[status][0])))
					else:
						assert(str(answer["ru"]).contains(str(Situations.CONTEXTS[status][0])))
					unique_ru[answer["ru"]]=true
					situations += 1
	assert(situations==Situations.ANSWER_COUNT and situations>=60000)
	for status in Situations.CONTEXTS:
		for lang in ["ru"]:
			for relationship in [{"trust":10,"tension":65},{"trust":40,"tension":0},{"trust":90,"tension":0}]:
				var history := [{"source":"PLAYER","text":"го фейсит?","topic":"PLAY","serial":19}]
				var choices := Situations.suggestions("npc_900002",status,relationship,true,50.0,history,2,lang)
				assert(choices.size()==3)
				assert(choices==Situations.suggestions("npc_900002",status,relationship,true,50.0,history,2,lang))
				assert(choices==Situations.suggestions("npc_900002",status,relationship,true,50.0,history,2,"en"),"Legacy argument must still produce Russian prompts")
				var topics := {}
				for choice in choices:
					assert(not topics.has(choice["topic"]))
					assert(Situations.classify(choice["text"])==choice["topic"])
					if status!="ONLINE":
						assert(choice["topic"]!="PLAY")
					topics[choice["topic"]]=true
	print("PASS: ",situations," context combinations; ",unique_ru.size()," distinct Russian direct texts; contextual suggestions")
	# Reproduce the reported two-question conversation, for every archetype.
	for tone in Situations.TONES:
		var goals := Situations.compose("GOALS","ONLINE","",tone,0,50.0,true)
		var train := Situations.compose("TRAIN","ONLINE","",tone,0,50.0,true)
		assert(goals["ru"]!=train["ru"] and goals["en"]!=train["en"])
		assert(not str(goals["ru"]).contains("сейчас свободен") and not str(train["ru"]).contains("сейчас свободен"))
		assert(not Policy.recently_replied([{"source":"DIRECT","reply":goals}],train))
		var legacy := {"ru":"спокойно, сейчас свободен. "+str(train["ru"])+" А у тебя как с этим?","en":"No rush, I'm free now. "+str(train["en"])}
		assert(Policy.recently_replied([{"source":"DIRECT","reply":legacy}],train))
	print("PASS: direct replies omit stock prefixes, preserve relevant busy reasons and detect repeated cores")
	assert(Situations.party_intent("Го фейсит?"))
	assert(Situations.party_intent("сыграем одну катку?"))
	assert(not Situations.party_intent("не го фейсит"))
	assert(not Situations.party_intent("го фейсит завтра?"))
	assert(not Situations.party_intent("как играть фейсит?"))
	assert(Situations.friend_intent("добавь меня в друзья"))
	assert(not Situations.friend_intent("не добавь в друзья"))
	var c := Data.fresh_career()
	var s := Rules.social(c)
	var id := "npc_0000"
	assert(not D.can_contact(c,s,id))
	s["friends"].append(id)
	var value := D.bond(s, id)
	assert(D.contact(c, s, id, "PRAISE"))
	assert(int(value["trust"]) == 42)
	assert(not D.contact(c, s, id, "PRAISE"))
	c["calendar"] = {"minute": 600}
	assert(D.contact(c, s, id, "TACTICS"))
	assert(int(value["chemistry"]) == 2)
	D.on_match(c, s, id, {"won": false, "player_rating": 0.6}, {"role_conflict": true, "stress": 5.0}, {})
	assert(int(value["tension"]) >= 10)
	c["calendar"]["minute"] = 720
	assert(D.contact(c, s, id, "APOLOGY"))
	assert(int(value["tension"]) == 0)
	var previous: int = s["dialogue_feed"].size()
	Rules.set_restriction(c, id, "muted", true)
	assert(D.emit(c, s, id, "WIN", "MATCH").is_empty())
	assert(s["dialogue_feed"].size() == previous)
	Rules.set_restriction(c, id, "blocked", true)
	assert(not D.can_contact(c, s, id))
	for entry in s["dialogue_feed"]:
		assert(entry["id"] != id)
	var other := "npc_0001"
	assert(not D.party_reply(c, s, other, false, false))
	c["calendar"]["minute"] = 750
	assert(D.party_reply(c, s, other, true, false))
	for i in range(200):
		D.emit(c, s, other, "WIN", "MATCH")
	assert(s["dialogue_feed"].size() == 160)
	var restored: Dictionary = JSON.parse_string(JSON.stringify(c))
	assert(Rules.social(restored)["dialogue_feed"].size() == 160)
	var deko := "npc_900002"
	var z := "npc_0035"
	assert(D.style(deko)=="IMPULSIVE" and D.style(z)=="CALM")
	# Authored responses remain contextual, even if a busy NPC does not send one.
	var cup_reply := Chat.reply(deko,"го фейсит?","IN TOURNAMENT","Test Cup",D.bond(s,deko),0.0,false,0,1)
	assert(str(cup_reply["ru"]).contains("Test Cup"))
	var other_reply := Chat.reply(z,"го фейсит?","IN TOURNAMENT","Test Cup",D.bond(s,z),0.0,false,0,1)
	assert(cup_reply["ru"]!=other_reply["ru"])
	assert(D.send_text(c,s,deko,"го фейсит?","SLEEPING","",0.0))
	assert(s["dialogue_feed"][0]["text"]=="го фейсит?")
	assert(D.thread_messages(s,deko).size()==1)
	assert(D.send_text(c,s,deko,"привет","ONLINE","",0.0))
	assert(not D.send_text(c,s,id,"привет","ONLINE","",0.0))
	var chat_save: Dictionary = JSON.parse_string(JSON.stringify(c))
	var persisted_message := false
	for row in chat_save["faceit_social"]["dialogue_feed"]:
		if row is Dictionary and row.get("source")=="PLAYER" and row.get("text")=="привет":
			persisted_message = D.message_text(row,"ru")=="привет"
			break
	assert(persisted_message,"Direct player text must survive JSON save regardless of interleaved NPC replies")
	assert(Chat.topic("го фейсит?")=="PLAY")
	assert(Chat.topic("сорян")=="APOLOGY")
	for i in range(200):
		D.emit(c,s,other,"WIN","MATCH")
	assert(D.thread_messages(s,deko).size()==3)
	for i in range(80):
		assert(D.send_text(c,s,deko,"го фейсит?","SLEEPING","",0.0))
	assert(D.thread_messages(s,deko).size()==60)
	assert(s["dialogue_feed"].size()==160)
	Rules.set_restriction(c,deko,"blocked",true)
	assert(not s["dm_threads"].has(deko))
	# Minimal independent world, without prehistory or UI state.
	var action_c := Data.fresh_career()
	var starter := {"id":"npc_0000","name":"Starter","elo":650,"skill":34.0,"matches":0,"career_life":{"club":"","mix":""},"development":{"age":23},"npc_category":"GRINDER"}
	var stranger := {"id":"npc_0999","name":"Guest","elo":650,"skill":34.0,"matches":0,"career_life":{"club":"","mix":""},"development":{"age":23},"npc_category":"GRINDER"}
	action_c["faceit_players"] = [starter,stranger]
	action_c["calendar"] = {"minute":19*60}
	var action_s := Rules.social(action_c)
	action_s["friends"].append(starter["id"])
	var room: Array = []
	var found := false
	for minute in range(0,1440,15):
		action_c["calendar"]["minute"] = minute
		if Rules.presence(action_c,"npc_0000")=="ONLINE":
			found = true
			break
	assert(found,"Starter has no free time on day one")
	assert(Rules.send_message(action_c,"npc_0000","го фейсит?",room))
	assert(room==["npc_0000"])
	assert(action_s["dm_threads"]["npc_0000"][0]["action"]["result"]=="PARTY INVITATION ACCEPTED")
	assert(Rules.validate_party(action_c,room).is_empty())
	assert(Rules.send_message(action_c,"npc_0000","го фейсит?",room))
	assert(room.size()==1)
	assert(action_s["dm_threads"]["npc_0000"][0]["action"]["result"]=="ALREADY IN PARTY")
	room.clear()
	starter["career_life"]["club"]="TEST_CLUB"
	action_c["tournaments"]={"events":[{"name":"TEST CUP","teams":["TEST_CLUB"],"start":1}],"archive":[]}
	assert(Rules.send_message(action_c,"npc_0000","го фейсит?",room))
	assert(room.is_empty())
	assert(action_s["dm_threads"]["npc_0000"][0]["source"]=="PLAYER")
	assert(not action_s["dm_threads"]["npc_0000"][0].has("action"))
	assert(Rules.send_message(action_c,"npc_0000","го фейсит завтра?",room))
	assert(not action_s["dm_threads"]["npc_0000"][0].has("action"))
	var friend_online := false
	for candidate_day in range(2,30):
		action_c["day"] = candidate_day
		for minute in range(0,1440,60):
			action_c["calendar"]["minute"] = minute
			if Rules.presence(action_c,"npc_0999")=="ONLINE" and D.can_chat_action(action_c,action_s,"npc_0999","ONLINE",Rules.inbox_context(action_c,action_s,"npc_0999")):
				friend_online = true
				break
		if friend_online:
			break
	assert(friend_online)
	assert(Rules.send_message(action_c,"npc_0999","добавь меня в друзья",room))
	assert(action_s["friend_requests"]["npc_0999"]["status"]=="PENDING")
	assert(not "npc_0999" in action_s["friends"])
	assert(action_s["dm_threads"]["npc_0999"][0]["action"]["type"]=="FRIEND")
	Rules.cancel_friend(action_c,"npc_0999")
	D.bond(action_s,"npc_0999")["trust"]=90
	D.bond(action_s,"npc_0999")["chemistry"]=80
	action_s["shared_matches"]["npc_0999"]={"played":20,"our_rating_sum":24.0,"our_rated":20}
	var accepted := false
	for day in range(2,30):
		action_c["day"] = day
		for minute in range(0,1440,60):
			action_c["calendar"]["minute"] = minute
			if Rules.presence(action_c,"npc_0999")!="ONLINE":
				continue
			var outcome := Rules.chat_party(action_c,"npc_0999",room)
			if outcome=="PARTY INVITATION ACCEPTED":
				accepted = true
				break
			assert(room.is_empty())
			assert(not action_s["requeue_until"].has("npc_0999"))
		if accepted:
			break
	assert(accepted,"Expected a guest acceptance across many genuine available hours")
	assert(room==["npc_0999"])
	assert(not "npc_0999" in action_s["friends"])
	assert(Rules.validate_party(action_c,room).is_empty())
	assert(int(action_s["requeue_until"]["npc_0999"])>D.minute(action_c))
	var restored_action: Dictionary = JSON.parse_string(JSON.stringify(action_c))
	assert(Rules.social(restored_action)["dm_threads"]["npc_0000"][0]["text"]=="го фейсит завтра?")
	var rookie := Data.fresh_career()
	rookie["elo"] = 600
	var star := {"id":"npc_0031","name":"m0NESY","elo":3500,"skill":95.0,"matches":1500,"career_life":{"club":"TEST_STAR_CLUB","mix":""},"development":{"age":22}}
	rookie["faceit_players"] = [star]
	rookie["calendar"] = {"minute":19*60}
	var rookie_s := Rules.social(rookie)
	var empty_party: Array = []
	var online_days := 0
	for day in range(1,121):
		rookie["day"] = day
		for minute in range(17*60,24*60,30):
			rookie["calendar"]["minute"] = minute
			if Rules.presence(rookie,"npc_0031")!="ONLINE":
				continue
			assert(Policy.attention_chance(Rules.inbox_context(rookie,rookie_s,"npc_0031"),D.bond(rookie_s,"npc_0031"))==0.0)
			assert(Rules.send_message(rookie,"npc_0031","го фейсит?",empty_party))
			assert(rookie_s["dm_threads"]["npc_0031"][0]["source"]=="PLAYER")
			assert(rookie_s["dm_threads"]["npc_0031"][0]["delivery"]=="UNREAD")
			assert(empty_party.is_empty())
			online_days += 1
			break
	assert(online_days>=10)
	assert(int(D.bond(rookie_s,"npc_0031")["trust"])==40)
	var same_save: Dictionary = JSON.parse_string(JSON.stringify(rookie))
	assert(Policy.attention_chance(Rules.inbox_context(same_save,Rules.social(same_save),"npc_0031"),D.bond(Rules.social(same_save),"npc_0031"))==0.0)
	rookie_s["shared_matches"]["npc_0031"]={"played":12}
	D.bond(rookie_s,"npc_0031")["trust"]=85
	rookie["elo"]=3200
	assert(Policy.attention_chance(Rules.inbox_context(rookie,rookie_s,"npc_0031"),D.bond(rookie_s,"npc_0031"))>0.0)
	rookie_s["friends"].append("npc_0031")
	assert(Policy.attention_chance(Rules.inbox_context(rookie,rookie_s,"npc_0031"),D.bond(rookie_s,"npc_0031"))==1.0)
	print("PASS: 600 Elo rookie ignored on ",online_days," online star days; established connections restore inbox access")
	print("PASS: real chat party join, duplicate, busy refusal, future intent, friend request and temporary guest consent")
	print("PASS: 6144 distinct legacy lines, direct text, named styles, busy replies, block and persistence")
	quit()
