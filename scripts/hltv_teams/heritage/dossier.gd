extends RefCounted
const H=preload("res://scripts/hltv_teams/heritage/kit.gd")
const K=preload("res://scripts/hltv_teams/kit.gd")
const Detail=preload("res://scripts/hltv_teams/detail.gd")
const Strength=preload("res://scripts/hltv_teams/strength.gd")
const Titles=preload("res://scripts/hltv_teams/titles.gd")
const Names=preload("res://scripts/game_data.gd")
const Marks=preload("res://scripts/club_marks.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Meta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Staff=preload("res://scripts/club_staff_ui.gd")
const Roles=preload("res://scripts/hltv_teams/role_labels.gd")
const REF:=Vector2(674,1080)
static var _veils:Dictionary={}
static var _enamel:ShaderMaterial
static func _veil(g:H,x:float,y:float,w:float,h:float,key:String,from:Color,to:Color)->void:
	if not _veils.has(key):
		var grad:=Gradient.new()
		grad.colors=PackedColorArray([from,to])
		var tex:=GradientTexture2D.new()
		tex.gradient=grad
		tex.fill_from=Vector2.ZERO
		tex.fill_to=Vector2.DOWN if key=="foot" else Vector2.RIGHT
		_veils[key]=tex
	var pic:=g.pic(_veils[key],x,y,w,h)
	pic.stretch_mode=TextureRect.STRETCH_SCALE

const FURIA=preload("res://assets/hltv_heritage/furia_badge.webp")
const JERSEY=preload("res://assets/hltv_heritage/jersey.webp")
static func draw(parent:Control,club:Dictionary,route:Callable,hint:Callable)->void:
	var g:=H.new(parent,REF,parent.size)
	g.block(0,0,674,1080,H.SIDE)
	if club.is_empty():
		g.txt("Нет выбранного клуба",35,385,605,100,28,H.INK,H.BOLD)
		g.txt("Измените запрос или выберите другой тир.",37,480,590,70,18,H.MUTED)
		return
	var is_furia:=Marks.resolve(str(club.tag))=="VRS001"
	H.cool_art(g.pic(JERSEY,0,0,674,319,true))
	if is_furia:
		# Independently composited transparent cast crest: no rectangular seam or distorted face.
		H.cool_art(g.pic(FURIA,285,-2,385,317))
	else:
		var crest:=g.pic(K.crest(club.tag,club.logo),325,18,304,252)
		if _enamel==null:
			_enamel=ShaderMaterial.new()
			_enamel.shader=preload("res://assets/hltv_heritage/crest_enamel.gdshader")
		crest.material=_enamel
	_veil(g,0,0,674,319,"side",Color("#101c309c"),Color("#101c3000"))
	_veil(g,0,223,674,96,"foot",Color("#111d2d00"),H.SIDE)
	g.txt("Выбранный клуб",38,20,375,38,16,H.SUB,H.BOLD)
	g.block(38,100,29,2,H.ACTION)
	var rank:=K.number(club,"rank")
	g.txt("№ "+rank+" в мире" if rank!="—" else "Без места в рейтинге",38,122,348,46,19,Color("#baddff"))
	var n:=str(club.name)
	var title:=g.txt(n,34,150,308,101,44,Color("#cdf4ff"),H.BOLD)
	g.fit_name(title,22)
	title.tooltip_text=n
	title.mouse_filter=Control.MOUSE_FILTER_PASS
	var div:=str(club.tier)
	g.txt(div+"  /  "+str({"T1":"Элита","T2":"Претенденты","T3":"Регион"}.get(div,div)),38,242,168,39,15,Color("#a2bfee"),H.BOLD)
	g.block(202,253,1,17,H.MUTED)
	g.txt(K.number(club,"points")+" очк.",217,242,165,39,18,Color("#c5eaff"),H.BOLD)
	var tip:="Открыть клуб "+n
	var link:=g.txt("Открыть клуб",38,279,190,35,16,H.ACTION,H.BOLD)
	var ink_width:=link.get_theme_font("font").get_string_size(link.text,HORIZONTAL_ALIGNMENT_LEFT,-1,link.get_theme_font_size("font_size")).x/g.factor.x
	g.icon("open",48+ink_width,288,17,H.ACTION)
	g.block(38,309,ink_width+27,1,H.ACTION)
	g.hit(tip,32,276,ink_width+40,42,route.bind("CLUB",{"tag":club.tag,"label":n}),"HLTVSceneClub_"+str(club.tag))
	var chance:="—"
	if club.get("wins")!=null and int(club.get("series",0))>0:chance="%.0f%%"%(100.0*float(club.get("wins",0))/float(club.series))
	var wins:="—" if club.get("wins")==null else K.number(club,"wins")+" / "+K.number(club,"series")
	var vals:=[[38,104,"Победы",wins],[148,123,"Доля побед",chance],
		[280,92,"OVR",Strength.value(club,"ovr")],[380,140,"Боевая сила",Strength.value(club,"power")],
		[534,103,"Титулы",K.number(club,"titles")]]
	for i in vals.size():
		var a:Array=vals[i]
		var title_label:=g.txt(a[2],a[0],326,a[1],34,15,H.MUTED)
		var number:=g.txt(a[3],a[0],354,a[1],47,29,H.GOLD if i==4 else H.INK,H.BOLD)
		g.fit_name(title_label,12)
		g.fit_name(number,17)
		if i in [2,3]:
			for label in [title_label,number]:
				label.tooltip_text=(Strength.OVR_HELP if i==2 else Strength.POWER_HELP)+"\n"+Strength.hint(club)
				label.mouse_filter=Control.MOUSE_FILTER_PASS
	g.icon("cup",595,366,21,H.GOLD)
	var id:="HLTVPreviewTrophies_"+str(club.tag)
	var count:=int(club.get("titles",-1))
	var tc:Dictionary=club.get("trophy_counts",{})
	tip="Выигранные турниры · "+Titles.caption_count(tc,count)
	for item:Dictionary in club.get("recent_titles",[]):tip+="\n"+Titles.caption(item)
	g.hit(tip,525,324,113,78,route.bind("TITLES",{"tag":club.tag,"count":count,"focus":id}),id).set_meta("trophy_counts",tc)
	g.line(38,412,598,H.PANEL_RULE)
	g.txt("Основной состав",35,418,590,60,26,H.INK,H.BOLD)
	g.txt("Игрок",38,468,227,26,15,H.SUB,H.BOLD)
	g.txt("Роль",271,468,135,26,15,H.SUB,H.BOLD)
	g.txt("FACEIT ELO",416,468,110,26,15,H.SUB,H.BOLD,K.END)
	g.txt("RTG клуба",530,468,105,26,15,H.SUB,H.BOLD,K.END)
	g.hit(Detail.MATCH_HELP+"\nОткрыть статистику",410,461,226,37,route.bind("PRO_STATS",{}),"HLTVRankingStats")
	g.line(38,496,598,H.PANEL_RULE)
	for i in 5:
		var y:=500+i*51
		g.line(38,y+50,598,H.PANEL_RULE)
		if i>=club.lineup.size():
			g.txt("Нет данных",98,y+3,230,43,15,H.DIM)
			continue
		var p:Dictionary=club.lineup[i]
		var nick:=str(p.name)
		var payload:={"id":str(p.id),"label":nick}
		if p.get("photo")!=null:g.pic(p.photo,39,y+3,45,43,true)
		else:g.icon("team",47,y+11,26,H.DIM)
		g.txt(nick,97,y+3,168,43,20,H.INK,H.BOLD)
		var roles:Dictionary=p.get("roles",{})
		if roles.is_empty():roles=Roles.describe({},str(p.id),p,true)
		var assign:=str(roles.get("assignment","")).replace("Энтри-фраггер","Энтри")
		g.txt(str(roles.get("heading","—")).replace("Энтри-фраггер","Энтри"),271,y+1,153,49 if assign.is_empty() else 28,16,H.SUB)
		if not assign.is_empty():g.txt(assign,271,y+25,156,25,12,H.MUTED)
		var profile:=g.hit("Профиль: "+nick+"\n"+str(roles.get("hint","")),36,y,374,50,route.bind("PROFILE",payload),"HLTVCompactPlayer_"+str(p.id))
		hint.call(profile,p)
		var elo:=int(p.get("elo",-1))
		g.txt(K.grouped(elo) if elo>=100 else "—",416,y,111,50,19,H.SUB,H.BODY,K.END)
		var e:=g.hit(K.role(elo)+"\nОткрыть FACEIT",410,y,124,50,route.bind("FACEIT",payload),"HLTVFaceitRank_"+str(p.id))
		e.disabled=elo<100
		tip=nick+" · Официальная статистика"
		for spec in Detail.DATA:tip+="\n%s: %s"%[spec[0],Detail.metric(p,spec[1])]
		g.txt(Detail.metric(p,"rating"),544,y,90,50,21,H.POSITIVE if p.get("rating")!=null and float(p.rating)>=1.15 else H.SUB,H.BOLD,K.END)
		g.hit(tip+"\n"+Detail.MATCH_HELP,538,y,100,50,route.bind("METRICS",payload),"HLTVPlayerMetrics_"+str(p.id))
	# Preserve actual recruiter/coach profile controls, including the LINK scouting-office route.
	var staff:=Staff.bar(parent,str(club.tag),true)
	g.set_rect(staff,36,760,601,43)
	for cell in staff.get_children():
		cell.add_theme_stylebox_override("panel",K.skin(H.CLEAR))
		var staff_link:=cell.get_node_or_null("StaffProfile") as Button
		if staff_link:
			staff_link.name="HLTVStaff_%s_%s"%[str(cell.name),str(club.tag)]
	g.line(38,811,598,H.PANEL_RULE)
	_meetings(g,club,route)
	g.line(38,1001,598,H.PANEL_RULE)
	g.txt("Призовые клуба",38,1006,310,64,17,H.MUTED)
	var prize:="—" if club.get("prize")==null else "$"+K.grouped(int(club.prize))
	g.txt(prize,349,1006,286,64,25,H.GOLD,H.BODY,K.END)

static func _meetings(g:H,club:Dictionary,route:Callable)->void:
	g.txt("Последние матчи",36,815,390,57,24,H.INK,H.BOLD)
	g.txt("Все результаты",415,820,195,46,15,H.ACTION,H.BODY,K.END)
	g.icon("arrow",617,837,18,H.ACTION)
	g.hit("Открыть все встречи",406,818,232,51,route.bind("MEETING_ARCHIVE",{"tag":club.tag}),"HLTVAllMeetings")
	var rows:Array=club.get("meetings",[])
	if rows.is_empty():g.txt("Пока нет завершённых встреч",38,872,585,84,18,H.MUTED)
	for i in mini(3,rows.size()):
		var m:Dictionary=rows[i]
		var y:=870+i*40
		var other:=Names.club_display_name(str(m.opponent))
		var time:=str(m.get("time","—"))
		var recorded:=Meta.Calendar.date_text(m.day)+("  "+time if time not in ["","—"] else "")
		var tip:="%s · %s · %s\n%s: %s, %s по картам"%[recorded,Meta.tier(m),m.event,other,"победа" if m.won else "поражение",m.score]
		var serial:=int(m.get("id",0))
		var token:=str(serial if serial>0 else i)
		var arrow:="HLTVMeetingSeries_"+token
		var action:Callable
		if not str(m.get("key","")).is_empty():action=route.bind("MEETING_SERIES",{"key":m.key,"focus":arrow,"tag":club.tag})
		elif serial>0:action=route.bind("MEETING",{"id":serial})
		g.hit(tip,37,y,395,38,action,"HLTVMeeting_"+token)
		g.txt(Meta.Calendar.date_text(m.day).left(5),39,y,80,37,16,H.MUTED)
		g.txt(Meta.tier(m),122,y,38,37,14,H.GOLD,H.BOLD)
		g.pic(K.crest(m.opponent,Art.logo(m.opponent)),163,y+4,31,29)
		g.txt(other,206,y,179,37,17,H.INK,H.BOLD)
		g.txt(str(m.score),379,y,58,37,16,H.POSITIVE if m.won else Color("#e3aab0"),H.BOLD)
		for j in mini(3,m.games.size()):
			var game:Dictionary=m.games[j]
			var map_id:=int(game.id)
			var x:=445+54*j
			var name:="MeetingMap_"+str(map_id) if map_id>0 else "MeetingMissing_%d_%d"%[i,j]
			g.txt(str(game.score),x,y,48,37,14,H.SUB,H.BODY,K.MID)
			var map_tip:=tip+"\n"+str(game.map)+" "+str(game.score)+("\nПротокол карты" if map_id>0 else "\nПротокол не сохранился")
			g.hit(map_tip,x,y,48,37,route.bind("MEETING",{"id":map_id}) if map_id>0 else Callable(),name)
		g.hit(tip+"\nОткрыть отчёт",607,y,32,38,action,arrow)
		g.icon("chev",616,y+11,15,H.SUB)
		g.line(38,y+38,598,H.PANEL_RULE)

