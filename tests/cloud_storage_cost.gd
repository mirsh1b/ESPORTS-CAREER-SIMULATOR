extends SceneTree
# Fixed storage fixtures, no matches or calendar progression.
const Save=preload("res://scripts/save_manager.gd")
const Growth=preload("res://scripts/player_attributes.gd")
const Daily=preload("res://scripts/mode_daily_stats.gd")
const Data=preload("res://scripts/game_data.gd")
const World=preload("res://scripts/faceit_world.gd")
func _initialize() -> void: call_deferred("_run")

func _run() -> void:
	seed(123456)
	var c:=Data.fresh_career()
	c.player_name='CloudQA'
	c.world_seed='123456'
	World.ensure_world(c,Callable(),false)
	c.cybershoke={}
	c.aim_hub={}
	var save:=Save.new()
	root.add_child(save)
	save.save_path="user://cloud_storage_fixture.json"
	var previous:=0
	var done:=0
	for count in [35,525]:
		print("BUILD rows_per_npc=",count," npc=",c.faceit_players.size())
		for p in c.faceit_players:
			var data:=Growth.ensure(p,str(p.id))
			for n in range(previous+1,count+1):
				if n%10==0: data.attributes.aim+=0.01
				Growth.record_history(p,n)
		c.day=count
		if count==35 and _measure(save,c,"growth",count): done+=1
		for p in c.faceit_players:
			for n in range(previous+1,count+1):
				if n%3==0: Daily.dm(c.cybershoke,p.id,n,"AK-47",[5,4,3],15)
				if n%4==0: Daily.duel(c.aim_hub,p.id,n,"AWP",true,1500)
		if _measure(save,c,"daily",count): done+=1
		if _measure(save,c,"repeat",count): done+=1
		previous=count
	save.free()
	if done!=5:
		quit(1)
		return
	print("PASS cloud storage profile")
	quit()

func _measure(save: Node,c: Dictionary,phase: String,count: int) -> bool:
	c.probe_revision=phase
	var start:=Time.get_ticks_usec()
	assert(save.queue_autosave(c))
	var snapshot:=Time.get_ticks_usec()-start
	assert(save._finish_autosave(true))
	var total:=Time.get_ticks_usec()-start
	var bytes:=FileAccess.open(save.save_path,FileAccess.READ).get_length()
	var mem:=OS.get_static_memory_usage()
	print("WRITTEN ",phase," ",count," bytes=",bytes," memory=",mem)
	start=Time.get_ticks_usec()
	var loaded: Dictionary=save._read(save.save_path)
	var reload_us:=Time.get_ticks_usec()-start
	assert(loaded.get("probe_revision")==phase and int(loaded.day)==count)
	assert(loaded.faceit_players.size()==c.faceit_players.size())
	var rows:=0
	for i in range(c.faceit_players.size()):
		var h: Array=loaded.faceit_players[i].development.history_v1
		assert(h.size()==c.faceit_players[i].development.history_v1.size())
		rows+=h.size()
	for mode in ["cybershoke","aim_hub"]:
		var original: Dictionary=c[mode].get("profile_days",{})
		var restored: Dictionary=loaded[mode].get("profile_days",{})
		assert(original.size()==restored.size())
		for id in original:
			assert(restored.has(id))
			var expected:=JSON.stringify(original[id],"",true,true)
			var actual:=JSON.stringify(restored[id],"",true,true)
			if count==35 and id==original.keys().front():
				print("FORMAT ",mode," ",expected.left(105)," => ",actual.left(105))
			if JSON.parse_string(expected)!=JSON.parse_string(actual):
				print("MISMATCH ",mode," ",id," ",expected.left(260)," => ",actual.left(260))
				return false
	print("COST ",JSON.stringify({"phase":phase,"depth":count,"rows":rows,"snapshot_us":snapshot,"total_us":total,"reload_us":reload_us,"bytes":bytes,"memory":mem,"peak":OS.get_static_memory_peak_usage()}))
	return true
