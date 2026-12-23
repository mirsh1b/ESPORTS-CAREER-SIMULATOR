extends RefCounted

## Permanent jobs follow the club tag through promotions. A personal FACEIT
## account, a former playing position or an alias never defines a job.
const Scouts = preload("res://scripts/club_scout_staff.gd")
const PREFIX := "npc_coach_"
const COACH_CLUBS := {
	"npc_0011":"VRS007", "npc_900073":"VRX", "npc_900077":"VRS005", "npc_900133":"VRS020"
}
# The four catalog coaches retain their original FACEIT and LINK keys.
const COACHES := {
	"POL":"Денис Климов", "LBC":"Адам Вольский", "NTH":"Йонас Берг",
	"VRS036":"Магнус Лунд", "VRS037":"Максим Гайдук", "VRS038":"Бруно Матос",
	"VRS039":"Туомас Лехто", "VRS040":"Якуб Новак", "VRS041":"Хуан Соса",
	"VRS042":"Хенрик Даль", "VRS043":"Матеуш Лис", "VRS044":"Олег Громов",
	"VRS045":"Чэнь Бо", "VRS046":"Леон Бауэр", "VRS047":"Павел Кравец", "VRS048":"Тьяго Лима",
	"VNT":"Эрик Нюман", "CDF":"Лукас Нунес", "ZHR":"Андрей Мороз",
	"VRS020":"Xizt", "VRS021":"Вадим Левченко", "VRS022":"Диогу Силва",
	"VRS023":"Джеймс Прайс", "VRS024":"Маркус Кляйн", "VRS025":"Кайо Мело",
	"VRS026":"Илья Демидов", "VRS027":"Давид Риос", "VRS028":"Виктор Никифоров",
	"VRS029":"Крис Норт", "VRS030":"Оливер Хейл", "VRS031":"Петер Странд", "VRS032":"Мэтт Рид",
	"VRS001":"Педру Дуарте", "AUR":"Жюль Мартен", "VRX":"zonic", "NVP":"Сергей Власов",
	"VRS005":"B1ad3", "VRS006":"Финн Келлер", "VRS007":"neo", "VRS008":"Бат Эрдэнэ",
	"VRS009":"Керем Кая", "VRS010":"Богдан Ткач", "VRS011":"Андре Сантос",
	"VRS012":"Марко Томич", "VRS013":"Алекс Ривз", "VRS014":"Реми Лоран",
	"VRS015":"Расмус Фог", "VRS016":"Михаил Зорин"
}

static func is_staff(id: String) -> bool:
	if COACH_CLUBS.has(id) or Scouts.is_scout(id): return true
	return id.begins_with(PREFIX) and COACHES.has(id.trim_prefix(PREFIX))

static func coach_tag(person: Dictionary) -> String:
	if person.get("is_alias",false) or person.has("generation_v2"): return ""
	var id:=str(person.get("id",""))
	if id.begins_with(PREFIX) and is_staff(id): return id.trim_prefix(PREFIX)
	return str(COACH_CLUBS.get(id,""))

static func staff_tag(person:Dictionary)->String:
	var id:=str(person.get("id",""))
	if Scouts.is_scout(id) and not person.get("is_alias",false): return id.trim_prefix(Scouts.PREFIX)
	return coach_tag(person)

static func job(person:Dictionary)->String:
	return "Скаут" if Scouts.is_scout(str(person.get("id",""))) else "Тренер"

static func coach_id(tag: String) -> String:
	var existing: Variant=COACH_CLUBS.find_key(tag)
	return str(existing) if existing!=null else PREFIX+tag

static func assign(club: Dictionary,tag: String) -> void:
	if not COACHES.has(tag): return
	club["coach_id"]=coach_id(tag)
	club["scout_id"]=Scouts.PREFIX+tag

static func slots(tag: String) -> Array:
	if not COACHES.has(tag): return []
	return [
		{"id":coach_id(tag),"job":"Тренер","name":COACHES[tag]},
		{"id":Scouts.PREFIX+tag,"job":"Скаут","name":Scouts.STAFF[tag][0]}
	]
