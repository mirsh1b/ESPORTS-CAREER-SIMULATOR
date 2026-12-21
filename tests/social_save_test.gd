extends SceneTree
const Save = preload("res://scripts/save_manager.gd")
func _initialize() -> void:
	var save := Save.new()
	root.add_child(save)
	save.save_path = "user://qa_social_after.json"
	var c := {"player_name":"QA","elo":650,"history":[]}
	for i in range(50000):
		c["history"].append({"id":i,"name":"player_%d"%i,"rounds":[1,2,3,4,5,6,7,8,9,10],"rating":1.23,"data":"abcdefghijklmnopqrstuvwxyz"})
	assert(save.save_career(c))
	var start := Time.get_ticks_usec()
	c["friend_requests"] = {"npc":{"status":"PENDING"}}
	assert(save.queue_social_save(c))
	print("AFTER: async save callback ms: ",float(Time.get_ticks_usec()-start)/1000.0,"; JSON bytes: ",JSON.stringify(c).length())
	c["friend_requests"]["npc"]["status"] = "ACCEPTED"
	assert(save.queue_social_save(c))
	c["friend_requests"]["npc"]["status"] = "CANCELLED"
	assert(save.queue_social_save(c))
	c["friend_requests"]["npc"]["status"] = "UNSAVED"
	assert(save._finish_autosave(true))
	assert(save._read(save.save_path)["friend_requests"]["npc"]["status"]=="CANCELLED")
	assert(not FileAccess.file_exists(save.save_path+".bak"))
	c["friend_requests"]["npc"]["status"] = "PENDING"
	assert(save.queue_social_save(c))
	c["friend_requests"]["npc"]["status"] = "ACCEPTED"
	assert(save.queue_social_save(c))
	var path := save.save_path
	save.leave_slot()
	assert(save._read(path)["friend_requests"]["npc"]["status"]=="ACCEPTED")
	print("PASS: newest snapshot persisted, no mutation leak, single checkpoint and slot change drains pending saves")
	save.free()
	quit()
