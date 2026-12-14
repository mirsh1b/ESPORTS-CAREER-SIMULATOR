extends RefCounted

# Dedicated FACEIT social surfaces. No gameplay state, timers, or networking.
const Art = preload("res://scripts/visual_assets.gd")
const Icons = preload("res://scripts/link_visuals.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const INK := Color("#f4f3f1")
const MUTED := Color("#ababab")
const ORANGE := Color("#ff661f")
const ONLINE := Color("#63d6a1")
const SURFACE := Color("#1b1b1b")
const EDGE := Color("#373737")

static func skin(bg: Color, edge: Color, x: float = 12.0, y: float = 9.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	# Same opt-out used by the matchmaking panel: preserve deliberate local accents.
	s.set_meta("lobby_surface",true)
	s.content_margin_left=x
	s.content_margin_right=x
	s.content_margin_top=y
	s.content_margin_bottom=y
	return s

static func surface(parent: Control, bg: Color = SURFACE, edge: Color = EDGE, x: float = 12.0, y: float = 9.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",skin(bg,edge,x,y))
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",6)
	panel.add_child(body)
	return body

static func caption(ui, value: String, size: int, tint: Color = INK, strong: bool = false) -> Label:
	var l: Label=ui._label(value,size,tint,strong)
	l.add_theme_color_override("font_color",tint)
	l.add_theme_font_size_override("font_size",size)
	return l

static func action(button: Button, primary: bool = false, glyph: String = "") -> void:
	var normal := skin(Color("#ff661f") if primary else Color("#252525"),Color("#ff661f") if primary else EDGE,10,5)
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",skin(Color("#ff8246") if primary else Color("#303030"),ORANGE,10,5))
	var pressed := skin(Color("#d75122") if primary else Color("#38271e"),ORANGE,10,5)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("hover_pressed",pressed)
	button.add_theme_stylebox_override("disabled",skin(Color("#202020"),Color("#303030"),10,5))
	button.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,ORANGE,10,5))
	for key in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		button.add_theme_color_override(key,Color("#17100b") if primary else INK)
	button.add_theme_color_override("font_disabled_color",Color("#9299a4"))
	if not button is OptionButton: button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y=36
	button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size",14)
	if not glyph.is_empty(): Icons.decorate(button,glyph,Color("#17100b") if primary else ORANGE,16)
	# Icon-bearing actions must reserve the caption, not collapse to an icon.
	if not button is OptionButton and not button.text.is_empty():
		button.clip_text=false
		button.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	button.tooltip_text=button.text if button.tooltip_text.is_empty() else button.tooltip_text

static func flow(parent: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation",8)
	row.add_theme_constant_override("v_separation",7)
	parent.add_child(row)
	return row

static func metric(ui, row: Control, title: String, key: String, tint: Color) -> VBoxContainer:
	var card := surface(row,Color("#232730").lerp(tint,0.055),EDGE.lerp(tint,0.13),12,8)
	var frame := card.get_parent() as PanelContainer
	frame.custom_minimum_size.x=124
	card.add_child(caption(ui,title,12,MUTED,true))
	var value := caption(ui,"—",25,tint,true)
	value.name=key
	card.add_child(value)
	return card

static func refresh(ui, contacts: Array) -> void:
	var friends := 0
	var online := 0
	for contact in contacts:
		if not bool(contact.get("friend",true)): continue
		friends+=1
		online+=int(contact["status"] in ["ONLINE","PARTY","QUEUED FOR FACEIT"])
	for item in [["SocialPresenceSummary",str(friends)],["SocialOnlineCount",str(online)],["SocialPartyCount","%d / %d" % [ui.party_ids.size()+1,Rules.MAX_PARTY_SIZE]]]:
		var label := ui.page_container.find_child(item[0],true,false) as Label
		if is_instance_valid(label) and label.text!=item[1]: label.text=item[1]
	var slots := ui.page_container.find_child("SocialPartySlots",true,false) as HBoxContainer
	if is_instance_valid(slots):
		for i in range(slots.get_child_count()):
			var dot := slots.get_child(i) as Panel
			var active: bool=i<=ui.party_ids.size()
			dot.add_theme_stylebox_override("panel",skin(ORANGE if active else Color("#303640"),ORANGE if active else EDGE,0,0))

# Compact, wrapping status strip: numbers remain independently refreshable.
static func inline_stat(ui, parent: Control, title: String, key: String, tint: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",7)
	row.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	parent.add_child(row)
	row.add_child(caption(ui,title,13,MUTED))
	var number := caption(ui,"—",17,tint,true)
	number.name=key
	row.add_child(number)
	return row

static func header(ui, contacts: Array) -> void:
	var ru: bool=ui.ui_language=="ru"
	var titles := {"FRIENDS":"Друзья","MESSAGES":"Диалоги FACEIT","INCOMING":"Входящие заявки","OUTGOING":"Исходящие заявки","INVITES":"Приглашения","COMMUNITY":"Сообщества","FILTERS":"Фильтры общения"}
	var english := {"FRIENDS":"Friends","MESSAGES":"FACEIT messages","INCOMING":"Incoming requests","OUTGOING":"Sent requests","INVITES":"Invitations","COMMUNITY":"Communities","FILTERS":"Communication filters"}
	var hero := surface(ui.page_container,Color("#1d1d1d"),EDGE,14,9)
	var hero_skin := skin(Color("#1d1d1d"),EDGE,14,9)
	hero_skin.border_width_left=3
	hero_skin.border_color=ORANGE
	(hero.get_parent() as PanelContainer).add_theme_stylebox_override("panel",hero_skin)
	hero.name="SocialCommandCenter"
	hero.add_theme_constant_override("separation",7)
	var commands := flow(hero)
	var in_dialogues: bool=ui.social_tab in ["MESSAGES","FRIENDS"]
	var heading := caption(ui,str((titles if ru else english).get(ui.social_tab,"FACEIT")),23 if in_dialogues else 27,INK,true)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	commands.add_child(heading)
	var search: Button=ui._button("Найти игроков" if ru else "Find players",Callable(ui,"_show_page").bind("LADDER"),true)
	action(search,true,"LFG")
	commands.add_child(search)
	var back: Button=ui._button("К матчмейкингу" if ru else "Matchmaking",Callable(ui,"_faceit_open_play"),false)
	back.name="FaceitSocialBack"
	back.disabled=ui.match_busy or ui.activity_busy
	action(back,false,"FACEIT")
	commands.add_child(back)
	if ui.social_tab=="FRIENDS":
		var link: Button=ui._button("Мой LINK" if ru else "My LINK",Callable(ui,"_set_social_tab").bind("LINK_DM"),false)
		action(link,false,"LINK")
		commands.add_child(link)
	var help := Button.new()
	help.text="Правила" if ru else "Rules"
	help.toggle_mode=true
	help.button_pressed=bool(ui.get_meta("FaceitSocialRulesExpanded",false))
	action(help)
	commands.add_child(help)
	var stats := flow(hero)
	stats.add_theme_constant_override("h_separation",24)
	inline_stat(ui,stats,"Друзья" if ru else "Friends","SocialPresenceSummary",INK)
	inline_stat(ui,stats,"Доступны" if ru else "Available","SocialOnlineCount",ONLINE)
	var party := inline_stat(ui,stats,"Пати" if ru else "Party","SocialPartyCount",ORANGE)
	var slots := HBoxContainer.new()
	slots.name="SocialPartySlots"
	slots.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	slots.add_theme_constant_override("separation",3)
	party.add_child(slots)
	for i in range(Rules.MAX_PARTY_SIZE):
		var slot := Panel.new()
		slot.custom_minimum_size=Vector2(9,4)
		slots.add_child(slot)
	var account := HBoxContainer.new()
	account.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	account.add_theme_constant_override("separation",7)
	stats.add_child(account)
	account.add_child(Icons.avatar(Art.account_avatar(ui.career,"you"),26))
	var nick := caption(ui,Accounts.nickname(ui.career),14,INK,true)
	nick.custom_minimum_size.x=96
	nick.clip_text=true
	nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	nick.tooltip_text=nick.text
	account.add_child(nick)
	var elo := int(ui.career["elo"])
	rank_line(ui,account,elo,24.0)
	if in_dialogues and ui.page_scroll.size.x>=1520:
		# Keep the toolbar's filter/help controls on one line to let the
		# conversation use the height previously taken by the second strip.
		var widgets:=stats.get_children()
		widgets.reverse()
		for widget in widgets:
			widget.reparent(commands)
			commands.move_child(widget,1)
		stats.visible=false
		commands.add_theme_constant_override("h_separation",15)
		commands.move_child(heading,0)
		heading.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		var spacer:=Control.new()
		spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		commands.add_child(spacer)
		commands.move_child(spacer,5)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation",4)
	hero.add_child(info)
	var rules := caption(ui,"Пати: разница до 1000 ELO, если кто-то ниже 2000. Для группы 2000+ лимита нет. Близкие друзья иногда могут играть с большей разницей рейтинга." if ru else "Party: maximum 1000 ELO difference if anyone is below 2000. No limit if everyone is 2000+. Close friends may sometimes play with a larger difference.",13,MUTED)
	rules.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info.add_child(rules)
	if ui.social_tab=="FRIENDS":
		var note := caption(ui,"Друзья привязаны к этому аккаунту FACEIT. При продаже аккаунта сохрани нужные контакты в LINK." if ru else "Friends are tied to this FACEIT account. Save important contacts in LINK before selling the account.",13,MUTED)
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		info.add_child(note)
	info.visible=help.button_pressed
	help.toggled.connect(func(open: bool):
		ui.set_meta("FaceitSocialRulesExpanded",open)
		info.visible=open)
	if Rules.mixed_party(ui.career,ui.party_ids):
		var warning := caption(ui,"Смешанная группа: применяется уменьшенный ELO за матч." if ru else "Mixed party: reduced match ELO applies.",13,ORANGE)
		warning.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		hero.add_child(warning)
	if not ui.social_notice.is_empty() or ui.social_tab=="INCOMING":
		var notice := caption(ui,ui.social_notice,12,ONLINE)
		notice.name="SocialActionNotice"
		notice.visible=not ui.social_notice.is_empty()
		notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		hero.add_child(notice)
	refresh(ui,contacts)

# Measure the real scroll viewport, not a stale page width at construction.
# Reflow existing controls in place: search, selection and drafts survive.
static func responsive_columns(workspace: BoxContainer, viewport: Control) -> void:
	if not is_instance_valid(workspace) or not is_instance_valid(viewport): return
	var vertical := viewport.size.x<780.0
	if workspace.vertical!=vertical: workspace.vertical=vertical

# Use the same cached rank artwork as the profile and match lobby.
static func rank_line(ui, parent: Control, elo: int, extent: float = 25.0, passive: bool = false) -> HBoxContainer:
	var rank := HBoxContainer.new()
	rank.add_theme_constant_override("separation",4)
	rank.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	parent.add_child(rank)
	var badge := LevelBadge.make(elo,ui.ui_language=="ru",extent,0,extent)
	rank.add_child(badge)
	var number := Icons.contact_label("%d ELO"%elo,13,INK)
	# Numeric rating stays visible independently of the rank image.
	number.clip_text=false
	number.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	rank.add_child(number)
	if passive:
		rank.mouse_filter=Control.MOUSE_FILTER_IGNORE
		badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return rank

# FACEIT uses its own dense contact presentation rather than LINK's chat card.
# All overlays ignore input: the whole row remains one native button.
static func contact_card(ui, parent: Control, texture: Texture2D, nick: String, preview: String, status_text: String, status_color: Color, elo: int, unread: int, time_text: String) -> Button:
	var button := Button.new()
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	contact_style(button,false)
	var margin := MarginContainer.new()
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	button.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right"]: margin.add_theme_constant_override("margin_"+side,9)
	for side in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,4)
	var row := HBoxContainer.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",9)
	margin.add_child(row)
	row.add_child(Icons.avatar(texture,42,status_color))
	var info := VBoxContainer.new()
	info.mouse_filter=Control.MOUSE_FILTER_IGNORE
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",0)
	row.add_child(info)
	var title := Icons.contact_label(nick,15,INK)
	title.name="ContactNickname"
	title.add_theme_font_override("font",preload("res://scripts/interface_ui.gd").strong_font(button.get_theme_font("font")))
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.add_child(title)
	info.add_child(Icons.contact_label("●  "+status_text,12,status_color))
	var preview_label:=Icons.contact_label(preview,14,MUTED)
	preview_label.name="SocialPreview"
	info.add_child(preview_label)
	var meta := VBoxContainer.new()
	meta.mouse_filter=Control.MOUSE_FILTER_IGNORE
	meta.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	meta.add_theme_constant_override("separation",3)
	row.add_child(meta)
	rank_line(ui,meta,elo,23.0,true)
	var tail := HBoxContainer.new()
	tail.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tail.alignment=BoxContainer.ALIGNMENT_END
	tail.add_theme_constant_override("separation",5)
	meta.add_child(tail)
	if not time_text.is_empty():
		var time := Icons.contact_label(time_text,11,MUTED)
		time.clip_text=false
		time.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		tail.add_child(time)
	if unread>0:
		var chip := PanelContainer.new()
		chip.mouse_filter=Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel",skin(ORANGE,ORANGE,5,1))
		tail.add_child(chip)
		var count := Icons.contact_label(str(unread),12,Color("#17100b"))
		count.clip_text=false
		count.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		chip.add_child(count)
	button.custom_minimum_size.y=maxf(59.0,margin.get_combined_minimum_size().y)
	preload("res://scripts/interface_ui.gd").fit_anchored_button(button,margin)
	return button

static func contact_style(button: Button, selected: bool) -> void:
	var normal := skin(Color("#31241c") if selected else Color("#202020"),Color("#75401f") if selected else Color("#292929"),0,0)
	if selected:
		normal.border_width_left=3
		normal.border_color=ORANGE
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",skin(Color("#303030"),ORANGE,0,0))
	var pressed := skin(Color("#3c3028"),ORANGE,0,0)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("hover_pressed",pressed)
	button.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,ORANGE,0,0))
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND

static func relation_meter(ui, parent: Control, name: String, value: int, tint: Color) -> void:
	var item := surface(parent,Color("#232323"),Color("#343434"),10,7)
	var frame := item.get_parent() as PanelContainer
	frame.custom_minimum_size.x=160
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	item.add_theme_constant_override("separation",4)
	var heading := HBoxContainer.new()
	item.add_child(heading)
	var label := caption(ui,name,12,MUTED)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(label)
	heading.add_child(caption(ui,str(value)+" / 100",13,tint,true))
	var bar := ProgressBar.new()
	bar.show_percentage=false
	bar.max_value=100
	bar.value=clampi(value,0,100)
	bar.custom_minimum_size.y=5
	bar.add_theme_stylebox_override("background",skin(Color("#3b3b3b"),Color("#3b3b3b"),0,0))
	bar.add_theme_stylebox_override("fill",skin(tint,tint,0,0))
	item.add_child(bar)
