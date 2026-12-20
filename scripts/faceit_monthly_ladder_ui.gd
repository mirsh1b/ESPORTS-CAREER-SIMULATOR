extends RefCounted
const RoleDisplay = preload("res://scripts/role_choice.gd")
const RoleWorld = preload("res://scripts/faceit_world.gd")
const L = preload("res://scripts/faceit_monthly_ladder.gd")
const Dates = preload("res://scripts/career_dates.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const Layout = preload("res://scripts/faceit_monthly_layout.gd")
const Art = preload("res://scripts/faceit_monthly_art.gd")

const REGULAR = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")

const FIELD := Color("#101319")
const PANEL := Color("#171c24")
const RAISED := Color("#202833")
const EDGE := Color("#2b3543")
const TEXT := Color("#f4f7fa")
const MUTED := Color("#a4b1c2")
const ORANGE := Color("#ff782d")
const BLUE := Color("#6db8ff")
const GREEN := Color("#77ddb0")
const RED := Color("#ff949c")
const GOLD := Color("#f5c568")
const MEDALS := [GOLD, Color("#c8d6e7"), Color("#e69c71")]

static func mode_ink(worldwide: bool) -> Color:
	return BLUE if worldwide else ORANGE

static func cash(amount: int) -> String:
	var raw:=str(maxi(0,amount))
	var out: String=""
	for i in range(raw.length()):
		if i>0 and (raw.length()-i)%3==0: out+=" "
		out+=raw.substr(i,1)
	return "$"+out

static func month_name(ui,key: int) -> String:
	var names: Array=["Январь","Февраль","Март","Апрель","Май","Июнь","Июль","Август","Сентябрь","Октябрь","Ноябрь","Декабрь"] if ui.ui_language=="ru" else ["January","February","March","April","May","June","July","August","September","October","November","December"]
	return "%s %d"%[names[posmod(key,12)],floori(float(key)/12.0)]

# FACEIT normalizes legacy panels after build. Keep these authored surfaces
# identical on first paint and when search results are replaced later.
static func skin(bg: Color, edge: Color, radius: int=8, x: int=0, y: int=0) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.set_meta("lobby_surface",true)
	s.bg_color=bg
	s.border_color=edge
	s.set_border_width_all(1 if edge.a>0 else 0)
	s.set_corner_radius_all(radius)
	s.content_margin_left=x
	s.content_margin_right=x
	s.content_margin_top=y
	s.content_margin_bottom=y
	return s

static func column(p: Control, gap: int=6) -> VBoxContainer:
	var v:=VBoxContainer.new()
	v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation",gap)
	p.add_child(v)
	return v

static func row(p: Control, gap: int=8) -> HBoxContainer:
	var h:=HBoxContainer.new()
	h.add_theme_constant_override("separation",gap)
	p.add_child(h)
	return h

static func panel(p: Control, bg: Color=PANEL, edge: Color=EDGE, x: int=12, y: int=10) -> VBoxContainer:
	var frame:=PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",skin(bg,edge,6,x,mini(y,7)))
	p.add_child(frame)
	return column(frame,6)

static func label(ui,p: Control,t: String,n: int=14,c: Color=TEXT,strong: bool=false) -> Label:
	var l: Label=ui._label(t,n,c,strong)
	l.text=t
	l.add_theme_font_override("font",BOLD if strong else REGULAR)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return l

# A table label reserves exactly its column, never a translated text width.
# Only nicknames/unusually long values may elide; retain the full tooltip.
static func cell(ui,p: Control,t: String,width: int,n: int=14,c: Color=TEXT,align: HorizontalAlignment=HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l:=label(ui,p,t,n,c,true)
	l.custom_minimum_size.x=width
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	l.clip_text=true
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.horizontal_alignment=align
	return l

static func section(ui,p: Control,mark: Art.Mark,heading: String,tint: Color) -> HBoxContainer:
	var h:=row(p,8)
	Art.make(h,mark,tint,20)
	var title:=label(ui,h,heading,18,TEXT,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return h

static func rule(p: Control, tint: Color=EDGE) -> void:
	var line:=ColorRect.new()
	line.color=tint
	line.custom_minimum_size.y=1
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_child(line)

static func meter(ui,p: Control,value: float,tint: Color,height: int=5) -> void:
	var bar: ProgressBar=ui._progress(clampf(value,0.0,100.0),tint)
	bar.custom_minimum_size.y=height
	bar.add_theme_stylebox_override("background",skin(Color("#303b49"),Color.TRANSPARENT,3))
	bar.add_theme_stylebox_override("fill",skin(tint,Color.TRANSPARENT,3))
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_child(bar)

static func focus_ring(tint: Color) -> StyleBoxFlat:
	var focus:=skin(Color.TRANSPARENT,tint.lightened(0.20),7)
	focus.draw_center=false
	focus.set_border_width_all(2)
	return focus

static func action_skin(b: Button,tint: Color,selected: bool=false) -> void:
	b.add_theme_font_override("font",BOLD)
	var normal:=skin(RAISED.lerp(tint,0.15 if selected else 0.0),tint if selected else EDGE,7,9,3)
	if selected: normal.border_width_bottom=3
	var pressed:=skin(RAISED.lerp(tint,0.26),tint,7,9,3)
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",skin(RAISED.lerp(tint,0.14),tint,7,9,3))
	b.add_theme_stylebox_override("pressed",pressed)
	b.add_theme_stylebox_override("hover_pressed",pressed)
	b.add_theme_stylebox_override("focus",focus_ring(tint))
	b.add_theme_stylebox_override("disabled",skin(FIELD,EDGE,7,9,3))
	b.add_theme_color_override("font_color",tint.lightened(0.20) if selected else TEXT)
	b.add_theme_color_override("font_disabled_color",MUTED)
	for state in ["font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,TEXT)

static func player(ui,p: Control,entry: Dictionary,extent: int,width: int,tint: Color,own_tag: bool=false) -> Button:
	var caption:=str(entry.get("name",""))+(" · ТЫ" if own_tag else "")
	var b: Button=ui._profile_button(str(entry.get("id","")),caption,extent,width,"FACEIT",true)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_constant_override("h_separation",6)
	b.add_theme_font_override("font",BOLD if own_tag else REGULAR)
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_stylebox_override("normal",skin(Color.TRANSPARENT,Color.TRANSPARENT,5))
	b.add_theme_stylebox_override("hover",skin(Color(tint,0.12),Color(tint,0.38),5))
	b.add_theme_stylebox_override("focus",focus_ring(tint))
	b.add_theme_color_override("font_color",tint if own_tag else TEXT)
	p.add_child(b)
	return b

static func rating(ui,p: Control,entry: Dictionary,width: int,tint: Color,px: int=16) -> void:
	var h:=row(p,4)
	h.custom_minimum_size.x=width
	h.alignment=BoxContainer.ALIGNMENT_CENTER
	if entry.is_empty() or not entry.has("elo"):
		cell(ui,h,"—",24,px,MUTED)
		return
	h.add_child(LevelBadge.make(int(entry["elo"]),ui.ui_language=="ru",32))
	cell(ui,h,str(entry.get("elo","—")),width-36,px,tint,HORIZONTAL_ALIGNMENT_LEFT)

static func rank_chip(ui,p: Control,index: int,chip_width: int,own: bool,tint: Color) -> void:
	if index>=3:
		cell(ui,p,"%02d"%(index+1),chip_width,14,tint if own else MUTED)
		return
	var box:=PanelContainer.new()
	box.custom_minimum_size=Vector2(chip_width,36)
	box.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	p.add_child(box)
	Art.make(box,Art.Mark.MEDAL,MEDALS[index],35)
	var number:=cell(ui,box,str(index+1),0,16,FIELD)
	var inset:=StyleBoxEmpty.new()
	inset.content_margin_bottom=4
	number.add_theme_stylebox_override("normal",inset)

static func metric(ui,p: Control,head: String,value: String,tint: Color,px: int=24,badge_elo: int=0) -> void:
	var v:=column(p,1)
	v.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	cell(ui,v,head,0,13,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	var h:=row(v,5)
	if badge_elo>0: h.add_child(LevelBadge.make(badge_elo,ui.ui_language=="ru",32))
	var number:=cell(ui,h,value,0,px,tint,HORIZONTAL_ALIGNMENT_LEFT)
	number.size_flags_horizontal=Control.SIZE_EXPAND_FILL

static func mode_tab(ui,p: Control,worldwide: bool,active: bool,compact: bool) -> void:
	var title: String="GLOBAL" if worldwide else "OPEN"
	if not compact: title+=("   /   Общий рейтинг" if worldwide else "   /   Открытый рейтинг")
	title+="     "+cash(L.prize_pool(worldwide))
	var tab: Button=ui._button(title,func(): _change_mode(ui,worldwide),false)
	tab.name="MonthlyGlobalLadder" if worldwide else "MonthlyOpenLadder"
	tab.custom_minimum_size.y=36
	tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tab.add_theme_font_size_override("font_size",14 if compact else 15)
	action_skin(tab,mode_ink(worldwide),active)
	p.add_child(tab)

static func masthead(ui,width: float,key: int,day: int,live: bool,worldwide: bool,eligible: int,pool: int,snapshot: Dictionary) -> void:
	var accent:=mode_ink(worldwide)
	var small:=width<650.0
	var hero:=panel(ui.page_container,PANEL.lerp(accent,0.038),EDGE.lerp(accent,0.27),10 if small else 16,6)
	hero.name="MonthlyLadderOverview"
	var head:=row(hero,14)
	if not small: Art.make(head,Art.Mark.CUP,accent,70)
	var intro:=column(head,2)
	intro.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var mode: String="GLOBAL" if worldwide else "OPEN"
	label(ui,intro,"ЛАДДЕР МЕСЯЦА    /    "+mode+("    ·    ИДЁТ" if live else "    ·    ИТОГИ"),13,accent,true)
	label(ui,intro,month_name(ui,key),25 if small else 30,TEXT,true)
	label(ui,intro,"Все основные аккаунты, включая профессионалов" if worldwide else "Игроки без профессионального контракта",14,MUTED)
	var tiles:=row(head if width>=1150.0 else hero,10 if small else 16)
	tiles.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tiles.size_flags_stretch_ratio=1.48
	metric(ui,tiles,"Фонд" if small else "Призовой фонд",cash(pool),GOLD,20 if small else 27)
	var remaining:=str(Dates.month_bounds(day).y-day+1) if live else cash(int(snapshot.get("paid",0)))
	metric(ui,tiles,("Дней" if small else "Дней до конца") if live else "Выплачено",remaining,accent,20 if small else 27)
	metric(ui,tiles,"В зачёте",str(eligible),TEXT,20 if small else 27)
	if live:
		var bounds:=Dates.month_bounds(day)
		var elapsed:=day-bounds.x+1
		var duration:=maxi(1,bounds.y-bounds.x+1)
		var line:=row(hero,12)
		var day_label:=label(ui,line,"День %d / %d"%[elapsed,duration],13,MUTED,true)
		day_label.autowrap_mode=TextServer.AUTOWRAP_OFF
		var track:=column(line,0)
		track.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		meter(ui,track,100.0*elapsed/duration,accent)
	var tabs:=row(ui.page_container,8)
	mode_tab(ui,tabs,false,not worldwide,small)
	mode_tab(ui,tabs,true,worldwide,small)

# Column sizes are shared by every row and the header. Narrow boards put
# the match record on a second line rather than dropping the level badge.
static func board_band(p: Control,bg: Color,stripe: Color,compact: bool,header: bool=false) -> VBoxContainer:
	var frame:=PanelContainer.new()
	var surface:=skin(bg,Color.TRANSPARENT,2,4 if compact else 8,2)
	if stripe.a>0:
		surface.border_color=stripe
		surface.border_width_left=3
	frame.add_theme_stylebox_override("panel",surface)
	p.add_child(frame)
	var body:=column(frame,0)
	body.custom_minimum_size.y=22 if header else 35
	return body

static func record_cells(ui,p: Control,entry: Dictionary,width: int,separate: bool) -> void:
	var played:=int(entry.get("played",0))
	var wins:=int(entry.get("wins",0))
	var record: String="—" if entry.is_empty() else "%d / %d"%[wins,played]
	var ratio: String="%d%%"%roundi(100.0*wins/played) if played>0 else "—"
	var tint:=MUTED if played<=0 else (GREEN if wins*2>=played else RED)
	if separate:
		cell(ui,p,record,width,14)
		var wr:=column(p,3)
		wr.size_flags_horizontal=Control.SIZE_FILL
		wr.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		cell(ui,wr,ratio,82,14,tint)
		if played>0: meter(ui,wr,100.0*wins/played,tint,3)
	else:
		var pair:=column(p,0)
		pair.size_flags_horizontal=Control.SIZE_FILL
		pair.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		cell(ui,pair,record,width,14)
		if played>0: cell(ui,pair,ratio+" WR",width,13,tint)

static func compact_record(ui,p: Control,entry: Dictionary) -> void:
	if entry.is_empty(): return
	var played:=int(entry.get("played",0))
	var wins:=int(entry.get("wins",0))
	var detail: String="Победы / игры: %d / %d"%[wins,played]
	if played>0: detail+="    ·    %d%% WR"%roundi(100.0*wins/played)
	label(ui,p,detail,13,MUTED)

static func board(ui,p: Control,rows: Array,eligible: int,picker: OptionButton,legacy: bool,live: bool,worldwide: bool,page: int,board_width: float) -> void:
	var accent:=mode_ink(worldwide)
	var dimensions:=Layout.columns(board_width)
	var compact: bool=dimensions["compact"]
	var show_role: bool=dimensions["role"]
	var separate: bool=dimensions["gap"]
	var gap_column: bool=separate and not legacy
	var rank_width: int=dimensions["rank_width"]
	var elo_width: int=maxi(82,dimensions["elo_width"])
	var games_width: int=132 if separate else dimensions["games_width"]
	var prize_width: int=dimensions["prize_width"]
	var name_width: int=dimensions["name_width"]
	var spacing:=4 if compact else 6
	var v:=panel(p,PANEL,EDGE,8 if compact else 12,10)
	v.name="MonthlyLadderBoard"
	var title_row: BoxContainer=column(v,6) if compact else row(v,10)
	var heading:=column(title_row,3)
	section(ui,heading,Art.Mark.BOARD,"Таблица лидеров",accent)
	var subtitle: String="В зачёте: %d"%eligible
	if not legacy and rows.size()>=10: subtitle+="    ·    Топ-10 от %d ELO"%int(rows[9]["elo"])
	label(ui,heading,subtitle,14,MUTED)
	picker.custom_minimum_size=Vector2(264,36)
	picker.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	picker.add_theme_font_size_override("font_size",14)
	action_skin(picker,accent)
	title_row.add_child(picker)

	var list:=column(v,2)
	var header:=board_band(list,RAISED,Color.TRANSPARENT,compact,true)
	var h:=row(header,spacing)
	cell(ui,h,"#",rank_width,13,MUTED)
	var title:=cell(ui,h,"Игрок",name_width,13,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if show_role: cell(ui,h,"Роль",86,13,MUTED)
	cell(ui,h,"ELO",elo_width,13,accent)
	if gap_column: cell(ui,h,"До лидера",90,13,MUTED)
	if not compact: cell(ui,h,"Победы / игры" if separate else "П / игры",games_width,13,MUTED)
	if separate: cell(ui,h,"Винрейт",82,13,MUTED)
	cell(ui,h,"Приз",prize_width,13,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)

	var offset:=page*L.PRIZES.size()
	var count:=L.PRIZES.size() if page==0 else mini(L.PRIZES.size(),rows.size()-offset)
	for i in range(offset,offset+count):
		var entry: Dictionary=rows[i] if i<rows.size() else {}
		var own: bool=entry.get("id","")=="you"
		var medal: Color=MEDALS[i] if i<3 else MUTED
		var stripe: Color=accent if own else (medal if i<3 else Color.TRANSPARENT)
		var bg:=Color("#1c222c") if i%2==0 else Color("#161c24")
		if own or i<3: bg=bg.lerp(stripe,0.17 if own else 0.075)
		var card:=board_band(list,bg,stripe,compact)
		card.name="MonthlyRank%d"%(i+1)
		h=row(card,spacing)
		h.custom_minimum_size.y=35
		rank_chip(ui,h,i,rank_width,own,accent)
		if entry.is_empty():
			var vacant:=cell(ui,h,"Свободно" if compact else "Свободное место",name_width,14,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
			vacant.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		else:
			var b:=player(ui,h,entry,28 if compact else 32,name_width,accent,own)
			b.name="MonthlyProfile"+str(i+1)
		if show_role:
			var preferred:=_shown_role(ui,entry,live)
			var role:=cell(ui,h,preferred,86,13,RoleDisplay.ink(preferred))
			if not entry.is_empty():
				role.mouse_filter=Control.MOUSE_FILTER_PASS
				role.tooltip_text=RoleDisplay.hint(preferred,ui.ui_language=="ru",false)
		rating(ui,h,entry,elo_width,accent,15 if compact else 16)
		if gap_column:
			var gap_text: String="—" if entry.is_empty() or i==0 else "%+d"%(int(entry["elo"])-int(rows[0]["elo"]))
			cell(ui,h,gap_text,90,14,MUTED)
		if not compact: record_cells(ui,h,entry,games_width,separate)
		var payout:=int(entry.get("prize",0))
		var reward: Color=MUTED if payout<=0 else (medal if i<3 else GOLD)
		cell(ui,h,cash(payout) if payout>0 else "—",prize_width,14 if compact else 16,reward,HORIZONTAL_ALIGNMENT_RIGHT)
		if compact: compact_record(ui,card,entry)
	if not legacy:
		label(ui,v,"Места по ELO. При равенстве сравниваются ID аккаунтов. За свободные места призы не начисляются.",13,MUTED)
	var pages:=maxi(1,ceili(float(rows.size())/L.PRIZES.size()))
	if pages>1: pager(ui,v,accent,page,pages,offset,rows.size(),compact)

static func pager(ui,v: Control,accent: Color,page: int,pages: int,offset: int,total: int,compact: bool) -> void:
	var nav:=row(v,6)
	var prev: Button=ui._button("‹",func(): _change_page(ui,page-1),false)
	prev.name="MonthlyPreviousPage"
	prev.disabled=page<=0
	prev.tooltip_text="Предыдущая страница"
	prev.custom_minimum_size=Vector2(38,36)
	prev.add_theme_font_size_override("font_size",19)
	action_skin(prev,accent)
	nav.add_child(prev)
	var counter:=label(ui,nav,"%d / %d   ·   места %d–%d"%[page+1,pages,offset+1,mini(total,offset+L.PRIZES.size())],14,TEXT,true)
	counter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var next: Button=ui._button("›",func(): _change_page(ui,page+1),false)
	next.name="MonthlyNextPage"
	next.disabled=page+1>=pages
	next.tooltip_text="Следующая страница"
	next.custom_minimum_size=Vector2(38,36)
	next.add_theme_font_size_override("font_size",19)
	action_skin(next,accent)
	nav.add_child(next)
	var jump_row: HBoxContainer=row(v,6) if compact else nav
	if compact: jump_row.alignment=BoxContainer.ALIGNMENT_CENTER
	var jump:=SpinBox.new()
	jump.name="MonthlyPageJump"
	jump.min_value=1
	jump.max_value=pages
	jump.step=1
	jump.value=page+1
	jump.custom_minimum_size=Vector2(88,36)
	jump.tooltip_text="Перейти на страницу"
	jump.get_line_edit().add_theme_font_override("font",REGULAR)
	jump.get_line_edit().add_theme_stylebox_override("normal",skin(FIELD,EDGE,6,6,3))
	jump.get_line_edit().add_theme_stylebox_override("focus",focus_ring(accent))
	jump_row.add_child(jump)
	var go: Button=ui._button("Перейти",func(): _change_page(ui,int(jump.value)-1),false)
	go.custom_minimum_size=Vector2(104,36)
	action_skin(go,accent)
	jump_row.add_child(go)

static func _change_page(ui,page: int) -> void:
	ui.set_meta("monthly_ladder_page",maxi(0,page))
	ui._show_page("FACEIT_MONTHLY")

static func _change_month(ui,key: int) -> void:
	ui.set_meta("monthly_ladder_month",key)
	ui.set_meta("monthly_ladder_page",0)
	ui._show_page("FACEIT_MONTHLY")

static func _change_mode(ui,worldwide: bool) -> void:
	if bool(ui.get_meta("monthly_ladder_global",false))==worldwide: return
	ui.set_meta("monthly_ladder_global",worldwide)
	ui.set_meta("monthly_ladder_page",0)
	ui._show_page("FACEIT_MONTHLY")

static func _status_text(ui,entry: Dictionary) -> String:
	if entry.get("status","")=="MATCHES" and bool(entry.get("partial",false)):
		return "Восстановлено · допуск не подтверждён"
	match str(entry.get("status","QUALIFIED" if int(entry.get("rank",0))>0 else "MATCHES")):
		"QUALIFIED": return "В зачёте"
		"PRO_CONTRACT": return "Проф. контракт · вне OPEN"
		"BANNED": return "Блокировка FACEIT"
		"NO_ACCOUNT": return "Нет основного аккаунта"
		"INACTIVE": return "Неактивен / завершил карьеру"
		_: return "До допуска: %d матч."%maxi(0,L.MIN_MATCHES-int(entry.get("played",0)))

# Search also reveals unqualified players; never silently hide a pro or a
# nine-match candidate. Archived results retain their original status.
static func search_players(ui,p: Control,available: Array,ranked_count: int,worldwide: bool) -> void:
	var accent:=mode_ink(worldwide)
	var v:=panel(p)
	v.name="MonthlyPlayerSearch"
	section(ui,v,Art.Mark.SEARCH,"Поиск игрока",accent)
	var field:=LineEdit.new()
	field.name="MonthlySearchInput"
	field.placeholder_text="Ник или ID игрока"
	field.custom_minimum_size.y=39
	field.add_theme_stylebox_override("normal",skin(FIELD,EDGE,7,10,5))
	field.add_theme_stylebox_override("focus",focus_ring(accent))
	field.add_theme_color_override("font_placeholder_color",MUTED)
	field.add_theme_color_override("font_color",TEXT)
	field.add_theme_color_override("caret_color",accent)
	field.add_theme_font_override("font",REGULAR)
	field.add_theme_font_size_override("font_size",15)
	field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	field.clear_button_enabled=true
	v.add_child(field)
	var result:=column(v,5)
	var render:=func(value: String):
		for child in result.get_children():
			result.remove_child(child)
			child.queue_free()
		var needle:=value.strip_edges().to_lower()
		ui.set_meta("monthly_ladder_search",value)
		if needle.is_empty():
			label(ui,result,"В поиске видны и те, кто ещё не в зачёте.",12,MUTED)
			return
		# Count every match but only order the three displayed cards. Keep
		# exact then normalized-name then original-ID ordering from the board.
		var found: Array=[]
		var total:=0
		for entry in available:
			var title:=str(entry.get("name","")).to_lower()
			var uid:=str(entry.get("id",""))
			if not title.contains(needle) and not uid.to_lower().contains(needle): continue
			total+=1
			var exact:=title==needle or uid==needle
			var pos:=0
			for candidate: Array in found:
				if exact!=candidate[0]:
					if exact: break
				elif title!=candidate[1]:
					if title<candidate[1]: break
				elif uid<candidate[2]: break
				pos+=1
			if pos<3:
				found.insert(pos,[exact,title,uid,entry])
				if found.size()>3: found.pop_back()
		if found.is_empty():
			label(ui,result,"Нет сохранённого результата по запросу",12,MUTED)
			return
		for hit: Array in found:
			var entry: Dictionary=hit[3]
			var item:=panel(result,RAISED,Color.TRANSPARENT,8,6)
			item.add_theme_constant_override("separation",3)
			var line:=row(item,6)
			player(ui,line,entry,34,84,accent)
			var elo:=int(entry.get("elo",0))
			cell(ui,line,str(elo) if elo>0 else "—",52,15,accent)
			var place:=int(entry.get("rank",0))
			if place>0 and place<=ranked_count:
				var rank_link: Button=ui._button("#%d"%place,func(): _change_page(ui,floori(float(place-1)/L.PRIZES.size())),false)
				rank_link.custom_minimum_size=Vector2(74,32)
				rank_link.tooltip_text="Показать место в ладдере"
				action_skin(rank_link,accent)
				line.add_child(rank_link)
			else: cell(ui,line,"#%d"%place if place>0 else "—",74,14,MUTED)
			var played:=int(entry.get("played",0))
			var detail:=row(item,6)
			var status_ink: Color=GREEN if place>0 else (RED if str(entry.get("status",""))=="BANNED" else GOLD)
			var status:=label(ui,detail,_status_text(ui,entry),13,status_ink,true)
			status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var form:=label(ui,detail,"Победы: %d / %d"%[int(entry.get("wins",0)),played],13,MUTED)
			form.autowrap_mode=TextServer.AUTOWRAP_OFF
			if place==0 and str(entry.get("status",""))=="MATCHES":
				meter(ui,item,100.0*played/L.MIN_MATCHES,accent)
				if bool(entry.get("partial",false)): label(ui,item,"Не менее %d сохранённых матчей"%played,13,MUTED)
		if total>3: label(ui,result,"Найдено: %d · уточни запрос"%total,13,MUTED)
	field.text=str(ui.get_meta("monthly_ladder_search",""))
	field.text_changed.connect(render)
	render.call(field.text)

static func personal_result(ui,p: Control,own: Dictionary,rows: Array,day: int,worldwide: bool,live: bool,partial: bool,pool: int,side_width: float) -> void:
	var c: Dictionary=ui.career
	var accent:=mode_ink(worldwide)
	var own_elo:=int(own.get("elo",0))
	var played:=int(own.get("played",0))
	var wins:=int(own.get("wins",0))
	var rank:=int(own.get("rank",0))
	var personal:=panel(p)
	personal.name="MonthlyLadderProgress"
	var heading:=section(ui,personal,Art.Mark.PROGRESS,"Твой прогресс" if live else "Твой результат",accent)
	if rank>0 and rank<=rows.size():
		var own_link: Button=ui._button("Показать моё место",func(): _change_page(ui,floori(float(rank-1)/L.PRIZES.size())),false)
		own_link.name="MonthlyOwnPosition"
		own_link.custom_minimum_size=Vector2(184,33)
		action_skin(own_link,accent)
		if side_width>=510.0: heading.add_child(own_link)
		else: personal.add_child(own_link)
	var stats:=GridContainer.new()
	stats.columns=4 if side_width>=560 else 2
	stats.add_theme_constant_override("h_separation",10)
	stats.add_theme_constant_override("v_separation",6)
	personal.add_child(stats)
	metric(ui,stats,"Место","#%d"%rank if rank>0 else "—",accent)
	metric(ui,stats,"ELO",str(own_elo) if own_elo>0 else "—",TEXT,24,own_elo)
	metric(ui,stats,"Победы / игры","%d / %d"%[wins,played],TEXT)
	metric(ui,stats,"Винрейт","%d%%"%roundi(100.0*wins/played) if played>0 else "—",GREEN if played>0 else MUTED)
	var detail:=PackedStringArray()
	if own_elo>0: detail.append("Уровень FACEIT %d"%LevelBadge.level(own_elo))
	if played>0: detail.append("Поражения: %d"%maxi(0,played-wins))
	if not detail.is_empty(): label(ui,personal,"    ·    ".join(detail),13,MUTED)
	if played>0: meter(ui,personal,100.0*wins/maxi(1,played),GREEN)
	if live or (played>0 and rank==0): rule(personal)
	if live and not L.human_eligible(c,true):
		label(ui,personal,"Нужен основной аккаунт FACEIT.",14,GOLD)
	elif live and not L.human_eligible(c,worldwide):
		label(ui,personal,"Проф. контракт исключает из OPEN; GLOBAL доступен.",14,GOLD)
	elif live and L.Moderation.banned(c,"you",day):
		label(ui,personal,"Блокировка FACEIT · вне зачёта.",14,GOLD)
	elif live and not L.Accounts.signed_in(c):
		label(ui,personal,"Войди в основной аккаунт для зачёта.",14,GOLD)
	elif live and L.Accounts.active_id(c)!="main":
		label(ui,personal,"Переключись на основной аккаунт для зачёта.",14,GOLD)
	elif live and played<L.MIN_MATCHES:
		label(ui,personal,("Восстановлено: не менее %d / %d матчей" if partial else "Допуск: %d / %d матчей")%[played,L.MIN_MATCHES],13,MUTED,true)
		meter(ui,personal,100.0*played/L.MIN_MATCHES,accent)
	elif live and rank>10 and rows.size()>=10:
		var target:=int(rows[9]["elo"])+1
		label(ui,personal,"Чтобы обойти 10-е место: %d ELO"%maxi(0,target-own_elo),13,MUTED,true)
		label(ui,personal,"Цель: %d ELO"%target,14,BLUE,true)
	elif live and rank>0:
		label(ui,personal,"Ты в глобальном топ-10. Удержи позицию!" if worldwide else "Ты в призовой зоне. Удержи позицию!",13,GOLD,true)
		if rank>1 and rank<=rows.size():
			label(ui,personal,"До места выше: %d ELO"%maxi(1,int(rows[rank-2]["elo"])+1-own_elo),14,BLUE)
		if rows.size()>10:
			label(ui,personal,"Запас над 11-м местом: %d ELO"%maxi(0,own_elo-int(rows[10]["elo"])),14,MUTED)
	elif live:
		label(ui,personal,"Сейчас игрок не допущен к зачёту.",14,GOLD)
	elif played>0 and rank==0:
		label(ui,personal,"Месяц завершён без допуска к зачёту.",14,MUTED)
	var prize_tint: Color=BLUE if worldwide else GOLD
	var prize:=panel(personal,FIELD.lerp(prize_tint,0.07),Color.TRANSPARENT,10,7)
	prize.add_theme_constant_override("separation",3)
	var payment:=row(prize,6)
	var description:=label(ui,payment,"Прогноз приза" if live else "Итоговый приз",15,prize_tint,true)
	description.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var amount:=label(ui,payment,cash(int(own.get("prize",0))),25,prize_tint,true)
	amount.autowrap_mode=TextServer.AUTOWRAP_OFF
	if live and rank>10:
		label(ui,prize,"Заверши месяц в топ-10, чтобы получить минимум $%d."%int(L.prizes(worldwide)[-1]),13,MUTED)
	elif live and rank>0 and rank<=10:
		label(ui,prize,"Прогноз. Окончательная выплата в конце месяца.",13,MUTED)
	elif not live and worldwide and pool==0:
		label(ui,prize,"Архивный месяц до введения денежных призов GLOBAL.",13,MUTED)

static func podium_name(ui,p: Control,entry: Dictionary,i: int,live: bool,tint: Color,compact: bool) -> void:
	var identity:=column(p,1)
	identity.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if entry.is_empty() or entry.get("id","")=="you":
		var caption: String="Свободно" if entry.is_empty() else str(entry.get("name",""))
		var name_label:=cell(ui,identity,caption,64,15,MUTED if entry.is_empty() else TEXT)
		name_label.custom_minimum_size.y=34
	else:
		var b:=player(ui,identity,entry,30 if compact else (44 if i==0 else 38),70,tint)
		b.name="MonthlyPodiumProfile%d"%(i+1)
	if not entry.is_empty():
		var preferred:=_shown_role(ui,entry,live)
		var role:=cell(ui,identity,preferred,0,13,RoleDisplay.ink(preferred))
		role.mouse_filter=Control.MOUSE_FILTER_PASS
		role.tooltip_text=RoleDisplay.hint(preferred,ui.ui_language=="ru",false)

static func podium(ui,p: Control,rows: Array,legacy: bool,live: bool,worldwide: bool,compact: bool) -> void:
	var v:=panel(p)
	v.name="MonthlyLadderPodium"
	section(ui,v,Art.Mark.PODIUM,"Пьедестал",mode_ink(worldwide))
	var slots: BoxContainer=column(v,6) if compact else row(v,8)
	var leader_elo:=int(rows[0].get("elo",0)) if not rows.is_empty() else 0
	for i: int in ([0,1,2] if compact else [1,0,2]):
		var entry: Dictionary=rows[i] if i<rows.size() else {}
		var tint: Color=MEDALS[i]
		var step:=MarginContainer.new()
		step.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if not compact: step.add_theme_constant_override("margin_top",[0,16,24][i])
		slots.add_child(step)
		var slot:=panel(step,FIELD.lerp(tint,0.12 if i==0 else 0.06),EDGE.lerp(tint,0.62 if i==0 else 0.30),6,7)
		slot.add_theme_constant_override("separation",4)
		slot.name="MonthlyPodium%d"%(i+1)
		var stack: BoxContainer=row(slot,5) if compact else slot
		var pen: BoxContainer=stack
		if not compact:
			pen=row(stack,6)
			pen.alignment=BoxContainer.ALIGNMENT_CENTER
		rank_chip(ui,pen,i,36,false,tint)
		if not compact:
			var metal:=label(ui,pen,["Золото","Серебро","Бронза"][i],14,tint,true)
			metal.autowrap_mode=TextServer.AUTOWRAP_OFF
		podium_name(ui,stack,entry,i,live,tint,compact)
		var result:=column(stack,2)
		if compact:
			result.size_flags_horizontal=Control.SIZE_FILL
			result.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		rating(ui,result,entry,82 if compact else 94,TEXT,15 if compact else 18)
		if not legacy and not entry.is_empty():
			var gap:=leader_elo-int(entry.get("elo",0))
			cell(ui,result,"Лидер" if i==0 else "%+d ELO"%(-gap),0,13,MUTED)
		var reward: String="—" if entry.is_empty() else cash(int(entry.get("prize",0)))
		cell(ui,stack,reward,61 if compact else 0,15 if compact else 19,tint)

static func mode_note(ui,p: Control,worldwide: bool) -> void:
	var tint:=mode_ink(worldwide)
	var note:=panel(p,FIELD.lerp(tint,0.06),Color.TRANSPARENT,10,8)
	note.add_theme_constant_override("separation",4)
	var h:=row(note)
	var title:=label(ui,h,"GLOBAL   /   Общий" if worldwide else "OPEN   /   Открытый",15,tint,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var fund:=label(ui,h,cash(L.prize_pool(worldwide)),17,tint,true)
	fund.autowrap_mode=TextServer.AUTOWRAP_OFF
	label(ui,note,"За повышенные призы соревнуются все, включая профессионалов." if worldwide else "Соревнуйся с игроками без профессионального контракта.",14,TEXT)

static func rules_section(ui,p: Control,width: float,accent: Color) -> void:
	var rules:=panel(p)
	rules.add_theme_constant_override("separation",4)
	rules.name="MonthlyLadderRules"
	var rules_frame:=rules.get_parent() as PanelContainer
	rules_frame.size_flags_stretch_ratio=2.0
	section(ui,rules,Art.Mark.RULES,"Как устроен зачёт",accent)
	var comparison: BoxContainer=row(rules,8) if width>=1240 else column(rules,6)
	mode_note(ui,comparison,false)
	mode_note(ui,comparison,true)
	var items: Array=[
		"Сыграй %d рейтинговых матчей за календарный месяц на основном аккаунте. Нужны завершённые матчи."%L.MIN_MATCHES,
		"Места определяет текущий ELO. При равенстве сравниваются ID аккаунтов. Победы не дают дополнительных очков.",
		"Профессиональный контракт закрывает доступ в OPEN, но не обнуляет результат в GLOBAL.",
		"Учитываются только реальные рейтинговые матчи. Твинки, бустинг, предыстория и заблокированные игроки исключены.",
		"В конце месяца топ-10 получает призы один раз. При допуске к обоим ладдерам можно получить оба приза.",
		"Первого числа зачёт обнуляется. ELO и архив результатов сохраняются."
	]
	for i in range(items.size()):
		var h:=row(rules,9)
		var number:=cell(ui,h,"%02d"%(i+1),24,13,accent)
		number.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		var text:=label(ui,h,items[i],14,TEXT)
		text.size_flags_horizontal=Control.SIZE_EXPAND_FILL

static func archive_section(ui,p: Control,archive: Dictionary,key: int,current: int,live: bool,accent: Color) -> void:
	var history:=panel(p)
	history.name="MonthlyLadderHistory"
	section(ui,history,Art.Mark.HISTORY,"Архив месяцев",accent)
	label(ui,history,"Завершено месяцев: %d"%archive.size(),14,MUTED)
	if archive.is_empty():
		label(ui,history,"Здесь появятся результаты после завершения первого месяца.",14,MUTED)
	var archived_keys: Array=archive.keys()
	archived_keys.sort_custom(func(a,b):return int(a)>int(b))
	for archive_key in archived_keys.slice(0,3):
		var archived: Dictionary=archive[archive_key]
		var month_card:=panel(history,RAISED,Color.TRANSPARENT,8,7)
		month_card.add_theme_constant_override("separation",4)
		var month_button: Button=ui._button(month_name(ui,int(archive_key)),func(): _change_month(ui,int(archive_key)),false)
		month_button.custom_minimum_size.y=34
		action_skin(month_button,accent,int(archive_key)==key)
		month_card.add_child(month_button)
		var top: Array=archived.get("top",[])
		if not top.is_empty():
			label(ui,month_card,"Победитель: "+str(top[0].get("name","—"))+"  ·  "+str(top[0].get("elo","—"))+" ELO",14,TEXT,true)
		else: label(ui,month_card,"Нет допущенных игроков",14,MUTED)
		label(ui,month_card,"Выплачено: "+cash(int(archived.get("paid",0))),14,accent,true)
	rule(history)
	var previous: Dictionary=archive.get(str(current-1),{})
	var last: Dictionary=previous.get("own",{})
	label(ui,history,"Прошлый месяц: #%d · %s"%[int(last["rank"]),cash(int(last.get("prize",0)))] if int(last.get("rank",0))>0 else "В прошлом месяце вне зачёта" if not last.is_empty() else "Нет личного результата за прошлый месяц",14,MUTED)
	if not previous.is_empty():
		var archive_button: Button=ui._button("Прошлый месяц",func():
			ui.set_meta("monthly_ladder_month",current-1)
			ui.set_meta("monthly_ladder_page",0)
			ui._show_page("FACEIT_MONTHLY"),false)
		archive_button.disabled=key==current-1
		action_skin(archive_button,accent)
		history.add_child(archive_button)
	if not live:
		var back: Button=ui._button("К текущему ладдеру",func():
			ui.set_meta("monthly_ladder_month",0)
			ui.set_meta("monthly_ladder_page",0)
			ui._show_page("FACEIT_MONTHLY"),true)
		action_skin(back,accent,true)
		history.add_child(back)

static func build(ui) -> void:
	var c: Dictionary=ui.career
	var s:=L.state(c)
	var day:=int(c["day"])
	var current:=L.month(day)
	var worldwide:=bool(ui.get_meta("monthly_ladder_global",false))
	var archive: Dictionary=s["global_archive" if worldwide else "archive"]
	var months: Dictionary=s["global_months" if worldwide else "months"]
	var key:=int(ui.get_meta("monthly_ladder_month",0))
	if key==0 or key==current or not archive.has(str(key)):
		key=current
		ui.set_meta("monthly_ladder_month",0)
	var live:=key==current
	var snapshot: Dictionary=archive.get(str(key),{})
	var available: Array=[]
	var rows: Array=L.standings(c,current,day,worldwide,available) if live else snapshot.get("top",[])
	if not live and snapshot.has("entries"):
		rows=snapshot["entries"].filter(func(entry):return int(entry.get("rank",0))>0)
	if not live:
		available=snapshot.get("entries",snapshot.get("top",[])).duplicate(true)
	elif worldwide and bool(s["global_partial"].get(str(key),false)):
		# Partial-search annotations must not mutate the board rows.
		available=available.duplicate(true)
	if not live and not snapshot.has("entries") and not snapshot.get("own",{}).is_empty() and not available.any(func(entry):return entry.get("id","")=="you"):
		available.append(snapshot["own"].duplicate(true))
	var own: Dictionary=months.get(str(current),{}).get("you",{}).duplicate() if live else snapshot.get("own",{})
	var partial: bool=bool(s["global_partial"].get(str(key),false)) if live and worldwide else bool(snapshot.get("partial",false))
	var page:=clampi(int(ui.get_meta("monthly_ladder_page",0)),0,maxi(0,ceili(float(rows.size())/L.PRIZES.size())-1))
	if live:
		for entry in available:
			if entry["id"]=="you": own=entry; break
	if partial:
		for entry in available: entry["partial"]=true
	ui.set_meta("monthly_ladder_page",page)
	var width: float=Layout.content_width(ui)
	var split: bool=Layout.two_columns(width)
	var board_width: float=Layout.board_width(width)
	var side_width: float=width-board_width-12.0 if split else width
	var accent:=mode_ink(worldwide)
	var eligible:=rows.size() if live else int(snapshot.get("eligible",0))
	var pool:=L.prize_pool(worldwide) if live else int(snapshot.get("pool",0 if worldwide else L.prize_pool(false)))
	masthead(ui,width,key,day,live,worldwide,eligible,pool,snapshot)
	var body: BoxContainer=row(ui.page_container,12) if split else column(ui.page_container,12)
	var left:=column(body,7)
	var right:=column(body,9)
	if split:
		# Use the same proportions as Layout.board_width without locking the
		# current viewport width into minimums between responsive bands.
		left.size_flags_stretch_ratio=0.62
		right.size_flags_stretch_ratio=0.38
	var choices: Array=[current]
	for k in archive:
		if int(k)!=current: choices.append(int(k))
	choices.sort()
	choices.reverse()
	var picker:=OptionButton.new()
	picker.name="MonthlyLadderMonth"
	for k in choices: picker.add_item(month_name(ui,int(k))+(" · АКТИВНЫЙ" if int(k)==current else ""))
	picker.select(choices.find(key))
	picker.item_selected.connect(func(i: int):
		ui.set_meta("monthly_ladder_month",0 if int(choices[i])==current else int(choices[i]))
		ui.set_meta("monthly_ladder_page",0)
		ui._show_page("FACEIT_MONTHLY"))
	var legacy: bool=not live and snapshot.get("ranking","")!="elo"
	if legacy:
		label(ui,left,"Архив по старым правилам зачёта. Места и выплаты сохранены.",14,GOLD)
	if partial:
		label(ui,left,"Восстановлено из сохранённых реальных матчей. Часть старых матчей могла не сохраниться.",14,GOLD)
	if worldwide and archive.size()<s["archive"].size():
		label(ui,left,"Архив GLOBAL ведётся с этого обновления; старые итоги OPEN сохранены.",13,MUTED)
	board(ui,left,rows,eligible,picker,legacy,live,worldwide,page,board_width)
	search_players(ui,right,available,rows.size(),worldwide)
	personal_result(ui,right,own,rows,day,worldwide,live,partial,pool,side_width)
	podium(ui,right,rows,legacy,live,worldwide,side_width<510)
	var foot: BoxContainer=row(ui.page_container,12) if width>=950 else column(ui.page_container,10)
	rules_section(ui,foot,width,accent)
	archive_section(ui,foot,archive,key,current,live,accent)

# Historical standings do not contain a role snapshot in older saves.
static func _shown_role(ui,entry: Dictionary,live: bool) -> String:
	if entry.is_empty(): return "—"
	if not live: return RoleDisplay.preferred(entry)
	return RoleDisplay.preferred(ui.career if str(entry.get("id",""))=="you" else RoleWorld.profile(ui.career,str(entry.get("id",""))))
