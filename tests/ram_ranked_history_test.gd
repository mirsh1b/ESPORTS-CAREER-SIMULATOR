extends SceneTree
# Fixed, settled NPC score lines. No match simulation or calendar advancement.
const Snapshot=preload("res://scripts/profile_history_snapshot.gd")
const Refunds=preload("res://scripts/faceit_refund_ledger.gd")
const Rows=preload("res://scripts/career_row_codec.gd")

func _entry(id: String,n: int) -> Dictionary:
	var won:=n%2==0
	var delta:=11 if won else -9
	return {"id":id,"team":0,"role":"AWP","kills":18,"deaths":12,"assists":5,
		"damage":1680,"headshots":7,"kas":13,"multi":2,"rating":1.25,"rounds":21,
		"won":won,"map":"NUKE","score":"13:8" if won else "8:13","day":n,
		"elo_before":850,"elo_delta":delta,"elo_after":850+delta,"elo_delta_actual":delta,
		"engine_version":2,"profile_match_id":str(n),"overtime_rules_version":2}

func _restore(world: Dictionary) -> void:
	var restore:=Snapshot.Restore.new()
	restore.compact=true
	restore.finish(world)

func _moderation() -> bool:
	var id:="npc_0001"
	var alias:="npc_alt_0001_1"
	var main:={"id":id,"elo":850,"history":[_entry(id,1),_entry(id,2)]}
	main["faceit_account_payload"]={"history":main.history.duplicate(true)}
	var alt:={"id":alias,"elo":850,"history":[_entry(alias,1),_entry(alias,2)]}
	var maps:={"1":{"scoreboard":[{"id":id},{"id":alias}]},"2":{"scoreboard":[{"id":id},{"id":alias}]}}
	var world:={"faceit_players":[main],"faceit_accounts":{"npc":{alias:alt}},"profile_match_archive":{"maps":maps}}
	_restore(world)
	assert(main.history[0].is_read_only() and not alt.history[0].is_read_only())
	var saved:=Snapshot.career(world)
	var before:=var_to_bytes(saved)
	assert(is_same(main.history[0],saved.faceit_players[0].history[0]))
	var ledger:={"loss_ledger":{}}
	for account in [main,alt]:
		var uid:=Refunds.record_uid(account,account.id)
		if not Refunds.store(ledger,{"account":account.id,"uid":uid,"participant":account.id,
			"match":1,"match_id":"1","lost":9,"cheating_opponents":["bad"]}): return false
		Refunds.store_gain(ledger,{"uid":uid,"participant":account.id,"match_id":"2","gained":11,"cheaters":["bad"]})
	var verdict:={"target":"bad","reason":"CHEATING","number":1}
	if Refunds.settle(world,ledger,verdict).size()!=2 or Refunds.settle_gains(world,ledger,verdict).size()!=2: return false
	assert(Refunds.settle(world,ledger,verdict).is_empty() and Refunds.settle_gains(world,ledger,verdict).is_empty())
	for account in [main,alt,main.faceit_account_payload]:
		assert(account.elo==848 and account.history[0].elo_refunded==9 and account.history[1].elo_revoked==11)
	for i in 2:
		assert(maps["1"].scoreboard[i].elo_refunded==9 and maps["2"].scoreboard[i].elo_revoked==11)
	assert(main.history[0].is_read_only() and main.history[1].is_read_only())
	main.history.pop_front()
	assert(var_to_bytes(saved)==before)
	return true

func _compatibility() -> bool:
	var id:="npc_0002"
	var mutable:=_entry(id,1)
	var extra:=_entry(id,2)
	extra["news_match"]={"tags":[1]}
	extra.make_read_only()
	var old:=_entry(id,3)
	old.erase("profile_match_id")
	old["prehistory_id"]="pre_000003"
	var player:={"id":id,"history":[mutable,extra,old,["legacy"]]}
	var saved:=Snapshot.profile(player)
	var before:=Rows.encode(Rows.PLAYERS,saved)
	mutable.kills=1
	extra.news_match.tags.append(2)
	player.history[3][0]="changed"
	assert(Rows.encode(Rows.PLAYERS,saved)==before)
	var decoded: Array=[JSON.parse_string(before)]
	if not Rows.restore(Rows.PLAYERS,decoded): return false
	# The JSON reader returns floats for integer literals. Check all fields
	# against ordinary JSON, then compare the exact wire before and after sealing.
	assert(decoded[0]==JSON.parse_string(JSON.stringify(saved,"",true,true)))
	var restored:=Rows.encode(Rows.PLAYERS,decoded[0])
	_restore({"faceit_players":decoded})
	var history: Array=decoded[0].history
	assert(history[0].is_read_only() and not history[1].is_read_only() and history[2].is_read_only())
	assert(Rows.encode(Rows.PLAYERS,Snapshot.profile(decoded[0]))==restored)
	return true

func _memory() -> bool:
	var world:={"faceit_players":[]}
	for i in 128:
		var id:="npc_%04d" % i
		var history:=[]
		for n in range(1,21): history.append(_entry(id,n))
		world.faceit_players.append({"id":id,"elo":850,"history":history})
	_restore(world)
	var start:=OS.get_static_memory_usage()
	var deep:=world.duplicate(true)
	var baseline:=OS.get_static_memory_usage()-start
	start=OS.get_static_memory_usage()
	var saved:=Snapshot.career(world)
	var shared:=OS.get_static_memory_usage()-start
	print("RAM_RANKED profiles=128 rows=2560 deep_bytes=",baseline," snapshot_bytes=",shared)
	assert(deep==saved and saved==world)
	for i in world.faceit_players.size():
		var src: Array=world.faceit_players[i].history
		var dst: Array=saved.faceit_players[i].history
		assert(not is_same(src,dst))
		for j in src.size(): assert(is_same(src[j],dst[j]) and src[j].is_read_only())
	return baseline<=0 or shared<baseline

func _initialize() -> void:
	print("RAM_RANKED phase=before")
	var ok:=_moderation() and _compatibility() and _memory()
	print("RAM_RANKED phase=after")
	if ok: print("PASS RAM_RANKED")
	quit(0 if ok else 1)
