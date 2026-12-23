extends "res://scripts/faceit_rules/common.gd"

const Community = preload("res://scripts/faceit_rules/community.gd")
const DialogueModule = preload("res://scripts/faceit_rules/dialogue.gd")
const Friends = preload("res://scripts/faceit_rules/friends.gd")
const Invites = preload("res://scripts/faceit_rules/invites.gd")
const Matches = preload("res://scripts/faceit_rules/matches.gd")
const Online = preload("res://scripts/faceit_rules/online.gd")
const Parties = preload("res://scripts/faceit_rules/parties.gd")
const Presence = preload("res://scripts/faceit_rules/presence.gd")
const Seasons = preload("res://scripts/faceit_rules/seasons.gd")
const Social = preload("res://scripts/faceit_rules/social.gd")

static func friend_interest(c: Dictionary,id: String) -> float:
	return Friends.friend_interest(c, id)

static func impression_label(c: Dictionary,id: String) -> String:
	return Friends.impression_label(c, id)

static func match_impression(c: Dictionary,result: Dictionary) -> Dictionary:
	return Friends.match_impression(c, result)

static func _remember(c: Dictionary,s: Dictionary,id: String,impression: Dictionary,reaction: Dictionary,rival: bool = false) -> void:
	Friends._remember(c, s, id, impression, reaction, rival)

static func friend_request_reason(c: Dictionary, id: String) -> String:
	return Friends.friend_request_reason(c, id)

static func friend_accept_reason(c: Dictionary, id: String) -> String:
	return Friends.friend_accept_reason(c, id)

static func request_rows(s: Dictionary,direction: String) -> Array:
	return Friends.request_rows(s, direction)

static func friend_status(c: Dictionary, id: String) -> String:
	return Friends.friend_status(c, id)

static func request_friend(c: Dictionary, id: String) -> String:
	return Friends.request_friend(c, id)

static func respond_friend(c: Dictionary, id: String, accept: bool) -> bool:
	return Friends.respond_friend(c, id, accept)

static func cancel_friend(c: Dictionary, id: String) -> bool:
	return Friends.cancel_friend(c, id)

static func set_friend(career: Dictionary, id: String, enabled: bool) -> void:
	Friends.set_friend(career, id, enabled)

static func paid_partner(c: Dictionary,id: String) -> bool:
	return Presence.paid_partner(c, id)

static func party_reason(c: Dictionary, id: String, incoming: bool = false, social_view: Dictionary = {}) -> String:
	return Presence.party_reason(c, id, incoming, social_view)

static func presence(c: Dictionary, id: String, party: Array = [], live: Variant = null) -> String:
	return Presence.presence(c, id, party, live)

static func party_break(c: Dictionary,id: String,status: String) -> Dictionary:
	return Presence.party_break(c, id, status)

static func party_absence_label(reason: String,ru: bool) -> String:
	return Presence.party_absence_label(reason, ru)

static func party_departure_label(c: Dictionary,id: String,status: String,ru: bool) -> String:
	return Presence.party_departure_label(c, id, status, ru)

static func public_presence(c: Dictionary,id: String,status: String,context: Variant=null) -> String:
	return Presence.public_presence(c, id, status, context)

static func public_presence_detail(c: Dictionary,id: String,status: String) -> String:
	return Presence.public_presence_detail(c, id, status)

static func presence_detail(c: Dictionary, id: String, status: String) -> String:
	return Presence.presence_detail(c, id, status)

static func availability_reason(c: Dictionary, id: String, live: Variant=null) -> String:
	return Presence.availability_reason(c, id, live)

static func can_message_in(c: Dictionary,s: Dictionary,id: String) -> bool:
	return Presence.can_message_in(c, s, id)

static func can_message(c: Dictionary,id: String) -> bool:
	return Presence.can_message(c, id)

static func message_suggestions(c: Dictionary,id: String,language: String,party: Array = []) -> Array:
	return Presence.message_suggestions(c, id, language, party)

static func tick_dialogue(c: Dictionary,party: Array = []) -> bool:
	return Presence.tick_dialogue(c, party)

static func party_accept_reason(c: Dictionary, id: String) -> String:
	return Parties.party_accept_reason(c, id)

static func party_invite_reason(c: Dictionary, id: String,allow_group_join: bool=false,social_view: Dictionary={},live: Variant=null) -> String:
	return Parties.party_invite_reason(c, id, allow_group_join, social_view, live)

static func _party_acceptance_factors(c: Dictionary,id: String,cold: bool,public_lfg: bool,party_members: Array = [],social_view: Dictionary={}) -> Dictionary:
	return Parties._party_acceptance_factors(c, id, cold, public_lfg, party_members, social_view)

static func request_party(c: Dictionary, id: String, online: bool, busy: bool, emit_message: bool = true, cold: bool = false, record_initiative: bool = true, public_lfg: bool = false, party_members: Array = [], lfg_feedback: Dictionary = {}) -> String:
	return Parties.request_party(c, id, online, busy, emit_message, cold, record_initiative, public_lfg, party_members, lfg_feedback)

static func npc_party_review(c: Dictionary,id: String,social_view: Dictionary={}) -> Dictionary:
	return Parties.npc_party_review(c, id, social_view)

static func record_npc_party_review(c: Dictionary,id: String,pressure: float,action: String,until: int=0) -> void:
	Parties.record_npc_party_review(c, id, pressure, action, until)

static func join_party_reason(c: Dictionary, members: Array,_public_lfg: bool = true,feedback: Dictionary = {}) -> String:
	return Parties.join_party_reason(c, members, _public_lfg, feedback)

static func join_party_preview(c: Dictionary,members: Array,public_lfg: bool = true) -> Dictionary:
	return Parties.join_party_preview(c, members, public_lfg)

static func request_join_party(c: Dictionary, members: Array,public_lfg: bool = true,feedback: Dictionary = {}) -> String:
	return Parties.request_join_party(c, members, public_lfg, feedback)

static func request_npc_led_recruit(c: Dictionary,id: String,members: Array) -> String:
	return Parties.request_npc_led_recruit(c, id, members)

static func queue_party_reason(c: Dictionary, party: Array) -> String:
	return Parties.queue_party_reason(c, party)

static func validate_party(c: Dictionary, party: Array, incoming_id: String = "") -> String:
	return Parties.validate_party(c, party, incoming_id)

static func current_team_friend_ids(c: Dictionary, id: String) -> Array:
	return Social.current_team_friend_ids(c, id)

static func _current_team_mate(c: Dictionary, id: String) -> bool:
	return Social._current_team_mate(c, id)

static func inbox_context(c: Dictionary,s: Dictionary,id: String) -> Dictionary:
	return Social.inbox_context(c, s, id)

static func social(career: Dictionary) -> Dictionary:
	return Social.social(career)

static func is_friend_in(career: Dictionary,s: Dictionary,id: String) -> bool:
	return Social.is_friend_in(career, s, id)

static func is_friend(career: Dictionary, id: String) -> bool:
	return Social.is_friend(career, id)

static func is_blocked(career: Dictionary, id: String) -> bool:
	return Social.is_blocked(career, id)

static func is_muted(career: Dictionary, id: String) -> bool:
	return Social.is_muted(career, id)

static func queue_hour(career: Dictionary) -> int:
	return Social.queue_hour(career)

static func season_period(day: int) -> int:
	return Seasons.season_period(day)

static func season_number(career: Dictionary) -> int:
	return Seasons.season_number(career)

static func season_days_left(career: Dictionary) -> int:
	return Seasons.season_days_left(career)

static func reset_elo(elo: int) -> int:
	return Seasons.reset_elo(elo)

static func sync_season(career: Dictionary) -> Dictionary:
	return Seasons.sync_season(career)

static func season_gain(career: Dictionary, profile: Dictionary) -> int:
	return Seasons.season_gain(career, profile)

static func vote(lobby: Dictionary, map_vote: String, server_vote: String, rng: RandomNumberGenerator) -> void:
	Matches.vote(lobby, map_vote, server_vote, rng)

static func scouting_progress(career: Dictionary, id: String) -> float:
	return Matches.scouting_progress(career, id)

static func after_match(career: Dictionary, result: Dictionary) -> void:
	Matches.after_match(career, result)

static func set_restriction(career: Dictionary, id: String, kind: String, enabled: bool) -> void:
	Matches.set_restriction(career, id, kind, enabled)

static func reputation(career: Dictionary, id: String) -> int:
	return Matches.reputation(career, id)

static func online_at(id: String, day: int, hour: int) -> bool:
	return Online.online_at(id, day, hour)

static func night_queue(hour: int) -> bool:
	return Online.night_queue(hour)

static func base_search_radius(elo: float) -> int:
	return Online.base_search_radius(elo)

static func search_ranges(career: Dictionary, party: Array = []) -> Array:
	return Online.search_ranges(career, party)

static func available(career: Dictionary, id: String, day: int, minute: int) -> bool:
	return Online.available(career, id, day, minute)

static func online_snapshot(career: Dictionary) -> Dictionary:
	return Online.online_snapshot(career)

static func online_snapshot_cooperative(career: Dictionary,tree: SceneTree) -> Dictionary:
	return await Online.online_snapshot_cooperative(career, tree)

static func queue_elo_band(elo: int) -> int:
	return Online.queue_elo_band(elo)

static func online_projection(career: Dictionary) -> Dictionary:
	return Online.online_projection(career)

static func online_projection_cooperative(career: Dictionary,tree: SceneTree,current: Callable=Callable()) -> Dictionary:
	return await Online.online_projection_cooperative(career, tree, current)

static func projection_population(career: Dictionary,s: Dictionary) -> Dictionary:
	return Online.projection_population(career, s)

static func online_projection_events(career: Dictionary,previous: Dictionary) -> Dictionary:
	return Online.online_projection_events(career, previous)

static func online_count(career: Dictionary) -> int:
	return Online.online_count(career)

static func role_coverage(team: Array) -> int:
	return Online.role_coverage(team)

static func community_for(id: String) -> String:
	return Community.community_for(id)

static func join_community(career: Dictionary, name: String) -> bool:
	return Community.join_community(career, name)

static func start_qualification(career: Dictionary) -> bool:
	return Community.start_qualification(career)

static func advance_qualification(career: Dictionary, won: bool,result: Dictionary={}) -> void:
	Community.advance_qualification(career, won, result)

static func chat_party(c: Dictionary,id: String,party: Array) -> String:
	return DialogueModule.chat_party(c, id, party)

static func send_message(c: Dictionary,id: String,value: String,party: Array = [],npc_led: bool=false) -> bool:
	return DialogueModule.send_message(c, id, value, party, npc_led)

static func visible_chat(career: Dictionary, team: Array, line: String) -> bool:
	return DialogueModule.visible_chat(career, team, line)

static func maybe_special_match_message(c: Dictionary,result: Dictionary,impression: Dictionary,rng: RandomNumberGenerator) -> Dictionary:
	return DialogueModule.maybe_special_match_message(c, result, impression, rng)

static func maybe_opponent_reaction(c: Dictionary,result: Dictionary,impression: Dictionary,rng: RandomNumberGenerator) -> Dictionary:
	return DialogueModule.maybe_opponent_reaction(c, result, impression, rng)

static func conflict_duel(c: Dictionary,id: String,round_no: int,willing: bool) -> Dictionary:
	return DialogueModule.conflict_duel(c, id, round_no, willing)

static func close_duel_offer(c: Dictionary,id: String,outcome: String) -> void:
	DialogueModule.close_duel_offer(c, id, outcome)

static func duel_offer_reason(c: Dictionary,id: String) -> String:
	return DialogueModule.duel_offer_reason(c, id)

static func decline_duel_offer(c: Dictionary,id: String) -> bool:
	return DialogueModule.decline_duel_offer(c, id)

static func maybe_invite(career: Dictionary, id: String, won: bool, rng: RandomNumberGenerator, rival: bool = false) -> void:
	Invites.maybe_invite(career, id, won, rng, rival)

static func process_reciprocal_invite(c: Dictionary,party: Array = []) -> bool:
	return Invites.process_reciprocal_invite(c, party)

static func consume_invite(career: Dictionary, id: String, accept: bool, room_available: bool) -> bool:
	return Invites.consume_invite(career, id, accept, room_available)

static func can_rate(career: Dictionary, id: String) -> bool:
	return Invites.can_rate(career, id)

static func rate_teammate(career: Dictionary, id: String, positive: bool) -> bool:
	return Invites.rate_teammate(career, id, positive)

static func community_rank(points: int) -> String:
	return Invites.community_rank(points)

static func record_dm_encounters(c: Dictionary,encounters: Dictionary) -> void:
	Invites.record_dm_encounters(c, encounters)

static func process_dm_offer(c: Dictionary) -> void:
	Invites.process_dm_offer(c)
