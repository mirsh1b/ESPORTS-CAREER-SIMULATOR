extends "res://tests/history_page_wire_cache_test.gd"
# Real streamed checkpoint write/read on unique synthetic files only.
const Stream=preload("res://scripts/career_checkpoint_stream.gd")
const Codec=preload("res://scripts/career_save_codec.gd")
func _run() -> void:
	var profiles:Array=[]
	for i in 128: profiles.append(_profile("npc_%04d"%i))
	var career:={"player_name":"Cache exact","elo":1000,"day":257,"faceit_players":profiles,"identity_knowledge_v1":{}}
	var roster:=Snapshot.Roster.new()
	var first:=Snapshot.career(career,roster)
	var prefix:="user://wire_cache_test_%d_"%Time.get_ticks_usec()
	var path0:=ProjectSettings.globalize_path(prefix+"first.json")
	var path1:=ProjectSettings.globalize_path(prefix+"cached.json")
	var path2:=ProjectSettings.globalize_path(prefix+"reference.json")
	var previous:=Stream.new().write_checkpoint(path0,first)
	assert(not previous.is_empty() and Codec.verify_digest(path0,previous.digest))
	assert(previous.growth_index.size()==128)
	for p in profiles: p.elo+=1
	var alias:PackedFloat64Array=profiles[0].development[Pages.FIELD][0].attributes.aim
	alias[1]+=0.01
	var second:=Snapshot.career(career,roster)
	var cached:=Stream.new().write_checkpoint(path1,second,path0,previous)
	var reference:=Stream.new().write_checkpoint(path2,second)
	assert(not cached.is_empty() and not reference.is_empty())
	assert(cached.digest==reference.digest and Codec.verify_digest(path1,cached.digest) and Codec.verify_digest(path2,reference.digest))
	assert(FileAccess.get_sha256(path1)==FileAccess.get_sha256(path2))
	var decoded:=Codec.read_dictionary(path1)
	assert(not decoded.is_empty() and decoded==Codec.read_dictionary(path2))
	assert(int(decoded.faceit_players[0].elo)==1001)
	var hits:=0
	for item in cached.growth_index:
		if item.page_cache!=null: hits+=item.page_cache.hits
	assert(hits==255)
	print("PASS real checkpoint write/read byte SHA256=",FileAccess.get_sha256(path1)," logical SHA256=",cached.digest," hits=",hits)
	for file in [path0,path1,path2]: assert(DirAccess.remove_absolute(file)==OK)
	quit()
