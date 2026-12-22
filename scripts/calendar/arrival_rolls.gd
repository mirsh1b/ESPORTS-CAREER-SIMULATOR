extends RefCounted
## Precompute only deterministic rolls, never eligibility, queue membership
## or a decision. Inputs are copied IDs, not career or SceneTree references.
const SimBatch=preload("res://scripts/simulation_batches.gd")
const Activity = preload("res://scripts/npc_activity.gd")
# The consumer checks this interval before accepting a prepared index.
const AIM_POLL_MINUTES:=3
var _thread := Thread.new()
var _requested := -1
var _ready: Dictionary = {}

func request(day: int, minute: int, ids: Array) -> void:
	if ids.is_empty() or OS.get_processor_count()<2: return
	if _thread.is_started():
		if _thread.is_alive(): return
		_collect()
	var hour: int=(day-1)*24+minute/60
	if _requested==hour: return
	# Keep the previous look-ahead usable while the next block is computed.
	var first:=hour+1 if _ready.has(hour) else hour
	if _thread.start(_build.bind(first,hour+2,ids.duplicate(),true,SimBatch.world),Thread.PRIORITY_LOW)==OK:
		_requested=hour

func _collect() -> void:
	var result: Variant=_thread.wait_to_finish()
	if result is Dictionary:
		if _ready.has(_requested) and not result.has(_requested):
			result[_requested]=_ready[_requested]
		_ready=result

func at(day: int, minute: int) -> Dictionary:
	if _thread.is_started() and not _thread.is_alive(): _collect()
	return _ready.get((day-1)*24+minute/60,{})

func close() -> void:
	if _thread.is_started(): _thread.wait_to_finish()
	_ready={}
	_requested=-1

# The optional core returns exactly nine rolls per owner. Older payloads
# reject opcode 8 with an empty array, keeping the script implementation.
static func _native_hour(day: int,hour: int,ids: Array) -> PackedFloat64Array:
	if ids.is_empty() or ids.size()>65536 or not ClassDB.class_exists(&"NRNativeCoreV1") or not ClassDB.class_has_method(&"NRNativeCoreV1",&"compute"):
		return PackedFloat64Array()
	var input:=PackedFloat64Array([day,hour])
	input.resize(ids.size()+2)
	for i in ids.size(): input[i+2]=str(ids[i]).hash()
	var values: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",8,input)
	if values is PackedFloat64Array and values.size()==ids.size()*9: return values
	return PackedFloat64Array()

static func _build(first: int, end: int, ids: Array,allow_native: bool=true,include_dm: bool=false) -> Dictionary:
	var result: Dictionary={}
	var by_id: Dictionary={}
	for absolute in range(first,end):
		var day:=absolute/24+1
		var hour:=absolute%24
		var aim: Dictionary={}
		var ranked: Array=[{},{},{},{}]
		var monthly: Array=[{},{},{},{}]
		var ladder_salts: Array[String]=[]
		var salt:="aim-minute/%d"%hour
		var salts: Array[String]=[]
		for quarter in 4:
			salts.append("ranked-arrival/%d"%(hour*4+quarter))
			ladder_salts.append("monthly-ladder/%d"%(hour*4+quarter))
		var native:=_native_hour(day,hour,ids) if allow_native else PackedFloat64Array()
		# Retain the native nine-value block. A single ID index can serve
		# both hours even if the live roster changes between polls.
		var compact:=include_dm and not native.is_empty()
		if compact and by_id.is_empty():
			for slot in ids.size(): by_id[ids[slot]]=slot
		var due: Dictionary={}
		for slot in ids.size():
			var id: String=ids[slot]
			if not native.is_empty():
				var base:=slot*9
				aim[id]=int(native[base])
				if compact: continue
				for quarter in 4:
					ranked[quarter][id]=int(native[base+1+quarter])
					monthly[quarter][id]=int(native[base+5+quarter])
				continue
			var prefix:="%s/%d/"%[id,day]
			aim[id]=Activity.life_roll({},day,salt,60,prefix)
			var interested:=Activity.personal_roll({"id":id},"ladder-interest",100)<65
			for quarter in 4:
				ranked[quarter][id]=Activity.life_roll({},day,salts[quarter],10000,prefix)
				# 100 is outside the [0,99] roll range. Never cache eligibility.
				monthly[quarter][id]=Activity.life_roll({},day,ladder_salts[quarter],100,prefix) if interested else 100
		# Ordered slots are only usable with this exact roster. A roll of
		# 58 or 59 belongs to the next hour's first three-minute poll.
		for slot in ids.size():
			var roll:=int(aim[ids[slot]])
			var poll:=roll+posmod(-roll,AIM_POLL_MINUTES)
			if not due.has(poll): due[poll]=[]
			due[poll].append(slot)
		result[absolute]={"aim":aim,"ranked":ranked,"monthly":monthly,"due":due,"ids":ids,"poll_minutes":AIM_POLL_MINUTES}
		# Only immutable ID draws are prepared. The active roster and
		# reservations are checked at the actual admission minute.
		if compact:
			result[absolute]["ranked"]=[]
			result[absolute]["monthly"]=[]
			result[absolute]["by_id"]=by_id
			result[absolute]["values"]=native
			var dm: Array=[]
			var hourly:=SimBatch.run(ids,[SimBatch.DM_HOUR,day,absolute*4])
			if hourly.size()==ids.size()*4:
				for quarter in 4:
					dm.append(hourly.slice(quarter*ids.size(),(quarter+1)*ids.size()))
			else:
				# Older native payloads still support individual periods.
				var slots:=range(ids.size())
				for quarter in 4:
					dm.append(SimBatch.run(ids,[SimBatch.DRAWS,slots,day,absolute*4+quarter]))
			result[absolute]["dm"]=dm
	return result
