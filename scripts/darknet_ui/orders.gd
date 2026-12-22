extends RefCounted

const State = preload("res://scripts/darknet_ui/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _contract_dashboard(parent: Control,row: Dictionary,p: Dictionary,customer: bool) -> void:
	var view:=State.ContractView.new()
	parent.add_child(view)
	view.setup(row,p,int(scene.c.get("day",1)),customer,scene.host.ui_language)
	var date:=State.Dates.date(int(row.get("deadline",scene.c.get("day",1))))
	scene._label(parent,"Дедлайн: %02d.%02d.%04d"%[int(date["day"]),int(date["month"]),int(date["year"])],12,State.MUTED)
	scene._button(parent,"Открыть закрытый канал договора  ›",scene._view.bind("messages"))

func _customer_order() -> void:
	var row:=State.Service.customer_order(scene.c)
	var layout: BoxContainer = scene._split(scene.root_body)
	var box: VBoxContainer = scene._box(layout)
	scene._label(box,"Заказ буста",26)
	if not row.is_empty():
		var executor:=str(row.get("executor",""))
		scene._label(box,"Ожидает исполнителя" if executor.is_empty() else "Выполняется",16,State.RED)
		var order_stats: HFlowContainer = scene._flow(box)
		scene._stat(order_stats,"Стартовый ELO",str(row["start"]))
		scene._stat(order_stats,"Цель",str(row["target"]))
		scene._stat(order_stats,"Резерв","$%d"%int(row["escrow"]),State.AMBER)
		if executor.is_empty():
			scene._label(box,"Поиск до дня %d · работа %d дн. с назначения"%[int(row.get("search_deadline",row["deadline"])),State.Service.Policy.work_term(row)],13)
		else:
			scene._label(box,"Срок: день %d · Матчей: %d"%[int(row["deadline"]),int(row.get("completed_maps",0))],13)
		if not executor.is_empty():
			scene._label(box,"Исполнитель: %s"%State.Data.alias(executor,scene.c),16)
			_contract_dashboard(box,row,State.Service.customer_progress(scene.c,row),true)
			if row.has("completion_forecast"):
				scene._label(box,"Оценка на момент назначения (не текущая):",11,State.MUTED)
				scene._forecast_line(box,row)
			if bool(row.get("flexible",false)): scene._label(box,"Согласованы скидка и увеличенный срок.",13,State.GREEN)
			if row.has("advertised_elo"): scene._label(box,"Заявленный ELO: %d · тариф %d%%"%[row["advertised_elo"],row["tariff_percent"]],13,State.MUTED)
			var helper:=str(row.get("helper",""))
			if not helper.is_empty():
				var duo_card:=State.DuoStyle.surface(box,Color("#162a29"),Color("#365b50"),11)
				scene._duo_identity(duo_card,helper,"Согласованный напарник",State.GREEN)
				State.DuoStyle.button(scene._button(duo_card,"Открыть парный заказ",scene._set_boost_mode.bind("duo"),true),true)
			scene._label(box,"Аккаунт временно недоступен. Вернётся с результатами сыгранных матчей.",12,State.MUTED)
			var request: Dictionary=row.get("extension_request",{})
			if request.get("status","")=="PENDING" and State.Service.extension_available(scene.c,row,executor,int(scene.c.get("day",1))):
				scene._label(box,"Исполнитель просит ещё %d дней. Цена и цель не меняются."%int(request["days"]),14,State.AMBER)
				scene._button(box,"Согласовать новый срок",scene._customer_action.bind("extend","",0))
				scene._button(box,"Отклонить",scene._customer_action.bind("decline_extension","",0))
		else:
			if bool(row.get("manual_choice",false)):
				scene._label(box,"Отклики исполнителей",18)
				var bids:=State.Service.customer_bids(scene.c)
				if bids.is_empty(): scene._label(box,"Сейчас нет доступных откликов. Проверь позже.",13,State.MUTED)
				var groups: Dictionary={}
				for bid in bids:
					var id:=str(bid["id"])
					if not groups.has(id): groups[id]=[]
					groups[id].append(bid)
				if not groups.is_empty(): scene._label(box,"%d исполнителей · %d предложений"%[groups.size(),bids.size()],12,State.MUTED)
				for id in groups:
					var variants: Array=groups[id]
					var bid: Dictionary=variants[0]
					var item: VBoxContainer = scene._box(box,State.RAISED)
					scene._label(item,State.Data.alias(str(id)),18)
					var badges: HFlowContainer = scene._flow(item)
					scene._stat(badges,"Заявленный ELO",str(int(bid["claimed"])))
					scene._stat(badges,"Репутация","%d/100"%int(bid["rating"]),State.GREEN)
					var done:=int(bid.get("verified_done",0))
					var failed:=int(bid.get("verified_failed",0))
					scene._stat(badges,"Выполнено / сорвано","%d / %d"%[done,failed])
					if done+failed>0:
						scene._label(item,"Успешность по закрытым договорам: %d%%"%roundi(100.0*done/(done+failed)),12,State.MUTED)
					else:
						scene._label(item,"Нет подтверждённой истории. Заявленный ELO не проверен.",12,State.AMBER)
					if int(bid["previous_successes"])+int(bid["previous_failures"])>0: scene._label(item,"Ваши прошлые заказы: %d успешно / %d сорвано"%[int(bid["previous_successes"]),int(bid["previous_failures"])],12,State.MUTED)
					match str(bid.get("relationship","UNKNOWN")):
						"CIRCLE": scene._label(item,"Ваш проверенный круг",13,State.GREEN)
						"KNOWN": scene._label(item,"Знакомый исполнитель",13,State.GREEN)
						"REFERRED": scene._label(item,"Личная рекомендация проверенного исполнителя",13,State.GREEN)
						"DISTRUST": scene._label(item,"Есть негативный личный опыт",13,State.AMBER)
					for offer in variants:
						var quote_box: VBoxContainer = scene._box(item,State.BG)
						var title:="Встречное предложение · +%d дн."%int(offer["extra_days"]) if bool(offer["flexible"]) else "Стандартные условия"
						scene._label(quote_box,title,13,State.GREEN if bool(offer["flexible"]) else State.TEXT)
						var details: HFlowContainer = scene._flow(quote_box)
						scene._stat(details,"Цена","$%d"%int(offer["quote"]),State.GREEN)
						scene._stat(details,"Вернётся из резерва","$%d"%maxi(0,int(row["escrow"])-int(offer["quote"])))
						scene._stat(details,"Срок работы","%d дн."%maxi(0,int(offer["due"])-int(scene.c.get("day",1))))
						scene._label(quote_box,"Ориентир %d матчей · прогноз по графику %d"%[int(offer["estimated_maps"]),int(offer["scheduled_maps"])],12,State.MUTED)
						scene._forecast_line(quote_box,offer)
						scene._button(quote_box,"Принять условия",scene._customer_action.bind("choose",str(id),int(bool(offer["flexible"])),100,true,{"quote":int(offer["quote"]),"due":int(offer["due"])}))
			if not bool(row.get("manual_choice",false)):
				scene._label(box,"Автоподбор: заказ будет назначен при наличии подходящего исполнителя.",13,State.GREEN)
				scene._button(box,"Выбирать самостоятельно",scene._customer_action.bind("manual"))
			else:
				scene._button(box,"Включить автоматический поиск",scene._customer_action.bind("auto"))
			scene._label(box,"Резерв хранится до назначения. При изменении ELO цена пересчитывается в рамках бюджета; иначе заявка закрывается.",12,State.MUTED)
		scene._button(box,"Отменить заказ",scene._confirm_contract_close.bind(true))
		return
	if not State.Service.state(scene.c)["active"].is_empty():
		scene._label(box,"Сначала заверши текущую работу на чужом аккаунте.",15,State.MUTED)
		scene._button(box,"К действующему договору",scene._set_boost_mode.bind("work"),true)
		return
	scene._label(box,"1. Выбери аккаунт",14,State.MUTED)
	var a: Dictionary = scene._own_picker(box,State.Data.own_accounts(scene.c))
	if a.is_empty():
		scene._label(box,"Нет аккаунтов для заказа.",15,State.MUTED)
		scene._button(box,"К рынку аккаунтов",scene._view.bind("market"))
		return
	var start:=int(a["elo"])
	if start+State.Service.Terms.MIN_ORDER_ELO>State.Service.Terms.MAX_TARGET_ELO:
		scene._label(box,"До максимума рейтинга осталось менее 50 ELO. Заказ недоступен.",13,State.MUTED)
		return
	scene._label(box,"2. Укажи желаемый ELO · от +50 до +1000",14,State.MUTED)
	var summary: HFlowContainer = scene._flow(box)
	summary.add_child(State.Badge.make(start,true,52))
	scene._stat(summary,"Сейчас","%d ELO"%start)
	var gain: Label = scene._stat(summary,"Прирост","",State.GREEN)
	var target:=SpinBox.new()
	target.name="DarknetOrderTarget"
	target.custom_minimum_size.y=46
	target.min_value=start+State.Service.Terms.MIN_ORDER_ELO
	target.max_value=mini(5000,start+1000)
	target.value=mini(5000,start+100)
	target.suffix=" ELO"
	box.add_child(target)
	var presets: HFlowContainer = scene._flow(box)
	for gap in [50,100,200,500,1000]:
		var preset: Button = scene._button(presets,"+%d ELO"%gap,func():target.value=mini(5000,start+gap))
		preset.name="DarknetTargetPreset_"+str(gap)
		preset.disabled=start+gap>5000
	box=scene._box(layout)
	scene._label(box,"Бюджет и условия",26)
	scene._label(box,"3. Выбери предельный бюджет",15,State.MUTED)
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
	manual.button_pressed=scene.manual_order
	box.add_child(manual)
	manual.toggled.connect(func(value):scene.manual_order=value;scene._remember())
	scene._label(box,"Сними галочку для автоматического назначения по тем же критериям цены и репутации.",12,State.MUTED)
	var order_summary: HFlowContainer = scene._flow(box)
	var cost: Label = scene._stat(order_summary,"Резерв","$%d"%State.Service.price(start,int(target.value)),State.AMBER)
	var remaining: Label = scene._stat(order_summary,"Доступно после резерва","",State.GREEN)
	var period: Label = scene._label(box,"",13,State.MUTED)
	var uid:=State.Trade.slot_uid(scene.c,"you",str(a["id"]))
	var transfer_account:=State.Trade.find(scene.c,"you",uid)
	var transfer_allowed:=not transfer_account.is_empty() and State.Trade.can_transfer(scene.c,"you",transfer_account)
	var btn: Button = scene._button(box,"Разместить заказ",func():scene._customer_action("post",uid,int(target.value),budget.get_selected_id(),manual.button_pressed),true)
	btn.name="DarknetPlaceOrder"
	scene._primary(btn)
	var refresh_price:=func():
		var gap:=int(target.value)-start
		gain.text="+%d ELO"%gap
		var amount:=State.Service.Policy.quote(State.Service.price(start,int(target.value)),budget.get_selected_id())
		cost.text="$%d"%amount
		var left:=int(State.Market.funds(scene.c,"you")["available"])-amount
		remaining.text="$%d"%left
		remaining.add_theme_color_override("font_color",State.GREEN if left>=0 else State.RED)
		btn.disabled=left<0 or amount<=0 or not transfer_allowed or bool(a.get("locked",false)) or State.Trade.state(scene.c)["listings"].has(uid) or not State.Trade.eligible(scene.c,"you",int(scene.c.get("day",1))) or State.Trade.busy(scene.c,"you")
		btn.text="Недостаточно средств" if left<0 else "Разместить заказ · $%d"%amount
		period.text="Поиск до %d дн. · работа %d дн. с назначения"%[State.Service.Policy.search_days(gap),State.Service.Policy.standard_days(gap)]
	scene.live_form_refresh=refresh_price
	refresh_price.call()
	target.value_changed.connect(func(_v):refresh_price.call())
	budget.item_selected.connect(func(_i):refresh_price.call())
	if not transfer_allowed:
		scene._label(box,"Профессиональная карьера требует сохранить привязку FACEIT ↔ LINK. Выбери другой аккаунт для заказа.",12,State.AMBER)
	scene._label(box,"Выбранный бюджет — максимум. Неиспользованная сумма возвращается при назначении. ELO исполнителя заявлен им самим; успех не гарантирован.",12,State.MUTED)
	scene._label(box,"После платного буста прирост ELO учитывается в цене аккаунта после 50 сыгранных матчей.",12,State.AMBER)

func _set_boost_mode(mode: String) -> void:
	var changed := scene.boost_mode!=mode
	if changed and mode=="duo": scene.duo_view="contract"
	scene.boost_mode=mode
	scene.job_page=0
	scene._render()
	if changed: scene.desktop.reveal=true
	scene.desktop.reset_inner()

func _open_boost_mode(mode: String) -> void:
	var changed := scene.boost_mode!=mode
	if mode=="duo": scene.duo_view="contract"
	scene.boost_mode=mode
	scene._view("boost",changed)

func _job_page(delta: int) -> void:
	scene.job_page=maxi(0,scene.job_page+delta)
	scene._render()
