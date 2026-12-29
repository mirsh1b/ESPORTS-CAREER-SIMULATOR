extends RefCounted

const S = preload("res://scripts/faceit_ui/report_style.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Roles = preload("res://scripts/role_system.gd")
const World = preload("res://scripts/faceit_world.gd")
const Levels = preload("res://scripts/faceit_level_badge.gd")
const DIALOG_SIZE := Vector2i(760,658)
const ROLE_NAMES := {"AWP":"AWP","RIFLER":"Рифлер","IGL":"Капитан","SUPPORT":"Поддержка","ENTRY":"Энтри"}
const REQUESTS := {"AWP":"Уступишь мне AWP?","RIFLER":"Дашь сыграть рифлером?","IGL":"Можно я буду коллить?","SUPPORT":"Возьму поддержку?","ENTRY":"Можно я пойду первым?"}

# A request is only actionable when the real allocator agrees to this exact
# exchange. Never infer intent from a translated chat string.
static func offer(ui: Control) -> Dictionary:
	if not ui.role_selecting or not ui.match_busy or ui.negotiation_context.has("swap_answer"):
		return {}
	var team: Array = ui.pending_lobby.get("ours",[])
	var plan: Dictionary = ui.role_preview
	if team.size()!=5 or plan.get("roles",{}).get("you")!=ui.requested_role:
		return {}
	var mine: Dictionary = {}
	var other: Dictionary = {}
	for p in team:
		if p.id=="you": mine=p
		elif plan.reactions.get(p.id,{}).get("asks_swap",false): other=p
	if mine.is_empty() or other.is_empty() or not Rules.visible_chat(ui.career,[other],str(other.name)+":"):
		return {}
	var current: String = plan.roles.you
	var next: String = plan.roles[other.id]
	var expected: Dictionary = plan.roles.duplicate()
	expected.you=next
	expected[other.id]=current
	var preview := Roles.assign(team.duplicate(true),next,ui.insist_role,ui.requested_ct,ui.pending_lobby.map,ui.negotiation_context)
	if preview.roles!=expected: return {}
	return {"id":other.id,"nick":other.name,"current":current,"next":next,"roles":expected,
		"elo":int(other.get("elo",0)),
		"my_from":mine.role_skills[current],"my_to":mine.role_skills[next],
		"their_from":other.role_skills[next],"their_to":other.role_skills[current],
		"matches":int(other.get("role_matches",{}).get(current,0)),
		"ct_from":plan.ct.you,"ct_to":preview.ct.you}

static func _reason(data: Dictionary) -> String:
	var reason := "На этой роли я чувствую себя увереннее."
	if data.matches>=30:
		var count := int(data.matches)
		var unit := "матчей"
		if count%100<11 or count%100>14:
			if count%10==1: unit="матч"
			elif count%10 in [2,3,4]: unit="матча"
		reason="Я уже сыграл %d %s на этой роли." % [count,unit]
	if data.my_to>=data.their_from+Roles.Allocation.MASTERY_GAP:
		return reason+" "+str({"AWP":"Ты лучше меня стреляешь с AWP.","RIFLER":"А с винтовкой ты играешь лучше меня.","IGL":"У тебя лучше получается вести команду.","SUPPORT":"Ты лучше меня справляешься с поддержкой.","ENTRY":"У тебя лучше получается открывать раунд."}[data.next])
	return reason+" Давай поменяемся на эту карту?"

static func _row(parent: Control, nick: String, current: String, next: String, before: float, after: float) -> void:
	var row := S.box(parent,true,12,42)
	var name_label := S.D.label(nick,18,S.WHITE,true)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	for side in [0,1]:
		if side==1: S.glyph(row,"next",S.MUTED,18)
		var cell := S.box(row,true,6)
		cell.custom_minimum_size.x=168
		S.label(cell,ROLE_NAMES[current if side==0 else next],17,S.MUTED if side==0 else S.WHITE,true)
		S.spacer(cell)
		S.label(cell,"%.1f" % (before if side==0 else after),18,S.MUTED if side==0 else S.WHITE,true)

static func _metric(row: Control, caption: String, value: String, hint: String) -> void:
	var cell := S.box(row,false,3)
	cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cell.mouse_filter=Control.MOUSE_FILTER_PASS
	cell.tooltip_text=hint
	S.label(cell,caption,14,S.MUTED,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var number := S.label(cell,value,22,S.WHITE,true)
	number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	number.name="Value"

static func _recent(body: Control, profile: Dictionary, stats: Dictionary) -> void:
	var count := int(stats.count)
	var panel := S.box(S.panel(body,Color("14161b"),10,16,14,S.EDGE),false,12)
	var header := S.box(panel,true,6)
	var title := "ПОСЛЕДНИЕ 20 МАТЧЕЙ" if count==20 else "УЧТЕНО МАТЧЕЙ  ·  %d ИЗ 20" % count
	if count==0: title="Нет статистики за последние 20 матчей"
	S.label(header,title,15,S.MUTED,true).name="RoleSwapSample"
	if count==0: return
	var history: Array=profile.history
	var last := history.slice(maxi(0,history.size()-5))
	if count==stats.sample_size and last.all(func(entry): return entry is Dictionary and entry.get("won") is bool):
		S.spacer(header)
		S.label(header,"Форма",15,S.MUTED)
		var form := S.box(header,true,4)
		form.name="RoleSwapForm"
		for i in last.size():
			var won: bool=last[i].won
			var chip := S.panel(form,Color("17352f") if won else Color("402429"),5,6,3)
			chip.mouse_filter=Control.MOUSE_FILTER_PASS
			chip.tooltip_text=("Последний матч · " if i==last.size()-1 else "")+("Победа" if won else "Поражение")
			S.glyph(chip,"check" if won else "close",S.GREEN if won else S.D.RED,17).mouse_filter=Control.MOUSE_FILTER_IGNORE
	var row := S.box(panel,true,6)
	row.name="RoleSwapStats"
	_metric(row,"K/D","%.2f"%stats.kd if stats.kd_available else "—","Убийства за одну смерть")
	_metric(row,"Ср. убийств","%.1f"%stats.avg_kills,"Среднее число убийств за матч")
	_metric(row,"ADR","%.1f"%stats.adr if stats.adr>=0 else "—","Средний урон за раунд")
	_metric(row,"K/R","%.2f"%stats.kr if stats.kr_available else "—","Убийства за раунд")
	_metric(row,"Рейтинг","%.2f"%stats.rating if stats.rating>=0 else "—","Средний рейтинг за матч")
	_metric(row,"Победы","%.1f%%"%stats.winrate,"Доля выигранных матчей")

static func open(ui: Control, parent: Control) -> void:
	if not is_instance_valid(parent) or not parent.is_visible_in_tree() or parent.is_queued_for_deletion(): return
	if ui.active_page!="FACEIT" or parent.has_node("RoleSwapDialog"): return
	var data := offer(ui)
	if data.is_empty(): return
	var context: Dictionary = ui.negotiation_context
	var layer := CanvasLayer.new()
	layer.name="RoleSwapShade"
	layer.layer=20
	parent.add_child(layer)
	var shade := ColorRect.new()
	shade.color=Color("050608b8")
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dialog := Window.new()
	dialog.name="RoleSwapDialog"
	dialog.visible=false
	dialog.transient=true
	dialog.exclusive=true
	dialog.borderless=true
	dialog.unresizable=true
	dialog.title="FACEIT · Обмен ролями"
	parent.add_child(dialog)
	var answer := func(accept: bool):
		if not dialog.visible: return
		dialog.hide()
		layer.queue_free()
		dialog.queue_free()
		if not is_same(context,ui.negotiation_context) or not ui.role_selecting: return
		if offer(ui)!=data:
			ui._refresh_role_preview()
			ui._show_page("FACEIT")
			return
		context.swap_answer={"accepted":accept,"id":data.id,"nick":data.nick,"roles":data.roles if accept else ui.role_preview.roles}
		ui._choose_match_role(data.next if accept else data.current)
	dialog.close_requested.connect(answer.bind(false))
	dialog.window_input.connect(func(event: InputEvent):
		if event.is_action_pressed("ui_cancel"):
			dialog.set_input_as_handled()
			answer.call(false))

	var shell := S.panel(dialog,S.PANEL,0,30,24,S.EDGE)
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body := S.box(shell,false,16)
	var bar := S.box(body,true,12)
	S.label(bar,"FACEIT",19,S.ORANGE,true)
	S.label(bar,"ОБМЕН РОЛЯМИ   /   "+str(ui.pending_lobby.map),15,S.MUTED,true)
	S.spacer(bar)
	S.action(bar,"","close",answer.bind(false)).tooltip_text="Оставить свою роль · Esc"
	var speaker := S.box(body,true,16)
	var portrait := S.Art.view(S.Art.account_avatar(ui.career,data.id),Vector2(68,68))
	portrait.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	speaker.add_child(portrait)
	var info := S.box(speaker,false,4)
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var nick := S.D.label(data.nick,20,S.ORANGE,true)
	nick.mouse_filter=Control.MOUSE_FILTER_PASS
	info.add_child(nick)
	S.label(info,REQUESTS[data.current],29,S.WHITE,true)
	# Live snapshots omit history. Resolve this public account, never the owner's main.
	var profile := World.profile(ui.career,data.id)
	var stats := World.stats(profile)
	var elo := int(data.elo) if data.elo>0 else int(profile.get("elo",0))
	if elo>0:
		var rank := S.box(speaker,true,9)
		rank.add_child(Levels.make(elo,true,46))
		var rating := S.box(rank,false,0)
		rating.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		S.label(rating,"%d ELO"%elo,21,S.WHITE,true).name="RoleSwapElo"
		if int(profile.get("matches",-1))>=int(stats.count):
			S.label(rating,"Матчей · %d"%int(profile.matches),15,S.MUTED).name="RoleSwapTotal"
	S.label(body,_reason(data),19,S.WHITE,false,true)
	_recent(body,profile,stats)
	var table := S.box(S.panel(body,S.RAISED,10,18,14,S.EDGE),false,5)
	var headers := S.box(table,true,0)
	S.label(headers,"ИГРОК",14,S.MUTED,true)
	S.spacer(headers)
	S.label(headers,"СЕЙЧАС",14,S.MUTED,true).custom_minimum_size.x=210
	S.label(headers,"ПОСЛЕ ОБМЕНА",14,S.MUTED,true).custom_minimum_size.x=168
	_row(table,"Ты",data.current,data.next,data.my_from,data.my_to)
	S.panel(table,S.EDGE).custom_minimum_size.y=1
	_row(table,data.nick,data.next,data.current,data.their_from,data.their_to)
	var hint := "Твоя позиция за CT   ·   %s   ·   без изменений" % ui._t(data.ct_from)
	if data.ct_from!=data.ct_to: hint="Твоя позиция за CT   ·   %s  →  %s" % [ui._t(data.ct_from),ui._t(data.ct_to)]
	S.label(body,hint,17,S.MUTED,false,true)
	S.spacer(body,true)
	var actions := S.box(body,true,14)
	var keep := S.action(actions,"Оставить себе","",answer.bind(false))
	keep.icon=null
	keep.name="RoleSwapKeep"
	var swap := S.action(actions,"Поменяться ролями","check",answer.bind(true),true)
	swap.name="RoleSwapAccept"
	for button in [keep,swap]:
		button.custom_minimum_size.y=56
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	dialog.popup_centered(DIALOG_SIZE-Vector2i(0,84 if stats.count==0 else 0))
	keep.grab_focus.call_deferred()
