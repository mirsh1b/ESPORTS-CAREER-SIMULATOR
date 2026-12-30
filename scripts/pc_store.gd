extends RefCounted
## Prices are cumulative. A direct jump costs the same as buying every step.
const Checkpoint=preload("res://scripts/identity_checkpoint.gd")
const PARTS:=["case","cpu","gpu","ram","ssd","board","power","cooling"]
const DEVICES:=["monitor","secondary","mouse","keyboard","pc","chair","desk"]
const MAX_TIER:=4
const SETUP_VERSION:=2
const PACKAGES:={1:"starter",2:"mono",3:"tournament",4:"pro"}
const PACKAGE_ITEMS:=["monitor","mouse","keyboard","chair","desk"]+PARTS
const PRO_ITEMS:=PACKAGE_ITEMS+["secondary"]
const TIERS:=["Базовый","Старт","Моно","Турнир","Профи"]
const PRODUCTS:={
	"monitor":["Основной монитор",[125,210,320,720],["23,8″ · 144 Гц","27″ · изогнутый · 180 Гц","34″ · 21∶9 · 240 Гц","31,5″ · OLED · 480 Гц"]],
	"secondary":["Второй монитор",[95,145,195,365],["21″ · вертикальный","22″ · вертикальный","23,8″ · вертикальный","27″ · вертикальный"]],
	"mouse":["Мышь",[25,45,70,145],["76 г · 1 000 Гц","IO Nova SE v2 · без провода","59 г · 4 000 Гц","47 г · 8 000 Гц"]],
	"keyboard":["Клавиатура",[45,79,115,235],["Механика · 100%","IO Type 68 Magnetic Pro","Линейная · 100%","Магнитная · 65%"]],
	"pc":["ПК в сборе",[],["Игровая сборка","Сборка «Моно»","Турнирная сборка","Флагманская сборка"]],
	"chair":["Кресло",[100,175,270,640],["Чёрно-красное · DXRacer","Чёрно-белый ковш","Высокая спинка","Чёрно-белый ковш · 4D"]],
	"desk":["Стол",[85,155,220,495],["Светлое дерево · стойка для микрофона","Белый · IO Color White XL","Сталь · световые панели","Белый · подсветка RGB"]],
	"case":["Корпус",[49,75,95,195],["Светлый корпус · красная подсветка","Тонированное стекло","Стекло · 3 вентилятора","Белая панорама · RGB"]],
	"cpu":["Процессор",[110,170,250,510],["6 ядер · 4,2 ГГц","6 ядер · 4,8 ГГц","8 ядер · 5,0 ГГц","16 ядер · 5,7 ГГц"]],
	"gpu":["Видеокарта",[190,320,490,1250],["8 ГБ · GDDR6","12 ГБ · GDDR6","16 ГБ · GDDR6X","24 ГБ · GDDR7"]],
	"ram":["Оперативная память",[42,69,96,215],["16 ГБ · 3 200 МГц","32 ГБ · 3 600 МГц","32 ГБ · 5 600 МГц","64 ГБ · 6 400 МГц"]],
	"ssd":["Накопитель",[35,59,85,220],["512 ГБ · NVMe","1 ТБ · NVMe","2 ТБ · NVMe","4 ТБ · NVMe"]],
	"board":["Материнская плата",[65,105,145,290],["Два слота памяти","Два разъёма M.2","Четыре слота памяти","Усиленное питание"]],
	"power":["Блок питания",[45,69,95,195],["550 Вт · бронза","650 Вт · бронза","750 Вт · золото","1 200 Вт · платина"]],
	"cooling":["Охлаждение",[25,45,69,165],["Башня · 4 трубки","Башня · 6 трубок","Двойной радиатор","Жидкостное · RGB"]]
}

static func equipment(c:Dictionary) -> Dictionary:
	var result:={}
	var saved:Variant=c.get("pc_setup",{})
	# Unversioned saves used 2 for Tournament and 3 for Pro. Translate on
	# read so a failed purchase or simply browsing never mutates the career.
	var legacy:bool=c.get("pc_setup_version")!=SETUP_VERSION
	if saved is Dictionary:
		for id in PRODUCTS:
			var value:Variant=saved.get(id)
			if id!="pc" and (value is int or value is float) and value>=1 and value<=(3 if legacy else MAX_TIER) and value==int(value):
				result[id]=int(value)+(1 if legacy and value>=2 else 0)
	return result

# The optional panel can be put away without selling it or losing upgrade credit.
static func installed(c:Dictionary) -> Dictionary:
	var gear:=equipment(c)
	if c.get("secondary_stored",false):gear.erase("secondary")
	return gear

static func toggle_secondary(c:Dictionary,stage:Callable) -> bool:
	if Checkpoint.blocked(c) or c.get("_world_generation_active",false) or not stage.is_valid():return false
	if not equipment(c).has("secondary"):return false
	var old:Variant=c.get("secondary_stored")
	c.secondary_stored=not bool(c.get("secondary_stored",false))
	if stage.call(c):return true
	if old==null:c.erase("secondary_stored")
	else:c.secondary_stored=old
	return false

static func level(gear:Dictionary,id:String) -> int:
	if id!="pc":return int(gear.get(id,0))
	var lowest:=MAX_TIER
	for part in PARTS:lowest=mini(lowest,int(gear.get(part,0)))
	return lowest

static func has_pc(gear:Dictionary) -> bool:
	for part in PARTS:
		if gear.has(part):return true
	return false

static func package_items(tier:int) -> Array:
	return PRO_ITEMS if tier==4 else PACKAGE_ITEMS

static func price(gear:Dictionary,id:String,target:int) -> int:
	if PACKAGES.get(target)==id:
		var amount:=0
		for part in package_items(target):amount+=price(gear,part,target)
		return amount
	if not PRODUCTS.has(id) or target<1 or target>MAX_TIER or level(gear,id)>=target:return 0
	if id=="pc":
		var total:=0
		for part in PARTS:total+=price(gear,part,target)
		return total
	var prices:Array=PRODUCTS[id][1]
	var installed:=level(gear,id)
	return int(prices[target-1])-(int(prices[installed-1]) if installed>0 else 0)

static func purchase(c:Dictionary,id:String,target:int,quote:int,stage:Callable) -> bool:
	if Checkpoint.blocked(c) or c.get("_world_generation_active",false):return false
	var gear:=equipment(c)
	var cost:=price(gear,id,target)
	var wallet:Dictionary=c.get("pro_career",{})
	var balance:=int(wallet.get("balance",0))
	if cost<=0 or cost!=quote or cost>balance or not stage.is_valid():return false
	var old:Variant=c.get("pc_setup")
	var version:Variant=c.get("pc_setup_version")
	var old_stored:Variant=c.get("secondary_stored")
	if id=="secondary":c.erase("secondary_stored")
	var keys:Array=package_items(target) if PACKAGES.get(target)==id else (PARTS if id=="pc" else [id])
	for key in keys:
		gear[key]=maxi(target,level(gear,key))
	c.pc_setup=gear
	c.pc_setup_version=SETUP_VERSION
	wallet.balance=balance-cost
	if stage.call(c):return true
	wallet.balance=balance
	if old_stored!=null:c.secondary_stored=old_stored
	if version==null:c.erase("pc_setup_version")
	else:c.pc_setup_version=version
	if old==null:c.erase("pc_setup")
	else:c.pc_setup=old
	return false
