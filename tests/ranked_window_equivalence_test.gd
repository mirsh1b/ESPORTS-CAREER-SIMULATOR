extends SceneTree
# Fixed dictionaries only. No career, time advancement, match or disk save.
const A = preload("res://scripts/npc_activity.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Registry = preload("res://scripts/shared_faceit_queue.gd")

# Independent dfe38dd/5fca698 formula. Do not use the window, habit cache or
# optimized daily/ladder helpers when computing the reference outcome.
func _ladder(p: Dictionary,kind: String,day: int,tick: int) -> bool:
	if day<1 or kind in A.PRO_KINDS or A.Athlete.is_athlete(p) or bool(p.get("faceit_no_account",false)) or p.has("retired_day") or bool(p.get("retired",false)): return false
	if A.personal_roll(p,"ladder-interest",100)>=65: return false
	var roll := A.life_roll(p,day,"monthly-ladder/%d"%tick)
	return roll<12 and (roll<6 or A.Dates.month_bounds(day).y-day<7)

func _interest(p: Dictionary,day: int) -> float:
	var goal := A.ambition_interest(p,day,"FACEIT")*A.casual_age_factor(p,"FACEIT")
	if A.native_daily_enabled:
		var native := A._native_day(p,day)
		if not native.is_empty(): return native[7]*A.LifePhase.factor(p,day,"FACEIT")*goal
	var personal := A.life_roll(p,0,"mode/FACEIT",101)
	var today := A.life_roll(p,day,"mode/FACEIT",101)
	return (0.60+0.004*float(personal)+0.006*float(today))*A.LifePhase.factor(p,day,"FACEIT")*goal

func _reference(p: Dictionary,day: int,minute: int,time_factor: float = -1.0) -> bool:
	var kind := A.category(p)
	var tick := floori(float(minute)/15.0)
	var preference := A.ranked_preference(p,kind) if day>1 else 1.0
	var session := -1.0
	if _ladder(p,kind,day,tick):
		var ladder_roll := A.life_roll(p,day,"ladder-life/%d"%tick)
		var interest := minf(1.0,A.LifePhase.factor(p,day,"FACEIT")*A.casual_age_factor(p,"FACEIT")*preference)
		session=A.ranked_session_scale(p,day,minute)
		if ladder_roll<roundi(100.0*interest*session): return true
	if day<=1 and A.native_ranked_enabled and A._memo_allowed() and not A.Athlete.is_athlete(p) and A.casual_age_factor(p,"FACEIT")==1.0:
		var code := A.NATIVE_RANK_KINDS.find(kind)
		if code>=0:
			var input := PackedFloat64Array([day,minute,str(p.get("id","")).hash(),code,int(A.marathon(p,day)),int(A.rating_reaction(p,day)=="CHASE")])
			var result = ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",1,input)
			if result is PackedFloat64Array and result.size()==1 and (result[0]==0.0 or result[0]==1.0):
				return result[0]==1.0
	var factor := A.ranked_time_factor(minute) if time_factor<0.0 else time_factor
	var weekend := A.weekend_interest(p,day)
	if A.weekend(day) and kind in ["STUDENT","CASUAL"]: weekend-=0.30
	var chance := float(A.RANKED_ARRIVAL_BASE.get(kind,22))*factor*_interest(p,day)*weekend
	if A.Athlete.is_athlete(p): chance*=float(A.Athlete.config(p).get("chance",38))/100.0
	if A.marathon(p,day): chance*=1.6
	if A.rating_reaction(p,day)=="CHASE": chance*=1.35
	if day<=1 and A.casual_age_factor(p,"FACEIT")==1.0:
		return A.life_roll(p,day,"ranked-arrival/%d"%tick)<clampi(roundi(chance),3,85)
	var roll := A.life_roll(p,day,"ranked-arrival/%d"%tick,10000)
	var threshold := clampf(chance*100.0*preference,0.0,8500.0)
	if roll>=roundi(threshold): return false
	if session<0.0: session=A.ranked_session_scale(p,day,minute)
	return roll<roundi(threshold*session)

func _matches(p: Dictionary,window: A.RankedWindow,factor: float=-1.0) -> bool:
	var before := p.duplicate(true)
	var expected := _reference(p,window.day,window.minute,factor)
	if A._wants_ranked_in_window(p,window)!=expected: return false
	if A._wants_ranked_in_window(p,window,str(p.get("id","")))!=expected: return false
	if A._wants_ranked(p,window.day,window.minute,factor)!=expected: return false
	if factor<0.0 and A.wants_ranked(p,window.day,window.minute)!=expected: return false
	return p==before

func _roll_prefixes() -> bool:
	for id in ["","npc_0001","%n/%04d","CAFÉ/玩家","+١/🐾","npc_900151"]:
		var p := {"id":id}
		for day in [-65535,-1,0,1,365,3649999]:
			for minute in [-31,0,3,14,15,1440,65535]:
				var w:=A.ranked_window(day,minute)
				for salt in [w.monthly,w.ladder,w.arrival]:
					var key:="%s/%d/%s"%[id,day,salt]
					if id+w.day_suffix+salt!=key: return false
					var x:=key.hash() & 0xffffffff
					x=((x^(x>>16))*0x45d9f3b)&0xffffffff
					x=((x^(x>>16))*0x45d9f3b)&0xffffffff
					for modulo in [0,1,100,10000,2147483647]:
						var expected:=posmod(x^(x>>16),maxi(1,modulo))
						if A.life_roll(p,day,salt,modulo,id+w.day_suffix)!=expected: return false
						if A.life_roll(p,day,salt,modulo)!=expected: return false
	return true

func _live_interest_overrides() -> bool:
	var day:=8
	var p: Dictionary={"id":"ranked_trait_fixture/玩家","npc_category":"GRINDER","development":{"age":24},"life_rhythm_v2":{"day":day,"factors":{"FACEIT":1.0}}}
	var seed:=A.LifePhase.seeded_faceit_trait(p["id"])
	var changed:=0
	for at in range(480,1440,15):
		var window:=A.ranked_window(day,at)
		p["life_preferences"]={"FACEIT":0.02}
		p["life_rhythm_v2"]["factors"]["FACEIT"]=0.95
		p["life_phase_v1"]={"day":day,"mode":"RECOVERY"}
		var low:=_reference(p,day,at)
		if not _matches(p,window): return false
		p["life_preferences"]["FACEIT"]=2.50
		p["life_rhythm_v2"]["factors"]["FACEIT"]=2.25
		p["life_phase_v1"]["mode"]="FREE_AGENT"
		var high:=_reference(p,day,at)
		if not _matches(p,window): return false
		if low!=high: changed+=1
		for override in [null,"legacy",INF,NAN,0.0,2.50,3.0]:
			p["life_preferences"]["FACEIT"]=override
			if A.LifePhase.factor(p,day,"FACEIT",seed)!=A.LifePhase.factor(p,day,"FACEIT"): return false
		p.erase("life_preferences")
		if not _matches(p,window): return false
	var missing:=p.duplicate(true)
	missing.erase("id")
	p["id"]=""
	return changed>0 and _matches(p,A.ranked_window(day,1215)) and _matches(missing,A.ranked_window(day,1215))

# Arrival order and patience must match the original loop. This is a single
# in-memory admission scan, not matchmaking. No parties or contracts.
func _queue_order(reverse: bool) -> int:
	var day := 12
	var minute := 1005
	var now := Registry.stamp(day,minute)
	var tick := floori(float(now)/Registry.STEP)
	var roster := []
	for i in range(96):
		roster.append({"id":"fixture_%02d"%i,"npc_category":"GRINDER","development":{"age":24},"life_preferences":{"FACEIT":1.8},"life_rhythm_v2":{"day":day,"factors":{"FACEIT":1.0}}})
	if reverse: roster.reverse()
	var c := {"faceit_players":roster,"living_world":{"personal_clock_day":day},"underground_lfg":{"tick":tick}}
	var expected := {}
	var baseline := c.duplicate(true)
	for p in baseline["faceit_players"]:
		if not _reference(p,day,minute) or not A.can_play(baseline,p,day,minute): continue
		var id := str(p["id"])
		var patience := mini(Registry.MAX_WAIT_MINUTES,18+posmod(("%s/%d/patience"%[id,tick]).hash(),43))
		expected[id]={"since":now,"until":now+patience}
	Registry.refresh(c,day,minute)
	var actual := Registry.entries_of(c)
	if actual!=expected or actual.keys()!=expected.keys() or int(Registry.state(c)["joined"])!=expected.size(): return -1
	return actual.size()

func _edge_cases() -> bool:
	var p := {"id":"fixture","npc_category":"STREAMER","life_rhythm_v2":{"day":12,"factors":{"FACEIT":1.0},"event":{}},"life_preferences":{"FACEIT":1.0}}
	var ladder := A.ranked_window(12,1005,0.0)
	var solo := A.ranked_window(12,795,0.12)
	if not _matches(p,ladder,0.0) or not _matches(p,solo,0.12): return false
	p["npc_activity"]={"training_plan_day":12,"training_plan_minute":800}
	if not _matches(p,solo,0.12): return false
	p["npc_activity"]={}
	p["condition"]={"fatigue":55.0}
	if not _matches(p,ladder,0.0): return false
	p["npc_activity"]["last_end"]=Registry.stamp(12,1005)-240
	if not _matches(p,ladder,0.0): return false
	p["id"]="npc_7893"
	p["npc_activity"]={"sleep_plan_start":Registry.stamp(13,7)}
	return _matches(p,A.ranked_window(12,1439)) and _matches(p,A.ranked_window(13,0))

func _choices() -> int:
	var checks := 0
	for i in range(64):
		var id := "npc_%04d"%i
		for salt in ["dm-day/81","dm-specialist-v1","dm-early","dm-day/81"]:
			for count in [1,3,41,100,1000,10000]:
				var rng := RandomNumberGenerator.new()
				rng.seed=(id+"/"+salt).hash()
				if DM._personal_choice({"id":id},salt,count)!=rng.randi_range(0,count-1): return -1
				checks+=1
	return checks

func _initialize() -> void:
	var worker := Thread.new()
	if worker.start(_choices)!=OK:
		quit(1)
		return
	var choices := _choices()
	if int(worker.wait_to_finish())!=choices or choices<1:
		printerr("DM choices changed")
		quit(1)
		return
	print("PASS: ",2*choices," exact DM choices")
	if not _roll_prefixes():
		printerr("Changed deterministic ranked roll key")
		quit(1)
		return
	if not _live_interest_overrides():
		printerr("Changed live ranked preference, daily rhythm or career-phase override")
		quit(1)
		return
	if not _edge_cases():
		printerr("Explicit factor, fatigue or overnight mismatch")
		quit(1)
		return
	var arrivals := _queue_order(false)
	if arrivals<2 or _queue_order(true)!=arrivals:
		printerr("Shared queue order, timestamps or membership changed")
		quit(1)
		return
	print("PASS: ",arrivals," admissions in each roster order; explicit factors and midnight")
	var checks := 0
	var schedules := 0
	for day in [1,5,6,12,31,81,3650,5]:
		for minute in [-1,0,14,15,480,494,495,1005,1200,1439,1440]:
			var window := A.ranked_window(day,minute)
			for i in range(24):
				var id := "npc_900153" if i==0 else "npc_%04d"%i
				var p := {"id":id,"development":{"age":16+i},"skill":40.0+2*i,"career_life":{"club":"","mix":""},"life_rhythm_v2":{"day":day,"factors":{"FACEIT":1.0}}}
				var uid := "faceit_primary_"+id
				p["faceit_account_uid"]=uid
				p["link_faceit_public_uid"]=uid
				p["link_identity"]={"profile_ambition":{"version":1,"kind":"FACEIT_WINS","account_uid":uid,"started":day,"target":12,"base":1}}
				for stage in range(8):
					if stage==1:
						p["ranked_psychology"]={"reaction":"CHASE","until":day}
						p["career_life"]["club"]="probe_team"
					if stage==2:
						p["link_identity"]["profile_ambition"]["completed"]=day
						p["life_phase_v1"]={"day":day,"mode":"RECOVERY"}
						p["life_rhythm_v2"]["factors"]["FACEIT"]=0.3
						p["development"]["age"]=66
						p["life_preferences"]={"FACEIT":0.08}
					if stage==3:
						p["career_life"]["club"]=""
						p["career_life"]["mix"]="probe"
						p["ranked_psychology"]["until"]=day-1
						p["life_preferences"]["FACEIT"]=2.4
						p["life_rhythm_v2"]["factors"]["FACEIT"]=2.0
					if stage==4:
						p["career_life"]["mix"]=""
						p["npc_occupation"]="DOTA_PRO"
						p["development"]["age"]=24
						p["condition"]={"fatigue":55.0}
					if stage==5:
						p["npc_occupation"]="DOTA_STREAMER"
						p["npc_activity"]={"last_end":Registry.stamp(day,minute)-240}
					if stage==6:
						p["npc_occupation"]=""
						p["npc_category"]="GRINDER"
						p["npc_activity"]={"aim_start":Registry.stamp(day,minute)+4}
					if stage==7:
						p["npc_activity"]={}
						p["ranked_psychology"]={"reaction":"CHASE","until":day}
					if not _matches(p,window):
						printerr("Ranked intent mismatch: ",[day,minute,i,stage])
						quit(1)
						return
					checks+=1
				if minute<0 or minute>=1440 or A.personal_busy(p,day,minute) or A.aim_busy(p,day,minute): continue
				var c := {"living_world":{"personal_clock_day":day}}
				if not A.commitment(c,p,day,minute).is_empty(): continue
				var clone := p.duplicate(true)
				if A.routine_status(c,p,day,minute)!=A.routine_status(c,clone,day,minute,false,true,false,true) or p!=clone:
					printerr("Prechecked agenda mismatch: ",[day,minute,i])
					quit(1)
					return
				schedules+=1
	if A._ranked_days.size()>A.MEMO_DAYS:
		quit(1)
		return
	A.clear_runtime_memos()
	if not A._ranked_days.is_empty():
		quit(1)
		return
	print("PASS: ",checks," exact ranked decisions; ",schedules," exact prechecked schedules; bounded cache cleared; native ranked=",A.native_ranked_enabled)
	quit()
