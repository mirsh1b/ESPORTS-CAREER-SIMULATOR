extends "res://scripts/faceit_world/common.gd"

const Background = preload("res://scripts/faceit_world/background.gd")
const Friends = preload("res://scripts/faceit_world/friends.gd")
const Live = preload("res://scripts/faceit_world/live.gd")
const Matchmaking = preload("res://scripts/faceit_world/matchmaking.gd")
const Migrations = preload("res://scripts/faceit_world/migrations.gd")
const Parties = preload("res://scripts/faceit_world/parties.gd")
const Population = preload("res://scripts/faceit_world/population.gd")
const Results = preload("res://scripts/faceit_world/results.gd")

static func population_slot(row: Dictionary) -> int:
	return Population.population_slot(row)

static func roster_complete(players: Array, career: Dictionary = {}) -> bool:
	return Population.roster_complete(players, career)

static func ensure_world(career: Dictionary, progress: Callable = Callable(), generate_legacy_history: bool = true) -> void:
	Population.ensure_world(career, progress, generate_legacy_history)

static func _migrate_dota_metadata(c: Dictionary) -> void:
	Migrations._migrate_dota_metadata(c)

static func _repair_initial_roles(c: Dictionary) -> void:
	Migrations._repair_initial_roles(c)

static func _migrate_reference_ages(c: Dictionary) -> void:
	Migrations._migrate_reference_ages(c)

static func _streamer(c: Dictionary, slot: int, recovery: Dictionary = {}) -> Dictionary:
	return Migrations._streamer(c, slot, recovery)

static func _rebalance_existing(c: Dictionary) -> void:
	Migrations._rebalance_existing(c)

static func explicit_ranked_owners(groups: Array) -> Dictionary:
	return Matchmaking.explicit_ranked_owners(groups)

static func ranked_paid_pairs(career: Dictionary,candidates: Array,duo_loans: Array,now: int,explicit_owners: Dictionary = {}) -> Array:
	return Matchmaking.ranked_paid_pairs(career, candidates, duo_loans, now, explicit_owners)

static func ranked_anchors(career: Dictionary, candidates: Array, duo_loans: Array, now: int, explicit_groups: Array = [], entry_view: Variant = null) -> Array:
	return Matchmaking.ranked_anchors(career, candidates, duo_loans, now, explicit_groups, entry_view)

static func ranked_candidate_pool(career: Dictionary, candidates: Array, duo_loans: Array, fixed: Array, center: float, radius: int, now: int, compatible_paid: Array=[], explicit_groups: Array=[], entry_view: Variant=null, minimum_slots: int=0) -> Array:
	return Matchmaking.ranked_candidate_pool(career, candidates, duo_loans, fixed, center, radius, now, compatible_paid, explicit_groups, entry_view, minimum_slots)

static func assemble_ranked(career: Dictionary, fixed: Array, pool: Array, picked: Array, candidates: Array, day: int, minute: int, rng: RandomNumberGenerator, wide: bool, queued_only: bool, paid_groups: Array=[], explicit_groups: Array=[], entry_view: Variant=null) -> Dictionary:
	return Matchmaking.assemble_ranked(career, fixed, pool, picked, candidates, day, minute, rng, wide, queued_only, paid_groups, explicit_groups, entry_view)

static func make_lobby(career: Dictionary, party: Array, map_name: String, seed_value: int = -1, search_range: int = -1, queued_only: bool = false, extra_excluded: Array = [], diagnostics: Variant = null) -> Dictionary:
	return Matchmaking.make_lobby(career, party, map_name, seed_value, search_range, queued_only, extra_excluded, diagnostics)

static func open_npc_parties(career: Dictionary) -> Array:
	return Parties.open_npc_parties(career)

static func registered_ranked_group(career: Dictionary, day: int, minute: int, by_id: Dictionary, busy: Dictionary) -> Array:
	return Parties.registered_ranked_group(career, day, minute, by_id, busy)

static func ranked_blocked(career: Dictionary, person: Dictionary) -> bool:
	return Parties.ranked_blocked(career, person)

static func ranked_pack_registered(career: Dictionary, fixed: Array, pool: Array, picked: Array, paid_groups: Array, explicit_groups: Array, entries: Dictionary, now: int, rng: RandomNumberGenerator, wide: bool) -> Dictionary:
	return Parties.ranked_pack_registered(career, fixed, pool, picked, paid_groups, explicit_groups, entries, now, rng, wide)

static func ranked_assemble_viable(career: Dictionary, fixed: Array, pool: Array, picked: Array, paid_groups: Array, explicit_groups: Array, entries: Dictionary, day: int, minute: int, rng: RandomNumberGenerator, wide: bool) -> Dictionary:
	return Parties.ranked_assemble_viable(career, fixed, pool, picked, paid_groups, explicit_groups, entries, day, minute, rng, wide)

static func ranked_attempt(career: Dictionary, search: Dictionary, candidates: Array, duo_loans: Array, rare: Array, day: int, minute: int, rng: RandomNumberGenerator, explicit_groups: Array = [], entry_view: Variant = null, allow_rare: bool = true, diagnostics: Dictionary = {}, live_band: LiveBand.AnchorIndex = null) -> Dictionary:
	return Parties.ranked_attempt(career, search, candidates, duo_loans, rare, day, minute, rng, explicit_groups, entry_view, allow_rare, diagnostics, live_band)

static func dispatched_player_lobby(career: Dictionary, assembled: Dictionary, day: int, now: int) -> Dictionary:
	return Parties.dispatched_player_lobby(career, assembled, day, now)

static func search_shared(career: Dictionary, _party: Array, map_name: String, _seed_value: int, _radius: int, _extra_excluded: Array = [], diagnostics: Variant = null) -> Dictionary:
	return Parties.search_shared(career, _party, map_name, _seed_value, _radius, _extra_excluded, diagnostics)

static func claim_shared(career: Dictionary, lobby: Dictionary) -> void:
	Parties.claim_shared(career, lobby)

static func npc_party(career: Dictionary, id: String) -> Array:
	return Friends.npc_party(career, id)

static func current_team_friend_ids(c: Dictionary, id: String) -> Array:
	return Friends.current_team_friend_ids(c, id)

static func team_friend_ids(c: Dictionary, id: String) -> Array:
	return Friends.team_friend_ids(c, id)

static func npc_friends(career: Dictionary, id: String) -> Array:
	return Friends.npc_friends(career, id)

static func public_npc_friends(c: Dictionary,id: String) -> Array:
	return Friends.public_npc_friends(c, id)

static func match_stats(lobby: Dictionary, result: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	return Results.match_stats(lobby, result, rng)

static func ranked_result_matches_lobby(lobby: Dictionary,result: Dictionary) -> bool:
	return Results.ranked_result_matches_lobby(lobby, result)

static func apply_match(career: Dictionary, lobby: Dictionary, result: Dictionary, simulate_background: bool = true) -> bool:
	return Results.apply_match(career, lobby, result, simulate_background)

static func advance_world(career: Dictionary, excluded: Array = [], target_day: int = -1, tree: SceneTree = null, clock_driven: bool = false, profile: Dictionary = {}) -> void:
	await Background.advance_world(career, excluded, target_day, tree, clock_driven, profile)

static func _background_day(career: Dictionary, excluded: Array, day: int, tree: SceneTree = null) -> void:
	await Background._background_day(career, excluded, day, tree)

static func rematch(career: Dictionary, previous: Dictionary, respect_schedule: bool = false) -> Dictionary:
	return Live.rematch(career, previous, respect_schedule)

static func _finish_live_player(person: Dictionary,row: Dictionary,day: int,won: bool,rounds: int,progress: PackedFloat64Array=PackedFloat64Array(),offset: int=-1) -> void:
	Live._finish_live_player(person, row, day, won, rounds, progress, offset)

static func settle_live(career: Dictionary, result: Dictionary, end_day: int = -1, end_minute: int = -1, roster_index: Dictionary = {},started_at: int=Activity.LifeTime.NONE,metrics: Dictionary={}) -> bool:
	return Live.settle_live(career, result, end_day, end_minute, roster_index, started_at, metrics)
