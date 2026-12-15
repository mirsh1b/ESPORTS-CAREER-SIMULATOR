extends RefCounted

# A separate inbox above the public catalogue; the existing search/filter
# widgets and counts describe OTHER parties only. This UI never rolls a reply.
const Captain = preload("res://scripts/faceit_party_recruitment.gd")
const Recent = preload("res://scripts/faceit_recent_stats.gd")
const Levels = preload("res://scripts/faceit_level_badge.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Art = preload("res://scripts/visual_assets.gd")
const PAGE := 5
const INK := Color("#f3f3f3")
const MUTED := Color("#b6b6b6")
const ORANGE := Color("#ff803f")
const GREEN := Color("#82d7a1")
const RED := Color("#f28a85")

static func install(ui,view) -> void:
	var post:=Captain.current(ui)
	if not post.is_empty():
		view.own_target=int(post["target"])
		post["view"]=weakref(view)
	# A solo captain with an active post has no party_ids yet. Expose only
	# the public criteria; never copy applicant tickets into the catalogue.
	view.own_advert=func():
		var live:=Captain.current(ui)
		return {} if live.is_empty() else {"role":live["role"],"radius":live["radius"],"target":live["target"]}
	view.captain_builder=func(finder,side,inbox): _build(ui,finder,side,inbox)

static func _flow(parent: Control,gap: int=7) -> HFlowContainer:
	var flow:=HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",gap)
	flow.add_theme_constant_override("v_separation",5)
	flow.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(flow)
	return flow

static func _note(view,parent: Control,message: String,tint: Color=MUTED) -> void:
	var text: Label=view._label(parent,message,13,tint)
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

static func _draft(ui) -> Dictionary:
	var owner_key:=Captain.captain(ui)
	var draft: Dictionary=ui.get_meta(Captain.DraftKey,{})
	if draft.get("captain")!=owner_key:
		draft={"captain":owner_key,"target":2,"role":"","radius":0,"pause":false}
		ui.set_meta(Captain.DraftKey,draft)
	if not ui.party_ids.is_empty(): draft["target"]=3
	return draft

static func _on_page(ui,view) -> bool:
	return is_instance_valid(ui) and is_instance_valid(view) and view.is_inside_tree() and not view.is_queued_for_deletion() and ui.active_page=="FACEIT" and ui.faceit_tab=="LFG" and ui.faceit_workspace and not ui.faceit_login_required and not ui._showing_faceit_archive()

# A UI action may yield while a clock segment commits. Check the original
# captain, roster, post and ticket again on the far side of the boundary.
static func _act(ui,view,action: String,scope: Array,post: Dictionary,request: Dictionary={}) -> void:
	if not _on_page(ui,view) or view.controls_locked or view.join_pending or view.captain_pending or Captain.locked(ui): return
	if scope!=[Captain.captain(ui),Captain.roster(ui)]: return
	view.captain_pending=true
	var running: bool=ui.clock_running
	var frame: int=ui.clock_input_frame
	var draft: Dictionary=_draft(ui).duplicate() if action=="OPEN" else {}
	var ready: bool=await ui._await_player_boundary()
	if is_instance_valid(view): view.captain_pending=false
	if not ready or not is_instance_valid(ui): return
	if running and frame==ui.clock_input_frame and not Captain.locked(ui) and scope[0]==Captain.captain(ui):
		ui.clock_running=true
	if not _on_page(ui,view) or Captain.locked(ui) or ui.clock_step_active or view.join_pending: return
	var current:=Captain.current(ui)
	var error:=""
	var message:=""
	if scope!=[Captain.captain(ui),Captain.roster(ui)] or not ui._faceit_can_resume():
		error="Состав или аккаунт изменился. Проверь свою пати."
	elif action=="OPEN":
		error=Captain.publish(ui,int(draft["target"]),str(draft["role"]),int(draft["radius"]),bool(draft["pause"]))
		message="Набор открыт. Заявки поступают, пока идёт игровое время."
	elif current.is_empty() or not is_same(current,post):
		error="Набор уже завершён."
	elif action=="CLOSE":
		Captain.stop(ui)
		message="Набор закрыт. Состав пати не изменился."
	elif not is_same(current["requests"].get(request["id"]),request):
		error="Эта заявка уже закрыта."
	elif action=="PROFILE":
		if not Captain.applicant(ui,request).is_empty():
			view.profile_requested.emit(str(request["id"]))
			return
		error="Этот отклик устарел."
	elif action in ["ACCEPT","DECLINE"]:
		var accept: bool=action=="ACCEPT"
		error=Captain.decide(ui,current,request,accept)
		if error.is_empty() and accept:
			ui.social_notice="Игрок принят в пати."
			ui._save_faceit_social()
			return
		message="Заявка отклонена."
	var live:=Captain.current(ui)
	view.own_target=int(live.get("target",Captain.Rules.MAX_PARTY_SIZE))
	if not live.is_empty(): live["view"]=weakref(view)
	view.show_notice(message if error.is_empty() else error,error.is_empty())
	view._render()

static func _controls(ui,view,side: VBoxContainer,post: Dictionary,scope: Array) -> void:
	if not ui.npc_party_host.is_empty(): return
	var panel: VBoxContainer=view._box(side,Color("#241e1a"),Color("#67402c"),9)
	panel.name="FaceitCaptainControls"
	var disabled: bool=view.controls_locked or view.join_pending or view.captain_pending
	if not post.is_empty():
		view._label(panel,"ТЫ КАПИТАН    /    НАБОР ОТКРЫТ",12,GREEN,true)
		var criteria:=_criteria(post)
		_note(view,panel,criteria,INK)
		_note(view,panel,"Закрытие набора уберёт заявки, но не распустит пати.")
		var close: Button=view._button(panel,"Закрыть набор",func(): _act(ui,view,"CLOSE",scope,post))
		close.name="FaceitCaptainClose"
		close.disabled=disabled
		return
	var unavailable:=Captain.host_reason(ui)
	if not unavailable.is_empty():
		_note(view,panel,unavailable)
		return
	view._label(panel,"СВОЙ НАБОР    /    ТЫ КАПИТАН",12,ORANGE,true)
	var draft:=_draft(ui)
	var options:=_flow(panel)
	var format: OptionButton=view._select(options,"ФОРМАТ",["Дуо","Трио"],86)
	format.name="FaceitCaptainFormat"
	format.set_item_disabled(0,not ui.party_ids.is_empty())
	format.select(int(draft["target"])-2)
	format.item_selected.connect(func(i: int): draft["target"]=i+2)
	var roles:=["Любая"]
	roles.append_array(Captain.LFG.ROLES)
	var role: OptionButton=view._select(options,"КОГО ИЩУ",roles,115)
	role.name="FaceitCaptainRole"
	role.select(maxi(0,roles.find(draft["role"])))
	role.item_selected.connect(func(i: int): draft["role"]="" if i==0 else roles[i])
	var band: OptionButton=view._select(panel,"РАЗНИЦА С МОИМ ELO",["Правила FACEIT","Не более 200","Не более 500"],120)
	band.name="FaceitCaptainElo"
	band.select(maxi(0,Captain.RANGES.find(draft["radius"])))
	band.item_selected.connect(func(i: int): draft["radius"]=Captain.RANGES[i])
	var pause:=CheckBox.new()
	pause.name="FaceitCaptainPause"
	pause.text="Пауза при заявке"
	pause.tooltip_text="Остановить игровое время при новом отклике, только пока открыт «Поиск пати». Удобно на MAX."
	pause.add_theme_font_size_override("font_size",14)
	pause.set_pressed_no_signal(bool(draft["pause"]))
	pause.toggled.connect(func(on: bool): draft["pause"]=on)
	panel.add_child(pause)
	var create: Button=view._button(panel,"Создать пати" if ui.party_ids.is_empty() else "Открыть набор",func(): _act(ui,view,"OPEN",scope,{}),true)
	create.name="FaceitCaptainOpen"
	for control in [format,role,band,pause,create]: control.disabled=disabled
	_note(view,panel,"Принимаешь заявки сам. Поиск матча не начнётся автоматически.")

static func _criteria(post: Dictionary) -> String:
	var mode:="Дуо" if int(post["target"])==2 else "Трио"
	var role:=str(post["role"]) if not str(post["role"]).is_empty() else "любая роль"
	var radius:="по правилам FACEIT" if int(post["radius"])==0 else "±%d ELO"%int(post["radius"])
	return "%s   ·   %s   ·   %s"%[mode,role,radius]

static func _switch(ui,view,post: Dictionary,id: String,page: int) -> void:
	if not _on_page(ui,view) or not is_same(Captain.current(ui),post) or not post["requests"].has(id): return
	post["selected"]=id
	post["pick"]=false
	post["page"]=page
	view._refresh_captain_inbox()

static func _build(ui,view,side: VBoxContainer,inbox: VBoxContainer) -> void:
	var scope:=[Captain.captain(ui),Captain.roster(ui)]
	var post:=Captain.current(ui)
	if side!=null: _controls(ui,view,side,post,scope)
	inbox.visible=not post.is_empty()
	if post.is_empty():
		if inbox.has_meta("captain_revision"): inbox.remove_meta("captain_revision")
		if inbox.get_child_count()>0: view._clear(inbox)
		return
	# Typing in the public directory must not recreate the selected report.
	var candidates: Dictionary={}
	var revision: Array=[post["posted"],post["target"],post["role"],post["radius"],post["pause"],post["expired"],scope,view.controls_locked,view.join_pending,view.captain_pending]
	for key in post["requests"]:
		var request: Dictionary=post["requests"][key]
		var profile:=Captain.applicant(ui,request)
		if profile.is_empty(): continue
		candidates[key]=profile
		revision.append([key,request["uid"],request["sent"],profile["name"]])
	var selected:=str(post["selected"])
	if candidates.is_empty():
		post["pick"]=false
	elif not candidates.has(selected):
		if not selected.is_empty(): post["pick"]=true
		selected="" if bool(post["pick"]) else str(candidates.keys()[0])
		post["selected"]=selected
		post["page"]=0
	revision.append([selected,post["page"]])
	if inbox.get_meta("captain_revision",[])==revision: return
	inbox.set_meta("captain_revision",revision)
	view._clear(inbox)
	var board: VBoxContainer=view._box(inbox,Color("#1a1b1b"),Color("#584132"),12)
	board.name="FaceitCaptainInbox"
	var header:=_flow(board,14)
	view._label(header,"Заявки в мою пати   ·   %d"%candidates.size(),19,INK,true)
	view._label(header,_criteria(post),14,ORANGE,true)
	if bool(post["pause"]): view._label(header,"Пауза при заявке",13,GREEN)
	if candidates.is_empty():
		var empty:="Пока нет откликов. Подходящие игроки могут откликнуться из очереди FACEIT."
		if int(post["expired"])>0: empty="Прошлые заявки уже недоступны. Ищем новых напарников."
		_note(view,board,empty+" На паузе новые заявки не приходят.")
		return
	if candidates.size()>1 or selected.is_empty():
		var tabs:=_flow(board)
		for key in candidates:
			var id:=str(key)
			var p: Dictionary=candidates[id]
			var chip: Button=view._button(tabs,"%s   ·   %d"%[str(p["name"]),int(p["elo"])],func(): _switch(ui,view,post,id,0),id==selected)
			chip.clip_text=true
			chip.tooltip_text=str(p["name"])+"  ·  "+str(p["elo"])+" ELO"
			chip.custom_minimum_size=Vector2(152,29)
			chip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			chip.disabled=view.join_pending or view.captain_pending
	if not candidates.has(selected):
		_note(view,board,"Предыдущая заявка закрыта. Выбери, чей отклик посмотреть.")
		return
	_details(ui,view,board,post,post["requests"][selected],candidates[selected],scope)

static func _details(ui,view,board: VBoxContainer,post: Dictionary,request: Dictionary,p: Dictionary,scope: Array) -> void:
	var id:=str(request["id"])
	var elo:=int(p["elo"])
	var actions:=_flow(board)
	var identity:=HBoxContainer.new()
	identity.add_theme_constant_override("separation",8)
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.add_child(identity)
	view._image(identity,Art.account_avatar(ui.career,id),44)
	var names:=VBoxContainer.new()
	names.add_theme_constant_override("separation",1)
	names.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.add_child(names)
	var nick: Label=view._label(names,str(p["name"]),18,INK,true)
	nick.custom_minimum_size.x=168
	nick.clip_text=true
	nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	nick.tooltip_text=str(p["name"])
	nick.mouse_filter=Control.MOUSE_FILTER_PASS
	var strip:=HBoxContainer.new()
	strip.add_theme_constant_override("separation",6)
	names.add_child(strip)
	view._image(strip,Levels.texture(elo),20)
	view._label(strip,"Ур. %d  ·  %d ELO"%[Levels.level(elo),elo],14,INK,true)
	var role:=str(request["role"])
	view._label(strip,role if not role.is_empty() else "—",13,view._role_color(role),true)
	var profile: Button=view._button(actions,"Профиль ↗",func(): _act(ui,view,"PROFILE",scope,post,request))
	var reject: Button=view._button(actions,"Отклонить",func(): _act(ui,view,"DECLINE",scope,post,request))
	var accept: Button=view._button(actions,"Принять",func(): _act(ui,view,"ACCEPT",scope,post,request),true)
	profile.name="FaceitCaptainProfile"
	reject.name="FaceitCaptainDecline"
	accept.name="FaceitCaptainAccept"
	for b in [profile,reject,accept]:
		b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		b.disabled=view.controls_locked or view.captain_pending or view.join_pending
	var until:=int(request["expires"])
	var at:=Calendar.clock_text(posmod(until,1440))
	if floori(float(until)/1440.0)>floori(float(request["sent"])/1440.0):
		at+=" "+Calendar.date_text(1+floori(float(until)/1440.0))
	_note(view,board,"Решение до %s по игровому времени. Если игрок найдёт матч, заявка исчезнет раньше."%at)
	# Only the selected, still-public ticket pays for its bounded history.
	# Keep sanitized numbers and text, not the person's profile or owner data.
	if not request.has("report"): request["report"]=_report(p)
	var report: Dictionary=request["report"]
	if report["rows"].is_empty():
		_note(view,board,"Нет сохранённых матчей FACEIT. AVG и K/D пока неизвестны.")
		return
	var metrics:=_flow(board,6)
	for metric in report["metrics"]:
		var panel: VBoxContainer=view._box(metrics,Color("#242526"),Color("#333536"),7)
		(panel.get_parent() as Control).custom_minimum_size.x=73
		panel.add_theme_constant_override("separation",2)
		view._label(panel,metric[0],12,MUTED,true)
		view._label(panel,metric[1],17,ORANGE if metric[0] in ["AVG","K/D"] else INK,true)
	_history(ui,view,board,post,id,report)

static func _report(p: Dictionary) -> Dictionary:
	var recent:=Recent.stats(p)
	var rows: Array=[]
	var wins_known:=true
	var hs_known:=true
	var history: Array=p.get("history",[]) if p.get("history") is Array else []
	# Mirror the same last-20 evidence checks as FaceitRecentStats. A missing
	# headshot count or outcome is unknown, not zero or a loss.
	for i in range(history.size()-1,maxi(-1,history.size()-21),-1):
		var raw: Variant=history[i]
		if not raw is Dictionary: continue
		var m: Dictionary=raw
		if not Recent._valid_counter(m.get("kills")) or not Recent._valid_counter(m.get("deaths")): continue
		var k:=int(m["kills"])
		var d:=int(m["deaths"])
		var rounds:=int(m["rounds"]) if Recent._valid_counter(m.get("rounds")) else 0
		if rounds>0 and (d>rounds or k>rounds*5): continue
		var assists:=str(int(m["assists"])) if Recent._valid_counter(m.get("assists")) else "—"
		var won: Variant=m.get("won")
		if not won is bool: wins_known=false
		var hs:="—"
		if k>0:
			if Recent._valid_counter(m.get("headshots")) and int(m["headshots"])<=k:
				hs="%d%%"%roundi(100.0*float(m["headshots"])/float(k))
			else: hs_known=false
		var day:=int(m["day"]) if Recent._valid_counter(m.get("day")) else 0
		var date:=Calendar.date_text(day) if day>0 else ("Архив" if m.has("prehistory_id") or bool(m.get("generated_history",false)) else "—")
		var arena:=str(m["map"]).strip_edges() if m.get("map") is String else ""
		var score:=str(m["score"]).strip_edges() if m.get("score") is String else ""
		var rating: Variant=m.get("rating")
		var printed:="%.2f"%float(rating) if (rating is float or rating is int) and is_finite(float(rating)) and float(rating)>=0.0 else "—"
		var delta: Variant=Recent.last_match_delta(m)
		var outcome:="—"
		if won is bool: outcome="В" if bool(won) else "П"
		rows.append([date,arena if not arena.is_empty() else "—",outcome+"   "+(score if not score.is_empty() else "—"),
			"%d / %d / %s"%[k,d,assists],hs,printed,"%+d"%int(delta) if delta is int else "—"])
	var metrics: Array=[
		["AVG","%.1f"%float(recent["avg_kills"]) if int(recent["count"])>0 else "—"],
		["K/D","%.2f"%float(recent["kd"]) if bool(recent["kd_available"]) else "—"],
		["Победы","%.0f%%"%float(recent["winrate"]) if wins_known and int(recent["count"])>0 else "—"],
		["HS","%.0f%%"%float(recent["hs"]) if hs_known and int(recent["kills"])>0 else "—"],
		["ADR","%.1f"%float(recent["adr"]) if float(recent["adr"])>=0.0 else "—"],
		["K/R","%.2f"%float(recent["kr"]) if bool(recent["kr_available"]) else "—"],
		["Рейтинг","%.2f"%float(recent["rating"]) if float(recent["rating"])>=0.0 else "—"]]
	return {"rows":rows,"metrics":metrics}

static func _history(ui,view,board: VBoxContainer,post: Dictionary,id: String,report: Dictionary) -> void:
	var rows: Array=report["rows"]
	var pages:=ceili(float(rows.size())/float(PAGE))
	var page:=clampi(int(post["page"]),0,pages-1)
	var start:=page*PAGE
	var stop:=mini(start+PAGE,rows.size())
	var head:=_flow(board)
	var heading: Label=view._label(head,"ПОСЛЕДНИЕ МАТЧИ   ·   %d–%d из %d"%[start+1,stop,rows.size()],13,MUTED,true)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var form:=HBoxContainer.new()
	form.add_theme_constant_override("separation",3)
	form.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	head.add_child(form)
	for i in range(mini(5,rows.size())):
		var result:=str(rows[i][2]).left(1)
		var ink:=GREEN if result=="В" else (RED if result=="П" else MUTED)
		var mark: Label=view._label(form,result,12,ink,true)
		mark.add_theme_stylebox_override("normal",view._skin(Color(ink,0.10),Color(ink,0.18),4))
		mark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		mark.custom_minimum_size.x=23
		mark.mouse_filter=Control.MOUSE_FILTER_PASS
		mark.tooltip_text="Последние результаты, новые слева\n%s · %s · %s"%[rows[i][0],rows[i][1],rows[i][2]]
	if pages>1:
		var newer: Button=view._button(head,"‹ Новее",func(): _switch(ui,view,post,id,page-1))
		var older: Button=view._button(head,"Старее ›",func(): _switch(ui,view,post,id,page+1))
		newer.disabled=page==0
		older.disabled=page+1==pages
		for b in [newer,older]:
			b.custom_minimum_size.y=26
			b.add_theme_font_size_override("font_size",13)
	var grid:=GridContainer.new()
	grid.name="FaceitCaptainRecentMatches"
	grid.columns=7
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",5)
	var table:=ScrollContainer.new()
	table.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	table.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	board.add_child(table)
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	table.add_child(grid)
	var labels:=["Дата","Карта","Счёт","K / D / A","HS","Рейтинг","Δ ELO"]
	for i in range(start-1,stop):
		var title: bool=i<start
		var cells: Array=labels if title else rows[i]
		for column in range(cells.size()):
			var value:=str(cells[column])
			var tint:=MUTED if title or value=="—" else INK
			if not title and column==2:
				tint=GREEN if value.begins_with("В") else (RED if value.begins_with("П") else MUTED)
			if not title and column==6 and value!="—" and value!="+0":
				tint=GREEN if value.begins_with("+") else RED
			var item: Label=view._label(grid,value,12 if title else 14,tint,title or column==2)
			item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			if column>=3: item.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			if column==1:
				item.custom_minimum_size.x=65
				item.clip_text=true
				item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
				item.tooltip_text=value
				item.mouse_filter=Control.MOUSE_FILTER_PASS
	_note(view,board,"AVG — средние фраги за карту. Статистика по последним матчам FACEIT, до 20 карт.")
