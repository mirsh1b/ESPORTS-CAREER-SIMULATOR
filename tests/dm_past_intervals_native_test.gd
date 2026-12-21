extends SceneTree
# Paired checks through DM's actual admission gate. Canonical past intervals
# may prove "clear"; a false native result never means "deny this player".
const DM=preload("res://scripts/cybershoke.gd")
const A=preload("res://scripts/npc_activity.gd")
const T=preload("res://scripts/life_activity_time.gd")
var verified:=0
var failed:=0
var admitted:=0
func check(ok: bool, label: String) -> void:
	verified+=1
	if not ok:
		failed+=1
		if failed<7: printerr("FAIL DM interval gate: ",label)
func proof(rows: Array,cutoff: int) -> bool:
	return ClassDB.class_call_static(&"NRNativeCoreV1",&"dm_past_intervals_v1",rows,cutoff)
func profile(i: int,day: int) -> Dictionary:
	var p:={"id":"npc_%04d"%i,"name":"fixture","elo":1200,"skill":60,"npc_category":"GRINDER","development":{"age":22},"condition":{"fatigue":0.0},"life_rhythm_v2":{"day":day,"event":{}}}
	A.ledger(p)
	return p
func rows_at(day: int) -> Array:
	var origin:=T.stamp(day,0)
	var rows: Array=[]
	for i in 7:
		rows.append({"start":origin+100+60*i,"end":origin+129+60*i,"kind":["IN MATCH","TRAINING","SLEEPING","AIM DUEL","DEATHMATCH","TEAM PRACTICE","IN TOURNAMENT"][i]})
	return rows
func paired(p: Dictionary,day: int,minute: int,case_name: String,extra: Dictionary={}) -> void:
	var worlds: Array=[]
	var results: Array=[]
	for on in [false,true]:
		A.clear_runtime_memos()
		T.native_dm_intervals_enabled=on
		var copy:=p.duplicate(true)
		var c:={"day":day,"faceit_players":[copy],"living_world":{"personal_clock_day":day}}
		c.merge(extra.duplicate(true),true)
		results.append(DM.dm_available(c,copy,day,minute,{},true))
		worlds.append(var_to_bytes(c))
	check(results[0]==results[1],case_name+" decision")
	check(worlds[0]==worlds[1],case_name+" side effects")
func _initialize() -> void: call_deferred("_run")
func _run() -> void:
	if not T.native_dm_intervals_enabled or not T.dm_intervals_available():
		printerr("DM test requires its new ABI and enabled bootstrap.")
		quit(2)
		return
	var day:=8
	var minute:=1320
	var origin:=T.stamp(day,0)
	var cutoff:=origin+minute-30
	var rows:=rows_at(day)
	var ancient:=var_to_bytes(rows)
	check(proof(rows,cutoff),"native accepts ordinary past rows")
	check(ancient==var_to_bytes(rows),"native does not mutate")
	for t in [cutoff-1,cutoff,cutoff+1]:
		rows[0].end=t
		check(proof(rows,cutoff)==(t<=cutoff),"half-open last-end threshold")
	rows=rows_at(day)
	for key in ["start","end","kind"]:
		var odd:=rows.duplicate(true)
		odd[4].erase(key)
		check(not proof(odd,cutoff),"missing "+key)
	for row in [null,7,{},{"kind":"IN MATCH","start":"20","end":30},{"kind":"IN MATCH","start":17.4,"end":30},{"kind":"UNKNOWN","start":20,"end":30},{"kind":&"SLEEPING","start":20,"end":30},{"kind":"SLEEPING","start":origin-2,"end":origin+1},{"kind":"TRAINING","start":-2,"end":10},{"kind":"TRAINING","start":40,"end":40},{"kind":"TRAINING","start":20,"end":INF}]:
		var odd:=rows.duplicate(true)
		odd[3]=row
		check(not proof(odd,cutoff),"reject odd row")
	check(not proof(rows.slice(0,2),cutoff),"tiny list")
	var many:=rows.duplicate(true)
	while many.size()<65: many.append(rows[0])
	check(not proof(many,cutoff),"large list")
	var json_rows: Array=JSON.parse_string(JSON.stringify(rows))
	check(proof(json_rows,cutoff),"exact JSON minutes")
	# Find one ordinary owner whose personal routine is clear. No quota,
	# player schedule, or outcome is edited to make the gate succeed.
	var example: Dictionary={}
	for i in range(10,110):
		var p:=profile(i,day)
		p["life_intervals"]=rows_at(day)
		if A.personal_gate(p,day,minute,true)==A.PersonalGate.INTERVALS_CLEAR:
			admitted+=1
			if example.is_empty(): example=p
	check(not example.is_empty(),"actual personal route admits canonical fixtures")
	if example.is_empty(): quit(1);return
	var p:=example
	for m in [0,719,720,1079,1080,1139,1140,1169,1170,minute,1424,1425,1439,1440]:
		paired(p,day,m,"minute "+str(m))
	for d in [0,1,day-1,day,day+1]:
		paired(p,d,minute,"date "+str(d))
	for id in ["npc_alt_0010_1","you","other","npc_+001","npc_"]:
		var other:=p.duplicate(true)
		other.id=id
		check(A.personal_gate(other,day,minute,true)!=A.PersonalGate.INTERVALS_CLEAR,"decline "+id)
		paired(other,day,minute,"identity "+id)
	var alt:=p.duplicate(true)
	alt["is_alias"]=true
	check(A.personal_gate(alt,day,minute,true)!=A.PersonalGate.INTERVALS_CLEAR,"decline marked alias")
	var old:=p.duplicate(true)
	old.npc_activity.erase("weeks")
	check(A.personal_gate(old,day,minute,true)!=A.PersonalGate.INTERVALS_CLEAR,"decline old ledger")
	paired(old,day,minute,"old ledger migrates only at stock time")
	var active_aim:=p.duplicate(true)
	active_aim.npc_activity["aim_start"]=origin+minute
	active_aim.npc_activity["aim_until"]=origin+minute+1
	paired(active_aim,day,minute,"AIM duty despite clear meals")
	var event:=p.duplicate(true)
	event.life_rhythm_v2.event={"kind":"URGENT","start":minute,"end":minute+1}
	paired(event,day,minute,"real life event before meals")
	paired(p,day,minute,"pending team commitment",{"team_life":{"pending_people":{p.id:origin+minute}}})
	var athlete:=p.duplicate(true)
	athlete.id="npc_900151"
	check(A.personal_gate(athlete,day,minute,true)!=A.PersonalGate.INTERVALS_CLEAR,"athlete stays on duty path")
	paired(athlete,day,minute,"athlete duty")
	# Same dictionary and timestamp, mutated after a negative proof.
	A.clear_runtime_memos()
	var base:=A._meal_base(p,day,false,null)
	var spans: Array=p.life_intervals
	check(A.personal_gate(p,day,minute,true)==A.PersonalGate.INTERVALS_CLEAR,"initial same-minute proof")
	spans[0]={"kind":"IN MATCH","start":origin+base.x,"end":origin+minute}
	check(A.personal_gate(p,day,minute,true)==A.PersonalGate.BUSY,"freshly shifted lunch")
	paired(p,day,minute,"freshly shifted lunch")
	spans[0].kind="SLEEPING"
	check(A.personal_gate(p,day,minute,true)==A.PersonalGate.FREE,"sleep does not shift meal")
	spans[0].end=origin+minute+1
	check(T.status(p,day,minute)=="SLEEPING","occupied sleep")
	paired(p,day,minute,"occupied sleep")
	spans[0].kind="IN MATCH"
	spans[1]={"start":str(origin+minute),"end":str(origin+minute+1),"kind":""}
	spans.reverse()
	paired(p,day,minute,"legacy conversions and source order")
	p.life_intervals=rows_at(day)
	check(A.personal_gate(p,day,minute,true)==A.PersonalGate.INTERVALS_CLEAR,"new Array reread")
	for flag in ["NR_DISABLE_NATIVE","NR_DISABLE_NATIVE_DM_INTERVALS","NR_DISABLE_NATIVE_CALENDAR_INTERVALS"]:
		OS.set_environment(flag,"1")
		check(not T.dm_intervals_available(),"honor "+flag)
		OS.unset_environment(flag)
	print("DM_PAST_INTERVALS ",JSON.stringify({"checks":verified,"failures":failed,"admitted":admitted}))
	quit(1 if failed else 0)
