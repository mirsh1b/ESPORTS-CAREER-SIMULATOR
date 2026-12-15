extends RefCounted

# A single private minute. No main controller, account, career, real NPCs,
# calendar, persistence hooks or completion callback enter this object.
const DM = preload("res://scripts/cybershoke.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Minute = preload("res://scripts/dm_view/minute.gd")
const Route = preload("res://scripts/dm_view/cadence.gd")
const Ledger = preload("res://scripts/dm_view/ledger.gd")
const Network = preload("res://scripts/dm_view/network.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")
const STAMP := 720
const SIZES := [5,10,20]
const MAX_OVR := Attributes.MAX_OVR

var active: Dictionary = {}
var rows: Array = []
var _hero: Dictionary = {}
var _minute: Minute
var _idle_state: Dictionary = {}

# The only read of the source profile. Don't use ensure() on the player's
# dictionary: even 'read' helpers can normalize attributes or append history.
static func baseline(source: Dictionary) -> Dictionary:
	if not source.get("development") is Dictionary: return {}
	var data: Dictionary = source.development
	if not data.get("attributes") is Dictionary: return {}
	var values: Dictionary = {}
	for key in DM.SKILL_KEYS:
		values[key]=data.attributes.get(key)
	values["consistency"]=data.get("consistency")
	if not valid(values): return {}
	for key in values: values[key]=float(values[key])
	return values

static func valid(values: Dictionary) -> bool:
	if values.size()!=DM.SKILL_KEYS.size()+1: return false
	for key in DM.SKILL_KEYS+["consistency"]:
		var value: Variant = values.get(key)
		if typeof(value) not in [TYPE_FLOAT,TYPE_INT]: return false
		if not is_finite(float(value)) or float(value)<0.0 or float(value)>100.0: return false
	return true

static func free_lane() -> bool:
	# The renderer and trajectory planner have one transient slot. Never
	# replace a live slot, including a manual session with its tab hidden.
	return DM._live==null and Route._street==null and Route._active.is_empty() and (Ledger._receiver==null or Ledger._receiver.get_ref()==null)

# OVR is the game's mean over ten skills, not the mean of the seven controls.
# The other four skills stay neutral unless a lobby-only target is supplied.
static func _attributes(values: Dictionary) -> Dictionary:
	var attributes := {}
	for key in Attributes.MECHANICS+Attributes.MENTAL:
		attributes[key]=float(values.get(key,50.0))
	return attributes

static func default_ovr(values: Dictionary) -> float:
	return Attributes.overall({"attributes":_attributes(values)})

static func valid_ovrs(total: int,targets: Dictionary) -> bool:
	if total not in SIZES: return false
	for seat in targets:
		if typeof(seat)!=TYPE_INT or seat<0 or seat>=total: return false
		var value: Variant=targets[seat]
		if typeof(value) not in [TYPE_FLOAT,TYPE_INT]: return false
		if not is_finite(float(value)) or float(value)<0.0 or float(value)>MAX_OVR: return false
	return true

static func _copy_stats(values: Dictionary,slot: int,target: float=-1.0) -> Dictionary:
	var mine: bool = slot<0
	var attributes := _attributes(values)
	if target>=0.0 and not is_equal_approx(Attributes.overall({"attributes":attributes}),target):
		# Interpolate towards a common bound: the mean reaches the target,
		# specialization order is preserved and no skill can leave [0,100].
		var mean := Attributes.average(attributes,Attributes.MECHANICS+Attributes.MENTAL)
		var bound := 100.0 if target>mean else 0.0
		var weight := (target-mean)/(bound-mean)
		for key in attributes:
			attributes[key]=lerpf(float(attributes[key]),bound,weight)
	var caps: Dictionary = {}
	for key in attributes:
		caps[key]=100.0
	return {
		"id":"you" if mine else "drill_%02d"%(slot+1),
		"name":"Вы" if mine else "Копия %02d"%(slot+1),
		"population_slot":slot,"skill":50.0,"elo":-1,"preferred_role":"RIFLER",
		"development":{"attributes":attributes,"consistency":float(values.consistency),
			"playing_style":"COMPLETE","age":22,"potential":100.0,"attribute_caps":caps,
			"talent_version":Attributes.TALENT_VERSION,"talent_class":"PLAYER" if mine else "ORDINARY"},
		"condition":{"form":55.0,"confidence":50.0,"fatigue":0.0,"strain":0.0,
			"sleep_debt":0.0,"sleep_debt_minutes":0.0,"practice_rust":0.0,"trend":0.0,"steps":0}
	}

# The hint must use the exact same projection as the seat, not another OVR formula.
static func preview_aim(values: Dictionary,target: float) -> float:
	var profile := _copy_stats(values,-1,target)
	return float(profile.development.attributes.aim)

# Read the private profile that actually played, not the editor draft or a career.
func applied_stats() -> Dictionary:
	if _hero.is_empty(): return {}
	var values: Dictionary = _hero.development.attributes.duplicate()
	values["consistency"] = float(_hero.development.consistency)
	return values

func begin(trial: Dictionary,origin: Dictionary,total: int,loadout: int,targets: Dictionary={}) -> bool:
	if not active.is_empty() or not free_lane() or not valid(trial) or not valid(origin): return false
	if not valid_ovrs(total,targets) or total>DM.CAPACITY or loadout<0 or loadout>=DM.WEAPONS.size(): return false
	var item: String = DM.WEAPONS[loadout]
	_hero=_copy_stats(trial,-1,float(targets.get(0,-1.0)))
	_hero["faceit_players"]=[]
	for slot in range(-1,total-1):
		var profile: Dictionary = _hero if slot<0 else _copy_stats(origin,slot,float(targets.get(slot+1,-1.0)))
		if slot>=0: _hero.faceit_players.append(profile)
		var entry: Dictionary = DM.row(profile,item)
		entry["joined_at"]=STAMP
		entry["practice_ovr"]=Attributes.overall(profile.development)
		# Guarantee _row_profile resolves by the private population slot.
		if entry.id!=profile.id or int(entry.slot)!=slot: return false
		if slot>=0 and not is_same(_hero.faceit_players[slot],profile): return false
		rows.append(entry)
	active={"server":0,"start":STAMP,"day":1,"minutes":0,"target_minutes":1,
		"live_visit":1,"live_ticks":0,"elapsed_ticks":0,"encounters":{},
		"weapon":item,"style":"BALANCED","k":0,"d":0,"hs":0}
	# Layout is geometry only, with no mutable runtime state after construction.
	# Restore the pre-trial cache too, even when starting from a cold map.
	_idle_state={"active":Route._active,"receiver":Ledger._receiver,"layout":Network._shared}
	Route.start(active,rows,STAMP)
	_minute=Minute.new(active,0,STAMP,1)
	return true

# Advance the normal contact pipeline a fixed tick. Never call DM.join,
# live_flush, finish, regular minute settlement or any reward/stat writer.
func tick() -> bool:
	if _minute==null or DM._live!=null or not is_same(Route._active,active) or Route._street==null: return false
	if active.elapsed_ticks>=Trail.TICKS_PER_MINUTE: return false
	if _minute.inputs.is_empty():
		var scratch: Dictionary = {"servers":[{"rows":rows}],"session":active}
		var prepared: Dictionary = DM._prepare_slice_combat(_hero,0,1,STAMP+1,scratch,false,1)
		if not _minute.begin(prepared,rows,1): return false
	elif not _minute.resume(rows,1):
		return false
	active.live_ticks+=1
	active.elapsed_ticks+=1
	if int(active.live_ticks)%Trail.WINDOW!=0: return true
	if not _minute.seal(): return false
	var packet: Dictionary = _minute.packet
	if not packet.has("receipt"): return false
	DM._roll_slice_packet(packet)
	_minute.account()
	for entry in rows:
		var result: Array = packet.counts[entry.id]
		entry.k+=int(result[0])
		entry.d+=int(result[1])
		entry.hs+=int(result[2])
		if entry.id=="you":
			active.k=entry.k
			active.d=entry.d
			active.hs=entry.hs
	Route.settle(active,packet.journey)
	Ledger.publish(active,packet.receipt,rows)
	_minute.packet={}
	return true

func stop() -> void:
	if not _idle_state.is_empty() and is_same(Route._active,active):
		Route.stop(active)
		Route._active=_idle_state.active
		if Ledger._receiver==null: Ledger._receiver=_idle_state.receiver
		Network._shared=_idle_state.layout
	_idle_state.clear()
	_minute=null
	_hero={}
	rows=[]
	active={}
