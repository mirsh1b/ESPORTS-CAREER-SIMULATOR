extends "res://scripts/faceit_ui/kit.gd"

const Connections = preload("res://scripts/faceit_ui/connections.gd")
const Link = preload("res://scripts/faceit_ui/link.gd")

static func _friendship_stat(ui,parent: Control,caption: String,value: String,tint: Color) -> void:
	var tile := PanelContainer.new()
	tile.custom_minimum_size=Vector2(112,56)
	tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel",Connections._connection_style(ui,Color("#111c28"),Color("#2b3b4b"),8,7))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",1)
	tile.add_child(stack)
	stack.add_child(ui._label(caption,10,MUTED,true))
	stack.add_child(ui._label(value,17,tint,true))
	parent.add_child(tile)

static func _friendship_progress_row(ui,parent: Control,caption: String,value: String,ratio: float,tint: Color) -> void:
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",3)
	var heading := HBoxContainer.new()
	var name_label: Label=ui._label(caption,10,MUTED,false)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(name_label)
	heading.add_child(ui._label(value,10,WHITE,true))
	stack.add_child(heading)
	var meter: ProgressBar=ui._progress(clampf(ratio,0.0,1.0)*100.0,tint)
	meter.custom_minimum_size=Vector2(0,6)
	meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	meter.show_percentage=false
	stack.add_child(meter)
	parent.add_child(stack)

static func friendship_history_panel(ui,parent: Control,id: String,current_teammate: bool = false) -> void:
	var state := Rules.social(ui.career)
	if not Rules.is_friend(ui.career,id):
		return
	var history := Dialogue.friendship(ui.career,state,id)
	var bond := Dialogue.bond(state,id)
	var ru: bool = ui.ui_language=="ru"
	var names := ["","Друг","Приятель","Близкий друг","Давний друг"] if ru else ["","Friend","Established friend","Close friend","Longtime friend"]
	var level := clampi(int(history.get("level",1)),1,4)
	var saved_team_friends: Variant = state.get("team_friends",[])
	var former_teammate: bool = not current_teammate and saved_team_friends is Array and id in saved_team_friends
	var title := ""
	if current_teammate:
		title = "ИСТОРИЯ КОМАНДНОЙ ДРУЖБЫ" if ru else "TEAMMATE HISTORY"
	elif former_teammate:
		title = "ИСТОРИЯ БЫВШИХ ТОВАРИЩЕЙ" if ru else "FORMER TEAMMATE HISTORY"
	else:
		title = "ИСТОРИЯ ДРУЖБЫ" if ru else "FRIENDSHIP HISTORY"
	var subtitle := "%s · %d %s · %d %s" % [names[level],int(history.get("days",0)),"дн." if ru else "days",int(history.get("matches",0)),"совместных матчей" if ru else "shared matches"]
	var panel: VBoxContainer=ui._card(parent,title,subtitle,0)
	panel.name="FriendshipChronicle_"+id
	panel.add_theme_constant_override("separation",9)

	var trust := clampi(int(bond.get("trust",40)),0,100)
	var chemistry := clampi(int(bond.get("chemistry",0)),0,100)
	var tension := clampi(int(bond.get("tension",0)),0,100)
	var bond_row := HFlowContainer.new()
	bond_row.add_theme_constant_override("h_separation",5)
	bond_row.add_theme_constant_override("v_separation",4)
	Connections._connection_chip(ui,bond_row,("ДОВЕРИЕ %d" if ru else "TRUST %d") % trust,Color("#83d5b5") if trust>=50 else Color("#aeb8c6"))
	Connections._connection_chip(ui,bond_row,("ХИМИЯ %d" if ru else "CHEMISTRY %d") % chemistry,Color("#8fc9ed"))
	Connections._connection_chip(ui,bond_row,("НАПРЯЖЕНИЕ %d" if ru else "TENSION %d") % tension,Color("#e6a16c") if tension>=35 else Color("#aeb8c6"))
	Connections._connection_chip(ui,bond_row,"СВЯЗЬ СТАБИЛЬНА" if ru and bool(history.get("active",false)) else ("ЕСТЬ НАПРЯЖЕНИЕ" if ru else ("RELATIONSHIP STABLE" if bool(history.get("active",false)) else "RELATIONSHIP STRAINED")),Color("#83d5b5") if bool(history.get("active",false)) else Color("#e6a16c"))
	panel.add_child(bond_row)

	var stats := GridContainer.new()
	stats.columns=2
	stats.add_theme_constant_override("h_separation",6)
	stats.add_theme_constant_override("v_separation",6)
	stats.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_friendship_stat(ui,stats,"ДНЕЙ ДРУЖБЫ" if ru else "FRIENDSHIP AGE",str(int(history.get("days",0))),Color("#e9c27b"))
	_friendship_stat(ui,stats,"СОВМЕСТНЫЕ МАТЧИ" if ru else "MATCHES TOGETHER",str(int(history.get("matches",0))),Color("#8fc9ed"))
	_friendship_stat(ui,stats,"ДНИ ОБЩЕНИЯ" if ru else "DAYS IN CONTACT",str(int(history.get("contact_days",0))),Color("#83d5b5"))
	_friendship_stat(ui,stats,"УРОВЕНЬ СВЯЗИ" if ru else "FRIENDSHIP LEVEL",str(level)+"/4",Color("#c1a8f3"))
	panel.add_child(stats)

	if level<4:
		var requirements_by_level: Array=[[7.0,5.0,3.0,50.0],[30.0,12.0,8.0,65.0],[90.0,25.0,15.0,75.0]]
		var requirements: Array=requirements_by_level[level-1]
		var days := int(history.get("days",0))
		var matches := int(history.get("matches",0))
		var contacts := int(history.get("contact_days",0))
		var age_progress := clampf(float(days)/requirements[0],0.0,1.0)
		var match_progress := clampf(float(matches)/requirements[1],0.0,1.0)
		var contact_progress := clampf(float(contacts)/requirements[2],0.0,1.0)
		var experience_progress := maxf(match_progress,contact_progress)
		var trust_progress := clampf(float(trust)/requirements[3],0.0,1.0)
		var progress := minf(age_progress,minf(experience_progress,trust_progress))
		var next_level_name: String = names[level+1]
		var progress_header := HBoxContainer.new()
		var progress_title: Label=ui._label(("ДО СЛЕДУЮЩЕГО УРОВНЯ · %s" if ru else "NEXT LEVEL · %s") % next_level_name.to_upper(),11,WHITE,true)
		progress_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		progress_header.add_child(progress_title)
		progress_header.add_child(ui._label("%d%%" % roundi(progress*100.0),12,GREEN,true))
		panel.add_child(progress_header)
		_friendship_progress_row(ui,panel,"Срок дружбы" if ru else "Friendship age","%d / %d дн." % [days,int(requirements[0])] if ru else "%d / %d days" % [days,int(requirements[0])],age_progress,Color("#e9c27b"))
		_friendship_progress_row(ui,panel,"Совместные матчи" if ru else "Shared matches","%d / %d" % [matches,int(requirements[1])],match_progress,Color("#8fc9ed"))
		_friendship_progress_row(ui,panel,"Дни общения" if ru else "Contact days","%d / %d" % [contacts,int(requirements[2])],contact_progress,Color("#83d5b5"))
		_friendship_progress_row(ui,panel,"Доверие" if ru else "Trust","%d / %d" % [trust,int(requirements[3])],trust_progress,Color("#c1a8f3"))
		panel.add_child(ui._label("Для повышения достаточно выполнить норму матчей ИЛИ дней общения." if ru else "Reach either the shared-match target OR the contact-day target; age and trust are also required.",10,MUTED,false))
	else:
		Connections._connection_chip(ui,panel,"МАКСИМАЛЬНЫЙ УРОВЕНЬ" if ru else "MAXIMUM FRIENDSHIP LEVEL",Color("#e9c27b"))

	var events := Dialogue.friendship_timeline(state,id)
	var imported_team_history := false
	for saved_event in events:
		if saved_event is Dictionary and str(saved_event.get("key",""))=="TEAM_HISTORY_IMPORTED":
			imported_team_history=true
			break
	var spells: Array=history.get("team_spells",[])
	var valid_spells: Array=[]
	var total_team_days := 0
	var last_club := ""
	var current_day := int(ui.career.get("day",1))
	for spell in spells:
		if not spell is Dictionary:
			continue
		valid_spells.append(spell)
		var joined := int(spell.get("joined_day",current_day))
		var left := int(spell.get("left_day",-1))
		total_team_days+=maxi(0,(left if left>=0 else current_day)-joined)
		var club_name := str(spell.get("club",""))
		if not club_name.is_empty():
			last_club=club_name
	if not valid_spells.is_empty() or former_teammate:
		var team_card := PanelContainer.new()
		team_card.add_theme_stylebox_override("panel",Connections._connection_style(ui,Color("#111c28"),Color("#344a58"),8,8))
		var team_body := VBoxContainer.new()
		team_body.add_theme_constant_override("separation",4)
		team_card.add_child(team_body)
		var team_header := HBoxContainer.new()
		var team_title: Label=ui._label("КОМАНДНАЯ ИСТОРИЯ" if ru else "ROSTER HISTORY",10,MUTED,true)
		team_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		team_header.add_child(team_title)
		var team_status_caption := ("СЕЙЧАС ВМЕСТЕ" if ru else "CURRENT TEAMMATES") if current_teammate else ("БЫВШИЕ ТОВАРИЩИ" if ru else "FORMER TEAMMATES")
		Connections._connection_chip(ui,team_header,team_status_caption,Color("#83d5b5") if current_teammate else Color("#d6b27b"))
		team_body.add_child(team_header)
		var team_summary := "Периодов в составе: %d · Вместе: %d дн." % [valid_spells.size(),total_team_days] if ru else "%d roster spells · %d days together" % [valid_spells.size(),total_team_days]
		if imported_team_history:
			team_summary="Состав восстановлен из старого сохранения; точные даты до восстановления неизвестны." if ru else "Roster restored from an older save; exact dates before restoration are unknown."
		elif valid_spells.is_empty():
			team_summary="Были в одном составе; точные даты не сохранились." if ru else "Former teammates; exact dates were not retained."
		if not last_club.is_empty():
			team_summary+=" · "+last_club
		team_body.add_child(ui._label(team_summary,11,WHITE,false))
		panel.add_child(team_card)

	events.reverse()
	var event_section := VBoxContainer.new()
	event_section.add_theme_constant_override("separation",5)
	var event_header := HBoxContainer.new()
	var event_heading: Label=ui._label("ХРОНИКА ОТНОШЕНИЙ" if ru else "RELATIONSHIP TIMELINE",11,WHITE,true)
	event_heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	event_header.add_child(event_heading)
	event_header.add_child(ui._label(("СОБЫТИЯ · %d" if ru else "EVENTS · %d") % events.size(),10,MUTED,true))
	event_section.add_child(event_header)
	var shown := 0
	for event in events:
		if shown>=5:
			break
		if not event is Dictionary:
			continue
		var key := str(event.get("key",""))
		var event_title := ""
		var event_tint := Color("#8fc9ed")
		match key:
			"FRIEND_ADDED":
				event_title="Добавили друг друга в друзья" if ru else "Became FACEIT friends"
			"FRIENDSHIP_IMPORTED":
				event_title="История дружбы восстановлена из старого сохранения" if ru else "Friendship restored from an older save"
			"TEAM_JOINED":
				event_title="Попали в один состав" if ru else "Joined the same roster"
				event_tint=Color("#83d5b5")
			"TEAM_HISTORY_IMPORTED":
				event_title="История состава восстановлена из старого сохранения" if ru else "Roster history restored from an older save"
				event_tint=Color("#d6b27b")
			"TEAM_REJOINED":
				event_title="Снова стали товарищами по команде" if ru else "Rejoined the same roster"
				event_tint=Color("#83d5b5")
			"TEAM_LEFT":
				event_title="Разошлись по командам, сохранив дружбу" if ru else "Moved to different teams; friendship stayed"
				event_tint=Color("#e6a16c")
			"FIRST_MATCH":
				event_title="Первый совместный матч" if ru else "First match together"
			"FIRST_POSITIVE_CONTACT":
				event_title="Первый хороший разговор" if ru else "First positive conversation"
				event_tint=Color("#83d5b5")
			"CONTACTS_5","CONTACTS_10","CONTACTS_20","CONTACTS_40":
				event_title="Дней общения: %d" % int(event.get("count",0)) if ru else "%d days in contact" % int(event.get("count",0))
			"MATCHES_5","MATCHES_10","MATCHES_25","MATCHES_50","MATCHES_100":
				event_title="Совместных матчей: %d" % int(event.get("count",0)) if ru else "%d matches together" % int(event.get("count",0))
			"FRIENDSHIP_LEVEL_2","FRIENDSHIP_LEVEL_3","FRIENDSHIP_LEVEL_4":
				var milestone_level := int(event.get("level",int(key.get_slice("_",2))))
				event_title="Новый уровень дружбы: %s" % names[clampi(milestone_level,1,4)] if ru else "Friendship reached: %s" % names[clampi(milestone_level,1,4)]
				event_tint=Color("#e9c27b")
		if event_title.is_empty():
			continue
		var club := str(event.get("club",""))
		var day_text := "ДЕНЬ %d" % int(event.get("day",0)) if ru else "DAY %d" % int(event.get("day",0))
		var event_card := PanelContainer.new()
		var event_skin := Connections._connection_style(ui,Color("#101a25"),Color("#2a3948"),7,6)
		event_skin.border_width_left=3
		event_skin.border_color=event_tint
		event_card.add_theme_stylebox_override("panel",event_skin)
		var event_row := HBoxContainer.new()
		event_row.add_theme_constant_override("separation",8)
		event_card.add_child(event_row)
		var day_badge := PanelContainer.new()
		day_badge.add_theme_stylebox_override("panel",Connections._connection_style(ui,event_tint.darkened(0.82),event_tint.darkened(0.4),6,5))
		day_badge.add_child(ui._label(day_text,9,event_tint,true))
		event_row.add_child(day_badge)
		var event_copy := VBoxContainer.new()
		event_copy.add_theme_constant_override("separation",1)
		event_copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		event_row.add_child(event_copy)
		var event_label: Label=ui._label(event_title,11,WHITE,true)
		event_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		event_copy.add_child(event_label)
		if not club.is_empty() and key in ["TEAM_JOINED","TEAM_REJOINED","TEAM_LEFT"]:
			event_copy.add_child(ui._label(club,10,MUTED,false))
		event_section.add_child(event_card)
		shown+=1
	if shown==0:
		event_section.add_child(ui._label("История будет пополняться после матчей и общения." if ru else "History will grow as you play and stay in touch.",11,MUTED,false))
	elif events.size()>shown:
		event_section.add_child(ui._label("Ещё %d более ранних событий" % (events.size()-shown) if ru else "%d earlier events not shown" % (events.size()-shown),10,MUTED,false))
	panel.add_child(Link._link_divider())
	panel.add_child(event_section)

static func friendship_controls(ui,parent: Control,id: String) -> void:
	var ru: bool = ui.ui_language=="ru"
	if Rules.is_blocked(ui.career,id):
		var blocked_row := HFlowContainer.new()
		blocked_row.add_theme_constant_override("h_separation",7)
		parent.add_child(blocked_row)
		Connections._connection_chip(ui,blocked_row,"ИГРОК ЗАБЛОКИРОВАН" if ru else "PLAYER BLOCKED",RED)
		var unblock: Button=ui._button("РАЗБЛОКИРОВАТЬ" if ru else "UNBLOCK",Callable(ui,"_set_npc_restriction").bind(id,"blocked",false),false)
		unblock.disabled=ui.match_busy or ui.activity_busy
		Connections._connection_button(ui,unblock,Color("#83d5b5"),true)
		blocked_row.add_child(unblock)
		return

	if World.current_team_friend_ids(ui.career,"you").has(id):
		var teammate_row := HFlowContainer.new()
		teammate_row.add_theme_constant_override("h_separation",7)
		parent.add_child(teammate_row)
		Connections._connection_chip(ui,teammate_row,"ТОВАРИЩ ПО КОМАНДЕ · ДРУГ FACEIT" if ru else "TEAMMATE · FACEIT FRIEND",GREEN)
		var muted := Rules.is_muted(ui.career,id)
		var mute_button: Button=ui._button(("РАЗМЬЮТИТЬ" if muted else "ЗАГЛУШИТЬ") if ru else ("UNMUTE" if muted else "MUTE"),Callable(ui,"_set_npc_restriction").bind(id,"muted",not muted),false)
		mute_button.disabled=ui.match_busy or ui.activity_busy
		Connections._connection_button(ui,mute_button,Color("#83d5b5") if muted else Color("#8fc9ed"),muted)
		teammate_row.add_child(mute_button)
		var block_button: Button=ui._button("ЗАБЛОКИРОВАТЬ" if ru else "BLOCK",Callable(ui,"_set_npc_restriction").bind(id,"blocked",true),false)
		block_button.disabled=ui.match_busy or ui.activity_busy
		Connections._connection_button(ui,block_button,RED)
		teammate_row.add_child(block_button)
		return

	var status := Rules.friend_status(ui.career,id)
	var reason := Rules.friend_request_reason(ui.career,id)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",7)
	row.add_theme_constant_override("v_separation",5)
	parent.add_child(row)
	if status=="FRIEND":
		var remove: Button=ui._button("УДАЛИТЬ ИЗ ДРУЗЕЙ" if ru else "REMOVE FRIEND",Callable(ui,"_set_friend").bind(id,false),false)
		remove.disabled=ui.match_busy or ui.activity_busy
		Connections._connection_button(ui,remove,RED)
		row.add_child(remove)
		var block_button: Button=ui._button("ЗАБЛОКИРОВАТЬ" if ru else "BLOCK",Callable(ui,"_set_npc_restriction").bind(id,"blocked",true),false)
		block_button.disabled=ui.match_busy or ui.activity_busy
		Connections._connection_button(ui,block_button,RED)
		row.add_child(block_button)
		var state := Rules.social(ui.career)
		var history := Dialogue.friendship(ui.career,state,id)
		var bond := Dialogue.bond(state,id)
		var level := clampi(int(history.get("level",1)),1,4)
		var names := ["","Друг","Приятель","Близкий друг","Давний друг"] if ru else ["","Friend","Established friend","Close friend","Longtime friend"]
		var status_row := HFlowContainer.new()
		status_row.add_theme_constant_override("h_separation",6)
		parent.add_child(status_row)
		Connections._connection_chip(ui,status_row,names[level].to_upper(),GREEN if level>=3 and bool(history.get("active",false)) else Color("#aeb8c6"))
		Connections._connection_chip(ui,status_row,("ДОВЕРИЕ %d/100" if ru else "TRUST %d/100") % int(bond.get("trust",40)),Color("#83d5b5"))
		Connections._connection_chip(ui,status_row,("%d МАТЧЕЙ" if ru else "%d MATCHES") % int(history.get("matches",0)),Color("#8fc9ed"))
		return

	if status=="PENDING":
		Connections._connection_chip(ui,row,"ОЖИДАЕМ ОТВЕТА" if ru else "AWAITING RESPONSE",Color("#d6b27b"))
		var cancel: Button=ui._button("ОТМЕНИТЬ ЗАПРОС" if ru else "CANCEL REQUEST",Callable(ui,"_cancel_friend_request").bind(id),false)
		cancel.disabled=ui.match_busy or ui.activity_busy
		Connections._connection_button(ui,cancel,Color("#d6b27b"))
		row.add_child(cancel)
		return

	if status=="INCOMING":
		var accept: Button=ui._button("ПРИНЯТЬ ЗАПРОС В ДРУЗЬЯ" if ru else "ACCEPT FRIEND REQUEST",Callable(ui,"_respond_friend_request").bind(id,true),true)
		var eligibility := Rules.friend_accept_reason(ui.career,id)
		accept.disabled=ui.match_busy or ui.activity_busy or not eligibility.is_empty()
		accept.tooltip_text=ui._t(eligibility) if not eligibility.is_empty() else accept.text
		Connections._connection_button(ui,accept,Color("#83d5b5"),true)
		row.add_child(accept)
		var decline: Button=ui._button("ОТКЛОНИТЬ" if ru else "DECLINE",Callable(ui,"_respond_friend_request").bind(id,false),false)
		decline.disabled=ui.match_busy or ui.activity_busy
		Connections._connection_button(ui,decline,RED)
		row.add_child(decline)
		return

	var request: Button=ui._button("ОТПРАВИТЬ ЗАПРОС В ДРУЗЬЯ" if ru else "SEND FRIEND REQUEST",Callable(ui,"_set_friend").bind(id,true),true)
	request.disabled=ui.match_busy or ui.activity_busy or not reason.is_empty()
	Connections._connection_button(ui,request,Color("#83d5b5"),true)
	row.add_child(request)
	if not reason.is_empty():
		var explanation: Label=ui._label(ui._t(reason),11,MUTED,false)
		explanation.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(explanation)
	var state := Rules.social(ui.career)
	var impression: Label=ui._label(Rules.impression_label(ui.career,id),12,GREEN if Rules.friend_interest(ui.career,id)>=0.35 else MUTED,false)
	impression.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(impression)
	var shared_record: Variant=state.get("shared_matches",{}).get(id,{})
	var played := int(shared_record.get("played",0)) if shared_record is Dictionary else 0
	var trust := int(Dialogue.bond(state,id).get("trust",40))
	parent.add_child(ui._label(("%s: %d · %s: %d/100" if ru else "%s: %d · %s: %d/100") % [("ИГРАЛИ ВМЕСТЕ" if ru else "GAMES TOGETHER"),played,("ДОВЕРИЕ" if ru else "TRUST"),trust],11,MUTED,false))
	if status in ["DECLINED","EXPIRED","CANCELLED","FRIENDSHIP ENDED"]:
		var status_text := status
		if ru:
			match status:
				"DECLINED": status_text="ОТКЛОНЁН"
				"EXPIRED": status_text="ИСТЁК"
				"CANCELLED": status_text="ОТМЕНЁН"
				"FRIENDSHIP ENDED": status_text="ДРУЖБА ПРЕКРАЩЕНА"
		parent.add_child(ui._label(("ПОСЛЕДНИЙ ЗАПРОС: " if ru else "LAST REQUEST: ")+status_text,10,MUTED,false))

static func sorted_friends(s: Dictionary) -> Array:
	return party_friends(s)

static func bond_panel(ui, card: Control, id: String) -> void:
	var s := Rules.social(ui.career)
	var value := Dialogue.bond(s, id)
	card.add_child(ui._label("%s · %s" % [ui._t(Dialogue.relationship(s, id)), ui._t(Dialogue.style(id))], 14, GREEN, true))
	for item in [["TRUST", "trust"], ["CHEMISTRY", "chemistry"], ["TENSION", "tension"]]:
		card.add_child(ui._label("%s: %d / 100" % [ui._t(item[0]), int(value[item[1]])], 12, WHITE, true))
		card.add_child(ui._progress(float(value[item[1]]), RED if item[1] == "tension" else GREEN))
	var traits := Dialogue.traits(id)
	card.add_child(ui._label("%s: %d · %s: %d · %s: %d" % [ui._t("PATIENCE"), int(traits["patience"]), ui._t("SOCIABILITY"), int(traits["sociability"]), ui._t("AMBITION"), int(traits["ambition"])], 11, MUTED, false))
	card.add_child(ui._button("ОТКРЕПИТЬ ДРУГА" if bool(value["favorite"]) else "ЗАКРЕПИТЬ ДРУГА", Callable(ui, "_favorite_friend").bind(id), false))

static func condition_card(ui, parent: Control, profile: Dictionary, editable: bool) -> void:
	var state := Form.ensure(profile)
	var in_profile: bool=ui.faceit_workspace and ui.active_page=="PROFILE"
	var card: VBoxContainer = preload("res://scripts/faceit_profile_dossier.gd").section(parent,"Состояние игрока") if in_profile else ui._card(parent,"ТЕКУЩЕЕ СОСТОЯНИЕ","ВРЕМЕННОЕ СОСТОЯНИЕ / ПОСТОЯННЫЙ OVR НЕ МЕНЯЕТСЯ",0)
	var base := float(profile.get("skill",34.0))
	var effective := Form.effective_ovr(base,state)
	var modifier := Form.modifier(state)
	var medical := Injuries.describe(profile,int(ui.career.get("day",1)),ui.ui_language=="ru")
	if not medical.is_empty():
		var injury_label: Label = ui._label(medical,14,RED,true)
		injury_label.name = "ConditionInjuryStatus"
		injury_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(injury_label)
	var training_view: bool=str(ui.active_page)=="TRAINING" and not ui.faceit_workspace
	if training_view or in_profile:
		card.add_theme_constant_override("separation",9)
		var status_name:=str({"ON FIRE":"На пике","GOOD":"Хорошая форма","STEADY":"Стабильная форма","OUT OF FORM":"Не в форме","SLUMP":"Спад формы"}.get(Form.label(state),""))
		var status: Label=ui._label(status_name,16,GREEN if modifier>=0.0 else RED,true)
		card.add_child(status)
		if in_profile: card.add_child(ui._label("Форма временно влияет на готовность. Базовый OVR сохраняется.",15,MUTED,false))
		var readings := HFlowContainer.new()
		readings.add_theme_constant_override("h_separation",8)
		readings.add_theme_constant_override("v_separation",6)
		card.add_child(readings)
		var ru: bool=ui.ui_language=="ru"
		for item in [[("БАЗОВЫЙ OVR" if ru else "BASE OVR"),"%.1f"%base,Color("#ff922f")],[("ГОТОВНОСТЬ" if ru else "READINESS"),"%.1f"%effective,Color("#b39aff")],[("ВЛИЯНИЕ ФОРМЫ" if ru else "FORM EFFECT"),"%+.1f"%modifier,GREEN if modifier>=0.0 else RED]]:
			var tile: VBoxContainer=ui._card(readings,"","",0)
			tile.add_theme_constant_override("separation",3)
			var padding := tile.get_parent() as MarginContainer
			padding.add_theme_constant_override("margin_top",5)
			padding.add_theme_constant_override("margin_bottom",5)
			padding.add_theme_constant_override("margin_left",8)
			padding.add_theme_constant_override("margin_right",8)
			tile.add_child(ui._label(str(item[0]),11,MUTED,true))
			tile.add_child(ui._label(str(item[1]),24,item[2],true))
	else:
		card.add_child(ui._label(ui._t("%s · %.1f OVR / %.1f readiness · %+.1f power") % [ui._t(Form.label(state)),base,effective,modifier],16,GREEN if modifier>=0.0 else RED,true))
	for key in ["form","fatigue","confidence"]:
		var row := HBoxContainer.new()
		card.add_child(row)
		var condition_labels := {"form":"ФОРМА","fatigue":"УСТАЛОСТЬ","confidence":"УВЕРЕННОСТЬ"}
		var heading: Label = ui._label(str(condition_labels.get(key,str(key).to_upper())),12,WHITE,true)
		heading.custom_minimum_size.x = 115
		row.add_child(heading)
		var color := RED if (key=="fatigue" and float(state[key])>55.0) or (key!="fatigue" and float(state[key])<40.0) else GREEN
		var bar: ProgressBar = ui._progress(float(state[key]),color)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(bar)
		row.add_child(ui._label("%.1f / 100" % float(state[key]),12,MUTED,true))
	if editable:
		card.add_child(ui._label("Матчи и тренировки накапливают усталость. Отдых снижает её на 8 пунктов, восемь часов сна — на 48. При усталости 60 матчмейкинг и тренировки недоступны.",12,MUTED,false))
		var rest: Button = ui._button("ОТДЫХ 60 МИН",Callable(ui,"_calendar_rest"),true)
		rest.disabled = ui.match_busy or ui.activity_busy or not ui._calendar_reason("REST").is_empty()
		card.add_child(rest)
		var history: Array = state["history"]
		if not history.is_empty():
			var recent := PackedStringArray()
			for i in range(maxi(0,history.size()-7),history.size()):
				recent.append(str(roundi(float(history[i]["form"]))))
			card.add_child(ui._label("НЕДАВНЯЯ ФОРМА  ·  "+"  /  ".join(recent),12,WHITE,true))
