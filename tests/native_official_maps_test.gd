extends SceneTree
# Isolated test data only. The optional time trial measures wall time through
# the real Godot -> GDExtension bridge and original club-scouting consumer.
const Dossier=preload("res://scripts/identity_pro_dossier.gd")
const Pro=preload("res://scripts/pro_stats.gd")
const Scout=preload("res://scripts/club_scout_review.gd")
const Cup=preload("res://scripts/tournaments.gd")
const HLTV=preload("res://scripts/hltv_scene_ui.gd")
class View extends RefCounted:
	var career: Dictionary

const ENV:="NR_ENABLE_NATIVE_OFFICIAL_MAPS"
const NATIVE:=&"NRNativeCoreV1"
const OP:=&"official_maps_all_valid_v1"
var checks:=0
var failures:=0

func expect(ok: bool,label: String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("OFFICIAL_MAP_FAIL ",label)

func _initialize()->void:
	call_deferred("_run")

func tag(club: int)->String:
	return "Клуб %d"%club

func person(club: int,seat: int)->String:
	return "you" if club==0 and seat==0 else "npc_%04d"%(club*5+seat)

# Production writer and row layout. Rotating opponents, signatures and roles.
func fixture(n: int)->Dictionary:
	var c: Dictionary={"day":250+floori(float(n-1)/6.0),"faceit_accounts":{"own":{"main":{"owner":"you"}}}}
	for i in n:
		var board: Array=[]
		var clubs:=[i%24,(i%24+1+floori(float(i)/24.0)%22)%24]
		var lineups: Array=[[],[]]
		for j in 10:
			var side:=int(j>=5)
			var id:=person(clubs[side],j%5)
			var role: String=["ENTRY","AWP","SUPPORT","RIFLER","LURKER"][j%5]
			var member:={"id":id,"name":"Игрок %d"%j,"elo":1340+(i+j)%1770,"role":role}
			lineups[side].append(member)
			board.append({"id":id,"name":member.name,"team":side,"kills":j+7,"deaths":20-j,"assists":j%3,"headshots":j,"damage":1389+j*14,"kas":13,
				"rating":0.74+float((i+j)%37)/41.0,"role":role})
		var result:={"scoreboard":board,"our_score":13 if i%2==0 else 8,"enemy_score":8 if i%2==0 else 13,
			"map":["MIRAGE","NUKE","ANCIENT"][i%3]}
		var ok:=Pro.record(c,result,250+floori(float(i)/6.0),tag(clubs[0]),tag(clubs[1]),["T1","T2","T3"][i%3],"Кубок",lineups[0],lineups[1],(250+i)*1440+923)
		if not ok: expect(false,"writer failed");break
	return c

func use_maps(maps: Array)->Dictionary:
	return {"day":200000,"pro_stats":{"maps":maps}}

func fast(maps: Array)->bool:
	return ClassDB.class_call_static(NATIVE,OP,maps,200000)==true

func compare_case(maps: Array,native_expected: bool,label: String,present: bool)->void:
	if present: expect(fast(maps)==native_expected,"raw "+label)
	var c:=use_maps(maps)
	OS.set_environment(ENV,"0")
	var expected:=Dossier.valid_maps(c)
	var old_header: Dictionary={"unrelated":19}
	var expected_view:=Dossier.valid_maps(c,old_header)
	OS.set_environment(ENV,"1")
	var actual:=Dossier.valid_maps(c)
	var header: Dictionary={"unrelated":19}
	var actual_view:=Dossier.valid_maps(c,header)
	expect(var_to_bytes(expected_view)==var_to_bytes(actual_view) and var_to_bytes(header)==var_to_bytes(old_header),label+" counted archive and ordered teams")
	expect(actual.size()==expected.size(),label+" size")
	if actual.size()!=expected.size():return
	for i in actual.size():
		if not is_same(actual[i],expected[i]):expect(false,label+" identity/order");return
	expect(not actual.is_typed() and not is_same(actual,maps),label+" list ownership")
	var old:=maps.size()
	actual.append("probe")
	expect(maps.size()==old,label+" source stays untouched")

func altered(maps: Array,mutate: Callable)->Array:
	var batch:=maps.duplicate()
	var damaged: Dictionary=batch.back().duplicate(true)
	mutate.call(damaged)
	batch[batch.size()-1]=damaged
	return batch

func consume(c: Dictionary)->Dictionary:
	var w:=Scout.window(c,int(c.day))
	var grades: Array=[]
	for i in range(24):
		var p:={"id":person(i,i%5),"preferred_role":"AWP","attributes":{},"elo":2450,"history":[]}
		var grade:=Scout.grade(w,p,"AWP",i%3)
		grades.append(grade)
	return {"official":w.official,"reports":w.reports,"grades":grades}

func time_one(c: Dictionary,stage: String,native_: bool)->int:
	OS.set_environment(ENV,"1" if native_ else "0")
	var start:=Time.get_ticks_usec()
	if stage=="scout_window": Scout.window(c,int(c.day))
	elif stage=="scout_plus_24_grades": consume(c)
	elif stage=="hltv_archive_first_read":
		var view:=View.new()
		view.career=c
		HLTV.archive_cache(view)
	else: Dossier.valid_maps(c)
	return Time.get_ticks_usec()-start

func bench(c: Dictionary,stage: String)->void:
	var native_samples: Array=[]
	var script_samples: Array=[]
	time_one(c,stage,false)
	time_one(c,stage,true)
	for pass_no in 3:
		for on in [false,true,true,false]:
			var sample:=time_one(c,stage,on)
			if on:native_samples.append(sample)
			else:script_samples.append(sample)
	print("OFFICIAL_MAP_TIMING ",JSON.stringify({"stage":stage,"maps":c.pro_stats.maps.size(),"unit":"microseconds","order":"ABBA x3","script":script_samples,"native":native_samples}))

# Play one official NPC cup map from a seeded five-on-five lobby, with the
# same squad preparation, complete round report and settlement as a BO1.
# The separate fixture intentionally starts without a full calendar/world.
func played_map(seed_c: Dictionary,on: bool)->Dictionary:
	OS.set_environment(ENV,"1" if on else "0")
	var c:=seed_c.duplicate(true)
	var clubs: Array=Cup.Data.club_tags()
	var day:=int(c.day)
	var lobby:={"ours":[],"theirs":[],"our_avg":1900.0,"enemy_avg":1920.0,"pro_tier":"T1"}
	for side in 2:
		for j in 5:
			var id:=person(2+side,j)
			var role: String=["ENTRY","AWP","SUPPORT","RIFLER","IGL"][j]
			lobby[["ours","theirs"][side]].append({"id":id,"name":"Игрок %d"%j,"elo":1900+j+side*20,
				"skill":51.0+j,"role":role,"preferred_role":role,"development":{"age":23}})
	Cup.Market.prepare_lobby(lobby,"MIRAGE")
	Cup.Chemistry.freeze(c,lobby,day)
	Cup.CSMeta.freeze(lobby,day)
	var rng:=RandomNumberGenerator.new()
	rng.seed=121296
	var sim:=Cup.Sim.new()
	var result: Dictionary=sim.simulate_match({},"MIRAGE",int(rng.randi()),lobby)
	var event:={"tier":"T1","name":"Кубок","regular":false}
	var accepted:=Cup._settle_map(c,event,clubs[0],clubs[1],day,false,"","",lobby.ours,lobby.theirs,result,rng,day*1440+1044)
	expect(accepted and event.get("award_maps",0)==1,"actual cup settlement and awards")
	var scout:=Scout.window(c,day)
	return {"result":result,"career":c,"awards":event,"rng":rng.state,"engine_rng":sim.rng.state,
		"dossier":Dossier.valid_maps(c),"scout":scout.official}

func _run()->void:
	var present:=ClassDB.class_exists(NATIVE) and ClassDB.class_has_method(NATIVE,OP)
	var script_only:bool="--expect-script" in OS.get_cmdline_user_args()
	expect(present!=script_only,"loaded method / genuine missing-module case")
	if present==script_only:quit(1);return
	var c:=fixture(48)
	var maps: Array=c.pro_stats.maps
	expect(maps.size()==48,"real writer produced every map")
	compare_case(maps,true,"clean settled maps",present)
	var json: Array=JSON.parse_string(JSON.stringify(maps))
	compare_case(json,true,"JSON float/Unicode club/nickname/metadata",present)
	var typed: Array[Dictionary]=[]
	typed.assign(maps)
	compare_case(typed,true,"typed input / untyped result",present)
	var dirty:=maps.duplicate()
	dirty.reverse()
	compare_case(dirty,false,"unusual order still projects every map",present)
	dirty=maps.duplicate()
	dirty[0]=dirty.back()
	compare_case(dirty,false,"duplicate serial drops *both* maps",present)
	dirty=maps.duplicate()
	dirty[0]=null
	compare_case(dirty,false,"null map",present)
	for key in ["id","day","score_a","score_b","rounds","a","b","event","tier","map","rows"]:
		compare_case(altered(maps,func(m):m.erase(key)),false,"missing "+key,present)
	for spec in [["day",0],["day",200001],["day",0.5],["id",0],["id",NAN],["a",""],["b",false],["event",9],["tier",null],["rounds",91],["rows",{}],["score_b",13]]:
		# Last real map had away 13: make the chosen score a draw.
		if spec[0]=="score_b":spec[1]=8
		compare_case(altered(maps,func(m):m[spec[0]]=spec[1]),false,"field "+str(spec),present)
	compare_case(altered(maps,func(m):m["b"]=m["a"]),false,"same tag",present)
	compare_case(altered(maps,func(m):m.rows.pop_back()),false,"9 players",present)
	compare_case(altered(maps,func(m):m.rows[3]=[1]),false,"short player",present)
	compare_case(altered(maps,func(m):m.rows[9][0]=m.rows[0][0]),false,"same person, different team",present)
	for alias in ["npc_alt_1","alt_3","faceit_main","you:main"," you","you ","","игрок","opaque player"]:
		compare_case(altered(maps,func(m):m.rows[6][0]=alias),false,"identity fallback "+alias,present)
	for spec in [[1,9],[10,null],[2,4],[2,0],[2,0.5],[9,-1.0],[9,NAN],[9,INF],[9,"1"],[3,-1],[4,2.1],[5,false],[6,null],[7,INF],[8,NAN]]:
		compare_case(altered(maps,func(m):m.rows[7][spec[0]]=spec[1]),false,"row "+str(spec),present)
	compare_case(altered(maps,func(m):m.rows[5][0]="npc_44~Test";m.rows[5][9]=0),true,"visible ASCII and integer rating",present)
	compare_case(altered(maps,func(m):m.rows[5][0]="досье_31";m.rows[5][9]=0),false,"valid opaque Unicode falls back, not deleted",present)
	# Inventory and actual HLTV archive-cache read: count people and order teams exactly.
	OS.set_environment(ENV,"0")
	var old_inventory: Dictionary={}
	var old_views:=Dossier.valid_maps(c,old_inventory)
	OS.set_environment(ENV,"1")
	var inventory: Dictionary={}
	expect(Dossier.valid_maps(c,inventory)==old_views and inventory==old_inventory,"inventory branch")
	var view:=View.new()
	view.career=c
	var cached:=HLTV.archive_cache(view)
	expect(cached.inventory==old_inventory and cached.valid==old_views,"cold HLTV archive")
	expect(is_same(HLTV.archive_cache(view),cached),"warm HLTV cache unchanged")
	var full:=fixture(288)
	var prior:=var_to_bytes(full)
	OS.set_environment(ENV,"0")
	var before:=consume(full)
	OS.set_environment(ENV,"1")
	var after:=consume(full)
	expect(before==after and var_to_bytes(before)==var_to_bytes(after),"all scout evidence, grades, exact reals and ordering")
	expect(prior==var_to_bytes(full),"career has not changed")
	expect(before.official.size()==120 and before.grades.size()==24,"real scouting/grades reached")
	if "--official-map" in OS.get_cmdline_user_args():
		var a:=played_map(c,false)
		var b:=played_map(c,true)
		expect(a.dossier.size()==49 and b.dossier.size()==49,"new played match in dossier")
		expect(var_to_bytes(a)==var_to_bytes(b),"rounds, event order, RNGs, settlement, awards, career, archives and scout evidence")
		print("OFFICIAL_MAP_PLAYED ",JSON.stringify({"identical":var_to_bytes(a)==var_to_bytes(b),"rounds":a.result.rounds.size(),"score":[a.result.our_score,a.result.enemy_score],"awards":a.awards.get("award_maps",0),"start_archive":48,"end_archive":a.dossier.size(),"people_in_played_map":a.result.scoreboard.size()}))
	print("OFFICIAL_MAP_PROOF ",JSON.stringify({"checks":checks,"failures":failures,"native":present,"scout_maps":288,"official_people":before.official.size(),"graded_candidates":before.grades.size()}))
	if present and failures==0 and "--bench" in OS.get_cmdline_user_args():
		bench(full,"valid_archive")
		bench(full,"hltv_archive_first_read")
		bench(full,"scout_window")
		bench(full,"scout_plus_24_grades")
		if "--archive-cap" in OS.get_cmdline_user_args():
			var cap:=fixture(6000)
			bench(cap,"valid_archive")
			bench(cap,"hltv_archive_first_read")
	quit(0 if failures==0 else 1)
