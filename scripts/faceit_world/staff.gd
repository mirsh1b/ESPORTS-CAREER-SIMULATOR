extends "res://scripts/faceit_world/common.gd"

const Directory=preload("res://scripts/club_staff.gd")
const Catalog=preload("res://scripts/club_staff_catalog.gd")
const CalendarDates=preload("res://scripts/career_dates.gd")

# No verified account binding means no imported FACEIT stats. A modest,
# capped experience adjustment uses only documented competitive maps.
static func _new_profile(c:Dictionary,id:String,info:Dictionary,day:int)->Dictionary:
	var handle:=Accounts.npc_nickname(c,id,info.name)
	var experience:=minf(1.0,sqrt(float(info.maps)/800.0))
	var p:Dictionary={"id":id,"name":info.name,"faceit_name":handle,"public_handle":info.name,
		"population_slot":c.faceit_players.size(),"public_return_extra_v1":true,
		"npc_category":"CLUB_COACH" if info.job=="Тренер" else "CLUB_SCOUT",
		"country":"EU","elo":Accounts.START_ELO,"elo_calibrated_v2":true,
		"skill":56.0+12.0*experience,"matches":0,"history":[],"day":day}
	var dev:=Attributes.ensure(p)
	if not str(info.born).is_empty():
		var parts:=str(info.born).split("-")
		dev.birth_day=CalendarDates.day_from_date(Vector3i(int(parts[0]),int(parts[1]),int(parts[2])))
		dev.birth_reference_quality="PUBLIC BIRTH DATE"
	else:
		dev.birth_day=1-roundi(float(info.age)*Attributes.YEAR_DAYS)
		dev.birth_reference_quality="ESTIMATED AGE"
	Attributes._refresh_age(dev,day,false,true)
	Roles.init_profile(p)
	Form.ensure(p)
	Balance.seed_profile(p)
	Life._init_player(p,day)
	LinkConnections.initialize_npc(p)
	Chronicle.observe(p,day,true)
	return p

static func ensure(c:Dictionary)->void:
	var people:Array=c["faceit_players"]
	var by_id:={}
	for p in people:
		if not p is Dictionary: continue
		var key:=str(p.get("id",""))
		by_id[key]=p
		# Never assign a previous fictional employee's matches, UID or
		# messages to a real person. Existing careers keep those accounts.
		if p.has("staff_start") and not Catalog.PEOPLE.has(key) and (key.begins_with("npc_coach_") or key.begins_with("npc_scout_")):
			p.erase("staff_start")
			p["npc_category"]="FACEIT"
	var day:=int(c.get("day",1))
	var minted:=0
	for id in Catalog.PEOPLE:
		var info:Dictionary=Catalog.PEOPLE[id]
		var p:Dictionary=by_id.get(id,{})
		if p.is_empty():
			if not str(id).begins_with("npc_staff_") or Generations.retired(c,id): continue
			p=_new_profile(c,id,info,day)
			people.append(p)
			minted+=int(p.elo)
		p["staff_start"]=int(Directory.Scouts.STAFF[info.tag][2]) if info.job=="Скаут" else 9+posmod(hash(id),4)
	if minted>0:
		var accounts:=Accounts.state(c)
		accounts["minted_elo"]=int(accounts.get("minted_elo",0))+minted
	for key in ["living_world","club_market"]:
		var clubs:Dictionary=c.get(key,{}).get("clubs",{})
		for tag in clubs:
			if clubs[tag] is Dictionary: Directory.assign(clubs[tag],tag)
