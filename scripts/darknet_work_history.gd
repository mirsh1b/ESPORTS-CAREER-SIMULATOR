extends RefCounted
# Persistent, bounded market memory; never awards cash or simulates matches.
const REVIEW_LIMIT := 32
const LINK_LIMIT := 32
const Shift = preload("res://scripts/darknet_shift_plan.gd")
const Dates = preload("res://scripts/career_dates.gd")
const Policy = preload("res://scripts/darknet_worker_policy.gd")
static func profile(s: Dictionary,id: String) -> Dictionary:
	return s.get("work_profiles",{}).get(id,{})

static func _link(rows: Dictionary,id: String,success: bool,day: int) -> void:
	if id.is_empty(): return
	var row: Dictionary=rows.get(id,{"done":0,"failed":0,"last":0})
	var key:="done" if success else "failed"
	row[key]=int(row[key])+1
	row["last"]=day
	row["last_success"]=success
	rows[id]=row
	if rows.size()>LINK_LIMIT:
		var oldest:=""
		for k in rows:
			if str(k)==id: continue
			if oldest.is_empty() or int(rows[k]["last"])<int(rows[oldest]["last"]): oldest=str(k)
		rows.erase(oldest)

static func record(s: Dictionary,id: String,client: String,partner: String,day: int,success: bool,paid: int,maps: int,status: String,contract: Dictionary={},role: String="") -> void:
	if id.is_empty(): return
	if not s.get("work_profiles") is Dictionary: s["work_profiles"]={}
	var row: Dictionary=s["work_profiles"].get(id,{"first":day,"last":day,"earned":0,"maps":0,"streak":0,"pause_until":0,"customers":{},"partners":{},"reviews":[]})
	row["last"]=day
	row["earned"]=int(row["earned"])+paid
	row["maps"]=int(row["maps"])+maps
	row["streak"]=0 if success else int(row["streak"])+1
	# Poor results lead to a break in market participation, not loss of skill.
	# Players keep agency; only autonomous NPCs use this cooldown.
	if id!="you" and int(row["streak"])>=3:
		row["pause_until"]=day+mini(56,7*(int(row["streak"])-2))
	_link(row["customers"],client,success,day)
	_link(row["partners"],partner,success,day)
	if not partner.is_empty():
		var pair: Dictionary=row["partners"][partner]
		pair["tracked"]=int(pair.get("tracked",0))+1
		pair["earned"]=int(pair.get("earned",0))+maxi(0,paid)
		pair["maps"]=int(pair.get("maps",0))+maxi(0,maps)
		pair["last_status"]=status
		pair["last_paid"]=maxi(0,paid)
		pair["last_maps"]=maxi(0,maps)
	# Retain a small public summary after the global transaction archive rolls
	# over. Never store account IDs, client identity or match identifiers here.
	var review: Dictionary={"day":day,"success":success,"status":status,"paid":paid,"maps":maps}
	if not contract.is_empty():
		var detail: Dictionary={"role":role}
		for key in ["accepted","deadline","ready_day","start","target","final_elo","escrow","fee","refund","net_match_delta"]:
			var v: Variant=contract.get(key)
			if v is int or v is float: detail[key]=int(v)
		detail["failure_reason"]=str(contract.get("failure_reason",""))
		var recent: Array=[]
		for item in contract.get("recent_results",[]).slice(0,12):
			if item is Dictionary and item.has("day") and item.has("delta") and item.has("elo"):
				recent.append({"day":int(item["day"]),"delta":int(item["delta"]),"elo":int(item["elo"])})
		detail["recent_results"]=recent
		review["detail"]=detail
		# Private deduplication token, not a display identifier.
		var token:=str(contract.get("id",""))
		if not token.is_empty(): review["order_token"]=token.sha256_text()
	row["reviews"].push_front(review)
	if row["reviews"].size()>REVIEW_LIMIT: row["reviews"].resize(REVIEW_LIMIT)
	s["work_profiles"][id]=row

static func paused(s: Dictionary,id: String,day: int) -> bool:
	return day<int(profile(s,id).get("pause_until",0))

static func affinity(links: Dictionary,id: String) -> float:
	var r: Dictionary=links.get(id,{})
	return clampf(float(r.get("done",0))*18.0-float(r.get("failed",0))*26.0,-100.0,65.0)

# A recent failed cooperation is a cooling-off period, not permanent hatred.
# Old results still contribute to the relationship after the break.
static func partner_signal(links: Dictionary,id: String,day: int) -> Dictionary:
	var r: Dictionary=links.get(id,{})
	var done:=maxi(0,int(r.get("done",0)))
	var failed:=maxi(0,int(r.get("failed",0)))
	var last:=int(r.get("last",0))
	var status:=str(r.get("last_status",""))
	var wait:=14 if status=="BANNED" else 7
	var cooling:=not r.is_empty() and not bool(r.get("last_success",true)) and day<last+wait
	var score:=affinity(links,id)
	if cooling: score=minf(score,-1.0)
	var label:="NEW"
	if cooling: label="COOLDOWN"
	elif done>=2 and done>failed and bool(r.get("last_success",true)): label="TRUSTED"
	elif done>0 and score>=0.0: label="KNOWN"
	elif failed>0: label="RISK"
	return {"kind":label,"score":score,"done":done,"failed":failed,"last":last,"retry_day":last+wait if cooling else 0,"tracked":int(r.get("tracked",0)),"earned":int(r.get("earned",0)),"maps":int(r.get("maps",0)),"last_paid":int(r.get("last_paid",0)),"last_status":status}

static func partner_directory(s: Dictionary,id: String,day: int) -> Array:
	var links: Dictionary=profile(s,id).get("partners",{})
	var result: Array=[]
	for partner in links:
		var row:=partner_signal(links,str(partner),day)
		row["id"]=str(partner)
		result.append(row)
	result.sort_custom(func(a,b):
		if a["score"]!=b["score"]: return float(a["score"])>float(b["score"])
		if a["last"]!=b["last"]: return int(a["last"])>int(b["last"])
		return str(a["id"])<str(b["id"]))
	return result

static func tariff(base: int,id: String,p: Dictionary) -> int:
	# Some poorly reviewed workers compete on price; others refuse to cut it.
	if int(p.get("streak",0))>=2 and posmod(hash(id+"/discount-after-loss"),100)<55:
		return maxi(60,base-mini(15,int(p["streak"])*3))
	return base

static func demand(day: int) -> int:
	# Shared calendar; mild demand seasonality only, no cash minting.
	var month:=int(Dates.date(maxi(1,day))["month"])
	return 115 if month in [6,7,8,12] else 90 if month in [5,9] else 100

# Capture the already-evaluated queue result only once per worker/tick.
# Store counts, never individual round or minute logs.
static func active_queue_contracts(c: Dictionary,day: int) -> Dictionary:
	var s: Dictionary=c.get("darknet_service",{})
	var result: Dictionary={}
	for id in s.get("npc_active",{}):
		var row: Dictionary=s["npc_active"][id]
		if not Policy.is_boost(row) or int(row.get("ready_day",0))>0 or day>int(row.get("deadline",0)): continue
		result[str(id)]=row
		var helper:=str(row.get("helper",""))
		if not helper.is_empty(): result[helper]=row
	var human: Dictionary=s.get("active",{})
	var partner:=str(human.get("helper",""))
	if Policy.is_boost(human) and not partner.is_empty() and int(human.get("ready_day",0))==0 and day<=int(human.get("deadline",0)):
		result[partner]=human
	return result

static func observe(row: Dictionary,worker: String,tick: int,reason: String,channel: String="queue") -> void:
	if row.is_empty() or reason.is_empty(): return
	var last: Dictionary=row.get(channel+"_last_tick",{})
	if int(last.get(worker,-1))>=tick: return
	last[worker]=tick
	var counts: Dictionary=row.get(channel+"_samples",{})
	counts[reason]=int(counts.get(reason,0))+1
	row[channel+"_last_tick"]=last
	row[channel+"_samples"]=counts

static func wants_work(c: Dictionary,id: String,day: int,minute: int) -> bool:
	var s: Dictionary=c.get("darknet_service",{})
	var jobs: Dictionary=s.get("npc_active",{})
	if id.is_empty() or day<1 or minute>=1440: return false
	var lead:=str(s.get("npc_helpers",{}).get(id,id))
	var a: Dictionary=jobs.get(lead,{})
	# A human partnership is not permission to start autonomous paid work.
	# The player must actually invite the helper; ordinary leisure remains.
	if a.is_empty(): return false
	# Legacy records may lack the helper field, but an explicit mismatch
	# means the cached helper index is stale.
	if id!=lead and a.has("helper") and str(a["helper"])!=id: return false
	if (a.has("kind") and not Policy.is_boost(a)) or int(a.get("ready_day",0))>0 or day>int(a.get("deadline",0)) or day<int(a.get("accepted",1)): return false
	var raw: Variant=a.get("work_shift",{})
	if not raw is Dictionary: return false
	var shift: Dictionary=raw
	var date: Variant=shift.get("day",0)
	if not (date is int or date is float) or not is_finite(float(date)) or floor(float(date))!=float(date): return false
	if int(date)==day:
		return Shift.has_session(shift,day) if minute<0 else Shift.inside(shift,day,minute)
	if int(date)>day: return false
	# The daily fallback has no exact start time; keep the old unplanned
	# contract behavior, but never override an explicitly empty plan.
	if minute<0: return true
	# Legacy NPC contracts use their old intent until planned.
	# Same deterministic intent for a pair. Availability, sleep, work shifts,
	# club events, fatigue and all daily/weekly limits remain normal queue gates.
	return posmod(hash(str(a.get("id",lead))+"/work/"+str(day)+"/"+str(floori(float(minute)/15.0))),100)<65

# One record per customer, independent of bounded public reviews/history.
static func customer(s: Dictionary,id: String) -> Dictionary:
	return s.get("customer_memory",{}).get(id,{})

static func note_customer(s: Dictionary,id: String,executor: String,day: int,status: String) -> void:
	if id.is_empty() or status=="SERVICE_REMOVED": return
	if not s.get("customer_memory") is Dictionary: s["customer_memory"]={}
	var row: Dictionary=s["customer_memory"].get(id,{"done":0,"failed":0,"unassigned":0,"preferred":"","repeated":0,"repeat_worker":0})
	# Long-lived private customer -> lead links, independent of the public
	# review limit. One row per actual business relationship, not per match.
	if not executor.is_empty() and executor!=id and status!="UNASSIGNED":
		var links: Dictionary=row.get("worker_links",{}) if row.get("worker_links",{}) is Dictionary else {}
		var link: Dictionary=links.get(executor,{})
		# Legacy direct evidence is the completed customer link of this worker.
		# Work.record has already counted the current outcome in production.
		if link.is_empty() and str(row.get("preferred",""))==executor:
			var old: Dictionary=profile(s,executor).get("customers",{}).get(id,{})
			link={"done":maxi(1,int(old.get("done",0))-int(status=="COMPLETED")),"failed":maxi(0,int(old.get("failed",0))-int(status!="COMPLETED"))}
		var key:="done" if status=="COMPLETED" else "failed"
		link[key]=int(link.get(key,0))+1
		link["last"]=day
		link["last_status"]=status
		links[executor]=link
		row["worker_links"]=links
	if status=="COMPLETED":
		if int(row["done"])>0: row["repeated"]=int(row["repeated"])+1
		if not executor.is_empty() and executor==str(row["preferred"]): row["repeat_worker"]=int(row["repeat_worker"])+1
		row["done"]=int(row["done"])+1
		row["preferred"]=executor
		row["next_day"]=day+21
	elif status=="UNASSIGNED":
		row["unassigned"]=int(row["unassigned"])+1
		row["next_day"]=day+28
	else:
		row["failed"]=int(row["failed"])+1
		if executor==str(row["preferred"]):
			row["preferred"]=""
			# A failed order revokes the preferred worker; another proven lead
			# may remain trusted. The existing retry cooldown still applies.
			var links: Dictionary=row.get("worker_links",{})
			var best:=-1
			for other in links:
				if str(other)==executor or not trusted_link(links[other]): continue
				var score:=int(links[other].get("done",0))-int(links[other].get("failed",0))
				if score>best or (score==best and str(other)<str(row["preferred"])):
					best=score
					row["preferred"]=str(other)
		row["next_day"]=day+(84 if status=="BANNED" else 56)
	row["last_day"]=day
	row["last_status"]=status
	s["customer_memory"][id]=row

# Private projections, never exposed by the global executor directory.
static func trusted_link(link: Dictionary) -> bool:
	return int(link.get("done",0))>=2 and int(link.get("done",0))>int(link.get("failed",0)) and str(link.get("last_status",""))=="COMPLETED"

static func customer_network(s: Dictionary,client: String) -> Dictionary:
	var memory:=customer(s,client)
	var direct: Dictionary={}
	for id in memory.get("worker_links",{}):
		var raw: Variant=memory["worker_links"][id]
		if raw is Dictionary and not str(id).is_empty() and str(id)!=client:
			direct[str(id)]=raw
	# The old preferred field is evidence of a past successful order, not
	# evidence of every past contract. Never reconstruct unknown clients.
	var previous:=str(memory.get("preferred",""))
	if not previous.is_empty() and previous!=client and not direct.has(previous) and int(memory.get("done",0))>0:
		var old: Dictionary=profile(s,previous).get("customers",{}).get(client,{})
		direct[previous]={"done":maxi(1,int(old.get("done",0))),"failed":int(old.get("failed",0)),"last":int(memory.get("last_day",0)),"last_status":"COMPLETED"}
	var recommended: Dictionary={}
	var circle: Array[String]=[]
	var sources: Array=direct.keys()
	sources.sort()
	for source in sources:
		var link: Dictionary=direct[source]
		if str(link.get("last_status",""))!="COMPLETED" or int(link.get("done",0))<=int(link.get("failed",0)): continue
		if trusted_link(link): circle.append(str(source))
		# One hop only: a known successful worker can introduce an actual
		# proven coworker. No roster scan, no public skill or ownership lookup.
		var partners: Dictionary=profile(s,str(source)).get("partners",{})
		for id in partners:
			var partner: Dictionary=partners[id]
			if str(id).is_empty() or str(id)==client or str(id)==str(source) or direct.has(str(id)): continue
			if int(partner.get("done",0))<2 or int(partner.get("done",0))<=int(partner.get("failed",0)) or partner.get("last_success",true)==false: continue
			var reverse: Dictionary=profile(s,str(id)).get("partners",{}).get(str(source),{})
			if int(reverse.get("done",0))<2 or int(reverse.get("done",0))<=int(reverse.get("failed",0)) or reverse.get("last_success",true)==false: continue
			if not recommended.has(str(id)):
				recommended[str(id)]=str(source)
	return {"direct":direct,"recommended":recommended,"circle":circle}

static func network_signal(network: Dictionary,worker: String) -> Dictionary:
	var direct: Dictionary=network.get("direct",{}).get(worker,{})
	if not direct.is_empty():
		var done:=int(direct.get("done",0))
		var failed:=int(direct.get("failed",0))
		var last_failed:=str(direct.get("last_status","")) not in ["","COMPLETED"]
		var distrust:=last_failed or failed>=done
		var score:=clampf(done*18.0-failed*26.0-(25.0 if last_failed else 0.0),-125.0,65.0)
		# A broken relationship must never grant a positive personal bid bonus
		# simply because many older orders were successful.
		if distrust: score=minf(score,-1.0)
		return {"kind":"DISTRUST" if distrust else ("CIRCLE" if trusted_link(direct) else "KNOWN"),"score":score,"done":done,"failed":failed}
	var source:=str(network.get("recommended",{}).get(worker,""))
	if not source.is_empty(): return {"kind":"REFERRED","score":25.0,"source":source}
	return {"kind":"UNKNOWN","score":0.0}

# Only return the worker's own aggregate business relationships to their UI.
static func relationship_summary(s: Dictionary,worker: String) -> Dictionary:
	var result: Dictionary={"known":0,"circle":0,"distrust":0}
	for client in s.get("customer_memory",{}):
		var row:=customer(s,str(client))
		var link: Dictionary=row.get("worker_links",{}).get(worker,{})
		if link.is_empty() and str(row.get("preferred",""))==worker and int(row.get("done",0))>0:
			var old: Dictionary=profile(s,worker).get("customers",{}).get(str(client),{})
			link={"done":maxi(1,int(old.get("done",0))),"failed":int(old.get("failed",0)),"last_status":"COMPLETED"}
		if link.is_empty(): continue
		result["known"]+=1
		if trusted_link(link): result["circle"]+=1
		elif str(link.get("last_status",""))!="COMPLETED" or int(link.get("failed",0))>=int(link.get("done",0)): result["distrust"]+=1
	return result

static func repeat_interest(row: Dictionary) -> int:
	return 60 if int(row.get("done",0))>0 and not str(row.get("preferred","")).is_empty() and str(row.get("last_status","")) in ["COMPLETED","UNASSIGNED"] else 0

static func _forecast_windows(person: Dictionary,day: int,c: Dictionary,from_minute: int) -> Array:
	if person.is_empty(): return []
	var activity=load("res://scripts/npc_activity.gd")
	if activity.personal_day_off(person,day) or activity.rating_reaction(person,day)=="REST": return []
	# Subtract only actual and expected occupied time, not entire match days.
	if not c.is_empty() and activity.Injuries.blocked(person,day): return []
	return activity.forecast_ranked_windows(person,day,from_minute,c)

static func _slots(person: Dictionary,day: int,c: Dictionary={},from_minute: int=0) -> Array:
	var windows:=_forecast_windows(person,day,c,from_minute)
	return windows if windows.is_empty() else Shift.slots_in_windows(windows)

static func solo_capacity(person: Dictionary,day: int,c: Dictionary,from_minute: int) -> int:
	var windows:=_forecast_windows(person,day,c,from_minute)
	return 0 if windows.is_empty() else Shift.map_capacity_in_windows(windows)

# Forecast actual free hours without committing an appointment, advancing
# the calendar or copying the whole career. Each row is a real contiguous
# ranked window. The user decides whether to play in one of these windows.
static func helper_windows(person: Dictionary,contract: Dictionary,day: int,minute: int,c: Dictionary={},days: int=3) -> Array:
	var result: Array=[]
	if person.is_empty() or int(contract.get("ready_day",0))>0: return result
	var p:=person.duplicate()
	for key in ["npc_activity","condition"]:
		if p.get(key) is Dictionary: p[key]=p[key].duplicate(true)
	var stop:=mini(day+clampi(days,1,7),int(contract.get("deadline",day))+1)
	for at in range(day,stop):
		var from_minute:=minute if at==day else 0
		var slots:=_slots(p,at,c,from_minute)
		var plan:=Shift.intensive(str(contract.get("id",""))+"/helper-preview",at,slots,[],false,from_minute,work_budget(contract,at))
		result.append({"day":at,"windows":plan["windows"],"minutes":plan["planned_minutes"]})
	return result

# A pair needs sustainable common hours, not merely one overlapping session.
# Use the same calendar windows and sustainable work time as solo play.
# Forecast a pair with the same contiguous slots and budget as the live
# shift planner. Prefix totals are compatible with Policy.projected_capacity.
static func duo_capacity_curve(lead: Dictionary,partner: Dictionary,day: int,c: Dictionary={},distance: int=200,days: int=28) -> Array:
	var result: Array=[0]
	if lead.is_empty() or partner.is_empty(): return result
	var a:=lead.duplicate()
	var b:=partner.duplicate()
	for p in [a,b]:
		for key in ["npc_activity","condition"]:
			if p.get(key) is Dictionary: p[key]=p[key].duplicate(true)
	var budget:=Policy.daily_work_minutes(distance)
	for offset in range(clampi(days,0,28)):
		var at:=day+offset
		var minute:=int(c.get("calendar",{}).get("minute",0)) if at==int(c.get("day",0)) else 0
		var maps:=Shift.map_capacity(_slots(a,at,c,minute),_slots(b,at,c,minute),true,budget)
		result.append(int(result[-1])+maps)
	return result

# Use observed payouts rather than inventing alternative income. Small or
# missing samples do not penalize new workers.
static func observed_hourly(s: Dictionary,id: String) -> float:
	var paid:=0
	var maps:=0
	for review in profile(s,id).get("reviews",[]):
		if not review is Dictionary: continue
		paid+=maxi(0,int(review.get("paid",0)))
		maps+=maxi(0,int(review.get("maps",0)))
	return float(paid)/(float(maps)*1.5) if maps>=5 else 0.0

static func duo_capacity(lead: Dictionary,partner: Dictionary,day: int,c: Dictionary={},distance: int=200) -> Dictionary:
	if lead.is_empty() or partner.is_empty(): return {"solo":0,"shared":0,"days":0}
	var a:=lead.duplicate()
	var b:=partner.duplicate()
	for p in [a,b]:
		for key in ["npc_activity","condition"]:
			if p.get(key) is Dictionary: p[key]=p[key].duplicate(true)
	var solo:=0
	var together:=0
	var budget:=Policy.daily_work_minutes(distance)
	var common_days:=0
	for at in range(day,day+7):
		var minute:=int(c.get("calendar",{}).get("minute",0)) if at==int(c.get("day",0)) else 0
		var sa:=_slots(a,at,c,minute)
		var sb:=_slots(b,at,c,minute)
		var a_maps:=Shift.map_capacity(sa,[],false,budget)
		var shared:=Shift.map_capacity(sa,sb,true,budget)
		solo+=a_maps
		together+=shared
		common_days+=int(shared>0)
	return {"solo":solo,"shared":together,"days":common_days}

static func duo_schedule(lead: Dictionary,partner: Dictionary,day: int,c: Dictionary={},distance: int=200) -> bool:
	var capacity:=duo_capacity(lead,partner,day,c,distance)
	# One common slot can be enough for a short job. Longer work should have
	# reasonable shared availability, not a mandatory number of matches.
	return duo_capacity_allowed(capacity,distance)

static func duo_capacity_allowed(capacity: Dictionary,distance: int) -> bool:
	return int(capacity.get("shared",0))>0 and (distance<=75 or int(capacity.get("shared",0))*3>=int(capacity.get("solo",0)))

static func overlap(lead: Dictionary,partner: Dictionary,day: int,c: Dictionary={}) -> bool:
	if lead.is_empty() or partner.is_empty(): return false
	for d in range(day,day+3):
		var minute:=int(c.get("calendar",{}).get("minute",0)) if d==int(c.get("day",0)) else 0
		if int(Shift.choose("overlap",d,_slots(lead,d,c,minute),_slots(partner,d,c,minute),true)["start"])>=0: return true
	return false

# Compare real earned rating with elapsed contract time. Behind schedule?
# Prioritize additional free slots, without overriding sleep or obligations.
static func work_budget(contract: Dictionary,day: int) -> int:
	var gap:=absi(int(contract.get("target",0))-int(contract.get("start",0)))
	var base:=Policy.daily_work_minutes(gap)
	var accepted:=int(contract.get("accepted",day))
	var due:=int(contract.get("deadline",day))
	var duration:=maxi(1,due-accepted)
	var elapsed:=clampi(day-accepted,0,duration)
	var direction:=1 if int(contract.get("target",0))>=int(contract.get("start",0)) else -1
	var progress:=clampi(direction*int(contract.get("net_match_delta",0)),0,gap)
	var behind:=elapsed>=3 and progress*duration<gap*elapsed
	var urgent:=due-day<=maxi(3,ceili(float(duration)*0.25))
	return mini(540,base+(120 if behind or urgent else 0))

static func plan(contract: Dictionary,day: int,lead: Dictionary,partner: Dictionary={},not_before: int=0,c: Dictionary={}) -> void:
	var existing: Variant=contract.get("work_shift",{})
	if existing is Dictionary and existing.get("day")==day: return
	if int(contract.get("ready_day",0))>0 or day>int(contract.get("deadline",0)): return
	var paired:=not str(contract.get("helper","")).is_empty()
	contract["work_shift"]=Shift.intensive(str(contract.get("id","")),day,_slots(lead,day,c,not_before),_slots(partner,day,c,not_before) if paired else [],paired,not_before,work_budget(contract,day))
