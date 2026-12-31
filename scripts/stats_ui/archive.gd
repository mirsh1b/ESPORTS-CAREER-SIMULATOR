extends "res://scripts/stats_ui/kit.gd"
const HistoryB=preload("res://scripts/stats_ui/history_b.gd")
const HISTORY_FILTER_STATE:=&"faceit_archive_filters"

static func _archive_text(ui,parent: Control,value: String,px: int=13,tint: Color=ARCHIVE_INK,strong: bool=false,width: float=0.0,center: bool=false,wrap: bool=false) -> Label:
	var label: Label=ui._label(value,px,tint,strong)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",tint)
	label.custom_minimum_size.x=width
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING if wrap else TextServer.OVERRUN_TRIM_ELLIPSIS
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

static func _archive_stack(parent: Control,width: float=0.0,expand: bool=false) -> VBoxContainer:
	var stack:=VBoxContainer.new()
	stack.custom_minimum_size.x=width
	stack.add_theme_constant_override("separation",2)
	stack.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if expand: stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(stack)
	return stack

static func _archive_skin(fill: Color,edge: Color,radius: int=6,padding: int=8) -> StyleBoxFlat:
	var skin:=StyleBoxFlat.new()
	skin.bg_color=fill
	skin.border_color=edge
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(radius)
	skin.set_content_margin_all(padding)
	return skin

static func _archive_panel(parent: Control,fill: Color=Color("#1c1c1c"),padding: int=10) -> VBoxContainer:
	var frame:=PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",_archive_skin(fill,Color("#343434"),7,padding))
	parent.add_child(frame)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",8)
	frame.add_child(body)
	return body

static func _archive_metric(ui,parent: Control,title: String,value: String,note: String,tint: Color,elo: int=-1) -> void:
	var box:=_archive_panel(parent,Color("#202020"),7)
	box.add_theme_constant_override("separation",2)
	_archive_text(ui,box,title,11,ARCHIVE_MUTED,true)
	var main:=_row(box,7)
	if elo>=100: main.add_child(LevelBadge.make(elo,ui.ui_language=="ru",32.0))
	_archive_text(ui,main,value,25,tint,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_archive_text(ui,box,note,11,ARCHIVE_MUTED,false,0.0,false,true)

# A lightweight, resize-driven ELO sparkline. Reads only saved post-match ELO;
# no interpolation of missing games and no simulation or per-frame updates.
class ArchiveTrend extends Control:
	var values: Array[float]=[]
	func _ready() -> void:
		custom_minimum_size=Vector2(0,32)
		size_flags_horizontal=Control.SIZE_EXPAND_FILL
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		if values.size()<2 or size.x<12.0 or size.y<12.0: return
		var low:=float(values.min())
		var high:=float(values.max())
		var span:=maxf(20.0,high-low)
		var center: float=(high+low)*0.5
		var area:=Rect2(Vector2(5,5),Vector2(size.x-10,size.y-10))
		for y in [0.0,0.5,1.0]:
			var py:=area.position.y+area.size.y*float(y)
			draw_line(Vector2(area.position.x,py),Vector2(area.end.x,py),Color("#353535"),1)
		var points:=PackedVector2Array()
		for i in range(values.size()):
			var x:=area.position.x+area.size.x*float(i)/float(values.size()-1)
			var py:=area.position.y+area.size.y*clampf(0.5-(values[i]-center)/span,0.0,1.0)
			points.append(Vector2(x,py))
		var tint:=Color("#ff803d")
		for i in range(1,points.size()):
			var a:=points[i-1]
			var b:=points[i]
			if a.y<area.end.y-0.1 and b.y<area.end.y-0.1:
				draw_colored_polygon(PackedVector2Array([a,b,Vector2(b.x,area.end.y),Vector2(a.x,area.end.y)]),Color(1.0,0.44,0.18,0.07))
		draw_polyline(points,tint,2.0,true)
		draw_circle(points[points.size()-1],3.5,tint,true)

static func _archive_control(control: Control) -> void:
	var normal:=_archive_skin(Color("#252525"),Color("#404040"),5,8)
	var hover:=_archive_skin(Color("#303030"),Color("#865137"),5,8)
	var selected:=_archive_skin(Color("#35271f"),ARCHIVE_ORANGE,5,8)
	var focus:=_archive_skin(Color.TRANSPARENT,ARCHIVE_ORANGE,5,0)
	control.add_theme_stylebox_override("normal",normal)
	control.add_theme_stylebox_override("focus",focus)
	if control is BaseButton:
		control.add_theme_stylebox_override("hover",hover)
		control.add_theme_stylebox_override("pressed",selected)
		control.add_theme_stylebox_override("hover_pressed",selected)
		control.add_theme_stylebox_override("disabled",_archive_skin(Color("#1b1b1b"),Color("#303030"),5,8))
		control.add_theme_color_override("font_disabled_color",Color("#747474"))
		control.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	control.add_theme_color_override("font_color",ARCHIVE_INK)
	control.add_theme_font_size_override("font_size",13)

static func _archive_chip(ui,parent: Control,value: String,tint: Color) -> void:
	var frame:=PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_FILL
	frame.add_theme_stylebox_override("panel",_archive_skin(Color("#222222").lerp(tint,0.10),tint.darkened(0.58),4,3))
	parent.add_child(frame)
	_archive_text(ui,frame,value,11,tint,true,0.0,true)

static func _archive_form(ui,parent: Control,archive: Array,wide: bool,ru: bool) -> void:
	var band: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	band.add_theme_constant_override("separation",8)
	parent.add_child(band)
	var form:=_archive_panel(band,Color("#1d1d1d"),7)
	form.add_theme_constant_override("separation",4)
	var count:=mini(10,archive.size())
	var wins:=0
	var elo_change:=0
	for i in range(archive.size()-count,archive.size()):
		wins+=int(bool(archive[i]["won"]))
		elo_change+=int(archive[i]["delta"])
	var heading:=_row(form,6)
	_archive_text(ui,heading,("ПОСЛЕДНИЕ %d МАТЧЕЙ" if ru else "LAST %d MATCHES")%count,12,ARCHIVE_MUTED,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_archive_text(ui,heading,"%+d ELO"%elo_change,16,ARCHIVE_WIN if elo_change>0 else ARCHIVE_LOSS if elo_change<0 else ARCHIVE_MUTED,true)
	var recent:=_row(form,4)
	for i in range(archive.size()-count,archive.size()):
		var won:=bool(archive[i]["won"])
		var tint:=ARCHIVE_WIN if won else ARCHIVE_LOSS
		var chip:=PanelContainer.new()
		chip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		chip.add_theme_stylebox_override("panel",_archive_skin(Color("#222222").lerp(tint,0.12),tint.darkened(0.52),4,3))
		recent.add_child(chip)
		_archive_text(ui,chip,"W" if won else "L",12,tint,true,0.0,true)
	var labels:=_row(form,8)
	_archive_text(ui,labels,"%d W"%wins,11,ARCHIVE_WIN,true)
	_archive_text(ui,labels,"%d L"%(count-wins),11,ARCHIVE_LOSS,true)
	_archive_text(ui,labels,"Старые → новые" if ru else "Oldest → newest",11,ARCHIVE_MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var chart:=_archive_panel(band,Color("#1d1d1d"),7)
	chart.add_theme_constant_override("separation",2)
	var chart_count:=mini(30,archive.size())
	var title:=_row(chart,6)
	_archive_text(ui,title,("ДИНАМИКА ELO · %d" if ru else "ELO TREND · %d")%chart_count,12,ARCHIVE_MUTED,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var graph:=ArchiveTrend.new()
	for i in range(archive.size()-chart_count,archive.size()):
		graph.values.append(float(archive[i]["elo"]))
	var latest:=int(graph.values[graph.values.size()-1])
	_archive_text(ui,title,str(latest)+" ELO",16,ARCHIVE_ORANGE,true)
	if graph.values.size()>1:
		chart.add_child(graph)
		_archive_text(ui,chart,("Мин. %d  ·  Макс. %d" if ru else "Low %d  ·  High %d")%[int(graph.values.min()),int(graph.values.max())],11,ARCHIVE_MUTED)
	else:
		graph.free()
		_archive_text(ui,chart,"Нужно минимум два матча" if ru else "At least two matches needed",12,ARCHIVE_MUTED,false,0.0,false,true)

static func _archive_option(parent: Control,options: Array) -> OptionButton:
	var option:=OptionButton.new()
	option.fit_to_longest_item=false
	option.custom_minimum_size=Vector2(0,38)
	option.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_archive_control(option)
	for value in options: option.add_item(str(value))
	option.select(0)
	parent.add_child(option)
	return option

# The header and all match rows use the same ten slots. Their geometry depends
# only on available width, never on a label, thumbnail or optional party mark.
class ArchiveColumns extends Container:
	const WIDTHS = [170.0, 210.0, 184.0, 112.0, 100.0, 66.0, 78.0, 94.0, 76.0, 20.0]
	const GAP = 8.0
	func _notification(what: int) -> void:
		if what != NOTIFICATION_SORT_CHILDREN: return
		var available := maxf(0.0, size.x-GAP*float(WIDTHS.size()-1))
		var base := 0.0
		for width in WIDTHS: base += float(width)
		var ratio := minf(1.0,available/base)
		var spare := maxf(0.0,available-base)
		var x := 0.0
		for i in range(mini(get_child_count(),WIDTHS.size())):
			var width := float(WIDTHS[i])*ratio
			if i==1: width += spare*0.65
			if i==2: width += spare*0.35
			var child := get_child(i) as Control
			if child != null:
				fit_child_in_rect(child,Rect2(roundf(x),0.0,roundf(x+width)-roundf(x),size.y))
			x += width+GAP

static func _archive_columns(parent: Control,height: float) -> ArchiveColumns:
	var grid := ArchiveColumns.new()
	grid.custom_minimum_size.y=height
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(grid)
	for i in range(ArchiveColumns.WIDTHS.size()):
		var cell := Control.new()
		cell.name="Column%d"%i
		cell.clip_contents=true
		cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
		grid.add_child(cell)
	return grid

static func _archive_cell(ui,grid: ArchiveColumns,column: int,value: String,px: int,tint: Color,strong: bool=false,center: bool=false,top: float=0.0,bottom: float=1.0,left: float=0.0) -> Label:
	var cell := grid.get_child(column) as Control
	var label := _archive_text(ui,cell,value,px,tint,strong,0.0,center)
	label.clip_text=true
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.anchor_top=top
	label.anchor_bottom=bottom
	label.offset_left=left
	label.offset_top=0.0
	label.offset_right=0.0
	label.offset_bottom=0.0
	return label

static func _archive_head(ui,parent: Control,ru: bool) -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",_archive_skin(Color("#262626"),Color("#343434"),5,0))
	parent.add_child(frame)
	var margin := MarginContainer.new()
	for edge in ["left","right"]: margin.add_theme_constant_override("margin_"+edge,12)
	frame.add_child(margin)
	var grid := _archive_columns(margin,32.0)
	var headings := ["КАРТА / МАТЧ","СОПЕРНИК","ДАТА / ВРЕМЯ","РЕЗУЛЬТАТ","K / D / A","ADR","РЕЙТИНГ","ELO / Δ","ПАТИ",""] if ru else ["MAP / MATCH","OPPONENT","DATE / TIME","RESULT","K / D / A","ADR","RATING","ELO / Δ","PARTY",""]
	for i in range(headings.size()):
		_archive_cell(ui,grid,i,str(headings[i]),12,ARCHIVE_MUTED,false,i>=3)

static func _archive_wide_row(ui,parent: Control,item: Dictionary,timed: Dictionary,index: int,ru: bool,map_name: String) -> void:
	var profile: Dictionary={"id":"you","name":ui.career.get("player_name","You")}
	var hit: Button=ui._button("",func(): MatchDetails.open(ui,profile,timed),false)
	hit.custom_minimum_size=Vector2(0,62)
	hit.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hit.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	parent.add_child(hit)
	var grid := _archive_columns(hit,0.0)
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid.offset_left=12.0
	grid.offset_right=-12.0
	grid.offset_top=5.0
	grid.offset_bottom=-5.0
	var map_cell := grid.get_child(0) as Control
	var image := ArchiveArt.view(ArchiveArt.map_art(map_name) if map_name in ArchiveArt.MAPS else null,Vector2(0,0))
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	map_cell.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	image.offset_left=0.0
	image.offset_right=64.0
	image.offset_top=-20.0
	image.offset_bottom=20.0
	_archive_cell(ui,grid,0,map_name,14,ARCHIVE_INK,true,false,0.0,0.56,72.0)
	_archive_cell(ui,grid,0,"#%d"%int(item["number"]),12,ARCHIVE_MUTED,false,false,0.56,1.0,72.0)
	_archive_cell(ui,grid,1,str(item["opponent"]),15,ARCHIVE_INK,true)
	var time_lines := MatchDate.display_lines(timed,ru).split("\n",true,1)
	_archive_cell(ui,grid,2,time_lines[0],13,ARCHIVE_INK,false,false,0.0,0.52)
	_archive_cell(ui,grid,2,time_lines[1] if time_lines.size()>1 else "—",12,ARCHIVE_MUTED,false,false,0.52,1.0)
	var won := bool(item["won"])
	var tint := ARCHIVE_WIN if won else ARCHIVE_LOSS
	_archive_cell(ui,grid,3,str(item["score"]),23,ARCHIVE_INK,true,true,0.0,0.58)
	_archive_cell(ui,grid,3,("ПОБЕДА" if won else "ПОРАЖЕНИЕ") if ru else ("WIN" if won else "LOSS"),12,tint,true,true,0.58,1.0)
	_archive_cell(ui,grid,4,"%d / %d / %d"%[int(item["kills"]),int(item["deaths"]),int(item["assists"])],15,ARCHIVE_INK,true,true)
	_archive_cell(ui,grid,5,"%.1f"%float(item["adr"]),14,ARCHIVE_BLUE,true,true)
	var rating := float(item["rating"])
	var rating_tint := ARCHIVE_WIN if rating>=1.15 else ARCHIVE_LOSS if rating<0.85 else ARCHIVE_GOLD
	_archive_cell(ui,grid,6,"%.2f"%rating,15,rating_tint,true,true)
	var delta := int(item["delta"])
	var delta_tint := ARCHIVE_WIN if delta>0 else ARCHIVE_LOSS if delta<0 else ARCHIVE_MUTED
	_archive_cell(ui,grid,7,str(item["elo"]),17,ARCHIVE_INK,true,true,0.0,0.58)
	_archive_cell(ui,grid,7,"%+d"%delta,12,delta_tint,true,true,0.58,1.0)
	var party: Dictionary=timed.get("_history_party",{})
	_archive_cell(ui,grid,8,MatchParties.short_label(party,ru) if not party.is_empty() else "—",12,party.get("color",ARCHIVE_MUTED),false,true)
	_archive_cell(ui,grid,9,"›",20,ARCHIVE_ORANGE,true,true)
	_archive_row_style(hit,index,tint)
	hit.tooltip_text=("Открыть статистику матча" if ru else "Open match statistics")+"\n"+map_name+" · "+str(item["opponent"])+"\n"+MatchDate.description(timed,ru)+"\n"+MatchParties.tooltip(party,ru)

static func _archive_row_style(hit: Button,index: int,tint: Color) -> void:
	hit.name="FaceitArchiveMatch%d"%index
	for mode in ["normal","hover","pressed","hover_pressed"]:
		var active: bool=mode!="normal"
		var fill:=Color("#292929") if active else (Color("#202020") if index%2==0 else Color("#1b1b1b"))
		var skin:=_archive_skin(fill,ARCHIVE_ORANGE if active else Color("#353535").lerp(tint,0.44),6,0)
		skin.border_width_left=3
		hit.add_theme_stylebox_override(mode,skin)
	hit.add_theme_stylebox_override("focus",_archive_skin(Color.TRANSPARENT,ARCHIVE_ORANGE,6,0))

static func _archive_score(ui,parent: Control,item: Dictionary,ru: bool,width: float) -> void:
	var score:=_archive_stack(parent,width)
	var tint:=ARCHIVE_WIN if bool(item["won"]) else ARCHIVE_LOSS
	_archive_text(ui,score,str(item["score"]),25,ARCHIVE_INK,true,0.0,true)
	_archive_chip(ui,score,("ПОБЕДА" if item["won"] else "ПОРАЖЕНИЕ") if ru else ("WIN" if item["won"] else "LOSS"),tint)

static func _archive_stat(ui,parent: Control,caption: String,value: String,width: float,tint: Color=ARCHIVE_INK,compact: bool=false) -> void:
	var box:=_archive_stack(parent,width,compact)
	if compact: _archive_text(ui,box,caption,10,ARCHIVE_MUTED,true,0.0,true)
	_archive_text(ui,box,value,15,tint,true,0.0,true)

static func _archive_elo(ui,parent: Control,item: Dictionary,ru: bool,compact: bool) -> void:
	var box:=_archive_stack(parent,58.0 if compact else 100.0,compact)
	var elo:=int(item["elo"])
	var delta:=int(item["delta"])
	var tint:=ARCHIVE_WIN if delta>0 else ARCHIVE_LOSS if delta<0 else ARCHIVE_MUTED
	_archive_text(ui,box,str(elo)+(" ELO" if compact else ""),15,ARCHIVE_INK,true,0.0,true)
	_archive_chip(ui,box,"%+d ELO"%delta if not compact else "%+d"%delta,tint)

static func _archive_match_row(ui,parent: Control,item: Dictionary,index: int,wide: bool,ru: bool) -> void:
	var timed:=MatchDetails.timed_entry(ui.career,"you",item)
	var map_name:=str(item["map"]).strip_edges().to_upper()
	if wide:
		_archive_wide_row(ui,parent,item,timed,index,ru,map_name)
		return
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	var main: Control=row
	if not wide: main=_archive_stack(row,0.0,true)
	var identity:=HBoxContainer.new()
	identity.add_theme_constant_override("separation",6)
	if wide:
		identity.custom_minimum_size.x=172
	else:
		identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	main.add_child(identity)
	var image:=ArchiveArt.view(ArchiveArt.map_art(map_name) if map_name in ArchiveArt.MAPS else null,Vector2(82,48) if wide else Vector2(70,46))
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	identity.add_child(image)
	var map_info:=_archive_stack(identity,0.0,true)
	_archive_text(ui,map_info,map_name,16,ARCHIVE_INK,true)
	_archive_text(ui,map_info,"#%d"%int(item["number"]),11,ARCHIVE_MUTED)
	var opponent: VBoxContainer
	if wide:
		opponent=_archive_stack(row,158,true)
	else:
		opponent=map_info
	_archive_text(ui,opponent,str(item["opponent"]),14,ARCHIVE_INK,true)
	if wide:
		_archive_text(ui,opponent,MatchDate.display_lines(timed,ru),11,ARCHIVE_MUTED,false,0.0,false,true)
		_archive_score(ui,row,item,ru,104)
	else:
		_archive_score(ui,identity,item,ru,86)
		_archive_text(ui,main,MatchDate.display_lines(timed,ru),11,ARCHIVE_MUTED,false,0.0,false,true)
	var metrics: Control=row
	if not wide:
		metrics=_row(main,4)
		metrics.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var rating:=float(item["rating"])
	var rating_tint:=ARCHIVE_WIN if rating>=1.15 else ARCHIVE_LOSS if rating<0.85 else ARCHIVE_GOLD
	_archive_stat(ui,metrics,"K / D / A","%d / %d / %d"%[int(item["kills"]),int(item["deaths"]),int(item["assists"])],88 if wide else 65,ARCHIVE_INK,not wide)
	_archive_stat(ui,metrics,"ADR","%.1f"%float(item["adr"]),54 if wide else 43,ARCHIVE_BLUE,not wide)
	_archive_stat(ui,metrics,"RATING","%.2f"%rating,64 if wide else 48,rating_tint,not wide)
	_archive_elo(ui,metrics,item,ru,not wide)
	MatchDetails.wrap(ui,parent,row,{"id":"you","name":ui.career.get("player_name","You")},timed,index,70.0 if wide else 116.0)
	var hit:=parent.get_child(parent.get_child_count()-1) as Button
	_archive_row_style(hit,index,ARCHIVE_WIN if bool(item["won"]) else ARCHIVE_LOSS)
	hit.tooltip_text+= "\n"+map_name+" · "+str(item["opponent"])

# History controls are ephemeral: live clock/settlement refreshes, resizing
# and detail navigation rebuild them. Keep only UI choices on this scene,
# never in career data. Stable account identity prevents cross-account reuse.
static func _history_filter_state(ui) -> Dictionary:
	var accounts: Dictionary=ui.career.get("faceit_accounts",{}) if ui.career.get("faceit_accounts") is Dictionary else {}
	var active:=str(accounts.get("active",""))
	var own: Dictionary=accounts.get("own",{}) if accounts.get("own") is Dictionary else {}
	var record: Dictionary=own.get(active,{}) if own.get(active) is Dictionary else {}
	var identity: Array=[active,str(record.get("account_uid",""))]
	var state: Dictionary=ui.get_meta(HISTORY_FILTER_STATE,{})
	if state.get("account",[])!=identity:
		state={"account":identity,"query":"","map":"","outcome":0,"sort":0,"page":0}
		ui.set_meta(HISTORY_FILTER_STATE,state)
	return state

static func _faceit_match_archive(ui,parent: Control,archive: Array) -> int:
	var ru: bool=ui.ui_language=="ru"
	var wide:=HistoryB.roomy(ui)
	var state:=_history_filter_state(ui)
	var root:=VBoxContainer.new()
	root.name="FaceitMatchArchive"
	HistoryB.exact(root)
	root.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation",7)
	parent.add_child(root)
	var total:=archive.size()
	HistoryB.summary(ui,root,archive,wide)
	var panel:=root
	if archive.is_empty():
		var legacy: Array=ui.career.get("faceit_history",[])
		_archive_text(ui,panel,("Детальные матчи пока недоступны" if ru else "No detailed matches yet") if not legacy.is_empty() else ("Сыграй первый матч" if ru else "Play your first match"),20,ARCHIVE_INK,true)
		_archive_text(ui,panel,("Старые результаты доступны ниже." if ru else "Older results are available below.") if not legacy.is_empty() else ("Здесь появятся результаты, рейтинг и статистика." if ru else "Results, rating and statistics will appear here."),13,ARCHIVE_MUTED,false,0.0,false,true)
		if legacy.is_empty():
			var play: Button=ui._button("К матчмейкингу" if ru else "Go to matchmaking",Callable(ui,"_faceit_open_play"),true)
			play.disabled=ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running
			panel.add_child(play)
		return 0
	var title:=_row(panel,8)
	title.custom_minimum_size.y=26
	var heading:=HistoryB.label("Все матчи",22,HistoryB.INK,true)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.add_child(heading)
	var status:=HistoryB.label("",13,HistoryB.MUTED,true)
	status.name="ArchiveFoundCount"
	title.add_child(status)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var filters: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	filters.add_theme_constant_override("separation",10)
	panel.add_child(filters)
	var search:=LineEdit.new()
	search.name="ArchiveSearch"
	search.placeholder_text="Поиск карты, соперника или #матча" if ru else "Search map, opponent or #match"
	search.clear_button_enabled=true
	search.text=str(state.get("query",""))
	var search_panel:=HistoryB.search_box(filters,search)
	search_panel.size_flags_stretch_ratio=700
	var selectors: Control=filters
	if not wide:
		var grid:=GridContainer.new()
		grid.columns=2
		grid.add_theme_constant_override("h_separation",10)
		grid.add_theme_constant_override("v_separation",8)
		grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		filters.add_child(grid)
		selectors=grid
	var map_names: Array[String]=[]
	for item in archive:
		var map_name:=str(item["map"]).strip_edges().to_upper()
		if not map_names.has(map_name): map_names.append(map_name)
	# The archive can roll over while time runs; preserve a previously chosen
	# map by name even if its final record aged out. The list then shows no
	# results instead of silently broadening to all maps.
	var previous_map:=str(state.get("map",""))
	if not previous_map.is_empty() and not map_names.has(previous_map): map_names.append(previous_map)
	map_names.sort()
	var map_options: Array=["Все карты" if ru else "All maps"]
	map_options.append_array(map_names)
	var maps:=_archive_option(selectors,map_options)
	HistoryB.field(maps)
	maps.size_flags_stretch_ratio=290
	maps.name="ArchiveMapFilter"
	maps.select(map_names.find(previous_map)+1 if not previous_map.is_empty() else 0)
	var result:=_archive_option(selectors,["Все исходы","Победы","Поражения"] if ru else ["All results","Wins","Losses"])
	HistoryB.field(result)
	result.size_flags_stretch_ratio=280
	result.name="ArchiveResultFilter"
	result.select(clampi(int(state.get("outcome",0)),0,result.item_count-1))
	var sort:=_archive_option(selectors,["Сначала новые","Сначала старые","Рейтинг ↓","ADR ↓","Δ ELO ↓"] if ru else ["Newest first","Oldest first","Rating ↓","ADR ↓","ELO gain ↓"])
	HistoryB.field(sort)
	sort.size_flags_stretch_ratio=310
	sort.name="ArchiveSort"
	sort.select(clampi(int(state.get("sort",0)),0,sort.item_count-1))
	var reset_button:=Button.new()
	reset_button.name="ArchiveReset"
	reset_button.text="Сброс" if ru else "Reset"
	HistoryB.field(reset_button)
	reset_button.add_theme_font_override("font",HistoryB.BOLD)
	reset_button.size_flags_stretch_ratio=244
	selectors.add_child(reset_button)
	var list:=VBoxContainer.new()
	list.add_theme_constant_override("separation",5)
	panel.add_child(list)
	var rebuild:=func(reset: bool):
		if not is_instance_valid(list): return
		state["query"]=search.text
		state["map"]=map_names[maps.selected-1] if maps.selected>0 else ""
		state["outcome"]=result.selected
		state["sort"]=sort.selected
		if reset: state["page"]=0
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		var matches: Array[int]=[]
		var needle:=search.text.strip_edges().to_lower()
		for i in range(total-1,-1,-1):
			var item: Dictionary=archive[i]
			if maps.selected>0 and str(item["map"]).strip_edges().to_upper()!=map_names[maps.selected-1]: continue
			if result.selected==1 and not bool(item["won"]): continue
			if result.selected==2 and bool(item["won"]): continue
			if not needle.is_empty() and not (str(item["opponent"]).to_lower().contains(needle) or ("#%d"%int(item["number"])).contains(needle) or str(item["map"]).to_lower().contains(needle)): continue
			matches.append(i)
		if sort.selected==1:
			matches.reverse()
		elif sort.selected>=2:
			var field: String=["rating","adr","delta"][sort.selected-2]
			matches.sort_custom(func(a: int,b: int) -> bool:
				var av:=float(archive[a][field])
				var bv:=float(archive[b][field])
				return a>b if av==bv else av>bv)
		status.text=("НАЙДЕНО %d ИЗ %d" if ru else "%d OF %d")%[matches.size(),total]
		status.tooltip_text="Нажми на строку, чтобы открыть матч" if ru else "Select a row to open the match"
		if matches.is_empty():
			state["page"]=0
			_archive_text(ui,list,"Нет матчей по выбранным фильтрам" if ru else "No matches for these filters",16,ARCHIVE_MUTED,true,0.0,false,true)
			return
		var pager:=ArchivePages.new()
		list.add_child(pager)
		var page_size:=7 if wide else 5
		pager.setup(matches.size(),page_size,func(body: VBoxContainer,first: int,last: int):
			for position in range(first,last):
				var i: int=matches[position]
				HistoryB.match_row(ui,body,archive[i],i,wide))
		if int(state["page"])>0: pager.select_page(int(state["page"]))
		var shown:=HistoryB.pager(pager,matches.size(),page_size)
		shown.text="Показано %d из %d"%[mini(page_size,matches.size()-pager.page*page_size),matches.size()]
		state["page"]=pager.page
		var remember:=func():
			state["page"]=pager.page
			shown.text="Показано %d из %d"%[mini(page_size,matches.size()-pager.page*page_size),matches.size()]
		pager.previous.pressed.connect(remember)
		pager.next.pressed.connect(remember)
	search.text_changed.connect(func(_value: String): rebuild.call(true))
	for option in [maps,result,sort]:
		option.item_selected.connect(func(_index: int): rebuild.call(true))
	reset_button.pressed.connect(func():
		search.text=""
		maps.select(0)
		result.select(0)
		sort.select(0)
		rebuild.call(true))
	rebuild.call(false)
	return total

# Shared entry point; only the FACEIT presentation is replaced.
static func build_match_archive(ui,parent: Control,return_page: String="STATS") -> int:
	var archive := Schema.detailed_archive(ui.career.get("match_archive", []))
	if return_page=="FACEIT": return _faceit_match_archive(ui,parent,archive)
	var history_card: VBoxContainer = ui._card(parent, "MATCH ARCHIVE", "LAST 200 DETAILED MATCHES / NEWEST FIRST", 0)
	var history_table := _grid(history_card, 10)
	_cells(ui, history_table, ["MATCH", "MAP", "OPPONENT", "RESULT", "SCORE", "K / D / A", "ADR", "RATING", "ELO", "CHANGE"], MUTED, true)
	var page_size := 7 if ui.get_viewport_rect().size.y<820.0 else (10 if ui.get_viewport_rect().size.y<1000.0 else 12)
	var pages := maxi(1, ceili(float(archive.size()) / float(page_size)))
	ui.stats_page = clampi(int(ui.stats_page), 0, pages-1)
	var first := archive.size() - 1 - int(ui.stats_page) * page_size
	for i in range(first, maxi(-1, first-page_size), -1):
		var item: Dictionary = archive[i]
		_cells(ui, history_table, ["#%d" % int(item["number"]), item["map"], item["opponent"], "WIN" if item["won"] else "LOSS", item["score"], "%d / %d / %d" % [int(item["kills"]), int(item["deaths"]), int(item["assists"])], "%.1f" % float(item["adr"]), "%.2f" % float(item["rating"]), str(int(item["elo"])), "%+d" % int(item["delta"])], GREEN if item["won"] else RED,false,"",false,false,"",-1,0,item)
	if archive.is_empty():
		history_card.add_child(ui._label("Play a match to unlock detailed statistics.", 14, MUTED, false))
	var nav := _row(history_card)
	var prev: Button = ui._button("PREVIOUS", func():
		ui.stats_page -= 1
		ui._show_page(return_page), false)
	prev.disabled = int(ui.stats_page) == 0
	nav.add_child(prev)
	nav.add_child(ui._label(ui._t("PAGE %d / %d") % [int(ui.stats_page)+1, pages], 12, MUTED, true))
	var next: Button = ui._button("NEXT", func():
		ui.stats_page += 1
		ui._show_page(return_page), false)
	next.disabled = int(ui.stats_page) >= pages-1
	nav.add_child(next)
	return archive.size()

static func scoreboard_value(p: Dictionary, key: String, rounds: int) -> float:
	match key:
		"K/D":
			return float(p["kills"]) / float(p["deaths"]) if int(p["deaths"]) > 0 else -1.0
		"ADR":
			return float(p["damage"]) / maxf(1.0, rounds)
		"HS %":
			return 100.0 * float(p["headshots"]) / float(p["kills"]) if int(p["kills"]) > 0 else -1.0
		"KAS %":
			return 100.0 * float(p["kas"]) / maxf(1.0, rounds)
		_:
			return float(p.get(key.to_lower(), 0.0))

static func sorted_team(players: Array, team_id: int, key: String, ascending: bool, rounds: int) -> Array:
	var team: Array = players.filter(func(p: Dictionary) -> bool: return int(p["team"]) == team_id)
	team.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var av := scoreboard_value(a, key, rounds)
		var bv := scoreboard_value(b, key, rounds)
		if av < 0.0 or bv < 0.0:
			if av != bv:
				return av >= 0.0
		if av != bv:
			return av < bv if ascending else av > bv
		if int(a["kills"]) != int(b["kills"]):
			return int(a["kills"]) > int(b["kills"])
		if int(a.get("damage", 0)) != int(b.get("damage", 0)):
			return int(a.get("damage", 0)) > int(b.get("damage", 0))
		if int(a["deaths"]) != int(b["deaths"]):
			return int(a["deaths"]) < int(b["deaths"])
		if int(a.get("assists", 0)) != int(b.get("assists", 0)):
			return int(a.get("assists", 0)) > int(b.get("assists", 0))
		return str(a["id"]) < str(b["id"]))
	return team

static func build_scoreboard(ui, parent: Control, result: Dictionary) -> void:
	var players: Array = result.get("scoreboard", [])
	if players.size() != 10:
		return
	for row in players:
		if not Schema.valid_scoreboard_row(row):
			return
	var rounds: Array = result.get("rounds", [])
	var mvp_index := RatingPanel.match_mvp_index(result,players.size(),rounds.size())
	var mvp_id := str(players[mvp_index]["id"]) if mvp_index >= 0 and mvp_index < players.size() else ""
	var version:=RatingPanel.version(result)
	var card: VBoxContainer = ui._card(parent, "MATCH SCOREBOARD", "%s  ·  %d ROUNDS  ·  RATING %s" % [result.get("map", ""), rounds.size(),str(version)+".0" if version>0 else "—"], 0)
	var parties:=MatchParties.index(result,players,ui.ui_language=="ru")
	var own: Dictionary = players[0]
	var parts:=RatingPanel.evidence(own,rounds.size())
	RatingPanel.build(card,own,parts,rounds.size(),ui.ui_language=="ru",mvp_index==0)
	var controls := _row(card)
	controls.add_child(ui._label("SORT BY", 11, MUTED, true))
	var sort_picker := _picker(ui, controls, ["RATING", "KILLS", "DEATHS", "ASSISTS", "K/D", "ADR", "HS %", "KAS %", "MULTI"], ui.scoreboard_sort, func(value: String):
		ui.scoreboard_sort = value
		ui.scoreboard_ascending = false
		ui._show_page(ui.active_page))
	sort_picker.add_theme_font_override("font",TableText.overlay_font())
	sort_picker.custom_minimum_size = Vector2(166,36)
	var direction: Button = ui._button("↑ По возрастанию" if ui.scoreboard_ascending else "↓ По убыванию", func():
		ui.scoreboard_ascending = not ui.scoreboard_ascending
		ui._show_page(ui.active_page), false)
	direction.name = "MatchScoreDirection"
	direction.add_theme_font_override("font",TableText.overlay_font(true))
	direction.custom_minimum_size = Vector2(205,36)
	direction.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	controls.add_child(direction)
	for team_id in range(2):
		var score: int = int(result["our_score"] if team_id == 0 else result["enemy_score"])
		var team_title := "ВАША КОМАНДА" if team_id == 0 else str(result.get("opponent", "СОПЕРНИКИ"))
		var opponent_score:=int(result["enemy_score"] if team_id==0 else result["our_score"])
		var heading:=_row(card)
		var heading_text: Label=ui._label(ui._t("%s  ·  %d ROUNDS WON")%[team_title,score],14,ResultBadge.tint(ResultBadge.outcome(score,opponent_score)),true)
		heading_text.add_theme_font_override("font",TableText.overlay_font(true))
		heading_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		heading.add_child(heading_text)
		ResultBadge.make(heading,score,opponent_score,ui.ui_language=="ru")
		var table := _grid(card, 11)
		table.set_meta("scoreboard",true)
		table.add_theme_constant_override("h_separation", 8)
		_cells(ui, table, ["PLAYER", "ROLE", "K", "D", "A", "K/D", "ADR", "HS %", "KAS %", "2K+", "RATING"], MUTED, true)
		for p in sorted_team(players, team_id, ui.scoreboard_sort, ui.scoreboard_ascending, rounds.size()):
			var snapshot := LevelBadge.snapshot(result.get("lobby",{}),str(p["id"]))
			table.set_meta("recorded_club",ClubBadge.recorded(p,result.get("lobby",{})))
			var display_name := MatchParties.prefix(parties.get(str(p["id"]),{})) + str(p["name"]) + (" ★" if str(p["id"]) == mvp_id else "") + (" (ВЫ)" if p["id"] == "you" else "")
			_cells(ui, table, [display_name, p["role"], str(int(p["kills"])), str(int(p["deaths"])), str(int(p["assists"])), Stats.ratio(p["kills"], p["deaths"]), "%.1f" % scoreboard_value(p, "ADR", rounds.size()), Stats.percent(p["headshots"], p["kills"]), Stats.percent(p["kas"], rounds.size()), str(int(p["multi"])), "%.2f" % float(p["rating"])], GREEN if p["id"] == "you" else WHITE, false, str(p["id"]), bool(p.get("potential_account_buyer", false)), bool(p.get("potential_smurf", false)), Attributes.match_prospect(result.get("lobby",{}),str(p["id"])), int(snapshot.get("elo",-1)), int(snapshot.get("rank",0)),{},RankedGrief.label(p,ui.ui_language=="ru"),RankedGrief.tooltip(p,ui.ui_language=="ru"))
	card.add_child(ui._label("★ MVP · KAS: kill, assist or survival · 2K+: multi-kill rounds · —: no denominator", 10, MUTED, false))
