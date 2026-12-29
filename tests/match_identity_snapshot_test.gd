extends SceneTree
const Identities=preload("res://scripts/save_manager/match_identity_snapshot.gd")
const Save=preload("res://scripts/save_manager.gd")

func _board() -> Dictionary:
	var board: Dictionary={}
	for i in 10:
		var id:="npc_%04d"%i
		board[id]={"account_uid":"faceit_primary_"+id,"operator_id":id,"owner_id":id,"slot":id,"nick":"Игрок %d"%i}
	return board

func _check() -> bool:
	var matches: Dictionary={}
	for i in 10: matches[str(i)]=_board()
	for i in Identities.FIELDS.size():
		matches[str(i+2)].npc_0000[Identities.FIELDS[i]]="замена"
	var changed: Dictionary=matches["7"].npc_0000
	var uid: String=changed.account_uid
	changed.erase("account_uid")
	changed["account_uid"]=uid
	matches["8"].npc_0000["future"]={"notes":[1]}
	matches["9"].erase("npc_0000")
	var live:={"profile_match_archive":{"identity_by_match":matches,"maps":{"1":{"day":1}}}}
	var original:=var_to_bytes(live)
	var save:=Save.new()
	var snapshot:=save._autosave_snapshot(live)
	var saved: Dictionary=snapshot.profile_match_archive.identity_by_match
	assert(var_to_bytes(snapshot)==original and var_to_bytes(live)==original)
	assert(is_same(saved["0"].npc_0000,saved["1"].npc_0000))
	assert(saved["0"].npc_0000.is_read_only() and not matches["0"].npc_0000.is_read_only())
	for i in range(2,8): assert(not is_same(saved["0"].npc_0000,saved[str(i)].npc_0000))
	matches["0"].npc_0000.owner_id="новый владелец"
	matches["8"].npc_0000.future.notes.append(2)
	matches["9"].clear()
	live.profile_match_archive.maps["1"].day=2
	assert(var_to_bytes(snapshot)==original)
	# A read-only parent can contain mutable children owned by the caller.
	matches["1"].make_read_only()
	var second:=save._autosave_snapshot(live)
	matches["1"].npc_0000.nick="другой"
	assert(second.profile_match_archive.identity_by_match["1"].npc_0000.nick=="Игрок 0")
	print("PASS isolated match snapshots, ownership changes, partial and extended records")
	var loaded: Dictionary=bytes_to_var(original)
	Identities.compact_owned(loaded)
	var boards: Dictionary=loaded.profile_match_archive.identity_by_match
	assert(var_to_bytes(loaded)==original and not boards.is_read_only())
	assert(is_same(boards["0"].npc_0000,boards["1"].npc_0000))
	assert(boards["0"].is_read_only() and boards["0"].npc_0000.is_read_only())
	assert(not boards["8"].is_read_only() and not boards["9"].is_read_only())
	var encoder:=Identities.ExitEncoder.new()
	for id in ["0","1","2","3","4","5","6","7","8","9","0"]:
		assert(encoder.board(boards[id])==JSON.stringify(boards[id],"",true,true))
	# A sealed board alone does not certify its rows. Changes in a mutable
	# row must remain visible even between consecutive calls for one player.
	var custom:=_board()
	custom["новый \"игрок\""]=custom.npc_0009
	custom.erase("npc_0009")
	custom.make_read_only()
	assert(encoder.board(custom)==JSON.stringify(custom,"",true,true))
	custom.npc_0000.nick="Смена\nимени 🎮"
	assert(encoder.board(custom)==JSON.stringify(custom,"",true,true))
	print("PASS exact match JSON, reused identities and mutable replacements")
	var periodic:=save._autosave_snapshot(loaded)
	assert(save._match_identities.verified.size()==8)
	assert(var_to_bytes(save._autosave_snapshot(loaded))==original)
	var manual:=save._career_snapshot(loaded)
	assert(is_same(periodic.profile_match_archive.identity_by_match["0"].npc_0000,boards["0"].npc_0000))
	manual.profile_match_archive.identity_by_match["0"].npc_0000.nick="правка"
	boards.erase("0")
	boards["11"]=_board()
	var replaced:=save._autosave_snapshot(loaded)
	assert(not save._match_identities.verified.has("0") and not save._match_identities.verified.has("11"))
	assert(replaced==loaded)
	save._clear_periodic_cache()
	assert(save._match_identities.verified.is_empty())
	assert(var_to_bytes(periodic)==original)
	save.free()
	print("PASS private restore, independent manual copy and archive pruning")
	return true

func _initialize() -> void:
	quit(0 if _check() else 1)
