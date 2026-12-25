extends SceneTree
# Storage fixtures only. No user slots, calendar or matches.
const Codec=preload("res://scripts/career_save_codec.gd")
const Rows=preload("res://scripts/career_row_codec.gd")
const Pages=preload("res://scripts/npc_history_pages.gd")
const Derived=preload("res://scripts/save_derived_data.gd")
const History=preload("res://scripts/profile_history_snapshot.gd")
const Stream=preload("res://scripts/career_checkpoint_stream.gd")
const LEDGER:="_ranked_reply_baseline"

func profile() -> Dictionary:
	var history: Array=[]
	for i in 145:
		var row:={"day":1+i,"action":"REST","confidence":35.0,"form":0.25*i,"fatigue":0.5}
		if i>=19: row["strain"]=0.0
		history.append(row)
	var people: Dictionary={}
	for i in 24: people["npc_%d"%i]={"status":"CONTACT","last_day":i,"trust":i/8.0}
	return {"id":"npc_one","condition":{"history":history},"career_life":{"social_bonds":people}}

func observer() -> Dictionary:
	var a:={"event":"m1","day":3,"kind":"ONE"}
	var b:={"event":"m2","day":3,"kind":"TWO"}
	var d:={"event":"m3","day":11,"kind":"THREE"}
	return {LEDGER:{
		"one":{"last_day":3,"events":{"m1":a},"days":{"3":a}},
		"many":{"last_day":11,"events":{"m2":b,"m1":a,"m3":d},"days":{"3":a,"11":d}},
		"custom":{"last_day":9,"events":{"m2":b},"days":{"9":{"event":"m2","note":"другой"}}}
	}}

func read_slot(path: String) -> Dictionary:
	var history:=History.Restore.new()
	history.compact=true
	var receipt:=Codec.read_dictionary_with_file_digest(path,Callable(),Derived.relink_knowledge,history.submit,true)
	var loaded: Dictionary=receipt.get("data",{})
	history.finish(loaded)
	if not loaded.is_empty(): assert(receipt.digest==FileAccess.get_sha256(path))
	return loaded

func _initialize() -> void:
	# Use the same numeric types as the ordinary JSON reader.
	var source: Dictionary=JSON.parse_string(JSON.stringify(profile(),"",true,true))
	var wire: Array=JSON.parse_string(Rows.encode(Rows.PLAYERS,source))
	assert(not Pages.packed(source.condition))
	assert(wire[1].has(Rows.BONDS) and wire[1]["condition.history"][1].size()==2)
	assert(Rows.validate_players([wire]))
	var invalid:=wire.duplicate(true)
	invalid[1][Rows.BONDS][0][1]=invalid[1][Rows.BONDS][0][0]
	assert(not Rows.validate_players([invalid]) and not Rows.restore(Rows.PLAYERS,[invalid]))
	invalid=wire.duplicate(true)
	invalid[1]["condition.history"][1][0].erase(Pages.EARLY_MARK)
	assert(not Rows.validate_players([invalid]) and not Rows.restore(Rows.PLAYERS,[invalid]))
	var people: Array=[wire]
	assert(Rows.restore(Rows.PLAYERS,people,true))
	assert(Pages.packed(people[0].condition) and people[0].condition.history.size()==30)
	var full:=Pages.portable_profile(people[0])
	assert(full==source and not full.condition.history[18].has("strain") and full.condition.history[19].has("strain"))
	print("PASS mixed form schemas, relationships, malformed pages and duplicate IDs")
	var local: Dictionary=JSON.parse_string(JSON.stringify(observer(),"",true,true))
	var packed: Array=JSON.parse_string(Rows.encode(Rows.KNOWLEDGE,local))
	var group: Dictionary=packed[1][LEDGER]
	assert(group.one.size()==4 and group.many[1] is Array and group.custom[1] is Dictionary)
	var bad:=packed.duplicate(true)
	bad[1][LEDGER].many[2][0]=42
	assert(not Rows.validate_observers({"x":bad}) and not Rows.restore(Rows.KNOWLEDGE,{"x":bad}))
	var valid:={"x":packed}
	assert(Rows.validate_observers(valid) and Rows.restore(Rows.KNOWLEDGE,valid))
	assert(valid.x==local)
	var memory: Dictionary=valid.x[LEDGER].many
	assert(is_same(memory.days["3"],memory.events.m1) and not is_same(memory.days["3"],memory.events.m2))
	print("PASS exact event choice across duplicate dates and literal fallback")
	var path:="user://compact-%d.nrz"%Time.get_ticks_usec()
	var data:={"player_name":"Тест","day":145.0,"elo":800.0,"faceit_players":[source],"identity_knowledge_v1":{}}
	for i in 127: data.faceit_players.append({"id":"npc_%d"%i})
	for i in 2200: data.identity_knowledge_v1[str(i)]=local
	for k in ["a","b","c","x"]: data[k]={"text":"abc Ж 123".repeat(480000)}
	var info:=Stream.new().write_checkpoint(path,data)
	assert(not info.is_empty() and info.raw_bytes>16*1024*1024 and Codec.verify_digest(path,info.digest))
	var restored:=read_slot(path)
	assert(Pages.portable(restored,true)==data and Codec.read_dictionary(path)==data)
	assert(Codec.read_identity_receipt(path).data.player_name==data.player_name)
	var file:=FileAccess.open(path,FileAccess.READ_WRITE)
	file.seek(12)
	file.store_8(49 if info.digest.begins_with("0") else 48)
	file.close()
	assert(read_slot(path).is_empty() and Codec.read_identity_receipt(path).get("data",{}).is_empty())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS parallel fields, complete slot comparison and invalid digest")
	quit()
