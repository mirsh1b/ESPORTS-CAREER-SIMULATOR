extends SceneTree
const Orders=preload("res://scripts/delivery/orders.gd")

func _initialize() -> void:
	var c:={"day":42,"calendar":{"minute":1430},"pro_career":{"balance":50}}
	var before:=c.duplicate(true)
	var accept:=func(_c):return true
	var reject:=func(_c):return false
	assert(Orders.total(0,[1,2,0,0])==26)
	for bad in [[],[0,0],[1,0],[0,0,0,0],[1,-1,0,0],[0,10,0,0],[1.5,0,0,0],[0,0,1],[0,0,0,10]]:
		assert(Orders.total(0,bad)==0)
	assert(Orders.total(-1,[1,0,0,0])==0)
	assert(not Orders.purchase(c,0,[1,2,0,0],25,accept))
	assert(not Orders.purchase(c,0,[9,9,0,0],137,accept))
	assert(not Orders.purchase(c,0,[1,2,0,0],26,reject))
	assert(not Orders.purchase(c,4,[1,0,0,0],6,accept))
	assert(c==before)
	c.development={"birth_day":-5000}
	for index in range(3,6):
		assert(not Orders.purchase(c,index,[1,0,0,0],Orders.total(index,[1,0,0,0]),accept))
	c.development.birth_day=-8000
	Orders.Checkpoint.begin(c)
	assert(not Orders.purchase(c,0,[1,2,0,0],26,accept))
	Orders.Checkpoint.finish(c)
	assert(Orders.purchase(c,0,[1,2,0,0],26,accept))
	assert(c.pro_career.balance==24 and Orders.remaining(c)==20)
	assert(c.delivery_order.contents=={"burger":1,"double":2})
	assert(not Orders.purchase(c,3,[1,0,0,0],4,accept))
	var loaded: Dictionary=JSON.parse_string(JSON.stringify(c))
	loaded.day=43
	loaded.calendar.minute=9
	assert(Orders.remaining(loaded)==1)
	loaded.calendar.minute=10
	assert(Orders.remaining(loaded)==0)
	assert(not Orders.purchase(loaded,3,[1,0,0,0],4,accept))
	assert(Orders.unpack(loaded)==0 and Orders.pickup(loaded))
	assert(not Orders.pickup(loaded))
	assert(Orders.unpack(loaded)==3 and Orders.unpack(loaded)==0)
	assert(loaded.cold_stock.size()==3 and not Orders.pending(loaded))
	var full:=loaded.duplicate(true)
	full.cold_stock=[]
	full.delivery_order={"contents":{"pizza":4},"arrival":0}
	assert(Orders.pickup(full) and Orders.unpack(full)==3)
	assert(Orders.occupied(full.cold_stock).size()==Orders.SHELF_CAPACITY)
	assert(Orders.unpack(full)==0 and full.delivery_order.bag=={"pizza":1})
	full.cold_stock.remove_at(0)
	assert(Orders.unpack(full)==1 and not Orders.pending(full))
	assert(Orders.find_slot("rolls",[1,4,7,10,13,16])==-1)
	assert(Orders.cells("pizza",12)==[12,13,14,15,16,17])
	assert(Orders.cells("pizza",18).is_empty() and Orders.cells("beer",18).is_empty())
	assert(Orders.cells("energy",23).is_empty() and Orders.cells("burger",-1).is_empty())
	full.delivery_order={"contents":{"energy":6},"arrival":0}
	assert(Orders.pickup(full) and Orders.unpack(full)==5)
	assert(Orders.occupied(full.cold_stock).size()==Orders.CAPACITY)
	assert(full.delivery_order.bag=={"energy":1})
	assert(not Orders.relocate(full.cold_stock,3))
	var restored:Dictionary=JSON.parse_string(JSON.stringify(full))
	assert(Orders.consume(restored,3) and Orders.unpack(restored)==1)
	assert(Orders.occupied(restored.cold_stock).size()==Orders.CAPACITY)
	assert(Orders.find_slot("energy",[18,19,20,21,22])==15)
	print("PASS fridge: three shelves, door-only cans, overflow and reload")
	before=loaded.duplicate(true)
	assert(not Orders.purchase(loaded,3,[1,0,0,0],4,reject))
	assert(loaded==before)
	assert(Orders.purchase(loaded,3,[1,0,0,0],4,accept))
	assert(loaded.pro_career.balance==20 and Orders.remaining(loaded)==10)
	assert(Orders.receipt_title(loaded.delivery_order,"energy")=="Flash Up Оригинал")
	assert(Orders.receipt_title({"contents":{"wine":1}},"wine")=="Красное вино")
	assert(Orders.receipt_title({"contents":{"energy":1}},"energy")=="Энергетик «Лайм»")
	assert(Orders.total(5,[1,1,1,1])==16)
	var inventory:={"cold_stock":[{"id":"pizza","slot":0},{"id":"rolls","slot":6},{"id":"burger","slot":8}]}
	assert(Orders.relocate(inventory.cold_stock,0) and inventory.cold_stock[0].slot==12)
	inventory.cold_stock.append({"id":"burger","slot":0})
	assert(not Orders.relocate(inventory.cold_stock,0))
	inventory.cold_stock.pop_back()
	assert(Orders.relocate(inventory.cold_stock,1))
	assert(Orders.occupied(inventory.cold_stock).size()==9)
	for portion in 3:
		assert(Orders.consume(inventory,0))
		assert(Orders.portions(inventory.cold_stock[0])==3-portion)
	assert(Orders.consume(inventory,0) and inventory.cold_stock.size()==2)
	assert(Orders.consume(inventory,1) and inventory.cold_stock.size()==1)
	assert(not Orders.consume(inventory,1))
	var seen := {}
	for index in Orders.PLACES.size():
		var place: Dictionary=Orders.PLACES[index]
		assert(place.items.size()==4)
		var basket:=Orders.empty_basket(index)
		basket.fill(1)
		var copy:=before.duplicate(true)
		copy.pro_career.balance=100
		var amount:=Orders.total(index,basket)
		assert(Orders.purchase(copy,index,basket,amount,accept))
		assert(copy.delivery_order.contents.size()==4 and copy.pro_career.balance==100-amount)
		for id in place.items:
			assert(not seen.has(id))
			seen[id]=true
			assert(Orders.receipt_title(copy.delivery_order,id)==Orders.ITEMS[id].title)
			assert(Orders.ITEMS.has(id) and ResourceLoader.exists("res://assets/delivery/"+id+".webp"))
	assert(seen.size()==24)
	for index in [0,1,2,3,5]:
		for id in Orders.PLACES[index].items:
			var career:={"day":1,"calendar":{"minute":1430,"energy":80},"condition":{"fatigue":55.0}}
			Orders.apply_effect(career,id)
			if index<3:
				assert(career.condition.fatigue==55.-[12,5,4][index])
				career.condition.strain=60.
				career.condition.fatigue=13.
				Orders.apply_effect(career,id)
				assert(career.condition.fatigue==12.)
			elif index==3:
				assert(career.calendar.energy==100 and career.calendar.alert_minutes==120)
				Orders.apply_effect(career,id)
				assert(career.calendar.alert_minutes==120 and career.condition.fatigue==55.)
			else:
				assert(career.condition.fatigue==55. and career.calendar.energy==80)
				var saved:Dictionary=JSON.parse_string(JSON.stringify(career))
				saved.day=2
				saved.calendar.minute=49
				assert(Orders.alcohol_level(saved)==1)
				saved.calendar.minute=50
				assert(Orders.alcohol_level(saved)==0)
	print("PASS delivery: catalog, quotes, funds, age, rollback, persistence and midnight")
	quit()
