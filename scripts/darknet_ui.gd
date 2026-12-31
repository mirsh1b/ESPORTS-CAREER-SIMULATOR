extends "res://scripts/darknet_ui/state.gd"

const DecisionUI = preload("res://scripts/decision_ui.gd")

var orders_controller := preload("res://scripts/darknet_ui/orders.gd").new(self)
var duo_controller := preload("res://scripts/darknet_ui/duo.gd").new(self)
var workers_controller := preload("res://scripts/darknet_ui/workers.gd").new(self)
var business_controller := preload("res://scripts/darknet_ui/business.gd").new(self)

func trn(ru: String,_en: String) -> String:
	return ru

func setup(ui: Control) -> void:
	host=ui
	c=host.career
	theme=platform_theme()
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",10)
	var memory: Dictionary=host.get_meta("darknet_view",{})
	section=str(memory.get("section","market"))
	if not section in Data.SECTIONS: section="market"
	selected=str(memory.get("selected",""))
	page=maxi(0,int(memory.get("page",0)))
	min_elo=maxi(Market.MIN_SALE_ELO,int(memory.get("min_elo",Market.MIN_SALE_ELO)))
	max_elo=int(memory.get("max_elo",10000))
	max_price=int(memory.get("max_price",10000000))
	needle=str(memory.get("needle",""))
	ascending=bool(memory.get("ascending",false))
	market_sort=clampi(int(memory.get("market_sort",1 if ascending else 0)),0,3)
	finance_year=str(memory.get("finance_year",""))
	finance_month=clampi(int(memory.get("finance_month",0)),0,12)
	boost_mode=str(memory.get("boost_mode","customer"))
	if not boost_mode in ["customer","work","duo"]: boost_mode="customer"
	duo_view=str(memory.get("duo_view","contract"))
	if not duo_view in ["contract","partners","history"]: duo_view="contract"
	duo_directory_page=maxi(0,int(memory.get("duo_directory_page",0)))
	duo_history_page=maxi(0,int(memory.get("duo_history_page",0)))
	duo_history_filter=str(memory.get("duo_history_filter","all"))
	if not duo_history_filter in ["all","done","failed"]: duo_history_filter="all"
	job_page=maxi(0,int(memory.get("job_page",0)))
	job_sort=clampi(int(memory.get("job_sort",0)),0,2)
	job_eligible=bool(memory.get("job_eligible",false))
	manual_order=bool(memory.get("manual_order",true))
	_render()

func _remember() -> void:
	host.set_meta("darknet_view",{"section":section,"selected":selected,"page":page,"min_elo":min_elo,"max_elo":max_elo,"max_price":max_price,"needle":needle,"ascending":ascending,"market_sort":market_sort,"boost_mode":boost_mode,"duo_view":duo_view,"duo_directory_page":duo_directory_page,"duo_history_page":duo_history_page,"duo_history_filter":duo_history_filter,"job_page":job_page,"job_sort":job_sort,"job_eligible":job_eligible,"manual_order":manual_order,"finance_year":finance_year,"finance_month":finance_month})

func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _label(parent: Control, value: String, size: int = 13, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text=value
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size",maxi(14,size) if SharedUI.workspace_size(host).x>=1450 else size)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

func _box(parent: Control, tint: Color = PANEL, min_width: float = 0.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x=min_width
	panel.add_theme_stylebox_override("panel",SharedUI.surface(tint,EDGE,12))
	parent.add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,12)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",8)
	margin.add_child(v)
	return v

func _flow(parent: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",8)
	row.add_theme_constant_override("v_separation",8)
	parent.add_child(row)
	return row

func _button(parent: Control, value: String, cb: Callable, active: bool = false) -> Button:
	var btn := Button.new()
	btn.text=value
	btn.custom_minimum_size.y = maxi(36,UISizes.BUTTON_HEIGHT)
	btn.add_theme_font_size_override("font_size",15 if SharedUI.workspace_size(host).x>=1450 else 14)
	btn.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	btn.add_theme_constant_override("h_separation",10)
	btn.add_theme_color_override("font_color",TEXT)
	btn.add_theme_color_override("font_hover_color",TEXT)
	var normal: StyleBoxFlat = host._make_style(Color("#532d4a") if active else RAISED,RED if active else EDGE,7)
	if active: normal.border_width_bottom=2
	btn.add_theme_stylebox_override("normal",normal)
	btn.add_theme_stylebox_override("hover",host._make_style(Color("#39314c"),RED,7))
	var pressed: StyleBoxFlat = host._make_style(Color("#6b3659"),RED,7)
	btn.add_theme_stylebox_override("pressed",pressed)
	btn.add_theme_stylebox_override("hover_pressed",pressed)
	for state in ["font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		btn.add_theme_color_override(state,TEXT)
	var focus:=SharedUI.surface(Color.TRANSPARENT,MARKET_ACCENT,7)
	focus.draw_center=false
	focus.set_border_width_all(2)
	btn.add_theme_stylebox_override("focus",focus)
	btn.tooltip_text=value
	btn.add_theme_stylebox_override("disabled",host._make_style(PANEL,EDGE,7))
	btn.add_theme_color_override("font_disabled_color",MUTED)
	if cb.is_valid(): btn.pressed.connect(cb)
	else: btn.disabled=true
	parent.add_child(btn)
	return btn

func _stat(parent: Control, heading: String, value: String, ink: Color = TEXT) -> Label:
	var cell:=_box(parent,BG,118)
	cell.add_theme_constant_override("separation",3)
	_label(cell,heading,12,MUTED)
	return _label(cell,value,22,ink)

func _section(parent: Control, title: String, description: String) -> void:
	var heading := _label(parent,title,27)
	heading.add_theme_color_override("font_color",TEXT)
	_label(parent,description,15,MUTED)

func _primary(button: Button) -> void:
	button.custom_minimum_size.y=48
	button.add_theme_font_size_override("font_size",17)
	for key in ["normal","hover","pressed"]:
		var ink := MARKET_ACCENT if key=="normal" else (Color("#ffb4d2") if key=="hover" else Color("#dc709d"))
		button.add_theme_stylebox_override(key,SharedUI.surface(ink,ink,8))
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(key,BG)

func _split(parent: Control,threshold := 1020) -> BoxContainer:
	var line: BoxContainer=HBoxContainer.new() if SharedUI.workspace_size(host).x>=threshold else VBoxContainer.new()
	line.add_theme_constant_override("separation",16)
	parent.add_child(line)
	return line

func _view(key: String, force_motion: bool = false) -> void:
	if not key in Data.SECTIONS: return
	var changed := section!=key or force_motion
	section=key
	notice=""
	var ancestor: Node=get_parent()
	while ancestor!=null and not ancestor is ScrollContainer: ancestor=ancestor.get_parent()
	if ancestor is ScrollContainer: ancestor.set_deferred("scroll_vertical",0)
	form_account=""
	_remember()
	_render()
	if changed: desktop.reveal=true
	desktop.reset_inner()

func refresh_from_clock() -> void:
	if is_instance_valid(desktop):desktop.update_clock()

func _render() -> void:
	if not is_instance_valid(desktop):
		var surface:=Control.new()
		surface.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		surface.size_flags_vertical=Control.SIZE_EXPAND_FILL
		add_child(surface)
		desktop=preload("res://scripts/darknet/desk.gd").new()
		surface.add_child(desktop)
		desktop.setup(self)
		resized.connect(desktop.reflow)
		desktop.reflow.call_deferred()
	else:
		desktop._sync_from_actions()
		desktop.refresh()

func _confirm_buy(lot: String,price: int,nickname: String) -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.title="Подтверждение покупки"
	dialog.dialog_text="Купить %s за $%d?\nАккаунт займёт свободный слот. Рейтинг и история матчей сохранятся, но навыки, друзья, переписки и доверие прежнего владельца не перейдут к тебе."%[nickname,price]
	add_child(dialog)
	dialog.confirmed.connect(func():dialog.queue_free();_trade("buy",lot,price))
	dialog.canceled.connect(dialog.queue_free)
	DecisionUI.ask(dialog,"DARKNET   /   АККАУНТЫ",DecisionUI.ROSE,"Купить",504)

func _trade(kind: String,uid: String,price: int,confirmed: bool=false) -> void:
	if host.match_busy or host.activity_busy or host.planner_running or host.room_open: return
	var old_slot:=Accounts.active_id(c)
	var old_uid:=Trade.slot_uid(c,"you",old_slot)
	var saver:=host.get_node_or_null("/root/SaveManager")
	var ok:=saver!=null and Trade.action(c,kind,uid,price,Callable(saver,"stage_career"),confirmed)
	notice="Операция выполнена." if ok else "Операция отклонена: проверь деньги, слот, статус объявления и сохранение."
	if ok:
		if old_slot!=Accounts.active_id(c) or old_uid!=Trade.slot_uid(c,"you",Accounts.active_id(c)):
			if host.has_method("_reset_faceit_account_view"): host._reset_faceit_account_view(not Accounts.signed_in(c))
		if host.has_method("_refresh_topbar"): host._refresh_topbar()
	_render()

func _own_picker(parent: Control, owned: Array) -> Dictionary:
	if owned.is_empty(): return {}
	var picker := OptionButton.new()
	picker.name="DarknetOwnAccount"
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var selected_index := 0
	for i in range(owned.size()):
		var a: Dictionary=owned[i]
		picker.add_item("%s · %d ELO"%[str(a["name"]),int(a["elo"])])
		if str(a["id"])==form_account: selected_index=i
	picker.select(selected_index)
	parent.add_child(picker)
	picker.item_selected.connect(func(i):form_account=str(owned[i]["id"]);_render())
	form_account=str(owned[selected_index]["id"])
	return owned[selected_index]

func _save(kind: String,id: String,amount: int,remove: bool = false) -> void:
	if host.match_busy or host.activity_busy or host.planner_running or host.room_open: return
	var saver := host.get_node_or_null("/root/SaveManager")
	var ok := saver!=null and Data.change_draft(c,kind,id,amount,Callable(saver,"stage_career"),remove)
	notice="Черновик обновлён. Деньги и аккаунты не изменены." if ok else "Не удалось сохранить черновик."
	_render()

# Trade.inventory materializes the history of every slot. Only the identity
# of the selected slot is needed to decide whether to reset FACEIT.
func _service_slot_uid(slot: String) -> String:
	var own: Dictionary=Accounts.state(c)["own"]
	if not own.has(slot): return ""
	return str(own[slot].get("account_uid","faceit_you_"+slot))

# Read the already owned view and account keys without initializing a
# profile while the game clock still owns the career.
func _service_view_key() -> Array:
	var account_state: Variant=c.get("faceit_accounts")
	var slot:=str(account_state.get("active","")) if account_state is Dictionary else ""
	var own: Variant=account_state.get("own") if account_state is Dictionary else null
	var account: Variant=own.get(slot) if own is Dictionary else null
	var uid:=str(account.get("account_uid","")) if account is Dictionary else ""
	var active: Dictionary=c.get("darknet_service",{}).get("active",{})
	var key: Array=[section,boost_mode,slot,uid,Service.Ledger.settlement_key(active,"you")]
	if is_instance_valid(desktop):
		key.append_array([desktop.route,desktop.subroute,desktop.draw_more,desktop.state.get("job"),
			desktop.state.get("jobpage"),desktop.state.get("eligible"),desktop.state.get("jsort")])
	return key

func _service_action(kind: String, token: String = "", nickname: Variant=null, expected: Dictionary={}) -> void:
	if _service_pending: return
	var busy_reason:=_service_busy_reason()
	if not busy_reason.is_empty():
		notice=busy_reason
		_render()
		return
	_service_pending=true
	if kind in ["bid","bid_flexible","accept","claim","cancel"] and host.clock_step_active:
		# Wait for the committed boundary once. Keep the exact confirmed terms,
		# and let Service.action reject any changed posting before the loan.
		var source: Dictionary=c
		var view_key:=_service_view_key()
		expected=expected.duplicate()
		var ready: bool=await host._await_player_boundary()
		if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(host):
			_service_pending=false
			return
		if host.active_page!="DARKNET" or host.closing_career or host.close_requested or not is_same(c,source) or not is_same(host.career,source) or _service_view_key()!=view_key:
			_service_pending=false
			return
		busy_reason=_service_busy_reason()
		if not ready or not busy_reason.is_empty():
			_service_pending=false
			notice=busy_reason if not busy_reason.is_empty() else "Дождись конца текущего шага игрового времени и повтори действие."
			_render()
			return
	var old_slot:=Accounts.active_id(c)
	var old_uid:=_service_slot_uid(old_slot)
	var old_helper:=str(Service.state(c)["active"].get("helper_account",""))
	var saver := host.get_node_or_null("/root/SaveManager")
	var feedback: Dictionary={"expected":expected}
	var ok := saver!=null and Service.action(c,kind,token,Callable(saver,"stage_career"),nickname,feedback)
	notice="Договор оформлен." if ok else "Операция недоступна: проверь срок, цель, слот и статус аккаунта."
	if kind in ["claim","cancel"]:
		if ok: notice="Аккаунт возвращён заказчику."
		else: notice=str(feedback.get("reason","Не удалось вернуть аккаунт. Проверь статус договора и занятость участников."))
	if ok and kind in ["register","update_claim"]:
		draft_elo=-1
		draft_name=null
		editing_profile=false
		job_page=0
	if kind=="register": notice="Профиль бустера создан. Заявленный ELO появился в каталоге исполнителей." if ok else "Регистрация недоступна: нужен активный FACEIT-аккаунт, свободный слот и отсутствие работы бустером, очереди или бана."
	if kind=="update_claim": notice="Профиль бустера обновлён." if ok else "Не удалось изменить профиль: проверь свободный слот, очередь и активную работу бустером."
	if kind in ["bid","bid_flexible","accept"]:
		if ok: notice="Заказ получен. Временный аккаунт активен."
		elif saver==null: notice="Сервис сохранения недоступен. Заказ не оформлен."
		else: notice=str(feedback.get("reason","Заказ не оформлен. Обнови условия на бирже."))
	if kind=="release_duo": notice="Партнёрство завершено до начала матчей." if ok else "После начала работы доли договора изменить нельзя."
	if kind=="release_duo" and ok and not old_helper.is_empty():
		var rules=load("res://scripts/faceit_rules.gd")
		if not str(rules.party_reason(c,old_helper)).is_empty(): host.party_ids.erase(old_helper)
	if kind=="rebind_duo":
		notice="Аккаунт напарника обновлён. Исполнитель и доли прежние; пригласи новый слот." if ok else "Смена недоступна: проверь рейтинг, занятость и аккаунт."
		if ok and not old_helper.is_empty(): host.party_ids.erase(old_helper)
	if kind in ["invite_duo","duo"]:
		var decision:=Service.Duo.decision(Service.state(c)["active"],Accounts.owner_id(token),int(c.get("day",1)))
		notice="Напарник принял условия. Собери пати во вкладке парного буста." if ok else ("Напарник отказался. Решение сохранено до завтра." if decision=="DECLINED" else "Предложение недоступно или не удалось сохранить решение.")
	if ok:
		if old_slot!=Accounts.active_id(c) or old_uid!=_service_slot_uid(old_slot):
			if host.has_method("_reset_faceit_account_view"): host._reset_faceit_account_view(not Accounts.signed_in(c))
		if host.has_method("_refresh_topbar"): host._refresh_topbar()
	_render()
	set_deferred("_service_pending",false)

func _customer_action(kind: String,uid: String="",target: int=0,budget_percent: int=100,manual: bool=true,expected: Dictionary={}) -> void:
	if host.match_busy or host.activity_busy or host.planner_running or host.room_open: return
	var old_slot:=Accounts.active_id(c)
	var old_uid:=Trade.slot_uid(c,"you",old_slot)
	var saver:=host.get_node_or_null("/root/SaveManager")
	var ok:=saver!=null and Service.customer_action(c,kind,uid,target,Callable(saver,"stage_career"),budget_percent,manual,expected)
	notice="Заказ обновлён." if ok else "Не удалось оформить заказ: проверь баланс, аккаунт и занятость."
	if kind=="choose" and not ok: notice="Условия или доступность исполнителя изменились. Проверь обновлённые предложения."
	if ok:
		if old_slot!=Accounts.active_id(c) or old_uid!=Trade.slot_uid(c,"you",Accounts.active_id(c)):
			if host.has_method("_reset_faceit_account_view"): host._reset_faceit_account_view(not Accounts.signed_in(c))
		if host.has_method("_refresh_topbar"): host._refresh_topbar()
	_render()

func _confirm_contract_close(customer: bool) -> void:
	var row: Dictionary=Service.customer_order(c) if customer else Service.state(c)["active"]
	if row.is_empty(): return
	var pending:=customer and str(row.get("executor","")).is_empty()
	var detail: Dictionary={"refund":row.get("escrow",0)} if pending else (Service.customer_progress(c,row) if customer else Service.progress(c))
	var dialog:=ConfirmationDialog.new()
	dialog.title="Закрытие договора"
	dialog.ok_button_text="Подтвердить"
	dialog.cancel_button_text="Продолжить договор"
	var amount:=int(detail.get("refund",0)) if customer else int(detail.get("payable",0))
	dialog.dialog_text=("Ожидаемый возврат: $%d." if customer else "Ожидаемая выплата: $%d.")%amount
	dialog.dialog_text+="\n"+"Заказ будет закрыт. Уже сыгранные матчи и ELO сохранятся."
	add_child(dialog)
	dialog.confirmed.connect(func():
		if customer: _customer_action("cancel")
		else: _service_action("cancel")
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(dialog.queue_free)
	DecisionUI.ask(dialog,"DARKNET   /   ДОГОВОР",DecisionUI.ROSE,"Закрыть договор",504)

func _contract_dashboard(parent: Control,row: Dictionary,p: Dictionary,customer: bool) -> void:
	orders_controller._contract_dashboard(parent, row, p, customer)

func _customer_order() -> void:
	orders_controller._customer_order()

func _set_boost_mode(mode: String) -> void:
	orders_controller._set_boost_mode(mode)

func _open_boost_mode(mode: String) -> void:
	orders_controller._open_boost_mode(mode)

func _job_page(delta: int) -> void:
	orders_controller._job_page(delta)

func _duo_work() -> void:
	duo_controller._duo_work()

func _set_duo_view(mode: String) -> void:
	duo_controller._set_duo_view(mode)

func _duo_identity(parent: Control,owner: String,subtitle: String,ink: Color) -> void:
	duo_controller._duo_identity(parent, owner, subtitle, ink)

func _duo_page(which: String,delta: int) -> void:
	duo_controller._duo_page(which, delta)

func _set_duo_history_filter(value: String) -> void:
	duo_controller._set_duo_history_filter(value)

func _duo_history(rows: Array) -> void:
	duo_controller._duo_history(rows)

func _confirm_duo_offer(id: String,owner: String,share: int) -> void:
	duo_controller._confirm_duo_offer(id, owner, share)

func _duo_directory(s: Dictionary,day: int) -> void:
	duo_controller._duo_directory(s, day)

func _confirm_duo_rebind(slot: String,elo: int) -> void:
	duo_controller._confirm_duo_rebind(slot, elo)

func _confirm_duo_release() -> void:
	duo_controller._confirm_duo_release()

func _host_busy() -> bool:
	return workers_controller._host_busy()

func _service_busy_reason() -> String:
	return workers_controller._service_busy_reason()

func _registration_block() -> String:
	return workers_controller._registration_block()

func _work_block() -> String:
	return workers_controller._work_block()

func _work() -> void:
	workers_controller._work()

func _edit_profile() -> void:
	workers_controller._edit_profile()

func _active_job(box: VBoxContainer,s: Dictionary) -> void:
	workers_controller._active_job(box, s)

func _job_rows(s: Dictionary) -> Array:
	return workers_controller._job_rows(s)

func _jobs(box: VBoxContainer,s: Dictionary) -> void:
	workers_controller._jobs(box, s)

func _boosters() -> void:
	business_controller._boosters()

func _forecast_line(parent: Control,offer: Dictionary) -> void:
	business_controller._forecast_line(parent, offer)

func _business_finances(parent: Control,totals: Dictionary) -> void:
	business_controller._business_finances(parent, totals)

func _deals() -> void:
	business_controller._deals()

func _failure_text(row: Dictionary) -> String:
	return business_controller._failure_text(row)

func _business_attention() -> int:
	return business_controller._business_attention()

func _messages() -> void:
	business_controller._messages()

func _send_contract_message(token: String,input: LineEdit) -> void:
	business_controller._send_contract_message(token, input)

func _archive_page(index: int) -> void:
	business_controller._archive_page(index)
