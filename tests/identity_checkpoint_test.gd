extends SceneTree

# Temporary isolated career; no historical user save or long simulation.
var checks := 0
var failures := 0
var observed := false
var Save: Node
var Checkpoint: Script
var initial_digest := ""
var initial_matches := 0

func check(ok: bool, label: String) -> bool:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",label)
	return ok

func _initialize() -> void: call_deferred("_run")

func during_pass(c: Dictionary) -> void:
	observed=true
	check(Checkpoint.call("blocked",c),"actual cooperative pass holds checkpoint boundary")
	check(not Checkpoint.call("begin",c),"overlapping pass cannot acquire boundary")
	check(not Save.call("queue_autosave",c),"periodic checkpoint deferred")
	check(not Save.call("queue_social_save",c),"social snapshot deferred")
	check(not Save.call("save_career",c),"explicit disk save deferred")
	check(not Save.call("_write",Save.save_path,c),"direct disk write deferred")
	check(not Save.call("_write_disk",ProjectSettings.globalize_path(Save.save_path),c),"writer rejects in-flight snapshot")
	check(Save.call("stage_career",c),"in-memory transaction validation remains available")
	check(FileAccess.get_sha256(Save.save_path)==initial_digest,"previous durable checkpoint unchanged")
	var disk: Dictionary=Save.call("_read_recoverable",Save.save_path)
	check(not Checkpoint.call("blocked",disk) and int(disk.get("background_simulation",{}).get("maps",0))==initial_matches,"crash recovery sees only previous complete checkpoint")

func _run() -> void:
	var save_source := ""
	var world_source := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--checkpoint-overlay="):
			if not ProjectSettings.load_resource_pack(arg.trim_prefix("--checkpoint-overlay=")): printerr("FAIL: overlay"); quit(1); return
		elif arg.begins_with("--save-source="): save_source=arg.trim_prefix("--save-source=")
		elif arg.begins_with("--world-source="): world_source=arg.trim_prefix("--world-source=")
	Checkpoint=load("res://scripts/identity_checkpoint.gd")
	var SaveScript: Script=load("res://scripts/save_manager.gd" if save_source.is_empty() else save_source)
	var World: Script=load("res://scripts/faceit_world.gd" if world_source.is_empty() else world_source)
	var Data: Script=load("res://scripts/game_data.gd")
	var Schema: Script=load("res://scripts/save_schema.gd")
	var Accounts: Script=load("res://scripts/faceit_accounts.gd")
	var empty := {}
	check(not Checkpoint.call("blocked",empty),"ordinary career is saveable")
	check(Checkpoint.call("begin",empty) and Checkpoint.call("blocked",empty),"boundary acquired")
	check(not Checkpoint.call("begin",empty),"nested acquire refused")
	Checkpoint.call("finish",empty)
	check(empty.is_empty(),"release leaves no persistent marker")
	var readonly := {}
	readonly.make_read_only()
	check(not Checkpoint.call("begin",readonly),"read-only state cannot be acquired")
	var c: Dictionary=Data.call("fresh_career")
	c["player_name"]="CheckpointQA"
	c["day"]=21
	c["pro_career"]={"balance":30000}
	c["skin_market"]={"npc":{}}
	c["faceit_players"]=[]
	for i in range(1200,1300):
		var id := "npc_%04d"%i
		var elo := 650+i%100
		c["faceit_players"].append({"id":id,"name":"qa_%d"%i,"elo":elo,"matches":0,"peak_elo":elo,"history":[],"skill":35.0,"faceit_account_uid":"fixture_"+id,"faceit_no_account":false,"development":{"age":23},"condition":{"fatigue":0.0,"strain":0.0},"life_preferences":{"FACEIT":2.5},"life_rhythm_v2":{"day":21,"focus":"FACEIT","factors":{"FACEIT":1.8},"event":{}},"career_life":{"club":"NAVI","peak_elo":elo}})
		c["skin_market"]["npc"][id]={"balance":1000,"reserve":0}
	c=Schema.call("normalize",c)
	Accounts.call("state",c)
	Save=SaveScript.new()
	root.add_child(Save)
	Save.save_path="user://identity_checkpoint_%d.json"%Time.get_ticks_usec()
	if not check(Save.call("save_career",c),"real initial durable checkpoint"): quit(1); return
	initial_digest=FileAccess.get_sha256(Save.save_path)
	initial_matches=int(c.get("background_simulation",{}).get("maps",0))
	call_deferred("during_pass",c)
	await World.call("_background_day",c,[],21,self)
	check(observed,"save attempt occurred during real cooperative pass")
	check(not Checkpoint.call("blocked",c),"boundary released after all settlement")
	var totals: Dictionary=c.get("background_simulation",{})
	var maps := int(totals.get("last_maps",0))
	check(maps>0 and int(totals.get("identity_completed_day",0))==21,"actual maps and completed-day fence")
	check(c.get("profile_match_archive",{}).get("background_settlement_receipts",{}).size()==maps,"receipt for each settled map")
	check(Save.call("queue_autosave",c),"checkpoint resumes after boundary")
	check(await Save.call("flush_queued_saves"),"real async disk write finishes")
	var disk: Dictionary=Save.call("_read_recoverable",Save.save_path)
	check(not Checkpoint.call("blocked",disk) and int(disk["background_simulation"]["identity_completed_day"])==21,"disk contains complete day and no runtime marker")
	check(disk["profile_match_archive"]["background_settlement_receipts"].size()==maps,"durable receipts and day committed together")
	var before := c.duplicate(true)
	World.call("_background_day",c,[],21)
	check(c==before,"completed day remains no-op and marker released")
	check(not FileAccess.file_exists(Save.save_path+".bak"),"only the complete current checkpoint remains")
	var path: String=Save.save_path
	Save.queue_free()
	await process_frame
	for suffix in ["",".tmp",".bak",".bak.tmp",".pre_compression.bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("IDENTITY CHECKPOINT: ",checks," checks; ",failures," failures")
	quit(0 if failures==0 else 1)
