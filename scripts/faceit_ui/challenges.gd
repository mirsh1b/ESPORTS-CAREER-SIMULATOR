extends "res://scripts/faceit_ui/lobby_kit.gd"

const BanCalendar=preload("res://scripts/career_calendar.gd")

static func duel_block_reason(ui,id: String) -> String:
	var ru: bool=ui.ui_language=="ru"
	if ui.match_busy or ui.activity_busy or ui.planner_running: return "Сначала закончи текущее занятие" if ru else "Finish the current activity first"
	if not ui.party_ids.is_empty(): return "Выйди из пати FACEIT перед дуэлью" if ru else "Leave your FACEIT party before the duel"
	var reason := Rules.duel_offer_reason(ui.career,id)
	if reason=="PLAYER UNAVAILABLE":
		var status := Rules.presence(ui.career,id)
		if status in ["ONLINE","TRAINING"]:
			return "Соперник занят или исчерпал лимит дуэлей. Попробуй позже." if ru else "Opponent is busy or has reached the duel limit. Try later."
		return ("Соперник сейчас: " if ru else "Opponent is currently: ")+str(ui._t(status))
	if not reason.is_empty(): return ui._t(reason)
	return ui._t(ui._calendar_reason("AIM_DUEL"))

# Hand-built compact arena panel; shared across FACEIT, invitations and AIM HUB.
static func _duel_panel(parent: Control,fill: Color,line: Color,radius: int,padding: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=line
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left=padding
	style.content_margin_right=padding
	style.content_margin_top=padding
	style.content_margin_bottom=padding
	panel.add_theme_stylebox_override("panel",style)
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	panel.add_child(column)
	return column

static func _duel_identity(ui,parent: Control,id: String,person: Dictionary,is_self: bool) -> void:
	var tile := _duel_panel(parent,Color("#1b2029"),Color("#343c4a"),8,10)
	tile.add_child(ui._label(("ТЫ" if ui.ui_language=="ru" else "YOU") if is_self else ("СОПЕРНИК" if ui.ui_language=="ru" else "OPPONENT"),10,MUTED,true))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",9)
	tile.add_child(line)
	var picture := Art.view(Art.account_avatar(ui.career,id),Vector2(48,48))
	line.add_child(picture)
	var text := VBoxContainer.new()
	text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation",2)
	line.add_child(text)
	var nick := Accounts.nickname(ui.career) if is_self else str(person.get("name",id))
	var name_button: Button=ui._nickname_button(id,nick,17,WHITE)
	text.add_child(name_button)
	var elo := int(person.get("elo",ui.career.get("elo",0) if is_self else 0))
	var rank_line := HBoxContainer.new()
	rank_line.add_theme_constant_override("separation",5)
	text.add_child(rank_line)
	if elo>=100: rank_line.add_child(Portal.LevelBadge.make(elo,ui.ui_language=="ru",31.0))
	var level: Label=ui._label("%d ELO"%elo if elo>=100 else "—",12,Color("#aeb6c5"),true)
	level.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	level.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rank_line.add_child(level)

static func _duel_update_card(ui,card: PanelContainer,pending: Dictionary) -> void:
	var id := str(card.get_meta("duel_id",""))
	var outcome: Dictionary=card.get_meta("duel_outcome",{})
	var entry: Dictionary=pending.get(id,{})
	var ru: bool=ui.ui_language=="ru"
	var status := card.find_child("DuelCardStatus",true,false) as Label
	var note := card.find_child("DuelCardHint",true,false) as Label
	var play := card.find_child("DuelCardPlay",true,false) as Button
	# The externally named button is kept for automation and accessibility tests.
	if play==null:
		play=card.find_child(str(card.get_meta("duel_play_name","")),true,false) as Button
	var cancel := card.find_child("DuelCardCancel",true,false) as Button
	var actions := card.find_child("DuelCardActions",true,false) as HBoxContainer
	if entry.is_empty():
		var labels := {"REFUSED":"ОТКАЗ" if ru else "DECLINED","UNAVAILABLE":"НЕДОСТУПЕН" if ru else "UNAVAILABLE","LIMIT":"ЛИМИТ ВЫЗОВОВ" if ru else "CHALLENGE LIMIT","PLAYED":"СЫГРАНО" if ru else "PLAYED","CANCELLED":"ОТМЕНЕНО" if ru else "CANCELLED","EXPIRED":"СРОК ИСТЁК" if ru else "EXPIRED"}
		var details := {"REFUSED":"Соперник не согласился на дуэль." if ru else "The opponent declined your challenge.","UNAVAILABLE":"Соперник не может принять вызов." if ru else "The opponent cannot accept the challenge.","LIMIT":"У тебя уже есть два активных вызова." if ru else "Two challenges are already active.","PLAYED":"Результат сохранён в истории AIM HUB." if ru else "Result saved in AIM HUB history.","CANCELLED":"Ты отменил договорённость." if ru else "You cancelled the agreement.","EXPIRED":"Срок действия договорённости истёк." if ru else "The challenge has expired."}
		var key := str(outcome.get("status",""))
		status.text=str(labels.get(key,"ВЫЗОВ ЗАКРЫТ" if ru else "CHALLENGE CLOSED"))
		status.add_theme_color_override("font_color",GREEN if key=="PLAYED" else MUTED)
		note.text=str(details.get(key,"Приглашение больше не действует." if ru else "This invitation is no longer active."))
		actions.visible=false
		return
	var reason := duel_block_reason(ui,id)
	status.text=("ГОТОВ К ИГРЕ" if ru else "READY TO PLAY") if reason.is_empty() else ("ВЫЗОВ ПРИНЯТ · ОЖИДАНИЕ" if ru else "ACCEPTED · WAITING")
	status.add_theme_color_override("font_color",Color("#7be2a5") if reason.is_empty() else Color("#ffb268"))
	var expires := int(entry.get("expires",int(ui.career.get("day",1))+2))
	var date := BanCalendar.display_date(expires,ui.ui_language)
	note.text=(("Договорённость до %s. "%date if ru else "Agreement expires %s. "%date)+reason) if not reason.is_empty() else (("Соперник согласен. Доступно до %s." if ru else "Opponent accepted. Available until %s.")%date)
	actions.visible=true
	play.disabled=not reason.is_empty()
	play.tooltip_text=reason if not reason.is_empty() else ("Запустить 1×1 в AIM HUB" if ru else "Launch 1v1 in AIM HUB")
	cancel.disabled=ui.match_busy or ui.activity_busy or ui.planner_running

static func refresh_duel_challenges(ui) -> void:
	if not is_instance_valid(ui.page_container) or ui.match_busy or ui.activity_busy: return
	var cards: Array=ui.page_container.find_children("DuelCard_*","PanelContainer",true,false)
	if cards.is_empty(): return
	var pending: Dictionary=Rules.social(ui.career)["duel_offers"]
	for card in cards:
		_duel_update_card(ui,card,pending)
	for group in ui.page_container.find_children("PostMatchDuelChallenges","VBoxContainer",true,false):
		var counter := group.find_child("DuelChallengeCount",true,false) as Label
		if counter==null: continue
		var active := 0
		for card in group.find_children("DuelCard_*","PanelContainer",true,false):
			active+=int(pending.has(str(card.get_meta("duel_id",""))))
		counter.text=_duel_count_text(active,ui.ui_language=="ru")

static func _duel_count_text(active: int,ru: bool) -> String:
	return ("%d АКТИВНЫЙ" if active==1 else "%d АКТИВНЫХ")%active if ru else "%d ACTIVE"%active

static func duel_challenges(ui,parent: Control,result: Dictionary={},play_prefix: String="PostMatchDuelPlay_") -> void:
	if not Accounts.signed_in(ui.career): return
	var pending: Dictionary=Rules.social(ui.career)["duel_offers"]
	var ids: Array=[]
	var outcomes: Dictionary={}
	if result.is_empty():
		ids=pending.keys()
	else:
		var lobby: Dictionary=result.get("lobby",{})
		for p in lobby.get("ours",[])+lobby.get("theirs",[]):
			var id := str(p.get("id",""))
			if pending.has(id) and not id in ids: ids.append(id)
		for incident in result.get("incidents",[]):
			var challenge: Dictionary=incident.get("duel_challenge",{})
			if challenge.is_empty(): continue
			var id := str(challenge.get("id",""))
			if id.is_empty(): continue
			outcomes[id]=challenge
			if not id in ids: ids.append(id)
	if ids.is_empty(): return
	var ru: bool=ui.ui_language=="ru"
	var box := VBoxContainer.new()
	box.name="PostMatchDuelChallenges"
	box.add_theme_constant_override("separation",10)
	parent.add_child(box)
	var heading := HBoxContainer.new()
	box.add_child(heading)
	var title: Label=ui._label("ДУЭЛИ ПОСЛЕ МАТЧА" if ru else "POST-MATCH CHALLENGES",18,WHITE,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	heading.add_child(title)
	var count: Label=ui._label(_duel_count_text(ids.filter(func(id): return pending.has(id)).size(),ru),11,Color("#ff9a54"),true)
	count.name="DuelChallengeCount"
	heading.add_child(count)
	for raw in ids:
		var id := str(raw)
		var person := World.profile(ui.career,id)
		var outcome: Dictionary=outcomes.get(id,{})
		if person.is_empty(): person={"name":str(outcome.get("name",id))}
		var body := _duel_panel(box,Color("#151922"),Color("#65503d") if pending.has(id) else Color("#343c48"),12,14)
		var card := body.get_parent() as PanelContainer
		card.name="DuelCard_"+id
		card.set_meta("duel_id",id)
		card.set_meta("duel_outcome",outcome)
		card.set_meta("duel_play_name",play_prefix+id)
		var head := HFlowContainer.new()
		head.add_theme_constant_override("h_separation",12)
		head.add_theme_constant_override("v_separation",3)
		body.add_child(head)
		head.add_child(ui._label("AIM HUB  /  ДУЭЛИ 1 НА 1",13,Color("#ff9a54"),true))
		var status: Label=ui._label("",12,GREEN,true)
		status.name="DuelCardStatus"
		head.add_child(status)
		var versus := HBoxContainer.new()
		versus.add_theme_constant_override("separation",8)
		body.add_child(versus)
		_duel_identity(ui,versus,"you",World.player_profile(ui.career),true)
		var vs: Label=ui._label("VS",20,Color("#ff9a54"),true)
		vs.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		vs.custom_minimum_size.x=30
		vs.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		versus.add_child(vs)
		_duel_identity(ui,versus,id,person,false)
		var info := HFlowContainer.new()
		info.add_theme_constant_override("h_separation",12)
		body.add_child(info)
		for text in ["RIFLE",("15 МИН" if ru else "15 MIN"),("БЕЗ ELO" if ru else "UNRANKED")]:
			info.add_child(ui._badge(text,Color("#272e3a"),Color("#d3dae5")))
		var note: Label=ui._label("",12,MUTED,false)
		note.name="DuelCardHint"
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		body.add_child(note)
		var actions := HBoxContainer.new()
		actions.name="DuelCardActions"
		actions.add_theme_constant_override("separation",8)
		body.add_child(actions)
		var play: Button=Portal.orange_button(ui,"СЫГРАТЬ 1×1  →" if ru else "PLAY 1V1  →",Callable(ui,"_respond_duel_offer").bind(id,true),true)
		play.name=play_prefix+id
		play.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		play.custom_minimum_size.y=44
		play.add_theme_font_size_override("font_size",15)
		actions.add_child(play)
		var cancel: Button=Portal.orange_button(ui,"Отменить" if ru else "Cancel",Callable(ui,"_respond_duel_offer").bind(id,false),false)
		cancel.name="DuelCardCancel"
		cancel.custom_minimum_size=Vector2(100,44)
		actions.add_child(cancel)
		_duel_update_card(ui,card,pending)
