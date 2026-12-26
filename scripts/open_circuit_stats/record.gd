extends RefCounted
## Read-only projection of this exact event, match and physical map index.
const World=preload("res://scripts/faceit_world.gd")
const Sheet=preload("res://scripts/hltv_fixture_view.gd")

static func list(v:Variant)->Array:return v if v is Array else []
static func dict(v:Variant)->Dictionary:return v if v is Dictionary else {}
static func label(v:Variant,otherwise:String="—")->String:
	return v.strip_edges() if v is String and not v.strip_edges().is_empty() else otherwise
static func integer(v:Variant)->int:
	if not Sheet.recorded(v):return -1
	var n:=float(v)
	return int(n) if n>=0 and n<=2147483647 and n==floorf(n) else -1
static func at(a:Array,index:int)->Dictionary:return dict(a[index]) if index>=0 and index<a.size() else {}
static func team(e:Dictionary,index:int)->Dictionary:return at(list(e.get("teams")),index)
static func team_name(e:Dictionary,index:int)->String:
	var slot:=team(e,index)
	if slot.is_empty():return "—"
	var name:=label(slot.get("name"),"")
	var key:=label(slot.get("key"),"")
	if name.is_empty() or (name==key and key.begins_with("mix_") and key.trim_prefix("mix_").is_valid_int()):
		return "Команда №%d"%(index+1)
	var teams:=list(e.get("teams"))
	for i in teams.size():
		if i!=index and label(at(teams,i).get("name"),"").nocasecmp_to(name)==0:return "%s  ·  №%d"%[name,index+1]
	return name
static func side_id(p:Dictionary,s:int)->int:return integer(p.get("a" if s==0 else "b"))
static func entries(m:Dictionary,s:int)->Array:
	var out:=[]
	for v in list(m.get("scoreboard")):
		if v is Dictionary and integer(v.get("team"))==s:out.append(v)
	return out
static func has_board(m:Dictionary)->bool:return not entries(m,0).is_empty() or not entries(m,1).is_empty()
static func score(v:Variant)->PackedStringArray:
	var a:=label(v,"").split(":")
	if a.size()==2 and a[0].strip_edges().is_valid_int() and a[1].strip_edges().is_valid_int() and integer(a[0].strip_edges())>=0 and integer(a[1].strip_edges())>=0:
		return PackedStringArray([str(integer(a[0].strip_edges())),str(integer(a[1].strip_edges()))])
	return PackedStringArray(["—","—"])
static func num(p:Dictionary,key:String)->String:
	var n:=integer(p.get(key));return str(n) if n>=0 else "—"
static func elo(p:Dictionary)->String:
	var n:=integer(p.get("elo_before",p.get("elo")));return str(n) if n>=0 else "—"
static func adr(p:Dictionary)->String:
	var rounds:=integer(p.get("rounds"))
	return "%.1f"%(float(p.damage)/rounds) if rounds>0 and Sheet.recorded(p.get("damage")) and float(p.damage)>=0 else "—"
static func rtg(p:Dictionary)->String:
	return "%.2f"%float(p.rating) if Sheet.recorded(p.get("rating")) and float(p.rating)>=0 else "—"

# Order by the values shown on this map. The original index breaks exact ties
# and keeps keyboard focus and names stable without changing the saved board.
static func ranked_entries(m:Dictionary,side:int)->Array:
	var rows:=entries(m,side)
	var keys:=[]
	for i in rows.size():
		var row:Dictionary=rows[i]
		var rating:=rtg(row)
		var damage:=adr(row)
		keys.append([-float(rating) if rating!="—" else INF,
			-float(damage) if damage!="—" else INF,-integer(row.get("kills")),i])
	keys.sort()
	var ordered:=[]
	for key in keys:ordered.append(rows[key[3]])
	return ordered

static func kda(p:Dictionary)->String:return "%s / %s / %s"%[num(p,"kills"),num(p,"deaths"),num(p,"assists")]
static func role(ui,p:Dictionary)->String:
	var value:=label(p.get("role"))
	return "Снайпер" if value=="SNIPER" else (str(ui._t(value)) if value!="—" and ui.has_method("_t") else value)
static func stage(p:Dictionary)->String:
	var n:=integer(p.get("round"));return "Полуфинал" if n==0 else ("Финал" if n==1 else "Матч турнира")
static func registered_profile(c:Dictionary,e:Dictionary,t:int,id:String)->Dictionary:
	# Cup registration binds an operator ID, never a screen name, alias slot or a club's current lineup.
	if id.is_empty() or (id!="you" and (not id.begins_with("npc_") or id.begins_with("npc_alt_"))):return {}
	var registration:=team(e,t);var all:=list(e.get("teams"))
	if list(registration.get("roster")).count(id)!=1:return {}
	for j in all.size():
		if j!=t and list(at(all,j).get("roster")).has(id):return {}
	if id=="you":
		var accounts:=dict(c.get("faceit_accounts"))
		var main:=dict(dict(accounts.get("own")).get("main"))
		if registration.get("key")!="player" or accounts.get("active")!="main" or main.is_empty():return {}
		if main.get("account_uid","faceit_you_main")!="faceit_you_main" or main.get("owner","you")!="you" or main.get("locked",false):return {}
	elif not id.trim_prefix("npc_").is_valid_int():return {}
	var profile:=World.profile(c,id)
	if profile.get("id")!=id or profile.has("retired_day") or profile.get("retired",false) or profile.get("faceit_no_account",false) or profile.get("is_alias",false) or profile.get("account_buyer",false):return {}
	# A replaced/sold FACEIT account is not a historical identity witness. Legacy boards carry no account UID.
	if id!="you" and profile.get("faceit_account_uid","faceit_primary_"+id)!="faceit_primary_"+id:return {}
	return profile
static func live(c:Dictionary,e:Dictionary,t:int,m:Dictionary,row:Dictionary)->Dictionary:
	var id:=label(row.get("id"),"")
	var seen:=0
	for v in list(m.get("scoreboard")):
		if v is Dictionary and v.get("id")==id:seen+=1
	if seen!=1:return {}
	var p:=registered_profile(c,e,t,id)
	if p.is_empty() or label(p.get("name"),"")!=label(row.get("name"),""):return {}
	return p
