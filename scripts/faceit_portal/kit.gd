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
	button.begin_bulk_theme_override()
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
	button.end_bulk_theme_override()
	SharedSkin.SurfaceDetails.action(button,ORANGE)
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND

static func orange_button(ui, title: String, action: Callable, selected: bool = true) -> Button:
	var button: Button = ui._button(title,action,false)
	# The shared button builder already applied the idle FACEIT skin.
	if selected or not ui.faceit_workspace: decorate_button(ui,button,selected)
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
	skin.bg_color = Color("#1a1b1f") if featured else Color("#16171b")
	skin.border_color = Color("#303137")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(9)
	if padding==0 and not parent is BoxContainer:
		skin.shadow_color=Color("#00000050")
		skin.shadow_offset=Vector2(0,12)
		skin.shadow_size=34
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
	var kind := MatchmakingDesign.Treatment.BACKDROP if hero else MatchmakingDesign.Treatment.ACCOUNT
	MatchmakingDesign.artwork(image,kind,0.0 if hero else 9.0)

static func _picker_rating(ui, parent: Control, elo: int, large: bool) -> void:
	var level := LevelBadge.level(elo)
	var row := _picker_box(parent,18,true)
	row.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(LevelBadge.make(elo,true,70 if large else 54))
	var text := _picker_box(row,9)
	var heading := _picker_box(text,6,true)
	line(ui,heading,"%d ELO" % elo,31 if large else 24,WHITE,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var limits: Array = Rules.LEVEL_MAX + LevelBadge.EXTENDED_MAX
	if level > limits.size():
		line(ui,text,"Уровень %d · Максимальный" % level,17,MUTED)
		return
	var target := int(limits[level-1])+1
	var start := int(limits[level-2])+1 if level > 1 else 0
	var next := line(ui,heading,"Ещё %d ELO до ур. %d" % [target-elo,level+1],17 if large else 14,MUTED)
	next.autowrap_mode=TextServer.AUTOWRAP_OFF
	next.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var bar := ProgressBar.new()
	bar.name = "FaceitLevelProgress"
	bar.min_value = start
	bar.max_value = target
	bar.value = elo
	bar.show_percentage = false
	bar.custom_minimum_size.y = 7
	for part in ["background","fill"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#373a43") if part=="background" else Color("#ff621c")
		style.set_corner_radius_all(3)
		bar.add_theme_stylebox_override(part,style)
	text.add_child(bar)

static func _picker_recent(ui, entry: Control, key: String) -> void:
	# Active and parked accounts use different storage. Always resolve the slot,
	# including purchased accounts and temporary loans.
	var raw: Variant = Accounts.value(ui.career,key,"faceit_history",[])
	var history: Array = raw if raw is Array else []
	var stats := RecentStats.stats({"history":history})
	var count := int(stats.count)
	var box := _picker_box(entry,18)
	box.name = "FaceitRecent_" + key
	box.add_child(HSeparator.new())
	var heading := _picker_box(box,8,true)
	var caption := line(ui,heading,"Последние 20 матчей",20,Color("#d7dbe3"),true)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sample := line(ui,heading,"%d / 20" % count,17,MUTED)
	if count==20:
		var wins := roundi(float(stats.winrate)*count/100.0)
		line(ui,heading,"Победы",16,MUTED).autowrap_mode=TextServer.AUTOWRAP_OFF
		line(ui,heading,str(wins),17,Color("#61d9aa"),true).autowrap_mode=TextServer.AUTOWRAP_OFF
		line(ui,heading,"   Поражения",16,MUTED).autowrap_mode=TextServer.AUTOWRAP_OFF
		line(ui,heading,str(20-wins),17,Color("#ef8290"),true).autowrap_mode=TextServer.AUTOWRAP_OFF
		sample.visible=false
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
				mark.color = Color("#54d6a1") if row.won else Color("#d96675")
				mark.mouse_filter = Control.MOUSE_FILTER_STOP
				mark.tooltip_text = "Матч %d · %s" % [i+1,"Победа" if row.won else "Поражение"]
		strip.add_child(mark)
	var values := [
		["ADR","%.1f" % stats.adr if stats.adr>=0 else "—","Средний урон за раунд"],
		["K/D","%.2f" % stats.kd if stats.kd_available else "—","Убийства / смерти"],
		["Победы","%.0f%%" % stats.winrate,"Доля выигранных матчей"],
		["HS%","%.0f%%" % stats.hs if stats.kills>0 else "—","Доля убийств в голову"],
		["Уб./матч","%.1f" % stats.avg_kills,"Среднее число убийств за матч"],
		["Рейтинг","%.2f" % stats.rating if stats.rating>=0 else "—","Средний рейтинг за матч"]]
	var order := [1,0,2,3,4,5]
	var columns := 6 if UISizes.workspace_size(ui).x>=1140 else 3
	for offset in range(0,6,columns):
		var row := _picker_box(box,6,true)
		for i in order.slice(offset,offset+columns):
			if i!=order[offset]:
				var divider := ColorRect.new()
				divider.color=Color("#34353a")
				divider.custom_minimum_size=Vector2(1,38)
				divider.size_flags_vertical=Control.SIZE_SHRINK_CENTER
				row.add_child(divider)
			var cell := _picker_box(row,5)
			var label := line(ui,cell,values[i][0],17,MUTED)
			var value := line(ui,cell,str(values[i][1]).replace(".",","),24,WHITE,true)
			value.add_theme_font_override("font",SiteArt.BOLD)
			value.name = "RecentValue%d" % i
			for item in [label,value]:
				item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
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

static func _picker_account(ui, parent: Control, state: Dictionary, key: String, large: bool, confirmed: bool, picker: AccountPicker) -> void:
	var c: Dictionary = ui.career
	var account: Dictionary = state.own[key]
	var active: bool = key == state.active and confirmed
	var locked := bool(account.get("locked",false)) or bool(account.get("darknet_contract",false))
	var uid := str(account.get("account_uid",""))
	var market: Variant = c.get("darknet_market")
	var listings: Variant = market.get("listings") if market is Dictionary else null
	var lot: Dictionary = listings[uid] if listings is Dictionary and listings.get(uid) is Dictionary else {}
	var selling: bool = not uid.is_empty() and lot.get("seller","") == "you"
	var frame := _picker_panel(parent,true,0)
	frame.name = "FaceitSlot_" + key
	frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var body := _picker_box(frame,0)
	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	banner.custom_minimum_size.y=209 if large else 140
	body.add_child(banner)
	_picker_art(banner,Art.map_art("MIRAGE"),false)
	var head_pad := MarginContainer.new()
	banner.add_child(head_pad)
	var margin := MarginContainer.new()
	margin.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_child(margin)
	for pad in [head_pad,margin]:
		for edge in ["left","right"]: pad.add_theme_constant_override("margin_"+edge,40 if large else 18)
	head_pad.add_theme_constant_override("margin_top",40 if large else 20)
	head_pad.add_theme_constant_override("margin_bottom",32 if large else 20)
	margin.add_theme_constant_override("margin_top",30)
	margin.add_theme_constant_override("margin_bottom",38)
	var entry := _picker_box(margin,40 if large else 18)
	entry.alignment=BoxContainer.ALIGNMENT_CENTER
	var head := _picker_box(head_pad,24,true)
	var size := 106 if large else 76
	head.add_child(Art.view(Art.account_avatar(c,"you",key),Vector2(size,size)))
	var identity := _picker_box(head,4)
	identity.alignment=BoxContainer.ALIGNMENT_CENTER
	var kind := "ВРЕМЕННЫЙ АККАУНТ" if locked else ("ОСНОВНОЙ АККАУНТ" if key=="main" else "ДОПОЛНИТЕЛЬНЫЙ")
	line(ui,identity,kind,15,Color("#ff864b"),true)
	var nick := line(ui,identity,str(account.name),46 if large else 28,WHITE,true)
	nick.add_theme_font_override("font",SiteArt.BOLD)
	nick.tooltip_text = str(account.name)
	nick.autowrap_mode=TextServer.AUTOWRAP_OFF
	nick.clip_text=true
	nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	nick.mouse_filter=Control.MOUSE_FILTER_PASS
	var menu := Button.new()
	menu.name = "FaceitOptions_" + key
	menu.text = "•••"
	menu.tooltip_text = "Управление аккаунтом"
	menu.custom_minimum_size = Vector2(48,42)
	menu.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	menu.toggle_mode = true
	decorate_button(ui,menu,false)
	menu.add_theme_stylebox_override("normal",_native_surface(Color("#121316bb"),Color("#ffffff25")))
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
	if active or locked or selling: line(ui,entry,status,17,Color("#74daad") if active else Color("#c1c5ce"),true)
	_picker_rating(ui,entry,int(Accounts.value(c,key,"elo",650)),large)
	var totals: Dictionary = Accounts.value(c,key,"stats_totals",{})
	var deaths := int(totals.get("deaths",0))
	var kd := ("%.2f" % (float(totals.get("kills",0))/deaths)).replace(".",",") if deaths>0 else "—"
	line(ui,identity,"Матчи   %d     ·     K/D   %s" % [int(Accounts.value(c,key,"matches",0)),kd],18,Color("#d1d1d6"))
	_picker_recent(ui,entry,key)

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
	var login := orange_button(ui,"Активен" if active else "ВОЙТИ   →",Callable(ui,"_faceit_sign_in_input").bind(key,pin),not active)
	login.name = "FaceitLogin_" + key
	MatchmakingDesign.cta(login,false)
	login.custom_minimum_size.y = 72
	login.add_theme_font_size_override("font_size",22)
	entry.add_child(login)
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
	var frame := _picker_panel(parent,true,40)
	frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	frame.name = "FaceitRegistrationPanel"
	var box := _picker_box(frame,22)
	box.alignment=BoxContainer.ALIGNMENT_CENTER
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
	var style := _native_surface(Color("#30221d") if selected else Color("#1a1b1f"),Color("#a44c24") if selected else Color("#2a2b31"))
	if selected: style.border_width_left=4
	style.set_corner_radius_all(7)
	var number := button.find_child("Number",true,false) as Label
	if number:
		number.add_theme_color_override("font_color",ORANGE if selected else Color("#95959d"))
		button.find_child("Check",true,false).visible=selected
	button.add_theme_stylebox_override("normal",style)
	button.add_theme_color_override("font_color",Color("#ffab7b") if selected else WHITE)
	button.add_theme_stylebox_override("hover",_native_surface(Color("#462b20") if selected else Color("#282d36"),ORANGE))

const MatchDetails = preload("res://scripts/profile_match_details_ui.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")

static var _platform_theme: Theme

static func _native_surface(fill: Color,edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.set_meta("lobby_surface",true)
	style.bg_color=fill
	style.border_color=edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style
