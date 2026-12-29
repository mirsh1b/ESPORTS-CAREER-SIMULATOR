extends RefCounted

# Agreements belong to the squad, never to an account or a global NPC flag.
# The end is exclusive. A starter keeps the same term when moved to reserve.
const TERMS:=[3,7,14,21,28]

static func until_day(team: Dictionary,id: String) -> int:
	if team.is_empty() or team.get("archived",false): return 0
	if not id in team.get("roster",[]) and not id in team.get("reserves",[]): return 0
	var entry: Dictionary=team.get("commitments",{}).get(id,{})
	if not entry.is_empty(): return int(entry.get("until",0))
	# Existing saves get only the remainder of an initial three-day period.
	var joined:=int(team.get("joined",team.get("created",0)))
	return joined+3 if joined>0 else 0

static func protected_ids(c: Dictionary,day: int) -> Dictionary:
	var pro: Dictionary=c.get("pro_career",{})
	var held:={}
	if not pro.get("contract",{}).is_empty(): return held
	var team: Dictionary=pro.get("amateur",{})
	if team.get("archived",false): return held
	for id in team.get("roster",[])+team.get("reserves",[]):
		if day<until_day(team,id): held[id]=true
	return held

static func proposal(p: Dictionary,own_elo: int,trust: int,tension: int,shared: int,reserve: bool,renewals: int=0) -> Dictionary:
	var life: Dictionary=p.get("career_life",{})
	var former: bool=int(life.get("pro_maps",0))>0 or int(life.get("released_day",0))>0 or p.get("npc_category")=="PRO"
	var skill:=float(p.get("skill",40))
	var elo:=int(p.get("elo",650))
	var level:=3
	var reasons:=PackedStringArray()
	if skill>=75 or elo>=3000:
		level=1
		reasons.append("Рассчитываю на просмотр в клубе.")
	elif skill>=62 or elo>=2200:
		level=2
		reasons.append("Хочу оставить время на другие предложения.")
	if former:
		level=mini(1,level-1)
		reasons.append("После про-сцены хочу вернуться в клуб.")
	if elo-own_elo>550:
		level-=1
		reasons.append("Ищу состав поближе к своему Elo.")
	if reserve:
		level-=1
		reasons.append("Без места в основе надолго не останусь.")
	if tension>=30 or trust<40:
		level-=1
		reasons.append("Сначала хочу понять, как мы сыграемся.")
	elif trust>=65 and shared>=6:
		level+=1
		reasons.append("Мы уже сыгрались, могу задержаться.")
	if renewals>0:
		level-=mini(2,renewals)
		reasons.append("После этого отрезка хочу оценить другие варианты.")
	if reasons.is_empty(): reasons.append("Хочу сыграть несколько кубков стабильной пятёркой.")
	# After a short renewal, a sought-after player wants a real market window.
	if renewals>=1 and (former or skill>=75 or elo>=3000):
		return {"days":0,"why":"Я уже продлевал срок. Хочу неделю на предложения от клубов, но пока играю с вами."}
	var cap:=1 if former or skill>=75 or elo>=3000 else (2 if skill>=62 or elo>=2200 else 4)
	return {"days":TERMS[clampi(level,0,cap)],"why":" ".join(reasons)}

static func agree(team: Dictionary,id: String,day: int,days: int,renew: bool=false) -> void:
	if not team.has("commitments"): team["commitments"]={}
	var previous: Dictionary=team.commitments.get(id,{})
	var start:=maxi(day,until_day(team,id)) if renew else day
	if day>=int(previous.get("until",0))+7: previous={}
	team.commitments[id]={"start":start,"until":start+days,"days":days,"renewals":int(previous.get("renewals",0))+1 if renew else 0}
