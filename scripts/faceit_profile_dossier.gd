extends RefCounted

# FACEIT A: presentation only. The caller resolves the actual account and
# permissions; this shell only arranges existing native controls.
const BASE:=Color("#111212")
const PANEL:=Color("#1a1b1b")
const LIFT:=Color("#252626")
const EDGE:=Color("#363737")
const ORANGE:=Color("#ff630e")
const TEXT:=Color("#f1f1ef")
const MUTED:=Color("#aaaead")
const REGULAR=preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD=preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const Art=preload("res://scripts/visual_assets.gd")

static func skin(bg: Color,stroke: Color,x: int=0,y: int=0,r: int=4) -> StyleBoxFlat:
	var st:=StyleBoxFlat.new()
	st.bg_color=bg
	st.border_color=stroke
	st.set_border_width_all(1 if stroke.a>0 else 0)
	st.set_corner_radius_all(r)
	for side in [SIDE_LEFT,SIDE_RIGHT]: st.set_content_margin(side,x)
	for side in [SIDE_TOP,SIDE_BOTTOM]: st.set_content_margin(side,y)
	return st

static func h(parent: Control, gap: int=8) -> HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",gap)
	parent.add_child(row)
	return row

static func v(parent: Control,gap: int=7) -> VBoxContainer:
	var stack:=VBoxContainer.new()
	stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",gap)
	parent.add_child(stack)
	return stack

static func line(parent: Control,caption: String,px: int,color: Color,heavy: bool=false) -> Label:
	var label:=Label.new()
	label.text=caption
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",BOLD if heavy else REGULAR)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text=true
	parent.add_child(label)
	return label

static func rule(parent: Control) -> void:
	var stroke:=ColorRect.new()
	stroke.color=EDGE
	stroke.custom_minimum_size.y=1
	stroke.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(stroke)

static func mount(ui,p: Dictionary) -> Dictionary:
	var surface:=PanelContainer.new()
	surface.name="FaceitDossier"
	surface.add_theme_stylebox_override("panel",skin(BASE,Color.TRANSPARENT,0,0,0))
	surface.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	surface.size_flags_vertical=Control.SIZE_EXPAND_FILL
	ui.page_container.add_child(surface)
	var body:=BoxContainer.new()
	body.add_theme_constant_override("separation",0)
	surface.add_child(body)
	var side:=PanelContainer.new()
	side.name="FaceitDossierPassport"
	var rail_style:=skin(PANEL,EDGE,19,17,0)
	rail_style.set_border_width_all(0)
	rail_style.border_width_right=1
	side.add_theme_stylebox_override("panel",rail_style)
	body.add_child(side)
	var rail:=v(side,12)
	var passport_toggle:=Button.new()
	passport_toggle.text="Паспорт  ·  "+str(p.get("name",""))
	passport_toggle.tooltip_text="Показать или скрыть паспорт игрока"
	passport_toggle.toggle_mode=true
	passport_toggle.name="FaceitDossierPassportToggle"
	passport_toggle.clip_text=true
	passport_toggle.add_theme_stylebox_override("normal",skin(LIFT,EDGE,10,7))
	passport_toggle.add_theme_stylebox_override("pressed",skin(LIFT,ORANGE,10,7))
	rail.add_child(passport_toggle)
	var stack:=v(rail,13)
	stack.name="FaceitDossierRailBody"
	passport_toggle.toggled.connect(func(on: bool): stack.visible=on)
	var work_frame:=PanelContainer.new()
	work_frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var interior:=skin(BASE,Color.TRANSPARENT,24,17,0)
	work_frame.add_theme_stylebox_override("panel",interior)
	body.add_child(work_frame)
	var work:=v(work_frame,10)
	work.name="FaceitDossierWorkspace"
	var eyebrow:=line(work,"FACEIT   /   "+str(p.get("name","")).to_upper()+"   /   ДОСЬЕ ИГРОКА",12,ORANGE,true)
	eyebrow.tooltip_text=eyebrow.text
	var head:=h(work,10)
	var title:=line(head,"Обзор результатов",37,TEXT,true)
	title.name="FaceitDossierPageTitle"
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var form:=v(head,4)
	form.name="FaceitDossierFormSlot"
	form.size_flags_horizontal=Control.SIZE_SHRINK_END
	var reflow:=func():
		if not is_instance_valid(body) or not is_instance_valid(ui.page_scroll): return
		var viewport_size: Vector2=ui.get_viewport_rect().size
		var physical_scale: float=float(ui.get_window().size.x)/maxf(1,viewport_size.x)
		var width: float=ui.page_scroll.size.x
		var narrow: bool=width<930 or width*physical_scale<990
		var small: bool=width*physical_scale<1330
		body.vertical=narrow
		passport_toggle.visible=narrow
		stack.visible=not narrow or passport_toggle.button_pressed
		side.size_flags_horizontal=Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_FILL
		side.custom_minimum_size.x=0 if narrow else clampf(width*.189,246,404)
		for edge in [SIDE_LEFT,SIDE_RIGHT]:
			interior.set_content_margin(edge,12 if narrow else (18 if small else 28))
			rail_style.set_content_margin(edge,12 if narrow else (14 if small else 21))
		rail_style.content_margin_top=8 if narrow else 18
		rail_style.content_margin_bottom=8 if narrow else 16
		rail_style.border_width_right=0 if narrow else 1
		rail_style.border_width_bottom=1 if narrow else 0
		title.add_theme_font_size_override("font_size",27 if narrow else (32 if small else 40))
		form.visible=not narrow and bool(form.get_meta("overview",true))
	reflow.call()
	body.resized.connect(reflow)
	apply_breakpoint.call_deferred(surface,true)
	surface.resized.connect(func(): apply_breakpoint.call_deferred(surface))
	return {"rail":stack,"work":work,"title":title,"form":form}

static func title_for(tab: String) -> String:
	return {"Обзор":"Обзор результатов","Информация":"Информация об игроке","Матчи":"История матчей","Аккаунт и жалобы":"Аккаунт и жалобы","Отношения":"Отношения","Тренировки":"Тренировки","Навыки":"Навыки игрока","MODES":"Другие режимы","CHEMISTRY":"Сыгранность","CAREER":"Карьера и контракт"}.get(tab,tab)

static func bind_tabs(t: TabContainer,title: Label) -> void:
	var changed:=func(index: int):
		if index<0 or index>=t.get_tab_count(): return
		title.text=title_for(t.get_tab_title(index))
		var slot:=title.get_parent().get_node_or_null("FaceitDossierFormSlot") as Control
		if slot!=null:
			slot.set_meta("overview",index==0)
			var dossier:=title.find_parent("FaceitDossier") as Control
			if dossier!=null:
				slot.visible=index==0 and readable_width(dossier)>=990
				apply_breakpoint.call_deferred(dossier,true)
	t.tab_changed.connect(changed)
	changed.call(t.current_tab)

static func mast(ui,bar: HFlowContainer,back: Button) -> void:
	var frame:=PanelContainer.new()
	frame.name="FaceitDossierMast"
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var line_skin:=skin(PANEL,EDGE,14,2,0)
	line_skin.set_border_width_all(0)
	line_skin.border_width_bottom=1
	frame.add_theme_stylebox_override("panel",line_skin)
	ui.fixed_page_bar.add_child(frame)
	var layout:=h(frame,12)
	var brand:=h(layout,6)
	brand.alignment=BoxContainer.ALIGNMENT_CENTER
	var mark:=TextureRect.new()
	mark.texture=Art.nav_icon("FACEIT",false)
	mark.modulate=ORANGE
	mark.custom_minimum_size=Vector2(22,22)
	mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brand.add_child(mark)
	var wordmark:=line(brand,"FACEIT",24,TEXT,true)
	wordmark.name="FaceitDossierWordmark"
	natural(wordmark)
	bar.reparent(layout,false)
	bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	back.reparent(layout,false)
	back.size_flags_horizontal=Control.SIZE_SHRINK_END
	back.text="‹  К матчу" if ui.has_meta("profile_match_return") else "‹  Назад"
	back.custom_minimum_size.y=32
	back.add_theme_stylebox_override("normal",skin(PANEL,EDGE,13,6))
	action_width(back,104)
	action_width.call_deferred(back,104)
	for c in bar.get_children():
		if not c is Button: continue
		var selected: bool=str(c.get_meta("profile_tab",""))==ui.profile_tab
		var caption: String=str(c.text)
		c.text=caption.left(1)+caption.substr(1).to_lower()
		var base:=skin(Color("#232424") if selected else PANEL,EDGE,12,10,0)
		base.set_border_width_all(0)
		if selected:
			base.border_color=ORANGE
			base.border_width_bottom=2
		c.add_theme_stylebox_override("normal",base)
		c.add_theme_stylebox_override("hover",skin(LIFT,Color.TRANSPARENT,12,10))
		c.add_theme_font_override("font",BOLD if selected else REGULAR)
		c.add_theme_font_size_override("font_size",15)
		c.add_theme_color_override("font_color",TEXT if selected else MUTED)
		c.custom_minimum_size.x=0
	var menu:=Button.new()
	menu.name="FaceitDossierSiteMenu"
	menu.text="Меню FACEIT"
	menu.tooltip_text="Показать или скрыть основное меню и поиск FACEIT"
	menu.toggle_mode=true
	menu.button_pressed=bool(ui.get_meta("faceit_dossier_site_tools",false))
	menu.add_theme_font_override("font",REGULAR)
	menu.add_theme_font_size_override("font_size",14)
	menu.add_theme_stylebox_override("normal",skin(PANEL,EDGE,10,6))
	menu.toggled.connect(func(on: bool):
		if not ui.faceit_workspace or ui.active_page!="PROFILE": return
		ui.set_meta("faceit_dossier_site_tools",on)
		ui.shell_sidebar.visible=on and not ui.faceit_login_required and preload("res://scripts/faceit_accounts.gd").signed_in(ui.career)
		ui.shell_topbar.visible=on)
	layout.add_child(menu)
	layout.move_child(menu,back.get_index())
	var align_brand:=func(): wordmark.visible=frame.size.x>=680
	frame.resized.connect(align_brand)
	apply_breakpoint.call_deferred(frame,true)
	frame.resized.connect(func(): apply_breakpoint.call_deferred(frame))

# Preserve card identity/focus while columns wrap below their minimum width.
static func spread(parent: Control,name: String) -> Array:
	var row:=HFlowContainer.new()
	row.name=name
	row.add_theme_constant_override("h_separation",12)
	row.add_theme_constant_override("v_separation",12)
	row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	var a:=v(row,10)
	var b:=v(row,10)
	a.custom_minimum_size.x=310
	b.custom_minimum_size.x=310
	# On a square window the logical canvas stays wide even when its pixels
	# are small. Stack the two cards instead of reducing room for actions.
	var reflow:=func():
		if not is_instance_valid(row):return
		var cell_width:=maxf(310.0,row.size.x*.54) if readable_width(row)<990 else 310.0
		a.custom_minimum_size.x=cell_width
		b.custom_minimum_size.x=cell_width
	row.resized.connect(reflow)
	reflow.call_deferred()
	return [a,b]

static func safety(ui,rail: Control,id: String) -> void:
	var ban:=preload("res://scripts/faceit_moderation.gd").ban_details(ui.career,id)
	rule(rail)
	var summary:=h(rail,8)
	var dot:=line(summary,"!" if not ban.is_empty() else "✓",19,Color("#ef8685") if not ban.is_empty() else Color("#86c99f"),true)
	natural(dot)
	dot.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var info:=v(summary,2)
	line(info,"Безопасность аккаунта",13,TEXT,true)
	var status:=line(info,"Матчмейкинг заблокирован" if not ban.is_empty() else "Нет активных ограничений",13,Color("#ef8685") if not ban.is_empty() else MUTED)
	status.tooltip_text=status.text

# Width of this actual region in the same units as the screen reference.
# No viewport or page scale is changed: the narrow layout uses a reading
# column, larger local type and wrapping native controls instead.
static func readable_width(widget: Control) -> float:
	var win:=widget.get_window()
	if win==null: return widget.size.x
	return widget.size.x*float(win.size.x)/maxf(1,widget.get_viewport_rect().size.x)

static func natural(l: Label) -> void:
	l.clip_text=false
	l.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	l.autowrap_mode=TextServer.AUTOWRAP_OFF

static func action_width(b: Button,minimum: int=0) -> void:
	b.clip_text=false
	b.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	var font:=b.get_theme_font("font")
	var ink:=ceilf(font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x)
	var padding:=b.get_theme_stylebox("normal").get_minimum_size().x+10.0
	b.custom_minimum_size.x=maxf(minimum,ink+padding)

static func caption_row(parent: Control,key: String,value: String) -> void:
	var row:=h(parent,12)
	line(row,key,15,MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var right:=line(row,value,16,TEXT,true)
	natural(right)
	right.tooltip_text=right.text

static func narrow_type(node: Node,enabled: bool) -> void:
	if node is Control:
		var c:=node as Control
		if c is Label or c is Button or c is TabBar or c is TabContainer or c is LineEdit:
			var size:=c.get_theme_font_size("font_size")
			if enabled:
				if not c.has_meta("dossier_wide_font"): c.set_meta("dossier_wide_font",size)
				# Set semantic sizes, not a compensating scale multiplier.
				var target:=32 if c is Button or c is TabBar or c is TabContainer else (30 if size<=20 else 36)
				if c.name=="FaceitDossierPageTitle": target=48
				if c.name=="ProfileHudElo" or c.name=="ProfileHudMetricValue": target=52
				if size<target: c.add_theme_font_size_override("font_size",target)
				if c is Button and not c.text.is_empty() and (c.get_parent() is HFlowContainer or c.has_meta("dossier_fit_action")):
					if not c.has_meta("dossier_wide_min"): c.set_meta("dossier_wide_min",c.custom_minimum_size)
					action_width(c)
			elif c.has_meta("dossier_wide_font"):
				c.add_theme_font_size_override("font_size",int(c.get_meta("dossier_wide_font")))
				c.remove_meta("dossier_wide_font")
				if c.has_meta("dossier_wide_min"):
					c.custom_minimum_size=c.get_meta("dossier_wide_min")
					c.remove_meta("dossier_wide_min")
		if c is Button and c.has_meta("dossier_fit_action"): action_width(c)
	for child in node.get_children(): narrow_type(child,enabled)

static func apply_breakpoint(surface: Control,force: bool=false) -> void:
	if not is_instance_valid(surface) or not surface.is_inside_tree() or surface.is_queued_for_deletion():return
	var narrow:=readable_width(surface)<990
	if not force and surface.has_meta("dossier_narrow") and bool(surface.get_meta("dossier_narrow"))==narrow:return
	surface.set_meta("dossier_narrow",narrow)
	narrow_type(surface,narrow)
