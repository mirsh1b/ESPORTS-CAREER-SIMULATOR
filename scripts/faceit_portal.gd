extends RefCounted
const ClubBadge = preload("res://scripts/professional_club_badge.gd")

const ProfileFinish = preload("res://scripts/faceit_profile_finish.gd")
const ProfileHUD = preload("res://scripts/faceit_profile_hud.gd")
const LinkRequest = preload("res://scripts/faceit_link_request_ui.gd")
const MatchmakingDesign = preload("res://scripts/faceit_matchmaking_design.gd")
const SiteArt = preload("res://scripts/esports_site_art.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const UISizes = preload("res://scripts/interface_ui.gd")
const GameBrand = preload("res://scripts/game_brand.gd")
const Matchroom = preload("res://scripts/matchroom_layout.gd")
const RecentStats = preload("res://scripts/faceit_recent_stats.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const ProfileName = preload("res://scripts/profile_name_badge.gd")
const NPCParties = preload("res://scripts/npc_parties.gd")
const Special = preload("res://scripts/special_npc.gd")

const Art = preload("res://scripts/visual_assets.gd")
const SharedSkin = preload("res://scripts/interface_ui.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const World = preload("res://scripts/faceit_world.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Charts = preload("res://scripts/profile_charts.gd")
const Roles = preload("res://scripts/role_system.gd")
const Palette = preload("res://scripts/ui_neutral_palette.gd")
const ORANGE := Palette.FACEIT_ORANGE
const WHITE := Palette.FACEIT_TEXT
const MUTED := Palette.FACEIT_MUTED
const BG := Palette.FACEIT_BG

static func words(_ui, _en: String, ru: String) -> String:
	return ru

static func line(ui, parent: Control, value: String, size: int = 12, tint: Color = WHITE, strong: bool = false) -> Label:
	var item: Label = ui._label(value,size,tint,strong)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(item)
	return item

static func panel(ui, parent: Control, heading: String = "", minimum: float = 0.0) -> VBoxContainer:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size.x = minimum
	var surface := _native_surface(Color("#191c22"),Color("#343944"))
	surface.set_content_margin_all(0)
	surface.set_corner_radius_all(8)
	box.add_theme_stylebox_override("panel",surface)
	parent.add_child(box)
	var margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,12)
	box.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",8)
	margin.add_child(content)
	if not heading.is_empty():
		SiteArt.heading(line(ui,content,heading,13,WHITE,true),ORANGE)
	return content

static func decorate_button(_ui, button: Button, selected: bool) -> void:
	var normal := _native_surface(Color("#ff712e") if selected else Color("#242831"),Color("#ff915a") if selected else Color("#393f4a"))
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",_native_surface(Color("#ff905a") if selected else Color("#30333b"),ORANGE))
	var pressed := _native_surface(Color("#ff621f") if selected else Color("#38271e"),ORANGE)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("hover_pressed",pressed)
	var ink := Color("#18100b") if selected else WHITE
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,ink)
	button.custom_minimum_size.y = UISizes.BUTTON_HEIGHT
	button.add_theme_stylebox_override("disabled",_native_surface(Color("#1b1e24"),Color("#30343e")))
	button.add_theme_color_override("font_disabled_color",Color("#949ba7"))
	SharedSkin.SurfaceDetails.action(button,ORANGE)
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND

static func orange_button(ui, title: String, action: Callable, selected: bool = true) -> Button:
	var button: Button = ui._button(title,action,false)
	decorate_button(ui,button,selected)
	return button

static func header(ui) -> void:
	var c: Dictionary = ui.career
	var profile := World.player_profile(c)
	var banner := panel(ui,ui.page_container)
	banner.name = "FaceitPortalBanner"
	var logged_in: bool=Accounts.signed_in(c) and not ui.faceit_login_required
	var frame := banner.get_parent().get_parent() as PanelContainer
	frame.add_theme_stylebox_override("panel",_native_surface(Color("#191c22"),Color("#493b35")))
	frame.move_child(SiteArt.band(frame,ORANGE),0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	banner.add_child(row)
	row.add_child(Art.view(Art.account_avatar(c,"you"),Vector2(82,82) if logged_in else Vector2(128,128)))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	SiteArt.heading(line(ui,text,"FACEIT  /  CS2",12,ORANGE,true),ORANGE)
	if (Accounts.signed_in(c) and not ui.faceit_login_required):
		var name_row:=HBoxContainer.new()
		name_row.add_theme_constant_override("separation",5)
		text.add_child(name_row)
		name_row.add_child(LevelBadge.make(int(profile["elo"]),ui.ui_language=="ru",LevelBadge.PROFILE_SIZE))
		line(ui,name_row,Accounts.nickname(c),25,WHITE,true)
		AgeUI.chip(name_row,profile,int(c.get("day",1)),ui.ui_language,Color("#ffb37b"))
	else:
		line(ui,text,"Твой путь на FACEIT начинается здесь",34,WHITE,true)
		line(ui,text,"Выбери аккаунт, чтобы открыть соревновательный матчмейкинг.",16,MUTED)
	if (Accounts.signed_in(c) and not ui.faceit_login_required):
		line(ui,text,"%s · %d ELO · EU CENTRAL" % ["LVL %d"%LevelBadge.level(int(profile["elo"])),int(profile["elo"])],14,ORANGE,true)
		line(ui,text,"ЛОКАЛЬНАЯ СЕССИЯ ПЛАТФОРМЫ",10,MUTED)
	else:
		line(ui,text,"Данные карьеры и аккаунтов сохраняются.",12,MUTED)
	preload("res://scripts/ui_workspace_art.gd").place(row,"FACEIT",Vector2(120,72) if logged_in else Vector2(168,100))
	var exit_button: Button=orange_button(ui,"← ВЫХОД",Callable(ui,"_exit_faceit_workspace"),false)
	exit_button.name="FaceitExitWorkspace"
	exit_button.custom_minimum_size=Vector2(104,42)
	exit_button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	exit_button.disabled=ui.match_busy or ui.activity_busy
	exit_button.tooltip_text="Вернуться в карьеру"
	row.add_child(exit_button)
	var nav := HFlowContainer.new()
	banner.add_child(nav)
	if (Accounts.signed_in(c) and not ui.faceit_login_required) and ui.faceit_tab != "PLAY":
		for item in [["ACCOUNTS","АККАУНТЫ"],["AVATARS","АВАТАРКА"]]:
			var tab: Button = orange_button(ui,str(item[1]),Callable(ui,"_set_faceit_tab").bind(str(item[0])),ui.faceit_tab==item[0])
			tab.name = "FaceitAccountTab" + str(item[0])
			tab.disabled = ui.match_busy or ui.activity_busy or ui.room_open
			nav.add_child(tab)

static func _picker_box(parent: Control, gap: int, horizontal := false) -> BoxContainer:
	var box: BoxContainer = HBoxContainer.new() if horizontal else VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",gap)
	parent.add_child(box)
	return box

static func _picker_panel(parent: Control, featured: bool, padding: int) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var skin := StyleBoxFlat.new()
	skin.set_meta("lobby_surface",true)
	skin.bg_color = Color("#191c22") if featured else Color("#15181f")
	skin.border_color = Color("#bc5e30") if featured else Color("#343944")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(9)
	skin.corner_radius_top_right=3
	skin.set_content_margin_all(padding)
	frame.add_theme_stylebox_override("panel",skin)
	parent.add_child(frame)
	return frame

static func _picker_art(parent: Control, texture: Texture2D, hero: bool) -> void:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	if hero:
		fade.gradient.offsets = PackedFloat32Array([0.0,0.42,0.76,1.0])
		fade.gradient.colors = PackedColorArray([Color("#101116"),Color("#101116ed"),Color("#1011169e"),Color("#101116c0")])
	else:
		fade.gradient.offsets = PackedFloat32Array([0.0,0.65,1.0])
		fade.gradient.colors = PackedColorArray([Color("#191b2100"),Color("#191b2100"),Color("#191b21")])
	var shade := TextureRect.new()
	shade.texture = fade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(shade)
	if hero: SiteArt.band(parent,ORANGE)

static func _picker_rating(ui, parent: Control, elo: int, large: bool) -> void:
	var level := LevelBadge.level(elo)
	var row := _picker_box(parent,14,true)
	row.add_child(LevelBadge.make(elo,true,82 if large else 58))
	var text := _picker_box(row,2)
	line(ui,text,"%d ELO" % elo,39 if large else 28,WHITE,true)
	var limits: Array = Rules.LEVEL_MAX + LevelBadge.EXTENDED_MAX
	if level > limits.size():
		line(ui,text,"Уровень %d · Максимальный" % level,17,MUTED)
		return
	var target := int(limits[level-1])+1
	var start := int(limits[level-2])+1 if level > 1 else 0
	line(ui,text,"Ур. %d  ·  До %d-го ещё %d ELO" % [level,level+1,target-elo],17,Color("#ffbc91"))
	var bar := ProgressBar.new()
	bar.name = "FaceitLevelProgress"
	bar.min_value = start
	bar.max_value = target
	bar.value = elo
	bar.show_percentage = false
	bar.custom_minimum_size.y = 7
	for part in ["background","fill"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#373a43") if part=="background" else Color("#ffb542")
		style.set_corner_radius_all(3)
		bar.add_theme_stylebox_override(part,style)
	parent.add_child(bar)

static func _picker_recent(ui, entry: Control, key: String) -> void:
	# Active and parked accounts use different storage. Always resolve the slot,
	# including purchased accounts and temporary loans.
	var raw: Variant = Accounts.value(ui.career,key,"faceit_history",[])
	var history: Array = raw if raw is Array else []
	var stats := RecentStats.stats({"history":history})
	var count := int(stats.count)
	var frame := _picker_panel(entry,false,15)
	frame.name = "FaceitRecent_" + key
	var style := frame.get_theme_stylebox("panel") as StyleBoxFlat
	style.bg_color = Color("#121419")
	style.border_color = Color("#33373f")
	style.set_corner_radius_all(10)
	var box := _picker_box(frame,10)
	var heading := _picker_box(box,8,true)
	var caption := line(ui,heading,"ПОСЛЕДНИЕ МАТЧИ",15,Color("#d7dbe3"),true)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sample := line(ui,heading,"%d / 20" % count,16,ORANGE,true)
	sample.name = "Sample"
	sample.autowrap_mode = TextServer.AUTOWRAP_OFF
	if count==0:
		line(ui,box,"Статистика появится после первого матча FACEIT.",16,MUTED)
		return
	var strip := _picker_box(box,4,true)
	strip.name = "RecentResults"
	strip.tooltip_text = "Слева направо — от старых игр к новым. Зелёный — победа, красный — поражение."
	var start := maxi(0,history.size()-20)
	for i in 20:
		var mark := ColorRect.new()
		mark.custom_minimum_size = Vector2(3,8)
		mark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mark.color = Color("#343943")
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if start+i < history.size():
			var row: Variant = history[start+i]
			if row is Dictionary and row.get("won") is bool:
				mark.color = Color("#54d6a1") if row.won else Color("#f16b79")
				mark.mouse_filter = Control.MOUSE_FILTER_STOP
				mark.tooltip_text = "Матч %d · %s" % [i+1,"Победа" if row.won else "Поражение"]
		strip.add_child(mark)
	var values := [
		["ADR","%.1f" % stats.adr if stats.adr>=0 else "—","Средний урон за раунд"],
		["K/D","%.2f" % stats.kd if stats.kd_available else "—","Убийства / смерти"],
		["Победы","%.0f%%" % stats.winrate,"Доля выигранных матчей"],
		["HS%","%.0f%%" % stats.hs if stats.kills>0 else "—","Доля убийств в голову"],
		["Уб. за матч","%.1f" % stats.avg_kills,"Среднее число убийств за матч"],
		["Рейтинг","%.2f" % stats.rating if stats.rating>=0 else "—","Средний рейтинг за матч"]]
	for offset in [0,3]:
		var row := _picker_box(box,8,true)
		for i in range(offset,offset+3):
			var cell := _picker_box(row,0)
			var label := line(ui,cell,values[i][0],15,MUTED)
			var value := line(ui,cell,str(values[i][1]).replace(".",","),24,WHITE,true)
			value.name = "RecentValue%d" % i
			for item in [label,value]:
				item.mouse_filter = Control.MOUSE_FILTER_PASS
				item.tooltip_text = values[i][2]

# The accounts page intentionally skips full clock-driven rebuilds. Keep the
# selected slot, nickname and PIN fields mounted while its temporary gates change.
class AccountPicker extends PanelContainer:
	signal availability_changed(busy: bool)
	var host
	var _last_busy := -1
	var _last_balance := 0
	var _last_reserved := 0

	func refresh() -> void:
		var busy: bool = host._faceit_account_busy()
		var balance := int(host.career.get("pro_career",{}).get("balance",0))
		var reserved := Accounts.reserved_slots(host.career)
		if _last_busy == int(busy) and _last_balance == balance and _last_reserved == reserved:
			return
		_last_busy = int(busy)
		_last_balance = balance
		_last_reserved = reserved
		availability_changed.emit(busy)

	func _process(_delta: float) -> void:
		if not is_visible_in_tree() or not is_instance_valid(host): return
		# Do not flash a busy banner on every running calendar step. A pause
		# during a step remains locked until the transaction really settles.
		if host.clock_running and host.clock_step_active: return
		refresh()

static func _picker_account(ui, parent: Control, state: Dictionary, key: String, large: bool, featured: bool, confirmed: bool, picker: AccountPicker) -> void:
	var c: Dictionary = ui.career
	var account: Dictionary = state.own[key]
	var active: bool = key == state.active and confirmed
	var locked := bool(account.get("locked",false)) or bool(account.get("darknet_contract",false))
	var uid := str(account.get("account_uid",""))
	var market: Variant = c.get("darknet_market")
	var listings: Variant = market.get("listings") if market is Dictionary else null
	var lot: Dictionary = listings[uid] if listings is Dictionary and listings.get(uid) is Dictionary else {}
	var selling: bool = not uid.is_empty() and lot.get("seller","") == "you"
	var frame := _picker_panel(parent,featured,14 if large else 24)
	frame.name = "FaceitSlot_" + key
	var body := _picker_box(frame,14,large)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var portrait := Art.account_avatar(c,"you",key)
	if large:
		var photo := PanelContainer.new()
		photo.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		photo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		photo.size_flags_stretch_ratio = 0.78
		body.add_child(photo)
		_picker_art(photo,portrait,false)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if large:
		for edge in ["top","bottom","left","right"]:
			margin.add_theme_constant_override("margin_"+edge,22)
	body.add_child(margin)
	var entry := _picker_box(margin,11)
	var head := _picker_box(entry,10,true)
	if not large: head.add_child(Art.view(portrait,Vector2(76,76)))
	var identity := _picker_box(head,4)
	var kind := "ВРЕМЕННЫЙ АККАУНТ" if locked else ("ОСНОВНОЙ АККАУНТ" if key=="main" else "ДОПОЛНИТЕЛЬНЫЙ")
	line(ui,identity,kind,15,ORANGE,true)
	var nick := line(ui,identity,str(account.name),46 if large else 28,WHITE,true)
	nick.tooltip_text = str(account.name)
	var menu := Button.new()
	menu.name = "FaceitOptions_" + key
	menu.text = "•••"
	menu.tooltip_text = "Управление аккаунтом"
	menu.custom_minimum_size = Vector2(56,44)
	menu.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	menu.toggle_mode = true
	decorate_button(ui,menu,false)
	head.add_child(menu)
	var remove := orange_button(ui,"Удалить аккаунт",Callable(ui,"_faceit_delete_input").bind(key),false)
	remove.name = "FaceitDelete_" + key
	remove.add_theme_color_override("font_color",Color("#ff8585"))
	remove.visible = false
	menu.toggled.connect(remove.set_visible)
	entry.add_child(remove)
	var status := "В сети" if active else ("Последний вход" if key==state.active else "Готов к входу")
	if locked: status += "   /   Аккаунт заказчика"
	elif selling: status += "   /   На продаже · $%d" % int(lot.get("price",0))
	line(ui,entry,status,17,Color("#74daad") if active else Color("#c1c5ce"),true)
	_picker_rating(ui,entry,int(Accounts.value(c,key,"elo",650)),large)
	var totals: Dictionary = Accounts.value(c,key,"stats_totals",{})
	var deaths := int(totals.get("deaths",0))
	var kd := ("%.2f" % (float(totals.get("kills",0))/deaths)).replace(".",",") if deaths>0 else "—"
	line(ui,entry,"Матчей за всё время · %d    /    K/D · %s" % [int(Accounts.value(c,key,"matches",0)),kd],16,MUTED)
	var pin: LineEdit
	var has_pin := not str(account.get("pin_digest","")).is_empty()
	if has_pin and not active:
		pin = LineEdit.new()
		pin.secret = true
		pin.max_length = 8
		pin.placeholder_text = "Локальный PIN (4–8 цифр)"
		pin.custom_minimum_size.y = 44
		entry.add_child(pin)
	if active: line(ui,entry,"PIN включён" if has_pin else "Без локального PIN",15,MUTED)
	var login := orange_button(ui,"Активен" if active else "Войти",Callable(ui,"_faceit_sign_in_input").bind(key,pin),not active)
	login.name = "FaceitLogin_" + key
	login.custom_minimum_size.y = 58
	login.add_theme_font_size_override("font_size",22)
	entry.add_child(login)
	_picker_recent(ui,entry,key)
	picker.availability_changed.connect(func(busy: bool):
		login.disabled = active or busy
		SharedSkin.set_button_hint(login,"Вход уже выполнен." if active else "Сначала заверши текущую активность.")
		remove.disabled = busy or locked or not Accounts.LinkConsent.can_delete_own_account(c,key)
		SharedSkin.set_button_hint(remove,"Временный аккаунт нужно вернуть владельцу." if locked else ("Сначала заверши текущую активность." if busy else "Аккаунт связан с профессиональным составом."))
	)


static func _picker_register(ui, parent: Control, state: Dictionary, confirmed: bool, picker: AccountPicker) -> void:
	var c: Dictionary = ui.career
	var fee := Accounts.REGISTRATION_FEE
	var rename_allowed := confirmed and Accounts.active_id(c)=="main" and int(c["matches"])==0 and not bool(state.own.main.get("locked",false))
	var working: bool = not c.get("darknet_service",{}).get("active",{}).is_empty()
	var notice := "Буст в работе. Заверши его, чтобы взять следующий заказ."
	if state.own.size() >= Accounts.LIMIT and not rename_allowed:
		var full := _picker_box(_picker_panel(parent,false,18),6)
		line(ui,full,"Все слоты заняты   ·   %d из %d" % [state.own.size(),Accounts.LIMIT],18,MUTED,true)
		if working: line(ui,full,notice,17,Color("#ebbf61"))
		return
	var frame := _picker_panel(parent,false,32)
	frame.name = "FaceitRegistrationPanel"
	var box := _picker_box(frame,16)
	var title := line(ui,box,"Новый аккаунт",30,WHITE,true)
	title.name = "FaceitRegisterTitle"
	SiteArt.heading(title,ORANGE)
	var slot_count := line(ui,box,"",19,MUTED)
	if working: line(ui,box,notice,17,Color("#ebbf61"))
	var reserved_note := line(ui,box,"Один слот зарезервирован для возврата аккаунта с бустинга.",17,Color("#ebbf61"))
	var funds := _picker_box(box,10,true)
	line(ui,funds,"Баланс",19,MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var amount := line(ui,funds,"",20,WHITE,true)
	amount.autowrap_mode = TextServer.AUTOWRAP_OFF
	var cost := _picker_box(box,10,true)
	line(ui,cost,"Стоимость регистрации",19,MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line(ui,cost,"$%d" % fee,20,WHITE,true).autowrap_mode = TextServer.AUTOWRAP_OFF
	var note := _picker_panel(box,false,18)
	var warning := note.get_theme_stylebox("panel") as StyleBoxFlat
	warning.bg_color = Color("#282327")
	warning.border_color = Color("#4c3730")
	var explanation := line(ui,note,"",18,Color("#ffac79"),true)
	var nick := LineEdit.new()
	nick.name = "FaceitRegistrationName"
	nick.placeholder_text = "Новый ник FACEIT"
	nick.max_length = 20
	nick.custom_minimum_size.y = 46
	box.add_child(nick)
	var create := orange_button(ui,"Создать аккаунт · $%d" % fee,Callable(ui,"_faceit_create_input").bind(nick))
	create.name = "FaceitRegisterAccount"
	create.custom_minimum_size.y = 58
	create.add_theme_font_size_override("font_size",20)
	create.add_theme_color_override("font_disabled_color",Color("#aeb3be"))
	create.add_theme_stylebox_override("disabled",ui._make_style(Color("#30323a"),Color("#43454c"),8))
	box.add_child(create)
	var rename: Button
	if rename_allowed:
		rename = orange_button(ui,"Изменить основной ник",Callable(ui,"_faceit_rename_input").bind(nick),false)
		box.add_child(rename)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(space)
	line(ui,box,"Аккаунты действуют только в этой карьере. Пароль от настоящего FACEIT не нужен.",17,MUTED)
	picker.availability_changed.connect(func(busy: bool):
		var free := Accounts.free_slots(c)
		var balance := int(c.get("pro_career",{}).get("balance",0))
		slot_count.text = "Свободно слотов · %d из %d" % [free,Accounts.LIMIT]
		reserved_note.visible = Accounts.reserved_slots(c)>0
		amount.text = "$%d" % balance
		var reason := ""
		if busy: reason = "Сначала заверши текущую активность."
		elif free == 0: reason = "Нет свободных слотов."
		elif not Accounts.can_afford_registration(c): reason = "Для регистрации не хватает $%d" % (fee-balance)
		explanation.text = reason
		note.visible = not reason.is_empty()
		create.disabled = not reason.is_empty()
		SharedSkin.set_button_hint(create,reason)
		nick.visible = reason.is_empty() or rename_allowed
		if is_instance_valid(rename): rename.disabled = busy
	)

static func _picker_tab(_ui, button: Button, selected: bool) -> void:
	var style := _native_surface(Color("#3a251f") if selected else Color("#1b1e24"),ORANGE if selected else Color("#373d47"))
	if selected: style.border_width_bottom = 3
	button.add_theme_stylebox_override("normal",style)
	button.add_theme_color_override("font_color",Color("#ffab7b") if selected else WHITE)
	button.add_theme_stylebox_override("hover",_native_surface(Color("#462b20") if selected else Color("#282d36"),ORANGE))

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

static func profile_banner(ui, profile: Dictionary, rank: int, club_tag: String = "", club_name: String = "", verification: Variant=null) -> void:
	var link_ui = load("res://scripts/link_sections.gd")
	var linked: bool=link_ui.faceit_connection(ui.career,profile,verification)
	var person_visible: bool=str(profile["id"])=="you" or linked
	# A private alias grant can unlock the shortcut, never the identity fields above.
	if not person_visible:
		club_tag=""
		club_name=""
	var card := panel(ui,ui.page_container)
	card.name = "FaceitProfileBanner"
	ProfileHUD.shell(ui,card,Color("#a34c25"),Color("#14171c"),12)
	var backdrop := ProfileHUD.new()
	backdrop.crest=Art.logo(club_tag) if not club_tag.is_empty() else LevelBadge.texture(int(profile["elo"]))
	var surface := card.get_parent().get_parent() as PanelContainer
	surface.clip_contents=true
	surface.add_child(backdrop)
	surface.move_child(backdrop,0)
	var compact: bool = UISizes.workspace_size(ui).y<900.0
	var margin := card.get_parent() as MarginContainer
	margin.add_theme_constant_override("margin_top",7 if compact else 10)
	margin.add_theme_constant_override("margin_bottom",7 if compact else 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	card.add_child(row)
	var portrait_size := 84.0 if compact else 100.0
	var portrait := Art.view(Art.account_avatar(ui.career,str(profile["id"])),Vector2(portrait_size,portrait_size))
	if Special.is_identity(str(profile["id"])): portrait.name="EvilArthasAvatar"
	ProfileFinish.portrait(row,portrait)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	text.add_theme_constant_override("separation",3)
	line(ui,text,"FACEIT  /  ПРОФИЛЬ ИГРОКА",11,ProfileHUD.ORANGE,true)
	ProfileName.add(ui,text,profile,str(profile["name"]),26 if compact else 30,WHITE,280.0)
	var identity_meta := HFlowContainer.new()
	identity_meta.add_theme_constant_override("h_separation",8)
	text.add_child(identity_meta)
	var rank_line := line(ui,identity_meta,"LVL %d · EU %s" % [LevelBadge.level(int(profile["elo"])),"#%d" % rank if rank>0 else "—"],14,ORANGE,true)
	rank_line.autowrap_mode=TextServer.AUTOWRAP_OFF
	rank_line.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	if person_visible: AgeUI.chip(identity_meta,profile,int(ui.career.get("day",1)),ui.ui_language,Color("#ffb37b"),13)
	if person_visible and Special.is_identity(str(profile["id"])):
		var signature := line(ui,identity_meta,"♛ "+Special.profile_status(profile,int(ui.career.get("day",1)),ui.ui_language),12,Color("#e6bc7c"),true)
		signature.name="EvilArthasStatus"
		signature.tooltip_text="Шуточный статус игрового персонажа, не цитата реального человека."
	var buttons := HFlowContainer.new()
	buttons.name="ProfileHudPrimaryActions"
	buttons.add_theme_constant_override("h_separation",6)
	text.add_child(buttons)
	if str(profile["id"])=="you" and Accounts.signed_in(ui.career):
		var edit := orange_button(ui,"СМЕНИТЬ АВАТАРКУ",Callable(ui,"_set_faceit_tab").bind("AVATARS"),false)
		edit.disabled = ui.match_busy or ui.activity_busy or ui.room_open
		buttons.add_child(edit)
	elif str(profile["id"])!="you" and Accounts.signed_in(ui.career):
		var id := str(profile["id"])
		var status := Rules.friend_status(ui.career,id)
		var friend := status == "FRIEND"
		var reason := Rules.friend_request_reason(ui.career,id)
		var label := "REMOVE FRIEND" if friend else ("CANCEL REQUEST" if status == "PENDING" else ("ACCEPT FRIEND REQUEST" if status == "INCOMING" else "SEND FRIEND REQUEST"))
		var action := Callable(ui,"_set_friend").bind(id,not friend)
		if status == "PENDING":
			action = Callable(ui,"_cancel_friend_request").bind(id)
		elif status == "INCOMING":
			action = Callable(ui,"_respond_friend_request").bind(id,true)
			reason = Rules.friend_accept_reason(ui.career,id)
		var add := orange_button(ui,ui._t(label),action,not friend and status != "PENDING")
		add.disabled = ui.match_busy or ui.activity_busy or (not friend and status != "PENDING" and not reason.is_empty())
		add.tooltip_text = ui._t(reason) if not reason.is_empty() else ui._t(Rules.impression_label(ui.career,id))
		buttons.add_child(add)
	if not club_tag.is_empty() and not club_name.is_empty():
		var team_link: Button = orange_button(ui,club_name+"  ↗",Callable(ui,"_open_club_page").bind(club_tag,0,str(profile["id"])),false)
		team_link.name = "FaceitProfileTeamLink"
		team_link.icon=Art.logo(club_tag)
		team_link.add_theme_constant_override("icon_max_width",22)
		team_link.expand_icon=true
		team_link.custom_minimum_size.x=clampf(team_link.get_theme_font("font").get_string_size(team_link.text,HORIZONTAL_ALIGNMENT_LEFT,-1,team_link.get_theme_font_size("font_size")).x+38.0,124.0,260.0)
		var refresh_team_link:=func():
			var blocked:=LinkRequest.busy_reason(ui,true)
			if not ClubBadge.known(club_tag): blocked="Этого клуба нет в текущем рейтинге."
			team_link.disabled=not blocked.is_empty()
			team_link.tooltip_text=blocked if team_link.disabled else "Открыть страницу команды: "+club_name
		team_link.mouse_entered.connect(refresh_team_link)
		team_link.focus_entered.connect(refresh_team_link)
		refresh_team_link.call()
		buttons.add_child(team_link)
	for control in buttons.get_children():
		if control is Button: ProfileHUD.button(ui,control,control.name!="FaceitProfileTeamLink" and str(profile["id"])!="you")
	var link:=LinkRequest.new()
	link.name="FaceitProfileLink"
	link.configure(ui,profile,true,ui.career.get("faceit_social",{}),linked)
	link.icon=Art.nav_icon("LINK",false)
	link.add_theme_constant_override("icon_max_width",17)
	link.expand_icon=true
	link.custom_minimum_size=Vector2(145,30)
	buttons.add_child(link)
	ProfileHUD.button(ui,link,false)
	var accent:=Color("#c1abff")
	for state in ["normal","hover","pressed"]:
		var ink:=accent if state=="hover" else accent.darkened(0.55)
		link.add_theme_stylebox_override(state,ui._make_style(Color("#27213a") if state!="pressed" else Color("#382e54"),ink,6))
	link.add_theme_stylebox_override("disabled",ui._make_style(Color("#142131"),Color("#374455"),6))
	link.add_theme_color_override("font_color",accent)
	link.add_theme_color_override("font_disabled_color",Color("#aab7ca"))
	var elo_box := VBoxContainer.new()
	elo_box.add_theme_constant_override("separation",2)
	elo_box.custom_minimum_size.x=124 if compact else 160
	elo_box.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(elo_box)
	var elo_caption := ProfileHUD.label(ui,elo_box,"FACEIT ELO",11,ProfileHUD.MUTED,true)
	elo_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var elo_value := ProfileHUD.label(ui,elo_box,str(int(profile["elo"])),32 if compact else 40,ProfileHUD.ORANGE,true)
	elo_value.name="ProfileHudElo"
	elo_value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var gain := Rules.season_gain(ui.career,profile)
	var season := ProfileHUD.label(ui,elo_box,"Сезон %+d"%gain,12,ProfileHUD.GREEN if gain>0 else ProfileHUD.RED if gain<0 else ProfileHUD.MUTED,true)
	season.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	ProfileFinish.rank_meter(elo_box,int(profile["elo"]),ui.ui_language=="ru")
	var social := VBoxContainer.new()
	social.name="ProfileHudSocialSlot"
	social.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	# The three own-profile shortcuts share the action row when space permits.
	# Visiting someone else adds messaging and presence, so keep their full row.
	if str(profile["id"])=="you":
		social.custom_minimum_size.x=440
		social.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		buttons.add_child(social)
	else:
		card.add_child(social)

static func _room_extras(ui,box: Control,p: Dictionary) -> void:
	var id := str(p.get("id",""))
	var visible: bool=load("res://scripts/link_faceit_connections.gd").person_fields_visible(ui.career,p)
	if visible: ui._add_prospect_badge(box,preload("res://scripts/player_attributes.gd").prospect_kind(p))
	# Private psychology is not a public account flag. Use the actual
	# account's recent loss streak as an observable warning instead.
	var losses := int(p.get("recent_loss_streak",World.recent_loss_streak(p)))
	if losses>=3:
		var tilt := line(ui,box,"ВОЗМОЖЕН ТИЛЬТ",11,ORANGE,true)
		tilt.name="TiltBadge"
		tilt.tooltip_text="Три недавних поражения: возможный тильт, не подтверждённое состояние."

static func room_overview(ui, lobby: Dictionary, live: bool, parent: Control = null, with_sidebar: bool = false) -> VBoxContainer:
	var root := Matchroom.column(ui.page_container if parent==null else parent)
	root.name="FaceitRoomOverview"
	var wide := UISizes.workspace_size(ui).x>=1000
	var cols := Matchroom.room_columns(root) if with_sidebar else Matchroom.layout(root,wide)
	if not with_sidebar:
		cols[0].get_parent().add_theme_constant_override("separation",12 if wide else 8)
	for index in [0,2]:
		cols[index].add_theme_constant_override("separation",4)
	cols[0].name="FaceitTeam0"
	cols[2].name="FaceitTeam1"
	var party_board:=Matchroom.MatchParties.roster_board(lobby)
	var parties:=Matchroom.MatchParties.index(lobby,party_board,ui.ui_language=="ru")
	for side in range(2):
		if not live or with_sidebar:
			var a:=int(ui.room_result.get("our_score",-1))
			var b:=int(ui.room_result.get("enemy_score",-1))
			var result_row:=Matchroom.horizontal(cols[side*2],6)
			var team_label:=Matchroom.label(result_row,"ВАША КОМАНДА" if side==0 else "СОПЕРНИКИ",12,Matchroom.MUTED)
			team_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			if not live:
				Matchroom.ResultBadge.make(result_row,a if side==0 else b,b if side==0 else a,ui.ui_language=="ru")
		var roster: Array=lobby.get("ours" if side==0 else "theirs",[])
		var captain: Dictionary=Matchroom.highest_elo_player(roster)
		var captain_key := str(captain.get("id",captain.get("name","")))
		for p in roster:
			if not p is Dictionary: continue
			var player: Dictionary=p.duplicate(false)
			var player_key := str(p.get("id",p.get("name","")))
			player["captain"]=not captain_key.is_empty() and player_key==captain_key
			player["match_party_info"]=parties.get(str(p["id"]),{})
			player["club_at_match"]=ClubBadge.recorded(p,lobby)
			Matchroom.compact_player(ui,cols[side*2],player,p.get("stats",{}),Callable(ui,"_open_profile").bind(str(p["id"])),func(box,payload): _room_extras(ui,box,payload),side)
	var middle: VBoxContainer=cols[1]
	if with_sidebar:
		middle.name="MatchroomSidebar"
		middle.add_theme_constant_override("separation",5)
	Matchroom.map_panel(ui,middle,str(lobby.get("map","MIRAGE")),lobby.get("map_votes",{}))
	Matchroom.label(middle,"EU CENTRAL  ·  ELO %+d / %+d"%[int(lobby.get("gain",0)),int(lobby.get("loss",0))],12,Matchroom.MUTED)
	if not live:
		Matchroom.action(middle,"СМОТРЕТЬ РАУНДЫ",Callable(ui,"_select_page_section").bind("EVENTS"))
		Matchroom.action(middle,"В МАТЧМЕЙКИНГ",Callable(ui,"_close_room"),true)
		Matchroom.action(middle,"ЖАЛОБА НА ИГРОКА",Callable(ui,"_select_page_section").bind("SOCIAL"))
	elif not ui.role_selecting:
		Matchroom.action(middle,"ТАБЛИЦА МАТЧА",Callable(ui,"_select_page_section").bind("BOARD"),true)
		Matchroom.label(middle,"Матч завершится автоматически.",12,Matchroom.MUTED)
	# Player actions remain available through pages inside their own panel.
	var contacts_frame:=Matchroom.column(middle)
	contacts_frame.hide()
	ui._add_match_friend_notice(contacts_frame)
	var contacts:=UISizes.bounded_list(contacts_frame,136,"MatchroomContacts")
	var toggle := Matchroom.action(middle,"ДЕЙСТВИЯ С ИГРОКАМИ",func(): contacts_frame.visible=not contacts_frame.visible)
	toggle.name="MatchroomPlayerActions"
	middle.move_child(toggle,contacts_frame.get_index())
	for p in lobby.get("ours",[])+lobby.get("theirs",[]):
		if str(p.get("id",""))=="you": continue
		var contact: Button=ui._nickname_button(str(p.get("id","")),str(p.get("name","")),12,Color("#e8edf4"))
		contacts.add_child(contact)
		ClubBadge.attach_recorded(ui,contact,p,lobby)
		ui._add_match_friend_action(contacts,str(p.get("id","")))
	var frozen_party: Dictionary=parties.get("you",{})
	if int(frozen_party.get("number",0))>0:
		var party := Matchroom.panel(middle)
		Matchroom.label(party,Matchroom.MatchParties.short_label(frozen_party,ui.ui_language=="ru"),13)
		for person in party_board:
			var id:=str(person["id"])
			if id!="you" and int(parties.get(id,{}).get("number",-1))==int(frozen_party["number"]):
				var member: Button=ui._nickname_button(id,str(person["name"]),12,Matchroom.MUTED)
				party.add_child(member)
				ClubBadge.attach_recorded(ui,member,person,lobby)
	return middle

# Dedicated platform chrome. The career shell remains alive but hidden.
static func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

static func chrome(ui, sidebar: ScrollContainer, top: HBoxContainer) -> void:
	var c: Dictionary = ui.career
	var busy: bool = ui.match_busy or ui.activity_busy or ui.planner_running
	var logged_in: bool = Accounts.signed_in(c) and not ui.faceit_login_required
	var account_text := Accounts.nickname(c) if logged_in else "ВОЙТИ"
	var account_icon := Art.account_avatar(c,"you")
	# Preserve existing controls, focus and search input when a data refresh
	# leaves the surrounding FACEIT navigation unchanged.
	var signature: Array = [ui.active_page,ui.faceit_tab,ui.ui_language,busy,logged_in,ui.room_open,ui.ladder_search if ui.active_page=="LADDER" else "",account_text,account_icon,int(c.get("elo",650)) if logged_in else 0,sidebar.get_instance_id()]
	if top.get_meta("nr_chrome_signature",[])==signature and sidebar.get_child_count()==(1 if logged_in else 0) and top.get_child_count()==(3 if logged_in else 2):
		return
	_clear(sidebar)
	_clear(top)
	top.set_meta("nr_chrome_signature",signature)
	if not logged_in:
		# These controls live outside stabilize_layout(page_container).
		# Explicit widths prevent zero-width buttons and one-letter wrapping.
		var brand:=line(ui,top,"FACEIT  /  CS2",19,ORANGE,true)
		SiteArt.heading(brand,ORANGE)
		brand.autowrap_mode=TextServer.AUTOWRAP_OFF
		brand.custom_minimum_size.x=135
		brand.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		brand.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var back:=orange_button(ui,"← В КАРЬЕРУ",Callable(ui,"_exit_faceit_workspace"),false)
		back.name="ExitFaceit"
		back.disabled=busy
		back.custom_minimum_size.x=155
		back.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		back.clip_text=false
		top.add_child(back)
		return
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,8)
	sidebar.add_child(margin)
	var nav := VBoxContainer.new()
	nav.add_theme_constant_override("separation",5)
	margin.add_child(nav)
	var wordmark := line(ui,nav,"FACEIT",36,WHITE,true)
	SiteArt.heading(wordmark,ORANGE)
	wordmark.add_theme_font_override("font",SiteArt.DISPLAY)
	line(ui,nav,"CS2  ·  EU CENTRAL",11,MUTED,true)
	
	var items := [
		["PLAY","Играть",Callable(ui,"_faceit_open_play")],
		["PROFILE","Профиль",Callable(ui,"_faceit_profile")],
		["LADDER","Рейтинг",Callable(ui,"_show_page").bind("LADDER")],
		["FACEIT_MONTHLY","Ладдер месяца",Callable(ui,"_show_page").bind("FACEIT_MONTHLY")],
		["STATS","Статистика",Callable(ui,"_show_page").bind("STATS")],
		["MATCHES","История матчей",Callable(ui,"_set_faceit_tab").bind("MATCHES")],
		["SOCIAL","Друзья",Callable(ui,"_show_page").bind("SOCIAL")],
		["LFG","Поиск пати",Callable(ui,"_open_faceit_social").bind("LFG")],
		["LIVE","LIVE · Матчи",Callable(ui,"_open_live_list")],
		["FACEIT_SEASON","Сезон",Callable(ui,"_show_page").bind("FACEIT_SEASON")],
		["REPORTS","Жалобы",Callable(ui,"_set_faceit_tab").bind("REPORTS")]
	]
	for item in items:
		var key := str(item[0])
		if key in ["LADDER","SOCIAL","FACEIT_SEASON"]:
			nav.add_child(HSeparator.new())
		var selected: bool = ui.active_page==key or (ui.active_page=="FACEIT" and ui.faceit_tab==key)
		var button := orange_button(ui,str(item[1]),item[2],false)
		button.name = "FaceitNav" + key
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 41
		button.clip_text = true
		button.icon = Art.nav_icon("FACEIT" if key in ["HOME","PLAY"] else ("PROFILE" if key in ["ACCOUNTS","AVATARS"] else ("SOCIAL" if key in ["REPORTS","LFG"] else "CALENDAR" if key=="MATCHES" else key)),false)
		button.add_theme_color_override("icon_normal_color",ORANGE if selected else WHITE)
		button.add_theme_constant_override("icon_max_width",18)
		button.add_theme_constant_override("h_separation",10)
		if selected: button.add_theme_font_override("font",UISizes.TextReadability.BOLD)
		var nav_style := _native_surface(Color("#38251f") if selected else Color.TRANSPARENT,Color.TRANSPARENT)
		nav_style.set_border_width_all(0)
		nav_style.content_margin_left=8
		if selected:
			nav_style.border_width_left=4
			nav_style.border_color=ORANGE
		button.add_theme_stylebox_override("normal",nav_style)
		var highlighted := nav_style.duplicate() as StyleBoxFlat
		highlighted.bg_color=Color("#492c1f") if selected else Color("#242831")
		button.add_theme_stylebox_override("hover",highlighted)
		button.add_theme_color_override("font_color",Color("#ff9a61") if selected else Color("#dae0ea"))
		button.disabled = busy or (not logged_in and key!="PLAY")
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		SharedSkin.set_button_hint(button,ui._t("Finish the current activity first.") if busy else ui._t("Sign in to FACEIT first."))
		nav.add_child(button)
	var exit_button := orange_button(ui,"← В КАРЬЕРУ",Callable(ui,"_exit_faceit_workspace"),false)
	exit_button.name = "ExitFaceit"
	exit_button.disabled = busy
	SharedSkin.set_button_hint(exit_button,ui._t("Finish the current activity first."))
	nav.add_child(exit_button)
	
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav.add_child(spacer)
	nav.add_child(GameBrand.view(Vector2(0,54),false,"FaceitCareerBrand"))

	var search := LineEdit.new()
	search.name = "FaceitSearch"
	search.clear_button_enabled=true
	search.placeholder_text = "Поиск в FACEIT · Enter"
	if ui.active_page == "LADDER":
		search.text = ui.ladder_search
	search.custom_minimum_size.x = 180
	search.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.editable = not busy and logged_in
	search.text_submitted.connect(_submit_search.bind(ui,search))
	top.add_child(search)
	var account := orange_button(ui,account_text,Callable(ui,"_set_faceit_tab").bind("ACCOUNTS"),false)
	account.name = "FaceitTopAccount"
	account.icon = account_icon
	account.add_theme_constant_override("icon_max_width",26)
	account.custom_minimum_size.x = 130
	account.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	account.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	account.disabled = busy or ui.room_open
	top.add_child(account)
	UISizes.TextReadability.fit_caption(account)
	if logged_in:
		var elo_label := line(ui,top,"%d ELO" % int(c["elo"]),13,ORANGE,true)
		elo_label.name = "FaceitTopElo"
		elo_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		elo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		elo_label.custom_minimum_size.x = 76

static func _submit_search(_value: String, ui, entry: LineEdit) -> void:
	ui._faceit_search_player(entry)

static func _flow(parent: Control) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation",9)
	flow.add_theme_constant_override("v_separation",9)
	parent.add_child(flow)
	return flow

static func _column(parent: Control, minimum: float, ratio: float = 1.0) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = minimum
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = ratio
	column.add_theme_constant_override("separation",9)
	parent.add_child(column)
	return column

static func _metric_row(ui, parent: Control, profile: Dictionary, stats: Dictionary) -> void:
	var row := _flow(parent)
	var rated := int(stats["count"])>0
	for item in [["Rating","%.2f" % float(stats["rating"]) if float(stats["rating"])>=0 else "—"],["K/D","%.2f" % float(stats["kd"]) if rated else "—"],["ADR","%.1f" % float(stats["adr"]) if float(stats["adr"])>=0 else "—"],["HS%","%.0f%%" % float(stats["hs"]) if rated else "—"],["Победы, %","%.0f%%" % float(stats["winrate"]) if rated else "—"]]:
		var frame := PanelContainer.new()
		frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		frame.custom_minimum_size.x=54
		var skin: StyleBoxFlat=ui._make_style(Color("#16273b"),Color("#34506d"),7)
		skin.border_width_top=2
		frame.add_theme_stylebox_override("panel",skin)
		row.add_child(frame)
		var tile := _column(frame,48)
		tile.add_theme_constant_override("separation",2)
		var caption := line(ui,tile,str(item[0]),10,MUTED)
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var number := line(ui,tile,str(item[1]),19,ORANGE if str(item[0])=="Rating" else WHITE,true)
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

static func _trend(ui, parent: Control, profile: Dictionary) -> void:
	var samples: Array = []
	var entries: Array = profile.get("history",[])
	for item in entries.slice(maxi(0,entries.size()-20)):
		if item is Dictionary and (item.get("rating") is float or item.get("rating") is int) and float(item["rating"])>=0:
			samples.append(float(item["rating"]))
	var chart := Charts.new()
	chart.configure("TREND",samples,PackedStringArray(["НЕТ ДАННЫХ МАТЧЕЙ","ПОСЛЕДНИЕ 20 МАТЧЕЙ"]))
	parent.add_child(chart)

static func _results(ui, parent: Control, profile: Dictionary) -> void:
	var results := HBoxContainer.new()
	parent.add_child(results)
	var history: Array = profile.get("history",[])
	if history.is_empty():
		line(ui,results,"Матчей пока нет",12,MUTED)
	for item in history.slice(maxi(0,history.size()-5)):
		var won := bool(item.get("won",false))
		var chip := PanelContainer.new()
		chip.custom_minimum_size = Vector2(28,27)
		chip.add_theme_stylebox_override("panel",ui._make_style(Color("#173623") if won else Color("#401c20"),Color("#24482d") if won else Color("#642b31"),4))
		results.add_child(chip)
		var text := line(ui,chip,"W" if won else "L",13,Color("#61d66c") if won else Color("#f27479"),true)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

static func _friends(ui, parent: Control) -> void:
	var c: Dictionary = ui.career
	var social := Rules.social(c)
	var card := panel(ui,parent,"ДРУЗЬЯ"+" · "+str(social["friends"].size()))
	var count := 0
	var live := World.live_ids(c)
	for id in social["friends"]:
		if count>=5:
			break
		var player := World.profile(c,str(id))
		if player.is_empty():
			continue
		var row := HBoxContainer.new()
		card.add_child(row)
		row.add_child(Art.view(Art.account_avatar(c,str(id)),Vector2(UISizes.LIST_AVATAR,UISizes.LIST_AVATAR)))
		var info := _column(row,85)
		var show_person: bool=load("res://scripts/link_faceit_connections.gd").person_fields_visible(c,player)
		var caption := AgeUI.append_caption(str(player["name"]),player,int(c.get("day",1)),ui.ui_language) if show_person else str(player["name"])
		var friend_name := line(ui,info,caption,13,WHITE,true)
		ClubBadge.attach_current(ui,friend_name,str(id))
		if show_person: friend_name.tooltip_text=AgeUI.hint(player,int(c.get("day",1)),ui.ui_language)
		var status := Rules.public_presence(c,str(id),Rules.presence(c,str(id),ui.party_ids,live))
		var detail := Rules.public_presence_detail(c,str(id),status)
		var tint := Color("#61d66c") if status in ["ONLINE","PARTY","QUEUED FOR FACEIT"] else (Color("#ffb35a") if status in ["IN TOURNAMENT","PREPARING FOR TOURNAMENT","TEAM MATCH DAY","IN MATCH","TEAM PRACTICE","STREAMING"] else MUTED)
		line(ui,info,ui._t(status)+(" · "+detail if not detail.is_empty() else ""),11,tint)
		var action := orange_button(ui,"›",Callable(ui,"_open_profile").bind(str(id)),false)
		action.disabled = ui.match_busy or ui.activity_busy
		row.add_child(action)
		count += 1
	if count==0:
		line(ui,card,"Найди игроков в рейтинге или после матча.",12,MUTED)
	var all_friends := orange_button(ui,"ВСЕ ДРУЗЬЯ",Callable(ui,"_show_page").bind("SOCIAL"),false)
	all_friends.disabled = ui.match_busy or ui.activity_busy
	card.add_child(all_friends)
	var pending_in := 0
	var pending_out := 0
	for request in social["friend_requests"].values():
		pending_in += int(request.get("status","")=="INCOMING")
		pending_out += int(request.get("status","")=="PENDING")
	for item in [["INCOMING",pending_in,"INCOMING REQUESTS"],["OUTGOING",pending_out,"OUTGOING REQUESTS"]]:
		var request_button := orange_button(ui,ui._t(str(item[2]))+" · "+str(item[1]),Callable(ui,"_set_social_tab").bind(str(item[0])),false)
		request_button.disabled = ui.match_busy or ui.activity_busy
		card.add_child(request_button)

const MatchDetails = preload("res://scripts/profile_match_details_ui.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")

static func _history_list(ui, parent: Control, profile: Dictionary, hud: bool=false, trend_chart=null, resolved: Dictionary={}) -> void:
	var card := panel(ui,parent,"ПОСЛЕДНИЕ МАТЧИ")
	if hud:
		card.name="ProfileHudMatches"
		ProfileHUD.shell(ui,card)
		var heading:=HBoxContainer.new()
		heading.add_theme_constant_override("separation",8)
		card.add_child(heading)
		ProfileHUD.label(ui,heading,"КАРТА / ВРЕМЯ",11,ProfileHUD.MUTED,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var score_head:=ProfileHUD.label(ui,heading,"СЧЁТ",11,ProfileHUD.MUTED)
		score_head.custom_minimum_size.x=64
		score_head.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var kd_head := ProfileHUD.label(ui,heading,"K/D",11,ProfileHUD.MUTED)
		kd_head.custom_minimum_size.x=60
		kd_head.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var rt_head := ProfileHUD.label(ui,heading,"RTG",11,ProfileHUD.MUTED)
		rt_head.custom_minimum_size.x=48
		rt_head.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if str(profile["id"])=="you":
			var elo_head:=ProfileHUD.label(ui,heading,"Δ ELO",11,ProfileHUD.MUTED)
			elo_head.custom_minimum_size.x=82
			elo_head.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		ProfileHUD.label(ui,heading," ",11,ProfileHUD.MUTED).custom_minimum_size.x=20
	var history: Array = profile.get("history",[])
	if history.is_empty():
		line(ui,card,"Сыграй матч, чтобы увидеть результаты.",12,MUTED)
	for i in range(history.size()-1,maxi(-1,history.size()-6),-1):
		if not history[i] is Dictionary: continue
		var item: Dictionary=history[i]
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",8)
		# This preview normalizes two display fields. Do not write through to
		# the chart and full history, which retain the original archive record.
		var detail: Dictionary=resolved[i].duplicate() if resolved.has(i) else MatchDetails.history_entry(ui,profile,i)
		var won:=bool(item.get("won",false))
		var result_known: bool=item.get("won") is bool
		var tint:=ProfileHUD.GREEN if result_known and won else ProfileHUD.RED if result_known else ProfileHUD.MUTED
		var map_name:=str(detail.get("map",""))
		var score:=str(detail.get("score",""))
		var delta: String="%+d"%int(detail["delta"]) if detail.has("delta") else "—"
		var media:=VBoxContainer.new()
		media.add_theme_constant_override("separation",3)
		media.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		media.custom_minimum_size.x=108 if hud else 100
		row.add_child(media)
		var picture:=TextureRect.new()
		picture.texture=Art.map_art(map_name) if map_name in Art.MAPS else null
		picture.custom_minimum_size=Vector2(108,28) if hud else Vector2(100,26)
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		media.add_child(picture)
		var result_chip:=PanelContainer.new()
		var badge_skin:=ProfileFinish.style(Color("#1a252b").lerp(tint,0.10),Color("#39434e").lerp(tint,0.38),4)
		badge_skin.set_content_margin_all(2)
		result_chip.add_theme_stylebox_override("panel",badge_skin)
		media.add_child(result_chip)
		var outcome:=line(ui,result_chip,("ПОБЕДА" if won else "ПОРАЖЕНИЕ") if result_known else "—",10,tint,true)
		outcome.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		outcome.autowrap_mode=TextServer.AUTOWRAP_OFF
		outcome.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var map_info:=VBoxContainer.new()
		map_info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		map_info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		map_info.add_theme_constant_override("separation",2)
		row.add_child(map_info)
		var title_row:=HBoxContainer.new()
		title_row.add_theme_constant_override("separation",6)
		map_info.add_child(title_row)
		var map_label:=line(ui,title_row,map_name.to_upper() if not map_name.is_empty() else "Матч",13,ProfileHUD.WHITE,true)
		map_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		map_label.autowrap_mode=TextServer.AUTOWRAP_OFF
		map_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var score_label:=line(ui,row if hud else title_row,score if not score.is_empty() else "—",18 if hud else 15,ProfileHUD.WHITE,true)
		score_label.autowrap_mode=TextServer.AUTOWRAP_OFF
		score_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		if hud:
			score_label.custom_minimum_size.x=64
			score_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			score_label.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var timing:=ProfileFinish.match_time(map_info,detail,ui.ui_language=="ru",hud)
		timing.name="ProfileRecentMatchTime%d"%i
		var kd_label := line(ui,row,"%d/%d" % [int(item["kills"]),int(item["deaths"])] if item.has_all(["kills","deaths"]) else "—",13,ProfileHUD.WHITE)
		var rating:=ProfileHUD.Insights.rating_of(item)
		var rt_label:=line(ui,row,"%.2f"%rating if rating>=0.0 else "—",18 if hud else 15,ProfileHUD.GREEN if rating>=1.0 else ProfileHUD.RED if rating>=0.0 else MUTED,true)
		if hud:
			kd_label.custom_minimum_size.x=60
			kd_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			rt_label.custom_minimum_size.x=48
			rt_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			for l in [kd_label,rt_label]:
				l.autowrap_mode=TextServer.AUTOWRAP_OFF
				l.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		if str(profile["id"])=="you":
			var change := line(ui,row,delta+" ELO" if delta!="—" else delta,13,Color("#79cf98") if delta.begins_with("+") else Color("#eb7878") if delta.begins_with("-") else MUTED,true)
			change.custom_minimum_size.x=64
			change.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			if hud:
				change.custom_minimum_size.x=82
				change.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				change.size_flags_vertical=Control.SIZE_SHRINK_CENTER
				change.autowrap_mode=TextServer.AUTOWRAP_OFF
		detail["map"] = map_name
		detail["score"] = score
		MatchDetails.wrap(ui,card,row,profile,detail,i,70.0 if hud else 64.0,hud)
		if hud:
			var hit:=card.get_child(card.get_child_count()-1) as Button
			ProfileHUD.button(ui,hit)
			var match_style:=hit.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
			match_style.bg_color=Color("#1b232a").lerp(tint,0.045)
			match_style.border_color=Color("#39434e").lerp(tint,0.43)
			match_style.set_corner_radius_all(3)
			match_style.set_border_width_all(0)
			match_style.border_width_left=3
			var selected_style:=match_style.duplicate() as StyleBoxFlat
			selected_style.bg_color=Color("#203641")
			selected_style.border_color=ProfileHUD.CYAN
			var hover_style:=selected_style.duplicate() as StyleBoxFlat
			hover_style.bg_color=Color("#29434e")
			var pressed_style:=hover_style.duplicate() as StyleBoxFlat
			pressed_style.bg_color=Color("#314c58")
			hit.add_theme_stylebox_override("normal",match_style)
			hit.add_theme_stylebox_override("hover",hover_style)
			hit.add_theme_stylebox_override("pressed",pressed_style)
			if trend_chart!=null:
				var chart_index:=i-maxi(0,history.size()-20)
				hit.mouse_entered.connect(trend_chart.preview_match.bind(chart_index))
				hit.mouse_exited.connect(trend_chart.preview_match.bind(-1))
				var select_row:=func(index: int):
					hit.add_theme_stylebox_override("normal",selected_style if index==chart_index else match_style)
				trend_chart.match_highlighted.connect(select_row)
				select_row.call(trend_chart.highlighted_index())
	if str(profile["id"])=="you" and (not ui.faceit_workspace or ui.faceit_tab!="MATCHES"):
		var route:=Callable(ui,"_set_faceit_tab").bind("MATCHES") if ui.faceit_workspace else Callable(ui,"_show_page").bind("STATS")
		var more := orange_button(ui,"ВСЕ МАТЧИ",route,false)
		more.disabled = ui.match_busy or ui.activity_busy
		card.add_child(more)

# FACEIT Play: the real platform's central party, skill strip and matchmaking
# controls. All actions keep the existing simulated game handlers.
# One matchmaking route, no nested copies of the platform navigation.
static func dashboard(ui) -> void:
	var c: Dictionary=ui.career
	var profile:=World.player_profile(c)
	var stats:=World.stats(profile)
	var rank:=World.account_rank(c,"you")
	var main:=VBoxContainer.new()
	main.name="FaceitPortalBanner"
	main.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation",6)
	ui.page_container.add_child(main)
	var available_width: float=ui.page_scroll.size.x-28.0 if is_instance_valid(ui.page_scroll) and ui.page_scroll.size.x>100.0 else ui.get_viewport_rect().size.x-180.0
	var wide := available_width>=1100.0
	var spacious := MatchmakingDesign.roomy(ui)
	var elo := int(c["elo"])
	var action_card := panel(ui,ui.fixed_page_bar)
	action_card.name = "FaceitQueueAction"
	MatchmakingDesign.lobby_surface(action_card,spacious)
	MatchmakingDesign.lobby_banner(action_card,Art.map_art(ui.selected_map))
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation",32 if spacious else 12)
	action_card.add_child(header_row)
	var intro := VBoxContainer.new()
	intro.alignment = BoxContainer.ALIGNMENT_CENTER
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(intro)
	var title := line(ui,intro,"Соревновательный матчмейкинг",40 if spacious else 23,WHITE,true)
	SiteArt.heading(title,ORANGE)
	title.name = "FaceitPlayTitle"
	line(ui,intro,"CS2     /     EU CENTRAL     /     5 × 5     /     РЕЙТИНГ",18 if spacious else 13,Color("#c7ced9"),true)
	var rating_row := HBoxContainer.new()
	rating_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rating_row.add_theme_constant_override("separation",12)
	header_row.add_child(rating_row)
	rating_row.add_child(LevelBadge.make(elo,true,72 if spacious else 46,rank))
	var rank_info := VBoxContainer.new()
	rank_info.custom_minimum_size.x = 225 if spacious else 170
	rank_info.alignment = BoxContainer.ALIGNMENT_CENTER
	rating_row.add_child(rank_info)
	line(ui,rank_info,"%d ELO"%elo,32 if spacious else 22,WHITE,true)
	line(ui,rank_info,"Уровень %d   ·   EU %s"%[LevelBadge.level(elo),"#%d"%rank if rank>0 else "—"],17 if spacious else 13,Color("#c7ced9"))
	var setup: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	setup.name="FaceitMatchSetup"
	setup.add_theme_constant_override("separation",20 if spacious else 8)
	main.add_child(setup)
	var maps_col:=_column(setup,600.0 if wide else 0.0,1.78)
	var queue_col:=_column(setup,400.0 if wide else 0.0,1.0)
	for col in [maps_col,queue_col]: col.add_theme_constant_override("separation",18 if spacious else 7)
	var party:=panel(ui,maps_col)
	party.name="FaceitPartyCard"
	MatchmakingDesign.lobby_surface(party,spacious)
	ui._build_faceit_party(party)
	var action_row:=VBoxContainer.new()
	action_row.custom_minimum_size.x = 422 if spacious else (290 if wide else 0)
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_theme_constant_override("separation",10)
	if wide: header_row.add_child(action_row)
	else: action_card.add_child(action_row)
	# Keep telemetry in the main workspace, not in the fixed action strip.
	# The fixed strip stays one row even during search.
	ui.queue_console=MatchmakingDesign.search_console(ui,maps_col,true)
	ui._build_map_cards(maps_col)
	var queue:=panel(ui,queue_col)
	queue.name="FaceitMatchSettings"
	SiteArt.heading(line(ui,queue,"Готовность к матчу",24 if spacious else 17,WHITE,true),ORANGE)
	MatchmakingDesign.lobby_surface(queue,spacious)
	ui._build_faceit_queue(queue)
	var status: Label=ui.match_status_label
	var search_button: Button=ui.find_match_button
	status.reparent(action_row,false)
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	search_button.reparent(action_row,false)
	action_row.move_child(search_button,0)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size",16 if spacious else 13)
	search_button.custom_minimum_size=Vector2(0,66 if spacious else 44)
	search_button.add_theme_font_size_override("font_size",24 if spacious else 19)
	if not ui.match_busy:
		for state in ["font_color","font_hover_color","font_pressed_color"]:
			search_button.add_theme_color_override(state,Color("#17100a"))
	search_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var market:=panel(ui,queue_col)
	market.name="FaceitQueueMarket"
	var market_heading := HBoxContainer.new()
	market.add_child(market_heading)
	var caption := line(ui,market_heading,"Очередь",24 if spacious else 17,WHITE,true)
	SiteArt.heading(caption,ORANGE)
	caption.autowrap_mode=TextServer.AUTOWRAP_OFF
	var live := line(ui,market_heading,"   ●  LIVE",15 if spacious else 12,Color("#61dfad"),true)
	live.autowrap_mode = TextServer.AUTOWRAP_OFF
	live.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	MatchmakingDesign.lobby_surface(market,spacious)
	ui._build_faceit_activity(market)
	var count: Label=ui.queue_count_label
	count.reparent(market,false)
	count.add_theme_font_size_override("font_size",17 if spacious else 13)
	count.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	# Search details already have their own console; keep the market's
	# overall online snapshot without repeating the same queue summary.
	count.visible=not ui.match_busy
	var recap:=panel(ui,queue_col)
	recap.name="FaceitSkillStrip"
	MatchmakingDesign.lobby_surface(recap,spacious)
	var recap_row:=HBoxContainer.new()
	recap_row.add_theme_constant_override("separation",16 if spacious else 7)
	recap.add_child(recap_row)
	var form:=VBoxContainer.new()
	form.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	recap_row.add_child(form)
	line(ui,form,"Форма за 5 игр",17 if spacious else 13,MUTED,true)
	_results(ui,form,profile)
	var rate:=VBoxContainer.new()
	rate.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	recap_row.add_child(rate)
	line(ui,rate,"Рейтинг за 20 игр" if spacious else "Рейтинг · 20",17 if spacious else 13,MUTED,true)
	var rtg:=float(stats.get("rating",-1.0))
	line(ui,rate,("%.2f"%rtg).replace(".",",") if rtg>=0.0 else "—",30 if spacious else 22,WHITE,true)
	var season:=Rules.sync_season(c)
	var season_info:=VBoxContainer.new()
	season_info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	recap_row.add_child(season_info)
	line(ui,season_info,"Сезон %d"%int(season["number"]),17 if spacious else 13,MUTED,true)
	var change:=elo-int(season["own_start"])
	line(ui,season_info,"%+d ELO"%change,22,Color("#91e6ad") if change>0 else Color("#f39aa5") if change<0 else WHITE,true)
	line(ui,season_info,"Осталось %d дн."%Rules.season_days_left(c),15 if spacious else 12,MUTED)
	var last: Dictionary=c.get("last_match",{})
	if not last.get("lobby",{}).is_empty():
		var recent_match:=orange_button(ui,"ПОСЛЕДНИЙ МАТЧ"+"  ·  %d:%d"%[int(last.get("our_score",0)),int(last.get("enemy_score",0))],Callable(ui,"_open_previous_room"),false)
		recent_match.disabled=ui.match_busy or ui.activity_busy
		recent_match.custom_minimum_size.y=52 if spacious else 34
		recent_match.add_theme_font_size_override("font_size",18 if spacious else 14)
		recent_match.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		recap.add_child(recent_match)

static func match_history(ui) -> void:
	var root:=VBoxContainer.new()
	root.name="FaceitArchiveHeader"
	root.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation",3)
	ui.page_container.add_child(root)
	var ru: bool=ui.ui_language=="ru"
	line(ui,root,"FACEIT  /  CS2",11,ORANGE,true)
	line(ui,root,"История матчей" if ru else "Match history",30,WHITE,true)
	line(ui,root,"Архив результатов и личной статистики" if ru else "Match results and personal performance",13,MUTED)
	var archive_ui=load("res://scripts/stats_ui.gd")
	if archive_ui.build_match_archive(ui,ui.page_container,"FACEIT")==0:
		# Older saves can have recent personal records without a detailed archive.
		var profile:=World.player_profile(ui.career)
		if not profile.get("history",[]).is_empty(): _history_list(ui,ui.page_container,profile,true)

static func profile_metrics(ui, parent: Control, profile: Dictionary, stats: Dictionary, rank: int) -> void:
	var card := panel(ui,parent,"СЕЙЧАС ИГРАЕТ В")
	card.name = "ProfileIdentity"
	var row := HBoxContainer.new()
	card.add_child(row)
	row.add_child(Art.view(Art.map_art("MIRAGE"),Vector2(88,64)))
	var text := _column(row,130)
	line(ui,text,"CS2 5V5",19,WHITE,true)
	line(ui,text,"%d ELO · LVL %d · EU %s" % [int(profile["elo"]),LevelBadge.level(int(profile["elo"])),"#%d" % rank if rank>0 else "—"],16,ORANGE,true)
	line(ui,text,"Матчи"+": "+str(profile["matches"]),12,MUTED)
	_metric_row(ui,card,profile,stats)
	_results(ui,card,profile)
	var status := panel(ui,parent,"СТАТУС АККАУНТА")
	if Moderation.banned(ui.career,str(profile["id"])):
		line(ui,status,"МАТЧМЕЙКИНГ ЗАБЛОКИРОВАН",14,Color("#f27479"),true)
		# Person-wide enforcement is real, but the expiry is not evidence that
		# this particular public account received the original sanction.
		if str(profile["id"])=="you":
			line(ui,status,"До дня"+": "+str(Moderation.ban_until(ui.career,str(profile["id"]))),12,MUTED)
	else:
		line(ui,status,"Нет активной блокировки",13,Color("#61d66c"),true)
	_history_list(ui,parent,profile)

static func profile_sidebar(ui, parent: Control) -> void:
	var c: Dictionary = ui.career
	var s := Accounts.state(c)
	var card := panel(ui,parent,"МОИ АККАУНТЫ"+" · %d/%d" % [s["own"].size(),Accounts.LIMIT])
	for key in s["own"]:
		var id := str(key)
		var row := HBoxContainer.new()
		card.add_child(row)
		row.add_child(Art.view(Art.account_avatar(c,"you",id),Vector2(35,35)))
		var info := _column(row,90)
		line(ui,info,str(s["own"][key]["name"]),13,ORANGE if key==s["active"] else WHITE,true)
		line(ui,info,"%d ELO" % int(Accounts.value(c,id,"elo",650)),11,MUTED)
	var manage := orange_button(ui,"УПРАВЛЕНИЕ АККАУНТАМИ",Callable(ui,"_set_faceit_tab").bind("ACCOUNTS"),false)
	manage.disabled = ui.match_busy or ui.activity_busy or ui.room_open
	card.add_child(manage)
	_friends(ui,parent)
	var avatar_card := panel(ui,parent,"НАСТРОЙКА АВАТАРКИ")
	var grid := _flow(avatar_card)
	var key := "you:"+str(c.get("player_name","ROOKIE"))+":"+Accounts.active_id(c)
	for i in range(6):
		var button := orange_button(ui,"",Callable(ui,"_faceit_set_avatar").bind(i),Accounts.avatar_choice(c)==i)
		button.icon = Art.avatar(key,i)
		button.expand_icon = true
		button.custom_minimum_size = Vector2(48,48)
		button.add_theme_constant_override("icon_max_width",40)
		button.disabled = ui.match_busy or ui.activity_busy or ui.room_open
		grid.add_child(button)
	var picker := orange_button(ui,"ВСЕ АВАТАРКИ",Callable(ui,"_set_faceit_tab").bind("AVATARS"))
	picker.disabled = ui.match_busy or ui.activity_busy or ui.room_open
	avatar_card.add_child(picker)

static var _platform_theme: Theme
static func _native_surface(fill: Color,edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.set_meta("lobby_surface",true)
	style.bg_color=fill
	style.border_color=edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style

static func platform_theme() -> Theme:
	if is_instance_valid(_platform_theme):
		return _platform_theme
	var skin := Theme.new()
	skin.default_font_size = UISizes.FONT_BODY
	for type in ["Button","LineEdit","OptionButton","CheckButton","Label","TextEdit","ItemList"]:
		skin.set_color("font_color",type,WHITE)
		skin.set_color("font_hover_color",type,ORANGE)
		skin.set_color("font_pressed_color",type,ORANGE)
		skin.set_color("font_disabled_color",type,MUTED)
	for type in ["Button","LineEdit","OptionButton","TextEdit","ItemList","PopupMenu"]:
		for state in ["normal","hover","pressed","focus","panel","read_only"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Palette.FACEIT_PANEL if state!="hover" else Palette.FACEIT_RAISED
			style.border_color = ORANGE if state in ["focus","pressed"] else Palette.FACEIT_LINE
			style.set_border_width_all(1)
			style.set_corner_radius_all(6)
			style.content_margin_left = 7
			style.content_margin_right = 7
			style.content_margin_top = 6
			style.content_margin_bottom = 6
			skin.set_stylebox(state,type,style)
	SharedSkin.apply_control_skin(skin, BG, Palette.FACEIT_RAISED, Palette.FACEIT_LINE, ORANGE, WHITE, MUTED)
	Palette.finish_faceit_theme(skin)
	# Exact graphite base after shared helpers have applied their career tint.
	skin.set_stylebox("panel","PanelContainer",_native_surface(Palette.FACEIT_PANEL,Palette.FACEIT_LINE))
	skin.set_stylebox("panel","Panel",_native_surface(Palette.FACEIT_PANEL,Palette.FACEIT_LINE))
	skin.set_stylebox("panel","TabContainer",_native_surface(BG,Palette.FACEIT_LINE))
	_platform_theme = skin
	return skin

# Art crops from the approved design mockups. All labels, stats and actions are native controls.
static func _mockup_art(path: String, minimum: Vector2) -> TextureRect:
	var texture: Texture2D = null
	if ResourceLoader.exists(path):
		texture = ResourceLoader.load(path) as Texture2D
	if texture == null:
		texture = Art.faceit_banner()
	var picture := Art.view(texture,minimum)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return picture
