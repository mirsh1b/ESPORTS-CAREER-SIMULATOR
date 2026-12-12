extends RefCounted

const K = preload("res://scripts/hltv_teams/kit.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Role = preload("res://scripts/role_choice.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const MATCH_HELP := "Матчи за клуб с последнего перехода или возвращения.\nУчитываются только выходы игрока на официальные карты.\nСерия BO3 — один матч. Замены партнёров не обнуляют счётчик.\n«—» означает, что дата перехода или архив неполны."
const DATA := [
	["Матчи за клуб","club_matches",MATCH_HELP],
	["K/D","kd","Убийства / смерти"],
	["ADR","adr","Средний урон за раунд"],
	["AVG","avg_kills","Среднее число убийств за карту"],
	["RTG","rating","Рейтинг на официальных картах"],
]
const BANNER:=195.0

static func metric(p: Dictionary,k: String) -> String:
	if p.get(k)==null: return "—"
	if k=="club_matches": return str(int(p[k]))
	if k in ["adr","avg_kills"]: return "%.0f"%float(p[k])
	return "%.2f"%float(p[k])

static func draw(parent: Control,club: Dictionary,w: float,h: float,leaders: Array,send: Callable,all_ranks: Callable,board: bool,hint: Callable) -> void:
	var main_h:=h-144
	var panel:=K.block(parent,0,0,w,main_h,K.CARD,K.LINE,16)
	if club.is_empty():
		K.icon(panel,"search",w*0.5-25,main_h*0.48-72,50,K.DIM)
		K.txt(panel,"Измените запрос или выберите другой тир",35,main_h*0.48,w-70,65,21,K.MUTED,true,K.MID)
	else:
		_hero(panel,club,w,send)
		_roster(panel,club,w,main_h,send,hint)
	if not board: _leaders(parent,w,h-122,leaders,all_ranks,send)
	else: _form(parent,w,h-122,club,send)

static func _hero(panel: Control,club: Dictionary,w: float,send: Callable) -> void:
	# Two static gradient layers over a bundled project map. No rendered UI image.
	var frame:=K.block(panel,1,1,w-2,BANNER,K.CARD,K.CLEAR,15)
	frame.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	var photo:=K.pic(frame,Art.map_art("MIRAGE"),0,0,w,BANNER)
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
	K.pic(frame,club.logo,30,30,130,130)
	K.txt(frame,club.name,186,34,w-456,64,43 if str(club.name).length()<13 else 33,K.WHITE,true)
	var bits:Array=[str(club.tier)]
	if club.get("rank")!=null: bits.append("№%d в мире"%int(club.rank))
	if club.get("points")!=null: bits.append(str(int(club.points))+" очк.")
	K.txt(frame,"    /    ".join(bits),188,103,w-440,41,20,Color("#c1d9f3"))
	var b:=K.btn(panel,"Открыть страницу клуба "+str(club.name),w-242,66,210,56,send.bind("CLUB",{"tag":club.tag,"label":club.name}),Color("#dceefc"),K.CLEAR,10,Color("#ffffff"))
	b.name="HLTVSceneClub_"+str(club.tag)
	K.txt(b,"Открыть клуб",14,0,153,56,19,Color("#0e2843"),true,K.MID)
	K.icon(b,"open",170,17,22,Color("#0e2843"))

static func _roster(panel: Control,club: Dictionary,w: float,h: float,send: Callable,hint: Callable) -> void:
	var top:=BANNER+4
	var grid_y:=top+100
	var step:=floorf((h-grid_y-11)/5)
	var members: Array=club.lineup
	K.txt(panel,"Основной состав",32,top,396,59,25,K.WHITE,true)
	K.txt(panel,"Матчи с перехода · Карты за карьеру",w-493,top,426,59,17,K.MUTED,false,K.END)
	var info:=K.hit(panel,MATCH_HELP+"\n\nK/D: убийства / смерти\nADR: урон за раунд\nAVG: убийства за карту\nRTG: рейтинг на официальных картах",w-61,top+9,43,43,send.bind("PRO_STATS",{}))
	K.icon(info,"info",11,11,21,K.MUTED)
	var elo_x:=w*0.369
	var metrics: Array=[w*0.528,w*0.654,w*0.745,w*0.836,w*0.926]
	if members.is_empty():
		K.txt(panel,"Нет данных о составе",24,grid_y,w-48,116,22,K.MUTED,true,K.MID)
		return
	K.txt(panel,"Игрок и роль",33,top+55,218,43,16,K.MUTED,true)
	K.txt(panel,"FACEIT ELO",elo_x-82,top+55,164,43,16,K.MUTED,true,K.MID)
	for j in DATA.size():
		var col: float=metrics[j]
		var width:=136 if j==0 else 82
		var tip:=K.block(panel,col-width*0.5,top+55,width,43,K.CLEAR)
		tip.mouse_filter=Control.MOUSE_FILTER_PASS
		tip.tooltip_text=str(DATA[j][2])
		K.txt(tip,DATA[j][0],0,0,width,43,16,K.SKY if j==0 else K.MUTED,true,K.MID)
	K.block(panel,24,grid_y-1,w-48,1,K.LINE)
	for i in mini(5,members.size()):
		var p:Dictionary=members[i]
		var y:=grid_y+i*step
		var nickname:=str(p.name)
		var payload:={"id":str(p.id),"label":nickname}
		var face:=minf(57,step-12)
		var profile:=K.hit(panel,"Профиль: "+nickname,20,y+3,elo_x-114,step-6,send.bind("PROFILE",payload))
		profile.name="HLTVCompactPlayer_"+str(p.id)
		hint.call(profile,p)
		var avatar:=K.block(profile,11,(step-6-face)*0.5,face,face,Color("#263951"),K.CLEAR,10)
		avatar.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
		if p.get("photo")!=null: K.pic(avatar,p.photo,0,0,face,face)
		else: K.txt(avatar,nickname.left(1),0,0,face,face,20,K.INK,true,K.MID)
		# Both labels stay inside the same clickable profile; ELO and stats
		# keep their own hit targets even when a nickname is ellipsized.
		var role:=Role.recorded(p)
		var caption:=Role.title(role,true) if role in Role.ROLES else "Роль не указана"
		var mid:=(step-6)*0.5
		var text_width:=elo_x-face-146
		K.txt(profile,nickname,face+28,mid-28,text_width,29,20,K.WHITE,true)
		K.txt(profile,caption,face+28,mid+1,text_width,24,16,Role.ink(role),true)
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
		tip+="\n\nОфициальных карт за карьеру в архиве: %d"%int(p.get("maps",0))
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

static func _leaders(parent: Control,w: float,y: float,leaders: Array,all_ranks: Callable,send: Callable) -> void:
	var card:=K.block(parent,0,y,w,122,K.CARD,K.LINE,14)
	K.icon(card,"crown",27,16,24,K.GOLD)
	K.txt(card,"Мировой рейтинг",62,6,355,44,20,K.WHITE,true)
	var more:=K.hit(card,"Весь рейтинг клубов",w-204,5,183,45,all_ranks)
	K.txt(more,"Все клубы",0,0,140,45,17,K.SKY,true,K.END)
	K.icon(more,"arrow",151,13,19,K.SKY)
	var width:=(w-32)/3
	for i in mini(3,leaders.size()):
		var club:Dictionary=leaders[i]
		var x:=16.0+width*i
		var b:=K.hit(card,"Клуб "+str(club.name),x,54,width-1,55,send.bind("CLUB",{"tag":club.tag,"label":club.name}))
		K.txt(b,"#"+K.number(club,"rank"),5,0,42,55,18,K.GOLD if i==0 else K.MUTED,true,K.MID)
		K.pic(b,club.logo,57,9,38,38)
		K.txt(b,club.name,106,0,width-209,55,20,K.INK,true)
		K.txt(b,K.number(club,"points"),width-106,0,78,55,18,K.MUTED,false,K.END)
		if i>0: K.block(card,x-5,64,1,33,K.LINE)

static func _form(parent: Control,w: float,y: float,club: Dictionary,send: Callable) -> void:
	var card:=K.block(parent,0,y,w,122,K.CARD,K.LINE,14)
	K.txt(card,"Последние карты",27,6,w-54,45,20,K.WHITE,true)
	var form:Array=club.get("form",[])
	if form.is_empty(): K.txt(card,"Нет данных",27,52,w-54,51,18,K.MUTED)
	for i in mini(5,form.size()):
		var mark:="В" if form[i].won else "П"
		var tile:=K.btn(card,form[i].tip,26+64*i,57,52,45,send.bind("RESULTS",{"id":form[i].id}),K.HIGH)
		K.txt(tile,mark,0,0,52,45,18,K.GREEN if mark=="В" else K.RED,true,K.MID)

