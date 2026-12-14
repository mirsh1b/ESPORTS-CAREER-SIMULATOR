extends RefCounted

const K=preload("res://scripts/hltv_teams/kit.gd")
const Cups=preload("res://scripts/hltv_statistics/cup_index.gd")
const MapMeta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Scene=preload("res://scripts/hltv_scene_ui.gd")
const Portal=preload("res://scripts/hltv_design.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Names=preload("res://scripts/game_data.gd")
const Badge=preload("res://scripts/faceit_level_badge.gd")
const RoleLabels=preload("res://scripts/hltv_teams/role_labels.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Stats=preload("res://scripts/pro_stats.gd")
const HEADERS:={"players":"Рейтинг игроков","teams":"Команды в архиве","events":"Турниры в архиве","results":"Результаты карт","roster":"Составы клубов"}
const TIPS:={"maps":"Официальные карты","kd":"Отношение убийств к смертям","adr":"Средний урон за раунд","avg_kills":"Среднее число убийств за карту","rating":"Внутриигровой рейтинг за карту. Не официальный рейтинг HLTV.","kast":"Доля раундов с убийством, помощью, выживанием или разменом","hs_pct":"Доля убийств в голову","wins":"Победы на картах","wr":"Доля выигранных карт","rounds":"Общее количество раундов","people":"Уникальные игроки","last_day":"Дата последней карты"}

static func draw(u,t:Control,w:float,h:float)->void:
	var v:=str(u.filtered_view)
	var offset:=int(u.opts.page)*int(u.page_size)
	var end:=mini(u.rows.size(),offset+int(u.page_size))
	var compact:=v=="events"
	var row_h:=minf(43.0,floorf((h-146.0)/u.page_size)) if compact else floorf((h-166.0)/u.page_size)
	var top:=89.0 if compact else 108.0
	var fmt:=_columns(u,w)
	K.txt(t,HEADERS[v],25,2 if compact else 4,375,44 if compact else 57,21 if compact else 25,K.WHITE,true)
	var count:=str(u.rows.size())
	var head_w:float={"players":268,"teams":300,"events":255,"results":266,"roster":252}.get(v,260)
	var badge:=K.block(t,head_w,9 if compact else 17,68,31,K.HIGH,K.CLEAR,7)
	K.txt(badge,count,0,0,68,31,17,K.SKY,true,K.MID)
	var note:="Карты: %d из %d"%[u.maps.size(),u.counts.results]
	if v=="roster":note="Статистика по всем доступным картам"
	elif v=="players":note+="    ·    Рейтинг игры, не официальный рейтинг HLTV"
	if int(u.host.career.get("pro_stats",{}).get("discarded",0))>0:note="Архив: последние %d карт    /    "%Stats.MAX_MAPS+note
	K.txt(t,note,379,2 if compact else 6,w-407,45 if compact else 55,16,K.MUTED,false,K.END)
	var header:=K.block(t,1,49 if compact else 63,w-2,40 if compact else 45,K.DARK)
	K.txt(header,"№",8,0,58,header.size.y,16,K.DIM,true,K.MID)
	for col in fmt:
		_heading(u,header,col)
	for i in range(offset,end):
		var p:Dictionary=u.rows[i]
		var y:=top+(i-offset)*row_h
		var active:bool=i==u.selected
		var line:=K.btn(t,"Выбрать для просмотра",1,y,w-2,row_h,u.emit_action.bind("selection",{"value":u.key_for(p)}),K.SELECTED if active else K.CARD,K.CLEAR,0,Color("#1c3046"))
		line.name="StatisticsSelect_"+str(i)
		line.accessibility_name="Просмотреть: "+(Cups.title(p) if compact else str(p.get("name",str(p.get("map","")))))
		if active:K.block(line,0,2,4,row_h-4,K.BLUE,K.CLEAR,2)
		K.txt(line,str(i+1),8,0,58,row_h,17,K.SKY if active else K.DIM,active,K.MID)
		for c in fmt:_cell(u,line,p,c,i,row_h,active)
		K.icon(line,"chev",w-35,(row_h-17)*0.5,17,K.SKY if active else K.DIM)
		K.block(line,17,row_h-1,w-36,1,K.LINE)
	if v in ["events","teams"] and end-offset<=7:
		_map_summary(u,t,w,h,top+row_h*(end-offset),v=="teams")
	var y_foot:=h-55
	if end-offset<int(u.page_size):K.block(t,18,y_foot-1,w-36,1,K.LINE)
	K.txt(t,"%d–%d из %d"%[offset+1,end,u.rows.size()],23,y_foot,w*0.25,54,17,K.MUTED)
	var pages:=maxi(1,ceili(float(u.rows.size())/u.page_size))
	K.txt(t,"Страница %d из %d"%[int(u.opts.page)+1,pages],w-388,y_foot,250,54,17,K.INK,false,K.END)
	for delta in [-1,1]:
		var prev:bool=delta<0
		var b:=K.btn(t,"Предыдущая страница" if prev else "Следующая страница",w-116 if prev else w-64,y_foot+7,43,40,u.emit_action.bind("page",{"delta":delta}),K.HIGH,K.LINE)
		b.name="HLTVPrevious" if prev else "HLTVNext"
		b.accessibility_name=b.tooltip_text
		b.disabled=int(u.opts.page)+int(delta)<0 or int(u.opts.page)+int(delta)>=pages
		K.icon(b,"prev" if prev else "chev",12,10,19,K.DIM if b.disabled else K.SKY)

# A single set of measured column positions drives labels, sort targets and rows.
static func _columns(u,w:float)->Array:
	var cols:Array
	match str(u.filtered_view):
		"teams":
			cols=[["team","Команда",30],["people","Игроки",11],["maps","Карты",10],["rounds","Раунды",11],["wins","Победы",11],["wr","Победы, %",12],["last_day","Последняя карта",15]]
		"events":
			cols=[["event","Турнир",29],["champion","Победитель",24],["people","Игроки",10],["maps","Карты",10],["rounds","Раунды",10],["last_day","Последняя карта",17]]
		"results":
			cols=[["date","Завершение",17],["event","Турнир",24],["map","Карта",10],["a","Команда",20],["score","Счёт",9],["b","Команда",20]]
		"roster":
			cols=[["id","Игрок",19],["team","Команда",17],["role","Основная роль",14],["elo","FACEIT ELO",12],["maps","Карты",8],["kd","K/D",7],["adr","ADR",7],["avg_kills","AVG",7],["rating","RTG",9]]
		_:
			if bool(u.opts.expanded):
				cols=[["id","Игрок",19],["clubs","Команды",15],["elo","FACEIT ELO",11],["maps","Карты",8],["kd","K/D",7],["adr","ADR",7],["avg_kills","AVG",7],["kast","KAST",9],["hs_pct","HS%",8],["rating","RTG",9]]
			else:
				cols=[["id","Игрок",22],["clubs","Команды",19],["elo","FACEIT ELO",13],["maps","Карты",10],["kd","K/D",8],["adr","ADR",9],["avg_kills","AVG",9],["rating","RTG",10]]
	var x:=69.0
	for c in cols:
		var col_width:=float(c[2])*(w-117)/100.0
		c.append(roundf(x))
		c.append(roundf(x+col_width)-roundf(x))
		x+=col_width
	return cols

static func _heading(u,t:Control,c:Array)->void:
	var key:=str(c[0])
	var x:=float(c[3])
	var w:=float(c[4])
	if not TIPS.has(key):
		var align:=K.START if key in ["id","clubs","role","event","champion","team","b"] else (K.END if key=="a" else K.MID)
		K.txt(t,str(c[1]),x+5,0,w-10,t.size.y,16,K.MUTED,true,align)
		return
	var current:=str(u.opts.get("sort" if u.filtered_view=="players" else "sort_"+u.filtered_view,""))
	var on:=key==current
	var asc:=bool(u.opts.get("ascending" if u.filtered_view=="players" else "ascending_"+u.filtered_view,false))
	var b:=K.hit(t,str(TIPS[key])+"\nНажмите, чтобы изменить порядок",x+1,3,w-2,t.size.y-6,u.emit_action.bind("sort",{"key":key}))
	b.name="ProStatsSort_"+key
	b.accessibility_name="Сортировать: "+str(TIPS[key])
	if on:K.block(b,0,0,w-2,b.size.y,K.SELECTED,K.CLEAR,6)
	K.txt(b,str(c[1]),1,0,w-20 if on else w-4,b.size.y,16,K.SKY if on else K.MUTED,true,K.MID)
	if on:
		var arrow:=K.icon(b,"down",w-25,11,17,K.SKY)
		arrow.flip_v=asc

static func _cell(u,line:Button,p:Dictionary,c:Array,i:int,h:float,on:bool)->void:
	var key:=str(c[0])
	var x:=float(c[3])
	var w:=float(c[4])
	match key:
		"id":
			var b:=K.hit(line,"Статистика игрока "+str(p.name),x,2,w-5,h-4,u.emit_action.bind("player",{"id":p.id,"name":p.name}))
			b.name="HLTVPlayer_"+str(p.id)
			b.accessibility_name=b.tooltip_text
			var extent:=minf(37,h-10)
			var picture:=K.block(b,4,(h-4-extent)*0.5,extent,extent,K.HIGH,K.CLEAR,8)
			picture.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
			K.pic(picture,Portal.portrait(u.host,str(p.id)),0,0,extent,extent)
			K.txt(b,str(p.name),extent+18,0,w-extent-29,h-4,19,K.WHITE,true)
		"elo":
			elo(u,line,p,x,w,h)
		"role":
			var role:=RoleLabels.describe(u.host.career,str(p.id),p)
			var extra:=not str(role.assignment).is_empty()
			K.txt(line,role.heading,x+5,0,w-10,h*0.52 if extra else h,16,role.ink,true)
			if extra: K.txt(line,role.assignment,x+5,h*0.48,w-10,h*0.5,14,K.INK)
			line.tooltip_text+="\n"+str(role.hint)
		"clubs":
			var tags:Array=p.get("teams",{}).keys()
			if tags.size()==1:club(u,line,str(tags[0]),x,w,h,"HLTVPlayerTeam_"+str(p.id)+"_"+str(tags[0]))
			else:
				var count:=mini(tags.size(),floori((w-50)/38.0))
				for j in count:
					var tag:=str(tags[j])
					club(u,line,tag,x+j*38,36,h,"HLTVPlayerTeam_"+str(p.id)+"_"+tag,false,true)
				if tags.size()>count:
					var b:=K.hit(line," / ".join(Names.club_display_names(tags)),x+count*38,1,w-count*38,h-2,u.emit_action.bind("player",{"id":p.id,"name":p.name}))
					b.accessibility_name="Открыть все команды игрока"
					K.txt(b,"+%d"%(tags.size()-count),0,0,w-count*38,h-2,17,K.SKY,true,K.MID)
		"team":
			var tag:=str(p.get("team",p.name))
			club(u,line,tag,x,w,h,"HLTVGroup_team_"+str(i) if u.filtered_view=="teams" else "HLTVRosterClub_"+str(i))
		"champion":
			var winner:=Cups.champion(p)
			if not winner.is_empty():
				club(u,line,winner,x,w,h,"HLTVCupWinner_"+str(i))
			else:
				var active:bool=not p.cup.is_empty() and not p.cup.finished and not p.cup.blocked
				K.txt(line,"Идёт турнир" if active else "—",x+6,0,w-12,h,16,K.SKY if active else K.DIM)
		"event":
			var title:=Cups.title(p)
			var b:=K.hit(line,"История турнира "+title,x,1,w-2,h-2,u.emit_action.bind("group",u.event_route(p)))
			b.name="HLTVGroup_event_"+str(i)
			b.accessibility_name=b.tooltip_text
			MapMeta.badge(b,p,4,(h-31)*0.5)
			K.txt(b,title if not title.is_empty() else "Без названия",78,0,w-85,h-2,17,K.WHITE,true)
		"map":
			K.txt(line,str(p.map).capitalize(),x,0,w,h,17,K.INK,false,K.MID)
		"a","b":
			club(u,line,str(p[key]),x,w,h,"HLTVResultClub_"+str(i)+key,key=="a")
		"date":
			K.txt(line,Calendar.date_text(MapMeta.end_day(p)),x,0,w-65,h,16,K.MUTED,false,K.END)
			var clock:=MapMeta.time_text(p)
			K.txt(line,clock,x+w-56,0,53,h,16,K.DIM if clock=="—" else K.SKY,true)
		"last_day":
			K.txt(line,Calendar.date_text(int(p.last_day)) if int(p.last_day)>0 else "—",x,0,w,h,16,K.MUTED,false,K.MID)
		"score":
			var b:=K.btn(line,"Протокол карты",x+4,(h-35)*0.5,w-8,35,u.emit_action.bind("match",{"id":p.id}),K.DARK,K.LINE,6)
			b.name="HLTVMatch_"+str(p.id)
			b.accessibility_name="Протокол: %s %d:%d %s"%[p.a,p.score_a,p.score_b,p.b]
			var won:bool=p.score_a>p.score_b
			K.txt(b,str(int(p.score_a)),1,0,w*0.5-12,35,18,K.GREEN if won else K.INK,true,K.END)
			K.txt(b,":",w*0.5-10,0,12,35,17,K.DIM,true,K.MID)
			K.txt(b,str(int(p.score_b)),w*0.5+3,0,w*0.5-12,35,18,K.INK if won else K.GREEN,true)
		_:
			var measure:=_measure(p,key)
			var ink:=K.WHITE if on else K.INK
			if key=="rating" and p.has("rating"):
				var rating:=float(p.rating)
				ink=K.GREEN if rating>=1.15 else (K.RED if rating<0.90 else K.INK)
				K.block(line,x+(w-76)*0.5,(h-32)*0.5,76,32,Color(ink,0.10),K.CLEAR,7)
			elif key=="kd" and p.has(key):
				ink=K.GREEN if float(p.kd)>=1.15 else (K.RED if float(p.kd)<0.85 else K.INK)
			elif key=="wr":ink=K.GREEN if float(p.wins)*2>=float(p.maps) else K.RED
			K.txt(line,measure,x,0,w,h,18,ink if measure!="—" else K.DIM,key in ["rating","wr"],K.MID)

static func _measure(p:Dictionary,key:String)->String:
	match key:
		"wr":return "%.1f%%"%(100.0*float(p.wins)/maxf(1.0,float(p.maps)))
		"people":return str(p.players.size())
	if not p.has(key):return "—"
	match key:
		"kast","hs_pct":return "%.1f%%"%float(p[key])
		"kd","rating":return "%.2f"%float(p[key])
		"adr","avg_kills":return "%.1f"%float(p[key])
	return str(int(p[key]))

static func club(u,parent:Control,tag:String,x:float,w:float,h:float,id:String,right:bool=false,icon_only:bool=false)->void:
	var title:=Names.club_display_name(tag)
	var b:=K.hit(parent,"История команды "+title,x+1,2,w-2,h-4,u.emit_action.bind("group",{"key":"team","name":tag}))
	b.name=id
	b.accessibility_name=b.tooltip_text
	var side:=minf(30,h-14)
	K.pic(b,Art.logo(tag),w-side-7 if right else 4,(h-4-side)*0.5,side,side)
	if not icon_only:K.txt(b,title,6 if right else 48,0,w-57,h-4,17,K.INK,true,K.END if right else K.START)

static func elo(u,parent:Control,p:Dictionary,x:float,w:float,h:float)->void:
	var points:=Scene.faceit_elo(u.host,str(p.id))
	var b:=K.hit(parent,Badge.description(points,true)+"\nОткрыть FACEIT" if points>=100 else "Нет рейтинга FACEIT",x+1,2,w-2,h-4,Callable(u.host,"_open_context_profile").bind(str(p.id),"FACEIT"))
	b.name="HLTVFaceitRank_"+str(p.id)
	b.accessibility_name=b.tooltip_text
	b.disabled=points<100
	if not b.disabled:
		K.pic(b,Badge.texture(points),w*0.5-53,(h-36)*0.5,32,32)
		K.txt(b,str(points),w*0.5-10,0,70,h-4,18,K.INK,true)
	else:K.txt(b,"—",0,0,w-2,h-4,18,K.DIM,false,K.MID)

# A short list leaves room to compare the actual map pool of the selection.
# It is derived from the same filtered maps and never goes into saved data.
static func _map_summary(u,t:Control,w:float,h:float,top:float,team:bool)->void:
	var chosen:Dictionary=u.rows[u.selected]
	var title:=str(chosen.name)
	var played:Dictionary={}
	for m in chosen.get("records",u.maps):
		if team and not title in [m.a,m.b]:continue
		if not team and title!=m.event:continue
		if str(m.map).is_empty(): continue
		if not played.has(m.map):played[m.map]={"maps":0,"rounds":0,"wins":0}
		var item:Dictionary=played[m.map]
		item.maps+=1
		item.rounds+=int(m.rounds)
		item.wins+=int((title==m.a)==(int(m.score_a)>int(m.score_b)))
	if played.is_empty():return
	var keys:=played.keys()
	keys.sort_custom(func(a,b):return int(played[a].maps)>int(played[b].maps) if played[a].maps!=played[b].maps else str(a)<str(b))
	var count:=mini(keys.size(),5)
	var gap:=14.0
	var cell_w:=(w-48-(count-1)*gap)/count
	var y:=top+26
	var tile_h:=minf(184,h-72-y-56)
	if tile_h<108:return
	K.txt(t,("Частые карты: " if keys.size()>5 else "Карты: ")+(Names.club_display_name(title) if team else Cups.title(chosen)),25,y,w-52,42,21,K.WHITE,true)
	for j in count:
		var k:=str(keys[j])
		var item:Dictionary=played[k]
		var tile:=K.block(t,24+j*(cell_w+gap),y+53,cell_w,tile_h,K.DARK,K.LINE,10)
		tile.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
		K.pic(tile,Art.map_art(k),0,0,cell_w,tile_h).stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var shade:=GradientTexture2D.new()
		shade.fill_to=Vector2(0,1)
		var gradient:=Gradient.new()
		gradient.colors=PackedColorArray([Color("#0c192944"),Color("#0b1626fb")])
		shade.gradient=gradient
		K.pic(tile,shade,0,0,cell_w,tile_h).stretch_mode=TextureRect.STRETCH_SCALE
		K.txt(tile,k.capitalize(),16,tile_h-79,cell_w-35,40,22,K.WHITE,true)
		var sub:="Карт: %d    /    Побед: %d"%[item.maps,item.wins] if team else "Карт: %d    /    Раундов: %d"%[item.maps,item.rounds]
		K.txt(tile,sub,16,tile_h-42,cell_w-30,31,16,K.INK)
		var hit:=K.hit(tile,"Оставить в выборке "+k.capitalize(),0,0,cell_w,tile_h,u.emit_action.bind("filter",{"key":"map","value":k}))
		hit.accessibility_name=hit.tooltip_text
		K.icon(hit,"search",cell_w-35,14,19,K.WHITE)

# Historical group leaders use the same widths, portraits, club links and
# rating semantics as the main player list, without reapplying list filters.
static func historical(u,parent:Control,ranking:Array)->void:
	var rows:=ranking.slice(0,12)
	if rows.is_empty():return
	var grid:=Control.new()
	grid.name="HLTVArchiveLeaders"
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var compact:bool=u.opts.get("group_key")=="event"
	grid.custom_minimum_size.y=(38+rows.size()*40) if compact else (48+rows.size()*51)
	parent.add_child(grid)
	grid.resized.connect(_draw_history.bind(u,grid,rows))
	_draw_history(u,grid,rows)

static func _draw_history(u,grid:Control,rows:Array)->void:
	if grid.size.x<150 or not grid.is_inside_tree():return
	K.wipe(grid)
	var w:=grid.size.x
	var fmt:=_columns(u,w)
	var compact:bool=u.opts.get("group_key")=="event"
	var heading:=37 if compact else 47
	var step:=40 if compact else 51
	K.block(grid,0,0,w,heading,K.DARK,K.CLEAR,7)
	K.txt(grid,"№",8,0,58,heading,16,K.DIM,true,K.MID)
	for col in fmt:
		K.txt(grid,col[1],col[3]+5,0,col[4]-10,heading,16,K.MUTED,true,K.START if col[0] in ["clubs","id"] else K.MID)
	for i in rows.size():
		var p:Dictionary=rows[i]
		var line:=K.hit(grid,"Статистика игрока "+str(p.name),0,heading+1+i*step,w,step,u.emit_action.bind("player",{"id":p.id,"name":p.name}))
		line.accessibility_name=line.tooltip_text
		K.txt(line,str(i+1),8,0,58,step,17,K.DIM,false,K.MID)
		for col in fmt:_cell(u,line,p,col,i,step,false)
		K.block(line,15,step-1,w-30,1,K.LINE)
