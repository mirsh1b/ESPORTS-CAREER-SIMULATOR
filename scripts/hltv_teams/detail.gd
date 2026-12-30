extends RefCounted
const Strength=preload("res://scripts/hltv_teams/strength.gd")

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
const Staff = preload("res://scripts/club_staff_ui.gd")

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
	var roomy := h >= 1070.0
	var space := 24.0 if roomy else 18.0
	var banner := roundf(h * 0.21)
	var form_h := roundf(h * 0.30)
	var center := h - banner - form_h - space * 2.0
	_hero(parent,club,w,banner,send,board)
	var panel := K.block(parent,0,banner+space,w,center,K.CARD,K.LINE,14)
	if board:
		_summary(panel,club,w,center,send,hint)
	else:
		_roster(panel,club,w,center,send,hint)
	var form:=Meetings.new()
	parent.add_child(form)
	K.place(form,0,h-form_h,w,form_h)
	var map_action:=func(id:int):send.call("MEETING",{"id":id})
	var series_action:=func(key:String,focus:String):send.call("MEETING_SERIES",{"key":key,"focus":focus,"tag":club.tag})
	var all_action:=func():send.call("MEETING_ARCHIVE",{"tag":club.tag})
	form.setup(club.get("meetings",[]),map_action,3,series_action,all_action)

static func _hero(parent: Control, club: Dictionary, w: float, h: float, send: Callable, board: bool) -> void:
	var frame := K.block(parent,0,0,w,h,K.CARD,K.LINE,15)
	frame.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	var fixtures:Array=club.get("meetings",[])
	var map_name:=str(fixtures[0].map) if not fixtures.is_empty() and not str(fixtures[0].map).is_empty() else "MIRAGE"
	K.backdrop(frame,Art.map_art(map_name))
	var large:=w>=1360 and h>190
	var icon:=minf(h*0.68,w*0.13)
	var start:=icon+53
	var mid:=h*0.5
	var action_w:=270.0 if large else 187.0
	var action_h:=70.0 if large else 52.0
	var right:=w-action_w-33
	K.pic(frame,K.crest(club.tag,club.logo),25,mid-icon*0.5,icon,icon)
	var heading:=K.txt(frame,club.name,start,mid-65,right-start-14,73,61 if large else (34 if w<925 else 44),K.WHITE,true)
	heading.tooltip_text=club.name
	heading.mouse_filter=Control.MOUSE_FILTER_PASS
	var label_size:=20 if large else (15 if w<970 else 17)
	var y:=mid+16
	var tint:=Meetings.Meta.tint(club)
	var flag:=K.block(frame,start,y,53,36,Color(tint,0.15),K.CLEAR,7)
	K.txt(flag,club.tier,0,0,53,36,label_size,tint,true,K.MID)
	var rank:=K.number(club,"rank")
	var span:=minf(325.0,maxf(180.0,right-start-215))
	var rank_label:="№ "+rank+(" в мире" if span>=260 else "") if rank!="—" else "Без места"
	K.txt(frame,rank_label+" / "+K.number(club,"points")+" очк.",start+68,y,span,36,label_size,K.WHITE,true)
	var focus:="HLTVPreviewTrophies_"+str(club.tag)
	var count:=int(club.get("titles",-1))
	var tallies:Dictionary=club.get("trophy_counts",{})
	var tip:="Выигранные турниры · "+Titles.caption_count(tallies,count)
	for title in club.get("recent_titles",[]): tip+="\n"+Titles.caption(title)
	var trophy:=K.hit(frame,tip,start+72+span,y,134,36,send.bind("TITLES",{"tag":club.tag,"count":count,"focus":focus}))
	trophy.name=focus
	trophy.set_meta("trophy_counts",tallies)
	K.icon(trophy,"cup",3,7,22,K.GOLD)
	K.txt(trophy,"Титулы "+K.number(club,"titles"),32,0,102,36,label_size,K.GOLD,true)
	var b:=K.btn(frame,"Открыть страницу клуба "+str(club.name),right,mid-action_h/2,action_w,action_h,send.bind("CLUB",{"tag":club.tag,"label":club.name}),Color("#eaf5ff"),K.CLEAR,10,Color.WHITE)
	b.name="HLTVSceneClub_"+str(club.tag)
	K.txt(b,"Открыть клуб",9,0,action_w-48,action_h,22 if large else 18,Color("#081d34"),true,K.MID)
	K.icon(b,"open",action_w-36,action_h/2-11,22,Color("#081d34"))
	if board and club.has("prize"):
		K.txt(frame,"$%d призовых"%int(club.prize),right,mid+action_h/2+4,action_w,29,16,K.WHITE,true,K.MID)

static func _summary(panel: Control, club: Dictionary, w: float, h: float, send: Callable, hint: Callable) -> void:
	var band:=roundf(h*0.255)
	var ratio:="—"
	if int(club.get("series",0))>0: ratio="%.0f%%"%(100.0*float(club.wins)/float(club.series))
	var specs:=[["Победы",K.number(club,"wins")+" / "+K.number(club,"series")],["Доля побед",ratio],["OVR",Strength.value(club,"ovr")],["Боевая сила",Strength.value(club,"power")],["Титулы",K.number(club,"titles")]]
	var unit:=w/specs.size()
	for j in specs.size():
		K.txt(panel,specs[j][0],j*unit,4,unit,band*0.43,18 if h>425 else 15,K.MUTED,false,K.MID)
		K.txt(panel,specs[j][1],j*unit,band*0.41,unit,band*0.52,30 if h>425 else 22,[K.WHITE,K.GREEN,K.WHITE,K.WHITE,K.GOLD][j],true,K.MID)
		if j>0: K.block(panel,j*unit,band*0.2,1,band*0.6,K.LINE)
	K.block(panel,0,band-1,w,1,K.LINE)
	var box:=Control.new()
	panel.add_child(box)
	K.place(box,0,band,w,h-band)
	_roster(box,club,w,h-band,send,hint)

static func _roster(panel: Control,club: Dictionary,w: float,h: float,send: Callable,hint: Callable) -> void:
	var compact:=h<315 or w<1020
	var roomy:=w>1390 and h>390
	var margin:=25.0 if roomy else 15.0
	var top:=73.0 if roomy else (42.0 if compact else 57.0)
	var gutter:=17.0 if roomy else 10.0
	var staff_h:=34.0 if compact else 52.0
	var bottom:=h-margin-staff_h
	var height:=bottom-top-gutter
	var span:=(w-2*margin-4*gutter)/5.0
	K.icon(panel,"team",margin,top*0.5-12,24,K.SKY)
	K.txt(panel,"Основной состав",margin+36,0,w*0.46,top,30 if roomy else 21,K.WHITE,true)
	var info:=K.hit(panel,MATCH_HELP+"\nОткрыть статистику",w*0.5,2,w*0.5-margin,top-4,send.bind("PRO_STATS",{}))
	K.txt(info,"FACEIT ELO     /     RTG за клуб",0,0,w*0.5-margin-32,top-4,20 if roomy else 16,K.MUTED,false,K.END)
	K.icon(info,"info",w*0.5-margin-21,top*0.5-12,20,K.MUTED)
	var staff:=Staff.bar(panel,str(club.tag),compact)
	K.place(staff,margin,bottom,w-2*margin,staff_h)
	for i in 5:
		var tile:=K.block(panel,margin+i*(span+gutter),top,span,height,K.HIGH,K.LINE,11)
		if i>=club.lineup.size():
			K.icon(tile,"team",span/2-18,height/2-38,36,K.DIM)
			K.txt(tile,"Нет данных",0,height/2+2,span,33,16,K.MUTED,false,K.MID)
			continue
		var p:Dictionary=club.lineup[i]
		var nickname:=str(p.name)
		var payload:={"id":str(p.id),"label":nickname}
		var foot:=58.0 if roomy else (35.0 if compact else 45.0)
		var ph:=height-foot
		var frame:=K.block(tile,1,1,span-2,ph,K.DARK,K.CLEAR,10)
		frame.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
		K.cover(frame,p.get("photo"),nickname)
		var roles:Dictionary=p.get("roles",{})
		if roles.is_empty(): roles=preload("res://scripts/hltv_teams/role_labels.gd").describe({},str(p.id),p,true)
		var extra:=not str(roles.assignment).is_empty()
		var label_h:=29.0 if roomy else (19.0 if compact else 23.0)
		var label_top:=ph-8-label_h*(2 if extra else 1)
		var role:=str(roles.heading)
		if compact: role=role.replace("Энтри-фраггер","Энтри")
		K.txt(tile,nickname,13,label_top-label_h-10,span-26,label_h+10,30 if roomy else (19 if compact else 23),K.WHITE,true)
		K.txt(tile,role,13,label_top,span-26,label_h,20 if roomy else (14 if compact else 16),K.INK)
		if extra: K.txt(tile,str(roles.assignment).replace("Энтри-фраггер","Энтри"),13,label_top+label_h,span-26,label_h,17 if roomy else 13,K.SKY)
		var profile:=K.hit(tile,"Профиль: "+nickname+"\n"+str(roles.hint),0,0,span,ph,send.bind("PROFILE",payload))
		profile.name="HLTVCompactPlayer_"+str(p.id)
		hint.call(profile,p)
		var elo:=int(p.get("elo",-1))
		var e:=K.hit(tile,K.role(elo)+"\nОткрыть FACEIT",0,ph,span*0.6,foot,send.bind("FACEIT",payload))
		e.name="HLTVFaceitRank_"+str(p.id)
		e.disabled=elo<100
		var elo_text:=K.grouped(elo) if span*0.6<120 else K.role(elo)
		K.txt(e,elo_text if elo>=100 else "—",12,0,span*0.6-12,foot,19,K.MUTED)
		var tip:=nickname+" · Официальная статистика"
		for d in DATA: tip+="\n"+str(d[0])+": "+metric(p,d[1])
		tip+="\n"+MATCH_HELP
		var stats:=K.hit(tile,tip,span*0.6,ph,span*0.4,foot,send.bind("METRICS",payload))
		stats.name="HLTVPlayerMetrics_"+str(p.id)
		var ink:=K.GREEN if p.get("rating")!=null and float(p.rating)>=1.15 else K.WHITE
		K.txt(stats,metric(p,"rating"),0,0,span*0.4-12,foot,24 if roomy else (15 if compact else 18),ink,true,K.END)
