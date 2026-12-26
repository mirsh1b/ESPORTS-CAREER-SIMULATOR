extends SceneTree
# Exact production entry with the old and optimized score-selection branches.
# No career calendar, no save, no simulation days.
const Social=preload("res://scripts/living_world/social.gd")
const Roles=preload("res://scripts/role_system.gd")
var failures:=0

func _fixture(amount:int,mode:int)->Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=123641+mode
	var rows:Array=[]
	for i in range(amount):
		var id:="npc_%04d"%i if i<1000 else "npc_%04d"%(900000+i-1000)
		var role:String=Roles.ROLES[rng.randi_range(0,4)]
		var p:={"id":id,"name":"N%d"%i,"elo":rng.randi_range(400,4300),"skill":rng.randf_range(42.0,95.0),"preferred_role":role,"role_skills":{},"role_matches":{},"career_life":{"relations":{},"events":[],"mix":"","club":""}}
		for k in Roles.ROLES:
			p.role_skills[k]=rng.randf_range(42.0,95.0)
			p.role_matches[k]=rng.randi_range(0,60)
		if mode==1: p.elo=1850; p.preferred_role="ENTRY"
		if mode==2: p.elo=1700+i*500
		if mode==3: p.elo=1800+i%20; p.id="npc_%04d"%(i/2)
		rows.append(p)
	# Nonempty, unequal and negative relations exercise the exact formula.
	if mode==4:
		for i in rows.size():
			for j in range(1,8): rows[i].career_life.relations[rows[(i+j)%rows.size()].id]=j%4-2
	return rows

func _run_case(input:Array,seed:int,cached:bool,attempts:int=3)->Dictionary:
	var players:=input.duplicate(true)
	var free:=players.duplicate()
	var s:Dictionary={"mixes":{},"events":[],"next_mix":1,"created":0}
	var c:Dictionary={"day":70,"faceit_players":players,"living_world":s}
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed
	var before:=Time.get_ticks_usec()
	Social._form_mixes(s,free,70,rng,c,attempts,cached)
	return {"state":c,"free":free,"rng":rng.state,"us":Time.get_ticks_usec()-before}

func _check(a:Dictionary,b:Dictionary,label:String)->void:
	if a.state!=b.state or a.free!=b.free or a.rng!=b.rng or var_to_bytes(a.state)!=var_to_bytes(b.state) or var_to_bytes(a.free)!=var_to_bytes(b.free):
		failures+=1
		printerr("MIX EXACT FAIL ",label)

func _initialize()->void:
	for mode in [1,2,3,4]:
		var p:=_fixture(50,mode)
		_check(_run_case(p,3803,false),_run_case(p,3803,true),"mode %d"%mode)
		print("MIX_SCORE_PHASE mode=",mode)
	for amount in [0,4,5]:
		var p:=_fixture(amount,0)
		_check(_run_case(p,11,false),_run_case(p,11,true),"size %d"%amount)
	var p:=_fixture(1495,0)
	# One warm pair, then seven short independent, interleaved pairs with
	# identical seeds. No gameplay or calendar advancement is involved.
	_check(_run_case(p,1,false),_run_case(p,1,true),"warmup")
	var before:Array[int]=[]
	var after:Array[int]=[]
	for i in range(7):
		var a:Dictionary
		var b:Dictionary
		if i%2==0:
			a=_run_case(p,3803+i,false)
			b=_run_case(p,3803+i,true)
		else:
			b=_run_case(p,3803+i,true)
			a=_run_case(p,3803+i,false)
		_check(a,b,"seed %d"%(3803+i))
		before.append(a.us);after.append(b.us)
		print("MIX_SCORE_PHASE pair=",i," before_us=",a.us," after_us=",b.us)
	before.sort();after.sort()
	print("MIX SCORE EXACT failures=",failures," pairs=7 median_before_us=",before[3]," median_after_us=",after[3])
	quit(0 if failures==0 else 1)
