extends RefCounted
## Approved FACEIT general ranking, variant B. All figures come from the
## ranked account list and the visible rows; no reference demo data is loaded.
const Kit = preload("res://scripts/stats_ui/kit.gd")
const Art = preload("res://scripts/visual_assets.gd")
const FONT = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const DISPLAY = preload("res://assets/ui/title_arena/fonts/barlow/BarlowCondensed_700Bold_Italic.ttf")
const MANROPE = preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf")
const SEARCH_ICON = preload("res://assets/faceit/ui/ladder_search.svg")
static var _leader_shader: Shader
const LEADER_TINT = """shader_type canvas_item;
uniform vec2 extent = vec2(520.0,160.0);
void fragment() {
	vec2 q = abs(UV * extent - extent * 0.5) - extent * 0.5 + vec2(9.0);
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 9.0;
	COLOR = vec4(mix(vec3(0.181, 0.128, 0.10), vec3(0.10, 0.114, 0.129), UV.x), 1.0 - smoothstep(-1.0, 1.0, edge));
}
"""
const PAPER := Color("#eef0f3")
const MUTED := Color("#a3abb7")
const FAINT := Color("#7d8793")
const ORANGE := Color("#ff6500")
const AMBER := Color("#ff985d")
const GOLD := Color("#f4c274")
const GREEN := Color("#55d7aa")
const RED := Color("#ff7186")
const PANEL := Color("#191d21")
const LINE := Color("#343941")
const HEAD := Color("#24272d")
const FIELDS := ["Место","Игрок","LVL","ELO","Сезон","Матчи","WR %","K/D","HS %","ADR","Рейтинг"]
const MODES := ["ELO","","LEVEL","ELO","SEASON ELO","MATCHES","WIN RATE","K/D","HS %","ADR","RATING"]
const WEIGHTS := [76.0,250.0,84.0,108.0,100.0,99.0,84.0,80.0,80.0,90.0,90.0]
const FILTERS := ["ALL","ROOKIE","SEMI-PRO","T3","T2","T1","LVL 1","LVL 2","LVL 3","LVL 4","LVL 5","LVL 6","LVL 7","LVL 8","LVL 9","LVL 10","ELITE"]
const SORTS := ["ELO","LEVEL","SEASON ELO","MATCHES","WIN RATE","K/D","HS %","ADR","RATING","AVG KILLS"]
const FILTER_NAMES := {"ALL":"Все игроки","ROOKIE":"Новичок","SEMI-PRO":"Полупрофи"}
const SORT_NAMES := {"LEVEL":"Уровень","SEASON ELO":"ELO сезона","MATCHES":"Матчи","WIN RATE":"Победы, %","RATING":"Рейтинг","AVG KILLS":"Средние убийства"}

# Reference physical 1920x1080 to native logical 2133x1200 (exact design
# coordinates rather than a second UI scale). Font sizes never shrink on resize.
static func u(px: float) -> float: return roundf(px / 0.9)
static func exact(node: Control) -> void: node.set_meta("nr_exact_design",true)
static func place(node: Control,parent: Control,x: float,y: float,w: float,h: float) -> void:
	if node.get_parent()==null: parent.add_child(node)
	exact(node)
	node.position=Vector2(x,y)
	node.size=Vector2(maxf(w,1.0),maxf(h,1.0))

static func skin(fill: Color,border: Color=LINE,radius: float=5.0,padding: float=0.0) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill; s.border_color=border
	s.set_border_width_all(1); s.set_corner_radius_all(roundi(u(radius)))
	s.set_content_margin_all(u(padding)); s.set_meta("lobby_surface",true)
	return s

static func label(text: String,px: int=14,tint: Color=PAPER,strong: bool=false,align: int=HORIZONTAL_ALIGNMENT_LEFT,font: Font=null) -> Label:
	var l:=Label.new()
	exact(l); l.text=text
	l.begin_bulk_theme_override()
	l.add_theme_font_override("font",font if font!=null else (BOLD if strong else FONT))
	l.add_theme_font_size_override("font_size",roundi(u(px)))
	l.add_theme_color_override("font_color",tint)
	l.end_bulk_theme_override()
	l.horizontal_alignment=align; l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode=TextServer.AUTOWRAP_OFF; l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text=true; l.tooltip_text=text; l.mouse_filter=Control.MOUSE_FILTER_PASS
	return l

static func panel(fill: Color=PANEL,border: Color=LINE,radius: int=9) -> Panel:
	var p:=Panel.new(); exact(p); p.add_theme_stylebox_override("panel",skin(fill,border,radius));p.mouse_filter=Control.MOUSE_FILTER_PASS
	return p

static func box(parent: Control,vertical: bool=false,gap: int=0) -> BoxContainer:
	var b: BoxContainer=VBoxContainer.new() if vertical else HBoxContainer.new()
	exact(b); b.add_theme_constant_override("separation",roundi(u(gap)))
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL; parent.add_child(b)
	return b

static func spacer(parent: Control,height: int) -> void:
	var s:=Control.new(); exact(s);s.custom_minimum_size.y=u(height);s.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(s)

static func button(parent: Control,text: String,callback: Callable,name_: String,width: float,height: float=32,kind: String="normal") -> Button:
	var b:=Button.new(); exact(b); b.name=name_;b.text=text;b.tooltip_text=text
	b.custom_minimum_size=Vector2(u(width),u(height));b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.begin_bulk_theme_override()
	b.add_theme_font_override("font",BOLD if kind in ["accent","outline","selected"] else FONT)
	b.add_theme_font_size_override("font_size",roundi(u(14)))
	var fill:=Color("#22262b");var edge:=LINE;var ink:=PAPER
	if kind=="accent": fill=ORANGE;edge=ORANGE;ink=Color("#111317")
	elif kind in ["outline","selected"]: fill=Color("#31241c");edge=Color("#a65d33");ink=AMBER
	elif kind=="header": fill=Color.TRANSPARENT;edge=Color.TRANSPARENT;ink=MUTED
	var normal:=skin(fill,edge,5,4)
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",skin(fill.lightened(0.10),AMBER,5,4))
	b.add_theme_stylebox_override("pressed",skin(fill.darkened(0.12),ORANGE,5,4))
	b.add_theme_stylebox_override("disabled",skin(Color("#171b1f"),Color("#2b2f36"),5,4))
	b.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,AMBER,5,0))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: b.add_theme_color_override(state,ink)
	b.add_theme_color_override("font_disabled_color",Color("#737b87"));b.clip_text=true;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.end_bulk_theme_override()
	b.pressed.connect(callback); parent.add_child(b); return b

static func text_in(p: Control,text: String,px: int,x: float,y: float,w: float,h: float,tint: Color=PAPER,strong: bool=false,align: int=HORIZONTAL_ALIGNMENT_LEFT,font: Font=null) -> Label:
	var l:=label(text,px,tint,strong,align,font);place(l,p,x,y,w,h);return l

static func avatar(p: Control,ui,id: String,x: float,y: float,size_: float) -> void:
	var frame:=panel(Color("#171b1f"),LINE,5);place(frame,p,x,y,size_,size_)
	var t:=Art.view(Art.account_avatar(ui.career,id),Vector2(size_-2,size_-2));t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	place(t,frame,1,1,size_-2,size_-2)

static func badge(p: Control,elo: int,rank: int,x: float,y: float,size_: float) -> Control:
	var b:=Kit.LevelBadge.make(elo,true,size_,rank,size_);place(b,p,x,y,size_,size_)
	return b

static func person_meta(ui,id: String) -> Array:
	var person: Dictionary=Kit.World.profile(ui.career,id)
	var age:=Kit.AgeUI.caption(person,int(ui.career.get("day",1)),"ru")
	var role:=Kit.RoleDisplay.preferred(ui.career if id=="you" else person)
	return [person,age,role]

static func meta_in(p: Control,ui,id: String,x: float,y: float,w: float,h: float,px: int,row: bool) -> void:
	var meta:=person_meta(ui,id)
	var age:=str(meta[1]);var role:=str(meta[2]);var age_w:=0.0
	if not age.is_empty():
		var l:=text_in(p,age,px,x,y,w,h,MUTED);l.tooltip_text=Kit.AgeUI.hint(meta[0],int(ui.career.get("day",1)),"ru")
		l.name="LadderPlayerAge" if row else "LeaderAge"
		age_w=minf(w,FONT.get_string_size(age,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(u(px))).x+u(4));l.size.x=age_w
	if role!="—" and w>age_w+u(12):
		var l:=text_in(p,("· " if age_w>0 else "")+role,px,x+age_w,y,w-age_w,h,MUTED)
		if not row: _pin_x(l)
		l.name="LadderPlayerRole" if row else "LeaderRole";l.tooltip_text=Kit.RoleDisplay.hint(role,true,false)

static func profile_name(p: Control,ui,id: String,nickname: String,x: float,y: float,w: float,h: float,px: int,context: Dictionary,own: bool=false) -> Button:
	var b: Button=ui._profile_button(id,nickname,18,1,"",false,context)
	exact(b);b.icon=null;b.custom_minimum_size=Vector2.ZERO;b.add_theme_font_override("font",BOLD);b.add_theme_font_size_override("font_size",roundi(u(px)))
	for state in ["normal","disabled"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["hover","pressed","focus"]: b.add_theme_stylebox_override(state,skin(Color("#ffffff09"),AMBER,4))
	b.add_theme_color_override("font_color",AMBER if own else PAPER);b.add_theme_color_override("font_hover_color",AMBER)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.clip_text=true;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.tooltip_text="Открыть профиль: "+nickname
	place(b,p,x,y,w,h);Kit.ClubBadge.attach_current(ui,b,id,false,Kit.ClubBadge.INLINE_SIZE,context);return b

static func jump_to(ui,index: int,pages: int) -> void:
	if ui.active_page!="LADDER":return
	ui.ladder_page=clampi(index,0,pages-1);ui._show_page("LADDER")

static func my_position(ui,rank: int) -> void:
	if rank<=0 or ui.active_page!="LADDER":return
	ui.ladder_search="";ui.ladder_filter="ALL";ui.ladder_sort="ELO";ui.ladder_sort_ascending=false
	ui.ladder_page=floori(float(rank-1)/Kit.LADDER_PAGE_SIZE);ui._show_page("LADDER")

static func header(parent: Control,count: int,width: float) -> void:
	var root:=Control.new();exact(root);root.custom_minimum_size.y=u(52);parent.add_child(root)
	var title:=text_in(root,"Рейтинг",34,0,0,width,u(38),PAPER,true)
	var desc:=text_in(root,"EU · Общий ELO · Соревновательный рейтинг",15,0,u(38),width,u(20),MUTED)
	var marker:=panel(Color("#27221d"),Color("#65482f"),7);root.add_child(marker)
	var caption:=text_in(marker,"●  ОБЩИЙ РЕЙТИНГ · %d АККАУНТОВ"%count,14,u(12),0,u(353),u(32),AMBER,true)
	var note:=text_in(root,"Данные текущей карьеры",12,0,u(38),width,u(18),FAINT,false,HORIZONTAL_ALIGNMENT_RIGHT)
	var fit:=func():
		var w:=root.size.x;var wide:=w>=u(920)
		marker.visible=wide;note.visible=wide
		var mw:=u(377) if wide else 0.0
		place(marker,root,w-mw,0,maxf(1,mw),u(32));caption.size.x=maxf(1,mw-u(24))
		title.size.x=maxf(1,w-mw-u(10));desc.size.x=maxf(1,w-mw-u(10));note.position.x=w-mw;note.size.x=maxf(1,mw)
	root.resized.connect(fit);fit.call_deferred()

# Preserve the offsets at the reference width as each edge starts
# following its fraction of the parent. Vertical coordinates stay fixed.
static func _pin_x(node: Control,left: float=0.0,right: float=1.0) -> void:
	# Detached controls have no viewport rect yet. Compute both offsets
	# explicitly against the card, otherwise its width gets added twice.
	var width: float=node.get_parent().size.x
	var origin:=node.position.x
	var end:=origin+node.size.x
	node.set_anchor(SIDE_RIGHT,right)
	node.set_anchor(SIDE_LEFT,left)
	node.offset_left=origin-left*width
	node.offset_right=end-right*width

static func leaders(parent: Control,ui,rankings: Array,own_rank: int,width: float,context: Dictionary,population: int) -> void:
	var root:=Control.new();exact(root);root.name="LadderLeaderCards";parent.add_child(root)
	# Bind immutable card content once. Only geometry follows the parent
	# while the browser, sidebar and vertical scroll bar settle.
	var cards:Array[Panel]=[]
	if rankings.is_empty(): own_rank=0
	var badge_anchor:=220.0/481.0
	var w:=u(400)
	for i in range(4):
		var card:=panel(Color("#29221e") if i==0 else PANEL,Color("#7e492e") if i==0 else (Color("#5a4939") if i==3 else LINE),9)
		card.name="LadderOwnCard" if i==3 else "LadderLeader%d"%(i+1);root.add_child(card);cards.append(card)
		card.size=Vector2(w,u(145))
		if i==0:
			var gradient:=ColorRect.new();gradient.name="LeaderTint";gradient.mouse_filter=Control.MOUSE_FILTER_IGNORE
			# Share the program across visits. The extent belongs to this card.
			if _leader_shader==null:
				_leader_shader=Shader.new()
				_leader_shader.code=LEADER_TINT
			var material:=ShaderMaterial.new()
			material.shader=_leader_shader
			gradient.material=material
			place(gradient,card,1,1,w-2,u(145)-2)
			_pin_x(gradient)
			gradient.resized.connect(func(): material.set_shader_parameter("extent",gradient.size))
			material.set_shader_parameter("extent",gradient.size)
			var accent:=ColorRect.new();accent.color=ORANGE;accent.mouse_filter=Control.MOUSE_FILTER_IGNORE;place(accent,card,0,0,u(4),u(145))
		if i==3:
			_pin_x(text_in(card,"МОЁ МЕСТО",13,u(16),u(13),w-u(32),u(20),AMBER,true))
			var own_elo:=int(ui.career.get("elo",0))
			_pin_x(text_in(card,"#%d"%own_rank if own_rank>0 else "—",44,u(16),u(28),w*0.43,u(55),PAPER,true,HORIZONTAL_ALIGNMENT_LEFT,MANROPE),0.0,0.43)
			_pin_x(text_in(card,"из %d · TOP %s"%[population,Kit.Stats.percent(own_rank,population).replace(".",",")] if own_rank>0 else "Нет позиции",14,u(16),u(76),w*0.48,u(19),MUTED),0.0,0.48)
			var bx:=w*badge_anchor
			_pin_x(badge(card,own_elo,own_rank,bx,u(41),u(47)),badge_anchor,badge_anchor)
			_pin_x(text_in(card,"%d ELO"%own_elo,26,bx+u(59),u(44),maxf(1,w-bx-u(71)),u(44),ORANGE,true),badge_anchor)
			var b:=button(card,"Моё место →",func():my_position(ui,own_rank),"LadderOwnCardAction",1,31,"outline");b.disabled=own_rank<=0;place(b,card,u(16),u(103),w-u(32),u(31))
			_pin_x(b)
			continue
		_pin_x(text_in(card,"ЛИДЕР ОБЩЕГО РЕЙТИНГА" if i==0 else "МЕСТО #%d"%(i+1),13,u(15),u(13),w-u(30),u(20),AMBER if i==0 else MUTED,true))
		if i>=rankings.size(): _pin_x(text_in(card,"Нет данных",20,u(15),u(44),w-u(30),u(45),MUTED));continue
		var p:Dictionary=rankings[i];var id:=str(p["id"]);var elo:=int(p["elo"])
		avatar(card,ui,id,u(15),u(42),u(62));var text_width:=maxf(u(70),w-u(105)-(u(50) if i==0 else 0))
		_pin_x(profile_name(card,ui,id,str(p["name"]),u(90),u(37),text_width,u(34),25,context,id=="you"))
		meta_in(card,ui,id,u(90),u(69),text_width,u(20),13,false)
		badge(card,elo,i+1,u(90),u(95),u(35))
		var value:=str(elo);var val_w:=BOLD.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(u(29))).x+u(6)
		text_in(card,value,29,u(136),u(94),minf(val_w,w-u(153)),u(42),ORANGE if i==0 else PAPER,true)
		_pin_x(text_in(card,"ELO",13,u(136)+val_w,u(112),maxf(1,w-u(146)-val_w),u(22),MUTED,true))
		if i==0:
			_pin_x(text_in(card,"#1",43,w-u(65),u(13),u(50),u(58),ORANGE,true,HORIZONTAL_ALIGNMENT_RIGHT,DISPLAY),1.0,1.0)
			_pin_x(text_in(card,"Общий ELO",12,w-u(100),u(102),u(84),u(22),MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT),1.0,1.0)
	var last:=[-1.0]
	var fit:=func():
		var available:=root.size.x if root.size.x>100 else width
		if absf(available-last[0])<0.5:return
		last[0]=available;var cols:=4 if available>=u(1450) else (2 if available>=u(680) else 1);var gap:=u(10);var h:=u(145)
		root.custom_minimum_size.y=ceili(4.0/cols)*h+(ceili(4.0/cols)-1)*gap
		var weights:=[476.0,340.0,340.0,481.0];var total:=1637.0;var x:=0.0
		for i in range(4):
			var cw:float=(available-gap*3)*weights[i]/total if cols==4 else (available-gap*(cols-1))/cols
			if i%cols==0:x=0.0
			place(cards[i],root,x,floori(float(i)/cols)*(h+gap),cw,h);x+=cw+gap
	root.custom_minimum_size.y=u(145);root.resized.connect(fit);fit.call_deferred()

static func flow(parent: Control,wide: bool,gap: int=7) -> Control:
	if wide:return box(parent,false,gap)
	var f:=HFlowContainer.new();exact(f);f.add_theme_constant_override("h_separation",roundi(u(gap)));f.add_theme_constant_override("v_separation",roundi(u(gap)));f.size_flags_horizontal=Control.SIZE_EXPAND_FILL;parent.add_child(f);return f

static func picker(parent: Control,ui,title: String,options: Array,names: Dictionary,selected: String,callback: Callable,width: float,key: String) -> void:
	var p:=OptionButton.new();exact(p);p.name=key;p.fit_to_longest_item=false;p.custom_minimum_size=Vector2(u(width),u(40));p.clip_text=true;p.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	p.add_theme_font_override("font",BOLD);p.add_theme_font_size_override("font_size",roundi(u(14)));p.add_theme_color_override("font_color",PAPER)
	for state in ["normal","hover","pressed","focus"]:
		var s:=skin(Color("#22262b"),AMBER if state=="focus" else LINE,5,8);s.content_margin_top=u(13);s.content_margin_bottom=0;p.add_theme_stylebox_override(state,s)
	for item in options:p.add_item(str(names.get(item,ui._t(str(item)))))
	p.select(maxi(0,options.find(selected)));p.item_selected.connect(func(i: int):callback.call(str(options[i])));parent.add_child(p)
	var l:=text_in(p,title,10,u(12),u(2),u(width)-u(24),u(15),MUTED,true);l.mouse_filter=Control.MOUSE_FILTER_IGNORE

static func controls(parent: Control,ui,wide: bool) -> void:
	var row:=flow(parent,wide)
	picker(row,ui,"ФИЛЬТР",FILTERS,FILTER_NAMES,ui.ladder_filter,func(value: String):ui.ladder_filter=value;ui.ladder_page=0;ui._show_page("LADDER"),180,"LadderFilter")
	picker(row,ui,"СОРТИРОВКА",SORTS,SORT_NAMES,ui.ladder_sort,func(value: String):Kit._ladder_sort(ui,value),165,"LadderSort")
	button(row,"По возрастанию ↑" if ui.ladder_sort_ascending else "По убыванию ↓",func():Kit._ladder_sort(ui,ui.ladder_sort,true),"LadderSortDirection",185,40)
	var search:=LineEdit.new();exact(search);search.name="FaceitLadderSearch";search.placeholder_text="Найти игрока";search.text=ui.ladder_search;search.custom_minimum_size=Vector2(u(200),u(40));search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.add_theme_font_override("font",FONT);search.add_theme_font_size_override("font_size",roundi(u(14)));search.add_theme_color_override("font_color",PAPER);search.add_theme_color_override("font_placeholder_color",MUTED);row.add_child(search)
	for state in ["normal","focus"]:
		var s:=skin(Color("#13171c"),AMBER if state=="focus" else LINE,5,12);s.content_margin_left=u(36);search.add_theme_stylebox_override(state,s)
	var magnifier:=Art.view(SEARCH_ICON,Vector2(u(20),u(20)));magnifier.mouse_filter=Control.MOUSE_FILTER_IGNORE;place(magnifier,search,u(10),u(10),u(20),u(20))
	var apply:=func():ui.ladder_search=search.text.strip_edges();ui.ladder_page=0;ui._show_page("LADDER")
	search.text_submitted.connect(func(_value: String):apply.call());button(row,"Найти",apply,"FaceitLadderApply",98,40)
	button(row,"Сброс",func():ui.ladder_search="";ui.ladder_filter="ALL";ui.ladder_sort="ELO";ui.ladder_sort_ascending=false;ui.ladder_page=0;ui._show_page("LADDER"),"FaceitLadderReset",98,40)
	button(row,"ТОП-20 сезона ↗",Callable(ui,"_show_page").bind("FACEIT_SEASON"),"LadderSeasonTop",195,40,"outline")

static func navigation(parent: Control,ui,pages: int,total: int,own_rank: int,suffix: String,wide: bool) -> void:
	var row:=flow(parent,wide,6);row.name="LadderNavigation"+suffix;var i:=int(ui.ladder_page)
	var first:=button(row,"«",func():jump_to(ui,0,pages),"LadderFirst"+suffix,35);first.disabled=i==0;first.tooltip_text="Первая страница"
	var prev:=button(row,"‹ Назад",func():jump_to(ui,i-1,pages),"LadderPrevious"+suffix,83);prev.disabled=i==0
	var caption:="Стр. %d / %d · %d–%d из %d"%[i+1,pages,i*10+1 if total>0 else 0,mini((i+1)*10,total),total]
	var counter:=label(caption,14,PAPER,true);counter.name="LadderPageCounter"+suffix;counter.custom_minimum_size=Vector2(maxf(u(204),BOLD.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(u(14))).x+u(10)),u(32));row.add_child(counter)
	var next:=button(row,"Далее ›",func():jump_to(ui,i+1,pages),"LadderNext"+suffix,85,32,"accent");next.disabled=i>=pages-1
	var last:=button(row,"»",func():jump_to(ui,pages-1,pages),"LadderLast"+suffix,35);last.disabled=i>=pages-1;last.tooltip_text="Последняя страница"
	var spin:=SpinBox.new();exact(spin);spin.name="LadderPageJump"+suffix;spin.min_value=1;spin.max_value=pages;spin.step=1;spin.value=i+1;spin.custom_minimum_size=Vector2(u(61),u(32));spin.tooltip_text="Номер страницы";row.add_child(spin)
	var field:=spin.get_line_edit();exact(field);field.add_theme_font_override("font",BOLD);field.add_theme_font_size_override("font_size",roundi(u(14)));field.add_theme_stylebox_override("normal",skin(Color("#14171b"),LINE,5,3))
	button(row,"Перейти",func():jump_to(ui,int(spin.value)-1,pages),"LadderGo"+suffix,85)
	if wide:
		var fill:=Control.new();exact(fill);fill.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(fill)
	var mine:=button(row,"Моё место",func():my_position(ui,own_rank),"LadderMyPosition"+suffix,135,32,"outline");mine.disabled=own_rank<=0

static func kd_hint(e: Dictionary) -> String:
	var hint:="Последние %d матчей: %d K / %d D"%[int(e["count"]),int(e["kills"]),int(e["deaths"])]
	if int(e["count"])<int(e["sample_size"]):hint+="\nПропущены неполные записи."
	if int(e["pre_count"])>0:hint+="\nПосле старта: %d матчей · K/D %s\nПредыстория: %d матчей · K/D %s"%[int(e["live_count"]),"%.2f"%float(e["live_kd"]) if e["live_kd_available"] else "—",int(e["pre_count"]),"%.2f"%float(e["pre_kd"]) if e["pre_kd_available"] else "—"]
	return hint

static func values(e: Dictionary,rank: int) -> Array:
	var known:=int(e["count"])>0
	return ["#%d"%rank,"","",str(int(e["elo"])),"%+d"%int(e["season_gain"]),str(int(e["matches"])),"%.0f%%"%float(e["winrate"]) if known else "—",("%.2f"%float(e["kd"])).replace(".",",") if bool(e["kd_available"]) else "—","%.0f%%"%float(e["hs"]) if known else "—",("%.1f"%float(e["adr"])).replace(".",",") if float(e["adr"])>=0 else "—",("%.2f"%float(e["rating"])).replace(".",",") if float(e["rating"])>=0 else "—"]

static func table_row(parent: Control,ui,e: Dictionary,rank: int,i: int,context: Dictionary) -> Dictionary:
	var own:=str(e["id"])=="you";var band:=panel(Color("#2b231e") if own else (Color("#191d22") if i%2==0 else Color("#1c2025")),Color("#9e5e37") if own else LINE,5)
	band.name="LadderRow%d"%i;band.set_meta("profile_id",str(e["id"]));band.set_meta("global_rank",int(e["rank"]));parent.add_child(band)
	if own:var rail:=ColorRect.new();rail.color=ORANGE;rail.mouse_filter=Control.MOUSE_FILTER_IGNORE;place(rail,band,0,0,u(3),u(41))
	var text:=values(e,rank);var cells:Array[Control]=[]
	var tint:=AMBER if own else (GOLD if rank==1 else Color("#d7dbe0") if rank==2 else Color("#d9a780") if rank==3 else PAPER)
	var rank_label:=label(str(text[0]),18 if rank<=3 else 15,tint,true,HORIZONTAL_ALIGNMENT_CENTER);band.add_child(rank_label);cells.append(rank_label)
	var identity:=Control.new();exact(identity);identity.name="LadderPlayerIdentity";band.add_child(identity);cells.append(identity)
	var id:=str(e["id"]);avatar(identity,ui,id,u(11),u(4),u(34))
	var b:=profile_name(identity,ui,id,str(e["name"])+(" · ВЫ" if own else ""),u(54),u(2),u(185),u(22),16,context,own)
	var meta:=Control.new();exact(meta);meta.clip_contents=true;place(meta,identity,u(54),u(23),u(185),u(17));meta_in(meta,ui,id,0,0,u(185),u(17),11,true)
	var arrow:=text_in(identity,"›",18,u(240),0,u(20),u(41),FAINT,false,HORIZONTAL_ALIGNMENT_CENTER)
	if bool(e.get("potential_account_buyer",false)) or bool(e.get("potential_smurf",false)):
		var warning:=Kit.World.ACCOUNT_BUYER_LABEL if bool(e.get("potential_account_buyer",false)) else "Возможный смурф"
		var flag:=text_in(identity,"⚠",13,u(218),0,u(22),u(41),GOLD,true,HORIZONTAL_ALIGNMENT_CENTER);flag.tooltip_text=warning+" · Не доказательство."
		b.tooltip_text+="\n"+flag.tooltip_text
	var lvl:=Kit.LevelBadge.make(int(e["elo"]),true,u(32),int(e["rank"]),u(32));band.add_child(lvl);cells.append(lvl)
	for k in range(3,11):
		var ink:=ORANGE if k==3 else GREEN if k==4 and int(e["season_gain"])>=0 else RED if k==4 else PAPER
		if k==6 and int(e["count"])>0:ink=GREEN if float(e["winrate"])>=55.0 else RED if float(e["winrate"])<45 else PAPER
		if k==10:ink=GREEN if float(e["rating"])>=1.15 else GOLD if float(e["rating"])>=0.95 else RED if float(e["rating"])>=0 else MUTED
		var l:=label(str(text[k]),16 if k in [3,10] else 14,ink,k in [3,4,10],HORIZONTAL_ALIGNMENT_CENTER);band.add_child(l);cells.append(l)
		if k==7:l.tooltip_text=kd_hint(e)
	return {"band":band,"cells":cells,"identity":identity,"profile":b,"meta":meta,"arrow":arrow}

static func table(parent: Control,ui,rows: Array,context: Dictionary) -> void:
	var scroll:=ScrollContainer.new();exact(scroll);scroll.name="LadderTableScroll";scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO;scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.custom_minimum_size.y=u(480);parent.add_child(scroll)
	var canvas:=Control.new();exact(canvas);canvas.name="LadderTable";canvas.size_flags_horizontal=Control.SIZE_EXPAND_FILL;canvas.custom_minimum_size=Vector2(u(1180),u(480));scroll.add_child(canvas)
	var head:=panel(HEAD,LINE,5);canvas.add_child(head);var heads:Array[Control]=[]
	for i in range(FIELDS.size()):
		var mode:=str(MODES[i]);var selected:bool=ui.ladder_sort==mode and i!=0
		var title:=str(FIELDS[i])+(" ↑" if ui.ladder_sort_ascending else " ↓") if selected else str(FIELDS[i])
		if mode.is_empty():var l:=label(title,13,MUTED,true);head.add_child(l);heads.append(l)
		else:
			var b:=button(head,title,func():Kit._ladder_sort(ui,mode,true),"LadderSortHeader%d"%i,1,1,"selected" if selected else "header");b.add_theme_font_override("font",BOLD);b.add_theme_font_size_override("font_size",roundi(u(13)));heads.append(b)
	var bands:Array[Dictionary]=[]
	for i in range(rows.size()):bands.append(table_row(canvas,ui,rows[i][0],int(rows[i][1]),i,context))
	var empty:=text_in(canvas,"Игроки не найдены. Проверьте поиск и фильтр.",16,0,u(95),u(800),u(40),MUTED,true,HORIZONTAL_ALIGNMENT_CENTER);empty.visible=rows.is_empty()
	# Both resize signals and the initial deferred fit often have the same
	# width. Only the scrollbar allowance also depends on the outer width.
	var fitted_width:=[-1.0]
	var adjust:=func():
		var needs_scroll:=scroll.size.x+1.0<canvas.custom_minimum_size.x
		scroll.custom_minimum_size.y=u(480)+(u(14) if needs_scroll else 0.0)
		var w:=maxf(canvas.size.x,u(1180))
		if fitted_width[0]==w: return
		fitted_width[0]=w
		var sum:=0.0
		for weight in WEIGHTS:sum+=weight
		place(head,canvas,0,0,w,u(36));empty.size.x=w
		var x:=0.0
		for j in range(11):
			var cw:float=w*WEIGHTS[j]/sum;var inset:=u(12) if j==1 else u(2);place(heads[j],head,x+inset,u(2),cw-inset-u(2),u(32));x+=cw
		for i in range(bands.size()):
			var d:=bands[i];var p:Panel=d.band;place(p,canvas,0,u(40+44*i),w,u(41));x=0.0
			for j in range(11):
				var cw:float=w*WEIGHTS[j]/sum;var c:Control=d.cells[j]
				if j==2:place(c,p,x+(cw-u(32))/2,u(4),u(32),u(32))
				else:place(c,p,x,0,cw,u(41))
				if j==1:
					var nw:=maxf(u(40),cw-u(96));d.profile.size.x=nw;d.meta.size.x=nw;d.arrow.position.x=cw-u(23)
				x+=cw
	canvas.resized.connect(adjust);scroll.resized.connect(adjust);adjust.call_deferred()

# Compare only the values displayed by the ten rows and three leaders.
# The transient ownership snapshot and live player dictionaries must never
# survive this build. Recheck badges, portraits and ranks on every return.
static func _display_key(ui,rows: Array,population: int,own_rank: int,wide: bool,context: Dictionary) -> Array:
	var day:=int(ui.career.get("day",1))
	var key: Array=[population,own_rank,int(ui.career.get("elo",0)),day,wide,ui.ui_language,ui.page_container.theme,rows]
	for row in rows:
		var id:=str(row[0].id)
		var meta:=person_meta(ui,id)
		key.append([meta[1],meta[2],Kit.AgeUI.hint(meta[0],day,"ru"),meta[0].is_empty(),
			Kit.ClubBadge.current(ui,id,false,context),Art.account_avatar(ui.career,id)])
	return key

static func build(ui,rankings: Array,indices: Array[int],season_ranks: Dictionary,direct: bool,own_rank: int,population: int) -> void:
	# Isolated body in the actual page; shared FACEIT shell remains responsible
	# for navigation and the real browser/time chrome.
	var width:=Kit.Layout.workspace_size(ui).x;var wide:=width>=u(1330);var total:=population if direct else indices.size();var pages:=maxi(1,ceili(float(total)/Kit.LADDER_PAGE_SIZE))
	ui.ladder_page=clampi(int(ui.ladder_page),0,pages-1)
	var rows:Array=[];var offset:=int(ui.ladder_page)*Kit.LADDER_PAGE_SIZE
	for i in range(offset,mini(offset+Kit.LADDER_PAGE_SIZE,total)):
		var j:int=i if direct else indices[i];var e:=Kit.Stats.ranking_row(ui.career,rankings[j],j+1)
		rows.append([e,int(season_ranks[e["id"]] if ui.ladder_sort=="SEASON ELO" else e["rank"])])
	var context:=Kit.ClubBadge.ui_context(ui.career)
	var display: Array=[]
	if ui.get("navigation_controller")!=null:
		if direct and ui.ladder_page==0:
			display=_display_key(ui,rows,population,own_rank,wide,context)
		var saved: Control=ui.navigation_controller.take_ladder(display)
		if saved!=null:
			ui.page_container.add_child(saved)
			return
	var outer:=MarginContainer.new();exact(outer);outer.name="FaceitLadderLeaders";outer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	# Keep the theme local to the detached page across tab changes.
	outer.theme=ui.page_container.theme
	outer.add_theme_constant_override("margin_left",roundi(u(12)));outer.add_theme_constant_override("margin_right",roundi(u(12)))
	var body:=box(outer,true,8)
	header(body,population,width);leaders(body,ui,rankings,own_rank,width,context,population)
	var shell:=PanelContainer.new();exact(shell);shell.add_theme_stylebox_override("panel",skin(PANEL,LINE,10));body.add_child(shell)
	var margin:=MarginContainer.new();exact(margin);margin.add_theme_constant_override("margin_left",roundi(u(15)));margin.add_theme_constant_override("margin_right",roundi(u(15)));margin.add_theme_constant_override("margin_top",roundi(u(5)));margin.add_theme_constant_override("margin_bottom",roundi(u(11)));shell.add_child(margin)
	var content:=box(margin,true);var title_row:=box(content,not wide,4)
	var title:=label("Все игроки",20,PAPER,true);title.custom_minimum_size.y=u(26);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title_row.add_child(title)
	var note:=label("Матчи — за карьеру · показатели — последние 20 матчей",12,MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT if wide else HORIZONTAL_ALIGNMENT_LEFT)
	note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if wide: note.size_flags_stretch_ratio=2.0
	title_row.add_child(note)
	spacer(content,3);controls(content,ui,wide);spacer(content,5);navigation(content,ui,pages,total,own_rank,"Top",wide);spacer(content,5)
	table(content,ui,rows,context);spacer(content,9);navigation(content,ui,pages,total,own_rank,"Bottom",wide)
	var footer:=label("Данные текущей карьеры · Общий рейтинг аккаунтов",12,FAINT);footer.custom_minimum_size.y=u(18);body.add_child(footer)
	if not display.is_empty():
		outer.set_meta("ladder_display",display)
		# Never restore an unsubmitted search, a typed page number, or scroll.
		var invalidate:=func(_value): outer.remove_meta("ladder_display")
		var search:=outer.find_child("FaceitLadderSearch",true,false) as LineEdit
		search.text_changed.connect(invalidate)
		for suffix in ["Top","Bottom"]:
			var jump:=outer.find_child("LadderPageJump"+suffix,true,false) as SpinBox
			jump.get_line_edit().text_changed.connect(invalidate)
			jump.value_changed.connect(invalidate)
		var scroll:=outer.find_child("LadderTableScroll",true,false) as ScrollContainer
		scroll.get_h_scroll_bar().value_changed.connect(invalidate)
	ui.page_container.add_child(outer)
