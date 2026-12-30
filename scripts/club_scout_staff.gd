extends RefCounted

# Persistent club contact keys are independent of employee accounts.
const Data = preload("res://scripts/game_data.gd")
const Method = preload("res://scripts/club_scout_method.gd")
const PREFIX := "npc_scout_"
const STYLES := [
	{"job":"Скаут-аналитик","focus":"Стабильность","work":"Сравниваю целые серии. После удачной карты всегда открываю две худшие: там обычно видно куда больше.","tip":"Посмотри, что меняется на твоих слабых картах. Для меня важнее поднять нижнюю планку, чем ещё раз побить личный рекорд."},
	{"job":"Скаут по составу","focus":"Роль в пятёрке","work":"Разбираю, как игрок впишется в пятёрку. Два сильных игрока на одной позиции не решат проблему на другой.","tip":"Покажи несколько карт подряд в своей роли. Если прыгать между позициями, трудно понять, в чём на тебя можно положиться."},
	{"job":"Скаут развития","focus":"Динамика формы","work":"Ищу игроков, у которых вчерашняя слабость перестала быть проблемой. Сопоставляю последние игры с предыдущей серией.","tip":"Сравни свои последние матчи с тем, как играл месяц назад. Разница заметна на дистанции, а не по одной победе."},
	{"job":"Турнирный скаут","focus":"Уровень соперников","work":"Смотрю официальные матчи и силу соперников. Иногда хорошее поражение даёт мне больше информации, чем лёгкий финал.","tip":"Не прячь неудачные карты против сильных команд. Именно по таким сериям понятнее, к какому уровню ты готов."}
]
# Team inboxes retain their save keys and gameplay preferences. Personal
# profiles are linked only when a public scouting role is documented.
const Catalog=preload("res://scripts/club_staff_catalog.gd")
const STAFF := {
	"BCG":["Скаутинг · BC.Game",0,12,null,3],
	"POL":["Скаутинг · K27",2,11,null,4],
	"LBC":["Скаутинг · 9INE",0,9,null,0],
	"NTH":["Скаутинг · BIG",1,10,null,7],
	"VRS036":["Скаутинг · ECSTATIC",3,12,null,6],
	"VRS037":["Скаутинг · Monte",0,10,null,8],
	"VRS038":["Скаутинг · Fluxo",2,13,null,1],
	"VRS039":["Скаутинг · ENCE",1,8,null,10],
	"VRS040":["Скаутинг · SINNERS",3,11,null,2],
	"VRS041":["Скаутинг · BESTIA",2,12,null,9],
	"VRS042":["Скаутинг · Alliance",0,8,null,2],
	"VRS043":["Скаутинг · Friendly Campers",1,10,null,6],
	"VRS044":["Скаутинг · CYBERSHOKE",3,12,null,7],
	"VRS045":["Скаутинг · Lynn Vision",0,8,null,6],
	"VRS046":["Скаутинг · Oramond",2,11,null,10],
	"VRS047":["Скаутинг · Inner Circle",1,9,null,3],
	"VRS048":["Скаутинг · Sharks",3,13,null,0],
	"VNT":["Скаутинг · HEROIC",1,9,null,5],
	"CDF":["Скаутинг · paiN",3,13,null,1],
	"ZHR":["Скаутинг · FUT",2,10,null,6],
	"VRS020":["Скаутинг · Ninjas in Pyjamas",0,8,null,9],
	"VRS021":["Скаутинг · Passion UA",1,11,null,0],
	"VRS022":["Скаутинг · SAW",3,12,null,3],
	"VRS023":["Скаутинг · NRG",0,12,null,10],
	"VRS024":["Скаутинг · GamerLegion",2,10,null,11],
	"VRS025":["Скаутинг · Imperial",1,13,null,9],
	"VRS026":["Скаутинг · BetBoom",0,11,null,5],
	"VRS027":["Скаутинг · Gentle Mates",3,10,null,8],
	"VRS028":["Скаутинг · HOTU",2,9,null,7],
	"VRS029":["Скаутинг · M80",3,12,null,11],
	"VRS030":["Скаутинг · fnatic",1,10,null,2],
	"VRS031":["Скаутинг · EYEBALLERS",0,8,null,4],
	"VRS032":["Скаутинг · FlyQuest",2,9,null,8],
	"VRS001":["Скаутинг · FURIA",3,12,null,9],
	"AUR":["Скаутинг · Vitality",0,9,null,3],
	"VRX":["Скаутинг · Falcons",1,11,null,11],
	"NVP":["OverDrive",2,10,null,0],
	"VRS005":["Скаутинг · Natus Vincere",1,10,null,8],
	"VRS006":["AiyvaN",2,9,null,2],
	"VRS007":["Скаутинг · FaZe",3,12,null,5],
	"VRS008":["Скаутинг · The MongolZ",0,8,null,7],
	"VRS009":["Скаутинг · Aurora",2,11,null,5],
	"VRS010":["Скаутинг · B8",1,10,null,4],
	"VRS011":["Скаутинг · Legacy",0,13,null,1],
	"VRS012":["Скаутинг · G2",3,11,null,10],
	"VRS013":["Скаутинг · Liquid",2,12,null,3],
	"VRS014":["Скаутинг · 3DMAX",1,10,null,1],
	"VRS015":["Скаутинг · Astralis",0,8,null,11],
	"VRS016":["Скаутинг · PARIVISION",3,11,null,4],
}

static func is_scout(id: String) -> bool:
	return id.begins_with(PREFIX) and STAFF.has(id.trim_prefix(PREFIX))

static func for_club(tag: String) -> Dictionary:
	if not STAFF.has(tag): return {}
	var record: Array=STAFF[tag]
	var style: Dictionary=STYLES[int(record[1])]
	return {"id":PREFIX+tag,"name":record[0],"tag":tag,"club":Data.club_display_name(tag),
		"job":"Скаут MOUZ NXT" if tag=="VRS006" else ("Скаут" if Catalog.SCOUT_IDS.has(tag) else "Отдел скаутинга"),"focus":style["focus"],"style":int(record[1]),"start":int(record[2]),
		"work":style["work"],"tip":style["tip"],"npc_category":"CLUB_SCOUT",
		"method":int(record[4]),"method_title":Method.METHODS[int(record[4])][0],
		"method_note":Method.METHODS[int(record[4])][1],"method_tip":Method.METHODS[int(record[4])][2],
		"faceit_no_account":true,"profile_id":str(Catalog.SCOUT_IDS.get(tag,""))}

static func person(id: String) -> Dictionary:
	return for_club(id.trim_prefix(PREFIX)) if is_scout(id) else {}

static func hours(p: Dictionary) -> String:
	var hour:=int(p["start"])
	return "%02d:00–%02d:00"%[hour,hour+9]

static func presence(c: Dictionary,id: String) -> String:
	var p:=person(id)
	if p.is_empty(): return "OFFLINE"
	var minute:=int(c.get("calendar",{}).get("minute",480))-int(p["start"])*60
	if minute<0 or minute>=540: return "OFFLINE"
	var pause_at:=215+posmod(id.hash(),70)
	return "OFFLINE" if minute>=pause_at and minute<pause_at+40 else "ONLINE"

static func division(c: Dictionary,tag: String) -> String:
	var current:=Data.current_tier(c,tag)
	if current in ["T1","T2","T3"]: return current
	var market: Variant=c.get("club_market")
	if not market is Dictionary or not market.get("clubs") is Dictionary: return ""
	var club: Variant=market["clubs"].get(tag)
	if not club is Dictionary: return ""
	var tier: Variant=club.get("tier")
	if not (tier is int or tier is float) or not is_finite(float(tier)) or float(tier)!=floorf(float(tier)): return ""
	return "T%d"%(3-int(tier)) if float(tier)>=0.0 and float(tier)<=2.0 else ""

static func title(c: Dictionary,p: Dictionary) -> String:
	var tier:=division(c,str(p["tag"]))
	return str(p["club"])+("  ·  "+tier if not tier.is_empty() else "")+"  ·  "+str(p["job"])
