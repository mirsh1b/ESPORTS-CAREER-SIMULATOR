extends VBoxContainer

const UISizes = preload("res://scripts/interface_ui.gd")
const SharedUI = preload("res://scripts/interface_ui.gd")
const Data = preload("res://scripts/darknet_preview.gd")
const Trade = preload("res://scripts/darknet_trade.gd")
const Service = preload("res://scripts/darknet_service.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Market = preload("res://scripts/faceit_account_market.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const ContractView = preload("res://scripts/darknet_contract_panel.gd")
const DuoTimeline = preload("res://scripts/darknet_duo_timeline.gd")
const DuoStyle = preload("res://scripts/darknet_duo_style.gd")
const DuoChart = preload("res://scripts/darknet_contract_chart.gd")
const Room = preload("res://scripts/darknet_contract_room.gd")
const FinanceChart = preload("res://scripts/darknet_finance_chart.gd")
const MarketStatus = preload("res://scripts/darknet_market_status.gd")
const Dates = preload("res://scripts/career_dates.gd")
const BG := Color("#0e0e14")
const PANEL := Color("#191922")
const RAISED := Color("#22222e")
const EDGE := Color("#30303d")
const RED := Color("#ff7d98")
const MARKET_ACCENT := Color("#ff799c")
const TEXT := Color("#f5f3fc")
const MUTED := Color("#b5b2ca")
const GREEN := Color("#63e4bf")
const PAGE_SIZE := 8
const AMBER := Color("#eab875")
const JOB_PAGE_SIZE := 6

var host: Control
var desktop
var c: Dictionary
var section := "market"
var selected := ""
var page := 0
var min_elo := Market.MIN_SALE_ELO
var max_elo := 10000
var max_price := 10000000
var needle := ""
var ascending := false
var notice := ""
var _service_pending := false
var form_account := ""
var root_body: VBoxContainer
var boost_mode := "customer"
var duo_view := "contract"
var duo_directory_page := 0
var duo_history_page := 0
var duo_history_filter := "all"
var job_page := 0
var job_sort := 0
var job_eligible := false
var draft_elo := -1
var draft_name: Variant=null
var name_pick:=0
var editing_profile := false

# Decorative links are drawn only on resize, behind the header controls.
var manual_order := true
var market_sort := 0
var finance_year := ""
var finance_month := 0
var live_form_refresh := Callable()

static var _platform_theme: Theme

static func platform_theme() -> Theme:
	if _platform_theme!=null: return _platform_theme
	var t := SharedUI.make_theme().duplicate(true) as Theme
	SharedUI.apply_control_skin(t,BG,PANEL,EDGE,RED,TEXT,MUTED)
	for state in ["normal","hover","pressed","disabled"]:
		t.set_stylebox(state,"OptionButton",SharedUI.surface(RAISED,RED if state=="hover" else EDGE,6))
	_platform_theme=t
	return t

static func open_site(ui: Control) -> void:
	if ui.get("top_title") is Label:ui.top_title.text="AnyELO"
	var site = load("res://scripts/darknet_ui.gd").new()
	site.name = "DarknetPage"
	ui.page_container.add_child(site)
	site.setup(ui)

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
	dialog.dialog_text="Купить %s за $%d? Аккаунт займёт свободный слот. Рейтинг и история матчей сохранятся, но навыки, друзья, переписки и доверие прежнего владельца не перейдут к тебе."%[nickname,price]
	add_child(dialog)
	dialog.confirmed.connect(func():dialog.queue_free();_trade("buy",lot,price))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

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
func _bid_view_key() -> Array:
	var account_state: Variant=c.get("faceit_accounts")
	var slot:=str(account_state.get("active","")) if account_state is Dictionary else ""
	var own: Variant=account_state.get("own") if account_state is Dictionary else null
	var account: Variant=own.get(slot) if own is Dictionary else null
	var uid:=str(account.get("account_uid","")) if account is Dictionary else ""
	var key: Array=[section,boost_mode,slot,uid]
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
	if kind in ["bid","bid_flexible"] and not expected.is_empty() and host.clock_step_active:
		# Wait for the committed boundary once. Keep the exact confirmed terms,
		# and let Service.action reject any changed posting before the loan.
		var source: Dictionary=c
		var view_key:=_bid_view_key()
		expected=expected.duplicate()
		var ready: bool=await host._await_player_boundary()
		if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(host):
			_service_pending=false
			return
		if host.active_page!="DARKNET" or host.closing_career or host.close_requested or not is_same(c,source) or not is_same(host.career,source) or _bid_view_key()!=view_key:
			_service_pending=false
			return
		busy_reason=_service_busy_reason()
		if not ready or not busy_reason.is_empty():
			_service_pending=false
			notice=busy_reason if not busy_reason.is_empty() else "Дождись конца текущего шага игрового времени и повтори отклик."
			_render()
			return
	var old_slot:=Accounts.active_id(c)
	var old_uid:=_service_slot_uid(old_slot)
	var old_helper:=str(Service.state(c)["active"].get("helper_account",""))
	var saver := host.get_node_or_null("/root/SaveManager")
	var feedback: Dictionary={"expected":expected}
	var ok := saver!=null and Service.action(c,kind,token,Callable(saver,"stage_career"),nickname,feedback)
	notice="Договор оформлен." if ok else "Операция недоступна: проверь срок, цель, слот и статус аккаунта."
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
	dialog.popup_centered(Vector2i(440,180))

func _contract_dashboard(parent: Control,row: Dictionary,p: Dictionary,customer: bool) -> void:
	var view:=ContractView.new()
	parent.add_child(view)
	view.setup(row,p,int(c.get("day",1)),customer,host.ui_language)
	var date:=Dates.date(int(row.get("deadline",c.get("day",1))))
	_label(parent,"Дедлайн: %02d.%02d.%04d"%[int(date["day"]),int(date["month"]),int(date["year"])],12,MUTED)
	_button(parent,"Открыть закрытый канал договора  ›",_view.bind("messages"))

func _customer_order() -> void:
	var row:=Service.customer_order(c)
	var layout:=_split(root_body)
	var box:=_box(layout)
	_label(box,"Заказ буста",26)
	if not row.is_empty():
		var executor:=str(row.get("executor",""))
		_label(box,"Ожидает исполнителя" if executor.is_empty() else "Выполняется",16,RED)
		var order_stats:=_flow(box)
		_stat(order_stats,"Стартовый ELO",str(row["start"]))
		_stat(order_stats,"Цель",str(row["target"]))
		_stat(order_stats,"Резерв","$%d"%int(row["escrow"]),AMBER)
		if executor.is_empty():
			_label(box,"Поиск до дня %d · работа %d дн. с назначения"%[int(row.get("search_deadline",row["deadline"])),Service.Policy.work_term(row)],13)
		else:
			_label(box,"Срок: день %d · Матчей: %d"%[int(row["deadline"]),int(row.get("completed_maps",0))],13)
		if not executor.is_empty():
			_label(box,"Исполнитель: %s"%Data.alias(executor,c),16)
			_contract_dashboard(box,row,Service.customer_progress(c,row),true)
			if row.has("completion_forecast"):
				_label(box,"Оценка на момент назначения (не текущая):",11,MUTED)
				_forecast_line(box,row)
			if bool(row.get("flexible",false)): _label(box,"Согласованы скидка и увеличенный срок.",13,GREEN)
			if row.has("advertised_elo"): _label(box,"Заявленный ELO: %d · тариф %d%%"%[row["advertised_elo"],row["tariff_percent"]],13,MUTED)
			var helper:=str(row.get("helper",""))
			if not helper.is_empty():
				var duo_card:=DuoStyle.surface(box,Color("#162a29"),Color("#365b50"),11)
				_duo_identity(duo_card,helper,"Согласованный напарник",GREEN)
				DuoStyle.button(_button(duo_card,"Открыть парный заказ",_set_boost_mode.bind("duo"),true),true)
			_label(box,"Аккаунт временно недоступен. Вернётся с результатами сыгранных матчей.",12,MUTED)
			var request: Dictionary=row.get("extension_request",{})
			if request.get("status","")=="PENDING" and Service.extension_available(c,row,executor,int(c.get("day",1))):
				_label(box,"Исполнитель просит ещё %d дней. Цена и цель не меняются."%int(request["days"]),14,AMBER)
				_button(box,"Согласовать новый срок",_customer_action.bind("extend","",0))
				_button(box,"Отклонить",_customer_action.bind("decline_extension","",0))
		else:
			if bool(row.get("manual_choice",false)):
				_label(box,"Отклики исполнителей",18)
				var bids:=Service.customer_bids(c)
				if bids.is_empty(): _label(box,"Сейчас нет доступных откликов. Проверь позже.",13,MUTED)
				var groups: Dictionary={}
				for bid in bids:
					var id:=str(bid["id"])
					if not groups.has(id): groups[id]=[]
					groups[id].append(bid)
				if not groups.is_empty(): _label(box,"%d исполнителей · %d предложений"%[groups.size(),bids.size()],12,MUTED)
				for id in groups:
					var variants: Array=groups[id]
					var bid: Dictionary=variants[0]
					var item:=_box(box,RAISED)
					_label(item,Data.alias(str(id)),18)
					var badges:=_flow(item)
					_stat(badges,"Заявленный ELO",str(int(bid["claimed"])))
					_stat(badges,"Репутация","%d/100"%int(bid["rating"]),GREEN)
					var done:=int(bid.get("verified_done",0))
					var failed:=int(bid.get("verified_failed",0))
					_stat(badges,"Выполнено / сорвано","%d / %d"%[done,failed])
					if done+failed>0:
						_label(item,"Успешность по закрытым договорам: %d%%"%roundi(100.0*done/(done+failed)),12,MUTED)
					else:
						_label(item,"Нет подтверждённой истории. Заявленный ELO не проверен.",12,AMBER)
					if int(bid["previous_successes"])+int(bid["previous_failures"])>0: _label(item,"Ваши прошлые заказы: %d успешно / %d сорвано"%[int(bid["previous_successes"]),int(bid["previous_failures"])],12,MUTED)
					match str(bid.get("relationship","UNKNOWN")):
						"CIRCLE": _label(item,"Ваш проверенный круг",13,GREEN)
						"KNOWN": _label(item,"Знакомый исполнитель",13,GREEN)
						"REFERRED": _label(item,"Личная рекомендация проверенного исполнителя",13,GREEN)
						"DISTRUST": _label(item,"Есть негативный личный опыт",13,AMBER)
					for offer in variants:
						var quote_box:=_box(item,BG)
						var title:="Встречное предложение · +%d дн."%int(offer["extra_days"]) if bool(offer["flexible"]) else "Стандартные условия"
						_label(quote_box,title,13,GREEN if bool(offer["flexible"]) else TEXT)
						var details:=_flow(quote_box)
						_stat(details,"Цена","$%d"%int(offer["quote"]),GREEN)
						_stat(details,"Вернётся из резерва","$%d"%maxi(0,int(row["escrow"])-int(offer["quote"])))
						_stat(details,"Срок работы","%d дн."%maxi(0,int(offer["due"])-int(c.get("day",1))))
						_label(quote_box,"Ориентир %d матчей · прогноз по графику %d"%[int(offer["estimated_maps"]),int(offer["scheduled_maps"])],12,MUTED)
						_forecast_line(quote_box,offer)
						_button(quote_box,"Принять условия",_customer_action.bind("choose",str(id),int(bool(offer["flexible"])),100,true,{"quote":int(offer["quote"]),"due":int(offer["due"])}))
			if not bool(row.get("manual_choice",false)):
				_label(box,"Автоподбор: заказ будет назначен при наличии подходящего исполнителя.",13,GREEN)
				_button(box,"Выбирать самостоятельно",_customer_action.bind("manual"))
			else:
				_button(box,"Включить автоматический поиск",_customer_action.bind("auto"))
			_label(box,"Резерв хранится до назначения. При изменении ELO цена пересчитывается в рамках бюджета; иначе заявка закрывается.",12,MUTED)
		_button(box,"Отменить заказ",_confirm_contract_close.bind(true))
		return
	if not Service.state(c)["active"].is_empty():
		_label(box,"Сначала заверши текущую работу на чужом аккаунте.",15,MUTED)
		_button(box,"К действующему договору",_set_boost_mode.bind("work"),true)
		return
	_label(box,"1. Выбери аккаунт",14,MUTED)
	var a:=_own_picker(box,Data.own_accounts(c))
	if a.is_empty():
		_label(box,"Нет аккаунтов для заказа.",15,MUTED)
		_button(box,"К рынку аккаунтов",_view.bind("market"))
		return
	var start:=int(a["elo"])
	if start+Service.Terms.MIN_ORDER_ELO>Service.Terms.MAX_TARGET_ELO:
		_label(box,"До максимума рейтинга осталось менее 50 ELO. Заказ недоступен.",13,MUTED)
		return
	_label(box,"2. Укажи желаемый ELO · от +50 до +1000",14,MUTED)
	var summary:=_flow(box)
	summary.add_child(Badge.make(start,true,52))
	_stat(summary,"Сейчас","%d ELO"%start)
	var gain:=_stat(summary,"Прирост","",GREEN)
	var target:=SpinBox.new()
	target.name="DarknetOrderTarget"
	target.custom_minimum_size.y=46
	target.min_value=start+Service.Terms.MIN_ORDER_ELO
	target.max_value=mini(5000,start+1000)
	target.value=mini(5000,start+100)
	target.suffix=" ELO"
	box.add_child(target)
	var presets:=_flow(box)
	for gap in [50,100,200,500,1000]:
		var preset:=_button(presets,"+%d ELO"%gap,func():target.value=mini(5000,start+gap))
		preset.name="DarknetTargetPreset_"+str(gap)
		preset.disabled=start+gap>5000
	box=_box(layout)
	_label(box,"Бюджет и условия",26)
	_label(box,"3. Выбери предельный бюджет",15,MUTED)
	var budget:=OptionButton.new()
	budget.name="DarknetOrderBudget"
	budget.add_item("Эконом · до 80% тарифа",80)
	budget.add_item("Стандарт · до 100% тарифа",100)
	budget.add_item("Расширенный · до 130% тарифа",130)
	budget.select(1)
	box.add_child(budget)
	var manual:=CheckBox.new()
	manual.name="DarknetManualChoice"
	manual.text="Выбрать исполнителя вручную"
	manual.button_pressed=manual_order
	box.add_child(manual)
	manual.toggled.connect(func(value):manual_order=value;_remember())
	_label(box,"Сними галочку для автоматического назначения по тем же критериям цены и репутации.",12,MUTED)
	var order_summary:=_flow(box)
	var cost:=_stat(order_summary,"Резерв","$%d"%Service.price(start,int(target.value)),AMBER)
	var remaining:=_stat(order_summary,"Доступно после резерва","",GREEN)
	var period:=_label(box,"",13,MUTED)
	var uid:=Trade.slot_uid(c,"you",str(a["id"]))
	var transfer_account:=Trade.find(c,"you",uid)
	var transfer_allowed:=not transfer_account.is_empty() and Trade.can_transfer(c,"you",transfer_account)
	var btn:=_button(box,"Разместить заказ",func():_customer_action("post",uid,int(target.value),budget.get_selected_id(),manual.button_pressed),true)
	btn.name="DarknetPlaceOrder"
	_primary(btn)
	var refresh_price:=func():
		var gap:=int(target.value)-start
		gain.text="+%d ELO"%gap
		var amount:=Service.Policy.quote(Service.price(start,int(target.value)),budget.get_selected_id())
		cost.text="$%d"%amount
		var left:=int(Market.funds(c,"you")["available"])-amount
		remaining.text="$%d"%left
		remaining.add_theme_color_override("font_color",GREEN if left>=0 else RED)
		btn.disabled=left<0 or amount<=0 or not transfer_allowed or bool(a.get("locked",false)) or Trade.state(c)["listings"].has(uid) or not Trade.eligible(c,"you",int(c.get("day",1))) or Trade.busy(c,"you")
		btn.text="Недостаточно средств" if left<0 else "Разместить заказ · $%d"%amount
		period.text="Поиск до %d дн. · работа %d дн. с назначения"%[Service.Policy.search_days(gap),Service.Policy.standard_days(gap)]
	live_form_refresh=refresh_price
	refresh_price.call()
	target.value_changed.connect(func(_v):refresh_price.call())
	budget.item_selected.connect(func(_i):refresh_price.call())
	if not transfer_allowed:
		_label(box,"Профессиональная карьера требует сохранить привязку FACEIT ↔ LINK. Выбери другой аккаунт для заказа.",12,AMBER)
	_label(box,"Выбранный бюджет — максимум. Неиспользованная сумма возвращается при назначении. ELO исполнителя заявлен им самим; успех не гарантирован.",12,MUTED)
	_label(box,"После платного буста прирост ELO учитывается в цене аккаунта после 50 сыгранных матчей.",12,AMBER)

func _set_boost_mode(mode: String) -> void:
	var changed := boost_mode!=mode
	if changed and mode=="duo": duo_view="contract"
	boost_mode=mode
	job_page=0
	_render()
	if changed: desktop.reveal=true
	desktop.reset_inner()

func _open_boost_mode(mode: String) -> void:
	var changed := boost_mode!=mode
	if mode=="duo": duo_view="contract"
	boost_mode=mode
	_view("boost",changed)

func _job_page(delta: int) -> void:
	job_page=maxi(0,job_page+delta)
	_render()

# A separate workstation avoids scanning the roster on every ordinary
# AnyELO work-page refresh. All data comes from the existing contracts.
func _duo_work() -> void:
	var s:=Service.state(c)
	var active: Dictionary=s["active"]
	var day:=int(c.get("day",1))
	var hero:=DuoStyle.surface(root_body,Color("#16262c"),Color("#3b665f"),14)
	hero.name="DarknetDuoPanel"
	var head:=_flow(hero)
	DuoStyle.monogram(head,"DUO",Color("#63e4bf"),54)
	var intro:=VBoxContainer.new()
	intro.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	intro.add_theme_constant_override("separation",3)
	head.add_child(intro)
	_label(intro,"AnyELO / ПАРНЫЙ БУСТ",11,GREEN)
	_label(intro,"Два исполнителя. Одна цель.",27,TEXT)
	_label(intro,"Совместная работа · реальные матчи · общая выплата",12,MUTED)
	DuoStyle.chip(head,"НЕТ АКТИВНОГО ДОГОВОРА" if active.is_empty() else ("ПАРА СОБРАНА" if not str(active.get("helper","")).is_empty() else "НУЖЕН НАПАРНИК"),MUTED if active.is_empty() else (GREEN if not str(active.get("helper","")).is_empty() else AMBER))
	var summary:=_flow(hero)
	DuoStyle.chip(summary,"Пар в работе: %d"%s["npc_helpers"].size(),GREEN)
	var partners: Dictionary=Service.Work.profile(s,"you").get("partners",{})
	var trusted:=0
	for id in partners:
		if Service.Work.partner_signal(partners,str(id),day)["kind"]=="TRUSTED": trusted+=1
	DuoStyle.chip(summary,"Проверенные связи: %d"%trusted,TEXT)
	DuoStyle.chip(summary,"50 / 50 после комиссии",Color("#8ab9ef"))
	var duo_rows: Array=[]
	for row in s["history"]:
		if row is Dictionary and not str(row.get("helper","")).is_empty(): duo_rows.append(row)
	var nav:=_flow(root_body)
	for tab in [["contract","Договор"],["partners","Напарники · %d"%partners.size()],["history","История · %d"%duo_rows.size()]]:
		var item:=_button(nav,str(tab[1]),_set_duo_view.bind(str(tab[0])),duo_view==str(tab[0]))
		item.name="DarknetDuoView_"+str(tab[0])
		item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		DuoStyle.button(item,duo_view==str(tab[0]))
	if duo_view=="partners":
		_duo_directory(s,day)
		return
	if duo_view=="history":
		_duo_history(duo_rows)
		return
	if active.is_empty():
		var own_order:=Service.customer_order(c)
		var empty:=DuoStyle.surface(root_body,PANEL,EDGE,14)
		if not own_order.is_empty() and not str(own_order.get("helper","")).is_empty():
			_duo_customer_overview(empty,own_order,day)
			DuoStyle.button(_button(empty,"Открыть свой заказ",_set_boost_mode.bind("customer"),true),true)
		else:
			_label(empty,"Собери свою первую пару",22,TEXT)
			var steps:=_flow(empty)
			for step in [["01","Возьми заказ"],["02","Согласуй напарника"],["03","Выполни цель"]]:
				var item:=DuoStyle.surface(steps,BG,EDGE,10,135)
				_label(item,str(step[0]),23,GREEN)
				_label(item,str(step[1]),14,TEXT)
			_label(empty,"Приглашение доступно до первого матча на аккаунте клиента. Напарник вправе отказаться.",13,MUTED)
			DuoStyle.button(_button(empty,"К доступным заказам",_set_boost_mode.bind("work"),true),true)
	else:
		var progress:=Service.progress(c)
		var partner:=str(active.get("helper",""))
		var slot:=str(active.get("helper_account",""))
		var full:=Service.duo_payment(active,Service.Terms.distance(active),true)
		var share:=int(full["helper"])
		var contract:=DuoStyle.surface(root_body,PANEL,Color("#34495a"),14)
		var contract_head:=_flow(contract)
		_label(contract_head,"ТЕКУЩИЙ ДОГОВОР",12,GREEN)
		var status:=str(progress.get("status","MISSING"))
		DuoStyle.chip(contract_head,DuoStyle.status_text(status),GREEN if status in ["ACTIVE","READY"] else AMBER)
		var score:=_flow(contract)
		DuoStyle.metric(score,"Начальный ELO",str(active["start"]),MUTED)
		DuoStyle.metric(score,"Текущий ELO",str(progress.get("elo","—")),TEXT)
		DuoStyle.metric(score,"Цель ELO",str(active["target"]),GREEN)
		var facts:=_flow(contract)
		DuoStyle.chip(facts,"Матчей: "+str(progress.get("maps","—")),MUTED)
		DuoStyle.chip(facts,"Осталось дней: %d"%maxi(0,int(active["deadline"])-day),AMBER)
		DuoStyle.chip(facts,"До "+_duo_date(int(active["deadline"])),MUTED)
		var goal:=Service.Terms.distance(active)
		var earned:=clampi(int(progress.get("achieved",0)),0,goal)
		var progress_head:=_flow(contract)
		_label(progress_head,"Засчитано +%d из +%d ELO"%[earned,goal],14,GREEN)
		DuoStyle.chip(progress_head,"%d%%"%roundi(100.0*earned/maxi(1,goal)),GREEN)
		var meter:=ProgressBar.new()
		meter.name="DarknetDuoEloProgress"
		meter.max_value=maxi(1,goal)
		meter.value=earned
		meter.show_percentage=false
		meter.custom_minimum_size.y=12
		meter.add_theme_stylebox_override("background",host._make_style(BG,EDGE,6))
		meter.add_theme_stylebox_override("fill",host._make_style(GREEN,GREEN,6))
		contract.add_child(meter)
		# Put the actionable partner panel before secondary financial detail.
		var recent: Array=active.get("recent_results",[])
		if not partner.is_empty():
			var paired:=DuoStyle.surface(root_body,Color("#162a29"),Color("#365b50"),14)
			_duo_identity(paired,partner,"Согласованный напарник",GREEN)
			var account:=Service.helper_account(c,partner,slot)
			var is_joined: bool=slot in host.party_ids
			var rules=load("res://scripts/faceit_rules.gd")
			var minute:=int(c.get("calendar",{}).get("minute",1140))
			var available: bool=not account.is_empty() and bool(rules.available(c,slot,day,minute)) and not Service.actual_busy(c,partner)
			var indicators:=_flow(paired)
			DuoStyle.metric(indicators,"ELO аккаунта",str(account.get("elo","—")),TEXT)
			DuoStyle.metric(indicators,"Репутация","%d/100"%Service.rating(s,partner),TEXT)
			DuoStyle.metric(indicators,"При успехе","$%d"%share,Color("#8ab9ef"))
			DuoStyle.chip(indicators,"В ПАТИ" if is_joined else ("СВОБОДЕН" if available else "НЕДОСТУПЕН"),GREEN if is_joined or available else AMBER)
			_label(paired,"Пригласи согласованный аккаунт. Занятость и ограничения FACEIT действуют.",12,MUTED)
			var join:=_button(paired,"Пригласить в пати" if not is_joined else "Напарник уже в пати",Callable(host,"_toggle_party").bind(true,slot),true)
			join.name="DarknetDuoJoinParty"
			DuoStyle.button(join,true)
			join.disabled=is_joined or not available or progress.get("status")!="ACTIVE" or Accounts.active_id(c)!=str(active["slot"]) or not Accounts.signed_in(c)
			if not is_joined and not available: _label(paired,"Напарник сейчас занят или недоступен. Проверь расписание ниже.",12,AMBER)
			elif not is_joined and (Accounts.active_id(c)!=str(active["slot"]) or not Accounts.signed_in(c)): _label(paired,"Для приглашения войди на аккаунт заказчика.",12,AMBER)
			if not is_joined and available and Accounts.active_id(c)==str(active["slot"]):
				var candidate: Array=host.party_ids.duplicate()
				candidate.append(slot)
				if not str(rules.validate_party(c,candidate)).is_empty() or not str(rules.party_invite_reason(c,slot)).is_empty():
					join.disabled=true
					_label(paired,"Приглашение пока недоступно: проверь состав пати, рейтинг или паузу после приглашения.",12,AMBER)
			var release:=_button(paired,"Отказаться от партнёрства до первого матча",_confirm_duo_release)
			DuoStyle.button(release,false,true)
			release.name="DarknetDuoRelease"
			release.disabled=Service.helper_has_started(c,active) or progress.get("status")!="ACTIVE" or Service.actual_busy(c,partner)
			if not account.is_empty():
				var gap:=absi(int(account["elo"])-int(progress.get("elo",active["start"])))
				_label(paired,"Разница рейтингов: %d / %d ELO"%[gap,Service.Duo.MAX_GAP],13,GREEN if gap<=Service.Duo.MAX_GAP else AMBER)
				DuoStyle.ratio(paired,gap,Service.Duo.MAX_GAP,GREEN if gap<=Service.Duo.MAX_GAP else AMBER)
				if gap>Service.Duo.MAX_GAP and progress.get("status")=="ACTIVE":
					_label(paired,"Парная очередь недоступна. Можно использовать другой существующий аккаунт того же исполнителя.",13,AMBER)
					var options:=Service.helper_rebind_options(c,active,int(progress.get("elo",active["start"])))
					for option in options:
						var change:=_button(paired,"Согласовать аккаунт · %d ELO"%int(option["elo"]),_confirm_duo_rebind.bind(str(option["slot"]),int(option["elo"])))
						change.disabled=Accounts.active_id(c)!=str(active["slot"]) or not Accounts.signed_in(c)
					if options.is_empty(): _label(paired,"У напарника нет другого подходящего аккаунта. Остаётся дождаться совместимости или закрыть договор.",12,MUTED)
				if progress.get("status")=="ACTIVE": _duo_schedule_panel(paired,active,partner,day,minute)
		else:
			var search:=_box(root_body)
			_label(search,"Подбор исполнителя",20,TEXT)
			if progress.get("status")!="ACTIVE" or Service.helper_has_started(c,active):
				_label(search,"Подбор доступен только до начала работы по действующему договору.",13,AMBER)
			elif share<=0:
				_label(search,"Резерва недостаточно для оплаты обоим исполнителям.",13,AMBER)
			elif Accounts.active_id(c)!=str(active["slot"]) or not Accounts.signed_in(c):
				_label(search,"Войди на аккаунт заказчика для проверки совместимости и приглашений.",13,AMBER)
			else:
				var candidates:=Service.helper_candidates(c,8)
				for raw in host.party_ids:
					if raw not in candidates and Service._can_offer_helper(c,str(raw)): candidates.push_front(str(raw))
				_label(search,"Свободные совместимые аккаунты сейчас. Показаны репутация и фактический ELO, не скрытые навыки.",12,MUTED)
				_button(search,"Обновить список",_render)
				var decisions: Variant=active.get("duo_decisions",{})
				if decisions is Dictionary and int(decisions.get("day",0))==day and decisions.get("owners",{}) is Dictionary:
					var rejected:=0
					for outcome in decisions.get("owners",{}).values():
						if outcome=="DECLINED": rejected+=1
					if rejected>0: _label(search,"Отказались сегодня: %d. Новое предложение тем же исполнителям — завтра."%rejected,12,AMBER)
				if candidates.is_empty(): _label(search,"Сейчас нет подходящих кандидатов. Загляни позже: у каждого свой график.",14,AMBER)
				var candidate_grid:=_flow(search)
				for raw in candidates:
					var id:=str(raw)
					var owner:=Accounts.owner_id(id)
					var account:=Service.helper_account(c,owner,id)
					if account.is_empty(): continue
					var card:=DuoStyle.surface(candidate_grid,BG,Color("#344655"),11,250)
					_duo_identity(card,owner,"Доступен сейчас",GREEN)
					var header:=_flow(card)
					header.add_child(Badge.make(int(account["elo"]),true,40))
					_label(header,"%d ELO"%int(account["elo"]),20,TEXT)
					DuoStyle.chip(header,"Разница %d"%absi(int(account["elo"])-int(c.get("elo",650))),GREEN)
					var link: Dictionary=partners.get(owner,{})
					_label(card,"Репутация %d/100"%Service.rating(s,owner),12,MUTED)
					DuoStyle.ratio(card,Service.rating(s,owner),100)
					_label(card,"Совместные заказы: %d / %d успешно"%[int(link.get("done",0)),int(link.get("done",0))+int(link.get("failed",0))] if not link.is_empty() else "Совместных заказов пока нет",12,MUTED)
					var partner_status:=Service.Work.partner_signal(partners,owner,day)
					if partner_status["kind"]=="TRUSTED": _label(card,"Проверенный напарник",12,GREEN)
					elif partner_status["kind"]=="KNOWN": _label(card,"Уже работали вместе",12,GREEN)
					elif partner_status["kind"]=="RISK": _label(card,"Неудачный опыт сотрудничества",12,AMBER)
					elif id in host.party_ids: _label(card,"Уже в твоей пати",12,GREEN)
					var invite:=_button(card,"Предложить $%d"%share,_confirm_duo_offer.bind(id,owner,share),true)
					invite.name="DarknetDuoOffer_"+id
					DuoStyle.button(invite,true)
		_duo_payment_panel(root_body,active,progress,full,not partner.is_empty())
		if not recent.is_empty():
			var trend:=DuoStyle.surface(root_body,PANEL,EDGE,11)
			_label(trend,"Динамика ELO · последние матчи",16,TEXT)
			var chart:=DuoChart.new()
			trend.add_child(chart)
			chart.setup(recent,int(active["target"]))
		_button(root_body,"Вернуться к работе бустером",_set_boost_mode.bind("work"))

# Customer view uses the same authoritative contract projection as the
# existing order screen. Anonymous identities, no extra simulation.
func _duo_customer_overview(parent: Control,order: Dictionary,day: int) -> void:
	var progress:=Service.customer_progress(c,order)
	var status:=str(progress.get("status","MISSING"))
	var heading:=_flow(parent)
	_label(heading,"Твой заказ исполняет пара",21,TEXT)
	DuoStyle.chip(heading,DuoStyle.status_text(status),GREEN if status in ["ACTIVE","READY"] else AMBER)
	var workers:=_flow(parent)
	for entry in [[str(order.get("executor","")),"Основной исполнитель",GREEN],[str(order["helper"]),"Напарник",Color("#8ab9ef")]]:
		var card:=DuoStyle.surface(workers,BG,EDGE,10,205)
		_duo_identity(card,str(entry[0]),str(entry[1]),entry[2])
		DuoStyle.chip(card,"Репутация %d/100"%Service.rating(Service.state(c),str(entry[0])),MUTED)
	var scores:=_flow(parent)
	DuoStyle.metric(scores,"Начало",str(order["start"])+" ELO",MUTED)
	DuoStyle.metric(scores,"Сейчас",str(progress.get("elo","—")),TEXT)
	DuoStyle.metric(scores,"Цель",str(order["target"])+" ELO",GREEN)
	if status!="MISSING":
		var goal:=Service.Terms.distance(order)
		var achieved:=int(progress.get("achieved",0))
		_label(parent,"Засчитано +%d / +%d ELO"%[achieved,goal],14,GREEN)
		DuoStyle.ratio(parent,achieved,goal)
		var facts:=_flow(parent)
		DuoStyle.chip(facts,"Матчей: %d"%int(progress.get("maps",0)),MUTED)
		DuoStyle.chip(facts,"Осталось дней: %d"%maxi(0,int(order["deadline"])-day),AMBER)
		DuoStyle.chip(facts,"Резерв $%d"%int(order.get("escrow",0)),Color("#8ab9ef"))
		DuoStyle.chip(facts,"До "+_duo_date(int(order["deadline"])),MUTED)
		var recent: Array=order.get("recent_results",[])
		if not recent.is_empty():
			var chart:=DuoChart.new()
			parent.add_child(chart)
			chart.setup(recent,int(order["target"]))
	else:
		_label(parent,"Нет подтверждённых данных об аккаунте заказа.",13,AMBER)
	_label(parent,"Управление сроком, возвратом и заказом доступно в разделе заказчика.",12,MUTED)

func _set_duo_view(mode: String) -> void:
	if mode==duo_view: return
	duo_view=mode
	_render()
	desktop.reveal=true
	desktop.draw_more=""

func _duo_date(day: int) -> String:
	var date:=Dates.date(maxi(1,day))
	return "%02d.%02d.%04d"%[int(date["day"]),int(date["month"]),int(date["year"])]

func _duo_identity(parent: Control,owner: String,subtitle: String,ink: Color) -> void:
	var row:=_flow(parent)
	var alias:=Data.alias(owner,c)
	# Anonymous identicon: never leak the actual FACEIT nickname or portrait.
	DuoStyle.identicon(row,alias)
	var details:=VBoxContainer.new()
	details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation",3)
	row.add_child(details)
	_label(details,alias,17,TEXT)
	_label(details,subtitle,12,ink)

func _duo_page(which: String,delta: int) -> void:
	if which=="partners": duo_directory_page=maxi(0,duo_directory_page+delta)
	else: duo_history_page=maxi(0,duo_history_page+delta)
	_render()

func _duo_pager(parent: Control,which: String,page_index: int,total: int,limit: int) -> void:
	if total<=limit: return
	var line:=_flow(parent)
	var pages:=maxi(1,ceili(float(total)/limit))
	var back:=_button(line,"Назад",_duo_page.bind(which,-1))
	back.disabled=page_index==0
	DuoStyle.button(back)
	DuoStyle.chip(line,"%d / %d"%[page_index+1,pages],MUTED)
	var next:=_button(line,"Далее",_duo_page.bind(which,1))
	next.disabled=page_index+1>=pages
	DuoStyle.button(next)

func _set_duo_history_filter(value: String) -> void:
	if duo_history_filter==value: return
	duo_history_filter=value
	duo_history_page=0
	_render()

func _duo_history(rows: Array) -> void:
	var history:=DuoStyle.surface(root_body,PANEL,EDGE,13)
	history.name="DarknetDuoHistory"
	_label(history,"История совместной работы",21,TEXT)
	var done:=0
	var lead_paid:=0
	var helper_paid:=0
	for row in rows:
		done+=int(row.get("status")=="COMPLETED")
		lead_paid+=int(row.get("paid",0))
		helper_paid+=int(row.get("helper_paid",0))
	var totals:=_flow(history)
	DuoStyle.metric(totals,"Выполнено","%d / %d"%[done,rows.size()],GREEN)
	DuoStyle.metric(totals,"Тебе","$%d"%lead_paid,GREEN)
	DuoStyle.metric(totals,"Напарникам","$%d"%helper_paid,Color("#8ab9ef"))
	_label(history,"Итоги по сохранённой истории сделок.",12,MUTED)
	if rows.is_empty():
		_label(history,"Совместных завершённых договоров пока нет.",13,MUTED)
		return
	var filters:=_flow(history)
	for item in [["all","Все · %d"%rows.size()],["done","Успешные · %d"%done],["failed","Не выполнены · %d"%(rows.size()-done)]]:
		var filter:=_button(filters,str(item[1]),_set_duo_history_filter.bind(str(item[0])),duo_history_filter==str(item[0]))
		filter.name="DarknetDuoHistoryFilter_"+str(item[0])
		DuoStyle.button(filter,duo_history_filter==str(item[0]))
	var visible_rows:=rows.filter(func(row): return duo_history_filter=="all" or (row.get("status")=="COMPLETED" if duo_history_filter=="done" else row.get("status")!="COMPLETED"))
	if visible_rows.is_empty():
		_label(history,"Нет договоров с выбранным результатом.",13,MUTED)
		return
	duo_history_page=mini(duo_history_page,maxi(0,ceili(float(visible_rows.size())/6.0)-1))
	for row in visible_rows.slice(duo_history_page*6,duo_history_page*6+6):
		var success: bool =row.get("status")=="COMPLETED"
		var card:=DuoStyle.surface(history,BG,EDGE,10)
		var heading:=_flow(card)
		_label(heading,_duo_date(int(row.get("closed",1))),12,MUTED)
		DuoStyle.chip(heading,"ВЫПОЛНЕНО" if success else "НЕ ВЫПОЛНЕНО",GREEN if success else AMBER)
		_duo_identity(card,str(row["helper"]),"Совместный договор",MUTED)
		if row.has("start") and row.has("target") and row.has("final_elo"):
			_label(card,"%d → %d ELO · цель %d"%[int(row["start"]),int(row["final_elo"]),int(row["target"])],16,TEXT)
			var goal:=Service.Terms.distance(row)
			var achieved:=Service.Terms.achieved(row,int(row["final_elo"]),int(row.get("maps",0)))
			DuoStyle.ratio(card,achieved,goal,GREEN if success else AMBER)
		var figures:=_flow(card)
		DuoStyle.metric(figures,"Матчей",str(row.get("maps",0)),TEXT)
		DuoStyle.metric(figures,"Тебе","$%d"%int(row.get("paid",0)),GREEN)
		DuoStyle.metric(figures,"Напарнику","$%d"%int(row.get("helper_paid",0)),Color("#8ab9ef"))
		var charges:=_flow(card)
		if row.has("fee"): DuoStyle.chip(charges,"Комиссия $%d"%int(row["fee"]),MUTED)
		if row.has("refund"): DuoStyle.chip(charges,"Возврат $%d"%int(row["refund"]),AMBER)
		if not success: DuoStyle.chip(charges,DuoStyle.status_text(str(row.get("status","MISSING"))),AMBER)
	_duo_pager(history,"history",duo_history_page,visible_rows.size(),6)

func _duo_payment_panel(parent: Control,active: Dictionary,progress: Dictionary,full: Dictionary,paired: bool) -> void:
	var box:=DuoStyle.surface(parent,BG,Color("#354a4c"),11)
	box.name="DarknetDuoPayment"
	_label(box,"Расчёт выплат",19,TEXT)
	_label(box,"При полном выполнении в паре" if paired else "Если пригласить напарника и выполнить цель",12,MUTED)
	var totals:=_flow(box)
	DuoStyle.metric(totals,"В резерве","$%d"%int(full["escrow"]),TEXT)
	DuoStyle.metric(totals,"Тебе","$%d"%int(full["lead"]),GREEN)
	DuoStyle.metric(totals,"Напарнику","$%d"%int(full["helper"]),Color("#8ab9ef"))
	DuoStyle.metric(totals,"Комиссия","$%d"%int(full["fee"]),AMBER)
	var bar:=HBoxContainer.new()
	bar.add_theme_constant_override("separation",2)
	bar.custom_minimum_size.y=12
	box.add_child(bar)
	for key in ["lead","helper","fee"]:
		var amount:=int(full[key])
		if amount<=0: continue
		var cell:=Panel.new()
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cell.size_flags_stretch_ratio=float(amount)
		var ink:=GREEN if key=="lead" else (Color("#76a9e8") if key=="helper" else AMBER)
		cell.add_theme_stylebox_override("panel",host._make_style(ink,ink,3))
		cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
		bar.add_child(cell)
	_label(box,"Зелёный — ведущий · синий — напарник · янтарный — комиссия",12,MUTED)
	if progress.get("status")=="MISSING":
		_label(box,"Расчёт текущего закрытия недоступен: не найден аккаунт договора.",12,AMBER)
		return
	var current:=Service.duo_payment(active,int(progress.get("achieved",0)),progress.get("status")=="READY",progress.get("status") in ["BANNED","SERVICE_REMOVED"],paired)
	_label(box,"Если закрыть договор сейчас",16,TEXT)
	var cells:=_flow(box)
	DuoStyle.metric(cells,"Тебе","$%d"%int(current["lead"]),GREEN)
	DuoStyle.metric(cells,"Напарнику","$%d"%int(current["helper"]),Color("#8ab9ef"))
	DuoStyle.metric(cells,"Возврат клиенту","$%d"%int(current["refund"]),AMBER)
	DuoStyle.metric(cells,"Комиссия","$%d"%int(current["fee"]),MUTED)
	_label(box,"Предварительный расчёт, не выплата. Деньги перечисляются только при фактическом закрытии договора.",12,MUTED)

func _confirm_duo_offer(id: String,owner: String,share: int) -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.title="Предложение напарнику"
	dialog.dialog_text="%s получит $%d при выполнении цели. Чистая выплата делится поровну; при неполном выполнении обе доли уменьшаются. Отказ сохраняется до следующего игрового дня."%[Data.alias(owner,c),share]
	add_child(dialog)
	dialog.confirmed.connect(func():dialog.queue_free();_service_action("invite_duo",id))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(460,220))

func _duo_directory(s: Dictionary,day: int) -> void:
	var box:=_box(root_body)
	box.name="DarknetDuoDirectory"
	_label(box,"РАБОЧИЕ СВЯЗИ",12,MARKET_ACCENT)
	_label(box,"Твои напарники",20,TEXT)
	var rows:=Service.Work.partner_directory(s,"you",day)
	if rows.is_empty():
		_label(box,"Здесь появятся люди, с которыми ты действительно выполнял заказы.",13,MUTED)
		return
	duo_directory_page=mini(duo_directory_page,maxi(0,ceili(float(rows.size())/6.0)-1))
	var cards:=_flow(box)
	for row in rows.slice(duo_directory_page*6,duo_directory_page*6+6):
		var id:=str(row["id"])
		var card:=DuoStyle.surface(cards,BG,EDGE,11,250)
		_duo_identity(card,id,"Рабочая связь",MUTED)
		var heading:=_flow(card)
		var kind:=str(row["kind"])
		var title: String=str({"TRUSTED":"Проверенный","KNOWN":"Знакомый","COOLDOWN":"Перерыв","RISK":"Риск","NEW":"Новый"}.get(kind,kind))
		DuoStyle.chip(heading,title,GREEN if kind in ["TRUSTED","KNOWN"] else AMBER)
		var stats:=_flow(card)
		DuoStyle.metric(stats,"Выполнено",str(row["done"]),GREEN)
		DuoStyle.metric(stats,"Не выполнено",str(row["failed"]),AMBER)
		var count:=int(row["done"])+int(row["failed"])
		if count>0:
			_label(card,"Успешность: %d%%"%roundi(100.0*int(row["done"])/count),12,MUTED)
			DuoStyle.ratio(card,int(row["done"]),count)
		if int(row["tracked"])>0:
			DuoStyle.metric(stats,"Твой доход","$%d"%int(row["earned"]),GREEN)
			DuoStyle.metric(stats,"Матчей",str(row["maps"]),TEXT)
		if int(row["tracked"])<int(row["done"])+int(row["failed"]):
			_label(card,"Доход и матчи доступны только для договоров после обновления.",12,MUTED)
		_label(card,"Последний договор: "+_duo_date(int(row["last"])),12,MUTED)
		if int(row["retry_day"])>day: _label(card,"Новое сотрудничество не раньше дня %d"%int(row["retry_day"]),12,AMBER)
	_duo_pager(box,"partners",duo_directory_page,rows.size(),6)
	_label(box,"Связи отражают только твой опыт. Рабочая репутация не создаёт дружбу в FACEIT или LINK.",12,MUTED)

func _duo_schedule_panel(parent: Control,active: Dictionary,partner: String,day: int,minute: int) -> void:
	var box:=DuoStyle.surface(parent,BG,EDGE,11)
	_label(box,"Окна для совместной игры",19,TEXT)
	var rows:=Service.Work.helper_windows(Trade.person(c,partner),active,day,minute,c)
	for row in rows:
		var line:=_flow(box)
		var offset:=int(row["day"])-day
		_label(line,("Сегодня" if offset==0 else ("Завтра" if offset==1 else "Послезавтра"))+" · "+_duo_date(int(row["day"])),13,TEXT)
		DuoStyle.chip(line,"%d ч %02d мин"%[int(row.get("minutes",0))/60,int(row.get("minutes",0))%60],GREEN if int(row.get("minutes",0))>0 else MUTED)
		if row["windows"].is_empty(): _label(line,"Нет полного свободного окна",12,AMBER)
		for window in row["windows"]:
			var start:=int(window["start"])
			var end:=int(window["end"])
			_label(line,"%02d:%02d – %02d:%02d"%[start/60,start%60,end/60,end%60],13,GREEN)
		var timeline:=DuoTimeline.new()
		box.add_child(timeline)
		timeline.setup(row["windows"],minute if offset==0 else -1)
	if rows.is_empty(): _label(box,"До окончания договора нет прогнозируемых дней.",12,MUTED)
	_label(box,"Прогноз свободного времени NPC, не бронь. Сон, работа, матчи и внезапные дела могут изменить доступность.",12,MUTED)

func _confirm_duo_rebind(slot: String,elo: int) -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.title="Согласовать другой аккаунт?"
	dialog.dialog_text="Напарник использует свой существующий аккаунт с %d ELO. Сумма, срок, заработанный прогресс и доли не изменятся."%elo
	add_child(dialog)
	dialog.confirmed.connect(func():dialog.queue_free();_service_action("rebind_duo",slot))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(430,190))

func _confirm_duo_release() -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.title="Отказаться от напарника?"
	dialog.dialog_text="До первого матча выплата напарнику ещё не заработана. После отказа продолжишь заказ самостоятельно."
	add_child(dialog)
	dialog.confirmed.connect(func():dialog.queue_free();_service_action("release_duo",""))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(430,180))

func _host_busy() -> bool:
	return host.match_busy or host.activity_busy or host.planner_running or host.room_open

func _service_busy_reason() -> String:
	if host.match_busy: return "Сначала заверши текущий матч."
	if host.activity_busy: return "Сначала закончи текущую активность."
	if host.planner_running: return "Дождись завершения работы планировщика."
	if host.room_open: return "Сначала выйди из комнаты матча."
	return ""

func _registration_block() -> String:
	var reason:=_service_busy_reason()
	return Service.registration_block(c) if reason.is_empty() else reason

func _work_block() -> String:
	var reason:=_service_busy_reason()
	return Service.player_work_block(c) if reason.is_empty() else reason

func _work() -> void:
	var s:=Service.state(c)
	var registered:=Service.player_registered(c)
	if not s["active"].is_empty():
		_active_job(_box(root_body),s)
		_worker_profile(s,registered)
	else:
		_worker_profile(s,registered)
		_jobs(_box(root_body),s)
	_worker_report(_box(root_body),s)

func _edit_profile() -> void:
	editing_profile=not editing_profile
	if not editing_profile:
		draft_elo=-1
		draft_name=null
	_render()

func _worker_profile(s: Dictionary,registered: bool) -> void:
	var current:=Service.player_claimed_elo(c)
	var blocked:=_registration_block()
	var free:=Accounts.free_slots(c)
	if registered and not editing_profile:
		var brief:=_box(root_body)
		var bar:=_flow(brief)
		bar.add_child(Badge.make(current,true,48))
		var copy:=VBoxContainer.new()
		copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		copy.custom_minimum_size.x=238
		bar.add_child(copy)
		_label(copy,"ПРОФИЛЬ БУСТЕРА    /    "+Data.alias("you",c),13,MARKET_ACCENT)
		_label(copy,"Заявлено %d ELO   ·   Тариф %d%%"%[current,Service.player_tariff(c)],19)
		_stat(bar,"Репутация","%d/100"%Service.rating(s,"you"),GREEN)
		_stat(bar,"Свободные слоты","%d / %d"%[free,Accounts.LIMIT])
		var edit:=_button(bar,"Изменить профиль",_edit_profile)
		edit.name="DarknetEditProfile"
		edit.custom_minimum_size.x=155
		edit.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		edit.disabled=not blocked.is_empty()
		if edit.disabled:
			edit.tooltip_text=blocked
			_label(brief,blocked,14,AMBER)
		return
	var layout:=_split(root_body)
	var form:=_box(layout)
	var spacious:=SharedUI.workspace_size(host).x>=1450
	if spacious:
		for side in ["top","bottom","left","right"]: form.get_parent().add_theme_constant_override("margin_"+side,24)
	form.get_parent().get_parent().size_flags_stretch_ratio=1.42
	form.add_theme_constant_override("separation",16 if spacious else 12)
	_label(form,"AnyELO    /    ПРОФИЛЬ ИСПОЛНИТЕЛЯ",14,MARKET_ACCENT)
	_label(form,"Ник и рейтинг" if registered else "Стать бустером",40 if spacious else 32)
	var saved_name:=Data.alias("you",c)
	_label(form,"Ник в AnyELO   ·   виден заказчикам и напарникам",15,MUTED)
	var name_row:=HBoxContainer.new()
	name_row.add_theme_constant_override("separation",12)
	form.add_child(name_row)
	var nick:=LineEdit.new()
	nick.name="DarknetBoosterName"
	nick.placeholder_text="Ник бустера"
	nick.max_length=Data.Handles.LIMIT
	nick.text=saved_name if draft_name==null else str(draft_name)
	nick.clear_button_enabled=true
	nick.select_all_on_focus=true
	nick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	nick.custom_minimum_size.y=42
	nick.add_theme_font_size_override("font_size",19)
	name_row.add_child(nick)
	_button(name_row,"Другой ник",func():
		while true:
			name_pick=(name_pick+1)%Data.Handles.PICKS.size()
			if Data.Handles.PICKS[name_pick]!=nick.text: break
		nick.text=Data.Handles.PICKS[name_pick]
		nick.text_changed.emit(nick.text))
	var warning:=_label(form,"",14,AMBER)
	var rating:=HBoxContainer.new()
	rating.add_theme_constant_override("separation",14)
	form.add_child(rating)
	var actual:=int(Accounts.primary(c,"elo",650))
	var level:=CenterContainer.new()
	level.custom_minimum_size.x=52
	rating.add_child(level)
	var input:=SpinBox.new()
	input.name="DarknetBoosterClaimElo"
	input.min_value=400
	input.max_value=5000
	input.step=1
	input.suffix=" ELO"
	input.value=draft_elo if draft_elo>=0 else current
	input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	input.get_line_edit().add_theme_font_size_override("font_size",23)
	input.get_line_edit().select_all_on_focus=true
	input.update_on_text_changed=true
	input.tooltip_text="Заявленный рейтинг от 400 до 5000 ELO"
	rating.add_child(input)
	var mine:=_button(rating,"Мой ELO · %d"%actual,func(): input.value=actual)
	mine.tooltip_text="Подставить ELO основного аккаунта"
	var hint:=_label(form,"",16,GREEN)
	_label(form,"Рейтинг не проверяется и не усиливает игрока. Оплата зависит от фактического прогресса.",14,MUTED)
	var actions:=_flow(form)
	var submit:=_button(actions,"Сохранить профиль" if registered else "Зарегистрироваться бустером   →",func():
		input.apply()
		_service_action("update_claim" if registered else "register",str(int(input.value)),nick.text),true)
	submit.name="DarknetBoosterUpdateElo" if registered else "DarknetBoosterRegister"
	submit.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_primary(submit)
	if registered: _button(actions,"Отмена",_edit_profile)
	var validate:=func():
		var problem:=Data.Handles.error(nick.text)
		warning.text=problem
		warning.visible=not problem.is_empty()
		var unchanged:=registered and int(input.value)==current and nick.text.strip_edges()==saved_name
		submit.disabled=not blocked.is_empty() or unchanged or warning.visible
		submit.tooltip_text=problem if warning.visible else (blocked if not blocked.is_empty() else ("Измени ник или рейтинг." if unchanged else submit.text))
	nick.text_changed.connect(func(value: String):
		draft_name=value
		validate.call())
	var update:=func(value: float):
		for child in level.get_children():
			level.remove_child(child)
			child.queue_free()
		level.add_child(Badge.make(int(value),true,52))
		hint.text="Цель заказа до %d ELO   ·   требуется запас 100 ELO"%int(value-100)
		validate.call()
	update.call(input.value)
	input.value_changed.connect(func(value: float):
		draft_elo=int(value)
		update.call(value))
	if not blocked.is_empty(): _label(form,blocked,15,AMBER)
	var guide:=_box(layout,Color("#211d32"))
	if spacious:
		for side in ["top","bottom","left","right"]: guide.get_parent().add_theme_constant_override("margin_"+side,24)
		guide.add_theme_constant_override("separation",14)
	_label(guide,"ДОСТУП К РАБОТЕ",14,MUTED)
	_label(guide,("Можно изменить профиль" if registered else "Можно зарегистрироваться") if blocked.is_empty() else "Доступ ограничен",22,GREEN if blocked.is_empty() else AMBER)
	_label(guide,"Свободно слотов FACEIT   ·   %d из %d"%[free,Accounts.LIMIT],16)
	var slots:=HBoxContainer.new()
	guide.add_child(slots)
	for i in Accounts.LIMIT:
		var segment:=ColorRect.new()
		segment.custom_minimum_size.y=7
		segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		segment.color=GREEN if i>=Accounts.LIMIT-free else EDGE
		slots.add_child(segment)
	_label(guide,"Один слот нужен для аккаунта заказчика.",14,MUTED)
	guide.add_child(HSeparator.new())
	var steps:=["Выбери ник и укажи ELO для каталога.","Выбери заказ и подай заявку.","Достигни цели и верни аккаунт для выплаты."]
	for i in steps.size():
		var step:=HBoxContainer.new()
		step.add_theme_constant_override("separation",14)
		guide.add_child(step)
		_label(step,"0%d"%(i+1),16,MARKET_ACCENT).autowrap_mode=TextServer.AUTOWRAP_OFF
		_label(step,steps[i],16).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if not Service.customer_order(c).is_empty():
		_label(guide,"Чтобы взять работу, сначала закрой свой заказ.",14,AMBER)
	_button(guide,"Условия, комиссия и риски",_view.bind("risks"))

func _worker_report(box: VBoxContainer,s: Dictionary) -> void:
	_label(box,"Результаты работы",22)
	var stats:=_flow(box)
	_stat(stats,"Заработано","$%d"%int(s["earned"]),GREEN)
	_stat(stats,"Выполнено",str(int(s["completed"])))
	_stat(stats,"Сорвано",str(int(s["cancelled"])),AMBER)
	_stat(stats,"Репутация","%d/100"%Service.rating(s,"you"))
	var clients:=Service.Business.client_summary(s,"you")
	var relationships:=_flow(box)
	_stat(relationships,"Довольные клиенты",str(clients["satisfied"]),GREEN)
	_stat(relationships,"Повторные клиенты",str(Service.repeat_clients(s,"you")))
	var trust:=Service.Work.relationship_summary(s,"you")
	_stat(relationships,"Доверенный круг",str(trust["circle"]),GREEN)
	_stat(relationships,"Недоверие клиентов",str(trust["distrust"]),AMBER)
	_label(box,"Постоянные клиенты могут дать тебе приоритет. После его окончания заявку видят все.",14,MUTED)
	var month:=Service.Business.totals(s,"you",Service.Business.month_key(int(c.get("day",1))))
	_stat(relationships,"Выплаты за месяц","$%d"%int(month["earned"]),GREEN)
	var links:=_flow(box)
	_button(links,"Финансы и архив",_view.bind("deals"))
	var tracked:=int(s.get("work_maps",0))
	if tracked>0: _label(box,"Учтено матчей: %d · Раундов: %d (с этого обновления)"%[tracked,int(s.get("work_rounds",0))],13,MUTED)
	_label(box,"Резерв заказчика · цель ELO и срок · риск блокировки. Число матчей не ограничено; оплата за реальный прогресс.",13,MUTED)
	_label(box,"Исполнители планируют несколько матчей в свободные часы; при отставании увеличивают рабочую смену. Сон, работа и лимиты FACEIT сохраняются.",12,MUTED)
	_button(links,"Условия и риски",_view.bind("risks"))
	if not s["npc_helpers"].is_empty(): _label(box,"Совместных договоров NPC: %d"%s["npc_helpers"].size(),13,MUTED)

func _active_job(box: VBoxContainer,s: Dictionary) -> void:
	var active: Dictionary=s["active"]
	if not active.is_empty():
		var p := Service.progress(c)
		_label(box,"%s · %d → %d ELO · %s"%["Буст",active["start"],active["target"],Data.private_alias(str(active["client"]))],20)
		_contract_dashboard(box,active,p,false)
		var full_net:=int(active["escrow"])-Service.Terms.fee(int(active["escrow"]),int(active.get("tariff_version",Service.Terms.LEGACY_TARIFF_VERSION)))
		if not str(active.get("helper","")).is_empty(): full_net-=floori(float(full_net)/2.0)
		_label(box,"К получению сейчас $%d · при выполнении $%d"%[int(p.get("payable",0)),full_net],18,GREEN)
		var duo_button:=_button(box,"Управление парным бустом" if not str(active.get("helper","")).is_empty() else "Найти напарника",_set_boost_mode.bind("duo"))
		duo_button.name="DarknetOpenDuo"
		var status := str(p.get("status",""))
		_label(box,str({"ACTIVE":"В работе","READY":"Цель выполнена","EXPIRED":"Срок истёк","BANNED":"Блокировка","INELIGIBLE":"Контракт TIER 1","SERVICE_REMOVED":"Услуга отключена · полный возврат"}.get(status,status)),14,RED if status!="READY" else GREEN)
		var request: Dictionary=active.get("extension_request",{})
		if request.is_empty() and Service.extension_available(c,active,"you",int(c.get("day",1))):
			_button(box,"Запросить ещё %d дней"%Service.Business.extension_days(active),_service_action.bind("extend",""))
		elif not request.is_empty():
			_label(box,"Продление: "+str({"ACCEPTED":"согласовано","DECLINED":"отклонено","PENDING":"ожидает ответа"}.get(request.get("status",""),"")),13,AMBER)
		var claim := _button(box,"Вернуть аккаунт и получить оплату",_service_action.bind("claim",""),true)
		claim.name="DarknetClaimService"
		_primary(claim)
		claim.disabled=status!="READY"
		if claim.disabled: claim.tooltip_text=claim.text+"\n"+"Выплата доступна после выполнения условий договора."
		_button(box,"Отменить и вернуть аккаунт",_confirm_contract_close.bind(false))
		return

func _job_rows(s: Dictionary) -> Array:
	return Service.offers(c) if bool(s.get("posted_initialized",false)) else []

func _jobs(box: VBoxContainer,s: Dictionary) -> void:
	var all_rows:=_job_rows(s)
	var rows: Array=all_rows.duplicate()
	var claimed_elo:=Service.player_claimed_elo(c)
	if job_eligible: rows=rows.filter(func(row):return claimed_elo>=int(row["target"])+100)
	if job_sort==1: rows.sort_custom(func(a,b):return int(a["price"])>int(b["price"]) if int(a["price"])!=int(b["price"]) else str(a["id"])<str(b["id"]))
	elif job_sort==2: rows.sort_custom(func(a,b):return int(a.get("search_deadline",a.get("deadline",0)))<int(b.get("search_deadline",b.get("deadline",0))) if int(a.get("search_deadline",a.get("deadline",0)))!=int(b.get("search_deadline",b.get("deadline",0))) else str(a["id"])<str(b["id"]))
	var heading:=_flow(box)
	var caption:=_label(heading,"Биржа заказов   ·   %d"%rows.size(),24)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.custom_minimum_size.x=238
	var filters:=_flow(heading)
	filters.custom_minimum_size.x=380 if SharedUI.workspace_size(host).x>=800 else 0
	var sort:=OptionButton.new()
	sort.name="DarknetJobSort"
	for title in ["По близости ELO","По бюджету","Скоро истекают"]: sort.add_item(title)
	sort.select(job_sort)
	filters.add_child(sort)
	sort.item_selected.connect(func(i):job_sort=i;job_page=0;_render())
	var eligible:=CheckBox.new()
	eligible.name="DarknetJobEligible"
	eligible.text="Подходящие по ELO"
	eligible.button_pressed=job_eligible
	filters.add_child(eligible)
	eligible.toggled.connect(func(value):job_eligible=value;job_page=0;_render())
	var controls:=_flow(box)
	controls.visible=rows.size()>JOB_PAGE_SIZE
	var pages:=maxi(1,ceili(float(rows.size())/JOB_PAGE_SIZE))
	job_page=clampi(job_page,0,pages-1)
	_label(controls,"Найдено: %d · %d/%d"%[rows.size(),job_page+1,pages],13,MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var prev:=_button(controls,"← Назад",_job_page.bind(-1))
	prev.disabled=job_page==0
	var next:=_button(controls,"Далее →",_job_page.bind(1))
	next.disabled=job_page+1>=pages
	var work_block:=_work_block()
	if not work_block.is_empty(): _label(box,work_block,15,AMBER)
	if rows.is_empty():
		if all_rows.is_empty():
			_label(box,"Пока нет открытых заказов. Биржа обновляется каждый игровой день.",15,MUTED)
		else:
			_label(box,"Нет заказов под заявленный ELO %d. Подними заявленный рейтинг или отключи фильтр «Подходящие по ELO»." % claimed_elo,13,AMBER)
			_button(box,"Показать все заказы",func(): job_eligible=false; job_page=0; _render())
	var curve:=Service.player_capacity(c,int(c.get("day",1))) if not rows.is_empty() else []
	var cards:=GridContainer.new()
	cards.columns=2 if SharedUI.workspace_size(host).x>=1450 and rows.size()>1 else 1
	cards.add_theme_constant_override("h_separation",14)
	cards.add_theme_constant_override("v_separation",14)
	box.add_child(cards)
	for row in rows.slice(job_page*JOB_PAGE_SIZE,(job_page+1)*JOB_PAGE_SIZE):
		var card:=_box(cards,RAISED)
		var line:=_flow(card)
		var kind_label:="БУСТ"
		_label(line,kind_label,12,GREEN).autowrap_mode=TextServer.AUTOWRAP_OFF
		_label(line,Data.private_alias(str(row["client"])),13,MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var overview:=_flow(card)
		overview.add_child(Badge.make(int(row["start"]),host.ui_language=="ru",38))
		var goal:=_label(overview,"%d → %d ELO"%[row["start"],row["target"]],21)
		goal.autowrap_mode=TextServer.AUTOWRAP_OFF
		goal.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		_stat(overview,"Резерв заказчика","$%d"%int(row["price"]),GREEN)
		_stat(overview,"Срок работы","%d дн."%Service.Policy.work_term(row))
		_label(card,"Поиск исполнителя ещё %d дн."%maxi(0,int(row.get("search_deadline",row.get("deadline",0)))-int(c.get("day",1))),12,MUTED)
		var priority:=Service.Business.priority_workers(row,int(c.get("day",1)))
		var block:=work_block if not work_block.is_empty() else Service.bid_block(c,row)
		if not block.is_empty():
			if work_block.is_empty(): _label(card,block,13,AMBER)
		elif priority.has("you"): _label(card,"Ты в доверенном круге. Отклики всё равно сравниваются.",13,GREEN)
		elif int(row.get("player_priority_until",0))>=int(c.get("day",1)):
			_label(card,"Можно откликнуться до автоподбора. Отбор остаётся конкурсным.",12,GREEN)
		var regular:=Service.player_offer(c,row,false,curve)
		var flexible:=Service.player_offer(c,row,true,curve)
		if not regular.is_empty():
			_label(card,"Прогноз: %d матчей по плану / %d ориентир · до дня %d"%[int(regular["scheduled_maps"]),int(regular["estimated_maps"]),int(regular["due"])],12,MUTED)
			_forecast_line(card,regular)
		var space:=Control.new()
		space.size_flags_vertical=Control.SIZE_EXPAND_FILL
		card.add_child(space)
		var actions:=_flow(card)
		var net:=maxi(0,int(regular.get("quote",0))-Service.Terms.fee(int(regular.get("quote",0)),Service.order_tariff_version(row)))
		var btn:=_button(actions,"Заявка · чистыми $%d"%net,_service_action.bind("bid",str(row["id"]),null,Service.bid_confirmation(row,regular)),true)
		btn.name="DarknetAcceptService_"+str(row["id"])
		_primary(btn)
		btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		btn.disabled=not block.is_empty() or regular.is_empty() or int(regular.get("quote",0))>int(row["price"])
		if btn.disabled:
			btn.tooltip_text=block
			if block.is_empty():
				var reason:="Стандартные условия недоступны." if regular.is_empty() else "Тариф выше бюджета заказчика."
				btn.tooltip_text=reason
				_label(card,reason,13,AMBER)
		if not flexible.is_empty():
			var alt:=_button(actions,"Встречная $%d · до дня %d"%[int(flexible["quote"]),int(flexible["due"])],_service_action.bind("bid_flexible",str(row["id"]),null,Service.bid_confirmation(row,flexible)))
			alt.disabled=not block.is_empty() or int(flexible["quote"])>int(row["price"])
			if alt.disabled: alt.tooltip_text=block if not block.is_empty() else "Цена выше бюджета заказчика."

func _boosters() -> void:
	var directory = load("res://scripts/darknet_executor_directory.gd").new()
	directory.name = "DarknetExecutorDirectory"
	root_body.add_child(directory)
	directory.setup(self)

func _forecast_line(parent: Control,offer: Dictionary) -> void:
	var estimate: Dictionary=offer.get("completion_forecast",{})
	if int(estimate.get("percent",-1))<0: return
	var percent:=int(estimate["percent"])
	_label(parent,"Оценка цели к сроку: ~%d%% · выборка %d матчей"%[percent,int(estimate["sample"])],13,AMBER if percent<50 else GREEN)
	if bool(estimate.get("similar_rating",false)): _label(parent,"Опыт на близком ELO",11,MUTED)
	elif int(estimate["sample"])<12: _label(parent,"Мало подтверждённых матчей — высокая неопределённость",11,AMBER)
	_label(parent,"Модельная оценка, не гарантия. Учитывает график и доступные реальные результаты.",11,MUTED)

func _business_finances(parent: Control,totals: Dictionary) -> void:
	var key:=Service.Business.month_key(int(c.get("day",1)))
	var current_year:=key.substr(0,4)
	var years: Array=[current_year]
	for month in Service.Business.months(totals,"you"):
		var value:=str(month).substr(0,4)
		if not value in years: years.append(value)
	years.sort()
	years.reverse()
	if not finance_year in years: finance_year=current_year
	var year:=finance_year
	var card:=_box(parent,RAISED)
	var toolbar:=_flow(card)
	var heading:=_label(toolbar,"Финансы бустера",22)
	heading.custom_minimum_size.x=220
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var select:=OptionButton.new()
	select.name="DarknetFinanceYear"
	for value in years: select.add_item(str(value))
	select.select(years.find(year))
	select.custom_minimum_size=Vector2(120,36)
	toolbar.add_child(select)
	select.item_selected.connect(func(i):finance_year=str(years[i]);_render())
	var month_select:=OptionButton.new()
	month_select.name="DarknetFinanceMonth"
	month_select.add_item("Текущий месяц")
	for month in range(1,13): month_select.add_item("%s-%02d"%[year,month])
	month_select.select(finance_month)
	month_select.custom_minimum_size=Vector2(175,36)
	toolbar.add_child(month_select)
	month_select.item_selected.connect(func(i):finance_month=i;_render())
	var month_key:=key if finance_month==0 else "%s-%02d"%[year,finance_month]
	for period in [month_key,year]:
		var data:=Service.Business.totals(totals,"you",period)
		_label(card,("Текущий месяц · " if period==month_key and finance_month==0 else ("Месяц · " if period==month_key else "Год · "))+period,14,MUTED)
		var metrics:=_flow(card)
		_stat(metrics,"Чистые выплаты","$%d"%int(data["earned"]),GREEN)
		_stat(metrics,"Расходы на буст","$%d"%int(data["spent"]),AMBER)
		_stat(metrics,"Выполнено / сорвано","%d / %d"%[data["completed"],data["failed"]])
		_stat(metrics,"Матчи",str(data["maps"]))
		var closed:=int(data["completed"])+int(data["failed"])
		_stat(metrics,"Успешность","%d%%"%roundi(100.0*int(data["completed"])/closed) if closed>0 else "—")
		var net:=int(data["earned"])-int(data["spent"])
		_stat(metrics,"Итог по бусту",("$%d"%net) if net>=0 else ("−$%d"%absi(net)),GREEN if net>=0 else AMBER)
	var months:=Service.Business.year_months(totals,"you",year)
	_label(card,"Доходы и расходы · 12 месяцев",16)
	var legend:=_flow(card)
	_label(legend,"● Выплаты",12,GREEN)
	_label(legend,"● Расходы",12,AMBER)
	var chart:=FinanceChart.new()
	card.add_child(chart)
	chart.setup(months,int(key.substr(5,2)) if year==current_year else 12,host.ui_language)
	for data in months:
		var month:=str(data["month"])
		if month>key: continue
		_label(card,"%s  ·  +$%d  /  −$%d  ·  %d / %d"%[month,data["earned"],data["spent"],data["completed"],data["failed"]],13,MUTED)
	_label(card,"Учитываются закрытые договоры. Старые данные — только сохранившаяся история; активный резерв не считается доходом.",11,MUTED)

func _deals() -> void:
	_section(root_body,"Мои сделки","История денег, заказов и объявлений в одном месте.")
	var finances:=_box(root_body)
	var wallet:=Service.Wallet.wallet(c,"you")
	var totals:=Service.state(c)
	_business_finances(root_body,totals)
	var finance_stats:=_flow(finances)
	_stat(finance_stats,"Заработано","$%d"%int(wallet.get("darknet_service_earned",totals["earned"])),GREEN)
	_stat(finance_stats,"Списано за заказы","$%d"%int(wallet.get("darknet_service_spent",0)),AMBER)
	_stat(finance_stats,"Перепродажа","$%d"%int(Trade.state(c)["resale_profit"].get("you",0)))
	_label(finances,"Списания включают текущий резерв; возвраты уже вычтены.",12,MUTED)
	for h in totals["history"].slice(0,12):
		_label(finances,"День %d · %d → %d ELO · +$%d · Комиссия $%d"%[int(h["closed"]),int(h["start"]),int(h.get("final_elo",h["start"])),int(h["paid"]),int(h["fee"])],13,GREEN)
	var customer:=_box(root_body)
	_label(customer,"Мои заказы на буст",18)
	var found_order:=false
	for row in Service.state(c)["npc_history"]:
		if row["client"]!="you": continue
		found_order=true
		var status: String=str({"COMPLETED":"Выполнен","UNASSIGNED":"Не принят","CANCELLED":"Отменён","EXPIRED":"Срок истёк","BANNED":"Блокировка","INELIGIBLE":"Исполнитель недоступен"}.get(row["status"],row["status"]))
		var card:=_box(customer,BG)
		var executor:=str(row.get("executor",""))
		_label(card,Data.alias(executor,c) if not executor.is_empty() else "Без исполнителя",16,TEXT)
		_label(card,"%d → %d ELO · %s"%[int(row["start"]),int(row.get("final_elo",row["start"])),status if host.ui_language=="ru" else str(row["status"])],16,GREEN if row["status"]=="COMPLETED" else AMBER)
		var stats:=_flow(card)
		_stat(stats,"Матчей",str(int(row.get("maps",0))))
		_stat(stats,"Списано за работу","$%d"%int(row.get("paid",0)))
		_stat(stats,"Возврат","$%d"%int(row.get("refund",0)),GREEN)
		_label(card,"Закрыт: день %d"%int(row.get("closed",0)),12,MUTED)
		if Room.participant(row,executor,"you"): _contract_room(card,row,executor,false)
	if not found_order: _label(customer,"Нет закрытых заказов",12,MUTED)
	var market:=Trade.state(c)
	var active:=_box(root_body)
	_label(active,"Мои объявления",18)
	var found:=false
	for uid in market["listings"]:
		var lot: Dictionary=market["listings"][uid]
		if lot["seller"]!="you": continue
		found=true
		var account:=Trade.find(c,"you",str(uid))
		var row:=_flow(active)
		_label(row,"%s · $%d"%[str(account.get("name","—")),int(lot["price"])])
		_button(row,"Снять",_trade.bind("cancel",str(uid),0))
	if not found: _label(active,"Нет активных объявлений",12,MUTED)
	var history:=_box(root_body)
	_label(history,"История сделок",18)
	_label(history,"Прибыль перепродажи: $%d"%int(market["resale_profit"].get("you",0)),14,GREEN)
	var ids: Array=market["history"].keys()
	ids.sort_custom(func(a,b):return int(a)>int(b))
	var count:=0
	for id in ids:
		var deal: Dictionary=market["history"][id]
		var sold: bool=deal["seller"]=="you"
		if not sold and deal["buyer"]!="you": continue
		_label(history,"%s · %s · %d ELO · %s$%d"%["Продажа" if sold else "Покупка",str(deal["name"]),int(deal["elo"]),"+" if sold else "-",int(deal["price"])-int(deal["fee"]) if sold else int(deal["price"])],13,GREEN if sold else RED)
		count+=1
		if count>=50: break
	if count==0: _label(history,"Пока нет завершённых сделок",12,MUTED)
	_label(root_body,"Старые черновики и заказы буста",14,MUTED)
	var data := Data.drafts(c)
	for kind in ["sale","boost"]:
		var card := _box(root_body)
		_label(card,"Продажа" if kind=="sale" else "Буст",17)
		var rows: Dictionary=data.get(kind,{})
		if rows.is_empty(): _label(card,"Нет черновиков",12,MUTED)
		for id in rows:
			var row: Dictionary=rows[id]
			var line := _flow(card)
			_label(line,"%s · %d ELO · %s"%[str(id),int(row["elo"]),("$%d"%int(row["amount"]) if kind=="sale" else "%d ELO"%int(row["amount"]))],13)
			_button(line,"Удалить",_save.bind(kind,str(id),0,true))

# Contract inbox is derived from actual state, not generated dialogue.
func _failure_text(row: Dictionary) -> String:
	var reasons: Dictionary={"NO_MATCHES":"Нет сыгранных матчей","MINIMUM_MAPS":"Меньше трёх матчей","NO_NET_ELO":"Нет чистого прироста к цели","TARGET_NOT_REACHED":"Цель не достигнута в срок","SEARCH_EXPIRED":"Истёк срок поиска исполнителя","ACCOUNT_CHANGED":"ELO изменился до назначения","ACCOUNT_UNAVAILABLE":"Аккаунт недоступен","CUSTOMER_UNAVAILABLE":"Заказчик недоступен","CUSTOMER_CANCELLED":"Заказчик снял заявку","SERVICE_REMOVED":"Услуга отключена · полный возврат"}
	return str(reasons.get(str(row.get("failure_reason","")),""))

func _business_attention() -> int:
	var s:=Service.state(c)
	var count:=0
	for row in s["posted"].values():
		if Service.Business.priority_workers(row,int(c.get("day",1))).has("you"): count+=1
	var order:=Service.customer_order(c)
	count+=int(order.get("extension_request",{}).get("status","")=="PENDING")
	var active: Dictionary=s["active"]
	if not active.is_empty():
		count+=int(Service.progress(c).get("status","")=="READY")
		count+=Room.unread(active,"you","you")
	if not str(order.get("executor","")).is_empty(): count+=Room.unread(order,str(order["executor"]),"you")
	for item in Room.history(c,"you"):
		count+=Room.unread(item["row"],str(item["executor"]),"you")
	return count

func _messages() -> void:
	_section(root_body,"Закрытые каналы","Личные сообщения участников, журнал договоров и расчёты. Не связаны с LINK или FACEIT.")
	var s:=Service.state(c)
	var current:=Service.customer_order(c)
	var own: Dictionary=s["active"]
	var priority_offers:=0
	for job in Service.offers(c):
		if not Service.Business.priority_workers(job,int(c.get("day",1))).has("you"): continue
		priority_offers+=1
		var offer:=_box(root_body,RAISED)
		_label(offer,"ПОВТОРНЫЙ ЗАКАЗ",12,GREEN)
		_label(offer,"%s  ·  %d → %d ELO"%[Data.private_alias(str(job["client"])),int(job["start"]),int(job["target"])],19)
		_label(offer,"Приоритет до завтра · резерв $%d"%int(job["price"]),13,MUTED)
		_button(offer,"К предложениям",_open_boost_mode.bind("work"),true)
	for row in [current,own]:
		if row.is_empty(): continue
		var box:=_box(root_body,RAISED)
		var other:=str(row.get("client","")) if row==own else str(row.get("executor",""))
		_label(box,(Data.private_alias(other) if row==own else Data.alias(other,c)) if not other.is_empty() else "Площадка AnyELO",18)
		_label(box,"Заказ %d → %d ELO · срок до дня %d"%[int(row["start"]),int(row["target"]),int(row["deadline"])],15)
		if row==current and other.is_empty():
			_label(box,"Заказ размещён. Доступные предложения находятся в разделе буста.",13,MUTED)
		else:
			_label(box,"Заказ принят · сыграно матчей: %d"%int(row.get("completed_maps",0)),13,MUTED)
		var request: Dictionary=row.get("extension_request",{})
		if request.get("status","")=="PENDING": _label(box,"Запрос продления: +%d дн. · ожидает ответа"%int(request.get("days",0)),13,AMBER)
		elif request.get("status","")=="DECLINED": _label(box,"Продление отклонено",13,AMBER)
		elif bool(row.get("extended",false)): _label(box,"Продление согласовано в день %d"%int(row.get("extension_day",0)),13,GREEN)
		_button(box,"Открыть заказ",_open_boost_mode.bind("work" if row==own else "customer"),true)
		if not other.is_empty(): _contract_room(box,row,"you" if row==own else other,true)
	var closed: Array=s["history"].duplicate()
	for row in s["npc_history"]:
		if str(row.get("client",""))=="you": closed.append(row)
	closed.sort_custom(func(a,b):return int(a.get("closed",0))>int(b.get("closed",0)))
	var pages:=maxi(1,ceili(float(closed.size())/12.0))
	var archive_page:=clampi(int(host.get_meta("darknet_archive_page",0)),0,pages-1)
	var archive_nav:=_flow(root_body)
	archive_nav.visible=not closed.is_empty()
	_label(archive_nav,"Архив каналов · %d / %d"%[archive_page+1,pages],15,MUTED)
	for offset in [-1,1]:
		var button:=_button(archive_nav,"‹" if offset<0 else "›",_archive_page.bind(archive_page+offset))
		button.visible=pages>1
		button.disabled=archive_page+offset<0 or archive_page+offset>=pages
	for row in closed.slice(archive_page*12,(archive_page+1)*12):
		var box:=_box(root_body)
		var status:=str(row.get("status",""))
		var statuses: Dictionary={"COMPLETED":"Выполнен","EXPIRED":"Срок истёк","BANNED":"Блокировка","CANCELLED":"Отменён","UNASSIGNED":"Не принят","INELIGIBLE":"Недоступен","SERVICE_REMOVED":"Услуга отключена"}
		_label(box,"День %d · %s"%[int(row.get("closed",0)),str(statuses.get(status,status))],17,GREEN if status=="COMPLETED" else AMBER)
		_label(box,"Матчей: %d · выплата $%d · возврат $%d"%[int(row.get("maps",0)),int(row.get("paid",0)),int(row.get("refund",0))],13,MUTED)
		var why:=_failure_text(row)
		if not why.is_empty(): _label(box,why,12,RED)
		var executor:=str(row.get("executor","you" if row.get("client")!="you" else ""))
		if Room.participant(row,executor,"you"): _contract_room(box,row,executor,false)
	if priority_offers==0 and current.is_empty() and own.is_empty() and closed.is_empty():
		var panel:=_box(root_body)
		_label(panel,"Нет активных диалогов",22)
		_label(panel,"После заключения договора здесь появятся переписка, запросы на продление и итоговые выплаты.",16,MUTED)
		var actions:=_flow(panel)
		_button(actions,"Работа бустером  →",_open_boost_mode.bind("work"),true)
		_button(actions,"Заказать буст",_open_boost_mode.bind("customer"))

func _contract_room(parent: Control,row: Dictionary,executor: String,writable: bool) -> void:
	if not Room.participant(row,executor,"you"): return
	var token:=Room.key(row,executor)
	var peer:=executor if row.get("client")=="you" else str(row.get("client",""))
	var peer_name:=Data.alias(peer,c) if peer==executor else Data.private_alias(peer)
	var entries:=Room.messages(row,executor,"you",host.ui_language)
	var panel:=_box(parent,BG)
	_label(panel,"// "+"ЗАКРЫТЫЙ КАНАЛ"+"  ·  "+peer_name,12,AMBER)
	var route_key:=token if not token.is_empty() else "legacy:"+JSON.stringify([row.get("id",""),row.get("client",""),executor,row.get("closed",0)]).sha256_text()
	var opened: Dictionary=host.get_meta("darknet_room_open",{})
	var expanded:=bool(opened.get(route_key,false))
	var unread:=Room.unread(row,executor,"you")
	var count_label:=str(entries.size())+(" · новых %d"%unread if unread>0 else "")
	var channel_button:=_button(panel,("Свернуть" if expanded else "Открыть переписку")+"  ·  "+count_label,func():
		opened[route_key]=not expanded
		host.set_meta("darknet_room_open",opened)
		_render.call_deferred(),expanded)
	if not expanded: return
	var observer=load("res://scripts/chat_read_visibility.gd").attach(host,panel,func(indices: Array) -> Dictionary:
		if not Room.current_record(c,row,executor,"you"): return {}
		var changed:=Room.mark_read(row,executor,"you",indices,int(load("res://scripts/chat_read_visibility.gd").stamp(c)))
		var remaining:=Room.unread(row,executor,"you")
		channel_button.text="Свернуть"+"  ·  "+str(entries.size())+(" · новых %d"%remaining if remaining>0 else "")
		desktop.refresh_attention()
		return {"changed":changed,"confirmed":load("res://scripts/chat_read_visibility.gd").confirmed(Room.messages(row,executor,"you",host.ui_language),indices,"index",func(entry): return bool(entry["read"]))})
	var timeline:=ContractView.new()
	timeline.ru=host.ui_language=="ru"
	panel.add_child(timeline)
	timeline.render_timeline(timeline,row)
	var shown: Dictionary=host.get_meta("darknet_room_history",{})
	var count:=mini(entries.size(),maxi(20,int(shown.get(route_key,20))))
	var hidden_unread:=0
	for old in entries.slice(0,entries.size()-count):
		if not bool(old["mine"]) and not bool(old["read"]): hidden_unread+=1
	if hidden_unread>0:
		_button(panel,"Загрузить непрочитанные из архива · %d"%hidden_unread,func():
			shown[route_key]=entries.size()
			host.set_meta("darknet_room_history",shown)
			_render.call_deferred(),true)
	if count<entries.size():
		_button(panel,"Показать ещё сообщения",func():
			shown[route_key]=count+20
			host.set_meta("darknet_room_history",shown)
			_render.call_deferred())
	for entry in entries.slice(entries.size()-count):
		var bubble:=_box(panel,RAISED if bool(entry["mine"]) else PANEL)
		var author:="Ты" if bool(entry["mine"]) else peer_name
		_label(bubble,"%s  ·  %s %d  ·  %02d:%02d"%[author,"День",int(entry["day"]),floori(float(entry["minute"])/60.0),int(entry["minute"])%60],12,GREEN if bool(entry["mine"]) else AMBER)
		if entry.has("quoted_text"):
			var quote:=_box(bubble,BG)
			_label(quote,"↳ Ответ на сообщение",11,AMBER)
			_label(quote,str(entry["quoted_text"]),12,MUTED)
		_label(bubble,str(entry["text"]),14,TEXT)
		if bool(entry["mine"]): _label(bubble,str(load("res://scripts/chat_read_visibility.gd").delivery(host.ui_language=="ru",bool(entry["read"]),entry.get("read_minute"))),11,MUTED)
		elif not bool(entry["read"]): observer.watch(bubble,int(entry["index"]),bubble)
	if not entries.is_empty():
		var jump:=_button(panel,"К первому непрочитанному",func():
			var ancestor: Node=panel.get_parent()
			while ancestor!=null and not ancestor is ScrollContainer: ancestor=ancestor.get_parent()
			if ancestor is ScrollContainer:
				observer.navigation_scroll=ancestor
				observer.jump_unread())
		panel.move_child(jump,timeline.get_index()+1)
		jump.disabled=unread==0
	if entries.is_empty(): _label(panel,"Переписка пока пуста.",13,MUTED)
	if not writable or token.is_empty():
		_label(panel,"Архив: отправка недоступна.",12,MUTED)
		return
	if entries.size()>=Room.LIMIT:
		_label(panel,"Лимит канала достигнут. Старые сообщения сохранены.",12,AMBER)
		return
	var drafts: Dictionary=host.get_meta("darknet_room_drafts",{})
	var input:=LineEdit.new()
	input.name="DarknetPrivateMessage"
	input.placeholder_text="Сообщение участнику договора…"
	input.max_length=300
	input.text=str(drafts.get(token,""))
	input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_child(input)
	input.text_changed.connect(func(value: String):
		drafts[token]=value
		host.set_meta("darknet_room_drafts",drafts))
	_button(panel,"Отправить",_send_contract_message.bind(token,input),true)
	input.text_submitted.connect(func(_value: String): _send_contract_message(token,input))
	_label(panel,"Только участники договора. Ответ зависит от игрового времени и занятости. Переписка не изменяет условия заказа.",11,MUTED)

func _send_contract_message(token: String,input: LineEdit) -> void:
	if not is_instance_valid(input) or not input.editable or host.match_busy or host.activity_busy or host.planner_running or host.room_open: return
	var saver:=host.get_node_or_null("/root/SaveManager")
	if saver==null: return
	var entry:=Room.active(c,token,"you")
	if entry.is_empty(): return
	var row: Dictionary=entry["row"]
	var existed:=row.has(Room.CHAT)
	var old: Variant=row.get(Room.CHAT,[])
	if old is Array: old=old.duplicate(true)
	if not Room.send(c,token,"you",input.text):
		input.tooltip_text="Сообщение не отправлено: пустой текст, повтор или лимит канала."
		return
	if not saver.stage_career(c):
		if existed: row[Room.CHAT]=old
		else: row.erase(Room.CHAT)
		notice="Не удалось сохранить сообщение."
	else:
		var drafts: Dictionary=host.get_meta("darknet_room_drafts",{})
		drafts.erase(token)
		host.set_meta("darknet_room_drafts",drafts)
		input.editable=false
		notice="Сообщение записано в канал договора."
	_render.call_deferred()


func _archive_page(index: int) -> void:
	host.set_meta("darknet_archive_page",maxi(0,index))
	_render.call_deferred()
