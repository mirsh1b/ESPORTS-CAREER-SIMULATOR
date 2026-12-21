extends SceneTree
# Focused short daily entry test. For a test with no bundled native method,
# baseline and legacy paths still work; the explicit proof requires a build.
const A=preload("res://scripts/player_attributes.gd")
var checked:=0
var failures:=0
var native_present:=false

func _initialize() -> void: call_deferred("_run")

func require(ok: bool, label: String) -> void:
	checked+=1
	if not ok:
		failures+=1
		printerr("FAIL age normalization: ",label)

func actor() -> Dictionary:
	var p: Dictionary={"id":"npc_0850","skill":73.0,"day":2}
	var d:=A.ensure(p)
	d["birth_day"]=-12320
	p["career_life"]={"birth_day":d["birth_day"]}
	d["age_day"]=1
	A.sync_age(p,2,false)
	p["day"]=1 # The first snapshot is profile.day, NOT the requested day.
	for key in A.MECHANICS+A.MENTAL: d.attributes[key]=75.0
	d["peak_age"]=21
	d["peak_reached_age"]=22
	d["peak_ovr"]=80.0
	return p

func verify(p: Dictionary, expected: bool, detail: String) -> void:
	A.native_age_noop_enabled=native_present
	require(A._can_skip_age_numeric(p,p.development,3)==(expected and native_present),detail)

func parity(p: Dictionary, detail: String, day: int=3) -> void:
	var a:=p.duplicate(true)
	var b:=p.duplicate(true)
	var hint:=A.age_date(day)
	A.native_age_noop_enabled=false
	var stock:=A.sync_age(a,day,true,hint)
	A.native_age_noop_enabled=native_present
	var candidate:=A.sync_age(b,day,true,hint)
	require(var_to_bytes(a)==var_to_bytes(b),detail+": values, types, key/row order")
	require(is_same(stock,a.development) and is_same(candidate,b.development),detail+": returned live data")

func _run() -> void:
	native_present=ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"age_numeric_noop_v1")
	# Do not force the test override until normal entry has discovered the
	# extension loaded by the regular project startup. Check the no-payload
	# case here too, without turning off the default before startup.
	var boot:=actor()
	require(A.native_age_noop_enabled and A._native_age_noop_capability==-1,"unprobed before the first full daily entry")
	A.sync_age(boot,3,true,A.age_date(3))
	require(A._native_age_noop_capability==int(native_present),"daily entry discovers real boot capability")
	var p:=actor()
	require(A._can_skip_age_numeric(p,p.development,3)==native_present,"stock fallback or native proof on default")
	verify(p,true,"canonical daily input")
	parity(p,"mature decay and samples")
	var expected_first:=A.history_snapshot(p.development,1)
	var before_aim: float=p.development.attributes.aim
	A.sync_age(p,3,true,A.age_date(3))
	var hist: Array=p.development.history_v1
	require(hist.size()==3,"all three dates")
	if hist.size()==3:
		require(hist[0].day==1 and hist[1].day==2 and hist[2].day==3,"old and new dates, in order")
		require(var_to_bytes(hist[0])==var_to_bytes(expected_first),"independent pre-decay sample kept")
		require(var_to_bytes(hist[2])==var_to_bytes(A.history_snapshot(p.development,3)),"independent post-decay sample kept")
		require(hist[2].attributes.aim<before_aim,"real age decay occurred")
	var canonical:=actor()
	for group in ["attributes","maps","attribute_caps"]:
		var keys: Array=A.MAPS if group=="maps" else A.MECHANICS+A.MENTAL
		for k in keys:
			var broken:=canonical.duplicate(true)
			broken.development[group].erase(k)
			verify(broken,false,"missing "+group+"."+k)
			parity(broken,"repair "+group+"."+k)
			for value in [INF,NAN,"bad",null,101.0]:
				broken=canonical.duplicate(true)
				broken.development[group][k]=value
				verify(broken,false,"invalid "+group+"."+k)
			if group!="attribute_caps":
				broken=canonical.duplicate(true)
				broken.development[group][k]=45
				verify(broken,false,"integer needs float "+k)
				parity(broken,"integer normalization "+k)
	for k in ["potential","consistency","age","age_day","birth_day","training_sessions","training_units","training_start_day","peak_age","peak_ovr","peak_reached_age","start_ceiling","age_exact","talent_version","age_model_version","history_version","pro_distribution_version","pro_game_xp"]:
		var broken:=canonical.duplicate(true)
		broken.development.erase(k)
		verify(broken,false,"missing "+k)
		for value in [NAN,{"bad":1},[]]:
			broken.development[k]=value
			verify(broken,false,"malformed "+k)
	for value in [null,{"bad":1},[],RefCounted.new(),INF,NAN,"34",true]:
		var broken:=canonical.duplicate(true)
		broken.skill=value
		verify(broken,false,"eager profile.skill rejects type "+str(typeof(value)))
	for field in ["skill","development","career_life"]:
		var broken:=canonical.duplicate(true)
		broken.erase(field)
		# _can_skip_age_numeric is only reached after ensure has found data.
		if field!="development": verify(broken,false,"missing profile."+field)
		parity(broken,"legacy profile."+field)
	for value in ["npc_alt_0850_1","npc_999999","you",A.Special.ID,"npc_0319"]:
		var broken:=canonical.duplicate(true)
		broken.id=value
		verify(broken,false,"uncovered identity "+value)
	for field in ["generation_v2","debut_day","is_alias"]:
		var broken:=canonical.duplicate(true)
		broken[field]=true
		verify(broken,false,"alternate identity "+field)
	for k in ["attributes","maps","attribute_caps","history_v1"]:
		var broken:=canonical.duplicate(true)
		broken.development[k].make_read_only()
		verify(broken,false,"read-only "+k)
	var bad:=canonical.duplicate(true)
	bad.development["age_model_version"]=3.0
	verify(bad,true,"current JSON version with original integer write")
	parity(bad,"JSON version integer restoration")
	bad=canonical.duplicate(true);bad.development["age_day"]=1
	verify(bad,false,"overdue multi-day catch-up")
	parity(bad,"overdue catch-up")
	bad=canonical.duplicate(true);bad.development["age_day"]=5
	verify(bad,false,"future age date")
	parity(bad,"future age date")
	bad=canonical.duplicate(true);bad.development["history_v1"]=[]
	verify(bad,false,"unseen/missing history")
	parity(bad,"unseen history")
	for field in ["day","birth_day"]:
		bad=canonical.duplicate(true)
		if field=="day": bad.day={"bad":1}
		else: bad.career_life.birth_day={"bad":1}
		verify(bad,false,"eager "+field)
	print("AGE_NUMERIC_QA native=",native_present," checks=",checked," failures=",failures)
	quit(0 if failures==0 else 1)
