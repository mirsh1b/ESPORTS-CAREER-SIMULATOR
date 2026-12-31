extends "res://scripts/cybershoke_ui/kit.gd"

const DecisionUI = preload("res://scripts/decision_ui.gd")

static func _build_coach(ui,root: Control,s: Dictionary) -> void:
	var c: Dictionary=ui.career
	var wallet := Contracts.state(c)
	var now := DM.stamp(c)
	var enabled := CareerDM.active(wallet,now)
	root.set_meta("dm_coach_rendered",enabled)
	root.set_meta("dm_coach_revision",coach_revision(c))
	var plan := CareerDM.tier(wallet,now)
	var layout := studio_layout(ui,root)
	var lab := studio_panel(layout,PANEL,EDGE,17)
	var side := studio_side(layout,478 if UISizes.workspace_size(ui).x>=1450 else 346)
	if not enabled:
		var banner := row(lab,18)
		var copy := stack(banner,9)
		copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		Studio.copy(copy,"CYBERSHOKE   /   COACH",17,GREEN,true)
		Studio.copy(copy,"План тренировок по твоим матчам",35,WHITE,true,true)
		Studio.copy(copy,"Сравни последние матчи FACEIT с результатами в DM и выбери, над чем поработать на следующей тренировке.",18,MUTED,false,true)
		_studio_seal(banner,GREEN,181)
		var steps := row(lab,9)
		for feature in [["01   /   FACEIT","До 20 последних матчей, рейтинг и первые дуэли."],["02   /   DM","Динамика и результаты тренировок."],["03   /   План","Рекомендации по следующей сессии."]]:
			var entry := Studio.tile(steps,ALT,13)
			Studio.copy(entry,str(feature[0]),16,ICE,true)
			Studio.copy(entry,str(feature[1]),16,WHITE,false,true)
		Studio.copy(side,"Игровой баланс",16,MUTED,true)
		Studio.copy(side,"$%d"%int(wallet["balance"]),38,GREEN,true)
		studio_rule(side)
		Studio.copy(side,"30 игровых дней",20,WHITE,true)
		Studio.copy(side,"Все тарифы COACH открывают авторасписание в календаре. Лицензия не продлевается автоматически.",16,WHITE,false,true)
		Studio.copy(side,"Это отдельная услуга без скрытых бонусов к навыкам и гарантий побед.",16,MUTED,false,true)
		if not str(ui.dm_notice).is_empty(): side.add_child(label(str(ui.dm_notice),15,Studio.GOLD,true))
		_coach_plans(ui,root,wallet,now)
		return
	var title := row(lab,10)
	Studio.title(title,str(CareerDM.PLAN_NAMES[plan])+"   /   Диагностика формы","30 дней   ·   до %d последних матчей FACEIT"%CareerDM.FACEIT_SAMPLE)
	var days := ceili(float(int(wallet["dm_coach_until"])-now)/1440.0)
	var license := label("АКТИВЕН · %d ДН."%days,14,STUDIO_MINT)
	license.add_theme_stylebox_override("normal",style(Color("#1c3c39"),Color("#396c63"),8))
	license.custom_minimum_size.x=180
	license.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	license.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	title.add_child(license)
	var r := CareerDM.player_report(c,s,now,DM.WEAPONS)
	var a: Array=r["dm"]
	var reason := str(r["reason"])
	var face := row(lab,10)
	var total := int(r["ow"])+int(r["ol"])
	var rate := float(r["ow"])/maxf(1.0,float(total))
	var focus := Studio.GOLD if reason=="OPENING" else GREEN
	Studio.metric(face,"Матчи FACEIT",str(int(r["matches"])),WHITE,24)
	Studio.metric(face,"Средний рейтинг","%.2f"%float(r["rating"]) if int(r["matches"])>0 else "—",ICE,24)
	Studio.metric(face,"Первые дуэли, победы","%d / %d"%[r["ow"],total] if total>0 else "—",WHITE,24)
	Studio.metric(face,"Доля побед","%.0f%%"%(rate*100.0) if total>0 else "—",focus,24)
	if total>0: studio_bar(lab,rate,focus)
	if int(r["opening_samples"])<int(r["matches"]):
		Studio.copy(lab,"Первые дуэли записаны в %d из %d матчей."%[r["opening_samples"],r["matches"]],14,MUTED,false,true)
	if int(r["matches"])<5 or total<8:
		Studio.copy(lab,"Для оценки этой серии нужны 5 матчей FACEIT и 8 первых дуэлей.",14,MUTED,false,true)
	if int(a[0])>0 or int(a[1])+int(a[2])>0:
		Studio.copy(lab,"Deathmatch   /   %d K   /   %d D"%[a[1],a[2]],17,WHITE,true,true)
		_summary_values(lab,ui,a)
		if int(a[0])==0:
			Studio.copy(lab,"Фраги и смерти записаны. Для темпа нужна полная зачтённая минута.",14,MUTED,false,true)
	else:
		Studio.copy(lab,"Deathmatch   /   За этот период записей нет.",17,MUTED,true,true)
	studio_kicker(side,"СЛЕДУЮЩАЯ ТРЕНИРОВКА")
	studio_bar(side,float(int(wallet["dm_coach_until"])-now)/float(CareerDM.TERM),STUDIO_MINT)
	var expiry := CareerDM.expires_at(wallet)
	var today := int(c.get("day",1))
	side.add_child(label("До %s, %s   ·   баланс $%d"%[Calendar.date_text(1+floori(float(expiry)/1440.0)),Calendar.clock_text(expiry%1440),int(wallet["balance"])],14,STUDIO_MUTE,true))
	var schedule := studio_button(side,"Календарь   /   план дня  ›",Callable(ui,"_select_planner_day").bind(today),"DMCoachCalendar")
	schedule.disabled=ui.activity_busy or ui.match_busy or ui.planner_running
	if schedule.disabled: schedule.tooltip_text="Сначала заверши текущее действие."
	var messages := {"INSUFFICIENT":"Недостаточно данных","OPENING":"Первые перестрелки","WEAPON":"Контроль оружия","MAINTAIN":"Поддержание формы"}
	side.add_child(label(str(messages[reason]),26,WHITE,true))
	if reason=="INSUFFICIENT":
		side.add_child(label("Достаточно одного условия за 30 дней: 5 матчей FACEIT или 60 минут DM.",16,STUDIO_MUTE,true))
		side.add_child(label("FACEIT  %d / 5   ·   DM  %d / 60 мин"%[r["matches"],a[0]],16,ICE,true))
	else:
		studio_rule(side)
		side.add_child(label(str(r["weapon"]),31,STUDIO_ICE))
		side.add_child(label(style_name(ui,str(r["style"]))+"  /  %d мин"%int(r["duration"]),17,STUDIO_INK,true))
		var prepare := studio_button(side,"Подготовить тренировку  ›",Callable(ui,"_dm_coach_prepare"),"DMCoachPrepare",true)
		prepare.disabled=ui.activity_busy or ui.match_busy or ui.planner_running
		if prepare.disabled: prepare.tooltip_text="Сначала заверши текущее действие."
		var draft := studio_button(side,"В черновик на сегодня  ›",Callable(ui,"_dm_coach_draft").bind(today),"DMCoachDraft")
		draft.disabled=prepare.disabled or ui.planner_drafts.has(str(today))
		if draft.disabled:
			draft.tooltip_text="Сначала заверши текущее действие." if prepare.disabled else "Сохрани или сбрось текущий черновик в календаре."
		else:
			draft.tooltip_text="Перенести оружие, стиль и дневную цель DM. Сохрани план в календаре, чтобы включить его в авторасписание."
		side.add_child(label("Тренировка не стартует сама. В календаре минуты DM задаются на весь день.",14,STUDIO_MUTE,true))
	if not str(ui.dm_notice).is_empty(): side.add_child(label(str(ui.dm_notice),13,STUDIO_MUTE,true))
	if plan==1:
		_coach_plans(ui,root,wallet,now)
	else:
		var details := studio_layout(ui,root)
		_coach_diagnostics(ui,details,r)
		if plan>=3:
			_coach_programme(ui,details,r)
		else:
			_coach_plans(ui,details,wallet,now)

# Shared storefront for new licences and pro-rated upgrades.
static func _coach_plans(ui,root: Control,wallet: Dictionary,now: int) -> void:
	var current := CareerDM.tier(wallet,now)
	var panel := studio_panel(root)
	Studio.copy(panel,"Тарифы COACH   /   30 игровых дней",19,WHITE,true)
	var cards := studio_layout(ui,panel)
	var descriptions := [
		["Диагностика и следующий шаг","Авторасписание и симуляция в календаре","До 20 последних матчей FACEIT","Первые дуэли и общая статистика DM","Оружие, стиль и план тренировки"],
		["Разбор слабых сторон","Всё из BASIC","Таблица эффективности каждого оружия","Последние 7 дней против предыдущих 7","Выбор слабой пушки по свежей выборке"],
		["Персональная программа","Всё из PRO","План на 7 дней с восстановлением","Длительность с учётом нагрузки","FACEIT с разминкой и без неё"]
	]
	for level in range(1,4):
		# PRO shares this column with diagnostics; only ELITE can be bought.
		if current==2 and level<3: continue
		var accent: Color=[STUDIO_MINT,STUDIO_ICE,Color("#efc27d")][level-1]
		var card := studio_panel(cards,PANEL.lerp(accent,0.055),accent if level==current else accent.darkened(0.55),15)
		Studio.copy(card,str(CareerDM.PLAN_NAMES[level]),19,accent,true,true)
		Studio.copy(card,"$%d"%CareerDM.price(level),31,WHITE,true)
		studio_rule(card)
		Studio.copy(card,str(descriptions[level-1][0]),17,accent,true,true)
		for feature in descriptions[level-1].slice(1):
			Studio.copy(card,"•  "+str(feature),15,WHITE,false,true)
		var gap := Control.new()
		gap.size_flags_vertical=Control.SIZE_EXPAND_FILL
		card.add_child(gap)
		var cost := CareerDM.quote(wallet,now,level)
		if current==level:
			card.add_child(label("ТЕКУЩИЙ ТАРИФ",15,accent,true))
		elif cost>=0:
			var key := "DMCoachBuy" if level==1 else "DMCoachBuy%d"%level
			var action := "Активировать · $%d"%cost if current==0 else "Повысить · $%d"%cost
			var button := studio_button(card,action,Callable(ui,"_dm_coach_buy").bind(level,cost,current),key,level==current+1)
			button.custom_minimum_size.y=46
			button.add_theme_font_size_override("font_size",16)
			var busy: bool=ui.activity_busy or ui.match_busy or ui.planner_running
			button.disabled=not CareerDM.can_pay(wallet,cost) or busy
			var missing := cost-int(wallet.get("balance",0))
			var stop := "Не хватает $%d"%missing if missing>0 else "Проверь данные игрового баланса."
			if busy: stop="Сначала заверши текущее действие."
			SharedSkin.set_button_hint(button,stop)
			Studio.copy(card,stop if button.disabled else "После покупки: $%d"%(int(wallet["balance"])-cost),15,Studio.GOLD if button.disabled else MUTED,false,true)
		else:
			card.add_child(label("Доступен после окончания лицензии" if current>0 else "Не удалось проверить срок лицензии",13,STUDIO_MUTE,true))
	if current>0: panel.add_child(label("Доплата за повышение рассчитывается по оставшимся дням. Дата окончания не меняется.",13,STUDIO_MUTE,true))

static func _coach_diagnostics(ui,root: Control,r: Dictionary) -> void:
	var section := studio_panel(root)
	Studio.copy(section,"Динамика за две недели",20,WHITE,true)
	var today := int(ui.career.get("day",1))
	for key in ["recent","previous"]:
		var window: Dictionary=r[key]
		var a: Array=window["total"]
		var lab := Studio.tile(section,ALT,10)
		var last := today if key=="recent" else today-7
		if last<1:
			Studio.copy(lab,"Предыдущая неделя была до начала карьеры.",14,MUTED,false,true)
			continue
		var first := maxi(1,last-6)
		var heading := row(lab)
		var dates := Calendar.date_text(first)+" – "+Calendar.date_text(last)
		Studio.copy(heading,dates,16,GREEN if key=="recent" else ICE,true,true)
		if int(a[0])<=0 and int(a[1])+int(a[2])<=0:
			Studio.copy(lab,"Нет подтверждённых записей DM.",14,MUTED,false,true)
			continue
		var clock := "%d мин"%int(a[0]) if int(a[0])>0 else "Нет полных минут"
		if int(a[0])>=60: clock="%d ч %02d мин"%[floori(float(a[0])/60.0),int(a[0])%60]
		Studio.copy(heading,"%s · дней с полной минутой: %d"%[clock,window["active_days"]],14,MUTED,false,true)
		var fields := row(lab)
		var pace := SessionClock.per_minute(int(a[1]),int(a[0])*SessionClock.MINUTE)
		for item in [["Счёт","%d / %d"%[a[1],a[2]]],["K/D",DMScores.ratio(int(a[1]),int(a[2]))],["HS",DMScores.hs_percent(int(a[1]),int(a[3]))],["K/min",pace]]:
			Studio.copy(fields,str(item[0])+"\n"+str(item[1]),16,WHITE,true,true)
		if int(a[0])<30: lab.add_child(label("Малая выборка: сравнение ненадёжно.",14,Studio.GOLD,true))
	var recent: Array=r["recent"]["total"]
	var previous: Array=r["previous"]["total"]
	if int(recent[0])>=30 and int(previous[0])>=30:
		var change := float(recent[1])/float(recent[0])-float(previous[1])/float(previous[0])
		var delta := "К предыдущему периоду    K/min  %+.2f"%change
		if int(recent[2])>0 and int(previous[2])>0: delta+="    ·    K/D  %+.2f"%(float(recent[1])/float(recent[2])-float(previous[1])/float(previous[2]))
		if int(recent[1])>0 and int(previous[1])>0: delta+="    ·    HS  %+.1f п.п."%(100.0*(float(recent[3])/float(recent[1])-float(previous[3])/float(previous[1])))
		Studio.copy(section,delta,15,ICE,true,true)
	elif today>7:
		Studio.copy(section,"Для сравнения нужно по 30 полных минут в каждом периоде.",14,MUTED,false,true)
	var fresh := str(r.get("recent_focus",""))
	if not fresh.is_empty():
		var sample: Array=r["recent"]["weapons"][fresh]
		Studio.copy(section,"Фокус за 7 дней: %s   ·   %d мин   ·   %d K / %d D"%[fresh,sample[0],sample[1],sample[2]],16,Studio.GOLD,true,true)
	Studio.copy(section,"Статистика: %s – %s"%[Calendar.date_text(maxi(1,today-29)),Calendar.date_text(today)],17,WHITE,true,true)
	var table := _table(section,["Оружие","Мин.","Счёт","K/D","K/min","HS%","Выборка"],"DMCoachWeapons",237)
	studio_tree(table)
	for col in table.columns: table.set_column_custom_minimum_width(col,[106,48,88,58,66,56,112][col])
	table.set_column_expand_ratio(0,2)
	table.set_column_expand_ratio(6,2)
	var head := table.create_item()
	var weapons: Dictionary=r["weapons"]
	for w in ProfileView.ordered_keys(weapons):
		var a: Array=weapons[w]
		var minutes := int(a[0])
		var contacts := int(a[1])+int(a[2])
		if minutes<=0 and contacts<=0: continue
		var sufficient := minutes>=30 and contacts>=50
		var focus: bool=str(r["weapon"])==str(w) and str(r["reason"])=="WEAPON"
		var item := table.create_item(head)
		var pace := SessionClock.per_minute(int(a[1]),minutes*SessionClock.MINUTE)
		var sample_text := "Мало данных" if not sufficient else ("Приоритет" if focus else "Достаточно")
		var values := [str(w),str(minutes) if minutes>0 else "—","%d / %d"%[a[1],a[2]],
			DMScores.ratio(int(a[1]),int(a[2])),pace,DMScores.hs_percent(int(a[1]),int(a[3])),sample_text]
		for j in range(values.size()): _cell(item,j,str(values[j]),STUDIO_ICE if focus else WHITE)
		item.set_tooltip_text(2,"%d фрагов · %d смертей · в голову: %d"%[a[1],a[2],a[3]])
		item.set_tooltip_text(3,"Отношение фрагов к смертям. При нуле смертей не определено.")
		item.set_tooltip_text(4,"Фраги на полную зачтённую минуту. Пока нет целой минуты, темп не рассчитывается.")
		item.set_tooltip_text(6,"Объём достаточен для оценки." if sufficient else "Ещё нужно минут: %d · контактов: %d."%[maxi(0,30-minutes),maxi(0,50-contacts)])
	if head.get_child_count()==0:
		table.hide()
		Studio.copy(section,"Таблица появится после первых тренировок.",16,MUTED,false,true)
	section.add_child(label("Для оценки нужны 30 мин. и 50 контактов (фраги + смерти). K/min использует полные минуты. При нуле смертей K/D не определено. Условия на серверах могут отличаться.",13,STUDIO_MUTE,true))

static func _coach_programme(ui,root: Control,r: Dictionary) -> void:
	var panel := studio_panel(root,PANEL,Color("#806848"),12)
	Studio.copy(panel,"План на неделю и восстановление",20,Studio.GOLD,true,true)
	if r["reason"]=="INSUFFICIENT":
		panel.add_child(label("Сначала накопи данные для персонального плана.",15,STUDIO_MUTE,true))
	else:
		var today := int(ui.career.get("day",1))
		var load_minutes := int(r["recent"]["total"][0])
		var load_caption := "Высокая нагрузка: сегодня 15 мин" if load_minutes>=CareerDM.HEAVY_MINUTES else "Сегодня %d мин"%int(r["duration"])
		Studio.copy(panel,"DM за 7 дней: %d мин   ·   %s"%[load_minutes,load_caption],15,ICE,true,true)
		var week := _table(panel,["День","Задача","Оружие","Мин."],"DMCoachWeek",258)
		studio_tree(week)
		week.set_column_expand_ratio(1,3)
		var head := week.create_item()
		var programme: Array=r["programme"]
		for i in range(programme.size()):
			var duration := int(programme[i])
			var item := week.create_item(head)
			var values := ["Сегодня" if i==0 else Calendar.date_text(today+i),"Восстановление" if duration==0 else style_name(ui,str(r["style"])),str(r["weapon"]) if duration>0 else "—",str(duration) if duration>0 else "—"]
			for j in range(values.size()): _cell(item,j,str(values[j]),STUDIO_MINT if duration>0 and i==0 else WHITE)
		var confirm := ConfirmationDialog.new()
		confirm.name="DMCoachWeekConfirm"
		confirm.title="Сохранить семь дней DM?"
		confirm.ok_button_text="Сохранить"
		confirm.cancel_button_text="Отмена"
		confirm.dialog_text="С %s по %s заменятся только задания DM.\nВ дни восстановления DM не запланирован. Остальные\nзанятия и недельный шаблон сохранятся.\nАвторежим запускается отдельно и требует активный COACH."%[Calendar.date_text(today),Calendar.date_text(today+6)]
		confirm.confirmed.connect(Callable(ui,"_dm_coach_week").bind(today,programme.duplicate(),str(r["weapon"]),str(r["style"])))
		panel.add_child(confirm)
		var apply := studio_button(panel,"Записать неделю DM в календарь  ›",func(): DecisionUI.ask(confirm,"CYBERSHOKE   /   DM",DecisionUI.MINT,"Сохранить",560),"DMCoachApplyWeek",true)
		apply.disabled=ui.activity_busy or ui.match_busy or ui.planner_running
		var note := "Восстановление: день без DM. Авторежим запускается отдельно."
		if CareerDM.expires_at(Contracts.state(ui.career))<(today+6)*1440:
			note+=" Лицензия истечёт до конца плана. Расписание сохранится, авторежим остановится."
		for i in range(7):
			if ui.planner_drafts.has(str(today+i)):
				apply.disabled=true
				note="Сначала сохрани или сбрось черновик за "+Calendar.date_text(today+i)+"."
				break
		apply.tooltip_text=note
		panel.add_child(label(note,14,Studio.GOLD if apply.disabled else STUDIO_MUTE,true))
	var warmup: Dictionary=r.get("warmup",{})
	if not warmup.is_empty() and ui.career.get("cybershoke") is Dictionary:
		warmup=ProgressUI.View.faceit(ui.career["cybershoke"],int(ui.career.get("day",1)),30)
	studio_rule(panel)
	Studio.copy(panel,"FACEIT и разминка",17,WHITE,true)
	var cards := studio_layout(ui,panel)
	for key in ["warm","none"]:
		var data: Dictionary=warmup.get(key,{})
		var n := int(data.get("matches",0))
		var card := studio_panel(cards,ALT,EDGE,9)
		studio_kicker(card,"С БОНУСОМ DM" if key=="warm" else "БЕЗ БОНУСА DM")
		var rated := n>0 and ProgressUI.View.known(data,"rating")
		var results := n>0 and ProgressUI.View.known(data,"wins")
		card.add_child(label("%.2f"%(float(data["rating"])/float(n)) if rated else "—",25,WHITE))
		card.add_child(label("Средний рейтинг · %s матчей"%ProgressUI.View.count_text(data,"matches"),13,STUDIO_MUTE,true))
		card.add_child(label("Победы: %.0f%%"%(100.0*float(data["wins"])/float(n)) if results else "Победы: —",16,STUDIO_INK,true))
		if n<5: card.add_child(label("Недостаточно матчей для вывода",13,Color("#efc27d"),true))
	if warmup.get("incomplete",false): panel.add_child(label("Не все показатели сохранились. Прочерк не означает ноль.",13,STUDIO_MUTE,true))
	panel.add_child(label("За 30 дней, по бонусу разминки в матче. Без бонуса не значит без тренировки. Разница рейтинга не доказывает эффект разминки.",13,STUDIO_MUTE,true))
