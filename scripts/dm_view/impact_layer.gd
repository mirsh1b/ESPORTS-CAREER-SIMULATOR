extends Control
## Career DM only. The presentation owns these anchors; no observer, timers,
## collision queries or particles run on the server or inside the practice lane.
const Impact = preload("res://scripts/aim_arena/impact.gd")
const Duel = preload("res://scripts/aim_live_duel_view.gd")
const Layout = preload("res://scripts/dm_view/layout.gd")
# Growth ends after both Impact.spread (0.103) and paving_size (0.171).
const STAMP_SETTLED := 0.32
const FADE_START := 0.705

# World height of AIM's fixed frame (aim_arena/stage.gd::_camera).
var _span := 2.0 * 8.58 * tan(deg_to_rad(17.35 * 0.5))
var _paint := Impact.new()
var _camera: Camera3D
var _plan: Layout
var _mode: int = Impact.Setting.OFF
var _budget := false
var _cursor := 0
var _has_live := false
var _has_air := false

class Burst:
	var age := -1.0
	var serial := 0
	var point := Vector3.ZERO
	var travel := Vector3.ZERO
	var paving := Transform3D.IDENTITY
	var paving_fit := 1.0
	var wall := Transform3D.IDENTITY
	var wall_fit := 0.0
	var marks: Array[Sprite3D] = []

	func clear() -> void:
		age = -1.0
		wall_fit = 0.0
		for mark in marks:
			if is_instance_valid(mark): mark.hide()

var _pool: Array[Burst] = []

func attach(arena) -> void:
	name = "DMImpactLayer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	arena.picture.clip_contents = true
	arena.picture.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_camera = arena.stage.camera
	_plan = arena.stage.crowd.plan
	for i in Impact.MAX_BURSTS: _pool.append(Burst.new())
	arena.stage.crowd.impact_frame.connect(_advance)
	arena.stage.crowd.confirmed_impact.connect(_record)
	# A paused orbit can change the projection, never the age of a burst.
	arena.hud.draw.connect(_reproject)
	visibility_changed.connect(_clear)
	_mode = Duel.effects_preference()
	if _mode == Impact.Setting.FULL: Impact.prepare()

func _clear() -> void:
	_has_live = false
	_has_air = false
	for burst in _pool: burst.clear()
	queue_redraw()

func _advance(elapsed: float, detailed: bool, rewind: bool) -> void:
	if rewind or _mode != Duel.effects_preference():
		_clear()
		_mode = Duel.effects_preference()
	if _mode == Impact.Setting.OFF: return
	_budget = not detailed or get_screen_transform().get_scale().x < 1.0
	# Keep the original sample of the projection budget even if the
	# first contact arrives later in this same presentation pass.
	if not _has_live: return
	_has_live = false
	_has_air = false
	var lifetime := Impact.FLASH_TIME if _mode == Impact.Setting.REDUCED else Impact.Playback.DURATION
	for burst in _pool:
		if burst.age < 0.0: continue
		var previous := burst.age
		burst.age += elapsed
		if previous < Impact.AIR_TIME: queue_redraw()
		if burst.age >= lifetime:
			burst.clear()
			continue
		# Match the old traversal and the old airborne redraw predicates,
		# including unusual age input. Decals still update below on this pass.
		if not (burst.age<0.0):
			_has_live = true
			if burst.age>=0.0 and burst.age<Impact.AIR_TIME: _has_air = true
		if _mode == Impact.Setting.FULL:
			# Only skip repeated samples inside the flat part of all four curves.
			# The first frame crossing either boundary (even at x4) still updates.
			if previous >= STAMP_SETTLED and previous <= burst.age and burst.age <= FADE_START and not burst.marks.is_empty():
				continue
			_update_marks(burst)

func _record(serial: int, source: Vector3, point: Vector3, feet: Vector3) -> void:
	if _mode == Impact.Setting.OFF or not is_visible_in_tree(): return
	var burst := _pool[_cursor]
	_cursor = (_cursor+1)%Impact.MAX_BURSTS
	burst.clear()
	burst.age = 0.0
	_has_live = true
	_has_air = true
	burst.serial = serial
	burst.point = point
	burst.travel = source.direction_to(point)
	if _mode == Impact.Setting.FULL:
		_place_marks(burst,feet)
	queue_redraw()

func _reproject() -> void:
	if _has_air: queue_redraw()

func _draw() -> void:
	if _mode == Impact.Setting.OFF or not is_instance_valid(_camera) or size.y < 2: return
	var basis := _camera.global_basis
	var eye := _camera.global_position
	var rendered := 0
	for i in Impact.MAX_BURSTS:
		var burst := _pool[posmod(_cursor-1-i,Impact.MAX_BURSTS)]
		if burst.age < 0.0 or burst.age >= Impact.AIR_TIME: continue
		if not _camera.is_position_in_frustum(burst.point) or not _plan.accent_clear(eye,burst.point): continue
		var depth := (eye-burst.point).dot(basis.z)
		var h := minf(size.y,0.5*size.y*_span/(depth*tan(deg_to_rad(_camera.fov*0.5))))
		var centre := _camera.unproject_position(burst.point)*size/_camera.get_viewport().get_visible_rect().size
		if _mode == Impact.Setting.REDUCED:
			Impact.draw_flash(self,centre,h,burst.age)
			return
		var axis := Vector2(burst.travel.dot(basis.x),-burst.travel.dot(basis.y))
		_paint.draw_spray(self,centre,h,burst.age,axis,burst.serial,_budget,burst.travel.dot(basis.z))
		rendered += 1
		if rendered == 2: return # Same two foreground fans as AIM.

# The actual ground and nearby wall receive depth-tested copies of the AIM
# stencils. Never paste the duel's fixed screen-space backdrop over the DM HUD.
func _place_marks(burst: Burst, feet: Vector3) -> void:
	var normal := Vector3.UP
	if _plan.has_method(&"floor_normal"):
		normal = _plan.call(&"floor_normal",Layout.ground(feet))
	var along := burst.travel.slide(normal).normalized()
	if along.is_zero_approx(): along = Vector3.RIGHT.slide(normal).normalized()
	burst.paving = Transform3D(Basis(along,normal.cross(along),normal),feet+normal*0.011)
	# Keep the stencil on this side of a nearby wall or low box. A ramp
	# landing can break the tangent plane, so shorten the stain at that seam.
	var base_xz := Layout.ground(feet)
	var radius := Impact.paving_size(_span,1.0,1.0,0.2).x*0.5
	burst.paving_fit = 1.0
	for side: int in [-1,1]:
		var edge := feet+along*radius*side
		var fit := _plan.fraction(base_xz,Layout.ground(edge),true)
		if _plan.has_method(&"elevation"):
			for step in 3:
				var p := feet.lerp(edge,fit)
				if absf(float(_plan.call(&"elevation",Layout.ground(p)))-p.y) < 0.012: break
				fit *= 0.5
		burst.paving_fit = minf(burst.paving_fit,fit)
	var origin := Layout.ground(burst.point)
	var reach := Layout.ground(burst.travel)*(_span*Impact.WALL_SIZE.x)
	var fraction := _plan.fraction(origin,origin+reach,burst.point.y-feet.y<1.02)
	if fraction >= 0.999: return
	var wall_point := burst.point + burst.travel*(_span*Impact.WALL_SIZE.x*fraction)
	var anchor := Layout.ground(wall_point)
	for face: Dictionary in _plan.walls:
		var inward: Vector2 = face.inward
		var a: Vector2 = face.a
		var b: Vector2 = face.b
		if inward.dot(reach) >= 0.0 or absf((anchor-a).dot(inward)) > 0.002: continue
		var distance := (anchor-a).dot(a.direction_to(b))
		var margin := minf(distance,a.distance_to(b)-distance)
		if margin <= 0.0: continue
		var base := feet.y
		if _plan.has_method(&"elevation"): base = float(_plan.call(&"elevation",anchor))
		var room := Vector2(margin,wall_point.y-base)*2.0/(Impact.WALL_SIZE*_span)
		burst.wall_fit = clampf(minf(room.x,room.y),0.0,1.0)
		var front := Layout.lift(inward)
		burst.wall = Transform3D(Basis(Vector3.UP.cross(front),Vector3.UP,front),wall_point+front*0.012)
		return

func _update_marks(burst: Burst) -> void:
	var age := burst.age
	var volume := Impact.spread(burst.serial,age)
	if volume < 0.01: return
	if burst.marks.is_empty():
		for i in 4:
			var mark := Sprite3D.new()
			mark.texture = Impact.stencil(i<2)
			mark.pixel_size = 1.0/mark.texture.get_width()
			mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mark.double_sided = false
			mark.hide()
			_camera.get_viewport().add_child(mark)
			burst.marks.append(mark)
	var alpha := (1.0-0.19*smoothstep(FADE_START,Impact.Playback.DURATION,age))*(1.0-smoothstep(0.762,Impact.Playback.DURATION,age))
	var layer := smoothstep(0.17,STAMP_SETTLED,age)
	var paving := burst.paving
	var ground_size := Impact.paving_size(_span*burst.paving_fit,layer,volume,age)
	if ground_size.x > 0.001:
		_mark(burst.marks[0],paving,ground_size,Color(Impact.DARK,alpha))
		paving.origin += paving.basis.x*(_span*0.087*burst.paving_fit)+paving.basis.z*0.002
		_mark(burst.marks[1],paving,ground_size*0.64,Color(Impact.RED,0.95*alpha))
	if burst.wall_fit <= 0.0: return
	var wall := burst.wall
	var wall_size := Impact.WALL_SIZE*_span*volume*burst.wall_fit
	_mark(burst.marks[2],wall,wall_size,Color(Impact.RED,0.961*alpha))
	if layer > 0.0:
		var side := signf(burst.travel.dot(wall.basis.x))
		wall.origin += (wall.basis.x*(-side*0.081)+Vector3.DOWN*0.028)*_span*burst.wall_fit+wall.basis.z*0.002
		_mark(burst.marks[3],wall,wall_size*0.68,Color(Impact.DARK,0.59*layer*alpha))

func _mark(mark: Sprite3D, plane: Transform3D, extent: Vector2, tone: Color) -> void:
	var axes := Basis(plane.basis.x*extent.x,plane.basis.y*extent.y,plane.basis.z)
	mark.transform = Transform3D(axes,plane.origin)
	mark.modulate = tone
	mark.show()
