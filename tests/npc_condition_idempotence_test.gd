extends SceneTree
# Exact pre-change normalization and alias controls. No active career used.
const A = preload("res://scripts/npc_activity.gd")
const F = preload("res://scripts/player_form.gd")
var checks:=0
var failures:=0

func _check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",label)

func _old_form(p: Dictionary,identity: String="") -> Dictionary:
	var raw: Variant=p.get("condition")
	var s: Dictionary=raw if raw is Dictionary else {}
	var debt: Variant=s.get("sleep_debt_minutes")
	if not (debt is int or debt is float): s["sleep_debt_minutes"]=0.0
	debt=s.get("sleep_debt")
	if not (debt is int or debt is float): s["sleep_debt"]=0.0
	var history_valid:=s.get("history") is Array
	if int(s.get("history_schema_version",0))!=1 or not history_valid:
		var rows: Array=[]
		if history_valid:
			for row in s["history"]:
				if row is Dictionary and (row.get("form") is int or row.get("form") is float) and is_finite(float(row["form"])):
					rows.append(row)
		s["history"]=rows
		s["history_schema_version"]=1
	var complete:=true
	for field in ["form","fatigue","confidence","trend","steps"]:
		var value: Variant=s.get(field)
		if not (value is int or value is float):
			complete=false
			break
	if not complete:
		var id:=identity if not identity.is_empty() else str(p.get("id","you"))
		var rng:=RandomNumberGenerator.new()
		rng.seed=id.hash()+31791
		var defaults: Dictionary={"form":55.0 if id=="you" else rng.randf_range(38.0,72.0),"fatigue":0.0 if id=="you" else rng.randf_range(0.0,24.0),"confidence":50.0 if id=="you" else rng.randf_range(35.0,65.0),"trend":0.0,"steps":0,"history":[]}
		for key in defaults:
			var value: Variant=s.get(key)
			if (not value is Array if key=="history" else not (value is int or value is float)): s[key]=defaults[key]
		var rows: Array=[]
		for row in s["history"]:
			if row is Dictionary and (row.get("form") is int or row.get("form") is float): rows.append(row)
		s["history"]=rows
	s["strain"]=F.strain(s)
	p["condition"]=s
	return s

func _old_ledger(p: Dictionary) -> Dictionary:
	var raw: Variant=p.get("npc_activity")
	var s: Dictionary=raw if raw is Dictionary else {}
	if not s.get("days") is Dictionary: s["days"]={}
	if not s.get("weeks") is Dictionary or not bool(s.get("calendar_dec_2026",false)):
		s["weeks"]={}
		for key in s["days"]:
			var week:=str(A.Dates.week(int(key)))
			s["weeks"][week]=int(s["weeks"].get(week,0))+int(s["days"][key])
		s["calendar_dec_2026"]=true
	if not (s.get("until") is int or s.get("until") is float): s["until"]=0
	p["npc_activity"]=s
	return s

func _compare_form(p: Dictionary,identity: String="") -> void:
	var control:=p.duplicate(true)
	var expected:=_old_form(control,identity)
	var observed: Variant=p.get("condition")
	var actual:=F.ensure(p,identity)
	_check(var_to_bytes(expected)==var_to_bytes(actual),"form numeric migration and signed zero byte identity")
	_check(var_to_bytes(control)==var_to_bytes(p) and control.keys()==p.keys(),"whole player and insertion order unchanged")
	_check(is_same(actual,p["condition"]),"returned Form aliases the actual condition")
	if observed is Dictionary: _check(is_same(observed,actual),"existing observers retain same Form dictionary")

func _compare_ledger(p: Dictionary) -> void:
	var reference:=p.duplicate(true)
	var expected:=_old_ledger(reference)
	var observed: Variant=p.get("npc_activity")
	var actual:=A.ledger(p)
	_check(var_to_bytes(expected)==var_to_bytes(actual),"exact activity week/default migration")
	_check(var_to_bytes(reference)==var_to_bytes(p) and reference.keys()==p.keys(),"whole player and insertion order unchanged")
	_check(is_same(actual,p["npc_activity"]),"returned Activity aliases the actual ledger")
	if observed is Dictionary: _check(is_same(observed,actual),"existing observers retain same Activity dictionary")

func _initialize() -> void:
	var canonical: Dictionary={"form":50.0,"fatigue":12.3,"confidence":45.7,"trend":0.0,"steps":7,"strain":0.0,"sleep_debt":1.0,"sleep_debt_minutes":60.0,"history_schema_version":1,"history":[{"form":52.0}],"private_marker":"kept"}
	for value in [null,false,"legacy",17,[],{}]:
		_compare_form({"id":"fixture","condition":value},"")
		_compare_form({"id":"fixture","condition":value},"observer")
	for raw_strain in [-0.0,0.0,0.00001,14.7,60.0,60.01,-0.01,INF,NAN,0,60,"legacy",null]:
		for history in [null,[],[17,{"form":77.0},{"form":NAN},{"strange":true}]]:
			for revision in [0,1]:
				var row:=canonical.duplicate(true)
				row["strain"]=raw_strain
				row["history"]=history
				row["history_schema_version"]=revision
				_compare_form({"id":"fixture_form","condition":row})
	for field in canonical:
		var row:=canonical.duplicate(true)
		row.erase(field)
		_compare_form({"id":"fixture_form","condition":row})
	for ledger in [null,5,"old",[],{},{"days":{"1":4,"12":5}},{"weeks":"old","until":"old"},{"days":{"1":3},"weeks":{"0":3},"calendar_dec_2026":true,"until":-0.0},{"days":{"1":2},"weeks":{"0":2},"calendar_dec_2026":true,"until":1.5}]:
		_compare_ledger({"id":"fixture_activity","npc_activity":ledger,"condition":{}})
	var readonly_ledger: Dictionary={"days":{},"weeks":{},"calendar_dec_2026":true,"until":0}
	readonly_ledger.make_read_only()
	var owner: Dictionary={"id":"readonly_ledger","npc_activity":readonly_ledger}
	var old_bytes:=var_to_bytes(owner)
	_check(is_same(A.ledger(owner),readonly_ledger) and var_to_bytes(owner)==old_bytes,"read-only nested canonical ledger remains the same observable object")
	var readonly_condition:=canonical.duplicate(true)
	readonly_condition.make_read_only()
	owner["condition"]=readonly_condition
	_check(not F._canonical_strain_write_is_noop(owner,readonly_condition),"read-only legacy Form write path must not be bypassed")
	owner["condition"]=canonical
	owner.make_read_only()
	_check(not F._canonical_strain_write_is_noop(owner,canonical),"read-only legacy owner write path must not be bypassed")
	print("NPC CONDITION NO-OP: ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)
