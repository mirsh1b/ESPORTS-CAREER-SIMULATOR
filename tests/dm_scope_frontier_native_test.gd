extends SceneTree
# Component only; no career save, UI, schedule, or player settings.
const DM=preload("res://scripts/cybershoke.gd")
const OPT:="NR_CPP_DM_FRONTIER"
var checked:=0
var accepted:=0
var declined:=0

func require_(ok: bool,reason: String) -> bool:
	if not ok:
		printerr("FAIL DM_CPP_FRONTIER: ",reason)
		quit(1)
	return ok

func reference(scopes: Dictionary,enabled: bool) -> DM.ScopePruneFrontier:
	OS.set_environment(OPT,"1" if enabled else "0")
	var frontier:=DM.ScopePruneFrontier.new()
	frontier.capture(scopes)
	return frontier

func compare_book(scopes: Dictionary,expect_accept: bool,label: String) -> bool:
	var original:=var_to_bytes(scopes)
	var a:=reference(scopes,false)
	var b:=reference(scopes,true)
	if not require_((b.cpp_rows>0)==expect_accept and a.cpp_rows==0,label+" activation"): return false
	if not require_(a.captured==b.captured and a.usable==b.usable and a.omitted_floor==b.omitted_floor,label+" floor"): return false
	if not require_(var_to_bytes(a.watched)==var_to_bytes(b.watched),label+" candidate order"): return false
	if not require_(a.unique_key(scopes)==b.unique_key(scopes) and original==var_to_bytes(scopes),label+" choice/immutable input"): return false
	checked+=1
	if expect_accept: accepted+=1
	else: declined+=1
	return true

func _initialize() -> void: call_deferred("_run")

func _run() -> void:
	var present:=ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"dm_scope_frontier_v1")
	if not require_(present,"use the project native payload builder before this test"): return
	# All score boundary types and dimensions; the full-size case below uses 8001.
	var mask:=DM.ScopePruneFrontier.MASK
	var rng:=RandomNumberGenerator.new()
	rng.seed=70710095
	for n in [1,2,20,21,22,23,53,257,8001]:
		for mode in 5:
			var rows: Dictionary={}
			for i in int(n):
				var r: Dictionary={"id":"you" if mode==1 or (i%9==0 and mode!=2) else "npc_"+str(i),"k":rng.randi_range(0,200),"d":rng.randi_range(0,200)}
				if mode==0 and i<8: r["k"]=0;r["d"]=99
				if mode==2: r["k"]=mask;r["d"]=0
				if mode==3: r["k"]=float(r.k)+0.75;r["d"]=float(r.d)+0.25
				if mode==4 and i%7==0: r.erase("id");r.erase("k");r.erase("d")
				rows["s/"+str(i)]=r
			if not compare_book(rows,true,str(n)+":"+str(mode)): return
			if n==8001: print("DM_CPP_FRONTIER batch n=8001 case=",mode)
	var weird: Array=["3",null,-1,INF,NAN,mask+1,-0.5]
	for bad: Variant in weird:
		if not compare_book({"x":{"k":bad,"d":0,"id":"npc_k"}},false,"legacy count "+str(bad)): return
	if not compare_book({"x":{"id":17,"k":1,"d":0}},false,"legacy owner"): return
	if not compare_book({"":{"id":"x","k":1,"d":0}},false,"empty key"): return
	if not compare_book({7:{"id":"x","k":1,"d":0}},false,"integer key"): return
	if not compare_book({"x":17},false,"legacy row"): return
	if not compare_book({},false,"empty book"): return
	# Public method refuses unequal input arrays before reading any element.
	if not require_(ClassDB.class_call_static(&"NRNativeCoreV1",&"dm_scope_frontier_v1",["k"],[]).is_empty(),"malformed inputs"): return
	print("PASS DM_CPP_FRONTIER exact_books=",checked," accepted=",accepted," legacy_fallbacks=",declined," immutable_inputs=",checked)
	quit()
