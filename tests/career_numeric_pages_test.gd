extends SceneTree

const Rows=preload("res://scripts/career_row_codec.gd")
const Pages=preload("res://scripts/npc_history_pages.gd")
const Enc=preload("res://scripts/career_encounter_pages.gd")
const Memory=preload("res://scripts/identity_encounter_memory.gd")
const Codec=preload("res://scripts/career_save_codec.gd")
const Stream=preload("res://scripts/career_checkpoint_stream.gd")
const History=preload("res://scripts/profile_history_snapshot.gd")
const Derived=preload("res://scripts/save_derived_data.gd")

func _initialize() -> void:
	for keys in [
		["after","before","day","delta","reason"],
		["d","day","id","k","ol","opening_known","ow","rating","won"],
		["conflicts","cooldown","games","last_day","since","status","tension","trust","wins"]
	]:
		var expected: Array=[]
		for i in 30:
			var row: Dictionary={}
			for field in keys: row[field]=i*100+row.size()
			expected.append(row)
		var actual: Array=[]
		assert(Rows._decode_rows(Rows._table(expected),actual,true) and actual==expected)
	var days: Array=[]
	for i in 200:
		days.append({"day":i+1,"action":"REST","confidence":i*0.1,"form":i/10.0,"fatigue":0.0,"strain":0.5})
	var profile: Dictionary={"id":"npc_one","condition":{"history":days}}
	profile=JSON.parse_string(JSON.stringify(profile,"",true,true))
	var player: Array=JSON.parse_string(Rows.encode(Rows.PLAYERS,profile))
	var page: Array=player[1]["condition.history"][1][0]
	assert(page[0]==Pages.FORM_TAG)
	assert(Rows.validate_players([player]))
	var bad:=player.duplicate(true)
	bad[1]["condition.history"][1][0][2]=[]
	assert(not Rows.validate_players([bad]))
	assert(Rows.restore(Rows.PLAYERS,[player]))
	assert(player[0]==profile)
	var ledger: Dictionary={}
	for i in 50:
		var a:={"event":"80","day":20,"map":"NUKE","role":"AWP","rating":0.7000000000000001,"rating_model_version":2,"headshots":7,"kills":20}
		var b:=a.duplicate()
		b["event"]="99"
		var c:=a.duplicate()
		c.erase("event")
		c["day"]=10
		ledger[Enc.PREFIX+str(i)]={"last_day":20,"events":{"80":a,"99":b,"legacy_10":c},"days":{"10":c,"20":a}}
	ledger["old"]={"last_day":8,"days":{"8":{"extra":1}},"events":{}}
	var local:={Enc.BRANCH:ledger}
	local=JSON.parse_string(JSON.stringify(local,"",true,true))
	var wire: Array=JSON.parse_string(Rows.encode(Rows.KNOWLEDGE,local))
	assert(wire[1][Enc.BRANCH][0]==Enc.TAG)
	assert(Rows.validate_observers({"x":wire}))
	var invalid:=wire.duplicate(true)
	invalid[1][Enc.BRANCH][1][1]=invalid[1][Enc.BRANCH][1][0]
	assert(not Rows.validate_observers({"x":invalid}))
	invalid=wire.duplicate(true)
	invalid[1][Enc.BRANCH][2][0]=999999999
	assert(not Rows.restore(Rows.KNOWLEDGE,{"x":invalid}))
	var original_wire:=wire.duplicate(true)
	var input_block: Array=wire[1][Enc.BRANCH][2]
	var book:={"x":wire}
	assert(Rows.restore(Rows.KNOWLEDGE,book,true,true))
	assert(Enc.portable_local(book.x)==local)
	# Reusing a validated page must not alias the caller's mutable wire.
	input_block[1]="changed"
	var reused: Array=JSON.parse_string(Rows.encode(Rows.KNOWLEDGE,book.x))
	assert(reused==original_wire)
	var diaries: Dictionary=book.x[Enc.BRANCH]
	var ids: Array=original_wire[1][Enc.BRANCH][1]
	var first: String=Enc.PREFIX+ids.front()
	var last: String=Enc.PREFIX+ids.back()
	var middle: String=Enc.PREFIX+ids[20]
	for change in ["head","middle","tail","replace","move","literal"]:
		var changed:=diaries.duplicate(true)
		match change:
			"head": changed.erase(first)
			"middle": changed.erase(middle)
			"tail": changed.erase(last)
			"replace":
				changed[middle]=Enc.expand(changed[middle])
				changed[middle].last_day=999.0
			"move":
				changed[Enc.PREFIX+"zzz"]=changed[middle]
				changed.erase(middle)
			"literal": changed["old"].last_day=888.0
		var copy:={Enc.BRANCH:changed}
		var encoded:={"x":JSON.parse_string(Rows.encode(Rows.KNOWLEDGE,copy))}
		assert(Rows.restore(Rows.KNOWLEDGE,encoded,true,true))
		assert(Enc.portable_local(encoded.x)==Enc.portable_local(copy),change)
	var uid:=Enc.PREFIX+"7"
	var before: Variant=book.x[Enc.BRANCH][uid]
	assert(before is Enc.Diary)
	var prior: Dictionary=Enc.expand(before)
	assert(is_same(prior.events["80"],prior.days["20"]))
	var view:={"accounts":{uid:{"team":0,"rating":1.1,"rating_model_version":2,"kills":20,"headshots":10,"role":"AWP"}},"own_team":0,"map":"MIRAGE"}
	Memory._compare_encounters({}, "x", "101", [], 21, {}, book.x, view, {})
	Memory._compare_encounters({}, "x", "101", [], 21, {}, local, view, {})
	assert(book.x[Enc.BRANCH][uid].events.has("101"))
	assert(Enc.portable_local(book.x)==local and not Enc.expand(before).events.has("101"))
	var roster: Array=[profile]
	for i in 127: roster.append({"id":"npc_%d"%i})
	var data:={"player_name":"Тест","day":200,"elo":1500,"faceit_players":roster,"identity_knowledge_v1":book}
	var long_value:={"stats":"Ж/🦊".repeat(900000)}
	data["profile_match_archive"]={"maps":long_value,"identity_by_match":long_value}
	data["team_chemistry"]=long_value
	var path:="user://numeric-%d.nrz"%Time.get_ticks_usec()
	var result:=Stream.new().write_checkpoint(path,data)
	assert(not result.is_empty() and Codec.verify_digest(path,result.digest))
	assert(Codec.read_identity_receipt(path).data.player_name=="Тест")
	var restored:=Codec.read_dictionary(path)
	assert(restored==JSON.parse_string(JSON.stringify(Enc.portable(data),"",true,true)))
	var h:=History.Restore.new()
	h.compact=true
	var receipt:=Codec.read_dictionary_with_file_digest(path,Callable(),Derived.relink_knowledge,h.submit,true)
	h.finish(receipt.data)
	assert(Enc.portable(Pages.portable(receipt.data,true))==restored)
	assert(JSON.parse_string(Stream.fallback_json(data))==restored)
	var captured:=Stream.CapturedRows.new("team_chemistry",true,true)
	captured.append(JSON.stringify(long_value))
	assert(captured.finish())
	var exit_data:=data.duplicate()
	exit_data["team_chemistry"]=captured
	assert(not Stream.new().write_checkpoint(path,exit_data).is_empty())
	assert(Codec.read_dictionary(path)==restored)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS exact numbers, lazy meetings, play and save again, complete fields, malformed blocks")
	quit()
