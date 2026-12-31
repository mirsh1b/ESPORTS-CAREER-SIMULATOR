extends RefCounted
## Match confirmation controls. Queue ownership and the deadline stay with the scene.

const InterfaceUI = preload("res://scripts/interface_ui.gd")
const FaceitPortal = preload("res://scripts/faceit_portal.gd")
const FaceitRules = preload("res://scripts/faceit_rules.gd")
const MatchmakingDesign = preload("res://scripts/faceit_matchmaking_design.gd")
const VisualAssets = preload("res://scripts/visual_assets.gd")
const MatchFormat = preload("res://scripts/match_score_rules.gd")
const TEXT := InterfaceUI.TEXT
const MUTED := InterfaceUI.MUTED
const FACEIT_ORANGE := preload("res://scripts/career_ui/colors.gd").FACEIT_ORANGE
const ACCEPT_SECONDS := 15

var frame: PanelContainer
var countdown: Label
var timer_bar: ProgressBar
var vote_map: OptionButton
var _make_label: Callable


func _label(value: String, pixels: int, color: Color, strong: bool) -> Label:
	return _make_label.call(value, pixels, color, strong) as Label


static func _offer_skin(fill: Color, edge: Color, padding: int=0, radius: int=5) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	return style

static func _offer_divider(parent: Control) -> void:
	var line := ColorRect.new()
	line.color=Color("#57301f")
	line.custom_minimum_size.y=1
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

static func _offer_action(button: Button,primary: bool) -> void:
	var fill := Color("#ff762f") if primary else Color("#171311")
	var edge := Color("#ff803d") if primary else Color("#67432f")
	for state in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		var style := _offer_skin(fill,edge,10,5)
		style.content_margin_left=18
		style.content_margin_right=18
		if state=="hover": style.bg_color=fill.lightened(0.13)
		elif state in ["pressed","hover_pressed"]: style.bg_color=fill.darkened(0.16)
		elif state=="disabled":
			style.bg_color=Color("#1a1512")
			style.border_color=Color("#423228")
		elif state=="focus":
			style.draw_center=false
			style.border_color=Color("#ffd0b3")
			style.set_border_width_all(2)
		button.add_theme_stylebox_override(state,style)
	button.add_theme_font_size_override("font_size",17)
	button.add_theme_color_override("font_color",Color("#14110e") if primary else Color("#e7c9b8"))
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	button.add_theme_color_override("font_pressed_color",Color.WHITE)
	button.add_theme_color_override("font_focus_color",Color("#14110e") if primary else Color.WHITE)
	button.custom_minimum_size.y=50
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND

func build(dialog: ConfirmationDialog, viewport: Vector2, width: int, title: String, make_label: Callable, pending_lobby: Dictionary, selected_map: String) -> void:
	_make_label = make_label
	dialog.name="FaceitMatchOffer"
	dialog.set_meta(&"decision_surface",true)
	dialog.transparent_bg=true
	var short_screen := viewport.y<760.0
	dialog.borderless=true
	dialog.unresizable=true
	dialog.title=title
	var local_theme := FaceitPortal.platform_theme().duplicate() as Theme
	var shell := _offer_skin(Color("#111113"),Color("#e35b20"),18,12)
	shell.border_width_top=3
	local_theme.set_stylebox("panel","AcceptDialog",shell)
	local_theme.set_stylebox("panel","ConfirmationDialog",shell)
	local_theme.set_constant("buttons_min_height","AcceptDialog",50)
	local_theme.set_constant("buttons_min_width","AcceptDialog",220 if width>530 else 126)
	local_theme.set_constant("buttons_separation","AcceptDialog",13)
	dialog.theme=local_theme
	dialog.ok_button_text="Голосовать и принять"
	dialog.cancel_button_text="Отклонить"
	frame = PanelContainer.new()
	frame.name="FaceitMatchOfferBody"
	frame.custom_minimum_size.x=maxi(300,width-38)
	var body_style := _offer_skin(Color("#111113"),Color("#111113"),10,0)
	body_style.set_border_width_all(0)
	frame.add_theme_stylebox_override("panel",body_style)
	dialog.add_child(frame)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation",8 if short_screen else 12)
	frame.add_child(layout)

	var brand_row := HBoxContainer.new()
	brand_row.add_theme_constant_override("separation",8)
	layout.add_child(brand_row)
	var brand := _label("FACEIT",19,Color("#ffffff"),true)
	brand_row.add_child(brand)
	var brand_context := _label(" / CS2 / МАТЧМЕЙКИНГ",12,Color("#ff8b50"),true)
	brand_context.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	brand_row.add_child(brand_context)
	var close := Button.new()
	close.name="FaceitOfferClose"
	close.text="×"
	close.tooltip_text="Отклонить матч"
	_offer_action(close,false)
	close.custom_minimum_size=Vector2(36,32)
	close.add_theme_font_size_override("font_size",20)
	brand_row.add_child(close)
	close.pressed.connect(func(): dialog.canceled.emit())
	_offer_divider(layout)

	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation",12)
	layout.add_child(hero)
	var intro := VBoxContainer.new()
	intro.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	intro.add_theme_constant_override("separation",4)
	hero.add_child(intro)
	intro.add_child(_label("ЦЕНТРАЛЬНАЯ ЕВРОПА",12,Color("#ff7733"),true))
	var headline := _label("МАТЧ НАЙДЕН",34 if width>=660 else 25,TEXT,true)
	headline.add_theme_font_size_override("font_size",34 if width>=660 else 25)
	intro.add_child(headline)
	intro.add_child(_label("5V5  ·  "+MatchFormat.label(),14,MUTED,true))
	var timer_card := PanelContainer.new()
	timer_card.custom_minimum_size=Vector2(122 if width>=660 else 80,84)
	var timer_skin := _offer_skin(Color("#21150f"),Color("#a94a22"),10,10)
	timer_skin.border_width_left=3
	timer_card.add_theme_stylebox_override("panel",timer_skin)
	hero.add_child(timer_card)
	var timer_text := VBoxContainer.new()
	timer_text.alignment=BoxContainer.ALIGNMENT_CENTER
	timer_text.add_theme_constant_override("separation",0)
	timer_card.add_child(timer_text)
	countdown = _label("%02d"%ACCEPT_SECONDS,42,FACEIT_ORANGE,true)
	countdown.name="FaceitAcceptCountdown"
	countdown.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	timer_text.add_child(countdown)
	var seconds := _label("СЕКУНД",11,Color("#ffb187"),true)
	seconds.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	timer_text.add_child(seconds)
	timer_bar = ProgressBar.new()
	timer_bar.name="FaceitAcceptProgress"
	timer_bar.max_value=ACCEPT_SECONDS
	timer_bar.value=ACCEPT_SECONDS
	timer_bar.show_percentage=false
	timer_bar.custom_minimum_size.y=6
	timer_bar.add_theme_stylebox_override("background",_offer_skin(Color("#2a211d"),Color("#2a211d"),0,3))
	timer_bar.add_theme_stylebox_override("fill",_offer_skin(Color("#ff5500"),Color("#ff5500"),0,3))
	layout.add_child(timer_bar)
	# The generic label factory enables wrapping for longer captions.
	# Set the real line width before the first popup minimum-size pass.
	var instruction := _label("Выбери карту и подтверди участие.",16,MUTED,false)
	instruction.size.x=maxi(260,width-58)
	layout.add_child(instruction)

	if pending_lobby.has("queue_accepted"):
		var accepted := clampi(int(pending_lobby["queue_accepted"]),0,10)
		var status := HBoxContainer.new()
		status.add_theme_constant_override("separation",8)
		layout.add_child(status)
		var status_text := _label("ПОДТВЕРДИЛИ",12,MUTED,true)
		status_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		status.add_child(status_text)
		status.add_child(_label("%d / 10"%accepted,17,Color("#90e5a5"),true))
		var cells := HBoxContainer.new()
		cells.add_theme_constant_override("separation",6)
		layout.add_child(cells)
		for index in range(10):
			var ready := index<accepted
			var cell := PanelContainer.new()
			cell.custom_minimum_size.y=26
			cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var cell_skin := _offer_skin(Color("#13241a") if ready else Color("#28190f"),Color("#36784b") if ready else Color("#c26026"),0,4)
			cell_skin.border_width_bottom=2
			cell.add_theme_stylebox_override("panel",cell_skin)
			cells.add_child(cell)
			var mark := _label("✓" if ready else "…",15,Color("#8ee7a2") if ready else Color("#ff8c43"),true)
			mark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			mark.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			cell.add_child(mark)

	_offer_divider(layout)
	var voting_head := HBoxContainer.new()
	layout.add_child(voting_head)
	var voting_title := _label("ГОЛОСОВАНИЕ ЗА КАРТУ",17,TEXT,true)
	voting_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	voting_head.add_child(voting_title)
	var selected := _label("",13,Color("#ff9a66"),true)
	selected.name="FaceitOfferSelectedMap"
	voting_head.add_child(selected)
	# Keep the original hidden OptionButton as the authoritative vote value.
	var picker := OptionButton.new()
	for option in FaceitRules.MAPS: picker.add_item(option)
	picker.select(maxi(0,FaceitRules.MAPS.find(selected_map)))
	layout.add_child(picker)
	picker.hide()
	# A fixed-column grid has a deterministic minimum size. HFlow previously
	# expanded the dialog vertically before it knew the final window width.
	var voting := GridContainer.new()
	voting.name="FaceitOfferMaps"
	voting.columns=mini(FaceitRules.MAPS.size(),5 if width>=660 else 3)
	voting.add_theme_constant_override("h_separation",8)
	voting.add_theme_constant_override("v_separation",8)
	layout.add_child(voting)
	var vote_cards: Array[Button]=[]
	var choose := func(index: int):
		if not is_instance_valid(picker): return
		picker.select(index)
		selected.text=picker.get_item_text(index)
		for k in range(vote_cards.size()):
			vote_cards[k].set_pressed_no_signal(k==index)
			MatchmakingDesign.paint_map(vote_cards[k],k==index)
	for index in range(FaceitRules.MAPS.size()):
		var map_name: String=FaceitRules.MAPS[index]
		var vote_card := MatchmakingDesign.map_card(voting,map_name,VisualAssets.map_art(map_name),choose.bind(index),true)
		vote_card.custom_minimum_size=Vector2(92,128 if short_screen else (176 if width>=800 else 138))
		vote_cards.append(vote_card)
	choose.call(picker.selected)
	_offer_divider(layout)
	vote_map = picker

# ConfirmationDialog expands to its real minimum after layout. Recenter
# after that expansion, rather than centering the temporary 1px height.
static func present(dialog: ConfirmationDialog,width: int) -> void:
	var yes := dialog.get_ok_button()
	var no := dialog.get_cancel_button()
	_offer_action(yes,true)
	_offer_action(no,false)
	yes.custom_minimum_size.x=240
	no.custom_minimum_size.x=136
	dialog.popup_centered(Vector2i(width,1))
	var tree := dialog.get_tree()
	await tree.process_frame
	await tree.process_frame
	if not is_instance_valid(dialog) or not dialog.visible: return
	dialog.size=Vector2i(width,1)
	dialog.move_to_center()
