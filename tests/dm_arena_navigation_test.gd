extends SceneTree

const C = preload("res://scripts/dm_view/cadence.gd")
const Flow = preload("res://scripts/dm_view/timeline.gd")
const Radar = preload("res://scripts/dm_view/maps/radar.gd")
const Arena = preload("res://scripts/dm_view/arena.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for slug in ["de_mirage","de_dust2"]:
		var net := C.Network.new(slug)
		var chart := Radar._make(net.plan)
		_check(chart!=null and chart.image!=null and chart.image.get_width()==512,"Empty radar")
		var atlas = net.plan.atlas
		var metadata = load("res://assets/dm/%s.tres" % slug)
		_check(FileAccess.get_sha256(atlas.mesh_path)==metadata.get_meta("mesh_sha256"),"Stale geometry")
		for n in range(1,21):
			net.occupy(n)
			_check(not net.sockets.is_empty(),"No spawn sites")
			for prices in net._cost.values():
				_check(not prices.has(INF),"%s unreachable at %d players" % [slug,n])
		for e in net.sections:
			_edge(net,e.x,e.y)
			_edge(net,e.y,e.x)
		var bridge := Vector2(-7.66,-21.66) if slug=="de_mirage" else Vector2(13.6,-29.5)
		var low: float = atlas.elevation(bridge,0)
		var high: float = atlas.elevation(bridge,4)
		_check(low>=0 and high-low>=2.0 and not atlas.sight(bridge,low,bridge,high),"Overlapping floors %s %f %f" % [slug,low,high])
		_drops(net)
		_walk(net)
		var stage := Arena.Stage.new(net.plan)
		root.add_child(stage)
		var scene := stage._world
		var flow := Flow.new()
		var rows := [{"id":"you","name":"Tester","weapon":"AK-47","k":0,"d":0,"hs":0,"joined_at":1}]
		for deck in [low,high]:
			var pose := {"you":Vector4(bridge.x,0,bridge.y,1<<Arena.Trail.GENERATION)}
			flow.open(Arena.Ledger.snapshot(rows),pose,{},{"you":deck})
			stage.follow(flow,[],0.1,0.1,false)
			_check(absf(stage.crowd.players.you.position.y-deck)<0.01 and stage.camera.position.is_finite(),"Invalid stage pose")
		var meshes = scene.get_node("Architecture").find_children("*","MeshInstance3D",true,false)
		var materials := {}
		for obj in meshes:
			for i in obj.mesh.get_surface_count():
				var mat = obj.get_active_material(i)
				if mat is BaseMaterial3D and mat.albedo_texture: materials[mat] = true
		print("Textured materials ",materials.size())
		_check(materials.size()>0,"Missing textures")
		print(slug," meshes ",meshes.size()," edges ",net.sections.size()," spawns ",net.sockets.size())
		stage.free()
	if not failures: print("PASS: arena navigation")
	quit(1 if failures else 0)

func _edge(net, a: int, b: int) -> void:
	var atlas = net.plan.atlas
	var p: Vector2 = net.points[a]
	var q: Vector2 = net.points[b]
	var steps := ceili(p.distance_to(q)*14.0)
	var height: float = atlas.levels[a]
	var previous := p
	for k in range(1,steps+1):
		var next := p.lerp(q,float(k)/steps)
		height = atlas.step(previous,next,height)
		if height < -9.0: break
		previous = next
	_check(absf(height-atlas.levels[b])<0.01,"Blocked %d to %d at %s" % [a,b,previous])

func _drops(net) -> void:
	var atlas = net.plan.atlas
	for lip: int in atlas.drops:
		var end := int(atlas.drops[lip].x)
		_check(end in net.gates[lip] and not lip in net.gates[end],"Reversible drop")
		var p := C.Member.new()
		p.life = 1
		p.pos = net.points[lip]
		p.ground_y = atlas.levels[lip]
		p.origin = net.links[lip][0]
		p.goal = lip
		p.destination = 3 if lip==74 else 5
		var waiting := C.Member.new()
		waiting.life = 1
		waiting.pos = net.points[end]
		waiting.ground_y = atlas.levels[end]
		_check(not net._landing_free(p,end,[p,waiting]),"Occupied landing")
		net.walk(p,[p],C.DT)
		_check(p.airborne,"Missed jump")
		for tick in 15:
			if not p.airborne: break
			var foot := Vector3(p.pos.x,p.ground_y+0.12,p.pos.y)
			_check(atlas.trace(foot,foot+Vector3.UP*1.55)==1.0,"Jump collision %d at %s" % [lip,foot])
			net.walk(p,[p],C.DT)
		_check(not p.airborne and p.pos==net.points[end] and absf(p.ground_y-atlas.levels[end])<0.01,"Landing")

func _walk(net) -> void:
	var actors := []
	var starts := {}
	var visits := {}
	var pause := {}
	var longest := 0
	var min_gap := INF
	var climb := 0.0
	for i in 20:
		var actor := C.Member.new()
		actor.slot = i
		actor.uid = str(i)
		actor.salt = 317+i*137
		actor.profile = i%3
		actor.speed = 4.0
		actors.append(actor)
		pause[i] = 0
	for wave in 3:
		for p in actors:
			net.place(p,actors)
			starts[p.pos] = true
			for q in actors:
				if q.life and q!=p:
					min_gap = minf(min_gap,Vector3(p.pos.x,p.ground_y,p.pos.y).distance_to(Vector3(q.pos.x,q.ground_y,q.pos.y)))
	_check(min_gap>=2.2 and starts.size()>35,"Crowded or repetitive spawns")
	for tick in 240:
		if tick==150: net.occupy(9)
		if tick==200: net.occupy(20)
		for p in actors: p.before = p.pos
		for p in actors:
			var was_airborne: bool = p.airborne
			var before: Vector2 = p.pos
			var y: float = p.ground_y
			net.walk(p,actors,0.1)
			visits[p.goal] = true
			var moved := before.distance_to(p.pos)
			pause[p.slot] = pause[p.slot]+1 if moved<0.02 else 0
			longest = maxi(longest,pause[p.slot])
			climb += absf(p.ground_y-y)
			_check(moved<0.65 and absf(p.ground_y-y)<(1.3 if was_airborne or p.airborne else 0.6),"Warped")
			if p.airborne: continue
			_check(absf(net.plan.atlas.elevation(p.pos,p.ground_y)-p.ground_y)<0.01,"Off floor")
	print("starts ",starts.size()," min gap ",min_gap," visited ",visits.size()," stationary ticks ",longest," climb ",climb)
	_check(visits.size()>45 and climb>5 and longest<35,"No progress")

func _check(passed: bool, message: String) -> void:
	if not passed:
		failures += 1
		if failures<=15: push_error(message)
