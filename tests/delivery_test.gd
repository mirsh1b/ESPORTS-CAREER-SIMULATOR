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
	before=loaded.duplicate(true)
	assert(not Orders.purchase(loaded,3,[1,0,0,0],4,reject))
	assert(loaded==before)
	assert(Orders.purchase(loaded,3,[1,0,0,0],4,accept))
	assert(loaded.pro_career.balance==20 and Orders.remaining(loaded)==10)
	assert(Orders.receipt_title(loaded.delivery_order,"energy")=="Flash Up Оригинал")
	assert(Orders.receipt_title({"contents":{"wine":1}},"wine")=="Красное вино")
	assert(Orders.receipt_title({"contents":{"energy":1}},"energy")=="Энергетик «Лайм»")
	assert(Orders.total(5,[1,1,1,1])==16)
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
	print("PASS delivery: catalog, quotes, funds, age, rollback, persistence and midnight")
	quit()
