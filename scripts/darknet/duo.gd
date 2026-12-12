extends RefCounted
const K=preload("res://scripts/darknet/ui.gd")
const D=preload("res://scripts/darknet_preview.gd")
const Service=preload("res://scripts/darknet_service.gd")
const Trade=preload("res://scripts/darknet_trade.gd")
const T=preload("res://scripts/darknet_service_terms.gd")
const P=preload("res://scripts/darknet_worker_policy.gd")
const Accounts=preload("res://scripts/faceit_accounts.gd")
const Timeline=preload("res://scripts/darknet_duo_timeline.gd")

static func _slab(p:Control,x:float,y:float,w:float,h:float,ink:Color=K.HOT)->Control:
	var b:=K.block(p,x,y,w,h,K.CARD.lerp(ink,.095),Color(ink,.24),16)
	b.clip_contents=true
	b.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
	K.art(b,"wave",w*.44,0,w*.68,h*1.16,ink)
	return b

static func draw(u)->void:
	var order:Dictionary=u.customer
	var active:Dictionary=u.active
	var partner:=str(active.get("helper",""))
	var paired:=not partner.is_empty()
	var client:bool=active.is_empty() and not str(order.get("helper","")).is_empty()
	var mode:=str(u.ui.duo_view)
	var w:float=u.lw if mode=="contract" else u.w
	var p:=K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	p.name="DarknetDuoPanel"
	for i in 3:
		var step:=(w-60)/3.
		var key:String=["contract","partners","history"][i]
		K.btn(p,["Договор","Напарники","История"][i],24+i*step,23,step-7,57,u.ui._set_duo_view.bind(key),"soft" if mode==key else "plain",["ledger","crew","history"][i]).name="DarknetDuoView_"+key
	K.line(p,0,104,w)
	if mode!="contract":
		var original=u.ui.root_body
		u.ui.root_body=u.lane(p,25,132,w-50,741)
		if mode=="partners":u.ui._duo_directory(u.service,u.day)
		else:
			var rows:Array=u.service.history.filter(func(row):return row is Dictionary and not str(row.get("helper","")).is_empty())
			u.ui._duo_history(rows)
		u.ui.root_body=original
		return
	if active.is_empty() and not client:
		_start(u,p,w)
		return
	if client:
		active=order
		partner=str(order.helper)
		paired=true
	var progress:=Service.customer_progress(u.c,order) if client else Service.progress(u.c)
	var full:=Service.duo_payment(active,T.distance(active),true,false,paired)
	var started:bool=client or Service.helper_has_started(u.c,active)
	var status:=str(progress.get("status","MISSING"))
	var pre:bool=not started and status=="ACTIVE"
	var lead:=D.alias(str(order.get("executor","")),u.c) if client else D.alias("you",u.c)
	K.txt(p,"До первого матча" if pre else "Участники договора",34,134,w-280,53,28,K.WHITE,true)
	K.chip(p,"Пара собрана" if paired else ("Нужен напарник" if pre else "Соло"),w-239,143,201,K.TEAL if paired else K.GOLD)
	var col:=(w-123)/2.
	for i in 2:
		var b:=K.block(p,34+i*(col+55),221,col,231,K.WELL,K.LINE,14)
		var nick:=lead if not i else D.alias(partner,u.c) if paired else "Не назначен"
		K.art(b,"tile",27,32,63,63,K.ICE if not i else K.TEAL,[nick.hash()])
		K.txt(b,nick,112,25,col-129,42,23,K.WHITE,true)
		K.txt(b,"Исполнитель" if not i else "Напарник",112,66,col-126,36,19,K.MUTED)
		K.line(b,27,126,col-54)
		if not i or paired:
			K.txt(b,"Доля после комиссии",27,151,col-130,49,19,K.MUTED)
			K.txt(b,"50%" if paired else "100%",col-120,150,90,52,25,K.TEAL,true,K.END)
		else: K.btn(b,"Выбрать напарника" if pre else "Подбор завершён",25,150,col-50,53,u.more.bind("duo") if pre else Callable(),"line")
	K.ico(p,"duo",w*.5-17,316,34,K.MUTED)
	if client:
		K.txt(p,"Твой заказ",34,486,w-70,55,26,K.WHITE,true)
		K.prose(p,"Исполнитель и напарник выполняют заказ вместе. Возврат и срок зависят от договора, сумма резерва не увеличивается.",35,562,w-70,141,21,K.MUTED)
		K.btn(p,"Открыть свой заказ",34,744,(w-84)*.5,60,u.go.bind("order"),"hot","order")
		K.btn(p,"Детали и расчёты",50+(w-84)*.5,744,(w-84)*.5,60,u.more.bind("duo"),"line","ledger")
	elif paired:
		_windows(u,p,w,active,partner,status)
	else:
		K.txt(p,"Совместная работа",34,486,w-70,55,26,K.WHITE,true)
		K.prose(p,"Напарника можно пригласить до первого матча на аккаунте заказчика. Площадка учитывает доступность, совместимость и согласие исполнителя." if pre else "После начала работы над заказом подбор недоступен. Ты можешь продолжить выполнение в одиночку.",35,551,w-70,114,21,K.MUTED)
		K.btn(p,"Подобрать напарника" if pre else "Условия договора",34,744,w-68,60,u.more.bind("duo"),"line","duo")
	w=u.rw
	p=K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	var hero:=_slab(p,25,25,w-50,163,K.TEAL)
	K.txt(hero,"Цель договора",27,20,w-109,44,21,K.INK,true)
	K.txt(hero,"%s → %s ELO"%[K.fmt(active.start),K.fmt(active.target)],24,68,w-99,67,34,K.WHITE,true)
	K.txt(p,"При выполнении",34,225,w-68,54,27,K.WHITE,true)
	K.pair(p,"Резерв",K.usd(full.escrow),34,304,w-68)
	K.pair(p,"Комиссия","−"+K.usd(full.fee),34,360,w-68,K.HOT2)
	K.line(p,34,425,w-68)
	K.pair(p,"Исполнителю" if client else "Твоя доля",K.usd(full.lead),34,461,w-68,K.TEAL,24)
	K.pair(p,"Напарнику",K.usd(full.helper),34,530,w-68,K.INK,21)
	K.prose(p,"В паре выплата делится поровну после комиссии. Реальная сумма зависит от заработанного ELO.",34,635,w-68,147,21)
	K.btn(p,"Расчёт и все условия",34,795,w-68,64,u.more.bind("duo"),"line","ledger")

static func _windows(u,p:Control,w:float,active:Dictionary,partner:String,status:String)->void:
	var slot:=str(active.get("helper_account",""))
	var account:=Service.helper_account(u.c,partner,slot)
	var me:bool=slot in u.ui.host.party_ids
	var rules=load("res://scripts/faceit_rules.gd")
	var minute:=int(u.c.get("calendar",{}).get("minute",1140))
	var available:bool=not account.is_empty() and bool(rules.available(u.c,slot,u.day,minute)) and not Service.actual_busy(u.c,partner)
	var allow:bool=not me and available and status=="ACTIVE" and Accounts.active_id(u.c)==str(active.slot) and Accounts.signed_in(u.c)
	var hint:="Прогноз свободного времени, не бронь. Занятость может измениться."
	if allow:
		var candidate:Array=u.ui.host.party_ids.duplicate()
		candidate.append(slot)
		allow=str(rules.validate_party(u.c,candidate)).is_empty() and str(rules.party_invite_reason(u.c,slot)).is_empty()
		if not allow:hint="Проверь состав пати, разницу рейтинга и паузу после приглашения."
	elif not me:
		hint="Для приглашения войди на аккаунт заказчика." if available else "Напарник занят или недоступен. Проверь расписание и аккаунт."
	var disband:bool=not Service.helper_has_started(u.c,active) and status=="ACTIVE" and not Service.actual_busy(u.c,partner)
	K.txt(p,"Расписание напарника",34,486,w-408,55,26,K.WHITE,true)
	K.btn(p,"График и смена аккаунта",w-395,492,360,46,u.more.bind("duo"),"plain","next",18)
	var days:=Service.Work.helper_windows(Trade.person(u.c,partner),active,u.day,minute,u.c) if not account.is_empty() and status=="ACTIVE" else []
	var today:Dictionary=days[0] if not days.is_empty() else {}
	var total:=int(today.get("minutes",0))
	K.txt(p,"Сегодня   ·   %d ч %02d мин свободно"%[total/60,total%60] if total else "Сегодня нет свободных окон",35,551,w-70,37,19,K.MUTED)
	var timeline:=Timeline.new()
	K.rect(p,timeline,17,625,w-38,71)
	timeline.setup(today.get("windows",[]) if int(today.get("day",0))==u.day else [],minute)
	K.btn(p,"Напарник уже в пати" if me else "Пригласить в пати",34,744,(w-84)*.5,60,Callable(u.ui.host,"_toggle_party").bind(true,slot) if allow else Callable(),"line","duo").name="DarknetDuoJoinParty"
	K.btn(p,"Отказаться от партнёрства",50+(w-84)*.5,744,(w-84)*.5,60,u.ui._confirm_duo_release if disband else Callable(),"warn").name="DarknetDuoRelease"
	K.txt(p,hint,35,822,w-70,39,18,K.MUTED)

static func _start(u,p:Control,w:float)->void:
	K.txt(p,"Как собрать пару",35,152,w-70,62,31,K.WHITE,true)
	var items:=[["Возьми заказ","Выбери цель, которую сможешь выполнить в срок."],["Договорись с напарником","До первого матча предложи совместную работу. Напарник может отказаться."],["Вместе достигните цели","Учитываются сыгранные матчи и заработанный ELO."]]
	for i in 3:
		var card:=K.block(p,35,253+i*163,w-70,142,K.WELL,K.LINE,14)
		K.txt(card,"0%d"%(i+1),28,21,78,79,41,K.TEAL,true)
		K.txt(card,items[i][0],125,18,w-235,44,24,K.WHITE,true)
		K.prose(card,items[i][1],125,71,w-240,65,19,K.MUTED)
	K.btn(p,"К доступным заказам",35,777,w-70,65,u.go.bind("jobs"),"hot","jobs")
	w=u.rw
	p=K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	var hero:=_slab(p,25,25,w-50,173,K.TEAL)
	K.txt(hero,"После комиссии",25,22,w-110,40,20,K.INK,true)
	K.txt(hero,"50 / 50",24,62,w-103,79,51,K.WHITE,true)
	var links:Dictionary=Service.Work.profile(u.service,"you").get("partners",{})
	var trusted:=0
	for id in links:
		if Service.Work.partner_signal(links,str(id),u.day).kind=="TRUSTED":trusted+=1
	K.txt(p,"Твои связи",34,247,w-68,51,28,K.WHITE,true)
	K.pair(p,"Знакомые напарники",str(links.size()),34,335,w-68)
	K.pair(p,"Проверенные связи",str(trusted),34,393,w-68,K.TEAL)
	K.line(p,34,478,w-68)
	K.prose(p,"У тебя пока нет парного договора. Выплаты по предыдущим заказам доступны в истории.",34,525,w-68,142,21)
	K.btn(p,"История парных заказов",34,776,w-68,65,u.ui._set_duo_view.bind("history"),"line","history")
