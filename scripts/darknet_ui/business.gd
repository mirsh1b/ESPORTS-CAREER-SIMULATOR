extends RefCounted

const State = preload("res://scripts/darknet_ui/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _boosters() -> void:
	var directory = load("res://scripts/darknet_executor_directory.gd").new()
	directory.name = "DarknetExecutorDirectory"
	scene.root_body.add_child(directory)
	directory.setup(scene)

func _forecast_line(parent: Control,offer: Dictionary) -> void:
	var estimate: Dictionary=offer.get("completion_forecast",{})
	if int(estimate.get("percent",-1))<0: return
	var percent:=int(estimate["percent"])
	scene._label(parent,"Оценка цели к сроку: ~%d%% · выборка %d матчей"%[percent,int(estimate["sample"])],13,State.AMBER if percent<50 else State.GREEN)
	if bool(estimate.get("similar_rating",false)): scene._label(parent,"Опыт на близком ELO",11,State.MUTED)
	elif int(estimate["sample"])<12: scene._label(parent,"Мало подтверждённых матчей — высокая неопределённость",11,State.AMBER)
	scene._label(parent,"Модельная оценка, не гарантия. Учитывает график и доступные реальные результаты.",11,State.MUTED)

func _business_finances(parent: Control,totals: Dictionary) -> void:
	var key:=State.Service.Business.month_key(int(scene.c.get("day",1)))
	var current_year:=key.substr(0,4)
	var years: Array=[current_year]
	for month in State.Service.Business.months(totals,"you"):
		var value:=str(month).substr(0,4)
		if not value in years: years.append(value)
	years.sort()
	years.reverse()
	if not scene.finance_year in years: scene.finance_year=current_year
	var year:=scene.finance_year
	var card: VBoxContainer = scene._box(parent,State.RAISED)
	var toolbar: HFlowContainer = scene._flow(card)
	var heading: Label = scene._label(toolbar,"Финансы бустера",22)
	heading.custom_minimum_size.x=220
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var select:=OptionButton.new()
	select.name="DarknetFinanceYear"
	for value in years: select.add_item(str(value))
	select.select(years.find(year))
	select.custom_minimum_size=Vector2(120,36)
	toolbar.add_child(select)
	select.item_selected.connect(func(i):scene.finance_year=str(years[i]);scene._render())
	var month_select:=OptionButton.new()
	month_select.name="DarknetFinanceMonth"
	month_select.add_item("Текущий месяц")
	for month in range(1,13): month_select.add_item("%s-%02d"%[year,month])
	month_select.select(scene.finance_month)
	month_select.custom_minimum_size=Vector2(175,36)
	toolbar.add_child(month_select)
	month_select.item_selected.connect(func(i):scene.finance_month=i;scene._render())
	var month_key:=key if scene.finance_month==0 else "%s-%02d"%[year,scene.finance_month]
	for period in [month_key,year]:
		var data:=State.Service.Business.totals(totals,"you",period)
		scene._label(card,("Текущий месяц · " if period==month_key and scene.finance_month==0 else ("Месяц · " if period==month_key else "Год · "))+period,14,State.MUTED)
		var metrics: HFlowContainer = scene._flow(card)
		scene._stat(metrics,"Чистые выплаты","$%d"%int(data["earned"]),State.GREEN)
		scene._stat(metrics,"Расходы на буст","$%d"%int(data["spent"]),State.AMBER)
		scene._stat(metrics,"Выполнено / сорвано","%d / %d"%[data["completed"],data["failed"]])
		scene._stat(metrics,"Матчи",str(data["maps"]))
		var closed:=int(data["completed"])+int(data["failed"])
		scene._stat(metrics,"Успешность","%d%%"%roundi(100.0*int(data["completed"])/closed) if closed>0 else "—")
		var net:=int(data["earned"])-int(data["spent"])
		scene._stat(metrics,"Итог по бусту",("$%d"%net) if net>=0 else ("−$%d"%absi(net)),State.GREEN if net>=0 else State.AMBER)
	var months:=State.Service.Business.year_months(totals,"you",year)
	scene._label(card,"Доходы и расходы · 12 месяцев",16)
	var legend: HFlowContainer = scene._flow(card)
	scene._label(legend,"● Выплаты",12,State.GREEN)
	scene._label(legend,"● Расходы",12,State.AMBER)
	var chart:=State.FinanceChart.new()
	card.add_child(chart)
	chart.setup(months,int(key.substr(5,2)) if year==current_year else 12,scene.host.ui_language)
	for data in months:
		var month:=str(data["month"])
		if month>key: continue
		scene._label(card,"%s  ·  +$%d  /  −$%d  ·  %d / %d"%[month,data["earned"],data["spent"],data["completed"],data["failed"]],13,State.MUTED)
	scene._label(card,"Учитываются закрытые договоры. Старые данные — только сохранившаяся история; активный резерв не считается доходом.",11,State.MUTED)

func _deals() -> void:
	scene._section(scene.root_body,"Мои сделки","История денег, заказов и объявлений в одном месте.")
	var finances: VBoxContainer = scene._box(scene.root_body)
	var wallet:=State.Service.Wallet.wallet(scene.c,"you")
	var totals:=State.Service.state(scene.c)
	_business_finances(scene.root_body,totals)
	var finance_stats: HFlowContainer = scene._flow(finances)
	scene._stat(finance_stats,"Заработано","$%d"%int(wallet.get("darknet_service_earned",totals["earned"])),State.GREEN)
	scene._stat(finance_stats,"Списано за заказы","$%d"%int(wallet.get("darknet_service_spent",0)),State.AMBER)
	scene._stat(finance_stats,"Перепродажа","$%d"%int(State.Trade.state(scene.c)["resale_profit"].get("you",0)))
	scene._label(finances,"Списания включают текущий резерв; возвраты уже вычтены.",12,State.MUTED)
	for h in totals["history"].slice(0,12):
		scene._label(finances,"День %d · %d → %d ELO · +$%d · Комиссия $%d"%[int(h["closed"]),int(h["start"]),int(h.get("final_elo",h["start"])),int(h["paid"]),int(h["fee"])],13,State.GREEN)
	var customer: VBoxContainer = scene._box(scene.root_body)
	scene._label(customer,"Мои заказы на буст",18)
	var found_order:=false
	for row in State.Service.state(scene.c)["npc_history"]:
		if row["client"]!="you": continue
		found_order=true
		var status: String=str({"COMPLETED":"Выполнен","UNASSIGNED":"Не принят","CANCELLED":"Отменён","EXPIRED":"Срок истёк","BANNED":"Блокировка","INELIGIBLE":"Исполнитель недоступен"}.get(row["status"],row["status"]))
		var card: VBoxContainer = scene._box(customer,State.BG)
		var executor:=str(row.get("executor",""))
		scene._label(card,State.Data.alias(executor,scene.c) if not executor.is_empty() else "Без исполнителя",16,State.TEXT)
		scene._label(card,"%d → %d ELO · %s"%[int(row["start"]),int(row.get("final_elo",row["start"])),status if scene.host.ui_language=="ru" else str(row["status"])],16,State.GREEN if row["status"]=="COMPLETED" else State.AMBER)
		var stats: HFlowContainer = scene._flow(card)
		scene._stat(stats,"Матчей",str(int(row.get("maps",0))))
		scene._stat(stats,"Списано за работу","$%d"%int(row.get("paid",0)))
		scene._stat(stats,"Возврат","$%d"%int(row.get("refund",0)),State.GREEN)
		scene._label(card,"Закрыт: день %d"%int(row.get("closed",0)),12,State.MUTED)
		if State.Room.participant(row,executor,"you"): _contract_room(card,row,executor,false)
	if not found_order: scene._label(customer,"Нет закрытых заказов",12,State.MUTED)
	var market:=State.Trade.state(scene.c)
	var active: VBoxContainer = scene._box(scene.root_body)
	scene._label(active,"Мои объявления",18)
	var found:=false
	for uid in market["listings"]:
		var lot: Dictionary=market["listings"][uid]
		if lot["seller"]!="you": continue
		found=true
		var account:=State.Trade.find(scene.c,"you",str(uid))
		var row: HFlowContainer = scene._flow(active)
		scene._label(row,"%s · $%d"%[str(account.get("name","—")),int(lot["price"])])
		scene._button(row,"Снять",scene._trade.bind("cancel",str(uid),0))
	if not found: scene._label(active,"Нет активных объявлений",12,State.MUTED)
	var history: VBoxContainer = scene._box(scene.root_body)
	scene._label(history,"История сделок",18)
	scene._label(history,"Прибыль перепродажи: $%d"%int(market["resale_profit"].get("you",0)),14,State.GREEN)
	var ids: Array=market["history"].keys()
	ids.sort_custom(func(a,b):return int(a)>int(b))
	var count:=0
	for id in ids:
		var deal: Dictionary=market["history"][id]
		var sold: bool=deal["seller"]=="you"
		if not sold and deal["buyer"]!="you": continue
		scene._label(history,"%s · %s · %d ELO · %s$%d"%["Продажа" if sold else "Покупка",str(deal["name"]),int(deal["elo"]),"+" if sold else "-",int(deal["price"])-int(deal["fee"]) if sold else int(deal["price"])],13,State.GREEN if sold else State.RED)
		count+=1
		if count>=50: break
	if count==0: scene._label(history,"Пока нет завершённых сделок",12,State.MUTED)
	scene._label(scene.root_body,"Старые черновики и заказы буста",14,State.MUTED)
	var data := State.Data.drafts(scene.c)
	for kind in ["sale","boost"]:
		var card: VBoxContainer = scene._box(scene.root_body)
		scene._label(card,"Продажа" if kind=="sale" else "Буст",17)
		var rows: Dictionary=data.get(kind,{})
		if rows.is_empty(): scene._label(card,"Нет черновиков",12,State.MUTED)
		for id in rows:
			var row: Dictionary=rows[id]
			var line: HFlowContainer = scene._flow(card)
			scene._label(line,"%s · %d ELO · %s"%[str(id),int(row["elo"]),("$%d"%int(row["amount"]) if kind=="sale" else "%d ELO"%int(row["amount"]))],13)
			scene._button(line,"Удалить",scene._save.bind(kind,str(id),0,true))

# Contract inbox is derived from actual state, not generated dialogue.
func _failure_text(row: Dictionary) -> String:
	var reasons: Dictionary={"NO_MATCHES":"Нет сыгранных матчей","MINIMUM_MAPS":"Меньше трёх матчей","NO_NET_ELO":"Нет чистого прироста к цели","TARGET_NOT_REACHED":"Цель не достигнута в срок","SEARCH_EXPIRED":"Истёк срок поиска исполнителя","ACCOUNT_CHANGED":"ELO изменился до назначения","ACCOUNT_UNAVAILABLE":"Аккаунт недоступен","CUSTOMER_UNAVAILABLE":"Заказчик недоступен","CUSTOMER_CANCELLED":"Заказчик снял заявку","SERVICE_REMOVED":"Услуга отключена · полный возврат"}
	return str(reasons.get(str(row.get("failure_reason","")),""))

func _business_attention() -> int:
	var s:=State.Service.state(scene.c)
	var count:=0
	for row in s["posted"].values():
		if State.Service.Business.priority_workers(row,int(scene.c.get("day",1))).has("you"): count+=1
	var order:=State.Service.customer_order(scene.c)
	count+=int(order.get("extension_request",{}).get("status","")=="PENDING")
	var active: Dictionary=s["active"]
	if not active.is_empty():
		count+=int(State.Service.progress(scene.c).get("status","")=="READY")
		count+=State.Room.unread(active,"you","you")
	if not str(order.get("executor","")).is_empty(): count+=State.Room.unread(order,str(order["executor"]),"you")
	for item in State.Room.history(scene.c,"you"):
		count+=State.Room.unread(item["row"],str(item["executor"]),"you")
	return count

func _messages() -> void:
	scene._section(scene.root_body,"Закрытые каналы","Личные сообщения участников, журнал договоров и расчёты. Не связаны с LINK или FACEIT.")
	var s:=State.Service.state(scene.c)
	var current:=State.Service.customer_order(scene.c)
	var own: Dictionary=s["active"]
	var priority_offers:=0
	for job in State.Service.offers(scene.c):
		if not State.Service.Business.priority_workers(job,int(scene.c.get("day",1))).has("you"): continue
		priority_offers+=1
		var offer: VBoxContainer = scene._box(scene.root_body,State.RAISED)
		scene._label(offer,"ПОВТОРНЫЙ ЗАКАЗ",12,State.GREEN)
		scene._label(offer,"%s  ·  %d → %d ELO"%[State.Data.private_alias(str(job["client"])),int(job["start"]),int(job["target"])],19)
		scene._label(offer,"Приоритет до завтра · резерв $%d"%int(job["price"]),13,State.MUTED)
		scene._button(offer,"К предложениям",scene._open_boost_mode.bind("work"),true)
	for row in [current,own]:
		if row.is_empty(): continue
		var box: VBoxContainer = scene._box(scene.root_body,State.RAISED)
		var other:=str(row.get("client","")) if row==own else str(row.get("executor",""))
		scene._label(box,(State.Data.private_alias(other) if row==own else State.Data.alias(other,scene.c)) if not other.is_empty() else "Площадка AnyELO",18)
		scene._label(box,"Заказ %d → %d ELO · срок до дня %d"%[int(row["start"]),int(row["target"]),int(row["deadline"])],15)
		if row==current and other.is_empty():
			scene._label(box,"Заказ размещён. Доступные предложения находятся в разделе буста.",13,State.MUTED)
		else:
			scene._label(box,"Заказ принят · сыграно матчей: %d"%int(row.get("completed_maps",0)),13,State.MUTED)
		var request: Dictionary=row.get("extension_request",{})
		if request.get("status","")=="PENDING": scene._label(box,"Запрос продления: +%d дн. · ожидает ответа"%int(request.get("days",0)),13,State.AMBER)
		elif request.get("status","")=="DECLINED": scene._label(box,"Продление отклонено",13,State.AMBER)
		elif bool(row.get("extended",false)): scene._label(box,"Продление согласовано в день %d"%int(row.get("extension_day",0)),13,State.GREEN)
		scene._button(box,"Открыть заказ",scene._open_boost_mode.bind("work" if row==own else "customer"),true)
		if not other.is_empty(): _contract_room(box,row,"you" if row==own else other,true)
	var closed: Array=s["history"].duplicate()
	for row in s["npc_history"]:
		if str(row.get("client",""))=="you": closed.append(row)
	closed.sort_custom(func(a,b):return int(a.get("closed",0))>int(b.get("closed",0)))
	var pages:=maxi(1,ceili(float(closed.size())/12.0))
	var archive_page:=clampi(int(scene.host.get_meta("darknet_archive_page",0)),0,pages-1)
	var archive_nav: HFlowContainer = scene._flow(scene.root_body)
	archive_nav.visible=not closed.is_empty()
	scene._label(archive_nav,"Архив каналов · %d / %d"%[archive_page+1,pages],15,State.MUTED)
	for offset in [-1,1]:
		var button: Button = scene._button(archive_nav,"‹" if offset<0 else "›",scene._archive_page.bind(archive_page+offset))
		button.visible=pages>1
		button.disabled=archive_page+offset<0 or archive_page+offset>=pages
	for row in closed.slice(archive_page*12,(archive_page+1)*12):
		var box: VBoxContainer = scene._box(scene.root_body)
		var status:=str(row.get("status",""))
		var statuses: Dictionary={"COMPLETED":"Выполнен","EXPIRED":"Срок истёк","BANNED":"Блокировка","CANCELLED":"Отменён","UNASSIGNED":"Не принят","INELIGIBLE":"Недоступен","SERVICE_REMOVED":"Услуга отключена"}
		scene._label(box,"День %d · %s"%[int(row.get("closed",0)),str(statuses.get(status,status))],17,State.GREEN if status=="COMPLETED" else State.AMBER)
		scene._label(box,"Матчей: %d · выплата $%d · возврат $%d"%[int(row.get("maps",0)),int(row.get("paid",0)),int(row.get("refund",0))],13,State.MUTED)
		var why:=_failure_text(row)
		if not why.is_empty(): scene._label(box,why,12,State.RED)
		var executor:=str(row.get("executor","you" if row.get("client")!="you" else ""))
		if State.Room.participant(row,executor,"you"): _contract_room(box,row,executor,false)
	if priority_offers==0 and current.is_empty() and own.is_empty() and closed.is_empty():
		var panel: VBoxContainer = scene._box(scene.root_body)
		scene._label(panel,"Нет активных диалогов",22)
		scene._label(panel,"После заключения договора здесь появятся переписка, запросы на продление и итоговые выплаты.",16,State.MUTED)
		var actions: HFlowContainer = scene._flow(panel)
		scene._button(actions,"Работа бустером  →",scene._open_boost_mode.bind("work"),true)
		scene._button(actions,"Заказать буст",scene._open_boost_mode.bind("customer"))

func _contract_room(parent: Control,row: Dictionary,executor: String,writable: bool) -> void:
	if not State.Room.participant(row,executor,"you"): return
	var token:=State.Room.key(row,executor)
	var peer:=executor if row.get("client")=="you" else str(row.get("client",""))
	var peer_name:=State.Data.alias(peer,scene.c) if peer==executor else State.Data.private_alias(peer)
	var entries:=State.Room.messages(row,executor,"you",scene.host.ui_language)
	var panel: VBoxContainer = scene._box(parent,State.BG)
	scene._label(panel,"// "+"ЗАКРЫТЫЙ КАНАЛ"+"  ·  "+peer_name,12,State.AMBER)
	var route_key:=token if not token.is_empty() else "legacy:"+JSON.stringify([row.get("id",""),row.get("client",""),executor,row.get("closed",0)]).sha256_text()
	var opened: Dictionary=scene.host.get_meta("darknet_room_open",{})
	var expanded:=bool(opened.get(route_key,false))
	var unread:=State.Room.unread(row,executor,"you")
	var count_label:=str(entries.size())+(" · новых %d"%unread if unread>0 else "")
	var channel_button: Button = scene._button(panel,("Свернуть" if expanded else "Открыть переписку")+"  ·  "+count_label,func():
		opened[route_key]=not expanded
		scene.host.set_meta("darknet_room_open",opened)
		scene._render.call_deferred(),expanded)
	if not expanded: return
	var observer=load("res://scripts/chat_read_visibility.gd").attach(scene.host,panel,func(indices: Array) -> Dictionary:
		if not State.Room.current_record(scene.c,row,executor,"you"): return {}
		var changed:=State.Room.mark_read(row,executor,"you",indices,int(load("res://scripts/chat_read_visibility.gd").stamp(scene.c)))
		var remaining:=State.Room.unread(row,executor,"you")
		channel_button.text="Свернуть"+"  ·  "+str(entries.size())+(" · новых %d"%remaining if remaining>0 else "")
		scene.desktop.refresh_attention()
		return {"changed":changed,"confirmed":load("res://scripts/chat_read_visibility.gd").confirmed(State.Room.messages(row,executor,"you",scene.host.ui_language),indices,"index",func(entry): return bool(entry["read"]))})
	var timeline:=State.ContractView.new()
	timeline.ru=scene.host.ui_language=="ru"
	panel.add_child(timeline)
	timeline.render_timeline(timeline,row)
	var shown: Dictionary=scene.host.get_meta("darknet_room_history",{})
	var count:=mini(entries.size(),maxi(20,int(shown.get(route_key,20))))
	var hidden_unread:=0
	for old in entries.slice(0,entries.size()-count):
		if not bool(old["mine"]) and not bool(old["read"]): hidden_unread+=1
	if hidden_unread>0:
		scene._button(panel,"Загрузить непрочитанные из архива · %d"%hidden_unread,func():
			shown[route_key]=entries.size()
			scene.host.set_meta("darknet_room_history",shown)
			scene._render.call_deferred(),true)
	if count<entries.size():
		scene._button(panel,"Показать ещё сообщения",func():
			shown[route_key]=count+20
			scene.host.set_meta("darknet_room_history",shown)
			scene._render.call_deferred())
	for entry in entries.slice(entries.size()-count):
		var bubble: VBoxContainer = scene._box(panel,State.RAISED if bool(entry["mine"]) else State.PANEL)
		var author:="Ты" if bool(entry["mine"]) else peer_name
		scene._label(bubble,"%s  ·  %s %d  ·  %02d:%02d"%[author,"День",int(entry["day"]),floori(float(entry["minute"])/60.0),int(entry["minute"])%60],12,State.GREEN if bool(entry["mine"]) else State.AMBER)
		if entry.has("quoted_text"):
			var quote: VBoxContainer = scene._box(bubble,State.BG)
			scene._label(quote,"↳ Ответ на сообщение",11,State.AMBER)
			scene._label(quote,str(entry["quoted_text"]),12,State.MUTED)
		scene._label(bubble,str(entry["text"]),14,State.TEXT)
		if bool(entry["mine"]): scene._label(bubble,str(load("res://scripts/chat_read_visibility.gd").delivery(scene.host.ui_language=="ru",bool(entry["read"]),entry.get("read_minute"))),11,State.MUTED)
		elif not bool(entry["read"]): observer.watch(bubble,int(entry["index"]),bubble)
	if not entries.is_empty():
		var jump: Button = scene._button(panel,"К первому непрочитанному",func():
			var ancestor: Node=panel.get_parent()
			while ancestor!=null and not ancestor is ScrollContainer: ancestor=ancestor.get_parent()
			if ancestor is ScrollContainer:
				observer.navigation_scroll=ancestor
				observer.jump_unread())
		panel.move_child(jump,timeline.get_index()+1)
		jump.disabled=unread==0
	if entries.is_empty(): scene._label(panel,"Переписка пока пуста.",13,State.MUTED)
	if not writable or token.is_empty():
		scene._label(panel,"Архив: отправка недоступна.",12,State.MUTED)
		return
	if entries.size()>=State.Room.LIMIT:
		scene._label(panel,"Лимит канала достигнут. Старые сообщения сохранены.",12,State.AMBER)
		return
	var drafts: Dictionary=scene.host.get_meta("darknet_room_drafts",{})
	var input:=LineEdit.new()
	input.name="DarknetPrivateMessage"
	input.placeholder_text="Сообщение участнику договора…"
	input.max_length=300
	input.text=str(drafts.get(token,""))
	input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_child(input)
	input.text_changed.connect(func(value: String):
		drafts[token]=value
		scene.host.set_meta("darknet_room_drafts",drafts))
	scene._button(panel,"Отправить",scene._send_contract_message.bind(token,input),true)
	input.text_submitted.connect(func(_value: String): _send_contract_message(token,input))
	scene._label(panel,"Только участники договора. Ответ зависит от игрового времени и занятости. Переписка не изменяет условия заказа.",11,State.MUTED)

func _send_contract_message(token: String,input: LineEdit) -> void:
	if not is_instance_valid(input) or not input.editable or scene.host.match_busy or scene.host.activity_busy or scene.host.planner_running or scene.host.room_open: return
	var saver:=scene.host.get_node_or_null("/root/SaveManager")
	if saver==null: return
	var entry:=State.Room.active(scene.c,token,"you")
	if entry.is_empty(): return
	var row: Dictionary=entry["row"]
	var existed:=row.has(State.Room.CHAT)
	var old: Variant=row.get(State.Room.CHAT,[])
	if old is Array: old=old.duplicate(true)
	if not State.Room.send(scene.c,token,"you",input.text):
		input.tooltip_text="Сообщение не отправлено: пустой текст, повтор или лимит канала."
		return
	if not saver.stage_career(scene.c):
		if existed: row[State.Room.CHAT]=old
		else: row.erase(State.Room.CHAT)
		scene.notice="Не удалось сохранить сообщение."
	else:
		var drafts: Dictionary=scene.host.get_meta("darknet_room_drafts",{})
		drafts.erase(token)
		scene.host.set_meta("darknet_room_drafts",drafts)
		input.editable=false
		scene.notice="Сообщение записано в канал договора."
	scene._render.call_deferred()

func _archive_page(index: int) -> void:
	scene.host.set_meta("darknet_archive_page",maxi(0,index))
	scene._render.call_deferred()
