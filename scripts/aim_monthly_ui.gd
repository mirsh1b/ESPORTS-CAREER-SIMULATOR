extends RefCounted
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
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
const COLUMN_W := {"rank":30.0,"name":80.0,"elo":60.0,"played":58.0,"wins":33.0,"losses":33.0,"winrate":74.0,"prize":58.0}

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

static func build(ui,page: Control) -> void:
	var skin: Script = load("res://scripts/aim_hub_ui.gd")
	var s := Monthly.state(ui.career)
	var active: Dictionary = s["active"]
	var sections: Array = ["Текущий месяц","Призы и правила","Архив"]
	var selected := clampi(int(ui.get_meta("aim_monthly_view",0)),0,2)
	var tabs: HBoxContainer=skin.row(page,8)
	var heading: Label=skin.strong_label(["Ладдер месяца","Призы и правила","Архив ладдера"][selected],25,WHITE)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	tabs.add_child(heading)
	for i in range(sections.size()):
		var button: Button=skin.action(tabs,str(sections[i]),_navigate.bind(ui,"aim_monthly_view",i),false,i==selected,34)
		button.name="AimMonthlyView%d"%i
		button.custom_minimum_size.x=[173,185,112][i]
		button.size_flags_horizontal=Control.SIZE_SHRINK_END
		button.tooltip_text=["Открыть текущий рейтинг","Посмотреть призовой фонд и правила","Открыть итоги завершённых месяцев"][i]
	match selected:
		1: _rules(ui,page,skin,active,s)
		2: _archive(ui,page,skin,s)
		_: _current(ui,page,skin,active,s)

static func _current(ui,page: Control,skin: Script,active: Dictionary,s: Dictionary) -> void:
	var ranks := Monthly.standings(active)
	var own := Monthly.own_rank(ranks)
	var days := maxi(0,int(active["end"])-int(ui.career.get("day",1))+1)
	var strip: VBoxContainer=skin.panel(page,"",EDGE,DARK,10)
	strip.name="AimMonthlyArchiveShortcut"
	var summary: HBoxContainer=skin.row(strip,12)
	for entry in [["Текущий месяц",Dates.month_title(int(active["start"]),ui.ui_language),ORANGE],["Участники",str(ranks.size()),WHITE],["Рейтинговые дуэли",str(int(active["matches"])),WHITE],["Дней до конца",str(days),ORANGE]]:
		var metric: VBoxContainer=skin.column(summary,2)
		metric.add_child(skin.label(entry[0],14,MUTED))
		metric.add_child(skin.strong_label(entry[1],24,entry[2]))
	var archive_button: Button=skin.action(summary,"Прошлые месяцы  →",_navigate.bind(ui,"aim_monthly_view",2),false,false,39)
	archive_button.name="AimMonthlyOpenArchive"
	Workspace.fit_flow_button(archive_button)
	archive_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	archive_button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if int(active["tracked_from"])>int(active["start"]):
		var note: Label = skin.label("В этом сохранении учёт начался с игрового дня %d. Более ранние дуэли не восстанавливаются."%int(active["tracked_from"]),12,MUTED,true)
		page.add_child(note)
	var wide: bool = ui.get_viewport_rect().size.x>=1060.0
	var content: Control = skin.row(page,10) if wide else skin.column(page,8)
	var board: VBoxContainer = skin.panel(content,"",EDGE,DARK,10)
	board.name = "AimMonthlyTable"
	board.get_parent().size_flags_stretch_ratio = 2.03
	var context: Dictionary=skin.ladder_context(ui.career)
	_table(ui,board,skin,ranks,"aim_monthly_page",false,int(active["start"]),{},context)
	var side: VBoxContainer=skin.column(content,10)
	var personal: VBoxContainer=skin.panel(side,"Твой месяц",EDGE,DARK,12)
	_personal(ui,personal,skin,ranks,own,int(s["earned"].get("you",0)))
	var prizes: VBoxContainer=skin.panel(side,"Призовой фонд",EDGE,DARK,12)
	_prize_panel(ui,prizes,skin,days,int(active["end"])-int(active["start"])+1,ranks,context)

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

static func _width(ui,base: float,closed: bool) -> float:
	var width := Workspace.workspace_size(ui).x
	var factor := clampf(width/1080.0,1.0,1.85)
	return base*(clampf(width/1280.0,1.0,1.40) if closed else factor)

# Count logical row space after the shell, header, own-player row and pager.
# Monitor pixels are not Godot control units at the native 100% baseline.
static func visible_rows(ui,closed: bool) -> int:
	var height := Workspace.workspace_size(ui).y
	return clampi(floori((height-(564.0 if closed else 478.0))/54.0),4,7 if closed else 10)

static func _cell(ui,skin: Script,parent: Control,value: String,width: float,color: Color,closed: bool,expand: bool=false) -> Label:
	var cell: Label = skin.cell(parent,value,_width(ui,width,closed),color,expand)
	cell.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	cell.add_theme_font_size_override("font_size",16)
	if not expand: cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return cell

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

static func _sort_header(ui,skin: Script,parent: Control,title: String,metric: String,closed: bool,active: bool,descending: bool,apply: Callable) -> void:
	var node_name := "AimMonthlyColumnSort_"+metric
	var caption := title
	if active: caption+=" ↓" if descending else " ↑"
	var next_descending := not descending if active else metric!="rank"
	var control: Button=skin.action(parent,caption,apply.bind(metric,next_descending,node_name),false,active,25)
	control.name=node_name
	control.custom_minimum_size.x=_width(ui,COLUMN_W[metric],closed)
	control.size_flags_horizontal=Control.SIZE_FILL
	control.add_theme_font_size_override("font_size",14)
	control.add_theme_color_override("font_color",ORANGE if active else MUTED)
	control.add_theme_stylebox_override("normal",skin._flat(ACTIVE if active else INPUT,4,0,2))
	control.add_theme_stylebox_override("hover",skin._flat(ALT,4,0,2))
	control.add_theme_stylebox_override("pressed",skin._flat(ACTIVE,4,0,2))
	control.add_theme_stylebox_override("hover_pressed",skin._flat(ACTIVE,4,0,2))
	var current := " · сейчас по убыванию" if descending else " · сейчас по возрастанию"
	var order := "По убыванию" if next_descending else "По возрастанию"
	var label := str(SORT_LABELS[SORT_IDS.find(metric)])
	control.accessibility_name="Сортировать: "+label+(current if active else "")
	control.tooltip_text=control.accessibility_name+"\nНажать: "+order

static func _table(ui,board: Control,skin: Script,ranks: Array,key: String,closed: bool,start: int,archive: Dictionary = {},context: Dictionary = {}) -> void:
	board.add_theme_constant_override("separation",4)
	var header: VBoxContainer = skin.column(board,6)
	var sort_key:=str(ui.get_meta("aim_monthly_sort","elo"))
	if not SORT_IDS.has(sort_key): sort_key="elo"
	var descending:=bool(ui.get_meta("aim_monthly_sort_desc",true))
	var display_rows:=_sorted_rows(ranks,sort_key,descending,closed,archive)
	var own_display_index:=_display_index(display_rows,"you")
	var own:=int(display_rows[own_display_index]["_monthly_rank"]) if own_display_index>=0 else 0
	var apply := func(metric: String,desc: bool,focus_name: String): _apply_sort(ui,key,metric,desc,focus_name)
	var controls: HBoxContainer=skin.row(header,8)
	controls.name="AimMonthlySortToolbar"
	var count_label: Label=skin.strong_label("Итоги  ·  "+Dates.month_title(start,ui.ui_language) if closed else "Рейтинг дуэлянтов",20,WHITE)
	count_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	count_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	controls.add_child(count_label)
	var sort_caption: Label=skin.fixed_label("Сортировать по",14,MUTED)
	sort_caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	controls.add_child(sort_caption)
	var sort_picker := OptionButton.new()
	sort_picker.name="AimMonthlySort"
	sort_picker.tooltip_text="Выбери показатель здесь или нажми заголовок столбца"
	sort_picker.accessibility_name="Показатель сортировки рейтинга дуэлянтов"
	for sort_label in SORT_LABELS: sort_picker.add_item(sort_label)
	sort_picker.select(SORT_IDS.find(sort_key))
	sort_picker.custom_minimum_size=Vector2(184,36)
	sort_picker.size_flags_horizontal=Control.SIZE_SHRINK_END
	sort_picker.add_theme_stylebox_override("normal",skin.surface(ALT,EDGE,6))
	sort_picker.add_theme_stylebox_override("hover",skin.surface(ALT,ORANGE,6))
	sort_picker.add_theme_stylebox_override("pressed",skin.surface(ACTIVE,ORANGE,6))
	sort_picker.add_theme_color_override("font_color",WHITE)
	sort_picker.add_theme_color_override("font_hover_color",WHITE)
	sort_picker.add_theme_color_override("font_pressed_color",WHITE)
	sort_picker.add_theme_font_size_override("font_size",15)
	sort_picker.item_selected.connect(func(index: int):
		var metric := str(SORT_IDS[index])
		apply.call(metric,metric!="rank","AimMonthlySort"))
	controls.add_child(sort_picker)
	var direction: Button=skin.action(controls,"↓" if descending else "↑",apply.bind(sort_key,not descending,"AimMonthlySortDirection"),false,true,32)
	direction.name="AimMonthlySortDirection"
	direction.custom_minimum_size.x=40
	direction.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	direction.tooltip_text="Сменить порядок на возрастающий" if descending else "Сменить порядок на убывающий"
	direction.accessibility_name=direction.tooltip_text
	var column_shell: VBoxContainer=skin.panel(header,"",INPUT,INPUT,4)
	column_shell.name="AimMonthlyColumnHeader"
	var hr: HBoxContainer=skin.row(column_shell,7)
	hr.custom_minimum_size.y=25
	for spec in [["#","rank"],["Игрок","name"],["Elo","elo"],["Дуэли","played"],["В","wins"],["П","losses"],["Винрейт","winrate"],["Приз","prize"]]:
		var metric := str(spec[1])
		if metric=="name":
			var heading_cell:=_cell(ui,skin,hr,str(spec[0]),COLUMN_W[metric],MUTED,closed,true)
			heading_cell.add_theme_font_size_override("font_size",14)
		else:
			_sort_header(ui,skin,hr,str(spec[0]),metric,closed,sort_key==metric,descending,apply)
	var count := display_rows.size()
	var page_size := visible_rows(ui,closed)
	var pages := maxi(1,ceili(float(count)/float(page_size)))
	var current := clampi(int(ui.get_meta(key,0)),0,pages-1)
	ui.set_meta(key,current)
	var first := current*page_size
	var last := mini(count,(current+1)*page_size)
	for i in range(first,last):
		var data: Dictionary=display_rows[i]
		var official_rank:=int(data.get("_monthly_rank",i+1))
		_table_row(ui,board,skin,data,official_rank,closed,start,context)
	if own==0 and not closed:
		_table_row(ui,board,skin,{"id":"you","name":str(ui.career.get("player_name","PLAYER")),"elo":0,"played":0,"wins":0,"losses":0},0,false,start,context)
	elif own>0 and own_display_index>=0 and (own_display_index<first or own_display_index>=last):
		_table_row(ui,board,skin,display_rows[own_display_index],own,closed,start,context)
	if count==0:
		var wait: VBoxContainer=skin.column(board,14)
		wait.custom_minimum_size.y=218 if closed else 312
		wait.alignment=BoxContainer.ALIGNMENT_CENTER
		var caption: Label=skin.strong_label("В этом месяце не было рейтинговых дуэлей" if closed else "Ладдер ждёт первых результатов",22,WHITE,true)
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		wait.add_child(caption)
		var description: Label=skin.label("Призы не распределялись." if closed else "Результат появится здесь после первой рейтинговой дуэли. Кубки и дружеские встречи не учитываются.",16,MUTED,true)
		description.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		wait.add_child(description)
		if not closed:
			var start_duel: Button=skin.action(wait,"Перейти к дуэлям  →",Callable(ui,"_aim_switch_tab").bind("DUELS"),true,false,45)
			start_duel.name="AimMonthlyOpenDuels"
			start_duel.custom_minimum_size.x=248
			start_duel.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		return
	var pager: HBoxContainer=skin.row(board,8)
	var marker: Label=skin.label("%d–%d из %d"%[first+1,last,count] if count>0 else "Нет участников",15,MUTED)
	marker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	marker.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	pager.add_child(marker)
	if own>0 and own_display_index>=0:
		var mine_page:=floori(float(own_display_index)/page_size)
		var mine: Button=skin.action(pager,"Моё место  →",_navigate.bind(ui,key,mine_page),false,true,36)
		mine.name="AimMonthlyMyRank"
		mine.custom_minimum_size.x=146
		mine.size_flags_horizontal=Control.SIZE_SHRINK_END
		mine.disabled=own_display_index>=first and own_display_index<last
	var prev: Button=skin.action(pager,"‹",_navigate.bind(ui,key,current-1),false,false,36)
	prev.name="AimMonthlyPrevious"
	prev.tooltip_text="Предыдущая страница"
	prev.disabled=current==0
	pager.add_child(skin.fixed_label("%d / %d"%[current+1,pages],15,WHITE,76))
	var next: Button=skin.action(pager,"›",_navigate.bind(ui,key,current+1),false,false,36)
	next.name="AimMonthlyNext"
	next.tooltip_text="Следующая страница"
	next.disabled=current>=pages-1
	for arrow in [prev,next]:
		arrow.custom_minimum_size.x=46
		arrow.size_flags_horizontal=Control.SIZE_SHRINK_END
		arrow.add_theme_font_size_override("font_size",21)
	board.add_child(skin.label("Архив доступен только для чтения. Сортировка не меняет место и приз." if closed else "Порядок мест: Elo, затем винрейт, число дуэлей и ID. Сортировка меняет только порядок строк.",14,MUTED,true))

static func _table_row(ui,board: Control,skin: Script,data: Dictionary,rank: int,closed: bool,start: int,context: Dictionary) -> void:
	var own:=str(data["id"])=="you"
	var color:=_ink(rank)
	var fill:=ACTIVE if own else (ALT.lerp(color,0.055) if rank in [1,2,3] else (ALT if rank%2==0 else DARK))
	var frame: VBoxContainer=skin.panel(board,"",fill,fill,4)
	var tile: StyleBoxFlat=skin._flat(fill,6,6,4)
	if own:
		tile.border_color=ORANGE
		tile.border_width_left=3
	frame.get_parent().add_theme_stylebox_override("panel",tile)
	var r: HBoxContainer=skin.row(frame,7)
	r.custom_minimum_size.y=41
	var rank_slot:=CenterContainer.new()
	rank_slot.custom_minimum_size.x=_width(ui,COLUMN_W["rank"],closed)
	rank_slot.add_child(Badge.create(rank,own,36))
	r.add_child(rank_slot)
	var person: HBoxContainer=skin.row(r,10 if closed else 8)
	person.custom_minimum_size.x=_width(ui,COLUMN_W["name"],closed)
	skin.avatar(person,ui,str(data["id"]),36)
	var link: Button
	if closed:
		# Monthly archives do not snapshot the club or FACEIT level.
		link=skin.profile_link(ui,person,str(data["id"]),str(data["name"]),17,ORANGE if own else WHITE)
		link.add_theme_font_override("font",skin.BOLD)
	else:
		link=skin.ladder_identity(ui,person,str(data["id"]),str(data["name"]),17,ORANGE if own else WHITE,context)
	link.tooltip_text+=" · Рейтинг месяца" if closed else "\nРейтинг месяца"
	var elo_label:=_cell(ui,skin,r,_stat_text(_stat_value(data,"elo")),COLUMN_W["elo"],ORANGE if own else WHITE,closed)
	elo_label.add_theme_font_override("font",skin.BOLD)
	elo_label.add_theme_font_size_override("font_size",18)
	var played: Variant=_stat_value(data,"played")
	_cell(ui,skin,r,_stat_text(played),COLUMN_W["played"],MUTED if played==null or played<5 else WHITE,closed)
	var wins: Variant=_stat_value(data,"wins")
	var losses: Variant=_stat_value(data,"losses")
	_cell(ui,skin,r,_stat_text(wins),COLUMN_W["wins"],WHITE,closed)
	_cell(ui,skin,r,_stat_text(losses),COLUMN_W["losses"],WHITE,closed)
	var fraction:=_win_fraction(data)
	var winrate_color:=MUTED
	if wins!=null and losses!=null: winrate_color=GREEN if wins>losses else (skin.RED if losses>wins else WHITE)
	var rate:=_cell(ui,skin,r,"—" if fraction.is_empty() else skin.winrate(fraction[0],fraction[1]),COLUMN_W["winrate"],winrate_color,closed)
	rate.add_theme_font_override("font",skin.BOLD)
	var prize: Variant=data.get("_monthly_prize")
	var has_prize: bool = prize!=null and prize>0
	var waiting: bool=closed and ui.career.get("aim_monthly",{}).get("pending",{}).has("%d:%s"%[start,str(data["id"])])
	var amount: String="$%d"%int(prize) if has_prize else "—"
	var label:=_cell(ui,skin,r,amount,COLUMN_W["prize"],MUTED if waiting or not has_prize else color,closed)
	if has_prize: label.add_theme_font_override("font",skin.BOLD)
	if waiting:
		label.mouse_filter=Control.MOUSE_FILTER_PASS
		label.tooltip_text="Выплата ожидается"

static func _rules(ui,page: Control,skin: Script,active: Dictionary,s: Dictionary) -> void:
	var wide: bool = ui.get_viewport_rect().size.x>=1060.0
	var content: Control = skin.row(page,10) if wide else skin.column(page,8)
	var rules: VBoxContainer = skin.panel(content,"Как считается рейтинг",EDGE,DARK,16)
	rules.get_parent().size_flags_stretch_ratio=1.5
	var specs := [
		["Какие дуэли учитываются","Засчитываются все завершённые рейтинговые карты. Кубки, денежные и товарищеские дуэли не входят."],
		["Отдельный Elo","Все начинают месяц с 0. Результат одной дуэли меняет Elo обоих участников по формуле месяца (K=32)."],
		["Как распределяются места","Сначала Elo, затем точный винрейт и количество дуэлей. Полное равенство разрешается по стабильному ID игрока."],
		["Когда приходят призовые","В начале следующего месяца пять лидеров получают призы. Если выплата отложена, это видно в архиве."],
		["Что сохраняется в новом месяце","Сбрасывается только месячная таблица. Общий AIM Elo и история сохраняются. В архиве сохраняются все записанные завершённые месяцы."]]
	for i in range(specs.size()):
		var box: VBoxContainer=skin.panel(rules,"",ALT,ALT,16)
		box.get_parent().size_flags_vertical=Control.SIZE_EXPAND_FILL
		var field: HBoxContainer=skin.row(box,18)
		field.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var number: Label=skin.fixed_label("%02d"%(i+1),25,ORANGE,48)
		number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		field.add_child(number)
		var copy: VBoxContainer=skin.column(field,5)
		copy.add_child(skin.strong_label(specs[i][0],19,WHITE,true))
		copy.add_child(skin.label(specs[i][1],16,MUTED,true))
	var right: VBoxContainer = skin.column(content,8)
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
	var strip: Control=skin.column(timeline,7) if ui.get_viewport_rect().size.x<1060.0 else skin.row(timeline,10)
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
	var count := 4 if ui.get_viewport_rect().size.x>=1500 else 3
	var first := clampi(index-1,0,maxi(0,archives.size()-count))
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
	var content: Control = skin.row(page,9) if ui.get_viewport_rect().size.x>=1060 else skin.column(page,8)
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
		var board: VBoxContainer = skin.panel(left,"",EDGE,DARK,10)
		board.name="AimMonthlyArchiveTable"
		_table(ui,board,skin,ranks,"aim_monthly_archive_page",true,start,selected)
	else:
		_podium(ui,left,skin,s,selected,ranks)
	var side: VBoxContainer = skin.column(content,10)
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
	var graphs: Control = skin.row(trends,6) if ui.get_viewport_rect().size.x>=1150 else skin.column(trends,5)
	var rank_box: VBoxContainer = skin.panel(graphs,"",INPUT,INPUT,8)
	rank_box.add_theme_constant_override("separation",2)
	rank_box.add_child(skin.strong_label("Место в рейтинге",16,WHITE,true))
	var rank_chart := HistoryChart.new()
	rank_chart.locale=ui.ui_language
	rank_chart.chart_height=162 if table_view else 130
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
	value_chart.chart_height=162 if table_view else 130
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
	var outcome: HBoxContainer = own_metrics if ui.get_viewport_rect().size.x>=1450.0 else skin.row(personal,5)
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
