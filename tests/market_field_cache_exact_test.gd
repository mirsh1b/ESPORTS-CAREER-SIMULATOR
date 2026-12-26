extends SceneTree
const R=preload("res://scripts/club_scout_review.gd")
const Staff=preload("res://scripts/club_scout_staff.gd")
const Lineup=preload("res://scripts/club_market/lineup.gd")
const Method=preload("res://scripts/club_scout_method.gd")
var failures:=0

func _reports()->Dictionary:
	var rows:Dictionary={}
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	for i in 300:
		var games:=rng.randi_range(1,16)
		var pro:=rng.randi_range(0,20) if i%4==0 else 0
		var recent:=100-rng.randi_range(0,38)
		var days:Dictionary={}
		for k in mini(8,games): days[k]=true
		rows[str(i)]={"pro":pro,"ranked":rng.randi_range(3,35),"samples":games+pro,"performances":{"AWP":{"last":recent,"days":days,"opponents":rng.randi_range(5,15),"opponent_sum":float(rng.randi_range(10000,30000)),"official":pro}},"by_role":{"AWP":games},"role_sum":{"AWP":games*rng.randf_range(0.7,1.35)},"role_proof":{}}
	return rows

func _run_case(input:Dictionary,tags:Array,fast:bool)->Dictionary:
	var profiles:=input.duplicate(true)
	var flags:PackedByteArray=[]
	var w:Dictionary={"day":100,"observed":{},"reports":profiles}
	var started:=Time.get_ticks_usec()
	for i in range(tags.size()):
		var style:=int(Staff.STAFF[tags[i]][1])
		var tier:=i%3
		var cache:Variant=R.market_field_cache(w,"AWP",tier,style) if fast else null
		for id in profiles:
			if fast: flags.append(int(R.market_in_field(cache,id,profiles[id],"AWP",100,tier,style)))
			else: flags.append(int(R.in_field(profiles[id],"AWP",100,tier,style)))
	return {"flags":flags,"reports":profiles,"us":Time.get_ticks_usec()-started}

func _same(a:Dictionary,b:Dictionary)->bool:
	return a.flags==b.flags and a.reports==b.reports and var_to_bytes(a.reports)==var_to_bytes(b.reports)

func _shortlist(input:Dictionary,tags:Array,fast:bool)->Dictionary:
	var reports:=input.duplicate(true)
	var pool:Array=[]
	for id in reports:
		var r: Dictionary=reports[id]
		r.merge({"signals":Method.start(),"confidence":0.8,"mean":1.1,"spread":0.2,"trend":0.01,"opposition":2300.0,"context_n":8,"division":1.0,"preferred":"AWP","grades":{}},true)
		r["signals"]["last"]=int(r["performances"]["AWP"]["last"])
		pool.append({"id":id,"elo":1800+int(id)%90})
	var w:Dictionary={"day":100,"official":{},"reports":reports,"eligible":{"AWP":pool},"taken":{},"visiting":{}}
	# For this fixed fixture the observed pool and eligible pool are exact
	# equals. Only the optimized review receives the weekly cache scope.
	if fast: w["observed"]={"AWP":pool}
	var results:Array=[]
	for i in range(tags.size()):
		var tag:String=tags[i]
		var winner:=Lineup._find_candidate(pool,"AWP",i%3,20.0,{},w,tag,0,{"kind":"UPGRADE"})
		results.append([winner.duplicate(),w["shortlist"].duplicate(true)])
		if not winner.is_empty(): w["taken"][winner["id"]]=true
		w["visiting"][str(i)]=true
	w.erase("market_field_v1")
	w.erase("observed")
	return {"results":results,"window":w}

func _initialize()->void:
	var p:=_reports()
	var tags:Array=Staff.STAFF.keys()
	var short_a:=_shortlist(p,tags,false)
	var short_b:=_shortlist(p,tags,true)
	if short_a!=short_b or var_to_bytes(short_a)!=var_to_bytes(short_b) or short_a.results[0][0].is_empty(): failures+=1
	print("SCOUT FIELD PHASE exact shortlist and live exclusions")
	var warm_a:=_run_case(p,tags,false)
	var warm_b:=_run_case(p,tags,true)
	if not _same(warm_a,warm_b): failures+=1
	if R.market_field_cache({"personal":true,"observed":{}},"AWP",1,0)!=null: failures+=1
	if R.market_field_cache({},"AWP",1,0)!=null: failures+=1
	var before:Array[int]=[]
	var after:Array[int]=[]
	for i in 7:
		var a:Dictionary
		var b:Dictionary
		if i%2==0:
			a=_run_case(p,tags,false)
			b=_run_case(p,tags,true)
		else:
			b=_run_case(p,tags,true)
			a=_run_case(p,tags,false)
		if not _same(a,b): failures+=1
		before.append(a.us);after.append(b.us)
		print("SCOUT FIELD PHASE pair=",i," before_us=",a.us," after_us=",b.us)
	before.sort();after.sort()
	print("SCOUT FIELD EXACT failures=",failures," clubs=",tags.size()," profiles=",p.size()," median_before_us=",before[3]," median_after_us=",after[3])
	quit(0 if failures==0 else 1)
