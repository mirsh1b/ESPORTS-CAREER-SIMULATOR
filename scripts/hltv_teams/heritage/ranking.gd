extends "res://scripts/hltv_teams/directory.gd"
## Ranking-only presentation. The original directory still owns selection, lazy roster data,
## row budgets, stable ordering, query/pagination/scroll state and navigation.
const H=preload("res://scripts/hltv_teams/heritage/kit.gd")
const Dossier=preload("res://scripts/hltv_teams/heritage/dossier.gd")
const REF:=Vector2(1246,1080)
var table:H
var view_h:=0.0
var list_h:=0.0
var pending_row_focus:=""
var stacked_layout:=false
func setup(model:Dictionary,selected_tier:String,is_ranking:bool,state:Dictionary)->void:
	super.setup(model,selected_tier,is_ranking,state)
	if is_inside_tree() and not get_tree().root.size_changed.is_connected(_queue_layout):
		get_tree().root.size_changed.connect(_queue_layout)

# Wait for the browser bars and parent containers to settle before
# building the first dossier. Later edits and resizes use the usual path.
func _queue_layout() -> void:
	if pending: return
	if table==null and is_inside_tree():
		pending=true
		get_tree().process_frame.connect(_rebuild,CONNECT_ONE_SHOT)
	else:
		super._queue_layout()

func _rebuild()->void:
	pending=false
	if not is_inside_tree() or size.x<100 or data.is_empty():return
	var focused:=get_viewport().gui_get_focus_owner()
	if is_instance_valid(focused) and is_ancestor_of(focused):pending_row_focus=str(focused.name)
	_stop_batch()
	debounce.stop()
	for c in get_children():
		if c!=debounce:
			remove_child(c)
			c.queue_free()
	row_widgets.clear()
	clip_contents=true
	var visible_h:=maxf(1,minf(size.y,get_viewport_rect().size.y))
	var stacked:=size.x<1180 or size.x/visible_h<1.30
	stacked_layout=stacked
	var nav_h:=85.0
	view_h=maxf(770,minf(size.y,get_viewport_rect().size.y)-nav_h) if stacked else maxf(730,size.y-nav_h)
	var wanted:=nav_h+2*view_h if stacked else nav_h+730
	if not is_equal_approx(custom_minimum_size.y,wanted):custom_minimum_size.y=wanted
	width=size.x
	pad=0
	K.block(self,0,0,width,size.y,H.BG)
	# Keep the shared game/browser routes and lock handling; they are not part of the artwork.
	if width>=1680:
		Nav.draw_nav(self,maxf(12,(width-K.content_width(width))/2),K.content_width(width),_current_nav(),_nav)
	else:
		var nav_scroll:=ScrollContainer.new()
		nav_scroll.follow_focus=true
		nav_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		add_child(nav_scroll)
		K.place(nav_scroll,0,0,width,85)
		var strip:=Control.new()
		strip.custom_minimum_size=Vector2(1680,72)
		nav_scroll.add_child(strip)
		strip.size=strip.custom_minimum_size
		Nav.draw_nav(strip,12,1656,_current_nav(),_nav)
	rightw=width if stacked else roundf(width*674.0/1920)
	leftw=width if stacked else width-rightw
	# Keep visual and scene-tree order aligned: filters/list/pager first, then the selected club.
	left=K.block(self,0,nav_h,leftw,view_h,H.BG)
	right=Control.new()
	right.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(right)
	K.place(right,0 if stacked else leftw,nav_h+view_h if stacked else nav_h,rightw,view_h)
	height=view_h
	table=H.new(left,REF,Vector2(leftw,view_h))
	_header()
	list=ScrollContainer.new()
	list.name="HLTVSceneDirectory"
	list.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	list.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_RESERVE
	list.follow_focus=true
	left.add_child(list)
	table.set_rect(list,26,305,1210,646)
	list_h=list.size.y
	var sb:=list.get_v_scroll_bar()
	sb.add_theme_stylebox_override("scroll",K.skin(Color("#192a3d")))
	sb.add_theme_stylebox_override("grabber",K.skin(Color("#496783"),H.CLEAR,2))
	sb.custom_minimum_size.x=7
	sb.value_changed.connect(_save_scroll)
	body=VBoxContainer.new()
	body.add_theme_constant_override("separation",11 if _cards() else 0)
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_child(body)
	foot=table.pane(26,951,1208,105)
	_refresh(false)
	_restore_built_focus.call_deferred()

func _append_rows()->void:
	super._append_rows()
	if not pending_row_focus.is_empty():_restore_built_focus.call_deferred()

func _restore_built_focus()->void:
	if pending_row_focus.is_empty() or not is_inside_tree():return
	var focus_owner:=get_viewport().gui_get_focus_owner()
	# Don't steal focus if the user already moved on while rows were being built.
	if is_instance_valid(focus_owner) and focus_owner.is_visible_in_tree():
		pending_row_focus=""
		return
	var next:=find_child(pending_row_focus,true,false) as Control
	if is_instance_valid(next) and next.is_visible_in_tree():
		pending_row_focus=""
		next.grab_focus()
	elif not is_in_group("hltv_building"):
		pending_row_focus=""
		var search:=find_child("HLTVSceneSearch",true,false) as LineEdit
		if search:search.grab_focus()

func _cards()->bool:
	return not bool(_state().get("compact",true))

func _tier(k:String)->void:
	super._tier(k)
	if k in ["","T1","T2","T3"]:_send("RANK_FILTER")

func _row_extent()->float:return maxf(45.0,floorf(list_h/10.0))
func _draw_detail(selected:Dictionary)->void:
	Dossier.draw(right,selected,_send,data.hint)
func _header()->void:
	var g:=table
	g.icon("brand",43,28,21,H.ACTION)
	g.txt("HLTV",70,13,75,47,24,H.INK,H.BOLD)
	g.txt("/  Про-сцена",147,17,240,40,16,H.MUTED)
	g.txt("Рейтинг клубов",37,49,755,98,40 if stacked_layout else 53,H.INK,H.BOLD)
	g.txt("112",820,22,144,77,32,H.INK,H.BOLD,K.END)
	g.txt("игровых дней",980,30,222,36,19,H.INK,H.BOLD)
	g.txt("Период рейтинга",980,65,225,31,15,H.MUTED)
	g.fit_name(g.txt("Место в мире определяют очки за турниры",736,94,470,32,16,H.SUB,H.BODY,K.END),13)
	var selected:=str(_state().get("tier",""))
	var tabs:=[[42,"","Все тиры",106],[172,"T3","T3  Регион",154],[332,"T2","T2  Претенденты",205],[557,"T1","T1  Элита",139]]
	g.line(42,186,1164)
	for spec in tabs:
		var id:=str(spec[1])
		var on:=selected==id
		g.txt(spec[2],spec[0],142,spec[3],40,18,H.ACTION if on else H.MUTED,H.BOLD if on else H.BODY)
		if on:g.block(spec[0],184,spec[3]-16,3,H.ACTION)
		var b:=g.hit(str(spec[2])+("\n"+CYCLE_HELP if id!="" else ""),spec[0]-2,139,spec[3],49,_tier.bind(id),"PageSection_"+id)
		b.set_meta("hltv_tier_active",on)
	g.txt("Миксы",718,142,102,40,18,H.MUTED,H.BODY)
	g.hit("Миксы: временные составы",711,139,110,49,_tier.bind("MIXES"),"PageSection_MIXES")
	for spec in [[false,"Таблица",900],[true,"Составы",1050]]:
		var on:bool=spec[0]==_cards()
		g.txt(spec[1],spec[2],142,150,40,17,H.ACTION if on else H.MUTED,H.BOLD if on else H.BODY,K.MID)
		g.hit("Показать "+("карточки игроков" if spec[0] else "таблицу рейтинга"),spec[2],139,150,49,_density.bind(bool(spec[0])),"HLTVRankCards" if spec[0] else "HLTVRankTable")
	var search:=LineEdit.new()
	search.name="HLTVSceneSearch"
	search.placeholder_text="Клуб, тег или игрок"
	search.accessibility_name="Поиск по клубу, тегу или нику игрока"
	search.clear_button_enabled=true
	search.text=str(_state().get("query",""))
	left.add_child(search)
	g.set_rect(search,42,203,850,49)
	search.add_theme_font_override("font",H.BODY)
	search.add_theme_font_size_override("font_size",g.px(21))
	search.add_theme_color_override("font_color",H.INK)
	search.add_theme_color_override("font_placeholder_color",H.MUTED)
	for style in ["normal","focus"]:
		var skin:=K.skin(Color("#111d2d"),H.ACTION if style=="focus" else H.LINE,3)
		skin.content_margin_left=g.pos(47,0).x
		skin.content_margin_right=12
		search.add_theme_stylebox_override(style,skin)
	g.icon("search",58,216,21,H.MUTED)
	search.text_changed.connect(_query)
	search.text_submitted.connect(func(_v):debounce.stop();_refresh())
	sort_widget=OptionButton.new()
	sort_widget.name="HLTVSceneSort"
	sort_widget.fit_to_longest_item=false
	sort_widget.accessibility_name="Сортировка рейтинга"
	_fill_sort()
	left.add_child(sort_widget)
	g.set_rect(sort_widget,906,203,300,49)
	sort_widget.add_theme_font_override("font",H.BODY)
	sort_widget.add_theme_font_size_override("font_size",g.px(21))
	sort_widget.add_theme_color_override("font_color",H.SUB)
	for style in ["normal","hover","pressed","focus"]:
		var skin:=K.skin(Color("#111d2d") if style=="normal" else H.HOVER,H.ACTION if style=="focus" else H.LINE,3)
		skin.content_margin_left=g.pos(46,0).x
		sort_widget.add_theme_stylebox_override(style,skin)
	g.icon("sort",922,217,20,H.SUB)
	sort_widget.select(_sort_index())
	sort_widget.item_selected.connect(_sort)
	if _cards():
		g.txt("Составы клубов   ·   FACEIT ELO   /   K/D   /   RTG",46,263,1132,34,17,H.SUB,H.BOLD)
		g.line(42,303,1164)
		return
	var selected_key:String=SORT[_sort_index()][0]
	var by_elo:=selected_key=="elo"
	var headers:=[
		[46,95,"В мире","rank",RANK_HELP],[144,273,"Клуб","name","По названию"],
		[421,99,"Ср. ELO","elo","Среднее ELO состава"] if by_elo else [437,75,"Тир","","Дивизион клуба"],
		[523,88,"Очки","points",POINTS_HELP],[615,77,"OVR","ovr",Strength.OVR_HELP],
		[697,148,"Боевая сила","power",Strength.POWER_HELP],
		[855,121,"В / Серии","wins","Победы / серии в основной стадии турниров. Отбор и регулярные матчи не входят."],[998,90,"Трофеи","titles","Выигранные турниры"]]
	for spec in headers:
		var active:bool=spec[3]==selected_key
		var heading:=g.txt(spec[2],spec[0],263,spec[1],34,17,H.ACTION if active else H.SUB,H.BOLD)
		g.fit_name(heading,12)
		if active:g.block(spec[0],300,spec[1]-10,2,H.ACTION)
		for j in SORT.size():
			if SORT[j][0]==spec[3]:g.hit(spec[4],spec[0],263,spec[1],39,_sort.bind(j),"HLTVSort_"+str(spec[3]))
	for j in 3:g.txt("T"+str(j+1),1090+34*j,263,35,34,15,H.MUTED)
	g.line(42,303,1164)

func _show_stacked_details()->void:
	var parent:=get_parent()
	while parent!=null and not parent is ScrollContainer:parent=parent.get_parent()
	if parent is ScrollContainer:
		var first:=right.find_child("HLTVSceneClub_*",true,false) as Control
		if first:parent.ensure_control_visible(first)

func _row(club:Dictionary,h:float)->void:
	var b:=_base_row(club,h)
	if stacked_layout:b.pressed.connect(_show_stacked_details,CONNECT_DEFERRED)
	var w:=list.size.x-list.get_v_scroll_bar().get_combined_minimum_size().x
	var g:=H.new(b,Vector2(1191,64.5),Vector2(w,h))
	var score:=K.number(club,"rank")
	var medal:Color={"1":H.GOLD,"2":Color("#c0cbd8"),"3":Color("#b79c8b")}.get(score,H.DIM)
	var mark:=g.block(0,0,3,64.5,H.ACTION)
	var pos:=g.txt("#"+score if score!="—" else score,18,0,85,64,22,medal,H.BOLD)
	g.pic(K.crest(club.tag,club.logo),116,12,44,42)
	var name_label:=g.txt(_club_caption(club),175,0,211,64,25,K.GREEN if club.own else H.INK,H.BOLD)
	g.fit_name(name_label,16)
	if _sort_key=="elo":
		var avg:=_value(club,"elo")
		g.txt(str(avg) if avg>=0 else "—",392,0,93,64,19,H.SUB)
	else:
		g.txt(str(club.tier),408,0,61,64,17,H.GOLD if club.tier=="T1" else (H.ACTION if club.tier=="T2" else H.SUB),H.BOLD)
	g.txt(K.number(club,"points"),493,0,86,57,24,H.INK,H.BOLD)
	var points_fill:Panel
	if high_score>0 and club.get("points")!=null:
		g.block(495,49,65,2.3,Color("#2d4058"))
		if float(club.points)>0:points_fill=g.block(495,49,65*clampf(float(club.points)/high_score,0,1),2.3,H.MUTED)
	g.txt(Strength.value(club,"ovr"),585,0,77,64,19,H.INK if _sort_key=="ovr" else H.SUB)
	g.txt(Strength.value(club,"power"),667,0,145,64,19,H.INK if _sort_key=="power" else H.SUB)
	g.txt((K.number(club,"wins")+" / "+K.number(club,"series")) if club.has("wins") else "—",830,0,130,64,19,H.SUB)
	var counts:Dictionary=club.get("trophy_counts",{})
	var total:=int(club.get("titles",-1))
	var id:="HLTVRankingTrophies_"+str(club.tag)
	var tip:="Трофеи: "+str(club.name)+" · "+K.number(club,"titles")+"\n"+Titles.caption_count(counts,total)+"\nОткрыть клубный зал"
	var trophy:=g.hit(tip,966,3,223,58,_send.bind("TITLES",{"tag":club.tag,"count":total,"focus":id}),id)
	trophy.set_meta("trophy_counts",counts)
	g.icon("cup",976,23,19,H.GOLD if total>0 else H.DIM)
	g.txt(K.number(club,"titles"),1002,0,40,64,22,H.GOLD if total>0 else H.DIM,H.BOLD)
	var unknown:=int(counts.get("?",0))+maxi(0,total-int(counts.get("archive",0)))
	if unknown>0:g.txt("?"+str(unknown),1021,9,29,28,12,H.SUB)
	g.block(1045,21,1,23,H.LINE)
	for j in 3:
		var n:=int(counts.get("T"+str(j+1),0))
		g.txt(str(n),1064+j*33,0,30,64,16,[H.GOLD,H.SILVER,H.BRONZE][j] if n>0 else H.DIM)
	var chev:=g.icon("chev",1161,25,16,H.MUTED)
	g.line(12,63.5,1176)
	row_widgets[club.tag]={"btn":b,"rank":pos,"mark":mark,"chev":chev,"medal":medal,"points_fill":points_fill}
func _paint(tag:String)->void:
	if _cards():
		super._paint(tag)
		return
	var active:bool=tag==_state().get("selected","")
	var w:Dictionary=row_widgets[tag]
	w.btn.add_theme_stylebox_override("normal",H.selection() if active else K.skin(H.BG))
	w.btn.add_theme_stylebox_override("hover",H.selection(true) if active else K.skin(H.HOVER))
	w.btn.add_theme_stylebox_override("focus",K.skin(H.CLEAR,H.ACTION,1,2))
	w.mark.visible=active
	w.chev.modulate=H.ACTION if active else H.MUTED
	if is_instance_valid(w.points_fill):w.points_fill.add_theme_stylebox_override("panel",K.skin(H.ACTION if active else H.MUTED))
func _pager(first:int,_per:int,pages:int)->void:
	K.wipe(foot)
	var g:=H.new(foot,Vector2(1208,105),foot.size)
	g.line(12,0,1174)
	var page:=int(_state().page)
	var scope:=str(_state().get("tier",""))
	var label:="Клубы %d–%d из %d"%[first+1 if _filtered_count else 0,first+rows.size(),_filtered_count]
	if not scope.is_empty():label=scope+" · "+label
	g.txt(label,14,15,295,55,18,H.INK,H.BOLD).name="HLTVSceneCount"
	if data.has("cycle"):
		var tip:=g.txt("Цикл тиров %d/%d"%[data.cycle,data.cycle_length],318,15,310,55,15,H.MUTED)
		tip.tooltip_text=CYCLE_HELP
		tip.mouse_filter=Control.MOUSE_FILTER_PASS
	if scope in ["T1","T2","T3"] and data.get("tiers",{}).has(scope):
		var gate:=int(data.tiers[scope])
		var need:=maxi(0,gate-int(data.elo))
		var admission:="Допуск открыт" if need==0 else "До допуска: %d ELO"%need
		g.txt("Кубок "+scope+" ↗",606,6,277,35,17,H.ACTION,H.BOLD)
		g.txt(admission,606,39,286,32,15,H.MUTED)
		g.hit("Открыть кубок "+scope+" · "+admission+" (%d/%d ELO)"%[int(data.elo),gate],603,5,294,69,_send.bind("CUP",{"tier":scope,"label":scope}),"HLTVTierCup")
	g.txt("%d / %d"%[page+1,pages],940,15,111,55,17,H.SUB,H.BODY,K.END)
	for i in 2:
		var b:=g.hit("Назад" if i==0 else "Далее",1075+i*63,16,52,53,_turn.bind(-1 if i==0 else 1),"HLTVScenePrevious" if i==0 else "HLTVSceneNext")
		b.disabled=page==0 if i==0 else page+1>=pages
		g.icon("prev" if i==0 else "chev",1092+i*63,33,19,H.DIM if b.disabled else H.ACTION)

