extends "res://scripts/faceit_ui/lobby_kit.gd"

const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const QualificationIdentity = preload("res://scripts/identity_qualification.gd")
const ConnectionPalette = preload("res://scripts/ui_neutral_palette.gd")
const CareerStats = preload("res://scripts/career_stats.gd")
const Editorial = preload("res://scripts/profile_editorial.gd")
const BanCalendar = preload("res://scripts/career_calendar.gd")
const ScoutHUD = preload("res://scripts/profile_scout_hud.gd")
const ProfileHUD = preload("res://scripts/faceit_profile_hud.gd")
const ProfileLiveMatch = preload("res://scripts/profile_live_match.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const Special = preload("res://scripts/special_npc.gd")
const ChemistryUI = preload("res://scripts/team_chemistry_ui.gd")
const Memories = preload("res://scripts/career_memories.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Respect = preload("res://scripts/player_respect.gd")
# Only the inventory button needs the window entry point. The catalogue
# and item controllers load when the player opens it.
const SkinUI = preload("res://scripts/skin_market_ui/state.gd")
const NPCRelationships = preload("res://scripts/npc_parties.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const RuntimeUI = preload("res://scripts/interface_ui.gd")
const VirtualHistory=preload("res://scripts/virtual_history_page.gd")
const AwardsUI = preload("res://scripts/awards_ui.gd")
const FaceitSeasonUI = preload("res://scripts/faceit_season_ui.gd")
const ProfileLayout = preload("res://scripts/profile_layout.gd")
const ModeStatsUI = preload("res://scripts/profile_mode_stats_ui.gd")
const ChronicleUI = preload("res://scripts/npc_career_history_ui.gd")
const PrivateThread = preload("res://scripts/private_thread_ui.gd")
const LinkRequest = preload("res://scripts/faceit_link_request_ui.gd")
const LinkSender = preload("res://scripts/identity_communication.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const BoostEvidence = preload("res://scripts/identity_boost_evidence.gd")
const EncounterMemory = preload("res://scripts/identity_encounter_memory.gd")
const DisclosureHistory = preload("res://scripts/identity_disclosure_history.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Roles = preload("res://scripts/role_system.gd")
const RivalLevelBadge = preload("res://scripts/faceit_level_badge.gd")


const LinkDesk = preload("res://scripts/link_workspace_ui.gd")
const LinkSections = preload("res://scripts/link_sections.gd")
const LinkVisuals = preload("res://scripts/link_visuals.gd")
const LinkGroupsUI = preload("res://scripts/link_group_ui.gd")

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
