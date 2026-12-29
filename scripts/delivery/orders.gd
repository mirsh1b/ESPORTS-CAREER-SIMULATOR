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
	if remaining(c)>0 or quote<=0 or total(index,amounts)!=quote or Housing.balance(c)<quote: return false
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
