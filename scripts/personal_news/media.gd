extends "res://scripts/personal_news/kit.gd"

const Decision = preload("res://scripts/decision_ui.gd")

static func _post_entry(row: Dictionary) -> Dictionary:
	var data := _dict(row.get("data"))
	var entry := {"profile_match_id":str(data.get("profile_match_id","")),"prehistory_id":str(data.get("prehistory_id",""))}
	# Cross-check fields when the publication actually retained them.
	for key in ["map","score","kills","deaths","assists"]:
		if data.has(key) and str(data[key])!="": entry[key]=data[key]
	var frozen := Event.match_card(_dict(data.get("news_match")))
	if not frozen.is_empty(): entry["news_match"]=frozen
	return entry

static func _post_match(ui,row: Dictionary) -> Dictionary:
	if row["source"] not in ["NPC_POST","STREAM_POST"]: return {}
	var entry := _post_entry(row)
	if entry["profile_match_id"].is_empty() and entry["prehistory_id"].is_empty(): return {}
	return MatchArchive.resolve(ui.career,str(row["id"]),entry)

static func _open_pro_reaction(ui,row: Dictionary,dialog: Window=null) -> void:
	if ui.match_busy or ui.activity_busy or ui.planner_running: return
	var original := Data.reaction_match(ui.career,row)
	if original.is_empty(): return
	if is_instance_valid(dialog):
		dialog.hide()
		dialog.queue_free()
	_read_story(ui,original)

static func _open_post_match(ui,row: Dictionary) -> void:
	if ui.match_busy or ui.activity_busy or ui.planner_running: return
	if _post_match(ui,row).is_empty(): return
	var entry := _post_entry(row)
	preload("res://scripts/profile_match_details_ui.gd").open(ui,{"id":str(row["id"]),"name":str(row["person"])},entry)

static func _open_match_review(ui,row: Dictionary) -> void:
	if ui.match_busy or ui.activity_busy or ui.planner_running or not Data.can_review_match(ui.career,row): return
	ui._open_previous_room()
	if ui.active_page=="FACEIT" and ui.room_open: ui._select_page_section("ANALYSIS")

static func _open_mail(ui, id: int) -> void:
	if ui.match_busy or ui.activity_busy or ui.planner_running: return
	ui._open_career_page("INBOX")
	if ui.active_page == "INBOX": ui._mail_open(id)

static func _persist(ui) -> void:
	var saves := ui.get_node_or_null("/root/SaveManager") as Node
	var ok := saves != null and bool(saves.call("stage_career",ui.career))
	ui.set_meta("news_notice","" if ok else _t(ui,"Не удалось обновить настройки новостей.","Could not update news preferences."))

static func _event_line(_ui,parent: Control,value: String,size: int=14) -> void:
	if value.strip_edges().is_empty(): return
	var label := Label.new()
	label.text=value
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",maxi(17,size))
	label.add_theme_font_override("font",UI.TextReadability.overlay_font(size>=22))
	label.add_theme_color_override("font_color",Decision.SUB if size<15 else Decision.TEXT)
	parent.add_child(label)

static func _reader_header(ui,content:Control,row:Dictionary) -> void:
	var meta:=Desk.h(content,12)
	var section:=Desk.line(meta,"LINK   /   "+_category(ui,str(row.get("category","SCENE"))),17,Desk.ACCENT)
	section.add_theme_font_override("font",UI.TextReadability.overlay_font(true))
	if int(row.get("day",0))>0:
		Desk.line(meta,_t(ui,"День %d","Day %d")%int(row["day"]),17,Decision.SUB,false)
	_event_line(ui,content,_title(ui,row),27)
	if row["source"] in ["NPC_POST","STREAM_POST"]: _audience_label(ui,content,str(row.get("id","")))
	var rule:=ColorRect.new()
	rule.color=Desk.LINE
	rule.custom_minimum_size.y=1
	content.add_child(rule)
	_event_line(ui,content,_detail(ui,row),20)

static func _event_table(parent: Control,headers: Array,rows: Array) -> void:
	var tree := Tree.new()
	tree.name="NewsEventTable"
	tree.columns=headers.size()
	tree.hide_root=true
	tree.column_titles_visible=true
	tree.hide_folding=true
	tree.add_theme_constant_override("v_separation",7)
	tree.add_theme_font_override("font",UI.TextReadability.overlay_font())
	tree.add_theme_font_override("title_button_font",UI.TextReadability.overlay_font(true))
	tree.add_theme_font_size_override("font_size",18)
	tree.add_theme_font_size_override("title_button_font_size",17)
	tree.add_theme_color_override("font_color",Decision.TEXT)
	tree.add_theme_color_override("title_button_color",Desk.ACCENT)
	tree.add_theme_stylebox_override("panel",Desk.box(Desk.WELL,Desk.LINE,9,7,8))
	var header:=Desk.box(Desk.LIFT,Desk.LINE,6,6,4)
	for state in ["title_button_normal","title_button_hover","title_button_pressed"]:
		tree.add_theme_stylebox_override(state,header)
	# Keep short tables visible in full, even with the larger small-screen type.
	var row_height := ceili(tree.get_theme_font("font").get_height(19))+15
	tree.custom_minimum_size.y=60.0+maxi(1,rows.size())*row_height
	tree.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for i in range(headers.size()):
		tree.set_column_title(i,str(headers[i]))
		tree.set_column_expand(i,i==0)
		var width:=150 if i==0 else 108
		if i>0:
			var face:=tree.get_theme_font("font")
			for values in rows:
				if values.size()>i:
					width=maxi(width,ceili(face.get_string_size(str(values[i]),HORIZONTAL_ALIGNMENT_LEFT,-1,19).x)+28)
		tree.set_column_custom_minimum_width(i,width)
	var head := tree.create_item()
	for values in rows:
		var item := tree.create_item(head)
		for i in range(mini(values.size(),headers.size())):
			item.set_text(i,str(values[i]))
			item.set_tooltip_text(i,str(values[i]))
	parent.add_child(tree)

# Wrapped labels only have their real height after layout. Fit the window
# after two frames; measuring before popup overestimates text height.
static func _fit_match_dialog(dialog: Window,scroll: ScrollContainer,content: Control,max_height: float) -> void:
	var tree := dialog.get_tree()
	await tree.process_frame
	await tree.process_frame
	if not is_instance_valid(dialog) or not dialog.visible or not is_instance_valid(scroll) or not is_instance_valid(content): return
	scroll.custom_minimum_size.y=minf(content.get_combined_minimum_size().y+8.0,max_height)
	await tree.process_frame
	if not is_instance_valid(dialog) or not dialog.visible: return
	dialog.reset_size()
	dialog.move_to_center()

# News links point to the public LINK identity, not a career subtab.
static func _has_public_profile(ui,id: String) -> bool:
	if id.is_empty() or id.begins_with("npc_alt_"): return false
	var person := World.profile(ui.career,id)
	return not person.is_empty() and not bool(person.get("is_alias",false))

static func _open_news_profile(ui,id: String,dialog: Window=null) -> void:
	if not _has_public_profile(ui,id) or ui.match_busy or ui.activity_busy or ui.planner_running or ui.dm_waiting or ui.room_open or ui.role_selecting: return
	if is_instance_valid(dialog):
		dialog.hide()
		dialog.queue_free()
	ui.set_meta("news_link_return",id)
	ui._open_link_identity(id)

static func _show_author(ui,id: String,dialog: Window=null) -> void:
	if id.is_empty() or ui.match_busy or ui.activity_busy or ui.planner_running: return
	if is_instance_valid(dialog):
		dialog.hide()
		dialog.queue_free()
	ui.set_meta("news_filter","STREAMERS")
	ui.set_meta("news_author",id)
	ui.set_meta("news_post_kind","ALL")
	ui.set_meta("news_query","")
	ui.set_meta("news_period",0)
	ui.set_meta("news_page",0)
	ui.set_meta("news_selected","")
	ui._show_page("NEWS")

static func _clear_author(ui) -> void:
	ui.set_meta("news_author","")
	ui.set_meta("news_page",0)
	ui.set_meta("news_selected","")
	ui._show_page("NEWS")

static func _comment_section(ui,parent: Control,row: Dictionary,dialog: Window=null) -> void:
	if row["source"] not in ["NPC_POST","STREAM_POST"]: return
	var replies := _array(row.get("comments"))
	# Empty discussions belong in the article, not in every feed preview.
	if replies.is_empty() and dialog==null: return
	var panel := _compact_card(parent)
	panel.name="NewsDiscussion"
	panel.add_child(ui._label(_t(ui,"ОБСУЖДЕНИЕ · %d","DISCUSSION · %d")%replies.size(),12,Color("#c49bff"),true))
	if replies.is_empty():
		var empty: Label=ui._label(_t(ui,"Пока никто не ответил.","No replies yet."),12,Design.MUTED,false)
		empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		panel.add_child(empty)
		return
	for reply in replies:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation",8)
		panel.add_child(line)
		var author := {"id":str(reply["id"]),"profile":bool(reply.get("profile",false)),"source":"STREAM_POST","category":"SCENE","data":{}}
		line.add_child(_thumb(ui,author,Vector2(36,36)))
		var copy := VBoxContainer.new()
		copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		copy.add_theme_constant_override("separation",2)
		line.add_child(copy)
		var heading := HFlowContainer.new()
		copy.add_child(heading)
		if bool(reply.get("profile",false)) and _has_public_profile(ui,str(reply["id"])):
			var id := str(reply["id"])
			var button: Button=ui._button(str(reply["name"]),_open_news_profile.bind(ui,id,dialog),false)
			_compact_action(button)
			button.add_theme_color_override("font_color",Color("#c49bff"))
			heading.add_child(button)
		else:
			heading.add_child(ui._label(str(reply["name"]),12,Color("#c49bff"),true))
		heading.add_child(ui._label(_t(ui,"День %d","Day %d")%int(reply["day"]),11,Design.MUTED,false))
		if str(reply.get("kind",""))=="DISCUSS":
			heading.add_child(ui._label(_t(ui,"Дискуссия","Discussion"),11,Color("#e4ae72"),false))
		var message: Label=ui._label(str(reply["text"] if ui.ui_language=="ru" else reply["text_en"]),13,ui.TEXT,false)
		message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		copy.add_child(message)

static func _match_dialog_theme() -> Theme:
	var skin := FaceitTheme.platform_theme().duplicate() as Theme
	var navy := Color("#0b1422")
	var edge := Color("#29435e")
	for kind in ["Window","AcceptDialog"]:
		for item in ["embedded_border","embedded_unfocused_border"]:
			var original := skin.get_stylebox(item,kind)
			if original is StyleBoxFlat:
				var frame := original.duplicate() as StyleBoxFlat
				frame.bg_color=navy
				frame.border_color=edge
				skin.set_stylebox(item,kind,frame)
		skin.set_color("title_color",kind,Color("#dceafa"))
	skin.set_stylebox("panel","AcceptDialog",UI.surface(navy,edge,6))
	for kind in ["HScrollBar","VScrollBar"]:
		skin.set_stylebox("scroll",kind,UI.surface(navy,navy,3))
		skin.set_stylebox("grabber",kind,UI.surface(Color("#29435e"),Color("#29435e"),3))
		skin.set_stylebox("grabber_highlight",kind,UI.surface(Color("#466b8e"),Color("#466b8e"),3))
		skin.set_stylebox("grabber_pressed",kind,UI.surface(Color("#ff641d"),Color("#ff641d"),3))
	return skin

static func _read_story(ui,row: Dictionary) -> void:
	if ui.match_busy or ui.activity_busy or ui.planner_running: return
	var role_dialog := ui.get_node_or_null("PlayerRoleChoice") as Window
	if is_instance_valid(role_dialog) and role_dialog.visible: return
	var existing := ui.get_node_or_null("NewsEventDialog") as Window
	if is_instance_valid(existing):
		if existing.visible or not existing.is_queued_for_deletion(): return
		# Closed dialogs can remain children until the end of the frame.
		ui.remove_child(existing)
	Data.mark_read(ui.career,[row])
	_persist(ui)
	if row["source"]=="CS_UPDATE":
		ui.cs_update_tab="NOTES"
		ui.cs_update_serial=int(row["data"]["serial"])
		ui._open_career_page("CS_UPDATES")
		return
	var dialog := AcceptDialog.new()
	dialog.name="NewsEventDialog"
	dialog.title=_t(ui,"Событие карьеры","Career event")
	dialog.theme=Design.page_theme()
	dialog.ok_button_text=_t(ui,"Назад к новостям","Back to news")
	var match_event := str(row["source"]) in ["MATCH","NPC_MATCH","RIVAL"]
	var has_match_room := false
	var cup_event := str(row["source"])=="CUP"
	var pro_event := str(row["source"])=="PRO_RECORD"
	if cup_event: dialog.title=_t(ui,"Результаты турнира","Tournament results")
	var viewport: Vector2=ui.get_viewport_rect().size
	var pro_board:=Data._pro_board(_array(row["data"].get("pro_board"))) if pro_event else []
	var m: Dictionary=row["data"]
	var source := str(row["source"])
	var focus := str(row.get("id","you")) if source=="NPC_MATCH" else "you"
	var card: Dictionary={}
	if match_event:
		var entry:=_post_entry(row)
		card=MatchArchive.resolve(ui.career,focus,entry) if not entry["profile_match_id"].is_empty() or not entry["prehistory_id"].is_empty() else {}
		if card.is_empty(): card=Event.match_card(_dict(m.get("news_match")))
		if card.is_empty() and Data.can_review_match(ui.career,row): card=Event.match_card(_dict(ui.career.get("last_match")))
		if card.is_empty() and source=="NPC_MATCH": card=Event.legacy_match(ui.career,row)
	var article:=card.is_empty() and not cup_event and pro_board.is_empty()
	var content_width := maxf(280.0,minf(740.0 if article else 1120.0,viewport.x-96.0))
	var scroll := ScrollContainer.new()
	scroll.name="NewsEventScroll"
	scroll.custom_minimum_size=Vector2(content_width,minf(410.0 if match_event and content_width>=800.0 else (720.0 if pro_event else (560.0 if match_event else 490.0)),maxf(220.0,viewport.y-120.0)))
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",6 if match_event else 7)
	scroll.add_child(content)
	if article:
		content.add_theme_constant_override("separation",14)
		_reader_header(ui,content,row)
	elif not cup_event:
		_event_line(ui,content,_title(ui,row),22)
		if int(row.get("day",0))>0: _event_line(ui,content,_t(ui,"День %d","Day %d")%int(row["day"]),12)
		_event_line(ui,content,_detail(ui,row),15)
	if match_event:
		if not card.is_empty():
			dialog.theme=_match_dialog_theme()
			has_match_room=true
			dialog.title=_t(ui,"FACEIT · Архив матча","FACEIT · Match archive")
			var review := Callable()
			if Data.can_review_match(ui.career,row): review=func(): dialog.hide(); dialog.queue_free(); _open_match_review(ui,row)
			dialog.set_meta("news_archive_context",{"card":card,"entry":_post_entry(row)})
			MatchBoard.build_room(ui,dialog,content,card,focus,content_width,review)
			# The demo action exists only when the actual round log is available.
			for tab_name in ["NewsMatchRoomTab","NewsMatchStatsTab"]:
				var tab := content.find_child(tab_name,true,false) as Button
				if tab!=null:
					tab.pressed.connect(_fit_match_dialog.bind(dialog,scroll,content,maxf(200.0,viewport.y-120.0)))
		else:
			var stats := []
			var names := {"kills":_t(ui,"Убийства","Kills"),"deaths":_t(ui,"Смерти","Deaths"),"assists":_t(ui,"Помощь","Assists"),"rating":_t(ui,"Рейтинг","Rating"),"rounds":_t(ui,"Раунды","Rounds"),"adr":"ADR","headshots":_t(ui,"Хедшоты","Headshots"),"elo_delta":"ELO"}
			for key in names:
				if m.has(key): stats.append([names[key],m[key]])
			if not stats.is_empty(): _event_table(content,[_t(ui,"Показатель","Stat"),_t(ui,"Значение","Value")],stats)
			_event_line(ui,content,_t(ui,"Старое событие: сохранён только индивидуальный результат. Полная таблица недоступна.","Legacy event: only the individual result was retained. Full scoreboard unavailable."),12)
	elif source=="PRO_RECORD":
		if pro_board.is_empty():
			_event_line(ui,content,_t(ui,"Полная таблица недоступна для этой записи.","Full scoreboard unavailable for this entry."),12)
		else:
			_pro_scoreboard(ui,dialog,content,m,pro_board,str(row.get("id","")),content_width)
	elif source=="AIM_MONTH":
		var podium: Array = []
		for p in _array(m.get("podium")):
			if p is Dictionary:
				podium.append(["#%d  %s"%[podium.size()+1,p.get("name","")],p.get("elo",0),p.get("played",0),p.get("wins",0),"$%d"%int(p.get("prize",0))])
		if not podium.is_empty(): _event_table(content,[_t(ui,"Игрок","Player"),"ELO",_t(ui,"Матчи","Maps"),"Победы",_t(ui,"Приз","Prize")],podium)
	elif source=="CUP":
		var series := Event.cup_card({"matches":m.get("series",[])})
		if series.is_empty():
			for raw in _array(_dict(ui.career.get("tournaments")).get("archive")):
				if not raw is Dictionary: continue
				var key := "cup:%s:%d:%d"%[raw.get("tier",""),int(raw.get("edition",-1)),int(raw.get("start",-1))]
				if key==row["key"]: series=Event.cup_card(raw); break
		CupBoard.build(content,m,series,int(row.get("day",0)),ui.ui_language=="ru",content_width)
	elif source=="YEAR":
		var top := Event.year_card(m.get("top",[]))
		if top.is_empty():
			var years := _dict(_dict(ui.career.get("annual_awards")).get("years"))
			for raw in years.values():
				if raw is Dictionary and int(raw.get("year",-1))==int(m["year"]): top=Event.year_card(raw.get("top",[])); break
		var rows := []
		for p in top: rows.append(["#%d  %s"%[p["rank"],p["name"]],"%.2f"%float(p["rating"]) if p.has("rating") else "—"])
		if not rows.is_empty(): _event_table(content,[_t(ui,"Игрок","Player"),"RTG"],rows)
	elif source=="TRANSFER" and str(m.get("kind",""))=="TRANSFER" and int(m.get("fee",0))>0:
		_event_line(ui,content,_t(ui,"Сумма трансфера: $%d","Transfer fee: $%d")%int(m["fee"]))
	if source in ["NPC_POST","STREAM_POST"]:
		_attachment(ui,content,row,Data.reaction_match(ui.career,row),_post_match(ui,row),dialog)
	_comment_section(ui,content,row,dialog)
	if source=="STREAM_POST":
		_event_line(ui,content,_t(ui,"Вымышленная публикация NPC, не реальная цитата.","Fictional NPC publication, not a real-world quote."),12)
	else:
		_event_line(ui,content,_t(ui,"Источник: сохранённое событие игрового мира.","Source: recorded simulation event."),12)
	var actions := _flow(content,"NewsArticleActions",10,8)
	if not has_match_room and Data.can_review_match(ui.career,row):
		actions.add_child(ui._button(_t(ui,"Разбор раундов →","Round review →"),func(): dialog.hide(); dialog.queue_free(); _open_match_review(ui,row),true))
	if source=="MAIL" and not bool(row.get("mail_missing",false)):
		actions.add_child(ui._button(_t(ui,"Открыть письмо →","Open mail →"),func(): dialog.hide(); dialog.queue_free(); _open_mail(ui,int(m["id"])),false))
	if source=="MUSEUM":
		actions.add_child(ui._button(_t(ui,"Открыть музей →","Open museum →"),func(): dialog.hide(); dialog.queue_free(); ui.set_meta("cyber_career_tab","MUSEUM"); ui._open_career_page("CAREER"),false))
	if bool(row.get("profile",false)) and _has_public_profile(ui,str(row.get("id",""))):
		actions.add_child(ui._button(_t(ui,"Профиль LINK →","LINK profile →"),_open_news_profile.bind(ui,str(row["id"]),dialog),false))
	if source in ["NPC_POST","STREAM_POST"]:
		actions.add_child(ui._button(_t(ui,"Все публикации автора","All author posts"),_show_author.bind(ui,str(row["id"]),dialog),false))
	actions.visible=actions.get_child_count()>0
	for button:Button in actions.get_children():
		Decision.action(button,Desk.ACCENT,false)
		button.clip_text=false
		button.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		button.add_theme_font_size_override("font_size",18)
	var close := func():
		dialog.hide()
		dialog.queue_free()
	dialog.confirmed.connect(close)
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	ui.add_child(dialog)
	var back := dialog.get_ok_button()
	if article:
		Decision._shell(dialog,Desk.ACCENT)
	else:
		Decision.action(back,Color("#ff641d") if match_event else Design.CYAN,false)
	back.custom_minimum_size=Vector2(236,48)
	back.add_theme_font_size_override("font_size",18)
	back.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	scroll.follow_focus=true
	dialog.popup_centered()
	_fit_match_dialog(dialog,scroll,content,maxf(200.0,viewport.y-170.0))
	ui._show_page("NEWS")

static func _save_story(ui,row: Dictionary) -> void:
	if ui.match_busy or ui.activity_busy or ui.planner_running: return
	if Data.toggle_saved(ui.career,row): _persist(ui)
	else: ui.set_meta("news_notice",_t(ui,"Лимит сохранённых новостей — 50.","Saved stories limit: 50."))
	ui._show_page("NEWS")

static func _news_color(row: Dictionary) -> Color:
	match Data.topic(row):
		"STREAMERS": return Color("#c49bff")
		"FACEIT_RECORDS": return Color("#ff954c")
		"PRO_RECORDS": return Color("#6ed9e7")
		"DM_RECORDS": return Color("#f28a8f")
		"AIM_NEWS": return Color("#b5e477")
		"TRANSFERS": return Color("#e5c27b")
		"PERSONAL": return Color("#c0f36b")
		"CONTACTS": return Color("#83c8ff")
		"UPDATES": return Color("#ba9bea")
		_: return Color("#e4ae72")

static func _stamp(ui,row: Dictionary) -> String:
	var day := int(row.get("day",0))
	if day>0:
		var age := int(ui.career.get("day",1))-day
		if age==0: return _t(ui,"Сегодня","Today")
		if age==1: return _t(ui,"Вчера","Yesterday")
		return _t(ui,"День %d","Day %d")%day
	if row["source"]=="YEAR": return str(row["data"].get("year",""))
	return _t(ui,"Без даты","Undated")

static func _thumb(ui,row: Dictionary,dimensions: Vector2) -> Control:
	var tex: Texture2D = null
	if bool(row.get("profile",false)): tex = Art.portrait(str(row.get("id","")))
	elif row["source"] in ["MATCH","NPC_MATCH","RIVAL","PRO_RECORD","AIM_RECORD"] and row["data"].has("map"):
		tex = Art.map_art(str(row["data"]["map"]))
	if tex!=null: return Art.view(tex,dimensions)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = dimensions
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",Desk.box(Desk.WELL,Desk.LINE,0,0,8))
	var glyphs := {"MATCH":"CS","NPC_MATCH":"CS","RIVAL":"VS","MAIL":"@","DM":"DM","TRANSFER":"↔","CUP":"★","YEAR":"#","MUSEUM":"★","CS_UPDATE":"CS","PRO_RECORD":"PRO","DM_RECORD":"DM","AIM_RECORD":"AIM","AIM_MONTH":"★"}
	var glyph: Label = ui._label(str(glyphs.get(row["source"],"ECS")),18,_news_color(row),true)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(glyph)
	return panel

static func _preview_metrics(ui,parent: Control,row: Dictionary) -> void:
	var data: Dictionary = row["data"]
	var entries: Array = []
	match str(row["source"]):
		"MATCH","NPC_MATCH","RIVAL":
			for pair in [["kills","K"],["deaths","D"],["assists","A"]]:
				if data.has(pair[0]): entries.append([pair[1],str(int(data[pair[0]]))])
		"DM":
			for pair in [["days",_t(ui,"Дни","Days")],["wins",_t(ui,"Победы","Wins")],["losses",_t(ui,"Поражения","Losses")]]:
				if data.has(pair[0]): entries.append([pair[1],str(int(data[pair[0]]))])
		"NPC_POST","STREAM_POST":
			if str(row.get("id",""))=="you" and data.has("ovr"): entries.append(["OVR","%.1f"%float(data["ovr"])])
			if data.has("elo"): entries.append(["ELO",str(int(data["elo"]))])
			if data.has("kills"): entries.append(["K",str(int(data["kills"]))])
		"PRO_RECORD":
			entries.append(["RTG","%.2f"%float(data["rating"])])
			for pair in [["kills","K"],["deaths","D"],["assists","A"]]:
				if data.has(pair[0]): entries.append([pair[1],str(int(data[pair[0]]))])
		"DM_RECORD":
			for pair in [["kills","K"],["deaths","D"],["minutes",_t(ui,"Мин","Min")],["points",_t(ui,"Очки","Points")]]:
				if data.has(pair[0]): entries.append([pair[1],str(int(data[pair[0]]))])
		"AIM_MONTH":
			entries.append(["ELO",str(int(data["elo"]))])
			entries.append([_t(ui,"Матчи","Matches"),str(int(data["played"]))])
			entries.append([_t(ui,"Победы","Wins"),str(int(data["wins"]))])
		"AIM_RECORD":
			entries.append([_t(ui,"Счёт","Score"),"%d:%d"%[int(data["score"]),int(data["against"])]])
			entries.append([_t(ui,"Режим","Mode"),str(data["mode"])])
		"CS_UPDATE": entries.append([_t(ui,"Изменений","Changes"),str(int(data.get("changes_count",0)))])
		"YEAR": entries.append([_t(ui,"Место","Rank"),"#%d"%int(data.get("rank",0))])
		"CUP":
			if not str(data.get("tier","")).is_empty(): entries.append([_t(ui,"Уровень","Tier"),str(data["tier"])])
			if data.has("rating") and float(data["rating"])>0: entries.append(["MVP RTG","%.2f"%float(data["rating"])])
	if entries.is_empty(): return
	var metrics := HFlowContainer.new()
	metrics.add_theme_constant_override("h_separation",6)
	parent.add_child(metrics)
	for pair in entries:
		var cell := PanelContainer.new()
		cell.custom_minimum_size.x = 62
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var metric_skin := Desk.box(Desk.WELL.lerp(_news_color(row),0.045),Desk.LINE,8,5,8)
		cell.add_theme_stylebox_override("panel",metric_skin)
		metrics.add_child(cell)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation",0)
		cell.add_child(column)
		var value: Label = ui._label(pair[1],19,_news_color(row),true)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(value)
		var caption: Label = ui._label(pair[0],12,Desk.DIM,false)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(caption)

static func _audience_label(ui,parent: Control,id: String) -> void:
	var value := Audience.caption(id,ui.ui_language=="ru")
	if value.is_empty(): return
	var label: Label=ui._label(value,12,Audience.tint(id),true)
	label.name="NewsAudienceReference"
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.tooltip_text=Audience.tooltip(id,ui.ui_language=="ru")
	parent.add_child(label)

# Directory pages are intentionally bounded: do not instantiate all portraits
# on every search, and keep platform-specific figures clearly identified.
static func _audience_card(ui,parent: Control,row: Dictionary,dialog: Window,profiles: Dictionary) -> void:
	var id := str(row["id"])
	var tint := Audience.tint(id)
	var card := _compact_card(parent)
	var frame := card.get_parent().get_parent() as PanelContainer
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.custom_minimum_size.x=238
	var skin := UI.surface(Color("#101e2e").lerp(tint,0.07),Color("#30465e").lerp(tint,0.45),7)
	skin.border_width_left=3
	frame.add_theme_stylebox_override("panel",skin)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation",8)
	card.add_child(top)
	top.add_child(_thumb(ui,{"id":id,"profile":true,"source":"STREAM_POST","category":"SCENE","data":{}},Vector2(48,48)))
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(copy)
	var nick: Label=ui._label(str(row["name"]),16,ui.TEXT,true)
	nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	copy.add_child(nick)
	var kind: String=_t(ui,"ИГРОВАЯ ОЦЕНКА","GAME ESTIMATE") if bool(row["estimated"]) else str(row["platform"]).to_upper()
	copy.add_child(ui._label(kind,11,tint,true))
	var line := HBoxContainer.new()
	card.add_child(line)
	var value: Label=ui._label("≈ "+Audience.compact(int(row["count"]),ui.ui_language=="ru"),23,tint,true)
	value.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	value.tooltip_text=Audience.tooltip(id,ui.ui_language=="ru")
	line.add_child(value)
	if profiles.has(id) and _has_public_profile(ui,id):
		var profile: Button=ui._button(_t(ui,"Профиль LINK ↗","LINK profile ↗"),_open_news_profile.bind(ui,id,dialog),false)
		_compact_action(profile)
		profile.clip_text=false
		profile.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		profile.custom_minimum_size.y=37
		line.add_child(profile)
	var note_text: String=_t(ui,"Не подтверждено вне игры","Not verified outside game") if bool(row["estimated"]) else _t(ui,"Публичная аудитория","Public audience")
	var note: Label=ui._label(note_text,11,Design.MUTED,false)
	note.tooltip_text=Audience.tooltip(id,ui.ui_language=="ru")
	card.add_child(note)
	var posts: Button=ui._button(_t(ui,"Публикации →","Posts →"),_show_author.bind(ui,id,dialog),false)
	_compact_action(posts)
	posts.custom_minimum_size.y=39
	card.add_child(posts)

static func _open_audience(ui) -> void:
	if ui.match_busy or ui.activity_busy or ui.planner_running: return
	if is_instance_valid(ui.get_node_or_null("NewsAudienceDialog")): return
	var dialog := AcceptDialog.new()
	dialog.name="NewsAudienceDialog"
	dialog.title=_t(ui,"Аудитория стримеров","Streamer audience")
	dialog.theme=Design.page_theme()
	dialog.ok_button_text=_t(ui,"Назад","Back")
	var viewport: Vector2=ui.get_viewport_rect().size
	var extent := clampf(viewport.x-100.0,280.0,1640.0)
	var body := VBoxContainer.new()
	body.custom_minimum_size.x=extent
	body.size.x=extent
	body.add_theme_constant_override("separation",10)
	dialog.add_child(body)
	var all := Audience.rows()
	var profiles := {}
	for raw in _array(ui.career.get("faceit_players")):
		if raw is Dictionary: profiles[str(raw.get("id",""))]=true
	for id in _dict(_dict(ui.career.get("npc_generations")).get("retired")): profiles[str(id)]=true
	var known := 0
	for row in all: known+=int(not bool(row["estimated"]))
	Desk.line(body,"LINK   /   "+dialog.title.to_upper(),21,Desk.ACCENT).add_theme_font_override("font",UI.TextReadability.overlay_font(true))
	var intro: Label=ui._label(_t(ui,"%d публичных ориентиров · %d игровых оценок. Числа фиксированы; площадки не суммируются.","%d public references · %d game estimates. Counts are fixed; platforms are not combined.")%[known,all.size()-known],12,Design.MUTED,false)
	intro.size.x=extent
	intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(intro)
	var bar := HFlowContainer.new()
	body.add_child(bar)
	var search := LineEdit.new()
	search.placeholder_text=_t(ui,"Найти стримера…","Find a streamer…")
	search.custom_minimum_size=Vector2(170,44)
	search.clear_button_enabled=true
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(search)
	var filter := OptionButton.new()
	var keys := ["ALL","Twitch","Kick","YouTube","Telegram","GAME"]
	for key in keys:
		filter.add_item(_t(ui,"Все площадки","All platforms") if key=="ALL" else (_t(ui,"Игровые оценки","Game estimates") if key=="GAME" else key))
	filter.custom_minimum_size=Vector2(238,44)
	bar.add_child(filter)
	var nav := HBoxContainer.new()
	body.add_child(nav)
	var prev := Button.new()
	prev.text="‹ Назад"
	_compact_action(prev)
	nav.add_child(prev)
	var status: Label=ui._label("",12,Design.MUTED,true)
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(status)
	var next := Button.new()
	next.text="Далее ›"
	_compact_action(next)
	nav.add_child(next)
	for arrow in [prev,next]:
		arrow.custom_minimum_size=Vector2(128,39)
	# Search and paging remain reachable while the list scrolls.
	var scroll:=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y=clampf(viewport.y-356.0,180.0,648.0)
	body.add_child(scroll)
	var grid := GridContainer.new()
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var columns:=clampi(floori(extent/390.0),1,4)
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	scroll.add_child(grid)
	var page := {"index":0}
	var render := func():
		scroll.scroll_vertical=0
		for child in grid.get_children():
			grid.remove_child(child)
			child.queue_free()
		var matches: Array=[]
		var query := search.text.strip_edges().to_lower()
		var selected: String=keys[filter.selected]
		for row in all:
			if selected!="ALL" and row["platform"]!=selected: continue
			if not query.is_empty() and not str(row["name"]).to_lower().contains(query): continue
			matches.append(row)
		var pages := maxi(1,ceili(float(matches.size())/12.0))
		page["index"]=clampi(int(page["index"]),0,pages-1)
		status.text=_t(ui,"%d авторов · %d / %d","%d creators · %d / %d")%[matches.size(),int(page["index"])+1,pages]
		prev.disabled=int(page["index"])==0
		next.disabled=int(page["index"])>=pages-1
		grid.columns=1 if matches.is_empty() else columns
		grid.size_flags_vertical=Control.SIZE_EXPAND_FILL if matches.is_empty() else Control.SIZE_SHRINK_BEGIN
		for row in matches.slice(int(page["index"])*12,(int(page["index"])+1)*12):
			_audience_card(ui,grid,row,dialog,profiles)
		if matches.is_empty():
			var center:=CenterContainer.new()
			center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			center.size_flags_vertical=Control.SIZE_EXPAND_FILL
			grid.add_child(center)
			var empty:=_compact_card(center)
			empty.custom_minimum_size.x=minf(extent-24,440)
			empty.add_theme_constant_override("separation",14)
			var message:Label=ui._label("Ничего не найдено",20,Desk.TEXT,true)
			message.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			empty.add_child(message)
			var reset:=Button.new()
			reset.text="Сбросить фильтры"
			_compact_action(reset,true)
			reset.custom_minimum_size.y=42
			reset.pressed.connect(func():
				search.clear()
				filter.select(0)
				filter.item_selected.emit(0)
				search.grab_focus())
			empty.add_child(reset)
	search.text_changed.connect(func(_value: String): page["index"]=0; render.call())
	filter.item_selected.connect(func(_index: int): page["index"]=0; render.call())
	prev.pressed.connect(func(): page["index"]=int(page["index"])-1; render.call())
	next.pressed.connect(func(): page["index"]=int(page["index"])+1; render.call())
	render.call()
	var close := func():
		dialog.hide()
		dialog.queue_free()
	dialog.confirmed.connect(close)
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	ui.add_child(dialog)
	Decision._shell(dialog,Desk.ACCENT)
	dialog.get_ok_button().custom_minimum_size=Vector2(208,46)
	dialog.popup_centered()

# Attachment previews use recorded final scores only, never inferred teams,
# current ratings or new matches. Reuse resolved evidence for the action.
static func _attachment_team(ui,parent: Control,tag: String,won: bool) -> void:
	var col := TeamBackdrops.surface(parent,tag,4)
	col.add_theme_constant_override("separation",2)
	var logo := Art.view(Art.logo(tag),Vector2(36,36))
	logo.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	col.add_child(logo)
	var title: Label=ui._label(_club_name(ui,tag),13,GREEN if won else Design.MUTED,true)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	title.tooltip_text=title.text
	col.add_child(title)

static func _attachment(ui,parent: Control,row: Dictionary,pro: Dictionary,faceit: Dictionary,dialog: Window=null) -> void:
	if pro.is_empty() and faceit.is_empty(): return
	var professional := not pro.is_empty()
	var data := _dict(pro.get("data")) if professional else faceit
	var tint := Color("#70cbdc") if professional else Color("#ff954c")
	var panel := _compact_card(parent)
	panel.name="NewsMatchAttachment"
	var frame := panel.get_parent().get_parent() as PanelContainer
	frame.add_theme_stylebox_override("panel",Design.panel(tint,false))
	panel.add_child(ui._label(("PRO" if professional else "FACEIT")+"  ·  "+_t(ui,"ПРИКРЕПЛЁННЫЙ МАТЧ","ATTACHED MATCH"),12,tint,true))
	var artwork: Texture2D=Art.map_art(str(data.get("map","")))
	if artwork!=null:
		var banner := TextureRect.new()
		banner.name="NewsAttachmentMapArt"
		banner.texture=artwork
		banner.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		banner.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		banner.custom_minimum_size.y=68
		banner.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		banner.mouse_filter=Control.MOUSE_FILTER_IGNORE
		panel.add_child(banner)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",5)
	panel.add_child(line)
	var sa := int(data.get("score_a",0) if professional else data.get("our_score",-1))
	var sb := int(data.get("score_b",0) if professional else data.get("enemy_score",-1))
	if professional:
		_attachment_team(ui,line,str(data.get("team_a","")),sa>sb)
	else:
		var team_a: Label=ui._label(_t(ui,"Команда A","Team A"),13,GREEN if sa>sb else Design.MUTED,true)
		team_a.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		team_a.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		line.add_child(team_a)
	var center := VBoxContainer.new()
	center.add_theme_constant_override("separation",1)
	center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_child(center)
	var score: Label=ui._label("%d : %d"%[sa,sb],26,ui.TEXT,true)
	score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(score)
	var map_name := str(data.get("map",""))
	var map_label: Label=ui._label(map_name.capitalize(),13,tint,true)
	map_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(map_label)
	if professional:
		_attachment_team(ui,line,str(data.get("team_b","")),sb>sa)
	else:
		var team_b: Label=ui._label(_t(ui,"Команда B","Team B"),13,GREEN if sb>sa else Design.MUTED,true)
		team_b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		team_b.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		line.add_child(team_b)
	var stats := ""
	if professional:
		stats="%s  ·  %d/%d/%d  ·  %.2f RTG"%[pro.get("person",""),int(data.get("kills",0)),int(data.get("deaths",0)),int(data.get("assists",0)),float(data.get("rating",0))]
	else:
		var id := MatchArchive.recorded_id(faceit,str(row.get("id","")),_post_entry(row))
		for p in _array(faceit.get("scoreboard")):
			if p is Dictionary and str(p.get("id",""))==id:
				if p.has("kills") and p.has("deaths") and p.has("assists"):
					stats="%s  ·  %d/%d/%d"%[p.get("name",row.get("person","")),int(p["kills"]),int(p["deaths"]),int(p["assists"])]
				break
	if not stats.is_empty():
		var stat: Label=ui._label(stats,13,Design.MUTED,true)
		stat.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		stat.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(stat)
	var action: Callable
	if professional:
		action=_open_pro_reaction.bind(ui,row,dialog)
	else:
		action=func():
			if ui.match_busy or ui.activity_busy or ui.planner_running: return
			if _post_match(ui,row).is_empty(): return
			if is_instance_valid(dialog):
				dialog.hide()
				dialog.queue_free()
			_open_post_match(ui,row)
	var button: Button=ui._button(_t(ui,"Открыть таблицу матча →","Open scoreboard →"),action,true)
	button.name="NewsAttachedMatch"
	_compact_action(button,true)
	panel.add_child(button)

static func _surface(parent: Control, node_name: String, fill: Color=Desk.SURFACE, edge: Color=Desk.LINE, padding: int=12, gap: int=7) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name=node_name
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",Desk.box(fill,edge,padding,padding,11))
	parent.add_child(panel)
	return Desk.v(panel,gap)

static func _flow(parent: Control, node_name: String, horizontal: int=6, vertical: int=4) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.name=node_name
	flow.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation",horizontal)
	flow.add_theme_constant_override("v_separation",vertical)
	parent.add_child(flow)
	return flow

static func _type(ui,parent: Control,copy: String,px: int,ink: Color=Desk.TEXT,strong: bool=false,wrap: bool=false) -> Label:
	var label: Label=ui._label(copy,px,ink,strong)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	parent.add_child(label)
	return label

static func _tag(ui,parent: Control,copy: String,ink: Color) -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",Desk.box(Desk.WELL.lerp(ink,0.07),Desk.LINE.lerp(ink,0.30),8,3,7))
	parent.add_child(frame)
	_type(ui,frame,copy,12,ink,true)

# A smaller card shell for the newsroom; don't change other sites' spacing.
static func _compact_card(parent: Control) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin := Design.workspace_card("NEWS",Design.page_accent("NEWS"))
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,7)
	panel.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",5)
	margin.add_child(body)
	return body

# Fixed captions must participate in flow layout after LINK scales its fonts.
static func _filter_action(button: Button,active: bool=false) -> void:
	_compact_action(button,active)
	button.custom_minimum_size.y=42
	button.add_theme_font_override("font",UI.TextReadability.overlay_font(active))
	button.clip_text=false
	button.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	if button is MenuButton or button is OptionButton:
		button.flat=false
		Desk.menu_style(button.get_popup())

static func _compact_action(button: Button,active: bool=false,primary: bool=false) -> void:
	var fill := Desk.ACCENT if primary else (Color("#3a304f") if active else Desk.WELL)
	var edge := Desk.ACCENT if primary else (Color("#6b568a") if active else Desk.LINE)
	var ink := Color("#211833") if primary else Desk.TEXT
	button.custom_minimum_size.y=30
	button.add_theme_font_size_override("font_size",UI.TextReadability.CONTROL_TEXT)
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal",Desk.box(fill,edge,8,3,7))
	button.add_theme_stylebox_override("hover",Desk.box(fill.lightened(0.10),Desk.ACCENT,8,3,7))
	var pressed := Desk.box(fill.darkened(0.10) if primary else Color("#44355b"),Desk.ACCENT,8,3,7)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("hover_pressed",pressed)
	button.add_theme_stylebox_override("disabled",Desk.box(Desk.WELL,Desk.LINE,8,3,7))
	button.add_theme_stylebox_override("focus",Desk.box(Color.TRANSPARENT,Desk.ACCENT.lightened(0.35),8,3,7))
	for color_key in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		button.add_theme_color_override(color_key,ink)
	button.add_theme_color_override("font_disabled_color",Color("#817a90"))

# Professional map scoreboard: all numbers and sides come from the frozen event.
static func _pro_scoreboard(ui,dialog: Window,parent: Control,m: Dictionary,board: Array,focus: String,width: float) -> void:
	var cyan := Color("#70cbdc")
	var gold := Color("#edc47b")
	var green := Color("#94d8a1")
	var red := Color("#e18486")
	var muted := Color("#a5b6c8")
	var hero := CupBoard.surface(parent,cyan.darkened(0.35),Color("#142331"),12)
	CupBoard.text(hero,"PRO SCENE  /  "+str(m.get("name","")),16,cyan,true)
	var line := CupBoard.horizontal(hero,12)
	var sa := int(m.get("score_a",0))
	var sb := int(m.get("score_b",0))
	CupBoard.team(line,str(m.get("team_a","")),green if sa>sb else muted,48)
	var score := CupBoard.text(line,"%d : %d"%[sa,sb],36,gold)
	score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	CupBoard.team(line,str(m.get("team_b","")),green if sb>sa else muted,48)
	var map_row := CupBoard.horizontal(hero,10)
	var map_name := str(m.get("map",""))
	var preview := Art.view(Art.map_art(map_name),Vector2(112,52))
	preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	map_row.add_child(preview)
	var map_info := CupBoard.column(map_row)
	map_info.add_theme_constant_override("separation",2)
	CupBoard.text(map_info,map_name.to_upper(),19,cyan)
	CupBoard.text(map_info,_t(ui,"МАТЧ ЗАВЕРШЁН","MATCH FINISHED")+"  ·  "+_t(ui,"%d раундов","%d rounds")%(sa+sb),12,muted)
	var best: Array=board[0]
	for p in board:
		if float(p[9])>float(best[9]): best=p
	for side in [0,1]:
		var tag := str(m.get("team_a","") if side==0 else m.get("team_b",""))
		var won := sa>sb if side==0 else sb>sa
		var tint := green if won else (muted if sa==sb else red)
		var team := CupBoard.surface(parent,tint.darkened(0.55),Color("#14202d"),8)
		var head := CupBoard.horizontal(team)
		CupBoard.team(head,tag,tint,28)
		CupBoard.text(head,_t(ui,"ПОБЕДА","WIN") if won else (_t(ui,"НИЧЬЯ","DRAW") if sa==sb else _t(ui,"ПОРАЖЕНИЕ","LOSS")),13,tint)
		var rows: Array=board.filter(func(p): return int(p[2])==side)
		rows.sort_custom(func(a,b): return float(a[9])>float(b[9]))
		var grid := GridContainer.new()
		grid.columns=6
		grid.add_theme_constant_override("h_separation",4)
		grid.add_theme_constant_override("v_separation",3)
		team.add_child(grid)
		for caption in [_t(ui,"ИГРОК","PLAYER"),"K","D","A","RATING","★"]:
			var h := CupBoard.text(grid,caption,12,muted)
			h.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT if grid.get_child_count()==1 else HORIZONTAL_ALIGNMENT_CENTER
		for p in rows:
			var id := str(p[0])
			var award := "MVP" if id==str(best[0]) else ("TEAM MVP" if p==rows[0] else "")
			var tile := CupBoard.surface(grid,gold.darkened(0.45) if award=="MVP" else Color("#34485b"),Color("#243344") if id==focus else Color("#192837"),5)
			tile.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var player := CupBoard.horizontal(tile,6)
			if width>=600:
				player.add_child(Art.view(Art.account_avatar(ui.career,id),Vector2(34,34)))
			var nick: Button = ui._button(str(p[1]),_open_news_profile.bind(ui,id,dialog),false)
			nick.alignment=HORIZONTAL_ALIGNMENT_LEFT
			nick.add_theme_font_size_override("font_size",15)
			nick.add_theme_stylebox_override("normal",UI.surface(Color("#192837"),Color("#192837"),4))
			nick.add_theme_stylebox_override("hover",UI.surface(Color("#243e50"),cyan,4))
			nick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			nick.clip_text=true
			nick.disabled=not _has_public_profile(ui,id)
			player.add_child(nick)
			for index in [3,4,5,9]:
				var value := float(p[index])
				var ink := green if index==9 and value>=1.15 else (red if index==9 and value<0.85 else Color("#eef4fa"))
				var base := Color("#192837") if int(rows.find(p))%2==0 else Color("#142230")
				if index==9: base=base.lerp(ink,0.12)
				var cell := CupBoard.surface(grid,ink.darkened(0.65) if index==9 else Color("#293b4d"),base,5)
				var number := CupBoard.text(cell,"%.2f"%value if index==9 else str(int(value)),17,ink)
				number.custom_minimum_size.x=54 if index==9 else 30
				number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				number.size_flags_vertical=Control.SIZE_EXPAND_FILL
				number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			var award_slot := CenterContainer.new()
			award_slot.custom_minimum_size.x=104 if width>=760 else 48
			grid.add_child(award_slot)
			if not award.is_empty():
				if width>=760:
					load("res://scripts/match_mvp_badge.gd").make(award_slot,award,ui.ui_language=="ru")
				else:
					var mark := CupBoard.text(award_slot,"★" if award=="MVP" else "✦",18,gold if award=="MVP" else cyan)
					mark.tooltip_text=award
					mark.mouse_filter=Control.MOUSE_FILTER_PASS
