extends RefCounted

# A missing or older payload always takes the reference path.
const CORE := &"NRNativeCoreV1"
const METHOD := &"simulation_batch_v1"
enum { MATCH, QUEUE, ROUTES, PARTITION, ATTENTION, ADMISSION, STEER, COLLISION }
static var available := ClassDB.class_exists(CORE) and ClassDB.class_has_method(CORE,METHOD)
static var enabled := available and OS.get_environment("NR_DISABLE_SIM_BATCHES")!="1"
static var trace := false
static var receipts := [0,0,0,0,0,0,0,0]

static func run(rows: Array, params: Array) -> PackedFloat64Array:
	var result: Variant=ClassDB.class_call_static(CORE,METHOD,rows,params)
	if not result is PackedFloat64Array: return PackedFloat64Array()
	if trace and not result.is_empty(): receipts[params[0]]+=1
	return result

static func partition(ratings: PackedFloat64Array,roles: PackedInt32Array,pairs: Array,a: int,b: int,gap: float,weight: float,rng: RandomNumberGenerator) -> PackedFloat64Array:
	var packet:=PackedFloat64Array([a,b,gap,weight])
	packet.append_array(ratings)
	for role in roles: packet.append(role)
	packet.resize(34)
	for pair: Vector2i in pairs:
		packet[24+pair.x]+=1<<pair.y
		packet[24+pair.y]+=1<<pair.x
	# Keep Godot's rejection sampling and even the one-choice calls.
	var state:=rng.state
	for trial in 36:
		for i in range(a,5):
			packet.append(rng.randi_range(0,9-b-i))
	var order:=run([packet],[PARTITION])
	if order.size()==10: return order
	rng.state=state
	return PackedFloat64Array()

static func route_span(players: Array,camp: Dictionary,blocked: Dictionary,present: Dictionary,routes: Array,first: int,last: int) -> bool:
	var result:=run(players,[ROUTES,camp,blocked,present,first,last])
	if result.is_empty() or result[0]!=last: return false
	for i in range(1,result.size()):
		var code:=int(result[i])
		if code<0:
			var row: Dictionary=players[-code-1]
			present[row.id]=row
		else:
			routes[code%3].append(code/3)
	return true
