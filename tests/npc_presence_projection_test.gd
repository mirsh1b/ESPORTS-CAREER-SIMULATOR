extends SceneTree
# Independent checks for clocked availability fast paths, no game or saves.
const A = preload("res://scripts/npc_activity.gd")
var checks:=0
var failures:=0

func _check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",label)

func _old_meal(p: Dictionary,day: int,evening: bool) -> Vector2i:
	if day==1 or A.Athlete.is_athlete(p): return Vector2i.ZERO
	var start:=(1080 if evening else 720)+15*A.life_roll(p,day,"meal-evening" if evening else "meal-midday",5)
	if not evening and A.chronotype(p)=="NIGHT": start+=120
	var duration:=15+15*A.personal_roll(p,"meal-length",2)
	var origin:=A.LifeTime.stamp(day,0)
	var entries:=A.LifeTime.entries(p)
	for pass_index in range(entries.size()+1):
		var shifted:=start
		for row in entries:
			if not row is Dictionary or str(row.get("kind",""))=="SLEEPING": continue
			var left:=int(row.get("start",A.LifeTime.NONE))-origin
			var right:=int(row.get("end",A.LifeTime.NONE))-origin
			if start<right and left<start+duration: shifted=maxi(shifted,right)
		if shifted==start: break
		start=shifted
	return Vector2i(start,mini(1440,start+duration)) if start<1440 else Vector2i.ZERO

func _old_flexible(p: Dictionary,day: int,minute: int) -> bool:
	if A.LifePhase.event_busy(p,day,minute) or A._personal_errand(p,day,minute): return true
	if minute>=720:
		var meal:=_old_meal(p,day,false)
		if minute>=meal.x and minute<meal.y: return true
	if minute>=1080:
		var meal:=_old_meal(p,day,true)
		if minute>=meal.x and minute<meal.y: return true
	return false

func _meals() -> void:
	for id in ["fixture_a","fixture_b","npc_0001","npc_900151","fixture_Café/玩家"]:
		for day in [-4,1,2,5,45]:
			var p: Dictionary={"id":id,"development":{"age":24},"life_rhythm_v2":{"day":day,"event":{},"factors":{}}}
			var origin:=A.LifeTime.stamp(day,0)
			for spans in [[],[[699,900]],[[1170,1320],[709,811],[805,999],[990,1097],[1090,1180]],[[1081,1200],[1199,1510]],[[0,1440,"SLEEPING"]]]:
				p["life_intervals"]=[17,{},{"kind":"malformed"}] if not spans.is_empty() else []
				for span in spans:
					p["life_intervals"].append({"start":origin+int(span[0]),"end":origin+int(span[1]),"kind":span[2] if span.size()>2 else "TRAINING"})
				var plan:=A._presence_day(p,day,A.category(p),A.rating_reaction(p,day))
				for evening in [false,true]:
					_check(A.meal_window(p,day,evening,plan)==_old_meal(p,day,evening),"complete shifted meal")
				for minute in range(600,1502,7):
					_check(A.flexible_busy(p,day,minute,plan)==_old_flexible(p,day,minute),"same flexible block at exact minute")
				for span in [_old_meal(p,day,false),_old_meal(p,day,true)]:
					for minute in [span.x-1,span.x,span.y-1,span.y]:
						_check(A.flexible_busy(p,day,minute,plan)==_old_flexible(p,day,minute),"half-open mealtime after in-place reservation update")

func _fatigue() -> void:
	const DAY:=8
	const MINUTE:=915
	var now:=A.LifeTime.stamp(DAY,MINUTE)
	for fatigue in [-5.0,12.0,24.0,59.8,59.95,59.999999999,60.0,60.042,60.049,60.05,60.1,60.13,61.0,68.0,99.9,100.0,INF,NAN]:
		for strain in [0.0,30.0,60.0,99.0]:
			for rest in [-1,0,1,2,60,240,480,1441]:
				for background in [false,true]:
					var p: Dictionary={"id":"fixture_fatigue","condition":{"fatigue":fatigue,"strain":strain},"npc_activity":{"last_end":now-rest}}
					var control:=p.duplicate(true)
					var expected: bool=(float(A.Form.ensure(control)["fatigue"]) if background else A.available_fatigue(control,DAY,MINUTE))>=60.0
					_check(A._fatigue_blocks(p,DAY,MINUTE,background)==expected,"fatigue/strain/rounding boundary")
					if not is_nan(fatigue):
						_check(p==control,"legacy condition initialization preserved")

func _old_aim(c: Dictionary,p: Dictionary,day: int,minute: int,busy: Variant,duration: int) -> bool:
	if A.cup_overlaps(p,day,minute,duration): return false
	if A.faceit_busy(c,str(p.get("id","")),busy) or A.aim_busy(p,day,minute): return false
	if A.dm_busy(c,str(p.get("id","")),day,minute): return false
	var personal:=A.ledger(p)
	if int(personal.get("aim_day",0))==day and int(personal.get("aim_count",0))>=6: return false
	var status:=A.routine_status(c,p,day,minute)
	return status in ["ONLINE","TRAINING"] and A.commitment(c,p,day,minute).is_empty()

func _aim() -> void:
	var allowed:=0
	for day in [1,2,5,20]:
		for minute in [0,30,480,630,720,840,960,1080,1215,1380,1439]:
			var now:=A.LifeTime.stamp(day,minute)
			for mode in range(13):
				var p: Dictionary={"id":"fixture_aim","development":{"age":24},"npc_category":"GRINDER","life_rhythm_v2":{"day":day,"event":{},"factors":{}}}
				var busy: Variant={}
				var c: Dictionary={"day":day,"living_world":{"personal_clock_day":day}}
				match mode:
					1: p["life_intervals"]=[{"kind":"TRAINING","start":now-5,"end":now+5}]
					2: p["life_intervals"]=[{"kind":"ONLINE","start":now-5,"end":now+5}]
					3: p["npc_activity"]={"days":{"1":4},"aim_day":day,"aim_count":6}
					4: p["npc_activity"]={"aim_start":now-2,"aim_until":now+1}
					5: p["npc_activity"]={"cup_checkin":now+25}
					6: p["retired_day"]=day-1
					7: busy[p["id"]]=true
					8: c["cybershoke"]={"ids":{p["id"]:true},"roster_until":now+1}
					9: p["id"]="npc_900151"
					10: p["ranked_psychology"]={"reaction":"REST","until":day}
					11: p["npc_activity"]={"sleep_plan_day":day,"sleep_plan_start":now-1,"sleep_plan_end":now+1}
					12:
						busy=null
						c["shared_faceit_queue"]={"entries":{p["id"]:true}}
				var old:=c.duplicate(true)
				var prior:=p.duplicate(true)
				var duration:=A.AIM_RESERVE if minute%2==0 else 20
				var expected:=_old_aim(old,prior,day,minute,busy,duration)
				if expected: allowed+=1
				_check(A.can_train_aim(c,p,day,minute,busy,duration)==expected,"same AIM eligibility including real TRAINING versus heuristic")
				_check(p==prior and c==old,"identical canonicalization and reservation contents")
				if mode in [1,2]: _check(not expected,"malformed or real commitment verified guard")
	_check(allowed>0,"AIM fixture contains actual available NPCs")

func _idempotent_probe() -> void:
	var day:=8
	var p: Dictionary={"id":"probe","development":{"age":23},"life_rhythm_v2":{"day":day,"event":{},"factors":{}}}
	var p_legacy:=p.duplicate(true)
	var c: Dictionary={"living_world":{"personal_clock_day":day},"team_life":{"plan":{"day":day,"sessions":[],"by_person":{}}}}
	_check(not A.presence_probe_idempotent(c,p,day),"legacy missing NPC/condition ledgers")
	A.ledger(p)
	A.Form.ensure(p)
	for strain in [-0.0,0.0,1.25,59.9,60.0]:
		p["condition"]["strain"]=strain
		var before:=var_to_bytes([p,c])
		_check(A.presence_probe_idempotent(c,p,day),"exact normalized writable ledgers")
		for minute in [500,1090,1320]:
			A.aim_busy(p,day,minute)
			A.Form.ensure(p)
			A.commitment(c,p,day,minute)
			A.personal_busy(p,day,minute)
			A.routine_status(c,p,day,minute)
			_check(var_to_bytes([p,c])==before,"normalized presence probe leaves identical serialized fields")
	for field in ["strain","history","history_schema_version","form","fatigue","confidence","trend","steps","sleep_debt","sleep_debt_minutes"]:
		var broken:=p.duplicate(true)
		broken["condition"].erase(field)
		_check(not A.presence_probe_idempotent(c,broken,day),"missing normalized condition field: "+field)
	for field in ["calendar_dec_2026","days","weeks","until"]:
		var broken:=p.duplicate(true)
		broken["npc_activity"].erase(field)
		_check(not A.presence_probe_idempotent(c,broken,day),"missing normalized ledger field: "+field)
	for strain in [0,-5.0,60.001,INF,NAN]:
		var broken:=p.duplicate(true)
		broken["condition"]["strain"]=strain
		_check(not A.presence_probe_idempotent(c,broken,day),"Form.ensure would convert or clamp strain")
	c["team_life"]["plan"].erase("by_person")
	_check(not A.presence_probe_idempotent(c,p,day),"legacy team plan still needs its index")
	A.TeamLife.reserved(c,"probe",day,1080)
	_check(A.presence_probe_idempotent(c,p,day),"real TeamLife repair creates a usable index")
	p.make_read_only()
	_check(not A.presence_probe_idempotent(c,p,day),"read-only record kept on original path")
	_check(not A.presence_probe_idempotent(c,p_legacy,-1),"historical coordinator kept on original path")

func _work_presence() -> void:
	for id in ["npc_0000","npc_900151","fixture_worker","fixture_NIGHT/玩家","fixture_student",""]:
		for day in [-5,1,2,5,6,9,47]:
			var p: Dictionary={"id":id,"development":{"age":17},"career_life":{"club":"","mix":""}}
			for phase in range(13):
				match phase:
					1: p["development"]["age"]=28
					2: p["career_life"]["mix"]="weekenders"
					3: p["career_life"]["mix"]=""
					4: p["ranked_psychology"]={"reaction":"CHASE","until":day}
					5: p["npc_occupation"]="DOTA_PRO"
					6: p["performer_schedule_profile"]="DOTA_PRO"
					7: p["career_life"]["club"]="work_fixture"
					8: p["career_life"]["club"]=""
					9: p["npc_occupation"]="PERFORMER"
					10: p["performer_schedule_profile"]="MUSIC"
					11: p["npc_occupation"]=""
					12: p["development"]["age"]=38
				var before:=var_to_bytes(p)
				var plan:=A._presence_day(p,day,A.category(p),A.rating_reaction(p,day)) if not A.Athlete.is_athlete(p) else null
				for minute in [-1,0,320,479,580,600,779,900,930,1130,1150,1230,1370,1439,1440]:
					_check(A._presence_work_status(p,day,minute,plan)==A.work_status(p,day,minute),"work span respects current career, age, mix, occupation, psychology and date")
				_check(before==var_to_bytes(p),"pure ordinary work projection does not change player fields")

func _initialize() -> void:
	_meals()
	_fatigue()
	_aim()
	_idempotent_probe()
	_work_presence()
	print("NPC PRESENCE PROJECTION: ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)
