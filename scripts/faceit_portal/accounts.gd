extends "res://scripts/faceit_portal/kit.gd"

static func accounts(ui) -> void:
	var c: Dictionary = ui.career
	var state := Accounts.state(c)
	var confirmed: bool = Accounts.signed_in(c) and not ui.faceit_login_required
	var width := UISizes.workspace_size(ui).x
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
	var wide := width>=1020
	MatchmakingDesign.center(inset,1280,16)
	for edge in ["top","bottom"]: inset.add_theme_constant_override("margin_"+edge,24)
	var card := _picker_box(inset,24)
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := _picker_box(card,10,wide)
	title.name = "FaceitPortalBanner" if not confirmed else "FaceitPickerTitle"
	var caption := line(ui,title,"Мои аккаунты" if confirmed else "Выбор аккаунта",48 if wide else 34,WHITE,true)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.add_theme_font_override("font",SiteArt.BOLD)
	var mode := line(ui,title,"CS2   ·   5 × 5   ·   Рейтинг   ·   EU Central   ·   "+MatchmakingDesign.FORMAT.label(),18,Color("#d0d0d5"),true)
	mode.autowrap_mode=TextServer.AUTOWRAP_OFF
	mode.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if not ui.social_notice.is_empty(): line(ui,card,str(ui.social_notice),18,ORANGE,true)
	MatchmakingDesign.heading(mode,"aim")
	var slots := Accounts.picker_slots(c,true)
	var content := _picker_box(_picker_panel(card,true,0),0,wide)
	var rail := _picker_panel(content,false,28)
	if wide:
		rail.custom_minimum_size.x=420
		rail.size_flags_horizontal=Control.SIZE_FILL
	var left := _picker_box(rail,16)
	var row := _picker_box(left,8,true)
	var label := line(ui,row,"Аккаунты",24,WHITE,true)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	MatchmakingDesign.heading(label,"users")
	line(ui,row,"%d / %d"%[state.own.size(),Accounts.LIMIT],18,MUTED).autowrap_mode=TextServer.AUTOWRAP_OFF
	var tabs := GridContainer.new()
	tabs.name = "FaceitSlotSelector"
	tabs.columns = 1 if wide else (3 if width>=730 else 2)
	tabs.add_theme_constant_override("h_separation",10)
	tabs.add_theme_constant_override("v_separation",11)
	left.add_child(tabs)
	var spacer := Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	spacer.custom_minimum_size.y=4
	left.add_child(spacer)
	left.add_child(HSeparator.new())
	var wallet := _picker_box(left,8,true)
	var balance := line(ui,wallet,"Баланс",18,MUTED)
	balance.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	MatchmakingDesign.heading(balance,"wallet")
	var amount := line(ui,wallet,"",22,WHITE,true)
	amount.autowrap_mode=TextServer.AUTOWRAP_OFF
	var price := _picker_box(left,6,true)
	line(ui,price,"Регистрация  $%d"%Accounts.REGISTRATION_FEE,16,MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var missing := line(ui,price,"",16,Color("#ff9e71"))
	missing.autowrap_mode=TextServer.AUTOWRAP_OFF
	outer.availability_changed.connect(func(_busy: bool):
		var cash := int(c.get("pro_career",{}).get("balance",0))
		amount.text="$%d"%cash
		missing.text="Не хватает $%d"%(Accounts.REGISTRATION_FEE-cash) if cash<Accounts.REGISTRATION_FEE else ""
		price.visible=Accounts.free_slots(c)>0
	)
	var details := _picker_box(content,0)
	var cards := {}
	for key in state.own:
		_picker_account(ui,details,state,key,wide,confirmed,outer)
		cards[key] = details.get_child(-1)
		cards[key].visible = false
	var current := str(state.active)
	if not cards.has(current) and not cards.is_empty(): current = str(cards.keys()[0])
	if cards.has(current): cards[current].visible = true
	# Registration replaces the account detail, while the input stays mounted.
	var registration := _picker_box(details,0)
	_picker_register(ui,registration,state,confirmed,outer)
	registration.size_flags_vertical=Control.SIZE_EXPAND_FILL
	registration.visible = cards.is_empty()
	if confirmed and is_instance_valid(registration.find_child("FaceitRegistrationName",true,false)) and Accounts.active_id(c)=="main" and int(c["matches"])==0 and not state.own.main.get("locked",false):
		var rename := orange_button(ui,"Изменить ник",func():
			for item in tabs.get_children(): _picker_tab(ui,item,false)
			for page in cards.values(): page.hide()
			registration.show()
			registration.find_child("FaceitRegistrationName",true,false).grab_focus()
		,false)
		left.add_child(rename)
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
		var slot_name := "Свободно"
		var subtitle := "+ Создать"
		if reserved:
			slot_name = "На бусте"
			subtitle = "Резерв возврата"
		elif not key.is_empty():
			var account: Dictionary = state.own[key]
			slot_name = str(account.name)
			var lot: Dictionary = c.get("darknet_market",{}).get("listings",{}).get(str(account.get("account_uid","")),{})
			var kind := "Основной" if key=="main" else "Личный"
			if account.get("locked",false) or account.get("darknet_contract",false): kind = "Буст"
			elif lot.get("seller","")=="you": kind = "На продаже"
			elif key==state.active and confirmed: kind = "В сети"
			subtitle = "%s  ·  %d ELO" % [kind,Accounts.value(c,key,"elo",650)]
		var button := Button.new()
		button.name = "FaceitPick%d" % position
		button.tooltip_text = "%02d   %s\n%s" % [position,slot_name,subtitle]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = reserved
		decorate_button(ui,button,false)
		button.custom_minimum_size.y = (102 if not key.is_empty() else 78) if wide else 68
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text=true
		button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		button.add_theme_font_size_override("font_size",19)
		if wide:
			var slot_row := _picker_box(button,18,true)
			slot_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
			slot_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			slot_row.offset_left=18
			slot_row.offset_right=-18
			var number := line(ui,slot_row,"%02d"%position,17,MUTED,true)
			number.name="Number"
			number.autowrap_mode=TextServer.AUTOWRAP_OFF
			number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			if not key.is_empty() and not reserved:
				slot_row.add_child(Art.view(Art.account_avatar(c,"you",key),Vector2(54,54)))
			elif key.is_empty():
				var plus := Art.view(MatchmakingDesign.invite_icon(),Vector2(38,38))
				plus.modulate=Color("#bec0ca")
				slot_row.add_child(plus)
			var text := _picker_box(slot_row,5)
			text.alignment=BoxContainer.ALIGNMENT_CENTER
			var name_line := line(ui,text,"Создать аккаунт" if key.is_empty() else slot_name,20 if not key.is_empty() else 18,Color("#a8aab3") if key.is_empty() else WHITE,not key.is_empty())
			name_line.autowrap_mode=TextServer.AUTOWRAP_OFF
			name_line.clip_text=true
			name_line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			if not key.is_empty(): line(ui,text,subtitle,16,Color("#ebbf61") if reserved else MUTED)
			var mark := line(ui,slot_row,"✓",21,ORANGE,true)
			mark.name="Check"
			mark.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			mark.autowrap_mode=TextServer.AUTOWRAP_OFF
			for child in slot_row.find_children("*","Control",true,false): child.mouse_filter=Control.MOUSE_FILTER_IGNORE
		else:
			button.text="%02d   %s"%[position,"+ Создать" if key.is_empty() else slot_name]
		if reserved: button.add_theme_color_override("font_disabled_color",Color("#ebbf61"))
		tabs.add_child(button)
		_picker_tab(ui,button,index==first_free if cards.is_empty() else key==current)
		button.pressed.connect(func():
			for item in tabs.get_children(): _picker_tab(ui,item,item==button)
			registration.visible=key.is_empty()
			for id in cards: cards[id].visible=id==key
			if key.is_empty():
				entry.set_meta("picker_slot",position)
				heading.text = "Новый аккаунт · слот %d" % position
				if entry.is_visible_in_tree(): entry.grab_focus()
		)
	var foot := _picker_box(card,10,true)
	foot.alignment=BoxContainer.ALIGNMENT_CENTER
	var shield := Art.view(MatchmakingDesign.glyph("shield"),Vector2(21,21))
	shield.modulate=Color("#abadb8")
	foot.add_child(shield)
	var hint := line(ui,foot,"Только для этой карьеры. Пароль FACEIT не нужен.",17,MUTED)
	hint.autowrap_mode=TextServer.AUTOWRAP_OFF
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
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
