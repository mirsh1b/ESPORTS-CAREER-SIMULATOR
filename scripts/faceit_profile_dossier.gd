extends RefCounted

# The profile shares the standard FACEIT navigation and search bar.
const BASE:=Color("#111212")
const PANEL:=Color("#1a1b1b")
const LIFT:=Color("#252626")
const EDGE:=Color("#363737")
const ORANGE:=Color("#ff630e")
const TEXT:=Color("#f1f1ef")
const MUTED:=Color("#aaaead")
const REGULAR=preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD=preload("res://assets/career_home/inter/Inter_700Bold.ttf")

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

static func section(parent: Control,caption: String) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",skin(PANEL,EDGE,20,16,12))
	parent.add_child(panel)
	var content:=v(panel,12)
	line(content,caption,22,TEXT,true)
	rule(content)
	return content

static func mount(ui,p: Dictionary) -> Dictionary:
	var surface:=PanelContainer.new()
	surface.name="FaceitDossier"
	surface.add_theme_stylebox_override("panel",skin(BASE,Color.TRANSPARENT,0,0,0))
	surface.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	surface.size_flags_vertical=Control.SIZE_EXPAND_FILL
	ui.page_container.add_child(surface)
	var body:=v(surface,14)
	var side:=v(body,8)
	side.name="FaceitDossierPassport"
	var passport_toggle:=Button.new()
	passport_toggle.text="Профиль  ·  "+str(p.get("name",""))
	passport_toggle.tooltip_text="Показать или скрыть данные игрока"
	passport_toggle.toggle_mode=true
	passport_toggle.name="FaceitDossierPassportToggle"
	passport_toggle.clip_text=true
	passport_toggle.add_theme_stylebox_override("normal",skin(LIFT,EDGE,10,7))
	passport_toggle.add_theme_stylebox_override("pressed",skin(LIFT,ORANGE,10,7))
	side.add_child(passport_toggle)
	var stack:=v(side,6)
	stack.name="FaceitDossierRailBody"
	var work:=v(body,8)
	work.name="FaceitDossierWorkspace"
	var head:=h(work,12)
	var title:=line(head,title_for(str(ui.profile_tab)),28,TEXT,true)
	title.name="FaceitDossierPageTitle"
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var form:=v(head,4)
	form.name="FaceitDossierFormSlot"
	form.size_flags_horizontal=Control.SIZE_SHRINK_END
	var reflow:=func():
		var narrow:=readable_width(body)<990
		passport_toggle.visible=narrow
		stack.visible=not narrow or passport_toggle.button_pressed
		form.visible=not narrow and bool(form.get_meta("overview",true))
	passport_toggle.toggled.connect(func(_open: bool): reflow.call())
	body.resized.connect(reflow)
	reflow.call_deferred()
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
	var line_skin:=skin(BASE,EDGE,0,2,0)
	line_skin.set_border_width_all(0)
	line_skin.border_width_bottom=1
	frame.add_theme_stylebox_override("panel",line_skin)
	ui.fixed_page_bar.add_child(frame)
	var layout:=h(frame,12)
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
		var base:=skin(LIFT if selected else BASE,EDGE,16,10,6)
		base.set_border_width_all(0)
		if selected:
			base.border_color=ORANGE
			base.border_width_bottom=2
		c.add_theme_stylebox_override("normal",base)
		c.add_theme_stylebox_override("hover",skin(LIFT,Color.TRANSPARENT,12,10))
		c.add_theme_font_override("font",BOLD if selected else REGULAR)
		c.add_theme_font_size_override("font_size",17)
		c.add_theme_color_override("font_color",TEXT if selected else MUTED)
		c.custom_minimum_size.x=0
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

# Width of this region in physical pixels at the current canvas scale.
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
	var padding:=b.get_theme_stylebox("normal").get_minimum_size().x+14.0
	if b.icon!=null: padding+=b.get_theme_constant("icon_max_width")+b.get_theme_constant("h_separation")
	b.custom_minimum_size.x=maxf(minimum,ink+padding)

static func caption_row(parent: Control,key: String,value: String) -> void:
	var row:=h(parent,12)
	line(row,key,16,MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var right:=line(row,value,17,TEXT,true)
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	right.tooltip_text=right.text
	right.mouse_filter=Control.MOUSE_FILTER_PASS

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
