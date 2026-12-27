extends RefCounted
## Native monthly ranking: share the ordinary FACEIT leaderboard's typography,
## buttons and surfaces. No copies of standings, qualification or payout logic.
const R = preload("res://scripts/stats_ui/ladder_leaders.gd")
const L = preload("res://scripts/faceit_monthly_ladder.gd")
const Dates = preload("res://scripts/career_dates.gd")
const Art = preload("res://scripts/faceit_monthly_art.gd")
const RoleDisplay = preload("res://scripts/role_choice.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const Layout = preload("res://scripts/faceit_monthly_layout.gd")
const TEXT := R.PAPER
const MUTED := R.MUTED
const PANEL := R.PANEL
const RAISED := R.HEAD
const EDGE := R.LINE
const FIELD := Color("#14171b")
const ORANGE := R.ORANGE
const GOLD := R.GOLD
const GREEN := R.GREEN
const REGULAR = R.FONT
const BOLD = R.BOLD

static func cash(amount: int) -> String:
	var raw:=str(maxi(0,amount))
	var out:=""
	for i in raw.length():
		if i>0 and (raw.length()-i)%3==0: out+=" "
		out+=raw[i]
	return "$"+out

static func month_name(_ui,key: int) -> String:
	return "%s %d"%[["Январь","Февраль","Март","Апрель","Май","Июнь","Июль","Август","Сентябрь","Октябрь","Ноябрь","Декабрь"][posmod(key,12)],floori(float(key)/12.0)]

static func skin(bg: Color,edge: Color,radius: int=8,x: int=0,y: int=0) -> StyleBoxFlat:
	var s:=R.skin(bg,edge,radius)
	if edge.a<=0:s.set_border_width_all(0)
	s.content_margin_left=x;s.content_margin_right=x;s.content_margin_top=y;s.content_margin_bottom=y
	return s

static func row(p:Control,gap:int=8)->HBoxContainer: return R.box(p,false,gap) as HBoxContainer
static func column(p:Control,gap:int=6)->VBoxContainer: return R.box(p,true,gap) as VBoxContainer

static func panel(p:Control,bg:Color=PANEL,edge:Color=EDGE,x:int=16,y:int=12)->VBoxContainer:
	var frame:=PanelContainer.new()
	R.exact(frame);frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",skin(bg,edge,8,x,y))
	p.add_child(frame)
	return column(frame,6)

static func label(_ui,p:Control,t:String,n:int=14,c:Color=TEXT,strong:bool=false)->Label:
	var l:=R.label(t,n,c,strong)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.clip_text=false;l.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	p.add_child(l);return l

static func cell(_ui,p:Control,t:String,width:int=0,n:int=14,c:Color=TEXT,align:HorizontalAlignment=HORIZONTAL_ALIGNMENT_CENTER)->Label:
	var l:=R.label(t,n,c,true,align)
	l.custom_minimum_size.x=width;p.add_child(l);return l

static func section(ui,p:Control,mark:Art.Mark,heading:String,tint:Color)->HBoxContainer:
	var h:=row(p,7);Art.make(h,mark,tint,18)
	label(ui,h,heading,18,TEXT,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return h

static func rule(p:Control,tint:Color=EDGE)->void:
	var sep:=ColorRect.new();sep.color=tint;sep.custom_minimum_size.y=1;sep.mouse_filter=Control.MOUSE_FILTER_IGNORE;p.add_child(sep)

static func meter(_ui,p:Control,value:float,tint:Color,height:int=4)->void:
	var b:=ProgressBar.new();R.exact(b);b.show_percentage=false;b.value=clampf(value,0,100)
	b.add_theme_stylebox_override("background",skin(Color("#393b3e"),Color.TRANSPARENT,2))
	b.add_theme_stylebox_override("fill",skin(tint,Color.TRANSPARENT,2))
	b.custom_minimum_size.y=height;b.mouse_filter=Control.MOUSE_FILTER_IGNORE;p.add_child(b)

static func action_skin(b:Button,accent:Color=ORANGE,selected:bool=false)->void:
	R.exact(b);b.add_theme_font_override("font",BOLD);b.add_theme_font_size_override("font_size",16)
	var fill:=Color("#30251d") if selected else Color("#23262b")
	b.add_theme_stylebox_override("normal",skin(fill,Color("#8b5331") if selected else EDGE,5,10,6))
	for kind in ["hover","pressed","hover_pressed"]:b.add_theme_stylebox_override(kind,skin(fill.lightened(.08),R.AMBER,5,10,6))
	b.add_theme_stylebox_override("disabled",skin(FIELD,EDGE,5,10,6))
	var focus:=skin(Color.TRANSPARENT,accent,5);focus.draw_center=false;focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	for key in ["font_color","font_pressed_color","font_hover_color","font_focus_color"]:b.add_theme_color_override(key,R.AMBER if selected else TEXT)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND

static func metric(ui,p:Control,head:String,value:String,tint:Color,px:int=24,badge_elo:int=0)->void:
	var v:=column(p,1)
	cell(ui,v,head,0,12,MUTED,HORIZONTAL_ALIGNMENT_LEFT).tooltip_text=head
	var h:=row(v,5)
	if badge_elo>0:h.add_child(LevelBadge.make(badge_elo,true,27))
	var number:=cell(ui,h,value,0,px,tint,HORIZONTAL_ALIGNMENT_LEFT)
	number.size_flags_horizontal=Control.SIZE_EXPAND_FILL

static func profile(ui,parent:Control,entry:Dictionary,px:int,context:Dictionary)->Button:
	var nick:=str(entry.get("name",entry.get("id","—")));var own:=str(entry.get("id",""))=="you"
	var b:Button=ui._profile_button(str(entry.get("id","")),nick+(" · ВЫ" if own else ""),28,62,"FACEIT",false,context)
	R.exact(b);b.icon=null;b.custom_minimum_size=Vector2(28,27);b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;b.clip_text=true
	b.add_theme_font_override("font",BOLD);b.add_theme_font_size_override("font_size",roundi(R.u(px)))
	for key in ["normal","disabled"]:b.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	for key in ["hover","pressed","focus"]:b.add_theme_stylebox_override(key,skin(Color("#ffffff09"),R.AMBER,4))
	b.add_theme_color_override("font_color",R.AMBER if own else TEXT);b.add_theme_color_override("font_hover_color",R.AMBER)
	parent.add_child(b);return b

static func portrait(ui,parent:Control,id:String,extent:int)->void:
	var image:=R.Art.view(R.Art.account_avatar(ui.career,id),Vector2.ONE*extent)
	image.custom_minimum_size=Vector2.ONE*extent;image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(image)

static func status(entry:Dictionary)->String:
	if bool(entry.get("partial",false)) and entry.get("status")=="MATCHES":return "Восстановлено · допуск не подтверждён"
	match str(entry.get("status","QUALIFIED" if int(entry.get("rank",0))>0 else "MATCHES")):
		"QUALIFIED":return "В зачёте"
		"PRO_CONTRACT":return "Проф. контракт · вне OPEN"
		"BANNED":return "Блокировка FACEIT"
		"NO_ACCOUNT":return "Нет основного аккаунта"
		"INACTIVE":return "Неактивен / завершил карьеру"
		_:return "До допуска: %d матч."%maxi(0,L.MIN_MATCHES-int(entry.get("played",0)))

static func _change_page(ui,page:int)->void:
	ui.set_meta("monthly_ladder_page",maxi(0,page));ui._show_page("FACEIT_MONTHLY")

static func _change_month(ui,key:int)->void:
	ui.set_meta("monthly_ladder_month",key);_change_page(ui,0)

static func official_position(ui,rank:int)->void:
	if rank<=0:return
	ui.set_meta("monthly_ladder_order","RANK");ui.set_meta("monthly_ladder_search","")
	_change_page(ui,floori(float(rank-1)/L.PRIZES.size()))
