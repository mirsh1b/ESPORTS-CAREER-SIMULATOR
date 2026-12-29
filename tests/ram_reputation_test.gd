extends SceneTree
# Fixed reputation events only. No simulated matches or calendar progression.
const Parties=preload("res://scripts/npc_parties.gd")
const Snapshot=preload("res://scripts/profile_history_snapshot.gd")
const Rows=preload("res://scripts/career_row_codec.gd")
const FIELD=Parties.REPUTATION_HISTORY

func _same_day() -> bool:
	var a:={"id":"npc_a"}
	var b:={"id":"npc_b"}
	var close:={"id":"npc_c","community_reputation":50.00000000001}
	var later:={"id":"npc_d"}
	Parties.record_ranked(a,25,5)
	Parties.record_ranked(b,-25,5)
	Parties.record_ranked(close,25,5)
	Parties.record_ranked(later,25,6)
	var event: Dictionary=a[FIELD][0]
	assert(not is_same(a[FIELD],b[FIELD]) and is_same(event,b[FIELD][0]))
	assert(event.is_read_only() and event.day==5 and event.before==50.0)
	assert(close[FIELD][0].before==50.00000000001 and later[FIELD][0].day==6)
	a[FIELD].clear()
	assert(b[FIELD].size()==1 and b[FIELD][0].after==50.04)
	print("RAM_REPUTATION independent journals and exact event values OK")
	return true

func _history() -> bool:
	var player:={"id":"npc_0001","community_reputation":51.123456789012345}
	for i in 18: Parties.record_ranked(player,25,7)
	Parties.sanction({},player,7,false)
	Parties.sanction({},player,7,true)
	var events: Array=player[FIELD]
	var saved:=Snapshot.profile(player)
	assert(events.size()==20 and events[-2].reason=="CONDUCT_SANCTION" and events[-1].reason=="CHEATING")
	assert(saved==player and not is_same(events,saved[FIELD]))
	for i in events.size():
		assert(events[i].is_read_only() and is_same(events[i],saved[FIELD][i]))
	var wire:=Rows.encode(Rows.PLAYERS,player)
	Parties.record_ranked(player,25,7)
	events[0]={}
	assert(events.size()==21 and Rows.encode(Rows.PLAYERS,saved)==wire)
	print("RAM_REPUTATION live events and delayed snapshot OK")

	var decoded: Array=[JSON.parse_string(wire)]
	assert(decoded[0][1].has(FIELD))
	if not Rows.restore(Rows.PLAYERS,decoded): return false
	var loaded: Dictionary=decoded[0]
	assert(loaded==JSON.parse_string(JSON.stringify(saved,"",true,true)))
	assert(not loaded[FIELD][0].is_read_only())
	var before:=Rows.encode(Rows.PLAYERS,loaded)
	Snapshot.Restore.seal_loaded(loaded)
	var captured:=Snapshot.profile(loaded)
	assert(not is_same(loaded[FIELD],captured[FIELD]))
	for i in loaded[FIELD].size():
		assert(loaded[FIELD][i].is_read_only() and is_same(loaded[FIELD][i],captured[FIELD][i]))
	assert(Rows.encode(Rows.PLAYERS,captured)==before)
	print("RAM_REPUTATION table round trip and private restore OK")
	return true

func _imports() -> bool:
	var mutable:={"day":1,"reason":"RANKED_PARTICIPATION","before":50.0,"after":50.04,"delta":0.04}
	var nested: Dictionary[String,Variant]={}
	nested.assign(mutable)
	nested["delta"]=[{"value":1}]
	nested.make_read_only()
	var extended:=mutable.duplicate()
	extended["extra"]={"tags":[1]}
	extended.make_read_only()
	var player:={FIELD:[mutable,nested,extended,["legacy"]]}
	var saved:=Snapshot.profile(player)
	var before:=var_to_bytes(saved)
	assert(not mutable.is_read_only() and not is_same(mutable,saved[FIELD][0]))
	mutable.after=90.0
	nested.delta[0].value=2
	extended.extra.tags.append(2)
	player[FIELD][3][0]="changed"
	assert(var_to_bytes(saved)==before)
	var imported: Dictionary=JSON.parse_string(JSON.stringify(saved,"",true,true))
	Snapshot.Restore.seal_loaded(imported)
	assert(imported[FIELD][0].is_read_only())
	assert(not imported[FIELD][1].is_read_only() and not imported[FIELD][2].is_read_only())
	print("RAM_REPUTATION mutable rows and nested extensions isolated")
	return true

func _restore_pool() -> bool:
	var player:={"id":"npc_a"}
	for i in 32: Parties.record_ranked(player,25,1+i)
	var wire: Array=JSON.parse_string(Rows.encode(Rows.PLAYERS,player))
	var sorted_player: Dictionary=JSON.parse_string(JSON.stringify(player,"",true,true))
	var sorted_wire: Array=JSON.parse_string(Rows.encode(Rows.PLAYERS,sorted_player))
	var profiles: Array=[wire,wire.duplicate(true),sorted_wire,sorted_wire.duplicate(true)]
	var table: Array=profiles[1][1][FIELD]
	for field in ["before","after","delta","day"]:
		var j: int=table[0].find(field)
		table[2][j][j]+=0.00000000001
	var reasons: Array=table[2][table[0].find("reason")]
	reasons[6]="CUSTOM"
	reasons[7]=["future"]
	var plain:=profiles.duplicate(true)
	assert(Rows.restore(Rows.PLAYERS,plain))
	assert(Rows.restore(Rows.PLAYERS,profiles,true))
	assert(var_to_bytes(profiles)==var_to_bytes(plain))
	var a: Array=profiles[0][FIELD]
	var b: Array=profiles[1][FIELD]
	assert(not is_same(a,b) and is_same(a[10],b[10]) and a[10].is_read_only())
	assert(is_same(profiles[2][FIELD][10],profiles[3][FIELD][10]))
	assert(not is_same(profiles[2][FIELD][10],a[10]))
	assert(not plain[0][FIELD][10].is_read_only() and not is_same(plain[0][FIELD][10],plain[1][FIELD][10]))
	assert(not b[7].is_read_only() and b[7].reason==["future"])
	b.clear()
	assert(a.size()==32)
	print("RAM_REPUTATION private batch, exact collisions, schema order and mutable public reader OK")
	return true

func _initialize() -> void:
	var ok:=_same_day() and _history() and _imports() and _restore_pool()
	if ok: print("PASS RAM_REPUTATION")
	quit(0 if ok else 1)
