extends RefCounted

# "Шёлковый квартал": original ground plan in world X/Z. Public squares and
# roofed rooms are joined by bent alleys. The same edges drive architecture,
# camera collision, path planning, occlusion and the small floor plan.
const DISTRICTS := ["Мастерская","Караванный двор","Колодец","Рынок","Галерея","Погрузка","Сад","Башня","Красильня"]
const ZONES := [
	Rect2(-46,-33,22,18),Rect2(-13,-33,22,18),Rect2(20,-29,22,19),
	Rect2(-42,-6,21,16),Rect2(-9,-7,20,17),Rect2(23,-1,22,16),
	Rect2(-38,19,23,16),Rect2(-8,18,20,17),Rect2(20,22,20,13)
]
const HUBS := [
	Vector2(-34,-22),Vector2(-2,-22),Vector2(30,-19),
	Vector2(-31,1),Vector2(1,1),Vector2(34,7),
	Vector2(-26,26),Vector2(2,26),Vector2(30,27)
]
# From, to, half width, intermediate bends. Walkable loops, not a series
# of disconnected stages. A zero-height XZ projection is enough for sight.
const LANES := [
	[0,1,2.4,Vector2(-18,-22),Vector2(-18,-27),Vector2(-2,-27)],
	[1,2,2.5,Vector2(14,-22),Vector2(14,-15),Vector2(30,-15)],
	[3,4,2.4,Vector2(-16,1),Vector2(-16,-3),Vector2(1,-3)],
	[4,5,2.8,Vector2(16,1),Vector2(16,7)],
	[6,7,2.3,Vector2(-12,26),Vector2(-12,22),Vector2(2,22)],
	[7,8,2.3,Vector2(16,26),Vector2(16,29),Vector2(30,29)],
	[0,3,2.7,Vector2(-34,-11),Vector2(-27,-11),Vector2(-27,1)],
	[1,4,2.4,Vector2(-2,-11),Vector2(5,-11),Vector2(5,1)],
	[2,5,2.4,Vector2(30,-5),Vector2(37,-5),Vector2(37,7)],
	[3,6,2.5,Vector2(-31,14),Vector2(-22,14),Vector2(-22,26)],
	[4,7,2.6,Vector2(1,14),Vector2(8,14),Vector2(8,26)],
	[5,8,2.5,Vector2(34,19),Vector2(26,19),Vector2(26,27)]
]
const PACKS := [
	Vector2(-41,-27),Vector2(-29,-29),Vector2(-40,-18),Vector2(-9,-29),Vector2(4,-18),
	Vector2(25,-24),Vector2(37,-15),Vector2(36,-22),Vector2(-38,-2),Vector2(-35,6),
	Vector2(-24,6),Vector2(-5,-5.7),Vector2(-4,6),Vector2(7,6),Vector2(27,3),
	Vector2(41,11),Vector2(29,12),Vector2(-34,23),Vector2(-31,31),Vector2(-19,30),
	Vector2(-4,31),Vector2(7,31),Vector2(-5,19.5),Vector2(22,32),Vector2(34,31)
]
const TALL := [0,2,3,5,7,8,10,12,14,15,17,19,21,23]
const CEILINGS := [
	Rect2(-46,-33,22,18),Rect2(-9,-7,20,17),
	Rect2(-36.8,-15.1,12.6,9.2),Rect2(11,-1.92,12,11.84),
	Rect2(23.42,14.95,13.16,7.12)
]
var paths: Array = []
var portals: Array = []
var passages: Array = []
var links: Array = []
var floors := []
var walls := []
var cover := []
var high_cover := []
var _vertical := PackedVector4Array()
var _horizontal := PackedVector4Array()

func _init() -> void:
	floors = ZONES.duplicate()
	for p in HUBS:
		passages.append([])
	for j in LANES.size():
		var design: Array = LANES[j]
		var line: Array = [HUBS[design[0]]]
		line.append_array(design.slice(3))
		line.append(HUBS[design[1]])
		for i in range(1,line.size()):
			var a: Vector2 = line[i-1]
			var b: Vector2 = line[i]
			var rect := Rect2(a,b-a).abs().grow(design[2])
			if ZONES[design[0]].encloses(rect) or ZONES[design[1]].encloses(rect): continue
			floors.append(rect)
		passages[design[0]].append(j)
		passages[design[1]].append(j)
		paths.append(line)
		var ends := []
		for end in 2:
			var route := line.duplicate()
			if end==1: route.reverse()
			var space: Rect2 = ZONES[design[end]]
			for k in range(1,route.size()):
				var a: Vector2 = route[k-1]
				var b: Vector2 = route[k]
				if space.has_point(b): continue
				var gap := b.clamp(space.position,space.end)
				var axis := b.direction_to(a)
				var number: int = design[end]+j
				ends.append({"gap":gap,"axis":axis,"width":design[2],"index":number})
				_jambs(gap,axis,design[2],number)
				break
		portals.append(ends)
	for i in floors.size():
		var r: Rect2 = floors[i]
		var end := r.end
		var nw := r.position
		var ne := Vector2(end.x,nw.y)
		var sw := Vector2(nw.x,end.y)
		_edge(nw,ne,Vector2.DOWN,i)
		_edge(ne,end,Vector2.LEFT,i)
		_edge(sw,end,Vector2.UP,i)
		_edge(nw,sw,Vector2.RIGHT,i)
	for i in PACKS.size():
		var box := Rect2(PACKS[i]-Vector2.ONE*0.862,Vector2.ONE*1.724)
		cover.append(box)
		if i in TALL: high_cover.append(box)

# Project only the existing eye-height masonry from Arcade.opening / Hall._arch.
# A roof is not a wall: the central aperture is deliberately empty. The two
# columns protrude 0.125 m or 0.177 m inside the original wall boundary.
func _jambs(gap: Vector2,axis: Vector2,half_width: float,index: int) -> void:
	var flank := axis.orthogonal()
	var arch := index%3!=1
	var radius := half_width-0.125
	var width := radius*0.255 if arch else 0.322
	var inset := radius+width*0.5 if arch else half_width-0.016
	var size := flank.abs()*width+axis.abs()*(0.74 if arch else 0.663)
	for sign_side: int in [-1,1]:
		var centre := gap+flank*(inset*sign_side)
		var post := Rect2(centre-size*0.5,size)
		cover.append(post)
		high_cover.append(post)

func _edge(a: Vector2,b: Vector2,inward: Vector2,zone: int) -> void:
	var spans := PackedFloat32Array([0.0,a.distance_to(b)])
	var tangent := a.direction_to(b)
	for r: Rect2 in floors:
		var low := (r.position-a).dot(tangent)
		var high := (r.end-a).dot(tangent)
		if low>0.0 and low<spans[1]: spans.append(low)
		if high>0.0 and high<spans[1]: spans.append(high)
	spans.sort()
	var start := -1.0
	for k in range(1,spans.size()):
		if is_equal_approx(spans[k],spans[k-1]): continue
		var p := a+tangent*(0.5*(spans[k]+spans[k-1]))
		var boundary := true
		for i in floors.size():
			if i==zone: continue
			var rect: Rect2 = floors[i]
			if rect.has_point(p-inward*0.015) or (i<zone and rect.has_point(p+inward*0.015)):
				boundary = false
				break
		if boundary and start<0.0: start = spans[k-1]
		if not boundary and start>=0.0:
			_wall(a+tangent*start,a+tangent*spans[k-1],inward,zone)
			start = -1.0
	if start>=0.0: _wall(a+tangent*start,b,inward,zone)

func _wall(a: Vector2,b: Vector2,inward: Vector2,zone: int) -> void:
	if a.distance_squared_to(b)<0.0001: return
	if inward.x!=0.0:
		_vertical.append(Vector4(a.x,a.y,b.y,inward.x))
	else:
		_horizontal.append(Vector4(a.y,a.x,b.x,inward.y))
	walls.append({"a":a,"b":b,"inward":inward,"room":zone if zone<ZONES.size() else -1})

static func ground(pos: Vector3) -> Vector2:
	return Vector2(pos.x,pos.z)

static func lift(pos: Vector2) -> Vector3:
	return Vector3(pos.x,0,pos.y)

static func district(p: Vector2) -> int:
	for i in ZONES.size():
		if ZONES[i].has_point(p): return i
	return -1

static func label(p: Vector2) -> String:
	var zone := district(p)
	if zone >= 0: return DISTRICTS[zone]
	for roof: Rect2 in CEILINGS:
		if roof.has_point(p): return "Переход"
	return "Переулок"

func walkable(p: Vector2, margin := 0.46) -> bool:
	var inside := false
	for rect: Rect2 in floors:
		if rect.grow(-margin).has_point(p):
			inside = true
			break
	if not inside: return false
	for box: Rect2 in cover:
		if box.grow(margin).has_point(p): return false
	return true

func fraction(a: Vector2,b: Vector2,low := false) -> float:
	var seen := 1.0
	var line := b-a
	if line.length_squared() <= 0.00001: return seen
	# All wall segments are axial. Clip to the first boundary, even if the
	# endpoint itself is in a different walkable space behind two corners.
	if absf(line.x)>0.00001:
		for v in _vertical:
			if v.w*line.x>=0.0: continue
			var t := (v.x-a.x)/line.x
			if t>=0.0 and t<seen:
				var at := a.y+line.y*t
				if at>=v.y-0.0001 and at<=v.z+0.0001: seen=t
	if absf(line.y)>0.00001:
		for h in _horizontal:
			if h.w*line.y>=0.0: continue
			var t := (h.x-a.y)/line.y
			if t>=0.0 and t<seen:
				var at := a.x+line.x*t
				if at>=h.y-0.0001 and at<=h.z+0.0001: seen=t
	var blocks: Array = cover if low else high_cover
	var coarse := Rect2(a,line).abs().grow(0.0001)
	for r: Rect2 in blocks:
		if not r.intersects(coarse): continue
		var left := Vector2(-1e8,-1e8)
		var right := Vector2(1e8,1e8)
		var outside := false
		for k in 2:
			if absf(line[k])<=0.00001:
				if a[k]<r.position[k] or a[k]>r.end[k]: outside = true
			else:
				var entry := (r.position[k]-a[k])/line[k]
				var exit := (r.end[k]-a[k])/line[k]
				left[k] = minf(entry,exit)
				right[k] = maxf(entry,exit)
		var hit := maxf(left.x,left.y)
		if not outside and hit>=0.0 and hit<seen and hit<=minf(right.x,right.y): seen = hit
	return seen

func clear(a: Vector2,b: Vector2) -> bool:
	return fraction(a,b)>=0.999

# A knee-height decorative cue cannot be seen through a low crate even when
# both characters have open sight above it. This never selects an encounter.
func accent_clear(a: Vector3,b: Vector3) -> bool:
	return fraction(ground(a),ground(b),minf(a.y,b.y)<1.02)>=0.999
