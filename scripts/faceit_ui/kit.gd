extends RefCounted

const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const QualificationIdentity = preload("res://scripts/identity_qualification.gd")
const ConnectionPalette = preload("res://scripts/ui_neutral_palette.gd")
const RoleDisplay = preload("res://scripts/role_choice.gd")
const CareerStats = preload("res://scripts/career_stats.gd")
const Editorial = preload("res://scripts/profile_editorial.gd")
const BanCalendar = preload("res://scripts/career_calendar.gd")
const ScoutHUD = preload("res://scripts/profile_scout_hud.gd")
const ProfileHUD = preload("res://scripts/faceit_profile_hud.gd")
const ProfileLiveMatch = preload("res://scripts/profile_live_match.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const Sessions = preload("res://scripts/party_sessions.gd")
const Special = preload("res://scripts/special_npc.gd")
const ChemistryUI = preload("res://scripts/team_chemistry_ui.gd")
const Memories = preload("res://scripts/career_memories.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Respect = preload("res://scripts/player_respect.gd")
const SkinUI = preload("res://scripts/skin_market_ui.gd")
const NPCRelationships = preload("res://scripts/npc_parties.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const RuntimeUI = preload("res://scripts/interface_ui.gd")
const VirtualHistory=preload("res://scripts/virtual_history_page.gd")
const AwardsUI = preload("res://scripts/awards_ui.gd")
const FaceitSeasonUI = preload("res://scripts/faceit_season_ui.gd")
const ProfileLayout = preload("res://scripts/profile_layout.gd")
const ModeStatsUI = preload("res://scripts/profile_mode_stats_ui.gd")
const ChronicleUI = preload("res://scripts/npc_career_history_ui.gd")
const Portal = preload("res://scripts/faceit_portal.gd")
const MatchmakingDesign = preload("res://scripts/faceit_matchmaking_design.gd")
const PrivateThread = preload("res://scripts/private_thread_ui.gd")
const LinkRequest = preload("res://scripts/faceit_link_request_ui.gd")
const LinkSender = preload("res://scripts/identity_communication.gd")
const SocialDesign = preload("res://scripts/faceit_social_design.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
const World = preload("res://scripts/faceit_world.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const BoostEvidence = preload("res://scripts/identity_boost_evidence.gd")
const EncounterMemory = preload("res://scripts/identity_encounter_memory.gd")
const DisclosureHistory = preload("res://scripts/identity_disclosure_history.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Roles = preload("res://scripts/role_system.gd")
const Art = preload("res://scripts/visual_assets.gd")
const RivalLevelBadge = preload("res://scripts/faceit_level_badge.gd")
const GREEN := Color(0.76, 0.96, 0.28)
const WHITE := Color(0.91, 0.94, 0.97)
const MUTED := Color(0.60, 0.65, 0.71)
const RED := Color(0.96, 0.31, 0.34)
const BUSY_PRESENCE := ["IN TOURNAMENT","PREPARING FOR TOURNAMENT","TEAM MATCH DAY","IN MATCH","AIM DUEL","DEATHMATCH","TEAM PRACTICE","TRAINING","STREAMING"]

static var _activity_icons: Dictionary = {}

const LinkDesk = preload("res://scripts/link_workspace_ui.gd")
const LinkSections = preload("res://scripts/link_sections.gd")
const LinkVisuals = preload("res://scripts/link_visuals.gd")
const LinkGroupsUI = preload("res://scripts/link_group_ui.gd")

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

# Cheap change detection on clock steps; never rebuild the entire site on
# every simulated minute. Actual actions still revalidate on click.
static func presence_signature(ui) -> String:
	if ui.active_page=="SOCIAL" and not ui.faceit_workspace:
		if ui.social_tab=="GROUPS":
			return preload("res://scripts/link_group_store.gd").signature(ui.career,str(ui.get_meta("LinkGroupRoom","elo:2000")))
		return ""
	var s := Rules.social(ui.career)
	var ids: Array = s["friends"].duplicate()
	ids.append_array(s["invites"])
	ids.append_array(s["duel_offers"].keys())
	ids.append_array(s["friend_requests"].keys())
	ids.append_array(ui.party_ids)
	if ui.active_page=="SOCIAL" and ui.social_tab=="MESSAGES":
		ids.append_array(s.get("dm_threads",{}).keys())
		if not ui.social_contact_id.is_empty():
			ids.append(ui.social_contact_id)
	if ui.active_page=="PROFILE" and ui.profile_id!="you":
		ids.append(ui.profile_id)
	var live := Rules.live_owners(ui.career)
	var projection: Dictionary={}
	var seen := {}
	var signature := PackedStringArray()
	for raw in ids:
		var id := str(raw)
		if seen.has(id):
			continue
		seen[id] = true
		var status := Rules.public_presence(ui.career,id,Rules.presence(ui.career,id,ui.party_ids,live),projection)
		var detail := Rules.presence_detail(ui.career,id,status)
		# Waiting counters change with the clock, but don't force a full
		# interface rebuild on each three-minute simulation quantum.
		if status=="QUEUED FOR FACEIT":
			detail = str(floori(float(detail.trim_suffix("′"))/5.0))
		signature.append("%s:%s:%s" % [id,status,detail])
		if status in ["ONLINE","QUEUED FOR FACEIT"]:
			signature.append(Rules.party_invite_reason(ui.career,id,false,s,live))
	signature.append(str(ui.party_ids))
	signature.append(str(s["invites"]))
	if ui.social_tab=="PARTNERS" and ui.active_page=="SOCIAL":
		signature.append(str(s.get("party_sessions",{}).get("plans",{})))
		signature.append(str(s.get("party_sessions",{}).get("series",{})))
		signature.append(str(s.get("party_sessions",{}).get("stacks",{})))
	signature.append(str(s["duel_offers"]))
	for id in s["friend_requests"]:
		signature.append(str(id)+":"+str(s["friend_requests"][id].get("status","")))
	if ui.social_tab in ["INCOMING","OUTGOING"]:
		signature.append(str(ui.career["day"]))
	if ui.active_page=="SOCIAL":
		signature.append(str(s["dialogue_serial"]))
	return "|".join(signature)

const MatchDetails = preload("res://scripts/profile_match_details_ui.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")
const MatchTimeFinish = preload("res://scripts/faceit_profile_finish.gd")
const ProGame = preload("res://scripts/pro_game_skill.gd")
