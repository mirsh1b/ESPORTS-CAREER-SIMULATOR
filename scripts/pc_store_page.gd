extends VBoxContainer

const DecisionUI = preload("res://scripts/decision_ui.gd")

const Store=preload("res://scripts/pc_store.gd")
const Kit=preload("res://scripts/career_home_kit.gd")
const Housing=preload("res://scripts/housing.gd")
const VIOLET:=Color("b89bff")
const TILE:=Color("192538")
const SELECTED:=Color("2a2745")
const SELECTED_EDGE:=Color("64558e")
const OWNED:=Color("103337")

var game:Control
var content:=BoxContainer.new()
var rows:=VBoxContainer.new()
var picture:=TextureRect.new()
var balance:Label
var status:Label
var caption:Label
var total:Label
var package_button:Button
var secondary_button:Button
var package_cost:=0
var preview_tabs:=HBoxContainer.new()
var categories:=HBoxContainer.new()
var confirmation:=ConfirmationDialog.new()
var parts:=false
var preview:=2
var pending:Dictionary={}
var signature:Array=[]
var refresh_in:=0.

static func build(ui:Control) -> void:
	var site:=new()
	site.game=ui
	site.name="PCStorePage"
	ui.page_container.add_child(site)

func _ready() -> void:
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",18)
	var header:=_row(self)
	var logo:=TextureRect.new()
	logo.texture=Kit.icon("slashes",VIOLET)
	logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size.x=54
	header.add_child(logo)
	_text(header,"PC Store",40,Kit.INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	balance=_text(header,"",26,Kit.ACCENT,true)
	content.add_theme_constant_override("separation",22)
	add_child(content)
	var left:=_panel(content,Kit.PANEL,20)
	left.get_parent().size_flags_stretch_ratio=.57
	left.add_child(preview_tabs)
	preview_tabs.add_theme_constant_override("separation",9)
	for t in range(1,Store.MAX_TIER+1):
		_tab(preview_tabs,"Т%d · %s"%[t,Store.TIERS[t]],_preview.bind(t))
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical=Control.SIZE_EXPAND_FILL
	left.add_child(picture)
	var summary:=_row(left)
	caption=_text(summary,"",25,Kit.INK,true)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	total=_text(summary,"",28,Kit.INK,true)
	var actions:=_row(left)
	_tab(actions,"",_buy_package)
	package_button=actions.get_child(0)
	package_button.add_theme_stylebox_override("normal",Kit.skin(VIOLET,Kit.CLEAR,10))
	package_button.add_theme_stylebox_override("hover",Kit.skin(VIOLET.lightened(.13),Kit.CLEAR,10))
	package_button.add_theme_stylebox_override("disabled",Kit.skin(TILE,Kit.EDGE,10))
	package_button.add_theme_color_override("font_color",Kit.BG)
	package_button.add_theme_color_override("font_hover_color",Kit.BG)
	package_button.add_theme_color_override("font_disabled_color",Kit.MUTED)
	_tab(actions,"Второй монитор",_toggle_screen)
	secondary_button=actions.get_child(1)
	secondary_button.add_theme_stylebox_override("normal",Kit.skin(Kit.RAISED,Kit.EDGE,10))
	_note(left,"Цены уже учитывают купленные детали.\nПри переезде техника и мебель останутся с тобой.")
	var right:=_panel(content,Kit.PANEL,20)
	right.add_child(categories)
	categories.add_theme_constant_override("separation",10)
	_tab(categories,"Рабочее место",_category.bind(false))
	_tab(categories,"Комплектующие ПК",_category.bind(true))
	rows.add_theme_constant_override("separation",10)
	right.add_child(rows)
	status=_note(self,"",Kit.ACCENT)
	add_child(confirmation)
	confirmation.title="Подтверждение покупки"
	confirmation.ok_button_text="Купить"
	confirmation.cancel_button_text="Отмена"
	confirmation.confirmed.connect(_confirm)
	confirmation.canceled.connect(func():pending={})
	resized.connect(_layout)
	_layout()
	_preview(2)
	_category(false)

func _layout() -> void:
	content.vertical=size.x<1830
	picture.custom_minimum_size.y=480 if content.vertical else 370

func _panel(parent:Control,fill:Color,padding:int) -> VBoxContainer:
	var panel:=PanelContainer.new()
	var style:=Kit.skin(fill,Kit.EDGE,18)
	style.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel",style)
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",16)
	panel.add_child(stack)
	return stack

func _row(parent:Control) -> HBoxContainer:
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",12)
	parent.add_child(line)
	return line

func _text(parent:Control,value:String,pt:int,tint:Color,bold:=false,align:=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label:=Kit.label(parent,value,pt,tint,bold,align)
	label.clip_text=false
	label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	return label

func _note(parent:Control,value:String,tint:=Kit.MUTED) -> Label:
	var note:=_text(parent,value,19,tint)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return note

func _tab(parent:Control,caption_text:String,action:Callable) -> void:
	var tab:=Button.new()
	tab.text=caption_text
	tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tab.custom_minimum_size.y=52
	tab.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	tab.add_theme_font_override("font",Kit.BOLD)
	tab.add_theme_font_size_override("font_size",19)
	tab.add_theme_stylebox_override("hover",Kit.skin(Color("39345a"),VIOLET,10))
	tab.pressed.connect(action)
	parent.add_child(tab)

func _highlight(box:Control,index:int) -> void:
	for tab in box.get_children():
		var active:bool=tab.get_index()==index
		tab.add_theme_stylebox_override("normal",Kit.skin(VIOLET if active else Kit.RAISED,Kit.CLEAR,10))
		tab.add_theme_color_override("font_color",Kit.BG if active else Kit.MUTED)
		tab.add_theme_color_override("font_hover_color",Kit.INK)

func _preview(t:int) -> void:
	preview=t
	picture.texture=load("res://assets/pc_store/rig-%d.webp"%t)
	_highlight(preview_tabs,t-1)
	_refresh()

func _update_caption(gear:Dictionary) -> void:
	package_cost=Store.price(gear,Store.PACKAGES[preview],preview)
	package_button.visible=package_cost>0
	var missing:=package_cost-Housing.balance(game.career)
	package_button.disabled=missing>0
	package_button.text="Не хватает "+_money(missing) if missing>0 else "Купить комплект Т%d"%preview
	var screens:="2 монитора" if preview==4 else "1 монитор"
	package_button.tooltip_text=screens+", ПК и всё рабочее место"
	secondary_button.visible=gear.has("secondary")
	secondary_button.text="Вернуть второй экран" if game.career.get("secondary_stored",false) else "Убрать второй экран"
	package_button.get_parent().visible=package_button.visible or secondary_button.visible
	caption.text="Комплект «%s»  ·  %s"%[Store.TIERS[preview],screens]
	total.text=_money(package_cost) if package_cost>0 else "Собрано"

func _buy_package() -> void:
	if package_cost>0:_ask(Store.PACKAGES[preview],preview,package_cost)

func _toggle_screen() -> void:
	if game.browser_shell._busy():return
	game._pause_clock(false)
	if not await game._await_player_boundary():return
	if not is_inside_tree() or game.active_page!="PC_STORE":return
	if game.clock_step_active or game.closing_career or game.close_requested:return
	if not Store.toggle_secondary(game.career,get_node("/root/SaveManager").stage_career):
		_refresh("Не удалось сохранить изменения.")
	else:
		_refresh("Второй экран убран." if game.career.secondary_stored else "Второй экран установлен.")

func _category(show_parts:bool) -> void:
	parts=show_parts
	_highlight(categories,int(parts))
	_refresh()

func _money(n:int) -> String:
	return "$%d %03d"%[n/1000,n%1000] if n>=1000 else "$%d"%n

func _process(delta:float) -> void:
	refresh_in-=delta
	if refresh_in<=0:
		refresh_in=.4
		_refresh()

func _refresh(message:="") -> void:
	var gear:=Store.equipment(game.career)
	var wallet:=Housing.balance(game.career)
	var values:=[gear,wallet,parts,preview,game.career.get("secondary_stored",false)]
	if values==signature and message.is_empty():return
	signature=values
	balance.text="Баланс   "+_money(wallet)
	_update_caption(gear)
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	var headings:=_row(rows)
	_text(headings,"УСТРОЙСТВО",16,Kit.FAINT,true).custom_minimum_size.x=202
	for t in range(1,Store.MAX_TIER+1):
		var title:="Т%d · %s"%[t,Store.TIERS[t]]
		var heading:=_text(headings,title,19,VIOLET if preview==t else Kit.MUTED,true,HORIZONTAL_ALIGNMENT_CENTER)
		heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for id in (Store.PARTS if parts else Store.DEVICES):
		var line:=_row(rows)
		var title:=VBoxContainer.new()
		title.alignment=BoxContainer.ALIGNMENT_CENTER
		title.custom_minimum_size.x=202
		line.add_child(title)
		var current:=Store.level(gear,id)
		_text(title,Store.PRODUCTS[id][0],20,Kit.INK,true)
		var detail:String=Store.TIERS[current]
		if id=="secondary" and current==0:detail="Нет"
		elif id=="secondary" and game.career.get("secondary_stored",false):detail+=" · убран"
		if id=="pc" and Store.has_pc(gear) and current==0:detail="Своя сборка"
		_text(title,detail,16,Kit.ACCENT if current>0 else Kit.FAINT)
		for t in range(1,Store.MAX_TIER+1):_offer(line,gear,id,t,wallet)
	var tip:="Нажми F6, чтобы увидеть изменения в квартире."
	status.text=(message+"  " if not message.is_empty() else "")+tip

func _offer(line:Control,gear:Dictionary,id:String,t:int,wallet:int) -> void:
	var price:=Store.price(gear,id,t)
	var current:=Store.level(gear,id)
	var installed:=current==t
	var button:=Button.new()
	button.name="Offer_%s_%d"%[id,t]
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y=80 if parts else 93
	button.disabled=price<=0 or price>wallet
	button.mouse_default_cursor_shape=Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
	var selected:=t==preview
	var fill:=SELECTED if selected else TILE
	var edge:=SELECTED_EDGE if selected else Kit.EDGE
	button.add_theme_stylebox_override("normal",Kit.skin(fill,edge,10))
	button.add_theme_stylebox_override("hover",Kit.skin(SELECTED.lightened(.08),VIOLET,10))
	button.add_theme_stylebox_override("pressed",Kit.skin(SELECTED,VIOLET,10))
	var inactive:=SELECTED.darkened(.22) if selected else Kit.BG
	button.add_theme_stylebox_override("disabled",Kit.skin(OWNED if installed else inactive,Kit.ACCENT if installed else edge,10))
	button.pressed.connect(_ask.bind(id,t,price))
	line.add_child(button)
	var stack:=VBoxContainer.new()
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.alignment=BoxContainer.ALIGNMENT_CENTER
	button.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.offset_left=6
	stack.offset_right=-6
	stack.add_theme_constant_override("separation",1)
	var spec:String=Store.PRODUCTS[id][2][t-1]
	button.tooltip_text="Не хватает "+_money(price-wallet) if price>wallet else spec
	var description:=_text(stack,spec,17,Kit.MUTED if button.disabled and not installed else Kit.INK,false,HORIZONTAL_ALIGNMENT_CENTER)
	description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	# Keep prices on a common baseline, including two-line descriptions.
	description.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stack.offset_bottom=-5 if parts else -10
	if t==2 and id=="keyboard":button.tooltip_text+="\nIO Type 68 Magnetic Pro Wireless · магнитные переключатели"
	if t==2 and id=="desk":button.tooltip_text+="\nСветовые панели, стереоколонки и белый коврик IO 90 × 40 см"
	var tag:="Установлено" if installed else ("Пройдено" if t<current else _money(price))
	if installed and id=="secondary" and game.career.get("secondary_stored",false):tag="Куплено"
	var tint:=Kit.FAINT if button.disabled else (VIOLET if selected else Kit.INK)
	_text(stack,tag,21,Kit.ACCENT if installed else tint,true,HORIZONTAL_ALIGNMENT_CENTER)

func _ask(id:String,t:int,quote:int) -> void:
	if game.browser_shell._busy():return
	game._pause_clock(false)
	if not await game._await_player_boundary():return
	if not is_inside_tree() or game.active_page!="PC_STORE":return
	var c:Dictionary=game.career
	if Store.price(Store.equipment(c),id,t)!=quote or quote>Housing.balance(c):
		_refresh("Условия изменились. Проверь цену.")
		return
	pending={"id":id,"tier":t,"price":quote,"day":c.day}
	if Store.PACKAGES.get(t)==id:
		var furniture:String=["","Стол б/у с микрофоном, кресло XINBAO","Белый стол с ковриком IO XL, чёрно-белое кресло","Стол с панелями, кресло с высокой спинкой","Именной стол с пультом RGB, кресло с 4D-подлокотниками"][t]
		var screens:="два монитора" if t==4 else "монитор"
		confirmation.dialog_text="Собрать «%s» за %s? Останется %s.\n%s, ПК, %s, клавиатура и мышь.\nБолее мощные устройства останутся на месте."%[Store.TIERS[t],_money(quote),_money(Housing.balance(c)-quote),furniture,screens]
		if t!=4:confirmation.dialog_text+=" Второй экран покупается отдельно."
		elif c.get("secondary_stored",false):confirmation.dialog_text+=" Второй экран останется убранным."
	else:
		confirmation.dialog_text="%s · %s · %s\nКупить за %s? Останется %s."%[Store.PRODUCTS[id][0],Store.TIERS[t],Store.PRODUCTS[id][2][t-1],_money(quote),_money(Housing.balance(c)-quote)]
	if id=="secondary":
		var mount:="подставке" if t==1 else "кронштейне"
		confirmation.dialog_text+="\nУстановим слева на %s. На экране будут обзор карьеры и игровое время."%mount
	if id=="pc":confirmation.dialog_text+="\nУлучшим все восемь компонентов до выбранного уровня.\nБолее мощные детали останутся на месте."
	DecisionUI.ask(confirmation,"PC STORE",DecisionUI.VIOLET,"Купить",562)

func _confirm() -> void:
	if pending.is_empty() or not is_inside_tree() or game.active_page!="PC_STORE":return
	var deal:=pending
	pending={}
	var c:Dictionary=game.career
	if game.browser_shell._busy() or game.clock_step_active or game.closing_career or game.close_requested or deal.day!=c.day:
		_refresh("Условия изменились. Выбери товар ещё раз.")
		return
	if not Store.purchase(c,deal.id,deal.tier,deal.price,get_node("/root/SaveManager").stage_career):
		_refresh("Покупка не прошла. Деньги не списаны.")
		return
	game.browser_shell.refresh_status()
	if Store.PACKAGES.get(deal.tier)==deal.id:
		_refresh("Комплект «%s» собран."%Store.TIERS[deal.tier])
		return
	_refresh("Установлено · %s · %s."%[Store.PRODUCTS[deal.id][0],Store.TIERS[deal.tier]])
