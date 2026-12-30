extends RefCounted

const Checkpoint = preload("res://scripts/identity_checkpoint.gd")
const Age = preload("res://scripts/player_age_ui.gd")
const Housing = preload("res://scripts/housing.gd")
const Calendar = preload("res://scripts/career_calendar.gd")

const PLACES := [
	{"title":"Вкусно — и точка", "category":"Бургеры", "accent":"ff9b50", "minutes":20, "fee":2, "items":["burger","double","chicken","special"]},
	{"title":"Додо Пицца", "category":"Пицца", "accent":"ff716b", "minutes":30, "fee":3, "items":["pizza","cheese","dodo","cheesy"]},
	{"title":"Суши Мастер", "category":"Роллы", "accent":"55edda", "minutes":25, "fee":2, "items":["rolls","california","baked","sesame"]},
	{"title":"Разряд", "category":"Энергетики", "accent":"d1f657", "minutes":10, "fee":1, "items":["energy","orange","ultra","berry"], "adult":true},
	{"title":"Полночь", "category":"Сигареты и вейпы", "accent":"d096ff", "minutes":15, "fee":1, "items":["smoke","don","vape","plus"], "adult":true},
	{"title":"Погреб", "category":"Алкоголь", "accent":"ffc273", "minutes":20, "fee":2, "items":["beer","cherry","baltika","zhiguli"], "adult":true}
]
const ITEMS := {
	"burger":{"title":"Биг Хит", "detail":"Говядина, салат, сыр", "price":6},
	"double":{"title":"Двойной Чизбургер", "detail":"Две котлеты, сыр, огурцы", "price":9},
	"chicken":{"title":"Чикен Премьер", "detail":"Курица, томат, салат", "price":5},
	"special":{"title":"Биг Спешиал", "detail":"Говядина, томат, лук", "price":10},
	"pizza":{"title":"Пепперони", "detail":"Пепперони, моцарелла · 30 см", "price":11},
	"cheese":{"title":"Четыре сыра", "detail":"Блю чиз, чеддер · 30 см", "price":12},
	"dodo":{"title":"Додо", "detail":"Бекон, перец, грибы · 30 см", "price":13},
	"cheesy":{"title":"Сырный цыплёнок", "detail":"Курица, сырный соус · 30 см", "price":10},
	"rolls":{"title":"Филадельфия классика", "detail":"Лосось, сливочный сыр · 8 шт.", "price":10},
	"california":{"title":"Калифорния классика", "detail":"Краб-микс, масаго · 8 шт.", "price":8},
	"baked":{"title":"Запечённая филадельфия", "detail":"Лосось, соус унаги · 8 шт.", "price":11},
	"sesame":{"title":"Калифорния в кунжуте", "detail":"Огурец, кунжут · 8 шт.", "price":7},
	"energy":{"title":"Flash Up Оригинал", "detail":"Энергетик · 450 мл", "price":3},
	"orange":{"title":"Flash Up Апельсиновый ритм", "detail":"Энергетик · 450 мл", "price":4},
	"ultra":{"title":"Flash Up Ultra Energy", "detail":"Энергетик · 450 мл", "price":4},
	"berry":{"title":"Flash Up Гранат и малина", "detail":"Энергетик · 450 мл", "price":4},
	"smoke":{"title":"Ява Золотая", "detail":"Сигареты · 20 шт.", "price":5},
	"don":{"title":"Донской табак", "detail":"Сигареты · 20 шт.", "price":4},
	"vape":{"title":"BRUSKO Minican 3", "detail":"Вейп · фиолетовый", "price":12},
	"plus":{"title":"BRUSKO Minican Plus", "detail":"Вейп · серебристый", "price":14},
	"beer":{"title":"Garage Лимон", "detail":"Пивной напиток · 400 мл", "price":4},
	"cherry":{"title":"Garage Чёрная вишня", "detail":"Пивной напиток · 440 мл", "price":4},
	"baltika":{"title":"Балтика №3", "detail":"Светлое пиво · 450 мл", "price":3},
	"zhiguli":{"title":"Жигулёвское", "detail":"Светлое пиво · 450 мл", "price":3}
}

# Receipts saved before the branded catalogue used generic product names.
const LEGACY_TITLES := {
	"burger":"Чизбургер", "double":"Двойной с беконом", "rolls":"Филадельфия",
	"california":"Калифорния", "energy":"Энергетик «Лайм»", "ice":"Энергетик «Лёд»",
	"smoke":"Сигареты", "vape":"Вейп", "beer":"Светлое пиво", "wine":"Красное вино"
}

static func receipt_title(order: Dictionary, id: String) -> String:
	return order.get("titles",{}).get(id,LEGACY_TITLES.get(id,ITEMS.get(id,{}).get("title",id)))

static func empty_basket(index: int) -> Array:
	var result := []
	result.resize(PLACES[index].items.size())
	result.fill(0)
	return result

static func stamp(c: Dictionary) -> int:
	return int(c.get("day",1))*1440 + int(c.get("calendar",{}).get("minute",Calendar.MORNING))

# Keep the original middle and bottom shelf anchors in saved careers.
const SHELVES := [12,0,6]
const SHELF_CAPACITY := 18
const DOOR_CAPACITY := 5
const CAPACITY := SHELF_CAPACITY + DOOR_CAPACITY

static func energy_drink(id:String) -> bool:
	return id in PLACES[3].items or id=="ice"

static func on_door(slot:int) -> bool:
	return slot>=SHELF_CAPACITY and slot<CAPACITY

static func pending(c:Dictionary) -> bool:
	var order:Dictionary=c.get("delivery_order",{})
	return not order.get("unpacked",false) and not order.get("contents",{}).is_empty()

static func carrying(c:Dictionary) -> bool:
	return pending(c) and c.delivery_order.get("held",false)

static func shape(id:String) -> Vector2i:
	if id in PLACES[1].items: return Vector2i(3,2)
	if id in PLACES[2].items: return Vector2i(2,1)
	return Vector2i.ONE

# Wire shelves, each three columns by two rows. Persist anchors so
# taking one item never shifts the rest of the shelf.
static func cells(id:String, slot:int) -> Array:
	if slot<0 or slot>=CAPACITY: return []
	if on_door(slot): return [slot] if energy_drink(id) else []
	var size:=shape(id)
	if slot%3+size.x>3 or (slot/3)%2+size.y>2: return []
	var result:=[]
	for y in size.y:
		for x in size.x:
			result.append(slot+y*3+x)
	return result

static func occupied(stock:Array) -> Array:
	var used:=[]
	for item in stock:
		used.append_array(cells(item.id,int(item.slot)))
	return used

static func find_slot(id:String, used:Array) -> int:
	# Reserve the narrow door rack for cans. Fill the back rows first.
	if energy_drink(id):
		for slot in range(SHELF_CAPACITY,CAPACITY):
			if slot not in used: return slot
	for slot in [15,16,17,12,13,14,3,4,5,0,1,2,9,10,11,6,7,8]:
		var footprint:=cells(id,slot)
		if not footprint.is_empty() and not footprint.any(func(i): return i in used):
			return slot
	return -1

static func pickup(c:Dictionary) -> bool:
	if not pending(c) or remaining(c)>0 or carrying(c) or Checkpoint.blocked(c): return false
	c.delivery_order.erase("parked")
	c.delivery_order.held=true
	return true

static func park(c:Dictionary) -> bool:
	if not carrying(c) or Checkpoint.blocked(c): return false
	c.delivery_order.held=false
	c.delivery_order.parked=true
	return true

static func relocate(stock:Array,index:int,swap_door:=false) -> bool:
	if index<0 or index>=stock.size(): return false
	var others:=stock.duplicate()
	var item:Dictionary=others.pop_at(index)
	var used:=occupied(others)
	var was_on_door:=on_door(int(item.slot))
	for step in range(1,CAPACITY):
		var slot:=(int(item.slot)+step)%CAPACITY
		if swap_door and on_door(slot)==was_on_door: continue
		var footprint:=cells(item.id,slot)
		if not footprint.is_empty() and not footprint.any(func(i): return i in used):
			item.slot=slot
			return true
	return false

static func use_label(id:String) -> String:
	if id in PLACES[4].items: return ""
	if id in PLACES[3].items or id in PLACES[5].items or id in ["ice","wine"]: return "Выпить"
	return "Съесть"

const BLACKOUT_MINUTES := 480
const BLACKOUT_LEVEL := 6
const SOBER_INTERVAL := 60

static func alcohol_level(c:Dictionary) -> int:
	var remaining:=int(c.get("sober_at",0))-stamp(c)
	return clampi(ceili(float(remaining)/SOBER_INTERVAL),0,BLACKOUT_LEVEL)

static func alcohol(id:String) -> bool:
	return id in PLACES[5].items or id in ["wine","garage"]

static func relief(id:String) -> int:
	if id in PLACES[0].items: return 12
	if id in PLACES[1].items: return 5
	if id in PLACES[2].items: return 4
	return 0

static func effect_hint(c:Dictionary,id:String) -> String:
	if alcohol(id):
		return "Ещё одна — потеря сознания" if alcohol_level(c)>=5 else "Опьянение  %d / 6"%alcohol_level(c)
	if relief(id)>0: return "Усталость  −%d за порцию"%relief(id)
	return "Энергия  +25   ·   Бодрость  2 ч"

static func apply_effect(c:Dictionary,id:String) -> String:
	if alcohol(id):
		c.sober_at=maxi(stamp(c),int(c.get("sober_at",0)))+SOBER_INTERVAL
		return effect_hint(c,id)
	if id in PLACES[3].items or id in ["ice","flash"]:
		Calendar.add_energy(c,25)
		Calendar.state(c)["alert_minutes"]=120
		Calendar.sync_sleep_debt(c)
		return effect_hint(c,id)
	if relief(id)==0: return ""
	var condition:=Calendar.Form.ensure(c)
	var before:=float(condition.fatigue)
	var floor_value:=Calendar.Form.minimum_fatigue(Calendar.Form.strain(condition))
	condition.fatigue=minf(before,maxf(floor_value,before-relief(id)))
	return "Усталость  %.1f → %.1f"%[before,condition.fatigue]

static func portions(item:Dictionary) -> int:
	return int(item.get("portions",4 if shape(item.id).x>1 else 1))

static func consume(c:Dictionary,index:int) -> bool:
	var stock:Array=c.get("cold_stock",[])
	if index<0 or index>=stock.size() or Checkpoint.blocked(c): return false
	var item:Dictionary=stock[index]
	if use_label(item.id).is_empty(): return false
	if portions(item)>1:
		item.portions=portions(item)-1
	else:
		stock.remove_at(index)
	return true

static func unpack(c:Dictionary) -> int:
	if not carrying(c) or remaining(c)>0 or Checkpoint.blocked(c): return 0
	var order:Dictionary=c.delivery_order
	var bag:Dictionary=order.get("bag",order.contents).duplicate()
	var stock:Array=c.get("cold_stock",[])
	var used:=occupied(stock)
	var added:=0
	for id in bag.keys():
		bag[id]=int(bag[id]) # JSON restores quantities as floats.
		while bag[id]>0:
			var slot:=find_slot(id,used)
			if slot<0: break
			stock.append({"id":id,"slot":slot,"title":receipt_title(order,id)})
			used.append_array(cells(id,slot))
			bag[id]-=1
			added+=1
		if bag[id]==0: bag.erase(id)
	c.cold_stock=stock
	order.bag=bag
	order.unpacked=bag.is_empty()
	order.held=not order.unpacked
	return added

static func remaining(c: Dictionary) -> int:
	return maxi(0,int(c.get("delivery_order",{}).get("arrival",0))-stamp(c))

static func restricted(c: Dictionary, place: Dictionary) -> bool:
	return place.get("adult",false) and Age.years(c,int(c.get("day",1)))<18

static func total(index: int, amounts: Array) -> int:
	if index<0 or index>=PLACES.size() or amounts.size()!=PLACES[index].items.size(): return 0
	var sum := 0
	for i in amounts.size():
		if not amounts[i] is int or amounts[i]<0 or amounts[i]>9: return 0
		sum += amounts[i]*ITEMS[PLACES[index].items[i]].price
	return sum + int(PLACES[index].fee) if sum>0 else 0

# Only the latest receipt is needed. Its status follows the shared clock, even
# after closing the tab, crossing midnight or loading a previous checkpoint.
static func purchase(c: Dictionary, index: int, amounts: Array, quote: int, stage: Callable) -> bool:
	if Checkpoint.blocked(c) or c.get("_world_generation_active",false) or not stage.is_valid(): return false
	if pending(c) or quote<=0 or total(index,amounts)!=quote or Housing.balance(c)<quote: return false
	var place: Dictionary = PLACES[index]
	if restricted(c,place): return false
	var contents := {}
	var titles := {}
	for i in amounts.size():
		if amounts[i]>0:
			var id: String=place.items[i]
			contents[id]=amounts[i]
			titles[id]=ITEMS[id].title
	var previous: Variant = c.get("delivery_order")
	var before: Variant = c.pro_career.balance
	c.pro_career.balance = int(before) - quote
	c.delivery_order = {"place":place.title,"contents":contents,"titles":titles,"paid":quote,"arrival":stamp(c)+place.minutes}
	if stage.call(c): return true
	c.pro_career.balance = before
	if previous==null: c.erase("delivery_order")
	else: c.delivery_order=previous
	return false
