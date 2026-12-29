extends RefCounted

# Shared by the lobby and the full social UI. Opening the matchmaking
# screen must not load inboxes, profiles, shops and history renderers.
const RoleDisplay = preload("res://scripts/role_choice.gd")
const Sessions = preload("res://scripts/party_sessions.gd")
const Portal = preload("res://scripts/faceit_portal.gd")
const MatchmakingDesign = preload("res://scripts/faceit_matchmaking_design.gd")
const SocialDesign = preload("res://scripts/faceit_social_design.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
const World = preload("res://scripts/faceit_world.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Art = preload("res://scripts/visual_assets.gd")
const GREEN := Color(0.76, 0.96, 0.28)
const WHITE := Color(0.91, 0.94, 0.97)
const MUTED := Color(0.60, 0.65, 0.71)
const RED := Color(0.96, 0.31, 0.34)
const BUSY_PRESENCE := ["IN TOURNAMENT","PREPARING FOR TOURNAMENT","TEAM MATCH DAY","IN MATCH","AIM DUEL","DEATHMATCH","TEAM PRACTICE","TRAINING","STREAMING"]

static func _social_status(ui, id: String, live: Variant,context: Variant=null) -> String:
	return Rules.public_presence(ui.career,id,Rules.presence(ui.career,id,ui.party_ids,live),context)

static func is_busy_presence(status: String) -> bool:
	return status in BUSY_PRESENCE

static func presence_color(status: String) -> Color:
	if status in ["ONLINE","PARTY","QUEUED FOR FACEIT"]:
		return GREEN
	if is_busy_presence(status):
		return Color("#ffb35a")
	return RED if status in ["BANNED","INJURED"] else MUTED

static func presence_text(ui, id: String, status: String) -> String:
	var shown := Rules.public_presence(ui.career,id,status)
	var detail := Rules.presence_detail(ui.career,id,shown)
	return ui._t(shown)+(" · "+detail if not detail.is_empty() else "")

static func party_friends(s: Dictionary) -> Array:
	var ids: Array = s["friends"].duplicate()
	ids.sort_custom(func(a, b) -> bool:
		var x := Dialogue.bond(s, str(a))
		var y := Dialogue.bond(s, str(b))
		if bool(x["favorite"]) != bool(y["favorite"]):
			return bool(x["favorite"])
		return int(x["trust"]) > int(y["trust"]))
	return ids

static func pending_friend_requests(state: Dictionary) -> int:
	var total := 0
	for request in state["friend_requests"].values():
		total += int(request.get("status","") in ["PENDING","INCOMING"])
	return total
