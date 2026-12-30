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
	game.career.delivery_order={"place":"Додо Пицца","contents":{"pizza":4},"arrival":Orders.stamp(game.career)+2}
	host.back.pressed.emit()
	while host.state=="return_wait": await process_frame
	var player=host.actor
	var courier=host.courier
	assert(not courier.bag)
	assert(courier.kitchen.fridge.stock.is_empty() and courier.kitchen.fridge.rear.is_empty())
	assert(courier.models.is_empty() and not courier.chamber.has_node("Pantry"))
	var arrival:int=game.career.delivery_order.arrival
	host._delivery_tick()
	assert(not courier.bag and game.career.delivery_order.arrival==arrival)
	game.career.calendar={"minute":arrival%1440}
	host._delivery_tick()
	assert(courier.bag and game.career.delivery_order.rang)
	assert(host.current_tier==StringName(home))
	var bell:=host.get_child(host.get_child_count()-1) as AudioStreamPlayer
	assert(bell and bell.stream and bell.stream.get_length()>2.)
	var original=courier.bag
	assert(original.get_node("Contents").get_child_count()==4)
	for pack in original.get_node("Contents").get_children():
		assert(pack.get_meta("product_id")=="pizza" and pack.get_child(0).has_node("Slice7/Craft"))
	host._delivery_tick()
	assert(courier.bag==original and not player.perform("unpack"))
	var door:Dictionary=player.station("tier_select")
	player.global_position=door.approach-Vector3(0,0,.4)
	await physics_frame
	player._eye=player.global_position+Vector3.UP*1.6
	player._angles=player.Poses.direction(player._eye,player.station("parcel").target)
	player._update_view()
	assert(player.perform("use") and courier.carrying())
	player._draw_player()
	assert(not player.perform("unpack"))
	await create_timer(.48).timeout
	assert(original.global_position.y>.6)
	var start:Vector3=player.global_position
	assert(player.perform("bring_bag"))
	assert(player.perform("unpack"))
	var frames:=0
	while player.mode=="busy" and frames<480:
		await physics_frame
		frames+=1
	assert(player.mode=="fridge" and start.distance_to(player.global_position)>.6)
	await physics_frame
	assert(courier.chamber.global_position.distance_to(original.global_position)<1.3)
	assert(not original.get_node("Seal").visible)
	print(home," door to fridge frames ",frames)
	courier.panel.show()
	courier.panel.queue_redraw()
	await process_frame
	assert(courier.shelf.get_child_count()==3 and courier.carrying())
	assert(not player.perform("flash") and not player.perform("garage") and not player.perform("ultra"))
	await create_timer(.34).timeout
	assert(courier.kitchen.right.visible and courier.kitchen.left.visible)
	assert(not courier.marker.visible)
	assert(player.perform("unpack") and game.career.delivery_order.bag=={"pizza":1})
	assert(courier.shelf.get_child_count()==3)
	assert(player.perform("park") and courier.parked() and not courier.carrying())
	assert(courier.marker.visible)
	assert(not player.station("parcel").is_empty())
	assert(original.get_node("Contents").get_child_count()==1)
	assert(original.get_node("Contents").get_child(0).visible)
	var loaded:Dictionary=JSON.parse_string(JSON.stringify(game.career))
	assert(loaded.delivery_order.parked and not Orders.carrying(loaded))
	var reloaded:=host.Delivery.Parcels.bag(courier,loaded.delivery_order)
	assert(reloaded.get_node("Contents").get_child_count()==1 and not reloaded.get_node("Seal").visible)
	reloaded.free()
	assert(Orders.pickup(loaded) and Orders.unpack(loaded)==0)
	assert(loaded.delivery_order.bag=={"pizza":1})
	assert(player.perform("park") and courier.carrying())
	assert(player.perform("next_item") and courier.selection==1)
	assert(player.perform("take_item") and game.career.cold_stock.size()==3)
	assert(player.perform("take_item") and player.perform("unpack"))
	assert(not courier.carrying() and game.career.cold_stock.size()==3)
	assert(player.perform("consume") and courier.serving)
	assert(not player.perform("close"))
	await create_timer(.38).timeout
	assert(courier.kitchen.right.visible and courier.kitchen.right.global_transform.is_finite())
	while courier.serving: await process_frame
	assert(not courier.kitchen.right.visible)
	assert(courier.selection==1 and game.career.cold_stock[1].portions==3)
	assert(Orders.portions(game.career.cold_stock[0])==4 and Orders.portions(game.career.cold_stock[2])==4)
	assert(courier.models[1].has_node("Slice5") and not courier.models[1].has_node("Slice6"))
	if home=="starter":
		var amounts:={"energy":9,"berry":9,"orange":9,"ultra":9}
		var many:=host.Delivery.Parcels.bag(courier,{"contents":amounts,"place":"Разряд"})
		var actual:Dictionary={}
		var locations:=[]
		for pack in many.get_node("Contents").get_children():
			var id:String=pack.get_meta("product_id")
			actual[id]=actual.get(id,0)+1
			assert(pack.position not in locations and pack.scale.x>0.)
			locations.append(pack.position)
		assert(amounts==actual)
		many.free()
		print("PASS mixed order: 36 distinct positions")
	game.career.cold_stock=[{"id":"energy","title":"Flash","slot":0}]
	courier.refresh()
	assert(player.perform("move_item") and game.career.cold_stock[0].slot==1)
	assert(player.perform("swap_door"))
	courier.finish_transfer()
	assert(courier.rack.get_child_count()==1 and courier.shelf.get_child_count()==0)
	assert(Orders.on_door(game.career.cold_stock[0].slot))
	var open_pos:Vector3=courier.models[0].global_position
	courier.kitchen.fridge.set_open(.2)
	assert(open_pos.distance_to(courier.models[0].global_position)>.08)
	courier.kitchen.fridge.set_open(1.)
	assert(player.perform("swap_door") and courier.rack.get_child_count()==0)
	assert(player.perform("swap_door") and courier.rack.get_child_count()==1)
	assert(player.perform("consume"))
	assert(not player.perform("consume"))
	while courier.serving: await process_frame
	assert(game.career.cold_stock.is_empty())
	for id in ["cherry","california","double"]:
		game.career.cold_stock=[{"id":id,"title":Orders.ITEMS[id].title,"slot":0}]
		courier.refresh()
		assert(player.perform("consume"))
		if id=="cherry":
			await create_timer(.94).timeout
			assert(courier.kitchen.left.visible and courier._drink_parts.has("liquid"))
		while courier.serving: await process_frame
		assert(not courier.kitchen.right.visible and not courier.kitchen.left.visible)
		assert(game.career.cold_stock.is_empty() if id!="california" else Orders.portions(game.career.cold_stock[0])==3)
	assert(player.perform("close"))
	while player.mode=="busy": await physics_frame
	assert(player.mode=="walk")
	for id in Orders.ITEMS:
		var model=host.Delivery.Parcels.product(courier.shelf,{"id":id,"slot":0,"title":Orders.ITEMS[id].title})
		assert(model.get_node("Craft").mesh.get_surface_count()>0)
		if Orders.use_label(id)=="Выпить":
			var parts:Dictionary=model.get_meta("beverage")
			assert(parts.has("cap") and parts.has("lip"))
			assert(parts.has("liquid") if id in ["beer","cherry"] else parts.has("seal"))
		model.free()
		if Orders.use_label(id)=="Съесть":
			var serving=host.Delivery.Parcels.portion(courier,id)
			assert(serving.get_node("Craft").mesh.get_surface_count()>0)
			serving.free()
	print("PASS ",home," delivery: door, carry, fridge, overflow, removal, 24 models")
	game.queue_free()
	await process_frame
