extends "res://scripts/grani/kit.gd"

const Data=preload("res://scripts/grani/data.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Portrait=preload("res://scripts/player_portraits.gd")
const Roles=preload("res://scripts/role_choice.gd")
const NAV:=["grid","up","target","trophy","team","bolt","cross","shield","map","chart","medal","clock"]
const EXTRA:=["Статистика","Сезоны","Хроника"]
const FILTERS:=["Все","Получены","Не открыты"]
const PER_PAGE:=9
var data:=Data.new()
var host: Control
var c: Dictionary
var tab:=0
var filter:=0
var page:=0
var selected:=""
var detail:=false
var notice:=""
var last_day:=0

func build(ui: Control) -> void:
	host=ui
	c=ui.career
	var watch:=Timer.new()
	watch.wait_time=1.0
	watch.timeout.connect(_refresh)
	add_child(watch)
	watch.start()
	reload()
	fit.call_deferred()

func _refresh() -> void:
	if is_visible_in_tree() and c.get("day",1)!=last_day: reload()

func reload() -> void:
	last_day=int(c.get("day",1))
	data.collect(c)
	draw_page()

func _goto(t: int,f: int=0,p: int=0,id: String="") -> void:
	tab=t
	filter=f
	page=p
	selected=id
	detail=false
	notice=""
	draw_page()

func _pick(id: String) -> void:
	_goto(tab,filter,page,id)

func _detail() -> void:
	detail=not detail
	notice=""
	draw_page()

func _mark(a: Dictionary) -> void:
	if host.get("match_busy") or host.get("activity_busy") or host.get("planner_running"):
		notice="Дождись завершения действия"
	else:
		var m:=Data.Memories.museum(c)
		var key:="grani_pin" if a.done else "grani_track"
		var old:=str(m.get(key,""))
		m[key]="" if old==a.id else a.id
		var saves:=get_node_or_null("/root/SaveManager")
		if saves!=null and not saves.stage_career(c):
			m[key]=old
			notice="Не удалось сохранить выбор"
		else:
			if a.done and m.get("grani_track")==a.id: m.erase("grani_track")
			notice="Выбор снят" if m[key]=="" else ("Награда закреплена" if a.done else "Цель отслеживается")
	draw_page()

func _rail() -> void:
	box(0,0,327,970,"#151323")
	box(326,0,1,970,LINE)
	icon("cube",38,35,42,WHITE)
	label("ГРАНИ",93,30,208,50,27,WHITE,true)
	box(27,108,272,1,LINE)
	box(30,134,62,62,LILAC,31)
	var face:=image(Portrait.texture(int(c.get("player_portrait",0))),32,136,58,58)
	var mask:=ShaderMaterial.new()
	mask.shader=Shader.new()
	mask.shader.code="shader_type canvas_item;
	void fragment(){ COLOR=texture(TEXTURE,UV); COLOR.a*=1.0-smoothstep(0.48,0.5,length(UV-vec2(0.5))); }"
	face.material=mask
	label(str(c.get("player_name","Игрок")),105,136,200,30,20,WHITE,true)
	var role:=str(c.get("preferred_role",""))
	label(Roles.title(role,true)+(" · AWP" if role=="AWP" else ""),105,162,200,27,16,MUTED)
	var ratio:=float(data.opened)/data.cards.size()
	label("Открыто %d / %d"%[data.opened,data.cards.size()],31,211,200,29,16,WHITE,true)
	label("%d%%"%roundi(100*ratio),231,211,64,29,17,LILAC,true,RIGHT)
	bar(31,248,264,7,ratio)
	box(27,278,272,1,LINE)
	label("К О Л Л Е К Ц И Я",39,289,250,27,12,"#9790ba",true)
	for i in 12:
		var y:=320+i*43 if i<9 else 754+(i-9)*48
		var title:=str(Data.GROUPS[i] if i<9 else EXTRA[i-9])
		var col:=WHITE if tab==i else MUTED
		if i==tab:
			box(26,y,274,41,"#35294e",9)
			box(26,y+3,3,35,LILAC,2)
		icon(NAV[i],43,y+11,19,LILAC if tab==i else MUTED)
		label(title,76,y,158,41,17,col,true)
		if i<9:
			var total:=0
			var done:=0
			for a in data.cards:
				if i==0 or a.group==i:
					total+=1
					done+=int(a.done)
			label("%d / %d"%[done,total],225,y,60,41,15,col,true,RIGHT)
		action("Tab"+str(i),title,26,y,274,41,_goto.bind(i))
	label("К А Р Ь Е Р А",39,720,250,26,12,"#9790ba",true)
	var pinned: String=c.get("career_museum",{}).get("grani_pin","")
	var tracked: String=c.get("career_museum",{}).get("grani_track","")
	for a in data.cards:
		if a.id!=pinned and a.id!=tracked: continue
		var y:=910 if a.id==tracked else 939
		var info:=str(a.title)
		if a.id==tracked: info+=("  ✓" if a.done else "   %d%%"%floori(a.ratio*100))
		icon("target" if a.id==tracked else "pin",43,y+3,17)
		label(info,76,y,232,24,15,LILAC,true)
		action("Link"+a.id,a.goal,28,y,278,24,_jump.bind(a))

func _jump(a: Dictionary) -> void:
	var index:=0
	for candidate in data.cards:
		if candidate.id==a.id: break
		if candidate.group==a.group: index+=1
	_goto(a.group,0,floori(index/float(PER_PAGE)),a.id)

func _tabs() -> void:
	box(1494,36,388,56,"#100e1e",13,LINE)
	for i in 3:
		var x:=int([1500,1576,1726][i])
		var w:=int([72,146,150][i])
		if filter==i: box(x,42,w,44,"#3e3358",9)
		label(FILTERS[i],x,42,w,44,17,WHITE if filter==i else MUTED,true,CENTER)
		action("Filter"+str(i),FILTERS[i],x,42,w,44,_goto.bind(tab,i))

func _card(a: Dictionary,i: int) -> void:
	var x:=366+(i%3)*349
	var y:=120+floori(i/3.0)*271
	var active: bool=selected==a.id
	var fill:="#2b2341" if active else ("#1c192c" if a.done else "#171524")
	box(x,y,333,255,fill,17,"#b58aff" if active else "#332d48",3 if active else 1)
	var m: Dictionary=c.get("career_museum",{})
	var state:="check" if a.done else "lock"
	if a.id==m.get("grani_pin"): state="pin"
	if a.id==m.get("grani_track"): state="target"
	icon(state,x+298,y+17,18)
	gem(a,x+166,y+95,146)
	label(a.title,x+6,y+171,321,32,20,WHITE,true,CENTER)
	label(a.desc,x+12,y+203,309,29,16,MUTED,false,CENTER)
	if not a.done: bar(x+67,y+233,199,4,a.ratio)
	action("Card"+a.id,a.goal+"\n"+a.desc,x,y,333,255,_pick.bind(a.id),17)

func _date(day: int) -> String:
	var d:=Calendar.date_text(day).split(".")
	var months:=["января","февраля","марта","апреля","мая","июня","июля","августа","сентября","октября","ноября","декабря"]
	return "%d %s %s"%[int(d[0]),months[int(d[1])-1],d[2]]

func _rows(a: Dictionary) -> Array:
	var s: Dictionary=a.stamp
	var rows:=[]
	if int(s.get("day",0))>0: rows.append(["Дата рекорда" if a.id=="rating" else "Дата",_date(int(s.day))])
	if int(s.get("number",0))>0: rows.append(["Матч FACEIT","№"+str(int(s.number))])
	elif s.has("source"): rows.append(["Режим",Data.MODES.get(s.source,"Матч")])
	if s.has("map"): rows.append(["Карта",str(s.map).capitalize()+(" · "+str(s.score) if s.get("score","")!="" else "")])
	if int(s.get("round",0))>0: rows.append(["Раунд",str(int(s.round))])
	elif int(s.get("elo",0))>0: rows.append(["Elo после матча",Data.num(s.elo)])
	if not s.get("detail","").is_empty(): rows.append(["Итог",s.detail])
	if rows.size()<4: rows.append(["Прогресс",a.progress])
	if not a.done and a.ratio>0 and a.id!="rating":
		rows.append(["Осталось",Data.num(a.remaining)])
	if rows.size()<4: rows.append(["Раздел",Data.GROUPS[a.group]])
	if not a.done and a.group in [6,7]: rows.append(["Учёт","С новых матчей"])
	return rows

func _feature(a: Dictionary) -> void:
	box(1425,120,456,797,"#211b36",20,"#554271")
	var sky:=Control.new()
	place(sky,1426,122,454,333)
	sky.clip_contents=true
	sky.draw.connect(func():
		for radius in [225,183,161]:
			sky.draw_arc(Vector2(227,167),radius,0,TAU,160,Color("#443761"),1,true))
	gem(a,1653,289,328)
	icon("check" if a.done else "lock",1456,458,17)
	label(("ПОЛУЧЕНО" if a.done else "НЕ ОТКРЫТО")+"     /     "+str(Data.GROUPS[a.group]).to_upper(),1487,451,374,32,15,LILAC,true)
	label(a.title,1456,485,398,45,29,WHITE,true)
	label(a.goal,1456,533,396,69,18,WHITE,false,HORIZONTAL_ALIGNMENT_LEFT,true)
	if detail:
		var note:="Учитываются матчи основного аккаунта FACEIT."
		match a.group:
			3,4: note="Достижение сохраняется в истории карьеры при смене команды."
			5: note="Засчитываются результаты твоих тренировок за карьеру."
			6,7: note="FACEIT на основном аккаунте, миксы, просмотры и официальные матчи. Старые раунды без журнала не учитываются."
		if a.id=="rating": note="Учитывается лучшая карта на FACEIT, в миксе, на просмотре или в клубе."
		if a.id=="FIRST_PRO_WIN": note="Победи в матче основного аккаунта FACEIT против игрока с клубным тегом."
		label(note,1456,605,393,109,17,MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,true)
		label(a.progress if notice=="" else notice,1456,719,393,33,18,LILAC,true)
		bar(1456,760,393,6,a.ratio)
		var on: bool=c.get("career_museum",{}).get("grani_pin" if a.done else "grani_track")==a.id
		var title:=("Открепить" if on else "Закрепить награду") if a.done else ("Перестать отслеживать" if on else "Отслеживать цель")
		box(1456,785,394,53,"#392d56",9,LINE)
		label("Назад",1456,785,394,53,18,WHITE,true,CENTER)
		action("Back","К результатам",1456,785,394,53,_detail)
		_primary(title,_mark.bind(a))
	else:
		var rows:=_rows(a)
		for j in mini(4,rows.size()):
			var y:=604+j*51
			box(1456,y,393,1,LINE)
			label(rows[j][0],1456,y,168,51,16,MUTED)
			label(str(rows[j][1]),1614,y,235,51,17,WHITE,true,RIGHT)
		if not a.done: bar(1456,810,393,6,a.ratio)
		_primary("Подробнее о награде",_detail)

func _primary(title: String,fn: Callable) -> void:
	box(1456,819+int(detail)*27,394,53,"#c2a6ff",9)
	var y:=819+int(detail)*27
	label(title,1456,y,374,53,18,"#18132a",true,CENTER)
	icon("arrow",1800,y+17,20,"#18132a")
	action("Primary",title,1456,y,394,53,fn)


func _pager(total: int) -> void:
	var start:=page*PER_PAGE+1
	label("Показано %d–%d из %d"%[start,mini(start+8,total),total],366,928,480,38,16,MUTED)
	var pages:=ceili(total/float(PER_PAGE))
	var end:=1397 if tab<9 else 1881
	for i in pages:
		var x:=end-46*(pages-i)
		if page==i: box(x,931,32,31,"#503967",7)
		label(str(i+1),x,931,32,31,16,WHITE if page==i else MUTED,true,CENTER)
		action("Page"+str(i),"Страница "+str(i+1),x-3,928,38,38,_goto.bind(tab,filter,i))

func _history() -> void:
	var list:=[]
	if tab==10:
		for row in data.seasons:
			list.append(["Сезон "+str(int(row.number)),"%d матчей"%int(row.matches),"№%d по приросту"%int(row.rank),"%+d Elo"%int(row.delta),Data.num(row.elo)+" Elo"])
	else:
		var earned:=data.cards.filter(func(a): return a.done)
		earned.sort_custom(func(a,b): return int(a.stamp.get("day",0))>int(b.stamp.get("day",0)))
		for a in earned:
			var day:=int(a.stamp.get("day",0))
			list.append([a.title,Data.GROUPS[a.group],a.desc,Calendar.date_text(day) if day>0 else "Дата неизвестна","Открыть  →",a])
	if list.is_empty():
		label("Здесь появятся итоги сезона FACEIT" if tab==10 else "Здесь появятся полученные награды",366,360,1515,80,25,MUTED,true,CENTER)
		return
	page=mini(page,floori((list.size()-1)/9.0))
	for i in mini(9,list.size()-page*9):
		var row: Array=list[i+page*9]
		var y:=120+i*89
		box(366,y,1515,76,"#1c192c",14,LINE)
		if tab==11: gem(row[5],412,y+38,68)
		for j in 5:
			label(str(row[j]),[462,790,1030,1430,1680][j],y,[320,230,390,242,196][j],76,19,LILAC if j==4 else WHITE,j==0 or j==4)
		if tab==11: action("History"+str(i),row[5].goal,366,y,1515,76,_jump.bind(row[5]))
	_pager(list.size())

func _statistics() -> void:
	var s:=data.stats
	var t: Dictionary=data.book.get("totals",{})
	var main:=data.main
	var kills:=int(s.get("kills",0))
	for i in 3:
		var x:=366+i*510
		var rows:=[]
		match i:
			0:
				rows=[["Матчи",main.get("matches",0)],["Победы",main.get("wins",0)],["Пик Elo",main.get("peak_elo",main.get("elo",0))],["Убийства",kills],["В голову","%.1f%%"%(100.0*int(s.get("headshots",0))/maxi(kills,1))],["Помощь",s.get("assists",0)],["Убийства / смерти","%.2f"%(float(kills)/maxi(1,int(s.get("deaths",0))))],["Награды MVP",s.get("mvps",0)]]
			1:
				for pair in [["ace","Эйсы"],["quad","Четыре и более"],["clutch","Клатчи"],["last_three","Из них 1 в 3 и сложнее"],["entry","Первые убийства"],["trade","Размены"],["plant","Установки"],["defuse","Обезвреживания"]]:
					rows.append([pair[1],t.get(pair[0],0)])
			2:
				for pair in [["AWP","AWP"],["RIFLE","Винтовки"],["SMG","Пистолеты-пулемёты"],["PISTOL","Пистолеты"],["pistol3","Три с пистолета"],["triple_hs","Три в голову"],["flash","Помощь флешкой"],["flawless","Раунды без потерь"]]:
					rows.append([pair[1],t.get(pair[0],0)])
		box(x,120,495,797,"#1c192c",17,LINE)
		label(["FACEIT","Раунды","Оружие и поддержка"][i],x+27,142,443,65,25,WHITE,true)
		for j in rows.size():
			var y:=222+j*73
			box(x+27,y,441,1,LINE)
			label(rows[j][0],x+27,y,299,73,19,MUTED)
			var n=rows[j][1]
			label(n if n is String else Data.num(n),x+322,y,144,73,21,LILAC,true,RIGHT)
		label("Основной аккаунт" if i==0 else "С начала учёта раундов",x+27,831,442,44,16,MUTED)

func draw_page() -> void:
	var focus:=get_viewport().gui_get_focus_owner()
	var key: StringName=focus.name if focus and focus.get_parent()==stage else &""
	for node in stage.get_children():
		stage.remove_child(node)
		node.queue_free()
	box(0,0,1920,970,"#0e0d19")
	image(glow_texture,472,-540,1710,1060,Color("#714eac42"))
	_rail()
	label(Data.GROUPS[tab] if tab<9 else EXTRA[tab-9],366,31,1076,65,42,WHITE,true)
	if tab==9: _statistics()
	elif tab>=10: _history()
	else:
		_tabs()
		var items: Array=data.cards.filter(func(a): return (tab==0 or tab==a.group) and (filter==0 or (filter==1)==a.done))
		if items.is_empty():
			label("В этом разделе пока нет наград по выбранному фильтру",366,370,1515,90,25,MUTED,true,CENTER)
		else:
			page=mini(page,floori((items.size()-1)/9.0))
			var batch:=items.slice(page*9,page*9+9)
			var current: Dictionary=batch[0]
			for a in batch:
				if a.id==selected: current=a
			selected=current.id
			for i in batch.size(): _card(batch[i],i)
			_feature(current)
			_pager(items.size())
	if key!=&"" and stage.has_node(NodePath(key)): stage.get_node(NodePath(key)).grab_focus.call_deferred()
