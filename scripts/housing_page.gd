extends VBoxContainer

const DecisionUI = preload("res://scripts/decision_ui.gd")

const Housing=preload("res://scripts/housing.gd")
const Kit=preload("res://scripts/career_home_kit.gd")
const COPY:={
	"starter":"Паркет, тёплая гирлянда и знакомый вид во двор. Сюда всегда можно вернуться бесплатно.",
	"middle":"Светлый дуб, морская зелень и рабочее место у окна. На полке — книги и керамика.",
	"high":"Акустические панели, контурный свет и мощный ПК. Из окна виден весь город."
}
const GOLD:=Color("ffc781")
const PANEL:=Color("182435")
var game:Control
var cards:=GridContainer.new()
var notice:Label
var confirmation:=ConfirmationDialog.new()
var signature:Array=[]
var pending:Dictionary={}
var refresh_in:=0.

static func build(ui:Control) -> void:
	var site:=new()
	site.game=ui
	site.name="HousingPage"
	ui.page_container.add_child(site)

func _ready() -> void:
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",19)
	var title:=HBoxContainer.new()
	title.add_theme_constant_override("separation",16)
	add_child(title)
	var logo:=TextureRect.new()
	logo.texture=Kit.icon("home",GOLD)
	logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size.x=54
	title.add_child(logo)
	var heading:=Kit.label(title,"Переезд и покупка квартир",40,Kit.INK,true)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.clip_text=false
	heading.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var wallet:=Kit.label(title,"",25,Kit.ACCENT,true,HORIZONTAL_ALIGNMENT_RIGHT)
	wallet.name="Balance"
	wallet.clip_text=false
	wallet.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	cards.add_theme_constant_override("h_separation",22)
	cards.add_theme_constant_override("v_separation",20)
	add_child(cards)
	notice=_paragraph(self,"",Kit.ACCENT)
	var terms:=_panel(self,Color("141f30"),Kit.EDGE,20)
	Kit.label(terms,"Условия переезда",22,GOLD,true)
	_paragraph(terms,"Первый месяц оплачивается сразу. Затем аренда списывается ежемесячно в день заселения. Если такого числа нет, платёж пройдёт в последний день месяца.")
	_paragraph(terms,"При нехватке денег ты вернёшься в хрущёвку без долгов. Переезд завершает аренду без возврата оплаты. Купленные квартиры остаются у тебя.")
	add_child(confirmation)
	confirmation.title="Подтверждение переезда"
	confirmation.ok_button_text="Подтвердить"
	confirmation.cancel_button_text="Отмена"
	confirmation.confirmed.connect(_confirm)
	resized.connect(_layout)
	_layout()
	_refresh()

func _layout() -> void:
	cards.columns=3 if size.x>=1340 else (2 if size.x>=920 else 1)

func _panel(parent:Control, fill:Color, edge:Color, padding:int) -> VBoxContainer:
	var panel:=PanelContainer.new()
	var style:=Kit.skin(fill,edge,16)
	style.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel",style)
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",12)
	panel.add_child(stack)
	return stack

func _paragraph(parent:Control,value:String,tint:=Kit.MUTED) -> Label:
	var label:=Kit.label(parent,value,19,tint)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.clip_text=false
	label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	return label

func _money(n:int) -> String:
	return "$%d %03d"%[n/1000,n%1000] if n>=1000 else "$%d"%n

func _process(delta:float) -> void:
	refresh_in-=delta
	if refresh_in>0.:return
	refresh_in=.4
	_refresh()

func _refresh(message:="") -> void:
	var c:Dictionary=game.career
	var home:=Housing.current(c)
	var wallet:=Housing.balance(c)
	var due:=int(c.get("housing",{}).get("due",0))
	var values:=[home,wallet,due,Housing.owns(c,"middle"),Housing.owns(c,"high")]
	if signature==values and message.is_empty():return
	signature=values
	var balance:=find_child("Balance",true,false) as Label
	balance.text="Баланс   "+_money(wallet)
	for child in cards.get_children():
		cards.remove_child(child)
		child.queue_free()
	for id:String in Housing.HOMES:
		_listing(id,home,due)
	var tip:="Нажми F6, чтобы вернуться в квартиру."
	notice.text=(message+"  " if not message.is_empty() else "")+tip

func _listing(id:String,home:String,due:int) -> void:
	var data:Dictionary=Housing.HOMES[id]
	var owned:=Housing.owns(game.career,id)
	var here:=id==home
	var content:=_panel(cards,PANEL,Kit.ACCENT if here else Kit.EDGE,20)
	var tag:="ЗДЕСЬ ЖИВЁШЬ" if here else ("В СОБСТВЕННОСТИ" if owned else "ДОСТУПНА")
	Kit.label(content,"%d-Й ЭТАЖ     /     %s"%[data.floor,tag],16,Kit.ACCENT if here else GOLD,true)
	var photo:=TextureRect.new()
	photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.custom_minimum_size.y=300
	photo.texture=load("res://assets/housing/%s.webp"%id)
	content.add_child(photo)
	Kit.label(content,data.title,33,Kit.INK,true)
	var description:=_paragraph(content,COPY[id])
	description.custom_minimum_size.y=70
	description.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if owned:
		Kit.label(content,"Без ежемесячной платы",22,Kit.ACCENT,true)
		_action(content,id,"move","Ты уже здесь" if here else "Переехать бесплатно")
	else:
		if here:
			_paragraph(content,"Платёж %s   ·   %s"%[Housing.Dates.date_text(due),_money(data.rent)],GOLD)
		else:
			_action(content,id,"rent","Снять   ·   %s / мес."%_money(data.rent))
		_action(content,id,"buy","Купить   ·   "+_money(data.buy))

func _action(parent:Control,id:String,action:String,caption:String) -> void:
	var cost:=Housing.price(game.career,id,action)
	var missing:=cost-Housing.balance(game.career)
	var button:=Button.new()
	button.text=caption
	button.custom_minimum_size.y=56
	button.disabled=cost<0 or missing>0
	button.tooltip_text="Не хватает "+_money(missing) if missing>0 else caption
	button.mouse_default_cursor_shape=Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font",Kit.BOLD)
	button.add_theme_font_size_override("font_size",20)
	var primary:=action!="buy"
	button.add_theme_color_override("font_color",Kit.BG if primary else GOLD)
	button.add_theme_color_override("font_hover_color",Kit.BG)
	button.add_theme_color_override("font_disabled_color",Kit.FAINT)
	button.add_theme_stylebox_override("normal",Kit.skin(GOLD if primary else PANEL,GOLD,10))
	button.add_theme_stylebox_override("hover",Kit.skin(Color("ffdaa6"),GOLD,10))
	button.add_theme_stylebox_override("disabled",Kit.skin(Kit.RAISED,Kit.EDGE,10))
	button.pressed.connect(_ask.bind(id,action))
	parent.add_child(button)

func _ask(id:String,action:String) -> void:
	if game.browser_shell._busy():return
	game._pause_clock(false)
	if not await game._await_player_boundary():return
	if not is_inside_tree() or game.active_page!="HOUSING":return
	var c:Dictionary=game.career
	var price:=Housing.price(c,id,action)
	if price<0 or price>Housing.balance(c):
		_refresh("Условия изменились. Проверь баланс.")
		return
	pending={"id":id,"action":action,"home":Housing.current(c),"price":price,"day":c.day}
	var text:="Переехать бесплатно" if action=="move" else ("Купить за "+_money(price) if action=="buy" else "Снять за "+_money(price)+" в месяц")
	confirmation.dialog_text="%s · %s?\nОстанется %s."%[Housing.HOMES[id].title,text,_money(Housing.balance(c)-price)]
	if action=="rent":
		var next:=Housing.next_month(c.day,Housing.Dates.date(c.day).day)
		confirmation.dialog_text+="\nСледующий платёж "+Housing.Dates.date_text(next)+"."
	if not Housing.owns(c,pending.home):
		confirmation.dialog_text+="\nТекущая аренда закончится без возврата оплаты."
	DecisionUI.ask(confirmation,"ЖИЛЬЁ",DecisionUI.GOLD,"Снять" if action=="rent" else "Купить")

func _confirm() -> void:
	if pending.is_empty() or not is_inside_tree() or game.active_page!="HOUSING":return
	var deal:=pending
	pending={}
	var c:Dictionary=game.career
	if game.browser_shell._busy() or game.clock_step_active or game.closing_career or game.close_requested \
			or deal.day!=c.day or deal.home!=Housing.current(c) or deal.price!=Housing.price(c,deal.id,deal.action):
		_refresh("Условия изменились. Выбери квартиру ещё раз.")
		return
	if not Housing.move_in(c,deal.id,deal.action,get_node("/root/SaveManager").stage_career):
		_refresh("Не удалось оформить переезд. Деньги не списаны.")
		return
	game.browser_shell.refresh_status()
	_refresh("Теперь ты живёшь в квартире «%s»."%Housing.HOMES[deal.id].title)
