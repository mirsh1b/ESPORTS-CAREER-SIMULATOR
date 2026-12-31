extends RefCounted

const DecisionUI = preload("res://scripts/decision_ui.gd")

const State = preload("res://scripts/skin_market_ui/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _browse_offers(id: String) -> void:
	scene._store_view()
	scene.market_view="peer"
	scene._restore_view({"rows":true,"query":str(State.Market.item(id).get("name",id))})
	scene._feedback("")
	scene.refresh()

func _refresh_history() -> void:
	if not scene.owns():
		scene._page(0)
		scene._empty_peer("История доступна на основном аккаунте.")
		return
	var records: Array = scene.ui.career.get("skin_market",{}).get("player_history",[])
	scene._page(records.size())
	scene.section_detail.text="Последние 60 личных сделок · только фактические операции"
	if records.is_empty():
		scene._empty_peer("Ты ещё не совершал сделок.")
		return
	for entry in records.slice(scene.page_index*State.PAGE_SIZE,(scene.page_index+1)*State.PAGE_SIZE):
		var id := str(entry.get("id",""))
		var swap := str(entry.get("swap",""))
		var received: bool = bool(entry.get("buy",false)) and str(entry.get("owner",""))=="you"
		var row: HBoxContainer = scene._trade_row(id)
		var detail := VBoxContainer.new()
		detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		detail.alignment=BoxContainer.ALIGNMENT_CENTER
		row.add_child(detail)
		var kind := "Кейс" if entry.has("case") else ("Обмен" if not swap.is_empty() else ("Покупка" if received else "Продажа"))
		detail.add_child(scene._label(kind+"  ·  "+"День %d"%int(entry.get("day",0)),15 if scene.wide_layout else 12,State.MUTED))
		var name: Label = scene._label(str(State.Market.item(id).get("name",id)),19 if scene.wide_layout else 15,State.INK)
		name.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(name)
		if not swap.is_empty():
			var other: Label = scene._label("Второй предмет: "+str(State.Market.item(swap).get("name",swap)),12,State.MUTED)
			other.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			detail.add_child(other)
		if entry.has("case") and int(entry.get("payout",0))>0:
			detail.add_child(scene._label("Дубликат продан за "+scene._cash(int(entry["payout"])),14,State.MUTED))
		var cash_amount := int(entry.get("amount",0))
		if entry.has("case"): cash_amount-=int(entry.get("payout",0))
		var cash_delta := -cash_amount if received else cash_amount
		var amount_text: String = "Оборот "+scene._cash(int(entry.get("amount",0))) if not swap.is_empty() else (("−" if cash_delta<0 else ("+" if cash_delta>0 else ""))+scene._cash(absi(cash_delta)))
		var amount: Label = scene._label(amount_text,22 if scene.wide_layout else 16,State.INK if not swap.is_empty() or cash_delta==0 else (Color("#f08484") if cash_delta<0 else State.MONEY))
		amount.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		row.add_child(amount)

func _open_listing(id: String) -> void:
	if not State._available_item(id): return
	if not scene.owns() or not scene._peer_allowed() or not id in State.Market.inventory(scene.ui.career,scene.person): return
	if State.Peer.player_listings(scene.ui.career).size()>=State.Peer.MAX_PLAYER_LISTINGS:
		scene._feedback("Достигнут лимит: %d активных лотов."%State.Peer.MAX_PLAYER_LISTINGS)
		return
	scene.ui._pause_clock(false)
	scene.listing_id=id
	var price := State.Market.price(scene.ui.career,id)
	scene.listing_price.min_value=maxi(1,ceili(float(price)*0.95))
	scene.listing_price.max_value=floori(float(price)*1.5)
	scene.listing_price.value=price
	scene.listing_dialog.title="Выставить: "+str(State.Market.item(id).get("name",id))
	_update_listing_demand()
	DecisionUI.form(scene.listing_dialog,scene.listing_price.get_parent(),"SKIN MARKET   /   МОЙ ЛОТ",DecisionUI.LIME)

func _update_listing_demand() -> void:
	if scene.listing_id.is_empty() or not is_instance_valid(scene.listing_demand): return
	var demand := State.Peer.demand(scene.ui.career,scene.listing_id,roundi(scene.listing_price.value))
	scene.listing_demand.text="Ищут скин: %d · хватает денег: %d\nОбычная цена: %s"%[demand["wanted"],demand["affordable"],scene._cash(State.Market.price(scene.ui.career,scene.listing_id))]

func _post_listing() -> void:
	if not scene.owns() or not scene._peer_allowed() or scene.listing_id.is_empty(): return
	var id := scene.listing_id
	scene.listing_id=""
	var market := State.Market.state(scene.ui.career)
	var old: Dictionary=market["player_listings"].duplicate(true)
	var ok := State.Peer.post_player_listing(scene.ui.career,id,roundi(scene.listing_price.value))
	if ok and not scene.ui.get_node("/root/SaveManager").stage_career(scene.ui.career):
		market["player_listings"]=old
		ok=false
	scene._feedback("Лот опубликован на 14 дней." if ok else "Не удалось выставить предмет.")
	scene.refresh()

func _cancel_listing(id: String) -> void:
	if not scene.owns() or not scene._peer_allowed(): return
	var market := State.Market.state(scene.ui.career)
	var old: Dictionary=market["player_listings"].duplicate(true)
	var ok := State.Peer.cancel_player_listing(scene.ui.career,id)
	if ok and not scene.ui.get_node("/root/SaveManager").stage_career(scene.ui.career):
		market["player_listings"]=old
		ok=false
	scene._feedback("Лот снят. Предмет в инвентаре." if ok else "Лот недоступен или сохранение не удалось.")
	scene.refresh()

func _refresh_my_listings() -> void:
	var rows := State.Peer.player_listings(scene.ui.career).filter(func(q): return State._available_item(str(q["id"]))) if scene.owns() else []
	scene._page(rows.size())
	scene.section_count.text="%d / %d"%[rows.size(),State.Peer.MAX_PLAYER_LISTINGS]
	scene.section_detail.text="NPC покупают только при наличии денег и интереса"
	if rows.is_empty():
		scene._empty_peer("Нет объявлений. Выбери предмет в инвентаре и нажми «Выставить на продажу».")
		if scene.owns():
			var browse := Button.new()
			browse.text="Открыть инвентарь"
			browse.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			scene._style_market_action(browse,true,3,10)
			browse.pressed.connect(func(): scene._view("inventory"))
			scene.list.add_child(browse)
		return
	for q in rows:
		var id := str(q["id"])
		var row: HBoxContainer = scene._trade_row(id)
		var detail := VBoxContainer.new()
		detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		detail.alignment=BoxContainer.ALIGNMENT_CENTER
		row.add_child(detail)
		var title: Label = scene._label(str(State.Market.item(id).get("name",id)),19 if scene.wide_layout else 15,State.INK)
		title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(title)
		var demand := State.Peer.demand(scene.ui.career,id,int(q["price"]))
		var days := maxi(0,int(q["expires"])-int(scene.ui.career.get("day",1)))
		var info: Label = scene._label("Рынок %s   ·   Осталось %d дн."%[scene._cash(State.Market.price(scene.ui.career,id)),days],15 if scene.wide_layout else 12,State.MUTED)
		info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(info)
		if scene.wide_layout:
			scene._trade_column(row,"Ищут",130).add_child(scene._label(str(demand["wanted"]),18,State.INK))
			scene._trade_column(row,"Хватает денег",165).add_child(scene._label(str(demand["affordable"]),18,State.INK))
		else: info.text+="\nИщут: %d · имеют деньги: %d"%[demand["wanted"],demand["affordable"]]
		var action_box: BoxContainer=HBoxContainer.new() if scene.wide_layout else VBoxContainer.new()
		action_box.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		action_box.add_theme_constant_override("separation",18 if scene.wide_layout else 4)
		row.add_child(action_box)
		var ask: Label = scene._label(scene._cash(int(q["price"])),22 if scene.wide_layout else 18,State.MONEY)
		ask.custom_minimum_size.x=145 if scene.wide_layout else 0
		ask.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		ask.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		action_box.add_child(ask)
		var button := Button.new()
		button.text="Снять лот"
		button.name="SkinCancel_"+id
		button.custom_minimum_size=Vector2(128,36) if scene.wide_layout else Vector2(0,32)
		scene._style_market_action(button,false,3,8)
		button.pressed.connect(scene._cancel_listing.bind(id))
		action_box.add_child(button)
