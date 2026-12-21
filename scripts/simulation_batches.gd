extends RefCounted

# A missing or older payload always takes the reference path.
const CORE := &"NRNativeCoreV1"
const METHOD := &"simulation_batch_v1"
enum { MATCH, QUEUE, ROUTES, PARTITION, ATTENTION, ADMISSION, STEER, COLLISION, OWNERS, PREPARE, SETTLE, DRAWS, INTEREST, FACEIT_TOTALS }
static var available := ClassDB.class_exists(CORE) and ClassDB.class_has_method(CORE,METHOD)
static var enabled := available and OS.get_environment("NR_DISABLE_SIM_BATCHES")!="1"
static var world := false
static var trace := false
static var receipts := [0,0,0,0,0,0,0,0,0,0,0,0,0,0]
static var updates:=false
static var roster_calls:=0

static func roster_ids(servers: Array) -> Variant:
	if trace: roster_calls+=1
	return ClassDB.class_call_static(CORE,&"dm_roster_ids_v1",servers)

static func run(rows: Array, params: Array) -> PackedFloat64Array:
	var result: Variant=ClassDB.class_call_static(CORE,METHOD,rows,params)
	if not result is PackedFloat64Array: return PackedFloat64Array()
	if trace and OS.get_thread_caller_id()==OS.get_main_thread_id() and not result.is_empty(): receipts[params[0]]+=1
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

# Probe the actual ABI and seeded generator. An older library can still
# handle the first eight operations without enabling the world batches.
static func world_supported() -> bool:
	if not enabled or OS.get_environment("NR_DISABLE_WORLD_BATCHES")=="1": return false
	var probe:=run([{"id":"npc_0001"}],[DRAWS,[0],1,72])
	if probe.size()!=1: return false
	var rng:=RandomNumberGenerator.new()
	var bits:=int(probe[0])
	for row in [["dm-day/1",100,0,127],["dm-pro-public-day-v2/1",100,7,127],["dm-preferred-time/1",101,14,127],["dm-affinity-v3",41,21,63],["dm-arrival/72",100,27,127],["dm-arrival/72",10000,34,16383]]:
		rng.seed=("npc_0001/"+str(row[0])).hash()
		if rng.randi_range(0,row[1]-1)!=((bits>>row[2])&row[3]): return false
	return true
