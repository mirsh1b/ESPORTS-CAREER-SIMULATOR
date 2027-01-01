extends "res://scripts/personal_news/kit.gd"

const Feed = preload("res://scripts/personal_news/feed.gd")
const Media = preload("res://scripts/personal_news/media.gd")

static func build(ui,parent: Control) -> void:
	var root := Desk.v(parent,9)
	root.name="PersonalNews"
	var width := float(parent.get_meta("link_content_width",Design.width(ui)))
	var relay:=parent.has_meta("link_content_width")
	if not relay: Feed._masthead(ui,root,width)
	# Re-selecting the active tab is a no-op, not an absent state value.
	if not ui.has_meta("news_filter"): ui.set_meta("news_filter","FRONT")
	var filter := str(ui.get_meta("news_filter","FRONT"))
	if not filter in Data.TOPICS+["ALL","PERSONAL","CONTACTS","SCENE","UPDATES","SAVED","UNREAD","ARCHIVE"]: filter="FRONT"
	var navigation := Media._surface(root,"NewsCompactNavigation",Desk.SURFACE,Desk.LINE,8,7)
	var tools := Media._flow(navigation,"NewsFilterToolbar",5,4)
	var front: Button=ui._button(_t(ui,"Главное","Top stories"),func(): Feed._choose_filter(ui,"FRONT"),filter=="FRONT")
	front.name="NewsFilter_FRONT"
	Media._compact_action(front,filter=="FRONT")
	tools.add_child(front)
	var direct_topics := width>=880.0
	if not direct_topics: Feed._filter_menu(ui,tools,"TOPIC",_t(ui,"Темы","Topics"),TOPIC_FILTERS,filter)
	Feed._filter_menu(ui,tools,"SCOPE",_t(ui,"Кто в ленте","Feed scope"),SCOPE_FILTERS,filter)
	Feed._filter_menu(ui,tools,"JOURNAL",_t(ui,"Журнал","Journal"),JOURNAL_FILTERS,filter)
	var query := str(ui.get_meta("news_query",""))
	var search := LineEdit.new()
	search.name = "NewsSearch"
	search.placeholder_text = _t(ui,"Поиск игроков, команд, событий…","Search players, teams, events…")
	search.tooltip_text = _t(ui,"Поиск по всем сохранённым событиям категории, включая архив.","Search all retained stories in this category, including archive.")
	search.max_length = 80
	search.text = query
	search.custom_minimum_size=Vector2(154,30)
	search.add_theme_font_size_override("font_size",UI.TextReadability.CONTROL_TEXT)
	search.add_theme_stylebox_override("normal",Desk.box(Desk.BG,Desk.LINE,8,3,7))
	search.add_theme_stylebox_override("focus",Desk.box(Desk.BG,Desk.ACCENT,8,3,7))
	search.add_theme_color_override("font_placeholder_color",Desk.DIM)
	search.add_theme_color_override("font_color",Desk.TEXT)
	search.add_theme_color_override("caret_color",Desk.ACCENT)
	search.accessibility_name=_t(ui,"Поиск по ленте","Search news feed")
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var search_group := Desk.h(tools,4)
	search_group.custom_minimum_size.x=218
	search_group.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search_group.add_child(search)
	var submit := func(value: String):
		ui.set_meta("news_query",value.strip_edges())
		ui.set_meta("news_page",0)
		ui.set_meta("news_selected","")
		ui._show_page("NEWS")
	search.text_submitted.connect(submit)
	var search_button: Button = ui._button(_t(ui,"Найти","Find"),func(): submit.call(search.text),false)
	search_button.name = "NewsSearchSubmit"
	search_button.set_meta("relay_fit_caption",true)
	Media._compact_action(search_button)
	search_group.add_child(search_button)
	if not query.is_empty():
		var clear: Button = ui._button("×",func(): submit.call(""),false)
		clear.name="NewsSearchClear"
		clear.custom_minimum_size.x=30
		clear.tooltip_text=_t(ui,"Очистить поиск","Clear search")
		clear.accessibility_name=clear.tooltip_text
		Media._compact_action(clear)
		search_group.add_child(clear)
	var periods := [0,1,7,30,90]
	var period := int(ui.get_meta("news_period",0))
	if period not in periods: period=0
	var range_menu := OptionButton.new()
	range_menu.name="NewsPeriod"
	range_menu.tooltip_text=_t(ui,"Период публикации","Publication period")
	for days in periods:
		range_menu.add_item(_t(ui,"За всё время","All time") if days==0 else (_t(ui,"Сегодня","Today") if days==1 else _t(ui,"За %d дней","Last %d days")%days))
	range_menu.select(periods.find(period))
	Media._compact_action(range_menu)
	tools.add_child(range_menu)
	range_menu.item_selected.connect(func(index: int):
		ui.set_meta("news_period",periods[index])
		ui.set_meta("news_page",0)
		ui.set_meta("news_selected","")
		ui._show_page("NEWS"))
	var min_day := maxi(0,int(ui.career.get("day",1))-period+1) if period>0 else 0
	var predicate := Callable() if query.is_empty() else _matches_query.bind(ui,query)
	if filter=="STREAMERS":
		var kinds := ["ALL","MATCH_RECAP","PRO_REACTION","MEME","OPINION","PLAN","PERSONAL"]
		var kind := str(ui.get_meta("news_post_kind","ALL"))
		if kind not in kinds: kind="ALL"
		var post_menu := OptionButton.new()
		post_menu.name="NewsPostKind"
		post_menu.tooltip_text=_t(ui,"Тип публикации","Publication type")
		for item in kinds:
			var title := _t(ui,"Все записи","All posts") if item=="ALL" else (_t(ui,"Личные записи","Personal posts") if item=="PERSONAL" else _post_kind(ui,item))
			post_menu.add_item(title)
		post_menu.select(kinds.find(kind))
		Media._compact_action(post_menu)
		tools.add_child(post_menu)
		post_menu.item_selected.connect(func(index: int):
			ui.set_meta("news_post_kind",kinds[index])
			ui.set_meta("news_page",0)
			ui.set_meta("news_selected","")
			ui._show_page("NEWS"))
		if kind!="ALL": predicate=_post_filter.bind(ui,query,kind)
	if direct_topics:
		var tabs := Media._flow(navigation,"NewsTopicTabs",5,4)
		var heading := Media._type(ui,tabs,_t(ui,"ТЕМЫ","TOPICS"),12,Desk.DIM,true)
		heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		for key in TOPIC_FILTERS:
			var topic_button: Button=ui._button(Feed._short_filter(ui,key),Feed._choose_filter.bind(ui,key),filter==key)
			topic_button.name="NewsFilter_"+key
			Media._compact_action(topic_button,filter==key)
			topic_button.tooltip_text=_category(ui,key)
			tabs.add_child(topic_button)
	var author_id := str(ui.get_meta("news_author","")) if filter=="STREAMERS" else ""
	var rows := Data.collect(ui.career,filter,predicate,min_day,author_id)
	rows.sort_custom(Data._sort)
	var lead_key := ""
	if filter=="FRONT" and query.is_empty() and not rows.is_empty():
		var best := Data.featured(ui.career,rows)
		var lead: Dictionary=rows[best]
		var age := int(ui.career.get("day",1))-int(lead.get("day",0))
		if age>=0 and age<=7 and int(lead.get("priority",0))>=3:
			lead_key=str(lead["key"])
			rows.remove_at(best)
			rows.push_front(lead)
	ui.set_meta("news_lead_key",lead_key)
	var pages := maxi(1,ceili(float(rows.size())/PAGE_SIZE))
	var page := clampi(int(ui.get_meta("news_page",0)),0,pages-1)
	ui.set_meta("news_page",page)
	var visible := rows.slice(page*PAGE_SIZE,(page+1)*PAGE_SIZE)
	var unread := 0
	for row in rows: unread += int(not Data.read(ui.career,str(row["key"])))
	if relay:
		var calendar: Button=ui._button("Календарь",Callable(ui,"_open_career_page").bind("CALENDAR"),false)
		calendar.name="LinkNewsCalendar"
		calendar.tooltip_text="Открыть календарь карьеры"
		Media._compact_action(calendar)
		calendar.clip_text=false
		calendar.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		tools.add_child(calendar)
		calendar.disabled=ui.match_busy or ui.activity_busy or ui.planner_running
	var context := Media._surface(root,"NewsSummaryFrame",Desk.WELL,Desk.LINE,8,4)
	var summary := Media._flow(context,"NewsCompactSummary",8,4)
	var section := Media._type(ui,summary,_category(ui,filter),14,Desk.ACCENT,true)
	section.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var count := Media._type(ui,summary,_t(ui,"Всего: %d  ·  Новые: %d","Stories: %d  ·  Unread: %d")%[rows.size(),unread],13,Desk.DIM,true)
	count.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if not author_id.is_empty():
		var info := Audience.entry(author_id)
		var author_name := str(info[0]) if not info.is_empty() else author_id
		var author_chip: Button=ui._button(author_name+"  ×",Media._clear_author.bind(ui),false)
		author_chip.name="NewsAuthorFilter"
		author_chip.tooltip_text=_t(ui,"Вернуться ко всем стримерам","Return to all streamers")
		Media._compact_action(author_chip,true)
		summary.add_child(author_chip)
	if filter=="STREAMERS":
		var directory: Button=ui._button(_t(ui,"Аудитория стримеров","Streamer audience"),Media._open_audience.bind(ui),false)
		directory.name="NewsAudienceDirectory"
		Media._compact_action(directory)
		summary.add_child(directory)
	var read_all: Button = ui._button(_t(ui,"Прочитать страницу","Mark page read"),func():
		Data.mark_read(ui.career,visible)
		Media._persist(ui)
		ui._show_page("NEWS"),false)
	read_all.name="NewsReadAll"
	read_all.tooltip_text=_t(ui,"Отметить прочитанными события только на этой странице","Mark as read only the stories on this page")
	read_all.disabled=rows.is_empty() or ui.match_busy or ui.activity_busy or ui.planner_running
	Media._compact_action(read_all)
	read_all.clip_text=false
	read_all.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	summary.add_child(read_all)
	Media._type(ui,context,Feed._section_note(ui,filter),13,Desk.DIM,false,true)
	var notice := str(ui.get_meta("news_notice",""))
	if not notice.is_empty(): Media._type(ui,root,notice,13,ORANGE,false,true)
	if visible.is_empty():
		ui.set_meta("news_selected","")
		var empty := Media._surface(root,"NewsEmpty",Desk.SURFACE,Desk.LINE,16,6)
		var body := Desk.h(empty,12)
		Desk.glyph(body,"LFG" if not query.is_empty() else ("BOOKMARK" if filter=="SAVED" else "EVENTS"),24)
		var state := Desk.v(body,4)
		var title := _t(ui,"Ничего не найдено","No results") if not query.is_empty() or period>0 else _t(ui,"Пока нет событий","No events yet")
		if filter=="SAVED" and query.is_empty() and period==0: title=_t(ui,"В закладках пусто","No bookmarks yet")
		if filter=="UNREAD" and query.is_empty() and period==0: title=_t(ui,"Ты прочитал всё","You're caught up")
		Media._type(ui,state,title,20,Desk.TEXT,true,true)
		var hint := _t(ui,"События появятся по ходу карьеры. Можно выбрать другую рубрику.","Stories appear as your career progresses. Try another section.")
		if not query.is_empty(): hint=_t(ui,"Попробуй другой запрос или очисти поиск. Фильтры над лентой сохранятся.","Try another query or clear search. Your other filters will stay in place.")
		elif period>0: hint=_t(ui,"В выбранном периоде ничего нет. Выбери «За всё время».","No stories in this period. Select All time.")
		elif not author_id.is_empty(): hint=_t(ui,"У автора нет доступных сохранённых публикаций. Записи появятся по ходу карьеры.","No retained posts for this author. Posts will appear during the career.")
		elif filter=="SAVED": hint=_t(ui,"Открой событие и нажми «Сохранить». Оно появится здесь.","Select a story and use Save. It will appear here.")
		elif filter=="UNREAD": hint=_t(ui,"Выбери другую рубрику, чтобы вернуться к прочитанным событиям.","Choose another section to revisit read stories.")
		Media._type(ui,state,hint,15,Desk.DIM,false,true)
		body.custom_minimum_size.y=126
		state.alignment=BoxContainer.ALIGNMENT_CENTER
		if filter=="FRONT" and query.is_empty() and period==0 and author_id.is_empty():
			var topics:=Media._flow(root,"NewsEmptyTopics",12,12)
			for key in ["PERSONAL","FACEIT_RECORDS","PRO_RECORDS","DM_RECORDS","AIM_NEWS","UPDATES"]:
				var topic:=Media._surface(topics,"NewsTopic_"+key,Desk.WELL,Desk.LINE,18,12)
				topic.get_parent().custom_minimum_size=Vector2(maxf(270.0,floorf((width-108.0)/3.0)),158)
				Media._type(ui,topic,Feed._short_filter(ui,key),18,Desk.TEXT,true)
				Media._type(ui,topic,Feed._section_note(ui,key),15,Desk.DIM,false,true).size_flags_vertical=Control.SIZE_EXPAND_FILL
				var open: Button=ui._button("Открыть рубрику",Feed._choose_filter.bind(ui,key),false)
				Media._compact_action(open)
				topic.add_child(open)
		return

	var layout := BoxContainer.new()
	layout.name="NewsroomLayout"
	layout.vertical=width<780.0
	layout.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation",10)
	root.add_child(layout)
	var feed := Media._surface(layout,"NewsFeedStation",Desk.WELL,Desk.LINE,8,6)
	var feed_frame := feed.get_parent() as PanelContainer
	feed_frame.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	feed_frame.size_flags_stretch_ratio=1.16 if relay else 0.88
	_feed_navigation(ui,feed,page,pages,rows.size())
	var scroll := ScrollContainer.new()
	scroll.name="PersonalNewsList"
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	scroll.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	feed.add_child(scroll)
	var body := Desk.v(scroll,FEED_GAP)
	if relay: body.set_meta("link_relay_event_rows",true)
	var reader := ScrollContainer.new()
	reader.name="NewsReaderScroll"
	reader.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	reader.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	reader.size_flags_stretch_ratio=1.0 if relay else 1.12
	reader.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	reader.follow_focus=true
	reader.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	layout.add_child(reader)
	var preview := Desk.v(reader,0)
	preview.name="NewsPreview"
	var jump: Button=ui._button(_t(ui,"К выбранному материалу ↓","Jump to selected story ↓"),func():
		ui.page_scroll.ensure_control_visible(preview),false)
	jump.name="NewsJumpToReader"
	Media._compact_action(jump)
	feed.add_child(jump)

	var selected: Dictionary=visible[0]
	var remembered := str(ui.get_meta("news_selected",""))
	for row in visible:
		if str(row["key"])==remembered: selected=row; break
	var group := ButtonGroup.new()
	var last_day := -1
	var natural_height := 0.0
	for row in visible:
		var day := int(row.get("day",0))
		if str(row["key"])==lead_key:
			Feed._day_heading(ui,body,row,true)
			natural_height+=24.0+FEED_GAP
		elif day!=last_day:
			Feed._day_heading(ui,body,row)
			last_day=day
			natural_height+=24.0+FEED_GAP
		Feed._feed_row(ui,body,preview,row,group,row["key"]==selected["key"])
		natural_height+=float(Feed._row_height(row)+FEED_GAP)
	Feed._preview(ui,preview,selected)

	# Change only geometry when the available width changes. Keep the
	# selected story, keyboard focus and list nodes across the reflow.
	var fit := func():
		if not is_instance_valid(layout) or not layout.is_inside_tree() or layout.is_queued_for_deletion(): return
		var content_width := root.size.x if root.size.x>100.0 else width
		var stacked := content_width<780.0
		layout.vertical=stacked
		jump.visible=stacked
		feed_frame.custom_minimum_size.x=0.0 if stacked else 276.0
		var available := clampf(ui.page_scroll.size.y-244.0,228.0,750.0)
		scroll.custom_minimum_size.y=minf(natural_height,300.0 if stacked else available)
		reader.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED if stacked else ScrollContainer.SCROLL_MODE_AUTO
		reader.custom_minimum_size.y=0.0 if stacked else minf(available,maxf(340.0,natural_height+50.0))
	root.resized.connect(fit)
	fit.call()
	fit.call_deferred()

static func _feed_navigation(ui,feed: Control,page: int,pages: int,total: int) -> void:
	var nav := HBoxContainer.new()
	nav.name="NewsFeedNavigation"
	nav.add_theme_constant_override("separation",4)
	feed.add_child(nav)
	var caption: Label=ui._label(_t(ui,"Материалы","Stories"),15,Desk.TEXT,true)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	nav.add_child(caption)
	if pages>1:
		var previous: Button=ui._button("‹",func():
			ui.set_meta("news_page",page-1)
			ui.set_meta("news_selected","")
			ui._show_page("NEWS"),false)
		previous.name="NewsPrevious"
		previous.tooltip_text=_t(ui,"Предыдущая страница","Previous page")
		previous.accessibility_name=previous.tooltip_text
		Media._compact_action(previous)
		previous.custom_minimum_size.x=28
		previous.disabled=page==0
		nav.add_child(previous)
	var count: Label=ui._label("%d–%d  /  %d"%[page*PAGE_SIZE+1,mini(total,(page+1)*PAGE_SIZE),total],12,Desk.DIM,true)
	count.tooltip_text=_t(ui,"Страница %d из %d","Page %d of %d")%[page+1,pages]
	count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	nav.add_child(count)
	if pages>1:
		var next: Button=ui._button("›",func():
			ui.set_meta("news_page",page+1)
			ui.set_meta("news_selected","")
			ui._show_page("NEWS"),false)
		next.name="NewsNext"
		next.tooltip_text=_t(ui,"Следующая страница","Next page")
		next.accessibility_name=next.tooltip_text
		Media._compact_action(next)
		next.custom_minimum_size.x=28
		next.disabled=page+1>=pages
		nav.add_child(next)

static func _persist(ui) -> void:
	Media._persist(ui)

static func _read_story(ui,row: Dictionary) -> void:
	Media._read_story(ui, row)

static func _stamp(ui,row: Dictionary) -> String:
	return Media._stamp(ui, row)

static func _preview_metrics(ui,parent: Control,row: Dictionary) -> void:
	Media._preview_metrics(ui, parent, row)

static func _surface(parent: Control, node_name: String, fill: Color=Desk.SURFACE, edge: Color=Desk.LINE, padding: int=12, gap: int=7) -> VBoxContainer:
	return Media._surface(parent, node_name, fill, edge, padding, gap)

static func _flow(parent: Control, node_name: String, horizontal: int=6, vertical: int=4) -> HFlowContainer:
	return Media._flow(parent, node_name, horizontal, vertical)

static func _type(ui,parent: Control,copy: String,px: int,ink: Color=Desk.TEXT,strong: bool=false,wrap: bool=false) -> Label:
	return Media._type(ui, parent, copy, px, ink, strong, wrap)

static func _compact_action(button: Button,active: bool=false,primary: bool=false) -> void:
	Media._compact_action(button, active, primary)

static func _day_heading(ui,parent: Control,row: Dictionary,lead: bool=false) -> void:
	Feed._day_heading(ui, parent, row, lead)

static func _preview(ui, parent: Control, row: Dictionary) -> void:
	Feed._preview(ui, parent, row)

static func _row_height(row: Dictionary) -> int:
	return Feed._row_height(row)

static func _feed_row(ui,parent: Control,preview: Control,row: Dictionary,group: ButtonGroup,selected: bool) -> void:
	Feed._feed_row(ui, parent, preview, row, group, selected)

static func _choose_filter(ui,key: String) -> void:
	Feed._choose_filter(ui, key)

static func _short_filter(ui,key: String) -> String:
	return Feed._short_filter(ui, key)

static func _filter_menu(ui,parent: Control,id: String,caption: String,keys: Array,selected: String) -> void:
	Feed._filter_menu(ui, parent, id, caption, keys, selected)

static func _masthead(ui,root: Control,width: float) -> void:
	Feed._masthead(ui, root, width)

static func _section_note(ui,filter: String) -> String:
	return Feed._section_note(ui, filter)
