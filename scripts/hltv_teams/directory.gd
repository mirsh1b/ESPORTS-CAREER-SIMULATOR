extends Control
## Renders one directory at a time; all game navigation belongs to the controller.
signal route_requested(key: String, payload: Dictionary)
const K = preload("res://scripts/hltv_teams/kit.gd")
const Motion = preload("res://scripts/ui_motion.gd")
const Rules = preload("res://scripts/hltv_scene_ui.gd")
const Detail = preload("res://scripts/hltv_teams/detail.gd")
const Strength = preload("res://scripts/hltv_teams/strength.gd")
const Titles = preload("res://scripts/hltv_teams/titles.gd")
const Community = preload("res://scripts/hltv_teams/community.gd")
const COMMUNITY := ["MIXES","GENERATIONS","NEWS"]
const Nav = preload("res://scripts/hltv_teams/navigation.gd")
const MapMeta = preload("res://scripts/hltv_statistics/map_meta.gd")
const News = preload("res://scripts/hltv_teams/news_live.gd")
const ALL_TEAMS := "ALL_TEAMS"
const TIER_NAV := [["T3","Регион",145],["T2","Претенденты",202],["T1","Элита",138],[ALL_TEAMS,"Все команды",176],["MIXES","Миксы",109]]
const SORT := [["rank","По месту в мире"],["power","По боевой силе"],["wins","По победам"],["titles","По трофеям"],["name","По названию"],["points","По очкам"],["elo","По ср. ELO"],["ovr","По OVR состава"]]
const CYCLE_HELP := "После 16 выпусков кубков две лучшие команды T3 и T2 поднимаются, две худшие из T1 и T2 вылетают.\nПо три участия на клуб: 100 / 60 / 25 очков за место, без множителя тира.\nПри равенстве: победы в сериях, разница карт, разница раундов, жеребьёвка."
const POINTS_HELP := "Мировой рейтинг за 112 дней. В новых кубках важны место, призовые и победы над сильными соперниками. Без сыгранных побед очков нет.\nПосле 28 дней вес результата снижается. T1 ×3, T2 ×1, T3 ×0,5. Общий предел T2 и T3 — 240.\nИнвайты получают клубы с очками. T1 — до четырёх, T2 — до двух начиная с №13 в мире. T3 — открытый отбор."
const RANK_HELP := "Место среди клубов всех тиров определяют турнирные очки. Сортировка меняет только порядок строк.\nПри равенстве очков учитываются трофеи, затем клубный рейтинг с учётом ELO и тег.\n"+POINTS_HELP
const LEFT_TOP := 136.0
const FOOT := 63.0
const BASE_MIN_HEIGHT := 730.0
const METRICS := ["rank","name","points","ovr","elo"]
var data: Dictionary
var view_state: Dictionary
var batch: Timer
var cursor:=0
var row_height:=0.0
var requested_scroll:=0
var tier: String="T3"
var board: bool=false
var width: float
var leftw: float
var rightw: float
var height: float
var pad: float
var list: ScrollContainer
var body: VBoxContainer
var left: Panel
var right: Control
var foot: Control
var rows: Array=[]
var high_score:=0
var row_widgets: Dictionary={}
var pending: bool=false
var debounce: Timer
var sort_widget: OptionButton
var _filtered_count: int
var _sort_key: String="rank"

func setup(model: Dictionary,selected_tier: String,is_ranking: bool,state: Dictionary) -> void:
	data=model
	view_state=state
	tier=selected_tier
	board=is_ranking
	high_score=0
	if board:
		for club in data.teams:
			if club.has("points"): high_score=maxi(high_score,int(club.points))
	if not resized.is_connected(_queue_layout): resized.connect(_queue_layout)
	if debounce==null:
		debounce=Timer.new()
		debounce.wait_time=0.16
		debounce.one_shot=true
		add_child(debounce)
		debounce.timeout.connect(_refresh)
	_queue_layout()

func _state() -> Dictionary:
	return view_state

func _sort_index() -> int:
	if view_state.get("sort")=="rating": return 1
	for i in SORT.size():
		if SORT[i][0]==view_state.get("sort","rank"): return i
	return 0

func _queue_layout() -> void:
	if not pending:
		pending=true
		_rebuild.call_deferred()

func _rebuild() -> void:
	pending=false
	if not is_inside_tree() or size.x<100 or data.is_empty(): return
	_stop_batch()
	debounce.stop()
	for c in get_children():
		if c!=debounce:
			remove_child(c)
			c.queue_free()
	# The two native browser rows and global clock can consume a few more
	# logical pixels than the design's 119. Absorb that in the local nav
	# padding, without shifting or covering the shared game controls.
	clip_contents=true
	var trim:=clampf(get_viewport_rect().size.y-size.y-119.0,0,8)
	var background:=K.block(self,0,0,size.x,size.y,K.BG)
	# canvas_items + expand: size comes from the scroll container, including the browser inset.
	width=K.content_width(size.x)
	pad=(size.x-width)/2.0
	var compact_all:=not board and tier==ALL_TEAMS and width<1240
	# Keep the team's search/sort and the linked club action wide enough on
	# the compact aggregate. The existing outer browser scroll owns access
	# to the one selected detail below; individual tier screens stay intact.
	var visual_height:=minf(size.y,get_viewport_rect().size.y) if compact_all else size.y
	height=clampf(visual_height-244+trim,775,1360)
	leftw=width if compact_all else roundf(width*(0.596 if board else 0.373))
	rightw=width if compact_all else width-leftw-26
	var minimum:=211+2*height+24 if compact_all else BASE_MIN_HEIGHT
	if custom_minimum_size.y!=minimum: custom_minimum_size.y=minimum
	_navigation()
	if tier!="NEWS": _heading()
	if tier in COMMUNITY:
		var community: Control=News.new() if tier=="NEWS" else Community.new()
		add_child(community)
		if tier=="NEWS": K.place(community,0,85,size.x,maxf(0,size.y-85))
		else: K.place(community,pad,211,width,height)
		community.setup(tier,data,view_state,_send)
		_trim_header(background,trim)
		return
	left=K.block(self,pad,211,leftw,height,K.CARD,K.LINE,16)
	right=Control.new()
	add_child(right)
	K.place(right,pad if compact_all else pad+leftw+26,211+height+14 if compact_all else 211,rightw,height)
	_filters()
	_table_header()
	list=ScrollContainer.new()
	list.name="HLTVSceneDirectory"
	list.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	list.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_RESERVE
	left.add_child(list)
	K.place(list,8,LEFT_TOP,leftw-16,height-LEFT_TOP-FOOT)
	var scroll:=list.get_v_scroll_bar()
	scroll.add_theme_stylebox_override("scroll",K.skin(K.CLEAR))
	scroll.add_theme_stylebox_override("grabber",K.skin(Color("#35506a"),K.CLEAR,4))
	scroll.add_theme_stylebox_override("grabber_highlight",K.skin(K.SKY,K.CLEAR,4))
	scroll.custom_minimum_size.x=7
	scroll.value_changed.connect(_save_scroll)
	body=VBoxContainer.new()
	body.add_theme_constant_override("separation",0 if not _cards() else 11)
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_child(body)
	foot=Control.new()
	left.add_child(foot)
	K.place(foot,0,height-FOOT,leftw,FOOT)
	_trim_header(background,trim)
	_refresh(false)

func _trim_header(background: Control,trim: float) -> void:
	for child in get_children():
		if child is Control and child!=background: child.position.y-=trim

func _save_scroll(v: float) -> void:
	if not is_in_group("hltv_building"): _state()["scroll"]=v

func _send(key: String,payload: Dictionary={}) -> void:
	route_requested.emit(key,payload)

func _current_nav() -> String:
	if board: return "CLUBS"
	return tier if tier in ["GENERATIONS","NEWS"] else "CLUBS"

func _nav(key: String) -> void:
	if key!=_current_nav() or (key=="CLUBS" and tier=="MIXES"): _send(key)

func _navigation() -> void:
	Nav.draw_nav(self,pad,width,_current_nav(),_nav)

func _heading() -> void:
	if tier in COMMUNITY:
		var title_text:={"NEWS":"Новости","GENERATIONS":"Поколения","MIXES":"Миксы"}
		var subtitle:={"NEWS":"События про-сцены","GENERATIONS":"Дебюты и завершение карьеры","MIXES":"Временные составы"}
		K.txt(self,title_text[tier],pad,103,360,83,44,K.WHITE,true)
		K.txt(self,subtitle[tier],pad+(315 if tier=="GENERATIONS" else 231),113,520,65,21,K.MUTED)
		var back:=K.btn(self,"К рейтингу",pad+width-204,117,204,56,_send.bind("CLUBS"),K.HIGH,K.LINE,10,K.SELECTED)
		back.name="HLTVBackToTeams"
		K.icon(back,"prev",19,17,22,K.SKY)
		K.txt(back,"К рейтингу",52,0,142,56,19,K.WHITE,true)
		return
	var title:="Рейтинг клубов" if board else "Команды"
	var start:=530 if board else 310
	# Keep every tier and Mixes reachable when the new fourth tab cannot
	# fit beside the admission panel. The directory body need not move.
	var stacked:=not board and width<1740
	var small:=stacked and width<850
	var heading := K.txt(self,title,pad,92 if stacked else 103,start-7,58 if stacked else 83,40 if stacked else 53,K.WHITE,true)
	K.SiteArt.heading(heading,K.BLUE)
	var tabs_y:=149 if stacked else 116
	var x:=pad if stacked else pad+start
	var opts: Array=[["","Все тиры",135]]+TIER_NAV.slice(0,3) if board else TIER_NAV
	var current:=str(_state().get("tier","")) if board else tier
	var nominal:=0.0
	for entry in opts: nominal+=float(entry[2])+(37 if width>2300 else 0)
	var factor:=minf(1.0,(width-8-4*opts.size())/nominal) if stacked else 1.0
	K.block(self,x,tabs_y,nominal*factor+4*opts.size()+8,58,Color("#101b29"),K.LINE,11)
	x+=6
	for entry in opts:
		var k:=str(entry[0])
		var w:=(float(entry[2])+(37 if width>2300 else 0))*factor
		var active:=current==k
		var b:=K.btn(self,entry[1],x,tabs_y+6,w,46,_tier.bind(k),K.SELECTED if active else K.CLEAR,K.BLUE if active else K.CLEAR,6,K.HIGH)
		b.name="PageSection_"+k
		b.set_meta("hltv_tier_active",active)
		if k in ["T1","T2","T3"]:
			b.tooltip_text += "\n"+CYCLE_HELP
			K.txt(b,k,9 if small else 16,0,29 if small else 34,46,15 if small else (22 if width>2300 else 19),K.SKY if active else K.MUTED,true)
			K.txt(b,entry[1],35 if small else 53,0,w-(39 if small else 58),46,14 if small else (22 if width>2300 else 18),K.WHITE if active else K.MUTED,active)
		else: K.txt(b,entry[1],0,0,w,46,16 if small else (22 if width>2300 else 18),K.WHITE if active else K.MUTED,active,K.MID)
		x+=w+4
	var edge:=pad+width
	if board:
		K.icon(self,"cup",edge-415,134,25,K.GOLD)
		K.txt(self,"Очки за 112 игровых дней",edge-380,116,380,34,19,K.INK,true,K.END)
		K.txt(self,"По сохранённому архиву турниров",edge-380,148,380,24,16,K.MUTED,false,K.END)
		return
	var shift:= -22.0 if stacked else 0.0
	if tier==ALL_TEAMS or tier=="MIXES":
		var caption:="%d клубов · T1–T3"%data.teams.size() if tier==ALL_TEAMS else "Миксы · %d"%data.source.size()
		var count:=K.txt(self,caption,edge-276,116+shift,276,54,18,K.MUTED,false,K.END)
		count.name="HLTVTeamsScopeCount"
		return
	var elo:=int(data.elo)
	var gate:=int(data.tiers[tier])
	var need:=maxi(0,gate-elo)
	var accent:=K.GREEN if need==0 else K.GOLD
	x=edge-594
	if not small:
		K.icon(self,"shield" if need==0 else "lock",x,128+shift,24,accent)
		K.txt(self,"Допуск открыт" if need==0 else "До допуска: %d ELO"%need,x+36,114+shift,221,42,18,K.INK,true)
		K.txt(self,"%d / %d"%[elo,gate],x+245,114+shift,117,42,17,K.MUTED,false,K.END)
		K.block(self,x+36,161+shift,326,5,K.LINE,K.CLEAR,3)
		K.block(self,x+36,161+shift,326*clampf(float(elo)/maxi(1,gate),0,1),5,accent,K.CLEAR,3)
	var tip:="Открыть кубок "+tier
	if small: tip+="\n"+("Допуск открыт" if need==0 else "До допуска: %d ELO"%need)
	var cup:=K.btn(self,tip,edge-191,117+shift,191,56,_send.bind("CUP",{"tier":tier,"label":tier}),K.SELECTED,Color("#2b527b"),10,Color("#21496f"))
	cup.name="HLTVTierCup"
	K.icon(cup,"cup",18,15,25,K.SKY)
	K.txt(cup,"Кубок "+tier,55,0,106,56,19,K.WHITE,true)
	K.icon(cup,"open",154,18,19,K.SKY)

func _tier(k: String) -> void:
	if k=="MIXES":
		if tier!="MIXES": _send("MIXES")
		return
	if board:
		_state()["tier"]=k
		_reset_page()
	elif k!=tier:
		_send(k)
		return
	_queue_layout()

func _reset_page() -> void:
	_state()["page"]=0
	_state()["scroll"]=0

func _cards() -> bool:
	return not board and not bool(_state().get("compact",true))

func _filters() -> void:
	var sw:=leftw-320-(114 if not board else 0)
	var search:=LineEdit.new()
	search.name="HLTVSceneSearch"
	search.placeholder_text="Команда или тег" if board else "Команда или игрок"
	search.clear_button_enabled=true
	search.text=str(_state().get("query",""))
	search.add_theme_font_override("font",K.REG)
	search.add_theme_font_size_override("font_size",21)
	search.add_theme_color_override("font_color",K.WHITE)
	search.add_theme_color_override("font_placeholder_color",K.MUTED)
	for kind in ["normal","focus"]:
		var shape:=K.skin(K.DARK,K.SKY if kind=="focus" else K.LINE,9)
		shape.content_margin_left=50
		shape.content_margin_right=13
		search.add_theme_stylebox_override(kind,shape)
	left.add_child(search)
	K.place(search,24,20,sw,54)
	K.icon(search,"search",17,16,22,K.MUTED)
	search.text_changed.connect(_query)
	search.text_submitted.connect(func(_value):
		debounce.stop()
		_refresh())
	var x:=24+sw+13
	var box:=K.block(left,x,20,258,54,K.HIGH,K.LINE,9)
	K.icon(box,"sort",15,15,23,K.MUTED)
	sort_widget=OptionButton.new()
	sort_widget.name="HLTVSceneSort"
	_fill_sort()
	sort_widget.fit_to_longest_item=false
	sort_widget.add_theme_font_override("font",K.REG)
	sort_widget.add_theme_font_size_override("font_size",21)
	sort_widget.add_theme_color_override("font_color",K.INK)
	for kind in ["normal","focus","hover","pressed"]:
		var shape:=K.skin(K.CLEAR,K.SKY if kind=="focus" else K.CLEAR,7)
		shape.content_margin_left=51
		shape.content_margin_right=16
		sort_widget.add_theme_stylebox_override(kind,shape)
	box.add_child(sort_widget)
	K.place(sort_widget,0,0,258,54)
	sort_widget.select(_sort_index())
	sort_widget.item_selected.connect(_sort)
	sort_widget.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	if board: return
	x+=271
	K.block(left,x,20,102,54,K.DARK,K.LINE,9).name="HLTVDensity"
	for i in 2:
		var on:=_cards()==(i==1)
		var b:=K.btn(left,"Карточки · по 6" if i else "Список · по 20",x+4+i*48,24,46,46,_density.bind(i==1),K.SELECTED if on else K.CLEAR)
		K.icon(b,"grid" if i else "list",11,11,24,K.SKY if on else K.MUTED)

func _density(v: bool) -> void:
	_state()["compact"]=not v
	_reset_page()
	_queue_layout()

func _query(value: String) -> void:
	_state()["query"]=value
	_reset_page()
	debounce.start()

func _fill_sort() -> void:
	var tips:={"rank":RANK_HELP,"power":Strength.POWER_HELP,"ovr":Strength.OVR_HELP,"points":POINTS_HELP}
	for spec in SORT:
		sort_widget.add_item(spec[1])
		if tips.has(spec[0]):
			sort_widget.get_popup().set_item_tooltip(sort_widget.item_count-1,tips[spec[0]])

func _sort(index: int) -> void:
	_state()["sort"]=str(SORT[index][0])
	_reset_page()
	_queue_layout()

func _table_header() -> void:
	var cols:=_cols()
	K.block(left,1,86,leftw-2,49,K.HIGH)
	if _cards():
		K.txt(left,"Составы клубов   ·   # место в мире   ·   ELO   /   K/D   /   RTG",30,86,leftw-60,48,17,K.MUTED,true)
	else:
		var labels:Array=["В мире","Команда","Очки","OVR","Ср. ELO"] if not board else ["В мире","Клуб","Тир","Очки","OVR","В / Серии","Трофеи"]
		var keys:Array=METRICS if not board else ["rank","name","","points","ovr","wins","titles"]
		var selected_key:=str(SORT[_sort_index()][0])
		if selected_key=="power":
			keys=keys.duplicate()
			keys[4 if board else 3]="power"
			labels[4 if board else 3]="Сила"
		for i in labels.size():
			var x:=float(cols[i])
			var title:=str(labels[i])
			var k:=str(keys[i])
			var tip:=str({"elo":"Среднее ELO пяти игроков с действующим рейтингом FACEIT","ovr":Strength.OVR_HELP,"power":Strength.POWER_HELP,"rank":RANK_HELP,"points":POINTS_HELP,"wins":"Победы / сыгранные серии"}.get(k,title))
			var w:=88 if not board else 94
			var bx:=x-w/2 if i!=1 else x+26
			if not k.is_empty():
				for j in SORT.size():
					if SORT[j][0]==k: K.hit(left,tip,bx,89,w,44,_sort.bind(j))
			K.txt(left,title,bx,89,w,44,18,K.SKY if k==selected_key else K.MUTED,true,K.START if i==1 else K.MID)
	K.block(left,0,LEFT_TOP-1,leftw,1,K.LINE)

func _cols() -> Array:
	if board and leftw<1290: return [66,136,leftw-604,leftw-488,leftw-363,leftw-252,leftw-123]
	if board: return [66,136,leftw-720,leftw-612,leftw-504,leftw-383,leftw-175]
	return [55,125,leftw*0.61,leftw*0.743,leftw*0.868]

func _value(a: Dictionary,k: String) -> int:
	if k=="elo":
		if a.lineup.size()!=5: return -1
		var total:=0
		for p in a.lineup:
			if int(p.get("elo",-1))<100: return -1
			total+=int(p.elo)
		return roundi(total/5.0)
	if k=="rank" and (a.get(k)==null or int(a[k])<1): return 99999
	if a.get(k)==null: return -1
	if k in ["ovr","power"]: return roundi(float(a[k])*10.0)
	return int(a[k])

func _comes_first(a: Dictionary,b: Dictionary) -> bool:
	if _sort_key=="name" and a.name!=b.name: return str(a.name).naturalnocasecmp_to(str(b.name))<0
	if _sort_key!="name" and _sort_key!="rank":
		var av:=_value(a,_sort_key)
		var bv:=_value(b,_sort_key)
		if av!=bv: return av>bv
	var ar:=_value(a,"rank")
	var br:=_value(b,"rank")
	if ar!=br: return ar<br
	if a.name==b.name: return str(a.tag)<str(b.tag)
	return str(a.name)<str(b.name)

func _refresh(reset: bool=true) -> void:
	_stop_batch()
	var state:=_state()
	var prior:=float(state.get("scroll",0.0)) if not reset else 0.0
	var query:=str(state.get("query","")).to_lower().strip_edges()
	var tag:=str(state.get("tier","")) if board else tier
	var pool:Array=[]
	_sort_key=str(SORT[_sort_index()][0])
	for club in data.teams:
		if not tag.is_empty() and tag!=ALL_TEAMS and club.tier!=tag: continue
		if not query.is_empty() and not (str(club.name).to_lower().contains(query) or str(club.tag).to_lower().contains(query)):
			if data.has("roster"):data.roster.call(club)
			if not club.lineup.any(func(player: Dictionary): return str(player.name).to_lower().contains(query)): continue
		if _sort_key=="elo" and data.has("roster"):data.roster.call(club)
		pool.append(club)
	pool.sort_custom(_comes_first)
	_filtered_count=pool.size()
	var per:=Rules.CARD_PAGE if _cards() else (Rules.RANK_PAGE if board else Rules.PER_PAGE)
	var pages:=maxi(1,ceili(float(pool.size())/per))
	var page:=clampi(int(state.get("page",0)),0,pages-1)
	state["page"]=page
	var first:=page*per
	rows=pool.slice(first,mini(first+per,pool.size()))
	K.wipe(body)
	row_widgets.clear()
	_pager(first,per,pages)
	if rows.is_empty():
		body.custom_minimum_size.y=0
		K.txt(K.block(body,0,0,leftw-30,180,K.CLEAR),"Команды не найдены",18,18,leftw-66,100,21,K.MUTED,true,K.MID)
		_choose({})
		return
	var pick:=str(state.get("selected",""))
	var current:Dictionary=rows[0]
	for club in rows:
		if club.tag==pick:
			current=club
			break
	_choose(current)
	cursor=0
	requested_scroll=int(prior)
	row_height=_row_extent()
	var unit:=floorf((height-LEFT_TOP-FOOT-22)/3.0)+11 if _cards() else row_height
	body.custom_minimum_size.y=rows.size()*unit-(11 if _cards() else 0)
	add_to_group("hltv_building")
	batch=Timer.new()
	batch.name="HLTVRowBudget"
	batch.one_shot=true
	batch.wait_time=0.001
	add_child(batch)
	batch.timeout.connect(_append_rows)
	_append_rows()
	list.set_deferred("scroll_vertical",requested_scroll)

func _row_extent() -> float:
	return floorf((height-LEFT_TOP-FOOT)/(10.0 if height>=825 else 9.0))

func _stop_batch() -> void:
	if is_in_group("hltv_building"): remove_from_group("hltv_building")
	if is_instance_valid(batch):
		batch.stop()
		batch.queue_free()
		batch=null

func _append_rows() -> void:
	if not is_inside_tree() or not is_instance_valid(batch): return
	var start:=Time.get_ticks_usec()
	var begin:=cursor
	while cursor<rows.size():
		var team: Dictionary=rows[cursor]
		data.prepare.call(team,_cards())
		if _cards(): _card(team)
		else: _row(team,row_height)
		_paint(team.tag)
		cursor+=1
		if cursor-begin>=Rules.ROW_BATCH_LIMIT or Time.get_ticks_usec()-start>=Rules.ROW_BUDGET_USEC: break
	if cursor==rows.size(): _stop_batch()
	else: batch.start()

func _paint(tag: String) -> void:
	var active:bool=tag==_state().get("selected","")
	var widget: Dictionary=row_widgets[tag]
	var b:Button=widget.btn
	b.add_theme_stylebox_override("normal",K.skin(K.SELECTED if active else K.CLEAR,K.CLEAR,0))
	b.add_theme_stylebox_override("hover",K.skin(Color("#1e4469") if active else K.HIGH,K.CLEAR,10))
	widget.mark.visible=active
	widget.chev.modulate=K.SKY if active else K.DIM
	var medal:Color=widget.get("medal",K.MUTED)
	widget.rank.add_theme_color_override("font_color",medal if medal!=K.MUTED else (K.SKY if active else K.MUTED))

func _choose(selected: Dictionary) -> void:
	var old:=str(_state().get("selected",""))
	var tag:=str(selected.get("tag",""))
	if not tag.is_empty(): _state()["selected"]=tag
	if row_widgets.has(old): _paint(old)
	if row_widgets.has(tag): _paint(tag)
	data.prepare.call(selected,true)
	if not tag.is_empty(): selected.meetings=data.meetings.call(tag)
	K.wipe(right)
	_draw_detail(selected)
	if not row_widgets.is_empty() and tag!=old and data.motion: Motion.reveal(right,0.11,0.88)

func _draw_detail(selected: Dictionary) -> void:
	Detail.draw(right,selected,rightw,height,_send,board,data.hint)

func _club_caption(club: Dictionary) -> String:
	var old := str(club.get("previous_tier",""))
	if old.is_empty() or old==club.tier: return str(club.name)
	return ("↑ " if str(club.tier)<old else "↓ ")+str(club.name)

func _base_row(club: Dictionary,h: float) -> Button:
	var tag:=str(club.tag)
	var b:=K.btn(body,"Показать состав: "+str(club.name),0,0,leftw-30,h,_choose.bind(club))
	b.name="HLTVSceneTeam_"+tag
	if club.own: b.tooltip_text="Ваш клуб: "+str(club.name)
	b.tooltip_text+="\n"+Strength.hint(club)
	if club.has("cycle_cups"):
		b.tooltip_text += "\nТекущий цикл: кубки %d/3 · %d очк."%[club.cycle_cups,club.cycle_points]
		if not str(club.previous_tier).is_empty():
			b.tooltip_text += "\nПоследний переход: %s → %s"%[club.previous_tier,club.tier]
	b.accessibility_name=b.tooltip_text
	b.custom_minimum_size.y=h
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return b

func _row(club: Dictionary,h: float) -> void:
	var b:=_base_row(club,h)
	var cols:=_cols()
	var w:=leftw-30
	var at:=func(i: int) -> float: return float(cols[i])-8
	var score:=K.number(club,"rank")
	var mark:=K.block(b,0,0,5,h,K.BLUE)
	var medal:=K.MUTED
	if board and score in ["1","2","3"]:
		medal=[K.GOLD,Color("#cfd8e9"),Color("#e79a68")][int(score)-1]
		K.block(b,at.call(0)-30,(h-40)*0.5,60,40,Color(medal,0.12),Color(medal,0.32),8)
	var pos:=K.txt(b,"#"+score if score!="—" else "—",at.call(0)-42,0,84,h,21,medal,true,K.MID)
	K.pic(b,K.crest(club.tag,club.logo),at.call(1)-36,(h-45)*0.5,45,45)
	var n:=K.txt(b,_club_caption(club),at.call(1)+26,0,at.call(2)-at.call(1)-85,h,25,K.GREEN if club.own else K.WHITE,true)
	if club.own:
		K.block(b,14,h*0.5-4,8,8,K.GREEN,K.CLEAR,4)
	if str(club.name).length()>16: n.add_theme_font_size_override("font_size",19)
	if board:
		var tint:=MapMeta.tint(club)
		var badge:=K.block(b,at.call(2)-27,(h-34)*0.5,54,34,Color(tint,0.10),K.CLEAR,7)
		K.txt(badge,MapMeta.tier(club),0,0,54,34,17,tint,true,K.MID)
		var mid:float=at.call(3)
		K.txt(b,K.number(club,"points"),mid-58,0,116,h-11,23,K.WHITE,true,K.MID)
		if high_score>0 and club.has("points"):
			K.block(b,mid-49,h*0.5+14,98,5,K.LINE,K.CLEAR,2)
			var progress:=clampf(float(club.points)/high_score,0,1)
			if progress>0: K.block(b,mid-49,h*0.5+14,maxf(3.0,98*progress),5,K.SKY,K.CLEAR,2)
		K.txt(b,Strength.value(club,"power" if _sort_key=="power" else "ovr"),at.call(4)-43,0,86,h,19,K.INK,false,K.MID)
		var played:=K.number(club,"wins")+" / "+K.number(club,"series") if club.has("wins") else "—"
		K.txt(b,played,at.call(5)-69,0,138,h,19,K.INK,false,K.MID)
		var trophies:=int(club.get("titles",-1))
		var counts:Dictionary=club.get("trophy_counts",{})
		var caption:="Трофеи: "+str(club.name)+" · "+K.number(club,"titles")
		var focus:="HLTVRankingTrophies_"+str(club.tag)
		var compact:=leftw<1290
		var extent:=124 if compact else 260
		var trophy:=K.btn(b,caption+"\n"+Titles.caption_count(counts,trophies)+"\nОткрыть список турниров",at.call(6)-extent/2.0,(h-56)*0.5,extent,56,
			_send.bind("TITLES",{"tag":club.tag,"count":trophies,"focus":focus}),Color("#132435"),K.LINE,6,K.SELECTED)
		trophy.name=focus
		trophy.accessibility_name=trophy.tooltip_text
		trophy.set_meta("trophy_counts",counts)
		K.icon(trophy,"cup",12 if compact else 69,19 if compact else 6,19,K.MUTED if trophies>0 else K.DIM)
		var unknown:=int(counts.get("?",0))+maxi(0,trophies-int(counts.get("archive",0)))
		var total:=K.number(club,"titles")+("  ·  ?%d"%unknown if unknown>0 else "")
		K.txt(trophy,K.number(club,"titles") if compact else total,31 if compact else 91,0,62 if compact else 100,56 if compact else 28,19,K.INK,true,K.MID)
		K.icon(trophy,"chev",97 if compact else 193,21 if compact else 7,14,K.SKY)
		if not compact: Titles.tier_counts(trophy,counts,8,27,246,27,19)
	else:
		K.txt(b,K.number(club,"points"),at.call(2)-50,0,100,h,25,K.WHITE,true,K.MID)
		var mid:float=at.call(3)
		K.txt(b,Strength.value(club,"power" if _sort_key=="power" else "ovr"),mid-45,0,90,h,22,K.INK,false,K.MID)
		var avg:=_value(club,"elo")
		K.txt(b,K.grouped(avg) if avg>=0 else "—",at.call(4)-65,0,130,h,23,K.INK,false,K.MID)
	var chevron:=K.icon(b,"chev",w-21,h*0.5-10,20,K.DIM)
	K.block(b,0,h-1,w,1,K.LINE)
	row_widgets[club.tag]={"btn":b,"rank":pos,"mark":mark,"chev":chevron,"medal":medal}

func _card(club: Dictionary) -> void:
	var b:=_base_row(club,floorf((height-LEFT_TOP-FOOT-22)/3.0))
	var w:=leftw-30
	var spare:=maxf(0,b.custom_minimum_size.y-184)
	var offset:=floorf(spare*0.19)
	var mark:=K.block(b,0,10,5,b.custom_minimum_size.y-20,K.BLUE,K.CLEAR,3)
	var score:=K.number(club,"rank")
	var rank:=K.txt(b,"#"+score if score!="—" else "—",14,4,66,54,22,K.SKY,true,K.MID)
	K.pic(b,K.crest(club.tag,club.logo),84,8,42,42)
	K.txt(b,_club_caption(club),144,3,w-458,54,20,K.WHITE,true)
	K.txt(b,K.number(club,"points")+" очк.",w-310,2,250,25,16,K.MUTED,false,K.END)
	K.txt(b,"OVR %s   ·   Сила %s"%[Strength.value(club,"ovr"),Strength.value(club,"power")],w-310,26,250,26,18,K.INK,false,K.END)
	var chev:=K.icon(b,"chev",w-43,19,20,K.DIM)
	var span:=(w-32)/5
	for i in mini(5,club.lineup.size()):
		var p:Dictionary=club.lineup[i]
		var x:=16+span*i
		K.block(b,x,56,span-6,89+spare-2*offset,K.DARK,K.CLEAR,10)
		K.txt(b,p.name,x+8,56+offset,span-22,27,16,K.INK,true,K.MID)
		if p.get("photo")!=null: K.pic(b,p.photo,x+14,84+offset,30,30)
		K.txt(b,K.grouped(int(p.elo)) if p.elo>=100 else "—",x+48,83+offset,span-58,32,19,K.MUTED,false,K.MID)
		var kd:=Detail.metric(p,"kd")
		var rtg:=Detail.metric(p,"rating")
		var metrics:="K/D %s\nRTG %s"%[kd,rtg] if spare>95 else "%s · %s"%[kd,rtg]
		K.txt(b,metrics,x+4,114+offset,span-14,56 if spare>95 else 30,19,K.WHITE,true,K.MID)
		var payload:={"id":p.id}
		K.hit(b,"Профиль: "+str(p.name),x,56,span-8,27+offset,_send.bind("PROFILE",payload))
		if p.elo>=100: K.hit(b,K.role(int(p.elo)),x+46,83+offset,span-54,31,_send.bind("FACEIT",payload))
		K.hit(b,"Официальная статистика · %s\nK/D %s · RTG %s"%[p.name,kd,rtg],x,114+offset,span-8,31+offset,_send.bind("METRICS",payload))
	if club.lineup.is_empty(): K.txt(b,"Состав пока не опубликован",25,64,w-50,76,19,K.MUTED)
	K.place(preload("res://scripts/club_staff_ui.gd").bar(b,str(club.tag),true),16,150+spare-2*offset,w-38,29+offset)
	K.block(b,16,b.custom_minimum_size.y-1,w-32,1,K.LINE)
	row_widgets[club.tag]={"btn":b,"rank":rank,"mark":mark,"chev":chev}

func _pager(first: int,per: int,pages: int) -> void:
	K.wipe(foot)
	K.block(foot,0,0,leftw,1,K.LINE)
	var page:=int(_state().page)
	var scope:=str(_state().get("tier","")) if board else tier
	var label:="Все команды" if scope==ALL_TEAMS else ("Все тиры" if scope.is_empty() else scope)
	var range_text:="%s   ·   Клубы %d–%d из %d"%[label,first+1 if _filtered_count else 0,first+rows.size(),_filtered_count]
	if scope==ALL_TEAMS: range_text="%s · %d–%d из %d"%[label,first+1 if _filtered_count else 0,first+rows.size(),_filtered_count]
	var count:=K.txt(foot,range_text,30,1,285,FOOT,17,K.INK,true)
	count.name="HLTVSceneCount"
	var note:="По %d на странице"%per
	if not scope.is_empty() or _filtered_count<data.teams.size():
		note="Места по всем тирам"
	if data.has("cycle"):
		note="Цикл тиров %d/%d"%[data.cycle,data.cycle_length]
	var info := K.txt(foot,note,315,1,leftw-515,FOOT,17,K.MUTED)
	info.mouse_filter = Control.MOUSE_FILTER_PASS
	info.tooltip_text = RANK_HELP
	if pages==1 and not board:
		var ranking:=K.hit(foot,"Весь рейтинг",leftw-185,6,171,FOOT-12,_send.bind("CLUBS"))
		K.txt(ranking,"Весь рейтинг",0,0,136,FOOT-12,18,K.SKY,true,K.MID)
		K.icon(ranking,"arrow",142,15,20,K.SKY)
		return
	K.txt(foot,"%d / %d"%[page+1,pages],leftw-190,0,80,FOOT,17,K.INK,false,K.MID)
	for i in 2:
		var disabled:=page==0 if i==0 else page+1>=pages
		var b:=K.btn(foot,"Назад" if i==0 else "Далее",leftw-110+i*46,11,39,39,_turn.bind(-1 if i==0 else 1),K.DARK,K.LINE)
		b.name="HLTVScenePrevious" if i==0 else "HLTVSceneNext"
		b.disabled=disabled
		K.icon(b,"prev" if i==0 else "chev",10,10,19,K.DIM if disabled else K.WHITE)

func _turn(step: int) -> void:
	_state()["page"]=int(_state().page)+step
	_refresh()

