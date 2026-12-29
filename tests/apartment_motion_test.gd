extends SceneTree

const Motion = preload("res://apartment_preview/player/furniture_motion.gd")
const Desk = preload("res://apartment_preview/player/desk_motion.gd")
const Bed = preload("res://apartment_preview/player/bed_motion.gd")

func _initialize() -> void:
	var clock := Motion.new()
	var last := {}
	for i in 60:
		for action in ["desk_in","desk_out","bed_in","bed_out","seated"]:
			clock.begin(action)
			assert(clock.take != last.get(action,-1))
			last[action] = clock.take
	var desk := Desk.new()
	var bed := Bed.new()
	var seat := {"id":"desk","eye":Vector3(1.,1.1,1.),"approach":Vector3(1.5,0.,1.5),"focus":Vector3(0.,1.,1.)}
	var pillow := {"eye":Vector3(.67,.75,4.9),"_owner":null}
	for take in Motion.Take.values():
		clock.take = take
		desk.take = take
		bed.take = take
		for fps in [30,60,120]:
			clock.elapsed = 0.
			var previous := 0.
			for i in fps:
				var now := clock.advance(1./fps,1.)
				assert(now >= previous and now <= 1.)
				previous = now
			assert(previous == 1.)
		for leaving in [false,true]:
			desk.configure(seat,leaving,seat.eye,Vector3.ZERO,65.)
			for i in 101:
				desk.sample(i*.01,0.)
				bed.update(i*.01,leaving,pillow,0.)
				assert(desk.eye.is_finite() and bed.head.is_finite())
				assert(bed.arms[0][0].is_finite() and bed.arms[1][0].is_finite())
			assert(is_zero_approx(desk.compression) and is_zero_approx(desk.brace))
			assert(is_equal_approx(desk.chair,0. if leaving else 1.))
			if not leaving:
				assert(desk.eye.is_equal_approx(seat.eye))
				assert(bed.head.is_equal_approx(pillow.eye))
	desk.rest(1.5,false)
	assert(desk.shift.length() > .01)
	desk.rest(.3,true)
	assert(desk.shift.is_zero_approx())
	print("PASS: furniture motion, contacts, timing and random selection")
	quit()
