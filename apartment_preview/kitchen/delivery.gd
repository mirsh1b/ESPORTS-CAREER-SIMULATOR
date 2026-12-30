extends Node3D
const Orders=preload("res://scripts/delivery/orders.gd")
const Parcels=preload("res://apartment_preview/kitchen/parcels.gd")

signal blackout
signal condition_changed
var intoxication:=0
var career:Dictionary
var player
var chamber:Node3D
var bag:Node3D
var shelf:Node3D
var rack:Node3D
var models:Array[Node3D]=[]
var selection:=0
var marker:Label3D
var serving:=false
var _pending_action:=false
var _drink_parts:Dictionary={}
var _juice:=preload("res://apartment_preview/kitchen/liquid.gd").new()
const Fizz=preload("res://apartment_preview/kitchen/effervescence.gd")
var kitchen
var _presenting:=false
var _bag_motion:Tween
var _bag_hand:=false
var _empty_bag:Node3D
var _fold:Tween
var _spacing:=.68
var _transfers:Array[Dictionary]=[]
var _guide:Tween
var confirm_until:=0
var panel:=preload("res://apartment_preview/kitchen/shelf_map.gd").new()

func setup(room:Node3D,c:Dictionary):
	career=c
	intoxication=Orders.alcohol_level(c)
	player=room.get_node("Player")
	player.delivery=self
	panel.courier=self
	panel.hide()
	player.get_node("Controls").add_child(panel)
	kitchen=room.get_node("Kitchen")
	chamber=kitchen.fridge.chamber
	shelf=Node3D.new()
	chamber.add_child(shelf)
	rack=Node3D.new()
	kitchen.fridge.trays.add_child(rack)
	var front:Vector3=room.get_node("TierDoor").rules.front
	position=Vector3(front.x-.23,.014,front.z-.27)
	add_to_group("apt_station")
	refresh()
	sync_bag()

func sync_bag():
	if not Orders.pending(career) or Orders.remaining(career)>0 or is_instance_valid(bag): return
	if Orders.carrying(career) and player.mode!="walk": return
	bag=Parcels.bag(self,career.delivery_order)
	bag.rotation.y=PI-.09
	if parked(): _put_down()
	panel.queue_redraw()
	if Orders.carrying(career):
		player._actor.parcel=bag
	player._collect_stations()
	player.notice("Пакет в руке · отнеси к холодильнику" if carrying() else ("Пакет у холодильника" if parked() else "Курьер оставил пакет у входной двери"),4.)

func carrying() -> bool:
	return is_instance_valid(bag) and Orders.carrying(career)

func get_apt_station() -> Dictionary:
	if not is_instance_valid(bag) or carrying(): return {}
	return {"id":"parcel","label":"Взять пакет","target":bag.global_position+Vector3.UP*.29,"radius":2.04}

func apt_interact(actor:Node3D) -> bool:
	if actor!=player or not is_instance_valid(bag) or _pending_action: return false
	if Orders.Checkpoint.blocked(career):
		_pickup_after_step()
		return true
	if not Orders.pickup(career): return false
	player._actor.lift_parcel(bag)
	panel.queue_redraw()
	player.sound_effect("cloth",bag.global_position,-3.)
	player.notice("G  Донести до холодильника    ·    F  Распаковать после открытия",4.)
	return true

func _wait_for_step():
	_pending_action=true
	while Orders.Checkpoint.blocked(career): await get_tree().process_frame
	_pending_action=false

func _pickup_after_step():
	await _wait_for_step()
	if player.mode=="walk" and is_instance_valid(bag) and player._within_reach(player.station("parcel")):
		apt_interact(player)

func _bag_target() -> Transform3D:
	return chamber.global_transform*Transform3D(Basis.from_euler(Vector3(-.74,.44,-.06)),Vector3(-.365,.926,.383))

func _move_bag(target:Transform3D,seconds:float):
	if _bag_motion and _bag_motion.is_valid(): _bag_motion.kill()
	_bag_motion=bag.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bag_motion.tween_property(bag,"global_transform",target,seconds)

# The door uses the right hand. The left supports the bag at the side of
# the cabinet until control goes back to the full-body walking rig.
func update_bag_pose():
	var held:=bag if is_instance_valid(bag) else _empty_bag
	if not is_instance_valid(held): return
	if serving and not _drink_parts.is_empty(): return
	var at_fridge:bool=player.mode=="fridge" or player.phase in ["open","close"]
	if at_fridge and (carrying() or is_instance_valid(_empty_bag)):
		if not _presenting:
			_presenting=true
			_move_bag(_bag_target(),.28)
			player.notice("F · Разложить покупки",1.4)
		var left=kitchen.left
		left.visible=true
		_bag_hand=true
		var frame:=held.global_basis.orthonormalized()
		var grip:=held.to_global(Vector3(-.021,.384,0))
		if not held.get_node("Seal").visible:
			var handle:=held.get_node("HandleFront") as Node3D
			var shift:=smoothstep(.0,1.3,handle.rotation.x)
			grip=grip.lerp(held.to_global(Vector3(-.16,.254,.024)),shift)
		left.global_transform=Transform3D(frame,grip-frame*Vector3(0,-.031,-.076))
		left.set_grip_radius(.016)
		left.grasp(.98,.04)
		left.set_elbow(player.camera.to_global(Vector3(-.32,-.32,-.115)))
	elif _presenting:
		_release_bag_hand()
		if carrying():
			player._actor.lift_parcel(bag)

func _release_bag_hand():
	_presenting=false
	if _bag_hand:
		kitchen.left.hide()
		kitchen.left.set_grip_radius(.032)
		_bag_hand=false

func _open_bag():
	var seal:=bag.get_node("Seal") as Node3D
	seal.hide()
	for side in [-1,1]:
		var handle:=bag.get_node("HandleFront" if side>0 else "HandleBack") as Node3D
		if absf(handle.rotation.x)>2.: continue
		var t:=handle.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(handle,"rotation:x",side*2.85,.29)
		t.tween_property(handle,"rotation:x",side*2.64,.12)

func _discard_bag():
	if not is_instance_valid(_empty_bag): return
	_empty_bag.queue_free()
	_empty_bag=null
	_release_bag_hand()

func finish_transfer():
	# Input can interrupt a cosmetic slide. Inventory already owns the
	# destination, so finish the visual move before another hand takes over.
	if _guide and _guide.is_valid():
		_guide.kill()
		kitchen.right.hide()
	for move in _transfers:
		if move.tween.is_valid(): move.tween.kill()
		if move.has("guide") and move.guide.is_valid(): move.guide.kill()
		if is_instance_valid(move.model):
			move.model.transform=move.home
			move.model.show()
		if is_instance_valid(move.get("packed")): move.packed.free()
	if _fold and _fold.is_valid(): _fold.kill()
	_discard_bag()
	if not _transfers.is_empty(): kitchen.right.hide()
	_transfers.clear()
	if is_instance_valid(marker): marker.show()

func _guide_item(model:Node3D,id:String,delay:float,duration:float):
	_guide=create_tween()
	_guide.tween_interval(delay)
	_guide.tween_method(_guide_pose.bind(model,id),0.,1.,duration)
	_guide.tween_callback(kitchen.right.hide)

func _guide_pose(u:float,model:Node3D,id:String):
	if not is_instance_valid(model): return
	var hand=kitchen.right
	var eye:Transform3D=player.camera.global_transform
	var reach:=smoothstep(.0,.16,u)*(1.-smoothstep(.86,1.,u))
	var can:=Orders.use_label(id)=="Выпить"
	var depth:=.166 if Orders.shape(id).x==3 else .073
	var frame:=chamber.global_basis if can else model.global_basis.orthonormalized()
	var palm:=frame*Basis(Vector3.BACK,-PI*.5) if can else frame*Basis(Vector3.RIGHT,.16)
	var height:=.023 if Orders.shape(id).x==3 else (.042 if Orders.shape(id).x==2 else .057)
	var side:=Vector3(0,.085,0) if can else Vector3(.028,height,depth)
	var target:=model.global_position+frame*side
	var wrist:=target-palm*Vector3(0,-.048,-.076)
	wrist=(eye*Vector3(.22,-.41,-.24)).lerp(wrist,reach)
	hand.visible=reach>.001
	hand.global_transform=Transform3D(palm,wrist)
	hand.set_grip_radius(.033)
	hand.grasp(reach*(.93 if can else .42),.2)
	hand.set_elbow(eye*Vector3(.22,-.43,-.10))

func _holder(slot:int) -> Node3D:
	return rack if Orders.on_door(slot) else shelf

# Positions are local to the destination. Lift cans over the door rail.
func _approach(holder:Node3D,pos:Vector3,bottle:bool) -> Vector3:
	if holder==rack: return pos+Vector3(0,.086,-.13)
	return Vector3(pos.x,pos.y+(.004 if bottle else .019),.37)

func _slide_in(model:Node3D,id:String,delay:float):
	var holder:=model.get_parent() as Node3D
	var home:=model.transform
	var packed:Node3D
	for piece in bag.get_node("Contents").get_children():
		if piece.visible and piece.get_meta("product_id")==id and not piece.has_meta("reserved"):
			packed=piece
			break
	if not packed: return
	packed.set_meta("reserved",true)
	model.transform=holder.global_transform.affine_inverse()*packed.get_child(0).global_transform
	model.hide()
	var t:=model.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transfers.append({"model":model,"home":home,"tween":t,"packed":packed})
	t.tween_interval(delay)
	t.tween_callback(packed.hide)
	t.tween_callback(model.show)
	t.tween_callback(packed.queue_free)
	var up:=holder.to_local(bag.to_global(Vector3(0,.312,.115)))
	var upright:=holder.global_basis.inverse()*chamber.global_basis
	var lift:=.004 if model.has_node("TwistOff") else .012
	var approach:=_approach(holder,home.origin,model.has_node("TwistOff"))
	var arc:=up.lerp(approach,.48)+Vector3.UP*.066
	var duration:=_spacing*.96
	var guide:=model.create_tween()
	_transfers.back().guide=guide
	guide.tween_interval(delay)
	guide.tween_method(_guide_pose.bind(model,id),0.,1.,duration)
	guide.tween_callback(kitchen.right.hide)
	t.tween_interval(duration*.15)
	t.tween_property(model,"transform",Transform3D(upright,up),duration*.25)
	t.tween_property(model,"transform",Transform3D(upright*Basis(Vector3.BACK,-.075),arc),duration*.14)
	t.tween_property(model,"transform",Transform3D(home.basis,approach),duration*.15)
	t.tween_property(model,"position",home.origin+Vector3.UP*(.086 if holder==rack else lift),duration*.15)
	t.tween_property(model,"position",home.origin,duration*.08)
	t.tween_callback(_show_marker.bind(model))

func _show_marker(model:Node3D):
	if is_instance_valid(marker) and marker.get_parent()==model: marker.show()

func _replace_consumed(index:int):
	# Only rebuild the opened carton. Unrelated packages remain on their shelves.
	if is_instance_valid(marker): marker.free()
	var stock:Array=career.cold_stock
	if models.size()>stock.size():
		models[index].free()
		models.remove_at(index)
	else:
		models[index].free()
		models[index]=Parcels.product(_holder(int(stock[index].slot)),stock[index])
	_select_model()

func refresh(animate_from:=-1):
	finish_transfer()
	if is_instance_valid(marker): marker.free()
	if animate_from<0:
		for model in models: model.free()
		models.clear()
	var stock:Array=career.get("cold_stock",[])
	for i in range(models.size(),stock.size()):
		var model:=Parcels.product(_holder(int(stock[i].slot)),stock[i])
		models.append(model)
		if animate_from>=0:
			_slide_in(model,stock[i].id,.15+_spacing*(i-animate_from))

	_select_model()

func _select_model():
	selection=clampi(selection,0,maxi(0,models.size()-1))
	if not models.is_empty():
		marker=Label3D.new()
		marker.text="━"
		marker.modulate=Color("82ffdd")
		marker.pixel_size=.00083
		marker.font_size=52
		marker.no_depth_test=true
		marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		models[selection].add_child(marker)
		_mark_selected()
	panel.queue_redraw()

func _mark_selected():
	var slot:=int(career.cold_stock[selection].slot)
	var home:=Parcels.placement(career.cold_stock[selection])
	var offset:=Vector3(0,.006,-.047) if Orders.on_door(slot) else Vector3(0,-.006,.17-home.origin.z)
	marker.position=home.basis.inverse()*offset
	marker.visible=models[selection].transform.is_equal_approx(home)

func parked() -> bool:
	return career.get("delivery_order",{}).get("parked",false)

func _put_down():
	bag.global_transform=chamber.global_transform*Transform3D(Basis(Vector3.UP,-.14),Vector3(-.39,.015,.72))

func _park():
	if parked() and Orders.pickup(career):
		player._actor.parcel=bag
		player.notice("Пакет в руке · F распаковать")
	elif carrying() and Orders.park(career):
		player._actor.parcel=null
		_release_bag_hand()
		_move_bag(chamber.global_transform*Transform3D(Basis(Vector3.UP,-.14),Vector3(-.39,.015,.72)),.25)
		player.notice("Пакет оставлен у холодильника · Q поднять")
	else: return
	player.sound_effect("cloth",bag.global_position,-2.)
	player._collect_stations()
	panel.queue_redraw()

func interact(action:String):
	var stock:Array=career.get("cold_stock",[])
	if serving or _pending_action: return
	if Orders.Checkpoint.blocked(career):
		await _wait_for_step()
		if player.mode!="fridge": return
	if action=="park":
		finish_transfer()
		_park()
		return
	if action=="unpack" and carrying():
		var first:=stock.size()
		var count:=Orders.unpack(career)
		if count>0:
			_open_bag()
			player.sound_effect("cloth",bag.global_position,1.)
			_spacing=clampf(3.6/count,.41,.82)
			refresh(first)
			var settle:=create_tween()
			settle.tween_interval(.45)
			settle.tween_callback(player.sound_effect.bind("fridge_tray",chamber.global_position,1.))
		if not carrying():
			player._actor.parcel=null
			player.notice("Раскладываю покупки",.54+_spacing*count)
			_empty_bag=bag
			_fold=bag.create_tween()
			_fold.tween_interval(.15+_spacing*count)
			_fold.tween_property(bag,"scale",Vector3(.88,.09,.3),.24).set_trans(Tween.TRANS_QUAD)
			_fold.tween_callback(player.notice.bind("Заказ распакован"))
			_fold.tween_callback(_discard_bag)
			bag=null
		else:
			player.notice("Не помещается · T переставить · Q оставить пакет",3.)
	elif not stock.is_empty():
		match action:
			"next_item","prev_item":
				selection=posmod(selection+(1 if action=="next_item" else -1),stock.size())
				marker.reparent(models[selection],false)
				_mark_selected()
				panel.queue_redraw()
				player.notice(stock[selection].title,.7)
			"move_item","swap_door":
				_move_item(stock,action=="swap_door")
			"consume":
				_serve(stock[selection])
			"take_item":
				if Time.get_ticks_msec()>=confirm_until:
					confirm_until=Time.get_ticks_msec()+2200
					player.notice("Выбросить «%s»? Нажми X ещё раз"%stock[selection].title,2.2)
					return
				confirm_until=0
				var item:Dictionary=stock.pop_at(selection)
				player.sound_effect("cloth",chamber.global_position,-3.)
				player.notice("Выброшено · "+str(item.title))
				finish_transfer()
				_replace_consumed(selection)

func _move_item(stock:Array,swap_door:bool):
	var item:Dictionary=stock[selection]
	if swap_door and not Orders.energy_drink(item.id): return
	if not Orders.relocate(stock,selection,swap_door):
		player.notice("Нет другого места для этой упаковки")
		return
	finish_transfer()
	player.sound_effect("fridge_tray",chamber.global_position,-2.)
	var model:=models[selection]
	var old:=model.get_parent() as Node3D
	var holder:=_holder(int(item.slot))
	var home:=Parcels.placement(item)
	var bottle:=model.has_node("TwistOff")
	var out:=holder.to_local(old.to_global(_approach(old,model.position,bottle)))
	var raised:=holder.to_local(old.to_global(model.position+Vector3.UP*.086))
	if old!=holder: model.reparent(holder)
	model.name="Parcel_"+str(item.slot)
	var t:=model.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if old==rack: t.tween_property(model,"position",raised,.09)
	t.tween_property(model,"position",out,.12)
	t.tween_property(model,"transform",Transform3D(home.basis,_approach(holder,home.origin,bottle)),.14)
	if holder==rack: t.tween_property(model,"position",home.origin+Vector3.UP*.086,.1)
	t.tween_property(model,"position",home.origin,.14)
	t.tween_callback(_show_marker.bind(model))
	_transfers.append({"model":model,"home":home,"tween":t})
	_guide_item(model,item.id,0.,.48+(.09 if old==rack else 0.)+(.1 if holder==rack else 0.))
	_mark_selected()
	panel.queue_redraw()

func _serve(item:Dictionary):
	finish_transfer()
	var verb:=Orders.use_label(item.id)
	if verb.is_empty() or not Orders.consume(career,selection): return
	serving=true
	var drink:=verb=="Выпить"
	var model:=models[selection] as Node3D
	var origin:=model.global_position
	var portion:Node3D
	if drink:
		marker.free()
		models.remove_at(selection)
		model.reparent(self,true)
		portion=model
		_drink_parts=model.get_meta("beverage").duplicate()
		_drink_parts.root=model
		if _drink_parts.has("liquid"): _juice.setup(_drink_parts)
		if carrying():
			_release_bag_hand()
			_move_bag(chamber.global_transform*Transform3D(Basis.IDENTITY,Vector3(-.39,.015,.72)),.29)
	else:
		portion=Parcels.portion(self,item.id)
		portion.global_transform=Transform3D(chamber.global_basis,origin+Vector3.UP*.05)
	if drink: _select_model()
	else: _replace_consumed(selection)
	var t:=portion.create_tween()
	var pickup:=portion.global_transform
	var length:=2.08 if drink else (1.63 if Orders.shape(item.id).x==2 else 1.38)
	t.tween_method(_serve_pose.bind(portion,pickup,item.id,Orders.on_door(int(item.slot))),0.,1.,length)
	t.tween_callback(func():
		kitchen.right.hide()
		if drink:
			kitchen.left.hide()
			_drink_parts={}
		portion.queue_free()
		finish_consumption(item.id)
	)
	var sounds:=create_tween()
	sounds.tween_interval(length*.15)
	sounds.tween_callback(player.sound_effect.bind("can" if drink else "cloth",origin,-1.))
	if drink:
		sounds.tween_interval(length*.317)
		sounds.tween_callback(player.sound_effect.bind("tab" if _drink_parts.has("seal") else "crown",player.camera.global_position,-3.))
		sounds.tween_interval(length*.22)
		sounds.tween_callback(player.sound_effect.bind("drink",player.camera.global_position,-4.))

# Track the rim rather than rotating a can about its base. The wrist uses
# the same cylinder centre as the finger solver in Hand.
func _serve_pose(u:float,portion:Node3D,pickup:Transform3D,id:String,from_door:bool):
	var eye:Transform3D=player.camera.global_transform
	var drink:=not _drink_parts.is_empty()
	var bottle:=_drink_parts.has("liquid")
	var rolls:=Orders.shape(id).x==2
	var pizza:=Orders.shape(id).x==3
	var reach:=smoothstep(0.,.115,u)
	var clear:=smoothstep(.115,.24,u)
	var lift:=smoothstep(.21,.385,u)
	var bite:=smoothstep(.55,.69,u)*(1.-smoothstep(.80,.93,u))
	if rolls:
		bite+=smoothstep(.38,.47,u)*(1.-smoothstep(.48,.56,u))
	var lower:=smoothstep(.88,1.,u)
	var radius:=.033 if drink else (.021 if pizza or rolls else .044)
	var upright:=chamber.global_basis
	var height:=float(_drink_parts.get("lip",.0))
	var arc:=sin(PI*lift)
	var frame:=upright
	var held:=Vector3(.069,-.066,-.326)
	var lips:=Vector3(.014,-.079,-.070)
	var contact:=Vector3.ZERO
	var jaw:=.64
	if drink:
		var sip:=(1.87 if bottle else 1.71)+.056*sin(73.*u)
		var present:=smoothstep(.48,.60,u)
		frame=eye.basis*Basis(Vector3.RIGHT,.32+lerpf(.09,.0,present)+sip*bite)*Basis(Vector3.UP,.57*present if not bottle else .0)
		frame=upright.slerp(frame,lift)
		held=Vector3(.041,-.149 if bottle else -.134,-.352 if bottle else -.306)
		contact.y=float(_drink_parts.grip)
		jaw=.98
	elif pizza:
		frame=eye.basis*Basis.from_euler(Vector3(.91-.32*bite,.41-.25*bite,-.16))
		frame=upright.slerp(frame,lift)
		contact=Vector3(.026,-.006,-.047)
		lips.z-=.066
	elif rolls:
		frame=upright.slerp(eye.basis*Basis.from_euler(Vector3(.50,.18,-.045)),lift)
		contact=Vector3(.036,-.018,.0)
		lips.x=.024 if u<.56 else -.024
	else:
		frame=upright.slerp(eye.basis*Basis.from_euler(Vector3(.12+.26*bite,-.32+u*.36,.08)),lift)
		contact=Vector3(.029,-.006,-.013)
		lips.z-=.028
	var start:=pickup.origin+upright.z*(.34-chamber.to_local(pickup.origin).z)*clear
	start.y+=(.005 if bottle else .023)*clear
	if from_door:
		start=pickup.origin+Vector3.UP*.086*smoothstep(.115,.17,u)-rack.global_basis.z*.13*smoothstep(.17,.24,u)
		frame=pickup.basis.slerp(frame,clear)
	var presented:=eye*held
	var end:=presented.lerp(eye*lips-frame.y*height,bite)
	var pos:=start.lerp(end,lift)+Vector3.UP*.029*arc
	pos=pos.lerp(eye*Vector3(.18,-.50,-.22),lower)
	portion.global_transform=Transform3D(frame,pos)
	var palm:=frame*Basis(Vector3.UP,.27+.36*lift)*Basis(Vector3.BACK,-PI*.5)
	if not drink: palm=frame*Basis(Vector3.UP,.62)*Basis(Vector3.BACK,-1.14 if not pizza else -.49)
	var wrist:=portion.to_global(contact)-palm*Vector3(0,-.015-radius,-.076)
	wrist=(eye*Vector3(.22,-.42,-.22)).lerp(wrist,reach)
	wrist+=upright.z*.077*sin(PI*reach)
	var hand=kitchen.right
	hand.visible=reach>.001 and lower<.999
	hand.global_transform=Transform3D(palm,wrist)
	hand.set_grip_radius(radius)
	hand.grasp(smoothstep(.04,.115,u)*jaw,.15)
	var pole:=eye*Vector3(.315,-.33+.068*bite,-.08)
	hand.set_elbow(wrist+wrist.direction_to(pole)*.306)
	if drink:
		var time:=clampf(1.48+(u-.345)*5.65,0.,5.6)
		kitchen.open_delivery(player.camera,_drink_parts,time)
		if bottle: _juice.evaluate(time,frame)
		else: Fizz.sample(_drink_parts.brew,_drink_parts.flange,frame,time)
	elif rolls:
		portion.get_node("First").visible=u<.48
		portion.get_node("Second").visible=u<.756
	elif u>.765:
		portion.hide()

func finish_consumption(id:String):
	if Orders.Checkpoint.blocked(career): await _wait_for_step()
	serving=false
	var message:=Orders.apply_effect(career,id)
	intoxication=Orders.alcohol_level(career)
	panel.queue_redraw()
	condition_changed.emit()
	if intoxication>=Orders.BLACKOUT_LEVEL:
		if carrying(): _park()
		blackout.emit()
	else:
		player.notice(message,2.4)

func hint() -> String:
	if serving: return ""
	if carrying():
		var order:Dictionary=career.delivery_order
		var bag_items:Dictionary=order.get("bag",order.contents)
		var total:=0
		for n in bag_items.values(): total+=int(n)
		return "В пакете %d шт."%total
	if parked(): return "Пакет у холодильника · Q поднять"
	return ""
