extends RefCounted
## Transient NPC-led party. The caller owns the career, host and idle ledgers.
## Only a completed match can replace the member list.

const PartySessions = preload("res://scripts/party_sessions.gd")
const NPCActivity = preload("res://scripts/npc_activity.gd")
const SharedQueue = preload("res://scripts/shared_faceit_queue.gd")
const FaceitWorld = preload("res://scripts/faceit_world.gd")
const FaceitAccounts = preload("res://scripts/faceit_accounts.gd")
const FaceitRules = preload("res://scripts/faceit_rules.gd")
const NpcPartyDecisions = preload("res://scripts/npc_party_decisions.gd")
const SocialDialogue = preload("res://scripts/social_dialogue.gd")

enum Recruitment { INACTIVE, WAITING, JOINED }

var career: Dictionary
var host: Dictionary
var members: Array
var idle: Dictionary
var notice := ""


func _init(state: Dictionary, captain: Dictionary, party: Array, waiting: Dictionary) -> void:
	career = state
	host = captain
	members = party
	idle = waiting


func finish(message: String) -> void:
	if host.is_empty(): return
	var original: Array=host.get("members",[]).duplicate()
	for id in members:
		if not id in original: original.append(id)
	PartySessions.clear_departed(career,original)
	members.clear()
	host.clear()
	idle.clear()
	notice = message


static func plan_recruit(state: Dictionary, now: int) -> void:
	var leader := str(state["leader"])
	state["target"]=3
	state["recruit_at"]=now
	state["recruit_until"]=now+NpcPartyDecisions.recruitment_budget(leader)
	state["recruit_tried"]=[]
	state["wait_until"]=maxi(int(state.get("wait_until",0)),int(state["recruit_until"])+NpcPartyDecisions.waiting_budget(leader))

static func schedule(state: Dictionary, ready: int) -> void:
	state["ready_at"]=ready
	state["wait_until"]=ready+NpcPartyDecisions.waiting_budget(str(state["leader"]))

func record_event(speaker: String, message: String, reviewed: Dictionary) -> void:
	if message.is_empty(): return
	var nick := str(FaceitWorld.profile(career,speaker).get("name",speaker))
	var line := "%s: %s"%[nick,message]
	if not host.is_empty():
		var events: Array=host.get("events",[])
		events.append(line)
		while events.size()>6: events.pop_front()
		host["events"]=events
	if not reviewed.is_empty():
		var notes: Array=reviewed.get("npc_party_notes",[])
		notes.append(line)
		reviewed["npc_party_notes"]=notes
	var msg := SocialDialogue.emit(career,FaceitRules.social(career),speaker,"CHECKIN","PARTY")
	if not msg.is_empty(): msg["text"]=message
	notice=line


func after_match(result: Dictionary, now: int) -> void:
	var played := int(host["played"])+1
	var won := bool(result.get("won",false))
	host["played"]=played
	host["retry"]=0
	host["declines"]=0
	host.erase("recruit_until")
	var leader := str(host["leader"])
	var captain := FaceitWorld.profile(career,leader)
	var board: Array=result.get("scoreboard",[])
	var key := str(result.get("profile_match_id",""))+"/"+str(now)
	var pressure: Dictionary=host.get("pressure",{})
	var social := FaceitRules.social(career)
	var old := FaceitRules.npc_party_review(career,leader)
	# Account-local disciplinary memory decays on each reviewed match and
	# between sessions. It never grants access or modifies the rating.
	var previous := maxf(float(pressure.get("you",0.0)),maxf(0.0,float(old.get("pressure",0.0))-float(maxi(0,now-int(old.get("at",now))))/720.0))
	var bond := SocialDialogue.bond(social,leader)
	var decision := NpcPartyDecisions.review(leader,"you",board,float(bond["trust"]),float(bond["tension"]),previous,key)
	pressure["you"]=decision["pressure"]
	FaceitRules.record_npc_party_review(career,leader,float(decision["pressure"]),str(decision["action"]),now+180+int(float(NpcPartyDecisions.Personality.traits(leader)["ambition"])*2.0) if decision["action"]=="KICK" else 0)
	host["pressure"]=pressure
	var nickname := FaceitAccounts.nickname(career)
	if decision["action"]!="KEEP": record_event(leader,NpcPartyDecisions.phrase(leader,nickname,decision),result)
	var captain_stays := SharedQueue.LFG.wants_next(captain,now,played,won)
	var dissent: Dictionary=host.get("captain_pressure",{})
	var survivors: Array=[]
	if captain_stays: survivors.append(leader)
	for raw in members:
		var id:=str(raw)
		if id==leader: continue
		var p:=FaceitWorld.profile(career,id)
		if p.is_empty(): continue
		var relation := NpcPartyDecisions.Parties.bond(captain,p)
		var review := NpcPartyDecisions.review(leader,id,board,float(relation["trust"]),float(relation["tension"]),float(pressure.get(id,0.0)),key)
		pressure[id]=review["pressure"]
		var action := str(review["action"])
		var reverse := NpcPartyDecisions.Parties.bond(p,captain)
		var response := NpcPartyDecisions.captain_review(id,leader,board,float(reverse["trust"]),float(reverse["tension"]),float(dissent.get(id,0.0)),key)
		dissent[id]=response["pressure"]
		if action!="KEEP": record_event(leader,NpcPartyDecisions.phrase(leader,str(p.get("name",id)),review),result)
		if action!="KICK" and bool(response["leave"]):
			record_event(id,NpcPartyDecisions.departure_phrase(id,str(captain.get("name",leader)),response),result)
		elif action!="KICK" and SharedQueue.LFG.wants_next(p,now,played,won): survivors.append(id)
		elif action=="KICK":
			var excluded: Array=host.get("excluded",[])
			if not id in excluded: excluded.append(id)
			host["excluded"]=excluded
		else: record_event(id,"Я на сегодня всё, удачи дальше.",result)
	host["captain_pressure"]=dissent
	if decision["action"]=="KICK":
		var excluded: Array=host.get("excluded",[]).duplicate()
		# The remaining NPCs may continue together; never reset them into a
		# player-led lobby or manufacture a new queue arrival.
		finish("Капитан исключил тебя из пати: "+str(decision["reason"])+".")
		result["npc_party_outcome"]="Тебя исключили из пати."
		if survivors.size()==2:
			var remaining_pressure := pressure.duplicate()
			remaining_pressure.erase("you")
			SharedQueue.LFG.resume_npc_duo(career,survivors,played,remaining_pressure,excluded,true)
		return
	if not captain_stays: record_event(leader,"Я заканчиваю серию, дальше без меня.",result)
	if survivors.is_empty():
		finish("NPC завершили серию игр.")
		result["npc_party_outcome"]="Пати распалась."
		return
	for id in members.duplicate():
		if not id in survivors:
			members.erase(id)
			PartySessions.clear_departed(career,[id])
	members=survivors.duplicate()
	PartySessions.sync_idle(career,members,idle,true)
	host["members"]=survivors.duplicate()
	host["leader"]=str(survivors[0])
	leader=str(survivors[0])
	captain=FaceitWorld.profile(career,leader)
	if not captain_stays:
		host["pressure"]={}
		host["captain_pressure"]={}
		record_event(leader,"Я возьму капитанство. Можем продолжить.",result)
	for id in members:
		if not FaceitRules.is_friend(career,str(id)): social["requeue_until"][id]=now+180
	var ready_at := now+SharedQueue.LFG.captain_delay(leader,now,true)
	for id in members:
		var owner := FaceitAccounts.owner(career,str(id))
		if owner.is_empty():
			finish("Напарник больше недоступен.")
			return
		ready_at=maxi(ready_at,int(NPCActivity.ledger(owner).get("until",now)))
	schedule(host, ready_at)
	host["target"]=members.size()+1
	if members.size()==1 and NpcPartyDecisions.wants_expansion(captain,won,played,key):
		plan_recruit(host, ready_at)
		record_event(leader,"Попробую найти третьего. Если никого не будет, сыграем дуо.",result)
	else: record_event(leader,"Передохнём и продолжим, когда все будут готовы.",result)
	result["npc_party_outcome"]="Капитан планирует следующую игру."


func recruit(now: int, reviewed: Dictionary) -> Recruitment:
	if int(host.get("target",2))!=3 or members.size()!=1: return Recruitment.INACTIVE
	if now>=int(host.get("recruit_until",0)):
		host["target"]=2
		host.erase("recruit_until")
		record_event(str(host["leader"]),"Не нашёл третьего. Играем дуо.", reviewed)
		return Recruitment.INACTIVE
	if now<int(host.get("recruit_at",0)): return Recruitment.WAITING
	host["recruit_at"]=now+15
	var tried: Array=host.get("recruit_tried",[])
	var excluded: Array=host.get("excluded",[])
	var live := FaceitWorld.live_ids(career)
	for row in SharedQueue.LFG.recruitment_candidates(career,members):
		var id:=str(row["id"])
		if id in tried or id in excluded or SharedQueue.cooldown_remaining(career,id,now)>0 or live.has(FaceitAccounts.owner_id(id)): continue
		if now<int(FaceitRules.npc_party_review(career,id).get("until",0)): continue
		tried.append(id)
		host["recruit_tried"]=tried
		var accepted := FaceitRules.request_npc_led_recruit(career,id,members)
		if accepted!="PARTY INVITATION ACCEPTED":
			break
		SharedQueue.leave(career,id,now)
		members.append(id)
		PartySessions.sync_idle(career,members,idle)
		host["members"]=members.duplicate()
		host.erase("recruit_until")
		schedule(host, now+SharedQueue.LFG.captain_delay(str(host["leader"]),now))
		record_event(str(host["leader"]),"Третий нашёлся: %s. Теперь играем трио."%str(FaceitWorld.profile(career,id).get("name",id)), reviewed)
		return Recruitment.JOINED
	return Recruitment.WAITING
