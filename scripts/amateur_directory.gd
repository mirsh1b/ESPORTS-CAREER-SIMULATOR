extends RefCounted

## A page-local projection only. Neither player objects nor social data are
## retained in the rows; filtering and pagination do not call the game rules.
const R=preload("res://scripts/amateur_roster.gd")
const Five=preload("res://scripts/contracts_lineup.gd")
const A=preload("res://scripts/faceit_accounts.gd")
const Calendar=preload("res://scripts/career_calendar.gd")

static func reason(code: String,until: int=0) -> String:
	match code:
		"ACCEPTED": return "Принято"
		"MARKET": return "Игрок хочет рассмотреть предложения клубов."
		"COUNTER": return "Условия изменились. Обсуди срок заново."
		"DECLINED": return "Отказ"
		"COOLDOWN": return "Повтор с "+Calendar.date_text(until) if until>0 else "Повтор через 7 дней после ответа"
		"PRO CLUB": return "Контракт с клубом"
		"OTHER TEAM": return "В другой команде"
		"OTHER CAREER": return "Другой вид карьеры"
		"CONTACT": return "Нужно добавить в друзья"
		"BLOCKED": return "Игрок заблокирован"
		"MUTED": return "Контакт без звука"
		"TENSION": return "Напряжённые отношения"
		"TRUST": return "Недостаточно доверия"
		"RELATIONSHIP": return "Мало доверия или конфликт"
		"SUSPENDED": return "Дисквалификация"
		"RETIRED": return "Карьера завершена"
		"IDENTITY","PROFILE": return "Нет подходящего профиля"
		"MEMBER": return "Уже в составе"
		"FULL": return "Пятёрка укомплектована"
		"CONTRACT": return "Действует контракт с клубом"
		"TRIAL": return "Сейчас идёт просмотр в клубе"
		"CUP LOCK": return "Состав зафиксирован до конца кубка"
		"MATCHES": return "Нужно 10 матчей на основном аккаунте"
		"LOCKED": return "Сейчас нельзя менять состав"
		"INCOMPLETE": return "Нужна полная пятёрка"
		"ROSTER CHANGED": return "Состав изменился или недоступен"
		"NO VACANCY": return "Нет вакансии"
		"RATING GAP": return "Разница в ELO слишком велика"
		"OWN": return "Ты уже играешь за команду"
	return ""

static func contacts(c: Dictionary,members: Array) -> Array:
	var view:=R.review(c,-1)
	var rows:=[]
	var day:=int(c["day"])
	for raw in view["friends"]:
		var id:=str(raw)
		if id.is_empty() or id=="you" or id in members or id in c.get("pro_career",{}).get("amateur",{}).get("reserves",[]): continue
		# Never resolve an alias to the physical owner's profile.
		var p: Dictionary=c.get("faceit_accounts",{}).get("npc",{}).get(id,{}) if id.begins_with("npc_alt_") else R.person(c,id,view)
		var data:=Five.contact(id,p)
		var why:=R.reason(c,id,view) if bool(data["known"]) else "PROFILE"
		var last: Dictionary=view["draft"]["requests"].get(id,{})
		var until:=int(last.get("day",-R.Cooldown))+R.Cooldown
		if why.is_empty() and day<until: why="COOLDOWN"
		data["why"]=reason(why,until)
		data["query"]=str(data["nick"]).to_lower()
		rows.append(data)
	return rows

static func team_title(team: Dictionary,key: String) -> String:
	var recorded:=str(team.get("name","")).strip_edges()
	if recorded.is_empty(): return "Команда без названия"
	if recorded==key and key.begins_with("mix_") and key.trim_prefix("mix_").is_valid_int():
		return "Микс №%d"%int(key.trim_prefix("mix_"))
	return recorded

static func teams(c: Dictionary,lock: String) -> Array:
	var mixes: Dictionary=c.get("living_world",{}).get("mixes",{})
	var rows:=[]
	var vacancies:=0
	for mix in mixes.values():
		if mix.get("roster",[]).size()==4: vacancies+=1
	var view:=R.review(c,4*vacancies) if vacancies>0 and lock.is_empty() else {}
	for raw in mixes:
		var key:=str(raw)
		var team: Dictionary=mixes[raw]
		var count: int=team.get("roster",[]).size()
		var title:=team_title(team,key)
		var code:="NO VACANCY" if count!=4 else lock
		var until:=0
		if code.is_empty():
			code=R.join_reason(c,key,view)
			var last: Dictionary=view["draft"].get("applications",{}).get(key,{})
			until=int(last.get("day",-R.Cooldown))+R.Cooldown
		rows.append({"id":key,"nick":title,"query":title.to_lower(),"count":count,
			"roster_stamp":hash(team.get("roster",[])),
			"matches":int(team.get("maps",0)),"wins":int(team.get("wins",0)),
			"titles":int(team.get("titles",0)),"why":reason(code,until)})
	return rows

static func replies(c: Dictionary,d: Dictionary,team: Dictionary,members: Array) -> Array:
	var rows:=[]
	var mixes: Dictionary=c.get("living_world",{}).get("mixes",{})
	var friends: Array=c.get("faceit_social",{}).get("friends",[])
	var friend_ids:={}
	for raw in friends: friend_ids[str(raw)]=true
	for raw in d["requests"]:
		var id:=str(raw)
		var record: Dictionary=d["requests"][raw]
		var subject:="Контакт недоступен"
		# Old requests contain an ID, not permission to resolve an alias.
		var account:={}
		if friend_ids.has(id) and A.owner_id(id)==id:
			account=Five.contact(id,A.owner(c,id))
			subject=str(account["nick"])
		rows.append({"day":int(record.get("day",0)),"label":subject,"profile":account,"type":"Приглашение",
			"status":str(record.get("status","")),"member":id in members})
	for raw in d.get("applications",{}):
		var record: Dictionary=d["applications"][raw]
		var joined: bool=str(team.get("origin_mix",""))==str(raw)
		var mix: Dictionary=team if joined else mixes.get(raw,{})
		rows.append({"day":int(record.get("day",0)),"label":team_title(mix,str(raw)) if not mix.is_empty() else "Команда из архива","target":"" if joined or mix.is_empty() else str(raw),
			"type":"Заявка","status":str(record.get("status","")),"member":joined})
	for record in team.get("departures",[]):
		var id:=str(record.get("id",""))
		var nick:="Бывший участник"
		if friend_ids.has(id) and A.owner_id(id)==id: nick=str(Five.contact(id,A.owner(c,id))["nick"])
		rows.append({"day":int(record.get("day",0)),"label":nick,"type":"Выбыл","status":str(record.get("reason","")),"member":false})
	rows.sort_custom(func(a: Dictionary,b: Dictionary): return int(a["day"])>int(b["day"]) if a["day"]!=b["day"] else str(a["label"])<str(b["label"]))
	return rows

static func ordered(a: Dictionary,b: Dictionary,sort_index: int,teams_view: bool) -> bool:
	match sort_index:
		0:
			if teams_view and (a["count"]==4)!=(b["count"]==4): return a["count"]==4
			if str(a["why"]).is_empty()!=str(b["why"]).is_empty(): return str(a["why"]).is_empty()
		1:
			var field:="wins" if teams_view else "elo"
			if a[field]!=b[field]: return int(a[field])>int(b[field])
		2:
			if a["matches"]!=b["matches"]: return int(a["matches"])>int(b["matches"])
	if a["query"]!=b["query"]: return str(a["query"])<str(b["query"])
	return str(a["id"])<str(b["id"])

static func filtered(rows: Array,teams_view: bool,filters: Dictionary) -> Array:
	var result:=[]
	var needle:=str(filters.get("q","")).strip_edges().to_lower()
	var role:=int(filters.get("role",0))-1
	var availability:=int(filters.get("show",0))
	for data in rows:
		if not needle.is_empty() and not str(data["query"]).contains(needle): continue
		if not teams_view and role>=0 and role<Five.Role.ROLES.size() and data["role"]!=Five.Role.ROLES[role]: continue
		if availability==1 and not str(data["why"]).is_empty(): continue
		if availability==2 and (int(data["count"])!=4 if teams_view else str(data["why"]).is_empty()): continue
		result.append(data)
	var sort_index:=int(filters.get("sort",0))
	result.sort_custom(func(a: Dictionary,b: Dictionary): return ordered(a,b,sort_index,teams_view))
	return result
