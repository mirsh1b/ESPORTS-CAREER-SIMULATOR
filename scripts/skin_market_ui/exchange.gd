extends RefCounted

const DecisionUI = preload("res://scripts/decision_ui.gd")

const State = preload("res://scripts/skin_market_ui/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _empty_peer(text: String) -> void:
	var panel: PanelContainer = scene._panel(scene.list,State.PANEL,State.EDGE,16 if scene.wide_layout else 10)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",12)
	panel.add_child(box)
	var glyph := TextureRect.new()
	glyph.texture=State.InventoryArt.icon(scene.market_view,34)
	glyph.self_modulate=State.ACCENT
	glyph.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	box.add_child(glyph)
	var note: Label = scene._label(text,18 if scene.wide_layout else 15,State.MUTED)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)
	if scene.market_view=="peer" and not scene.query.text.is_empty() and _peer_allowed():
		var clear := Button.new()
		clear.text="Сбросить поиск"
		clear.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		scene._style_market_action(clear,false,3,9)
		clear.pressed.connect(func():
			scene.query.clear()
			scene._filter_changed())
		box.add_child(clear)

func _trade_row(id: String,large: bool=false) -> HBoxContainer:
	var tint := Color(str(State.Market.item(id).get("color","#8994a1")))
	var panel: PanelContainer = scene._panel(scene.list,State.PANEL,State.EDGE,7)
	var style: StyleBoxFlat = scene._surface(State.PANEL,tint,12,10)
	style.set_border_width_all(0)
	style.border_width_left=4
	panel.add_theme_stylebox_override("panel",style)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",12 if scene.wide_layout else 7)
	panel.add_child(line)
	var picture := TextureRect.new()
	picture.custom_minimum_size=(Vector2(196,106) if large else Vector2(116,56)) if scene.wide_layout else Vector2(68,48)
	scene._show_art(picture,id)
	line.add_child(picture)
	return line

func _trade_column(parent: Container,caption: String,width: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.alignment=BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size.x=width
	parent.add_child(box)
	box.add_child(scene._label(caption,14,State.MUTED))
	return box

func _cases_allowed() -> bool:
	return str(scene.person.get("id",""))=="you" and not scene.ui.match_busy and not scene.ui.activity_busy and not scene.ui.room_open and not scene.ui.planner_running and not State.AccountCases.account_uid(scene.ui.career).is_empty()

func _peer_allowed() -> bool:
	return State.AccountCases.account_uid(scene.ui.career)=="faceit_you_main" and not scene.ui.match_busy and not scene.ui.activity_busy and not scene.ui.room_open and not scene.ui.planner_running

func _refresh_peer() -> void:
	if not _peer_allowed():
		scene._page(0)
		_empty_peer("Торговля доступна на основном аккаунте.")
		return
	if scene.market_view=="offers":
		var offer := State.Peer.friend_offer(scene.ui.career)
		scene._page(0 if offer.is_empty() else 1)
		if offer.is_empty():
			const Notice=preload("res://scripts/workspace_notice.gd")
			var empty:=Notice.show_in(scene.list,"cases/case_art.webp",State.ACCENT,"Нет новых предложений","Когда друг предложит обмен, здесь появятся предметы и условия сделки.",390 if scene.embedded else 200)
			Notice.action(empty,"Посмотреть рынок",State.ACCENT,Callable(scene,"_view").bind("market"))
			return
		var text := _offer_text(offer)
		var letter := _trade_row(str(offer["id"]),true)
		var offer_body := VBoxContainer.new()
		offer_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		offer_body.alignment=BoxContainer.ALIGNMENT_CENTER
		offer_body.add_theme_constant_override("separation",9)
		letter.add_child(offer_body)
		offer_body.add_child(scene._label("ЛИЧНОЕ ПРЕДЛОЖЕНИЕ",15,State.ACCENT))
		var offer_text: Label = scene._label(text,19 if scene.wide_layout else 16,State.INK)
		offer_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		offer_body.add_child(offer_text)
		var actions := HBoxContainer.new()
		offer_body.add_child(actions)
		var accept := Button.new()
		accept.text="Принять"
		accept.custom_minimum_size=Vector2(144 if scene.wide_layout else 104,40)
		scene._style_market_action(accept,true,3,9)
		accept.disabled= str(offer["kind"]) in ["SELL","SWAP"] and int(offer["amount"])>State.Market.wallet(scene.ui.career)
		accept.pressed.connect(func(): _confirm_peer({"action":"friend","owner":offer["owner"],"offer":offer},text))
		actions.add_child(accept)
		var decline := Button.new()
		decline.text="Отклонить"
		decline.custom_minimum_size=accept.custom_minimum_size
		scene._style_market_action(decline,false,3,9)
		decline.pressed.connect(scene._decline)
		actions.add_child(decline)
		return
	var rows := State.Peer.listings(scene.ui.career,"" if str(scene.person.get("id",""))=="you" else str(scene.person.get("id","")))
	var needle := scene.query.text.strip_edges().to_lower()
	rows=rows.filter(func(q): return State._available_item(str(q["id"])))
	if not needle.is_empty():
		rows=rows.filter(func(q): return (str(q["name"])+" "+str(State.Market.item(str(q["id"])).get("name",""))).to_lower().contains(needle))
	rows.sort_custom(func(a,b): return int(a["ask"])<int(b["ask"]) if int(a["ask"])!=int(b["ask"]) else str(a["owner"])<str(b["owner"]))
	scene._page(rows.size())
	if rows.is_empty():
		_empty_peer("Нет активных объявлений." if needle.is_empty() else "Нет лотов по этому запросу.")
		return
	for raw in rows.slice(scene.page_index*State.PAGE_SIZE,(scene.page_index+1)*State.PAGE_SIZE):
		var q: Dictionary = raw
		var owner := str(q["owner"])
		var key := str(q["id"])
		var row := State.Market.item(key)
		var line := _trade_row(key)
		var detail := VBoxContainer.new()
		detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		detail.alignment=BoxContainer.ALIGNMENT_CENTER
		line.add_child(detail)
		var title: Label = scene._label(str(row.get("name",key)),19 if scene.wide_layout else 15,State.INK)
		title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(title)
		var seller: VBoxContainer=_trade_column(line,"Продавец",137) if scene.wide_layout else detail
		var nickname: Button=scene.ui._nickname_button(owner,str(q["name"]),16 if scene.wide_layout else 14)
		nickname.tooltip_text=str(q["name"])
		nickname.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		nickname.clip_text=true
		seller.add_child(nickname)
		var quote := State.Market.price(scene.ui.career,key)
		var asking := int(q["ask"])
		var difference := float(asking-quote)*100.0/maxf(1.0,float(quote))
		var info := Label.new()
		info.text="Рынок %s · %+.1f%% · ещё %d дн." % [scene._cash(quote),difference,maxi(0,int(q["expires"])-int(scene.ui.career.get("day",1)))]
		if str(q.get("source",""))=="case": info.text+=" · Выпало из кейса"
		info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		info.add_theme_color_override("font_color",State.MUTED)
		info.add_theme_font_size_override("font_size",15 if scene.wide_layout else 12)
		detail.add_child(info)
		if State.Peer.friend(scene.ui.career,owner):
			seller.add_child(scene._label("Друг · готов к скидке",14,State.ACCENT))
		var actions: BoxContainer = HBoxContainer.new() if scene.wide_layout else VBoxContainer.new()
		actions.add_theme_constant_override("separation",10 if scene.wide_layout else 4)
		actions.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		line.add_child(actions)
		var price_box: BoxContainer=_trade_column(actions,"Цена лота",102) if scene.wide_layout else actions
		price_box.add_child(scene._label(scene._cash(asking),22 if scene.wide_layout else 18,State.MONEY))
		var input_box: BoxContainer=_trade_column(actions,"Твоя цена, $",123) if scene.wide_layout else actions
		var amount := SpinBox.new()
		amount.min_value=1
		amount.max_value=int(q["ask"])
		amount.step=1
		amount.value=int(q["ask"])
		amount.tooltip_text="Твоя предлагаемая цена"
		amount.custom_minimum_size=Vector2(123,34) if scene.wide_layout else Vector2(116,30)
		input_box.add_child(amount)
		var buy := Button.new()
		buy.text="Купить / торг"
		scene._style_market_action(buy,true,3,8)
		if scene.wide_layout:
			buy.custom_minimum_size=Vector2(132,36)
			buy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		buy.disabled=key in scene.ui.career.get("skin_market",{}).get("own",[])
		if buy.disabled: buy.tooltip_text="Уже есть в инвентаре."
		amount.editable=not buy.disabled
		buy.pressed.connect(scene._negotiate.bind(owner,key,amount))
		actions.add_child(buy)
		var swap := State.Peer.swap_quote(scene.ui.career,owner,key)
		if not swap.is_empty():
			var swap_button := Button.new()
			swap_button.text="Обмен с доплатой"
			scene._style_market_action(swap_button,false,3,8)
			if scene.wide_layout:
				swap_button.custom_minimum_size=Vector2(163,36)
				swap_button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			swap_button.pressed.connect(func(): _confirm_peer({"action":"swap","owner":owner,"id":key,"want":swap["want"],"net":swap["net"]},_swap_text(key,str(swap["want"]),int(swap["net"]))))
			actions.add_child(swap_button)
		elif scene.wide_layout:
			# Keep all price inputs and trade buttons vertically aligned.
			var no_swap: Label = scene._label("Нет обмена",15,State.MUTED)
			no_swap.custom_minimum_size.x=163
			no_swap.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			no_swap.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			actions.add_child(no_swap)

func _swap_text(id: String,want: String,net: int) -> String:
	var adjustment: String = "Ты доплачиваешь "+scene._cash(net) if net>0 else ("Тебе доплатят "+scene._cash(-net) if net<0 else "Без доплаты")
	return "Получишь %s\nОтдашь %s\n%s" % [State.Market.item(id).get("name",id),State.Market.item(want).get("name",want),adjustment]

func _offer_text(q: Dictionary) -> String:
	var item_name := str(State.Market.item(str(q["id"])).get("name",q["id"]))
	var text := str(q["name"])+" · "+"Предложение друга"+"\n"
	match str(q["kind"]):
		"SELL": text+="Продаст тебе %s за %s" % [item_name,scene._cash(int(q["amount"]))]
		"BUY": text+="Купит у тебя %s за %s" % [item_name,scene._cash(int(q["amount"]))]
		"SWAP": text+=_swap_text(str(q["id"]),str(q["want"]),int(q["amount"]))
	return text+"\n"+"Действует до дня %d" % int(q["expires"])

func _negotiate(owner: String,key: String,amount: SpinBox) -> void:
	if not _peer_allowed(): return
	var q := State.Peer.listing(scene.ui.career,owner)
	if q.is_empty() or str(q["id"])!=key:
		scene._feedback("Лот уже недоступен.")
		scene.refresh()
		return
	var offered := roundi(amount.value)
	if offered<int(q["minimum"]):
		scene._feedback("Встречная цена продавца: %s. Нажми ещё раз, чтобы подтвердить."%scene._cash(int(q["minimum"])))
		amount.value=int(q["minimum"])
		return
	if offered>State.Market.wallet(scene.ui.career):
		scene._feedback("Не хватает "+scene._cash(offered-State.Market.wallet(scene.ui.career)))
		return
	_confirm_peer({"action":"buy","owner":owner,"id":key,"amount":offered},"Купить %s у %s за %s?" % [State.Market.item(key).get("name",key),q["name"],scene._cash(offered)])

func _confirm_peer(data: Dictionary,text: String) -> void:
	if not _peer_allowed(): return
	scene.ui._pause_clock(false)
	scene.pending=""
	scene.pending_peer=data
	scene.confirm.dialog_text=text
	DecisionUI.ask(scene.confirm,"SKIN MARKET   /   ОБМЕН",DecisionUI.LIME,"Подтвердить",504)

func _settle_peer() -> void:
	if not _peer_allowed():
		scene.pending_peer={}
		return
	var data := scene.pending_peer
	scene.pending_peer={}
	var owner := str(data.get("owner",""))
	if data.has("expected_ask"):
		var current := State.Peer.listing(scene.ui.career,owner)
		if current.get("id","")!=data.id or current.get("ask",0)!=data.expected_ask:
			scene._feedback("Цена или предмет изменились. Проверь лот ещё раз.")
			scene.refresh()
			return
	var market := State.Market.state(scene.ui.career)
	if not market["npc"].has(owner): return
	# Roll back only touched entries, not the complete world or all NPCs.
	var old_npc: Dictionary = market["npc"][owner].duplicate(true)
	var old_listing: Dictionary = market["listings"].get(owner,{}).duplicate(true)
	var before := {}
	for key in ["own","recent","friend_offer","player_history","player_listings","earned_skin_owners"]: before[key]=market[key].duplicate(true)
	for key in ["transactions","volume","direct_count","direct_volume"]: before[key]=market[key]
	var cash := State.Market.wallet(scene.ui.career)
	var ok := false
	match str(data.get("action","")):
		"buy": ok=State.Peer.buy_listing(scene.ui.career,owner,str(data["id"]),int(data["amount"]))
		"swap": ok=State.Peer.accept_swap(scene.ui.career,owner,str(data["id"]),str(data["want"]),int(data["net"]))
		"friend": ok=State.Peer.accept_friend(scene.ui.career,data["offer"])
	if ok and not scene.ui.get_node("/root/SaveManager").stage_career(scene.ui.career):
		for key in before: market[key]=before[key]
		market["npc"][owner]=old_npc
		if old_listing.is_empty(): market["listings"].erase(owner)
		else: market["listings"][owner]=old_listing
		scene.ui.career["pro_career"]["balance"]=cash
		ok=false
	scene._feedback("Сделка выполнена." if ok else "Сделка недоступна или сохранение не удалось.")
	if ok and is_instance_valid(scene.ui.browser_shell): scene.ui.browser_shell.refresh_status()
	if ok and scene.market_view=="offers": scene.page_index=0
	scene.refresh()

func _decline() -> void:
	var market := State.Market.state(scene.ui.career)
	var old: Dictionary = market["friend_offer"].duplicate(true)
	if State.Peer.decline_friend(scene.ui.career):
		if not scene.ui.get_node("/root/SaveManager").stage_career(scene.ui.career):
			market["friend_offer"]=old
			scene._feedback("Не удалось сохранить.")
		scene.refresh()
