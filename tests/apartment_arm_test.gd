extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene = load("res://apartment_preview/main.tscn").instantiate()
	var player = scene.get_node("Player")
	player.stand_by_desk_on_start = true
	player.furniture_speed = 1.3
	root.add_child(scene)
	player.director_mode(true)
	player.set_physics_process(false)
	for take in 3:
		for id in ["desk","bed"]:
			player._station = player.station(id)
			player.global_position = player._station.approach
			player._eye = player.global_position + Vector3.UP*player.Poses.STANDING_EYE
			player._angles = player.Poses.direction(player._eye,player._station.target)
			player._set_mode("busy")
			player._arrival()
			for leaving in [false,true]:
				if leaving:
					var started = player.perform("stand")
					assert(started)
				player._motion.take = take
				player._actor.desk_motion.take = take
				player._actor.bed_motion.take = take
				var held_frames := 0
				var portrait = player._actor.portrait
				for frame in 200:
					player._physics_process(1./60.)
					if player.mode!="busy":
						break
					_check_arms(player._actor)
					if portrait.hold==1.:
						held_frames += 1
						var wrist:Vector3 = player._actor._sides[1].hand.global_position
						assert(wrist.distance_to(portrait.grip.origin)<.001)
				assert((held_frames>20)==(id=="desk"))
				if id=="desk" and not leaving:
					assert(portrait.headset.global_transform.is_equal_approx(portrait.head.global_transform))
				else:
					assert(portrait.headset.global_transform.is_equal_approx(portrait.rest))
				assert(player.mode==("walk" if leaving else id))
				if id=="bed" and not leaving:
					_check_rest(player._actor,take)
				if id=="desk" and not leaving:
					for frame in 120:
						player._physics_process(1./60.)
						_check_arms(player._actor)
		print("PASS: arm reach and finger lengths, take ",take)
	scene.free()
	quit()

func _check_arms(actor) -> void:
	var portrait = actor.portrait
	assert(portrait.head.global_position.distance_to(actor._collar)<.15)
	assert(portrait.neck.global_basis.is_finite())
	assert(portrait.eyes.size()==4)
	for side in ["Left","Right"]:
		var eye:Node3D = portrait.head.get_node("Eye"+side)
		var iris:Node3D = portrait.head.get_node("Iris"+side)
		assert(eye.transform.is_equal_approx(iris.transform))
		assert(eye.visible==iris.visible)
		assert(is_equal_approx(eye.basis.determinant(),1.))
	for piece in actor._sides:
		var hand = piece.hand
		var forearm:Vector3 = hand.global_basis*hand._sweatshirt.basis.z*hand.SLEEVE_LENGTH
		var elbow:Vector3 = hand.global_position + forearm
		var shoulder:Vector3 = actor._shoulder + actor._side*(.194 if hand.right else -.194)
		assert(elbow.distance_to(shoulder) > .18)
		assert(elbow.distance_to(shoulder) < .40)
		assert(forearm.length() > .21 and forearm.length() < .40)
		assert(hand.global_basis.z.angle_to(forearm) <= deg_to_rad(76.1))
		for digit in 5:
			for joint in 2:
				var index:int = 1+digit*3+joint
				var pose:Transform3D = hand._skeleton.get_bone_pose(index)
				var next:Transform3D = hand._skeleton.get_bone_pose(index+1)
				var end := pose.origin-pose.basis.z*float(hand.DIGITS[digit][3+joint])*.001
				assert(end.distance_to(next.origin)<.00001)

func _check_rest(actor, take:int) -> void:
	var bed = actor.bed_motion
	assert(actor.portrait.face.get_blend_shape_value(0)>.99)
	var head:Transform3D = actor.portrait.head.global_transform
	assert(head.origin.distance_to(actor._collar)<.14)
	assert(head.basis.z.normalized().dot(Vector3.UP)>.85)
	assert(actor._cloth.get_bone_count()==11)
	for index in 11:
		var frame:Transform3D = actor._cloth.get_bone_pose(index)
		assert(frame.is_finite() and frame.basis.determinant()>.01)
	for i in 2:
		var leg = bed.legs[i]
		var bent := (take==1 and i==0) or (take==2 and i==1)
		assert((leg[1].y-leg[2].y>.15)==bent)
		var contact:Vector3 = actor.contact_foot(-1. if i==0 else 1.)
		assert(contact.is_equal_approx(leg[3].lerp(leg[4],.31)))
	# Independently selected wake-up variants must start on this pose.
	var knee:Vector3 = bed.legs[0][1]
	var wrist:Vector3 = bed.arms[0][0]
	bed.take = (take+1)%3
	bed.update(0.,true,actor._station,actor._look_yaw)
	assert(knee.distance_to(bed.legs[0][1])<.001)
	assert(wrist.distance_to(bed.arms[0][0])<.001)
