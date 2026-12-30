extends "res://tests/apartment_career_switch_test.gd"

const Orders=preload("res://scripts/delivery/orders.gd")

class FloorCareer extends Career:
	func _blackout_sleep():
		stamp+=480
		career.calendar.minute=stamp
		Orders.Calendar.complete_sleep(career,480)

func _run():
	create_timer(80.).timeout.connect(func():quit(1))
	for home in ["starter","middle","high"]:
		await check_floor(home)
	quit()

func check_floor(home:String):
	var game:=FloorCareer.new()
	var c:=game.career
	c.day=1
	c.housing={"home":home,"owned":["middle","high"]}
	c.calendar={"minute":480}
	c.condition={"fatigue":65.0}
	c.cold_stock=[]
	for id in ["beer","cherry","baltika","zhiguli","beer","cherry"]:
		c.cold_stock.append({"id":id,"slot":c.cold_stock.size(),"title":Orders.ITEMS[id].title})
	var host:=_start(game,false)
	host.back.pressed.emit()
	while host.state=="return_wait": await process_frame
	var player=host.actor
	player.director_mode(true,true)
	player.global_position=player.station("fridge").approach
	player._eye=player.global_position+Vector3.UP*1.6
	assert(player.perform("fridge"))
	while player.mode=="busy": await physics_frame
	var feet:Vector3=player.global_position
	for i in 6:
		assert(player.perform("consume"))
		while host.courier.serving: await process_frame
		assert(Orders.alcohol_level(c)==i+1)
		if i<5: assert(host.state=="room" and game.stamp==480)
	assert(host.state=="fall" and c.cold_stock.is_empty())
	_key(KEY_F6)
	while host.state!="floor": await process_frame
	assert(player.global_position.is_equal_approx(feet))
	assert(absf(player.camera.global_position.y-feet.y-.15)<.01)
	assert(game.stamp==960 and Orders.alcohol_level(c)==0)
	while host.state!="room": await process_frame
	assert(player.global_position.is_equal_approx(feet) and player.mode=="walk")
	assert(player.is_physics_processing() and player.perform("fridge"))
	print("PASS ",home," fall, same floor position, wake, fridge reuse")
	game.queue_free()
	await process_frame
