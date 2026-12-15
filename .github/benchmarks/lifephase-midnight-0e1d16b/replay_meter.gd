extends RefCounted
# Test-only observer. No writes to the career, RNG or simulation pipeline.
static var enabled := false
static var sums: Dictionary={}
static var life_detail: Dictionary={}

static func start() -> Array[int]:
	if not enabled: return []
	return [Time.get_ticks_usec(),Engine.get_process_frames()]

static func finish(key: String,t: Array[int]) -> void:
	if t.is_empty(): return
	var now := Time.get_ticks_usec()
	var frames := Engine.get_process_frames()
	var a: Array=sums.get(key,[0,0,0,0])
	a[0]=int(a[0])+now-t[0]
	a[1]=int(a[1])+frames-t[1]
	a[2]=int(a[2])+1
	a[3]=maxi(int(a[3]),now-t[0])
	sums[key]=a

static func split(key: String,t: Array[int]) -> Array[int]:
	finish(key,t)
	return start()

