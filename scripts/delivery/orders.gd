extends RefCounted

const Checkpoint = preload("res://scripts/identity_checkpoint.gd")
const Age = preload("res://scripts/player_age_ui.gd")
const Housing = preload("res://scripts/housing.gd")
const Calendar = preload("res://scripts/career_calendar.gd")

const PLACES := [
	{"title":"Жар", "category":"Бургеры", "accent":"ff9b50", "minutes":20, "fee":2, "items":["burger","double"]},
	{"title":"Печь №7", "category":"Пицца", "accent":"ff716b", "minutes":30, "fee":3, "items":["pizza","cheese"]},
	{"title":"Нори", "category":"Роллы", "accent":"55edda", "minutes":25, "fee":2, "items":["rolls","california"]},
	{"title":"Разряд", "category":"Энергетики", "accent":"d1f657", "minutes":10, "fee":1, "items":["energy","ice"], "adult":true},
	{"title":"Полночь", "category":"Сигареты и вейпы", "accent":"d096ff", "minutes":15, "fee":1, "items":["smoke","vape"], "adult":true},
	{"title":"Погреб", "category":"Алкоголь", "accent":"ffc273", "minutes":20, "fee":2, "items":["beer","wine"], "adult":true}
]
const ITEMS := {
	"burger":{"title":"Чизбургер", "detail":"Говядина, чеддер · 230 г", "price":6},
	"double":{"title":"Двойной с беконом", "detail":"Две котлеты, бекон · 360 г", "price":9},
	"pizza":{"title":"Пепперони", "detail":"Пепперони, моцарелла · 30 см", "price":11},
	"cheese":{"title":"Четыре сыра", "detail":"Сливочная основа · 30 см", "price":12},
	"rolls":{"title":"Филадельфия", "detail":"Лосось, сливочный сыр · 8 шт.", "price":10},
	"california":{"title":"Калифорния", "detail":"Краб, огурец, тобико · 8 шт.", "price":8},
	"energy":{"title":"Энергетик «Лайм»", "detail":"Газированный · 500 мл", "price":3},
	"ice":{"title":"Энергетик «Лёд»", "detail":"Без сахара · 500 мл", "price":4},
	"smoke":{"title":"Сигареты", "detail":"Пачка · 20 шт.", "price":5},
	"vape":{"title":"Вейп", "detail":"Одноразовый · 1 шт.", "price":12},
	"beer":{"title":"Светлое пиво", "detail":"Бутылка · 500 мл", "price":4},
	"wine":{"title":"Красное вино", "detail":"Бутылка · 750 мл", "price":14}
}

static func stamp(c: Dictionary) -> int:
	return int(c.get("day",1))*1440 + int(c.get("calendar",{}).get("minute",Calendar.MORNING))

static func remaining(c: Dictionary) -> int:
	return maxi(0,int(c.get("delivery_order",{}).get("arrival",0))-stamp(c))

static func restricted(c: Dictionary, place: Dictionary) -> bool:
	return place.get("adult",false) and Age.years(c,int(c.get("day",1)))<18

static func total(index: int, amounts: Array) -> int:
	if index<0 or index>=PLACES.size() or amounts.size()!=2: return 0
	var sum := 0
	for i in 2:
		if not amounts[i] is int or amounts[i]<0 or amounts[i]>9: return 0
		sum += amounts[i]*ITEMS[PLACES[index].items[i]].price
	return sum + int(PLACES[index].fee) if sum>0 else 0

# Only the latest receipt is needed. Its status follows the shared clock, even
# after closing the tab, crossing midnight or loading a previous checkpoint.
static func purchase(c: Dictionary, index: int, amounts: Array, quote: int, stage: Callable) -> bool:
	if Checkpoint.blocked(c) or c.get("_world_generation_active",false) or not stage.is_valid(): return false
	if remaining(c)>0 or quote<=0 or total(index,amounts)!=quote or Housing.balance(c)<quote: return false
	var place: Dictionary = PLACES[index]
	if restricted(c,place): return false
	var contents := {}
	for i in 2:
		if amounts[i]>0: contents[place.items[i]]=amounts[i]
	var previous: Variant = c.get("delivery_order")
	var before: Variant = c.pro_career.balance
	c.pro_career.balance = int(before) - quote
	c.delivery_order = {"place":place.title,"contents":contents,"paid":quote,"arrival":stamp(c)+place.minutes}
	if stage.call(c): return true
	c.pro_career.balance = before
	if previous==null: c.erase("delivery_order")
	else: c.delivery_order=previous
	return false
