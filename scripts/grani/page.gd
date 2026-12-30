extends "res://scripts/grani/kit.gd"

const Data=preload("res://scripts/grani/data.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Portrait=preload("res://scripts/player_portraits.gd")
const Roles=preload("res://scripts/role_choice.gd")
const NAV:=["grid","up","target","trophy","team","bolt","cross","shield","map","star","chart","medal","clock"]
const EXTRA:=["Статистика","Сезоны","Хроника"]
const FILTERS:=["Все","Получены","Не открыты"]
const PER_PAGE:=9
const SECRET:=9
const Faces=preload("res://scripts/visual_assets.gd")
var reveal:=false
var data:=Data.new()
var host: Control
var c: Dictionary
var tab:=0
var filter:=0
var page:=0
var selected:=""
var expanded:=false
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
	expanded=not id.is_empty()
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

func _banner() -> void:
	box(30,18,1860,182,"#202024",0,LINE)
	if tab==SECRET:
		for i in 4:
			image(Faces.portrait(Data.Legends.FACES[i]),1169+180*i,19,180,180)
		label("ГРАНИ    /    СЕКРЕТНАЯ КОЛЛЕКЦИЯ",65,35,760,26,16,MUTED,true)
		label("ПАСХАЛКИ",63,62,860,58,46,WHITE,true)
		var count:=data.secret_count
		label("%d из 16 получено"%count,65,127,550,32,20,WHITE,true)
		label("%d%%"%roundi(100.0*count/16),727,127,88,32,21,ACCENT,true,RIGHT)
		bar(65,168,750,6,count/16.0)
		return
	image(art.banner(),1089,19,800,180)
	label("ГРАНИ    /    КОЛЛЕКЦИЯ",65,35,600,26,16,MUTED,true)
	label("ДОСТИЖЕНИЯ",63,62,860,58,46,WHITE,true)
	var ratio:=float(data.opened)/data.cards.size()
	label("%d из %d получено"%[data.opened,data.cards.size()],65,127,550,32,20,WHITE,true)
	label("%d%%"%roundi(100*ratio),727,127,88,32,21,ACCENT,true,RIGHT)
	bar(65,168,750,6,ratio)

func _rail() -> void:
	var top:=220 if tab<=SECRET else 30
	label("КАТЕГОРИИ",49,top,250,42,16,MUTED,true)
	for i in 13:
		var y:=top+53+i*45+(9 if i>SECRET else 0)
		var title:=str(Data.GROUPS[i] if i<=SECRET else EXTRA[i-10])
		var col:=WHITE if tab==i else MUTED
		if i==10: box(30,y-5,298,1,LINE)
		if i==tab:
			box(30,y,298,44,"#27272c")
			box(30,y,4,44,ACCENT)
		icon(NAV[i],49,y+10,24,ACCENT if tab==i else MUTED)
		label(title,91,y,184,44,19,col,true)
		if i<=SECRET:
			var total:=0
			for a in data.cards:
				if i==0 or a.group==i: total+=1
			label(str(Data.Legends.SET.size() if i==SECRET else total),266,y,43,44,17,MUTED,true,RIGHT)
		action("Tab"+str(i),title,30,y,298,44,_goto.bind(i))
	if tab>SECRET:
		image(Portrait.texture(int(c.get("player_portrait",0))),43,690,66,66)
		label(str(c.get("player_name","Игрок")),118,690,200,32,19,WHITE,true)
		label(Roles.title(str(c.get("preferred_role","")),true),118,723,200,30,16,MUTED)
	var pinned: String=c.get("career_museum",{}).get("grani_pin","")
	var tracked: String=c.get("career_museum",{}).get("grani_track","")
	for a in data.cards:
		if a.id!=pinned and a.id!=tracked: continue
		var y:=870 if a.id==tracked else 907
		var info:=str(a.title)
		if a.id==tracked: info+=("  ✓" if a.done else "   %d%%"%floori(a.ratio*100))
		icon("target" if a.id==tracked else "pin",43,y+3,17)
		label(info,76,y,232,24,15,ACCENT,true)
		action("Link"+a.id,_goal(a),28,y,278,24,_jump.bind(a))

func _jump(a: Dictionary) -> void:
	if a.group==SECRET:
		_goto(SECRET,0,0,a.id)
		return
	var index:=0
	for candidate in data.cards:
		if candidate.id==a.id: break
		if candidate.group==a.group: index+=1
	_goto(a.group,0,floori(index/float(PER_PAGE)),a.id)

func _tabs(total: int) -> void:
	box(366,263,1515,1,LINE)
	for i in 3:
		var x:=int([366,455,634][i])
		var w:=int([51,142,163][i])
		if filter==i: box(x,261,w,4,ACCENT)
		label(FILTERS[i].to_upper(),x,211,w,50,19,WHITE if filter==i else MUTED,true,CENTER)
		action("Filter"+str(i),FILTERS[i],x,211,w,54,_goto.bind(tab,i))
	if tab==SECRET:
		var caption:="Скрыть условия" if reveal else "Показать все условия"
		label(caption,1560,211,317,50,18,ACCENT if reveal else MUTED,true,RIGHT)
		action("Reveal",caption,1560,211,317,50,_toggle)
	elif total>0:
		var first:=page*PER_PAGE+1
		label("%d–%d ИЗ %d"%[first,mini(first+PER_PAGE-1,total),total],1581,211,300,50,17,MUTED,true,RIGHT)

func _toggle() -> void:
	reveal=not reveal
	draw_page()

func _goal(a: Dictionary) -> String:
	return "???" if a.has("face") and not a.done and not reveal else str(a.goal)

func _badge(a: Dictionary,cx: int,cy: int,d: int) -> void:
	if a.has("face"):
		var tint:=Color.WHITE if a.done or reveal else Color(0.35,0.35,0.35)
		image(Faces.portrait(a.face),cx-d*0.5,cy-d*0.5,d,d,tint)
	elif a.id==Data.Legends.BONUS:
		for i in 4:
			image(Faces.portrait(Data.Legends.FACES[i]),cx-d*0.5+(i%2)*d*0.5,cy-d*0.5+floori(i/2.0)*d*0.5,d*0.5,d*0.5)
	else: gem(a,cx,cy,d)

func _secret_grid() -> void:
	var items:=data.cards.filter(func(a): return a.has("face") and (filter==0 or (filter==1)==a.done))
	_tabs(items.size())
	var bonus: Dictionary=data.cards.back()
	icon("trophy",380,924,24,ACCENT)
	label("СУПЕРНАГРАДА     /     "+bonus.title,420,916,610,40,18,WHITE,true)
	bar(1040,934,585,5,bonus.ratio)
	label(bonus.progress,1645,916,180,40,18,ACCENT,true,RIGHT)
	icon("arrow",1844,925,23,ACCENT)
	action("Card"+bonus.id,bonus.goal,366,915,1515,47,_pick.bind(bonus.id))
	var current: Dictionary=bonus if selected==bonus.id else {}
	if items.is_empty():
		label("Нет наград по выбранному фильтру",366,370,1040,90,25,MUTED,true,CENTER)
	for a in items:
		if a.id==selected: current=a
	if current.is_empty(): expanded=false
	var step:=262 if expanded else 382
	var w:=step-13
	for i in items.size():
		var a: Dictionary=items[i]
		var x:=366+(i%4)*step
		var y:=276+floori(i/4.0)*160
		box(x,y,w,150,"#242222" if a.done else "#1e1e22",0,ACCENT if selected==a.id else LINE)
		var left:=90 if expanded else 109
		_badge(a,x+left/2,y+58,left-23)
		var long_title: bool=a.id=="carry"
		var title_height:=52 if long_title else 31
		var title_label:=label(a.title,x+left,y+5,w-left-7,95 if expanded else title_height,16 if expanded else 18,WHITE,true,HORIZONTAL_ALIGNMENT_LEFT,true)
		title_label.add_theme_constant_override("line_spacing",-3)
		if not expanded:
			var goal_label:=label(_goal(a),x+left,y+title_height+5,w-left-9,103-title_height,15,MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,true)
			goal_label.add_theme_constant_override("line_spacing",-2)
		var col:=ACCENT if a.done else MUTED
		icon("check" if a.done else "lock",x+13,y+114,17,col)
		label("Получено" if a.done else "Не открыто",x+36,y+108,108,27,15,col,true)
		var day:=int(a.stamp.get("day",0))
		if day>0: label(Calendar.date_text(day),x+w-108,y+108,94,27,14,MUTED,false,RIGHT)
		bar(x+13,y+138,w-26,3,a.ratio)
		action("Card"+a.id,_goal(a),x,y,w,150,_pick.bind(a.id))
	if expanded: _feature(current)

func _card(a: Dictionary,i: int) -> void:
	var step:=345 if expanded else 510
	var w:=step-15
	var x:=366+(i%3)*step
	var y:=284+floori(i/3.0)*211
	var active: bool=expanded and selected==a.id
	box(x,y,w,195,"#242222" if a.done else "#1e1e22",0,ACCENT if active else LINE)
	var m: Dictionary=c.get("career_museum",{})
	var state:="check" if a.done else "lock"
	if a.id==m.get("grani_pin"): state="pin"
	if a.id==m.get("grani_track"): state="target"
	var col:=ACCENT if a.done else MUTED
	var left:=87 if expanded else 123
	_badge(a,x+left/2,y+71,69 if expanded else 94)
	label(a.title,x+left,y+8,w-left-10,46,17 if a.group==SECRET else (19 if expanded else 23),WHITE,true,HORIZONTAL_ALIGNMENT_LEFT,true)
	label(_goal(a),x+left,y+53,w-left-14,79,16 if expanded else 18,MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,true)
	icon(state,x+19,y+146,19,col)
	label("Получено" if a.done else "Не открыто",x+46,y+137,125,35,16,col,true)
	var day:=int(a.stamp.get("day",0))
	var value:=Calendar.date_text(day) if day>0 and a.done else str(a.progress)
	label(value,x+169,y+137,w-188,35,16,MUTED if a.done else WHITE,true,RIGHT)
	bar(x+19,y+175,w-38,4,a.ratio)
	action("Card"+a.id,_goal(a)+"\n"+a.desc,x,y,w,195,_pick.bind(a.id))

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
	box(1425,278,456,634,"#1e1e22",0,LINE)
	_badge(a,1653,363,150)
	icon("x",1830,298,25,MUTED)
	action("Close","К коллекции",1817,285,50,50,_goto.bind(tab,filter,page))
	icon("check" if a.done else "lock",1456,458,17)
	label(("ПОЛУЧЕНО" if a.done else "НЕ ОТКРЫТО")+"     /     "+str(Data.GROUPS[a.group]).to_upper(),1487,451,374,32,15,ACCENT,true)
	label(a.title,1456,478,398,54,18 if a.group==SECRET else 29,WHITE,true,HORIZONTAL_ALIGNMENT_LEFT,true)
	label(_goal(a),1456,533,396,69,16 if a.group==SECRET else 18,WHITE,false,HORIZONTAL_ALIGNMENT_LEFT,true)
	if detail:
		var note:="Учитываются матчи основного аккаунта FACEIT."
		match a.group:
			3,4: note="Достижение сохраняется в истории карьеры при смене команды."
			5: note="Засчитываются результаты твоих тренировок за карьеру."
			6,7: note="FACEIT на основном аккаунте, миксы, просмотры и официальные матчи. Старые раунды без журнала не учитываются."
			9:
				note="Секретное условие. Открой раздел «Пасхалки», чтобы увидеть подсказку."
				if reveal or a.done or a.id==Data.Legends.BONUS:
					note="Учитываются матчи на основном аккаунте FACEIT." if "FACEIT" in a.goal else "Пасхалка из коллекции «Я смотрел тот самый CS»."
					if a.id=="one_game": note="Учитывается основной аккаунт FACEIT. Награда откроется на следующий игровой день."
		if a.id=="rating": note="Учитывается лучшая карта на FACEIT, в миксе, на просмотре или в клубе."
		if a.id=="FIRST_PRO_WIN": note="Победи в матче основного аккаунта FACEIT против игрока с клубным тегом."
		label(note,1456,605,393,109,17,MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,true)
		label(a.progress if notice=="" else notice,1456,719,393,33,18,ACCENT,true)
		bar(1456,760,393,6,a.ratio)
		var on: bool=c.get("career_museum",{}).get("grani_pin" if a.done else "grani_track")==a.id
		var title:=("Открепить" if on else "Закрепить награду") if a.done else ("Перестать отслеживать" if on else "Отслеживать цель")
		box(1456,785,394,53,"#343438",0,LINE)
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
	box(1456,819+int(detail)*27,394,53,ACCENT,0)
	var y:=819+int(detail)*27
	label(title,1456,y,374,53,18,"#101012",true,CENTER)
	icon("arrow",1800,y+17,20,"#101012")
	action("Primary",title,1456,y,394,53,fn)


func _pager(total: int) -> void:
	var start:=page*PER_PAGE+1
	if tab>SECRET: label("Показано %d–%d из %d"%[start,mini(start+8,total),total],366,928,480,38,16,MUTED)
	var pages:=ceili(total/float(PER_PAGE))
	if pages<=1: return
	var end:=1836
	for direction: int in [-1,1]:
		var next:=page+direction
		var left:=direction<0
		var x:=end-46*(pages+1) if left else end
		box(x,928,38,38,"#222227")
		var enabled:=next>=0 and next<pages
		icon("arrowL" if left else "arrow",x+9,937,20,WHITE if enabled else "#606065")
		if enabled:
			action("Previous" if left else "Next","Назад" if left else "Далее",x,928,38,38,_goto.bind(tab,filter,next))
	for i in pages:
		var x:=end-46*(pages-i)
		box(x-3,928,38,38,"#434349" if page==i else "#222227")
		label(str(i+1),x,931,32,31,16,WHITE if page==i else MUTED,true,CENTER)
		action("Page"+str(i),"Страница "+str(i+1),x-3,928,38,38,_goto.bind(tab,filter,i))

func _history() -> void:
	var list:=[]
	if tab==11:
		for row in data.seasons:
			list.append(["Сезон "+str(int(row.number)),"%d матчей"%int(row.matches),"№%d по приросту"%int(row.rank),"%+d Elo"%int(row.delta),Data.num(row.elo)+" Elo"])
	else:
		var earned:=data.cards.filter(func(a): return a.done)
		earned.sort_custom(func(a,b): return int(a.stamp.get("day",0))>int(b.stamp.get("day",0)))
		for a in earned:
			var day:=int(a.stamp.get("day",0))
			list.append([a.title,Data.GROUPS[a.group],a.desc,Calendar.date_text(day) if day>0 else "Дата неизвестна","Открыть  →",a])
	if list.is_empty():
		label("Здесь появятся итоги сезона FACEIT" if tab==11 else "Здесь появятся полученные награды",366,360,1515,80,25,MUTED,true,CENTER)
		return
	page=mini(page,floori((list.size()-1)/9.0))
	for i in mini(9,list.size()-page*9):
		var row: Array=list[i+page*9]
		var y:=120+i*89
		box(366,y,1515,76,"#1e1e22",0,LINE)
		if tab==12: _badge(row[5],412,y+38,68)
		for j in 5:
			label(str(row[j]),[462,790,1030,1430,1680][j],y,[320,230,390,242,196][j],76,19,ACCENT if j==4 else WHITE,j==0 or j==4)
		if tab==12: action("History"+str(i),row[5].goal,366,y,1515,76,_jump.bind(row[5]))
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
		box(x,120,495,797,"#1e1e22",0,LINE)
		label(["FACEIT","Раунды","Оружие и поддержка"][i],x+27,142,443,65,25,WHITE,true)
		for j in rows.size():
			var y:=222+j*73
			box(x+27,y,441,1,LINE)
			label(rows[j][0],x+27,y,299,73,19,MUTED)
			var n=rows[j][1]
			label(n if n is String else Data.num(n),x+322,y,144,73,21,ACCENT,true,RIGHT)
		label("Основной аккаунт" if i==0 else "С начала учёта раундов",x+27,831,442,44,16,MUTED)

func draw_page() -> void:
	var focus:=get_viewport().gui_get_focus_owner()
	var key: StringName=focus.name if focus and focus.get_parent()==stage else &""
	for node in stage.get_children():
		stage.remove_child(node)
		node.queue_free()
	box(0,0,1920,970,"#101012")
	_rail()
	if tab<=SECRET: _banner()
	else: label(EXTRA[tab-10],366,31,1076,65,42,WHITE,true)
	if tab==SECRET: _secret_grid()
	elif tab==10: _statistics()
	elif tab>=11: _history()
	else:
		var items: Array=data.cards.filter(func(a): return (tab==0 or tab==a.group) and (filter==0 or (filter==1)==a.done))
		page=clampi(page,0,maxi(0,ceili(items.size()/float(PER_PAGE))-1))
		_tabs(items.size())
		if items.is_empty():
			label("В этом разделе пока нет наград по выбранному фильтру",366,370,1515,90,25,MUTED,true,CENTER)
		else:
			var batch:=items.slice(page*9,page*9+9)
			var current: Dictionary=batch[0]
			for a in batch:
				if a.id==selected: current=a
			selected=current.id
			for i in batch.size(): _card(batch[i],i)
			if expanded: _feature(current)
			_pager(items.size())
	if key!=&"" and stage.has_node(NodePath(key)): stage.get_node(NodePath(key)).grab_focus.call_deferred()
