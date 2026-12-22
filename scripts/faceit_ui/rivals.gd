extends "res://scripts/faceit_ui/kit.gd"

static func _rival_remark(ui, kind: String) -> String:
	var ru: bool = ui.ui_language=="ru"
	match kind:
		Special.REMARK: return Special.remark(str(ui.ui_language))
		"REVENGE": return "Ладно, реванш за тобой. Увидимся в следующей катке." if ru else "Alright, you got your revenge. See you next match."
		"RESPECT": return "Хорошо стрелял. В следующий раз будет сложнее." if ru else "Nice shots. Next time won't be so easy."
		"TEASE": return "Опять попались друг другу? Придётся тебе ещё потренироваться." if ru else "You again? Looks like you need more practice."
		"FAMILIAR": return "Снова знакомые лица. Увидимся ещё." if ru else "Familiar faces again. See you around."
		_: return ""

static func _rival_status_text(ui, s: Dictionary, id: String) -> String:
	var status := Memories.rivalry_status(s,id,int(ui.career["day"]))
	var ru: bool = ui.ui_language=="ru"
	var labels := {"ENCOUNTER":"Знакомый соперник" if ru else "Familiar opponent","RIVAL":"Соперник" if ru else "Rival","RESPECT":"Уважительное соперничество" if ru else "Respectful rivalry","TENSE":"Напряжённые отношения" if ru else "Tense rivalry","FRIEND":"Друг и соперник" if ru else "Friend & rival","DORMANT":"Давно не встречались" if ru else "Inactive rivalry","BLOCKED":"Заблокирован" if ru else "Blocked"}
	return str(labels.get(status,status))

static func _rival_card(ui, parent: Control, s: Dictionary, id: String, r: Dictionary) -> void:
	var ru: bool = ui.ui_language=="ru"
	var card: VBoxContainer = ui._card(parent,"ЛИЧНОЕ СОПЕРНИЧЕСТВО" if ru else "HEAD TO HEAD",_rival_status_text(ui,s,id),0)
	card.name = "RivalHistory"
	var played := int(r.get("played",0))
	var wins := clampi(int(r.get("wins",0)),0,played)
	var metrics := HFlowContainer.new()
	metrics.add_theme_constant_override("h_separation",6)
	card.add_child(metrics)
	_rival_metric(ui,metrics,"Матчи" if ru else "Matches",str(played),WHITE)
	_rival_metric(ui,metrics,"Победы" if ru else "Wins",str(wins),GREEN)
	_rival_metric(ui,metrics,"Поражения" if ru else "Losses",str(played-wins),RED)
	var tracked := int(r.get("tracked",0))
	_rival_metric(ui,metrics,"Личные K/D" if ru else "Direct K/D","%d / %d"%[int(r.get("kills",0)),int(r.get("deaths",0))] if tracked>0 else "—",Portal.ORANGE)
	card.add_child(ui._label(("Личная статистика: %d из %d карт" if ru else "Direct stats: %d of %d maps") % [tracked,played],12,MUTED,false))
	var thread := Memories.array(Memories.dictionary(s.get("dm_threads")).get(id))
	card.add_child(ui._label(("Сообщений в истории: %d" if ru else "Retained messages: %d") % thread.size(),12,MUTED,false))
	if not thread.is_empty():
		var chat: Button = ui._button("ПЕРЕПИСКА" if ru else "OPEN CHAT",Callable(ui,"_open_social_contact").bind(id),false)
		chat.disabled = not Rules.can_message(ui.career,id)
		card.add_child(chat)
	var recent:=Memories.array(r.get("recent"))
	if not recent.is_empty():
		card.add_child(ui._label(("История встреч · %d" if ru else "Encounter history · %d")%recent.size(),12,MUTED,true))
		var pager:=VirtualHistory.new()
		pager.name="RivalEncounterHistory"
		card.add_child(pager)
		pager.setup(recent.size(),6,_rival_history_page.bind(ui,s,id,recent,recent.size(),ru))

static func _rival_history_page(history_parent: VBoxContainer,first: int,last: int,ui,s: Dictionary,id: String,recent: Array,count: int,ru: bool) -> void:
	for offset in range(first,last):
		var index:=count-1-offset
		if index<0 or index>=recent.size() or not recent[index] is Dictionary: continue
		var entry: Dictionary=recent[index]
		var match_row := VBoxContainer.new()
		match_row.add_theme_constant_override("separation",1)
		history_parent.add_child(match_row)
		var line := ("День %d" if ru else "Day %d")%int(entry.get("day",0))+" · "+str(entry.get("map",""))+" · "+(("ПОБЕДА" if ru else "WIN") if bool(entry.get("won",false)) else ("ПОРАЖЕНИЕ" if ru else "LOSS"))+" · "+str(entry.get("score",""))
		if bool(entry.get("known",false)): line += " · %d/%d"%[int(entry.get("kills",0)),int(entry.get("deaths",0))]
		var label: Label = ui._label(line,12,GREEN if bool(entry.get("won",false)) else RED,false)
		match_row.add_child(label)
		if entry.has("remark") and not id in s.get("blocked",[]) and not id in s.get("muted",[]):
			var quote: Label = ui._label(_rival_remark(ui,str(entry["remark"])),12,MUTED,false)
			quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			match_row.add_child(quote)

static func _rival_metric(ui,parent: Control,title: String,value: String,tint: Color) -> void:
	var tile := PanelContainer.new()
	tile.custom_minimum_size.x = 94
	tile.add_theme_stylebox_override("panel",RuntimeUI.surface(Color("#1c2d42") if ui.faceit_workspace else Color("#1b2836"),Color("#35516e") if ui.faceit_workspace else Color("#2b3c4d"),5))
	parent.add_child(tile)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",0)
	tile.add_child(col)
	var caption: Label = ui._label(title,12,MUTED,false)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(caption)
	var number: Label = ui._label(value,19,tint,true)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(number)

static func _rival_list(ui,s: Dictionary, parent: Control = null) -> void:
	if parent==null: parent=ui.page_container
	var ru: bool = ui.ui_language=="ru"
	var card: VBoxContainer = ui._card(parent,"ЛИЧНЫЕ СОПЕРНИКИ" if ru else "PERSONAL RIVALS","",0)
	card.name = "PersonalRivals"
	var desc: Label = ui._label("После трёх очных матчей здесь появятся знакомые противники. Список не влияет на подбор игроков." if ru else "Opponents appear after three head-to-head matches. This list does not influence matchmaking.",12,MUTED,false)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(desc)
	var rows: Array = []
	for raw in Memories.dictionary(s.get("rivals")):
		var id := str(raw)
		var r := Memories.dictionary(s["rivals"][id])
		if int(r.get("played",0))>=3: rows.append({"id":id,"record":r})
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var ar: Dictionary = a["record"]
		var br: Dictionary = b["record"]
		var ap := int(ar.get("played",0))
		var bp := int(br.get("played",0))
		if ap != bp: return ap>bp
		return str(a["id"])<str(b["id"]))
	# Count opponents, not global matches: one match can include multiple rivals.
	var leading := 0
	var trailing := 0
	for entry in rows:
		var record: Dictionary = entry["record"]
		var played := int(record.get("played",0))
		var wins := clampi(int(record.get("wins",0)),0,played)
		if wins>played-wins: leading+=1
		elif wins<played-wins: trailing+=1
	var overview := HFlowContainer.new()
	overview.add_theme_constant_override("h_separation",8)
	overview.add_theme_constant_override("v_separation",4)
	card.add_child(overview)
	_rival_metric(ui,overview,"Соперников",str(rows.size()),Portal.ORANGE)
	_rival_metric(ui,overview,"Ведёте по победам",str(leading),Color("#65db9a"))
	_rival_metric(ui,overview,"Равный счёт",str(rows.size()-leading-trailing),WHITE)
	_rival_metric(ui,overview,"Уступаете",str(trailing),Color("#ff737b"))
	var toolbar := HFlowContainer.new()
	toolbar.add_theme_constant_override("h_separation",8)
	card.add_child(toolbar)
	var find: Button = ui._button("НАЙТИ ИГРОКОВ",Callable(ui,"_show_page").bind("LADDER"),false)
	find.custom_minimum_size.y = 30
	toolbar.add_child(find)
	var back: Button = ui._button("НАЗАД В FACEIT",Callable(ui,"_faceit_open_play"),false)
	back.name = "FaceitSocialBack"
	back.disabled = ui.match_busy or ui.activity_busy
	back.custom_minimum_size.y = 30
	toolbar.add_child(back)
	if rows.is_empty():
		card.add_child(ui._label("Пока нет постоянных соперников." if ru else "No regular rivals yet.",14,MUTED,false))
		return
	var list := VBoxContainer.new()
	list.name = "RivalList"
	list.add_theme_constant_override("separation",4)
	card.add_child(list)
	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(nav)
	var prev := Button.new()
	prev.text = "‹"
	prev.custom_minimum_size = Vector2(36,28)
	prev.name = "RivalPrevious"
	nav.add_child(prev)
	var counter: Label = ui._label("",12,MUTED,true)
	counter.name = "RivalPageCounter"
	nav.add_child(counter)
	var next := Button.new()
	next.text = "›"
	next.custom_minimum_size = Vector2(36,28)
	next.name = "RivalNext"
	nav.add_child(next)
	# Only build one visible page of avatar/profile controls. No lost records.
	var page_size := 6 if ui.get_viewport_rect().size.y<820.0 else 8
	var pages := maxi(1,ceili(float(rows.size())/float(page_size)))
	var page := clampi(int(ui.get_meta("rival_list_page_"+Accounts.active_id(ui.career),0)),0,pages-1)
	var show_page := func(index: int):
		index = clampi(index,0,pages-1)
		ui.set_meta("rival_list_page_"+Accounts.active_id(ui.career),index)
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		for entry in rows.slice(index*page_size,(index+1)*page_size):
			_rival_row(ui,list,s,entry)
		RuntimeUI.stabilize_layout(list)
		prev.disabled = index==0
		next.disabled = index==pages-1
		counter.text = "%d / %d" % [index+1,pages]
		nav.set_meta("page",index)
		nav.visible = pages>1
		ui.page_scroll.queue_sort.call_deferred()
	prev.pressed.connect(func(): show_page.call(int(nav.get_meta("page",0))-1))
	next.pressed.connect(func(): show_page.call(int(nav.get_meta("page",0))+1))
	show_page.call(page)

# Keep each metric together when the workspace becomes narrower.
static func _rival_column(ui, parent: Control, title: String, width: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = width
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation",2)
	parent.add_child(col)
	col.add_child(ui._label(title,11,MUTED,true))
	return col

static func _rival_row(ui,parent: Control,s: Dictionary,entry: Dictionary) -> void:
	var id := str(entry["id"])
	var r: Dictionary = entry["record"]
	var p := World.profile(ui.career,id)
	var nickname := str(p.get("name",r.get("name",id)))
	var played := maxi(0,int(r.get("played",0)))
	var wins := clampi(int(r.get("wins",0)),0,played)
	var losses := played-wins
	var tracked := clampi(int(r.get("tracked",0)),0,played)
	var status_key := Memories.rivalry_status(s,id,int(ui.career.get("day",1)))
	var status_tint := Portal.ORANGE
	match status_key:
		"TENSE": status_tint = Color("#ff737b")
		"FRIEND", "RESPECT": status_tint = Color("#65db9a")
		"DORMANT", "BLOCKED": status_tint = MUTED
	var surface := PanelContainer.new()
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#211d1b")
	skin.border_color = status_tint.darkened(0.52)
	skin.set_border_width_all(1)
	skin.border_width_left = 3
	skin.set_corner_radius_all(8)
	skin.content_margin_left = 12
	skin.content_margin_right = 12
	skin.content_margin_top = 8
	skin.content_margin_bottom = 8
	surface.add_theme_stylebox_override("panel",skin)
	parent.add_child(surface)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",16)
	row.add_theme_constant_override("v_separation",8)
	surface.add_child(row)
	var identity := _rival_column(ui,row,"СОПЕРНИК",220)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if p.is_empty():
		var missing := HBoxContainer.new()
		identity.add_child(missing)
		missing.add_child(Art.view(Art.account_avatar(ui.career,id),Vector2(46,46)))
		var caption: Label = ui._label(nickname,15,WHITE,true)
		caption.custom_minimum_size.x = 145
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.tooltip_text = nickname
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		missing.add_child(caption)
	else:
		var button: Button = ui._profile_button(id,nickname,56,220,"RIVAL",true)
		button.name = "RivalProfile_"+id
		button.custom_minimum_size.y = 52
		button.add_theme_font_size_override("font_size",15)
		identity.add_child(button)
	var rating := _rival_column(ui,row,"FACEIT · ELO",136)
	var elo := int(p.get("elo",0))
	if elo>0:
		var rank_row := HBoxContainer.new()
		rank_row.add_theme_constant_override("separation",7)
		rating.add_child(rank_row)
		rank_row.add_child(RivalLevelBadge.make(elo,true,36.0))
		var values := VBoxContainer.new()
		values.add_theme_constant_override("separation",0)
		rank_row.add_child(values)
		var number: Label = ui._label(str(elo),20,WHITE,true)
		number.name = "RivalElo"
		values.add_child(number)
		var own_elo := int(ui.career.get("elo",0))
		if own_elo>0:
			var diff := elo-own_elo
			var delta: Label = ui._label(("%+d" % diff) if diff!=0 else "0",12,Portal.ORANGE if diff>0 else MUTED,true)
			delta.tooltip_text = "Разница ELO с вашим текущим аккаунтом"
			values.add_child(delta)
	else:
		rating.add_child(ui._label("—",20,MUTED,true))
		rating.add_child(ui._label("Нет данных",11,MUTED,false))
	var record := _rival_column(ui,row,"ОЧНЫЕ МАТЧИ · %d"%played,145)
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation",6)
	record.add_child(result)
	result.add_child(ui._label("%d В"%wins,17,Color("#65db9a"),true))
	result.add_child(ui._label("/",14,MUTED,false))
	result.add_child(ui._label("%d П"%losses,17,Color("#ff737b"),true))
	var winrate := roundi(100.0*float(wins)/float(maxi(1,played)))
	record.add_child(ui._label("%d%% побед"%winrate,12,Color("#65db9a") if wins>losses else (Color("#ff737b") if wins<losses else WHITE),true))
	var kd := _rival_column(ui,row,"ЛИЧНЫЕ K/D",112)
	var kills := maxi(0,int(r.get("kills",0)))
	var deaths := maxi(0,int(r.get("deaths",0)))
	kd.add_child(ui._label("%d / %d"%[kills,deaths] if tracked>0 else "—",17,WHITE if tracked>0 else MUTED,true))
	var coverage: Label = ui._label("%d из %d карт"%[tracked,played] if tracked>0 else "Нет статистики",11,MUTED,false)
	coverage.tooltip_text = "Убийства и смерти только против этого соперника"
	kd.add_child(coverage)
	var form := _rival_column(ui,row,"ПОСЛЕДНИЕ ВСТРЕЧИ",142)
	var recent := Memories.array(r.get("recent"))
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation",3)
	form.add_child(chips)
	for raw in recent.slice(maxi(0,recent.size()-5)):
		if not raw is Dictionary or not raw.has("won"): continue
		var won := bool(raw.get("won",false))
		var chip := PanelContainer.new()
		chip.custom_minimum_size = Vector2(23,23)
		var chip_skin := StyleBoxFlat.new()
		chip_skin.bg_color = Color("#19392b") if won else Color("#45242b")
		chip_skin.set_corner_radius_all(4)
		chip.add_theme_stylebox_override("panel",chip_skin)
		chip.tooltip_text = ("Победа" if won else "Поражение")+" · "+str(raw.get("map",""))+" · "+str(raw.get("score",""))
		chips.add_child(chip)
		var letter: Label = ui._label("В" if won else "П",12,Color("#76e6a8") if won else Color("#ff8990"),true)
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip.add_child(letter)
	if chips.get_child_count()==0: chips.add_child(ui._label("Нет истории",12,MUTED,false))
	var last_day := int(r.get("last_day",0))
	form.add_child(ui._label("Последняя: день %d"%last_day if last_day>0 else "Дата неизвестна",11,MUTED,false))
	var relation := _rival_column(ui,row,"ОТНОШЕНИЯ",190)
	relation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var status: Label = ui._label(_rival_status_text(ui,s,id),13,status_tint,true)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.tooltip_text = status.text
	relation.add_child(status)
	if not p.is_empty():
		relation.add_child(ui._label("Нажмите на ник для истории",11,MUTED,false))
