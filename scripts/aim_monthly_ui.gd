extends RefCounted
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
const MonthBoard = preload("res://scripts/aim_hub_ui/month_board.gd")
const Role = preload("res://scripts/role_choice.gd")
const Age = preload("res://scripts/player_age_ui.gd")
const Monthly = preload("res://scripts/aim_monthly.gd")
const Dates = preload("res://scripts/career_dates.gd")
const Assets = preload("res://scripts/visual_assets.gd")
const Workspace = preload("res://scripts/interface_ui.gd")
const Badge = preload("res://scripts/aim_rank_badge.gd")
const ORANGE := Color("#ff993d")
const GOLD := Color("#ffd177")
const SILVER := Color("#c7d9f0")
const BRONZE := Color("#eca379")
const WHITE := Color("#f2f6fc")
const MUTED := Color("#9cafc6")
const SKY := Color("#79c8ff")
const EDGE := Color("#273a50")
const DARK := Color("#141f2f")
const ALT := Color("#19283b")
const INPUT := Color("#101a28")
const ACTIVE := Color("#33261f")
const GREEN := Color("#4cdba9")
const SORT_IDS := ["elo","played","wins","losses","winrate","prize","rank"]
const SORT_LABELS := ["Elo месяца","Дуэли","Победы","Поражения","Винрейт","Приз","Место"]

static func _ink(rank: int) -> Color:
	return [GOLD,SILVER,BRONZE][rank-1] if rank in [1,2,3] else (ORANGE if rank in [4,5] else MUTED)

static func _navigate(ui,key: String,value: int) -> void:
	ui.set_meta(key,value)
	ui._show_page("AIM")

static func _art(parent: Control, height: int, tight: bool = false) -> void:
	var texture: Texture2D = load("res://assets/aim/monthly_trophy.svg")
	if tight:
		var crop := AtlasTexture.new()
		crop.atlas = texture
		crop.region = Rect2(226,12,268,252)
		texture = crop
	var art := Assets.view(texture,Vector2(0,height))
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)

static func _views(ui,parent:Control,skin:Script,selected:int,end:bool=false)->void:
	var nav:=HFlowContainer.new()
	nav.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	nav.alignment=FlowContainer.ALIGNMENT_END if end else FlowContainer.ALIGNMENT_BEGIN
	nav.add_theme_constant_override("h_separation",4)
	nav.add_theme_constant_override("v_separation",4)
	parent.add_child(nav)
	var captions:=["Текущий месяц","Призы и правила","Архив"]
	for i in captions.size():
		var btn:Button=skin.action(nav,captions[i],_navigate.bind(ui,"aim_monthly_view",i),false,i==selected,32)
		btn.name="AimMonthlyView%d"%i
		btn.size_flags_horizontal=Control.SIZE_SHRINK_END
		Workspace.fit_flow_button(btn)

static func build(ui,page:Control)->void:
	var skin:Script=load("res://scripts/aim_hub_ui.gd")
	var s:=Monthly.state(ui.career)
	var active:Dictionary=s.active
	var mode:=clampi(int(ui.get_meta("aim_monthly_view",0)),0,2)
	if mode==0:
		_current(ui,page,skin,active,s)
		return
	var design:=MonthBoard.new()
	var top:=design.frame(page,16,8)
	var line:BoxContainer=skin.row(top,10) if Workspace.workspace_size(ui).x>=820 else skin.column(top,5)
	design.title(line,"Призы и правила" if mode==1 else "Архив ладдера",23)
	_views(ui,line,skin,mode,true)
	if mode==1:_rules(ui,page,skin,active,s)
	else:_archive(ui,page,skin,s)

static func _current(ui,page:Control,skin:Script,active:Dictionary,s:Dictionary)->void:
	var design:=MonthBoard.new()
	var ranks:=Monthly.standings(active)
	var room:=Workspace.workspace_size(ui)
	var rail:=MonthBoard.rail_width(room)
	var layout:BoxContainer=skin.row(page,16) if rail>0 else skin.column(page,10)
	var table:=design.frame(layout)
	table.name="AimMonthlyTable"
	var header:=design.band(table,DARK,18,10)
	var lead:BoxContainer=skin.row(header,12) if room.x>=820 else skin.column(header,5)
	design.title(lead,"Месячный рейтинг",24)
	design.title(lead,Dates.month_title(int(active.start),ui.ui_language),16,MUTED,false).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	design.title(lead,"В рейтинге:  %d"%ranks.size(),16,MUTED,true)
	var side:VBoxContainer=skin.column(layout,14)
	side.name="AimMonthlySide"
	if rail:
		side.custom_minimum_size.x=rail
		side.size_flags_horizontal=Control.SIZE_FILL
	var model:=_table_model(ui,ranks,"aim_monthly_page",false,{})
	# The rank action receives an ID, not an ordinal in an arbitrary sort.
	design.my_place(ui,side if rail else table,model,rail>0,func(id:String):_jump(ui,model,id))
	_table(ui,table,skin,ranks,"aim_monthly_page",false,int(active.start),{},skin.ladder_context(ui.career),model,room.x-rail-48)
	design.benchmarks(ui,side,ranks,active,s,model,func(id:String):_jump(ui,model,id),_navigate.bind(ui,"aim_monthly_view",2))
	if int(active.get("tracked_from",active.start))>int(active.start):
		side.add_child(skin.label("В этом сохранении учёт начался с игрового дня %d. Более ранние дуэли не восстанавливаются."%int(active.tracked_from),14,MUTED,true))

static func _prize_panel(ui,parent: Control,skin: Script,days: int,total: int,ranks: Array,context: Dictionary) -> void:
	parent.add_theme_constant_override("separation",8)
	var body: HBoxContainer=skin.row(parent,14)
	var lead: VBoxContainer=skin.column(body,1)
	lead.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	lead.add_child(skin.strong_label("$%d"%Monthly.FUND,44,GOLD))
	lead.add_child(skin.label("Призы для пяти лидеров",16,MUTED,true))
	var art: VBoxContainer=skin.column(body,0)
	_art(art,98,true)
	for i in range(Monthly.PRIZES.size()):
		var color:=_ink(i+1)
		var r: HBoxContainer=skin.row(parent,10)
		r.custom_minimum_size.y=37
		r.add_child(Badge.create(i+1,false,31))
		var player: HBoxContainer=skin.row(r,6)
		player.custom_minimum_size.x=126
		player.size_flags_stretch_ratio=1.6
		if i<ranks.size():
			var leader: Dictionary=ranks[i]
			var title: Button=skin.ladder_identity(ui,player,str(leader["id"]),str(leader["name"]),16,ORANGE if str(leader["id"])=="you" else WHITE,context,"",24.0)
			title.tooltip_text+="\n%d-е место"%(i+1)
		else:
			var empty: Label=skin.label("Свободно",15,MUTED)
			empty.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			empty.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			player.add_child(empty)
		var bar: ProgressBar=skin.meter(r,float(Monthly.PRIZES[i]),float(Monthly.PRIZES.max()),7)
		bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("background",skin._flat(EDGE,4))
		bar.add_theme_stylebox_override("fill",skin._flat(Color(color,0.83),4))
		bar.tooltip_text="%.1f%% призового фонда"%(100.0*float(Monthly.PRIZES[i])/float(maxi(1,Monthly.FUND)))
		var value: Label=skin.fixed_label("$%d"%Monthly.PRIZES[i],18,color,68)
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		value.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		r.add_child(value)
	skin.line(parent,"Осталось дней","%d / %d"%[days,total],ORANGE)
	var time_bar: ProgressBar=skin.meter(parent,float(days),float(total),6)
	time_bar.add_theme_stylebox_override("fill",skin._flat(ORANGE,4))
	time_bar.add_theme_stylebox_override("background",skin._flat(EDGE,4))
	time_bar.mouse_filter=Control.MOUSE_FILTER_STOP
	time_bar.tooltip_text="Прошло календарных дней: %d"%maxi(0,total-days)

static func _personal(_ui,parent: Control,skin: Script,ranks: Array,own: int,earned: int) -> void:
	var data: Dictionary=ranks[own-1] if own>0 else {"elo":0,"played":0,"wins":0}
	parent.add_theme_constant_override("separation",10)
	var stats: HBoxContainer=skin.row(parent,8)
	for spec in [["Место","#%d"%own if own>0 else "—",ORANGE],["Elo месяца",str(int(data["elo"])),WHITE],["Дуэли",str(int(data["played"])),WHITE]]:
		skin.metric(stats,spec[0],spec[1],spec[2])
	if int(data["played"])>0:
		skin.line(parent,"Винрейт   ·   Победы / поражения","%s   ·   %d / %d"%[skin.winrate(int(data["wins"]),int(data["played"])),int(data["wins"]),int(data["played"])-int(data["wins"])])
	skin.result_ribbon(parent,int(data["wins"]),maxi(0,int(data["played"])-int(data["wins"])),6)
	skin.line(parent,"Приз за текущее место","$%d"%Monthly.prize(own),GOLD)
	skin.line(parent,"Заработано за карьеру","$%d"%earned,WHITE)
	if own==0:
		parent.add_child(skin.label("Сыграй рейтинговую дуэль, чтобы получить место.",15,MUTED,true))
	elif own>5 and ranks.size()>=5:
		skin.line(parent,"Разница с 5-м местом","%d Elo"%maxi(0,int(ranks[4]["elo"])-int(data["elo"])),ORANGE)

# Count actual logical row space, including the controls and pinned personal row.
static func visible_rows(ui,closed:bool)->int:
	var room:=Workspace.workspace_size(ui)
	var reserve:=555.0 if closed else 394.0
	if MonthBoard.rail_width(room)==0:reserve+=105.0
	return clampi(floori((room.y-reserve)/float(MonthBoard.height_for(room)+1))-1,3,7 if closed else 10)

static func _stat_value(data: Dictionary,key: String) -> Variant:
	var value: Variant=data.get(key)
	if not (value is int or value is float) or not is_finite(float(value)): return null
	if value<0 or value>2147483647 or float(value)!=floorf(float(value)): return null
	return int(value)

static func _stat_text(value: Variant) -> String:
	return "—" if value==null else str(int(value))

static func _win_fraction(data: Dictionary) -> Array:
	var played: Variant=_stat_value(data,"played")
	var wins: Variant=_stat_value(data,"wins")
	if played==null or wins==null or played<=0 or wins>played: return []
	return [wins,played]

# Display the awarded amount from this archive, not today's prize schedule.
# The historical fallback is retained only for old snapshots without awards.
static func _display_prize(entry: Dictionary,rank: int,closed: bool,archive: Dictionary) -> Variant:
	if not closed: return Monthly.prize(rank)
	var awards: Variant=archive.get("awards")
	if awards is Dictionary:
		var id:=str(entry.get("id",""))
		if awards.has(id): return _stat_value(awards,id)
		return 0 if rank>Monthly.PRIZES.size() else null
	var archived_rows: Variant=archive.get("rows")
	if archive.has("awards") or not archived_rows is Array or rank>archived_rows.size(): return null
	return Monthly.archived_prize(archive,rank)

# Attach immutable official rank/prize before applying a display-only sort.
static func _sorted_rows(source: Array,key: String,descending: bool,closed: bool,archive: Dictionary) -> Array:
	var result: Array=[]
	for i in range(source.size()):
		if not source[i] is Dictionary or str(source[i].get("id","")).is_empty(): continue
		var entry: Dictionary=source[i].duplicate()
		entry["_monthly_rank"]=i+1
		entry["_monthly_prize"]=_display_prize(entry,i+1,closed,archive)
		result.append(entry)
	if key=="rank" and not descending: return result
	var metric_key := "_monthly_rank" if key=="rank" else ("_monthly_prize" if key=="prize" else key)
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if key=="winrate":
			var aa:=_win_fraction(a)
			var bb:=_win_fraction(b)
			if aa.is_empty()!=bb.is_empty(): return not aa.is_empty()
			if not aa.is_empty():
				var left: int=aa[0]*bb[1]
				var right: int=bb[0]*aa[1]
				if left!=right: return left>right if descending else left<right
		else:
			var av: Variant=_stat_value(a,metric_key)
			var bv: Variant=_stat_value(b,metric_key)
			if (av==null)!=(bv==null): return av!=null
			if av!=bv: return av>bv if descending else av<bv
		return int(a["_monthly_rank"])<int(b["_monthly_rank"]))
	return result

static func _display_index(rows: Array,id: String) -> int:
	for i in range(rows.size()):
		if str(rows[i].get("id",""))==id: return i
	return -1

static func _apply_sort(ui,page_key: String,sort_key: String,descending: bool,focus_name: String) -> void:
	var scroll: ScrollContainer=ui.page_scroll
	var x := scroll.scroll_horizontal if is_instance_valid(scroll) else 0
	var y := scroll.scroll_vertical if is_instance_valid(scroll) else 0
	ui.set_meta("aim_monthly_sort",sort_key)
	ui.set_meta("aim_monthly_sort_desc",descending)
	ui.set_meta(page_key,0)
	ui._show_page("AIM")
	# Preserve the current board's scroll and restore keyboard focus after
	# rebuilding the headers and pager for the new display order.
	var target := ui.page_container.find_child(focus_name,true,false) as Control
	if is_instance_valid(target): target.grab_focus.call_deferred()
	if is_instance_valid(scroll):
		scroll.set_deferred("scroll_horizontal",x)
		scroll.set_deferred("scroll_vertical",y)

static func _table_model(ui,ranks:Array,key:String,closed:bool,archive:Dictionary)->Dictionary:
	var order:=str(ui.get_meta("aim_monthly_sort","elo"))
	if not SORT_IDS.has(order):order="elo"
	var descending:=bool(ui.get_meta("aim_monthly_sort_desc",true))
	var all_rows:=_sorted_rows(ranks,order,descending,closed,archive)
	var query:=str(ui.get_meta(key+"_query","")).strip_edges()
	var display:=all_rows
	if not query.is_empty():
		display=all_rows.filter(func(entry:Dictionary)->bool:return str(entry.get("name","")).containsn(query))
	var per:=visible_rows(ui,closed)
	var pages:=maxi(1,ceili(float(display.size())/per))
	var page:=clampi(int(ui.get_meta(key,0)),0,pages-1)
	ui.set_meta(key,page)
	var own_at:=_display_index(all_rows,"you")
	return {"order":order,"desc":descending,"all":all_rows,"rows":display,"query":query,"key":key,"per":per,"pages":pages,"page":page,
		"first":page*per,"last":mini(display.size(),(page+1)*per),"total":all_rows.size(),"own_index":_display_index(display,"you"),
		"own":all_rows[own_at] if own_at>=0 else {}}

static func _jump(ui,m:Dictionary,id:String)->void:
	if id.is_empty():return
	var index:=_display_index(m.rows,id)
	if index<0:
		index=_display_index(m.all,id)
		if index<0:return
		ui.set_meta(str(m.key)+"_query","")
	_navigate(ui,str(m.key),floori(float(index)/int(m.per)))

static func _search(ui,key:String,raw:String)->void:
	if not is_instance_valid(ui) or ui.active_page!="AIM" or ui.aim_tab!="MONTHLY":return
	var current_view:=int(ui.get_meta("aim_monthly_view",0))
	if (key=="aim_monthly_page" and current_view!=0) or (key=="aim_monthly_archive_page" and current_view!=2):return
	var query:=raw.strip_edges()
	if query==str(ui.get_meta(key+"_query","")):return
	ui.set_meta(key+"_query",query)
	_navigate(ui,key,0)
	var field:=ui.page_container.find_child("AimMonthlySearch",true,false) as LineEdit
	if is_instance_valid(field):
		field.grab_focus.call_deferred()
		field.set_deferred("caret_column",query.length())

static func _sort_header(skin:Script,parent:Control,title:String,metric:String,w:float,active:bool,descending:bool,apply:Callable)->void:
	var node_name:="AimMonthlyColumnSort_"+metric
	var next_descending:=not descending if active else metric!="rank"
	var caption:=title+(" ↓" if descending else " ↑") if active else title
	var b:Button=skin.action(parent,caption,apply.bind(metric,next_descending,node_name),false,false,36)
	b.name=node_name
	b.custom_minimum_size.x=w
	b.size_flags_horizontal=Control.SIZE_FILL
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_color_override("font_color",ORANGE if active else MUTED)
	b.add_theme_stylebox_override("normal",skin._flat(Color.TRANSPARENT,0,0,0))
	b.add_theme_stylebox_override("hover",skin._flat(DARK,2,0,0))
	b.add_theme_stylebox_override("pressed",skin._flat(ACTIVE,2,0,0))
	b.add_theme_stylebox_override("hover_pressed",skin._flat(ACTIVE,2,0,0))
	var current:=" · сейчас по убыванию" if descending else " · сейчас по возрастанию"
	b.accessibility_name="Сортировать: "+str(SORT_LABELS[SORT_IDS.find(metric)])+(current if active else "")
	b.tooltip_text=b.accessibility_name+"\nНажать: "+("по убыванию" if next_descending else "по возрастанию")

static func _filter_bar(ui,table:Control,skin:Script,design:MonthBoard,m:Dictionary,closed:bool,start:int,width:float)->void:
	var key:=str(m.key)
	var top:=design.band(table,DARK,18,7)
	var holder:BoxContainer=skin.row(top,8) if width>=875 else skin.column(top,6)
	holder.name="AimMonthlySortToolbar"
	if closed:
		var title:Label=skin.strong_label("Итоги · "+Dates.month_title(start,ui.ui_language),20,WHITE,true)
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		holder.add_child(title)
	else:_views(ui,holder,skin,0)
	var filters:HBoxContainer=skin.row(holder,6)
	filters.size_flags_horizontal=Control.SIZE_SHRINK_END if width>=875 else Control.SIZE_EXPAND_FILL
	var field:=LineEdit.new()
	field.name="AimMonthlySearch"
	field.placeholder_text="Ник игрока"
	field.tooltip_text="Поиск по нику · Enter. Очисти поле, чтобы показать всех участников."
	field.accessibility_name="Поиск игрока по нику"
	field.clear_button_enabled=true
	field.text=str(m.query)
	field.custom_minimum_size=Vector2(142 if width<1000 else 182,34)
	field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filters.add_child(field)
	field.text_submitted.connect(func(value:String):_search.call_deferred(ui,key,value))
	field.text_changed.connect(func(value:String):
		if value.is_empty() and not str(ui.get_meta(key+"_query","")).is_empty():_search.call_deferred(ui,key,""))
	var pick:=OptionButton.new()
	pick.name="AimMonthlySort"
	pick.tooltip_text="Показатель сортировки рейтинга"
	pick.accessibility_name=pick.tooltip_text
	for k in SORT_LABELS:pick.add_item(str(k))
	pick.select(SORT_IDS.find(m.order))
	pick.custom_minimum_size=Vector2(155,34)
	pick.add_theme_stylebox_override("normal",skin.surface(ALT,EDGE,5))
	pick.add_theme_stylebox_override("hover",skin.surface(ALT,ORANGE,5))
	pick.add_theme_font_size_override("font_size",15)
	pick.item_selected.connect(func(idx:int):
		var metric:=str(SORT_IDS[idx])
		_apply_sort(ui,key,metric,metric!="rank","AimMonthlySort"))
	filters.add_child(pick)
	var dir:Button=skin.action(filters,"↓" if m.desc else "↑",_apply_sort.bind(ui,key,m.order,not m.desc,"AimMonthlySortDirection"),false,false,34)
	dir.name="AimMonthlySortDirection"
	dir.custom_minimum_size.x=37
	dir.size_flags_horizontal=Control.SIZE_FILL
	dir.tooltip_text="Сменить порядок сортировки"
	dir.accessibility_name=dir.tooltip_text

static func _table(ui,board:Control,skin:Script,ranks:Array,key:String,closed:bool,start:int,archive:Dictionary={},context:Dictionary={},model:Dictionary={},table_width:float=0)->void:
	if model.is_empty():model=_table_model(ui,ranks,key,closed,archive)
	if table_width<=0:table_width=Workspace.workspace_size(ui).x-MonthBoard.rail_width(Workspace.workspace_size(ui))-48
	var design:=MonthBoard.new()
	var widths:=MonthBoard.monthly_widths(table_width,closed)
	board.add_theme_constant_override("separation",0)
	_filter_bar(ui,board,skin,design,model,closed,start,table_width)
	var head:=design.band(board,ALT,8,0)
	head.name="AimMonthlyColumnHeader"
	var row:HBoxContainer=skin.row(head,0)
	row.custom_minimum_size.y=38
	var apply:=func(metric:String,desc:bool,focus_name:String):_apply_sort(ui,key,metric,desc,focus_name)
	_sort_header(skin,row,"Место" if table_width>=1080 else "№","rank",widths.rank,model.order=="rank",model.desc,apply)
	var name_col:=design.fixed(row,"Игрок",0,MUTED,15)
	name_col.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	if widths.role>0:design.fixed(row,"Роль",widths.role,MUTED,15)
	for spec in [["Elo месяца" if table_width>=1000 else "Elo","elo"],["Дуэли","played"],["Победы" if table_width>=1140 else "В","wins"],["Поражения" if table_width>=1140 else "П","losses"],["% побед","winrate"],["Приз","prize"]]:
		_sort_header(skin,row,spec[0],spec[1],widths[spec[1]],model.order==spec[1],model.desc,apply)
	var rows:Array=model.rows
	var first:=int(model.first)
	var last:=int(model.last)
	var height:=MonthBoard.height_for(Workspace.workspace_size(ui))
	for i in range(first,last):_table_row(ui,board,skin,design,rows[i],closed,start,context,widths,height)
	var own:Dictionary=model.own
	if model.query=="":
		if own.is_empty() and not closed:
			_table_row(ui,board,skin,design,{"id":"you","name":str(ui.career.get("player_name","Игрок")),"elo":0,"played":0,"wins":0,"losses":0},false,start,context,widths,height)
		elif not own.is_empty() and (model.own_index<first or model.own_index>=last):
			_table_row(ui,board,skin,design,own,closed,start,context,widths,height)
	if rows.is_empty():
		var empty:=design.band(board,DARK,18,20)
		empty.name="AimMonthlyEmpty"
		if model.query!="":
			design.title(empty,"Игроки не найдены",20)
			var clear:Button=skin.action(empty,"Сбросить поиск",_search.bind(ui,key,""),false,false,35)
			clear.name="AimMonthlyClearSearch"
			clear.custom_minimum_size.x=151
			clear.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		else:
			empty.add_child(skin.strong_label("В этом месяце не было рейтинговых дуэлей" if closed else "Рейтинг пока пуст",21,WHITE,true))
			empty.add_child(skin.label("Призы не распределялись." if closed else "Место появится после первой рейтинговой дуэли. Кубки и товарищеские встречи не учитываются.",16,MUTED,true))
	_pager(ui,board,skin,design,model,closed)

static func _pager(ui,board:Control,skin:Script,design:MonthBoard,m:Dictionary,closed:bool)->void:
	var foot:=design.band(board,DARK,18,10)
	var pager:HBoxContainer=skin.row(foot,7)
	pager.name="AimMonthlyPager"
	var amount:int=m.rows.size()
	var selected:="%d–%d из %d"%[int(m.first)+1,int(m.last),amount] if amount else "Нет мест"
	if m.query!="":selected+=" · всего %d"%int(m.total)
	var marker:Label=skin.label(selected,16,MUTED,true)
	marker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pager.add_child(marker)
	if closed and not m.own.is_empty():
		var mine:Button=skin.action(pager,"Моё место",_jump.bind(ui,m,"you"),false,false,35)
		mine.name="AimMonthlyMyRank";mine.custom_minimum_size.x=100;mine.size_flags_horizontal=Control.SIZE_FILL
		mine.disabled=m.own_index>=m.first and m.own_index<m.last
	for spec in [["«","First",0],["‹","Previous",int(m.page)-1],["›","Next",int(m.page)+1],["»","Last",int(m.pages)-1]]:
		if spec[1]=="Next":design.fixed(pager,"%d / %d"%[int(m.page)+1,int(m.pages)],70,WHITE,16,true)
		var b:Button=skin.action(pager,spec[0],_navigate.bind(ui,str(m.key),int(spec[2])),false,false,36)
		b.name="AimMonthly"+str(spec[1]);b.custom_minimum_size.x=40;b.size_flags_horizontal=Control.SIZE_FILL
		b.tooltip_text={"First":"Первая","Previous":"Предыдущая","Next":"Следующая","Last":"Последняя"}[spec[1]]+" страница"
		b.disabled=int(spec[2])<0 or int(spec[2])>=int(m.pages) or int(spec[2])==int(m.page)
	foot.tooltip_text="Архив доступен только для чтения. Сортировка не меняет место и приз." if closed else "Места: Elo, затем точный винрейт, число дуэлей и ID. Поиск и сортировка меняют только представление."

static func _table_row(ui,board:Control,skin:Script,design:MonthBoard,data:Dictionary,closed:bool,start:int,context:Dictionary,widths:Dictionary,h:int)->void:
	var id:=str(data.id)
	var own:=id=="you"
	var rank:=int(data.get("_monthly_rank",0))
	var row:=design.person_row(board,own,h)
	row.name="AimMonthlyRow_%d"%rank
	row.set_meta("monthly_id",id)
	row.set_meta("official_rank",rank)
	var place:=CenterContainer.new()
	place.custom_minimum_size.x=widths.rank
	row.add_child(place)
	place.add_child(Badge.create(rank,own,42))
	var person:HBoxContainer=skin.row(row,8)
	person.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	skin.avatar(person,ui,id,42)
	var link:Button
	if closed:
		# No level / role / club in the snapshot; don't mislabel today's facts as historical.
		link=skin.profile_link(ui,person,id,str(data.name),18,ORANGE if own else WHITE)
		link.add_theme_font_override("font",skin.BOLD)
	else:
		var profile:Dictionary=skin._ladder_player(ui.career,id)
		var role:=Role.preferred(profile) if not profile.is_empty() else ""
		var detail:="Ты" if own else ""
		var age:=Age.caption(profile,int(ui.career.get("day",1)),ui.ui_language) if not profile.is_empty() else ""
		if not age.is_empty():detail+=("   ·   " if not detail.is_empty() else "")+age
		if widths.role==0 and role!="":detail+=("   ·   " if not detail.is_empty() else "")+Role.title(role,true)
		link=skin.ladder_identity(ui,person,id,str(data.name),18,ORANGE if own else WHITE,context,detail)
		if widths.role>0:
			var role_text:=design.fixed(row,Role.title(role,true) if role!="" else "—",widths.role,Role.ink(role) if role!="" else MUTED)
			if role!="":role_text.tooltip_text=Role.hint(role,true,false);role_text.mouse_filter=Control.MOUSE_FILTER_PASS
	link.name="AimMonthlyPlayerLink"
	link.tooltip_text+="\nРейтинг месяца"
	design.fixed(row,_stat_text(_stat_value(data,"elo")),widths.elo,ORANGE if own else WHITE,21,true)
	var played:Variant=_stat_value(data,"played")
	var wins:Variant=_stat_value(data,"wins")
	var losses:Variant=_stat_value(data,"losses")
	design.fixed(row,_stat_text(played),widths.played,WHITE)
	design.fixed(row,_stat_text(wins),widths.wins,WHITE)
	design.fixed(row,_stat_text(losses),widths.losses,WHITE)
	var ratio:VBoxContainer=skin.column(row,2)
	ratio.custom_minimum_size.x=widths.winrate
	ratio.size_flags_horizontal=Control.SIZE_FILL
	ratio.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var f:=_win_fraction(data)
	design.fixed(ratio,"—" if f.is_empty() else skin.winrate(f[0],f[1]),0,WHITE,16,true)
	if not f.is_empty() and losses!=null and wins+losses==played:
		var ribbon:HBoxContainer=skin.row(ratio,0)
		ribbon.custom_minimum_size=Vector2(widths.winrate*0.69,4)
		ribbon.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		skin.result_ribbon(ribbon,wins,losses,4)
	var prize:Variant=data.get("_monthly_prize")
	var positive:bool=prize!=null and prize>0
	var pending:bool=closed and ui.career.get("aim_monthly",{}).get("pending",{}).has("%d:%s"%[start,id])
	var val:=design.fixed(row,"$%d"%int(prize) if positive else "—",widths.prize,_ink(rank) if positive and not pending else MUTED,16,positive)
	if pending:val.tooltip_text="Выплата ожидается";val.mouse_filter=Control.MOUSE_FILTER_PASS

static func _rules(ui,page: Control,skin: Script,active: Dictionary,s: Dictionary) -> void:
	var rail:=MonthBoard.rail_width(Workspace.workspace_size(ui))
	var design:=MonthBoard.new()
	var content:Control=skin.row(page,16) if rail>0 else skin.column(page,10)
	var rules:=design.frame(content)
	design.title(design.band(rules,ALT,18,12),"Как считается рейтинг",22)
	var specs := [
		["Какие дуэли учитываются","Засчитываются все завершённые рейтинговые карты. Кубки, денежные и товарищеские дуэли не входят."],
		["Отдельный Elo","Все начинают месяц с 0. Результат одной дуэли меняет Elo обоих участников по формуле месяца (K=32)."],
		["Как распределяются места","Сначала Elo, затем точный винрейт и количество дуэлей. Полное равенство разрешается по стабильному ID игрока."],
		["Когда приходят призовые","В начале следующего месяца пять лидеров получают призы. Если выплата отложена, это видно в архиве."],
		["Что сохраняется в новом месяце","Сбрасывается только месячная таблица. Общий AIM Elo и история сохраняются. В архиве сохраняются все записанные завершённые месяцы."]]
	for i in range(specs.size()):
		var box:=design.band(rules,DARK,18,14)
		var edge:StyleBoxFlat=box.get_parent().get_theme_stylebox("panel")
		edge.border_width_bottom=1
		var field: HBoxContainer=skin.row(box,18)
		field.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var number: Label=skin.fixed_label("%02d"%(i+1),25,ORANGE,48)
		number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		field.add_child(number)
		var copy: VBoxContainer=skin.column(field,5)
		copy.add_child(skin.strong_label(specs[i][0],19,WHITE,true))
		copy.add_child(skin.label(specs[i][1],16,MUTED,true))
	var right: VBoxContainer = skin.column(content,12)
	if rail>0:
		right.custom_minimum_size.x=rail
		right.size_flags_horizontal=Control.SIZE_FILL
	var ranks := Monthly.standings(active)
	var prize: VBoxContainer = skin.panel(right,"Призовой фонд",EDGE,DARK,15)
	_prize_panel(ui,prize,skin,maxi(0,int(active["end"])-int(ui.career.get("day",1))+1),int(active["end"])-int(active["start"])+1,ranks,skin.ladder_context(ui.career))
	var note: VBoxContainer = skin.panel(right,"Твой месяц",EDGE,DARK,15)
	_personal(ui,note,skin,ranks,Monthly.own_rank(ranks),int(s["earned"].get("you",0)))
	var open: Button = skin.action(right,"К рейтингу месяца  →",_navigate.bind(ui,"aim_monthly_view",0),true,false,42)
	open.name = "AimMonthlyOpenCurrent"

# Chart draws only completed, recorded seasons. Inactive months are gaps,
# not zero ranks; rank 1 is at the top of a linear rank axis.
class HistoryChart extends Control:
	var entries: Array = []
	var metric_key := "rank"
	var highlight := 0
	var locale := "ru"
	var chart_height := 96
	var select_month: Callable
	func _ready() -> void:
		custom_minimum_size = Vector2(0,chart_height)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = " " # Enable Godot's dynamic tooltip callback.
		resized.connect(queue_redraw)
	func _plot() -> Rect2:
		return Rect2(68,18,maxf(1,size.x-84),maxf(1,size.y-48))
	func _entry_at(at: Vector2) -> Dictionary:
		var area := _plot()
		if entries.is_empty() or at.x<area.position.x or at.x>area.end.x: return {}
		var i := clampi(floori((at.x-area.position.x)/area.size.x*entries.size()),0,entries.size()-1)
		return entries[i]
	func _get_tooltip(at: Vector2) -> String:
		var e := _entry_at(at)
		if e.is_empty(): return ""
		var title := Dates.month_title(int(e["start"]),locale)
		if int(e["rank"])==0: return title+"\nБез рейтинга"
		return "%s\n#%d  ·  %d Elo  ·  Дуэлей: %d\nПобеды / поражения: %d / %d"%[title,int(e["rank"]),int(e["elo"]),int(e["played"]),int(e["wins"]),int(e["losses"])]
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var e := _entry_at(event.position)
			if not e.is_empty() and select_month.is_valid():
				select_month.call_deferred(int(e["start"]))
				accept_event()
	func _draw() -> void:
		var font := get_theme_default_font()
		var area := _plot()
		draw_rect(area,INPUT)
		var rank_mode := metric_key=="rank"
		var tint := ORANGE if rank_mode else SKY
		var ceiling := 1
		for e in entries: ceiling = maxi(ceiling,int(e.get(metric_key,0)))
		if not rank_mode: ceiling = maxi(5,ceili(float(ceiling)/5.0)*5)
		var step := area.size.x/float(maxi(1,entries.size()))
		var stride := maxi(1,ceili(68.0/step))
		for i in range(3):
			var y := area.position.y+area.size.y*float(i)/2.0
			draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),EDGE,1.0,true)
			var tick := roundi(lerpf(1.0,float(ceiling),float(i)/2.0)) if rank_mode else roundi(float(ceiling)*(1.0-float(i)/2.0))
			if rank_mode and ceiling<=2 and i==1: continue
			if rank_mode and ceiling==1 and i>0: continue
			draw_string(font,Vector2(2,y+4),("#" if rank_mode else "")+str(tick),HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
		var previous := Vector2.ZERO
		var linked := false
		var previous_start := 0
		for i in range(entries.size()):
			var e: Dictionary = entries[i]
			var x := area.position.x+step*(float(i)+0.5)
			var date := Dates.date(int(e["start"]))
			var caption := "%02d/%02d"%[int(date["month"]),int(date["year"])%100]
			var active := int(e["start"])==highlight
			if active:
				draw_rect(Rect2(x-step/2.0+2,area.position.y-5,step-4,area.size.y+9),Color(tint,0.09))
				draw_line(Vector2(x,area.position.y),Vector2(x,area.end.y),Color(tint,0.35),1.0,true)
			var caption_width := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x
			if i%stride==0:
				draw_string(font,Vector2(x-caption_width/2.0,size.y-4),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,WHITE if active else MUTED)
			if int(e["rank"])==0 and metric_key!="played":
				linked=false
				draw_string(font,Vector2(x-5,area.end.y-4),"—",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
				continue
			var value := int(e[metric_key])
			var fraction := float(value-1)/float(maxi(1,ceiling-1)) if rank_mode else 1.0-float(value)/float(ceiling)
			var point := Vector2(x,area.position.y+area.size.y*fraction)
			if linked and rank_mode and Dates.month_bounds(previous_start).y+1==int(e["start"]):
				draw_colored_polygon(PackedVector2Array([previous,point,Vector2(point.x,area.end.y),Vector2(previous.x,area.end.y)]),Color(tint,0.10))
				draw_line(previous,point,tint,2.4,true)
			if not rank_mode and value>0:
				var w := clampf(step*0.52,6.0,28.0)
				var h := area.end.y-point.y
				draw_rect(Rect2(x-w/2.0,point.y,w,h),Color(tint,0.38))
				draw_rect(Rect2(x-w/2.0,point.y,w,minf(3.0,h)),tint)
			if rank_mode or value>0:
				draw_circle(point,5.0,Color(tint,0.24))
				draw_circle(point,3.0,tint)
			else: draw_line(point-Vector2(4,0),point+Vector2(4,0),Color(tint,0.65),1.5,true)
			if active: draw_arc(point,7,0,TAU,24,WHITE,1.5,true)
			var number := ("#" if rank_mode else "")+str(value)
			var number_width := font.get_string_size(number,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x
			var offset := 23.0 if point.y<30 else -11.0
			if step>=number_width+6 or active:
				draw_string(font,Vector2(clampf(x-number_width/2.0,area.position.x,size.x-number_width-1),point.y+offset),number,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,WHITE)
			previous=point
			previous_start=int(e["start"])
			linked=true

static func _archive_metric(skin: Script,parent: Control,title: String,value: String,tint: Color = WHITE) -> void:
	var tile: VBoxContainer = skin.panel(parent,"",ALT,ALT,8)
	tile.add_theme_constant_override("separation",1)
	var caption: Label = skin.label(title,12,MUTED,true)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	tile.add_child(caption)
	var number: Label = skin.strong_label(value,21,tint)
	number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	tile.add_child(number)

static func _archive_inline_metric(skin: Script,parent: Control,title: String,value: String,tint: Color) -> void:
	var tile: VBoxContainer = skin.panel(parent,"",ALT,ALT,9)
	var line_row: HBoxContainer = skin.row(tile,4)
	var caption: Label = skin.label(title,12,MUTED,true)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	line_row.add_child(caption)
	line_row.add_child(skin.fixed_label(value,18,tint))

static func _select_month(ui,start: int) -> void:
	ui.set_meta("aim_monthly_archive_start",start)
	ui.set_meta("aim_monthly_archive_page",0)
	ui._show_page("AIM")

static func _archive(ui,page: Control,skin: Script,s: Dictionary) -> void:
	var archives: Array = s["archives"]
	if archives.is_empty():
		var empty: VBoxContainer=skin.panel(page,"",EDGE,DARK,36)
		empty.add_theme_constant_override("separation",19)
		_art(empty,245)
		var title: Label=skin.strong_label("Первый месяц ещё не завершён",26,WHITE,true)
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		empty.add_child(title)
		var result_date:=Dates.date(int(s["active"]["end"])+1)
		var subtitle: Label=skin.label("%02d.%02d.%04d здесь появятся победители, призы и твои результаты."%[result_date["day"],result_date["month"],result_date["year"]],17,MUTED,true)
		subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		empty.add_child(subtitle)
		var current: Button=skin.action(empty,"Текущий ладдер  →",_navigate.bind(ui,"aim_monthly_view",0),true,false,45)
		current.name="AimArchiveBackToCurrent"
		current.custom_minimum_size.x=237
		current.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		return
	var index := 0
	var wanted := int(ui.get_meta("aim_monthly_archive_start",0))
	for i in range(archives.size()):
		if int(archives[i]["start"])==wanted: index=i; break
	var selected: Dictionary = archives[index]
	var start := int(selected["start"])
	var stats := Monthly.progress(s)
	var timeline: VBoxContainer=skin.panel(page,"",EDGE,DARK,10)
	var room:=Workspace.workspace_size(ui)
	var rail:=MonthBoard.rail_width(room)
	var strip:Control=skin.column(timeline,7) if rail==0 else skin.row(timeline,10)
	var navigation: VBoxContainer=skin.column(strip,8)
	navigation.custom_minimum_size.x=254
	navigation.size_flags_stretch_ratio=1.0
	navigation.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	navigation.add_child(skin.strong_label("Завершённые месяцы",17,WHITE))
	var controls: HBoxContainer = skin.row(navigation,4)
	var older: Button = skin.action(controls,"‹",_select_month.bind(ui,int(archives[mini(index+1,archives.size()-1)]["start"])),false,false,34)
	older.name="AimArchiveOlder"
	older.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	older.custom_minimum_size.x=38
	older.disabled=index>=archives.size()-1
	older.tooltip_text="Предыдущий месяц"
	var picker := OptionButton.new()
	picker.name = "AimMonthlyArchiveSelect"
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for month in archives:
		picker.add_item(Dates.month_title(int(month["start"]),ui.ui_language))
	picker.select(index)
	picker.item_selected.connect(func(i: int): _select_month(ui,int(archives[i]["start"])))
	controls.add_child(picker)
	var newer: Button = skin.action(controls,"›",_select_month.bind(ui,int(archives[maxi(index-1,0)]["start"])),false,false,34)
	newer.name="AimArchiveNewer"
	newer.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	newer.custom_minimum_size.x=38
	newer.disabled=index==0
	newer.tooltip_text="Следующий месяц"
	var view_row: HBoxContainer = skin.row(navigation,4)
	view_row.add_child(skin.fixed_label("%d / %d мес."%[archives.size()-index,archives.size()],12,MUTED,98))
	var table_view := int(ui.get_meta("aim_monthly_archive_table",1))==1
	var toggle: Button = skin.action(view_row,"Подиум  →" if table_view else "Таблица  →",_navigate.bind(ui,"aim_monthly_archive_table",int(not table_view)),false,true,35)
	toggle.name = "AimMonthlyArchiveToggle"
	toggle.tooltip_text="Открыть подиум и призовые" if table_view else "Открыть итоговую таблицу"
	toggle.custom_minimum_size.x=120
	var count:=4 if room.x>=1750 else (3 if rail>0 else 1)
	var first:=index if count==1 else clampi(index-1,0,maxi(0,archives.size()-count))
	for i in range(first,mini(archives.size(),first+count)):
		var month: Dictionary = archives[i]
		var own := Monthly.personal_month(month)
		var rows: Array = month["rows"]
		var champion := str(rows[0]["name"]) if not rows.is_empty() else "—"
		var card: VBoxContainer=skin.panel(strip,"",ORANGE if i==index else ALT,ACTIVE if i==index else ALT,9)
		card.add_theme_constant_override("separation",2)
		var pick: Button=skin.action(card,Dates.month_title(int(month["start"]),ui.ui_language),_select_month.bind(ui,int(month["start"])),false,i==index,29)
		pick.alignment=HORIZONTAL_ALIGNMENT_LEFT
		pick.add_theme_font_override("font",skin.BOLD)
		pick.add_theme_font_size_override("font_size",17)
		pick.add_theme_stylebox_override("normal",skin._flat(Color.TRANSPARENT))
		pick.add_theme_stylebox_override("hover",skin._flat(INPUT,4))
		pick.add_theme_color_override("font_hover_color",ORANGE)
		pick.name = "AimArchiveMonth%d"%i
		var card_info: HBoxContainer = skin.row(card,7)
		card_info.custom_minimum_size.y=40
		if not rows.is_empty(): skin.avatar(card_info,ui,str(rows[0]["id"]),34)
		var names: VBoxContainer = skin.column(card_info,0)
		names.add_child(skin.label("Победитель",14,MUTED))
		var champion_name: Label=skin.strong_label(champion,16,GOLD)
		champion_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		champion_name.mouse_filter=Control.MOUSE_FILTER_PASS
		names.add_child(champion_name)
		var place: VBoxContainer = skin.column(card_info,0)
		place.add_child(skin.label("Твоё место",14,MUTED))
		var pos: Label = skin.strong_label("#%d"%int(own["rank"]) if int(own["rank"])>0 else "—",17,ORANGE)
		place.add_child(pos)
		var card_details: HBoxContainer=skin.row(card,4)
		var card_players: Label=skin.label("Игроков: %d"%rows.size(),14,MUTED)
		card_players.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card_details.add_child(card_players)
		card_details.add_child(skin.fixed_label("Дуэлей: %d"%int(month["matches"]),14,MUTED,76))
		card_details.add_child(skin.fixed_label("$%d"%int(month["fund"]),12,GOLD,52))
		card.tooltip_text="Победитель / твоё место"+" · %d / $%d"%[rows.size(),int(month["fund"])]
		pick.tooltip_text=Dates.month_title(int(month["start"]),ui.ui_language)+"\n"+"%d игроков · %d дуэлей · фонд $%d"%[rows.size(),int(month["matches"]),int(month["fund"])]
	var content:Control=skin.row(page,16) if rail>0 else skin.column(page,10)
	var left: VBoxContainer = skin.column(content,7)
	left.size_flags_stretch_ratio=1.5
	var ranks: Array = selected["rows"]
	var summary: VBoxContainer = skin.panel(left,"",EDGE,DARK,9)
	summary.name="AimArchiveSeasonSummary"
	var summary_skin: StyleBoxFlat = skin.surface(DARK,EDGE,9)
	summary_skin.border_color=GOLD.darkened(0.5)
	summary_skin.border_width_left=3
	summary.get_parent().add_theme_stylebox_override("panel",summary_skin)
	var info: HBoxContainer = skin.row(summary,7)
	var icon: TextureRect = Assets.view(load("res://assets/aim/monthly_medal_gold.svg"),Vector2(42,42))
	info.add_child(icon)
	if not ranks.is_empty():
		skin.avatar(info,ui,str(ranks[0]["id"]),32)
		var winner: VBoxContainer = skin.column(info,0)
		winner.size_flags_stretch_ratio=0.85
		winner.add_child(skin.label("Чемпион",14,GOLD))
		skin.profile_link(ui,winner,str(ranks[0]["id"]),str(ranks[0]["name"]),15,GOLD)
	var totals: VBoxContainer = skin.column(info,1)
	totals.size_flags_stretch_ratio=1.6
	totals.add_child(skin.strong_label("%d игроков  ·  %d дуэлей"%[ranks.size(),int(selected["matches"])],13,WHITE,true))
	var closed_text := "Месяц завершён"
	if selected.has("closed_day"):
		var closed := Dates.date(int(selected["closed_day"]))
		closed_text += "  ·  %02d.%02d.%04d"%[int(closed["day"]),int(closed["month"]),int(closed["year"])]
	totals.add_child(skin.label(closed_text,11,GREEN))
	var fund: VBoxContainer = skin.column(info,0)
	fund.size_flags_stretch_ratio=0.7
	fund.add_child(skin.label("Призовой фонд",14,MUTED))
	fund.add_child(skin.strong_label("$%d"%int(selected["fund"]),21,GOLD))
	if table_view:
		var board:=MonthBoard.new().frame(left)
		board.name="AimMonthlyArchiveTable"
		_table(ui,board,skin,ranks,"aim_monthly_archive_page",true,start,selected)
	else:
		_podium(ui,left,skin,s,selected,ranks)
	var side:VBoxContainer=skin.column(content,12)
	if rail>0:
		side.custom_minimum_size.x=rail
		side.size_flags_horizontal=Control.SIZE_FILL
	if not table_view:
		summary.get_parent().reparent(side,false)
	var trends: VBoxContainer = skin.panel(side,"Карьера в ладдере",EDGE,DARK,14)
	trends.add_theme_constant_override("separation",12)
	var metrics: HBoxContainer = skin.row(trends,5)
	_archive_metric(skin,metrics,"Лучшее место","#%d"%int(stats["best_rank"]) if int(stats["best_rank"])>0 else "—",ORANGE)
	_archive_metric(skin,metrics,"В топ-5",str(int(stats["top_five"])))
	_archive_metric(skin,metrics,"Лучший Elo",str(int(stats["best_elo"])),SKY)
	_archive_metric(skin,metrics,"Призовые","$%d"%int(stats["earned"]),GOLD)
	var months: Array = stats["months"]
	var chronological_index := months.size()-1-index
	var begin := maxi(0,mini(chronological_index-2,months.size()-5))
	var points := months.slice(begin,begin+5)
	var graphs:Control=skin.column(trends,7) if rail>0 or room.x<1150 else skin.row(trends,6)
	var rank_box: VBoxContainer = skin.panel(graphs,"",INPUT,INPUT,8)
	rank_box.add_theme_constant_override("separation",2)
	rank_box.add_child(skin.strong_label("Место в рейтинге",16,WHITE,true))
	var rank_chart := HistoryChart.new()
	rank_chart.locale=ui.ui_language
	rank_chart.chart_height=118 if rail>0 else 145
	rank_chart.select_month=func(month_start: int): _select_month(ui,month_start)
	rank_chart.name="AimArchiveRankChart"
	rank_chart.entries=points; rank_chart.highlight=start
	rank_box.add_child(rank_chart)
	var value_box: VBoxContainer = skin.panel(graphs,"",INPUT,INPUT,8)
	value_box.add_theme_constant_override("separation",2)
	var modes: HBoxContainer = skin.row(value_box,4)
	var chart_mode := clampi(int(ui.get_meta("aim_archive_chart",0)),0,1)
	for i in range(2):
		var b: Button = skin.action(modes,["Elo","Дуэли"][i],_navigate.bind(ui,"aim_archive_chart",i),false,i==chart_mode,24)
		b.name="AimArchiveChartMode%d"%i
	var value_chart := HistoryChart.new()
	value_chart.locale=ui.ui_language
	value_chart.chart_height=118 if rail>0 else 145
	value_chart.select_month=func(month_start: int): _select_month(ui,month_start)
	value_chart.name="AimArchiveValueChart"
	value_chart.entries=points; value_chart.highlight=start
	value_chart.metric_key="elo" if chart_mode==0 else "played"
	value_box.add_child(value_chart)
	var personal: VBoxContainer = skin.panel(side,"Твой результат  ·  "+Dates.month_title(start,ui.ui_language),EDGE,DARK,14)
	personal.add_theme_constant_override("separation",11)
	var own := Monthly.personal_month(selected)
	var rank := int(own["rank"])
	var previous := Monthly.personal_month(archives[index+1]) if index+1<archives.size() else {}
	var own_metrics: HBoxContainer = skin.row(personal,5)
	_archive_metric(skin,own_metrics,"Место","#%d"%rank if rank>0 else "—",ORANGE)
	_archive_metric(skin,own_metrics,"Elo",str(int(own["elo"])) if rank>0 else "—",SKY)
	_archive_metric(skin,own_metrics,"Дуэли",str(int(own["played"])))
	var outcome:HBoxContainer=skin.row(personal,5)
	_archive_metric(skin,outcome,"В / П","%d / %d"%[int(own["wins"]),int(own["losses"])],WHITE)
	_archive_metric(skin,outcome,"Винрейт",skin.winrate(int(own["wins"]),int(own["played"])) if int(own["played"])>0 else "—",GREEN if int(own["wins"])>int(own["losses"]) else WHITE)
	if int(own["played"])>0:
		var split: HBoxContainer = skin.row(personal,2)
		for i in range(2):
			var amount := int(own["wins"] if i==0 else own["losses"])
			if amount==0: continue
			var segment := ColorRect.new()
			segment.color = GREEN if i==0 else Color("#d16d78")
			segment.custom_minimum_size.y=5
			segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			segment.size_flags_stretch_ratio=float(amount)
			segment.mouse_filter=Control.MOUSE_FILTER_IGNORE
			split.add_child(segment)
	else:
		personal.add_child(skin.label("В этом месяце не было рейтинговых дуэлей.",12,MUTED,true))
	var pending: bool = s["pending"].has("%d:you"%start)
	var lower: HBoxContainer = skin.row(personal,5)
	_archive_inline_metric(skin,lower,"Ожидает выплаты" if pending else "Получено","$%d"%int(own["prize"]),GOLD)
	var delta_text := "—"
	var delta_color := MUTED
	if rank>0 and int(previous.get("rank",0))>0 and int(previous.get("start",0))>0 and Dates.month_bounds(int(previous["start"])).y+1==start:
		var delta := int(previous["rank"])-rank
		delta_text = ("▲  +%d"%delta) if delta>0 else ("▼  %d"%delta if delta<0 else "0")
		delta_color = GREEN if delta>0 else (Color("#ff777d") if delta<0 else MUTED)
	_archive_inline_metric(skin,lower,"Изменение места",delta_text,delta_color)
	personal.tooltip_text="Рейтинговые дуэли / победы за карьеру: %d / %d"%[int(stats["played"]),int(stats["wins"])]
	personal.tooltip_text+="\n"+"Архив доступен только для просмотра. Месяцы без сохранённых данных и удалённые записи не восстанавливаются."

# Original vector artwork frames the actual account avatar; the name,
# rank and prize remain normal live UI controls rather than baked pixels.
class HonorPortrait extends Control:
	var portrait: Texture2D
	var ornament: Texture2D
	var rank := 1
	var tint := GOLD
	func _ready() -> void:
		custom_minimum_size=Vector2(0,148 if rank==1 else 128)
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var scale_value := minf(size.x/240.0,size.y/180.0)
		var origin := (size-Vector2(240,180)*scale_value)*0.5
		if portrait!=null:
			draw_texture_rect(portrait,Rect2(origin+Vector2(76,45)*scale_value,Vector2(88,88)*scale_value),false)
		if ornament!=null: draw_texture_rect(ornament,Rect2(origin,Vector2(240,180)*scale_value),false)
		var f := ThemeDB.fallback_font
		var fs := maxi(13,roundi(23*scale_value))
		var n := str(rank)
		var tw := f.get_string_size(n,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		draw_string(f,origin+Vector2(120*scale_value-tw/2.0,156*scale_value),n,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,tint)

static func _podium(ui,parent: Control,skin: Script,s: Dictionary,selected: Dictionary,ranks: Array) -> void:
	var podium: VBoxContainer = skin.panel(parent,"Победители  ·  "+Dates.month_title(int(selected["start"]),ui.ui_language),EDGE,DARK,14)
	podium.name = "AimMonthlyArchivePodium"
	podium.add_theme_constant_override("separation",5)
	var outer := podium.get_parent() as PanelContainer
	var backdrop: TextureRect = Assets.view(load("res://assets/aim/archive_stage.svg"),Vector2.ZERO)
	backdrop.stretch_mode=TextureRect.STRETCH_SCALE
	outer.add_child(backdrop)
	outer.move_child(backdrop,0)
	if ranks.is_empty():
		_art(podium,110)
		podium.add_child(skin.label("Нет участников рейтинга. Призы не выплачивались.",15,MUTED,true))
		return
	var stage: HBoxContainer = skin.row(podium,6)
	stage.name="AimArchiveHonorsStage"
	for rank in [2,1,3]:
		if rank>ranks.size(): continue
		var p: Dictionary = ranks[rank-1]
		var color := _ink(rank)
		var card: VBoxContainer = skin.panel(stage,"",color,DARK,10)
		card.add_theme_constant_override("separation",2)
		var base := card.get_parent() as PanelContainer
		base.size_flags_stretch_ratio=1.2 if rank==1 else 1.0
		base.size_flags_vertical=Control.SIZE_SHRINK_END
		var frame: StyleBoxFlat = skin.surface(DARK.lerp(color,0.10 if rank==1 else 0.06),color.darkened(0.20),10)
		frame.bg_color.a=0.88
		frame.border_width_top=2
		frame.border_width_bottom=4 if rank==1 else 2
		frame.shadow_color=Color(color,0.25 if rank==1 else 0.10)
		frame.shadow_size=5 if rank==1 else 2
		base.add_theme_stylebox_override("panel",frame)
		var award_title: Label = skin.label("Чемпион месяца" if rank==1 else "Серебро" if rank==2 else "Бронза",17,color)
		award_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(award_title)
		var portrait := HonorPortrait.new()
		portrait.name="AimArchiveHonor%d"%rank
		portrait.rank=rank
		portrait.tint=color
		portrait.portrait=Assets.account_avatar(ui.career,str(p["id"]))
		portrait.ornament=load("res://assets/aim/archive_frame_%s.svg"%["gold","silver","bronze"][rank-1])
		card.add_child(portrait)
		var link: Button = skin.profile_link(ui,card,str(p["id"]),str(p["name"]),18 if rank==1 else 16,color)
		link.alignment=HORIZONTAL_ALIGNMENT_CENTER
		var amount: Label = skin.strong_label("$%d"%Monthly.archived_prize(selected,rank),27 if rank==1 else 23,color)
		amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(amount)
		var rating: Label = skin.label("%d Elo  ·  %d %s"%[int(p["elo"]),int(p["played"]),"дуэлей"],13,WHITE)
		rating.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(rating)
		var waiting: bool = s["pending"].has("%d:%s"%[int(selected["start"]),str(p["id"])])
		var status: Label = skin.label("Выплата ожидается" if waiting else "Выплачено",14,MUTED if waiting else GREEN)
		status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(status)
	for i in range(3,mini(5,ranks.size())):
		var finalist: VBoxContainer = skin.panel(podium,"",EDGE,ALT,8)
		var line_row: HBoxContainer = skin.row(finalist,6)
		line_row.add_child(skin.fixed_label("#%d"%(i+1),16,ORANGE,32))
		skin.avatar(line_row,ui,str(ranks[i]["id"]),26)
		skin.profile_link(ui,line_row,str(ranks[i]["id"]),str(ranks[i]["name"]),14)
		line_row.add_child(skin.fixed_label("%d Elo · %d %s"%[int(ranks[i]["elo"]),int(ranks[i]["played"]),"дуэлей"],12,MUTED,105))
		var waiting: bool = s["pending"].has("%d:%s"%[int(selected["start"]),str(ranks[i]["id"])])
		line_row.add_child(skin.fixed_label("Ожидается" if waiting else "Выплачено",14,MUTED if waiting else GREEN,108))
		line_row.add_child(skin.fixed_label("$%d"%Monthly.archived_prize(selected,i+1),17,GOLD,60))
