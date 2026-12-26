extends RefCounted

## Map rows keep the original receipt. A series is addressable only via
## SeriesIndex, never by assuming matching club names imply a BO3.
const K=preload("res://scripts/hltv_teams/kit.gd")
const A=preload("res://scripts/hltv_overview.gd")
const Meta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Series=preload("res://scripts/hltv_statistics/series_index.gd")
const Names=preload("res://scripts/game_data.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Stats=preload("res://scripts/pro_stats.gd")
const ROW:=70
const HEAD:=58
const PAGE:=9

static func prepare(u)->void:
	var registry:=Series.catalog(u.host.career,u.archive_snapshot,u.cup_index)
	u.registry=registry
	var seen:Dictionary={}
	var series_mode:=bool(u.opts.get("series_mode",false))
	if series_mode:
		var visible_rows:Array=[]
		for record:Dictionary in u.rows:
			var key:=str(registry.result_keys.get(int(record.id),""))
			if key.is_empty() or seen.has(key):continue
			seen[key]=true
			visible_rows.append(record)
		u.rows=visible_rows
	var field:=str(u.opts.get("sort_results","date"))
	var asc:=bool(u.opts.get("ascending_results",false))
	if field=="date":
		if asc:u.rows.reverse()
		return
	var values:Dictionary={}
	for p:Dictionary in u.rows:
		var data:=display(u,p)
		match field:
			"score":values[p.id]=int(data.score_a)-int(data.score_b)
			"a","b":values[p.id]=Names.club_display_name(str(data[field]))
			"map":values[p.id]=str(data.map)
			_:values[p.id]=str(p.event)
	u.rows.sort_custom(func(a,b):
		return values[a.id]<values[b.id] if asc else values[a.id]>values[b.id])

static func display(u,p:Dictionary)->Dictionary:
	if not u.opts.get("series_mode",false):return p
	var s:Dictionary=u.registry.by_key[u.registry.result_keys[int(p.id)]]
	var row:=p.duplicate(false)
	row.a=s.a
	row.b=s.b
	row.map="BO%d"%s.length
	row.score_a=s.a_maps
	row.score_b=s.b_maps
	if int(s.length)==1 and s.games.size()==1:
		row.score_a=s.games[0].a
		row.score_b=s.games[0].b
	return row

static func title(u)->void:
	K.txt(u,"Результаты",u.pad,101,285,65,43,K.WHITE,true)
	var group:=K.block(u,u.pad+300,106,291,56,K.DARK,K.LINE,9)
	group.name="HLTVOverviewMetrics"
	for i in 2:
		var active:=bool(u.opts.get("series_mode",false))==(i==1)
		var b:=K.btn(group,"Серии" if i else "Карты",5+i*142,5,139,46,u.emit_action.bind("filter",{"key":"series_mode","value":bool(i)}),K.SELECTED if active else K.CLEAR)
		b.name="HLTVResultSeries" if i else "ProStatsTab_results"
		b.text=b.tooltip_text
		A.tab(b,active,"rank" if i else "map")
	var note:="Архив официальных матчей"
	if int(u.host.career.get("pro_stats",{}).get("discarded",0))>0:note="Архив последних %d карт"%Stats.MAX_MAPS
	K.txt(u,note,u.pad+u.width-660,105,445,56,19,K.MUTED,false,K.END)
	var players:=K.btn(u,"Статистика",u.pad+u.width-190,109,190,49,u.emit_action.bind("tab",{"key":"players"}),K.CARD)
	players.name="ProStatsTab_players"
	players.text="Статистика"
	A.tab(players,false,"rank")

static func draw(u)->void:
	var w:float=floor((u.width-23)*0.66)
	var h:=HEAD+ROW*PAGE+68
	var t:=K.block(u,u.pad,268,w,h,K.CARD,K.LINE,9)
	t.name="StatisticsTable"
	var side:=K.block(u,u.pad+w+23,268,u.width-w-23,h,K.CARD,K.LINE,9)
	side.name="StatisticsSelection"
	var mid:=w*0.71
	var cols:=[["date","Дата",24,87,K.START],["event","Турнир",114,w*0.31-120,K.START],
		["map","Формат" if u.opts.get("series_mode",false) else "Карта",w*0.32,140,K.START],
		["a","Команда",mid-210,148,K.END],["score","Счёт",mid-53,106,K.MID],["b","Команда",mid+64,150,K.START]]
	K.block(t,1,1,w-2,HEAD-1,K.DARK,K.CLEAR,8)
	for c in cols:
		var on:bool=u.opts.get("sort_results","date")==c[0]
		var sort:=K.hit(t,"Сортировать по полю «%s»"%c[1],c[2],4,c[3],HEAD-8,u.emit_action.bind("sort",{"key":c[0]}))
		sort.name="ProStatsSort_"+c[0]
		var suffix:="" if not on else (" ↑" if u.opts.get("ascending_results",false) else " ↓")
		K.txt(sort,c[1]+suffix,0,0,c[3],HEAD-8,17,K.SKY if on else K.MUTED,false,c[4])
	var start:=int(u.opts.page)*PAGE
	var stop:=mini(start+PAGE,u.rows.size())
	for i in range(start,stop):_row(u,t,w,mid,i,HEAD+(i-start)*ROW)
	var pages:=ceili(float(u.rows.size())/PAGE)
	var y:=h-67
	K.block(t,0,y,w,1,K.LINE)
	K.txt(t,"%d–%d из %d"%[start+1,stop,u.rows.size()],23,y,w-260,67,17,K.MUTED)
	K.txt(t,"%d / %d"%[int(u.opts.page)+1,pages],w-163,y,89,67,17,K.WHITE,true,K.MID)
	for prev in [true,false]:
		var button:=K.btn(t,"Назад" if prev else "Далее",w-206 if prev else w-68,y+13,42,41,u.emit_action.bind("page",{"delta":-1 if prev else 1}),K.HIGH,K.LINE)
		button.name="HLTVPrevious" if prev else "HLTVNext"
		button.disabled=start==0 if prev else stop>=u.rows.size()
		K.icon(button,"a_prev" if prev else "a_next",11,10,20,K.DIM if button.disabled else K.INK)
	_details(u,side,u.rows[u.selected])

static func _row(u,t:Control,w:float,mid:float,i:int,y:int)->void:
	var p:Dictionary=u.rows[i]
	var d:=display(u,p)
	var active:bool=i==u.selected
	var line:=K.btn(t,"Показать подробности",1,y,w-2,ROW,u.emit_action.bind("selection",{"value":u.key_for(p)}),K.SELECTED if active else K.CARD,K.CLEAR,0)
	line.name="StatisticsSelect_"+str(i)
	K.block(line,0,0,w-2,1,K.LINE)
	if active:K.block(line,0,0,5,ROW,K.SKY)
	K.txt(line,A.Dates.date_text(Meta.end_day(p)).left(5),23,5,83,31,18,K.INK)
	K.txt(line,Meta.time_text(p),23,35,83,27,16,K.MUTED)
	var event:=K.hit(line,p.event,108,5,w*0.32-120,ROW-10,u.emit_action.bind("group",u.event_route(p)))
	event.name="HLTVGroup_event_"+str(i)
	K.pic(event,A.mark(p.event),5,14,32,32)
	K.txt(event,p.event,47,0,event.size.x-52,ROW-10,17,K.WHITE,true)
	var x:=w*0.32
	if u.opts.get("series_mode",false):K.txt(line,d.map,x,0,105,ROW,18,K.INK,true)
	else:
		_thumbnail(line,str(p.map),x,16,60)
		K.txt(line,str(p.map).capitalize(),x+69,0,96,ROW,17)
	for left in [true,false]:
		var tag:=str(d.a if left else d.b)
		var room:=minf(mid-w*0.32-235,w-mid-118)
		_club(u,line,tag,mid-62-room if left else mid+62,6,room,ROW-12,left,28,"HLTVResultClub_"+str(i)+("a" if left else "b"))
	var link:=K.btn(line,"Открыть отчёт",mid-53,12,106,46,_open(u,p),K.BG,K.LINE)
	link.name="HLTVMatch_"+str(p.id)
	link.accessibility_name="%s %d:%d %s"%[d.a,d.score_a,d.score_b,d.b]
	A.score(link,0,0,106,46,int(d.score_a),int(d.score_b))
	K.icon(line,"a_next",w-48,24,21,K.SKY if active else K.DIM)

static func _thumbnail(parent:Control,map:String,x:float,y:float,w:float)->void:
	var image:=K.pic(parent,Art.map_art(map),x,y,w,38)
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED

static func _club(u,p:Control,tag:String,x:float,y:float,w:float,h:float,flip:bool,extent:int,key:String)->void:
	var name:=Names.club_display_name(tag)
	var b:=K.hit(p,name,x,y,w,h,u.emit_action.bind("group",{"key":"team","name":tag}))
	b.name=key
	K.pic(b,K.crest(tag,Art.logo(tag)),w-extent-3 if flip else 3,(h-extent)/2,extent,extent)
	K.txt(b,name,2 if flip else extent+12,0,w-extent-14,h,21 if extent>30 else 17,K.WHITE,true,K.END if flip else K.START)

static func _open(u,p:Dictionary)->Callable:
	if u.opts.get("series_mode",false):
		return u.emit_action.bind("series",{"key":u.registry.result_keys[int(p.id)]})
	return u.emit_action.bind("match",{"id":p.id})

static func _heading(panel:Control,y:int,icon:String,title_text:String,suffix:String)->void:
	K.icon(panel,icon,25,y+10,23,K.SKY)
	K.txt(panel,title_text,58,y,panel.size.x-190,44,20,K.WHITE,true)
	K.txt(panel,suffix,panel.size.x-122,y,95,44,16,K.MUTED,false,K.END)

static func _details(u,side:Control,p:Dictionary)->void:
	var w:=side.size.x
	var d:=display(u,p)
	var s:Dictionary=u.registry.by_key.get(u.registry.result_keys.get(int(p.id),""),{})
	var full:=bool(u.opts.get("series_mode",false))
	var cover:=K.block(side,1,1,w-2,183,K.DARK)
	A.picture(cover,Art.map_art(p.map))
	var event:=K.hit(cover,p.event,22,31,w-44,45,u.emit_action.bind("group",u.event_route(p)))
	K.pic(event,A.mark(p.event),4,5,34,34)
	K.txt(event,p.event,49,0,w-120,45,19,K.WHITE,true)
	K.icon(event,"a_out",w-82,11,22,K.SKY)
	K.txt(cover,("Серия "+str(d.map)) if full else str(p.map).capitalize(),27,81,w-54,58,39,K.WHITE,true)
	K.txt(cover,("Финал  ·  " if s.get("final",false) else "")+Meta.date_time(p),27,143,w-54,38,18,K.INK)
	_club(u,side,d.a,12,187,w/2-85,75,true,45,"ResultHome")
	A.score(side,w/2-67,187,134,75,d.score_a,d.score_b,33)
	_club(u,side,d.b,w/2+73,187,w/2-85,75,false,45,"ResultAway")
	var games:Array=s.get("games",[{"id":p.id,"map":p.map,"a":p.score_a,"b":p.score_b}])
	_heading(side,264,"a_rank","Карты серии" if not s.is_empty() else "Карта","BO%d"%s.length if not s.is_empty() else "")
	var y:=311
	for game:Dictionary in games:
		var id:=int(game.id)
		var btn:=K.btn(side,"Протокол карты" if id>0 else "Нет протокола",26,y,w-52,58,u.emit_action.bind("match",{"id":id}),K.SELECTED if not full and id==int(p.id) else K.DARK)
		btn.disabled=id<=0
		_thumbnail(btn,game.map,12,10,77)
		K.txt(btn,str(game.map).capitalize(),103,0,w-335,58,18,K.WHITE,true)
		var flip:bool=not s.is_empty() and s.a!=d.a
		A.score(btn,w-213,0,103,58,game.b if flip else game.a,game.a if flip else game.b)
		K.icon(btn,"a_next",w-93,18,20,K.SKY)
		y+=61
	y+=9
	_heading(side,y,"a_star","Лидеры по рейтингу","RTG")
	y+=46
	var records:Array=Series.playable_maps(u.registry,s) if full else [p]
	if records.is_empty():K.txt(side,"Не все протоколы сохранились",26,y,w-52,52,17,K.MUTED)
	else:
		for tag in [d.a,d.b]:
			var leaders:=Stats.rankings(records,1,"","rating",tag)
			if leaders.is_empty():continue
			var leader:Dictionary=leaders.front()
			var b:=K.btn(side,"Открыть профиль",26,y,w-52,50,u.emit_action.bind("player",{"id":leader.id,"name":leader.name}),K.DARK)
			K.pic(b,K.crest(tag,Art.logo(tag)),14,11,28,28)
			K.txt(b,str(leader.name),56,0,w-265,50,18,K.WHITE,true)
			K.txt(b,"%.2f"%leader.rating,w-210,0,98,50,19,K.GREEN,true,K.END)
			K.icon(b,"a_next",w-93,14,20,K.SKY)
			y+=54
	y+=12
	var link:=K.btn(side,"Статистика серии" if full else "Протокол карты",26,y,w-52,55,_open(u,p),K.SKY,K.CLEAR,9,Color("#abd6ff"))
	K.txt(link,link.tooltip_text+"   →",0,0,w-52,55,19,K.BG,true,K.MID)
	side.size.y=y+76
