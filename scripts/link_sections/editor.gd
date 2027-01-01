extends "res://scripts/link_sections/kit.gd"

const AccountsModule = preload("res://scripts/link_sections/accounts.gd")
const Feed = preload("res://scripts/link_sections/feed.gd")
const Identity = preload("res://scripts/link_sections/identity.gd")
const Metrics = preload("res://scripts/link_sections/metrics.gd")
const Relationships = preload("res://scripts/link_sections/relationships.gd")
const Timeline = preload("res://scripts/link_sections/timeline.gd")

# Eight reusable thumbnail controls, loaded only when the gallery opens.
# Lazy cover thumbnails use exactly the same artwork as the profile hero.
static func _cover_gallery(ui,parent: Control,palette: OptionButton,cover: OptionButton,motif: OptionButton) -> void:
	var toggle := button(ui,parent,"Галерея обложек",func(): pass,PURPLE)
	toggle.name="LinkCoverGalleryToggle"
	toggle.toggle_mode=true
	var gallery := GridContainer.new()
	gallery.name="LinkCoverGallery"
	gallery.columns=2
	gallery.add_theme_constant_override("h_separation",6)
	gallery.add_theme_constant_override("v_separation",6)
	parent.add_child(gallery)
	gallery.hide()
	var tiles: Array[Button]=[]
	var previews: Array[TextureRect]=[]
	for i in range(LINK_COVER_COUNT):
		var tile := Button.new()
		tile.custom_minimum_size=Vector2(90,60)
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		tile.tooltip_text=cover.get_item_text(i)
		gallery.add_child(tile)
		var art := TextureRect.new()
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		tile.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.offset_left=4
		art.offset_top=4
		art.offset_right=-4
		art.offset_bottom=-4
		tile.pressed.connect(func():
			cover.select(i)
			cover.item_selected.emit(i))
		tiles.append(tile)
		previews.append(art)
	var repaint := func():
		if not gallery.visible: return
		var tint: Color=LINK_ACCENTS[clampi(palette.selected,0,LINK_ACCENTS.size()-1)]
		for i in range(tiles.size()):
			previews[i].texture=AccountsModule._identity_banner(palette.selected,i,motif.selected)
			for state in ["normal","hover","pressed","focus"]:
				var skin := style(Color("#151b28"),tint if i==cover.selected or state!="normal" else Color("#39465b"))
				skin.set_content_margin_all(0)
				skin.set_corner_radius_all(5)
				skin.set_border_width_all(3 if i==cover.selected or state=="focus" else 1)
				if state=="focus": skin.draw_center=false
				tiles[i].add_theme_stylebox_override(state,skin)
	toggle.toggled.connect(func(open: bool):
		gallery.visible=open
		if open: repaint.call())
	palette.item_selected.connect(func(_index: int): repaint.call())
	cover.item_selected.connect(func(_index: int): repaint.call())
	motif.item_selected.connect(func(_index: int): repaint.call())

static func _avatar_gallery(ui,parent: Control,choice: OptionButton,accent: Color) -> void:
	var toggle:=button(ui,parent,"Галерея аватаров",func(): pass,accent)
	toggle.name="LinkAvatarGalleryToggle"
	toggle.toggle_mode=true
	LinkVisuals.decorate(toggle,"LINK_PROFILE",accent,18)
	var gallery:=VBoxContainer.new()
	gallery.name="LinkAvatarGallery"
	gallery.hide()
	parent.add_child(gallery)
	var grid:=GridContainer.new()
	grid.columns=4
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	gallery.add_child(grid)
	var tiles: Array[Button]=[]
	for i in range(8):
		var tile:=Button.new()
		tile.name="LinkAvatarTile%d"%i
		tile.custom_minimum_size=Vector2(42,58)
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.expand_icon=true
		tile.add_theme_constant_override("icon_max_width",48)
		tile.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		tile.pressed.connect(func():
			var index:=int(tile.get_meta("avatar_index",-1))
			if index<0 or index>=choice.item_count: return
			choice.select(index)
			choice.item_selected.emit(index))
		grid.add_child(tile)
		tiles.append(tile)
	var footer:=HBoxContainer.new()
	gallery.add_child(footer)
	var prev:=button(ui,footer,"‹",func(): pass,accent)
	var counter:=label(footer,"",12,MUTED)
	counter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	counter.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var next:=button(ui,footer,"›",func(): pass,accent)
	for control in [prev,next]:
		control.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		control.custom_minimum_size.x=38
	var repaint:=func(page: int):
		var pages:=ceili(float(choice.item_count)/8.0)
		page=clampi(page,0,pages-1)
		gallery.set_meta("avatar_page",page)
		counter.text="%d / %d"%[page+1,pages]
		prev.disabled=page==0
		next.disabled=page==pages-1
		for i in range(tiles.size()):
			var index:=page*8+i
			var tile:=tiles[i]
			tile.visible=index<choice.item_count
			if not tile.visible: continue
			tile.set_meta("avatar_index",index)
			tile.tooltip_text=choice.get_item_text(index)
			tile.icon=Art.avatar("link_player",index-1)
			for state in ["normal","hover","pressed","focus"]:
				var skin:=style(Color("#25314b") if index==choice.selected else Color("#172033"),accent if index==choice.selected or state!="normal" else Color("#37445a"))
				skin.set_content_margin_all(4)
				skin.set_border_width_all(2 if index==choice.selected or state=="focus" else 1)
				if state=="focus": skin.draw_center=false
				tile.add_theme_stylebox_override(state,skin)
	toggle.toggled.connect(func(open: bool):
		gallery.visible=open
		if open: repaint.call(floori(float(choice.selected)/8.0)))
	prev.pressed.connect(func(): repaint.call(int(gallery.get_meta("avatar_page",0))-1))
	next.pressed.connect(func(): repaint.call(int(gallery.get_meta("avatar_page",0))+1))
	choice.item_selected.connect(func(index: int):
		if gallery.visible: repaint.call(floori(float(index)/8.0)))

static func identity(ui, parent: Control) -> void:
	var target := str(ui.get_meta("link_public_identity","you"))
	if target!="you":
		Identity.public_identity(ui,parent,target)
		return
	var back: Button
	if str(ui.get_meta("character_platform_return_LINK",{}).get("id",""))=="you":
		back=button(ui,parent,"Назад",func(): ui._return_from_character_platform("LINK","you"),PURPLE)
	var s:=Channels.state(ui.career)
	var registered: bool=s["registered"]
	var config: Variant=s.get("profile_style",{})
	if not config is Dictionary: config={}
	var accent_index:=clampi(int(config.get("accent",0)),0,LINK_ACCENTS.size()-1)
	var avatar_index:=clampi(int(config.get("avatar",-1)),-1,29)
	var banner_index:=clampi(int(config.get("banner",0)),0,LINK_COVER_COUNT-1)
	var motif_index:=clampi(int(config.get("motif",0)),0,LINK_MOTIF_COUNT-1)
	var showcase_index:=clampi(int(config.get("showcase",0)),0,4)
	var accent: Color=LINK_ACCENTS[accent_index]
	var root:=VBoxContainer.new()
	root.name="LinkIdentityPanel"
	root.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation",12)
	parent.add_child(root)
	var hero:=AccountsModule._identity_card(root,accent)
	var banner:=Identity._profile_cover(hero,AccountsModule._identity_banner(accent_index,banner_index,motif_index))
	var top:=HBoxContainer.new()
	top.add_theme_constant_override("separation",14)
	hero.add_child(top)
	var portrait_frame := PanelContainer.new()
	portrait_frame.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	portrait_frame.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	top.add_child(portrait_frame)
	var portrait:=LinkVisuals.avatar(Art.avatar("link_player",avatar_index),76)
	portrait_frame.add_child(portrait)
	var hero_photo:=portrait.get_child(0) as TextureRect
	var info:=VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(info)
	var identity_tag:=label(info,"ПРОФИЛЬ LINK" if registered else "ПРОФИЛЬ НЕ СОЗДАН",13,accent)
	var name_row:=HBoxContainer.new()
	name_row.add_theme_constant_override("separation",8)
	info.add_child(name_row)
	var name:=label(name_row,str(s["nickname"]) if registered else "Добро пожаловать в LINK",26)
	name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	name.autowrap_mode=TextServer.AUTOWRAP_OFF
	name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text=true
	var own_club:=ClubBadge.current(ui,"you",true)
	ClubBadge.attach(ui,name,own_club,ClubBadge.PROFILE_SIZE)
	var tools:=HFlowContainer.new()
	tools.add_theme_constant_override("h_separation",6)
	tools.add_theme_constant_override("v_separation",5)
	tools.alignment=FlowContainer.ALIGNMENT_END
	tools.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	tools.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(tools)
	var reflow:=func():
		if not is_instance_valid(hero) or not is_instance_valid(tools) or not is_instance_valid(top) or hero.is_queued_for_deletion(): return
		var stacked:=hero.size.x<700.0
		if stacked and tools.get_parent()==top: tools.reparent(hero)
		elif not stacked and tools.get_parent()==hero: tools.reparent(top)
		tools.alignment=FlowContainer.ALIGNMENT_BEGIN if stacked else FlowContainer.ALIGNMENT_END
	hero.resized.connect(reflow)
	reflow.call()
	var settings_button:=button(ui,tools,"Редактировать" if registered else "Создать профиль",func(): pass,accent)
	settings_button.name="LinkIdentitySettings"
	Desk.action(settings_button,true,"LINK_PROFILE")
	settings_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	settings_button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	settings_button.tooltip_text="Редактировать личный профиль LINK"
	# This is the owner’s card. The same signed-in + eligible checks as
	# the existing account card apply; this shortcut never publishes a link.
	var active_slot:=str(Accounts.active_id(ui.career))
	if ui._faceit_can_resume() and AccountsModule._link_eligible(ui.career,active_slot):
		var faceit:=button(ui,tools,"Профиль FACEIT",Callable(ui,"_open_profile").bind("you","FACEIT"),Desk.ACCENT)
		faceit.name="LinkOwnFaceitShortcut"
		Desk.action(faceit,false,"FACEIT")
		faceit.disabled=faceit.disabled or AccountsModule._link_busy(ui)
	Identity._identity_age_header(ui,info,ui.career,"LinkOwnAge",accent)
	var bio:=str(config.get("bio","")).strip_edges()
	var bio_label:=label(info,bio.left(240),16,INK)
	bio_label.visible=not bio.is_empty()
	var preview_status:=label(info,"",14,accent)
	preview_status.hide()
	if registered: Identity._identity_highlights(ui,hero,"you")
	# The profile and its settings are separate views with a shared live header.
	var profile_body:=VBoxContainer.new()
	profile_body.name="LinkIdentityOverview"
	profile_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	profile_body.add_theme_constant_override("separation",12)
	root.add_child(profile_body)
	var inventory: Dictionary=Accounts.state(ui.career)["own"]
	var connected:=0
	for slot in inventory:
		if AccountsModule._link_connected(ui.career,str(slot)): connected+=1
	if LinkConnections.pro_member(ui.career,"you") and not LinkConnections.own_has_connection(ui.career):
		var requirement := AccountsModule._identity_card(profile_body,RED)
		label(requirement,"ПРОФЕССИОНАЛЬНАЯ КОМАНДА",14,RED,true)
		label(requirement,"Пока действует контракт, нужно привязать хотя бы один свой аккаунт FACEIT. Привязка остаётся приватной, если не включать публичность.",13,MUTED)
	var choices: Array=[["Overview","Обзор"],["Games","Площадки"],["People","Контакты"],["Career","Карьера"],["Activity","Активность"]]
	var views:=Identity._profile_views(ui,profile_body,"you",choices,back)
	var overview:=_responsive_columns(ui,views["Overview"],1000.0,12)
	AccountsModule._identity_metric(overview,"ПРИВЯЗКИ FACEIT","%d / %d"%[connected,inventory.size()],Desk.ACCENT)
	AccountsModule._identity_metric(overview,"СООБЩЕСТВА","%d / %d"%[s["memberships"].size(),Rules.COMMUNITIES.size()],Desk.MINT)
	var saved_rows: Array=preload("res://scripts/link_profile_relationships.gd").saved_contacts(ui.career) if registered else []
	AccountsModule._identity_metric(overview,"КОНТАКТЫ LINK",str(saved_rows.size()),Desk.ACCENT)
	var summary:=_profile_split(ui,views["Overview"],1.18)
	var feed: Control=summary[0]
	var left: Control=summary[1]
	if registered:
		Feed._personal_feed_card(ui,feed,accent)
		Feed._profile_wall(ui,feed,"you",{})
	else:
		var welcome:=Desk.card(feed)
		Desk.glyph(welcome,"LINK",46)
		label(welcome,"Один профиль для всей карьеры",23)
		label(welcome,"Создай профиль, чтобы сохранять контакты, переписываться и вступать в сообщества. Если сменишь игровой аккаунт, диалоги останутся с тобой.",17,Desk.DIM)
	if registered:
		var network:=AccountsModule._identity_card(left,Desk.ACCENT)
		label(network,"Связи",19)
		if saved_rows.is_empty():
			label(network,"Пока нет сохранённых контактов LINK.",14,Desk.DIM)
		for peer in saved_rows.slice(0,4):
			var peer_id:=str(peer.get("id",""))
			var row:=Desk.h(network,9)
			row.add_child(LinkVisuals.avatar(Art.avatar(peer_id),31))
			if bool(peer.get("active",false)):
				var jump:=button(ui,row,str(peer.get("name","Игрок")),Callable(ui,"_open_link_identity").bind(peer_id),Desk.ACCENT)
				Desk.action(jump,false,"",0,true)
				jump.alignment=HORIZONTAL_ALIGNMENT_LEFT
				jump.tooltip_text=jump.text
				jump.clip_text=true
			else:
				Desk.line(row,str(peer.get("name","Игрок")),15,Desk.DIM)
		var contacts:=button(ui,network,"Мои друзья FACEIT",Callable(ui,"_set_social_tab").bind("LINK_FRIENDS"),Desk.ACCENT)
		Desk.action(contacts,false,"FACEIT")
	Identity._club_identity_card(ui,left,own_club,accent)
	var people:=_profile_split(ui,views["People"],1.15)
	var platforms:=_profile_split(ui,views["Games"],0.76)
	var right: Control=platforms[0]
	var private_nav := HFlowContainer.new()
	private_nav.add_theme_constant_override("h_separation",8)
	private_nav.add_theme_constant_override("v_separation",6)
	views["Career"].add_child(private_nav)
	for entry in [["TRAINING","Развитие и состояние","Development & condition"],["CALENDAR","Календарь","Calendar"],["CAREER","HLTV · Контракт","HLTV · Contract"]]:
		var shortcut:=button(ui,private_nav,loc(ui,str(entry[1]),str(entry[2])),Callable(ui,"_open_career_page").bind(str(entry[0])),accent)
		Desk.action(shortcut,false,"ARROW",239)
	Timeline._career_view(ui,views["Career"],"you",World.profile(ui.career,"you"),{})
	Identity._activity_view(ui,views["Activity"],"you",World.profile(ui.career,"you"))
	var editor:=AccountsModule._identity_card(root,accent)
	var editor_frame:=editor.get_parent() as PanelContainer
	editor_frame.name="LinkIdentitySettingsView"
	editor_frame.hide()
	label(editor,"Настройки профиля",22)
	label(editor,"Изменения видны в шапке. Сохрани профиль или вернись без изменений.",13,MUTED)
	var settings_columns:=_responsive_columns(ui,editor,1040.0,12)
	var personal:=Desk.card(settings_columns,1.0,Desk.WELL)
	var appearance:=Desk.card(settings_columns,1.0,Desk.WELL)
	label(personal,"Личные данные",16,INK)
	label(appearance,"Оформление",16,INK)
	label(personal,"Имя LINK",12,MUTED)
	var edit:=LineEdit.new()
	edit.name="LinkIdentityName"
	edit.text=str(s["nickname"])
	edit.max_length=32
	input_style(edit)
	personal.add_child(edit)
	label(personal,"Описание профиля LINK",12,MUTED)
	var about:=LineEdit.new()
	about.name="LinkIdentityBio"
	about.max_length=240
	about.text=bio.left(240)
	about.placeholder_text="Например: AWP · ищу стак"
	input_style(about)
	personal.add_child(about)
	var bio_count := label(personal,"%d / 240"%about.text.length(),12,MUTED)
	bio_count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	label(personal,"Описание сохраняется в твоём профиле. NPC обновляют свои описания самостоятельно.",12,MUTED)
	label(appearance,"Цвет оформления",12,MUTED)
	var palette:=OptionButton.new()
	palette.name="LinkIdentityAccent"
	for title in ["Аметист","Неон","Закат","Малина","Лёд","Изумруд","Золото","Титан"]:
		var chip:=Image.create(16,16,false,Image.FORMAT_RGBA8)
		chip.fill(LINK_ACCENTS[palette.item_count])
		palette.add_icon_item(ImageTexture.create_from_image(chip),title)
	palette.select(accent_index)
	input_style(palette)
	appearance.add_child(palette)
	var swatches:=GridContainer.new()
	swatches.columns=4
	swatches.add_theme_constant_override("h_separation",7)
	swatches.add_theme_constant_override("v_separation",7)
	appearance.add_child(swatches)
	var color_buttons: Array[Button]=[]
	for i in range(LINK_ACCENTS.size()):
		var swatch:=Button.new()
		swatch.name="LinkThemeSwatch%d"%i
		swatch.custom_minimum_size=Vector2(36,30)
		swatch.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		swatch.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		swatch.tooltip_text=palette.get_item_text(i)
		for state in ["normal","hover","pressed","focus"]:
			var skin:=style(LINK_ACCENTS[i].darkened(0.16) if state=="normal" else LINK_ACCENTS[i],LINK_ACCENTS[i].lightened(0.30))
			skin.set_content_margin_all(2)
			skin.set_corner_radius_all(7)
			if state=="focus":
				skin.draw_center=false
				skin.set_border_width_all(2)
			swatch.add_theme_stylebox_override(state,skin)
		swatch.add_theme_color_override("font_color",Color("#111827"))
		swatch.add_theme_color_override("font_hover_color",Color("#111827"))
		swatch.pressed.connect(func(): palette.select(i); palette.item_selected.emit(i))
		swatches.add_child(swatch)
		color_buttons.append(swatch)
	label(appearance,"Стиль обложки",12,MUTED)
	var cover:=OptionButton.new()
	cover.name="LinkIdentityCover"
	for caption in ["Орбита","Схема","Волна","Импульс","Прицел","Спектр"]:
		cover.add_item(caption)
	cover.select(banner_index)
	input_style(cover)
	appearance.add_child(cover)
	label(appearance,"Графический знак",12,MUTED)
	var motif:=OptionButton.new()
	motif.name="LinkIdentityMotif"
	for caption in ["Без знака","Гексагон","Вершина","Радар","Переплетение"]: motif.add_item(caption)
	motif.select(motif_index)
	input_style(motif)
	appearance.add_child(motif)
	_cover_gallery(ui,appearance,palette,cover,motif)
	label(personal,"Главная витрина",12,MUTED)
	var showcase:=OptionButton.new()
	showcase.name="LinkIdentityShowcasePreference"
	for caption in ["Все достижения","FACEIT","CYBERSHOKE","AIM HUB","HLTV / PRO"]: showcase.add_item(caption)
	showcase.select(showcase_index)
	input_style(showcase)
	personal.add_child(showcase)
	label(personal,"Выбранная площадка будет первой в витрине. Награды не скрываются.",12,MUTED)
	label(personal,"Аватар LINK",12,MUTED)
	var avatars:=HBoxContainer.new()
	personal.add_child(avatars)
	var preview:=Art.view(Art.avatar("link_player",avatar_index),Vector2(54,54))
	avatars.add_child(preview)
	var choice:=OptionButton.new()
	choice.name="LinkIdentityAvatar"
	choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	choice.add_item("По умолчанию")
	for i in range(30):
		choice.add_item("Аватар %d"%(i+1))
	choice.get_popup().max_size=Vector2i(1050,340)
	choice.get_popup().add_theme_constant_override("v_separation",12)
	choice.get_popup().add_theme_font_override("font",preload("res://scripts/ui_text_readability.gd").overlay_font())
	choice.select(avatar_index+1)
	input_style(choice)
	avatars.add_child(choice)
	var arrows:=HBoxContainer.new()
	personal.add_child(arrows)
	var prev:=button(ui,arrows,"‹  Предыдущий",func():
		var index:=posmod(choice.selected-1,choice.item_count)
		choice.select(index)
		choice.item_selected.emit(index),accent)
	var next:=button(ui,arrows,"Следующий  ›",func():
		var index:=posmod(choice.selected+1,choice.item_count)
		choice.select(index)
		choice.item_selected.emit(index),accent)
	prev.alignment=HORIZONTAL_ALIGNMENT_CENTER
	next.alignment=HORIZONTAL_ALIGNMENT_CENTER
	_avatar_gallery(ui,personal,choice,accent)
	var notice:=label(editor,"",12,RED)
	notice.hide()
	var save_profile:=func():
		if AccountsModule._link_busy(ui): return
		if not Channels.register(ui.career,edit.text):
			notice.text="Имя: от 2 до 32 символов."
			notice.show()
			return
		Channels.state(ui.career)["profile_style"]={"accent":palette.selected,"avatar":choice.selected-1,"banner":cover.selected,"motif":motif.selected,"showcase":showcase.selected,"bio":about.text.strip_edges().left(240)}
		root.set_meta("link_edit_dirty",false)
		ui._save_faceit_social()
	divider(editor)
	var actions:=HBoxContainer.new()
	actions.add_theme_constant_override("separation",8)
	editor.add_child(actions)
	var save:=button(ui,actions,"Сохранить профиль" if registered else "Создать профиль",save_profile,accent,true)
	save.name="LinkIdentitySave"
	Desk.action(save,true,"BOOKMARK")
	var reset_changes:=func():
		edit.text=str(s["nickname"])
		about.text=bio.left(240)
		palette.select(accent_index)
		cover.select(banner_index)
		motif.select(motif_index)
		showcase.select(showcase_index)
		choice.select(avatar_index+1)
		palette.item_selected.emit(accent_index)
		cover.item_selected.emit(banner_index)
		motif.item_selected.emit(motif_index)
		choice.item_selected.emit(avatar_index+1)
		notice.hide()
	var close_settings:=func():
		reset_changes.call()
		editor_frame.hide()
		profile_body.show()
		private_nav.show()
		settings_button.text="Редактировать" if registered else "Создать профиль"
		root.set_meta("link_edit_dirty",false)
	var reset:=button(ui,actions,"Отменить и выйти",close_settings,MUTED)
	reset.name="LinkIdentityReset"
	Desk.action(reset,false,"BACK")
	var refresh_preview:=func():
		var selected:=clampi(palette.selected,0,LINK_ACCENTS.size()-1)
		var tint: Color=LINK_ACCENTS[selected]
		var dirty:=edit.text!=str(s["nickname"]) or about.text!=bio.left(240) or selected!=accent_index or choice.selected-1!=avatar_index or cover.selected!=banner_index or motif.selected!=motif_index or showcase.selected!=showcase_index
		# The existing refresh guard also protects an open, still unchanged editor.
		root.set_meta("link_edit_dirty",dirty or editor_frame.visible)
		name.text=edit.text.strip_edges() if not edit.text.strip_edges().is_empty() else ("—" if registered else "Добро пожаловать в LINK")
		bio_count.text="%d / 240"%about.text.length()
		bio_label.text=about.text
		bio_label.visible=not about.text.strip_edges().is_empty()
		# Do not recreate styleboxes or fetch art on every text keystroke.
		var visual_key: String="%d:%d:%d"%[selected,cover.selected,motif.selected]
		if str(root.get_meta("link_visual_key",""))!=visual_key:
			root.set_meta("link_visual_key",visual_key)
			banner.texture=AccountsModule._identity_banner(selected,cover.selected,motif.selected)
			identity_tag.add_theme_color_override("font_color",tint)
			var portrait_skin := style(Color("#151b28"),tint)
			portrait_skin.set_content_margin_all(3)
			portrait_skin.set_corner_radius_all(13)
			portrait_frame.add_theme_stylebox_override("panel",portrait_skin)
			var frame:=banner.get_parent() as PanelContainer
			var skin:=Desk.box(Desk.SURFACE,tint.darkened(0.48),8,8,12)
			skin.border_width_top=1
			frame.add_theme_stylebox_override("panel",skin)
			for i in range(color_buttons.size()): color_buttons[i].text="✓" if selected==i else ""
		if int(root.get_meta("link_avatar_preview",-99))!=choice.selected:
			root.set_meta("link_avatar_preview",choice.selected)
			var photo:=Art.avatar("link_player",choice.selected-1)
			preview.texture=photo
			hero_photo.texture=photo
		preview_status.text="ПРЕДПРОСМОТР · НЕ СОХРАНЕНО"
		preview_status.visible=dirty
		preview_status.add_theme_color_override("font_color",tint)
		save.disabled=AccountsModule._link_busy(ui) or (registered and not dirty)

	edit.text_changed.connect(func(_value: String): refresh_preview.call())
	about.text_changed.connect(func(_value: String): refresh_preview.call())
	palette.item_selected.connect(func(_index: int): refresh_preview.call())
	cover.item_selected.connect(func(_index: int): refresh_preview.call())
	motif.item_selected.connect(func(_index: int): refresh_preview.call())
	showcase.item_selected.connect(func(_index: int): refresh_preview.call())
	choice.item_selected.connect(func(_index: int): refresh_preview.call())
	refresh_preview.call()
	settings_button.pressed.connect(func():
		if editor_frame.visible:
			close_settings.call()
			return
		if AccountsModule._link_busy(ui): return
		profile_body.hide()
		private_nav.hide()
		editor_frame.show()
		settings_button.text="К профилю"
		refresh_preview.call()
		ui.page_scroll.scroll_vertical=0)
	edit.text_submitted.connect(func(_value: String):
		if not save.disabled: save.pressed.emit())
	var community:=AccountsModule._identity_card(left,CYAN)
	label(community,"Мои сообщества",20)
	for group in Rules.COMMUNITIES:
		var row:=HBoxContainer.new()
		community.add_child(row)
		var title:=label(row,group,16,INK)
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var joined:=Channels.member(ui.career,group)
		chip(row,"Участник" if joined else "Не вступил",CYAN if joined else MUTED)
		var go:=button(ui,row,"Открыть",func(): ui.set_meta("LinkClassicServer",group); ui._set_social_tab("COMMUNITY"),CYAN)
		Desk.action(go,false,"ARROW",136)
		go.size_flags_horizontal=Control.SIZE_SHRINK_END
		go.tooltip_text="Открыть сообщество"
	var accounts:=AccountsModule._identity_card(right,Color("#ff9454"))
	label(accounts,"Привязанные аккаунты",23)
	label(accounts,"Управляй личными связями FACEIT. Вход в нужный аккаунт подтверждает доступ к нему.",13,MUTED)
	var manage:=button(ui,accounts,"Войти / выбрать аккаунт FACEIT ↗",func():
		if AccountsModule._link_busy(ui): return
		ui.faceit_login_required=not ui._faceit_can_resume()
		ui._set_faceit_tab("ACCOUNTS"),Color("#ff9454"))
	manage.name="LinkManageFaceit"
	manage.disabled=manage.disabled or AccountsModule._link_busy(ui)
	Desk.action(manage,false,"FACEIT")
	if inventory.is_empty(): label(accounts,"У тебя пока нет аккаунтов FACEIT.",14,MUTED)
	var ordered_slots: Array=inventory.keys()
	ordered_slots.sort_custom(func(a,b):
		var a_active: bool=ui._faceit_can_resume() and Accounts.active_id(ui.career)==str(a)
		var b_active: bool=ui._faceit_can_resume() and Accounts.active_id(ui.career)==str(b)
		if a_active!=b_active: return a_active
		var a_connected:=AccountsModule._link_connected(ui.career,str(a))
		var b_connected:=AccountsModule._link_connected(ui.career,str(b))
		if a_connected!=b_connected: return a_connected
		return str(a)<str(b))
	for slot in ordered_slots:
		var record: Variant=inventory[slot]
		if record is Dictionary: AccountsModule._identity_account(ui,accounts,str(slot),record,registered)
	var modes:=_responsive_columns(ui,platforms[1],1610.0,12)
	Metrics._mode_connections(ui,modes,"you",World.profile(ui.career,"you"))
	Relationships._ambition_card(ui,left,"you",{},accent)
	Relationships._relationship_card(ui,people[1],"you",accent)
	if registered:
		Relationships._saved_contacts_card(ui,people[0],accent,saved_rows)
		Relationships._congratulations_card(ui,people[1],"you",{},accent)
	else:
		label(people[0],"Чтобы сохранять контакты LINK, создай профиль.",17,Desk.DIM)
	var privacy:=AccountsModule._identity_card(right,PURPLE)
	label(privacy,"Приватность и личность",19)
	chip(privacy,"ТОЛЬКО ТЕБЕ",PURPLE)
	label(privacy,"Привязки приватны по умолчанию. Ты можешь отдельно опубликовать связь конкретного аккаунта. ELO, друзья и история матчей не объединяются. Диалоги и приглашения FACEIT принадлежат аккаунту; личные сообщения LINK остаются с тобой.",13,MUTED)
