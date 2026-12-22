extends "res://scripts/faceit_portal/kit.gd"

static func accounts(ui) -> void:
	var c: Dictionary = ui.career
	var state := Accounts.state(c)
	var confirmed: bool = Accounts.signed_in(c) and not ui.faceit_login_required
	var width := float(ui.get_viewport_rect().size.x)
	if ui.page_scroll.size.x > 400: width = minf(width,ui.page_scroll.size.x)
	var outer := AccountPicker.new()
	outer.host = ui
	outer.name = "FaceitAccountPicker"
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not confirmed:
		# The page builder resets both flags when navigating away.
		ui.page_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ui.page_container.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	ui.page_container.add_child(outer)
	_picker_art(outer,Art.optional_webp("res://assets/maps/mirage.webp","MIRAGE"),true)
	var inset := MarginContainer.new()
	outer.add_child(inset)
	var side := maxi(18,int((width-(1050 if state.own.is_empty() else 1660))/2))
	for edge in ["left","right"]: inset.add_theme_constant_override("margin_"+edge,side)
	var compact: bool = confirmed or width<1500
	for edge in ["top","bottom"]: inset.add_theme_constant_override("margin_"+edge,16 if compact else 24)
	var card := _picker_box(inset,12 if compact else 17)
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := _picker_box(card,8)
	title.name = "FaceitPortalBanner" if not confirmed else "FaceitPickerTitle"
	SiteArt.heading(line(ui,title,"СОРЕВНОВАТЕЛЬНЫЙ РЕЖИМ   /   5 × 5",17,Color("#ff9256"),true),ORANGE)
	line(ui,title,"Мои аккаунты" if confirmed else "Выбери аккаунт",38 if compact else 48,WHITE,true).add_theme_font_override("font",SiteArt.HEADING)
	if not confirmed:
		line(ui,title,"Войди в существующий аккаунт или создай новый для этой карьеры." if not state.own.is_empty() else "Создай аккаунт или приобрети его на игровой площадке.",22,Color("#c1c5ce"))
	if not ui.social_notice.is_empty(): line(ui,card,str(ui.social_notice),18,ORANGE,true)
	var slots := Accounts.picker_slots(c,true)
	var available := width-2*side-60
	var tabs := GridContainer.new()
	tabs.name = "FaceitSlotSelector"
	tabs.columns = Accounts.LIMIT if available>=1030 else (3 if available>=640 else 2)
	tabs.add_theme_constant_override("h_separation",12)
	tabs.add_theme_constant_override("v_separation",10)
	card.add_child(tabs)
	var large := available>=1190
	var content := _picker_box(card,24,available>=900)
	var details := _picker_box(content,0)
	details.size_flags_stretch_ratio = 1.65 if large else 1.0
	details.visible = not state.own.is_empty()
	var cards := {}
	for key in state.own:
		_picker_account(ui,details,state,key,large,true,confirmed,outer)
		cards[key] = details.get_child(-1)
		cards[key].visible = false
	var current := str(state.active)
	if not cards.has(current) and not cards.is_empty(): current = str(cards.keys()[0])
	if cards.has(current): cards[current].visible = true
	var full: bool = state.own.size()>=Accounts.LIMIT
	_picker_register(ui,card if full else content,state,confirmed,outer)
	var entry := card.find_child("FaceitRegistrationName",true,false) as LineEdit
	var heading := card.find_child("FaceitRegisterTitle",true,false) as Label
	var first_free := slots.find("")
	if entry and first_free>=0:
		entry.set_meta("picker_slot",first_free+1)
		heading.text = "Новый аккаунт · слот %d" % (first_free+1)
	for index in slots.size():
		var key := slots[index]
		var position := index+1
		var reserved := key==Accounts.RESERVED
		var caption := "Свободно"
		var subtitle := "+ Создать"
		if reserved:
			caption = "На бусте"
			subtitle = "Резерв возврата"
		elif not key.is_empty():
			var account: Dictionary = state.own[key]
			caption = str(account.name)
			var lot: Dictionary = c.get("darknet_market",{}).get("listings",{}).get(str(account.get("account_uid","")),{})
			var kind := "Основной" if key=="main" else "Личный"
			if account.get("locked",false) or account.get("darknet_contract",false): kind = "Буст"
			elif lot.get("seller","")=="you": kind = "На продаже"
			elif key==state.active and confirmed: kind = "В сети"
			subtitle = "%s  ·  %d ELO" % [kind,Accounts.value(c,key,"elo",650)]
		var button := Button.new()
		button.name = "FaceitPick%d" % position
		button.text = "%02d   %s\n%s" % [position,caption,subtitle]
		button.tooltip_text = button.text
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = reserved
		decorate_button(ui,button,false)
		button.custom_minimum_size.y = 76
		button.add_theme_font_size_override("font_size",18)
		if reserved: button.add_theme_color_override("font_disabled_color",Color("#ebbf61"))
		tabs.add_child(button)
		_picker_tab(ui,button,index==first_free if cards.is_empty() else key==current)
		button.pressed.connect(func():
			for item in tabs.get_children(): _picker_tab(ui,item,item==button)
			if key.is_empty():
				entry.set_meta("picker_slot",position)
				heading.text = "Новый аккаунт · слот %d" % position
				if entry.is_visible_in_tree(): entry.grab_focus()
			elif cards.has(key):
				for id in cards: cards[id].visible = id==key
		)
	if full and not is_instance_valid(entry):
		line(ui,card,"Аккаунты действуют только в этой карьере. Пароль от настоящего FACEIT не нужен.",17,MUTED)
	if confirmed:
		var security := panel(ui,card,"ЛОКАЛЬНЫЙ PIN")
		line(ui,security,"Необязательная локальная блокировка, не интернет-авторизация. Пустой новый PIN удаляет блокировку.",11,MUTED)
		var old_pin := LineEdit.new()
		old_pin.secret = true
		old_pin.max_length = 8
		old_pin.placeholder_text = "Текущий PIN (если есть)"
		security.add_child(old_pin)
		var new_pin := LineEdit.new()
		new_pin.secret = true
		new_pin.max_length = 8
		new_pin.placeholder_text = "Новый PIN, 4–8 цифр"
		security.add_child(new_pin)
		var change := orange_button(ui,"СОХРАНИТЬ PIN",Callable(ui,"_faceit_pin_input").bind(old_pin,new_pin),false)
		security.add_child(change)
		var logout := orange_button(ui,"ВЫЙТИ ИЗ АККАУНТА",Callable(ui,"_faceit_sign_out"),false)
		logout.name = "FaceitSignOut"
		card.add_child(logout)
		outer.availability_changed.connect(func(busy: bool):
			var locked := bool(state.own.get(state.active,{}).get("locked",false))
			change.disabled = busy or locked
			SharedSkin.set_button_hint(change,"Для временного аккаунта нельзя менять PIN." if locked else ui._t("Finish the current activity first."))
			logout.disabled = busy
			SharedSkin.set_button_hint(logout,ui._t("Finish the current activity first."))
		)
	outer.refresh()

static func avatars(ui) -> void:
	var c: Dictionary = ui.career
	var card := panel(ui,ui.page_container,"ВЫБЕРИ АВАТАРКУ")
	card.name = "FaceitAvatarPicker"
	line(ui,card,"30 вариантов для этого аккаунта. Другие аккаунты не меняются.",12,MUTED)
	var state := Accounts.state(c)
	var key := "you:"+str(c.get("player_name","ROOKIE"))+":"+str(state["active"])
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	card.add_child(grid)
	var labels := ["АНИМЕ","МАСКОТ","ЭМБЛЕМА","ПИКСЕЛЬ","КИБЕР"]
	var selected := Accounts.avatar_choice(c)
	for i in range(Accounts.AVATAR_CHOICES):
		var button := orange_button(ui,"%s %02d" % [labels[i%5],i+1],Callable(ui,"_faceit_set_avatar").bind(i),selected==i)
		button.name = "FaceitAvatar" + str(i)
		button.icon = Art.avatar(key,i)
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.add_theme_constant_override("icon_max_width",76)
		button.custom_minimum_size = Vector2(102,106)
		button.disabled = ui.match_busy or ui.activity_busy or ui.room_open
		grid.add_child(button)
