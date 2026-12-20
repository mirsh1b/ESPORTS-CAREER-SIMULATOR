extends RefCounted

# Stable simulated releases, tied to the career clock, not the real world.
# All offsets are integer half-power units. Repeated patches cannot drift
# outside the caps; even the worst combination is small relative to skill.
const GROUPS := ["weapon","map_ct","tactic"]
const KEYS := {"weapon":["PISTOL","SMG","RIFLE","AWP"],"map_ct":["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"],"tactic":["BALANCED","FAST","DEFAULT"]}
const LIMITS := {"weapon":6,"map_ct":4,"tactic":4}

static func baseline() -> Dictionary:
	return {"serial":0,"day":1,"weapon":{"PISTOL":0,"SMG":0,"RIFLE":0,"AWP":0},"map_ct":{"MIRAGE":0,"INFERNO":0,"ANCIENT":0,"NUKE":0,"ANUBIS":0},"tactic":{"BALANCED":0,"FAST":0,"DEFAULT":0}}

static func _rng(serial: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 129309713 + serial*739391
	return rng

static func release_kind(serial: int) -> String:
	if serial%12==5: return "HOTFIX"
	return "MAJOR" if serial%4==0 else "BALANCE"

static func _gap(serial: int,rng: RandomNumberGenerator) -> int:
	return rng.randi_range(5,9) if release_kind(serial)=="HOTFIX" else rng.randi_range(20,34)

static func _change(state: Dictionary,group: String,rng: RandomNumberGenerator,amount: int,changes: Array,hotfix: bool = false) -> void:
	var keys: Array = KEYS[group]
	if hotfix:
		var adjusted: Array = keys.filter(func(key): return int(state[group][key])!=0)
		if not adjusted.is_empty(): keys=adjusted
	var key: String = keys[rng.randi_range(0,keys.size()-1)]
	var before := int(state[group][key])
	var cap := int(LIMITS[group])
	var direction := 1 if rng.randi_range(0,1)==1 else -1
	if hotfix and before!=0: direction=-1 if before>0 else 1
	var after := clampi(before+direction*amount,-cap,cap)
	if after==before: after=clampi(before-direction*amount,-cap,cap)
	state[group][key]=after
	changes.append({"group":group,"key":key,"before":before,"after":after,"delta":after-before})

# A release is seeded only by its serial. Given the exact preceding world
# snapshot, advancing the suffix performs the original draws in their original
# order. An absent history sink avoids building a second archive for match lobbies.
static func _advance(state: Dictionary,day: int,history: Variant=null) -> int:
	var serial := int(state["serial"])+1
	var released := int(state["day"])
	while true:
		var rng := _rng(serial)
		var next := released+_gap(serial,rng)
		if next>day: return next
		var kind := release_kind(serial)
		var changes: Array = []
		if kind=="MAJOR":
			for group in GROUPS: _change(state,group,rng,rng.randi_range(2,3),changes)
		else:
			var group: String = GROUPS[rng.randi_range(0,GROUPS.size()-1)]
			_change(state,group,rng,1 if kind=="HOTFIX" else rng.randi_range(1,2),changes,kind=="HOTFIX")
		state["serial"]=serial
		state["day"]=next
		if history!=null: history.append({"serial":serial,"day":next,"kind":kind,"changes":changes})
		released=next
		serial+=1
	# Unreachable; GDScript requires a return outside the loop.
	return released

# Private, process-local checkpoints. A caller owns its returned dictionaries:
# imported saves, workers and different lobbies never share a mutable snapshot.
# Each checkpoint has only 12 offsets and two scalars, not a calendar history.
const SNAPSHOT_LIMIT := 4
static var _checkpoints: Array[Dictionary] = []
static var _checkpoint_lock := Mutex.new()

static func snapshot(day: int) -> Dictionary:
	if day<1: return baseline()
	# Published checkpoints never change. Borrow one under the lock, then do
	# any replay outside it (e.g. loading a much older career on a worker).
	var head: Dictionary={}
	_checkpoint_lock.lock()
	for point in _checkpoints:
		if int(point["state"]["day"])<=day and (head.is_empty() or int(point["state"]["day"])>int(head["state"]["day"])):
			head=point
	_checkpoint_lock.unlock()
	var result: Dictionary=baseline() if head.is_empty() else head["state"].duplicate(true)
	if not head.is_empty() and day<int(head["next"]): return result
	var next:=_advance(result,day)
	_checkpoint_lock.lock()
	# Two workers can legitimately compute the same cold interval at once.
	for point in _checkpoints:
		if int(point["state"]["day"])==int(result["day"]):
			_checkpoint_lock.unlock()
			return result
	if _checkpoints.size()>=SNAPSHOT_LIMIT: _checkpoints.pop_front()
	_checkpoints.append({"state":result.duplicate(true),"next":next})
	_checkpoint_lock.unlock()
	return result

static func timeline(day: int) -> Array:
	# The journal always receives the entire real list, including old patches.
	var history: Array=[]
	_advance(baseline(),day,history)
	return history

# Snapshot only combat data in lobbies, including old-version matches that
# run across midnight or are reconstructed after save/load.
static func freeze(lobby: Dictionary,day: int) -> void:
	lobby["cs_meta"]=snapshot(day)

static func resolve(lobby: Dictionary,day: int) -> Dictionary:
	var saved: Variant = lobby.get("cs_meta",null)
	if not saved is Dictionary: return snapshot(day)
	var out := baseline()
	var serial: Variant=saved.get("serial",0)
	if not (serial is int or serial is float) or not is_finite(float(serial)): return out
	out["serial"]=maxi(0,int(serial))
	if out["serial"]==0: return out
	var released: Variant=saved.get("day",1)
	if (released is int or released is float) and is_finite(float(released)):
		out["day"]=maxi(1,int(released))
	for group in GROUPS:
		var values: Variant=saved.get(group,{})
		if not values is Dictionary: continue
		for key in KEYS[group]:
			var raw: Variant=values.get(key,0)
			if (raw is int or raw is float) and is_finite(float(raw)):
				out[group][key]=clampi(int(raw),-int(LIMITS[group]),int(LIMITS[group]))
	return out

static func offset(state: Dictionary,group: String,key: String) -> float:
	return float(state.get(group,{}).get(key,0))*0.5

# Use the same tactic weights for NPCs on either team. Manual player commands
# are never overridden. No additional random draws on the baseline release.
static func pick_tactic(state: Dictionary,rng: RandomNumberGenerator) -> String:
	var keys: Array=KEYS["tactic"]
	if int(state.get("serial",0))==0: return keys[rng.randi_range(0,keys.size()-1)]
	var total:=0.0
	var weights: Array[float]=[]
	for key in keys:
		var weight:=1.0+offset(state,"tactic",str(key))*0.20
		weights.append(weight)
		total+=weight
	var draw:=rng.randf()*total
	for i in range(keys.size()):
		draw-=weights[i]
		if draw<=0.0: return keys[i]
	return keys[-1]
