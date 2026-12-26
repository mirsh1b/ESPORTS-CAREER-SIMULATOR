extends "res://scripts/faceit_monthly/kit.gd"
const Overview = preload("res://scripts/faceit_monthly/overview.gd")
const Table = preload("res://scripts/faceit_monthly/table.gd")

static func personal_result(ui,p: Control,own: Dictionary,rows: Array,day: int,worldwide: bool,live: bool,partial: bool,pool: int,side_width: float) -> void:
	var c: Dictionary=ui.career
	var accent:=ORANGE
	var own_elo:=int(own.get("elo",0))
	var played:=int(own.get("played",0))
	var wins:=int(own.get("wins",0))
	var rank:=int(own.get("rank",0))
	var personal:=panel(p)
	personal.name="MonthlyLadderProgress"
	if not live and own.is_empty():
		section(ui,personal,Art.Mark.PROGRESS,"Твой результат",accent)
		label(ui,personal,"В этом архиве нет личного результата.",14,MUTED)
		return
	var heading:=section(ui,personal,Art.Mark.PROGRESS,"Твой прогресс" if live else "Твой результат",accent)
	if rank>0 and rank<=rows.size():
		var own_link: Button=ui._button("Показать моё место",func(): official_position(ui,rank),false)
		own_link.name="MonthlyOwnPosition"
		own_link.custom_minimum_size=Vector2(184,33)
		action_skin(own_link,accent)
		if side_width>=580.0: heading.add_child(own_link)
		else: personal.add_child(own_link)
	var stats:=GridContainer.new()
	stats.columns=4 if side_width>=730 else 2
	stats.add_theme_constant_override("h_separation",10)
	stats.add_theme_constant_override("v_separation",6)
	personal.add_child(stats)
	metric(ui,stats,"Место","#%d"%rank if rank>0 else "—",accent)
	metric(ui,stats,"ELO",str(own_elo) if own_elo>0 else "—",TEXT,24,own_elo)
	metric(ui,stats,"Победы / игры","%d / %d"%[wins,played] if own.has("wins") and own.has("played") else "—",TEXT)
	metric(ui,stats,"Винрейт","%d%%"%roundi(100.0*wins/played) if played>0 and own.has("wins") else "—",GREEN if played>0 and own.has("wins") else MUTED)
	var detail:=PackedStringArray()
	if own_elo>0: detail.append("Уровень FACEIT %d"%LevelBadge.level(own_elo))
	if played>0 and own.has("wins"): detail.append("Поражения: %d"%maxi(0,played-wins))
	if not detail.is_empty(): label(ui,personal,"    ·    ".join(detail),13,MUTED)
	if played>0 and own.has("wins"): meter(ui,personal,100.0*wins/maxi(1,played),GREEN)
	if live or (played>0 and rank==0): rule(personal)
	if live and not L.human_eligible(c,true):
		label(ui,personal,"Нужен основной аккаунт FACEIT.",14,GOLD)
	elif live and not L.human_eligible(c,worldwide):
		label(ui,personal,"Проф. контракт исключает из OPEN; GLOBAL доступен.",14,GOLD)
	elif live and L.Moderation.banned(c,"you",day):
		label(ui,personal,"Блокировка FACEIT · вне зачёта.",14,GOLD)
	elif live and not L.Accounts.signed_in(c):
		label(ui,personal,"Войди в основной аккаунт для зачёта.",14,GOLD)
	elif live and L.Accounts.active_id(c)!="main":
		label(ui,personal,"Переключись на основной аккаунт для зачёта.",14,GOLD)
	elif live and played<L.MIN_MATCHES:
		label(ui,personal,("Восстановлено: не менее %d / %d матчей" if partial else "Допуск: %d / %d матчей")%[played,L.MIN_MATCHES],13,MUTED,true)
		meter(ui,personal,100.0*played/L.MIN_MATCHES,accent)
	elif live and rank>10 and rows.size()>=10:
		var target:=int(rows[9]["elo"])+1
		label(ui,personal,"Чтобы обойти 10-е место: %d ELO"%maxi(0,target-own_elo),13,MUTED,true)
		label(ui,personal,"Цель: %d ELO"%target,14,R.AMBER,true)
	elif live and rank>0:
		label(ui,personal,"Ты в глобальном топ-10. Удержи позицию!" if worldwide else "Ты в призовой зоне. Удержи позицию!",13,GOLD,true)
		if rank>1 and rank<=rows.size():
			label(ui,personal,"До места выше: %d ELO"%maxi(1,int(rows[rank-2]["elo"])+1-own_elo),14,R.AMBER)
		if rows.size()>10:
			label(ui,personal,"Запас над 11-м местом: %d ELO"%maxi(0,own_elo-int(rows[10]["elo"])),14,MUTED)
	elif live:
		label(ui,personal,"Сейчас игрок не допущен к зачёту.",14,GOLD)
	elif played>0 and rank==0:
		label(ui,personal,"Месяц завершён без допуска к зачёту.",14,MUTED)
	var prize_tint: Color=GOLD
	var prize:=panel(personal,FIELD.lerp(prize_tint,0.07),Color.TRANSPARENT,10,7)
	prize.add_theme_constant_override("separation",3)
	var payment:=row(prize,6)
	var description:=label(ui,payment,"Прогноз приза" if live else "Итоговый приз",15,prize_tint,true)
	description.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var amount:=label(ui,payment,cash(int(own.get("prize",0))) if live or own.has("prize") else "—",25,prize_tint,true)
	amount.autowrap_mode=TextServer.AUTOWRAP_OFF
	if live and rank>10:
		label(ui,prize,"Заверши месяц в топ-10, чтобы получить минимум $%d."%int(L.prizes(worldwide)[-1]),13,MUTED)
	elif live and rank>0 and rank<=10:
		label(ui,prize,"Прогноз. Окончательная выплата в конце месяца.",13,MUTED)
	elif not live and worldwide and pool==0:
		label(ui,prize,"Архивный месяц до введения денежных призов GLOBAL.",13,MUTED)

static func mode_note(ui,p: Control,worldwide: bool) -> void:
	var tint:=ORANGE
	var note:=panel(p,FIELD.lerp(tint,0.06),Color.TRANSPARENT,10,8)
	note.add_theme_constant_override("separation",4)
	var h:=row(note)
	var title:=label(ui,h,"GLOBAL   /   Общий" if worldwide else "OPEN   /   Открытый",15,tint,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var fund:=label(ui,h,cash(L.prize_pool(worldwide)),17,tint,true)
	fund.autowrap_mode=TextServer.AUTOWRAP_OFF
	label(ui,note,"За повышенные призы соревнуются все, включая профессионалов." if worldwide else "Соревнуйся с игроками без профессионального контракта.",14,TEXT)

static func rules_section(ui,p: Control,width: float,accent: Color) -> void:
	var rules:=panel(p)
	rules.add_theme_constant_override("separation",4)
	rules.name="MonthlyLadderRules"
	var rules_frame:=rules.get_parent() as PanelContainer
	rules_frame.size_flags_stretch_ratio=2.0
	section(ui,rules,Art.Mark.RULES,"Как устроен зачёт",accent)
	var details:=column(rules,8)
	var toggle:=R.button(rules,"Показать правила ▾",func():
		details.visible=not details.visible
		(rules.get_node("MonthlyRulesToggle") as Button).text="Скрыть правила ▴" if details.visible else "Показать правила ▾","MonthlyRulesToggle",178,32)
	toggle.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN;rules.move_child(toggle,1)
	details.hide()
	var comparison: BoxContainer=row(details,8) if width>=900 else column(details,6)
	mode_note(ui,comparison,false)
	mode_note(ui,comparison,true)
	var items: Array=[
		"Сыграй %d рейтинговых матчей за календарный месяц на основном аккаунте. Нужны завершённые матчи."%L.MIN_MATCHES,
		"Места определяет текущий ELO. При равенстве сравниваются ID аккаунтов. Победы не дают дополнительных очков.",
		"Профессиональный контракт закрывает доступ в OPEN, но не обнуляет результат в GLOBAL.",
		"Учитываются только реальные рейтинговые матчи. Твинки, бустинг, предыстория и заблокированные игроки исключены.",
		"В конце месяца топ-10 получает призы один раз. При допуске к обоим ладдерам можно получить оба приза.",
		"Первого числа зачёт обнуляется. ELO и архив результатов сохраняются."
	]
	for i in range(items.size()):
		var h:=row(details,9)
		var number:=cell(ui,h,"%02d"%(i+1),24,13,accent)
		number.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		var text:=label(ui,h,items[i],14,TEXT)
		text.size_flags_horizontal=Control.SIZE_EXPAND_FILL

static func archive_section(ui,p: Control,archive: Dictionary,key: int,current: int,live: bool,accent: Color) -> void:
	var history:=panel(p)
	history.name="MonthlyLadderHistory"
	section(ui,history,Art.Mark.HISTORY,"Архив месяцев",accent)
	label(ui,history,"Завершено месяцев: %d"%archive.size(),14,MUTED)
	if archive.is_empty():
		label(ui,history,"Здесь появятся результаты после завершения первого месяца.",14,MUTED)
	var archived_keys: Array=archive.keys()
	archived_keys.sort_custom(func(a,b):return int(a)>int(b))
	for archive_key in archived_keys.slice(0,3):
		var archived: Dictionary=archive[archive_key]
		var active:=int(archive_key)==key
		var month_card:=panel(history,Color("#29241f") if active else FIELD,Color("#77604b") if active else EDGE,9,7)
		month_card.add_theme_constant_override("separation",1)
		var line:=row(month_card,5)
		var month_button:=R.button(line,month_name(ui,int(archive_key))+"  ›",func(): _change_month(ui,int(archive_key)),"MonthlyArchive"+str(archive_key),105,28,"header")
		month_button.alignment=HORIZONTAL_ALIGNMENT_LEFT;month_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		month_button.add_theme_font_override("font",BOLD)
		month_button.add_theme_color_override("font_color",R.AMBER if active else TEXT)
		month_button.tooltip_text="Открыть итоги: "+month_name(ui,int(archive_key))
		var paid:=cell(ui,line,cash(int(archived.paid)) if archived.has("paid") else "—",74,15,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		paid.tooltip_text="Фактически выплачено за месяц"
		var top: Array=archived.get("top",[])
		if not top.is_empty():
			var champion:Dictionary=top[0]
			label(ui,month_card,"Победитель: "+str(champion.get("name","—"))+(" · %d ELO"%int(champion.elo) if champion.has("elo") else ""),12,MUTED)
		else:label(ui,month_card,"Нет допущенных игроков",12,MUTED)
	rule(history)
	var previous: Dictionary=archive.get(str(current-1),{})
	var last: Dictionary=previous.get("own",{})
	label(ui,history,"Прошлый месяц: #%d · %s"%[int(last["rank"]),cash(int(last.get("prize",0)))] if int(last.get("rank",0))>0 else "В прошлом месяце вне зачёта" if not last.is_empty() else "Нет личного результата за прошлый месяц",14,MUTED)
	if not previous.is_empty():
		var archive_button: Button=ui._button("Прошлый месяц",func():
			ui.set_meta("monthly_ladder_month",current-1)
			ui.set_meta("monthly_ladder_page",0)
			ui._show_page("FACEIT_MONTHLY"),false)
		archive_button.disabled=key==current-1
		action_skin(archive_button,accent)
		history.add_child(archive_button)
	if not live:
		var back: Button=ui._button("К текущему ладдеру",func():
			ui.set_meta("monthly_ladder_month",0)
			ui.set_meta("monthly_ladder_page",0)
			ui._show_page("FACEIT_MONTHLY"),true)
		back.name="MonthlyCurrent"
		action_skin(back,accent,true)
		history.add_child(back)

static func build(ui) -> void:
	var c: Dictionary=ui.career
	var s:=L.state(c)
	var day:=int(c["day"])
	var current:=L.month(day)
	var worldwide:=bool(ui.get_meta("monthly_ladder_global",false))
	var archive: Dictionary=s["global_archive" if worldwide else "archive"]
	var months: Dictionary=s["global_months" if worldwide else "months"]
	var key:=int(ui.get_meta("monthly_ladder_month",0))
	if key==0 or key==current or not archive.has(str(key)):
		key=current
		ui.set_meta("monthly_ladder_month",0)
	var live:=key==current
	var snapshot: Dictionary=archive.get(str(key),{})
	var available: Array=[]
	var rows: Array=L.standings(c,current,day,worldwide,available) if live else snapshot.get("top",[])
	if not live and snapshot.has("entries"):
		rows=snapshot["entries"].filter(func(entry):return int(entry.get("rank",0))>0)
	if not live:
		available=snapshot.get("entries",snapshot.get("top",[])).duplicate(true)
	elif worldwide and bool(s["global_partial"].get(str(key),false)):
		# Partial-search annotations must not mutate the board rows.
		available=available.duplicate(true)
	if not live and not snapshot.has("entries") and not snapshot.get("own",{}).is_empty() and not available.any(func(entry):return entry.get("id","")=="you"):
		available.append(snapshot["own"].duplicate(true))
	var own: Dictionary=months.get(str(current),{}).get("you",{}).duplicate() if live else snapshot.get("own",{})
	var partial: bool=bool(s["global_partial"].get(str(key),false)) if live and worldwide else bool(snapshot.get("partial",false))
	if live:
		for entry in available:
			if entry["id"]=="you": own=entry; break
	if partial:
		for entry in available: entry["partial"]=true
	var width:=Layout.content_width(ui)-Layout.GUTTER
	var split:=Layout.two_columns(width)
	var board_width:=Layout.board_width(width)
	var side_width:=Layout.side_width(width)
	var eligible:=rows.size() if live else int(snapshot.get("eligible",rows.size()))
	var pool:=L.prize_pool(worldwide) if live else int(snapshot.get("pool",0 if worldwide else L.prize_pool(false)))
	var choices: Array=[current]
	for k in archive:
		if int(k)!=current: choices.append(int(k))
	choices.sort()
	choices.reverse()
	var picker:=OptionButton.new()
	picker.name="MonthlyLadderMonth"
	for k in choices: picker.add_item(month_name(ui,int(k))+(" · АКТИВНЫЙ" if int(k)==current else ""))
	picker.select(choices.find(key))
	picker.item_selected.connect(func(i: int):
		ui.set_meta("monthly_ladder_month",0 if int(choices[i])==current else int(choices[i]))
		ui.set_meta("monthly_ladder_page",0)
		ui._show_page("FACEIT_MONTHLY"))
	var legacy: bool=not live and snapshot.get("ranking","")!="elo"
	# Preserve the neighboring ranking's gutter and scope. The shell still owns
	# keyboard navigation, global search, account switching and back history.
	var gutter:=MarginContainer.new();R.exact(gutter);gutter.name="MonthlyRanking"
	gutter.size_flags_horizontal=Control.SIZE_EXPAND_FILL;ui.page_container.add_child(gutter)
	for side in ["left","right"]:gutter.add_theme_constant_override("margin_"+side,13)
	var main:=column(gutter,9)
	var context:=R.Kit.ClubBadge.ui_context(ui.career)
	Overview.build(ui,main,width,key,day,live,worldwide,pool,snapshot,rows,eligible,legacy,picker,context)
	var body:BoxContainer=row(main,10) if split else column(main,9)
	var left:=column(body,8)
	var right:=column(body,8)
	if split:left.size_flags_stretch_ratio=Layout.BOARD_SHARE;right.size_flags_stretch_ratio=1.0-Layout.BOARD_SHARE
	if legacy:label(ui,left,"Архив по старым правилам зачёта. Места и выплаты сохранены.",14,GOLD)
	if partial:label(ui,left,"Восстановлено из сохранённых реальных матчей. Часть старых матчей могла не сохраниться.",14,GOLD)
	if worldwide and archive.size()<s["archive"].size():label(ui,left,"Архив GLOBAL ведётся с этого обновления; старые итоги OPEN сохранены.",13,MUTED)
	var table:=Table.new();panel(left,PANEL,EDGE,14,11).add_child(table)
	table.setup(ui,rows,available,context,live,legacy,board_width-28.0)
	if not legacy:label(ui,left,"Официальные места — по ELO, при равенстве — по ID аккаунта. Сортировка таблицы не меняет места и призы.",12,MUTED)
	personal_result(ui,right,own,rows,day,worldwide,live,partial,pool,side_width)
	archive_section(ui,right,archive,key,current,live,ORANGE)
	rules_section(ui,left if split else main,board_width,ORANGE)

