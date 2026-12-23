extends "res://scripts/cybershoke/common.gd"

const Arrivals = preload("res://scripts/cybershoke/arrivals.gd")
const Coaching = preload("res://scripts/cybershoke/coaching.gd")
const Combat = preload("res://scripts/cybershoke/combat.gd")
const HabitsModule = preload("res://scripts/cybershoke/habits.gd")
const Lobby = preload("res://scripts/cybershoke/lobby.gd")
const Records = preload("res://scripts/cybershoke/records.gd")
const Rhythm = preload("res://scripts/cybershoke/rhythm.gd")
const Roster = preload("res://scripts/cybershoke/roster.gd")
const Waves = preload("res://scripts/cybershoke/waves.gd")

const ScopePruneFrontier = Records.ScopePruneFrontier

static func power(p: Dictionary, weapon: String, style: String) -> float:
	return HabitsModule.power(p, weapon, style)

static func _personal_choice(p: Dictionary,salt: String,count: int) -> int:
	return HabitsModule._personal_choice(p, salt, count)

static func tempo(p: Dictionary,weapon: String) -> float:
	return HabitsModule.tempo(p, weapon)

static func _tempo_from_style(style: String,weapon: String) -> float:
	return HabitsModule._tempo_from_style(style, weapon)

static func hit_chance(p: float, other: float, population: int = CAPACITY) -> float:
	return HabitsModule.hit_chance(p, other, population)

static func npc_habit(p: Dictionary,day: int) -> String:
	return HabitsModule.npc_habit(p, day)

static func npc_weapon(p: Dictionary,day: int = -1,visit_start: int = -1) -> String:
	return HabitsModule.npc_weapon(p, day, visit_start)

static func npc_style(p: Dictionary, weapon: String,day: int = -1) -> String:
	return HabitsModule.npc_style(p, weapon, day)

static func npc_minutes(p: Dictionary,day: int) -> int:
	return HabitsModule.npc_minutes(p, day)

static func _dm_condition_load(form: Dictionary,minutes: int) -> void:
	HabitsModule._dm_condition_load(form, minutes)

static func _npc_load(p: Dictionary,weapon: String,style: String,day: int,minutes: int,opponents: int,loads: PackedFloat64Array=PackedFloat64Array(),start: int=-1) -> Dictionary:
	return HabitsModule._npc_load(p, weapon, style, day, minutes, opponents, loads, start)

static func _row_profile(c: Dictionary,r: Dictionary) -> Dictionary:
	return HabitsModule._row_profile(c, r)

static func _refresh_power(p: Dictionary,r: Dictionary,normalized_form: Variant = null,normalized_data: Variant=null) -> float:
	return HabitsModule._refresh_power(p, r, normalized_form, normalized_data)

static func mechanical_strength(p: Dictionary,weapon: String,style: String) -> float:
	return HabitsModule.mechanical_strength(p, weapon, style)

static func row(p: Dictionary, weapon: String, style: String = "BALANCED") -> Dictionary:
	return HabitsModule.row(p, weapon, style)

static func target_load(server: int, at: int) -> int:
	return Arrivals.target_load(server, at)

static func pro_window(c: Dictionary,p: Dictionary,day: int) -> Vector2i:
	return Arrivals.pro_window(c, p, day)

static func in_window(minute: int,window: Vector2i) -> bool:
	return Arrivals.in_window(minute, window)

static func dm_available(c: Dictionary,p: Dictionary,day: int,minute: int,busy_index: Variant = null,faceit_clear: bool = false,fixtures: Activity.FixtureView = null,known_kind: String = "",presence: Variant=null) -> bool:
	return Arrivals.dm_available(c, p, day, minute, busy_index, faceit_clear, fixtures, known_kind, presence)

static func pro_dm_chance(p: Dictionary,category: String) -> int:
	return Arrivals.pro_dm_chance(p, category)

static func camp_for(c: Dictionary,p: Dictionary,day: int) -> bool:
	return Arrivals.camp_for(c, p, day)

static func camp_target(c: Dictionary,p: Dictionary,day: int,minute: int) -> int:
	return Arrivals.camp_target(c, p, day, minute)

static func daily_dm_intent(p: Dictionary,day: int,category: String,draws: int=-1) -> bool:
	return Arrivals.daily_dm_intent(p, day, category, draws)

static func wants(c: Dictionary, p: Dictionary, day: int, minute: int, bucket: int,busy_index: Variant = null, profile: Dictionary = {}, camp_hint: int = -2, time_factor: float = -1.0, pending_sleep: Variant = null,faceit_clear: bool = false,try_prefilter: bool = false,fixtures: Activity.FixtureView = null,draws: int=-1,presence: Variant=null,arrival_packet: Variant=null,admission: int=-1) -> bool:
	return Arrivals.wants(c, p, day, minute, bucket, busy_index, profile, camp_hint, time_factor, pending_sleep, faceit_clear, try_prefilter, fixtures, draws, presence, arrival_packet, admission)

static func _can_quote_arrival_before_presence(c: Dictionary,p: Dictionary,day: int) -> bool:
	return Arrivals._can_quote_arrival_before_presence(c, p, day)

static func npc_pass(c: Dictionary,p: Dictionary,at: int) -> bool:
	return Arrivals.npc_pass(c, p, at)

static func session_duration(p: Dictionary,at: int) -> int:
	return Arrivals.session_duration(p, at)

static func _departure_bucket(c: Dictionary,p: Dictionary,at: int,busy_index: Variant = null,fixtures: Activity.FixtureView = null,faceit_clear: bool=false,presence: Variant=null) -> int:
	return Arrivals._departure_bucket(c, p, at, busy_index, fixtures, faceit_clear, presence)

static func sync(c: Dictionary, at: int, excluded: Array = [],use_busy_index: bool = true,dispatch: Variant = null) -> void:
	Roster.sync(c, at, excluded, use_busy_index, dispatch)

static func _camp_slots(c: Dictionary,day: int,dispatch: Variant) -> Array:
	return Roster._camp_slots(c, day, dispatch)

static func _camp_routes(base: Array,camps: Dictionary,slots: Dictionary) -> Array:
	return Roster._camp_routes(base, camps, slots)

static func _notify_pro(c: Dictionary,s: Dictionary,at: int) -> void:
	Roster._notify_pro(c, s, at)

static func _reindex(s: Dictionary) -> void:
	Roster._reindex(s)

static func tier(c: Dictionary) -> String:
	return Lobby.tier(c)

static func player_pro(c: Dictionary) -> bool:
	return Lobby.player_pro(c)

static func status(c: Dictionary) -> String:
	return Lobby.status(c)

static func career_status(c: Dictionary,p: Dictionary,at: int) -> String:
	return Lobby.career_status(c, p, at)

static func subscription_status(c: Dictionary,p: Dictionary,at: int) -> String:
	return Lobby.subscription_status(c, p, at)

static func display_status(c: Dictionary,p: Dictionary,at: int) -> String:
	return Lobby.display_status(c, p, at)

static func reserve_access(c: Dictionary) -> bool:
	return Lobby.reserve_access(c)

static func wallet_cents(c: Dictionary) -> int:
	return Lobby.wallet_cents(c)

static func purchase_cost(c: Dictionary,plan: String) -> int:
	return Lobby.purchase_cost(c, plan)

static func buy(c: Dictionary, plan: String) -> bool:
	return Lobby.buy(c, plan)

static func has_pro(c: Dictionary, server: int) -> bool:
	return Lobby.has_pro(c, server)

static func queue(c: Dictionary,index: int) -> bool:
	return Lobby.queue(c, index)

static func cancel_queue(c: Dictionary) -> void:
	Lobby.cancel_queue(c)

static func owns_queued_seat(c: Dictionary,index: int) -> bool:
	return Lobby.owns_queued_seat(c, index)

static func release_queued_seat(c: Dictionary,index: int) -> void:
	Lobby.release_queued_seat(c, index)

static func can_join(c: Dictionary, index: int) -> bool:
	return Lobby.can_join(c, index)

static func server_summary(c: Dictionary,index: int) -> Dictionary:
	return Lobby.server_summary(c, index)

static func _summary_at(c: Dictionary,rows: Array,now: int,reserve_limit: int = -1) -> Dictionary:
	return Lobby._summary_at(c, rows, now, reserve_limit)

static func reason(c: Dictionary) -> String:
	return Lobby.reason(c)

static func _training_reason(c: Dictionary,horizon: int) -> String:
	return Lobby._training_reason(c, horizon)

static func join(c: Dictionary, index: int, weapon: String, style: String) -> bool:
	return Lobby.join(c, index, weapon, style)

static func change_loadout(c: Dictionary, weapon: String, style: String) -> bool:
	return Lobby.change_loadout(c, weapon, style)

static func state(c: Dictionary) -> Dictionary:
	return Records.state(c)

static func record_book(s: Dictionary,arena: bool,create: bool = false) -> Dictionary:
	return Records.record_book(s, arena, create)

static func _better(a: Dictionary,b: Dictionary) -> bool:
	return Records._better(a, b)

static func _record_key(r: Dictionary) -> String:
	return Records._record_key(r)

static func _scope_prune_reference(scopes: Dictionary,keys: Array) -> Array:
	return Records._scope_prune_reference(scopes, keys)

static func _prune_records(s: Dictionary,day: int,frontier: ScopePruneFrontier=null) -> void:
	Records._prune_records(s, day, frontier)

static func _score(c: Dictionary, p: Dictionary, index: int, end: int, s: Dictionary = {},frontier: ScopePruneFrontier=null) -> void:
	Records._score(c, p, index, end, s, frontier)

static func compare_records(c: Dictionary,npc_id: String,map_name: String,weapon: String,level: int,arena: bool = false) -> Dictionary:
	return Records.compare_records(c, npc_id, map_name, weapon, level, arena)

static func _best_records(c: Dictionary,map_filter: String,weapon_filter: String,days: int,level: int,wanted: Dictionary = {},arena: bool = false) -> Dictionary:
	return Records._best_records(c, map_filter, weapon_filter, days, level, wanted, arena)

static func records(c: Dictionary,map_filter: String = "",weapon_filter: String = "",days: int = 0,level: int = 0,arena: bool = false) -> Array:
	return Records.records(c, map_filter, weapon_filter, days, level, arena)

static func rhythm_traits(p: Dictionary) -> Dictionary:
	return Rhythm.rhythm_traits(p)

static func rhythm_preview(p: Dictionary,exposure: float) -> Dictionary:
	return Rhythm.rhythm_preview(p, exposure)

static func _rhythm_step(p: Dictionary,minutes: int,end: int,combat: bool,commit: bool=true,normalized_fatigue: Variant = null,stability: float=-1.0) -> Dictionary:
	return Rhythm._rhythm_step(p, minutes, end, combat, commit, normalized_fatigue, stability)

static func _simulate(c: Dictionary,index: int,minutes: int,end: int,s: Dictionary = {}) -> void:
	Combat._simulate(c, index, minutes, end, s)

static func set_dm_route_measurement(enabled: bool) -> void:
	Combat.set_dm_route_measurement(enabled)

static func dm_route_metrics() -> Dictionary:
	return Combat.dm_route_metrics()

static func _simulate_slice(c: Dictionary,index: int,minutes: int,end: int,s: Dictionary = {},frontier: ScopePruneFrontier=null) -> void:
	Combat._simulate_slice(c, index, minutes, end, s, frontier)

static func _prepare_slice_combat(c: Dictionary,index: int,minutes: int,end: int,s: Dictionary,detached: bool=false,live_ticks: int=0,samples: Variant=null) -> Dictionary:
	return Combat._prepare_slice_combat(c, index, minutes, end, s, detached, live_ticks, samples)

static func _roll_slice_packet(packet: Dictionary,wave_context: Dictionary={}) -> void:
	Combat._roll_slice_packet(packet, wave_context)

static func _commit_slice_combat(c: Dictionary,index: int,minutes: int,end: int,s: Dictionary,prepared: Dictionary,detached: bool=false,frontier: ScopePruneFrontier=null) -> void:
	Combat._commit_slice_combat(c, index, minutes, end, s, prepared, detached, frontier)

static func _record_npc_combat(s: Dictionary,p: Dictionary,count: Array,minutes: int,day: int,sums: PackedFloat64Array=PackedFloat64Array(),start: int=-1) -> void:
	Combat._record_npc_combat(s, p, count, minutes, day, sums, start)

static func _prepare_independent_dm_wave(c: Dictionary,s: Dictionary,stop: int,flexible: bool=false,samples: Variant=null,pipeline: bool=false) -> Dictionary:
	return Waves._prepare_independent_dm_wave(c, s, stop, flexible, samples, pipeline)

static func _publish_independent_dm_wave(c: Dictionary,s: Dictionary,stop: int,wave: Dictionary) -> void:
	Waves._publish_independent_dm_wave(c, s, stop, wave)

static func advance(c: Dictionary,start: int,minutes: int,excluded: Array = [],dispatch: Variant = null) -> Array:
	return Waves.advance(c, start, minutes, excluded, dispatch)

static func advance_cooperative(c: Dictionary,start: int,minutes: int,excluded: Array,tree: SceneTree,dispatch: Variant = null) -> Array:
	return await Waves.advance_cooperative(c, start, minutes, excluded, tree, dispatch)

static func recover(c: Dictionary) -> void:
	Coaching.recover(c)

static func train_step(c: Dictionary) -> bool:
	return Coaching.train_step(c)

static func finish(c: Dictionary) -> Dictionary:
	return Coaching.finish(c)

static func opponent_analysis(c: Dictionary,period_key: String = "ALL") -> Dictionary:
	return Coaching.opponent_analysis(c, period_key)

static func opponent_analysis_months(c: Dictionary) -> Array:
	return Coaching.opponent_analysis_months(c)

static func rivalries(c: Dictionary) -> Dictionary:
	return Coaching.rivalries(c)

static func personal(c: Dictionary) -> Dictionary:
	return Coaching.personal(c)

static func _update_personal(s: Dictionary,session: Dictionary) -> void:
	Coaching._update_personal(s, session)

static func weapon_history(c: Dictionary) -> Dictionary:
	return Coaching.weapon_history(c)

static func comparison(c: Dictionary,id: String,arena: bool = false) -> Dictionary:
	return Coaching.comparison(c, id, arena)

static func start_program(c: Dictionary,report: Dictionary) -> bool:
	return Coaching.start_program(c, report)

static func review_program(c: Dictionary,report: Dictionary) -> void:
	Coaching.review_program(c, report)
