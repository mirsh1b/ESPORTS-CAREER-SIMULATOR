extends RefCounted
# Fictional marketplace personality: stable per identity, independent of reloads.
static func threshold(elo: int, available: int) -> int:
	if elo<1500: return 1 if available<250 else 0
	var rate := 10 if elo<2000 else 95 if elo<2500 else 250 if elo<3500 else 180
	return rate if available<250 else maxi(1,roundi(rate*0.4))

static func advertised(id: String, elo: int) -> int:
	if elo<0: return -1
	if elo<1500 and posmod(hash(id+"/claim"),100)<75:
		return 2500+posmod(hash(id+"/claimed-rating"),1001)
	return elo

static func tariff(id: String, elo: int, done: int, failed: int) -> int:
	var style := posmod(hash(id+"/tariff"),100)
	if elo<1500: return 60+style%26
	if done>=3 and done>failed and style<65:
		return 105+mini(25,done*2+style%12)
	if style>=85: return 65+posmod(hash(id+"/competitive-price"),26)
	return 100

static func quote(base: int, percent: int) -> int:
	if base<=0: return 0
	return maxi(1,roundi(float(base)*percent/100.0))

const MAX_STANDARD_DAYS := 70
const MAX_WORK_DAYS := 84

# Both directions use the actual rating distance, including changed targets.
# These are contractual deadlines, not simulated or promised outcomes.
static func is_boost(job: Dictionary) -> bool:
	return str(job.get("kind",""))=="BOOST" and int(job.get("target",0))>int(job.get("start",0))

static func standard_days(distance: int) -> int:
	var gap:=absi(distance)
	if gap<=50: return 14
	if gap<=75: return 18
	if gap<=125: return 24
	if gap<=200: return 30
	if gap<=350: return 40
	if gap<=500: return 49
	if gap<=750: return 60
	return MAX_STANDARD_DAYS

static func work_term(job: Dictionary) -> int:
	if job.has("start") and job.has("target"):
		return standard_days(int(job["target"])-int(job["start"]))
	return clampi(int(job.get("term",21)),7,MAX_STANDARD_DAYS)

static func search_days(distance: int) -> int:
	var gap:=absi(distance)
	return 14 if gap<=125 else (21 if gap<=350 else 28)

static func counter_days(term: int) -> int:
	return 7 if term<=30 else 14

# A paid shift competes for existing free time, never changes availability.
# Base targets are scheduling intentions, not daily match quotas.
static func daily_work_minutes(distance: int) -> int:
	var gap:=absi(distance)
	return 240 if gap<=75 else (360 if gap<=200 else (450 if gap<=500 else 540))

static func planned_map_capacity(minutes: int,budget: int=540) -> int:
	return maxi(0,floori(float(mini(minutes,budget))/90.0))

# Keep the exact near-term calendar and estimate the distant weeks from the
# last three complete forecast weeks. No hundreds of per-worker day scans.
static func projected_capacity(curve: Array,days: int) -> int:
	if curve.is_empty(): return -1
	var index:=maxi(0,days)
	if index<curve.size(): return int(curve[index])
	var end:=curve.size()-1
	if end<8: return int(curve[-1])
	var start:=maxi(1,end-21)
	var recent:=maxi(0,int(curve[end])-int(curve[start]))
	return int(curve[end])+floori(float(index-end)*float(recent)/float(end-start))

# Funded demand follows the amount of outstanding work, not the directory
# size. Keep a small waiting board even when the NPC work slots are full.
const NPC_PENDING_LIMIT := 6
const ACTIVE_PLUS_PENDING := 4

static func auto_post_budget(day: int,last_post: int,active: int,pending: int,cap: int) -> int:
	if cap<=0 or active<0 or pending<0 or active>cap: return 0
	var free := cap-active
	var target := clampi(2+ceili(float(free)/3.0),2,NPC_PENDING_LIMIT)
	var room := mini(target-pending,cap+ACTIVE_PLUS_PENDING-active-pending)
	var interval := 1 if pending<2 else 2 if free>0 else 3
	if room<=0 or day-last_post<interval: return 0
	return mini(room,2 if pending<=1 and free>=4 else 1)

static func can_auto_post(day: int,last_post: int,active: int,pending: int,cap: int) -> bool:
	return auto_post_budget(day,last_post,active,pending,cap)>0

# Voluntary rotating availability for already enrolled experienced free agents.
# An open shift still needs a free account slot, a legal bid and actual time.
static func market_shift(id: String,day: int,available: int,professional: bool) -> bool:
	var phase := posmod(hash(id+"/anyelo-shift"),7)
	var days := 4 if professional else (3 if available<250 else 2)
	return posmod(day+phase,7)<days

static func customer_interest(ambition: float,losses: int,repeat_bonus: int) -> int:
	return clampi(30+roundi(clampf(ambition,0.0,100.0)*0.35)+(25 if losses>=5 else 0)+maxi(0,repeat_bonus),20,140)

static func distance_band(distance: int) -> String:
	var gap:=absi(distance)
	return "1-75" if gap<=75 else ("76-125" if gap<=125 else ("126-200" if gap<=200 else "201-1000"))

# A bounded counter-offer trades a lower price for a longer initial term.
# The posting itself still expires on its original deadline.
static func contract_terms(base: int, percent: int, job: Dictionary, day: int, flexible: bool=false) -> Dictionary:
	if base<=0 or percent<60 or percent>130: return {}
	if job.has("kind") and not is_boost(job): return {}
	var term:=work_term(job)
	var created:=int(job.get("created",day))
	var expiry:=int(job.get("search_deadline",job.get("deadline",created+term)))
	if day<created or day>expiry: return {}
	var due:=day+term
	var rate:=percent
	if flexible:
		rate=maxi(60,percent-10)
		var longer:=day+mini(term+counter_days(term),MAX_WORK_DAYS)
		if longer<=due or quote(base,rate)>=quote(base,percent): return {}
		due=longer
	return {"tariff":rate,"quote":quote(base,rate),"due":due,"extra_days":due-(day+term),"flexible":flexible}

# Forecast only: estimates net gain from a public rating gap, not actual skill
# or a promised win rate. Even a strong worker can lose every match.
static func estimated_maps(job: Dictionary,claimed: int) -> int:
	var distance:=absi(int(job["target"])-int(job["start"]))
	var margin:=claimed-int(job["target"])
	var probability:=clampf(0.5+float(margin)/4000.0,0.52,0.80)
	var gain:=25.0*(2.0*probability-1.0)
	return ceili(float(distance)/gain)

static func schedule_penalty(required: int,capacity: int) -> float:
	if required<=0 or capacity<0: return 0.0
	return 180.0*clampf(1.0-float(capacity)/float(required),0.0,1.0)

# Public selection: no hidden skill, own rating or fraud flag may enter this score.
static func bid(claimed: int, rating: int, percent: int, tier: String, fatigue: float, budget: int, base: int, target: int, kind: String, token: String, id: String) -> float:
	if kind!="BOOST" or quote(base,percent)>budget: return -1.0
	var margin := claimed-target
	if margin<100: return -1.0
	var variation := float(posmod(hash(token+"/"+id+"/bid"),81))-40.0
	return maxf(0.0,100.0+clampf(float(margin)*0.065,-60.0,110.0)+float(rating)*3.0-float(percent-100)*1.5-(0.0 if tier=="" else 150.0)-fatigue+variation)
