extends RefCounted

# Decisions belong to this particular five. LINK is a transcript, never a
# source of tournament permissions or an editable list of votes.
const Groups = preload("res://scripts/link_group_store.gd")
const Inbox = preload("res://scripts/link_private_inbox.gd")
const Format = preload("res://scripts/amateur_format.gd")
const Dates = preload("res://scripts/career_dates.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")

static func team(c: Dictionary) -> Dictionary:
	var pro: Dictionary=c.get("pro_career",{})
	var a: Dictionary=pro.get("amateur",{})
	if not pro.get("contract",{}).is_empty() or bool(a.get("archived",false)): return {}
	return a

static func captain(c: Dictionary) -> String:
	var a:=team(c)
	if a.is_empty(): return ""
	if str(a.get("origin_mix","")).is_empty(): return "you"
	var ids: Array=a.get("roster",[])
	var id:=str(a.get("captain",""))
	return id if id in ids else (str(ids.front()) if not ids.is_empty() else "")

static func post(c: Dictionary,value: String,cup: Dictionary={}) -> void:
	var id:=captain(c)
	if id.is_empty(): return
	var author:=Inbox.author(c,id)
	if author.is_empty(): return
	var stamp:=(int(c["day"])-1)*1440+int(c.get("calendar",{}).get("minute",0))
	author.merge({"at":stamp,"event":"MIX_CUP","kind":"PLAYER" if id=="you" else "NPC","text":value})
	# Open-circuit editions are identified by their first career day, not the recurring series name.
	if int(cup.get("start",0))>0 and not str(cup.get("name","")).is_empty():
		author["mix_cup_ref"]={"start":int(cup.start),"name":str(cup.name)}
	Groups.append(c,Groups.team_key(c),author)

static func decision(c: Dictionary,start: int) -> Dictionary:
	var row: Dictionary=team(c).get("cup_plans",{}).get(str(start),{})
	if row.is_empty() or row.get("room","")!=Groups.team_key(c) or row.get("captain","")!=captain(c): return {}
	return row

static func description(start: int) -> String:
	var cup:=Format.edition(start)
	return "%s · %s в 18:00. Финал BO%d %s в 18:00. По $%d за победу."%[cup.name,Dates.date_text(start),cup.final_bo,Dates.date_text(start+1),cup.prize]

static func _remember(c: Dictionary,start: int,status: String,votes: Dictionary={}) -> void:
	var a:=team(c)
	var plans: Dictionary=a.get("cup_plans",{})
	plans[str(start)]={"room":Groups.team_key(c),"captain":captain(c),"status":status,"votes":votes}
	a["cup_plans"]=plans

static func ready(c: Dictionary) -> bool:
	var a:=team(c)
	if a.get("roster",[]).size()!=4 or not c.pro_career.get("trial",{}).is_empty(): return false
	return load("res://scripts/amateur_roster.gd").match_reason(c).is_empty()

static func entry_reason(c: Dictionary,start: int) -> String:
	if not ready(c): return "Нужна полная пятёрка без активного просмотра в клубе."
	if Injuries.blocked(c,start): return "Ты восстанавливаешься после травмы."
	var circuit: Dictionary=c.pro_career.get("amateur_circuit",{})
	var rookie: bool=circuit.get("archive",[]).is_empty() and circuit.get("event",{}).is_empty() and start==Format.upcoming(c)[0]
	if rookie and int(Accounts.primary(c,"elo",650))>=1000: return "Первый кубок только для ROOKIE."
	for id in team(c).roster:
		var p:=Accounts.owner(c,id)
		if p.is_empty() or Injuries.blocked(p,start) or Moderation.banned(c,id,start): return "Есть недоступные игроки."
		if rookie and int(p.get("elo",650))>=1000: return "Первый кубок только для ROOKIE."
		if not Activity.work_status(p,start,1080).is_empty():
			return "%s занят в 18:00."%str(p.get("name","Игрок"))
	return ""

static func apply(c: Dictionary,start: int,room: String) -> bool:
	if room!=Groups.team_key(c) or captain(c)!="you" or not entry_reason(c,start).is_empty(): return false
	if not start in Format.upcoming(c) or not decision(c,start).is_empty(): return false
	_remember(c,start,"ENTER")
	post(c,"Подал заявку на "+description(start)+" Освободите вечер.",Format.edition(start))
	return true

static func propose(c: Dictionary) -> void:
	var a:=team(c)
	if a.is_empty(): return
	var plans: Dictionary=a.get("cup_plans",{})
	for key in plans.keys():
		if int(key)<int(c["day"]): plans.erase(key)
	var id:=captain(c)
	if id in ["","you"] or not ready(c): return
	var start:=int(Format.upcoming(c)[0])
	if not decision(c,start).is_empty(): return
	var reason:=entry_reason(c,start)
	if not reason.is_empty():
		_remember(c,start,"PASS")
		post(c,"Пропускаем %s (%s). "%[Format.edition(start).name,Dates.date_text(start)]+reason,Format.edition(start))
		return
	if Rules.personality(id)=="TOXIC":
		_remember(c,start,"ENTER")
		post(c,"Я уже подал заявку. Без голосования, явка обязательна. "+description(start),Format.edition(start))
		return
	var votes:={id:true}
	for member in a.roster:
		if member==id: continue
		var p:=Accounts.owner(c,str(member))
		var interest:=posmod(("%s/mix/%d"%[member,start]).hash(),100)
		var chance:=65 if Rules.personality(str(member))=="FRIENDLY" else 53
		votes[member]=interest<chance and float(p.get("condition",{}).get("fatigue",0.0))<60.0
	_remember(c,start,"VOTE",votes)
	post(c,"Идём на "+description(start)+" Голосуем до %s, 22:00. Нужны три голоса из пяти."%Dates.date_text(start-1),Format.edition(start))

static func vote(c: Dictionary,start: int,room: String,yes: bool) -> bool:
	if not Groups.allowed(c,room) or room!=Groups.team_key(c) or not ready(c): return false
	if not start in Format.upcoming(c) or captain(c)=="you": return false
	var row:=decision(c,start)
	if row.get("status","")!="VOTE" or row.votes.has("you") or row.votes.size()!=4: return false
	for id in team(c).roster:
		if not row.votes.has(id): return false
	row.votes["you"]=yes
	var count: int=row.votes.values().count(true)
	row.status="ENTER" if count>=3 else "PASS"
	post(c,"%s · %d за, %d против. "%[Format.edition(start).name,count,5-count]+("Заявку отправил, держите %s свободным."%Dates.date_text(start) if count>=3 else "Пропускаем этот турнир."),Format.edition(start))
	return true

static func close(c: Dictionary,start: int,accepted: bool) -> void:
	var row:=decision(c,start)
	if row.is_empty(): return
	if row.status=="VOTE":
		row.status="PASS"
		post(c,"На %s не все успели проголосовать. Пропускаем."%Format.edition(start).name,Format.edition(start))
	elif row.status=="ENTER":
		row.status="IN" if accepted else "OUT"
		if accepted:
			var e: Dictionary=c.pro_career.amateur_circuit.event
			post(c,"Мы в сетке %s! %s. Будьте свободны за час до игры."%[e.name,Format.fixture(e)],e)
		else:
			post(c,"Заявку на %s не подтвердили. Проверьте допуск пятёрки и набор соперников."%Format.edition(start).name,Format.edition(start))

# Scrims share the evening slot with cups. Resolve the real pairing from the
# team plan and prefer a booked bracket if an old plan contains both.
static func match_info(c: Dictionary,at: int=-1) -> Dictionary:
	var a:=team(c)
	if a.is_empty(): return {}
	var day:=int(c["day"])
	var e: Dictionary=c.pro_career.get("amateur_circuit",{}).get("event",{})
	var maps:=Format.player_reserve(e,day)
	if maps>0:
		if at>=0 and at!=1080: return {}
		return {"team":a.name,"title":e.name,"details":Format.fixture(e),"maps":maps,"cup":true}
	var life=load("res://scripts/team_life.gd")
	var scrim: Dictionary=life.next_session(c,day,maxi(at,0))
	var start:=int(scrim.get("start",1080))
	if scrim.get("booked",false) or scrim.is_empty() or (at>=0 and start!=at): return {}
	var time:="%02d:%02d"%[floori(start/60.0),start%60]
	if scrim.get("kind","")=="TRAIN" and scrim.get("flexible",false):
		return {"team":a.name,"title":"Командная тренировка","details":Dates.date_text(day)+" · "+time,"maps":1,"cup":false,"training":true}
	if scrim.get("kind","")!="SCRIM": return {}
	for side in scrim.teams:
		if "you" in side.ids: continue
		var rival:=str(life.team_snapshot(c,side).name)
		return {"team":a.name,"title":"Скрим против "+rival,"details":"BO1  ·  "+Dates.date_text(day)+" · "+time,"maps":1,"cup":false}
	return {}

static func announce_scrim(c: Dictionary) -> void:
	var info:=match_info(c)
	if not info.is_empty() and not info.cup:
		post(c,info.title+" · "+info.details+". Будьте свободны к началу.")
