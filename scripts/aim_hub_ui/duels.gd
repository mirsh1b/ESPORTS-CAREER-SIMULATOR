extends "res://scripts/aim_hub_ui/kit.gd"

const Home = preload("res://scripts/aim_hub_ui/home.gd")

# Read-only projection of the same eligibility/arrival windows used by search.
static func _queue_stamp(c: Dictionary) -> int:
	return (int(c.get("day",1))-1)*1440+int(c.get("calendar",{}).get("minute",0))

static func _update_duel_queue(ui,host: Control) -> void:
	var stamp := _queue_stamp(ui.career)
	if int(host.get_meta("queue_tick",-1))==stamp: return
	host.set_meta("queue_tick",stamp)
	var ticket := int(host.get_meta("ticket",0))
	var blocked_until := int(host.get_meta("blocked_until",0))
	var left := maxi(0,blocked_until-stamp)
	var pending := Aim.ranked_offer(ui.career) if ticket>0 else {}
	if not ui.activity_busy and not ui.match_busy and not ui.planner_running:
		if (blocked_until>0 and left==0) or (ticket>0 and int(pending.get("ticket",0))!=ticket):
			ui.call_deferred("_refresh_aim_pairing")
			return
	var prompt := host.get_node("AimRankedPrompt") as Label
	if left>0:
		prompt.text="После отказа: ещё %d мин до рейтинговой дуэли."%left
	elif ticket>0:
		prompt.text="Время на ответ: %d мин   ·   Режим уже определён"%maxi(0,int(pending.get("until",stamp))-stamp)
	elif Aim.state(ui.career).get("ranked_draw","") in Aim.MODES:
		prompt.text="Соперник вышел из очереди. Режим сохранён."
	else:
		prompt.text="Режим определится, когда найдётся соперник."
	var bucket := floori(float(stamp)/3.0)
	if int(host.get_meta("queue_bucket",-1))==bucket: return
	var total := 0
	for person in Aim.ranked_pool(ui.career,true):
		if str(person.id)!=str(pending.get("id","")): total+=1
	var status := host.get_node("AimQueueStatus") as Label
	var minute := posmod(stamp,1440)
	status.text="●   В поиске: %d    ·    %02d:%02d"%[total,minute/60,minute%60]
	host.set_meta("queue_bucket",bucket)

static func refresh_duel_queue(ui) -> void:
	if ui.active_page!="AIM" or ui.aim_tab!="DUELS" or not is_instance_valid(ui.page_container): return
	var tabs := ui.page_container.find_child("AimDuelViewViews",true,false) as TabContainer
	if not is_instance_valid(tabs) or not tabs.is_visible_in_tree(): return
	if tabs.current_tab==0:
		var host := tabs.find_child("AimQueueLive",true,false) as Control
		if is_instance_valid(host): _update_duel_queue(ui,host)
	if not tabs.has_meta("offer_end"): return
	var stamp := _queue_stamp(ui.career)
	if stamp==int(tabs.get_meta("offer_tick",-1)): return
	tabs.set_meta("offer_tick",stamp)
	var left := int(tabs.get_meta("offer_end"))-stamp
	var clock := tabs.find_child("AimCashCountdown",true,false) as Label
	if not is_instance_valid(clock): return
	if left>=0:
		clock.text = "Осталось %d мин"%left
		return
	# Do not settle, roll another offer or change the wallet from a clock tick.
	# Dismissal follows the same handler as declining an outstanding invitation.
	tabs.remove_meta("offer_end")
	tabs.set_tab_title(2,"Денежные дуэли")
	clock.text = "Предложение истекло"
	clock.add_theme_color_override("font_color",RED)
	var accept := tabs.find_child("AimCashAccept",true,false) as Button
	accept.disabled = true
	SharedSkin.set_button_hint(accept,clock.text)
	var dismiss := tabs.find_child("AimCashDecline",true,false) as Button
	dismiss.text = "Закрыть"
	dismiss.tooltip_text = dismiss.text
	var invitation := tabs.find_child("AimCashInvitation",true,false) as Button
	if is_instance_valid(invitation): invitation.visible = false
	var help := tabs.find_child("AimCashHelp",true,false) as Label
	if is_instance_valid(help): help.text = "Закрой истёкшее предложение для нового поиска."

static func _queue_widget(ui,parent: Control,offer: Dictionary,remaining: int) -> void:
	var host := column(parent,6)
	host.name="AimQueueLive"
	host.set_meta("ticket",int(offer.get("ticket",0)))
	if remaining>0: host.set_meta("blocked_until",_queue_stamp(ui.career)+remaining)
	var status := strong_label("",15,GREEN)
	status.name="AimQueueStatus"
	status.mouse_filter=Control.MOUSE_FILTER_STOP
	status.tooltip_text="Одна очередь для всех трёх дисциплин. Обновляется каждые три игровые минуты."
	host.add_child(status)
	var prompt := label("",16,GOLD if remaining>0 else MUTED,true)
	prompt.name="AimRankedPrompt"
	host.add_child(prompt)
	_update_duel_queue(ui,host)

# Keep the entire performance line in one strip, not seven individual cards.
static func _record_line(parent: Control, title: String, records: Array, wide: bool) -> void:
	var frame := panel(parent,"",Color.TRANSPARENT,PANEL,10)
	var bar: Control = row(frame,12) if wide else column(frame)
	var heading_label := strong_label(title,24)
	heading_label.custom_minimum_size.x = 220
	heading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(heading_label)
	var stats := row(bar,12 if wide else 6)
	for item in records:
		if wide: Home._divider(stats,true)
		var pair := column(stats,0)
		pair.add_child(label(str(item[0]),15,MUTED))
		pair.add_child(strong_label(str(item[1]),22,item[2]))

static func _duel_ink(mode: String) -> Color:
	match mode:
		"PISTOL": return VIOLET
		"AWP": return SKY
		_: return ORANGE

static func _ignore_card_content(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		if child is Control: _ignore_card_content(child)

# Ranked cards describe each possible outcome. They cannot select a mode.
static func _discipline(parent: Control, index: int, stats: Dictionary, compact: bool,draw: String) -> void:
	var mode: String=Aim.MODES[index]
	var selected := draw==mode
	var ink := _duel_ink(mode)
	var games := int(stats.get("played",0))
	var wins := int(stats.get("wins",0))
	var choice := Panel.new()
	choice.name="AimMode"+mode
	choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	choice.custom_minimum_size.y=230 if compact else 348
	choice.mouse_filter=Control.MOUSE_FILTER_PASS
	choice.accessibility_name=mode+" · "+("Выпал этот режим" if selected else "Случайный подбор")
	choice.tooltip_text=mode+"  ·  "+Aim.map_pool_description(mode)+"\nПобеды: %d / %d  ·  %s"%[wins,games,winrate(wins,games)]
	var normal := surface(ALT,ORANGE if selected else LINE,0)
	normal.set_border_width_all(2)
	choice.add_theme_stylebox_override("panel",normal)
	parent.add_child(choice)
	var layers := column(choice,0)
	layers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,6)
	var art := PanelContainer.new()
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	layers.add_child(art)
	var picture := Assets.view(Assets.aim_arena_art(mode),Vector2.ZERO)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.add_child(picture)
	var shade := GradientTexture2D.new()
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color(BG,0),Color(BG,0.94)])
	shade.fill_from = Vector2(0,0.28)
	shade.fill_to = Vector2(0,1)
	shade.width = 2
	shade.height = 96
	var fade := Assets.view(shade,Vector2.ZERO)
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	art.add_child(fade)
	var copy := panel(art,"",Color.TRANSPARENT,Color.TRANSPARENT,10)
	var status := fixed_label("✓  ВЫПАЛО" if selected else ("ШАНС  1/3" if draw.is_empty() else "—"),14,BG if selected else WHITE)
	status.add_theme_stylebox_override("normal",_flat(ORANGE if selected else Color(BG,0.88),5,10,5))
	status.size_flags_horizontal = Control.SIZE_SHRINK_END
	copy.add_child(status)
	copy.add_spacer(false)
	var word := strong_label(mode,32 if compact else 40,WHITE)
	word.add_theme_font_override("font",BRAND)
	copy.add_child(word)
	var details := panel(layers,"",Color.TRANSPARENT,Color.TRANSPARENT,8)
	details.add_theme_constant_override("separation",6)
	details.add_child(label(Aim.map_pool_description(mode),15,WHITE))
	var numbers := row(details)
	var record := label("Победы    %d / %d"%[wins,games],15,MUTED)
	record.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	numbers.add_child(record)
	numbers.add_child(fixed_label(winrate(wins,games),16,ink))
	var bar := meter(details,wins,maxi(1,games),5)
	bar.add_theme_stylebox_override("fill",_flat(ink,3))
	_ignore_card_content(layers)

# Aim.money_offer resolves a new daily record at midnight, even for a
# search that started a few minutes before it.
static func _cash_offer_deadline(offer: Dictionary) -> int:
	return mini(1439,int(offer.get("expires",0)))

static func _duels(ui, page: Control, s: Dictionary, cal: Dictionary) -> void:
	var offer := Aim.money_offer(ui.career)
	var area := UISizes.workspace_size(ui)
	var wide := area.x>=1140.0
	var compact := area.y<920.0
	var power := Aim.power(ui.career,ui.aim_mode)
	_record_line(page,"Дуэли 1 на 1",[
		["AIM Elo",int(s["elo"]),ORANGE],["Пик",int(s["peak"]),WHITE],["Победы",int(s["wins"]),GREEN],
		["Поражения",int(s["losses"]),RED],["Винрейт",winrate(int(s["wins"]),int(s["played"])),WHITE],
		["Кубки",int(s["titles"]),GOLD],["Призовые","$%d"%int(s["prize"]),GOLD]],wide)
	var cash_title := "Денежные дуэли" + (" · 1" if not offer.is_empty() else "")
	var views := Home.subviews(ui,page,"AimDuelView",["Рейтинг","Сила и сообщество",cash_title])
	var duel_tabs := views[0].get_parent() as TabContainer
	duel_tabs.tab_changed.connect(func(_index: int):
		refresh_duel_queue(ui))
	if not offer.is_empty():
		duel_tabs.set_meta("offer_end",(int(ui.career["day"])-1)*1440+_cash_offer_deadline(offer))
	var arena: Control = views[0]
	arena.add_theme_constant_override("separation",10)
	var content: Control = row(arena,10) if wide else column(arena)
	if wide and not compact:
		ViewportFit.attach(ui,duel_tabs)
		content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var selection := panel(content,"",LINE,PANEL,12)
	selection.get_parent().size_flags_stretch_ratio = 2.0
	selection.add_theme_constant_override("separation",10)
	var intro := row(selection)
	var ranked_offer := Aim.ranked_offer(ui.career)
	var draw := str(ranked_offer.get("mode",""))
	intro.add_child(fixed_label("Случайный режим" if draw.is_empty() else "Режим дуэли: "+draw,21))
	var format_line := label("До 13 победных раундов   ·   %d–%d мин   ·   %d энергии"%[Calendar.AIM_MINUTES,Calendar.AIM_MAX_MINUTES,Calendar.AIM_ENERGY],15,MUTED)
	format_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	format_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.add_child(format_line)
	var modes := row(selection,10)
	# On tall workspaces give spare height to the arena art, not larger HUD text.
	if wide and not compact:
		modes.custom_minimum_size.y = clampf(minf(area.y*0.36,area.x*0.20),348.0,402.0)
	modes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for i in Aim.MODES.size():
		_discipline(modes,i,s["mode_stats"].get(Aim.MODES[i],{}),compact,draw)
	if not offer.is_empty():
		var invitation := action(selection,"Есть предложение денежной дуэли →",func(): duel_tabs.current_tab = 2,false,true,36)
		invitation.name = "AimCashInvitation"
		invitation.disabled = ui.match_busy or ui.activity_busy
	_ranked_controls(ui,content,cal,compact,ranked_offer)
	_recent_panels(ui,arena,s,wide,duel_tabs)
	_strength(ui,views[1],s,wide,power)
	_cash_duels(ui,views[2],offer)

static func _ranked_controls(ui,parent: Control,cal: Dictionary,compact: bool,offer: Dictionary) -> void:
	var controls := panel(parent,"",LINE,PANEL,12)
	controls.name = "AimRankedControls"
	controls.add_theme_constant_override("separation",7 if compact else 10)
	var title := row(controls)
	var heading_label := strong_label("Рейтинговый подбор",21)
	heading_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(heading_label)
	var draw := str(offer.get("mode",""))
	var remaining := Aim.ranked_wait(ui.career)
	title.add_child(fixed_label("Одна очередь" if draw.is_empty() else draw,18,ORANGE if draw.is_empty() else _duel_ink(draw)))
	_queue_widget(ui,controls,offer,remaining)
	Home._divider(controls)
	var limit := maxi(int(cal["aim"]),Calendar.recent_count(ui.career,"AIM"))
	var today := row(controls)
	today.add_child(fixed_label("Дуэли за сутки   %d / %d"%[limit,Calendar.MAX_AIM_CUP if limit>Calendar.MAX_AIM else Calendar.MAX_AIM],15,WHITE))
	var extra := label("С кубками до %d"%Calendar.MAX_AIM_CUP,15,MUTED)
	extra.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	extra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	today.add_child(extra)
	var slots := row(controls,4)
	for i in Calendar.MAX_AIM_CUP:
		var part := Panel.new()
		part.custom_minimum_size.y = 7
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tone := ORANGE if i<Calendar.MAX_AIM else GOLD
		part.add_theme_stylebox_override("panel",_flat(tone if i<limit else (LINE if i<Calendar.MAX_AIM else Color("#40372e")),3))
		part.tooltip_text = "Дуэли" if i<Calendar.MAX_AIM else "Дополнительные дуэли кубков"
		slots.add_child(part)
	var reason := Calendar.reason(ui.career,"AIM_DUEL",false,-1,true)
	var p: Dictionary = World.profile(ui.career,str(offer.id)) if not offer.is_empty() else {}
	var found := not p.is_empty()
	var busy: bool = ui.match_busy or ui.activity_busy or ui.planner_running
	controls.add_spacer(false)
	var slot := panel(controls,"",Color.TRANSPARENT,PANEL.lerp(GREEN,0.09) if found else INPUT,10)
	slot.name = "AimOpponentSlot"
	var sides := row(slot,10)
	sides.custom_minimum_size.y = 50
	if found: avatar(sides,ui,str(p["id"]),44)
	else: Home.mark(sides,Vector2(44,44),MUTED)
	var info := column(sides,3)
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_child(label("СОПЕРНИК НАЙДЕН" if found else "СОПЕРНИК",13,GREEN if found else MUTED))
	if found:
		var details := row(info,5)
		profile_link(ui,details,str(p["id"]),str(p["name"]),18).add_theme_font_override("font",BOLD)
		details.add_child(fixed_label("%d Elo"%Aim.rating(ui.career,p),16,ORANGE))
	else:
		var availability := "Временная блокировка" if remaining>0 else ("Поиск недоступен" if busy or not reason.is_empty() else "Готов к поиску")
		info.add_child(strong_label("Идёт поиск" if ui.aim_ranked_searching else availability,18))
	controls.add_spacer(false)
	var actions := row(controls,8)
	var ticket := int(offer.get("ticket",0))
	var searching: bool=ui.aim_ranked_searching
	var search := action(actions,"Отменить поиск" if searching else "Найти дуэль",Callable(ui,"_aim_cancel_search" if searching else "_aim_find"),not found and not searching,false,50)
	search.name="AimFind"
	search.visible=not found
	var decline := action(actions,"Отклонить",Callable(ui,"_aim_decline").bind(ticket),false,false,50)
	decline.name="AimDecline"
	decline.visible=found
	decline.disabled=busy or not found
	var floor_value := 0 if int(Aim.state(ui.career).rating_version)>=Aim.RATING_VERSION else 100
	var warning := "Отказ: −%d AIM Elo (не ниже %d) и %d игровых минут без поиска рейтинговой дуэли."%[Aim.DECLINE_ELO,floor_value,Aim.DECLINE_MINUTES]
	decline.tooltip_text=warning
	decline.add_theme_color_override("font_color",RED)
	var play := action(actions,"Принять",Callable(ui,"_aim_play").bind(false,"",false,ticket),found,false,50)
	play.name="AimPlay"
	play.visible=found
	play.size_flags_stretch_ratio=1.5
	search.disabled=ui.aim_cancel_requested if searching else (busy or remaining>0 or not reason.is_empty() or found)
	play.disabled=busy or remaining>0 or not reason.is_empty() or not found
	var hint: String=ui._t("Finish the current activity first.") if busy else ui._t(reason)
	if remaining>0: hint="После отказа временно недоступны только рейтинговые дуэли."
	SharedSkin.set_button_hint(search,"" if searching else hint)
	SharedSkin.set_button_hint(play,hint if found else "Сначала найди соперника")
	var message: String=ui.aim_notice
	if found: message=warning if reason.is_empty() else ui._t(reason)+"  ·  "+warning
	elif remaining>0: message="Ограничение не касается кубков, тренировок и денежных дуэлей."
	elif not reason.is_empty(): message=ui._t(reason)
	elif message.is_empty(): message="Поиск до 30 игровых минут. До подбора отмена бесплатна."
	var notice := label(message,15,GOLD if found else (RED if not reason.is_empty() else MUTED),true)
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	controls.add_child(notice)

static func _community(ui, parent: Control, rows: Array, count: int, detailed: bool) -> void:
	if rows.is_empty():
		parent.add_child(label("Пока нет завершённых дуэлей других игроков.",16,MUTED,true))
		return
	for duel in rows.slice(0,count):
		if not duel is Dictionary: continue
		var entry := row(parent,8)
		var left := int(duel.get("our_score",0))
		var right := int(duel.get("enemy_score",0))
		var mode := str(duel.get("mode",""))
		entry.add_child(fixed_label(mode,14,_duel_ink(mode),60))
		var id := str(duel.get("a",""))
		avatar(entry,ui,id,32)
		profile_link(ui,entry,id,str(duel.get("a_name","—")),16,GREEN if left>right else WHITE)
		entry.add_child(fixed_label("%d : %d"%[left,right],17,WHITE,72))
		var id_b := str(duel.get("b",""))
		profile_link(ui,entry,id_b,str(duel.get("name","—")),16,GREEN if right>left else WHITE).alignment = HORIZONTAL_ALIGNMENT_RIGHT
		avatar(entry,ui,id_b,32)
		if detailed:
			entry.add_child(fixed_label("%+d / %+d"%[int(duel.get("a_delta",0)),int(duel.get("b_delta",0))],14,MUTED,96))

static func _recent_panels(ui, parent: Control, s: Dictionary, wide: bool, tabs: TabContainer) -> void:
	var strip: Control = row(parent,10) if wide else column(parent)
	var recent := panel(strip,"Последняя дуэль",LINE,PANEL,12)
	recent.name = "AimRecentSummary"
	if s["history"].is_empty():
		recent.add_child(label("Здесь появится результат первой дуэли.",16,MUTED,true))
	else:
		var last: Dictionary = s["history"][0]
		var rr := row(recent,9)
		var won := bool(last.get("won",false))
		avatar(rr,ui,str(last.get("b","")),38)
		profile_link(ui,rr,str(last.get("b","")),str(last.get("name","—")),17)
		rr.add_child(fixed_label("%d : %d"%[int(last.get("our_score",0)),int(last.get("enemy_score",0))],22,GREEN if won else RED,70))
		var outcome := "Победа" if won else "Поражение"
		line(recent,"%s   ·   %s"%[outcome,str(last.get("mode",""))],"%+d Elo"%int(last.get("elo_delta",0)) if bool(last.get("ranked",false)) else "Без рейтинга",ORANGE)
		result_ribbon(recent,int(last.get("our_score",0)),int(last.get("enemy_score",0)),4)
	recent.add_spacer(false)
	var open := action(recent,"Вся история →",Callable(ui,"_aim_switch_tab").bind("HISTORY"),false,false,36)
	open.disabled = ui.match_busy or ui.activity_busy
	var community := panel(strip,"Дуэли сообщества",LINE,PANEL,12)
	community.name = "AimCommunityPreview"
	community.get_parent().size_flags_stretch_ratio = 1.3
	var preview_rows := 4 if wide and UISizes.workspace_size(ui).y>=960.0 else 3
	_community(ui,community,s["npc_history"],preview_rows,false)
	var strength := panel(strip,"Сила по дисциплинам",LINE,PANEL,12)
	for mode in Aim.MODES:
		_duel_stat(row(strength,8),mode,"%.1f / 100"%Aim.power(ui.career,mode),_duel_ink(mode))
	strength.add_spacer(false)
	action(strength,"Вклад навыков →",func(): tabs.current_tab = 1,false,false,36)

static func _duel_stat(parent: Control, key: String, value: String, ink: Color = WHITE) -> Label:
	var name_label := strong_label(key,17)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(name_label)
	var field := fixed_label(value,18,ink)
	parent.add_child(field)
	return field

static func _strength(ui,page: Control,s: Dictionary,wide: bool,power: float) -> void:
	var body: Control = row(page,12) if wide else column(page)
	var mechanics := panel(body,"Вклад навыков",LINE,PANEL,18)
	var ink := _duel_ink(ui.aim_mode)
	_mode_picker(ui,mechanics,"AimStrengthMode")
	var title := row(mechanics,8)
	Home.mark(title,Vector2(40,40),ink,"CHART")
	_duel_stat(title,ui.aim_mode,"Сила   %.1f / 100"%power,ink)
	Home._divider(mechanics)
	var weights: Dictionary = Aim.WEIGHTS[ui.aim_mode]
	var labels := {"aim":"Аим","reaction":"Реакция","spray":"Спрей","movement":"Движение","crosshair":"Прицел","clutch":"Самообладание","positioning":"Позиция"}
	var skills: Dictionary = ui.career.get("development",{}).get("attributes",{})
	for key in weights:
		var r := row(mechanics,10)
		r.custom_minimum_size.y = 38
		r.add_child(fixed_label(str(labels.get(key,key)),16,WHITE,152))
		r.add_child(fixed_label("%.1f"%float(skills.get(key,35.0)),16,MUTED,58))
		var bar := meter(r,float(weights[key])*100.0,100,9)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("fill",_flat(ink,4))
		r.add_child(fixed_label("%.0f%%"%(float(weights[key])*100.0),16,ink,54))
	mechanics.add_child(label("Число рядом с навыком показывает твой уровень. Процент справа показывает вес навыка в дисциплине.",15,MUTED,true))
	var info := column(body,12)
	var feed := panel(info,"Дуэли сообщества  ·  счёт и изменение Elo",LINE,PANEL,14)
	feed.name = "AimNpcDuels"
	_community(ui,feed,s["npc_history"],6,true)
	var rules := panel(info,"Условия дуэли",LINE,PANEL,14)
	var d: Dictionary = s["mode_stats"].get(ui.aim_mode,{})
	line(rules,"Формат","1 на 1 до 13 победных раундов")
	line(rules,"Длительность","%d–%d мин  ·  %d энергии"%[Calendar.AIM_MINUTES,Calendar.AIM_MAX_MINUTES,Calendar.AIM_ENERGY])
	line(rules,"Темп","%d мин разминка  ·  %d мин на раунд"%[Calendar.AIM_WARMUP_MINUTES,Calendar.AIM_ROUND_MINUTES])
	line(rules,"Победы / дуэли  ·  "+ui.aim_mode,"%d / %d"%[int(d.get("wins",0)),int(d.get("played",0))])

static func _mode_picker(ui, parent: Control, prefix: String) -> void:
	var modes := row(parent,8)
	for i in Aim.MODES.size():
		var mode: String = Aim.MODES[i]
		var pick := action(modes,mode,Callable(ui,"_aim_select_mode").bind(i),false,ui.aim_mode==mode,44)
		pick.name = prefix+mode
		pick.disabled = ui.match_busy or ui.activity_busy

static func _cash_duels(ui, page: Control, offer: Dictionary) -> void:
	var cash_layout: Control = row(page,12) if UISizes.workspace_size(ui).x>=1100.0 else column(page)
	var cash_search := panel(cash_layout,"",LINE,PANEL,18)
	cash_search.name = "AimCashSearch"
	cash_search.get_parent().size_flags_stretch_ratio = 1.3
	cash_search.add_theme_constant_override("separation",16)
	var balance := int(Aim._cup_wallet(ui.career,"you").get("balance",0))
	var reason := Calendar.reason(ui.career,"AIM_DUEL",false,-1,true)
	var grouped: bool = not ui.party_ids.is_empty()
	var busy: bool = ui.match_busy or ui.activity_busy
	var header := row(cash_search,10)
	Home.mark(header,Vector2(42,42),GOLD,"CASH")
	_duel_stat(header,"Дуэль за игровые доллары","Баланс    $%d"%balance,GOLD)
	Home._divider(cash_search)
	cash_search.add_child(strong_label("Дисциплина",18))
	_mode_picker(ui,cash_search,"AimCashMode")
	cash_search.add_child(strong_label("Взнос",18))
	cash_search.add_child(label("Нажми на сумму, чтобы начать поиск. У соперника должен быть такой же взнос.",16,MUTED,true))
	var stakes := row(cash_search,8)
	var blocked: String = ui._t("Finish the current activity first.") if busy else ("Сначала выйди из группы." if grouped else ui._t(reason))
	for stake in [5,25,50,100,250]:
		var hint := blocked
		if hint.is_empty() and not offer.is_empty(): hint = "Сначала ответь на предложение."
		if hint.is_empty() and balance<stake: hint = "Недостаточно денег для этого взноса."
		var stake_card := column(stakes,7)
		var search := action(stake_card,"$%d"%stake,Callable(ui,"_aim_find_money").bind(stake),false,false,62)
		search.name = "AimCashStake%d"%stake
		search.disabled = not hint.is_empty()
		search.add_theme_font_override("font",BOLD)
		search.add_theme_font_size_override("font_size",22)
		search.add_theme_color_override("font_color",GOLD)
		SharedSkin.set_button_hint(search,hint,"Взнос $%d · Победитель получает $%d"%[stake,2*stake])
		var pot := label("Банк $%d"%(2*stake),15,MUTED)
		pot.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		stake_card.add_child(pot)
	var note: String = ui.aim_notice
	if not blocked.is_empty() and (not busy or note.is_empty()): note = blocked
	elif not offer.is_empty(): note = "Сначала ответь на предложение."
	elif balance<5: note = "Для поиска нужно минимум $5. Рейтинговые дуэли бесплатны."
	if not note.is_empty():
		var help := label(note,15,RED if grouped or not reason.is_empty() else ORANGE,true)
		help.name = "AimCashHelp"
		cash_search.add_child(help)
	cash_search.add_spacer(false)
	Home._divider(cash_search)
	cash_search.add_child(label("Победитель получает оба взноса. Чистый выигрыш или потеря равны твоему взносу. AIM Elo не меняется.",16,MUTED,true))
	var cash_card := panel(cash_layout,"Предложение дуэли",ORANGE if not offer.is_empty() else LINE,PANEL,18)
	cash_card.add_theme_constant_override("separation",14)
	if offer.is_empty():
		cash_card.add_spacer(false)
		Home.mark(cash_card,Vector2(0,86),MUTED,"CASH")
		var empty := strong_label("Нет предложений",22,WHITE,true)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cash_card.add_child(empty)
		var info := label("Поиск длится до 30 игровых минут. Если соперника не найдётся, деньги останутся у тебя.",16,MUTED,true)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cash_card.add_child(info)
		cash_card.add_spacer(false)
		return
	var offer_row := row(cash_card,12)
	avatar(offer_row,ui,str(offer["id"]),54)
	profile_link(ui,offer_row,str(offer["id"]),name_for(ui,str(offer["id"])),20).add_theme_font_override("font",BOLD)
	offer_row.add_child(fixed_label(str(offer.get("mode","RIFLE")),17,ORANGE))
	var quote := panel(cash_card,"",Color.TRANSPARENT,ALT,12)
	quote.add_child(label(str(offer["text"]),17,WHITE,true))
	var stake := int(offer["stake"])
	var money := row(cash_card)
	metric(money,"Твой взнос","$%d"%stake)
	metric(money,"Банк","$%d"%(2*stake),GOLD)
	metric(money,"Чистый выигрыш","+$%d"%stake,GREEN)
	var until := _cash_offer_deadline(offer)
	var expires := maxi(0,until-int(Calendar.state(ui.career)["minute"]))
	_duel_stat(row(cash_card),"Действует до "+Calendar.clock_text(until),"Осталось %d мин"%expires,ORANGE).name = "AimCashCountdown"
	cash_card.add_spacer(false)
	var buttons := row(cash_card,8)
	var accept := action(buttons,"Принять",Callable(ui,"_aim_play").bind(false,"",true),true,false,48)
	accept.name = "AimCashAccept"
	accept.disabled = not blocked.is_empty() or balance<stake
	SharedSkin.set_button_hint(accept,blocked if not blocked.is_empty() else "Недостаточно денег для этого взноса.")
	var decline := action(buttons,"Отказаться",func():
		Aim.state(ui.career)["money_offer"] = {}
		ui._save_faceit_social()
		ui._show_page("AIM"),false,false,48)
	decline.name = "AimCashDecline"
	decline.disabled = busy
