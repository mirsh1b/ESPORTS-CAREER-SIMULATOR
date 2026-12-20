extends RefCounted
# Fictional persistent behavioural profile. No diagnosis or claim about the
# private habits of a real person. Identity preferences survive account swaps.
const Dates=preload("res://scripts/career_dates.gd")
const Form=preload("res://scripts/player_form.gd")
const HASH_NAMESPACE := "/life-v1/"

static func roll(p: Dictionary,salt: String,modulo: int=101) -> int:
	return _roll_key(str(p.get("id","you"))+HASH_NAMESPACE+salt,modulo)

static func _roll_key(key: String,modulo: int=101) -> int:
	var x:=key.hash() & 0xffffffff
	x=((x^(x>>16))*0x45d9f3b)&0xffffffff
	x=((x^(x>>16))*0x45d9f3b)&0xffffffff
	return posmod(x^(x>>16),maxi(1,modulo))

# Independent fictional preferences: competitive strength is not ranked appetite.
# Optional designer-authored preferences are game data, not inferred biography.
static func interest_trait(p: Dictionary,mode: String,seeded_fallback: float=-1.0) -> float:
	var preferences: Variant=p.get("life_preferences",null)
	if seeded_fallback>=0.0:
		return _interest_trait(preferences,"",mode,seeded_fallback)
	return _interest_trait(preferences,str(p.get("id","you"))+HASH_NAMESPACE,mode)

static func seeded_faceit_trait(id: String) -> float:
	return _interest_trait(null,id+HASH_NAMESPACE,"FACEIT")

static func _interest_trait(preferences: Variant,prefix: String,mode: String,seeded_fallback: float=-1.0) -> float:
	var configured: Variant=preferences.get(mode,null) if preferences is Dictionary else null
	if (configured is int or configured is float) and is_finite(float(configured)):
		return clampf(float(configured),0.02,2.50)
	if seeded_fallback>=0.0: return seeded_fallback
	var u:=float(_roll_key(prefix+"interest-v2/"+mode,1001))/1000.0
	if mode=="FACEIT":
		# Low interest is genuinely low; high interest is not a map quota.
		if u<0.12: return lerpf(0.03,0.18,u/0.12)
		if u<0.35: return lerpf(0.18,0.70,(u-0.12)/0.23)
		if u<0.82: return lerpf(0.70,1.30,(u-0.35)/0.47)
		return lerpf(1.30,2.40,(u-0.82)/0.18)
	if mode in ["TEAM","TRAIN","AIM","DM"]: return lerpf(0.35,1.65,u)
	return lerpf(0.65,1.35,u)

const INTEREST_MODES=["FACEIT","TRAIN","TEAM","AIM","DM","REST","OTHER"]
const FOCUS_MODES=["FACEIT","TEAM","TRAIN","AIM","DM","OTHER","REST","BALANCED"]

static func _focus(prefix: String,epoch: int,weights: Array,total: float) -> String:
	var pick:=float(_roll_key(prefix+"focus/"+str(epoch),10000))/10000.0*total
	for i in range(weights.size()):
		pick-=float(weights[i])
		if pick<0.0: return str(FOCUS_MODES[i])
	return "BALANCED"

static func _focus_multiplier(focus: String,activity: String) -> float:
	if focus=="BALANCED": return 1.0
	if focus==activity: return 1.8
	if focus=="OTHER": return 0.33 if activity=="FACEIT" else (0.85 if activity=="TEAM" else 0.65)
	if focus=="REST": return 0.45 if activity=="FACEIT" else 0.70
	if activity=="FACEIT": return 0.56
	if activity=="TEAM": return 0.90
	return 0.80

# Different identity-specific epoch lengths and offsets, with a gradual
# transition over the first three days. This is pure date/identity data:
# no rerolls when UI opens, the account changes, or a save is loaded.
static func _rhythm(p: Dictionary,day: int) -> Dictionary:
	var prefix:=str(p.get("id","you"))+HASH_NAMESPACE
	var length:=9+_roll_key(prefix+"rhythm-length",24)
	var shifted:=day+_roll_key(prefix+"rhythm-offset",length)
	var epoch:=floori(float(shifted)/float(length))
	var fraction:=clampf(float(posmod(shifted,length)+1)/3.0,0.0,1.0)
	# Both epochs use the same preferences, in the same weight order.
	# Share this projection only inside the pure call; saves and later
	# computations must use their own authoritative identity/preferences.
	var preferences: Variant=p.get("life_preferences",null)
	var weights: Array=[]
	var total:=0.0
	for key in FOCUS_MODES:
		var w:=0.8 if key=="BALANCED" else _interest_trait(preferences,prefix,key)
		weights.append(w)
		total+=w
	var current:=_focus(prefix,epoch,weights,total)
	var previous:=_focus(prefix,epoch-1,weights,total) if fraction<1.0 else current
	var mood_prefix:=prefix+"mood/"
	var day_suffix:="/"+str(day)
	var factors: Dictionary={}
	for activity in INTEREST_MODES:
		var swing:=lerpf(_focus_multiplier(previous,activity),_focus_multiplier(current,activity),fraction)
		var noise:=0.75+0.005*float(_roll_key(mood_prefix+activity+day_suffix))
		factors[activity]=swing*noise
	return {"day":day,"focus":current,"until":day+length-posmod(shifted,length)-1,"factors":factors}

static func rhythm(p: Dictionary,day: int) -> Dictionary:
	var saved: Dictionary=p.get("life_rhythm_v2",{})
	if int(saved.get("day",0))==day and saved.get("factors") is Dictionary: return saved
	return _rhythm(p,day)

# A rare outside obligation or a voluntary evening doing something else.
# These are fictional time windows, not results from an external game.
static func _event(p: Dictionary,day: int,focus: String,resolve_focus: bool=false) -> Dictionary:
	if day<=1: return {}
	var chance:=roll(p,"unexpected/%d"%day,10000)
	var kind: String=""
	if chance<65: kind="URGENT"
	elif chance<250: kind="SOCIAL"
	elif chance<550:
		kind="OTHER_GAME"
	elif chance<1800:
		# Legacy DM probes often have no saved rhythm. Only this narrow
		# range needs the focus draw. Never rebuild all factors otherwise.
		if resolve_focus: focus=str(rhythm(p,day).get("focus","BALANCED"))
		if focus=="OTHER": kind="OTHER_GAME"
	if kind.is_empty(): return {}
	var start:= (600+15*roll(p,"event-start/%d"%day,53)) if kind=="URGENT" else (960+15*roll(p,"event-start/%d"%day,29))
	var duration:= (60+15*roll(p,"event-duration/%d"%day,13)) if kind=="URGENT" else (45+15*roll(p,"event-duration/%d"%day,10))
	return {"kind":kind,"start":start,"end":mini(1440,start+duration)}

static func event(p: Dictionary,day: int) -> Dictionary:
	if day<=1: return {}
	var saved: Dictionary=p.get("life_rhythm_v2",{})
	if int(saved.get("day",0))==day and saved.get("event") is Dictionary: return saved["event"]
	return _event(p,day,"",true)

static func event_busy(p: Dictionary,day: int,minute: int,urgent_only: bool=false) -> bool:
	var planned:=event(p,day)
	if planned.is_empty() or (urgent_only and planned["kind"]!="URGENT"): return false
	return minute>=int(planned["start"]) and minute<int(planned["end"])

static func discipline(p: Dictionary) -> float:
	return 0.60+0.008*float(roll(p,"DISCIPLINE"))

# Explicit fictional calendar breaks: existing started events are never
# cancelled. New cups begin only when all their dates are outside the break.
static func offseason(day: int) -> bool:
	var d:=Dates.date(day)
	var month:=int(d["month"])
	var date:=int(d["day"])
	return (month==12 and date>=23) or (month==1 and date<=7) or (month==7 and date>=8 and date<=21)

static func cup_start(day: int) -> int:
	var start:=day+posmod(3-Dates.weekday(day),7)
	while offseason(start) or offseason(start+1) or offseason(start+2) or offseason(start+3):
		start+=7
	return start

static func mode(p: Dictionary,day: int) -> String:
	var data: Dictionary=p.get("life_phase_v1",{})
	if int(data.get("day",0))!=day: return "NORMAL"
	return str(data.get("mode","NORMAL"))

static func factor(p: Dictionary,day: int,activity: String,seeded_fallback: float=-1.0) -> float:
	if day<=1: return 1.0
	var base:=interest_trait(p,activity,seeded_fallback)*float(rhythm(p,day).get("factors",{}).get(activity,1.0))
	if activity=="TRAIN": base*=discipline(p)
	match mode(p,day):
		"RECOVERY": return base*(0.35 if activity=="FACEIT" else 0.50)
		"VACATION": return base*0.40
		"OFFSEASON": return base*(1.15 if activity=="FACEIT" else 0.85)
		"FREE_AGENT","BENCH": return base*(1.15 if activity=="FACEIT" or activity=="TRAIN" else 1.0)
		"COMPETITION": return base*(0.85 if activity=="FACEIT" else 1.10)
	return base

static func update(p: Dictionary,day: int,club: String,bench: bool,competitive: bool) -> Dictionary:
	var saved: Dictionary=p.get("life_rhythm_v2",{})
	if int(saved.get("day",0))!=day or not saved.get("event") is Dictionary:
		var daily:=_rhythm(p,day)
		daily["event"]=_event(p,day,str(daily["focus"]))
		p["life_rhythm_v2"]=daily
	var old: Dictionary=p.get("life_phase_v1",{})
	if int(old.get("day",0))==day and str(old.get("club",""))==club and bool(old.get("bench",false))==bench: return Form.ensure(p)
	var condition:=Form.ensure(p)
	var mode_now:="NORMAL"
	var until:=day
	var formerly_pro:=bool(old.get("ever_pro",false)) or not club.is_empty()
	if Form.strain(condition)>=35.0 and float(condition["fatigue"])>=45.0 or (str(old.get("mode",""))=="RECOVERY" and Form.strain(condition)>=22.0):
		mode_now="RECOVERY"
	elif str(old.get("mode",""))=="VACATION" and day<=int(old.get("until",0)) and (club.is_empty() or offseason(day)):
		mode_now="VACATION"
		until=int(old["until"])
	elif (club.is_empty() or offseason(day)) and roll(p,"holiday/%d"%day,1000)<4:
		mode_now="VACATION"
		until=day+1+roll(p,"holiday-length/%d"%day,4)
	elif not club.is_empty():
		mode_now="OFFSEASON" if offseason(day) else ("BENCH" if bench else ("COMPETITION" if competitive else "SEASON"))
	elif formerly_pro or (competitive and interest_trait(p,"TEAM")>=1.0): mode_now="FREE_AGENT"
	p["life_phase_v1"]={"day":day,"mode":mode_now,"since":int(old.get("since",day)) if str(old.get("mode",""))==mode_now else day,"until":until,"club":club,"bench":bench,"ever_pro":formerly_pro}
	return condition
