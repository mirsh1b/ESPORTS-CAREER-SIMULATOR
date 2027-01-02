extends "res://scripts/cybershoke_ui/kit.gd"

static func _build_records(ui,root: Control) -> void:
	# The outer ScrollContainer supplies the viewport height. Let only the
	# records card and its native Tree consume the remaining space.
	var box := studio_panel(root)
	var frame := box.get_parent() as PanelContainer
	frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	box.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var heading := row(box,10)
	Studio.title(heading,"Рекорды DM","Лучшие 15 минут при 6+ игроках. Арена и классика считаются отдельно. При равных убийствах выше тот, кто реже погибал.")
	var navigation := stack(heading,4)
	navigation.size_flags_horizontal=Control.SIZE_FILL
	navigation.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var summary := server_strong("",17,GREEN)
	summary.name="DMRecordsSummary"
	summary.custom_minimum_size=Vector2(312,24)
	summary.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	navigation.add_child(summary)
	var filters := row(box,5)
	var saved: Array = ui.get_meta("dm_record_filters",[0,0,0,0,0])
	if saved.size()<4: saved=[0,0,0,0,0]
	var archived := int(saved[2])==4 # Old period selector stored the v1 archive at 4.
	var pace := _record_picker(filters,["Арена","Классика","Архив до ребаланса"],"DMRecordFormat",int(saved[4]) if saved.size()>4 else (2 if archived else 0))
	pace.tooltip_text=DM_PACE_HINT
	var record_maps := RecordView.record_maps(ui.career.get("cybershoke",{}))
	var map_values := ["Все карты"]+record_maps
	if record_maps.has("ANCIENT"): map_values[record_maps.find("ANCIENT")+1]="ANCIENT · история"
	var chosen_map := int(saved[0]) if int(saved[0])<map_values.size() else 0
	var map_picker := _record_picker(filters,map_values,"DMRecordMap",chosen_map)
	var weapon_picker := _record_picker(filters,["Всё оружие"]+Array(DM.WEAPONS),"DMRecordWeapon",int(saved[1]))
	var period_picker := _record_picker(filters,["Всё время","Сегодня","7 дней","30 дней"],"DMRecordPeriod",0 if archived else int(saved[2]))
	var levels := ["Все уровни"]
	for i in range(1,11):
		levels.append("Уровень %d"%i)
	var level_picker := _record_picker(filters,levels,"DMRecordLevel",int(saved[3]))
	level_picker.tooltip_text="Фильтр по официальным уровням FACEIT 1–10. Уровни 11–20 — расширенные игровые ранги внутри уровня 10."
	var focus := studio_layout(ui,box)
	focus.name="DMRecordsFocus"
	_record_highlight(ui,focus,"Leader","Лучший результат",Studio.GOLD)
	_record_highlight(ui,focus,"Own","Твой рекорд",GREEN)
	var tree := _table(box,["Игрок","FACEIT / ELO","Карта","Оружие","K","D","K/D","HS%","Дата"],"DMRecords",180)
	tree.set_meta("dm_record_maps",record_maps)
	var jump := func(page: int):
		_render_records(ui,tree,summary,ui.get_meta("dm_record_filters",[0,0,0,0,0]),page)
	RecordView.build_pager(navigation,jump)
	tree.size_flags_vertical=Control.SIZE_EXPAND_FILL
	studio_tree(tree)
	tree.select_mode=Tree.SELECT_ROW
	ProfileHover.attach_tree(tree,0,GREEN,false)
	tree.set_column_expand_ratio(0,3)
	for col in range(1,tree.columns): tree.set_column_expand_ratio(col,1)
	# Reserve space for the badge and four-digit ELO without shifting the
	# column indices used by profile clicks, comparison and saved filters.
	tree.set_column_custom_minimum_width(1,108)
	tree.set_column_expand_ratio(1,1)
	# Keep the records viewport stable even if the current filter has no rows.
	var empty_result := Studio.banner(tree,"DMRecordsEmpty",null,"DM    /    15 МИНУТ","Рекордов по этим условиям нет","Нужно 15 минут подряд при 6+ игроках. Прежние результаты доступны в «Классике» и архиве.")
	empty_result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	empty_result.visible=false
	var help := label("Ник открывает профиль. Выбери результат, чтобы сравнить его со своим лучшим за 30 дней.\n"+DM_LEGEND_RULES,14,MUTED,true)
	help.name="DMRecordsHelp"
	box.add_child(help)
	var comparison := label("",15,WHITE,true)
	comparison.name = "DMComparison"
	comparison.custom_minimum_size.y = 0
	comparison.hide()
	box.add_child(comparison)
	var update := func(index: int):
		period_picker.disabled=pace.selected==2
		if period_picker.disabled: period_picker.select(0)
		period_picker.tooltip_text="Архив хранит только лучшие результаты за всё время." if period_picker.disabled else ""
		var indices := [map_picker.selected,weapon_picker.selected,period_picker.selected,level_picker.selected,pace.selected]
		ui.set_meta("dm_record_filters",indices)
		_render_records(ui,tree,summary,indices,RecordView.REFRESH if index<0 else 0)
	for picker in [map_picker,weapon_picker,period_picker,level_picker,pace]:
		picker.item_selected.connect(update)
	var clear := func():
		for picker in [map_picker,weapon_picker,period_picker,level_picker,pace]:
			picker.select(0)
		update.call(0)
	var clear_button := studio_button(filters,"Сбросить",clear,"DMRecordClear")
	clear_button.custom_minimum_size=Vector2(122,40)
	clear_button.size_flags_horizontal=Control.SIZE_FILL
	Studio.banner_action(empty_result,"DMRecordReset","Сбросить фильтры",clear)
	Studio.banner_action(empty_result,"DMRecordServers","Выбрать сервер   ›",Callable(ui,"_dm_tab").bind("SERVERS"),ui.activity_busy or ui.match_busy)
	update.call(-1)

# The top player and your best window use exactly the same filtered rows as
# the table. Both stay visible even when the table changes pages.
static func _record_highlight(ui,parent: Control,key: String,heading: String,tint: Color) -> void:
	var slab := Studio.tile(parent,ALT.lerp(tint,0.04),11,EDGE)
	var group := row(slab,13)
	group.name="DMRecord"+key
	var avatar := studio_portrait(group,ui.career,"you",58)
	avatar.name="Portrait"
	avatar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var identity := stack(group,1)
	Studio.copy(identity,heading,15,tint,true)
	var name := server_strong("",22,WHITE)
	name.name="Nickname"
	identity.add_child(name)
	var block := stack(group,1)
	var score := server_strong("",20,tint)
	score.name="Score"
	block.add_child(score)
	var caption := label("",15,MUTED)
	caption.name="Caption"
	block.add_child(caption)
	var open := studio_button(group,"Профиль  ›",func():
		var id := str(group.get_meta("record_id",""))
		if not id.is_empty(): ui.call_deferred("_dm_open_platform_profile",id)
	,"Open")
	open.custom_minimum_size.x=125
	open.size_flags_horizontal=Control.SIZE_FILL
	open.size_flags_vertical=Control.SIZE_SHRINK_CENTER

static func _fill_highlight(ui,group: HBoxContainer,record: Dictionary,rank: int,listing: StandingView) -> void:
	var missing := record.is_empty()
	var id := str(record.get("id",""))
	var can_open := listing.names.has(id)
	group.set_meta("record_id",id if can_open else "")
	var portrait := group.get_node("Portrait") as TextureRect
	portrait.texture=listing.portrait(ui.career,id)
	var nickname := group.find_child("Nickname",true,false) as Label
	nickname.text="Нет результата" if missing else "#%d   %s"%[rank,listing.caption(id)]
	nickname.tooltip_text=nickname.text
	var score := group.find_child("Score",true,false) as Label
	score.text="—" if missing or not record.has_all(["k","d"]) else "%d K    /    %d D"%[int(record["k"]),int(record["d"])]
	var caption := group.find_child("Caption",true,false) as Label
	caption.text="По выбранным условиям" if missing else "%s   ·   %s"%[record.get("map","—"),record.get("weapon","—")]
	caption.tooltip_text=caption.text
	var open := group.get_node("Open") as Button
	open.disabled=not can_open
	open.tooltip_text="Открыть профиль DM" if can_open else ("Нет результата с этими фильтрами." if missing else "Профиль недоступен.")

static func refresh_records(ui) -> bool:
	var tree := ui.page_container.find_child("DMRecords",true,false) as Tree
	var summary := ui.page_container.find_child("DMRecordsSummary",true,false) as Label
	if not is_instance_valid(tree) or not is_instance_valid(summary): return false
	var indices: Array=ui.get_meta("dm_record_filters",[0,0,0,0,0])
	_render_records(ui,tree,summary,indices)
	return true

static func _render_records(ui,tree: Tree,summary: Label,indices: Array,request: int = RecordView.REFRESH) -> void:
	var record_maps: Array = tree.get_meta("dm_record_maps",DM.MAPS)
	var map_filter := str(record_maps[int(indices[0])-1]) if int(indices[0])>0 and int(indices[0])<=record_maps.size() else ""
	var weapon_filter := str(DM.WEAPONS[int(indices[1])-1]) if int(indices[1])>0 and int(indices[1])<=DM.WEAPONS.size() else ""
	var pace := int(indices[4]) if indices.size()>4 else (2 if int(indices[2])==4 else 0)
	var days := -1 if pace==2 else int([0,1,7,30][clampi(int(indices[2]),0,3)])
	var best := DM.records(ui.career,map_filter,weapon_filter,days,int(indices[3]),pace==0)
	var refreshing := request==RecordView.REFRESH
	var selected_id := ""
	var previous_selection := tree.get_selected()
	if refreshing and previous_selection!=null and previous_selection.get_metadata(0) is Dictionary:
		selected_id=str(previous_selection.get_metadata(0).get("id",""))
	var rank := 0
	var selected_index := -1
	for i in range(best.size()):
		var identity := str(best[i].get("id",""))
		if identity=="you": rank=i+1
		if not selected_id.is_empty() and identity==selected_id: selected_index=i
		if rank>0 and (selected_id.is_empty() or selected_index>=0): break
	var page := int(ui.get_meta("dm_record_page",0)) if request<0 else request
	if request==RecordView.MINE and rank>0: page=RecordView.page_of(rank-1)
	elif refreshing and selected_index>=0: page=RecordView.page_of(selected_index)
	page=clampi(page,0,RecordView.page_of(best.size()-1))
	var offset := page*RecordView.PAGE_SIZE
	var end := mini(offset+RecordView.PAGE_SIZE,best.size())
	var comparison := tree.get_parent().get_node_or_null("DMComparison") as Label
	# Changes outside this page need no rebuild unless they affect the two
	# highlighted records, their ranks, or the number of available pages.
	var displayed := best.slice(offset,end)
	if offset>0 and not best.is_empty(): displayed.append(best[0])
	if rank>0 and (rank<=offset or rank>end): displayed.append(best[rank-1])
	var listing := StandingView.new()
	listing.snapshot(ui.career,displayed)
	var revision := hash([indices,page,best.size(),rank,displayed,listing.names,Compare.viewer(ui.career)])
	if refreshing and tree.has_meta("dm_records_revision") and int(tree.get_meta("dm_records_revision"))==revision:
		# A personal 30-day result can expire without changing an all-time PB.
		if not selected_id.is_empty(): RecordView.sync_selection(ui.career,tree,comparison)
		return
	ui.set_meta("dm_record_page",page)
	tree.set_meta("dm_record_pace",pace)
	tree.set_meta("dm_records_revision",revision)
	RecordView.update_pager(summary.get_parent(),best.size(),page,rank)
	var filtered := indices!=[0,0,0,0,0]
	var clear := tree.get_parent().find_child("DMRecordClear",true,false) as Button
	clear.disabled=not filtered
	SharedSkin.set_button_hint(clear,"Фильтры не заданы.")
	if is_instance_valid(comparison):
		comparison.text=""
		comparison.hide()
	var scroll: VScrollBar
	for child in tree.get_children(true):
		if child is VScrollBar: scroll=child; break
	var old_scroll := scroll.value if refreshing and is_instance_valid(scroll) else 0.0
	tree.clear()
	var head := tree.create_item()
	var focus := tree.get_parent().get_node("DMRecordsFocus") as BoxContainer
	focus.visible=not best.is_empty()
	if not best.is_empty():
		_fill_highlight(ui,focus.find_child("DMRecordLeader",true,false),best[0],1,listing)
		_fill_highlight(ui,focus.find_child("DMRecordOwn",true,false),best[rank-1] if rank>0 else {},rank,listing)
	for i in range(offset,end):
		var p: Dictionary = best[i]
		var item := tree.create_item(head)
		var own: bool = p.get("id","")=="you"
		var kills := int(p.get("k",-1))
		var deaths := int(p.get("d",-1))
		var nickname := listing.caption(str(p.get("id","")))
		var data := ["%02d  %s"%[i+1,nickname+(" · DM LEGEND" if bool(p.get("legend",false)) else "")],str(int(p.get("elo",0))),str(p.get("map","")),str(p.get("weapon","")),str(kills) if kills>=0 else "—",str(deaths) if deaths>=0 else "—",DMScores.ratio(kills,deaths),_live_hs(p),Calendar.date_text(int(p["day"])) if int(p.get("day",0))>0 else "—"]
		for j in range(data.size()):
			_cell(item,j,str(data[j]),ICE if own else WHITE)
	var empty_result := tree.get_node_or_null("DMRecordsEmpty") as Control
	if is_instance_valid(empty_result):
		empty_result.visible=best.is_empty()
		tree.column_titles_visible=not best.is_empty()
		tree.focus_mode=Control.FOCUS_NONE if best.is_empty() else Control.FOCUS_ALL
		if best.is_empty():
			(empty_result.get_node("Background") as TextureRect).texture=ArtLoader.map_texture(ui,map_filter if not map_filter.is_empty() else str(DM.MAPS[1]))
			empty_result.find_child("DMRecordReset",true,false).visible=filtered
			empty_result.find_child("DMRecordServers",true,false).visible=not filtered
		tree.get_parent().get_node("DMRecordsHelp").visible=not best.is_empty()
	summary.visible=not best.is_empty() or days==-1
	summary.text="Нет результатов для выбранных фильтров." if best.is_empty() else "Места %d–%d из %d"%[offset+1,end,best.size()]
	box_record_note(ui,summary)
	if days==-1:
		summary.text += " · Архив старых правил"
	# Select a public record to compare it with your own matching best.
	for item in head.get_children():
		var rank_index := offset+item.get_index()
		var record: Dictionary = best[rank_index]
		var record_id := str(record.get("id",""))
		var public_row := listing.names.has(record_id)
		for col in range(tree.columns): item.set_selectable(col,public_row)
		if public_row: item.set_icon(0,listing.portrait(ui.career,record_id))
		item.set_icon_max_width(0,24)
		# Display the historical ELO of this record, not the current account ELO.
		var recorded_elo:=int(record.get("elo",0)) if public_row else 0
		if recorded_elo>0:
			item.set_icon(1,LevelBadge.texture(recorded_elo))
			item.set_icon_max_width(1,28)
			item.set_custom_color(1,Color("#dce8f8") if str(record.get("id",""))!="you" else ICE)
			var hint:=LevelBadge.description(recorded_elo,true)
			hint+="\n"+"ELO на момент рекорда"
			item.set_tooltip_text(1,hint)
		else:
			item.set_text(1,"—")
			item.set_custom_color(1,MUTED)
			item.set_tooltip_text(1,"ELO не сохранён" if public_row else StandingView.HIDDEN)
		if rank_index<3 or str(record.get("id",""))=="you":
			var own := str(record.get("id",""))=="you"
			var podium: Color=GREEN if own else [Studio.GOLD,Color("#cddbe6"),Color("#f9a882")][rank_index]
			for col in range(tree.columns): item.set_custom_bg_color(col,BG.lerp(podium,0.11))
			item.set_custom_color(0,podium)
		item.set_custom_color(4,GREEN)
		item.set_custom_color(5,MUTED)
		item.set_metadata(0,record if public_row else {})
		if int(record.get("day",0))>0: item.set_tooltip_text(8,"Игровой день %d"%int(record["day"]))
		item.set_tooltip_text(0,"Профиль DM: "+listing.caption(record_id) if public_row else "Профиль недоступен.")
		if rank_index==selected_index and public_row: item.select(0)
	if request==RecordView.MINE and rank>0:
		tree.scroll_to_item(head.get_child(rank-1-offset),true)
	elif is_instance_valid(scroll):
		scroll.set_deferred("value",old_scroll)
	if not tree.has_meta("dm_compare_connected"):
		tree.set_meta("dm_compare_connected",true)
		# Selection compares the exact displayed PB. Opening a profile keeps
		# the current filter and page for the return to Records.
		var open_record := func(entry: TreeItem):
			if entry==null or not entry.is_selectable(0): return
			var data: Variant=entry.get_metadata(0)
			if not data is Dictionary or not data.get("id") is String: return
			var id := str(data["id"])
			if id.is_empty(): return
			var source_career: Dictionary=ui.career
			var viewer := Compare.viewer(source_career)
			var open_visible := func():
				if not is_instance_valid(tree) or not tree.is_visible_in_tree() or not is_instance_valid(ui): return
				if ui.active_page!="CYBERSHOKE" or ui.dm_tab!="RECORDS": return
				if not is_same(source_career,ui.career) or Compare.viewer(ui.career)!=viewer: return
				ui._dm_open_platform_profile(id)
			open_visible.call_deferred()
		tree.item_mouse_selected.connect(func(position: Vector2,mouse_button: int):
			if mouse_button!=MOUSE_BUTTON_LEFT or tree.get_column_at_position(position)!=0: return
			open_record.call(tree.get_item_at_position(position)))
		tree.item_activated.connect(func(): open_record.call(tree.get_selected()))
		tree.item_selected.connect(func():
			RecordView.sync_selection(ui.career,tree,comparison))
	if selected_index>=0: RecordView.sync_selection(ui.career,tree,comparison)

static func box_record_note(ui,summary: Label) -> void:
	summary.tooltip_text = DM_PACE_HINT

static func _build_subscriptions(ui,root: Control) -> void:
	var c: Dictionary=ui.career
	var current := DM.tier(c)
	var is_verified := DM.player_pro(c)
	var busy: bool=ui.activity_busy or ui.match_busy or ui.planner_running or not DM.state(c)["session"].is_empty()
	var funds_cents := DM.wallet_cents(c)
	var banner := Studio.tile(root)
	var top := row(banner,8)
	Studio.title(top,"Подписки","Тариф действует 30 игровых дней без автопродления. Подписка не увеличивает навыки.")
	Studio.copy(top,"Игровой баланс",16,MUTED)
	Studio.copy(top,"$%.2f"%(float(funds_cents)/100.0),26,GREEN,true)
	var plans := studio_layout(ui,root)
	for plan in DM.TIERS:
		var selected: bool=current==plan
		var tint := membership_color(plan)
		var card := studio_panel(plans,PANEL.lerp(tint,0.06),tint if selected else EDGE,18)
		var row_top := row(card,10)
		var brief := stack(row_top,5)
		var badge := membership_badge(brief,plan)
		badge.size_flags_horizontal=Control.SIZE_FILL
		badge.custom_minimum_size.x=238
		Studio.copy(brief,"$0" if plan=="FREE" else DM.price_label(plan),35,WHITE,true)
		Studio.copy(brief,"Бессрочно" if plan=="FREE" else "За 30 игровых дней",15,MUTED)
		_studio_seal(row_top,tint,124)
		studio_rule(card)
		var features := ["Обычные места и очередь","Базовая статистика"] if plan=="FREE" else ["Доступ к двум резервным местам","Расширенная статистика оружия"]
		if plan=="ELITE": features.append_array(["Шанс получить скин за DM","Уведомления о появлении игроков Tier 1–3"])
		for feature in features:
			var item := row(card,8)
			Studio.copy(item,"✓",17,tint,true)
			Studio.copy(item,str(feature),16,WHITE,false,true)
		var spacer := Control.new()
		spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
		spacer.custom_minimum_size.y=8
		card.add_child(spacer)
		if selected:
			var remaining := ceili(float(int(DM.state(c)["expires"])-DM.stamp(c))/1440.0)
			Studio.copy(card,("Базовый тариф" if is_verified else "Твой тариф")+("   ·   Осталось %d дн."%remaining if plan!="FREE" else ""),16,GREEN,true,true)
		if plan=="FREE":
			if not selected: Studio.copy(card,"Доступен после окончания подписки",15,MUTED,false,true)
		else:
			var cost := DM.purchase_cost(c,plan)
			var upgrading: bool=current=="PREMIUM" and plan=="ELITE"
			var title := "Продлить" if selected else ("Повысить" if upgrading else "Купить")
			if cost>=0: title+="   ·   $%.2f"%(float(cost)/100.0)
			var unavailable := "Сначала заверши текущее действие." if busy else ("Этот тариф ниже текущего." if cost<0 else ("Недостаточно средств." if funds_cents<cost else ""))
			if not unavailable.is_empty():
				Studio.copy(card,unavailable,15,Studio.GOLD,false,true)
			elif upgrading:
				Studio.copy(card,"Доплата за остаток срока. Дата окончания не меняется.",15,MUTED,false,true)
			var buy := studio_button(card,title,Callable(ui,"_dm_buy").bind(plan),"DMPlan_"+plan,selected or (current=="FREE" and plan=="PREMIUM"))
			buy.add_theme_font_size_override("font_size",17)
			buy.custom_minimum_size.y=46
			buy.disabled=not unavailable.is_empty()
			SharedSkin.set_button_hint(buy,unavailable)
	var lower := studio_layout(ui,root)
	var verified := studio_panel(lower,Color("#132d2c"),Color("#23574e"),17)
	var pro_title := row(verified,14)
	var pro := membership_badge(pro_title,"PRO")
	pro.custom_minimum_size.x=211
	Studio.copy(pro_title,"Подтверждён" if is_verified else "По контракту Tier 1",17,GREEN if is_verified else MUTED,true,true)
	Studio.copy(verified,"Бесплатный доступ к двум резервным местам при действующем контракте Tier 1. При уходе из клуба оплаченная подписка сохраняется до конца срока.",16,WHITE,false,true)
	Studio.copy(verified,"Очередь общая. На арене ELITE засчитывает минуты тренировки при 3+ игроках, даже без личных контактов. Ожидание не считается. Дроп не гарантирован.",15,MUTED,false,true)
	var community := studio_panel(lower,PANEL,EDGE,16)
	Studio.copy(community,"Подписки игроков",19,WHITE,true)
	var counts := {"FREE":0,"PREMIUM":0,"ELITE":0}
	var career_counts := {"T1 PRO":0,"T2 PRO":0,"T3 PRO":0,"ACADEMY":0}
	var now := DM.stamp(c)
	for npc in c.get("faceit_players",[]):
		if not npc is Dictionary or npc.has("retired_day"): continue
		var subscription:=DM.subscription_status(c,npc,now)
		counts[subscription]=int(counts.get(subscription,0))+1
		var career_label:=DM.career_status(c,npc,now)
		if career_counts.has(career_label):
			career_counts[career_label]=int(career_counts[career_label])+1
	var total := 0
	for value in counts.values(): total+=int(value)
	var segments := row(community,2)
	var distribution := row(community,6)
	for kind in ["FREE","PREMIUM","ELITE"]:
		var cell := stack(distribution,2)
		cell.add_child(label(kind,12,membership_color(kind)))
		cell.add_child(label(str(counts[kind]),23,WHITE))
		if int(counts[kind])>0:
			var block := ColorRect.new()
			block.color=membership_color(kind)
			block.custom_minimum_size.y=7
			block.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			block.size_flags_stretch_ratio=float(counts[kind])/maxf(1.0,float(total))
			segments.add_child(block)
	community.add_child(label("%d NPC · подписки за собственные деньги"%total,12,MUTED,true))
	var pro_total:=0
	for value in career_counts.values(): pro_total+=int(value)
	var pro_summary := row(community,16)
	Studio.copy(pro_summary,"Профи и академии: %d"%pro_total,15,MUTED,true,true)
	for kind in ["T1 PRO","T2 PRO","T3 PRO","ACADEMY"]:
		Studio.copy(pro_summary,"%s  %d"%[kind,int(career_counts[kind])],15,career_status_color(kind),true)
	if current=="ELITE":
		var alerts := CheckButton.new()
		alerts.name="DMProAlerts"
		alerts.text="Уведомления о профи онлайн"
		alerts.disabled=ui.activity_busy or ui.match_busy
		alerts.button_pressed=bool(DM.state(c).get("pro_alerts",true))
		alerts.toggled.connect(Callable(ui,"_dm_alerts"))
		verified.add_child(alerts)
	var coach := studio_panel(root,Color("#1b353b"),EDGE,9)
	var coach_row := row(coach,10)
	var coach_copy := stack(coach_row,2)
	studio_kicker(coach_copy,"CYBERSHOKE COACH")
	coach_copy.add_child(label("Отдельная лицензия тренера на 30 дней. Три тарифа от $%d."%CareerDM.price(1),15,WHITE))
	var link := studio_button(coach_row,"Открыть COACH  ›",Callable(ui,"_dm_tab").bind("COACH"),"DMCoachLink")
	link.size_flags_horizontal=Control.SIZE_FILL
	link.custom_minimum_size.x=214
	var credit := int(DM.state(c)["credit_cents"])
	if credit>0: root.add_child(label("Включая сдачу CYBERSHOKE: $"+"%.2f"%(float(credit)/100.0),12,MUTED,true))
	if not str(ui.dm_notice).is_empty(): root.add_child(label(str(ui.dm_notice),14,GREEN,true))
