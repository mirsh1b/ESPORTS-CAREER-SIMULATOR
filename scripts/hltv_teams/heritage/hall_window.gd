extends Window
## Modal archive, using the original edition keys and report/back route. No game state here.
signal leave
signal read_edition(row:Dictionary,focus:String,notice:Label)
const H=preload("res://scripts/hltv_teams/heritage/kit.gd")
const K=preload("res://scripts/hltv_teams/kit.gd")
const Viewer=preload("res://scripts/hltv_teams/heritage/trophy_view.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
var tag:String
var club:String
var editions:Array
var counts:Dictionary
var total:int
var legend:String
var canvas:Control
var viewer:Viewer
var roll:ScrollContainer
var pending:=false
var first_layout:=true
var by_key:Dictionary={}
func setup(team_tag:String,label:String,rows:Array,tally:Dictionary,rank_count:int,caption:String)->void:
	tag=team_tag;club=label;editions=rows;counts=tally;total=rank_count;legend=caption
	borderless=true
	unresizable=true
	transient=true
	exclusive=true
	title="Трофеи · "+club
	set_meta("team_tag",tag)
	set_meta("title_keys",editions.map(func(row:Dictionary):return row.key))
	canvas=Control.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(canvas)
	size_changed.connect(_queue)
	close_requested.connect(func():leave.emit())
	visibility_changed.connect(func():if is_instance_valid(viewer):viewer._redraw.call_deferred())
	window_input.connect(_window_input)
func _window_input(e:InputEvent)->void:
	if e.is_action_pressed("ui_cancel"):
		set_input_as_handled();leave.emit()
func _queue()->void:
	if not pending:pending=true;_layout.call_deferred()
func fit_parent()->void:
	if not is_inside_tree():return
	var bounds:=get_parent().get_viewport().get_visible_rect()
	# Window coordinates are local to the embedding viewport, not OS desktop coordinates.
	size=Vector2i(bounds.size)
	position=Vector2i.ZERO
	_queue()
func _layout()->void:
	pending=false
	if not is_instance_valid(canvas) or not is_inside_tree() or size.x<1 or size.y<1:return
	var focused:=gui_get_focus_owner()
	var restore:=str(focused.name) if focused!=null else ""
	var scroll:=roll.scroll_vertical if is_instance_valid(roll) else 0
	# Keep the same native mesh/viewport across a resize; layout is the only thing that changes.
	if is_instance_valid(viewer) and viewer.get_parent()!=null:viewer.get_parent().remove_child(viewer)
	by_key.clear()
	K.wipe(canvas)
	var actual:=Vector2(size)
	var compact:=actual.x<960 or actual.x/actual.y<1.10
	var top:=clampf(actual.y*.058,44,75)
	var base:=H.new(canvas,Vector2(1920,1080),actual)
	base.block(0,0,1920,1080,H.BG)
	var header:=Control.new();canvas.add_child(header);K.place(header,0,0,actual.x,top)
	var bar:=H.new(header,Vector2(1920,63),header.size)
	bar.block(0,0,1920,63,H.SIDE)
	bar.icon("prev",28,21,23,H.ACTION)
	bar.txt("Назад",59,9,98,45,20,H.SUB,H.BOLD)
	bar.hit("Назад к рейтингу",18,5,155,52,func():leave.emit(),"HLTVHallBack")
	bar.pic(Art.logo(tag),184,11,42,41)
	bar.txt(club,240,8,530,45,20,H.INK,H.BOLD)
	bar.txt("HLTV",1650,8,130,46,23,H.INK,H.BOLD,K.END)
	bar.icon("cross",1840,18,25,H.SUB)
	bar.hit("Закрыть зал трофеев",1810,2,86,58,func():leave.emit(),"HLTVCloseTitles")
	var hero_w:=actual.x if compact else roundf(actual.x*.416)
	var hero_h:=minf(actual.y*.26,205) if compact else actual.y-top
	var hero:=Control.new();canvas.add_child(hero);K.place(hero,0,top,hero_w,hero_h)
	var gallery:=H.new(hero,Vector2(799,1017),hero.size)
	gallery.block(0,0,799,1017,H.BG)
	var has_trophy:=not editions.is_empty() or total>0
	if has_trophy:
		H.cool_art(gallery.pic(preload("res://assets/hltv_heritage/gallery_studio.webp"),0,0,799,1017,true),true)
		if not is_instance_valid(viewer):
			viewer=Viewer.new()
			viewer.name="HLTVTrophyOrbit"
			hero.add_child(viewer)
			viewer.setup(club,"T1" if int(counts.T1)>0 else ("T2" if int(counts.T2)>0 else ("T3" if int(counts.T3)>0 else "")))
		else:hero.add_child(viewer)
		viewer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		viewer._redraw.call_deferred()
	else:gallery.pic(Art.logo(tag),275,270,249,251)
	if not compact:
		gallery.txt("Клубный зал",39,24,448,56,16,H.SUB,H.BOLD)
		gallery.block(39,68,30,2,H.ACTION)
		var club_label:=gallery.txt(club,36,855,710,109,44,Color("#cde9ff"),H.BOLD)
		gallery.fit_name(club_label,24)
		var tier_label:="Пока нет титулов"
		if has_trophy:
			if int(counts.T1)>0:tier_label="Титулы элиты · T1"
			elif int(counts.T2)>0:tier_label="Титулы претендентов · T2"
			elif int(counts.T3)>0:tier_label="Региональные титулы · T3"
			elif int(counts.get("OPEN",0))>0:tier_label="Титулы открытых турниров"
			else:tier_label="Условная награда · тир не указан"
		gallery.txt(tier_label,39,955,420,42,20,H.SUB)
	if has_trophy:
		var bx:=maxf(0,hero.size.x-151)
		var by:=hero.size.y-50
		for i in 3:
			var act:Callable=viewer.turn.bind(-.35) if i==0 else (viewer.reset_pose if i==1 else viewer.turn.bind(.35))
			var b:=K.btn(hero,["Повернуть влево","Исходный ракурс","Повернуть вправо"][i],bx+46*i,by,40,35,act,Color("#112034e8"),H.LINE,4,H.HOVER)
			b.name=["HLTVRotateLeft","HLTVResetTrophy","HLTVRotateRight"][i]
			K.icon(b,["prev","refresh","chev"][i],10,7,20,H.ACTION)
		bar.txt("Перетащите трофей, чтобы повернуть",800,8,802,45,16,H.MUTED,H.BODY,K.END)
	var box:=Control.new();canvas.add_child(box)
	K.place(box,0 if compact else hero_w,top+hero_h if compact else top,actual.x if compact else actual.x-hero_w,actual.y-top-hero_h if compact else actual.y-top)
	var g:=H.new(box,Vector2(1121,1017),box.size)
	g.txt("Трофейная коллекция",59,39,900,41,15,H.SUB,H.BOLD)
	var title_label:=g.txt("Трофеи "+club,54,73,1016,102,32 if compact else 47,H.INK,H.BOLD)
	g.fit_name(title_label,24)
	var summary:="В архиве: %d"%editions.size()
	if total>=0:summary="Титулы в рейтинге: %d  ·  Выпуски в архиве: %d"%[total,editions.size()]
	g.txt(summary,61,171,1000,47,21,H.SUB)
	g.line(61,230,1009)
	for j in 3:
		var x:=61+339*j
		var key:="T"+str(j+1)
		var tint:Color=[H.GOLD,H.SILVER,H.BRONZE][j]
		g.txt(str(int(counts.get(key,0))),x,241,115,102,34,tint if int(counts.get(key,0))>0 else H.DIM,H.BOLD)
		g.icon("cup",x+119,269,21,tint)
		g.txt(key,x+147,255,110,43,20,tint,H.BOLD)
		g.txt(["Золото","Серебро","Бронза"][j],x+118,298,150,39,18,H.SUB)
	g.line(61,350,1009)
	g.txt("Выигранные турниры",57,368,760,75,28,H.INK,H.BOLD)
	g.txt("Сначала новые",807,383,263,42,17,H.MUTED,H.BODY,K.END)
	g.txt("Дата",61,436,174,40,17,H.MUTED,H.BOLD)
	g.txt("Турнир и выпуск",253,436,390,40,17,H.MUTED,H.BOLD)
	g.txt("Тир",688,436,108,40,17,H.MUTED,H.BOLD)
	g.line(61,476,1009)
	var notice:=g.txt("",61,867,1000,46,18,H.GOLD)
	notice.hide()
	roll=ScrollContainer.new()
	roll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	roll.follow_focus=true
	box.add_child(roll)
	g.set_rect(roll,59,477,1016,355)
	var list_box:=VBoxContainer.new();list_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation",0);roll.add_child(list_box)
	if editions.is_empty():
		g.txt("В доступном архиве нет выигранных выпусков этой команды.",61,482,1000,118,20,H.MUTED)
	for i in editions.size():
		var data:Dictionary=editions[i]
		var id:="HLTVClubTitle_"+str(i)
		var date:=Calendar.date_text(int(data.day) if int(data.day)>0 else int(data.start))
		if int(data.day)<=0:date="Старт "+date
		var tier_key:=str(data.tier).to_upper()
		var tier_name:=tier_key if tier_key in ["T1","T2","T3"] else ("Любители" if tier_key in ["OPEN","AMATEUR"] else "Не указан")
		var tip:="%s · %s · %s №%d · Сетка и итоги"%[date,tier_name,data.name,data.edition]
		var row:=K.btn(list_box,tip,0,0,1,1,func():read_edition.emit(data,id,notice),H.CLEAR,H.CLEAR,0,H.HOVER)
		row.name=id
		row.custom_minimum_size.y=maxf(58,g.dims(1,115).y)
		row.set_meta("edition_key",data.key)
		row.set_meta("display_tier",tier_name)
		by_key[str(data.key)]=row
		row.add_theme_stylebox_override("focus",K.skin(H.CLEAR,H.ACTION,2,2))
		var z:=H.new(row,Vector2(1010,115),Vector2(roll.size.x-15,row.custom_minimum_size.y))
		z.txt(date,0,12,185,84,20,H.SUB)
		var tournament:=z.txt(str(data.name),193,4,406,69,23,H.INK,H.BOLD)
		z.fit_name(tournament,18)
		z.txt("Выпуск №"+str(data.edition),196,65,400,40,18,H.MUTED)
		z.txt(tier_name,622,24,132,65,20,{"T1":H.GOLD,"T2":H.SILVER,"T3":H.BRONZE}.get(tier_key,H.SUB),H.BOLD)
		z.txt("Сетка и итоги",762,24,198,65,18,H.ACTION,H.BOLD,K.END)
		z.icon("open",980,44,21,H.ACTION)
		z.line(0,113,1010)
	var missing:=maxi(0,total-editions.size())
	var notes:=PackedStringArray()
	if missing>0:notes.append("Без архивной записи: %d"%missing)
	if int(counts.get("OPEN",0))>0:notes.append("Любители: %d"%counts.OPEN)
	if int(counts.get("?",0))>0:notes.append("Тир не указан: %d"%counts["?"])
	var note:=g.txt(" · ".join(notes),61,826,1000,46,18,H.SUB)
	note.tooltip_text=legend
	g.icon("prev",59,921,21,H.ACTION)
	g.txt("Назад к рейтингу",94,894,453,75,20,H.ACTION,H.BOLD)
	g.hit("Назад к рейтингу",42,894,420,77,func():leave.emit(),"HLTVReturnToRanking")
	roll.set_deferred("scroll_vertical",scroll)
	if not restore.is_empty():
		var next:=canvas.find_child(restore,true,false) as Control
		if next:next.grab_focus.call_deferred()
	elif first_layout:
		var back:=canvas.find_child("HLTVHallBack",true,false) as Button
		if back:back.grab_focus.call_deferred()
	first_layout=false


func focus_edition(key:String)->void:
	var b:=by_key.get(key) as Button
	if not is_instance_valid(b):b=canvas.find_child("HLTVHallBack",true,false) as Button
	if is_instance_valid(b) and visible:b.grab_focus()
