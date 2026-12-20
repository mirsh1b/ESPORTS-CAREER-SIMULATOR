extends RefCounted
## Precompute only deterministic rolls, never eligibility, queue membership
## or a decision. Inputs are copied IDs, not career or SceneTree references.
const Activity = preload("res://scripts/npc_activity.gd")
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
	if _thread.start(_build.bind(first,hour+2,ids.duplicate()),Thread.PRIORITY_LOW)==OK:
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

static func _build(first: int, end: int, ids: Array) -> Dictionary:
	var result: Dictionary={}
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
		for id in ids:
			var prefix:="%s/%d/"%[id,day]
			aim[id]=Activity.life_roll({},day,salt,60,prefix)
			var interested:=Activity.personal_roll({"id":id},"ladder-interest",100)<65
			for quarter in 4:
				ranked[quarter][id]=Activity.life_roll({},day,salts[quarter],10000,prefix)
				# 100 is outside the [0,99] roll range. Never cache eligibility.
				monthly[quarter][id]=Activity.life_roll({},day,ladder_salts[quarter],100,prefix) if interested else 100
		result[absolute]={"aim":aim,"ranked":ranked,"monthly":monthly}
	return result
