extends RefCounted

const Circuit=preload("res://scripts/pro_circuit.gd")
const Dates = preload("res://scripts/career_dates.gd")
const LifePhase = preload("res://scripts/npc_life_phase.gd")
const VERSION := 1
const FORMAT := "PLAYOFF_8"
const DAYS_BETWEEN := 14
const LAST_DAY := 11
const TIERS := ["T3","T2","T1"]
const OFFSETS := [0,4,8]
const PHASES := ["QF","SF","FINAL"]
const SEED_PAIRS := [[0,7],[3,4],[1,6],[2,5]]
# The brands rotate on the career calendar. Saved draws retain their
# original names, dates, seeding and local start times.
const CIRCUITS := {
	"T3":["United21","European Pro League","CCT Europe Series","ESEA Advanced","YaLLa Compass"],
	"T2":["ESL Challenger League","CCT Global Finals","Thunderpick World Championship","FiReLEAGUE","RES Regional Champions"],
	"T1":["IEM Kraków","BLAST Bounty","ESL Pro League","BLAST Open Rotterdam","IEM Rio","BLAST Rivals","IEM Cologne","IEM Beijing"],
}
const DEFAULT_TIME := 18*60
const KICKOFFS := [990,1020,1050,1080,1110,1140]
const CROSS_PAIRS := [[0,4],[2,6],[1,5],[3,7]]
const PURSES := {"T3":6000,"T2":30000,"T1":120000}

# Start on Thursday. Never start a new block that would schedule an
# official date across a seasonal break, including its Wednesday qualifier.
static func anchor(first_day: int) -> int:
	var first := first_day+posmod(3-Dates.weekday(first_day),7)
	while true:
		var eligible := true
		for delta in range(-1,LAST_DAY+1):
			if LifePhase.offseason(first+delta):
				eligible = false
				break
		if eligible: return first
		first += 7
	return first

static func enabled(s: Dictionary) -> bool:
	var settings: Variant = s.get("pro_calendar",{})
	return settings is Dictionary and int(settings.get("version",0))==VERSION and int(settings.get("first_anchor",0))>0

# Only the authoritative calendar can opt in. Never invalidate a saved
# legacy cup, queued map, archive or result, even if its race day is past.
static func activate(s: Dictionary,today: int) -> void:
	if enabled(s) or not s.get("pending_series",[]).is_empty(): return
	if s.has("pro_calendar"): return # Preserve unknown newer versions.
	for event in s.get("events",[]):
		if not event is Dictionary or not bool(event.get("finished",false)): return
	var first := Circuit.anchor(maxi(int(s["next_start"]),today+2))
	s["next_start"] = first
	s["pro_calendar"] = {"version":VERSION,"first_anchor":first,"anchor":0}

static func upgraded(s:Dictionary)->bool:
	return enabled(s) and bool(s.pro_calendar.get("circuit_v2",false))

static func active_anchor(s: Dictionary,day: int) -> int:
	if upgraded(s) and (s.get("events",[]).is_empty() or Circuit.active(s.events[0]) or day>=int(s.next_start)-1):
		var future:=int(s.get("next_start",0))
		if future<=0 or day<future-1 or day>future+180: return 0
		while day>future+5: future=Circuit.anchor(future+7)
		return future if day>=future-1 else 0
	if not enabled(s) or day<int(s["pro_calendar"]["first_anchor"])-1: return 0
	var current := int(s["pro_calendar"].get("anchor",0))
	if current>0 and day>=current-1 and day<=current+LAST_DAY: return current
	var next := int(s.get("next_start",0))
	if next<=0 or day<next-1: return 0
	# Schedule is bounded even when UI asks for decades of forward preview.
	if day>next+DAYS_BETWEEN*12: return 0
	while day>=next+DAYS_BETWEEN-1:
		next = anchor(next+DAYS_BETWEEN)
		if day<next-1: return 0
	return next if day<=next+LAST_DAY else 0

static func days_for(first: int,tier: String) -> Array:
	var index := TIERS.find(tier)
	if index<0: return []
	var start := first+int(OFFSETS[index])
	# Alternate the rest day without moving any division across its
	# four-day window or creating an extra league round.
	var late_semi := posmod(cycle(first)+index,3)==2 and cycle(first)>0
	return [start,start+(2 if late_semi else 1),start+3]

static func cycle(first: int) -> int:
	return floori(float(first-45)/DAYS_BETWEEN)

static func title(first: int,tier: String) -> String:
	var series: Array=CIRCUITS[tier]
	return str(series[posmod(cycle(first),series.size())])

static func times_for(first: int,tier: String) -> Array:
	var times: Array=[]
	var days:=days_for(first,tier)
	for i in days.size():
		# Concurrent league fixtures share the existing official window.
		var shared:=int(days[i])-first in [3,9,10]
		var at:=posmod(cycle(first)+TIERS.find(tier)*2+i, KICKOFFS.size())
		times.append(DEFAULT_TIME if shared else KICKOFFS[at])
	return times

static func minute(event: Dictionary,day: int) -> int:
	var phase:=phase_on(event,day)
	var starts: Variant=event.get("start_minutes",[])
	if phase<0 or not starts is Array or phase>=starts.size(): return DEFAULT_TIME
	var at:=int(starts[phase])
	return at if at in KICKOFFS else DEFAULT_TIME

# All clubs settle through a single daily cursor. Read the issued dates
# even after settlement, so a long skip cannot dispatch the same day twice.
static func club_time(c: Dictionary,day: int) -> int:
	for e in c.get("tournaments",{}).get("events",[]):
		if e is Dictionary and is_playoff(e) and phase_on(e,day)>=0:
			return minute(e,day)
	return DEFAULT_TIME

static func clock(at: int) -> String:
	return "%02d:%02d"%[at/60,at%60]

# Circuit weeks use only the assigned qualifiers, groups and placement games.
# Keep the old rest days for draws already issued under PLAYOFF_8.
static func regular_allowed(s: Dictionary,tier: String,day: int) -> bool:
	if not enabled(s): return true
	if upgraded(s) and (s.get("events",[]).is_empty() or Circuit.active(s.events[0]) or day>=int(s.next_start)-1):
		return active_anchor(s,day)==0 and not Circuit.dedicated(s,day)
	for event in s.get("events",[]):
		if is_playoff(event) and event.tier==tier and phase_on(event,day)>=0: return false
	var first := active_anchor(s,day)
	if first==0: return true
	match day-first:
		2,6: return false
		3: return tier!="T3"
		9,10: return tier!="T1"
	return true

static func is_playoff(event: Dictionary) -> bool:
	return str(event.get("format",""))==FORMAT or Circuit.active(event)

# JSON save round trips have numeric days, not necessarily native ints.
static func phase_on(event: Dictionary,day: int) -> int:
	var days: Variant = event.get("days")
	if not days is Array: return -1
	for index in days.size():
		if int(days[index])==day: return index
	return -1

static func event_id(first: int,tier: String) -> String:
	return "pro-cup/v1/%d/%s" % [first,tier.to_lower()]

static func draft(first: int,edition: int,tier: String) -> Dictionary:
	var days := days_for(first,tier)
	return {"id":event_id(first,tier),"calendar_cycle":first,"edition":edition,"tier":tier,"name":title(first,tier),"format":FORMAT,
		"start_minutes":times_for(first,tier),"cross_draw":posmod(cycle(first)+TIERS.find(tier),2)==1,
		"qualifier_day":first-1,"start":int(days[0]),"end":int(days[2]),"days":days,"prize":PURSES[tier],"status":"QUALIFYING",
		"qualifiers":[],"teams":[],"table":{},"matches":[],"finalists":[],"champion":"","runner_up":"","finished":false}

static func circuit_draft(first:int,edition:int,tier:String)->Dictionary:
	var e:=draft(first,edition,tier)
	# Recurring series use career dates, not a purported future real-world schedule.
	var d:=Dates.date(first)
	var week:=int((int(d.day)-1)/7)
	if tier=="T1":
		var headliners:=["BLAST Bounty","PGL Cluj-Napoca","BLAST Open Singapore","PGL Bucharest","IEM Dallas","BLAST Rivals","Esports World Cup","IEM Cologne","ESL Pro League","CS Asia Championships","FISSURE Playground","BLAST World Final"]
		var rotation:=["IEM Kraków","PGL Astana","IEM Rio","BLAST Open Rotterdam","ESL Pro League","BLAST Rivals","IEM Beijing","IEM Chengdu","IEM Katowice","BLAST Bounty","PGL Belgrade","IEM Melbourne"]
		var name:String=headliners[d.month-1] if week==0 else rotation[posmod((d.month-1)*4+week-1,rotation.size())]
		if name==headliners[d.month-1]: name="BetBoom Dacha Belgrade"
		e.name="%s %d · %02d"%[name,d.year,d.month]
		e.prize=1000000 if week==0 else 400000
	else:
		var brands:Array=CIRCUITS[tier].duplicate()
		brands.append_array(["Roman Imperium Cup","Exort Series","NODWIN Clutch Series"] if tier=="T3" else ["ESL Challenger","Pinnacle Cup","BC Game Masters Championship"])
		e.name="%s · #%d"%[brands[posmod(edition-1,brands.size())],1+int((edition-1)/brands.size())]
	Circuit.configure(e)
	return e

static func create_circuit(s:Dictionary,first:int,rankings:Array)->void:
	s.edition=int(s.edition)+1
	s.pro_calendar.circuit_v2=true
	s.pro_calendar.anchor=first
	s.next_start=Circuit.anchor(first+7)
	s.events=[]
	for tier in TIERS: s.events.append(circuit_draft(first,s.edition,tier))
	Circuit.draw(s.events,rankings)

static func create(s: Dictionary,first: int,fixtures: Array,rankings: Array=[]) -> void:
	var edition := int(s["edition"])+1
	s["edition"] = edition
	s["pro_calendar"]["anchor"] = first
	s["next_start"] = anchor(first+DAYS_BETWEEN)
	s["events"] = []
	for tier: String in TIERS:
		var e := draft(first,edition,tier)
		for f in fixtures:
			if str(f.get("tier",""))!=tier: continue
			var tags: Array = [str(f["tag"]),str(f["opponent"])]
			tags.sort()
			e.qualifiers.append({"id":"%s/qualifier/%s/%s" % [e.id,tags[0],tags[1]],"day":first-1,
				"a":tags[0],"b":tags[1],"status":"PENDING","winner":"","map_id":0})
		if not rankings.is_empty():
			e.invite_ranks = {}
			e.invite_points = {}
			# The rotating bye cannot receive an invitation to this draw.
			var entrants:Dictionary={}
			for q in e.qualifiers:
				entrants[q.a]=true
				entrants[q.b]=true
			for row in rankings:
				if row.tier!=tier or not entrants.has(row.tag): continue
				e.invite_ranks[row.tag] = int(row.rank)
				e.invite_points[row.tag] = int(row.points)
			e.direct = invitations(e)
		s["events"].append(e)

# The Wednesday league round stays intact. A direct entrant can lose
# without losing its berth. Remaining berths go to the highest seeded
# winners, so no additional matches or synthetic map receipts are needed.
static func invitations(event: Dictionary) -> Array:
	var limit := int({"T1":4,"T2":2}.get(event.tier,0))
	var out := []
	var ranks: Dictionary = event.invite_ranks
	var order := ranks.keys()
	order.sort_custom(func(a,b):return int(ranks[a])<int(ranks[b]))
	for tag in order:
		if out.size()>=limit: break
		if int(event.invite_points.get(tag,0))<=0: continue
		if event.tier=="T2" and int(ranks[tag])<13: continue
		out.append(tag)
	return out

static func seeded_field(event: Dictionary,winners: Array,participants: Dictionary) -> Array:
	if not event.has("invite_ranks"): return [] if event.has("direct") else winners
	var ranks: Variant = event.invite_ranks
	if not ranks is Dictionary or ranks.size()!=16 or not event.get("invite_points") is Dictionary: return []
	var seen := {}
	for tag in ranks:
		var rank := int(ranks[tag])
		if rank<1 or rank>49 or seen.has(rank) or not participants.has(tag): return []
		seen[rank]=true
	var field := invitations(event)
	if event.get("direct")!=field: return []
	var by_rank := func(a,b):return int(ranks[a])<int(ranks[b])
	winners.sort_custom(by_rank)
	for tag in winners:
		if field.size()==8: break
		if tag not in field: field.append(tag)
	field.sort_custom(by_rank)
	return field

static func qualifier(s: Dictionary,tier: String,day: int,a: String,b: String) -> Dictionary:
	for raw in s.get("events",[]):
		if not raw is Dictionary or not is_playoff(raw) or raw.get("tier")!=tier or int(raw.get("qualifier_day",0))!=day: continue
		for q in raw.get("qualifiers",[]):
			if q is Dictionary and ((q.a==a and q.b==b) or (q.a==b and q.b==a)): return q
	return {}

static func settle_qualifier(s: Dictionary,job: Dictionary,result: Dictionary,map_id: int) -> bool:
	var id := str(job.get("qualifier_id",""))
	if id.is_empty() or bool(result.get("settlement_rejected",false)): return false
	var a := str(result.get("a",""))
	var b := str(result.get("b",""))
	var q := qualifier(s,str(job["tier"]),int(job["day"]),a,b)
	if q.is_empty() or q.id!=id or q.status!="PENDING": return false
	var winner := str(result.get("winner",""))
	if winner!="" and winner not in [a,b]: return false
	if bool(result.get("forfeit",false)):
		q.status = "VOID" if winner.is_empty() else "WALKOVER"
		q.winner = winner
		return true
	var maps: Variant = result.get("maps")
	if not maps is Array or maps.size()!=1 or map_id<=0: return false
	if int(result.get("a_maps",0))+int(result.get("b_maps",0))!=1 or winner!=(a if int(result.get("a_maps",0))==1 else b): return false
	q.status = "PLAYED"
	q.winner = winner
	q.map_id = map_id
	return true

static func seed(event: Dictionary) -> bool:
	if Circuit.active(event): return event.status=="BRACKET"
	if str(event.get("status",""))=="BRACKET": return true
	if str(event.get("status",""))!="QUALIFYING" or event.qualifiers.size()!=8: return false
	var tags := {}
	var winners: Array = []
	for q in event.qualifiers:
		if str(q.status) not in ["PLAYED","WALKOVER"] or q.winner not in [q.a,q.b] or q.a==q.b or q.a=="" or q.b=="": return false
		if tags.has(q.a) or tags.has(q.b): return false
		if (q.status=="PLAYED" and int(q.map_id)<=0) or (q.status=="WALKOVER" and int(q.map_id)!=0): return false
		tags[q.a] = true
		tags[q.b] = true
		winners.append(str(q.winner))
	winners = seeded_field(event,winners,tags)
	if winners.size()!=8: return false
	event.teams = winners
	for tag in winners:
		event.table[tag] = {"wins":0,"losses":0,"round_diff":0}
	event.status = "BRACKET"
	return true

static func slot_id(event: Dictionary,stage: String,slot: int) -> String:
	return "%s/%s/%d" % [str(event["id"]),stage.to_lower(),slot+1]

# Stable presentation model, including unplayed slots. Partial results
# can only unlock their own next side, never seed an arbitrary replacement.
static func bracket(event: Dictionary) -> Array:
	if Circuit.active(event): return Circuit.bracket(event)
	if not is_playoff(event): return []
	var played := {}
	for m in event.get("matches",[]):
		if m is Dictionary and m.has("id"): played[m.id] = m
	var pairs: Array=CROSS_PAIRS if event.get("cross_draw",false) else SEED_PAIRS
	var boxes: Array = []
	for i in PHASES.size():
		var n: int = [4,2,1][i]
		for index in n:
			var stage: String = PHASES[i]
			var id := slot_id(event,stage,index)
			var sources: Array = []
			var a := ""
			var b := ""
			if i==0:
				if event.teams.size()==8:
					a = str(event.teams[pairs[index][0]])
					b = str(event.teams[pairs[index][1]])
			else:
				var previous: String = PHASES[i-1]
				sources = [slot_id(event,previous,index*2),slot_id(event,previous,index*2+1)]
				a = str(played.get(sources[0],{}).get("winner",""))
				b = str(played.get(sources[1],{}).get("winner",""))
			boxes.append(Circuit.Outcomes.annotate({"id":id,"stage":stage,"slot":index,"day":int(event.days[i]),"minute":minute(event,int(event.days[i])),"best_of":3 if i==2 else 1,"from":sources,
				"a":a,"b":b,"state":"DONE" if played.has(id) else ("VOID" if bool(event.get("finished",false)) else ("READY" if a!="" and b!="" else "WAITING")),
				"winner":str(played.get(id,{}).get("winner",""))},played))
	return boxes

static func series_on(event: Dictionary,day: int) -> Array:
	return bracket(event).filter(func(box): return int(box.day)==day)

static func maps_on(event: Dictionary,tag: String,day: int) -> int:
	if not is_playoff(event) or tag.is_empty(): return 0
	if Circuit.active(event):
		if tag not in event.teams or phase_on(event,day)<0: return 0
		if event.has("reservations"): return int(event.reservations.get(str(day),{}).get(tag,0))
		for box in series_on(event,day):
			if not box.get("vacancy",false) and tag in [box.a,box.b]: return int(box.best_of)
		return 0
	var phase := phase_on(event,day)
	if phase<0: return 0
	if str(event.get("status",""))=="CANCELLED":
		for m in event.matches:
			if int(m.get("day",0))==day and tag in [m.get("a",""),m.get("b","")]: return 3 if phase==2 else 1
		return 0
	if phase==0:
		if tag in event.get("teams",[]) or tag in event.get("direct",[]): return 1
		if str(event.get("status",""))=="QUALIFYING":
			for q in event.get("qualifiers",[]):
				if q.get("winner","")==tag and event.get("direct",[]).is_empty(): return 1
		return 0
	if tag not in event.get("teams",[]): return 0
	if event.get("matches",[]).any(func(m):return m is Dictionary and m.get("forfeit",false) and (m.get("winner","")=="" or m.get("bye",false))):
		for box in series_on(event,day):
			if box.get("vacancy",false) and tag in [box.a,box.b]: return 0
	var previous: String = PHASES[phase-1]
	for m in event.get("matches",[]):
		if m.get("stage","")==previous and m.get("winner","")==tag: return 3 if phase==2 else 1
	return 0

static func semifinal_losers(event: Dictionary) -> Array:
	var tags: Array = []
	for m in event.get("matches",[]):
		if m.get("stage","")!="SF" or m.get("bye",false) or str(m.get("winner","")).is_empty(): continue
		var loser := str(m.b if m.winner==m.a else m.a)
		if not tags.has(loser): tags.append(loser)
	return tags

static func share(event: Dictionary,tag: String) -> float:
	if not is_playoff(event): return 0.60 if tag==event.champion else (0.30 if tag==event.runner_up else 0.10)
	if str(event.champion).is_empty(): return 0.0
	if tag==event.champion: return 0.60
	if tag==event.runner_up: return 0.30
	return 0.05 if tag in semifinal_losers(event) else 0.0
