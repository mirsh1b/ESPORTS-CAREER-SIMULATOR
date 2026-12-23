extends SceneTree

const G=preload("res://scripts/link_group_store.gd")
const L=preload("res://scripts/link_living_groups.gd")
const Plans=preload("res://scripts/link_group_plans.gd")
const C=preload("res://scripts/link_channel_store.gd")
const P=preload("res://scripts/npc_parties.gd")
const D=preload("res://scripts/social_dialogue.gd")
const A=preload("res://scripts/faceit_accounts.gd")
const Inbox=preload("res://scripts/link_private_inbox.gd")

func _initialize() -> void: call_deferred("_run")

func _run() -> void:
	var a := {"id":"npc_91001","name":"Synthetic A","elo":2400,"career_life":{"relations":{},"club":""}}
	var b := {"id":"npc_91002","name":"Synthetic B","elo":2410,"career_life":{"relations":{},"club":""}}
	var ids: Array=[a["id"],b["id"]]
	var by_id := {ids[0]:a,ids[1]:b}
	var c := {"player_name":"Probe","elo":2400,"day":10,"calendar":{"minute":1100},"faceit_players":[a,b]}
	var key := "group:npc:"+str(ids).sha256_text().left(24)
	var match_id := ""
	for n in range(2000):
		var probe := "found-%d"%n
		if posmod((probe+key+"/found").hash(),100)<L.FOUND_CHANCE and posmod((probe+key+"/plan").hash(),100)<35:
			match_id=probe; break
	assert(not match_id.is_empty())
	var result := {"map":"MIRAGE","won":true,"our_score":16,"enemy_score":8,"lobby":{"party_groups":[ids.duplicate()]},"scoreboard":[{"id":ids[0],"name":a["name"],"team":0},{"id":ids[1],"name":b["name"],"team":0}]}
	L.observe(c,G.state(c),match_id,result,by_id,10,1100)
	assert(G.state(c)["groups"].is_empty(),"No groups founded from strangers")
	for n in range(6): P.interact(a,b,9,1,true,true)
	assert(P.friends(a,b) and P.bond(a,b)["games"]==6)
	# FACEIT friendship alone is not consent to create a private LINK chat.
	L.observe(c,G.state(c),match_id,result,by_id,10,1100)
	assert(G.state(c)["groups"].is_empty())
	result.lobby._identity_at_start={}
	for i in 2:
		var owner: String=ids[i]
		var peer: String=ids[1-i]
		result.lobby._identity_at_start[owner]={"slot":owner,"operator_id":owner,"owner_id":owner,"account_uid":"faceit_primary_"+owner}
		assert(Inbox.send(c,peer,"Привет из LINK",owner))
		Inbox.mark_read(c,owner,peer)
		Inbox.state(c,owner).bonds[peer]={"trust":70,"tension":0}
	for i in 2:
		assert(Inbox._save_known_npc_contact(c,Inbox.state(c,ids[i]),ids[i],ids[1-i],14060))
	var original := P.bond(a,b).duplicate(true)
	L.observe(c,G.state(c),match_id,result,by_id,10,1100)
	assert(G.state(c)["groups"].has(key) and G.owned_count(c)==0)
	assert(P.bond(a,b)==original,"LINK cannot mint shared matches/trust")
	assert(G.visible_keys(c).is_empty() and not G.allowed(c,key))
	assert(G.state(c)["groups"][key]["plan"]["day"]==11)
	assert(Plans.partners(c,11,1100,by_id).size()==2)
	assert(Plans.partners(c,11,1100,{ids[0]:a}).is_empty())
	assert(Plans.partners(c,11,900,by_id).is_empty())
	assert(L.plan_status(G.state(c)["groups"][key],11,1320)=="MISSED")
	assert(C.register(c,"LinkProbe"))
	assert(G.visible_keys(c).is_empty(),"Registration alone cannot reveal NPC chats")
	var social := Inbox.state(c)
	for id in ids:
		assert(Inbox.send(c,"you","Привет из LINK",id))
		Inbox.mark_read(c,id)
		assert(Inbox.send(c,id,"Привет из профиля LINK"))
		Inbox.mark_read(c,"you",id)
		assert(Inbox.reciprocal(c,"you",id))
		Inbox.state(c)["bonds"][id]={"trust":70,"tension":0}
	social["friends"]=ids.duplicate()
	for id in ids: D.bond(social,id)["trust"]=70
	var mixed: Dictionary=result.duplicate(true)
	mixed["lobby"]["party_groups"][0].push_front("you")
	mixed["scoreboard"].append({"id":"you","name":"Probe","team":0})
	G.append(c,key,{"id":ids[0],"name":a["name"],"ru":"старое приватное сообщение","en":"old private message","at":13900})
	c["day"]=11
	L.observe(c,G.state(c),"actual-party-2",mixed,by_id,11,1100)
	assert(G.pending(c,key) and G.invite_count(c)==1 and not G.allowed(c,key))
	assert(G.messages(c,key).is_empty() and not G.send(c,key,"intruder"))
	assert(G.state(c)["groups"][key]["plan"]["status"]=="PLAYED")
	assert(G.state(c)["groups"][key]["played_sessions"]==1)
	L.observe(c,G.state(c),"actual-party-2",mixed,by_id,11,1100)
	assert(G.state(c)["groups"][key]["played_sessions"]==1)
	assert(G.accept(c,key) and G.allowed(c,key) and not G.pending(c,key))
	assert(G.messages(c,key).is_empty())
	assert(not G.delete(c,key) and not G.remove(c,key,ids[0]) and not G.invite(c,key,ids[0]))
	assert(G.send(c,key,"joined"))
	G.append(c,key,{"id":ids[1],"name":b["name"],"ru":"новое сообщение","en":"new message","at":15520,"reply_to":{"seq":1,"ru":"private","en":"private"}})
	assert(G.messages(c,key).size()==2 and not G.messages(c,key).back().has("reply_to"))
	assert(G.unread(c,key)==1)
	var visible_seq := int(G.messages(c,key).back()["seq"])
	assert(not G.toggle_reaction(c,key,1,"GG"),"Hidden pre-join message cannot be reacted to")
	assert(not G.send(c,key,"forbidden quote",1))
	assert(G.toggle_reaction(c,key,visible_seq,"GG"))
	assert(G.messages(c,key).back()["reaction"]=="GG")
	assert(G.send(c,key,"reply",visible_seq) and G.messages(c,key).back()["reply_to"]["seq"]==visible_seq)
	assert(G.toggle_reaction(c,key,visible_seq,"GG"))
	assert(not G.message_by_seq(c,key,visible_seq).has("reaction"))
	G.mark_read(c,key)
	assert(G.unread(c,key)==0)
	var restored: Dictionary=JSON.parse_string(JSON.stringify(c))
	assert(G.allowed(restored,key) and G.messages(restored,key).size()==3 and G.unread(restored,key)==0)
	assert(G.leave(restored,key) and G.messages(restored,key).is_empty() and key not in G.visible_keys(restored))
	# Friend's sleeping inbox: one delayed ordinary reply, never a delayed join.
	var id: String=ids[0]
	# Start from a clean unread count; this generated NPC may have prior history.
	D.mark_read(social,id)
	var before := int(D.bond(social,id)["trust"])
	# Isolate this question from any older world-generated deferred messages.
	var old_pending: Dictionary = social.get("delayed_dm",{})
	old_pending.erase(id)
	social["delayed_dm"] = old_pending
	assert(D.send_text(c,social,id,"Чего хочешь добиться в карьере?","SLEEPING","",0.0))
	assert(social["delayed_dm"].has(id))
	var sent_messages: Array = D.thread_messages(social,id)
	var sent_message: Dictionary={}
	for message in sent_messages:
		if message.get("source","")=="PLAYER" and message.get("text","")=="Чего хочешь добиться в карьере?" and int(message.get("serial",-1))>int(sent_message.get("serial",-1)):
			sent_message=message
	assert(not sent_message.is_empty(),"The new career question must be present in the LINK inbox")
	var sent_serial := int(sent_message.get("serial",-1))
	var queued: Array = social["delayed_dm"][id]
	var scheduled: Dictionary={}
	for item in queued:
		if item is Dictionary and int(item.get("serial",-2))==sent_serial:
			scheduled=item
			break
	assert(not scheduled.is_empty() and scheduled.has("due"),"The new question must own its deferred reply timer")
	var due := int(scheduled["due"])
	var later: Dictionary=JSON.parse_string(JSON.stringify(c))
	var saved := Inbox.state(later)
	later["day"]=floori(float(due)/1440.0)+1
	later["calendar"]["minute"]=posmod(due,1440)
	D.tick(later,saved,func(_id): return "IN MATCH")
	assert(saved["delayed_dm"].has(id))
	var next := due+60
	var delivered := false
	for attempt in range(24):
		later["day"]=floori(float(next)/1440.0)+1
		later["calendar"]["minute"]=posmod(next,1440)
		D.tick(later,saved,func(_id): return "ON BREAK")
		if not saved["delayed_dm"].has(id):
			delivered=true
			break
		next+=60
	assert(delivered,"A deferred question should receive one eventual reply during available attention windows")
	var thread := D.thread_messages(saved,id)
	var outgoing_message: Dictionary={}
	var reply: Dictionary={}
	for message in thread:
		if int(message.get("serial",-1))==sent_serial and message.get("source","")=="PLAYER":
			outgoing_message=message
		elif int(message.get("reply_to_serial",-2))==sent_serial and message.get("source","")=="DIRECT":
			reply=message
	assert(not outgoing_message.is_empty() and not reply.is_empty() and outgoing_message.get("delivery","")=="READ")
	assert(int(D.bond(saved,id)["trust"])==before)
	assert(D.unread(saved,id)==1)
	D.mark_read(saved,id)
	assert(D.unread(saved,id)==0)
	assert(D.send_text(later,saved,id,"Го фейсит?","SLEEPING","",0.0))
	assert(not saved["delayed_dm"].has(id))
	# Context memory follows the most recent substantive question, not an action.
	later["day"]=int(later["day"])+1
	var question_text := "Как тренируешься?"
	assert(D.send_text(later,saved,id,question_text,"SLEEPING","",0.0))
	var question_serial := int(saved["dialogue_serial"])
	var answered := false
	var next_minute := (int(later["day"])-1)*1440+int(later["calendar"]["minute"])+60
	for attempt in range(24):
		for msg in D.thread_messages(saved,id):
			if msg.get("source","")=="DIRECT" and int(msg.get("reply_to_serial",-1))==question_serial:
				answered=true
				break
		if answered: break
		later["day"]=floori(float(next_minute)/1440.0)+1
		later["calendar"]["minute"]=posmod(next_minute,1440)
		D.tick(later,saved,func(_id): return "ON BREAK")
		next_minute+=60
	assert(answered,"A substantive question must be answered before it can become follow-up context")
	# Follow-up context is available only after the player has actually read the answer.
	D.mark_read(saved,id)
	assert(D.unread(saved,id)==0)
	assert(D.send_text(later,saved,id,"А подробнее?","ONLINE","",0.0))
	var followup: Dictionary={}
	for msg in D.thread_messages(saved,id):
		if msg.get("source","")=="PLAYER" and msg.get("text","")=="А подробнее?":
			followup=msg
			break
	assert(followup.get("topic","")=="TRAIN" and followup.get("context_text","")==question_text)
	print("PASS LINK living world: actual party foundation, private invitations, plan settlement, permissions, unread, persistence and delayed friend replies")
	quit()
