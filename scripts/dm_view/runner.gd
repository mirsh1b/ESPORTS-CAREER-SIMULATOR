extends "res://scripts/dm_view/stride.gd"

const StockGeo = preload("res://scripts/aim_arena/geometry.gd")
const Gesture = preload("res://scripts/dm_view/gesture.gd")
const ActionPhrase = preload("res://scripts/dm_view/action_phrase.gd")
const Stance = preload("res://scripts/dm_view/stance.gd")
const BurstPose = preload("res://scripts/dm_view/burst_pose.gd")
const Costume = preload("res://scripts/dm_view/costume.gd")
const DYE := [0x16665bff,0x8e5032ff,0x574e60ff,0x65727aff,0x5e613dff,0x494969ff,0x754137ff,0x696041ff]
const STRIPE := [0x29eeceff,0xe68c54ff,0xac96deff,0xdbe5e8ff,0xb5c56bff,0xdf97d2ff,0xd77969ff,0xe1bb72ff]
var uid := ""
var nick := ""
var since := -1
var swatch := 0
var code := 0
var costume: Costume
var _outfit := ""
var _pool: Dictionary
var listening := false
var dexterity := 0.5
var footwork := 0.5
var route_profile := -1
var expression := Vector4(0.5,0.5,0.5,0.5)
var affinity := 0.5
var guiding := false
var reply_prepared := -1
var _sighting_id := 0
var _sighting_life := -1
var _sighting_weight := 0.0
var _look_at := Vector3.ZERO
var _aim_weight := 0.0
var manner := "BALANCED"
var contact_target := Vector2.ZERO
var _stance := Vector2.ZERO
var _contact_stance := Stance.new()
var _phrase := ActionPhrase.new()
var _gesture := Gesture.Recipe.new()
var _gesture_frame := -1
var _gesture_stamp := -1
var _upper := Vector3.ZERO
var readiness := 0.0
var warm := 0.0
var variant := "BODY"
var velocity := Vector3.ZERO
var spawn_age := 0.0
var life := 0
var fired := 0.0
var burst: BurstPose
var burst_glow := 0.0
var action_serial := -1
var action_age := 1.0
var engagement := 0.0
var falling := false
var down_time := 0.0
var down_span := 0.0
var fallen_on := -1
var head := false
var pose_id := 0
var last_target := Vector3.ZERO
var landing_turn := 0.0
var drop := 0.0
var elapsed := 0.0
var _settle_ratio := 1.0
var _breath_offset := 12.0

func create(row: Dictionary, meshes: Dictionary, contours: StockGeo.StockContours = null) -> void:
	_pool = meshes
	uid = row.id
	since = row.joined
	code = int(uid.hash()) & 0x7fffffff
	swatch = 0 if uid == "you" else 1 + code % (DYE.size()-1)
	pose_id = code % 4
	near_side = -1.0 if (code & 2) else 1.0
	marker.free()
	costume = Costume.new()
	costume.share_meshes(meshes)
	marker = costume
	var key: String = row.weapon
	var initial := str(Costume.LOOK.get(key,["RIFLE"])[0])
	_cold_contours = contours
	build(swatch % 2 == 0,initial)
	_cold_contours = null
	refresh(row)
	for part in [body,helmet,thighs[0],thighs[1],shins[0],shins[1]]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func refresh(row: Dictionary) -> void:
	nick = row.name
	manner = str(row.get("style","BALANCED"))
	dexterity = float(row.get("dexterity",dexterity))
	footwork = float(row.get("footwork",footwork))
	route_profile = int(row.get("route_profile",route_profile))
	expression = row.get("expression",expression)
	set_stride_traits(not uid.is_empty() and uid!="you",expression.y)
	affinity = float(row.get("affinity",affinity))
	_outfit = str(row.weapon)
	# A refresh must not replace the outfit of a still-visible accent
	# with the next loadout. Its receipt owns the old outfit until fade.
	if fired<=0.0 and not falling: costume.dress(_outfit,band)

# Shared immutable meshes; all poses, materials, transforms and accessories
# remain per person. The pool dies with this viewport, not with the career.
func _make_piece(key: int) -> MeshInstance3D:
	match floori(key / 10.0):
		1: return super._body()
		2: return super._helmet()
		3: return super._arm()
		4: return super._sleeve()
		5: return super._thigh()
		6: return super._shin()
		7: return super._glove()
		8: return super._gaiter()
		_: return super._shoe()

func _cached(key: int) -> MeshInstance3D:
	if not _pool.has(key):
		var original := _make_piece(key)
		var source: Array = [original.mesh]
		for child in original.get_children():
			source.append(child.mesh)
		_pool[key] = source
		return original
	var parts: Array = _pool[key]
	var piece := MeshInstance3D.new()
	piece.mesh = parts[0]
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	for i in range(1,parts.size()):
		var ornament := MeshInstance3D.new()
		ornament.mesh = parts[i]
		ornament.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.add_child(ornament)
	return piece

func _body() -> MeshInstance3D:
	shirt = Color.hex(DYE[swatch])
	band = Color.hex(STRIPE[swatch])
	trousers = shirt.lerp(Color("#292c2e"),0.54)
	return _cached(10+swatch)

func _helmet() -> MeshInstance3D:
	# Both the helmet and its lens use only the uniform family.
	return _cached(20+int(home))

func _arm() -> MeshInstance3D:
	return _cached(30+swatch)

func _sleeve() -> MeshInstance3D:
	return _cached(40+swatch)

func _thigh() -> MeshInstance3D:
	return _cached(50+swatch)

func _shin() -> MeshInstance3D:
	return _cached(60+swatch)

func _glove() -> MeshInstance3D:
	return _cached(70+int(home))

func _gaiter() -> MeshInstance3D:
	# The cuff is dyed from trousers, not just the uniform family.
	return _cached(80+swatch)

func _shoe() -> MeshInstance3D:
	return _cached(90+int(home))

func spawn(point: Vector3, heading: Vector3, generation: int) -> void:
	if _veil:
		_veil.reset()
		fallen_on = -1
		rotation = Vector3.ZERO
	clear_burst()
	life = generation
	variant = "BODY"
	head = false
	warm = 0.0
	readiness = 0.0
	listening = false
	spawn_age = 0.0
	velocity = Vector3.ZERO
	position = point
	rotation.y = atan2(-heading.z,heading.x)
	fired = 0
	engagement = 0
	falling = false
	down_time = 0
	drop = 0
	gait_vector = Vector2.ZERO
	landing_turn = 0.0
	down_span = 0.0
	_settle_ratio = 1.0
	_breath_offset = 12.0 + 0.087*posmod(code+generation,29)
	_stance = Vector2.ZERO
	_contact_stance.reset()
	contact_target = Vector2.ZERO
	readiness = 0.0
	warm = 0.0
	reset_stride(code,generation)
	action_age = 1.0
	action_serial = -1
	guiding = false
	_aim_weight = 0.0
	_reset_sighting()
	pose_id = (code + life) % 4
	animate(0.0)

func _reset_sighting() -> void:
	_gesture.valid = false
	_gesture_frame = -1
	_gesture_stamp = -1
	_sighting_id = 0
	_sighting_life = -1
	_sighting_weight = 0.0
	reply_prepared = -1

# Pose only. A recorded sighting raises the prop gradually, well before a
# later contact might be confirmed. Without a target only relax the stance;
# never keep the weapon aimed at coordinates from the previous sighting.
func observe_visible(identity: int,generation: int,point: Vector3,strength: float,dt: float) -> void:
	if identity!=0 and (identity!=_sighting_id or generation!=_sighting_life):
		_sighting_id = identity
		_sighting_life = generation
		_sighting_weight = 0.0
	var rate := lerpf(5.2,9.1,dexterity) if identity!=0 else 6.7
	_sighting_weight = move_toward(_sighting_weight,strength,rate*dt)
	readiness = maxf(readiness,0.57*_sighting_weight)
	if identity!=0: direct_pose(point,0.84*_sighting_weight)

func cancel_accent() -> void:
	clear_burst()
	_phrase.reset()
	_contact_stance.reset()
	fired = 0.0
	action_age = 1.0
	action_serial = -1
	fallen_on = -1
	last_target = Vector3.ZERO
	guiding = false
	_aim_weight = 0
	engagement = 0.0
	_reset_sighting()
	readiness = 0.0
	warm = 0.0
	contact_target = Vector2.ZERO

func clear_burst() -> void:
	burst = null
	burst_glow = 0.0

# Space calls this only after the actual source passed its final visual
# checks. Do not mutate the pose or anchors Space has already sampled.
func confirm_burst(event: Dictionary) -> void:
	# All confirmed sources pass here, including those with no extra accent.
	if uid!="you":
		_phrase.select(code,int(event.id),manner,expression,footwork)
		_phrase.confirm(spawn_age)
		_contact_stance.confirm(spawn_age,code,int(event.id),_stance.y,footwork,expression.y)
	if not bool(event.get("burst",false)) or event.head or event.weapon!=costume.weapon_id: return
	burst = BurstPose.new(event,action_age,code,manner,expression,affinity)
	burst_glow = 1.0

func _burst_lift() -> float:
	if not burst: return 0.0
	if (falling or guiding or burst.serial!=action_serial or burst.slot!=costume.weapon_id
			or action_age<burst.start or action_age-burst.start>=BurstPose.SPAN):
		clear_burst()
		return 0.0
	var cue := burst.sample(action_age)
	burst_glow = cue.y
	return cue.x

func direct_pose(point: Vector3,amount: float) -> void:
	_look_at = point
	_aim_weight = amount

# This runs between the shared torso pose and the wrist solves. Preserve the
# animation's socket and the upper body's subsequent local locomotion tilt.
# The same transform therefore drives the visible prop, hands and glint.
func _pose_prop(hip: Vector3, turn: Basis, approach: float, crouch: float, pulse: float, stagger: float, relax: float, breath: float, fold: float, style: int) -> void:
	super._pose_prop(hip,turn,approach,crouch,pulse,stagger,relax,breath,fold,style)
	# A small local chest twist only. Keep the hip, helmet, tracked point
	# and original cue axis separate from this shoulder articulation.
	if _upper.x!=0.0:
		_torso_local = Transform3D(turn*Basis(Vector3.UP,near_side*_upper.x),hip)
		if not _carry_arms: body.transform = _torso_local
	if _upper.z!=0.0:
		var bank := near_side*_upper.z
		var base := _prop_local if _carry_arms else marker.transform
		_prop_local = Transform3D(base.basis*Basis(Vector3.RIGHT,bank),base.origin+Vector3.BACK*(0.15*bank))
		if not _carry_arms: marker.transform = _prop_local
		tip = (_prop_local if _carry_arms else marker.transform)*marker.flash
	if falling or _aim_weight<=0.0: return
	var carry := Transform3D(_tilt,hip+_shift-_tilt*hip)
	var point := carry.affine_inverse()*(transform.affine_inverse()*_look_at)
	var prop := _prop_local if _carry_arms else marker.transform
	var line := prop.origin.direction_to(point)
	var axes := prop.basis
	if axes.x.dot(line)<0.43: return
	var correction := Basis(Quaternion(axes.x.normalized(),line))
	_prop_local = Transform3D(axes.slerp(correction*axes,clampf(_aim_weight,0,1)),prop.origin)
	if not _carry_arms: marker.transform = _prop_local
	tip = (_prop_local if _carry_arms else marker.transform)*marker.flash

# Athlete solves both wrists after _pose_prop and before the stride carry.
# Keep the elbows attached to the newly rotated shoulders, not the old ones.
func _pose_arm(i: int, hip: Vector3, turn: Basis, fold: float) -> void:
	if _upper.x!=0.0:
		turn = _torso_local.basis if _carry_arms else body.transform.basis
	super._pose_arm(i,hip,turn,fold)

# Only an already committed encounter can drive this pose. Neither the
# pose nor any individual shoulder pulse creates a hit, sound or stat.
func prepare(event: Dictionary, lateral_room: float) -> void:
	if burst: clear_burst()
	# Reuse only within one visible receipt. Re-entry, respawn, rewind or
	# a missed sampling frame must not borrow a previous encounter.
	var frame := Engine.get_process_frames()
	var stamp := int(event.get("stamp",-1))
	if stamp<0 or stamp!=_gesture_stamp or (frame!=_gesture_frame and frame!=_gesture_frame+1):
		_gesture.valid = false
	_gesture_frame = frame
	_gesture_stamp = stamp
	var cue := Gesture.cue(manner,costume.weapon_id,int(event.id),code,dexterity,str(event.zone),float(event.until),expression,affinity,footwork,_gesture)
	readiness = clampf(cue.x,0.0,1.0)
	warm = clampf(cue.y,0.0,0.55)
	if uid!="you" and readiness>0.0:
		_phrase.select(code,int(event.id),manner,expression,footwork)
	# Movement is independent of weapon style. Cleaner transitions and a
	# smaller correction at the end of a weight shift for practiced movers.
	var trim := (1.0-footwork)*0.111*sin(23.0*float(event.until)+code%9)
	contact_target.x = clampf(cue.z*(1.0+trim),-1.0,1.0)*lateral_room
	if float(event.get("window",1.0))<0.18: contact_target.x = clampf(contact_target.x,-0.2,0.2)
	contact_target.y = clampf(cue.w,0.0,1.0)

func impact(event: Dictionary, spot: Vector3, span: float, plan: FallMotion.Layout = null) -> void:
	clear_burst()
	_contact_stance.reset()
	falling = true
	head = bool(event.head)
	variant = event.zone
	down_time = 0
	fallen_on = event.id
	down_span = span
	_settle_ratio = catch_stride(fallen_on,velocity)
	var upright := pose_id
	fired = 0
	# The camera anchor keeps its original fall. A Runner is tied to one
	# roster identity; allocate the optional helpers only on an NPC impact.
	if uid!="you":
		if not _landing:
			_landing = FallMotion.new()
			_veil = FallFade.new()
		_landing.begin(code,life,event,transform,spot,near_side,_land,plan)
		# Preserve the standing stance (mod 4) while selecting the end pose (mod 3).
		pose_id += 4*posmod(int(_landing.style)-int(home)-upright,3)
	elif variant=="LEGS":
		var preferred := posmod(2-int(home),3)
		pose_id += 4*posmod(preferred-pose_id,3)
	else:
		pose_id += 4 * ((int(event.id)+int(head)+code) % 3)
	# Keep the torso's breathing phase continuous when the landing changes.
	_breath_offset += float(upright-pose_id)
	var v := spot-position
	var cross := transform.basis.x.cross(v.normalized()).y
	landing_turn = _landing.turn if _landing else clampf(cross*0.57,-0.51,0.51)
	velocity = Vector3.ZERO
	gait_vector *= 0.38

func animate(dt: float) -> void:
	elapsed += dt
	spawn_age += dt
	engagement = maxf(0,engagement-dt)
	var fresh := action_age<=0.0
	if not fresh: fired = maxf(0,fired-dt*7.9)
	if fired<=0.0 and not falling and costume.weapon_id!=_outfit: costume.dress(_outfit,band)
	action_age += dt
	if falling:
		if not fresh: down_time += dt
		var old := drop
		var collapse := 0.494 if head else (0.613 if variant=="BODY" else 0.687)
		var span := clampf(collapse*_settle_ratio,0.44,0.70)
		drop = minf(1.0,down_time / maxf(0.001,minf(down_span,span)))
		if _caught and _landing:
			if drop>0.0: basis = _landing.facing(drop,landing_turn)
			_veil.sample(self,contacts,costume.shell,down_time,down_span)
		else:
			rotation.y += (smoothstep(0.03,0.67,drop)-smoothstep(0.03,0.67,old))*landing_turn
	var raise_prop := 0.13*(1.0-smoothstep(0.0,lerpf(0.205,0.118,footwork),spawn_age))
	var lift := maxf(maxf(fired,readiness),smoothstep(0.0,0.193,engagement)*0.61)
	var relax := raise_prop + lerpf(0.267,0.176,footwork)*(1.0-lift)*(1.0-drop)
	var stagger := smoothstep(0.0,0.094,drop)*(1.0-smoothstep(0.094,0.39,drop)) if falling else 0.0
	if not falling:
		var control := lerpf(9.7,21.8,footwork)
		var previous := _stance.y
		_stance = _stance.lerp(contact_target,1.0-exp(-control*dt))
		if uid!="you":
			# Space clears contact_target as preparation ends. Carry only the
			# visible depth across that seam. New dips require confirmation.
			var held := previous if fresh and fired>0.0 else _contact_stance.sample(spawn_age)
			_stance.y = maxf(_stance.y,held)
		contact_pose(_stance.x,_stance.y)
	set_locomotion(route_profile,listening or engagement>0.0 or readiness>0.0 or warm>0.0 or fired>0.0,gait_vector.length())
	sample_stride(spawn_age,footwork,dexterity,lift,drop,falling)
	# Pose only: never extend fired, focus or the root's turn lock.
	var accent := maxf(maxf(fired,warm),_burst_lift())
	_upper = Vector3.ZERO
	if uid!="you" and not falling:
		var relative := Vector2(near_side*_stance.x,_stance.y)
		_upper = _phrase.sample(spawn_age,readiness,relative,accent,fresh)
		# Return the prop to the unmodified rig before any glint or reveal.
		if fresh or fired>0.0 or warm>0.0 or burst or readiness>=0.72:
			_upper.y = 0.0
			_upper.z = 0.0
		elif _upper.y!=0.0:
			relax = clampf(relax+_upper.y,0.0,0.40)
	pose(pose_id,elapsed+_breath_offset,lerpf(0.922,0.813,footwork),accent,stagger,drop,relax,variant if falling else "BODY",marker.mode)
