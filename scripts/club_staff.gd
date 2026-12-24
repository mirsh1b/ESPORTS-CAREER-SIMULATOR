extends RefCounted

# Public roles and club inboxes are separate. A real person has one playable
# identity even if the club has a separate contact in LINK.
const Scouts = preload("res://scripts/club_scout_staff.gd")
const Catalog = preload("res://scripts/club_staff_catalog.gd")
const COACH_CLUBS := {
	"npc_0011":"VRS007", "npc_900073":"VRX", "npc_900077":"VRS005", "npc_900133":"VRS020"
}
const COACHES := {
	"POL":"balblna",
	"LBC":"BERRY",
	"NTH":"xenn",
	"VRS037":"kakafu",
	"VRS038":"tacitus",
	"VRS039":"enkay J",
	"VRS040":"Bfull",
	"VRS041":"Zote",
	"VRS042":"Hawk",
	"VRS043":"kapibe",
	"VRS044":"brain",
	"VRS045":"GUM",
	"VRS046":"PeTeRoOo",
	"VRS047":"jR",
	"VRS048":"coachi",
	"VNT":"TOBIZ",
	"CDF":"rikz",
	"ZHR":"coolio",
	"VRS020":"Xizt",
	"VRS021":"T.c",
	"VRS022":"mowzassa",
	"VRS023":"daps",
	"VRS024":"imd",
	"VRS025":"zakk",
	"VRS026":"RAiLWAY",
	"VRS027":"deLonge",
	"VRS028":"mou",
	"VRS029":"dephh",
	"VRS030":"Independent",
	"VRS031":"pita",
	"VRS032":"AZR",
	"VRS001":"sidde",
	"AUR":"XTQZZZ",
	"VRX":"zonic",
	"NVP":"hally",
	"VRS005":"B1ad3",
	"VRS006":"sycrone",
	"VRS007":"neo",
	"VRS008":"maaRaa",
	"VRS009":"Fabre",
	"VRS010":"maddened",
	"VRS012":"sAw",
	"VRS013":"flashie",
	"VRS014":"YouKnow",
	"VRS015":"ruggah",
	"VRS016":"dastan",
}

static func is_staff(id: String) -> bool:
	return Catalog.PEOPLE.has(id) or Scouts.is_scout(id)

static func coach_tag(person:Dictionary)->String:
	var tag:=staff_tag(person)
	return tag if job(person)=="Тренер" else ""

static func staff_tag(person:Dictionary)->String:
	if person.get("is_alias",false) or person.has("generation_v2"): return ""
	return str(Catalog.PEOPLE.get(str(person.get("id","")),{}).get("tag",""))

static func job(person:Dictionary)->String:
	return str(Catalog.PEOPLE.get(str(person.get("id","")),{}).get("job",""))

static func coach_id(tag:String)->String:
	return str(Catalog.COACH_IDS.get(tag,""))

static func assign(club:Dictionary,tag:String)->void:
	if not Scouts.STAFF.has(tag): return
	club["coach_id"]=coach_id(tag)
	club["scout_id"]=Scouts.PREFIX+tag

static func slots(tag:String)->Array:
	if not Scouts.STAFF.has(tag): return []
	var coach:=coach_id(tag)
	var scout:=str(Catalog.SCOUT_IDS.get(tag,""))
	return [
		{"id":coach,"job":"Тренер","name":COACHES[tag]} if not coach.is_empty() else {"job":"Тренер","name":"Нет данных"},
		{"id":Scouts.PREFIX+tag,"job":"Скаут","name":Catalog.PEOPLE[scout].name if not scout.is_empty() else "Отдел скаутинга","profile":scout}
	]
