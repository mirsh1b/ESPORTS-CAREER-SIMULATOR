extends "res://scripts/link_sections/kit.gd"

const AccountsModule = preload("res://scripts/link_sections/accounts.gd")

static func _mode_metric_grid(body: Control,values: Array,bg: Color,accent: Color) -> void:
	var grid := GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	body.add_child(grid)
	for entry in values:
		var tile := panel(grid,bg)
		var skin := style(bg,accent.darkened(0.72))
		skin.set_corner_radius_all(7)
		skin.set_content_margin_all(7)
		skin.border_width_left=2
		tile.get_parent().add_theme_stylebox_override("panel",skin)
		tile.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.add_theme_constant_override("separation",2)
		label(tile,str(entry[0]),11,MUTED)
		var value := str(entry[1])
		var tint := accent if value!="—" else MUTED
		if str(entry[0])=="Δ ELO" and value!="—":
			tint=Color("#83d5a5") if value.begins_with("+") and value!="+0" else RED if value.begins_with("-") else INK
		var value_label := label(tile,value,20,tint)
		value_label.autowrap_mode=TextServer.AUTOWRAP_OFF
		value_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		value_label.tooltip_text=value
		value_label.mouse_filter=Control.MOUSE_FILTER_PASS
	_responsive_grid(body,grid,3,2,340.0)

static func _dm_recent_metrics(ui,body: Control,id: String) -> void:
	var state: Dictionary=ui.career["cybershoke"] if ui.career.get("cybershoke") is Dictionary else {}
	var report: Dictionary=load("res://scripts/dm_period_view.gd").daily(state,id,int(ui.career.get("day",1)),30)
	var days: Dictionary=report.get("days",{})
	var kills := 0
	var deaths := 0
	var hs := 0
	var minutes := 0
	var best := -1
	var arena_best := -1
	var weapons := {}
	for day in days.values():
		for weapon in day.get("weapons",{}):
			var row: Array=day["weapons"][weapon]
			if row.size()<4: continue
			minutes+=int(row[0])
			kills+=int(row[1])
			deaths+=int(row[2])
			hs+=int(row[3])
			weapons[weapon]=int(weapons.get(weapon,0))+int(row[0])
		if day.has("best"): best=maxi(best,int(day["best"]["k"]))
		if day.has("arena_best"): arena_best=maxi(arena_best,int(day["arena_best"]["k"]))
	var favorite := "—"
	var favorite_minutes := 0
	for weapon in weapons:
		if int(weapons[weapon])>favorite_minutes:
			favorite=str(weapon)
			favorite_minutes=int(weapons[weapon])
	if days.is_empty():
		label(body,"Нет проверяемых записей за последние 30 дней." if report["incomplete"] else "Нет записей за последние 30 дней.",12,MUTED)
		return
	label(body,"ПОСЛЕДНИЕ 30 ДНЕЙ · %d дн. с данными"%days.size(),11,MUTED)
	if not weapons.is_empty(): label(body,"Фраги / смерти · %d / %d"%[kills,deaths],13,MUTED)
	if report["incomplete"]: label(body,"Сохранилась только часть данных.",12,MUTED)
	var can_rate: bool=minutes>0 and not report["pending"] and not report["incomplete"] and report["clockless"].is_empty()
	_mode_metric_grid(body,[
		["K/D","%.2f"%(float(kills)/deaths) if deaths>0 else "—"],
		["HS%","%.0f%%"%(100.0*hs/kills) if kills>0 else "—"],
		["K/MIN","%.1f"%(float(kills)/minutes) if can_rate else "—"],
		["МИН.",str(minutes) if minutes>0 else "—"],
		["КЛАССИКА 15М",str(best) if best>=0 else "—"],
		["ОРУЖИЕ",favorite]],Color("#153034"),CYAN)
	if arena_best>=0:
		label(body,"Арена · рекорд за 15 минут: %d K"%arena_best,13,CYAN)

static func _aim_recent_metrics(ui,body: Control,id: String,recorded: Dictionary) -> void:
	var source: Variant=recorded.get("history" if id=="you" else "recent",[])
	var recent: Array=source.slice(0,20) if source is Array else []
	var count := 0
	var wins := 0
	var rounds_for := 0
	var rounds_against := 0
	var delta := 0
	var delta_count := 0
	var form := HFlowContainer.new()
	form.add_theme_constant_override("h_separation",3)
	form.add_theme_constant_override("v_separation",3)
	for raw in recent:
		if not raw is Dictionary: continue
		var duel: Dictionary=raw
		if not duel.get("won") is bool: continue
		count+=1
		var won := bool(duel["won"])
		wins+=int(won)
		rounds_for+=int(duel.get("our_score" if id=="you" else "score",0))
		rounds_against+=int(duel.get("enemy_score" if id=="you" else "against",0))
		var delta_key := "elo_delta" if id=="you" else "delta"
		if duel.has(delta_key):
			delta+=int(duel[delta_key])
			delta_count+=1
		var tint := Color("#8cdfaf") if won else RED
		var token := PanelContainer.new()
		var token_skin := style(tint.darkened(0.82),tint.darkened(0.50))
		token_skin.set_corner_radius_all(4)
		token_skin.set_content_margin_all(3)
		token.add_theme_stylebox_override("panel",token_skin)
		form.add_child(token)
		var result := label(token,"W" if won else "L",12,tint)
		result.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		result.custom_minimum_size.x=12
		result.tooltip_text=str(duel.get("name",""))+" · "+str(duel.get("mode",""))
		token.tooltip_text=result.tooltip_text
	if count==0:
		form.free()
		label(body,"Нет сохранённых недавних дуэлей.",12,MUTED)
		return
	label(body,"ПОСЛЕДНИЕ ДУЭЛИ · %d/20"%count,11,MUTED)
	_mode_metric_grid(body,[
		["WR","%.0f%%"%(100.0*wins/count) if count>0 else "—"],
		["W / L","%d / %d"%[wins,count-wins] if count>0 else "—"],
		["Δ ELO","%+d"%delta if count>0 and delta_count==count else "—"],
		["РАУНДЫ +",str(rounds_for) if count>0 else "—"],
		["РАУНДЫ −",str(rounds_against) if count>0 else "—"],
		["СР. СЧЁТ","%.1f"%(float(rounds_for)/count) if count>0 else "—"]],Color("#2b203c"),PURPLE)
	if count>0:
		label(body,"ФОРМА · СВЕЖИЕ СЛЕВА",11,MUTED)
		body.add_child(form)
		var track := ProgressBar.new()
		track.max_value=1.0
		track.step=0.0
		track.value=float(wins)/count
		track.show_percentage=false
		track.custom_minimum_size.y=6
		var rail := style(Color("#5a293b"),Color("#5a293b"))
		rail.set_content_margin_all(0)
		rail.set_corner_radius_all(3)
		var fill := style(Color("#72cc9d"),Color("#72cc9d"))
		fill.set_content_margin_all(0)
		fill.set_corner_radius_all(3)
		track.add_theme_stylebox_override("background",rail)
		track.add_theme_stylebox_override("fill",fill)
		body.add_child(track)

# An empty state must not reveal whether a private account exists.
static func _platform_empty(ui,body: Control,title: String,detail: String,accent: Color) -> void:
	var state := panel(body,accent.darkened(0.90))
	state.get_parent().name="PlatformEmptyState"
	var skin := style(accent.darkened(0.90),accent.darkened(0.68))
	skin.set_corner_radius_all(7)
	skin.set_content_margin_all(10)
	skin.border_width_left=3
	state.get_parent().add_theme_stylebox_override("panel",skin)
	state.add_theme_constant_override("separation",4)
	label(state,title,16,INK)
	label(state,detail,12,MUTED)

static func _mode_connections(ui,parent: Control,id: String,p: Dictionary) -> void:
	var dm := AccountsModule._platform_card(parent,"cybershoke","CYBERSHOKE","Тренировки · DM",CYAN,Color("#102326"))
	if load("res://scripts/dm_contact_view.gd").profile(ui.career,id).is_empty():
		_platform_empty(ui,dm,"Профиль DM недоступен","Нет открытых данных о тренировках.",CYAN)
	else:
		var period=load("res://scripts/dm_period_view.gd")
		var state: Dictionary=ui.career["cybershoke"] if ui.career.get("cybershoke") is Dictionary else {}
		var coverage := {}
		var totals: Dictionary=period.lifetime(state,id,coverage)
		if period.present(totals):
			label(dm,"K/D ПО ИСТОРИИ" if coverage.get("retained",false) else "КАРЬЕРНЫЙ K/D",11,MUTED)
			label(dm,period.ratio(totals),32,CYAN)
			label(dm,"Убийства / смерти · "+period.score(totals),13,MUTED)
			label(dm,"Тренировки: "+period.duration(totals,id=="you"),13,MUTED)
		else:
			_platform_empty(ui,dm,"Нет карьерной статистики","Накопленные результаты тренировок пока отсутствуют.",CYAN)
		_dm_recent_metrics(ui,dm,id)
		AccountsModule._platform_action(ui,dm,"Профиль DM ↗",Callable(ui,"_dm_open_platform_profile").bind(id),CYAN)
	var aim := AccountsModule._platform_card(parent,"aim","AIM HUB","Дуэли · 1×1",PURPLE,Color("#20182d"))
	var aim_state: Dictionary=ui.career.get("aim_hub",{})
	var recorded: Dictionary=aim_state if id=="you" else aim_state.get("npc_stats",{}).get(id,{})
	var rating := int(load("res://scripts/aim_hub.gd").rating(ui.career,p))
	var played := int(recorded.get("played",0))
	var wins := int(recorded.get("wins",0))
	var cups := int(recorded.get("titles" if id=="you" else "cup_titles",0))
	var peak := maxi(rating,int(recorded.get("peak",0)))
	if rating>0 or played>0 or wins>0 or cups>0 or peak>0:
		label(aim,"РЕЙТИНГ ДУЭЛЕЙ",11,MUTED)
		label(aim,"%d ELO"%rating if rating>0 else "Без рейтинга",30,PURPLE)
		label(aim,"Записанные дуэли: %d"%played,13,MUTED)
		label(aim,"Победы: %d"%wins+(" · %.1f%% WR"%(100.0*wins/played) if played>0 else ""),13,MUTED)
		label(aim,"Кубки: %d"%cups,13,MUTED)
		label(aim,"Макс. ELO: %s"%(str(peak) if peak>0 else "—"),15,PURPLE)
	else:
		_platform_empty(ui,aim,"Без рейтинга","Записанных результатов дуэлей пока нет.",PURPLE)
	_aim_recent_metrics(ui,aim,id,recorded)
	AccountsModule._platform_action(ui,aim,"Профиль 1×1 ↗",Callable(ui,"_aim_open_platform_profile").bind(id),PURPLE)
