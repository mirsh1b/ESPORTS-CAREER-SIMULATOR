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
				for frame in 200:
					player._physics_process(1./60.)
					if player.mode!="busy":
						break
					_check_arms(player._actor)
				assert(player.mode==("walk" if leaving else id))
				if id=="desk" and not leaving:
					for frame in 120:
						player._physics_process(1./60.)
						_check_arms(player._actor)
		print("PASS: arm reach and finger lengths, take ",take)
	scene.free()
	quit()

func _check_arms(actor) -> void:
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
