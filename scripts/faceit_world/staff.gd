extends "res://scripts/faceit_world/common.gd"

const Directory=preload("res://scripts/club_staff.gd")
# Per club, coach then scout. Handle, starting age, Elo, favourite role.
# An empty coach row means the original catalog profile owns these fields.
const PROFILES={
	"POL":[["kl1mov",36,2470,"IGL"],["vetroBeat",29,1840,"SUPPORT"]],
	"LBC":[["w0lski",39,2190,"SUPPORT"],["vinylind",34,2110,"AWP"]],
	"NTH":[["bergline",33,2320,"RIFLER"],["KronBox",28,1925,"IGL"]],
	"VRS036":[["lndNorth",38,2275,"IGL"],["holtFrame",32,2060,"RIFLER"]],
	"VRS037":[["g4iduk",35,2520,"AWP"],["savaInk",27,1780,"SUPPORT"]],
	"VRS038":[["brun0m",32,2195,"ENTRY"],["ribasNet",26,2015,"ENTRY"]],
	"VRS039":[["leht0",34,2430,"SUPPORT"],["skiKivi",28,1660,"AWP"]],
	"VRS040":[["kubanova",34,2380,"RIFLER"],["janrail",31,1970,"IGL"]],
	"VRS041":[["sos4ar",37,2130,"IGL"],["mtTicket",35,1845,"RIFLER"]],
	"VRS042":[["hdNord",41,2255,"AWP"],["idaCrux",26,1870,"SUPPORT"]],
	"VRS043":[["lisFox",33,2450,"RIFLER"],["frostLab",30,2180,"IGL"]],
	"VRS044":[["gr0mov",36,2560,"IGL"],["roshCat",29,2125,"AWP"]],
	"VRS045":[["chenBo",34,2210,"SUPPORT"],["haoMini",27,1985,"RIFLER"]],
	"VRS046":[["bauerT",40,2360,"IGL"],["milPedal",33,1750,"ENTRY"]],
	"VRS047":[["kravetz",32,2525,"ENTRY"],["evaQuiz",28,2160,"IGL"]],
	"VRS048":[["limafps",35,2310,"AWP"],["ferrazSea",30,1955,"ENTRY"]],
	"VNT":[["erNym",38,2645,"IGL"],["solPeak",32,2290,"SUPPORT"]],
	"CDF":[["nunesL",34,2520,"ENTRY"],["salGoal",29,2090,"RIFLER"]],
	"ZHR":[["moroZ9",33,2730,"AWP"],["aydinBrew",35,2080,"AWP"]],
	"VRS020":[[],["alvaKana",27,2040,"SUPPORT"]],
	"VRS021":[["levCoach",39,2490,"SUPPORT"],["danSpin",30,2220,"ENTRY"]],
	"VRS022":[["diog0s",36,2440,"IGL"],["ruineon",34,2010,"RIFLER"]],
	"VRS023":[["pr1ceUK",34,2630,"RIFLER"],["owenHoop",31,2350,"IGL"]],
	"VRS024":[["kleinM",42,2510,"IGL"],["klaraDice",28,2175,"SUPPORT"]],
	"VRS025":[["caiom",34,2770,"ENTRY"],["lima808",25,2245,"AWP"]],
	"VRS026":[["dmdov",35,2690,"IGL"],["egorRook",32,2400,"IGL"]],
	"VRS027":[["dRios",43,2415,"SUPPORT"],["julesInk",33,1960,"RIFLER"]],
	"VRS028":[["nikif0r",33,2880,"AWP"],["inBel",29,2150,"SUPPORT"]],
	"VRS029":[["cnorth",36,2640,"IGL"],["kaiHub",31,2095,"ENTRY"]],
	"VRS030":[["olHale",34,2540,"RIFLER"],["blakeXI",27,2370,"IGL"]],
	"VRS031":[["pstrand",45,2450,"IGL"],["vestCast",36,2040,"RIFLER"]],
	"VRS032":[["mattRe",37,2650,"SUPPORT"],["noahLane",30,2130,"AWP"]],
	"VRS001":[["duarteP",36,2840,"IGL"],["enzomo",29,2410,"ENTRY"]],
	"AUR":[["jmarten",35,2960,"AWP"],["camilleD",31,2285,"SUPPORT"]],
	"VRX":[[],["samNdr",34,2500,"IGL"]],
	"NVP":[["vlas0v",38,2780,"IGL"],["artgon",30,2190,"AWP"]],
	"VRS005":[[],["danLev",28,2490,"SUPPORT"]],
	"VRS006":[["fnKell",36,2820,"RIFLER"],["julKern",32,2360,"IGL"]],
	"VRS007":[[],["mayaRead",29,2170,"RIFLER"]],
	"VRS008":[["erdenBT",35,2930,"IGL"],["temGan",26,2430,"ENTRY"]],
	"VRS009":[["kay4TR",38,2740,"SUPPORT"],["ozKrm",30,2310,"IGL"]],
	"VRS010":[["tk4ch",34,3080,"AWP"],["boryaY",28,2520,"AWP"]],
	"VRS011":[["santosA",36,2760,"ENTRY"],["verdeLu",31,2150,"RIFLER"]],
	"VRS012":[["tom1ch",39,2850,"IGL"],["meyerA",34,2330,"SUPPORT"]],
	"VRS013":[["reevesX",37,2685,"SUPPORT"],["jayCole",27,2220,"AWP"]],
	"VRS014":[["remiL",35,2900,"RIFLER"],["lucieB",30,2480,"ENTRY"]],
	"VRS015":[["rasFog",39,2750,"IGL"],["sorenD",32,2380,"IGL"]],
	"VRS016":[["mz0rin",40,2870,"IGL"],["markLake",33,2290,"RIFLER"]]
}

static func ensure(c:Dictionary)->void:
	var people:Array=c["faceit_players"]
	var by_id:={}
	for p in people: by_id[p.id]=p
	var day:=int(c.get("day",1))
	var minted:=0
	for tag in PROFILES:
		for i in 2:
			var id:String=Directory.coach_id(tag) if i==0 else Directory.Scouts.PREFIX+tag
			var data:Array=PROFILES[tag][i]
			var p:Dictionary=by_id.get(id,{})
			if p.is_empty():
				if data.is_empty() or Generations.retired(c,id): continue
				var handle:=Accounts.npc_nickname(c,id,data[0])
				var elo:int=data[2]
				p={"id":id,"name":Directory.slots(tag)[i].name,"faceit_name":handle,"public_handle":handle,
					"population_slot":people.size(),"public_return_extra_v1":true,"npc_category":"CLUB_COACH" if i==0 else "CLUB_SCOUT",
					"country":"EU","elo":elo,"elo_calibrated_v2":true,"skill":clampf(35.0+elo/80.0,48.0,78.0),
					"preferred_role":data[3],"matches":0,"history":[],"day":day}
				var dev:=Attributes.ensure(p)
				dev["birth_day"]=day-int(data[1])*Attributes.YEAR_DAYS-posmod(hash(id),365)
				Attributes._refresh_age(dev,day,false,true)
				Roles.init_profile(p)
				Form.ensure(p)
				Life._init_player(p,day)
				people.append(p)
				minted+=elo
				LinkConnections.initialize_npc(p)
				Chronicle.observe(p,day,true)
			p["staff_start"]=int(Directory.Scouts.STAFF[tag][2]) if i==1 else 9+posmod(hash(id),4)
	if minted>0:
		var accounts:=Accounts.state(c)
		accounts["minted_elo"]=int(accounts.get("minted_elo",0))+minted
