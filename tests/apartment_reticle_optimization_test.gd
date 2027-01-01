extends SceneTree
const Assembly=preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
const Player=preload("res://apartment_preview/player/player.gd")
const Spec=preload("res://apartment_preview/tiers/spec.gd")
const GEAR=["monitor","mouse","keyboard","chair","desk","case","cpu","gpu","ram","ssd","board","power","cooling"]
func _initialize():call_deferred("_run")
func _run():
	var rng:=RandomNumberGenerator.new()
	rng.seed=20270101
	var checks:=0
	var old_us:=0
	var new_us:=0
	for tier in ["starter","middle","high"]:
		for level in [0,2,4]:
			var apt:=Assembly.create(StringName(tier))
			var gear:Dictionary={}
			if level:
				for key in GEAR:gear[key]=level
				if level==4:gear.secondary=4
			apt.set_meta("pc_setup",gear)
			# Test actual physical stations against the same live collision world.
			var actor:=apt.get_node("Player") as Player
			root.add_child(apt)
			actor.set_physics_process(false)
			actor.set_process(false)
			actor._collect_stations()
			await physics_frame
			await physics_frame
			var spec:Dictionary=Spec.get_spec(StringName(tier))
			var samples:Array=[]
			for zone in ["room","kitchen","hall","bath"]:
				var rect:Rect2=spec[zone]
				for i in 12:
					var pos:=Vector3(rect.position.x+rng.randf_range(.1,.9)*rect.size.x, rng.randf_range(.75,1.8),rect.position.y+rng.randf_range(.1,.9)*rect.size.y)
					for j in 24:
						var yaw:=TAU*j/24.
						var pitch:=rng.randf_range(-.8,.8)
						samples.append([pos,Vector3(pitch,yaw,0.)])
			for station:Dictionary in actor._stations.values():
				for point:Vector3 in station._aim:
					for d in [1.0,float(station.get("radius",1.75))-.00001,float(station.get("radius",1.75))+.00001]:
						var eye:=point+Vector3(.014,.02,d)
						var basis:=Basis.looking_at((point-eye).normalized(),Vector3.UP)
						samples.append([eye,basis.get_euler()])
			for sample:Array in samples:
				actor._eye=sample[0]
				actor.camera.global_transform=Transform3D(Basis.from_euler(sample[1]),sample[0])
				var t:=Time.get_ticks_usec()
				var expected:=_old_candidate(actor)
				old_us+=Time.get_ticks_usec()-t
				t=Time.get_ticks_usec()
				var actual:String=actor._candidate()
				new_us+=Time.get_ticks_usec()-t
				if expected!=actual:
					push_error("RETICLE DIVERGED %s/%d %s != %s at %s"%[tier,level,expected,actual,sample]);quit(5);return
				checks+=1
			print("RETICLE PARITY ",tier," T",level," ",samples.size())
			root.remove_child(apt);apt.free()
			await process_frame
	print("RETICLE EXACT ",checks," original_us=",old_us," optimized_us=",new_us)
	quit()

func _old_candidate(a:Player) -> String:
	var forward := -a.camera.global_basis.z
	var flat_forward := Vector2(forward.x,forward.z).normalized()
	var best := ""
	var score := -INF
	for id in a._stations:
		if id == "power_desk":
			continue # Only from the chair, with the dedicated P gesture.
		var s:Dictionary = a._stations[id]
		var kind:String = s.get("kind","")
		var curtain:bool = kind=="curtain"
		var precise := kind in ["window","panel"]
		if precise and s.get("blocked",false):
			continue
		var toggle:bool = id not in ["desk","bed","fridge"]
		for point:Vector3 in s._aim:
			var diff := point - a._eye
			var distance := diff.length()
			if distance > float(s.get("radius",1.75)) or distance < .001:
				continue
			var alignment := forward.dot(diff/distance)
			var flat_dot := flat_forward.dot(Vector2(diff.x,diff.z).normalized())
			# Narrow picks at the actual drape edges or pull chain. Never
			# materialise an interaction over the entire window wall.
			if precise:
				var minimum:=.984 if kind=="window" else (.994 if s.get("panel_profile","")=="premium_hinge" else .988)
				if alignment < minimum:
					continue
			elif id=="rgb_desk":
				# The remote and lamp switch share a narrow corner of the desk.
				if alignment<.996:continue
			elif id == "light_bed":
				# The pull cord shares the field of view with the bed. The
				# whole pillow remains a "lie down" target, not a light switch.
				if alignment < .991:
					continue
			elif curtain:
				if alignment < .963 or flat_dot < .935:
					continue
			elif toggle:
				if alignment < .936:
					continue
			elif alignment < .54 and not (flat_dot > .82 and forward.y < .17):
				continue
			if flat_dot < .34 and alignment < .88:
				continue
			var bonus := .026 if precise else (.012 if curtain else (.20 if toggle else 0.))
			var s_score := alignment - .106*distance + bonus
			# When the reticle is on a small object, choose the actual
			# aim vector rather than the nearest broad desk/bed volume.
			if alignment>=.985:
				s_score = 2.+alignment
			if s_score > score and _old_ray(a,s,point):
				score = s_score
				best = str(id)
	return best

func _old_ray(a:Player,entry:Dictionary,destination:Vector3=Vector3.INF) -> bool:
	if destination == Vector3.INF:
		destination = entry.target
	var query := PhysicsRayQueryParameters3D.create(a._eye,destination,1,[a.get_rid()])
	var hit := a.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	if entry.get("kind","")=="panel":
		# The broad physics box deliberately fills the PC niche. Only
		# that box counts as the handle, never the desk or chair above.
		var fixture := hit.collider as CollisionObject3D
		if fixture:
			var shape_owner := fixture.shape_owner_get_owner(fixture.shape_find_owner(hit.shape)) as Node
			if shape_owner and shape_owner.name=="System_unit_bay":
				return true
		return hit.position.distance_to(destination)<.026
	var who:Node = entry._owner
	if entry.get("kind","") not in ["curtain","window"] and (hit.collider == who or who.is_ancestor_of(hit.collider)):
		return true
	return hit.position.distance_to(destination) < .080
