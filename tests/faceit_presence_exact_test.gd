extends SceneTree
# Point queries only. Check both the decision and any repairs to old data.
const Queue=preload("res://scripts/shared_faceit_queue.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const Attributes=preload("res://scripts/player_attributes.gd")

var checked:=0
var resolved:=0
var failures:=0

func _check(ok: bool,label: String) -> void:
	checked+=1
	if not ok:
		failures+=1
		printerr("FACEIT EXACT FAIL ",label)

func _compare(c: Dictionary,p: Dictionary,day: int,minute: int,label: String,guard: int=-1) -> void:
	var reference:=c.duplicate(true)
	var owner:=p.duplicate(true)
	var expected:=Activity.can_play(reference,owner,day,minute,false,Activity.fixture_view(minute))
	var career:=c.duplicate(true)
	var candidate:=p.duplicate(true)
	var inputs:=Queue._scan_inputs(career,day,minute,true)
	var actual:=Queue._can_play(career,candidate,day,minute,inputs)
	resolved+=inputs.resolved
	_check(expected==actual and var_to_bytes([reference,owner])==var_to_bytes([career,candidate]),label)
	if guard>=0:
		_check(inputs.resolved==(guard if inputs.native_clear else 0),label+" guard")

func _presence() -> void:
	var day:=2
	var minute:=1130
	var at:=Queue.stamp(day,minute)
	var id:="npc_0132"
	var p:={"id":id,"skill":42.0,"career_life":{"club":"","mix":""}}
	var c:={"day":day,"clock_faceit_v2":true,"living_world":{"personal_clock_day":day}}
	var health:=Activity.Form.ensure(p)
	health.fatigue=15.0
	Activity.ledger(p)
	_compare(c,p,day,minute,"canonical",1)
	for offset in [-1,0,1,29,30,31,89,90,91]:
		for fields in [
			{"until":at+offset},
			{"aim_start":at+offset,"aim_until":at+offset+20},
			{"aim_cup_start":at+offset,"aim_cup_until":at+offset+25},
			{"cup_checkin":at+offset},
			{"training_plan_day":day,"training_plan_minute":minute-offset},
			{"training_started_day":day,"last_end":at+offset},
			{"sleep_plan_day":day,"sleep_plan_start":at-offset,"sleep_plan_end":at-offset+30}]:
			var q:=p.duplicate(true)
			q.npc_activity.merge(fields,true)
			_compare(c,q,day,minute,str(fields))
	for change in [{"fatigue":60.0},{"fatigue":99.0},{"strain":61.0},{"strain":0},{"history_schema_version":0},
			{"injury":{"kind":"WRIST_STRAIN","start":1,"leave_until":4,"end":6,"severity":2}}]:
		var q:=p.duplicate(true)
		q.condition.merge(change,true)
		_compare(c,q,day,minute,str(change),0)
	for key in health:
		var q:=p.duplicate(true)
		q.condition.erase(key)
		_compare(c,q,day,minute,"missing "+key,0)
	for key in p.npc_activity:
		var q:=p.duplicate(true)
		q.npc_activity.erase(key)
		_compare(c,q,day,minute,"missing "+key,0)
	for booking in [
			{"cybershoke":{"ids":{id:true},"roster_until":at+15}},
			{"team_life":{"pending_people":{id:at}}},
			{"team_life":{"plan":{"day":day,"by_person":{id:[0]},"sessions":[{"start":minute,"kind":"SCRIM"}]}}},
			{"tournaments":{"pending_people":{id:{"end":at}}}},
			{"pro_career":{"amateur_circuit":{"event":{"day":day,"reserved":{id:""}}}}}]:
		var booked:=c.duplicate(true)
		booked.merge(booking,true)
		_compare(booked,p,day,minute,str(booking),0)
	for change in [{"career_life":{"mix":"A"}},{"career_life":{"club":"B"}},{"npc_occupation":"DOTA_PRO"},{"faceit_no_account":true}]:
		var q:=p.duplicate(true)
		q.merge(change,true)
		_compare(c,q,day,minute,str(change),0)
	for date in [1,2,5]:
		for m in range(0,1440,15):
			_compare(c,p,date,m,"window %s/%s"%[date,m])
	var occupied:=p.duplicate(true)
	Activity.LifeTime.reserve(occupied,day,minute,10,"IN MATCH")
	_compare(c,occupied,day,minute,"match",0)
	p.retired=true
	_compare(c,p,day,minute,"retired")
	print("FACEIT PRESENCE checks=",checked," native=",resolved)

func _growth() -> void:
	if not ClassDB.class_exists(&"NRNativeCoreV1"): return
	_check(Attributes.native_growth_enabled and Attributes.direct_live_growth,"native growth enabled")
	if not Attributes.native_growth_enabled or not Attributes.direct_live_growth: return
	if not ClassDB.class_has_method(&"NRNativeCoreV1",&"faceit_growth_v1"):
		_check(false,"rebuild native payload for direct growth test")
		return
	var jobs: Array=[]
	for i in 10:
		var attrs:={}
		for key in Attributes.MECHANICS+Attributes.MENTAL: attrs[key]=70.1+i
		jobs.append({"data":{"attributes":attrs,"attribute_caps":{"aim":70.1234+i}},
			"keys":["aim","utility"],"broad":0.0 if i%2 else 0.45,"cap":99.0-i,"learning":1.0,"credit":2.0,"quality":1.0})
		var before:=var_to_bytes(jobs)
		_check(Attributes._live_growth_packet(jobs).to_byte_array()==Attributes._growth_packet(jobs).to_byte_array(),"growth %d"%(i+1))
		_check(before==var_to_bytes(jobs),"read-only growth")
	var data: Dictionary=jobs[0].data
	var params:=PackedFloat64Array([Attributes.MAX_OVR,1,2,1,Attributes.PLAYER_GROWTH_MULTIPLIER,99,0.45,129])
	var raw: PackedFloat64Array=ClassDB.class_call_static(&"NRNativeCoreV1",&"faceit_growth_v1",[data.attributes],[data.attribute_caps],params)
	_check(raw.size()==20 and raw[1]==70.1234,"fractional cap")
	for bad in [[[],[],params],[[{}],[{}],params],[[data.attributes],[],params],[[null],[{}],params],[[data.attributes],[{}],PackedFloat64Array()]]:
		var rejected: PackedFloat64Array=ClassDB.class_call_static(&"NRNativeCoreV1",&"faceit_growth_v1",bad[0],bad[1],bad[2])
		_check(rejected.is_empty(),"reject malformed input")

func _initialize() -> void:
	_presence()
	if ClassDB.class_exists(&"NRNativeCoreV1") and Queue.native_presence:
		_check(resolved>0,"native path used")
	_growth()
	print("FACEIT EXACT checks=",checked," failures=",failures)
	if failures==0: print("PASS FACEIT presence and growth native=",resolved>0)
	quit(0 if failures==0 else 1)
