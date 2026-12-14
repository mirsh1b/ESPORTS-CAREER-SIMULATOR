extends RefCounted

const K=preload("res://scripts/hltv_teams/kit.gd")
const Cups=preload("res://scripts/hltv_statistics/cup_index.gd")
const MapMeta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Scene=preload("res://scripts/hltv_scene_ui.gd")
const Portal=preload("res://scripts/hltv_design.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Names=preload("res://scripts/game_data.gd")
const Badge=preload("res://scripts/faceit_level_badge.gd")
const Role=preload("res://scripts/role_choice.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Stats=preload("res://scripts/pro_stats.gd")
const HERO:=210.0

static func draw(u,t:Control,w:float,h:float,p:Dictionary)->void:
	match str(u.filtered_view):
		"teams","events":_group(u,t,w,h,p)
		"results":_result(u,t,w,h,p)
		_:_player(u,t,w,h,p)

static func _background(t:Control,w:float,map_id:String)->Control:
	var frame:=K.block(t,1,1,w-2,HERO,K.CARD,K.CLEAR,14)
	frame.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	if not map_id.is_empty():
		var photo:=K.pic(frame,Art.map_art(map_id),0,0,w,HERO)
		photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		photo.modulate=Color("#b2d8fa")
	var gradient:=GradientTexture2D.new()
	var ramp:=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.0,0.35,0.70,1.0])
	ramp.colors=PackedColorArray([Color("#10294b"),Color("#0e2848f5"),Color("#16365cc8"),Color("#274f7b50")])
	gradient.gradient=ramp
	K.pic(frame,gradient,0,0,w,HERO).stretch_mode=TextureRect.STRETCH_SCALE
	K.block(t,1,HERO-10,w-2,12,K.CARD)
	K.block(t,1,HERO-10,w-2,1,Color("#324760"))
	return frame

static func _eyebrow(frame:Control,title:String,w:float,leader:bool=false)->void:
	K.icon(frame,"crown" if leader else "list",25,26,22,K.GOLD if leader else K.SKY)
	K.txt(frame,title,58,18,w-70,39,16,K.GOLD if leader else K.SKY,true)

static func _action(t:Control,w:float,h:float,caption:String,cb:Callable)->void:
	var b:=K.btn(t,caption,24,h-74,w-48,51,cb,K.SELECTED,Color("#325e8b"),9,Color("#265681"))
	b.accessibility_name=caption
	K.txt(b,caption,23,0,w-100,51,18,K.SKY,true,K.MID)
	K.icon(b,"open",w-91,15,21,K.SKY)

static func _metrics(t:Control,w:float,items:Array)->void:
	var sw:=(w-32)/items.size()
	for i in items.size():
		var x:=16.0+sw*i
		var item:Array=items[i]
		K.txt(t,str(item[0]),x,219,sw,30,16,K.MUTED,false,K.MID)
		K.txt(t,str(item[1]),x,248,sw,43,26,item[2] if item.size()>2 else K.WHITE,true,K.MID)
		if i>0:K.block(t,x,228,1,56,K.LINE)
	K.block(t,24,309,w-48,1,K.LINE)

static func _player(u,t:Control,w:float,h:float,p:Dictionary)->void:
	var roster:bool=u.filtered_view=="roster"
	var played:=Stats.player_maps(u.maps,str(p.id),"" if roster else str(u.opts.team))
	var recent:Array=played.slice(0,5)
	var frame:=_background(t,w,str(played[0].match.map) if not played.is_empty() else "MIRAGE")
	var face:=K.pic(frame,Portal.portrait(u.host,str(p.id)),w-204,0,204,204)
	face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var fade:=GradientTexture2D.new()
	var ramp:=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.0,clampf(1.0-204.0/w,0.42,0.77),0.81,1.0])
	ramp.colors=PackedColorArray([Color("#10294b"),Color("#10294b"),Color("#10294b06"),Color("#10294b00")])
	fade.gradient=ramp
	K.pic(frame,fade,0,0,w,HERO).stretch_mode=TextureRect.STRETCH_SCALE
	var first:bool=not roster and int(u.selected)==0
	_eyebrow(frame,"Первый в выборке" if first else ("Игрок состава" if roster else "Место в выборке: %d"%(u.selected+1)),w-177,first)
	var player:=K.hit(frame,"Профиль HLTV: "+str(p.name),18,62,w-202,66,u.emit_action.bind("player",{"id":p.id,"name":p.name}))
	player.accessibility_name=player.tooltip_text
	K.txt(player,str(p.name),5,0,w-218,65,41 if str(p.name).length()<11 else 28,K.WHITE,true)
	var points:=Scene.faceit_elo(u.host,str(p.id))
	var elo:=K.hit(frame,"Перейти в FACEIT" if points>=100 else "Нет рейтинга FACEIT",20,130,193,49,Callable(u.host,"_open_context_profile").bind(str(p.id),"FACEIT"))
	elo.accessibility_name=elo.tooltip_text
	elo.disabled=points<100
	if not elo.disabled:
		K.pic(elo,Badge.texture(points),2,3,41,41)
		K.txt(elo,"%d ELO"%points,55,0,135,49,19,K.WHITE,true)
	else:K.txt(elo,"FACEIT  —",4,0,167,49,18,K.MUTED,true)
	var ratio:="%.0f%%"%(100.0*float(p.wins)/float(p.maps)) if int(p.get("maps",0))>0 else "—"
	_metrics(t,w,[["Карты",str(p.get("maps","—"))],["Победы",ratio],["ADR",Scene.metric(p,"adr")],["RTG",Scene.metric(p,"rating"),K.GREEN if float(p.get("rating",0))>=1.15 else K.WHITE]])
	K.txt(t,"Последние карты",25,321,w-54,43,21,K.WHITE,true)
	var step:=minf(67.0,floorf((h-472.0)/5.0))
	if recent.is_empty():
		K.txt(t,"Пока нет официальных карт",26,405,w-52,57,18,K.MUTED,false,K.MID)
	for i in recent.size():
		var entry:Dictionary=recent[i]
		var side:=int(entry.row[Stats.SIDE])
		var m:Dictionary=entry.match
		var b:=_match_link(u,t,w,m,371+i*step,step)
		var opponent:=str(m.b if side==0 else m.a)
		var a:=int(m.score_a if side==0 else m.score_b)
		var b_score:=int(m.score_b if side==0 else m.score_a)
		_mark(b,a>b_score,step)
		K.pic(b,Art.logo(opponent),40,(step-32)*0.5,30,30)
		K.txt(b,Names.club_display_name(opponent),81,0,w*0.36-49,step-1,17,K.INK,true)
		K.txt(b,str(m.map).capitalize(),w*0.43,0,w*0.21,step-1,16,K.MUTED,false,K.MID)
		K.txt(b,"%d:%d"%[a,b_score],w-207,0,82,step-1,17,K.GREEN if a>b_score else K.RED,true,K.MID)
		K.txt(b,"%.2f"%float(entry.row[Stats.RATING]),w-131,0,59,step-1,17,K.WHITE,true,K.END)
	_action(t,w,h,"Открыть профиль игрока",u.emit_action.bind("player",{"id":p.id,"name":p.name}))

static func _mark(b:Button,won:bool,step:float)->void:
	var ink:=K.GREEN if won else K.RED
	K.block(b,3,(step-26)*0.5,26,26,Color(ink,0.13),K.CLEAR,6)
	K.txt(b,"В" if won else "П",3,0,26,step-1,15,ink,true,K.MID)

static func _match_link(u,t:Control,w:float,m:Dictionary,y:float,step:float)->Button:
	var caption:=Calendar.date_text(int(m.day))+" · "+str(m.event)+" · "+str(m.map).capitalize()
	var b:=K.hit(t,caption,19,y,w-38,step-1,u.emit_action.bind("match",{"id":m.id}))
	b.accessibility_name=caption
	K.icon(b,"chev",w-63,(step-18)*0.5,17,K.DIM)
	K.block(b,6,step-1,w-50,1,K.LINE)
	return b

static func _group(u,t:Control,w:float,h:float,p:Dictionary)->void:
	var team:bool=u.filtered_view=="teams"
	var records:Array=p.get("records",[])
	if team:
		for m in u.maps:
			if p.name in [m.a,m.b]:records.append(m)
	var latest:=Scene.latest_maps(records,5)
	var frame:=_background(t,w,str(latest[0].map) if not latest.is_empty() else "")
	if team:_eyebrow(frame,"Команда",w)
	else:
		MapMeta.badge(frame,p,25,22)
		K.txt(frame,"Турнир",100,18,w-131,39,16,MapMeta.tint(p),true)
	var title:=Names.club_display_name(str(p.name)) if team else Cups.title(p)
	var caption:=K.txt(frame,title,24,62 if team else 51,w-195 if team else w-121,77 if team else 58,32 if title.length()<14 else 24,K.WHITE,true)
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	caption.max_lines_visible=2
	if team:K.pic(frame,Art.logo(str(p.name)),w-153,39,120,120)
	else:
		K.icon(frame,"cup",w-91,33,66,MapMeta.tint(p))
		var champion:=Cups.champion(p)
		if not champion.is_empty():
			var label:=Names.club_display_name(champion)
			var club:=K.hit(frame,"Победитель: "+label,21,109,w-42,40,u.emit_action.bind("group",{"key":"team","name":champion}))
			club.accessibility_name=club.tooltip_text
			K.pic(club,Art.logo(champion),4,3,33,33)
			K.txt(club,"Победитель   ·   "+label,47,0,w-105,40,17,K.GOLD,true)
		elif not p.cup.is_empty() and not p.cup.finished and not p.cup.blocked:
			K.txt(frame,"Идёт турнир",26,109,w-62,40,16,K.SKY,true)
	var stamp:=Calendar.date_text(int(p.last_day))+"   ·   Последняя карта"
	if not team and records.is_empty():stamp=Calendar.date_text(int(p.cup.start))+"   ·   Начало турнира"
	K.txt(frame,stamp,26,145 if team else 152,w-52,37,17,K.INK)
	var last:Array=["Победы","%.0f%%"%(100.0*float(p.wins)/maxf(1.0,float(p.maps))),K.GREEN if int(p.wins)*2>=int(p.maps) else K.RED] if team else ["Раунды",str(p.rounds)]
	_metrics(t,w,[["Карты",str(p.maps)],["Игроки",str(p.players.size())],last])
	K.txt(t,"Последние карты" if not latest.is_empty() else "Нет протоколов карт",25,321,w-54,43,21,K.WHITE,true)
	var step:=minf(67.0,floorf((h-472.0)/5.0))
	for i in latest.size():
		var m:Dictionary=latest[i]
		var b:=_match_link(u,t,w,m,371+i*step,step)
		if team:
			var side:bool=m.a==p.name
			var opp:=str(m.b if side else m.a)
			var a:=int(m.score_a if side else m.score_b)
			var b_score:=int(m.score_b if side else m.score_a)
			_mark(b,a>b_score,step)
			K.pic(b,Art.logo(opp),45,(step-32)*0.5,30,30)
			K.txt(b,Names.club_display_name(opp),88,0,w-317,step-1,17,K.INK,true)
			K.txt(b,str(m.map).capitalize(),w-232,0,105,step-1,16,K.MUTED)
			K.txt(b,"%d:%d"%[a,b_score],w-148,0,74,step-1,17,K.GREEN if a>b_score else K.RED,true,K.END)
		else:
			var mid:=(w-46)*0.5
			K.pic(b,Art.logo(str(m.a)),5,(step-32)*0.5,30,30)
			K.txt(b,Names.club_display_name(str(m.a)),47,0,mid-98,step-1,16,K.INK,true)
			K.txt(b,"%d:%d"%[m.score_a,m.score_b],mid-47,0,85,step-1,18,K.SKY,true,K.MID)
			K.txt(b,Names.club_display_name(str(m.b)),mid+44,0,mid-106,step-1,16,K.INK,true,K.END)
			K.pic(b,Art.logo(str(m.b)),w-96,(step-32)*0.5,30,30)
	_action(t,w,h,"Открыть команду" if team else "Открыть турнир",u.emit_action.bind("group",{"key":"team","name":p.name} if team else u.event_route(p)))

static func _result(u,t:Control,w:float,h:float,m:Dictionary)->void:
	var frame:=_background(t,w,str(m.map))
	_eyebrow(frame,MapMeta.date_time(m)+"   /   "+str(m.map).capitalize(),w)
	var mid:=w*0.5
	for i in 2:
		var tag:=str(m.a if i==0 else m.b)
		var x:=mid*0.49 if i==0 else mid*1.51
		var b:=K.hit(frame,Names.club_display_name(tag),x-98,57,196,134,u.emit_action.bind("group",{"key":"team","name":tag}))
		b.accessibility_name=b.tooltip_text
		K.pic(b,Art.logo(tag),60,7,76,76)
		K.txt(b,b.tooltip_text,0,88,196,39,18,K.WHITE,true,K.MID)
	K.txt(frame,"%d : %d"%[m.score_a,m.score_b],mid-85,69,170,70,37,K.WHITE,true,K.MID)
	var event:=K.hit(t,"Открыть турнир: "+str(m.event),18,216,w-36,53,u.emit_action.bind("group",u.event_route(m)))
	event.accessibility_name=event.tooltip_text
	MapMeta.badge(event,m,7,12)
	K.txt(event,str(m.event),87,0,w-159,53,21,K.WHITE,true)
	K.icon(event,"open",w-69,16,19,K.MUTED)
	K.block(t,24,280,w-48,1,K.LINE)
	K.txt(t,"Лидеры карты",26,300,224,43,21,K.WHITE,true)
	K.txt(t,"K/D",w-232,300,91,43,16,K.MUTED,true,K.MID)
	K.txt(t,"RTG",w-136,300,91,43,16,K.MUTED,true,K.MID)
	var players:=Stats.rankings([m])
	var step:=minf(72.0,floorf((h-450.0)/5.0))
	for i in mini(5,players.size()):
		var p:Dictionary=players[i]
		var b:=K.hit(t,"Открыть профиль "+str(p.name),19,354+i*step,w-38,step-1,u.emit_action.bind("player",{"id":p.id,"name":p.name}))
		b.accessibility_name=b.tooltip_text
		K.pic(b,Art.logo(str(p.teams.keys()[0])),6,(step-31)*0.5,30,30)
		K.txt(b,str(p.name),50,0,w-312,step-1,18,K.INK,true)
		K.txt(b,"%.2f"%p.kd,w-251,0,91,step-1,17,K.INK,false,K.MID)
		K.txt(b,"%.2f"%p.rating,w-155,0,91,step-1,18,K.GREEN if p.rating>=1.15 else K.INK,true,K.MID)
		K.icon(b,"chev",w-65,(step-17)*0.5,17,K.DIM)
		K.block(b,6,step-1,w-50,1,K.LINE)
	_action(t,w,h,"Открыть протокол карты",u.emit_action.bind("match",{"id":m.id}))
