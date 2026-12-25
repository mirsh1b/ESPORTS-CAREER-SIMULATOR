extends RefCounted

const D = preload("res://scripts/stats_ui/faceit_stats_design.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const CAPTIONS := {"SUMMARY":"Карьера, динамика рейтинга и последние результаты","DETAILS":"Индивидуальная результативность и вклад в раунд","MAPS":"Результативность на каждой карте","RECORDS":"Личные достижения, стороны и версии рейтинга","LAST":"Подробный отчёт последнего сыгранного матча"}

static func _margins(n: MarginContainer,left: int,top: int,right: int,bottom: int) -> void:
	for pair in [["left",left],["top",top],["right",right],["bottom",bottom]]:
		n.add_theme_constant_override("margin_"+pair[0],D.px(pair[1]))

static func mount(ui,totals: Dictionary) -> MarginContainer:
	# The persistent shell is borrowed ONLY until this stats header exits.
	# Native Full HD captures include the 115 px browser/time chrome above
	# FACEIT; reclaim only local gutters so all game controls stay visible.
	var content:=ui.page_container.get_parent() as MarginContainer
	var top_margin:=ui.faceit_top.get_parent() as MarginContainer
	var old_content: Array[int]=[]
	var old_top: Array[int]=[]
	for e in ["left","top","right","bottom"]:
		old_content.append(content.get_theme_constant("margin_"+e))
		old_top.append(top_margin.get_theme_constant("margin_"+e))
	var old_sidebar: Vector2=ui.shell_sidebar.custom_minimum_size
	var old_topbar: Vector2=ui.shell_topbar.custom_minimum_size
	var old_side_style: StyleBox=ui.shell_sidebar.get_theme_stylebox("panel")
	var old_top_style: StyleBox=ui.shell_topbar.get_theme_stylebox("panel")
	var old_background: Color=ui.shell_background.color
	var old_gap: int=ui.fixed_page_bar.get_theme_constant("separation")
	var old_top_gap: int=ui.faceit_top.get_theme_constant("separation")
	var header_margin:=MarginContainer.new()
	header_margin.name="FaceitStatsHeader"
	D.exact(header_margin)
	ui.fixed_page_bar.add_child(header_margin)
	header_margin.tree_exiting.connect(func():
		if not is_instance_valid(ui) or not is_instance_valid(content) or not is_instance_valid(top_margin): return
		ui.shell_sidebar.custom_minimum_size=old_sidebar
		ui.shell_topbar.custom_minimum_size=old_topbar
		ui.shell_sidebar.add_theme_stylebox_override("panel",old_side_style)
		ui.shell_topbar.add_theme_stylebox_override("panel",old_top_style)
		ui.shell_background.color=old_background
		for i in 4:
			var e: String=["left","top","right","bottom"][i]
			content.add_theme_constant_override("margin_"+e,old_content[i])
			top_margin.add_theme_constant_override("margin_"+e,old_top[i])
		ui.fixed_page_bar.add_theme_constant_override("separation",old_gap)
		ui.faceit_top.add_theme_constant_override("separation",old_top_gap))
	_margins(content,40,10,28,8)
	_margins(top_margin,40,9,28,9)
	ui.fixed_page_bar.add_theme_constant_override("separation",D.px(3))
	ui.shell_sidebar.custom_minimum_size.x=D.px(185)
	ui.shell_topbar.custom_minimum_size.y=D.px(60)
	ui.shell_sidebar.add_theme_stylebox_override("panel",D.skin(D.SIDE,D.LINE,0))
	ui.shell_topbar.add_theme_stylebox_override("panel",D.skin(D.SIDE,D.LINE,0))
	ui.shell_background.color=D.BG
	_margins(header_margin,40,14,28,0)
	var body:=Control.new()
	body.custom_minimum_size.y=D.px(54)
	header_margin.add_child(body); D.exact(body)
	D.label(body,"Статистика",0,0,500,37,1667,31,D.TEXT,true)
	var sub:=D.label(body,CAPTIONS.SUMMARY,0,38,1100,16,1667,13,D.MUTED)
	sub.name="FaceitStatsSubtitle"
	D.label(body,Accounts.nickname(ui.career)+"  ·  CS2 / 5v5",1120,12,365,31,1667,14,D.SECOND,true,HORIZONTAL_ALIGNMENT_RIGHT)
	D.badge(body,"%d / %d матчей"%[int(totals.get("matches",0)),int(ui.career.get("matches",0))],1493,7,174,1667)
	return header_margin

static func _tab(button: Button,selected: bool) -> void:
	D.exact(button)
	button.custom_minimum_size=Vector2(D.px(maxf(110.0,D.BOLD.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+42)),D.px(36))
	button.add_theme_font_override("font",D.BOLD if selected else D.REG)
	button.add_theme_font_size_override("font_size",D.px(15))
	for key in ["font_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		button.add_theme_color_override(key,Color("#ff8a46") if selected else Color("#a7aab3"))
	button.add_theme_color_override("font_hover_color",D.TEXT)
	var normal:=D.skin(Color("#24221f") if selected else Color.TRANSPARENT,Color.TRANSPARENT,5)
	normal.border_color=D.ORANGE
	normal.border_width_bottom=D.px(3) if selected else 0
	var hover:=normal.duplicate() as StyleBoxFlat
	hover.bg_color=Color("#282525")
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("pressed",normal)
	button.add_theme_stylebox_override("hover",hover)
	button.add_theme_stylebox_override("hover_pressed",hover)
	button.add_theme_stylebox_override("focus",D.skin(Color.TRANSPARENT,D.ORANGE,5))

static func tabs(ui,bar: HFlowContainer) -> void:
	var margin:=MarginContainer.new()
	margin.name="FaceitStatsTabGutter"
	_margins(margin,40,0,28,0)
	D.exact(margin)
	ui.fixed_page_bar.add_child(margin)
	bar.reparent(margin,false)
	D.exact(bar)
	bar.add_theme_constant_override("h_separation",D.px(5))
	bar.add_theme_constant_override("v_separation",D.px(5))
	for b: Button in ui.page_section_buttons.values():
		D.exact(b)
		b.pressed.connect(func(): _selected.call_deferred(ui))
	_selected.call_deferred(ui)

static func _selected(ui) -> void:
	if not is_instance_valid(ui) or not is_instance_valid(ui.fixed_page_bar): return
	var owner: Node=ui.fixed_page_bar.find_child("FaceitStatsHeader",false,false)
	if not is_instance_valid(owner) or ui.section_key!="PERSONAL_STATS" or not ui.faceit_workspace: return
	var selected: String=str(ui.section_preferences.get("PERSONAL_STATS","SUMMARY"))
	for key in ui.page_section_buttons:
		_tab(ui.page_section_buttons[key],key==selected)
	var subtitle:=owner.find_child("FaceitStatsSubtitle",true,false) as Label
	if subtitle!=null: subtitle.text=str(CAPTIONS.get(selected,CAPTIONS.SUMMARY))

static func finish(ui) -> void:
	for section: Control in ui.page_sections.values():
		section.visibility_changed.connect(func(): _selected.call_deferred(ui))
	# Re-style after the existing navigation code rebuilds its real search,
	# account and sidebar controls. No signals or permissions are replaced.
	_selected.call_deferred(ui)
	_chrome.call_deferred(ui)

static func _chrome(ui) -> void:
	if not is_instance_valid(ui) or not is_instance_valid(ui.fixed_page_bar) or ui.fixed_page_bar.find_child("FaceitStatsHeader",false,false)==null: return
	if not ui.faceit_workspace or ui.section_key!="PERSONAL_STATS": return
	var top: HBoxContainer=ui.faceit_top
	top.add_theme_constant_override("separation",D.px(18))
	var search:=top.get_node_or_null("FaceitSearch") as LineEdit
	if search!=null:
		D.exact(search)
		search.custom_minimum_size.y=D.px(38)
		search.add_theme_font_override("font",D.REG)
		search.add_theme_font_size_override("font_size",D.px(14))
		var skin:=D.skin(Color("#181a1d"),Color("#303238"),5)
		skin.content_margin_left=D.px(13)
		search.add_theme_stylebox_override("normal",skin)
		search.add_theme_stylebox_override("focus",D.skin(Color.TRANSPARENT,D.ORANGE,5))
	var account:=top.get_node_or_null("FaceitTopAccount") as Button
	if account!=null:
		D.exact(account)
		account.custom_minimum_size=Vector2(D.px(160),D.px(42))
		account.add_theme_font_override("font",D.BOLD)
		account.add_theme_font_size_override("font_size",D.px(14))
		account.add_theme_stylebox_override("normal",D.skin(D.INNER,D.LINE,5))
		account.add_theme_stylebox_override("hover",D.skin(D.INNER,D.ORANGE,5))
	var elo:=top.get_node_or_null("FaceitTopElo") as Label
	if elo!=null:
		D.exact(elo)
		elo.custom_minimum_size.x=D.px(74)
		elo.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		elo.add_theme_font_override("font",D.BOLD)
		elo.add_theme_font_size_override("font_size",D.px(16))
	if ui.faceit_sidebar.get_child_count()!=1: return
	var side:=ui.faceit_sidebar.get_child(0) as MarginContainer
	if side==null or side.get_child_count()!=1: return
	_margins(side,10,16,10,14)
	var nav:=side.get_child(0) as VBoxContainer
	if nav==null: return
	nav.add_theme_constant_override("separation",D.px(4))
	for child in nav.get_children():
		if child is Button:
			var b: Button=child
			var selected:=b.name=="FaceitNavSTATS"
			D.exact(b)
			b.custom_minimum_size.y=D.px(39 if b.name!="ExitFaceit" else 36)
			b.add_theme_font_override("font",D.BOLD if selected else D.REG)
			b.add_theme_font_size_override("font_size",D.px(14 if b.name!="ExitFaceit" else 13))
			b.add_theme_color_override("font_color",Color("#ff995f") if selected else Color("#c5c6cb"))
			var s:=D.skin(Color("#2c211c") if selected else D.INNER if b.name=="ExitFaceit" else Color.TRANSPARENT,D.LINE if b.name=="ExitFaceit" else Color.TRANSPARENT,4)
			s.content_margin_left=D.px(10); s.content_margin_right=D.px(8)
			if selected:
				s.border_color=D.ORANGE; s.border_width_left=D.px(3)
			b.add_theme_stylebox_override("normal",s)
		elif child is Label and child.text.begins_with("CS2"):
			D.exact(child)
			child.add_theme_font_override("font",D.BOLD)
			child.add_theme_font_size_override("font_size",D.px(11))
