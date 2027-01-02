extends RefCounted

## All consumers share one immutable floor plan per live visit. Only the
## presentation layer knows how to draw it. Coordinates are on the XZ plane.
const Maps = preload("res://scripts/dm_view/maps/catalog.gd")
const Dust = preload("res://scripts/dm_view/maps/dust2.gd")
const Mirage = preload("res://scripts/dm_view/maps/mirage.gd")
const Inferno = preload("res://scripts/dm_view/maps/inferno.gd")
const Atlas = preload("res://scripts/dm_view/maps/atlas.gd")
var atlas: Atlas
var map_id: String
var districts: Array
var zones: Array
var hubs: Array
var lanes: Array
var packs: Array
var tall: Array
var ceilings: Array
var order: Array
var interior_routes: Array
var furnishings: Dictionary
var paths: Array = []
var portals: Array = []
var passages: Array = []
var street_names: Array = []
var _street_for_floor := PackedInt32Array()
var floors := []
var walls := []
var cover := []
var high_cover := []
var _vertical := PackedVector4Array()
var _horizontal := PackedVector4Array()
var _spawn_mouths := PackedVector2Array()

# Each layout is immutable after _build. Index original shapes in their
# insertion order. Only spatially impossible shapes and back-facing walls
# are skipped. The exact nearest hit remains available via fraction().
const VISIBLE_AT := 0.999
const CELL_SIZE := 8.0
const LOCAL_REACH := 8.0
const SHORT_REACH := 4.0
const WALK_MARGIN := 1.5
# Exact repeat queries only: these are index entries, not movement settings.
const RUN_INSET := 0.57
const LEAN_INSET := 0.49
const PAD := 0.25  # Conservative, including the wall-end test's 0.0001.

class GeometryCell:
	# Index by travel sign, not normal: a +X segment can only meet -X faces.
	var plus_x := PackedVector4Array()
	var minus_x := PackedVector4Array()
	var plus_y := PackedVector4Array()
	var minus_y := PackedVector4Array()
	var low_blocks := []
	var high_blocks := []
	var areas := []
	var obstacles := []
	var run_areas := []
	var run_obstacles := []
	var lean_areas := []
	var lean_obstacles := []

	func add_vertical(v: Vector4) -> void:
		if v.w < 0.0: plus_x.append(v)
		else: minus_x.append(v)

	func add_horizontal(h: Vector4) -> void:
		if h.w < 0.0: plus_y.append(h)
		else: minus_y.append(h)

var _cells := {}
var _short_cells := {}
var _whole: GeometryCell

static func _cell_key(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL_SIZE), floori(p.y / CELL_SIZE))

func _touching(bounds: Rect2, reach: float, short_range := false) -> Array[GeometryCell]:
	var cells := _short_cells if short_range else _cells
	var padded := bounds.abs().grow(reach + PAD)
	var first := _cell_key(padded.position)
	var last := _cell_key(padded.end)
	var result: Array[GeometryCell] = []
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var key := Vector2i(x, y)
			var bucket: GeometryCell = cells.get(key)
			if bucket == null:
				bucket = GeometryCell.new()
				cells[key] = bucket
			result.append(bucket)
	return result

func _index_geometry() -> void:
	_ray_packet.clear()
	_cells.clear()
	_short_cells.clear()
	_whole = null
	# Outside the built-in axial layouts fall back to the original arrays.
	for v in _vertical:
		if not v.is_finite() or absf(v.w)!=1.0: return
	for h in _horizontal:
		if not h.is_finite() or absf(h.w)!=1.0: return
	_whole = GeometryCell.new()
	for v in _vertical:
		_whole.add_vertical(v)
		var bounds := Rect2(v.x, v.y, 0.0, v.z - v.y)
		for bucket in _touching(bounds, LOCAL_REACH):
			bucket.add_vertical(v)
		for bucket in _touching(bounds, SHORT_REACH, true):
			bucket.add_vertical(v)
	for h in _horizontal:
		_whole.add_horizontal(h)
		var bounds := Rect2(h.y, h.x, h.z - h.y, 0.0)
		for bucket in _touching(bounds, LOCAL_REACH):
			bucket.add_horizontal(h)
		for bucket in _touching(bounds, SHORT_REACH, true):
			bucket.add_horizontal(h)
	for area: Rect2 in floors:
		var run := area.grow(-RUN_INSET)
		var lean := area.grow(-LEAN_INSET)
		for bucket in _touching(area, WALK_MARGIN):
			bucket.areas.append(area)
			bucket.run_areas.append(run)
			bucket.lean_areas.append(lean)
	# Stock high cover is an ordered subsequence of cover. A matching
	# rectangle touches exactly the same cells; append its stored value
	# to the independent high array without looking up those cells twice.
	var next_high := 0
	for box: Rect2 in cover:
		var high_box: Rect2
		var shared := false
		if next_high<high_cover.size():
			high_box = high_cover[next_high]
			shared = box==high_box
			if shared: next_high += 1
		var run := box.grow(RUN_INSET)
		var lean := box.grow(LEAN_INSET)
		for bucket in _touching(box, WALK_MARGIN):
			bucket.obstacles.append(box)
			bucket.run_obstacles.append(run)
			bucket.lean_obstacles.append(lean)
		for bucket in _touching(box, LOCAL_REACH):
			bucket.low_blocks.append(box)
			if shared: bucket.high_blocks.append(high_box)
		for bucket in _touching(box, SHORT_REACH, true):
			bucket.low_blocks.append(box)
			if shared: bucket.high_blocks.append(high_box)
	# If another source provides unmatched bounds, retain the exact
	# remaining high order, including any repeated rectangles.
	for i in range(next_high,high_cover.size()):
		var box: Rect2 = high_cover[i]
		for bucket in _touching(box, LOCAL_REACH):
			bucket.high_blocks.append(box)
		for bucket in _touching(box, SHORT_REACH, true):
			bucket.high_blocks.append(box)

var _ray_packet:=PackedFloat64Array()
func ray_packet() -> PackedFloat64Array:
	if _ray_packet.is_empty():
		var packet:=PackedFloat64Array([_vertical.size(),_horizontal.size(),high_cover.size(),VISIBLE_AT])
		for walls in [_vertical,_horizontal]:
			for v: Vector4 in walls:
				packet.append_array(PackedFloat64Array([v.x,v.y,v.z,v.w]))
		for box: Rect2 in high_cover:
			packet.append_array(PackedFloat64Array([box.position.x,box.position.y,box.end.x,box.end.y]))
		_ray_packet=packet
	return _ray_packet

func _init(id: String = Maps.DUST) -> void:
	map_id = id
	if id in [Maps.MIRAGE, Maps.DUST]:
		atlas = Atlas.new(id)
		districts = atlas.labels.slice(0,9)
		order = range(9)
		for i in 9:
			hubs.append(atlas.positions[i])
		return
	match id:
		Maps.MIRAGE:
			_set_blueprint(Mirage)
			street_names = Mirage.STREETS
		Maps.INFERNO:
			_set_blueprint(Inferno)
			street_names = Inferno.STREETS
		_:
			map_id = Maps.DUST
			_set_blueprint(Dust)
			street_names = Dust.STREETS
	_build()
	_index_geometry()

func _set_blueprint(blueprint: Variant) -> void:
	districts = blueprint.DISTRICTS
	zones = blueprint.ZONES
	hubs = blueprint.HUBS
	lanes = blueprint.LANES
	packs = blueprint.PACKS
	tall = blueprint.TALL
	ceilings = blueprint.CEILINGS
	order = blueprint.ORDER
	interior_routes = blueprint.INTERIOR_ROUTES
	furnishings = blueprint.FURNISHINGS

func _build() -> void:
	floors = zones.duplicate()
	for p in hubs:
		passages.append([])
	for j in lanes.size():
		var design: Array = lanes[j]
		var line: Array = [hubs[design[0]]]
		line.append_array(design.slice(3))
		line.append(hubs[design[1]])
		for i in range(1,line.size()):
			var a: Vector2 = line[i-1]
			var b: Vector2 = line[i]
			var rect := Rect2(a,b-a).abs().grow(design[2])
			if zones[design[0]].encloses(rect) or zones[design[1]].encloses(rect): continue
			floors.append(rect)
			_street_for_floor.append(j)
		passages[design[0]].append(j)
		passages[design[1]].append(j)
		paths.append(line)
		var ends := []
		for end in 2:
			var route := line.duplicate()
			if end==1: route.reverse()
			var space: Rect2 = zones[design[end]]
			for k in range(1,route.size()):
				var a: Vector2 = route[k-1]
				var b: Vector2 = route[k]
				if space.has_point(b): continue
				var gap := b.clamp(space.position,space.end)
				var axis := b.direction_to(a)
				var number: int = design[end]+j
				ends.append({"gap":gap,"axis":axis,"width":design[2],"index":number})
				_jambs(gap,axis,design[2],number)
				_spawn_mouths.append(gap)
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
	if map_id == Maps.DUST:
		for door: Array in Dust.DOORS:
			for side: int in [-1,1]:
				var leaf := Dust.leaf_rect(door,side)
				cover.append(leaf)
				high_cover.append(leaf)
	for i in packs.size():
		var extent := cargo_extent(i)
		var span := Vector2(extent.x,extent.z)
		var box := Rect2(packs[i]-span*0.5,span)
		cover.append(box)
		if i in tall: high_cover.append(box)

func cargo_extent(index: int) -> Vector3:
	var design: Array = furnishings.get(index,[])
	if not design.is_empty(): return design[1]
	return Vector3(1.724,2.45 if index in tall else 1.0,1.724)

func cargo_kind(index: int) -> StringName:
	var design: Array = furnishings.get(index,[])
	return design[0] if not design.is_empty() else &""

func spawn_clear(p: Vector2, shoulder := 0.0) -> bool:
	if atlas: return atlas.room(p,elevation(p)) >= 0.64+shoulder
	# No head-on arrivals on the thresholds of real passages. Include the
	# later sideways displacement when recording a central socket.
	var reserve := 2.15+shoulder
	for mouth: Vector2 in _spawn_mouths:
		if p.distance_squared_to(mouth) < reserve*reserve: return false
	match map_id:
		Maps.MIRAGE: return Mirage.clear_start(p)
		Maps.INFERNO: return Inferno.clear_start(p)
		_: return Dust.clear_start(p)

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
	# Every edge is axial. Its two probes keep these normal coordinates
	# along the whole edge, so select possible blockers only once. Keep
	# every original split, even one from a non-blocking floor.
	var normal_axis := 0 if inward.x!=0.0 else 1
	var along_axis := 1-normal_axis
	var outside: float = (a-inward*0.015)[normal_axis]
	var inside: float = (a+inward*0.015)[normal_axis]
	var bands := PackedVector2Array()
	for i in floors.size():
		var rect: Rect2 = floors[i]
		var finish := rect.end
		var low := (rect.position-a).dot(tangent)
		var high := (finish-a).dot(tangent)
		if low>0.0 and low<spans[1]: spans.append(low)
		if high>0.0 and high<spans[1]: spans.append(high)
		if i==zone: continue
		var left: float = rect.position[normal_axis]
		var right: float = finish[normal_axis]
		# Rect2.has_point uses a half-open interval on both axes. Both
		# normal probes have the same coordinate along the edge.
		if (outside>=left and outside<right) or (i<zone and inside>=left and inside<right):
			bands.append(Vector2(rect.position[along_axis],finish[along_axis]))
	spans.sort()
	var start := -1.0
	for k in range(1,spans.size()):
		if is_equal_approx(spans[k],spans[k-1]): continue
		var p := a+tangent*(0.5*(spans[k]+spans[k-1]))
		var along: float = p[along_axis]
		var boundary := true
		for band in bands:
			if along>=band.x and along<band.y:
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
	walls.append({"a":a,"b":b,"inward":inward,"room":zone if zone<zones.size() else -1})

static func ground(pos: Vector3) -> Vector2:
	return Vector2(pos.x,pos.z)

static func lift(pos: Vector2) -> Vector3:
	return Vector3(pos.x,0,pos.y)

# Absolute positions use the rendered terrain; lift() above remains a
# projection for direction vectors and the original, level districts.
func elevation(p: Vector2) -> float:
	if atlas:
		var y := atlas.elevation(p)
		return y if y > -9.0 else 0.0
	if map_id == Maps.MIRAGE: return Mirage.grade(p)
	return Dust.grade(p) if map_id == Maps.DUST else 0.0

func surface(p: Vector2) -> Vector3:
	return Vector3(p.x,elevation(p),p.y)

func floor_normal(p: Vector2) -> Vector3:
	if atlas: return Vector3.UP
	if map_id == Maps.MIRAGE: return Mirage.normal(p)
	if map_id != Maps.DUST: return Vector3.UP
	var dx := Vector2(0.025,0)
	var dz := Vector2(0,0.025)
	return Vector3(Dust.grade(p-dx)-Dust.grade(p+dx),0.05,Dust.grade(p-dz)-Dust.grade(p+dz)).normalized()

func district(p: Vector2) -> int:
	if atlas:
		var nearest := 0
		for i in hubs.size():
			if p.distance_squared_to(hubs[i]) < p.distance_squared_to(hubs[nearest]): nearest = i
		return nearest
	for i in zones.size():
		if zones[i].has_point(p): return i
	return -1

func label(p: Vector2,height := 0.0) -> String:
	if atlas: return atlas.label(p,height)
	var zone := district(p)
	if zone >= 0: return districts[zone]
	if not street_names.is_empty():
		for i in _street_for_floor.size():
			if floors[zones.size()+i].has_point(p): return street_names[_street_for_floor[i]]
	for roof: Rect2 in ceilings:
		if roof.has_point(p): return "Переход"
	return "Переулок"

func walkable(p: Vector2, margin := 0.46) -> bool:
	if atlas: return atlas.room(p,elevation(p)) >= margin
	var local: GeometryCell
	if margin >= 0.0 and margin <= WALK_MARGIN and p.is_finite():
		local = _cells.get(_cell_key(p))
	var areas: Array = floors
	var obstacles: Array = cover
	var prepared := false
	if local != null:
		if margin==RUN_INSET:
			areas = local.run_areas
			obstacles = local.run_obstacles
			prepared = true
		elif margin==LEAN_INSET:
			areas = local.lean_areas
			obstacles = local.lean_obstacles
			prepared = true
		else:
			areas = local.areas
			obstacles = local.obstacles
	var inside := false
	for rect: Rect2 in areas:
		if (rect if prepared else rect.grow(-margin)).has_point(p):
			inside = true
			break
	if not inside: return false
	for box: Rect2 in obstacles:
		if (box if prepared else box.grow(margin)).has_point(p): return false
	return true

# In-room shortcuts already lie in a convex, inset floor. Check
# clearance along the complete segment, not only discrete waypoints.
# This is a graph-construction query; per-actor movement/LOS is unchanged.
func room_link(a: Vector2,b: Vector2,margin: float) -> bool:
	var line := b-a
	var span := line.abs()*0.5
	var boundary := Rect2(a,line).abs().grow(0.0001)
	var local: GeometryCell
	if maxf(span.x,span.y)+margin <= LOCAL_REACH:
		local = _cells.get(_cell_key(a+line*0.5))
	var blocks: Array = local.low_blocks if local != null else cover
	for rect: Rect2 in blocks:
		var padded := rect.grow(margin)
		if not padded.intersects(boundary): continue
		var enter := 0.0
		var leave := 1.0
		for axis in 2:
			if absf(line[axis])<0.00001:
				if a[axis]<padded.position[axis] or a[axis]>padded.end[axis]:
					enter = 2.0
					break
				continue
			var start := (padded.position[axis]-a[axis])/line[axis]
			var end := (padded.end[axis]-a[axis])/line[axis]
			enter = maxf(enter,minf(start,end))
			leave = minf(leave,maxf(start,end))
			if enter>leave: break
		if enter<=leave: return false
	return true

func fraction(a: Vector2,b: Vector2,low := false) -> float:
	return _clip_fraction(a,b,low,0.0)

# The running minimum never increases. Only boolean callers may stop at
# a strictly smaller value; an exact threshold hit still needs the rest.
func _clip_fraction(a: Vector2,b: Vector2,low: bool,stop_below: float) -> float:
	if atlas:
		var eye := Vector3.UP*(0.66 if low else 1.48)
		return atlas.trace(surface(a)+eye,surface(b)+eye)
	var seen := 1.0
	var line := b-a
	if line.length_squared() <= 0.00001: return seen
	# All wall segments are axial. Clip to the first boundary, even if the
	# endpoint itself is in a different walkable space behind two corners.
	# Every point on the segment is within half its per-axis extent of its
	# midpoint, also on diagonals. Both indices use the same floor-based
	# keys, inclusive end cells, ordering and padding. No sampling or range cap.
	var local: GeometryCell
	var oriented: GeometryCell
	if a.is_finite() and line.is_finite():
		var extent := maxf(absf(line.x),absf(line.y))
		if extent<=LOCAL_REACH*2.0:
			var key := _cell_key(a + line * 0.5)
			if extent<=SHORT_REACH*2.0: local = _short_cells.get(key)
			if local==null: local = _cells.get(key)
		oriented = local if local != null else _whole
	if absf(line.x)>0.00001:
		var vertical := (oriented.plus_x if line.x>0.0 else oriented.minus_x) if oriented != null else _vertical
		for v in vertical:
			if v.w*line.x>=0.0: continue
			var t := (v.x-a.x)/line.x
			if t>=0.0 and t<seen:
				var at := a.y+line.y*t
				if at>=v.y-0.0001 and at<=v.z+0.0001:
					seen = t
					if seen < stop_below: return seen
	if absf(line.y)>0.00001:
		var horizontal := (oriented.plus_y if line.y>0.0 else oriented.minus_y) if oriented != null else _horizontal
		for h in horizontal:
			if h.w*line.y>=0.0: continue
			var t := (h.x-a.y)/line.y
			if t>=0.0 and t<seen:
				var at := a.x+line.x*t
				if at>=h.y-0.0001 and at<=h.z+0.0001:
					seen = t
					if seen < stop_below: return seen
	var blocks: Array = cover if low else high_cover
	if local != null: blocks = local.low_blocks if low else local.high_blocks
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
		if not outside and hit>=0.0 and hit<seen and hit<=minf(right.x,right.y):
			seen = hit
			if seen < stop_below: return seen
	return seen

func clear(a: Vector2,b: Vector2) -> bool:
	return _clip_fraction(a,b,false,VISIBLE_AT)>=VISIBLE_AT

# A knee-height decorative cue cannot be seen through a low crate even when
# both characters have open sight above it. This never selects an encounter.
func obscured(a: Vector2,b: Vector2,low: bool) -> bool:
	return _clip_fraction(a,b,low,VISIBLE_AT)<VISIBLE_AT

func open_view(a: Vector3,b: Vector3) -> bool:
	if atlas: return atlas.sight(ground(a),a.y,ground(b),b.y)
	return clear(ground(a),ground(b))

func accent_clear(a: Vector3,b: Vector3) -> bool:
	if atlas: return atlas.trace(a,b)>=VISIBLE_AT
	var start := ground(a)
	var end := ground(b)
	var low := minf(a.y-elevation(start),b.y-elevation(end)) < 1.02
	return _clip_fraction(start,end,low,VISIBLE_AT)>=VISIBLE_AT
