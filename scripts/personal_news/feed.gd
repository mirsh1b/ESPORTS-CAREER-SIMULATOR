extends "res://scripts/personal_news/kit.gd"

const Media = preload("res://scripts/personal_news/media.gd")

static func _event_action(ui,row: Dictionary) -> String:
	match str(row["source"]):
		"MATCH","NPC_MATCH","RIVAL": return _t(ui,"Смотреть матч →","View match →")
		"CS_UPDATE": return _t(ui,"Патчноуты →","Patch notes →")
		"PRO_RECORD": return _t(ui,"Таблица матча →","Match scoreboard →")
		"AIM_MONTH": return _t(ui,"Итоги месяца →","Monthly results →")
		"CUP": return _t(ui,"Смотреть турнир →","View tournament →")
		"YEAR": return _t(ui,"Итоги года →","Year results →")
		"MUSEUM": return _t(ui,"Достижение →","Achievement →")
		"TRANSFER": return _t(ui,"Смотреть сделку →","View transfer →")
		"DM": return _t(ui,"История встреч →","View encounters →")
		"NPC_POST","STREAM_POST": return _t(ui,"Читать запись →","Read post →")
		"MAIL": return _t(ui,"Смотреть событие →","View event →")
	return _t(ui,"Смотреть событие →","View event →")

# The featured item is still an original story, not a second feed or new event.
static func _day_heading(ui,parent: Control,row: Dictionary,lead: bool=false) -> void:
	var line := Desk.h(parent,8)
	line.name="NewsLeadHeading" if lead else "NewsDayHeading"
	line.custom_minimum_size.y=24
	var heading := _t(ui,"★  ВЫБОР РЕДАКЦИИ","★  EDITOR'S PICK") if lead else Media._stamp(ui,row).to_upper()
	Media._type(ui,line,heading,12,EDITORS_PICK if lead else Desk.DIM,true)
	var rule := HSeparator.new()
	rule.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var ink := StyleBoxLine.new()
	ink.color=Desk.LINE
	ink.thickness=1
	rule.add_theme_stylebox_override("separator",ink)
	line.add_child(rule)

static func _preview(ui, parent: Control, row: Dictionary) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	var key := str(row["key"])
	ui.set_meta("news_selected",key)
	var tint := Media._news_color(row)
	var selected_read := Data.read(ui.career,key)
	var saved := Data.saved(ui.career,key)
	var is_lead := str(ui.get_meta("news_lead_key",""))==key
	var box := Media._surface(parent,"NewsReaderFrame",Desk.SURFACE,Desk.LINE,15,10)
	box.name="NewsHero"
	box.set_meta("news_key",key)
	var frame := box.get_parent() as PanelContainer
	var skin := Desk.box(Desk.SURFACE.lerp(tint,0.025),Desk.LINE.lerp(tint,0.35),15,13,11)
	skin.border_width_top=3
	frame.add_theme_stylebox_override("panel",skin)
	var eyebrow := Media._flow(box,"NewsReaderMeta")
	Media._tag(ui,eyebrow,_short_filter(ui,Data.topic(row)),tint)
	Media._tag(ui,eyebrow,Media._stamp(ui,row),Desk.DIM)
	if is_lead: Media._tag(ui,eyebrow,_t(ui,"★ Выбор редакции","★ Editor's pick"),EDITORS_PICK)
	Media._tag(ui,eyebrow,_t(ui,"Прочитано","Read") if selected_read else _t(ui,"● Новое","● New"),Desk.DIM if selected_read else Desk.ACCENT)
	var cover := Desk.h(box,12)
	var image := Media._thumb(ui,row,Vector2(70,70))
	image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	cover.add_child(image)
	var headline := Desk.v(cover,3)
	headline.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var title:=Media._type(ui,headline,_title(ui,row),26,Desk.TEXT,true,true)
	title.name="NewsReaderTitle"
	if row["source"] in ["NPC_POST","STREAM_POST"]: Media._audience_label(ui,headline,str(row.get("id","")))
	var detail := _detail(ui,row)
	if not detail.is_empty():
		var passage := Media._surface(box,"NewsReaderExcerpt",Desk.WELL,Desk.LINE,12,5)
		Media._type(ui,passage,detail,16,Desk.TEXT,false,true)
	var pro_attachment := Data.reaction_match(ui.career,row)
	var faceit_attachment := Media._post_match(ui,row)
	Media._attachment(ui,box,row,pro_attachment,faceit_attachment)
	Media._preview_metrics(ui,box,row)
	var actions := Media._flow(box,"NewsReaderActions",7,5)
	var read_button: Button = ui._button(_event_action(ui,row),Media._read_story.bind(ui,row),true)
	read_button.name = "NewsDetails"
	read_button.custom_minimum_size.x = 128
	Media._compact_action(read_button,true,true)
	actions.add_child(read_button)
	var bookmark: Button = ui._button(_t(ui,"Сохранено","Saved") if saved else _t(ui,"Сохранить","Save"),Media._save_story.bind(ui,row),false)
	bookmark.name = "NewsBookmark"
	bookmark.tooltip_text = _t(ui,"Убрать из сохранённых","Remove from saved") if saved else _t(ui,"Сохранить новость","Save story")
	bookmark.custom_minimum_size.x = 98
	Media._compact_action(bookmark,saved)
	Icons.decorate(bookmark,"BOOKMARK",EDITORS_PICK if saved else Desk.ACCENT,16)
	actions.add_child(bookmark)
	if row["source"]=="MAIL" and not bool(row.get("mail_missing",false)):
		var mail: Button = ui._button(_t(ui,"Открыть письмо","Open mail"),Media._open_mail.bind(ui,int(row["data"]["id"])),false)
		mail.name = "NewsMail_%d"%int(row["data"]["id"])
		mail.custom_minimum_size.x = 100
		Media._compact_action(mail)
		actions.add_child(mail)
	elif Data.can_review_match(ui.career,row):
		var review: Button = ui._button(_t(ui,"Разбор раундов","Round review"),Media._open_match_review.bind(ui,row),false)
		review.name = "NewsMatchReview"
		Media._compact_action(review)
		actions.add_child(review)
	if bool(row.get("profile",false)) and Media._has_public_profile(ui,str(row.get("id",""))):
		var profile: Button = ui._button(_t(ui,"Профиль LINK →","LINK profile →"),Media._open_news_profile.bind(ui,str(row["id"])),false)
		profile.custom_minimum_size.x = 130
		Media._compact_action(profile)
		actions.add_child(profile)
	if row["source"] in ["NPC_POST","STREAM_POST"]:
		var author_posts: Button=ui._button(_t(ui,"Все записи автора","All author posts"),Media._show_author.bind(ui,str(row["id"])),false)
		Media._compact_action(author_posts)
		actions.add_child(author_posts)
	# The reader uses a flow row. Let complete captions move to a new line
	# when LINK raises the font size at low resolution.
	for action in actions.get_children():
		if action is Button:
			action.clip_text=false
			action.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	var why := _t(ui,"Публичное событие игрового мира.","A public event in the simulated world.")
	if row["category"]=="PERSONAL": why = _t(ui,"Событие связано с твоей карьерой.","This event concerns your career.")
	elif row["category"]=="CONTACTS": why = _t(ui,"Есть история знакомства: дружба, матч или повторные встречи.","There is a recorded connection: friendship, a match or repeated encounters.")
	elif row["category"]=="UPDATES": why = _t(ui,"Обновление баланса в симуляции, не реальный патч Valve.","A balance update in the simulation, not a real Valve patch.")
	if row["source"]=="STREAM_POST": why = _t(ui,"Вымышленная публикация NPC в игровом мире, не реальная цитата человека.","Fictional NPC publication in the simulated world, not a real-world quote.")
	var provenance := Desk.h(box,7)
	Desk.glyph(provenance,"GUIDE",15,Desk.DIM)
	var why_label := Media._type(ui,provenance,why,13,Desk.DIM,false,true)
	why_label.name="NewsProvenance"
	why_label.tooltip_text=why
	why_label.mouse_filter=Control.MOUSE_FILTER_PASS
	why_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Media._comment_section(ui,box,row)
	UI.stabilize_layout(box)

static func _row_height(row: Dictionary) -> int:
	return 92 if row["source"] in ["NPC_POST","STREAM_POST"] else FEED_ROW_HEIGHT

static func _feed_row(ui,parent: Control,preview: Control,row: Dictionary,group: ButtonGroup,selected: bool) -> void:
	var key := str(row["key"])
	var saved := Data.saved(ui.career,key)
	var unread := not Data.read(ui.career,key)
	var story := _title(ui,row)
	var detail := _detail(ui,row)
	var tint := Media._news_color(row)
	var topic := _short_filter(ui,Data.topic(row))
	var stamp := Media._stamp(ui,row)
	var button := Button.new()
	button.name="NewsSelect_%d"%parent.get_child_count()
	button.set_meta("news_key",key)
	button.toggle_mode=true
	button.button_group=group
	button.set_pressed_no_signal(selected)
	button.custom_minimum_size.y=_row_height(row)
	button.clip_contents=true
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.tooltip_text=story+"\n"+detail
	button.accessibility_name=story+" · "+topic+" · "+stamp
	if unread: button.accessibility_name+=" · "+_t(ui,"Новое","Unread")
	if saved: button.accessibility_name+=" · "+_t(ui,"В закладках","Bookmarked")
	var normal := Desk.box(Desk.SURFACE if unread else Desk.WELL,Desk.LINE,0,0,8)
	normal.border_width_left=3 if unread else 1
	normal.border_color=Desk.LINE.lerp(tint,0.27 if unread else 0.12)
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",Desk.box(Desk.LIFT,Desk.LINE.lerp(tint,0.55),0,0,8))
	var active := Desk.box(Desk.LIFT.lerp(Desk.ACCENT,0.12),Desk.ACCENT.darkened(0.23),0,0,8)
	active.border_width_left=3
	button.add_theme_stylebox_override("pressed",active)
	button.add_theme_stylebox_override("hover_pressed",active)
	button.add_theme_stylebox_override("focus",Desk.box(Color.TRANSPARENT,Desk.ACCENT,0,0,8))
	parent.add_child(button)

	var pad := MarginContainer.new()
	button.add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for side in ["top","bottom"]: pad.add_theme_constant_override("margin_"+side,5)
	for side in ["left","right"]: pad.add_theme_constant_override("margin_"+side,9)
	var line := Desk.h(pad,10)
	var relay:=bool(parent.get_meta("link_relay_event_rows",false))
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var date_cell: Label
	if relay:
		var day:=int(row.get("day",0))
		var date:=preload("res://scripts/career_calendar.gd").date_text(day) if day>0 else stamp
		date_cell=Media._type(ui,line,date,13,Desk.DIM,true)
		date_cell.custom_minimum_size.x=89
		date_cell.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		date_cell.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		date_cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var picture := Media._thumb(ui,row,Vector2(32,32) if relay else Vector2(44,44))
	picture.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	line.add_child(picture)
	var copy := Desk.v(line,1)
	copy.mouse_filter=Control.MOUSE_FILTER_IGNORE
	copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var meta := Desk.h(copy,6)
	meta.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var kicker := Media._type(ui,meta,("●  " if unread else "")+topic,12,tint,true)
	kicker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if row["source"] in ["NPC_POST","STREAM_POST"] and not _array(row.get("comments")).is_empty():
		kicker.text+="  ·  "+_t(ui,"%d отв.","%d replies")%_array(row.get("comments")).size()
	kicker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var short_stamp:=Media._type(ui,meta,stamp,12,Desk.DIM)
	if saved: Desk.glyph(meta,"BOOKMARK",14,EDITORS_PICK)
	var headline := Media._type(ui,copy,story,15,Desk.TEXT,true)
	headline.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if not detail.is_empty():
		var is_post: bool=row["source"] in ["NPC_POST","STREAM_POST"]
		var summary := Media._type(ui,copy,detail,13,Desk.DIM,false,is_post)
		summary.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		summary.max_lines_visible=2 if is_post else 1
	if relay:
		var status:=Media._type(ui,line,"Не прочитано" if unread else "Прочитано",13,Desk.ACCENT if unread else Desk.DIM)
		status.custom_minimum_size.x=88
		status.size_flags_horizontal=Control.SIZE_SHRINK_END
		status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		status.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var fit:=func():
			if not is_instance_valid(button) or button.is_queued_for_deletion(): return
			var broad:=button.size.x>=580.0
			date_cell.visible=broad
			status.visible=broad
			short_stamp.visible=not broad
		button.resized.connect(fit)
		fit.call()
	UI.fit_anchored_button(button,pad)
	button.pressed.connect(func():
		for other in group.get_buttons(): other.set_pressed_no_signal(other==button)
		_preview(ui,preview,row)
		var reader := preview.get_parent() as ScrollContainer
		if reader!=null: reader.scroll_vertical=0)

static func _choose_filter(ui,key: String) -> void:
	if str(ui.get_meta("news_filter","FRONT"))==key and str(ui.get_meta("news_author","")).is_empty(): return
	ui.set_meta("news_author","")
	ui.set_meta("news_filter",key)
	ui.set_meta("news_page",0)
	ui.set_meta("news_selected","")
	ui._show_page("NEWS")

# One control per group, with the selected filter visible on the button.
# Keep the original mutually exclusive filter keys and their full menu labels.
static func _short_filter(ui,key: String) -> String:
	match key:
		"FACEIT_RECORDS": return "FACEIT"
		"DM_RECORDS": return "DM"
		"PRO_RECORDS": return _t(ui,"Про-сцена","Pro scene")
		"UPDATES": return _t(ui,"Патчи CS2","CS2 patches")
		"AIM_NEWS": return "AIM"
		"SAVED": return _t(ui,"Сохранённые","Saved")
		"PERSONAL": return _t(ui,"Моя карьера","My career")
		_: return _category(ui,key).capitalize()

static func _filter_menu(ui,parent: Control,id: String,caption: String,keys: Array,selected: String) -> void:
	var menu := MenuButton.new()
	menu.name="NewsFilterMenu_"+id
	menu.text=(_short_filter(ui,selected) if selected in keys else caption)+"  ▾"
	menu.tooltip_text=_category(ui,selected) if selected in keys else caption
	menu.focus_mode=Control.FOCUS_ALL
	Media._compact_action(menu,selected in keys)
	parent.add_child(menu)
	var popup := menu.get_popup()
	for i in range(keys.size()):
		var key := str(keys[i])
		popup.add_radio_check_item(_category(ui,key),i)
		popup.set_item_metadata(i,key)
		popup.set_item_checked(i,key==selected)
	popup.id_pressed.connect(func(index: int):
		if index>=0 and index<keys.size(): _choose_filter(ui,str(keys[index])))

static func _masthead(ui,root: Control,width: float) -> void:
	var account := primary(ui.career)
	var masthead := Media._surface(root,"NewsMasthead",Desk.SURFACE,Desk.LINE,12,6)
	var line := Design.row(masthead,width>=510.0,12)
	var lead := Desk.h(line,10)
	lead.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var emblem := PanelContainer.new()
	emblem.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	emblem.add_theme_stylebox_override("panel",Desk.box(Color("#312841"),Color("#53446c"),7,7,9))
	lead.add_child(emblem)
	Desk.glyph(emblem,"EVENTS",30)
	var heading := Desk.v(lead,2)
	Media._type(ui,heading,_t(ui,"LINK  /  ЛИЧНЫЕ СОБЫТИЯ","LINK  /  PERSONAL EVENTS"),12,Desk.ACCENT,true,true)
	Media._type(ui,heading,_t(ui,"Новостная лента","News feed"),27,Desk.TEXT,true,true)
	Media._type(ui,heading,_t(ui,"Твоя карьера, знакомые и мир CS2","Your career, contacts and the CS2 world"),14,Desk.DIM,false,true)
	var context := Desk.h(line,6)
	context.name="NewsCareerContext"
	context.size_flags_horizontal=Control.SIZE_SHRINK_END if width>=510.0 else Control.SIZE_SHRINK_BEGIN
	context.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	Media._tag(ui,context,_t(ui,"День %d","Day %d")%int(ui.career.get("day",1)),Desk.DIM)
	Media._tag(ui,context,"%d ELO"%int(account.get("elo",650)),Desk.ACCENT)

static func _section_note(ui,filter: String) -> String:
	match filter:
		"FRONT": return _t(ui,"Главные события карьеры и мира CS2. Без потока рядовых результатов.","Important career and CS2 stories without routine results.")
		"STREAMERS": return _t(ui,"Записи, мнения и реакции вымышленных персонажей игры.","Posts, opinions and reactions from fictional in-game characters.")
		"FACEIT_RECORDS": return _t(ui,"Выдающиеся результаты завершённых матчей · от 35 фрагов.","Standout completed matches · 35+ kills.")
		"PRO_RECORDS": return _t(ui,"Официальные карты, чемпионаты и рейтинги.","Official maps, championships and rankings.")
		"DM_RECORDS": return _t(ui,"Итоги сезонов и лидеры накопленной статистики.","Season results and cumulative career leaders.")
		"AIM_NEWS": return _t(ui,"Крупные победы в дуэлях и итоги месячного ладдера.","Dominant duels and monthly ladder results.")
		"TRANSFERS": return _t(ui,"Переходы, новые контракты и уходы из команд.","Transfers, new contracts and departures.")
		"UPDATES": return _t(ui,"Внутриигровые обновления баланса, не реальные патчи Valve.","In-game balance updates, not real Valve patches.")
		"PERSONAL": return _t(ui,"События твоей карьеры и её результаты.","Your career events and results.")
		"CONTACTS": return _t(ui,"События знакомых игроков и недавних соперников.","Events from known players and recent rivals.")
		"SCENE": return _t(ui,"Публичные события мира игры.","Public events in the simulated world.")
		"UNREAD": return _t(ui,"События, которые ты ещё не открывал.","Stories you have not opened.")
		"SAVED": return _t(ui,"Материалы, которые ты добавил в закладки.","Stories you bookmarked.")
		"ARCHIVE": return _t(ui,"Сохранённая история событий карьеры.","Retained career stories.")
	return _t(ui,"Все доступные события в одной ленте.","All available stories in one feed.")
