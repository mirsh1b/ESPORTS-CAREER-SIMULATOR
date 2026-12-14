extends "res://scripts/career_modal.gd"

# Owner-only view. No scouting, contact writes, scheduling or archive reads.
# Changing the club or the tab rebuilds only this small modal's details.
const Desk = preload("res://scripts/club_scout_record.gd")
const Staff = preload("res://scripts/club_scout_staff.gd")
const V = preload("res://scripts/identity_career_visuals.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Consent = preload("res://scripts/link_faceit_connections.gd")

var host
var career: Dictionary
var selected: String
var selector: OptionButton
var intro: VBoxContainer
var detail: VBoxContainer
var pages: Array[Button]=[]
var contact: Button

static func open(ui,tag: String="") -> void:
	if not is_instance_valid(ui) or ui.career.is_empty() or ui.faceit_workspace: return
	if ui.match_busy or ui.activity_busy or ui.planner_running or ui.dm_waiting or ui.room_open or ui.role_selecting: return
	if ui.get_node_or_null("ScoutCase")!=null: return
	var modal=load("res://scripts/club_scout_case.gd").new()
	modal.name="ScoutCase"
	modal.host=ui
	modal.career=ui.career
	modal.selected=tag
	modal.eyebrow_text="КАРЬЕРА    /    ЛИЧНЫЕ ОТЧЁТЫ"
	modal.heading_text="Интерес клубов"
	modal.desired_size=Vector2(920,785)
	modal.canceled.connect(modal.queue_free)
	modal.confirmed.connect(modal.queue_free)
	ui.add_child(modal)
	modal.popup_centered()

func _show_contact() -> void:
	if not is_instance_valid(host) or not is_same(career,host.career) or not Staff.STAFF.has(selected): return
	var id:=Staff.PREFIX+selected
	if Consent._link_restricted(career,"you",id): return
	_confirm()
	load("res://scripts/club_scout_profile.gd").open(host,id)

func _build_content() -> void:
	_safe_button=action("Закрыть","secondary",_cancel)
	_actions.add_child(_safe_button)
	contact=action("Скаут в LINK","primary",_show_contact)
	_actions.add_child(contact)
	var s:=Desk._dict(career.get("pro_career"))
	var items: Array=[]
	for tag in Staff.STAFF:
		var fit:=Desk.note(s,str(tag))
		if fit.is_empty() or int(fit["day"])>int(career.get("day",1)): continue
		var state:=Desk.status(career,str(tag),fit)
		var priority:=2 if bool(state["live"]) else (1 if state["key"]=="SHORT" else 0)
		items.append({"tag":tag,"day":int(fit["day"]),"title":state["title"],"priority":priority})
	if items.is_empty():
		contact.hide()
		_body.add_child(caption("Личных отчётов пока нет",22,INK,true))
		_body.add_child(caption("Клубы сравнивают кандидатов, когда пройден допуск. Смотри требования своего тира в «Прогрессе и репутации». Для оценки нужна подтверждённая карта FACEIT с основного аккаунта или официальный матч не старше 28 дней. Предыстория, тренировки и незавершённые матчи не засчитываются.",17,MUTED))
		if Desk._day(s.get("next_scout"))>int(career.get("day",1)):
			_body.add_child(caption("Ближайшая плановая проверка допуска: "+Desk.date(int(s["next_scout"]))+". Это не гарантия приглашения.",16,INK))
		_body.add_child(caption("Контакт со скаутом не ускоряет отбор. Уже полученные приглашения и предложения остаются в почте.",16,BLUE))
		return
	items.sort_custom(func(a,b):
		if a["priority"]!=b["priority"]: return int(a["priority"])>int(b["priority"])
		if a["day"]!=b["day"]: return int(a["day"])>int(b["day"])
		return str(a["tag"])<str(b["tag"]))
	selector=OptionButton.new()
	selector.name="ScoutCaseSelector"
	selector.fit_to_longest_item=false
	selector.clip_text=true
	selector.custom_minimum_size.y=42
	selector.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	selector.add_theme_font_size_override("font_size",17)
	selector.get_popup().max_size=Vector2i(0,420)
	selector.get_popup().add_theme_font_size_override("font_size",16)
	_body.add_child(selector)
	_focus_buttons.append(selector)
	var first:=0
	for i in range(items.size()):
		var item: Dictionary=items[i]
		var tag:=str(item["tag"])
		if tag==selected: first=i
		selector.add_item("%s   ·   %s   ·   %s"%[Staff.Data.club_display_name(tag),item["title"],Desk.date(int(item["day"]))])
		selector.set_item_metadata(i,tag)
	selector.select(first)
	selector.item_selected.connect(_choose)
	intro=VBoxContainer.new()
	intro.add_theme_constant_override("separation",6)
	_body.add_child(intro)
	var navigation:=V.flow(_body)
	for i in range(4):
		var b:=action("","secondary",_select.bind(i))
		b.custom_minimum_size=Vector2(146,39)
		b.add_theme_font_size_override("font_size",16)
		b.toggle_mode=true
		pages.append(b)
		navigation.add_child(b)
	detail=VBoxContainer.new()
	detail.add_theme_constant_override("separation",10)
	_body.add_child(detail)
	_choose(first)

func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _card(parent: Control,accent: Color) -> VBoxContainer:
	var panel:=PanelContainer.new()
	var frame:=V.skin(Color("#18283a"),EDGE,8)
	frame.border_width_left=3
	frame.border_color=accent
	panel.add_theme_stylebox_override("panel",frame)
	parent.add_child(panel)
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",5)
	panel.add_child(box)
	return box

func _choose(index: int) -> void:
	if not is_instance_valid(host) or not is_same(career,host.career): return
	selected=str(selector.get_item_metadata(index))
	var p:=Staff.for_club(selected)
	var fit:=Desk.note(Desk._dict(career.get("pro_career")),selected)
	_clear(intro)
	if p.is_empty() or fit.is_empty():
		_cancel()
		return
	contact.disabled=Consent._link_restricted(career,"you",str(p["id"]))
	contact.tooltip_text="Контакт недоступен" if contact.disabled else "Открыть профиль скаута в LINK"
	var state:=Desk.status(career,selected,fit)
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",12)
	intro.add_child(line)
	line.add_child(Art.view(Art.logo(selected),Vector2(45,45)))
	var titles:=VBoxContainer.new()
	titles.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_child(titles)
	var source:=str(Desk.SOURCES.get(fit.get("source",""),"Оценка клуба"))
	titles.add_child(caption("%s   /   %s"%[p["name"],p["job"]],18,INK,true))
	var meta:=PackedStringArray([source,Desk.date(int(fit["day"]))])
	if fit.has("tier"): meta.append(str(fit["tier"]))
	meta.append(Desk.role_name(str(fit.get("role",""))))
	titles.add_child(caption("   ·   ".join(meta),15,MUTED))
	var tint:=GREEN if bool(state["live"]) else (BLUE if state["key"]=="SHORT" else MUTED)
	var active:=_card(intro,tint)
	active.add_child(caption("На %s   /   %s"%[Desk.date(int(career.get("day",1))),state["title"]],15,tint,true))
	active.add_child(caption(str(state["line"]),16,INK))
	var stale:=Desk.stale(career,selected,fit)
	if not stale.is_empty() and not str(state["line"]).contains(stale):
		active.add_child(caption("Оценка устарела. "+stale+" Ниже данные на дату разбора.",14,AMBER))
	var count:=int(fit.get("samples",0))
	var trial:=Desk._list(fit.get("review_maps")).size()
	var cards:=Desk.rows(Desk._dict(career.get("pro_career")),fit)
	var focus:=Desk.Method.subset(cards,fit)
	var names:=["Заключение","Все карты · %d"%count,"Фокус · %d"%focus.size(),"Просмотр · %d"%trial]
	for i in range(pages.size()):
		pages[i].text=names[i]
		pages[i].add_theme_color_override("font_pressed_color",BLUE)
		pages[i].add_theme_stylebox_override("pressed",surface(Color("#243e5c"),BLUE,9))
		pages[i].tooltip_text=names[i]
	pages[2].visible=fit.has("method") and not cards.is_empty()
	pages[2].tooltip_text="Только карты, повлиявшие на дополнительную проверку скаута"
	pages[3].visible=trial>0 or fit.has("trial_rating")
	_select(0)

func _select(page: int) -> void:
	if not is_instance_valid(host) or not is_same(career,host.career): return
	for i in range(pages.size()):
		pages[i].set_pressed_no_signal(i==page)
		pages[i].add_theme_color_override("font_color",BLUE if i==page else MUTED)
	_clear(detail)
	var s:=Desk._dict(career.get("pro_career"))
	var fit:=Desk.note(s,selected)
	if fit.is_empty(): return
	if page==0:
		_summary(fit)
	elif page==1:
		detail.add_child(caption(Desk.evidence(fit),16,INK,true))
		detail.add_child(caption("Учитываем до 20 карт FACEIT и до 16 официальных за последние 56 дней из доступных протоколов. Роль, счёт и рейтинг зафиксированы в матче. ELO соперников указан, если известны минимум три оценки.",14,MUTED))
		_matches(Desk.rows(s,fit),int(fit.get("samples",0)))
	elif page==2:
		var p:=Staff.for_club(selected)
		var focus:=Desk.Method.subset(Desk.rows(s,fit),fit)
		detail.add_child(caption(Desk.method(fit),17,INK,true))
		detail.add_child(caption(str(p["method_note"]),15,MUTED))
		if int(fit.get("method",-1))==8:
			detail.add_child(caption("Здесь все сыгранные матчи. Сначала считается среднее для каждой карты, затем среднее между разными картами.",14,BLUE))
		if not focus.is_empty(): _matches(focus,focus.size())
		elif int(fit.get("method_n",0))>0: detail.add_child(caption("Подробности проверки не сохранились.",14,AMBER))
	else:
		if fit.has("trial_rating"):
			detail.add_child(caption("Три карты   ·   побед: %d   ·   рейтинг %.2f"%[int(fit.get("trial_wins",0)),float(fit["trial_rating"])],17,BLUE,true))
		detail.add_child(caption("Просмотр оценивается отдельно. Эти игры не прибавлены повторно к официальной статистике.",15,MUTED))
		_matches(Desk._list(fit.get("review_maps")),3 if fit.has("trial_rating") else 0)
	_body.get_parent().set_deferred("scroll_vertical",0)

func _summary(fit: Dictionary) -> void:
	var p:=Staff.for_club(selected)
	var metrics:=V.flow(detail)
	var count:=int(fit.get("samples",0))
	V.tile(metrics,"Карт",str(count),INK,98)
	V.tile(metrics,"Официальных",str(fit.get("pro",0)),GREEN,130)
	V.tile(metrics,"На роли",str(fit.get("on_role","—")),BLUE,118)
	V.tile(metrics,"Рейтинг","%.2f"%float(fit.get("rating",0)) if count>0 else "—",INK,112)
	var elo:=int(fit.get("opposition",0))
	V.tile(metrics,"Соперники","%d ELO"%elo if elo>0 else "—",AMBER,150)
	var decision:=_card(detail,BLUE)
	decision.add_child(caption("На дату отбора",14,BLUE,true))
	decision.add_child(caption(str(fit.get("reason","Причина не сохранена.")),17,INK))
	if fit.get("source")=="TRIAL" and Desk.SOURCES.has(fit.get("entry_source","")) and int(fit.get("entry_day",0))>0:
		decision.add_child(caption("До просмотра: %s, %s."%[Desk.SOURCES[fit["entry_source"]],Desk.date(int(fit["entry_day"]))],15,MUTED))
	var field:=int(fit.get("field",0))
	var coverage:=int(fit.get("coverage",0))
	var competition:="В составе на этой позиции: %d."%coverage
	if field>0: competition+=" Среди %d сильнейших свободных кандидатов выше твоей оценки: %d."%[field,maxi(0,int(fit.get("place",1))-1)]
	decision.add_child(caption(competition,15,MUTED))
	if not fit.has("method"):
		detail.add_child(caption("Старый отчёт. Подробные данные по картам и методу тогда не сохранялись.",15,AMBER))
		return
	var before:=Desk.previous(fit)
	if not before.is_empty(): decision.add_child(caption(before,14,MUTED))
	var focus:=_card(detail,Color("#bfafff"))
	focus.add_child(caption("%s   /   %s"%[str(p["focus"]),str(p["method_title"])],15,Color("#d2c4ff"),true))
	focus.add_child(caption(str(p["method_note"]),16,INK))
	focus.add_child(caption(Desk.method(fit),15,MUTED))
	var reasons:=_card(detail,GREEN)
	reasons.add_child(caption("Что удалось увидеть",14,GREEN,true))
	reasons.add_child(caption(Desk.strength(fit),16,INK))
	reasons.add_child(caption("Сомнения",14,AMBER,true))
	reasons.add_child(caption(Desk.concern(fit),16,INK))
	reasons.add_child(caption("Совет скаута",14,BLUE,true))
	reasons.add_child(caption(Desk.advice(fit,p),16,INK))
	var comparison:=Desk.contrast(Desk.rows(Desk._dict(career.get("pro_career")),fit),fit)
	if not comparison.is_empty():
		reasons.add_child(caption("Две карты для разбора",14,BLUE,true))
		reasons.add_child(caption(comparison,16,INK))
	detail.add_child(caption("В среднем рейтинге официальная карта весит 1,6, рейтинговая — 1. Для расчёта рейтинг каждой карты берётся до 2,00. На вкладке карт он показан без ограничения. Общение в LINK не влияет на отбор.",13,MUTED))

func _matches(rows: Array,expected: int) -> void:
	if rows.is_empty():
		var reason:="Подходящих карт в этом разборе нет." if expected==0 else "Детальные карты этого разбора не сохранились. Сводка осталась на вкладке «Заключение»."
		detail.add_child(caption(reason,16,AMBER))
		return
	if expected>rows.size(): detail.add_child(caption("Сохранились не все протоколы этой серии.",14,AMBER))
	for item in rows.slice(0,36):
		if not Desk.card_valid(item): continue
		var box:=_card(detail,GREEN if bool(item.get("won",false)) else RED)
		box.add_child(caption(Desk.card_text(item),16,INK))
