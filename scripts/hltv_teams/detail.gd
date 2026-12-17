extends RefCounted

const Meetings = preload("res://scripts/hltv_teams/meetings.gd")
const K = preload("res://scripts/hltv_teams/kit.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Titles = preload("res://scripts/hltv_teams/titles.gd")
const MATCH_HELP := "Матчи за клуб с последнего перехода или возвращения.\nУчитываются только выходы игрока на официальные карты.\nСерия BO3 — один матч. Замены партнёров не обнуляют счётчик.\n«—» означает, что дата перехода или архив неполны."
const DATA := [
	["Матчи за клуб","club_matches",MATCH_HELP],
	["K/D","kd","Убийства / смерти"],
	["ADR","adr","Средний урон за раунд"],
	["AVG","avg_kills","Среднее число убийств за карту"],
	["RTG","rating","Рейтинг на официальных картах"],
]
const BANNER:=167.0

static func metric(p: Dictionary,k: String) -> String:
	if p.get(k)==null: return "—"
	if k=="club_matches": return str(int(p[k]))
	if k in ["adr","avg_kills"]: return "%.0f"%float(p[k])
	return "%.2f"%float(p[k])

static func draw(parent: Control,club: Dictionary,w: float,h: float,send: Callable,board: bool,hint: Callable) -> void:
	if club.is_empty():
		var empty:=K.block(parent,0,0,w,h,K.CARD,K.LINE,16)
		K.icon(empty,"search",w*0.5-25,h*0.48-72,50,K.DIM)
		K.txt(empty,"Измените запрос или выберите другой тир",35,h*0.48,w-70,65,21,K.MUTED,true,K.MID)
		return
	var count:=clampi(floori((h-613.0)/53),3,5)
	var main_h:=h-(76+count*53)
	var panel:=K.block(parent,0,0,w,main_h,K.CARD,K.LINE,16)
	_hero(panel,club,w,send,board)
	_roster(panel,club,w,main_h,send,hint)
	var form:=Meetings.new()
	parent.add_child(form)
	K.place(form,0,main_h+14,w,h-main_h-14)
	var map_action:=func(id:int):send.call("MEETING",{"id":id})
	var series_action:=func(key:String,focus:String):send.call("MEETING_SERIES",{"key":key,"focus":focus,"tag":club.tag})
	var all_action:=func():send.call("MEETING_ARCHIVE",{"tag":club.tag})
	form.setup(club.get("meetings",[]),map_action,count,series_action,all_action)

static func _hero(panel: Control,club: Dictionary,w: float,send: Callable,board: bool) -> void:
	# Two static gradient layers over a bundled project map. No rendered UI image.
	var frame:=K.block(panel,1,1,w-2,BANNER,K.CARD,K.CLEAR,15)
	frame.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	var fixtures:Array=club.get("meetings",[])
	var map_name:=str(fixtures[0].map) if not fixtures.is_empty() and not str(fixtures[0].map).is_empty() else "MIRAGE"
	var photo:=K.pic(frame,Art.map_art(map_name),0,0,w,BANNER)
	photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.modulate=Color("#b2d8fa")
	var gradient:=GradientTexture2D.new()
	var ramp:=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.0,0.30,0.61,1.0])
	ramp.colors=PackedColorArray([Color("#10294b"),Color("#0e2848f5"),Color("#16365cc8"),Color("#274f7b50")])
	gradient.gradient=ramp
	var shade:=K.pic(frame,gradient,0,0,w,BANNER)
	shade.stretch_mode=TextureRect.STRETCH_SCALE
	var dark:=GradientTexture2D.new()
	dark.fill_from=Vector2(0,0)
	dark.fill_to=Vector2(0,1)
	var v:=Gradient.new()
	v.colors=PackedColorArray([Color("#0a1e3900"),Color("#0b1c34cd")])
	dark.gradient=v
	K.pic(frame,dark,0,0,w,BANNER).stretch_mode=TextureRect.STRETCH_SCALE
	K.block(panel,1,BANNER-10,w-2,12,K.CARD)
	K.block(panel,1,BANNER-11,w-2,1,Color("#324760"))
	K.pic(frame,club.logo,23,17,101,101)
	var heading:=K.txt(frame,club.name,148,15,w-410,56,36 if str(club.name).length()<17 else 29,K.WHITE,true)
	heading.tooltip_text=club.name
	var idx:=148.0
	var place:=K.number(club,"rank")
	for entry in [[str(club.tier),65,Meetings.Meta.tint(club)],["№%s в мире"%place if place!="—" else "Без места",146,K.INK],[K.number(club,"points")+" очк.",129,K.GOLD]]:
		var label:=str(entry[0])
		var width:=float(entry[1])
		var badge:=K.block(frame,idx,79,width,37,Color("#081523bc"),Color(entry[2],0.35),7)
		K.txt(badge,label,0,0,width,37,17,entry[2],true,K.MID)
		idx+=width+8
	if board and w>=915 and club.has("prize"):
		K.txt(frame,"$%d призовых"%int(club.prize),idx,79,w-252-idx,37,16,K.GREEN,true)
	var b:=K.btn(panel,"Открыть страницу клуба "+str(club.name),w-237,42,207,54,send.bind("CLUB",{"tag":club.tag,"label":club.name}),Color("#dceeff"),K.CLEAR,10,Color("#ffffff"))
	b.name="HLTVSceneClub_"+str(club.tag)
	K.txt(b,"Открыть клуб",14,0,153,56,19,Color("#0e2843"),true,K.MID)
	K.icon(b,"open",170,17,22,Color("#0e2843"))
	_recent_titles(frame,club,w,send)

static func _recent_titles(parent:Control,club:Dictionary,w:float,send:Callable)->void:
	var rail:=K.block(parent,17,124,w-34,30,Color("#0c1a2b"),Color("#3a4b64"),6)
	var recent:Array=club.get("recent_titles",[])
	var tag:=str(club.tag)
	var focus:="HLTVPreviewTrophies_"+tag
	K.icon(rail,"cup",9,6,18,K.MUTED)
	var count:=int(club.get("titles",-1))
	var tallies:Dictionary=club.get("trophy_counts",{})
	K.txt(rail,"Титулы "+K.number(club,"titles"),34,0,90,30,14,K.INK,true)
	Titles.tier_counts(rail,tallies,124,0,127,30,13)
	var all:=K.btn(rail,"Выигранные турниры клуба "+str(club.name)+"\n"+Titles.caption_count(tallies,count),w-153,1,118,28,
		send.bind("TITLES",{"tag":tag,"count":count,"focus":focus}),K.SELECTED,K.LINE,5,K.HIGH)
	all.name=focus
	all.accessibility_name=all.tooltip_text
	all.set_meta("trophy_counts",tallies)
	K.txt(all,"Список  ↗",0,0,118,28,14,K.WHITE,true,K.MID)
	var width:=w-422.0
	if recent.is_empty():
		K.txt(rail,"Нет в сохранённом архиве",259,0,width,30,14,K.MUTED)
		return
	var shown:=mini(recent.size(),2 if width>=430.0 else 1)
	var part:=floorf(width/shown)
	for i in shown:
		var caption:=Titles.caption(recent[i])
		var text:=K.txt(rail,caption,259+i*part,0,part-10,30,14,K.INK)
		text.tooltip_text=caption
		text.mouse_filter=Control.MOUSE_FILTER_PASS

static func _roster(panel: Control,club: Dictionary,w: float,h: float,send: Callable,hint: Callable) -> void:
	var top:=BANNER+4
	var grid_y:=top+82
	var step:=floorf((h-grid_y-11)/5)
	var members: Array=club.lineup
	K.txt(panel,"Основной состав",28,top,396,48,23,K.WHITE,true)
	var staff:=preload("res://scripts/club_staff_ui.gd").bar(panel,str(club.tag),true)
	K.place(staff,251,top+7,w-320,34)
	var info:=K.hit(panel,"Показатели с последнего перехода\n"+MATCH_HELP+"\n\nK/D: убийства / смерти\nADR: урон за раунд\nAVG: убийства за карту\nRTG: рейтинг на официальных картах",w-61,top+1,43,43,send.bind("PRO_STATS",{}))
	K.icon(info,"info",11,11,21,K.MUTED)
	var elo_x:=w*0.369
	var metrics: Array=[w*0.528,w*0.654,w*0.745,w*0.836,w*0.926]
	if members.is_empty():
		K.txt(panel,"Нет данных о составе",24,grid_y,w-48,116,22,K.MUTED,true,K.MID)
		return
	K.txt(panel,"Игрок и основная роль",33,top+42,246,38,16,K.MUTED,true)
	K.txt(panel,"FACEIT ELO",elo_x-82,top+42,164,38,16,K.MUTED,true,K.MID)
	for j in DATA.size():
		var col: float=metrics[j]
		var width:=136 if j==0 else 82
		var tip:=K.block(panel,col-width*0.5,top+42,width,38,K.CLEAR)
		tip.mouse_filter=Control.MOUSE_FILTER_PASS
		tip.tooltip_text=str(DATA[j][2])
		K.txt(tip,DATA[j][0],0,0,width,38,16,K.SKY if j==0 else K.MUTED,true,K.MID)
	K.block(panel,24,grid_y-1,w-48,1,K.LINE)
	for i in mini(5,members.size()):
		var p:Dictionary=members[i]
		var y:=grid_y+i*step
		var nickname:=str(p.name)
		var payload:={"id":str(p.id),"label":nickname}
		var face:=minf(57,step-12)
		var profile:=K.hit(panel,"Профиль: "+nickname,20,y+3,elo_x-114,step-6,send.bind("PROFILE",payload))
		profile.name="HLTVCompactPlayer_"+str(p.id)
		var avatar:=K.block(profile,11,(step-6-face)*0.5,face,face,Color("#263951"),K.CLEAR,10)
		avatar.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
		if p.get("photo")!=null: K.pic(avatar,p.photo,0,0,face,face)
		else: K.txt(avatar,nickname.left(1),0,0,face,face,20,K.INK,true,K.MID)
		# The coach's assignment is part of this five, not a change of
		# specialization. Keep all labels inside the existing hit target.
		var roles:Dictionary=p.get("roles",{})
		if roles.is_empty(): roles=preload("res://scripts/hltv_teams/role_labels.gd").describe({},str(p.id),p,true)
		var extra:=not str(roles.assignment).is_empty()
		var mid:=(step-6)*0.5
		var text_width:=elo_x-face-146
		var label_x:=face+28
		profile.tooltip_text+="\n"+str(roles.hint)
		hint.call(profile,p)
		var heading:=str(roles.heading).replace("Энтри-фраггер","Энтри")
		if extra:
			K.txt(profile,nickname,label_x,mid-27,text_width,20,17,K.WHITE,true)
			K.txt(profile,heading,label_x,mid-8,text_width,17,14,roles.ink,true)
			K.txt(profile,str(roles.assignment).replace("Энтри-фраггер","Энтри"),label_x,mid+9,text_width,18,14,K.INK)
		else:
			K.txt(profile,nickname,label_x,mid-25,text_width,27,19,K.WHITE,true)
			K.txt(profile,heading,label_x,mid+1,text_width,23,16,roles.ink,true)
		var elo:=int(p.get("elo",-1))
		var e:=K.hit(panel,"Уровень %d · %d ELO\nОткрыть FACEIT"%[int(p.get("level",0)),elo] if elo>=100 else "Нет рейтинга FACEIT",elo_x-76,y+4,152,step-8,send.bind("FACEIT",payload))
		e.name="HLTVFaceitRank_"+str(p.id)
		e.disabled=elo<100
		if elo>=100:
			if p.get("badge")!=null: K.pic(e,p.badge,20,(step-44)*0.5,36,36)
			K.txt(e,str(elo),65,0,77,step-8,20,K.INK,true)
		else: K.txt(e,"—",0,0,152,step-8,20,K.MUTED,false,K.MID)
		var since:=" с "+Calendar.date_text(int(p.stint_start)) if p.has("stint_start") else ""
		var tip:="%s · Матчи за клуб%s: %s"%[nickname,since,metric(p,"club_matches")]
		tip+="\n"+("Серия BO3 считается одним матчем." if p.has("club_matches") else "Недостаточно данных о сроке в клубе или сыгранных матчах.")
		tip+="\n\nОфициальные карты за этот период: "+str(p.get("maps","—"))
		for d in DATA:
			if d[1]=="club_matches": continue
			var exact:=metric(p,d[1])
			if d[1] in ["adr","avg_kills"] and p.get(d[1])!=null: exact="%.1f"%float(p[d[1]])
			tip+="\n"+d[2]+": "+exact
		var start:float=metrics[0]-68
		var stats:=K.hit(panel,tip,start,y+4,w-start-20,step-8,send.bind("METRICS",payload))
		stats.name="HLTVPlayerMetrics_"+str(p.id)
		for j in DATA.size():
			var key:=str(DATA[j][1])
			var val:=metric(p,key)
			var color:=(K.SKY if key=="club_matches" else K.INK) if val!="—" else K.DIM
			var x:float=metrics[j]-start
			if key=="rating" and val!="—":
				var rtg:=float(p.rating)
				color=K.GREEN if rtg>=1.15 else (K.RED if rtg<0.90 else K.INK)
				K.block(stats,x-38,(step-46)*0.5,76,38,Color(color,0.09),K.CLEAR,7)
			K.txt(stats,val,x-41,0,82,step-8,20,color,key in ["club_matches","rating"],K.MID)
		if i<4: K.block(panel,27,y+step-1,w-54,1,Color("#203043"))
