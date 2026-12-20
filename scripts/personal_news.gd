extends RefCounted

const ClubNames = preload("res://scripts/game_data.gd")
const Art = preload("res://scripts/visual_assets.gd")
const TeamBackdrops = preload("res://scripts/team_backdrops.gd")
const MailUI = preload("res://scripts/player_mail_ui.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Event = preload("res://scripts/news_event_snapshot.gd")
const CSUpdates = preload("res://scripts/cs_updates_ui.gd")
const FaceitTheme = preload("res://scripts/faceit_portal.gd")
const MatchBoard = preload("res://scripts/news_match_scoreboard.gd")
const CupBoard = preload("res://scripts/tournament_result_ui.gd")
const LIMIT := 60
const ORANGE := Color("#ff954c")
const GREEN := Color("#98dd91")

const Data = preload("res://scripts/personal_news_data.gd")
const Audience = preload("res://scripts/streamer_audience_reference.gd")
const Design = preload("res://scripts/cyber_design.gd")
const NewsArt = preload("res://scripts/ui_visuals.gd")
const Desk = preload("res://scripts/link_workspace_ui.gd")
const Icons = preload("res://scripts/link_visuals.gd")
const EDITORS_PICK := Color("#e0c58f")
const PAGE_SIZE := 10
const FEED_ROW_HEIGHT := 70
const FEED_GAP := 3
const TOPIC_FILTERS := ["STREAMERS","FACEIT_RECORDS","PRO_RECORDS","DM_RECORDS","AIM_NEWS","TRANSFERS","UPDATES"]
const SCOPE_FILTERS := ["PERSONAL","CONTACTS","SCENE","ALL"]
const JOURNAL_FILTERS := ["UNREAD","SAVED","ARCHIVE"]
const World = preload("res://scripts/faceit_world.gd")
const MatchArchive = preload("res://scripts/profile_match_archive.gd")

static func _dict(value: Variant) -> Dictionary:
	return Data._dict(value)

static func _array(value: Variant) -> Array:
	return Data._array(value)

static func primary(c: Dictionary) -> Dictionary:
	return Data.primary(c)

static func collect(c: Dictionary, category: String = "ALL") -> Array:
	return Data.collect(c,category)

static func _t(ui, ru: String, en: String) -> String:
	return ru if ui.ui_language == "ru" else en

# Keep stable club IDs in saved stories; translate them only for display.
static func _club_name(ui, tag: String) -> String:
	if tag.is_empty() or tag=="FREE":
		return _t(ui,"Свободный агент","Free agent")
	return ClubNames.club_display_name(tag)

static func _post_kind(ui,kind: String) -> String:
	match kind:
		"MATCH_RECAP": return _t(ui,"После матча","Match recap")
		"PRO_REACTION": return _t(ui,"Реакция на про-сцену","Pro scene reaction")
		"MEME": return _t(ui,"Мем","Meme")
		"PLAN": return _t(ui,"Планы","Plans")
		_: return _t(ui,"Мнение","Opinion")

static func _title(ui, row: Dictionary) -> String:
	var m: Dictionary = row["data"]
	match row["source"]:
		"MATCH":
			if int(row["milestone"]) > 0: return _t(ui,"Рубеж %d ELO преодолён","%d ELO milestone reached")%int(row["milestone"])
			if int(m["kills"]) >= 30: return _t(ui,"%d убийств в матче FACEIT","%d kills in a FACEIT match")%int(m["kills"])
			if int(m["number"]) == 1: return _t(ui,"Первый матч FACEIT","First FACEIT match")
			return _t(ui,"Победа на FACEIT","FACEIT victory") if bool(m.get("won",false)) else _t(ui,"Матч FACEIT завершён","FACEIT match completed")
		"NPC_POST": return _t(ui,"%s · Личная запись","%s · Personal post")%str(row["person"])
		"STREAM_POST": return "%s · %s"%[row["person"],_post_kind(ui,str(m.get("kind","")))]
		"PRO_RECORD": return _t(ui,"%s · %.2f рейтинга","%s · %.2f rating")%[row["person"],float(m["rating"])]
		"DM_RECORD": return _t(ui,"%s · победитель сезона DM","%s · DM season winner")%str(row["person"]) if m.get("kind")=="SEASON" else _t(ui,"%s · лидер по фрагам DM","%s · DM career kills leader")%str(row["person"])
		"AIM_MONTH": return _t(ui,"%s выиграл месячный ладдер AIM","%s won the monthly AIM ladder")%str(row["person"])
		"AIM_RECORD": return "%s  %d:%d  %s"%[row["person"],int(m["score"]),int(m["against"]),m["opponent"]]
		"NPC_MATCH": return _t(ui,"%s набил %d убийств на FACEIT","%s dropped %d kills on FACEIT")%[row["person"],int(m["kills"])]
		"CS_UPDATE": return "CS2 · "+CSUpdates.version(int(m["serial"]))+" — "+CSUpdates.title(ui,str(m["kind"]))
		"DM": return _t(ui,"Встречи на DM: %s","DM encounters: %s")%str(row["person"])
		"MUSEUM":
			var titles := {"FIRST_CONTRACT":["Первый профессиональный контракт","First pro contract"],"FIRST_TROPHY":["Первый командный трофей","First team trophy"],"FIRST_PRO_WIN":["Первая победа над про на FACEIT","First FACEIT win against a pro"],"WORLD_TOP20":["В топ-20 мира","World Top 20"],"MILLION":["Первый миллион заработан","First million earned"],"MAJOR":["Дебют на Major","Major debut"]}
			var pair: Array = titles.get(m.get("kind",""),["Достижение","Achievement"])
			return _t(ui,pair[0],pair[1])
		"RIVAL":
			var titles := {"REVENGE":["Реванш против %s","Revenge against %s"],"RESPECT":["%s отметил твою игру","%s acknowledged your play"],"TEASE":["%s подколол тебя после матча","%s teased you after the match"],"FAMILIAR":["Снова встретились с %s","Another encounter with %s"]}
			var pair: Array = titles.get(m.get("remark",""),["Матч против %s","Match against %s"])
			return _t(ui,pair[0],pair[1])%str(row["person"])
		"YEAR": return _t(ui,"%s — #%d в итогах %d года","%s — #%d in the %d rankings")%[m["name"],int(m["rank"]),int(m["year"])]
		"CUP": return _t(ui,"Твой трофей: %s","Your trophy: %s")%str(m["name"]) if bool(m.get("personal_win",false)) else _t(ui,"%s выиграла %s","%s won %s")%[_club_name(ui,str(m["champion"])),m["name"]]
		"MAIL": return MailUI.subject(ui,m)
		"TRANSFER":
			var person := str(row["person"])
			match str(m["kind"]):
				"SIGN": return _t(ui,"%s подписал контракт","%s signed a contract")%person
				"TRANSFER": return _t(ui,"%s сменил команду","%s transferred")%person
				"RELEASE": return _t(ui,"%s покинул команду","%s left the team")%person
				"RENEW": return _t(ui,"%s продлил контракт","%s renewed their contract")%person
				"RETIREMENT": return _t(ui,"%s завершил карьеру","%s retired")%person
	return UI.event_text(str(m.get("text","")),ui.ui_language)

static func _detail(ui, row: Dictionary) -> String:
	var m: Dictionary = row["data"]
	match row["source"]:
		"MATCH": return "%s · %s  |  %d/%d/%d  |  %+.0f ELO"%[m.get("map",""),m.get("score",""),int(m["kills"]),int(m.get("deaths",0)),int(m.get("assists",0)),float(m["delta"])]
		"NPC_POST","STREAM_POST": return str(m.get("text","")) if ui.ui_language=="ru" else str(m.get("text_en",m.get("text","")))
		"PRO_RECORD": return "%s · %s · %s · %d/%d/%d"%[m.get("name",""),m.get("map",""),m.get("score",""),int(m["kills"]),int(m.get("deaths",0)),int(m.get("assists",0))]
		"DM_RECORD": return _t(ui,"%d фрагов · %d смертей · %d мин","%d kills · %d deaths · %d min")%[int(m["kills"]),int(m["deaths"]),int(m["minutes"])]
		"AIM_MONTH": return _t(ui,"%d ELO · %d побед / %d поражений","%d ELO · %d wins / %d losses")%[int(m["elo"]),int(m["wins"]),int(m["losses"])]
		"AIM_RECORD": return "%s · %s · %s"%[m.get("mode",""),m.get("map",""),m.get("kind","")]
		"NPC_MATCH": return "%s · %s  |  %d/%d/%d"%[m.get("map",""),m.get("score",""),int(m.get("kills",0)),int(m.get("deaths",0)),int(m.get("assists",0))]
		"CS_UPDATE":
			var parts := PackedStringArray()
			for change in _array(m.get("changes")):
				if change is Dictionary: parts.append(CSUpdates.key_name(ui,str(change.get("group","")),str(change.get("key","")))+" %+.1f"%(float(change.get("delta",0))*0.5))
			return " · ".join(parts) if not parts.is_empty() else _t(ui,"Изменений: %d","Changes: %d")%int(m.get("changes_count",0))
		"DM": return _t(ui,"За все встречи: %d побед / %d поражений в дуэлях","All encounters: %d duel wins / %d losses")%[int(m.get("wins",0)),int(m.get("losses",0))]
		"MUSEUM": return str(m.get("detail",""))
		"RIVAL":
			var detail := "%s · %s"%[m.get("map",""),m.get("score","")]
			if bool(m.get("known",false)): detail += _t(ui," · Личные дуэли %d/%d"," · Head-to-head %d/%d")%[int(m.get("kills",0)),int(m.get("deaths",0))]
			return detail
		"YEAR": return _t(ui,"Средний рейтинг %.2f","Average rating %.2f")%float(m["rating"]) if m.has("rating") else ""
		"CUP":
			var detail := "%s · %s"%[m.get("tier",""),_club_name(ui,str(m.get("champion","")))]
			if not str(m.get("mvp","")).is_empty(): detail += " · MVP %s (%.2f)"%[m["mvp"],float(m.get("rating",0.0))]
			return detail
		"MAIL":
			var detail := UI.event_text(str(m.get("detail","")),ui.ui_language)
			return MailUI.sender(ui,m) + (" · "+detail if not detail.is_empty() else "") + (_t(ui," · Исходное письмо больше не в ленте"," · Original mail no longer in feed") if bool(row.get("mail_missing",false)) else "")
		"TRANSFER":
			var origin := _club_name(ui,str(m.get("from","")))
			var destination := _club_name(ui,str(m.get("to","")))
			match str(m.get("kind","")):
				"RENEW": return _t(ui,"%s · Контракт продлён","%s · Contract renewed")%origin
				"RELEASE": return _t(ui,"%s → Свободный агент","%s → Free agent")%origin
				"RETIREMENT": return _t(ui,"Последняя команда: %s","Last team: %s")%origin
			return "%s → %s"%[origin,destination]
	return ""

static func _category(ui, key: String) -> String:
	match key:
		"FRONT": return _t(ui,"ГЛАВНОЕ","TOP STORIES")
		"STREAMERS": return _t(ui,"СТРИМЕРЫ","STREAMERS")
		"FACEIT_RECORDS": return _t(ui,"FACEIT · РЕКОРДЫ","FACEIT · RECORDS")
		"PRO_RECORDS": return _t(ui,"ПРО-СЦЕНА","PRO SCENE")
		"DM_RECORDS": return _t(ui,"DM · РЕКОРДЫ","DM · RECORDS")
		"AIM_NEWS": return "AIM HUB"
		"TRANSFERS": return _t(ui,"ТРАНСФЕРЫ","TRANSFERS")
		"PERSONAL": return _t(ui,"МОЯ КАРЬЕРА","MY CAREER")
		"CONTACTS": return _t(ui,"ЗНАКОМЫЕ","CONTACTS")
		"SCENE": return _t(ui,"МИР CS2","CS2 WORLD")
		"UPDATES": return _t(ui,"ОБНОВЛЕНИЯ CS2","CS2 UPDATES")
		"SAVED": return _t(ui,"СОХРАНЁННОЕ","SAVED")
		"UNREAD": return _t(ui,"НОВОЕ","UNREAD")
		"ARCHIVE": return _t(ui,"АРХИВ","ARCHIVE")
	return _t(ui,"ВСЕ","ALL")

static func _post_filter(row: Dictionary,ui,query: String,kind: String) -> bool:
	var value := str(_dict(row.get("data")).get("kind",""))
	if kind=="PERSONAL":
		if row.get("source","")!="NPC_POST" or value=="MATCH_REACTION": return false
	elif kind=="MATCH_RECAP":
		if value not in ["MATCH_RECAP","MATCH_REACTION"]: return false
	elif kind!="ALL" and value!=kind: return false
	return query.is_empty() or _matches_query(row,ui,query)

static func _matches_query(row: Dictionary,ui,query: String) -> bool:
	var m := _dict(row.get("data"))
	var parts := [_title(ui,row),_detail(ui,row),str(row.get("person","")),_category(ui,Data.topic(row)),_category(ui,str(row["category"]))]
	for key in ["team","team_a","team_b","map","opponent","name","champion","runner_up","mvp","text","text_en"]:
		if m.has(key): parts.append(str(m[key]))
	for p in _array(m.get("pro_board")):
		if p is Array and p.size()>1: parts.append(str(p[1]))
	for p in _array(m.get("podium")):
		if p is Dictionary: parts.append(str(p.get("name","")))
	var haystack := " ".join(PackedStringArray(parts)).to_lower()
	for term in query.to_lower().split(" ",false):
		if not haystack.contains(term): return false
	return true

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

static func _event_line(ui,parent: Control,value: String,size: int=14) -> void:
	var label := Label.new()
	label.text=value
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",size)
	parent.add_child(label)

static func _event_table(parent: Control,headers: Array,rows: Array,height: int) -> void:
	var tree := Tree.new()
	tree.name="NewsEventTable"
	tree.columns=headers.size()
	tree.hide_root=true
	tree.column_titles_visible=true
	var row_height := ceili(tree.get_theme_font("font").get_height(14))+10
	tree.custom_minimum_size.y=minf(height,36.0+maxi(1,rows.size())*row_height)
	tree.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for i in range(headers.size()):
		tree.set_column_title(i,str(headers[i]))
		tree.set_column_expand(i,i==0)
		tree.set_column_custom_minimum_width(i,150 if i==0 else 52)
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
	var content_width := maxf(280.0,minf(1120.0 if match_event or cup_event or pro_event else 680.0,viewport.x-96.0))
	var scroll := ScrollContainer.new()
	scroll.name="NewsEventScroll"
	scroll.custom_minimum_size=Vector2(content_width,minf(410.0 if match_event and content_width>=800.0 else (720.0 if pro_event else (560.0 if match_event else 490.0)),maxf(220.0,viewport.y-120.0)))
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",6 if match_event else 7)
	scroll.add_child(content)
	if not cup_event:
		_event_line(ui,content,_title(ui,row),22)
		if row["source"] in ["NPC_POST","STREAM_POST"]: _audience_label(ui,content,str(row.get("id","")))
		if int(row.get("day",0))>0: _event_line(ui,content,_t(ui,"День %d","Day %d")%int(row["day"]),12)
		_event_line(ui,content,_detail(ui,row),15)
	var m: Dictionary=row["data"]
	var source := str(row["source"])
	if source in ["MATCH","NPC_MATCH","RIVAL"]:
		var focus := str(row.get("id","you")) if source=="NPC_MATCH" else "you"
		var entry:=_post_entry(row)
		var card := MatchArchive.resolve(ui.career,focus,entry) if not entry["profile_match_id"].is_empty() or not entry["prehistory_id"].is_empty() else {}
		if card.is_empty(): card=Event.match_card(_dict(m.get("news_match")))
		if card.is_empty() and Data.can_review_match(ui.career,row): card=Event.match_card(_dict(ui.career.get("last_match")))
		if card.is_empty() and source=="NPC_MATCH": card=Event.legacy_match(ui.career,row)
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
			if not stats.is_empty(): _event_table(content,[_t(ui,"Показатель","Stat"),_t(ui,"Значение","Value")],stats,mini(220,35+stats.size()*24))
			_event_line(ui,content,_t(ui,"Старое событие: сохранён только индивидуальный результат. Полная таблица недоступна.","Legacy event: only the individual result was retained. Full scoreboard unavailable."),12)
	elif source=="PRO_RECORD":
		var board := Data._pro_board(_array(m.get("pro_board")))
		if board.is_empty():
			_event_line(ui,content,_t(ui,"Полная таблица недоступна для этой записи.","Full scoreboard unavailable for this entry."),12)
		else:
			_pro_scoreboard(ui,dialog,content,m,board,str(row.get("id","")),content_width)
	elif source=="AIM_MONTH":
		var podium: Array = []
		for p in _array(m.get("podium")):
			if p is Dictionary:
				podium.append(["#%d  %s"%[podium.size()+1,p.get("name","")],p.get("elo",0),p.get("played",0),p.get("wins",0),"$%d"%int(p.get("prize",0))])
		if not podium.is_empty(): _event_table(content,[_t(ui,"Игрок","Player"),"ELO",_t(ui,"Матчи","Maps"),"W",_t(ui,"Приз","Prize")],podium,166)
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
		if not rows.is_empty(): _event_table(content,[_t(ui,"Игрок","Player"),"RTG"],rows,350)
	elif source=="TRANSFER" and str(m.get("kind",""))=="TRANSFER" and int(m.get("fee",0))>0:
		_event_line(ui,content,_t(ui,"Сумма трансфера: $%d","Transfer fee: $%d")%int(m["fee"]))
	if source in ["NPC_POST","STREAM_POST"]:
		_attachment(ui,content,row,Data.reaction_match(ui.career,row),_post_match(ui,row),dialog)
	_comment_section(ui,content,row,dialog)
	if source=="STREAM_POST":
		_event_line(ui,content,_t(ui,"Вымышленная публикация NPC, не реальная цитата.","Fictional NPC publication, not a real-world quote."),12)
	else:
		_event_line(ui,content,_t(ui,"Источник: сохранённое событие игрового мира.","Source: recorded simulation event."),12)
	var actions := HFlowContainer.new()
	content.add_child(actions)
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
	var close := func():
		dialog.hide()
		dialog.queue_free()
	dialog.confirmed.connect(close)
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	ui.add_child(dialog)
	var back := dialog.get_ok_button()
	back.custom_minimum_size=Vector2(154,34)
	back.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var footer_accent := Color("#ff641d") if match_event else Design.CYAN
	back.add_theme_stylebox_override("normal",UI.surface(Color("#15263a"),Color("#365878"),6))
	back.add_theme_stylebox_override("hover",UI.surface(Color("#223c57"),footer_accent,6))
	back.add_theme_stylebox_override("pressed",UI.surface(Color("#1b3048"),footer_accent,6))
	back.add_theme_color_override("font_color",Color("#edf3fa"))
	back.add_theme_color_override("font_hover_color",Color("#edf3fa"))
	dialog.popup_centered()
	if match_event or cup_event or source in ["NPC_POST","STREAM_POST"]:
		_fit_match_dialog(dialog,scroll,content,maxf(200.0,viewport.y-120.0))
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
	var glyph: Label = ui._label(str(glyphs.get(row["source"],"NR")),18,_news_color(row),true)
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
		line.add_child(profile)
	var note_text: String=_t(ui,"Не подтверждено вне игры","Not verified outside game") if bool(row["estimated"]) else _t(ui,"Публичная аудитория","Public audience")
	var note: Label=ui._label(note_text,11,Design.MUTED,false)
	note.tooltip_text=Audience.tooltip(id,ui.ui_language=="ru")
	card.add_child(note)
	var posts: Button=ui._button(_t(ui,"Публикации →","Posts →"),_show_author.bind(ui,id,dialog),false)
	_compact_action(posts)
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
	var extent := clampf(viewport.x-100.0,280.0,1020.0)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(extent,clampf(viewport.y-160.0,200.0,660.0))
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",7)
	scroll.add_child(body)
	var all := Audience.rows()
	var profiles := {}
	for raw in _array(ui.career.get("faceit_players")):
		if raw is Dictionary: profiles[str(raw.get("id",""))]=true
	for id in _dict(_dict(ui.career.get("npc_generations")).get("retired")): profiles[str(id)]=true
	var known := 0
	for row in all: known+=int(not bool(row["estimated"]))
	body.add_child(ui._label(_t(ui,"МЕДИЙНАЯ СЦЕНА · %d АВТОРА","MEDIA SCENE · %d CREATORS")%all.size(),21,ui.TEXT,true))
	var intro: Label=ui._label(_t(ui,"%d публичных ориентиров · %d игровых оценок. Числа фиксированы; площадки не суммируются.","%d public references · %d game estimates. Counts are fixed; platforms are not combined.")%[known,all.size()-known],12,Design.MUTED,false)
	intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(intro)
	var bar := HFlowContainer.new()
	body.add_child(bar)
	var search := LineEdit.new()
	search.placeholder_text=_t(ui,"Найти стримера…","Find a streamer…")
	search.custom_minimum_size.x=170
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(search)
	var filter := OptionButton.new()
	var keys := ["ALL","Twitch","Kick","YouTube","Telegram","GAME"]
	for key in keys:
		filter.add_item(_t(ui,"Все площадки","All platforms") if key=="ALL" else (_t(ui,"Игровые оценки","Game estimates") if key=="GAME" else key))
	bar.add_child(filter)
	var nav := HBoxContainer.new()
	body.add_child(nav)
	var prev := Button.new()
	prev.text="‹"
	_compact_action(prev)
	nav.add_child(prev)
	var status: Label=ui._label("",12,Design.MUTED,true)
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(status)
	var next := Button.new()
	next.text="›"
	_compact_action(next)
	nav.add_child(next)
	var grid := GridContainer.new()
	grid.columns=3 if extent>=820.0 else (2 if extent>=550.0 else 1)
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	body.add_child(grid)
	var page := {"index":0}
	var render := func():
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
		for row in matches.slice(int(page["index"])*12,(int(page["index"])+1)*12):
			_audience_card(ui,grid,row,dialog,profiles)
		if matches.is_empty(): grid.add_child(ui._label(_t(ui,"Ничего не найдено","No matches"),14,Design.MUTED,false))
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

# The featured item is still an original story, not a second feed or new event.
static func _day_heading(ui,parent: Control,row: Dictionary,lead: bool=false) -> void:
	var line := Desk.h(parent,8)
	line.name="NewsLeadHeading" if lead else "NewsDayHeading"
	line.custom_minimum_size.y=24
	var heading := _t(ui,"★  ВЫБОР РЕДАКЦИИ","★  EDITOR'S PICK") if lead else _stamp(ui,row).to_upper()
	_type(ui,line,heading,12,EDITORS_PICK if lead else Desk.DIM,true)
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
	var tint := _news_color(row)
	var selected_read := Data.read(ui.career,key)
	var saved := Data.saved(ui.career,key)
	var is_lead := str(ui.get_meta("news_lead_key",""))==key
	var box := _surface(parent,"NewsReaderFrame",Desk.SURFACE,Desk.LINE,15,10)
	box.name="NewsHero"
	box.set_meta("news_key",key)
	var frame := box.get_parent() as PanelContainer
	var skin := Desk.box(Desk.SURFACE.lerp(tint,0.025),Desk.LINE.lerp(tint,0.35),15,13,11)
	skin.border_width_top=3
	frame.add_theme_stylebox_override("panel",skin)
	var eyebrow := _flow(box,"NewsReaderMeta")
	_tag(ui,eyebrow,_short_filter(ui,Data.topic(row)),tint)
	_tag(ui,eyebrow,_stamp(ui,row),Desk.DIM)
	if is_lead: _tag(ui,eyebrow,_t(ui,"★ Выбор редакции","★ Editor's pick"),EDITORS_PICK)
	_tag(ui,eyebrow,_t(ui,"Прочитано","Read") if selected_read else _t(ui,"● Новое","● New"),Desk.DIM if selected_read else Desk.ACCENT)
	var cover := Desk.h(box,12)
	var image := _thumb(ui,row,Vector2(70,70))
	image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	cover.add_child(image)
	var headline := Desk.v(cover,3)
	headline.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var title:=_type(ui,headline,_title(ui,row),26,Desk.TEXT,true,true)
	title.name="NewsReaderTitle"
	if row["source"] in ["NPC_POST","STREAM_POST"]: _audience_label(ui,headline,str(row.get("id","")))
	var detail := _detail(ui,row)
	if not detail.is_empty():
		var passage := _surface(box,"NewsReaderExcerpt",Desk.WELL,Desk.LINE,12,5)
		_type(ui,passage,detail,16,Desk.TEXT,false,true)
	var pro_attachment := Data.reaction_match(ui.career,row)
	var faceit_attachment := _post_match(ui,row)
	_attachment(ui,box,row,pro_attachment,faceit_attachment)
	_preview_metrics(ui,box,row)
	var actions := _flow(box,"NewsReaderActions",7,5)
	var read_button: Button = ui._button(_event_action(ui,row),_read_story.bind(ui,row),true)
	read_button.name = "NewsDetails"
	read_button.custom_minimum_size.x = 128
	_compact_action(read_button,true,true)
	actions.add_child(read_button)
	var bookmark: Button = ui._button(_t(ui,"Сохранено","Saved") if saved else _t(ui,"Сохранить","Save"),_save_story.bind(ui,row),false)
	bookmark.name = "NewsBookmark"
	bookmark.tooltip_text = _t(ui,"Убрать из сохранённых","Remove from saved") if saved else _t(ui,"Сохранить новость","Save story")
	bookmark.custom_minimum_size.x = 98
	_compact_action(bookmark,saved)
	Icons.decorate(bookmark,"BOOKMARK",EDITORS_PICK if saved else Desk.ACCENT,16)
	actions.add_child(bookmark)
	if row["source"]=="MAIL" and not bool(row.get("mail_missing",false)):
		var mail: Button = ui._button(_t(ui,"Открыть письмо","Open mail"),_open_mail.bind(ui,int(row["data"]["id"])),false)
		mail.name = "NewsMail_%d"%int(row["data"]["id"])
		mail.custom_minimum_size.x = 100
		_compact_action(mail)
		actions.add_child(mail)
	elif Data.can_review_match(ui.career,row):
		var review: Button = ui._button(_t(ui,"Разбор раундов","Round review"),_open_match_review.bind(ui,row),false)
		review.name = "NewsMatchReview"
		_compact_action(review)
		actions.add_child(review)
	if bool(row.get("profile",false)) and _has_public_profile(ui,str(row.get("id",""))):
		var profile: Button = ui._button(_t(ui,"Профиль LINK →","LINK profile →"),_open_news_profile.bind(ui,str(row["id"])),false)
		profile.custom_minimum_size.x = 130
		_compact_action(profile)
		actions.add_child(profile)
	if row["source"] in ["NPC_POST","STREAM_POST"]:
		var author_posts: Button=ui._button(_t(ui,"Все записи автора","All author posts"),_show_author.bind(ui,str(row["id"])),false)
		_compact_action(author_posts)
		actions.add_child(author_posts)
	var why := _t(ui,"Публичное событие игрового мира.","A public event in the simulated world.")
	if row["category"]=="PERSONAL": why = _t(ui,"Событие связано с твоей карьерой.","This event concerns your career.")
	elif row["category"]=="CONTACTS": why = _t(ui,"Есть история знакомства: дружба, матч или повторные встречи.","There is a recorded connection: friendship, a match or repeated encounters.")
	elif row["category"]=="UPDATES": why = _t(ui,"Обновление баланса в симуляции, не реальный патч Valve.","A balance update in the simulation, not a real Valve patch.")
	if row["source"]=="STREAM_POST": why = _t(ui,"Вымышленная публикация NPC в игровом мире, не реальная цитата человека.","Fictional NPC publication in the simulated world, not a real-world quote.")
	var provenance := Desk.h(box,7)
	Desk.glyph(provenance,"GUIDE",15,Desk.DIM)
	var why_label := _type(ui,provenance,why,13,Desk.DIM,false,true)
	why_label.name="NewsProvenance"
	why_label.tooltip_text=why
	why_label.mouse_filter=Control.MOUSE_FILTER_PASS
	why_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_comment_section(ui,box,row)
	UI.stabilize_layout(box)

static func _row_height(row: Dictionary) -> int:
	return 92 if row["source"] in ["NPC_POST","STREAM_POST"] else FEED_ROW_HEIGHT

static func _feed_row(ui,parent: Control,preview: Control,row: Dictionary,group: ButtonGroup,selected: bool) -> void:
	var key := str(row["key"])
	var saved := Data.saved(ui.career,key)
	var unread := not Data.read(ui.career,key)
	var story := _title(ui,row)
	var detail := _detail(ui,row)
	var tint := _news_color(row)
	var topic := _short_filter(ui,Data.topic(row))
	var stamp := _stamp(ui,row)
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
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var picture := _thumb(ui,row,Vector2(44,44))
	picture.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	line.add_child(picture)
	var copy := Desk.v(line,1)
	copy.mouse_filter=Control.MOUSE_FILTER_IGNORE
	copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var meta := Desk.h(copy,6)
	meta.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var kicker := _type(ui,meta,("●  " if unread else "")+topic,12,tint,true)
	kicker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if row["source"] in ["NPC_POST","STREAM_POST"] and not _array(row.get("comments")).is_empty():
		kicker.text+="  ·  "+_t(ui,"%d отв.","%d replies")%_array(row.get("comments")).size()
	kicker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_type(ui,meta,stamp,12,Desk.DIM)
	if saved: Desk.glyph(meta,"BOOKMARK",14,EDITORS_PICK)
	var headline := _type(ui,copy,story,15,Desk.TEXT,true)
	headline.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if not detail.is_empty():
		var is_post: bool=row["source"] in ["NPC_POST","STREAM_POST"]
		var summary := _type(ui,copy,detail,13,Desk.DIM,false,is_post)
		summary.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		summary.max_lines_visible=2 if is_post else 1
	UI.fit_anchored_button(button,pad)
	button.pressed.connect(func():
		for other in group.get_buttons(): other.set_pressed_no_signal(other==button)
		_preview(ui,preview,row)
		var reader := preview.get_parent() as ScrollContainer
		if reader!=null: reader.scroll_vertical=0)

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

static func _filter_menu(ui,parent: Control,id: String,caption: String,keys: Array,selected: String) -> void:
	var menu := MenuButton.new()
	menu.name="NewsFilterMenu_"+id
	menu.text=(_short_filter(ui,selected) if selected in keys else caption)+"  ▾"
	menu.tooltip_text=_category(ui,selected) if selected in keys else caption
	menu.focus_mode=Control.FOCUS_ALL
	_compact_action(menu,selected in keys)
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
	var masthead := _surface(root,"NewsMasthead",Desk.SURFACE,Desk.LINE,12,6)
	var line := Design.row(masthead,width>=510.0,12)
	var lead := Desk.h(line,10)
	lead.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var emblem := PanelContainer.new()
	emblem.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	emblem.add_theme_stylebox_override("panel",Desk.box(Color("#312841"),Color("#53446c"),7,7,9))
	lead.add_child(emblem)
	Desk.glyph(emblem,"EVENTS",30)
	var heading := Desk.v(lead,2)
	_type(ui,heading,_t(ui,"LINK  /  ЛИЧНЫЕ СОБЫТИЯ","LINK  /  PERSONAL EVENTS"),12,Desk.ACCENT,true,true)
	_type(ui,heading,_t(ui,"Новостная лента","News feed"),27,Desk.TEXT,true,true)
	_type(ui,heading,_t(ui,"Твоя карьера, знакомые и мир CS2","Your career, contacts and the CS2 world"),14,Desk.DIM,false,true)
	var context := Desk.h(line,6)
	context.name="NewsCareerContext"
	context.size_flags_horizontal=Control.SIZE_SHRINK_END if width>=510.0 else Control.SIZE_SHRINK_BEGIN
	context.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_tag(ui,context,_t(ui,"День %d","Day %d")%int(ui.career.get("day",1)),Desk.DIM)
	_tag(ui,context,"%d ELO"%int(account.get("elo",650)),Desk.ACCENT)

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

static func build(ui,parent: Control) -> void:
	var root := Desk.v(parent,9)
	root.name="PersonalNews"
	var width := float(parent.get_meta("link_content_width",Design.width(ui)))
	_masthead(ui,root,width)
	# Re-selecting the active tab is a no-op, not an absent state value.
	if not ui.has_meta("news_filter"): ui.set_meta("news_filter","FRONT")
	var filter := str(ui.get_meta("news_filter","FRONT"))
	if not filter in Data.TOPICS+["ALL","PERSONAL","CONTACTS","SCENE","UPDATES","SAVED","UNREAD","ARCHIVE"]: filter="FRONT"
	var navigation := _surface(root,"NewsCompactNavigation",Desk.SURFACE,Desk.LINE,8,7)
	var tools := _flow(navigation,"NewsFilterToolbar",5,4)
	var front: Button=ui._button(_t(ui,"Главное","Top stories"),func(): _choose_filter(ui,"FRONT"),filter=="FRONT")
	front.name="NewsFilter_FRONT"
	_compact_action(front,filter=="FRONT")
	tools.add_child(front)
	var direct_topics := width>=880.0
	if not direct_topics: _filter_menu(ui,tools,"TOPIC",_t(ui,"Темы","Topics"),TOPIC_FILTERS,filter)
	_filter_menu(ui,tools,"SCOPE",_t(ui,"Кто в ленте","Feed scope"),SCOPE_FILTERS,filter)
	_filter_menu(ui,tools,"JOURNAL",_t(ui,"Журнал","Journal"),JOURNAL_FILTERS,filter)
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
	_compact_action(search_button)
	search_group.add_child(search_button)
	if not query.is_empty():
		var clear: Button = ui._button("×",func(): submit.call(""),false)
		clear.name="NewsSearchClear"
		clear.custom_minimum_size.x=30
		clear.tooltip_text=_t(ui,"Очистить поиск","Clear search")
		clear.accessibility_name=clear.tooltip_text
		_compact_action(clear)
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
	_compact_action(range_menu)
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
		_compact_action(post_menu)
		tools.add_child(post_menu)
		post_menu.item_selected.connect(func(index: int):
			ui.set_meta("news_post_kind",kinds[index])
			ui.set_meta("news_page",0)
			ui.set_meta("news_selected","")
			ui._show_page("NEWS"))
		if kind!="ALL": predicate=_post_filter.bind(ui,query,kind)
	if direct_topics:
		var tabs := _flow(navigation,"NewsTopicTabs",5,4)
		var heading := _type(ui,tabs,_t(ui,"ТЕМЫ","TOPICS"),12,Desk.DIM,true)
		heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		for key in TOPIC_FILTERS:
			var topic_button: Button=ui._button(_short_filter(ui,key),_choose_filter.bind(ui,key),filter==key)
			topic_button.name="NewsFilter_"+key
			_compact_action(topic_button,filter==key)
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
	var context := _surface(root,"NewsSummaryFrame",Desk.WELL,Desk.LINE,8,4)
	var summary := _flow(context,"NewsCompactSummary",8,4)
	var section := _type(ui,summary,_category(ui,filter),14,Desk.ACCENT,true)
	section.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var count := _type(ui,summary,_t(ui,"Всего: %d  ·  Новые: %d","Stories: %d  ·  Unread: %d")%[rows.size(),unread],13,Desk.DIM,true)
	count.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if not author_id.is_empty():
		var info := Audience.entry(author_id)
		var author_name := str(info[0]) if not info.is_empty() else author_id
		var author_chip: Button=ui._button(author_name+"  ×",_clear_author.bind(ui),false)
		author_chip.name="NewsAuthorFilter"
		author_chip.tooltip_text=_t(ui,"Вернуться ко всем стримерам","Return to all streamers")
		_compact_action(author_chip,true)
		summary.add_child(author_chip)
	if filter=="STREAMERS":
		var directory: Button=ui._button(_t(ui,"Аудитория стримеров","Streamer audience"),_open_audience.bind(ui),false)
		directory.name="NewsAudienceDirectory"
		_compact_action(directory)
		summary.add_child(directory)
	var read_all: Button = ui._button(_t(ui,"Прочитать страницу","Mark page read"),func():
		Data.mark_read(ui.career,visible)
		_persist(ui)
		ui._show_page("NEWS"),false)
	read_all.name="NewsReadAll"
	read_all.tooltip_text=_t(ui,"Отметить прочитанными события только на этой странице","Mark as read only the stories on this page")
	read_all.disabled=rows.is_empty() or ui.match_busy or ui.activity_busy or ui.planner_running
	_compact_action(read_all)
	summary.add_child(read_all)
	_type(ui,context,_section_note(ui,filter),13,Desk.DIM,false,true)
	var notice := str(ui.get_meta("news_notice",""))
	if not notice.is_empty(): _type(ui,root,notice,13,ORANGE,false,true)
	if visible.is_empty():
		ui.set_meta("news_selected","")
		var empty := _surface(root,"NewsEmpty",Desk.SURFACE,Desk.LINE,16,6)
		var body := Desk.h(empty,12)
		Desk.glyph(body,"LFG" if not query.is_empty() else ("BOOKMARK" if filter=="SAVED" else "EVENTS"),24)
		var state := Desk.v(body,4)
		var title := _t(ui,"Ничего не найдено","No results") if not query.is_empty() or period>0 else _t(ui,"Пока нет событий","No events yet")
		if filter=="SAVED" and query.is_empty() and period==0: title=_t(ui,"В закладках пусто","No bookmarks yet")
		if filter=="UNREAD" and query.is_empty() and period==0: title=_t(ui,"Ты прочитал всё","You're caught up")
		_type(ui,state,title,20,Desk.TEXT,true,true)
		var hint := _t(ui,"События появятся по ходу карьеры. Можно выбрать другую рубрику.","Stories appear as your career progresses. Try another section.")
		if not query.is_empty(): hint=_t(ui,"Попробуй другой запрос или очисти поиск. Фильтры над лентой сохранятся.","Try another query or clear search. Your other filters will stay in place.")
		elif period>0: hint=_t(ui,"В выбранном периоде ничего нет. Выбери «За всё время».","No stories in this period. Select All time.")
		elif not author_id.is_empty(): hint=_t(ui,"У автора нет доступных сохранённых публикаций. Записи появятся по ходу карьеры.","No retained posts for this author. Posts will appear during the career.")
		elif filter=="SAVED": hint=_t(ui,"Открой событие и нажми «Сохранить». Оно появится здесь.","Select a story and use Save. It will appear here.")
		elif filter=="UNREAD": hint=_t(ui,"Выбери другую рубрику, чтобы вернуться к прочитанным событиям.","Choose another section to revisit read stories.")
		_type(ui,state,hint,15,Desk.DIM,false,true)
		body.custom_minimum_size.y=126
		state.alignment=BoxContainer.ALIGNMENT_CENTER
		if filter=="FRONT" and query.is_empty() and period==0 and author_id.is_empty():
			var topics:=_flow(root,"NewsEmptyTopics",12,12)
			for key in ["PERSONAL","FACEIT_RECORDS","PRO_RECORDS","DM_RECORDS","AIM_NEWS","UPDATES"]:
				var topic:=_surface(topics,"NewsTopic_"+key,Desk.WELL,Desk.LINE,18,12)
				topic.get_parent().custom_minimum_size=Vector2(maxf(270.0,floorf((width-108.0)/3.0)),158)
				_type(ui,topic,_short_filter(ui,key),18,Desk.TEXT,true)
				_type(ui,topic,_section_note(ui,key),15,Desk.DIM,false,true).size_flags_vertical=Control.SIZE_EXPAND_FILL
				var open: Button=ui._button("Открыть рубрику",_choose_filter.bind(ui,key),false)
				_compact_action(open)
				topic.add_child(open)
		return

	var layout := BoxContainer.new()
	layout.name="NewsroomLayout"
	layout.vertical=width<780.0
	layout.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation",10)
	root.add_child(layout)
	var feed := _surface(layout,"NewsFeedStation",Desk.WELL,Desk.LINE,8,6)
	var feed_frame := feed.get_parent() as PanelContainer
	feed_frame.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	feed_frame.size_flags_stretch_ratio=0.88
	_feed_navigation(ui,feed,page,pages,rows.size())
	var scroll := ScrollContainer.new()
	scroll.name="PersonalNewsList"
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	scroll.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	feed.add_child(scroll)
	var body := Desk.v(scroll,FEED_GAP)
	var reader := ScrollContainer.new()
	reader.name="NewsReaderScroll"
	reader.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	reader.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	reader.size_flags_stretch_ratio=1.12
	reader.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	reader.follow_focus=true
	reader.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	layout.add_child(reader)
	var preview := Desk.v(reader,0)
	preview.name="NewsPreview"
	var jump: Button=ui._button(_t(ui,"К выбранному материалу ↓","Jump to selected story ↓"),func():
		ui.page_scroll.ensure_control_visible(preview),false)
	jump.name="NewsJumpToReader"
	_compact_action(jump)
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
			_day_heading(ui,body,row,true)
			natural_height+=24.0+FEED_GAP
		elif day!=last_day:
			_day_heading(ui,body,row)
			last_day=day
			natural_height+=24.0+FEED_GAP
		_feed_row(ui,body,preview,row,group,row["key"]==selected["key"])
		natural_height+=float(_row_height(row)+FEED_GAP)
	_preview(ui,preview,selected)

	# Change only geometry when the available width changes. Keep the
	# selected story, keyboard focus and list nodes across the reflow.
	var fit := func():
		if not layout.is_inside_tree() or layout.is_queued_for_deletion(): return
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
		_compact_action(previous)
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
		_compact_action(next)
		next.custom_minimum_size.x=28
		next.disabled=page+1>=pages
		nav.add_child(next)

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
