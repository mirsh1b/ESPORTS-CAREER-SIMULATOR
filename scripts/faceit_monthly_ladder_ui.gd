extends RefCounted
const RoleDisplay = preload("res://scripts/role_choice.gd")
const RoleWorld = preload("res://scripts/faceit_world.gd")
const L = preload("res://scripts/faceit_monthly_ladder.gd")
const Editorial = preload("res://scripts/profile_editorial.gd")
const Dates = preload("res://scripts/career_dates.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const Layout = preload("res://scripts/faceit_monthly_layout.gd")
const ORANGE := Color("#ff5500")
const GOLD := Color("#f5ce83")
const TEXT := Color("#f1f1f1")
const MUTED := Color("#a4a4a4")
const BLUE := Color("#8bc9ec")
const MEDALS := [Color("#f5ce83"),Color("#d5d5d5"),Color("#e9a47e")]
static var banner_texture: Texture2D
static var global_banner_texture: Texture2D
static var open_crest_texture: Texture2D
static var global_crest_texture: Texture2D
const GREEN := Color("#83d6ac")
const RED := Color("#f29090")

# Original scalable artwork; all text and controls remain native Godot nodes.
static func banner(p: Control,worldwide: bool=false) -> void:
	var texture: Texture2D=global_banner_texture if worldwide else banner_texture
	if texture==null:
		var image:=Image.new()
		var svg: String='<svg xmlns="http://www.w3.org/2000/svg" width="1400" height="160" viewBox="0 0 1400 160"><defs><linearGradient id="b" x2="1" y2=".2"><stop stop-color="#302019"/><stop offset=".38" stop-color="#151b25"/><stop offset=".78" stop-color="#151d29"/><stop offset="1" stop-color="#39251d"/></linearGradient><linearGradient id="e"><stop stop-color="#ff9853"/><stop offset=".5" stop-color="#3a4b60"/><stop offset="1" stop-color="#ba6633"/></linearGradient></defs><rect x=".5" y=".5" width="1399" height="159" rx="8" fill="url(#b)" stroke="url(#e)"/><path d="M0 8H5V152H0Z" fill="#ff9251"/><path d="M1150 159 1260 1H1300L1190 159Z M1250 159 1360 1H1395L1285 159Z" fill="#f58c44" opacity=".075"/><path d="M1125 159 1235 1M1215 159 1325 1M1310 159 1399 32" stroke="#e98d47" stroke-opacity=".2"/><path d="M18 146H360M18 151H240" stroke="#ff9955" stroke-opacity=".14"/></svg>'
		if worldwide:
			svg=svg.replace("#302019","#172c42").replace("#39251d","#203c56").replace("#ff9853","#96c8ff").replace("#ba6633","#527eac").replace("#ff9251","#79b3ec").replace("#f58c44","#6ba8ec").replace("#e98d47","#6ca9e4").replace("#ff9955","#8fc3ff")
		if image.load_svg_from_string(svg)==OK:
			texture=ImageTexture.create_from_image(image)
			if worldwide: global_banner_texture=texture
			else: banner_texture=texture
	if texture!=null:
		var skin:=StyleBoxTexture.new()
		skin.texture=texture
		for edge in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: skin.set_content_margin(edge,0)
		(p.get_parent().get_parent() as PanelContainer).add_theme_stylebox_override("panel",skin)

static func meter(ui,p: Control,value: float,tint: Color=ORANGE) -> void:
	var bar: ProgressBar=ui._progress(clampf(value,0.0,100.0),tint)
	bar.custom_minimum_size.y=7
	p.add_child(bar)

static func month_name(ui,key: int) -> String:
	var names: Array=["Январь","Февраль","Март","Апрель","Май","Июнь","Июль","Август","Сентябрь","Октябрь","Ноябрь","Декабрь"] if ui.ui_language=="ru" else ["January","February","March","April","May","June","July","August","September","October","November","December"]
	return "%s %d"%[names[posmod(key,12)],floori(float(key)/12.0)]

static func rank_chip(ui,p: Control,index: int,tint: Color,chip_width: int=44) -> void:
	var box:=PanelContainer.new()
	box.custom_minimum_size=Vector2(chip_width,26)
	box.add_theme_stylebox_override("panel",style(Color("#1f1f1f").lerp(tint,0.20 if index<3 else 0.04),tint.darkened(0.35) if index<3 else Color("#3d3d3d"),5))
	p.add_child(box)
	var number:=label(ui,box,"%02d"%(index+1),15,tint,true)
	number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	number.autowrap_mode=TextServer.AUTOWRAP_OFF

static func w(_ui,_en: String,ru: String) -> String:
	return ru

static func style(bg: Color,edge: Color,radius: int=7) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	return s

static func mode_ink(worldwide: bool) -> Color:
	return BLUE if worldwide else Color("#ff9853")

static func cash(amount: int) -> String:
	var raw:=str(maxi(0,amount))
	var out: String=""
	for i in range(raw.length()):
		if i>0 and (raw.length()-i)%3==0: out+=" "
		out+=raw.substr(i,1)
	return "$"+out

static func action_skin(b: Button,tint: Color,selected: bool=false) -> void:
	var normal:=style(Color("#242528").lerp(tint,0.12 if selected else 0.02),tint if selected else Color("#44464b"),6)
	normal.border_width_bottom=3 if selected else 1
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",style(Color("#292a2e").lerp(tint,0.18),tint,6))
	b.add_theme_stylebox_override("pressed",style(Color("#292a2e").lerp(tint,0.24),tint,6))
	b.add_theme_stylebox_override("focus",style(Color(0,0,0,0),tint,6))
	b.add_theme_color_override("font_color",tint if selected else TEXT)
	b.add_theme_color_override("font_hover_color",TEXT)
	b.add_theme_color_override("font_pressed_color",TEXT)
	b.add_theme_color_override("font_focus_color",TEXT)

static func section(ui,p: Control,index: String,head: String,tint: Color) -> void:
	var h:=row(p,7)
	var number:=label(ui,h,index,12,tint,true)
	number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var title:=label(ui,h,head,17,TEXT,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var divider:=ColorRect.new()
	divider.color=tint.darkened(0.55)
	divider.custom_minimum_size=Vector2(24,2)
	divider.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	divider.mouse_filter=Control.MOUSE_FILTER_IGNORE
	h.add_child(divider)

static func label(ui,p: Control,t: String,n: int=13,c: Color=TEXT,strong: bool=false) -> Label:
	var l: Label=ui._label(t,n,c,strong)
	l.text=t
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)
	return l

static func panel(p: Control,bg: Color=Color("#1c1c1c"),edge: Color=Color("#393939"),pad: int=12) -> VBoxContainer:
	var frame:=PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",style(bg,edge))
	p.add_child(frame)
	var margin:=MarginContainer.new()
	for k in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+k,pad)
	frame.add_child(margin)
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",7)
	margin.add_child(v)
	return v

static func row(p: Control,gap: int=8) -> HBoxContainer:
	var h:=HBoxContainer.new()
	h.add_theme_constant_override("separation",gap)
	p.add_child(h)
	return h

static func metric(ui,p: Control,head: String,value: String,tint: Color=TEXT) -> void:
	var v:=panel(p,Color("#202124").lerp(tint,0.045),Color("#424348").lerp(tint,0.17),7)
	v.add_theme_constant_override("separation",3)
	var edge:=ColorRect.new()
	edge.color=tint.darkened(0.20)
	edge.custom_minimum_size.y=2
	edge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.add_child(edge)
	label(ui,v,head,12,MUTED,true)
	var number:=label(ui,v,value,23,tint,true)
	number.autowrap_mode=TextServer.AUTOWRAP_OFF

static func podium(ui,p: Control,rows: Array,legacy: bool,live: bool,worldwide: bool=false,compact: bool=false) -> void:
	var v:=panel(p,Color("#202124"),Color("#4d4840"),8)
	v.name="MonthlyLadderPodium"
	section(ui,v,"03","ПЬЕДЕСТАЛ",mode_ink(worldwide))
	var h: BoxContainer=VBoxContainer.new() if compact else HBoxContainer.new()
	h.add_theme_constant_override("separation",6)
	h.alignment=BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	var leader_elo:=int(rows[0].get("elo",0)) if not rows.is_empty() else 0
	for i in ([0,1,2] if compact else [1,0,2]):
		var tint: Color=MEDALS[i]
		var entry: Dictionary=rows[i] if i<rows.size() else {}
		var slot:=panel(h,Color("#202124").lerp(tint,0.16 if i==0 else 0.07),tint.darkened(0.28 if i==0 else 0.55),6)
		slot.add_theme_constant_override("separation",3)
		slot.name="MonthlyPodium%d"%(i+1)
		var podium_frame := slot.get_parent().get_parent() as PanelContainer
		if podium_frame!=null:
			podium_frame.size_flags_vertical=Control.SIZE_SHRINK_END
			podium_frame.size_flags_stretch_ratio=1.35 if i==0 else 1.0
			podium_frame.custom_minimum_size.y=0 if compact else (114 if i==0 else 100)
		var slot_body: BoxContainer=HBoxContainer.new() if compact else VBoxContainer.new()
		slot_body.add_theme_constant_override("separation",5)
		slot.add_child(slot_body)
		var identity:=VBoxContainer.new()
		identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		identity.add_theme_constant_override("separation",2)
		slot_body.add_child(identity)
		var rank_label:=label(ui,identity,["01  /  ЗОЛОТО","02  /  СЕРЕБРО","03  /  БРОНЗА"][i],11,tint,true)
		rank_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if entry.is_empty() or entry.get("id","")=="you":
			var name_label:=label(ui,identity,"Свободно" if entry.is_empty() else str(entry.get("name","")),13,TEXT,true)
			name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			name_label.autowrap_mode=TextServer.AUTOWRAP_OFF
			name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		else:
			var b: Button=ui._profile_button(str(entry["id"]),str(entry["name"]),28,70,"FACEIT",true)
			b.name="MonthlyPodiumProfile%d"%(i+1)
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			b.add_theme_stylebox_override("hover",style(Color("#424242"),tint))
			identity.add_child(b)
		if not entry.is_empty():
			var preferred := _shown_role(ui,entry,live)
			var role_label := label(ui,identity,preferred,11,RoleDisplay.ink(preferred),true)
			role_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			role_label.tooltip_text=RoleDisplay.hint(preferred,ui.ui_language=="ru",false)
		var result:=VBoxContainer.new()
		result.add_theme_constant_override("separation",2)
		slot_body.add_child(result)
		var rating:=row(result,3)
		rating.alignment=BoxContainer.ALIGNMENT_CENTER
		if not compact and not entry.is_empty(): rating.add_child(LevelBadge.make(int(entry.get("elo",650)),ui.ui_language=="ru",32))
		var elo_label:=label(ui,rating,"—" if entry.is_empty() else str(entry.get("elo","—")),20 if i==0 else 17,tint,true)
		elo_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var reward: String="—" if entry.is_empty() else cash(int(entry.get("prize",0)))
		var amount:=label(ui,result,reward,15,tint,true)
		amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if not legacy and not entry.is_empty():
			var gap:=leader_elo-int(entry.get("elo",0))
			var delta:=label(ui,result,"ЛИДЕР" if i==0 else "%+d ELO"%(-gap),11,MUTED,true)
			delta.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

static func crest(p: Control,worldwide: bool=false) -> void:
	var svg: String='<svg xmlns="http://www.w3.org/2000/svg" width="224" height="144" viewBox="0 0 224 144"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#fff0c4"/><stop offset=".4" stop-color="#ffb34e"/><stop offset="1" stop-color="#a44320"/></linearGradient><linearGradient id="b" x2="0" y2="1"><stop stop-color="#526174"/><stop offset="1" stop-color="#121821"/></linearGradient></defs><path d="M0 113 68 8H100L15 137H0Z M173 0H224V13L152 144H130Z" fill="#da7438" opacity=".1"/><path d="M16 121 97 0M150 144 224 18M31 144 119 11" stroke="#d47b40" stroke-opacity=".25"/><path d="M112 6 169 34 169 94 112 131 55 94 55 34Z" fill="#131a24" stroke="#875330"/><path d="M112 13 162 38 162 91 112 123 62 91 62 38Z" fill="#20232b" stroke="#d88b48" stroke-opacity=".6"/><path d="M69 35 94 50 112 19 131 50 155 35 142 84 82 84Z" fill="url(#g)" stroke="#ffd68a" stroke-width="1.5"/><path d="M69 35 112 65 82 84Z" fill="#b65a2e"/><path d="M112 19 131 50 112 65 94 50Z" fill="#ffe3a2"/><path d="M155 35 142 84 112 65Z" fill="#8e3f24"/><path d="M112 65 142 84H82Z" fill="#f2a14b"/><path d="M89 89H135L142 100H82Z" fill="url(#b)" stroke="#b7864d"/><path d="M78 104H146L151 115H73Z" fill="url(#b)" stroke="#bb7e47"/><path d="M98 109H126" stroke="#e9b86c" stroke-width="2"/><path d="M44 57H29L35 51M180 57H195L189 51M39 80H20M185 80H204" fill="none" stroke="#dd9b5b" stroke-opacity=".7"/><circle cx="112" cy="6" r="2" fill="#ffe2a3"/></svg>'
	var texture: Texture2D=global_crest_texture if worldwide else open_crest_texture
	if texture==null:
		if worldwide:
			svg=svg.replace("#fff0c4","#eaf6ff").replace("#ffb34e","#83bfff").replace("#a44320","#345a9a").replace("#ffd68a","#b9dfff").replace("#b65a2e","#486eaa").replace("#ffe3a2","#d8ecff").replace("#8e3f24","#345384").replace("#f2a14b","#79a9eb").replace("#d88b48","#83bfff").replace("#da7438","#548bd2").replace("#d47b40","#77aaf1")
		var img:=Image.new()
		if img.load_svg_from_string(svg)!=OK: return
		texture=ImageTexture.create_from_image(img)
		if worldwide: global_crest_texture=texture
		else: open_crest_texture=texture
	var view:=TextureRect.new()
	view.texture=texture
	view.custom_minimum_size=Vector2(100,65)
	view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_child(view)

static func cell(ui,p: Control,t: String,width: int,n: int=13,c: Color=TEXT) -> void:
	var l:=label(ui,p,t,n,c,true)
	l.custom_minimum_size.x=width
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

static func wins_cell(ui,p: Control,entry: Dictionary,column_width: int=82) -> void:
	var h:=VBoxContainer.new()
	h.custom_minimum_size.x=column_width
	h.add_theme_constant_override("separation",0)
	h.alignment=BoxContainer.ALIGNMENT_CENTER
	p.add_child(h)
	var played:=int(entry.get("played",0))
	var wins:=int(entry.get("wins",0))
	var number:=label(ui,h,"—" if entry.is_empty() else "%d / %d"%[wins,played],13,TEXT,true)
	number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if played>0:
		var ratio:=label(ui,h,"%d%% WR"%roundi(100.0*wins/played),11,GREEN if wins*2>=played else RED)
		ratio.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

static func board(ui,p: Control,rows: Array,eligible: int,picker: OptionButton,legacy: bool,live: bool,worldwide: bool,page: int,board_width: float) -> void:
	var accent:=mode_ink(worldwide)
	var dimensions:=Layout.columns(board_width)
	var compact: bool=dimensions["compact"]
	var show_role: bool=dimensions["role"]
	var wide: bool=dimensions["gap"] and not legacy
	var rank_width: int=dimensions["rank_width"]
	var elo_width: int=dimensions["elo_width"]
	var games_width: int=dimensions["games_width"]
	var prize_width: int=dimensions["prize_width"]
	var name_width: int=dimensions["name_width"]
	var v:=panel(p,Color("#1d1e20"),Color("#43454a"),8)
	v.name="MonthlyLadderBoard"
	v.add_theme_constant_override("separation",3)
	var title_row: BoxContainer=VBoxContainer.new() if compact else HBoxContainer.new()
	title_row.add_theme_constant_override("separation",5)
	v.add_child(title_row)
	var heading:=VBoxContainer.new()
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation",2)
	title_row.add_child(heading)
	section(ui,heading,"01","ТАБЛИЦА ЛИДЕРОВ",accent)
	label(ui,heading,"%d участников в зачёте"%eligible,12,MUTED)
	if not legacy and rows.size()>=10: label(ui,heading,"Граница топ-10: %d ELO"%int(rows[9]["elo"]),12,BLUE,true)
	picker.custom_minimum_size.x=142
	action_skin(picker,accent)
	title_row.add_child(picker)
	var header:=panel(v,Color("#292b2f"),Color("#414349"),4)
	var h:=row(header,4)
	cell(ui,h,"#",rank_width,11,MUTED)
	var title:=label(ui,h,"ИГРОК",11,MUTED,true)
	title.custom_minimum_size.x=name_width
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if show_role: cell(ui,h,"РОЛЬ",68,11,MUTED)
	cell(ui,h,"ELO",elo_width,11,ORANGE)
	if wide and not legacy: cell(ui,h,"ДО ЛИДЕРА",80,11,MUTED)
	cell(ui,h,"П / МАТЧИ",games_width,11,MUTED)
	cell(ui,h,"ПРИЗ",prize_width,11,MUTED)
	var offset:=page*L.PRIZES.size()
	var count:=L.PRIZES.size() if page==0 else mini(L.PRIZES.size(),rows.size()-offset)
	for i in range(offset,offset+count):
		var entry: Dictionary=rows[i] if i<rows.size() else {}
		var tint: Color=MEDALS[i] if i<3 else MUTED
		var own: bool=entry.get("id","")=="you"
		var bg:=Color("#252629") if i%2==0 else Color("#202124")
		if i<3: bg=bg.lerp(tint,0.10)
		if own: bg=bg.lerp(accent,0.14)
		var card:=panel(v,bg,accent if own else tint.darkened(0.55) if i<3 else Color("#383a3f"),4)
		card.name="MonthlyRank%d"%(i+1)
		var card_frame := card.get_parent().get_parent() as PanelContainer
		var row_style := card_frame.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		if own or i<3:
			row_style.border_width_left=3
			row_style.set_content_margin(SIDE_LEFT,1)
		card_frame.add_theme_stylebox_override("panel",row_style)
		h=row(card,4)
		h.custom_minimum_size.y=32
		rank_chip(ui,h,i,tint,rank_width)
		if entry.is_empty():
			var name_label:=label(ui,h,"Свободное место",13,MUTED,true)
			name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			name_label.custom_minimum_size.x=name_width
			name_label.autowrap_mode=TextServer.AUTOWRAP_OFF
			name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		else:
			var b: Button=ui._profile_button(str(entry["id"]),str(entry["name"])+(" · ТЫ" if own else ""),24 if compact else 28,name_width,"FACEIT",true)
			b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			b.add_theme_stylebox_override("hover",style(Color("#424242"),tint))
			b.name="MonthlyProfile"+str(i+1)
			if own: b.add_theme_color_override("font_color",accent)
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			h.add_child(b)
		if show_role:
			var preferred := _shown_role(ui,entry,live)
			cell(ui,h,preferred,68,11,RoleDisplay.ink(preferred))
		var rating:=row(h,4)
		rating.custom_minimum_size.x=elo_width
		rating.alignment=BoxContainer.ALIGNMENT_CENTER
		if not entry.is_empty(): rating.add_child(LevelBadge.make(int(entry.get("elo",650)),ui.ui_language=="ru",32))
		var elo_label:=label(ui,rating,"—" if entry.is_empty() else str(entry.get("elo","—")),16,ORANGE,true)
		elo_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		if wide and not legacy:
			var gap_text: String="—" if entry.is_empty() or i==0 else "%+d"%(int(entry["elo"])-int(rows[0]["elo"]))
			cell(ui,h,gap_text,80,12,MUTED)
		wins_cell(ui,h,entry,games_width)
		var payout:=int(entry.get("prize",0))
		var prize_text: String=cash(payout) if payout>0 else "—"
		cell(ui,h,prize_text,prize_width,13 if compact else 14,tint if i<3 else (accent if payout>0 else MUTED))
		var prize_label := h.get_child(-1) as Label
		Editorial.cell(prize_label,tint,i,false,i<3 or own)
	if not legacy:
		label(ui,v,"Места по Elo. При равенстве — по ID аккаунта. За незанятые места призы не начисляются.",11,MUTED)
	var pages:=maxi(1,ceili(float(rows.size())/L.PRIZES.size()))
	if pages>1:
		var nav:=row(v,5)
		var prev: Button=ui._button("‹",func(): _change_page(ui,page-1),false)
		prev.name="MonthlyPreviousPage"
		prev.disabled=page<=0
		prev.custom_minimum_size.x=36
		action_skin(prev,accent)
		nav.add_child(prev)
		var counter:=label(ui,nav,"%d / %d · места %d–%d"%[page+1,pages,offset+1,mini(rows.size(),offset+L.PRIZES.size())],12,BLUE,true)
		counter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		counter.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var next: Button=ui._button("›",func(): _change_page(ui,page+1),false)
		next.name="MonthlyNextPage"
		next.disabled=page+1>=pages
		next.custom_minimum_size.x=36
		action_skin(next,accent)
		nav.add_child(next)
		var jump_row: HBoxContainer=row(v,5) if compact else nav
		var jump:=SpinBox.new()
		jump.name="MonthlyPageJump"
		jump.min_value=1
		jump.max_value=pages
		jump.step=1
		jump.value=page+1
		jump.custom_minimum_size.x=65
		jump.tooltip_text="Перейти на страницу"
		jump_row.add_child(jump)
		var go: Button=ui._button("Перейти",func(): _change_page(ui,int(jump.value)-1),false)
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
	var v:=panel(p,Color("#202124"),Color("#43454a"),8)
	v.name="MonthlyPlayerSearch"
	section(ui,v,"02","ПОИСК ИГРОКА",accent)
	var h:=row(v,6)
	var field:=LineEdit.new()
	field.name="MonthlySearchInput"
	field.placeholder_text="Найти игрока · ник или ID"
	field.custom_minimum_size.y=36
	field.add_theme_stylebox_override("normal",style(Color("#17181b"),Color("#45474d"),5))
	field.add_theme_stylebox_override("focus",style(Color(0,0,0,0),accent,5))
	field.add_theme_font_size_override("font_size",14)
	field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	field.clear_button_enabled=true
	h.add_child(field)
	var result:=VBoxContainer.new()
	result.add_theme_constant_override("separation",4)
	v.add_child(result)
	var render:=func(value: String):
		for child in result.get_children():
			result.remove_child(child)
			child.queue_free()
		var needle:=value.strip_edges().to_lower()
		ui.set_meta("monthly_ladder_search",value)
		if needle.is_empty():
			label(ui,result,"Найди игрока, даже если он ещё не в зачёте.",12,MUTED)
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
			var item:=panel(result,Color("#26282c"),Color("#45474d"),6)
			var line:=row(item,6)
			var b: Button=ui._profile_button(str(entry.get("id","")),str(entry.get("name","")),28,84,"FACEIT",true)
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			line.add_child(b)
			var rating:=int(entry.get("elo",0))
			cell(ui,line,str(rating) if rating>0 else "—",58,14,ORANGE)
			var place:=int(entry.get("rank",0))
			if place>0 and place<=ranked_count:
				var rank_link: Button=ui._button("#%d"%place,func(): _change_page(ui,floori(float(place-1)/L.PRIZES.size())),false)
				rank_link.custom_minimum_size.x=54
				rank_link.tooltip_text="Показать место в ладдере"
				action_skin(rank_link,accent)
				line.add_child(rank_link)
			else: cell(ui,line,"#%d"%place if place>0 else "—",46,13,MUTED)
			var played:=int(entry.get("played",0))
			var detail:=row(item,6)
			var status_ink: Color=GREEN if place>0 else (RED if str(entry.get("status",""))=="BANNED" else GOLD)
			var status:=label(ui,detail,_status_text(ui,entry),12,status_ink,true)
			status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			label(ui,detail,"%d побед / %d матч."%[int(entry.get("wins",0)),played],12,MUTED)
			if place==0 and str(entry.get("status",""))=="MATCHES":
				meter(ui,item,100.0*played/L.MIN_MATCHES,accent)
				if bool(entry.get("partial",false)): label(ui,item,"Не менее %d сохранённых матчей"%played,11,MUTED)
		if total>3: label(ui,result,"Найдено: %d · уточни запрос"%total,11,MUTED)
	field.text=str(ui.get_meta("monthly_ladder_search",""))
	field.text_changed.connect(render)
	render.call(field.text)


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
	var own_elo:=int(own.get("elo",0))
	var width: float=Layout.content_width(ui)
	var split: bool=Layout.two_columns(width)
	var board_width: float=Layout.board_width(width)
	var side_width: float=width-board_width-12.0 if split else width
	var accent:=mode_ink(worldwide)
	var tabs:=row(ui.page_container,8)
	var open_tab: Button=ui._button("ОТКРЫТЫЙ РЕЙТИНГ   /   "+cash(L.prize_pool(false)),func(): _change_mode(ui,false),false)
	open_tab.name="MonthlyOpenLadder"
	open_tab.custom_minimum_size.y=40
	action_skin(open_tab,mode_ink(false),not worldwide)
	open_tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tabs.add_child(open_tab)
	var global_tab: Button=ui._button("ОБЩИЙ РЕЙТИНГ   /   "+cash(L.prize_pool(true)),func(): _change_mode(ui,true),false)
	global_tab.name="MonthlyGlobalLadder"
	global_tab.custom_minimum_size.y=40
	action_skin(global_tab,mode_ink(true),worldwide)
	global_tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tabs.add_child(global_tab)
	var hero:=panel(ui.page_container,Color("#211d21"),Color("#577c9a") if worldwide else Color("#a35b36"),7)
	banner(hero,worldwide)
	var head:=row(hero,14)
	var intro:=VBoxContainer.new()
	intro.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	head.add_child(intro)
	label(ui,intro,"FACEIT   /   РЕЙТИНГ МЕСЯЦА",12,accent,true)
	label(ui,intro,"GLOBAL LADDER" if worldwide else "OPEN LADDER",28,TEXT,true)
	label(ui,intro,"Мировая элита · все основные аккаунты, включая профи" if worldwide else "Путь в профи · призовая гонка без проф. контракта",12,MUTED)
	label(ui,intro,month_name(ui,key)+"  ·  "+("ГОНКА ИДЁТ" if live else "ИТОГИ"),13,BLUE,true)
	if live:
		var bounds:=Dates.month_bounds(day)
		var elapsed:=day-bounds.x+1
		var duration:=maxi(1,bounds.y-bounds.x+1)
		meter(ui,intro,100.0*elapsed/duration,accent)
		label(ui,intro,"День %d / %d"%[elapsed,duration],11,MUTED)
	var tiles:=GridContainer.new()
	tiles.columns=3 if width>=650 else 1
	tiles.add_theme_constant_override("h_separation",8)
	tiles.add_theme_constant_override("v_separation",8)
	if width>=1150:
		tiles.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tiles.size_flags_stretch_ratio=1.5
		head.add_child(tiles)
		crest(head,worldwide)
	else:
		if width>=650: crest(head,worldwide)
		hero.add_child(tiles)
	var pool:=L.prize_pool(worldwide) if live else int(snapshot.get("pool",0 if worldwide else L.prize_pool(false)))
	metric(ui,tiles,"ПРИЗОВОЙ ФОНД",cash(pool),accent)
	metric(ui,tiles,"ДНЕЙ ДО КОНЦА" if live else "ВЫПЛАЧЕНО",str(Dates.month_bounds(day).y-day+1) if live else cash(int(snapshot.get("paid",0))),accent)
	metric(ui,tiles,"В ЗАЧЁТЕ",str(rows.size()) if live else str(int(snapshot.get("eligible",0))),TEXT)
	var body: BoxContainer=HBoxContainer.new() if split else VBoxContainer.new()
	body.add_theme_constant_override("separation",12)
	ui.page_container.add_child(body)
	var left:=VBoxContainer.new()
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio=1.0
	if split: left.custom_minimum_size.x=board_width
	body.add_child(left)
	var right:=VBoxContainer.new()
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio=1.0
	if split: right.custom_minimum_size.x=side_width
	right.add_theme_constant_override("separation",6)
	body.add_child(right)
	var choices: Array=[current]
	for k in archive:
		if int(k)!=current: choices.append(int(k))
	choices.sort()
	choices.reverse()
	var picker:=OptionButton.new()
	picker.name="MonthlyLadderMonth"
	for k in choices: picker.add_item(month_name(ui,int(k))+(" · АКТИВНЫЙ" if int(k)==current else ""))
	picker.select(choices.find(key))
	picker.custom_minimum_size.y=34
	picker.item_selected.connect(func(i: int):
		ui.set_meta("monthly_ladder_month",0 if int(choices[i])==current else int(choices[i]))
		ui.set_meta("monthly_ladder_page",0)
		ui._show_page("FACEIT_MONTHLY"))
	var legacy: bool=not live and snapshot.get("ranking","")!="elo"
	if legacy:
		label(ui,left,"Архив по старым правилам зачёта. Места и выплаты сохранены.",12,GOLD)
	if partial:
		label(ui,left,"Восстановлено из сохранённых реальных матчей. Часть старых матчей могла не сохраниться.",12,GOLD)
	if worldwide and archive.size()<s["archive"].size():
		label(ui,left,"Архив GLOBAL ведётся с этого обновления; старые итоги OPEN сохранены.",11,MUTED)
	board(ui,left,rows,rows.size() if live else int(snapshot.get("eligible",0)),picker,legacy,live,worldwide,page,board_width)
	search_players(ui,right,available,rows.size(),worldwide)
	var personal:=panel(right,Color("#202124"),Color("#43454a"),8)
	personal.name="MonthlyLadderProgress"
	section(ui,personal,"04","ТВОЙ ПРОГРЕСС",accent)
	var stats:=GridContainer.new()
	stats.columns=3 if side_width>=560 else (2 if side_width>=300 else 1)
	stats.add_theme_constant_override("h_separation",6)
	stats.add_theme_constant_override("v_separation",6)
	personal.add_child(stats)
	var played:=int(own.get("played",0))
	var rank:=int(own.get("rank",0))
	metric(ui,stats,"МЕСТО","#%d"%rank if rank>0 else "—",accent)
	metric(ui,stats,"ELO",str(own_elo) if own_elo>0 else "—",ORANGE)
	metric(ui,stats,"ПОБЕДЫ / ИГРЫ","%d из %d"%[int(own.get("wins",0)),played])
	if own_elo>0:
		var level_row:=row(personal,5)
		level_row.add_child(LevelBadge.make(own_elo,ui.ui_language=="ru",32))
		var level_label:=label(ui,level_row,"УРОВЕНЬ FACEIT %d"%LevelBadge.level(own_elo),13,ORANGE,true)
		level_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if rank>0 and rank<=rows.size():
		var own_link: Button=ui._button("Показать моё место",func(): _change_page(ui,floori(float(rank-1)/L.PRIZES.size())),false)
		own_link.name="MonthlyOwnPosition"
		action_skin(own_link,accent)
		personal.add_child(own_link)
	var wins:=int(own.get("wins",0))
	if played>0:
		var form:=row(personal)
		var summary:=label(ui,form,"Винрейт %d%%  ·  %d поражений"%[roundi(100.0*wins/played),maxi(0,played-wins)],12,MUTED)
		summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		meter(ui,personal,100.0*wins/maxi(1,played),GREEN)
	if live and not L.human_eligible(c,true):
		label(ui,personal,"Нужен основной аккаунт FACEIT.",12,GOLD)
	elif live and not L.human_eligible(c,worldwide):
		label(ui,personal,"Проф. контракт исключает из OPEN; GLOBAL доступен.",12,GOLD)
	elif live and L.Moderation.banned(c,"you",day):
		label(ui,personal,"Блокировка FACEIT · вне зачёта.",12,GOLD)
	elif live and not L.Accounts.signed_in(c):
		label(ui,personal,"Войди в основной аккаунт для зачёта.",12,GOLD)
	elif live and L.Accounts.active_id(c)!="main":
		label(ui,personal,"Переключись на основной аккаунт для зачёта.",12,GOLD)
	elif live and played<L.MIN_MATCHES:
		label(ui,personal,("Восстановлено: не менее %d / %d матчей" if partial else "Допуск: %d / %d матчей")%[played,L.MIN_MATCHES],13,MUTED,true)
		meter(ui,personal,100.0*played/L.MIN_MATCHES,accent)
	elif live and rank>10 and rows.size()>=10:
		var target:=int(rows[9]["elo"])+1
		label(ui,personal,"До обгона 10-го места: %d ELO"%maxi(0,target-own_elo),13,MUTED,true)
		label(ui,personal,"Цель: %d ELO"%target,12,BLUE,true)
	elif live and rank>0:
		label(ui,personal,"Ты в глобальном топ-10. Удержи позицию!" if worldwide else "Ты в призовой зоне. Удержи позицию!",13,GOLD,true)
		if rank>1 and rank<=rows.size():
			label(ui,personal,"До обгона следующего места: %d ELO"%maxi(1,int(rows[rank-2]["elo"])+1-own_elo),12,BLUE)
		if rows.size()>10:
			label(ui,personal,"Запас над 11-м местом: %d ELO"%maxi(0,own_elo-int(rows[10]["elo"])),12,MUTED)
	elif live:
		label(ui,personal,"Сейчас игрок не допущен к зачёту.",12,GOLD)
	elif played>0 and rank==0:
		label(ui,personal,"Месяц завершён без допуска к зачёту.",12,MUTED)
	var prize:=panel(personal,Color("#222e3b") if worldwide else Color("#30251e"),Color("#587e9d") if worldwide else Color("#a76c3d"),8)
	prize.add_theme_constant_override("separation",3)
	var prize_tint: Color=BLUE if worldwide else GOLD
	label(ui,prize,"ТЕКУЩИЙ ПРОГНОЗ ПРИЗА" if live else "ИТОГОВЫЙ ПРИЗ",11,prize_tint,true)
	label(ui,prize,cash(int(own.get("prize",0))),28,prize_tint,true)
	if live and rank>10:
		label(ui,prize,"Заверши месяц в топ-10, чтобы получить минимум $%d."%int(L.prizes(worldwide)[-1]),11,MUTED)
	elif live and rank>0 and rank<=10:
		label(ui,prize,"Прогноз. Окончательная выплата в конце месяца.",11,MUTED)
	elif not live and worldwide and pool==0:
		label(ui,prize,"Архивный месяц до введения денежных призов GLOBAL.",11,MUTED)
	podium(ui,right,rows,legacy,live,worldwide,side_width<510)
	var foot: BoxContainer=HBoxContainer.new() if width>=950 else VBoxContainer.new()
	foot.add_theme_constant_override("separation",8)
	ui.page_container.add_child(foot)
	var rules:=panel(foot)
	var rules_frame:=rules.get_parent().get_parent() as PanelContainer
	rules_frame.size_flags_stretch_ratio=2.2
	section(ui,rules,"05","ЗАЧЕМ ДВА ЛАДДЕРА?",accent)
	var comparison: BoxContainer=HBoxContainer.new() if width>=1240 else VBoxContainer.new()
	comparison.add_theme_constant_override("separation",7)
	rules.add_child(comparison)
	var open_rules:=panel(comparison,Color("#30251e"),Color("#8d5739"),8)
	label(ui,open_rules,"ОТКРЫТЫЙ  /  "+cash(L.prize_pool(false)),16,GOLD,true)
	label(ui,open_rules,"ПУТЬ В ПРОФИ",12,GOLD,true)
	label(ui,open_rules,"Шанс для игроков без проф. контракта заработать и проявить себя, не конкурируя с профессионалами.",13,TEXT)
	var global_rules:=panel(comparison,Color("#222e3b"),Color("#526f90"),8)
	label(ui,global_rules,"ОБЩИЙ  /  "+cash(L.prize_pool(true)),16,BLUE,true)
	label(ui,global_rules,"МИРОВАЯ ЭЛИТА",12,BLUE,true)
	label(ui,global_rules,"Главный мировой рейтинг: профи и обычные игроки соревнуются вместе за повышенные призы.",13,TEXT)
	label(ui,rules,"КАК ПОПАСТЬ В ЗАЧЁТ",15,TEXT,true)
	var rule_number:=0
	for item in [
		"10 завершённых рейтинговых матчей за календарный месяц на основном аккаунте.",
		"Места по текущему Elo; при равенстве — по ID аккаунта. Победы — статистика, не дополнительные очки.",
		"OPEN исключает проф. контракты; GLOBAL допускает их. Подписание контракта не обнуляет GLOBAL.",
		"Только реальные рейтинговые матчи. Твинки, бустинг и предыстория не учитываются; заблокированные игроки исключаются.",
		"Топ-10 получает призы один раз в конце месяца. При допуске к обоим ладдерам можно получить оба приза.",
		"Первого числа зачёт обнуляется; Elo и архив результатов сохраняются."
	]:
		rule_number+=1
		var rule_line:=row(rules,8)
		var chip:=label(ui,rule_line,"%02d"%rule_number,12,accent,true)
		chip.custom_minimum_size.x=23
		var detail:=label(ui,rule_line,item,13,TEXT)
		detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var history:=panel(foot,Color("#202124"),Color("#43454a"),8)
	section(ui,history,"06","АРХИВ МЕСЯЦЕВ",accent)
	label(ui,history,"Завершено месяцев: %d"%archive.size(),12,MUTED)
	if archive.is_empty(): label(ui,history,"Первый месяц появится здесь после подведения итогов.",13,MUTED)
	var archived_keys: Array=archive.keys()
	archived_keys.sort_custom(func(a,b):return int(a)>int(b))
	for archive_key in archived_keys.slice(0,3):
		var archived: Dictionary=archive[archive_key]
		var month_card:=panel(history,Color("#26282c"),accent.darkened(0.45) if int(archive_key)==key else Color("#404248"),6)
		var month_button: Button=ui._button(month_name(ui,int(archive_key)),func(): _change_month(ui,int(archive_key)),false)
		action_skin(month_button,accent,int(archive_key)==key)
		month_card.add_child(month_button)
		var top: Array=archived.get("top",[])
		if not top.is_empty():
			label(ui,month_card,"Победитель: "+str(top[0].get("name","—"))+"  ·  "+str(top[0].get("elo","—"))+" ELO",12,TEXT,true)
		else: label(ui,month_card,"Нет допущенных игроков",12,MUTED)
		label(ui,month_card,"Выплачено: "+cash(int(archived.get("paid",0))),12,accent,true)
	var previous: Dictionary=archive.get(str(current-1),{})
	var last: Dictionary=previous.get("own",{})
	label(ui,history,"Прошлый месяц: #%d · %s"%[int(last["rank"]),cash(int(last.get("prize",0)))] if int(last.get("rank",0))>0 else "В прошлом месяце вне зачёта" if not last.is_empty() else "Нет личного результата за прошлый месяц",13,MUTED)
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

# Historical standings do not contain a role snapshot in older saves.
static func _shown_role(ui,entry: Dictionary,live: bool) -> String:
	if entry.is_empty(): return "—"
	if not live: return RoleDisplay.preferred(entry)
	return RoleDisplay.preferred(ui.career if str(entry.get("id",""))=="you" else RoleWorld.profile(ui.career,str(entry.get("id",""))))
