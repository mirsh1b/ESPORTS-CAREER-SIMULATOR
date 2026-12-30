extends Node3D
const Orders=preload("res://scripts/delivery/orders.gd")
const Parcels=preload("res://apartment_preview/kitchen/parcels.gd")

var career:Dictionary
var player
var chamber:Node3D
var bag:Node3D
var shelf:Node3D
var selection:=0
var marker:Label3D

func setup(room:Node3D,c:Dictionary):
	career=c
	player=room.get_node("Player")
	player.delivery=self
	chamber=room.get_node("Kitchen/Polar/ColdStore")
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
	if Orders.carrying(career):
		player._actor.parcel=bag
	player._collect_stations()
	player.notice("Пакет в руке · отнеси к холодильнику" if carrying() else "Курьер оставил пакет у входной двери",4.)

func carrying() -> bool:
	return is_instance_valid(bag) and Orders.carrying(career)

func get_apt_station() -> Dictionary:
	if not is_instance_valid(bag) or carrying(): return {}
	return {"id":"parcel","label":"Взять пакет","target":global_position+Vector3.UP*.29,"radius":2.04}

func apt_interact(actor:Node3D) -> bool:
	if actor!=player or not is_instance_valid(bag) or not Orders.pickup(career): return false
	player._actor.parcel=bag
	player.sound_effect("cloth",global_position,-3.)
	player.notice("Отнеси пакет к холодильнику · E открыть · F распаковать",4.)
	return true

func refresh(animate_from:=-1):
	if is_instance_valid(shelf): shelf.free()
	shelf=Node3D.new()
	chamber.add_child(shelf)
	var stock:Array=career.get("cold_stock",[])
	chamber.get_node("Pantry").visible=not career.has("cold_stock")
	selection=clampi(selection,0,maxi(0,stock.size()-1))
	for i in stock.size():
		var model:=Parcels.product(shelf,stock[i])
		if animate_from>=0 and i>=animate_from:
			var home:=model.position
			model.position.z+=.18
			model.hide()
			var t:=model.create_tween()
			t.tween_interval(.12*(i-animate_from))
			t.tween_callback(model.show)
			t.tween_property(model,"position",home,.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if not stock.is_empty():
		marker=Label3D.new()
		marker.text="▼"
		marker.modulate=Color("82ffdd")
		marker.pixel_size=.00085
		marker.font_size=42
		marker.no_depth_test=true
		marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		shelf.get_child(selection).add_child(marker)
		marker.position.y=.115

func interact(action:String):
	var stock:Array=career.get("cold_stock",[])
	if Orders.Checkpoint.blocked(career): return
	if action=="unpack" and carrying():
		var first:=stock.size()
		var count:=Orders.unpack(career)
		if count>0:
			player.sound_effect("fridge_tray",chamber.global_position,-3.)
			refresh(first)
		if not carrying():
			player._actor.parcel=null
			bag.queue_free()
			bag=null
			player.notice("Заказ распакован · на полках %d из 12 мест занято"%Orders.occupied(career.cold_stock).size())
		else:
			player.notice("Не хватает места · X выбросить выбранное · F продолжить",3.)
	elif not stock.is_empty():
		if action=="next_item":
			selection=(selection+1)%stock.size()
			marker.reparent(shelf.get_child(selection),false)
		elif action=="take_item":
			var item:Dictionary=stock.pop_at(selection)
			player.sound_effect("cloth",chamber.global_position,-3.)
			player.notice("Убрано с полки · "+str(item.title))
			refresh()

func hint() -> String:
	var stock:Array=career.get("cold_stock",[])
	var result:="Занято %d/12"%Orders.occupied(stock).size()
	if carrying():
		var order:Dictionary=career.delivery_order
		var amount:=0
		for n in order.get("bag",order.contents).values(): amount+=int(n)
		result+="   ·   F распаковать (%d)"%amount
	if not stock.is_empty():
		var item:Dictionary=stock[selection]
		result+="   ·   R выбор  %s   ·   X выбросить"%item.title
	return result
