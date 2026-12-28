extends SceneTree
# Fixed storage records, no clock advancement or simulated matches. Generate
# once in a separate process and give both revisions the same input file.
const Save=preload("res://scripts/save_manager.gd")
const Daily=preload("res://scripts/mode_daily_stats.gd")
const Schema=preload("res://scripts/save_schema.gd")
const Growth=preload("res://scripts/player_attributes.gd")
const Pages=preload("res://scripts/npc_history_pages.gd")
const COUNT:=1495
const NEIGHBORS:=80
const SAMPLES:=48

func _initialize() -> void:
	_run.call_deferred()

func _stage(label: String) -> void:
	print("RAM_WORLD ",JSON.stringify({"phase":OS.get_environment("SAVE_BENCH_PHASE"),
		"stage":label,"elapsed_ms":Time.get_ticks_msec(),"memory_bytes":OS.get_static_memory_usage(),
		"peak_bytes":OS.get_static_memory_peak_usage()}))

func _person(i: int) -> Dictionary:
	var p:={"id":"npc_%04d"%i,"matches":0,"skill":45.0+i%20,"career_life":{"social_bonds":{}}}
	var data:=Growth.ensure(p,p.id)
	var events: Array=[]
	for j in SAMPLES:
		data.attributes.aim+=0.000123456789*(1+(i+j)%4)
		if j%4==0: data.maps.MIRAGE+=0.0123456789
		data.age_day=j+1
		Growth.record_history(p,j+1)
		for action in ["SLEEP","TRAIN","REST"]:
			events.append({"day":j+1,"action":action,"confidence":50.0,"strain":0.0,"form":(i+j)%100,"fatigue":0.5})
	p["condition"]={"history":events,"history_schema_version":1}
	return p

func _mode_stats(c: Dictionary,id: String,i: int) -> void:
	for n in range(1,241):
		if n%3==0:
			Daily.dm(c.cybershoke,id,n,"AK-47",[14,9,7],15)
			Daily.dm_best(c.cybershoke,id,n,{"id":id,"name":"Игрок %d"%i,"map":"Dust2","weapon":"AK-47",
				"elo":900+i,"day":n,"k":14,"d":9,"hs":7,"combat_version":2})
		if n%4==0: Daily.duel(c.aim_hub,id,n,"AWP",i%2==0,1500+i)

func _fixture(path: String) -> void:
	var c:={"player_name":"Проверка","elo":850,"day":240,"cybershoke":{},"aim_hub":{},"faceit_players":[],"identity_knowledge_v1":{},
		"team_chemistry":{},"team_chemistry_balance_version":2}
	for i in COUNT:
		var p:=_person(i)
		_mode_stats(c,p.id,i)
		c.faceit_players.append(p)
		c.team_chemistry[p.id]={}
		if i%256==255: _stage("profiles_"+str(i+1))
	for i in COUNT:
		var a: Dictionary=c.faceit_players[i]
		for d in range(1,NEIGHBORS+1):
			var b: Dictionary=c.faceit_players[(i+d)%COUNT]
			var games:=1+(i+d)%5
			var date:=1+(i*d)%SAMPLES
			var link:={"status":"FRIEND" if d%10==0 else "CONTACT","trust":40+i%40,"games":games,
				"wins":d%games,"last_day":date,"since":1,"conflicts":i%3,"tension":d%8,"cooldown":0}
			a.career_life.social_bonds[b.id]=link
			b.career_life.social_bonds[a.id]=link.duplicate()
			var stats:=[games,d%games,i%4,d%3,6,date,50.0+(d%17)*0.1]
			c.team_chemistry[a.id][b.id]=stats
			c.team_chemistry[b.id][a.id]=stats.duplicate()
		if i%256==255: _stage("links_"+str(i+1))
	var result:=Save.StreamCheckpoint.new().write_checkpoint(path,c)
	assert(not result.is_empty() and Save.Codec.verify_digest(path,result.digest))
	print("RAM_INPUT ",FileAccess.get_sha256(path)," pairs=",COUNT*NEIGHBORS)
	_stage("fixture")

func _digest(c: Dictionary) -> String:
	var ctx:=HashingContext.new()
	assert(ctx.start(HashingContext.HASH_SHA256)==OK)
	for p in c.faceit_players:
		var data:=[Pages.portable_profile(p),c.team_chemistry[p.id],p.career_life.social_bonds.keys(),c.team_chemistry[p.id].keys()]
		for mode in ["cybershoke","aim_hub"]:
			var records:=Daily.report(c[mode],p.id,240,365)
			assert(records.days.size()==(80 if mode=="cybershoke" else 60))
			data.append(records)
		assert(ctx.update(JSON.stringify(data,"",true,true).to_utf8_buffer())==OK)
	return ctx.finish().hex_encode()

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	assert(args.size()==2 and args[0] in ["create","load"])
	var path:=args[1]
	_stage("start")
	if args[0]=="create":
		assert(not FileAccess.file_exists(path))
		_fixture(path)
	else:
		assert(FileAccess.file_exists(path))
		var save:=Save.new()
		root.add_child(save)
		save.save_path="user://ram_world_%d.nrz"%OS.get_process_id()
		var receipt:=save._prepare_scene_slot(path,"")
		assert(receipt.get("digest","")==FileAccess.get_sha256(path))
		_stage("decoded")
		var c:=save._normalize_owned_for_restore(Schema,receipt.data,true,receipt.get("chemistry"))
		receipt.clear()
		assert(c.faceit_players.size()==COUNT and c.team_chemistry.size()==COUNT)
		_stage("ready")
		assert(save.queue_autosave(c))
		_stage("snapshot")
		assert(save._finish_autosave(true))
		_stage("saved")
		var digest:=_digest(c)
		print("RAM_DIGEST ",digest)
		c.clear()
		save._clear_periodic_cache()
		var reread:=save._prepare_scene_slot(save.save_path,"")
		assert(not reread.is_empty())
		var again:=save._normalize_owned_for_restore(Schema,reread.data,true,reread.get("chemistry"))
		assert(digest==_digest(again))
		assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(save.save_path))==OK)
		save.free()
		_stage("verified")
	print("PASS RAM_WORLD ",args[0])
	quit()
