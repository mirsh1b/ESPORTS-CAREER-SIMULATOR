extends RefCounted
const DailyPages=preload("res://scripts/daily_stat_pages.gd")
# Compact live aggregates. No replay, simulated bonus points, or fabricated
# historical records. The same slice feeds both the human and NPC ladders.
const Dates = preload("res://scripts/career_dates.gd")
const Memories = preload("res://scripts/career_memories.gd")
const PRICE := 50
const PLAN_PRICES := [0,50,500,1000]
const PLAN_NAMES := ["FREE","COACH BASIC","COACH PRO","COACH ELITE"]
const Progress = preload("res://scripts/dm_progress.gd")
const TERM := 30*1440
const RANK_VERSION := 3
const MIN_RANK_MINUTES := 300
const MIN_RANK_ENCOUNTERS := 500
const MIN_RANK_DAYS := 7
const MIN_DAY_MINUTES := 15
const MIN_DAY_ENCOUNTERS := 20
const PRIZES := [200,120,80,60,40]
const PRIZE_FUND := 500
# Read-only numeric fallback only. Writers still call blank() for owned data.
const EMPTY_TOTAL := [0,0,0,0]
const _EMPTY_READ := {}
const _ALREADY_POSTED_COUNTS := [0,0,0]

static func blank() -> Array:
	return [0,0,0,0]

static func add(a: Array,count: Array,minutes: int) -> void:
	a[0]=int(a[0])+minutes
	a[1]=int(a[1])+int(count[0])
	a[2]=int(a[2])+int(count[1])
	a[3]=int(a[3])+int(count[2])

static func month(s: Dictionary,day: int) -> int:
	if int(s.get("career_month_day",-1))!=day:
		s["career_month_day"]=day
		s["career_month"]=Dates.month_bounds(day).x
	return int(s["career_month"])

# A live migration cannot invent the opponent mix of past encounters.
# Preserve old provisional tables separately, never combine them with new scores.
static func migrate_rankings(s: Dictionary,day: int) -> void:
	var version := int(s.get("ranking_version",0))
	if version>=RANK_VERSION: return
	# v2 already recorded the exact encounters and daily rates used by v3.
	# Keep the open season, qualification days and all frozen payouts.
	if version==2:
		s["ranking_version"]=RANK_VERSION
		return
	var old: Dictionary=s.get("career_seasons",{})
	if not old.is_empty():
		s["legacy_career_seasons"]=old
		s["career_seasons"]={}
	var awards := award_state(s,day)
	awards["next"]=maxi(int(awards["next"]),Dates.month_bounds(day).x)
	s["ranking_version"]=RANK_VERSION
	s["ranking_started_day"]=day

# A confirmed sub-minute receipt updates lifetime counters immediately.
# It cannot qualify for a cash-ranked sample or award a training minute.
static func record_totals(s: Dictionary,p: Dictionary,map_name: String,day: int,minutes: int,count: Array,publication: Publication=null) -> void:
	var id := str(p.get("id",""))
	if id.is_empty() or minutes<0: return
	var profiles: Dictionary
	var batch:=publication!=null and publication.bound
	if batch:
		profiles=publication.profiles
	else:
		if not s.get("career_profiles") is Dictionary: s["career_profiles"]={}
		profiles=s["career_profiles"]
	var profile: Dictionary=profiles.get(id,_EMPTY_READ)
	var fresh:=profile.is_empty()
	if fresh: profile={"since":day,"total":blank(),"maps":{},"weapons":{},"sessions":0,"last_visit":"","last_day":day}
	var weapon:=str(p["weapon"])
	if batch:
		# A private server publication already has the profile directory.
		# Update all three counters together, without packing or replacing
		# any arrays held by the history or rankings UI.
		var overall: Array=profile.total
		var maps: Dictionary=profile.maps
		var guns: Dictionary=profile.weapons
		if not maps.has(map_name): maps[map_name]=blank()
		if not guns.has(weapon): guns[weapon]=blank()
		var arena: Array=maps[map_name]
		var gun: Array=guns[weapon]
		var kills:=int(count[0])
		var deaths:=int(count[1])
		var hs:=int(count[2])
		overall[0]=int(overall[0])+minutes
		overall[1]=int(overall[1])+kills
		overall[2]=int(overall[2])+deaths
		overall[3]=int(overall[3])+hs
		arena[0]=int(arena[0])+minutes
		arena[1]=int(arena[1])+kills
		arena[2]=int(arena[2])+deaths
		arena[3]=int(arena[3])+hs
		gun[0]=int(gun[0])+minutes
		gun[1]=int(gun[1])+kills
		gun[2]=int(gun[2])+deaths
		gun[3]=int(gun[3])+hs
	else:
		add(profile["total"],count,minutes)
		_add_group(profile["maps"],map_name,count,minutes)
		_add_group(profile["weapons"],weapon,count,minutes)
	# Existing live NPC rows have joined_at; unknown legacy visits are not guessed.
	if p.has("joined_at"):
		var visit := (publication.visit_prefix if batch else map_name+"/")+str(p["joined_at"])
		if id=="you" and s.get("session",{}).has("live_ticks"):
			visit += "/v"+str(s.get("live_serial",0))
		if str(profile["last_visit"])!=visit:
			profile["sessions"]=int(profile["sessions"])+1
			profile["last_visit"]=visit
	profile["last_day"]=day
	profile["name"]=str(p.get("name",id))
	if fresh: profiles[id]=profile

static func _add_group(group: Dictionary,key: String,count: Array,minutes: int) -> void:
	if not group.has(key): group[key]=blank()
	add(group[key],count,minutes)

# Private to one synchronous server settlement. Resolve only on the first
# eligible sample so empty and archived days retain their original state.
class Publication:
	var opened:=false
	var season: Variant
	var bound:=false
	var profiles: Dictionary
	var visit_prefix: String

	func bind(s: Dictionary,map_name: String) -> void:
		# Initial creation must keep its position relative to daily ledgers.
		if not s.get("career_profiles") is Dictionary: return
		profiles=s.career_profiles
		visit_prefix=map_name+"/"
		bound=true

static func _open_season(s: Dictionary,day: int) -> Variant:
	migrate_rankings(s,day)
	if day<int(s.get("ranking_started_day",day)): return null
	var key := str(month(s,day))
	if s.get("season_awards",{}).get("archive",{}).has(key): return null
	if not s.get("career_seasons") is Dictionary: s["career_seasons"]={}
	var seasons: Dictionary=s["career_seasons"]
	if not seasons.has(key):
		seasons[key]={}
	return seasons[key]

static func record(s: Dictionary,p: Dictionary,map_name: String,day: int,minutes: int,count: Array,n: int,_opposition: float,rank_sample: Array = [],rank_eligible: bool = true,counts_posted: bool = false,publication: Publication=null) -> void:
	if minutes<=0 or n<2: return
	var id := str(p.get("id",""))
	if id.is_empty(): return
	record_totals(s,p,map_name,day,minutes,_ALREADY_POSTED_COUNTS if counts_posted else count,publication)
	# Career totals are unconditional. Cash-ranked samples need authentic
	# contact expectations from the exact combat slice, and a valid account.
	if n<6 or not rank_eligible or rank_sample.size()!=2: return
	var contacts := int(count[0])+int(count[1])
	var expected := float(rank_sample[0])
	var exposure := float(rank_sample[1])
	if contacts<0 or int(count[0])<0 or int(count[1])<0 or not is_finite(expected) or not is_finite(exposure): return
	if expected<0.0 or expected>float(contacts)+0.00001 or exposure<0.0 or exposure>float(contacts)+0.00001: return
	var season: Variant
	if publication==null:
		season=_open_season(s,day)
	else:
		if not publication.opened:
			publication.season=_open_season(s,day)
			publication.opened=true
		season=publication.season
	if season==null: return
	var r: Dictionary=season.get(id,_EMPTY_READ)
	if r.is_empty():
		r={"name":str(p.get("name",id)),"total":blank(),"expected":0.0,"exposure":0.0,"rank_days":0}
	if day<int(r.get("rate_day",-1)): return
	add(r["total"],count,minutes)
	r["expected"]=float(r["expected"])+expected
	r["exposure"]=float(r["exposure"])+exposure
	# Stability is measured on actual daily normalized performance.
	if int(r.get("rate_day",-1))!=day:
		if int(r.get("day_contacts",0))>=50:
			var rate := _normalized_day(r)
			r["rate_days"]=int(r.get("rate_days",0))+1
			r["rate_sum"]=float(r.get("rate_sum",0.0))+rate
			r["rate_sq"]=float(r.get("rate_sq",0.0))+rate*rate
		r["rate_day"]=day
		r["day_minutes"]=0
		r["day_contacts"]=0
		r["day_residual"]=0.0
		r["day_exposure"]=0.0
		r["day_qualified"]=false
	r["day_minutes"]=int(r["day_minutes"])+minutes
	r["day_contacts"]=int(r["day_contacts"])+contacts
	r["day_residual"]=float(r["day_residual"])+float(count[0])-expected
	r["day_exposure"]=float(r["day_exposure"])+exposure
	if not bool(r["day_qualified"]) and int(r["day_minutes"])>=MIN_DAY_MINUTES and int(r["day_contacts"])>=MIN_DAY_ENCOUNTERS:
		r["rank_days"]=int(r["rank_days"])+1
		r["day_qualified"]=true
	r["name"]=str(p.get("name",id))
	season[id]=r

static func _normalized_day(r: Dictionary) -> float:
	return clampf(0.5+float(r.get("day_residual",0.0))/(float(r.get("day_exposure",0.0))+40.0),0.0,1.0)

# K/(K+D) is K/D mapped to [0,1], with a finite limit at zero deaths.
# The expected wins of a fixed reference player reflect the actual opponents
# and loadouts. A lower expectation means a tougher field.
static func points(r: Dictionary,peak: int) -> int:
	var total: Array=r.get("total",EMPTY_TOTAL)
	var kills := int(total[1])
	var contacts := kills+int(total[2])
	if contacts<=0: return 0
	var volume := float(kills)/maxi(1,peak)
	var efficiency := float(kills)/contacts
	var opposition := clampf(1.0-float(r["expected"])/contacts,0.0,1.0)
	var consistency := _consistency(r)
	return roundi(1000.0*volume+700.0*efficiency+200.0*opposition+100.0*consistency)

static func _consistency(r: Dictionary) -> float:
	var days := int(r.get("rate_days",0))
	var sum := float(r.get("rate_sum",0.0))
	var squared := float(r.get("rate_sq",0.0))
	if int(r.get("day_contacts",0))>=50:
		var rate := _normalized_day(r)
		days+=1
		sum+=rate
		squared+=rate*rate
	# A daily rate is in [0,1], so its standard deviation is at most 0.5.
	# No stability bonus before three days with enough evidence.
	if days<3: return 0.0
	var deviation := sqrt(maxf(0.0,squared/days-pow(sum/days,2.0)))
	return clampf(1.0-2.0*deviation,0.0,1.0)

static func qualified(r: Dictionary) -> bool:
	var totals: Array=r.get("total",EMPTY_TOTAL)
	return int(totals[0])>=MIN_RANK_MINUTES and int(totals[1])+int(totals[2])>=MIN_RANK_ENCOUNTERS and int(r.get("rank_days",0))>=MIN_RANK_DAYS

# Profiles, standings and month-end awards must use the same denominator.
static func ranked_field(season: Dictionary,c: Dictionary,day: int=-1) -> Dictionary:
	var field := {}
	var moderation: Script=load("res://scripts/faceit_moderation.gd") if not c.is_empty() else null
	for id in season:
		var r: Dictionary=season[id]
		if not qualified(r): continue
		if moderation!=null and moderation.banned(c,str(id),day): continue
		field[id]=r
	return field

static func most_kills(field: Dictionary) -> int:
	var peak := 0
	for id in field:
		peak=maxi(peak,int(field[id]["total"][1]))
	return peak

static func ladder(s: Dictionary,first: int,c: Dictionary = {},day: int = -1) -> Array:
	var closed: Dictionary=s.get("season_awards",{}).get("archive",{}).get(str(first),{})
	if not closed.is_empty(): return closed.get("rows",[])
	var result := []
	var season: Dictionary=s.get("career_seasons",{}).get(str(first),{})
	var field := ranked_field(season,c,day)
	var peak := most_kills(field)
	for id in field:
		var r: Dictionary=field[id]
		result.append({"id":str(id),"name":str(r["name"]),"total":r["total"],"points":points(r,peak),"rank_days":int(r["rank_days"]),"expected":float(r["expected"]),"exposure":float(r["exposure"])})
	result.sort_custom(func(a,b):
		if int(a["points"])==int(b["points"]):
			if int(a["rank_days"])!=int(b["rank_days"]): return int(a["rank_days"])>int(b["rank_days"])
			var ac := int(a["total"][1])+int(a["total"][2])
			var bc := int(b["total"][1])+int(b["total"][2])
			if ac!=bc: return ac>bc
			return str(a["id"])<str(b["id"])
		return int(a["points"])>int(b["points"]))
	return result

static func _legacy_daily_rate(r: Dictionary) -> float:
	var k := float(r.get("rate_k",0.0))
	var d := float(r.get("rate_d",0.0))
	return (k+20.0)/(k+d+40.0)

static func _legacy_points(r: Dictionary) -> int:
	# Bayesian smoothing: small samples cannot dominate via a lucky streak.
	var k := float(r.get("weighted_k",0.0))
	var d := float(r.get("weighted_d",0.0))
	var days := int(r.get("rate_days",0))
	var sum := float(r.get("rate_sum",0.0))
	var squared := float(r.get("rate_sq",0.0))
	if float(r.get("rate_k",0.0))+float(r.get("rate_d",0.0))>=50.0:
		var rate := _legacy_daily_rate(r)
		days+=1
		sum+=rate
		squared+=rate*rate
	var deviation := sqrt(maxf(0.0,squared/days-pow(sum/days,2.0))) if days>=3 else 0.0
	return clampi(roundi(2000.0*(k+100.0)/(k+d+200.0)-100.0*deviation),0,2000)

# Old provisional standings are readable but never pay new cash awards.
static func legacy_snapshot(s: Dictionary,first: int) -> Dictionary:
	var source: Dictionary=s.get("legacy_career_seasons",{}).get(str(first),{})
	var rows := []
	for id in source:
		var r: Dictionary=source[id]
		var totals: Array=r.get("total",blank())
		if int(totals[0])<120 or int(totals[1])+int(totals[2])<100: continue
		rows.append({"id":str(id),"name":str(r.get("name",id)),"total":totals,"points":_legacy_points(r)})
	rows.sort_custom(func(a,b): return int(a["points"])>int(b["points"]) if int(a["points"])!=int(b["points"]) else str(a["id"])<str(b["id"]))
	return {"rows":rows,"fund":0,"awards":{},"paid_days":{},"own_total":source.get("you",{}).get("total",blank()),"ranking_version":1}


# The first eligible month is the current month on installation. Existing
# historical tables remain readable but never create retroactive awards.
static func prize(rank: int) -> int:
	return int(PRIZES[rank-1]) if rank>0 and rank<=PRIZES.size() else 0

static func award_state(s: Dictionary,day: int) -> Dictionary:
	if not s.get("season_awards") is Dictionary:
		var first := Dates.month_bounds(day).x
		s["season_awards"]={"first":first,"next":first,"archive":{},"pending":{},"earned":{},"last_day":-1}
	return s["season_awards"]

static func _credit_award(c: Dictionary,id: String,amount: int,day: int) -> bool:
	if id=="you":
		var contract: Script=load("res://scripts/career_contract_data.gd")
		var wallet: Dictionary=contract.state(c)
		wallet["balance"]=int(wallet.get("balance",0))+amount
		return true
	# Same physical cash wallet as AIM monthly prizes. No extra Chronicle
	# credit here: the daily finance ledger would otherwise pay it twice.
	var market: Script=load("res://scripts/skin_market.gd")
	var wallet: Dictionary=c.get("skin_market",{}).get("npc",{}).get(id,{})
	if wallet.is_empty():
		var world: Script=load("res://scripts/faceit_world.gd")
		var profile: Dictionary=world.profile(c,id)
		if profile.is_empty(): return false
		wallet=market._seed(c,market.state(c),profile,day)
	if wallet.is_empty(): return false
	wallet["balance"]=int(wallet.get("balance",0))+amount
	wallet["prizes"]=int(wallet.get("prizes",0))+amount
	return true

static func sync_awards(c: Dictionary,s: Dictionary,day: int) -> void:
	migrate_rankings(s,day)
	var awards := award_state(s,day)
	# Called from the DM clock at bucket boundaries; cheap on normal ticks.
	if day<=int(awards["last_day"]): return
	var current := Dates.month_bounds(day).x
	var first := int(awards["next"])
	var archive: Dictionary=awards["archive"]
	var pending: Dictionary=awards["pending"]
	while first<current:
		var key := str(first)
		if not archive.has(key):
			var rows := ladder(s,first,c,Dates.month_bounds(first).y).duplicate(true)
			var own: Dictionary=s.get("career_seasons",{}).get(key,{}).get("you",{})
			var snapshot := {"rows":rows,"fund":PRIZE_FUND,"awards":{},"paid_days":{},"closed_day":day,"own_total":own.get("total",blank()).duplicate(),"own_rank_days":int(own.get("rank_days",0)),"ranking_version":RANK_VERSION,"tracked_from":maxi(first,int(s.get("ranking_started_day",first)))}
			for i in range(mini(PRIZES.size(),rows.size())):
				var id := str(rows[i]["id"])
				var amount := prize(i+1)
				snapshot["awards"][id]=amount
				pending[key+":"+id]={"month":first,"id":id,"amount":amount}
			archive[key]=snapshot
			# Frozen final rows replace mutable aggregates for completed prize seasons.
			if s.get("career_seasons") is Dictionary: s["career_seasons"].erase(key)
		first=Dates.month_bounds(first).y+1
		awards["next"]=first
	for token in pending.keys():
		var award: Dictionary=pending[token]
		var id := str(award["id"])
		var amount := int(award["amount"])
		var snapshot: Dictionary=archive[str(award["month"])]
		if snapshot["paid_days"].has(id):
			pending.erase(token)
			continue
		var before_income := Memories.income(c) if id=="you" else -1
		if not _credit_award(c,id,amount,day): continue
		snapshot["paid_days"][id]=day
		awards["earned"][id]=int(awards["earned"].get(id,0))+amount
		if id=="you": Memories.income_changed(c,before_income)
		pending.erase(token)
	# Mail only after the actual wallet credit (or for a ranked non-winner).
	for key in archive:
		var snapshot: Dictionary=archive[key]
		if bool(snapshot.get("notified",false)): continue
		var rows: Array=snapshot["rows"]
		var own_rank := 0
		for i in range(rows.size()):
			if rows[i]["id"]=="you": own_rank=i+1; break
		if own_rank>0:
			var amount := int(snapshot["awards"].get("you",0))
			if amount>0 and not snapshot["paid_days"].has("you"): continue
			var mail: Script=load("res://scripts/player_mail.gd")
			mail.send(c,"dm-month:"+str(key),"INFO","CYBERSHOKE","DM_MONTHLY_RESULT","","",0,day,{"month":int(key),"rank":own_rank,"points":int(rows[own_rank-1]["points"]),"prize":amount})
		snapshot["notified"]=true
	awards["last_day"]=day

const FACEIT_SAMPLE := 20
const HEAVY_MINUTES := 300
const MAX_WHOLE := 9007199254740991

# JSON restores whole dollars and minute stamps as floats. Do not convert a
# malformed string/negative/fraction into spendable funds or a paid licence.
static func _whole(value: Variant) -> int:
	if value is int: return int(value) if value>=0 and value<=MAX_WHOLE else -1
	if not value is float or not is_finite(value) or value<0 or value>MAX_WHOLE or floorf(value)!=value: return -1
	return int(value)

static func expires_at(f: Dictionary) -> int:
	if not f.has("dm_coach_until"): return 0
	return maxi(0,_whole(f["dm_coach_until"]))

# Old paid licences retain BASIC access until their original expiry.
static func tier(f: Dictionary,at: int) -> int:
	if at<0 or expires_at(f)<=at: return 0
	var level := _whole(f.get("dm_coach_tier",1))
	return level if level>=1 and level<=3 else 0

static func active(f: Dictionary,at: int) -> bool:
	return tier(f,at)>0

static func price(plan: int) -> int:
	return int(PLAN_PRICES[plan]) if plan>=1 and plan<=3 else -1

static func quote(f: Dictionary,at: int,plan: int) -> int:
	var current := tier(f,at)
	if at<0 or at>MAX_WHOLE-TERM or plan<1 or plan>3 or plan<=current: return -1
	if current==0:
		# Do not replace a corrupt but possibly paid term with a new charge.
		var expiry := _whole(f.get("dm_coach_until",0))
		return price(plan) if expiry>=0 and expiry<=at else -1
	# Upgrade only for the remaining term. No reset of the paid calendar.
	var remaining := clampi(expires_at(f)-at,1,TERM)
	return maxi(1,ceili(float(price(plan)-price(current))*float(remaining)/float(TERM)))

static func can_pay(f: Dictionary,cost: int,reserve: int = 0) -> bool:
	var balance := _whole(f.get("balance"))
	var spent := _whole(f.get("dm_coach_spent",0))
	return cost>0 and reserve>=0 and balance>=cost and balance-cost>=reserve and spent>=0 and spent<=MAX_WHOLE-cost

static func buy(f: Dictionary,at: int,reserve: int = 0,plan: int = 1) -> bool:
	var cost := quote(f,at,plan)
	if not can_pay(f,cost,reserve): return false
	var current := tier(f,at)
	f["balance"]=int(f["balance"])-cost
	if current==0: f["dm_coach_until"]=at+TERM
	f["dm_coach_tier"]=plan
	f["dm_coach_spent"]=int(f.get("dm_coach_spent",0))+cost
	return true

static func observe(p: Dictionary,entry: Dictionary,day: int) -> void:
	var score: Variant=entry.get("rating")
	if day<1 or not entry.has("won") or not (score is int or score is float) or not is_finite(float(score)): return
	var raw_diary: Variant=p.get("dm_coach_matches",[])
	var diary: Array=raw_diary if raw_diary is Array else []
	var match_id := str(entry.get("profile_match_id",""))
	var raw_seen: Variant=p.get("dm_coach_match_ids",null)
	var seen: Dictionary
	if raw_seen is Dictionary:
		seen=raw_seen
	else:
		seen={}
		for previous in diary:
			if previous is Dictionary and not str(previous.get("id","")).is_empty() and str(previous.get("id",""))!="0":
				seen[str(previous["id"])]=true
		p["dm_coach_match_ids"]=seen
	if not match_id.is_empty() and match_id!="0" and seen.has(match_id): return
	var ow := _whole(entry.get("opening_win"))
	var ol := _whole(entry.get("opening_loss"))
	var row := {"id":match_id,"day":day,"rating":float(score),"ow":maxi(0,ow),"ol":maxi(0,ol),"opening_known":ow>=0 and ol>=0}
	var raw_recent: Variant=p.get("dm_coach_recent_matches",null)
	var recent: Array=[]
	if raw_recent is Array:
		recent=raw_recent
	else:
		for previous in diary:
			if not previous is Dictionary: continue
			var played := _whole(previous.get("day"))
			if played>=maxi(1,day-29) and played<=day:
				recent.append(previous.duplicate(true))
	diary.append(row)
	if not match_id.is_empty() and match_id!="0": seen[match_id]=true
	recent.append(row.duplicate()) # New coach rows contain only scalars.
	for i in range(recent.size()-1,-1,-1):
		var recorded := _whole(recent[i].get("day")) if recent[i] is Dictionary else -1
		if recorded<maxi(1,day-29) or recorded>day:
			recent.remove_at(i)
	p["dm_coach_matches"]=diary
	p["dm_coach_recent_matches"]=recent

# The shop, manual drill and calendar must all consume the same paid report.
# Only this human-facing sample is capped; the diary and NPC windows stay intact.
static func player_report(c: Dictionary,s: Dictionary,at: int,allowed: Array) -> Dictionary:
	var wallet: Variant=c.get("pro_career")
	if not wallet is Dictionary: return {}
	var level := tier(wallet,at)
	if level==0: return {}
	return report(c,s,"you",int(c.get("day",1)),level,FACEIT_SAMPLE,allowed)

static func _weakest(weapons: Dictionary,allowed: Array) -> String:
	var name := ""
	var weakest := 0.47
	for w in weapons:
		if not allowed.is_empty() and w not in allowed: continue
		var a: Array=weapons[w]
		if int(a[0])<30 or int(a[1])+int(a[2])<50: continue
		var rate := float(int(a[1])+20)/float(int(a[1])+int(a[2])+40)
		if rate<weakest:
			weakest=rate
			name=str(w)
	return name

static func _drill(out: Dictionary,w: String) -> void:
	out["weapon"]=w
	out["style"]="SPRAY" if w in ["AK-47","M4A1-S","M4A4"] else ("FLICK" if w=="AWP" else "TAP")
	out["reason"]="WEAPON"

static func report(p: Dictionary,s: Dictionary,id: String,day: int,plan: int = 1,limit: int = 0,allowed: Array = []) -> Dictionary:
	var raw_rows: Variant
	if id=="you":
		raw_rows=p.get("dm_coach_recent_matches",p.get("dm_coach_matches",[]))
	else:
		var adaptive: Variant=p.get("adaptive_training",{})
		raw_rows=adaptive.get("recent_matches",adaptive.get("matches",[])) if adaptive is Dictionary else []
	var rows: Array=raw_rows if raw_rows is Array else []
	var n := 0
	var rating := 0.0
	var ow := 0
	var ol := 0
	# Settlement appends observations. Count only real, in-window results
	# toward the sample; an unknown opening split is not a lost duel.
	var opening_samples := 0
	for index in range(rows.size()-1,-1,-1):
		var r: Variant=rows[index]
		if not r is Dictionary: continue
		var played := _whole(r.get("day"))
		if played<maxi(1,day-29) or played>day: continue
		var score: Variant=r.get("rating")
		if not (score is int or score is float) or not is_finite(float(score)): continue
		n+=1
		rating+=float(score)
		if bool(r.get("opening_known",false)) and _whole(r.get("ow"))>=0 and _whole(r.get("ol"))>=0:
			ow+=int(r["ow"])
			ol+=int(r["ol"])
			opening_samples+=1
		if limit>0 and n>=limit: break
	var month_data := dm_window(s,id,day,30)
	var dm: Array=month_data["total"]
	var weapons: Dictionary=month_data["weapons"]
	var out := {"matches":n,"rating":rating/maxf(1.0,float(n)),"ow":ow,"ol":ol,"opening_samples":opening_samples,"dm":dm,"weapon":"AK-47","style":"BALANCED","duration":30,"reason":"INSUFFICIENT"}
	if n>=5 and ow+ol>=8 and float(ow)/float(ow+ol)<0.45:
		out["reason"]="OPENING"
		out["style"]="TAP"
	elif int(dm[0])>=60:
		var weak := _weakest(weapons,allowed)
		if weak.is_empty(): out["reason"]="MAINTAIN"
		else: _drill(out,weak)
	elif n>=5:
		out["reason"]="MAINTAIN"
	if plan>=2:
		var recent := dm_window(s,id,day,7)
		out["weapons"]=weapons
		out["recent"]=recent
		out["previous"]=dm_window(s,id,day-7,7)
		# Don't let an older month-long weakness mask a new measured one.
		# Opening work keeps priority; the fresh focus still appears in PRO.
		var fresh := _weakest(recent["weapons"],allowed)
		out["recent_focus"]=fresh
		if not fresh.is_empty() and (out["reason"]=="MAINTAIN" or (id=="you" and out["reason"]=="WEAPON")):
			_drill(out,fresh)
	if plan>=3:
		# A rolling, optional programme. The player still pays time and energy.
		var recent_total: Array=out["recent"]["total"]
		var busy := int(recent_total[0])>=HEAVY_MINUTES
		var focused: bool = str(out["reason"]) in ["OPENING","WEAPON"]
		out["duration"]=15 if busy else (45 if focused else 30)
		out["programme"]=[int(out["duration"]),0,30,0,30,0,15]
		if id=="you": out["warmup"]=Progress.faceit_period(s,day,30)
	return out

# Merge only the four validated cumulative columns; imported rows may
# retain extra metadata. Keep the same ordered whole-number additions.
static func _merge_total(target: Array,source: Array) -> void:
	for i in range(4): target[i]=int(target[i])+int(source[i])

# Read-only aggregation. Missing days are not fabricated as zero-performance days.
static func dm_window(s: Dictionary,id: String,day: int,length: int) -> Dictionary:
	var total := blank()
	var weapons := {}
	var active_days := 0
	var profiles: Variant=s.get("profile_days",{})
	var profile: Variant=profiles.get(id) if profiles is Dictionary else null
	var book: Variant=profile.get("days") if profile is Dictionary else null
	for date in range(maxi(1,day-length+1),day+1):
		if not book is Dictionary: break
		var daily: Variant=DailyPages.read(book.get(str(date),book.get(date)))
		if not daily is Dictionary or not daily.get("weapons") is Dictionary: continue
		var entries: Dictionary=daily["weapons"]
		var minutes := 0
		for w in entries:
			var a: Variant=entries[w]
			if not a is Array or a.size()<4: continue
			if _whole(a[0])<0 or _whole(a[1])<0 or _whole(a[2])<0 or _whole(a[3])<0 or int(a[3])>int(a[1]): continue
			# Live receipts can carry real K/D before the minute is settled.
			if int(a[0])==0 and int(a[1])==0 and int(a[2])==0: continue
			minutes+=int(a[0])
			_merge_total(total,a)
			var v: Array=weapons[w] if weapons.has(w) else blank()
			_merge_total(v,a)
			weapons[w]=v
		if minutes>0: active_days+=1
	return {"total":total,"weapons":weapons,"active_days":active_days}

static func consider(c: Dictionary,p: Dictionary,f: Dictionary,day: int,reserve: int) -> void:
	var at := (day-1)*1440
	if p.has("retired_day") or bool(p.get("is_alias",false)) or active(f,at) or day<int(f.get("dm_coach_review",1)): return
	if int(f.get("balance",0))-reserve<PRICE: return
	var diary: Array=p.get("dm_coach_matches",p.get("adaptive_training",{}).get("matches",[]))
	var practice: Dictionary=p.get("dm_practice",{})
	if diary.size()<5 or int(practice.get("day",0))<day-7: return
	var id := str(p.get("id",""))
	if id.is_empty() or id=="you" or id.begins_with("npc_alt_"): return
	f["dm_coach_review"]=day+7+posmod((id+"/coach-review/"+str(day)).hash(),7)
	if posmod((id+"/coach-interest").hash(),100)>=18: return
	var evidence := report(p,c.get("cybershoke",{}),id,day)
	if evidence["reason"] not in ["OPENING","WEAPON"]: return
	if posmod((id+"/coach-buy/"+str(day)).hash(),100)<65:
		var available := int(f.get("balance",0))-maxi(0,reserve)
		var preference := posmod((id+"/coach-plan").hash(),100)
		# Expensive analysis is a discretionary purchase, not a mandatory NPC tax.
		var plan := 1
		if available>=price(3)*5 and int(p.get("elo",0))>=2400 and preference<8: plan=3
		elif available>=price(2)*5 and int(p.get("elo",0))>=1800 and preference<30: plan=2
		buy(f,at,reserve,plan)

static func npc_drill(c: Dictionary,p: Dictionary,at: int) -> Dictionary:
	var f: Dictionary=c.get("skin_market",{}).get("npc",{}).get(str(p.get("id","")),{})
	if not active(f,at): return {}
	var day := floori(float(at)/1440.0)+1
	var id := str(p["id"])
	# Paid advice is optional. No extra hours or skill multipliers.
	if posmod((id+"/coach-follow/"+str(day)).hash(),100)>=65: return {}
	var r := report(p,c.get("cybershoke",{}),id,day,tier(f,at))
	return r if r["reason"] in ["OPENING","WEAPON","MAINTAIN"] else {}
