extends RefCounted

## Offline mesh survey. Each 20 cm column has two independent walking
## surfaces, a clearance radius per surface and 55 bits of occlusion.
## A route on Short can pass directly over another heading out of CT.
const SIZE := 512
const AREA := SIZE * SIZE
const SCALE := 5.0
const EDGE := SIZE / 2
const MISSING := -9.99
var positions := PackedVector2Array()
var levels := PackedFloat32Array()
var drops := {}
var edges: Array
var labels: Array
var floors: PackedByteArray
var space: PackedByteArray
var blocking: PackedInt64Array
var mesh_path: String

func _init(slug: String) -> void:
	mesh_path = "res://assets/dm/%s.glb" % slug
	var data := load("res://assets/dm/%s.tres" % slug)
	floors = _read(data, "heights", AREA * 4)
	space = _read(data, "room", AREA * 2)
	blocking = _read(data, "solid", AREA * 8).to_int64_array()
	labels = data.get_meta("labels")
	edges = data.get_meta("edges")
	for pair: Array in data.get_meta("drops"):
		drops[int(pair[0])] = Vector2(int(pair[1]),pair[2])
	for p: Array in data.get_meta("points"):
		positions.append((Vector2(p[0],p[1]) - Vector2.ONE * (EDGE - 0.5)) / SCALE)
		levels.append(float(p[2]) * 0.01)

func _read(data: Resource, key: String, size: int) -> PackedByteArray:
	var payload := Marshalls.base64_to_raw(data.get_meta(key))
	return payload.decompress(size,FileAccess.COMPRESSION_DEFLATE)

func index(p: Vector2) -> int:
	var x := floori(p.x * SCALE) + EDGE
	var z := floori(p.y * SCALE) + EDGE
	if x < 0 or x >= SIZE or z < 0 or z >= SIZE: return -1
	return (z * SIZE + x) * 2

func layer(p: Vector2, height: float) -> int:
	var i := index(p)
	if i < 0: return -1
	var a := floors.decode_s16(i*2)
	var b := floors.decode_s16(i*2+2)
	if b != -999 and (a == -999 or absf(height*100-b) < absf(height*100-a)): return i+1
	return i if a != -999 else -1

func elevation(p: Vector2, height := 0.0) -> float:
	var i := layer(p,height)
	return floors.decode_s16(i*2)*0.01 if i>=0 else MISSING

func room(p: Vector2, height: float) -> float:
	var i := layer(p,height)
	return space[i]*0.01 if i>=0 else 0.0

# Validate the swept foot segment, including the centre of a long tick.
# Adjacent stair treads are legal. Crossing a parapet or changing decks is not.
func step(a: Vector2, b: Vector2, height: float) -> float:
	var count := maxi(1,ceili(a.distance_to(b)*7.5))
	for k in range(1,count+1):
		var i := layer(a.lerp(b,float(k)/count),height)
		if i < 0 or space[i]<30: return MISSING
		var next := floors.decode_s16(i*2)*0.01
		if absf(next-height) > 0.265: return MISSING
		height = next
	return height

func label(p: Vector2,height: float) -> String:
	var best := INF
	var closest := 0
	for i in labels.size():
		var d := p.distance_squared_to(positions[i])+pow((height-levels[i])*1.9,2)
		if d < best:
			best = d
			closest = i
	return labels[closest]

# Traverse all crossed columns, including thin walls and intermediate
# heights on an inclined ray. No PhysicsServer or active viewport required.
func trace(a: Vector3,b: Vector3) -> float:
	var start := a*SCALE + Vector3(EDGE,10,EDGE)
	var d := (b-a)*SCALE
	var x := floori(start.x)
	var z := floori(start.z)
	var sx := 1 if d.x>0 else -1
	var sz := 1 if d.z>0 else -1
	var dx := 1.0/absf(d.x) if absf(d.x)>0.00001 else INF
	var dz := 1.0/absf(d.z) if absf(d.z)>0.00001 else INF
	var tx := absf(x+(1 if sx>0 else 0)-start.x)*dx if dx<INF else INF
	var tz := absf(z+(1 if sz>0 else 0)-start.z)*dz if dz<INF else INF
	var t := 0.0
	while t < 1.0:
		if x<0 or x>=SIZE or z<0 or z>=SIZE: return t
		var end := minf(1.0,minf(tx,tz))
		var column := blocking[z*SIZE+x]
		if column:
			var h := floori(start.y+t*d.y)
			var k := floori(start.y+end*d.y)
			var low := maxi(0,mini(h,k))
			var high := mini(54,maxi(h,k))
			if high>=low and ((column >> low) & ((1 << (high-low+1))-1)) != 0: return t
		if tx<=tz:
			tx += dx
			x += sx
		else:
			tz += dz
			z += sz
		t = end
	return 1.0

func sight(a: Vector2, h: float, b: Vector2, k: float) -> bool:
	return trace(Vector3(a.x,h+1.48,a.y),Vector3(b.x,k+1.48,b.y)) >= 0.999
