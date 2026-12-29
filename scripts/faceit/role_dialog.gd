extends RefCounted

const Chemistry = preload("res://scripts/team_chemistry.gd")
const CTPositions = preload("res://scripts/ct_positions.gd")
const Respect = preload("res://scripts/player_respect.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const VisualAssets = preload("res://scripts/visual_assets.gd")
const FaceitRules = preload("res://scripts/faceit_rules.gd")
const Roles = preload("res://scripts/role_system.gd")
const TEXT := InterfaceUI.TEXT
const MUTED := InterfaceUI.MUTED
const ACCENT := InterfaceUI.ACCENT
const Negotiation = preload("res://scripts/role_negotiation.gd")
const Swap = preload("res://scripts/faceit/role_swap.gd")


static func build(ui: Control, parent: Control) -> void:
	var ru: bool = ui.ui_language == "ru"
	var map_name: String = ui.pending_lobby["map"]
	var hero: VBoxContainer = ui._card(parent, "", "", 0)
	var headline := HBoxContainer.new()
	hero.add_child(headline)
	headline.add_child(VisualAssets.view(VisualAssets.map_art(map_name), Vector2(92, 48)))
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	headline.add_child(title)
	title.add_child(ui._label("РАСПРЕДЕЛЕНИЕ РОЛЕЙ" if ru else "ROLE SELECTION", 21, TEXT, true))
	title.add_child(ui._label(map_name + " · " + ("Согласуй позиции до разминки" if ru else "Agree positions before warmup"), 13, MUTED, false))
	var assigned: Label = ui._label(("Тебе назначено: %s / %s" if ru else "Assigned to you: %s / %s") % [ui._t(str(ui.role_preview["roles"]["you"])), ui._t(str(ui.role_preview["ct"]["you"]))], 19, ACCENT, true)
	assigned.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero.add_child(assigned)
	var answer: Dictionary = ui.negotiation_context.get("swap_answer",{})
	if not answer.is_empty() and ui.role_preview.roles==answer.roles:
		var note := "Ты поменялся ролями с %s на этот матч." % answer.nick if answer.accepted else "Ты оставил роль за собой."
		var receipt: Label = ui._label(note,14,TEXT,false)
		receipt.name = "RoleSwapReceipt"
		receipt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hero.add_child(receipt)
	var position_hint: Label = ui._label("CT · "+CTPositions.short_hint(map_name,str(ui.role_preview["ct"]["you"]),ru)+" | T · "+CTPositions.role_hint(str(ui.role_preview["roles"]["you"]),ru),13,TEXT,false)
	position_hint.name = "AssignedPositionHint"
	position_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero.add_child(position_hint)
	var chemistry_snapshot: Dictionary = ui.pending_lobby.duplicate()
	Chemistry.freeze(ui.career,chemistry_snapshot)
	var chemistry_scores: Array=chemistry_snapshot.get("chemistry",{}).get("scores",[])
	var chemistry_hint: Label = ui._label(("Сыгранность команды: %.0f/100" if ru else "Team chemistry: %.0f/100")%Chemistry.team_mean(chemistry_scores,0),12,MUTED,false)
	chemistry_hint.name="RoleTeamChemistry"
	chemistry_hint.tooltip_text="50 — нейтрально. Основано на совместных матчах." if ru else "50 is neutral. Based on shared matches."
	chemistry_hint.mouse_filter=Control.MOUSE_FILTER_PASS
	hero.add_child(chemistry_hint)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 8)
	parent.add_child(row)
	var choices: VBoxContainer = ui._card(row, "ТВОЙ ВЫБОР" if ru else "YOUR CHOICE", "", 0)
	(choices.get_parent().get_parent() as Control).custom_minimum_size.x = 320
	choices.add_child(ui._label("T · Роль / навык" if ru else "T · Role / skill", 13, MUTED, true))
	var personal: Dictionary = Roles.player_data(ui.career)
	var buttons := HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", 5)
	buttons.add_theme_constant_override("v_separation", 5)
	choices.add_child(buttons)
	for role in Roles.ROLES:
		var button: Button = ui._button("%s\n%.1f" % [ui._t(role), Roles.skill(personal, role)], Callable(ui, "_choose_match_role").bind(role), role == ui.requested_role)
		button.name = "RoleChoice_" + str(role)
		button.custom_minimum_size = Vector2(100, 54)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = ui._t(role) + " · " + CTPositions.role_hint(role,ru)
		buttons.add_child(button)
	choices.add_child(ui._label("CT · Позиция" if ru else "CT · Position", 13, MUTED, true))
	var pos := OptionButton.new()
	pos.name = "RoleCTPosition"
	pos.custom_minimum_size.y = 34
	var options: Array = ["AUTO"] + Roles.positions(map_name)
	pos.fit_to_longest_item = false
	pos.clip_text = true
	pos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for option in options:
		var hint := CTPositions.short_hint(map_name,str(option),ru)
		pos.add_item(ui._t(option) + (" · "+hint if not hint.is_empty() else ""))
		pos.get_popup().set_item_tooltip(pos.item_count-1,CTPositions.hint(map_name,str(option),ru))
	pos.select(maxi(0, options.find(ui.requested_ct)))
	pos.item_selected.connect(func(i: int): ui._choose_ct("" if i == 0 else str(options[i])))
	choices.add_child(pos)
	var selection_hint: Label = ui._label("T · "+CTPositions.role_hint(ui.requested_role,ru)+(" | CT · "+CTPositions.hint(map_name,ui.requested_ct,ru) if ui.requested_ct in Roles.positions(map_name) else ""),13,TEXT,false)
	selection_hint.name = "RequestedPositionHint"
	selection_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	choices.add_child(selection_hint)
	var insist := CheckButton.new()
	insist.name = "RoleInsist"
	insist.text = "Настоять на своём" if ru else "Firmly defend my request"
	insist.tooltip_text = "Не гарантирует роль или CT-позицию. Мастерство и общий план одинаково важны для всех; давление влияет на отношения." if ru else "Does not guarantee a role or CT position. Equal skill-based rules apply to everyone; pressure affects relationships."
	insist.button_pressed = ui.insist_role
	insist.toggled.connect(Callable(ui, "_set_insist"))
	choices.add_child(insist)
	choices.add_child(ui._label("Подход к переговорам" if ru else "Negotiation approach", 13, MUTED, true))
	var style_picker := OptionButton.new()
	style_picker.name = "RoleApproach"
	for style in Negotiation.STYLES:
		style_picker.add_item(ui._t(style))
	style_picker.select(maxi(0, Negotiation.STYLES.find(ui.negotiation_context.get("style", "BALANCED"))))
	style_picker.item_selected.connect(Callable(ui, "_choose_negotiation_style"))
	choices.add_child(style_picker)
	choices.add_child(ui._label("Кого поддержать" if ru else "Back a teammate", 13, MUTED, true))
	var support_picker := OptionButton.new()
	support_picker.name = "RoleSupport"
	var support_ids: Array = [""]
	support_picker.add_item(ui._t("NO SPECIFIC ALLY"))
	for p in ui.pending_lobby["ours"]:
		if p["id"] == "you":
			continue
		support_ids.append(str(p["id"]))
		support_picker.add_item(str(p["name"]))
	support_picker.select(maxi(0, support_ids.find(ui.negotiation_context.get("backed_id", ""))))
	support_picker.item_selected.connect(func(i: int): ui._back_teammate(str(support_ids[i])))
	choices.add_child(support_picker)
	var lineup: VBoxContainer = ui._card(row, "ПЛАН КОМАНДЫ" if ru else "TEAM PLAN", "", 0)
	(lineup.get_parent().get_parent() as Control).custom_minimum_size.x = 340
	var mood: Label = ui._label(("Напряжение %.1f  ·  Настрой %+.2f" if ru else "Friction %.1f  ·  Commitment %+.2f") % [float(ui.role_preview["friction"]), float(ui.role_preview.get("commitment", 0.0))], 13, MUTED, false)
	mood.tooltip_text = ui._t("Friction: %.1f · disputes reduce team coordination.") % float(ui.role_preview["friction"])
	mood.mouse_filter = Control.MOUSE_FILTER_PASS
	lineup.add_child(mood)
	for dispute in ui.role_preview.get("disputes",[]):
		var wanted: String = ui._t(str(dispute["role"]))
		var names := PackedStringArray()
		var winner := ""
		var best := -INF
		var second := -INF
		for claimant in dispute["claimants"]:
			for candidate in ui.pending_lobby["ours"]:
				if candidate["id"]==claimant:
					var nick := "Ты" if claimant=="you" else str(candidate.name)
					var mastery := float(candidate.role_skills[dispute.role])
					names.append("%s %.1f" % [nick,mastery])
					if claimant==dispute.winner:
						winner=nick
						best=mastery
					else:
						second=maxf(second,mastery)
					break
		var reason := "Роль определил общий план команды."
		if best>=second+Roles.Allocation.MASTERY_GAP:
			reason="Решило преимущество в навыке от %d очков." % Roles.Allocation.MASTERY_GAP
		var warning: Label = ui._label("%s · %s\n%s · %s" % [wanted,winner,"  /  ".join(names),reason],12,Color("#f0bf72"),true)
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lineup.add_child(warning)
	for p in ui.pending_lobby["ours"]:
		var id: String = p["id"]
		var role: String = ui.role_preview["roles"][id]
		var member := HBoxContainer.new()
		member.name = "RoleMember_" + id
		member.add_theme_constant_override("separation", 8)
		lineup.add_child(member)
		member.add_child(VisualAssets.view(VisualAssets.account_avatar(ui.career,id), Vector2(34, 34)))
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		member.add_child(info)
		var nick: Button = ui._nickname_button(id,str(p["name"]) + (" · " + ("ТЫ" if ru else "YOU") if id == "you" else ""),14,ACCENT if id=="you" else TEXT)
		info.add_child(nick)
		var actual_request := str(ui.role_preview.get("role_requests",{}).get(id,p["preferred_role"]))
		var preference: String = ui._t(actual_request)
		var role_name: String = ui._t(role)
		var assignment: Label = ui._label("%s  ·  CT %s  ·  %.1f" % [role_name if actual_request == role else preference + " → " + role_name, ui._t(str(ui.role_preview["ct"][id])), Roles.skill(p, role)], 12, MUTED, false)
		assignment.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		assignment.tooltip_text = (("Уважение %.0f" if ru else "Respect %.0f") % float(p.get("respect", 0.0)))+" · "+CTPositions.hint(map_name,str(ui.role_preview["ct"][id]),ru)
		assignment.mouse_filter = Control.MOUSE_FILTER_PASS
		info.add_child(assignment)
		var reaction: Dictionary = ui.role_preview.get("reactions", {}).get(id, {})
		if not reaction.is_empty() and not FaceitRules.is_muted(ui.career, id):
			var state := str(reaction["state"])
			var color := Color("#78d7a2") if state in ["LEADS", "SUPPORTS", "ACCEPTS"] else (Color("#f0bf72") if state in ["NEGOTIATES", "RELUCTANT"] else Color("#f18181"))
			var reaction_label: Label = ui._label(ui._t(state), 12, color, true)
			reaction_label.tooltip_text = ui._t("%s · commitment %+.2f") % [ui._t(state), float(reaction["commitment"])]
			reaction_label.mouse_filter = Control.MOUSE_FILTER_PASS
			member.add_child(reaction_label)
	var confirm: Button = ui._button("LOCK ROLES & START WARMUP", Callable(ui, "_confirm_roles"), true)
	confirm.name = "ConfirmMatchRoles"
	ui.fixed_page_bar.add_child(confirm)
	var chat: VBoxContainer = ui._card(parent, "ОБЩЕНИЕ КОМАНДЫ" if ru else "TEAM CHAT", "", 0)
	var exchange: Dictionary=ui.role_preview.get("swap_dialogue",{})
	for i in ui.role_preview["chat"].size():
		var line: String=ui.role_preview.chat[i]
		var direct: bool=i==exchange.get("index",-1)
		var visible := Swap.can_contact(ui.career,exchange.id) if direct else FaceitRules.visible_chat(ui.career,ui.pending_lobby["ours"],line)
		if visible:
			var content := InterfaceUI.event_text(str(line), ui.ui_language)
			if line=="YOU: %s / CT %s" % [ui.role_preview.roles.you,ui.role_preview.ct.you]:
				content="Ты · %s / CT %s" % [ui._t(ui.role_preview.roles.you),ui._t(ui.role_preview.ct.you)]
			var message: Label = ui._label(content, 13, MUTED, false)
			message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			chat.add_child(message)
	if answer.is_empty():
		Swap.open.call_deferred(ui,parent)
