extends SceneTree

const Live := preload("res://scripts/live_faceit.gd")
const World := preload("res://scripts/faceit_world.gd")

var failures := 0
var checks := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, name: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("LIVE OWNED OFFER FAIL ",name)

func _offer(profile: Dictionary, parties: Array) -> Dictionary:
	return {"ours":[World.live_snapshot(profile)],"theirs":[],"party_groups":parties,"map":"MIRAGE"}

func _run() -> void:
	var profile := {"id":"npc_0017","name":"Probe","elo":1475,"skill":55.0,
		"development":{"toolkit":{"warmup":true},"history_v1":[{"day":1}]},
		"condition":{"readiness":68.5,"history":[70.0],"injury_history":["probe"]},
		"life_preferences":{"map":["MIRAGE"]},"role_skills":{"AWP":[45,48]},
		"dynamic_career":{"motivation":70.5},"career_life":{"club":"Probe","mix":"NONE","club_tier":2}}
	var parties := [["npc_0017","npc_0018"]]
	var draft := _offer(profile,parties)
	var previous := draft.duplicate(true)
	var frozen := Live._take_owned_offer(draft)
	_check(is_same(draft,frozen),"takes ownership instead of duplicating the normalized combat graph")
	_check(var_to_bytes(previous)==var_to_bytes(frozen),"same ordered persisted lobby as legacy deep copy")
	profile["development"]["toolkit"]["warmup"]=false
	profile["condition"]["readiness"]=10
	profile["life_preferences"]["map"].append("ANUBIS")
	profile["role_skills"]["AWP"][0]=99
	profile["dynamic_career"]["motivation"]=0.0
	profile["career_life"]["club"]="Change"
	parties[0].append("other")
	_check(var_to_bytes(previous)==var_to_bytes(frozen),"later career and queue edits do not mutate a room")
	profile["dynamic_career"]["motivation"]={"legacy":[4]}
	var legacy := _offer(profile,parties)
	var untouched := legacy.duplicate(true)
	var fallback := Live._take_owned_offer(legacy)
	_check(not is_same(fallback,legacy),"container-valued malformed legacy metadata uses original copy")
	profile["dynamic_career"]["motivation"]["legacy"][0]=6
	_check(var_to_bytes(fallback)==var_to_bytes(untouched),"legacy nested value stays detached")
	print("LIVE OWNED OFFER ",checks," checks; ",failures," failures")
	quit(0 if failures==0 else 1)
