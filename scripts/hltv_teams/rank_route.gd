extends RefCounted
## Transient navigation state only; no career or save-format changes.
const STATE := "hltv_directory_ranking"
const TIERS := ["T1","T2","T3"]
const COMMUNITY := ["MIXES","NEWS","GENERATIONS"]

static func tier(ui) -> String:
	return str(ui.get_meta(STATE,{}).get("tier",""))

static func set_tier(ui, raw:String) -> void:
	var wanted := raw if raw in TIERS else ""
	var state:Dictionary=ui.get_meta(STATE,{})
	if str(state.get("tier",""))!=wanted:
		state["tier"]=wanted
		state["page"]=0
		state["scroll"]=0
	ui.set_meta(STATE,state)

static func resolve_scene(ui) -> String:
	var old:=str(ui.section_preferences.get("PRO_SCENE",""))
	if old in COMMUNITY: return "SCENE"
	# Old browser histories and tier-cup backlinks point to SCENE+T1/T2/T3.
	# Preserve that scope, but never reopen the retired teams directory or a stale club.
	set_tier(ui,old)
	ui.set_meta("club_focus_tag","")
	return "CLUBS"
