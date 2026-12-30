extends "res://scripts/cybershoke/common.gd"

const Combat = preload("res://scripts/cybershoke/combat.gd")
const HabitsModule = preload("res://scripts/cybershoke/habits.gd")
const Records = preload("res://scripts/cybershoke/records.gd")

static func tier(c: Dictionary) -> String:
	var s := Records.state(c)
	return _tier_at(s,stamp(c))

# PRO is a verified status, not a paid tier or a skill bonus.
static func player_pro(c: Dictionary) -> bool:
	return Membership.player_pro(c,int(c.get("day",1)))

static func status(c: Dictionary) -> String:
	return "PRO" if player_pro(c) else tier(c)

# Career standing and paid membership are independent CYBERSHOKE labels.
static func career_status(c: Dictionary,p: Dictionary,at: int) -> String:
	if p.is_empty() or p.has("retired_day") or bool(p.get("retired",false)):
		return "FREE AGENT"
	var id:=str(p.get("id",""))
	if id=="you" or p.has("pro_career"):
		var pro: Dictionary=c.get("pro_career",{}) if c.get("pro_career",{}) is Dictionary else {}
		var deal: Dictionary=pro.get("contract",{}) if pro.get("contract",{}) is Dictionary else {}
		var day:=int(c.get("day",1))
		if not deal.is_empty() and not str(deal.get("tag","")).is_empty() and day>=int(deal.get("start",1)) and day<int(deal.get("end",0)):
			var tier_name:=str(deal.get("tier","")).to_upper()
			if tier_name in ["T1","T2","T3"]:
				return tier_name+" PRO"
		var amateur: Dictionary=pro.get("amateur",{}) if pro.get("amateur",{}) is Dictionary else {}
		if not amateur.is_empty() and not bool(amateur.get("archived",false)):
			return "ACADEMY"
		return "FREE AGENT"
	var category:=Activity.category(p)
	if category in Activity.PRO_KINDS:
		return category+" PRO"
	if category=="SEMI_PRO" or not str(p.get("career_life",{}).get("mix","")).is_empty():
		return "ACADEMY"
	return "FREE AGENT"

static func subscription_status(c: Dictionary,p: Dictionary,at: int) -> String:
	if str(p.get("id",""))=="you" or p.has("pro_career"):
		return tier(c)
	var f: Dictionary=c.get("skin_market",{}).get("npc",{}).get(str(p.get("id","")),{})
	return Membership.paid(f,at)

static func display_status(c: Dictionary,p: Dictionary,at: int) -> String:
	var career:=career_status(c,p,at)
	var paid:=subscription_status(c,p,at)
	return career+((" · "+paid) if paid!="FREE" else "")

static func reserve_access(c: Dictionary) -> bool:
	return player_pro(c) or tier(c)!="FREE"

static func wallet_cents(c: Dictionary) -> int:
	return int(Contracts.state(c)["balance"])*100+int(Records.state(c)["credit_cents"])

static func purchase_cost(c: Dictionary,plan: String) -> int:
	var current := tier(c)
	if plan not in ["PREMIUM","ELITE"] or TIERS.find(plan)<TIERS.find(current):
		return -1
	if current=="PREMIUM" and plan=="ELITE":
		return maxi(1,ceili(float(int(PRICES[plan])-int(PRICES[current]))*float(int(Records.state(c)["expires"])-stamp(c))/(30.0*1440.0)))
	return int(PRICES[plan])

static func buy(c: Dictionary, plan: String) -> bool:
	var s := Records.state(c)
	var cost := purchase_cost(c,plan)
	if cost<0 or not s["session"].is_empty() or wallet_cents(c)<cost:
		return false
	var old := tier(c)
	var until := stamp(c)+30*1440
	if old==plan:
		until = int(s["expires"])+30*1440
	elif old=="PREMIUM" and plan=="ELITE":
		until = int(s["expires"])
	var remainder := wallet_cents(c)-cost
	# Keep sub-dollar change in the CYBERSHOKE wallet, so other whole-dollar
	# economy operations cannot silently round away cents.
	Contracts.state(c)["balance"] = floori(float(remainder)/100.0)
	s["credit_cents"] = posmod(remainder,100)
	s["subscription"] = plan
	s["expires"] = until
	return true

static func has_pro(c: Dictionary, server: int) -> bool:
	for p in Records.state(c)["servers"][server]["rows"]:
		if p["id"]!="you" and bool(p.get("pro",false)):
			return true
	return false

static func queue(c: Dictionary,index: int) -> bool:
	var s := Records.state(c)
	if index<0 or index>=MAPS.size() or not s["session"].is_empty() or not reason(c).is_empty():
		return false
	if int(s["queue_server"])>=0 and int(s["queue_server"])!=index:
		return false
	s["queue_server"] = index
	return true

static func cancel_queue(c: Dictionary) -> void:
	Records.state(c)["queue_server"] = -1

static func owns_queued_seat(c: Dictionary,index: int) -> bool:
	if index<0 or index>=MAPS.size(): return false
	var s: Variant = c.get("cybershoke")
	if not s is Dictionary or s.get("queue_server",-1)!=index: return false
	var active: Variant = s.get("session")
	return active is Dictionary and active.is_empty()

# A click may arrive while the current calendar step is yielding. Release
# only this transient request, without normalizing or rebuilding the roster.
static func release_queued_seat(c: Dictionary,index: int) -> void:
	if owns_queued_seat(c,index): c["cybershoke"]["queue_server"] = -1

static func can_join(c: Dictionary, index: int) -> bool:
	return index>=0 and index<MAPS.size() and Records.state(c)["session"].is_empty() and Records.state(c)["servers"][index]["rows"].size()<(PUBLIC_CAPACITY if not reserve_access(c) else CAPACITY)

# Read-only metrics, from current rows only. ETA assumes currently planned
# departures; a real early exit can shorten it, changes can lengthen it.
static func server_summary(c: Dictionary,index: int) -> Dictionary:
	var s := Records.state(c)
	if index<0 or index>=MAPS.size(): return {}
	var rows: Array = s["servers"][index]["rows"]
	return _summary_at(c,rows,stamp(c))

# The synchronous server cards already have the current minute and plan.
# Standalone callers still resolve access here, not from a previous view.
static func _summary_at(c: Dictionary,rows: Array,now: int,reserve_limit: int = -1) -> Dictionary:
	var total := 0
	var strength := 0.0
	var measured := 0
	var minutes := 0
	var timed := 0
	var pros := 0
	var verified_pros := 0
	var clubs := {}
	var camps := {}
	var departures: Array[int] = []
	var has_owner := false
	for member in rows:
		if member["id"]=="you":
			has_owner = true
			continue
		total += int(member["elo"])
		if member.has("mechanics"):
			strength += float(member["mechanics"])
			measured += 1
		pros += int(member.get("pro",false))
		if bool(member.get("pro",false)) and npc_status(c,HabitsModule._row_profile(c,member),now)=="PRO": verified_pros+=1
		if member.has("joined_at"):
			minutes += maxi(0,now-int(member["joined_at"]))
			timed += 1
		if member.has("departure_bucket") and int(member["departure_bucket"])*WINDOW>now:
			departures.append(int(member["departure_bucket"])*WINDOW-now)
		var tag := str(member.get("club",""))
		if not tag.is_empty() and bool(member.get("pro",false)):
			clubs[tag]=int(clubs.get(tag,0))+1
			if str(member.get("camp",""))==tag: camps[tag]=int(camps.get(tag,0))+1
	var n := rows.size()-int(has_owner)
	var groups := []
	for tag in clubs:
		if int(clubs[tag])>=2: groups.append("%s ×%d"%[tag,clubs[tag]])
	var camp_groups := []
	for tag in camps:
		if int(camps[tag])>=2: camp_groups.append("%s ×%d"%[tag,camps[tag]])
	var limit := reserve_limit if reserve_limit>=0 else (PUBLIC_CAPACITY if not reserve_access(c) else CAPACITY)
	var needed := maxi(0,rows.size()-limit+1)
	if needed>0: departures.sort()
	var eta := 0 if needed==0 else (departures[needed-1] if departures.size()>=needed else -1)
	return {"count":rows.size(),"avg_elo":roundi(float(total)/maxi(1,n)) if n>0 else -1,"mechanics":strength/maxi(1,measured) if measured>0 else -1.0,"avg_minutes":roundi(float(minutes)/maxi(1,timed)) if timed>0 else -1,"pros":pros,"verified_pros":verified_pros,"groups":groups,"camp_groups":camp_groups,"eta":eta}

static func reason(c: Dictionary) -> String:
	return _training_reason(c,STEP)

static func _training_reason(c: Dictionary,horizon: int) -> String:
	# The shared calendar blocks training during medical leave in newer careers.
	if c.get("condition",{}).has("injury") and Calendar.reason(c,"AIM_DUEL").begins_with("Injured."):
		return "INJURED"
	if int(Calendar.state(c)["energy"])<1:
		return "ENERGY"
	if float(Form.ensure(c)["fatigue"])>=Calendar.FATIGUE_LIMIT:
		return "FATIGUE"
	var minute := int(Calendar.state(c)["minute"])
	if not Calendar.Aim.booking_reason(c,horizon).is_empty(): return "AIM_CUP"
	if minute<1080 and minute+horizon>960 and Calendar.Battle.reserve(c,c.day)>0: return "CLUB"
	if minute<Calendar.booking_minute(c) and minute+horizon>=Calendar.booking_minute(c):
		var day := int(c["day"])
		if Cups.player_reserve(c,day)>0: return "CLUB"
		# An active DM minute is occupied to Calendar.advance. Keep the
		# same real amateur booking from becoming an unattended forfeit.
		if Calendar.AmateurCircuit.player_reserve(c,day)>0: return "AMATEUR_CUP"
	return ""

static func join(c: Dictionary, index: int, weapon: String, style: String) -> bool:
	if not can_join(c,index) or not reason(c).is_empty() or not weapon in WEAPONS or not style in _styles_read(weapon):
		return false
	var s := Records.state(c)
	# Settle elapsed NPC time before joining; no backdated kills for the user.
	var server: Dictionary = s["servers"][index]
	var now := stamp(c)
	Combat._seal_background(c,s,index,now)
	s["session"] = {"server":index,"map_id":Maps.IDS[index],"weapon":weapon,"style":style,"start":Calendar.stamp(c),"minutes":0,"k":0,"d":0,"hs":0,"energy":0,"gain":{},"encounters":{},"weapon_stats":{},"timeline":[],"timeline_minutes":0,"day":int(c.get("day",1))}
	var own := HabitsModule.row(World.player_profile(c),weapon,style)
	own["joined_at"]=now
	server["rows"].append(own)
	for participant in server["rows"]:
		Records._set_record_pace(participant,true)
	cancel_queue(c)
	return true

static func change_loadout(c: Dictionary, weapon: String, style: String) -> bool:
	var s := Records.state(c)
	var active: Dictionary = s["session"]
	if active.is_empty() or not weapon in WEAPONS or not style in _styles_read(weapon):
		return false
	if _live and _live.matches(active):
		active.erase("queued_setup")
		if active["weapon"]==weapon and active["style"]==style: return true
		if not _live.packet.is_empty() or int(active.live_ticks)==Trail.TICKS_PER_MINUTE:
			active["queued_setup"] = {"weapon":weapon,"style":style}
			return true
		_live.invalidate()
	if active["weapon"]==weapon and active["style"]==style:
		return true
	active["weapon"] = weapon
	active["style"] = style
	for p in s["servers"][int(active["server"])]["rows"]:
		if p["id"]=="you":
			var fresh := HabitsModule.row(World.player_profile(c),weapon,style)
			for key in ["weapon","style","power","hs_rate","consistency","tempo","sample_k","sample_d","sample_hs","sample_minutes"]:
				p[key] = fresh[key]
			_reset_sample(p)
	return true
