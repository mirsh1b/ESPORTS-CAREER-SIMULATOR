extends Control

# Presentation adapter only. The existing site owns all mutations, confirmation
# dialogs, save transactions and the v1-v4 order state machine.
const K=preload("res://scripts/darknet/ui.gd")
const D=preload("res://scripts/darknet_preview.gd")
const Service=preload("res://scripts/darknet_service.gd")
const Trade=preload("res://scripts/darknet_trade.gd")
const Accounts=preload("res://scripts/faceit_accounts.gd")
const Market=preload("res://scripts/faceit_account_market.gd")
const MarketPanel=preload("res://scripts/darknet/market.gd")
const BoostPanel=preload("res://scripts/darknet/boost.gd")
const Records=preload("res://scripts/darknet/records.gd")
const Contract=preload("res://scripts/darknet/contract.gd")
const Duo=preload("res://scripts/darknet/duo.gd")
const ServicePanel=preload("res://scripts/darknet/service.gd")
const Motion=preload("res://scripts/ui_motion.gd")
const SECTIONS:={"market":"market","tag":"sell","order":"boost","jobs":"boost","personal":"boost","duo":"boost","crew":"boosters","ledger":"deals","chat":"messages","rules":"risks","profile":"boost","pulse":"boost","rates":"boost","sales":"deals","report":"boosters","ranking":"boosters"}
const MAIN:={"market":"market","sell":"tag","boosters":"crew","deals":"ledger","messages":"chat","risks":"rules"}

const NAV:=[
	["","ТОРГОВЛЯ"],["market","Аккаунты"],["tag","Продажа"],
	["","БУСТ"],["order","Заказать буст"],["jobs","Биржа заказов"],["personal","Личные заказы"],["duo","Парный буст"],["crew","Исполнители"],
	["","КАБИНЕТ"],["ledger","Мои сделки"],["chat","Сообщения"]]
const TITLES:={
	"market":["Рынок аккаунтов","Объявления FACEIT от 1 000 ELO","Выставить аккаунт","tag","plus"],
	"tag":["Продажа аккаунта","Объявление действует 28 игровых дней","Мои объявления","sales","ledger"],
	"order":["Заказать буст","Выбери цель и предел расходов","Тарифы","rates","chart"],
	"personal":["Личные заказы","Покупатели выбрали твой профиль. После окончания приоритета заказ уйдёт на биржу.","Биржа заказов","jobs","jobs"],
	"jobs":["Биржа заказов","Выбери заявку по рейтингу, сроку и оплате","Мой профиль","profile","person"],
	"duo":["Парный буст","Работа с напарником по одному договору","Мои сделки","ledger","ledger"],
	"crew":["Исполнители","Кто принимает заказы и кто уже в работе","Топ месяца","ranking","star"],
	"ranking":["Топ месяца","Результаты выполненных заказов · только внутри игры","Исполнители","crew","crew"],
	"chat":["Сообщения","Закрытые каналы договоров","Мои сделки","ledger","ledger"],
	"ledger":["Мои сделки","Выплаты, расходы на буст и торговля аккаунтами","Мои объявления","sales","tag"],
	"sales":["Мои объявления","Текущие лоты, архив и черновики","Выставить аккаунт","tag","plus"],
	"rules":["Правила и риски","Площадка работает только внутри игры","Тарифы","rates","chart"],
	"active":["Активный договор","Исполнитель   /   Заказ на буст","Открыть канал","chat","chat"],
	"bids":["Мой заказ","Заказчик   /   Выбор исполнителя","К исполнителям","crew","crew"],
	"client":["Мой заказ","Заказчик   /   Исполнитель назначен","Открыть канал","chat","chat"],
	"rates":["Тарифы на буст","Стоимость зависит от ступеней рейтинга","К заказу","order","order"],
	"profile":["Профиль бустера","Эти данные видны заказчикам","Биржа заказов","jobs","jobs"],
	"report":["Профиль исполнителя","Публичная история заказов","К исполнителям","crew","crew"],
	"pulse":["Состояние рынка","Закрытые договоры и доступная работа","Биржа заказов","jobs","jobs"]
}

var ui
var c:Dictionary
var route:="market"
var subroute:=""
var state:={"q":"","min":1000,"max":10000,"price":10000000,"sort":0,"page":0,"own":0,"gap":100,"budget":1,"manual":true,"job":"","jobpage":0,"eligible":false,"jsort":0,"fin":0,"exec":"","esort":0,"efilter":0,"epage":0,"eq":"","chat":"","chatpage":0,"period":0,"cashpage":0,"bidpage":0,"rank_period":0,"rank_page":0}
var active:Dictionary={}
var customer:Dictionary={}
var service:Dictionary={}
var funds:Dictionary={}
var own:Array=[]
var jobs:Array=[]
var offers:Array=[]
var stage:Control
var sheet:Control
var body:Control
var w:=0.
var h:=900.
var lw:=0.
var rw:=0.
var right:=0.
var wallet:=0
var day:=1
var attention:=0
var pending:=false
var reveal:=false
var prior:=""
var draw_more:=""
var valid_form:Callable
var inner_scroll:ScrollContainer
var inner_key:=""
var toast:Control
var restore_scroll:=0
var rank_render_key: Array = []

func setup(owner_site)->void:
	ui=owner_site
	c=ui.c
	state.merge({"q":ui.needle,"min":ui.min_elo,"max":ui.max_elo,"price":ui.max_price,"sort":ui.market_sort,"page":ui.page,"selected":ui.selected,"manual":ui.manual_order,"jobpage":ui.job_page,"eligible":ui.job_eligible,"jsort":ui.job_sort},true)
	var ex:Dictionary=ui.host.get_meta("darknet_executors",{})
	state.eq=str(ex.get("search",""))
	state.esort=clampi(int(ex.get("sort",0)),0,4)
	state.efilter=clampi(int(ex.get("status",0)),0,4)
	state.epage=maxi(0,int(ex.get("page",0)))
	var chrome:=ui.host.page_container.get_parent() as MarginContainer
	var left:=chrome.get_theme_constant("margin_left")
	var top:=chrome.get_theme_constant("margin_top")
	position=Vector2(-left,-top)
	resized.connect(refresh)
	refresh()

func reflow()->void:
	if not is_inside_tree() or not is_instance_valid(ui):return
	var m:=ui.host.page_container.get_parent() as MarginContainer
	var span:float=ui.size.x+m.get_theme_constant("margin_left")+m.get_theme_constant("margin_right")
	var high:=maxf(1055,ui.host.page_scroll.size.y)
	size=Vector2(maxf(span,1850),high)
	ui.custom_minimum_size.y=high-m.get_theme_constant("margin_top")-m.get_theme_constant("margin_bottom")

func _sync()->void:
	ui.selected=state.selected
	ui.needle=state.q
	ui.min_elo=state.min
	ui.max_elo=state.max
	ui.max_price=state.price
	ui.market_sort=state.sort
	ui.ascending=state.sort==1
	ui.page=state.page
	ui.job_page=state.jobpage
	ui.job_sort=state.jsort
	ui.job_eligible=state.eligible
	ui.manual_order=state.manual
	if ui.section=="boosters":
		ui.host.set_meta("darknet_executors",{"search":state.eq,"sort":state.esort,"status":state.efilter,"page":state.epage})
	ui._remember()

func update_clock()->void:
	if not is_instance_valid(stage):return
	funds=Market.funds(c,"you")
	wallet=int(funds.available)
	day=int(c.get("day",1))
	for pair in [["DarknetLiveAvailable",K.usd(wallet)],["DarknetLiveDay","День %d"%day]]:
		var label:=stage.find_child(pair[0],true,false) as Label
		if is_instance_valid(label):
			label.text=pair[1]
			if pair[0]=="DarknetLiveAvailable":label.tooltip_text="Баланс: "+K.usd(int(funds.balance))+"  ·  Доступно: "+K.usd(wallet)
	if valid_form.is_valid():valid_form.call()
	var focus:=get_viewport().gui_get_focus_owner()
	if is_instance_valid(sheet) or (focus is LineEdit and is_ancestor_of(focus)):return
	if focus is OptionButton and focus.get_popup().visible:return
	if draw_more=="order" and ui.live_form_refresh.is_valid():
		ui.live_form_refresh.call()
		return
	if route in ["tag","profile"] or (route=="order" and valid_form.is_valid()):return
	if route=="ranking" and rank_render_key==[day,Service.BoosterRanking.revision(c.get("darknet_service",{}))]: return
	refresh()

func refresh()->void:
	if pending:return
	pending=true
	_rebuild.call_deferred()

func go(key:String)->void:
	if not SECTIONS.has(key):return
	var mode: String={"order":"customer","rates":"customer","jobs":"work","personal":"work","duo":"duo","profile":"work"}.get(key,ui.boost_mode)
	var different:=str(ui.section)!=str(SECTIONS[key]) or str(ui.boost_mode)!=mode
	if different:
		ui.form_account=""
		state.gap=100
		state.budget=1
		state.bidpage=0
		if mode=="duo":ui.duo_view="contract"
		if mode=="work":state.jobpage=0
	ui.section=SECTIONS[key]
	ui.boost_mode=mode
	if key in ["jobs","personal"] and key!=route: state.jobpage=0
	subroute=key if key in ["personal","rates","profile","sales","pulse","report","ranking"] else ""
	draw_more=""
	ui.notice=""
	ui.editing_profile=key=="profile"
	ui.host.page_scroll.set_deferred("scroll_vertical",0)
	if key=="chat":
		state.chatpage=0
		state.chat=""
	if key=="crew": ui.host.set_meta("darknet_executor_route",{})
	reveal=true
	_sync()
	refresh()

func change(key:String,v:Variant)->void:
	state[key]=v
	refresh()

func swap(key:String)->void:
	change(key,not bool(state[key]))

func reset_inner()->void:
	draw_more=""
	subroute=""
	_sync_from_actions()
	refresh()

func _sync_from_actions()->void:
	if draw_more=="directory" and ui.host.get_meta("darknet_executor_route",{}).is_empty():
		draw_more=""
		subroute=""
	state.jobpage=ui.job_page
	state.manual=ui.manual_order

func more(key:String)->void:
	draw_more=key
	ui.notice=""
	reveal=true
	refresh()

func close()->void:
	if is_instance_valid(sheet):sheet.queue_free()
	sheet=null

func _unhandled_key_input(ev:InputEvent)->void:
	if ev.is_action_pressed("ui_cancel") and is_instance_valid(sheet):
		close()
		get_viewport().set_input_as_handled()

func modal(title:String,mw:float,mh:float)->Control:
	close()
	sheet=K.block(self,0,0,size.x,size.y,Color("#030309bb"),K.CLEAR,0)
	sheet.mouse_filter=Control.MOUSE_FILTER_STOP
	var box:=K.block(sheet,(size.x-mw)/2,(size.y-mh)/2,mw,mh,K.CARD,K.LINE,21)
	K.txt(box,title,36,24,mw-107,58,31,K.WHITE,true)
	K.small(box,"close","Закрыть",mw-77,31,43,close,true)
	return box

func _resolve()->void:
	var key:=str(ui.section)
	route=MAIN.get(key,"market")
	if key=="boost":
		match str(ui.boost_mode):
			"duo":route="duo"
			"work":route="active" if not active.is_empty() else "jobs"
			_:route="order" if customer.is_empty() else ("bids" if str(customer.get("executor","")).is_empty() else "client")
	if subroute=="personal" and not active.is_empty(): subroute=""
	if not subroute.is_empty() and SECTIONS.get(subroute,"")==key:
		route=subroute
	if prior!=route and prior!="": draw_more=""
	prior=route

func _rebuild()->void:
	pending=false
	if not is_inside_tree() or not is_instance_valid(ui) or ui.is_queued_for_deletion():return
	# All transient selections are kept in the view, never in the save.
	close()
	valid_form=Callable()
	restore_scroll=inner_scroll.scroll_vertical if is_instance_valid(inner_scroll) and draw_more==inner_key else 0
	if is_instance_valid(stage):stage.free()
	ui.live_form_refresh=Callable()
	service=Service.state(c)
	active=service.active
	customer=Service.customer_order(c)
	day=int(c.get("day",1))
	funds=Market.funds(c,"you")
	wallet=int(funds.available)
	attention=ui._business_attention()
	_resolve()
	if route=="ranking": rank_render_key=[day,Service.BoosterRanking.revision(service)]
	if route in ["tag","order","sales","rates"]:
		own=D.own_accounts(c)
		state.own=0
		for i in own.size():
			if str(own[i].id)==ui.form_account:state.own=i
		if not own.is_empty():ui.form_account=str(own[state.own].id)
	var tw:=maxf(size.x,1850.)
	var th:=maxf(size.y,1055.)
	stage=K.block(self,0,0,tw,th,K.BG,K.CLEAR,0)
	var rail:=296. if tw>=2090 else 106.
	var x:=rail+42.
	w=minf(tw-x-42,2030.)
	x+=(tw-rail-84-w)*.5
	rw=roundf(w*.355)
	lw=w-rw-26
	right=lw+26
	var heading:=K.block(stage,x,0,w,140,K.CLEAR)
	_sidebar(rail,th)
	_title(heading)
	body=K.block(stage,x,141,w,h,K.CLEAR)
	if not draw_more.is_empty(): _full()
	else:
		match route:
			"market","tag":MarketPanel.draw(self)
			"order","bids","rates":BoostPanel.draw(self)
			"jobs","personal","profile","pulse":ServicePanel.draw(self)
			"active","client":Contract.draw(self)
			"duo":Duo.draw(self)
			_:Records.draw(self)
	_sync()
	if reveal and Motion.enabled(ui.host):Motion.reveal(body,0.12,0.86)
	reveal=false
	if not str(ui.notice).is_empty():
		var a:=K.block(stage,x,80,w-633,45,K.PINK,K.PINKEDGE,8)
		K.txt(a,ui.notice,13,0,a.size.x-72,45,17,K.WHITE,true)
		var b:=K.small(a,"close","Скрыть уведомление",a.size.x-42,2,40,_dismiss,true)
		b.tooltip_text=ui.notice
		toast=a

func _dismiss()->void:
	ui.notice=""
	if is_instance_valid(toast):toast.hide()

func lane(parent:Control,x:float,y:float,width:float,height:float)->VBoxContainer:
	var scroll:=ScrollContainer.new()
	K.rect(parent,scroll,x,y,width,height)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter=Control.MOUSE_FILTER_STOP
	var content:=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",13)
	scroll.add_child(content)
	return content

# Full contract details, version-specific notices, schedules, archived data
# and exceptional states still come directly from the original controllers.
func _full()->void:
	var container:=K.block(body,0,0,w,h,K.CARD,K.LINE,16)
	K.btn(container,"Назад",24,20,180,51,more.bind(""),"line","prev")
	var content:=lane(container,24,91,w-48,h-112)
	inner_scroll=content.get_parent() as ScrollContainer
	inner_key=draw_more
	inner_scroll.set_deferred("scroll_vertical",restore_scroll)
	var previous=ui.root_body
	ui.root_body=content
	match draw_more:
		"order":ui._customer_order()
		"work":ui._work()
		"deals":ui._deals()
		"chat":ui._messages()
		"directory":ui._boosters()
		"duo":ui._duo_work()
		"job":ui._active_job(ui._box(content),service)
		"year":ui._business_finances(content,service)
	ui.root_body=previous


func _sidebar(rail:float,th:float)->void:
	var p:=K.block(stage,0,0,rail,th,K.RAIL,K.CLEAR,0)
	K.block(p,rail-1,0,1,th,K.HAIR,K.CLEAR,0)
	var wide:=rail>120
	K.art(p,"mark",28,40,58,58)
	if wide:
		var first:=K.txt(p,"Any",96,27,105,73,55,K.WHITE,true)
		first.add_theme_font_override("font",K.Brand)
		var second:=K.txt(p,"ELO",94+K.Brand.get_string_size("Any",HORIZONTAL_ALIGNMENT_LEFT,-1,55).x,27,106,73,55,K.HOT,true)
		second.add_theme_font_override("font",K.Brand)
	K.line(p,24,128,rail-48)
	var focus:String={"sales":"ledger","rates":"order","bids":"order","client":"order","active":"jobs","report":"crew","ranking":"crew","profile":"jobs","pulse":"jobs"}.get(route,route)
	var y:=132.
	for entry in NAV+[["rules","Правила и риски"]]:
		var key:=str(entry[0])
		if key=="":
			if wide: K.txt(p,entry[1],32,y+13,rail-55,41,16,K.DIM,true)
			else: K.line(p,24,y+31,rail-48)
			y+=50
			continue
		if key=="rules": y=th-194
		var sel:=key==focus
		var tint:=K.HOT2 if sel else K.INK
		var b:=K.hit(p,18,y,rail-36,59,entry[1],go.bind(key),K.PINK if sel else K.CLEAR,K.CLEAR,K.HOV,11)
		b.name="DarknetBoostWork" if key=="jobs" else "DarknetBoostDuo" if key=="duo" else "DarknetBoostCustomer" if key=="order" and ui.section=="boost" else "DarknetNav_"+str(SECTIONS[key])
		K.ico(b,"send" if key=="personal" else key,18 if wide else 22,16,27,tint if sel else K.MUTED)
		if wide: K.txt(b,entry[1],61,0,rail-107,59,20,tint,sel)
		if key=="personal":
			b.name="DarknetBoostPersonal"
			for job in service.posted.values():
				if Service.Business.reserved_for(job,day)=="you":
					K.block(b,rail-61 if wide else 47,10,9,9,K.HOT,K.CLEAR,5)
					break
		if key=="chat" and attention>0:
			if wide: K.chip(b,str(mini(99,attention)),rail-85,14,36,K.HOT,17,31).name="AnyELOAttention"
			else: K.block(b,47,10,9,9,K.HOT,K.CLEAR,5).name="AnyELOAttention"
		y+=62
	K.line(p,24,th-115,rail-48)
	var profile:=K.hit(p,18,th-98,rail-36,80,"Мой профиль",go.bind("profile"))
	K.art(profile,"tile",14 if wide else 9,14,52,52,K.ICE,[D.alias("you",c).hash()])
	if wide:
		K.txt(profile,D.alias("you",c) if Service.player_registered(c) else "Мой профиль",82,9,rail-153,33,20,K.WHITE,true)
		K.txt(profile,"День %d"%day,82,43,rail-151,28,17,K.DIM).name="DarknetLiveDay"
		K.ico(profile,"edit",rail-82,29,21,K.DIM)

func _title(p:Control)->void:
	var a:Array=TITLES[route]
	K.txt(p,a[0],0,18,w-660,67,44,K.WHITE,true)
	K.txt(p,a[1],1,83,w-670,34,21,K.MUTED)
	var x:=w-524
	K.ico(p,"wallet",x,52,30,K.MUTED)
	K.txt(p,"Доступно",x+46,32,144,31,18,K.MUTED)
	var bal:=K.txt(p,K.usd(wallet),x+46,63,182,43,27,K.WHITE,true)
	bal.name="DarknetLiveAvailable"
	bal.tooltip_text="Баланс: "+K.usd(int(funds.balance))+"  ·  Доступно: "+K.usd(wallet)
	K.block(p,w-310,40,1,61,K.LINE,K.CLEAR,0)
	K.btn(p,a[2],w-277,39,277,61,go.bind(a[3]),"hot" if route in ["sales"] else "line",a[4],20)

func refresh_attention()->void:
	attention=ui._business_attention()
	var badge:=stage.find_child("AnyELOAttention",true,false) as Control
	if is_instance_valid(badge):
		badge.visible=attention>0
		if badge.get_child_count()>0:badge.get_child(0).text=str(mini(99,attention))
