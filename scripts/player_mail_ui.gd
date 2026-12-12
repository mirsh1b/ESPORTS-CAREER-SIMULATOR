extends RefCounted

const ClubArt = preload("res://scripts/visual_assets.gd")

const UISizes = preload("res://scripts/interface_ui.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Mail = preload("res://scripts/player_mail.gd")
const Network = preload("res://scripts/career_network.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Cal = preload("res://scripts/career_calendar.gd")
const Strings = preload("res://scripts/interface_ui.gd")

static func loc(_ui,_en: String,ru: String) -> String:
	return ru

static func subject(ui,m: Dictionary) -> String:
	match str(m.get("subject","")):
		"WELCOME_MAIL": return "Добро пожаловать в карьерную почту"
		"TRIAL_INVITE": return "Просмотр по рекомендации" if m.get("terms",{}).get("source","")=="NETWORK" else "Приглашение на просмотр"
		"NETWORK_INTRO": return "Знакомство через друга"
		"NETWORK_MIX": return "Приглашение в FACEIT-микс"
		"CONTRACT_OFFER": return "Предложение контракта"
		"EXPIRY_REMINDER": return "Срок предложения истекает завтра"
		"FACEIT_ELO_REFUND": return "FACEIT: возврат ELO"
		"FACEIT: ELO correction", "FACEIT_ELO_REVOKED": return "FACEIT: корректировка ELO"
		"CAREER_UPDATE": return "Новости карьеры"
		"DM_PRO_ONLINE": return "Профессионалы онлайн на DM"
		"DM_ELITE_DROP": return "ELITE: тебе выпал скин!"
		"MEDICAL_INJURY": return "Травма игрока"
		"MEDICAL_RETURNED": return "Возвращение к игре"
		"MEDICAL_RECOVERED": return "Полное восстановление"
		"BIRTHDAY": return "С днём рождения!"
		"SALARY": return "Ведомость зарплаты"
		"AIM_MONTHLY_RESULT": return "AIM HUB: итоги месяца"
		"DM_MONTHLY_RESULT": return "CYBERSHOKE: итоги сезона"
	return ui._t(str(m.get("subject","")))

static func sender(ui,m: Dictionary) -> String:
	var name := str(m.get("sender",""))
	if name=="Career office": return "Карьерный центр"
	if str(m.get("kind","")) in ["OFFER","TRIAL"]:
		return preload("res://scripts/game_data.gd").club_display_name(name)
	return name

static func status_text(ui,m: Dictionary,active: Dictionary) -> String:
	if not active.is_empty(): return "Ожидает ответа"
	match str(m.get("status","")):
		"ACCEPTED": return "Принято"
		"DECLINED": return "Отклонено"
		"EXPIRED": return "Срок истёк"
		"CLOSED": return "Больше недоступно"
	return ""

static func is_connection(m: Dictionary) -> bool:
	return str(m.get("kind","")) in ["INTRO","MIX"] or m.get("terms",{}).get("source","")=="NETWORK"

# Original compact vector icons. Cache one texture per letter category.
static var _letter_icons: Dictionary = {}

static func letter_category(m: Dictionary) -> String:
	if str(m.get("kind","")) in ["OFFER","TRIAL"]: return "contract"
	if is_connection(m): return "network"
	if str(m.get("subject","")) in ["FACEIT: ELO correction","FACEIT_ELO_REVOKED"]: return "security"
	if str(m.get("subject","")).begins_with("MEDICAL_"): return "medical"
	if str(m.get("subject",""))=="SALARY": return "finance"
	if str(m.get("subject","")) in ["DM_ELITE_DROP","FACEIT_ELO_REFUND","AIM_MONTHLY_RESULT","DM_MONTHLY_RESULT"]: return "reward"
	if str(m.get("kind",""))=="CAREER": return "career"
	return "message"

static func letter_tint(category: String) -> Color:
	return Color(str({"contract":"#ffbd68","network":"#55d8dc","medical":"#dba3f5","security":"#ff858b","reward":"#70e1a3","message":"#85b9ff","unread":"#b3a0ff","archive":"#a8b4c6","career":"#91a7ff","finance":"#e4d27e"}.get(category,"#86b7fa")))

# Only contract offers and trial invitations carry a sending club ID.
# INTRO/MIX tags are people, so their original category icons must remain.
static func _sender_icon(message: Dictionary, category: String) -> Texture2D:
	if category == "contract":
		var tag := str(message.get("tag",""))
		if not ClubArt.ClubMarks.resolve(tag).is_empty(): return ClubArt.logo(tag)
	return letter_icon(category)

static func letter_icon(category: String) -> Texture2D:
	if _letter_icons.has(category): return _letter_icons[category]
	var paths := {"security":"<path d='M16 4 26 8v8c0 6-5 10-10 13-5-3-10-7-10-13V8zM16 10v8m0 4h.1'/>","contract":"<rect x='9' y='6' width='14' height='20' rx='2'/><path d='M12 12h8m-8 4h8m-8 4h5'/>","network":"<circle cx='10' cy='12' r='3'/><circle cx='22' cy='12' r='3'/><path d='M4 23v-2q0-5 6-5t6 5v2m1 0v-2q0-5 5-5t6 5v2'/>","medical":"<path d='M13 7h6v6h6v6h-6v6h-6v-6H7v-6h6z'/>","reward":"<path d='M6 12h20v15H6zM4 8h24v4H4zM16 8v19M16 8q-10 0-7-5 4-2 7 5 3-7 7-5 3 5-7 5z'/>","message":"<rect x='5' y='8' width='22' height='16' rx='3'/><path d='m6 10 10 8 10-8'/>","unread":"<rect x='4' y='9' width='23' height='16' rx='3'/><path d='m5 11 11 8 10-8'/><circle cx='25' cy='6' r='4' fill='#b3a0ff' stroke='#14283d'/>","archive":"<rect x='5' y='5' width='22' height='6' rx='2'/><path d='M7 11v15h18V11M12 16h8'/>"}
	paths["finance"]="<rect x='4' y='9' width='24' height='14' rx='2'/><circle cx='16' cy='16' r='4'/><path d='M7 16h1m16 0h1'/>"
	paths["career"]="<path d='M6 25V17h5v8m3 0V12h5v13m3 0V6h5v19M4 27h25'/>"
	var hex := letter_tint(category).to_html(false)
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='32' height='32'><rect x='1' y='1' width='30' height='30' rx='7' fill='#%s' fill-opacity='.12'/><g stroke='#%s' fill='none' stroke-width='1.7' stroke-linejoin='round' stroke-linecap='round'>%s</g></svg>" % [hex,hex,paths.get(category,paths["message"])]
	var image := Image.new()
	if image.load_svg_from_string(svg)!=OK: return null
	var art := ImageTexture.create_from_image(image)
	_letter_icons[category]=art
	return art

static func letter_style(tint: Color, fresh: bool, hover: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#151d29").lerp(tint,0.23 if hover else (0.16 if fresh else 0.075))
	style.border_color = tint if hover else Color("#26313e").lerp(tint,0.58 if fresh else 0.30)
	style.set_border_width_all(0)
	style.border_width_bottom=1
	style.border_width_left = 4 if fresh else 2
	style.set_corner_radius_all(7)
	style.content_margin_left=8
	style.content_margin_right=8
	style.content_margin_top=8
	style.content_margin_bottom=8
	return style

static func button(ui,parent: Control,title: String,id: String,callback: Callable,accent: bool = false) -> Button:
	var b: Button = ui._button(title,callback,accent)
	b.name=id
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	return b

static func pane_style(color: Color=Color("#101e30"),edge: Color=Color("#304b68"),padding: int=14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=color
	s.border_color=edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	s.set_content_margin_all(padding)
	return s

const INK := Color("#e5eefb")
const SECONDARY := Color("#a1b6ce")
const BLUE := Color("#83b8ff")
const FOLDERS := [["ALL","Входящие","message"],["UNREAD","Непрочитанные","unread"],["OFFERS","Предложения","contract"],["NETWORK","Связи","network"],["ARCHIVE","Архив","archive"]]
static var _empty_art: Texture2D

static func art_texture() -> Texture2D:
	if _empty_art!=null: return _empty_art
	var svg := """<svg xmlns='http://www.w3.org/2000/svg' width='300' height='174' viewBox='0 0 300 174'>
	<defs><linearGradient id='card' x1='0' y1='0' x2='1' y2='1'><stop stop-color='#294b72'/><stop offset='1' stop-color='#162b43'/></linearGradient></defs>
	<ellipse cx='150' cy='87' rx='117' ry='76' fill='#172c44' opacity='.55'/>
	<ellipse cx='150' cy='87' rx='96' ry='64' fill='none' stroke='#395678' stroke-dasharray='3 7'/>
	<path d='M28 115h31M242 55h28M233 134h15M57 44h15' stroke='#52759c' stroke-width='2' stroke-linecap='round'/>
	<rect x='94' y='32' width='113' height='86' rx='10' fill='#203c5a' stroke='#44668b' transform='rotate(10 150 75)'/>
	<rect x='82' y='25' width='111' height='82' rx='10' fill='#254260' stroke='#557ca6' transform='rotate(-10 137 66)'/>
	<path d='M108 43h55m-55 12h38m-38 12h45' stroke='#88a8cd' stroke-width='3' opacity='.65' stroke-linecap='round'/>
	<rect x='79' y='67' width='142' height='88' rx='13' fill='url(#card)' stroke='#6c9cd1' stroke-width='2'/>
	<path d='m83 74 66 44 68-44M84 146l46-39m88 39-48-39' fill='none' stroke='#82b8f1' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'/>
	<circle cx='218' cy='64' r='19' fill='#14283d' stroke='#638dba'/><path d='m210 64 6 6 11-13' fill='none' stroke='#77dbb5' stroke-width='3' stroke-linecap='round' stroke-linejoin='round'/>
	<circle cx='65' cy='94' r='3' fill='#82b8f1'/><circle cx='246' cy='103' r='3' fill='#77dbb5'/>
	</svg>"""
	var image := Image.new()
	if image.load_svg_from_string(svg)!=OK: return null
	_empty_art=ImageTexture.create_from_image(image)
	return _empty_art

static func icon_view(texture: Texture2D,dimensions: Vector2) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture=texture
	icon.custom_minimum_size=dimensions
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return icon

static func ink_label(ui,value: String,size: int,color: Color=INK,strong: bool=false) -> Label:
	var label: Label=ui._label(value,size,color,strong)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return label

static func chip(ui,parent: Control,value: String,color: Color) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",pane_style(Color("#12243a").lerp(color,0.10),color.darkened(0.52),5))
	parent.add_child(panel)
	var label := ink_label(ui,value,12,color,true)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)

static func action_style(b: Button,primary: bool=false,tint: Color=BLUE) -> void:
	b.custom_minimum_size.y=40
	var base := Color("#17212e").lerp(tint,0.25 if primary else 0.085)
	var edge := tint.lerp(Color("#273444"),0.15 if primary else 0.64)
	b.add_theme_stylebox_override("normal",pane_style(base,edge,9))
	b.add_theme_stylebox_override("hover",pane_style(base.lerp(tint,0.15),tint,9))
	b.add_theme_stylebox_override("pressed",pane_style(base.darkened(0.14),tint,9))
	b.add_theme_stylebox_override("focus",pane_style(Color(0,0,0,0),tint,9))
	b.add_theme_stylebox_override("disabled",pane_style(Color("#142234"),Color("#263b52"),9))
	for state in ["font_color","font_hover_color","font_pressed_color"]: b.add_theme_color_override(state,INK)
	b.add_theme_color_override("font_disabled_color",Color("#718398"))

static func status_tint(status: String) -> Color:
	match status:
		"Принято": return Color("#70e1a3")
		"Отклонено": return Color("#ff858b")
		"Ожидает ответа": return Color("#ffbd68")
		"Срок истёк": return Color("#d0a6a0")
		_: return SECONDARY

static func folder_matches(m: Dictionary,folder: String) -> bool:
	if bool(m.get("archived",false))!=(folder=="ARCHIVE"): return false
	if folder=="UNREAD": return not bool(m.get("read",false))
	if folder=="OFFERS": return str(m.get("kind","")) in ["OFFER","TRIAL"]
	if folder=="NETWORK": return is_connection(m)
	return true

const CATEGORY_FILTERS := [["","Все типы"],["contract","Контракты"],["network","Связи"],["reward","Награды"],["finance","Финансы"],["medical","Здоровье"],["security","Безопасность"],["career","Карьера"],["message","Сообщения"]]
const SORT_LABELS := ["Сначала новые","Сначала старые","Непрочитанные первыми","Требуют ответа"]

static func category_name(category: String) -> String:
	for entry in CATEGORY_FILTERS:
		if entry[0]==category: return str(entry[1])
	return "Сообщения"

static func preview(ui,m: Dictionary) -> String:
	var raw := str(m.get("detail","")).strip_edges()
	if not raw.is_empty():
		return Strings.event_text(raw,ui.ui_language).replace("\n"," ").replace("\r"," ").strip_edges()
	return category_name(letter_category(m))

static func filtered(ui,messages: Array) -> Array:
	var result: Array=[]
	var query: String=ui.mail_query.strip_edges().to_lower()
	var category_index := clampi(int(ui.mail_category),0,CATEGORY_FILTERS.size()-1)
	var category := str(CATEGORY_FILTERS[category_index][0])
	var sort_mode: int=ui.mail_sort
	var priority := {}
	for m in messages:
		if not m is Dictionary or not folder_matches(m,ui.mail_filter): continue
		var kind := letter_category(m)
		if not category.is_empty() and kind!=category: continue
		if not query.is_empty():
			var haystack := " ".join(PackedStringArray([sender(ui,m),subject(ui,m),preview(ui,m),category_name(kind),str(m.get("tag","")),str(m.get("sender","")),str(m.get("detail",""))])).to_lower()
			var matches := true
			for word in query.split(" ",false):
				if not haystack.contains(word):
					matches=false
					break
			if not matches: continue
		if sort_mode==3: priority[int(m["id"])]=not Mail.opportunity(ui.career,m).is_empty()
		result.append(m)
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if sort_mode==2 and bool(a.get("read",false))!=bool(b.get("read",false)):
			return not bool(a.get("read",false))
		if sort_mode==3:
			var aa := bool(priority.get(int(a["id"]),false))
			var bb := bool(priority.get(int(b["id"]),false))
			if aa!=bb: return aa
			if aa and int(a.get("expires",0))!=int(b.get("expires",0)):
				return int(a.get("expires",0))<int(b.get("expires",0))
		var ad := int(a.get("day",0))
		var bd := int(b.get("day",0))
		if ad!=bd: return ad<bd if sort_mode==1 else ad>bd
		return int(a["id"])<int(b["id"]) if sort_mode==1 else int(a["id"])>int(b["id"])
	)
	return result

static func build(ui,parent: Control) -> void:
	Mail.sync(ui.career)
	var box: VBoxContainer=ui._card(parent,"","",0)
	box.name="PlayerMailbox"
	box.add_theme_constant_override("separation",12)
	var shell := box.get_parent().get_parent() as PanelContainer
	if shell!=null: shell.add_theme_stylebox_override("panel",pane_style(Color("#101b2c"),Color("#2b405b"),0))
	var selected := Mail.find(ui.career,ui.mail_selected)
	var width: float=ui.page_scroll.size.x if is_instance_valid(ui.page_scroll) else 0.0
	var wide := width>=1080.0
	var rail := width>=1400.0
	var pane_height := clampf(ui.page_scroll.size.y-185.0,340.0,900.0) if is_instance_valid(ui.page_scroll) else 450.0
	if not selected.is_empty() and not wide:
		letter_view(ui,box,selected)
		return
	if selected.is_empty(): ui.mail_selected=0
	var messages: Array=Mail.state(ui.career)["messages"]
	var counts := {}
	var active_count := 0
	var pending_network := 0
	for spec in FOLDERS: counts[spec[0]]=0
	for m in messages:
		if not m is Dictionary: continue
		for spec in FOLDERS:
			if folder_matches(m,str(spec[0])): counts[spec[0]]+=1
		if not bool(m.get("archived",false)) and not Mail.opportunity(ui.career,m).is_empty():
			active_count+=int(m.get("kind","") in ["TRIAL","OFFER"])
			pending_network+=int(is_connection(m))
	var mast := PanelContainer.new()
	mast.add_theme_stylebox_override("panel",pane_style(Color("#192d46"),Color("#385779"),15))
	box.add_child(mast)
	var mast_row := HBoxContainer.new()
	mast_row.add_theme_constant_override("separation",14)
	mast.add_child(mast_row)
	var emblem := icon_view(letter_icon("message"),Vector2(54,54))
	emblem.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	mast_row.add_child(emblem)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation",3)
	mast_row.add_child(identity)
	identity.add_child(ink_label(ui,"КАРЬЕРНЫЙ ЦЕНТР",12,BLUE,true))
	identity.add_child(ink_label(ui,"Сообщения и приглашения",24,INK,true))
	var caption := ink_label(ui,"Личная переписка, клубы и события карьеры",13,SECONDARY)
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	identity.add_child(caption)
	if wide:
		var stats := HBoxContainer.new()
		stats.add_theme_constant_override("separation",7)
		mast_row.add_child(stats)
		for entry in [[str(counts["UNREAD"]),"Новых",BLUE],[str(active_count),"Предложений",Color("#ffd073")],[str(pending_network),"Связей",Color("#64d9e3")]]:
			var tile := PanelContainer.new()
			tile.custom_minimum_size.x=96
			var metric_tint: Color=entry[2]
			tile.add_theme_stylebox_override("panel",pane_style(Color("#161e29").lerp(metric_tint,0.12),Color("#28323d").lerp(metric_tint,0.48),9))
			stats.add_child(tile)
			var metric := VBoxContainer.new()
			metric.add_theme_constant_override("separation",0)
			tile.add_child(metric)
			metric.add_child(ink_label(ui,str(entry[0]),23,entry[2],true))
			metric.add_child(ink_label(ui,str(entry[1]),12,SECONDARY))
	for m in messages:
		if m is Dictionary and Mail.requires_open(m):
			var reward_hint := PanelContainer.new()
			reward_hint.add_theme_stylebox_override("panel",pane_style(Color("#16372f"),Color("#3b7a64"),8))
			box.add_child(reward_hint)
			var reward_note := ink_label(ui,"Новая награда ELITE · открой письмо, чтобы отметить его прочитанным.",13,Color("#91e6ba"),true)
			reward_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			reward_hint.add_child(reward_note)
			break
	var workspace: Control=box
	if wide:
		var columns := HBoxContainer.new()
		columns.name="MailWorkspace"
		columns.custom_minimum_size.y=pane_height
		columns.add_theme_constant_override("separation",10)
		box.add_child(columns)
		workspace=columns
	var folders: Control
	if rail:
		var rail_frame := PanelContainer.new()
		rail_frame.custom_minimum_size.x=218
		rail_frame.add_theme_stylebox_override("panel",pane_style(Color("#142338"),Color("#2c425c"),10))
		workspace.add_child(rail_frame)
		var folder_column := VBoxContainer.new()
		folder_column.add_theme_constant_override("separation",7)
		rail_frame.add_child(folder_column)
		folders=folder_column
		folder_column.add_child(ink_label(ui,"ПАПКИ",12,SECONDARY,true))
	else:
		var bar := HFlowContainer.new()
		bar.add_theme_constant_override("h_separation",6)
		bar.add_theme_constant_override("v_separation",5)
		box.add_child(bar)
		if wide: box.move_child(bar,workspace.get_index())
		folders=bar
	folders.name="MailFolders"
	for spec in FOLDERS:
		var key := str(spec[0])
		var title := "%s  ·  %d"%[str(spec[1]),int(counts[key])]
		var folder := button(ui,folders,title,"MailFilter_"+key,Callable(ui,"_mail_filter").bind(key),ui.mail_filter==key)
		folder.icon=letter_icon(str(spec[2]))
		folder.add_theme_constant_override("icon_max_width",21)
		folder.alignment=HORIZONTAL_ALIGNMENT_LEFT
		folder.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var folder_tint := letter_tint(str(spec[2]))
		action_style(folder,ui.mail_filter==key,folder_tint)
		folder.add_theme_color_override("font_color",folder_tint if ui.mail_filter==key else INK)
	var busy: bool=ui.match_busy or ui.activity_busy or ui.planner_running
	var read_all := button(ui,folders,"Прочитать все","MailReadAll",Callable(ui,"_mail_read_all"))
	action_style(read_all)
	read_all.disabled=Mail.bulk_unread(ui.career)==0 or busy
	UISizes.set_button_hint(read_all,ui._t("Finish the current activity first.") if busy else "Нет обычных непрочитанных писем; награды нужно открыть.")
	if rail:
		var spacer := Control.new()
		spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
		folders.add_child(spacer)
		var note := ink_label(ui,"Письма появляются по реальным событиям карьеры.",12,SECONDARY)
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		folders.add_child(note)
	var folder_tint := BLUE
	for spec in FOLDERS:
		if spec[0]==ui.mail_filter: folder_tint=letter_tint(str(spec[2]))
	var list_frame := PanelContainer.new()
	list_frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list_frame.custom_minimum_size=Vector2(300 if wide else 0,pane_height)
	list_frame.add_theme_stylebox_override("panel",pane_style(Color("#151e2b").lerp(folder_tint,0.045),Color("#303c4d").lerp(folder_tint,0.40),12))
	workspace.add_child(list_frame)
	var list := VBoxContainer.new()
	list.name="MailList"
	list.add_theme_constant_override("separation",8)
	list_frame.add_child(list)
	var list_head := HBoxContainer.new()
	list.add_child(list_head)
	var folder_name := "Входящие"
	for spec in FOLDERS:
		if spec[0]==ui.mail_filter: folder_name=str(spec[1])
	var folder_title := ink_label(ui,folder_name,20,folder_tint,true)
	folder_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list_head.add_child(folder_title)
	var count_label := ink_label(ui,"",15,folder_tint,true)
	count_label.name="MailResultCount"
	list_head.add_child(count_label)
	list.add_child(HSeparator.new())
	var search_row := HBoxContainer.new()
	search_row.add_theme_constant_override("separation",6)
	list.add_child(search_row)
	var search := LineEdit.new()
	search.name="MailSearch"
	search.placeholder_text="Поиск по теме или отправителю"
	search.text=ui.mail_query
	search.max_length=120
	search.clear_button_enabled=true
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.custom_minimum_size=Vector2(0,36)
	search.add_theme_stylebox_override("normal",pane_style(Color("#0e1928"),Color("#3a506b"),7))
	search.add_theme_stylebox_override("focus",pane_style(Color("#142337"),folder_tint,7))
	search.add_theme_color_override("font_color",INK)
	search.add_theme_color_override("font_placeholder_color",SECONDARY)
	search_row.add_child(search)
	var filters := HFlowContainer.new()
	filters.add_theme_constant_override("h_separation",6)
	filters.add_theme_constant_override("v_separation",5)
	list.add_child(filters)
	var category_select := OptionButton.new()
	category_select.name="MailCategory"
	category_select.fit_to_longest_item=false
	category_select.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	category_select.custom_minimum_size.x=125
	for entry in CATEGORY_FILTERS: category_select.add_item(str(entry[1]))
	category_select.select(clampi(int(ui.mail_category),0,CATEGORY_FILTERS.size()-1))
	action_style(category_select,false,folder_tint)
	filters.add_child(category_select)
	var sort_select := OptionButton.new()
	sort_select.name="MailSort"
	sort_select.fit_to_longest_item=false
	sort_select.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	sort_select.custom_minimum_size.x=135
	for label in SORT_LABELS: sort_select.add_item(label)
	sort_select.select(clampi(int(ui.mail_sort),0,SORT_LABELS.size()-1))
	action_style(sort_select,false,folder_tint)
	filters.add_child(sort_select)
	var results := VBoxContainer.new()
	results.name="MailResults"
	results.size_flags_vertical=Control.SIZE_EXPAND_FILL
	results.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	results.add_theme_constant_override("separation",6)
	list.add_child(results)
	render_results(ui,results,count_label,messages,selected,busy,folder_tint)
	search.text_changed.connect(func(value: String):
		ui.mail_query=value
		ui.mail_page=0
		render_results(ui,results,count_label,messages,selected,busy,folder_tint)
	)
	category_select.item_selected.connect(func(index: int):
		ui.mail_category=index
		ui.mail_page=0
		render_results(ui,results,count_label,messages,selected,busy,folder_tint)
	)
	sort_select.item_selected.connect(func(index: int):
		ui.mail_sort=index
		ui.mail_page=0
		render_results(ui,results,count_label,messages,selected,busy,folder_tint)
	)

	if wide:
		var reader_frame := PanelContainer.new()
		reader_frame.name="MailReadingPane"
		reader_frame.custom_minimum_size=Vector2(370,pane_height)
		reader_frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		reader_frame.size_flags_stretch_ratio=1.5
		var reader_tint := BLUE if selected.is_empty() else letter_tint(letter_category(selected))
		reader_frame.add_theme_stylebox_override("panel",pane_style(Color("#141d2a").lerp(reader_tint,0.035),Color("#303c4d").lerp(reader_tint,0.40),20))
		workspace.add_child(reader_frame)
		var reader_scroll := ScrollContainer.new()
		reader_scroll.name="MailReaderScroll"
		reader_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		reader_frame.add_child(reader_scroll)
		var reader := VBoxContainer.new()
		reader.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		reader.size_flags_vertical=Control.SIZE_EXPAND_FILL
		reader.add_theme_constant_override("separation",12)
		reader_scroll.add_child(reader)
		if selected.is_empty():
			reader.alignment=BoxContainer.ALIGNMENT_CENTER
			var art := icon_view(art_texture(),Vector2(255,148))
			art.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			reader.add_child(art)
			var empty_title := ink_label(ui,"Центр сообщений",25,INK,true)
			empty_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			reader.add_child(empty_title)
			var note := ink_label(ui,"Открой письмо, чтобы увидеть его содержание, условия и доступные действия.",15,SECONDARY)
			note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			reader.add_child(note)
		else:
			letter_view(ui,reader,selected)

static func render_results(ui,results: VBoxContainer,count_label: Label,messages: Array,selected: Dictionary,busy: bool,folder_tint: Color) -> void:
	for child in results.get_children():
		results.remove_child(child)
		child.queue_free()
	var visible := filtered(ui,messages)
	count_label.text=str(visible.size())
	var pages := maxi(1,ceili(float(visible.size())/12.0))
	ui.mail_page=clampi(ui.mail_page,0,pages-1)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rows.size_flags_vertical=Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",6)
	if not visible.is_empty():
		var scroller := ScrollContainer.new()
		scroller.name="MailListScroll"
		scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL
		scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		results.add_child(scroller)
		scroller.add_child(rows)
	else:
		results.add_child(rows)
	for m in visible.slice(ui.mail_page*12,(ui.mail_page+1)*12):
		letter_row(ui,rows,m,selected,busy)
	if visible.is_empty():
		var empty := VBoxContainer.new()
		empty.name="MailEmptyState"
		empty.size_flags_vertical=Control.SIZE_EXPAND_FILL
		empty.alignment=BoxContainer.ALIGNMENT_CENTER
		empty.add_theme_constant_override("separation",9)
		rows.add_child(empty)
		var glyph := icon_view(letter_icon("archive" if ui.mail_filter=="ARCHIVE" else "message"),Vector2(52,52))
		glyph.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		empty.add_child(glyph)
		var searching: bool=not ui.mail_query.strip_edges().is_empty() or ui.mail_category!=0
		var heading := ink_label(ui,"Ничего не найдено" if searching else "Папка пуста",18,INK,true)
		heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		empty.add_child(heading)
		var hints := {"UNREAD":"Нет непрочитанных сообщений.","OFFERS":"Предложения клубов появятся здесь.","NETWORK":"Знакомства и приглашения в миксы появятся здесь.","ARCHIVE":"Архивированные письма можно найти здесь."}
		var note := ink_label(ui,"Измени запрос или выбери другой тип письма." if searching else str(hints.get(ui.mail_filter,"Новые письма будут появляться по ходу карьеры.")),14,SECONDARY)
		note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		empty.add_child(note)
	if pages>1:
		var pager := HBoxContainer.new()
		pager.alignment=BoxContainer.ALIGNMENT_CENTER
		results.add_child(pager)
		var prev := button(ui,pager,"‹","MailPrev",Callable(ui,"_mail_page").bind(-1))
		action_style(prev,false,folder_tint)
		prev.disabled=ui.mail_page<=0
		UISizes.set_button_hint(prev,"Первая страница","Предыдущая страница")
		pager.add_child(ink_label(ui,"%d–%d / %d"%[ui.mail_page*12+1,mini((ui.mail_page+1)*12,visible.size()),visible.size()],13,SECONDARY))
		var next := button(ui,pager,"›","MailNext",Callable(ui,"_mail_page").bind(1))
		action_style(next,false,folder_tint)
		next.disabled=ui.mail_page+1>=pages
		UISizes.set_button_hint(next,"Последняя страница","Следующая страница")

static func letter_row(ui,rows: Control,m: Dictionary,selected: Dictionary,busy: bool) -> void:
	var fresh := not bool(m.get("read",false))
	var category := letter_category(m)
	var tint := letter_tint(category)
	var chosen := not selected.is_empty() and int(m["id"])==int(selected["id"])
	var open := button(ui,rows,"","MailOpen_"+str(m["id"]),Callable(ui,"_mail_open").bind(int(m["id"])))
	open.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	open.custom_minimum_size.y=94
	open.clip_contents=true
	var normal := letter_style(tint,fresh)
	normal.bg_color=Color("#161f2b").lerp(tint,0.30 if chosen else (0.16 if fresh else 0.075))
	normal.border_width_left=5 if chosen else (4 if fresh else 2)
	normal.border_color=tint if chosen or fresh else tint.darkened(0.48)
	if chosen: normal.set_border_width_all(1)
	if chosen: normal.border_width_left=5
	open.add_theme_stylebox_override("normal",normal)
	open.add_theme_stylebox_override("hover",letter_style(tint,fresh,true))
	open.add_theme_stylebox_override("pressed",letter_style(tint,true,true))
	open.add_theme_stylebox_override("disabled",normal)
	open.disabled=busy
	UISizes.set_button_hint(open,ui._t("Finish the current activity first.") if busy else "",sender(ui,m)+" · "+subject(ui,m))
	var margin := MarginContainer.new()
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	open.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,10 if edge in ["left","right"] else 7)
	var row := HBoxContainer.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",9)
	margin.add_child(row)
	var icon := icon_view(_sender_icon(m,category),Vector2(37,37))
	icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.mouse_filter=Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	words.alignment=BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation",3)
	row.add_child(words)
	var sender_label := ink_label(ui,("●  " if fresh else "")+sender(ui,m),14,tint if fresh or chosen else INK,true)
	sender_label.clip_text=true
	sender_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	sender_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	words.add_child(sender_label)
	var title := ink_label(ui,subject(ui,m),14,INK if fresh else SECONDARY)
	title.clip_text=true
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	words.add_child(title)
	var snippet := ink_label(ui,preview(ui,m),12,SECONDARY)
	snippet.clip_text=true
	snippet.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	snippet.autowrap_mode=TextServer.AUTOWRAP_OFF
	words.add_child(snippet)
	var date_col := VBoxContainer.new()
	date_col.mouse_filter=Control.MOUSE_FILTER_IGNORE
	date_col.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_child(date_col)
	var date := ink_label(ui,Cal.date_text(int(m["day"])),12,SECONDARY)
	date.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	date_col.add_child(date)
	var active := Mail.opportunity(ui.career,m)
	if not active.is_empty():
		var remaining := int(m.get("expires",0))-int(ui.career.get("day",1))
		var deadline := ink_label(ui,"%d дн."%remaining,12,Color("#ff9a94") if remaining<=1 else Color("#ffd073"),true)
		deadline.name="MailDeadline_"+str(m["id"])
		deadline.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		date_col.add_child(deadline)
	else:
		var status := status_text(ui,m,active)
		if not status.is_empty():
			var state_label := ink_label(ui,status,12,status_tint(status))
			state_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			date_col.add_child(state_label)

static func letter_view(ui,box: VBoxContainer,selected: Dictionary) -> void:
	var nav := HBoxContainer.new()
	box.add_child(nav)
	var back := button(ui,nav,"←  К письмам","MailClose",Callable(ui,"_mail_open").bind(0))
	action_style(back)
	var detail := VBoxContainer.new()
	detail.name="MailDetail"
	detail.add_theme_constant_override("separation",12)
	box.add_child(detail)
	var category := letter_category(selected)
	var tint := letter_tint(category)
	var categories := {"contract":"КЛУБЫ И КОНТРАКТЫ","network":"СВЯЗИ","medical":"ЗДОРОВЬЕ","security":"БЕЗОПАСНОСТЬ","reward":"НАГРАДЫ","message":"СООБЩЕНИЕ","career":"КАРЬЕРА","finance":"ФИНАНСЫ"}
	chip(ui,detail,str(categories.get(category,"СООБЩЕНИЕ")),tint)
	var heading: Label=ink_label(ui,subject(ui,selected),28,INK,true)
	heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation",10)
	detail.add_child(title_row)
	var badge := TextureRect.new()
	badge.texture=_sender_icon(selected,category)
	badge.custom_minimum_size=Vector2(40,40)
	badge.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	title_row.add_child(badge)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	title_row.add_child(heading)
	var terms_for_sender: Dictionary = selected.get("terms",{})
	var sender_id := str(selected.get("tag","")) if selected.get("kind","")=="INTRO" else str(terms_for_sender.get("sponsor","")) if selected.get("kind","")=="MIX" else ""
	if not sender_id.is_empty():
		var sender_row := HBoxContainer.new()
		detail.add_child(sender_row)
		sender_row.add_child(ui._nickname_button(sender_id,sender(ui,selected),13,ui.TEXT))
		sender_row.add_child(ui._label(Cal.date_text(int(selected["day"])),13,ui.MUTED,false))
	else:
		var meta: Label=ui._label(sender(ui,selected)+"  ·  "+Cal.date_text(int(selected["day"])),13,ui.MUTED,false)
		meta.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(meta)
	detail.add_child(HSeparator.new())
	var active := Mail.opportunity(ui.career,selected)
	var status := status_text(ui,selected,active)
	if not status.is_empty(): chip(ui,detail,status,status_tint(status))
	var content := ""
	match str(selected["subject"]):
		"WELCOME_MAIL": content="Сюда будут приходить реальные приглашения на просмотр и контракты клубов. Проверяй почту после перемотки времени."
		"TRIAL_INVITE":
			content="Приглашаем тебя на просмотр из трёх карт. По результатам решим, предложить ли контракт."
			if selected.get("terms",{}).get("source","")=="NETWORK":
				content="%s порекомендовал тебя нашему тренерскому штабу. "%str(selected["terms"].get("recommended_name",""))+content
		"NETWORK_INTRO":
			content="%s рассказал мне о тебе. Давай добавимся и будем на связи."%str(selected.get("terms",{}).get("recommended_name",""))
		"NETWORK_MIX":
			content="Го сыграем FACEIT-микс? Пати: %s. Присоединяйся, когда все свободны. Действуют обычные правила поиска."%" + ".join(PackedStringArray(selected.get("terms",{}).get("names",[])))
		"CONTRACT_OFFER": content="Хотим предложить тебе место в составе. Ознакомься с условиями ниже."
		"EXPIRY_REMINDER": content="Проверь актуальные предложения до истечения срока."
		"MEDICAL_INJURY":
			var injury: Dictionary = selected.get("terms",{})
			content = "%s. Полное восстановление: %s. Возвращение к игре: %s. Пока идёт восстановление, эффективность тренировок и игр снижена." % [Injuries.title(injury,ui.ui_language=="ru"),Cal.date_text(int(injury.get("end",selected["day"]))),Cal.date_text(int(injury.get("leave_until",selected["day"])))]
		"MEDICAL_RETURNED": content="Можно снова играть и тренироваться. Готовность постепенно вернётся в норму."
		"MEDICAL_RECOVERED": content="Травма больше не влияет на твою эффективность."
		"DM_ELITE_DROP":
			var reward: Dictionary = selected.get("terms",{})
			content = "Редкий подарок за реальную тренировку на CYBERSHOKE (%s): %s (%s). Стоимость на момент получения: $%d игровых денег. Предмет уже в твоём инвентаре. Можешь оставить его или продать; это бонус, а не регулярный доход."%[str(reward.get("map","")),str(reward.get("name",selected.get("detail",""))),str(reward.get("wear","")),int(reward.get("value",0))]
		"DM_PRO_ONLINE": content="На момент уведомления %s тренировались на %s. Открой CYBERSHOKE, чтобы проверить, кто сейчас на сервере."%[str(selected.get("detail","")),str(selected.get("tag",""))]
		"BIRTHDAY": content="Поздравляем! Тебе исполнилось %s."%str(selected["detail"])
		"FACEIT_ELO_REFUND":
			var terms: Dictionary = selected.get("terms", {})
			content = "Жалоба №%d подтверждена. +%d Elo возвращено на аккаунт %s. Матчей с компенсацией: %d. Результаты матчей не изменены." % [int(terms.get("case", 0)), int(terms.get("elo", 0)), str(terms.get("account", "")), int(terms.get("matches", 0))]
		"SALARY": content="Начислена зарплата: $%s."%str(selected["detail"])
		"AIM_MONTHLY_RESULT":
			var terms: Dictionary = selected.get("terms",{})
			var dates: Script = load("res://scripts/career_dates.gd")
			content = "%s: место #%d, %d Elo месяца, %d рейтинговых дуэлей. Начислено: $%d. Новый месяц начинается с нуля; общий AIM Elo сохранён."%[dates.month_title(int(terms.get("month",1)),ui.ui_language),int(terms.get("rank",0)),int(terms.get("elo",0)),int(terms.get("played",0)),int(terms.get("prize",0))]
		"DM_MONTHLY_RESULT":
			var terms: Dictionary=selected.get("terms",{})
			var dates: Script=load("res://scripts/career_dates.gd")
			content="%s: место #%d, %d очков. Начислено: $%d. Новый сезон начался; общая статистика DM сохранена."%[dates.month_title(int(terms.get("month",1)),ui.ui_language),int(terms.get("rank",0)),int(terms.get("points",0)),int(terms.get("prize",0))]
		_: content=Strings.event_text(str(selected.get("detail","")),ui.ui_language)
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel",pane_style(Color("#17212e").lerp(tint,0.08),Color("#303b49").lerp(tint,0.42),16))
	detail.add_child(paper)
	var text: Label=ink_label(ui,content,17,INK)
	text.add_theme_constant_override("line_spacing",5)
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	paper.add_child(text)
	if int(selected.get("expires",0))>0:
		var remaining := int(selected["expires"])-int(ui.career["day"])
		var deadline := "Срок: "+Cal.date_text(int(selected["expires"]))
		if not active.is_empty():
			deadline += " · осталось %d дн."%remaining
		var expiry: Label=ui._label(deadline,13,ui.RED if not active.is_empty() and remaining<=1 else ui.MUTED,true)
		expiry.name="MailExpiryDetail"
		expiry.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(expiry)
	if selected["kind"]=="OFFER" and is_connection(selected):
		var credit: Label=ui._label("Рекомендовал: %s"%str(selected.get("terms",{}).get("recommended_name","—")),13,ui.ACCENT,true)
		credit.name="MailReferralCredit"
		credit.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(credit)
	if selected["kind"]=="OFFER":
		var terms: Dictionary=active if not active.is_empty() else selected.get("terms",{})
		var term_panel := PanelContainer.new()
		term_panel.add_theme_stylebox_override("panel",pane_style(Color("#29251e"),Color("#80633b"),12))
		detail.add_child(term_panel)
		var term_box := VBoxContainer.new()
		term_panel.add_child(term_box)
		term_box.add_child(ink_label(ui,"УСЛОВИЯ КОНТРАКТА",12,Color("#ffd073"),true))
		var term_flow := HFlowContainer.new()
		term_flow.add_theme_constant_override("h_separation",12)
		term_box.add_child(term_flow)
		for entry in [["$%d / день"%int(terms.get("daily",0)),"Зарплата"],["$%d"%int(terms.get("win_bonus",0)),"Бонус"],["%d дн."%int(terms.get("duration",0)),"Срок"]]:
			var term := VBoxContainer.new()
			term.custom_minimum_size.x=112
			term_flow.add_child(term)
			term.add_child(ink_label(ui,str(entry[0]),20,letter_tint("finance") if str(entry[1])!="Срок" else letter_tint("contract"),true))
			term.add_child(ink_label(ui,str(entry[1]),12,SECONDARY))
	var actions := HFlowContainer.new()
	detail.add_child(actions)
	var busy: bool = ui.match_busy or ui.activity_busy or ui.planner_running
	var busy_reason: String = ui._t("Finish the current activity first.")
	if not active.is_empty():
		var titles := {"TRIAL":"Принять приглашение","OFFER":"Подписать контракт","INTRO":"Принять заявку","MIX":"Вступить в микс"}
		var accept := button(ui,actions,str(titles[selected["kind"]]),"MailAccept",Callable(ui,"_mail_action").bind("accept",int(selected["id"])),true)
		var p: Dictionary=ui.career.get("pro_career",{})
		var reason := ""
		match str(selected["kind"]):
			"TRIAL":
				if not p.get("trial",{}).is_empty(): reason="Уже идёт просмотр"
			"OFFER":
				if not p.get("loan",{}).is_empty(): reason="Действует аренда"
			"INTRO":
				reason="Войди в основной аккаунт FACEIT" if Accounts.active_id(ui.career)!="main" or not Accounts.signed_in(ui.career) else ui._t(Rules.friend_accept_reason(ui.career,str(selected["tag"])))
			"MIX":
				if not ui.party_ids.is_empty():
					reason="Сначала выйди из текущей пати"
				else:
					var blocked := Network.mix_reason(ui.career,active)
					if not blocked.is_empty():
						reason="Игроки заняты или правила поиска не позволяют вступить. Попробуй позже."
		accept.disabled=busy or not reason.is_empty()
		UISizes.set_button_hint(accept,busy_reason if busy else reason)
		if not reason.is_empty():
			var explanation: Label = ui._label(reason,12,ui.MUTED,false)
			explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			detail.add_child(explanation)
		var decline := button(ui,actions,"Отклонить","MailDecline",Callable(ui,"_mail_action").bind("decline",int(selected["id"])))
		decline.disabled=busy or (selected["kind"]=="INTRO" and (Accounts.active_id(ui.career)!="main" or not Accounts.signed_in(ui.career)))
		UISizes.set_button_hint(decline,busy_reason if busy else "Войди в основной аккаунт FACEIT")
		if selected["kind"] in ["TRIAL","OFFER"]:
			button(ui,actions,"Сравнить / обсудить условия","MailTransfers",Callable(ui,"_show_page").bind("CAREER")).disabled=ui.match_busy or ui.activity_busy or ui.planner_running
		elif selected["kind"]=="INTRO" and Accounts.active_id(ui.career)=="main" and Accounts.signed_in(ui.career):
			button(ui,actions,"Открыть профиль","MailContact",Callable(ui,"_open_profile").bind(str(selected["tag"]),"SOCIAL")).disabled=ui.match_busy or ui.activity_busy or ui.planner_running
	var archive := button(ui,actions,"Вернуть во входящие" if bool(selected.get("archived",false)) else "В архив","MailArchive",Callable(ui,"_mail_action").bind("archive",int(selected["id"])))
	archive.disabled=not active.is_empty() or busy or Mail.requires_open(selected)
	for child in actions.get_children():
		if child is Button:
			var action_tint := Color("#70e1a3") if child.name=="MailAccept" else (Color("#ff858b") if child.name=="MailDecline" else (letter_tint("archive") if child.name=="MailArchive" else tint))
			action_style(child,child.name=="MailAccept",action_tint)
	UISizes.set_button_hint(archive,busy_reason if busy else "Сначала ответь на действующее предложение.")
