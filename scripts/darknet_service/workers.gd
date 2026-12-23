extends "res://scripts/darknet_service/common.gd"

# Stable preference for side work. More outstanding orders draw casual
# workers back, while repeat clients and proven workers retain priority.
static func _seeks_work(s: Dictionary,id: String,available: int) -> bool:
	var backlog:=maxi(0,int(s.get("posted",{}).size())-int(s.get("posted_clients",{}).has("you")))
	var interest:=72+mini(6,backlog)*3-(3 if available>=250 else 0)
	return posmod(hash(["anyelo",id]),100)<interest

static func _worker_interest(c: Dictionary,p: Dictionary,day: int,referral: bool=false,professional: bool=false) -> bool:
	var id := str(p.get("id",""))
	if not id.begins_with("npc_") or not id.trim_prefix("npc_").is_valid_int() or Anti.protected_identity(p) or p.has("retired_day") or bool(p.get("retired",false)) or bool(p.get("faceit_no_account",false)) or Moderation.banned(c,id,day): return false
	var tier := worker_tier(c,p)
	if tier=="T1": return false
	var roll := posmod(hash(id+"/darknet-work/"+str(floori(float(day-1)/7.0))),1000)
	# Fictional contracted players are exceptional; well-paid ones never bother.
	var available := int(Market.funds(c,id)["available"])
	if Work.paused(c.get("darknet_service",{}),id,day): return false
	var limit := Policy.threshold(int(p.get("elo",650)),available)
	if tier=="T2": return available<100 and roll<mini(2,limit)
	if tier=="T3": return available<200 and roll<mini(12,limit)
	var s:Dictionary=c.get("darknet_service",{})
	var reputation: Dictionary=s.get("reputation",{}).get(id,{})
	if not referral and not professional and int(reputation.get("done",0))==0 and not _seeks_work(s,id,available): return false
	if int(p.get("elo",650))>=2000 and int(reputation.get("done",0))>=2 and int(reputation.get("done",0))>int(reputation.get("failed",0)):
		limit=mini(450,roundi(float(limit)*1.5))
	# Established free agents may rely on this work, but the same real
	# rating, sanctions, finances, time budget and match results still apply.
	if professional and int(p.get("elo",650))>=2000:
		limit=mini(450,roundi(float(limit)*1.25))
	if referral and int(p.get("elo",650))>=1500:
		# A genuine repeat request can motivate an otherwise idle worker.
		# Existing affordability, reputation, fatigue and tier checks remain.
		limit=mini(450,limit+120)
	var life := profession(c.get("darknet_service",{}),id)
	# Known independent executors rotate availability. No new biographies
	# or work history are needed to keep the catalog from being all closed.
	var shift := str(life.get("phase",""))=="ACTIVE" and int(p.get("elo",650))>=1850 and Policy.market_shift(id,day,available,professional)
	return roll<limit or shift

# Saved profession state is independent of the per-week willingness roll.
# Never add fictional reputation, credit, results or historical contracts.
static func profession(s: Dictionary,id: String) -> Dictionary:
	var rows: Variant=s.get("worker_lifecycle",{})
	if not rows is Dictionary: return {}
	var row: Variant=rows.get(id,{})
	return row if row is Dictionary else {}

static func profession_open(s: Dictionary,id: String) -> bool:
	return str(profession(s,id).get("phase","ACTIVE"))=="ACTIVE"

static func _enroll_profession(s: Dictionary,id: String,day: int) -> Dictionary:
	var existing:=profession(s,id)
	if not existing.is_empty(): return existing
	var work:=Work.profile(s,id)
	var joined:=clampi(int(work.get("first",day)),1,maxi(1,day))
	var row: Dictionary={"phase":"ACTIVE","since":day,"joined":joined,"until":0,"professional":false,"strain":0,"returns":0}
	s["worker_lifecycle"][id]=row
	return row

static func _profession_phase(row: Dictionary,phase: String,day: int,until: int=0) -> void:
	if str(row.get("phase",""))==phase: return
	row["phase"]=phase
	row["since"]=day
	row["until"]=until
	if phase=="ACTIVE": row["returns"]=int(row.get("returns",0))+1
	if phase!="ACTIVE": row["professional"]=false

static func worker_allowed(c: Dictionary,p: Dictionary,day: int,referral: bool=false) -> bool:
	var id:=str(p.get("id",""))
	var s: Dictionary=c.get("darknet_service",{})
	if not profession_open(s,id): return false
	return _worker_interest(c,p,day,referral,bool(profession(s,id).get("professional",false)))

# One bounded population pass per game week, never from a UI render.
# Existing orders and escrow are owned by the contract system; voluntary
# retirement/burnout only affects future work after all commitments end.
static func refresh_professions(c: Dictionary,day: int) -> void:
	var s:=state(c)
	var week:=floori(float(day-1)/7.0)
	if int(s.get("worker_lifecycle_week",-1))==week: return
	s["worker_lifecycle_week"]=week
	var rows: Dictionary=s["worker_lifecycle"]
	var seen: Dictionary={}
	for p in c.get("faceit_players",[]):
		if not p is Dictionary: continue
		var id:=str(p.get("id",""))
		if not id.begins_with("npc_") or not id.trim_prefix("npc_").is_valid_int(): continue
		seen[id]=true
		var row:=profession(s,id)
		var busy: bool=s["npc_active"].has(id) or s["npc_helpers"].has(id) or str(s["active"].get("helper",""))==id
		var known: bool=s["reputation"].has(id) or not Work.profile(s,id).is_empty() or busy
		var tier:=worker_tier(c,p)
		var retired: bool=p.has("retired_day") or bool(p.get("retired",false))
		var fatigue:=float(p.get("condition",{}).get("fatigue",0.0))
		if row.is_empty():
			if not known:
				if retired or busy or fatigue>=55.0 or Wallet.wallet(c,id).is_empty() or s["npc_clients"].has(id) or s["posted_clients"].has(id): continue
				if not _worker_interest(c,p,day): continue
			row=_enroll_profession(s,id,day)
		if str(row.get("phase",""))=="ARCHIVED": continue
		if retired:
			if not busy: _profession_phase(row,"ARCHIVED",day)
			continue
		var work:=Work.profile(s,id)
		var last_work:=int(work.get("last",row.get("joined",day)))
		var rep: Dictionary=s["reputation"].get(id,{})
		var done:=int(rep.get("done",0))
		var failed:=int(rep.get("failed",0))
		var available:=int(Market.funds(c,id)["available"])
		var recent: bool=busy or (not work.is_empty() and day-last_work<=28)
		var strain:=clampi(int(row.get("strain",0))+(1 if recent and fatigue>=50.0 else -1),0,4)
		row["strain"]=strain
		if busy: continue
		var phase:=str(row.get("phase","ACTIVE"))
		if tier=="T1" or bool(p.get("faceit_no_account",false)) or Anti.protected_identity(p):
			# Preserve an existing voluntary break and its minimum duration.
			if phase=="ACTIVE": _profession_phase(row,"CAREER_BREAK",day)
			continue
		if phase=="CAREER_BREAK":
			_profession_phase(row,"ACTIVE",day)
			continue
		if phase=="BURNOUT":
			if day>=int(row.get("until",0)) and fatigue<35.0:
				row["strain"]=0
				_profession_phase(row,"ACTIVE",day)
			continue
		if phase=="LEFT":
			if day<int(row.get("until",0)): continue
			# Financial pressure or prior repeat business may bring back a
			# former worker; no automatic return just to fill the board.
			var loyal:=repeat_clients(s,id)>0
			if fatigue<45.0 and (available<250 or (loyal and available<500)) and _worker_interest(c,p,day,loyal):
				_profession_phase(row,"ACTIVE",day)
			continue
		if Moderation.banned(c,id,day) or Work.paused(s,id,day): continue
		if strain>=2 and fatigue>=50.0:
			var recovery:=14+7*posmod(hash(id+"/darknet-recovery/"+str(week)),5)
			_profession_phase(row,"BURNOUT",day,day+recovery)
			continue
		var professional:=tier=="" and done>=3 and done>failed and not work.is_empty() and day-int(row.get("joined",day))>=56 and day-last_work<=84
		row["professional"]=professional
		var idle_days:=day-maxi(last_work,int(row.get("since",day)))
		if tier=="" and done==0 and idle_days>=7 and not _seeks_work(s,id,available):
			_profession_phase(row,"LEFT",day,day+14)
			continue
		if idle_days<42: continue
		# Comfortable finances and prolonged inactivity make a voluntary
		# exit more likely. Successful regulars have lower turnover.
		var leave_chance:=12 if available>=500 else (6 if available>=250 else 2)
		if idle_days>=112: leave_chance+=8
		if professional: leave_chance=maxi(1,floori(float(leave_chance)/3.0))
		if posmod(hash(id+"/darknet-exit/"+str(week)),100)<leave_chance:
			var hiatus:=28+7*posmod(hash(id+"/darknet-hiatus/"+str(week)),9)
			_profession_phase(row,"LEFT",day,day+hiatus)
	# Missing historical identities remain searchable in the archive.
	for id in rows:
		if seen.has(id) or s["npc_active"].has(id) or s["npc_helpers"].has(id) or str(s["active"].get("helper",""))==str(id): continue
		if rows[id] is Dictionary: _profession_phase(rows[id],"ARCHIVED",day)

static func public_worker(c: Dictionary,p: Dictionary,elo: int) -> Dictionary:
	var id := str(p.get("id",""))
	var r: Dictionary=c.get("darknet_service",{}).get("reputation",{}).get(id,{})
	return {"claimed":Policy.advertised(id,elo),"tariff":Work.tariff(Policy.tariff(id,elo,int(r.get("done",0)),int(r.get("failed",0))),id,Work.profile(c.get("darknet_service",{}),id))}

static func _reputation(s: Dictionary,id: String,success: bool,paid: int,client: String="") -> void:
	var row: Dictionary=s["reputation"].get(id,{"done":0,"failed":0,"earned":0})
	var key := "done" if success else "failed"
	row[key]=int(row[key])+1
	row["earned"]=int(row["earned"])+paid
	if success and not client.is_empty():
		var clients: Dictionary=row.get("completed_clients",{})
		clients[client]=int(clients.get(client,0))+1
		row["completed_clients"]=clients
	s["reputation"][id]=row
