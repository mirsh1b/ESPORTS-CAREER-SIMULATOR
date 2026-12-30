extends "res://tests/apartment_career_switch_test.gd"

const Orders=preload("res://scripts/delivery/orders.gd")

func _run() -> void:
	create_timer(90.).timeout.connect(func():quit(1))
	for home in ["starter","middle","high"]:
		await _check_delivery(home)
	quit()

func _check_delivery(home:String) -> void:
	var game:=Career.new()
	game.career.housing={"home":home,"owned":["middle","high"]}
	var host:=_start(game,false)
	game.career.delivery_order={"place":"Додо Пицца","contents":{"pizza":3},"arrival":Orders.stamp(game.career)+2}
	host.back.pressed.emit()
	while host.state=="return_wait": await process_frame
	var player=host.actor
	var courier=host.courier
	assert(not courier.bag)
	host._delivery_tick(2.)
	assert(courier.bag and game.career.delivery_order.rang)
	assert(host.current_tier==StringName(home))
	var bell:=host.get_child(host.get_child_count()-1) as AudioStreamPlayer
	assert(bell and bell.stream and bell.stream.get_length()>2.)
	var original=courier.bag
	host._delivery_tick(2.)
	assert(courier.bag==original and not player.perform("unpack"))
	var door:Dictionary=player.station("tier_select")
	player.global_position=door.approach-Vector3(0,0,.4)
	await physics_frame
	player._eye=player.global_position+Vector3.UP*1.6
	player._angles=player.Poses.direction(player._eye,player.station("parcel").target)
	player._update_view()
	assert(player.perform("use") and courier.carrying())
	player._draw_player()
	assert(original.global_position.y>.6 and not player.perform("unpack"))
	player.global_position=player.station("fridge").approach
	player._eye=player.global_position+Vector3.UP*1.6
	assert(player.perform("fridge"))
	while player.mode=="busy": await physics_frame
	assert(player.mode=="fridge" and player.perform("unpack"))
	assert(courier.shelf.get_child_count()==2 and courier.carrying())
	assert(player.perform("next_item") and courier.selection==1)
	assert(player.perform("take_item") and player.perform("unpack"))
	assert(not courier.carrying() and game.career.cold_stock.size()==2)
	assert(player.perform("close"))
	while player.mode=="busy": await physics_frame
	assert(player.mode=="walk")
	for id in Orders.ITEMS:
		var model=host.Delivery.Parcels.product(courier.shelf,{"id":id,"slot":0,"title":Orders.ITEMS[id].title})
		assert(model.get_node("Craft").mesh.get_surface_count()>0)
		model.free()
	print("PASS ",home," delivery: door, carry, fridge, overflow, removal, 24 models")
	game.queue_free()
	await process_frame
