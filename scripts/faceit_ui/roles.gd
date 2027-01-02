extends "res://scripts/faceit_ui/kit.gd"

const Challenges = preload("res://scripts/faceit_ui/challenges.gd")
const Rivals = preload("res://scripts/faceit_ui/rivals.gd")

static func post_match(ui, parent: Control, result: Dictionary) -> void:
	Challenges.duel_challenges(ui,parent,result)
	var card: VBoxContainer = ui._card(parent, "ПОСЛЕ МАТЧА", "ЧАТ КОМАНДЫ / РЕЗУЛЬТАТЫ ГОЛОСОВАНИЯ", 0)
	var plan: Dictionary = result.get("lobby", {}).get("role_plan_ours", {})
	if plan.has("signature"):
		card.add_child(ui._label(ui._t("Negotiation: %s · commitment %+.2f · tension %.1f") % [plan.get("style", "BALANCED"), float(plan.get("commitment", 0.0)), float(plan["friction"])], 12, GREEN, true))
	var localized: bool=ui.ui_language=="ru" and result.has("team_chat_ru")
	for line in result.get("team_chat_ru" if localized else "team_chat", []):
		if Rules.visible_chat(ui.career, result.get("lobby", {}).get("ours", []), str(line)):
			card.add_child(ui._label(str(line) if localized else Dialogue.localize_legacy(str(line),ui.ui_language), 13, MUTED, false))
	var lobby: Dictionary = result.get("lobby", {})
	var state := Rules.social(ui.career)
	for note in Memories.array(result.get("rival_notes")):
		var id := str(note.get("id",""))
		if not id in state["muted"] and not id in state["blocked"]:
			var remark: Label = ui._label(str(note.get("name",id))+": "+Rivals._rival_remark(ui,str(note.get("kind",""))),13,WHITE,false)
			remark.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if str(note.get("kind",""))==Special.REMARK: remark.name="EvilArthasWinRemark"
			card.add_child(remark)
	var new_followers: Array = result.get("new_followers",[])
	for follower in new_followers:
		var id := str(follower)
		var person := World.profile(ui.career,id)
		if person.is_empty():
			continue
		var notice := HFlowContainer.new()
		card.add_child(notice)
		notice.add_child(ui._profile_button(id,str(person["name"]),24))
		notice.add_child(ui._label("Подписался на тебя" if ui.ui_language=="ru" else "Followed you",12,GREEN,true))
	var offers: Array = result.get("social_offers",[])
	for offer in offers:
		var id := str(offer.get("id",""))
		var p := World.profile(ui.career,id)
		if p.is_empty() or Rules.is_blocked(ui.career,id):
			continue
		var kind := str(offer.get("type",""))
		if kind=="DUEL": continue # direct launch card above
		var active: bool = not Rules.is_muted(ui.career,id) if kind=="MESSAGE" else (id in state["duel_offers"] if kind=="DUEL" else (id in state["invites"] if kind=="PARTY" else Rules.friend_status(ui.career,id)=="INCOMING"))
		if not active:
			continue
		var notice := HFlowContainer.new()
		card.add_child(notice)
		notice.add_child(ui._profile_button(id,str(p["name"]),24))
		notice.add_child(ui._label(("НАПИСАЛ ТЕБЕ" if ui.ui_language=="ru" else "SENT YOU A MESSAGE") if kind=="MESSAGE" else (("ВЫЗВАЛ НА 1×1" if ui.ui_language=="ru" else "CHALLENGED YOU TO 1V1") if kind=="DUEL" else ("ХОЧЕТ СЫГРАТЬ СНОВА" if kind=="PARTY" else "SENT YOU A FRIEND REQUEST")),12,GREEN,true))
		notice.add_child(ui._label(str(offer.get("reason","ОСТАВИЛ ХОРОШЕЕ ВПЕЧАТЛЕНИЕ")),11,MUTED,false))
		if kind=="MESSAGE":
			notice.add_child(ui._button("НАПИСАТЬ",Callable(ui,"_open_social_contact").bind(id),false))
		else:
			notice.add_child(ui._button("ПРИГЛАШЕНИЯ" if kind in ["PARTY","DUEL"] else "ВХОДЯЩИЕ ЗАПРОСЫ",Callable(ui,"_open_duel_offers") if kind=="DUEL" else Callable(ui,"_set_social_tab").bind("INVITES" if kind=="PARTY" else "INCOMING"),false))
	for key in ["map_votes"]:
		var values: Dictionary = lobby.get(key, {})
		if not values.is_empty():
			var parts := PackedStringArray()
			for option in values:
				parts.append("%s %d" % [option, int(values[option])])
			card.add_child(ui._label("  ·  ".join(parts), 12, WHITE, false))
	if not lobby.is_empty():
		var reports: VBoxContainer = ui._card(parent, "ЖАЛОБА НА ИГРОКА", "Выбери игрока, чтобы открыть форму жалобы.", 0)
		var row := HFlowContainer.new()
		reports.add_child(row)
		for p in lobby.get("ours", []) + lobby.get("theirs", []):
			if p["id"] != "you":
				var report: Button = ui._profile_button(str(p["id"]), str(p["name"]), 22,120,"SOCIAL")
				report.name = "FaceitReport_" + str(p["id"])
				row.add_child(report)
		var rematch: Button = ui._button("РЕВАНШ С ТЕМ ЖЕ СОСТАВОМ", Callable(ui, "_request_rematch"), true)
		var reason: String = ui._calendar_reason("FACEIT")
		rematch.disabled = ui.match_busy or ui.activity_busy or not reason.is_empty()
		rematch.tooltip_text = ui._t(reason) if not reason.is_empty() else rematch.text
		card.add_child(rematch)
	card.add_child(ui._button("ДРУЗЬЯ И ПРИГЛАШЕНИЯ", Callable(ui, "_set_social_tab").bind("INVITES"), false))

static func _role_kd_panel(ui,parent: Control,role: String,period: String,summary: Dictionary,tint: Color) -> void:
	var panel := PanelContainer.new()
	panel.name="RoleKD_%s_%s"%[role,period]
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.y=62
	var available := bool(summary.get("available",false))
	var kd := float(summary.get("kd",-1.0))
	var maps := int(summary.get("matches",0))
	var kills := int(summary.get("kills",0))
	var deaths := int(summary.get("deaths",0))
	var value_ink := MUTED
	if available:
		value_ink=Color("#a8e66a") if kd>=1.15 else (Color("#e7c879") if kd>=0.95 else Color("#ed8982"))
	var skin := StyleBoxFlat.new()
	skin.bg_color=Color(tint.r,tint.g,tint.b,0.055)
	skin.border_color=Color(tint.r,tint.g,tint.b,0.19)
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(7)
	skin.content_margin_left=10
	skin.content_margin_right=10
	skin.content_margin_top=7
	skin.content_margin_bottom=7
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",3)
	panel.add_child(stack)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation",6)
	stack.add_child(heading)
	var period_label: Label = ui._label(ui._t(period),9,tint,true)
	period_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(period_label)
	heading.add_child(ui._label(ui._t("%d maps")%maps,9,MUTED,true))
	var detail := HBoxContainer.new()
	detail.add_theme_constant_override("separation",7)
	stack.add_child(detail)
	detail.add_child(ui._label("%.2f"%kd if available else "—",18,value_ink,true))
	detail.add_child(ui._label("K/D",9,MUTED,true))
	var totals: Label = ui._label("K %d   ·   D %d"%[kills,deaths],9,MUTED,false)
	totals.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	totals.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	totals.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	detail.add_child(totals)
	panel.tooltip_text=ui._t("%d maps · %d kills / %d deaths")%[maps,kills,deaths]

static func _role_mastery_bar(value: float,tint: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value=0.0
	bar.max_value=100.0
	bar.value=clampf(value,0.0,100.0)
	bar.show_percentage=false
	bar.custom_minimum_size.y=7
	bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var track := StyleBoxFlat.new()
	track.bg_color=Color("#343434")
	track.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color=tint
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background",track)
	bar.add_theme_stylebox_override("fill",fill)
	return bar

static func role_card(ui, parent: Control, p: Dictionary, editable: bool, compact: bool = false) -> void:
	Roles.init_profile(p)
	var in_profile: bool=ui.faceit_workspace and compact and ui.active_page=="PROFILE"
	var card: VBoxContainer
	if in_profile:
		var dossier=preload("res://scripts/faceit_profile_dossier.gd")
		card=dossier.section(parent,"Мастерство ролей")
		dossier.caption_row(card,"Основная роль",Roles.Choice.title(str(p.preferred_role),true))
	else:
		card=ui._card(parent,"ROLE MASTERY",ui._t("PREFERRED: %s · INDIVIDUAL PROFICIENCY") % p["preferred_role"],0)
	var rows: VBoxContainer = RuntimeUI.bounded_list(card,410 if in_profile else 300,"TrainingRoleList") if compact else card
	rows.add_theme_constant_override("separation",8)
	var current_day := int(ui.career.get("day",1))
	for role in Roles.ROLES:
		var tint: Color=RoleDisplay.ink(role)
		var is_preferred: bool=p["preferred_role"]==role
		var group: BoxContainer = HBoxContainer.new() if compact else VBoxContainer.new()
		group.add_theme_constant_override("separation",8)
		rows.add_child(group)
		var role_panel := PanelContainer.new()
		role_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var shell := StyleBoxFlat.new()
		var training_view: bool=str(ui.active_page)=="TRAINING" and not ui.faceit_workspace
		shell.bg_color=(Color("#39291e") if is_preferred else Color("#27202b")) if training_view else (Color("#202020") if is_preferred else Color("#1b1b1b"))
		shell.border_color=(Color("#ff922f") if is_preferred else Color("#514052")) if training_view else (Color(tint.r,tint.g,tint.b,0.40) if is_preferred else Color("#343434"))
		shell.set_border_width_all(1)
		shell.set_corner_radius_all(8)
		shell.content_margin_left=9
		shell.content_margin_right=10
		shell.content_margin_top=8
		shell.content_margin_bottom=8
		role_panel.add_theme_stylebox_override("panel",shell)
		group.add_child(role_panel)
		var frame := HBoxContainer.new()
		frame.add_theme_constant_override("separation",9)
		role_panel.add_child(frame)
		var accent := ColorRect.new()
		accent.color=Color(tint.r,tint.g,tint.b,0.88)
		accent.custom_minimum_size=Vector2(3,0)
		accent.size_flags_vertical=Control.SIZE_EXPAND_FILL
		frame.add_child(accent)
		var content := VBoxContainer.new()
		content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation",6)
		frame.add_child(content)
		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation",8)
		content.add_child(header)
		var identity := VBoxContainer.new()
		identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		identity.add_theme_constant_override("separation",1)
		header.add_child(identity)
		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation",7)
		identity.add_child(title_row)
		title_row.add_child(ui._label(ui._t(role),18 if in_profile else 13,tint,true))
		if is_preferred:
			title_row.add_child(ui._label(ui._t("MAIN ROLE"),8,Color("#d6f39c"),true))
		var description: Label=ui._label(ui._t(str(Roles.DESCRIPTIONS[role])),10,MUTED,false)
		description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		identity.add_child(description)
		var mastery := HBoxContainer.new()
		mastery.add_theme_constant_override("separation",4)
		mastery.alignment=BoxContainer.ALIGNMENT_END
		header.add_child(mastery)
		var skill := Roles.skill(p,role)
		mastery.add_child(ui._label("%.1f"%skill,16,WHITE,true))
		mastery.add_child(ui._label("/ 100",9,MUTED,true))
		mastery.add_child(ui._label("· %d"%int(p["role_matches"].get(role,0)),9,MUTED,false))
		content.add_child(_role_mastery_bar(skill,tint))
		var periods := HBoxContainer.new()
		periods.add_theme_constant_override("separation",7)
		content.add_child(periods)
		_role_kd_panel(ui,periods,role,"30D",CareerStats.role_kd(ui.career,role,30,current_day),tint)
		_role_kd_panel(ui,periods,role,"365D",CareerStats.role_kd(ui.career,role,365,current_day),tint)
		if editable:
			var actions: Container=VBoxContainer.new() if compact else HBoxContainer.new()
			actions.add_theme_constant_override("separation",6)
			if compact: actions.custom_minimum_size.x=205
			group.add_child(actions)
			var choose: Button=ui._button("ВЫБРАНО" if is_preferred else "ВЫБРАТЬ РОЛЬ",Callable(ui,"_set_preferred_role").bind(role),is_preferred)
			choose.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or is_preferred
			RuntimeUI.set_button_hint(choose,ui._t("This role is already preferred.") if is_preferred else ui._t("Finish the current activity first."))
			actions.add_child(choose)
			if ui.faceit_workspace and compact:
				choose.name="DossierChooseRole_"+str(role)
				choose.set_meta("dossier_fit_action",true)
			var train: Button=ui._button("ТРЕНИРОВАТЬ РОЛЬ",Callable(ui,"_train_role").bind(role),false)
			train.disabled=ui.match_busy or ui.activity_busy or not ui._calendar_reason("TRAINING").is_empty() or skill>=99.0 or float(Attributes.progress_state(Attributes.ensure(ui.career))["used"]) >= Attributes.DAILY_PRACTICE_LIMIT-0.00001
			if train.disabled:
				var training_reason: String=ui._t("Finish the current activity first.") if ui.match_busy or ui.activity_busy else ui._t(ui._calendar_reason("TRAINING"))
				if training_reason.is_empty():
					training_reason=ui._t("Role mastery has reached its training limit.") if skill>=99.0 else ui._t("Daily training limit reached.")
				RuntimeUI.set_button_hint(train,training_reason)
			actions.add_child(train)
			if ui.faceit_workspace and compact:
				train.name="DossierTrainRole_"+str(role)
				train.set_meta("dossier_fit_action",true)
