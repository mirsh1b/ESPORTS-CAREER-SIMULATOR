extends RefCounted
const K=preload("res://scripts/darknet/ui.gd")
const D=preload("res://scripts/darknet_preview.gd")
const Service=preload("res://scripts/darknet_service.gd")
const Trade=preload("res://scripts/darknet_trade.gd")
const T=preload("res://scripts/darknet_service_terms.gd")
const P=preload("res://scripts/darknet_worker_policy.gd")
const Accounts=preload("res://scripts/faceit_accounts.gd")
const Status=preload("res://scripts/darknet_market_status.gd")

static func draw(u)->void:
	match str(u.route):
		"profile":_profile(u)
		"pulse":_pulse(u)
		_:_jobs(u)

static func _slab(p:Control,x:float,y:float,w:float,h:float,ink:Color=K.HOT)->Control:
	var b:=K.block(p,x,y,w,h,K.CARD.lerp(ink,.095),Color(ink,.24),16)
	b.clip_contents=true
	b.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
	K.art(b,"wave",w*.44,0,w*.68,h*1.16,ink)
	return b

static func _jobs(u)->void:
	var st:Dictionary=u.state
	var w:float=u.lw
	var p:=K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	var claim:=Service.player_claimed_elo(u.c)
	var registered:=Service.player_registered(u.c)
	var alias:=D.alias("you",u.c)
	var personal:bool=u.route=="personal"
	u.jobs=u.ui._job_rows(u.service).filter(func(j): return (Service.Business.reserved_for(j,u.day)=="you")==personal)
	var items:Array=u.jobs.filter(func(j): return not st.eligible or claim>=int(j.target)+100)
	match int(st.jsort):
		0:pass
		1:items.sort_custom(func(a,b):return int(a.price)>int(b.price))
		2:items.sort_custom(func(a,b):return int(a.get("search_deadline",a.get("deadline",0)))<int(b.get("search_deadline",b.get("deadline",0))))
	var me:=K.hit(p,20,16,w-40,94,"Профиль бустера",u.go.bind("profile"))
	K.art(me,"tile",14,15,62,62,K.ICE,[alias.hash()])
	K.txt(me,alias if registered else "Стать бустером",99,10,285,38,25,K.WHITE,true)
	K.txt(me,"Заявлено %s ELO"%K.fmt(claim) if registered else "Создать профиль",99,51,321,30,18,K.MUTED)
	K.stat(me,"Репутация","%d / 100"%Service.rating(u.service,"you") if registered else "—",w*.405,9,180,K.TEAL,23)
	K.stat(me,"Тариф","%d%%"%Service.player_tariff(u.c) if registered else "—",w*.623,9,133,K.INK,23)
	K.stat(me,"Свободно","%d из %d"%[Accounts.free_slots(u.c),Accounts.LIMIT],w*.784,9,146,K.WHITE,23)
	K.ico(me,"edit",w-91,33,23)
	K.line(p,0,125,w)
	K.option(p,["По близости ELO","По бюджету","Скоро истекают"],st.jsort,28,149,265,54,func(i):st.jobpage=0;u.change("jsort",i)).name="DarknetJobSort"
	K.btn(p,"Подходящие по ELO",308,149,286,54,func():st.jobpage=0;u.swap("eligible"),"soft" if st.eligible else "sub","check" if st.eligible else "filter",18).name="DarknetJobEligible"
	K.btn(p,"Состояние рынка",w-308,149,278,54,u.go.bind("pulse"),"plain","chart",18)
	for i in 4:
		K.txt(p,["Цель","Прирост","Срок","Резерв"][i],(w*[.041,.392,.584,.77][i]),217,w*.188,49,17,K.MUTED,true,K.START if i==0 else K.MID)
	var page:=clampi(int(st.jobpage),0,maxi(0,ceili(float(items.size())/6.)-1))
	st.jobpage=page
	var rows:=items.slice(page*6,page*6+6)
	if not rows.is_empty():
		var sel:Dictionary=rows[0]
		for row in rows:
			if row.id==st.job: sel=row
		for i in rows.size():
			var a:Dictionary=rows[i]
			var ok:bool=sel.id==a.id
			var b:=K.hit(p,12,270+i*89,w-24,85,D.private_alias(str(a.client)),u.change.bind("job",a.id),K.PINK if ok else K.CLEAR,K.PINKEDGE if ok else K.CLEAR)
			K.badge(b,a.start,24,16,54)
			K.txt(b,"%s → %s"%[K.fmt(a.start),K.fmt(a.target)],98,9,w*.29,37,23,K.WHITE,true)
			K.txt(b,D.private_alias(str(a.client)),98,47,w*.29,29,17,K.MUTED)
			K.txt(b,"+%d ELO"%(a.target-a.start),w*.392-12,0,w*.188,84,20,K.TEAL,true,K.MID)
			K.txt(b,"%d дн."%P.work_term(a),w*.584-12,0,w*.188,84,20,K.INK,false,K.MID)
			K.txt(b,K.usd(a.price),w*.77-12,0,w*.188,84,22,K.HOT2 if ok else K.WHITE,true,K.MID)
			K.ico(b,"next",w-68,33,19,K.HOT if ok else K.DIM)
			if not ok:K.line(b,19,86,w-62,K.HAIR)
		_offer(u,sel)
	else:
		K.txt(p,"Открытых заказов пока нет" if u.jobs.is_empty() else "Нет подходящих заказов",28,394,w-56,60,29,K.WHITE,true,K.MID)
		if u.jobs.is_empty():
			var hint:="Заказы появятся, когда у клиентов будет свободный бюджет."
			if personal: hint="Создай профиль, чтобы получать заказы напрямую." if not registered else "Клиенты учитывают твой ELO, тариф и доступность."
			K.txt(p,hint,29,472,w-58,44,19,K.MUTED,false,K.MID)
			K.btn(p,"Биржа заказов" if personal else "Личные заказы",(w-245)/2.,543,245,58,u.go.bind("jobs" if personal else "personal"),"line")
		else:K.btn(p,"Показать все",(w-245)/2.,498,245,58,u.change.bind("eligible",false),"line")
		var empty:=K.block(u.body,u.right,0,u.rw,900,K.CARD,K.LINE,17)
		K.txt(empty,"Допуск по ELO",33,30,u.rw-66,58,27,K.WHITE,true)
		K.prose(empty,"Заявленный рейтинг должен быть минимум на 100 ELO выше цели заказа.",33,111,u.rw-66,136,21)
		K.btn(empty,"Открыть профиль",33,320,u.rw-66,64,u.go.bind("profile"),"hot")
		K.btn(empty,"Все условия и отчёт",33,408,u.rw-66,58,u.more.bind("work"),"line")
	K.line(p,0,819,w)
	K.pager(p,29,839,w-58,page,6,items.size(),func(i):u.change("jobpage",i))

static func _offer(u,a:Dictionary)->void:
	var w:float=u.rw
	var p:=K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	var curve:=Service.player_capacity(u.c,u.day)
	var q:=Service.player_offer(u.c,a,false,curve)
	var alt:=Service.player_offer(u.c,a,true,curve)
	var claim:=Service.player_claimed_elo(u.c)
	var ok:=claim>=int(a.target)+100
	var version:=Service.order_tariff_version(a)
	var quote:=int(q.get("quote",0))
	var fee:=T.fee(quote,version)
	var net:=quote-fee
	var priority:=Service.Business.priority_workers(a,u.day)
	var cause: String=u.ui._work_block()
	if cause.is_empty(): cause=Service.bid_block(u.c,a)
	var hero:=_slab(p,25,25,w-50,173,K.ICE)
	K.txt(hero,"При выполнении",25,22,w-110,40,20,K.INK,true)
	K.txt(hero,K.usd(net) if not q.is_empty() else "—",24,62,w-103,79,51,K.WHITE,true)
	K.txt(p,"Условия заявки",33,223,w-66,52,27,K.WHITE,true)
	K.btn(p,"Подробнее",w-213,228,180,44,u.more.bind("work"),"plain","next",17)
	K.pair(p,"Заявленный ELO","от "+K.fmt(a.target+100),34,292,w-68,K.WHITE if ok else K.GOLD)
	K.pair(p,"Поиск исполнителя","ещё %d дн."%maxi(0,int(a.get("search_deadline",a.get("deadline",0)))-u.day),34,343,w-68)
	K.pair(p,"Выполнить","до дня %d"%q.due if not q.is_empty() else "—",34,394,w-68)
	K.pair(p,"Ориентир",str(P.estimated_maps(a,claim))+" матч.",34,445,w-68)
	K.line(p,33,502,w-66)
	K.pair(p,"Твоя цена",K.usd(quote) if quote else "—",34,525,w-68)
	K.pair(p,"Комиссия","−"+K.usd(fee),34,572,w-68,K.HOT2)
	var prompt:="Заказчик может выбрать другого исполнителя. Число матчей указано для ориентира."
	if Service.Business.reserved_for(a,u.day)=="you":
		prompt="До начала дня %d заказ доступен %s."%[a.preferred_until,"только тебе" if priority.size()==1 else "тебе и доверенным исполнителям"]
	elif priority.has("you"):prompt="Ты в доверенном круге. Заказчик всё равно сравнивает доступные отклики."
	elif int(a.get("player_priority_until",0))>=u.day:prompt="Можно откликнуться до автоподбора. Другие заявки тоже участвуют."
	if not cause.is_empty():prompt=cause
	elif q.is_empty():prompt="Стандартные условия недоступны."
	elif quote>a.price:
		prompt="Твоя цена $%d выше бюджета $%d."%[quote,a.price]
		if not alt.is_empty() and alt.quote<=a.price: prompt+=" Подойдёт встречная цена."
	K.prose(p,prompt,34,639,w-68,78,18,K.MUTED if cause.is_empty() else K.GOLD)
	if not Service.player_registered(u.c):
		K.btn(p,"Создать профиль",34,728,w-68,64,u.go.bind("profile"),"hot","person")
		return
	var accept:bool=cause.is_empty() and not q.is_empty() and quote<=int(a.price)
	var standard:=K.btn(p,"Откликнуться · "+K.usd(net)+" чистыми",34,728,w-68,64,_reply.bind(u,a,q,false) if accept else Callable(),"hot","send",20)
	standard.name="DarknetAcceptService_"+str(a.id)
	if not accept: standard.tooltip_text=prompt
	if not alt.is_empty():
		var counter:=K.btn(p,"Встречная   ·   "+K.usd(alt.quote)+"   ·   +%d дн."%alt.extra_days,34,807,w-68,59,_reply.bind(u,a,alt,true) if cause.is_empty() and alt.quote<=a.price else Callable(),"line","",19)
		if counter.disabled: counter.tooltip_text=cause if not cause.is_empty() else "Встречная цена выше бюджета заказчика."

static func _reply(u,a:Dictionary,q:Dictionary,flexible:bool)->void:
	u._dismiss()
	var box:Control=u.modal("Условия отклика",780,404)
	var dialog:Control=u.sheet
	var net:=int(q.quote)-T.fee(int(q.quote),Service.order_tariff_version(a))
	K.prose(box,"Цель: %d → %d ELO. Цена %s, после комиссии %s. Срок до дня %d. Назначение не гарантировано."%[a.start,a.target,K.usd(q.quote),K.usd(net),q.due],36,107,698,89,22,K.INK)
	K.prose(box,"По твоему расписанию: %d матчей. Ориентир для заказа: %d."%[q.scheduled_maps,q.estimated_maps],36,205,698,78,19,K.MUTED)
	K.btn(box,"Назад",36,298,173,63,u.close)
	var token:=str(a.id)
	var expected:=Service.bid_confirmation(a,q)
	var submit:=func():
		if not is_instance_valid(dialog) or u.sheet!=dialog or not dialog.visible: return
		# Remove the input blocker before dispatch, including busy/refusal paths.
		dialog.hide()
		u.close()
		u.ui._service_action("bid_flexible" if flexible else "bid",token,null,expected)
	K.btn(box,"Отправить отклик",226,298,518,63,submit,"hot","send")

static func _profile(u)->void:
	var alias:=D.alias("you",u.c)
	var rating:=Service.player_claimed_elo(u.c)
	var registered:=Service.player_registered(u.c)
	var actual:=int(Accounts.primary(u.c,"elo",650))
	var w:float=u.lw
	var p:=K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	K.txt(p,"Как тебя видят заказчики",35,32,w-70,53,29,K.WHITE,true)
	K.art(p,"tile",37,125,94,94,K.ICE,[alias.hash()])
	K.txt(p,alias,167,119,w-213,51,32,K.WHITE,true)
	K.txt(p,"Репутация %d / 100   ·   Тариф %d%%"%[Service.rating(u.service,"you"),Service.player_tariff(u.c)] if registered else "Регистрация исполнителя",167,179,w-200,36,20,K.MUTED)
	K.line(p,35,263,w-70)
	K.txt(p,"Ник на площадке",36,303,w-72,46,22,K.INK,true)
	var nick:=K.field(p,alias if u.ui.draft_name==null else str(u.ui.draft_name),"Ник",36,367,w-336,65,Callable(),"person")
	nick.max_length=18
	nick.name="DarknetBoosterName"
	K.txt(p,"Заявленный ELO",36,462,w-72,46,22,K.INK,true)
	var claim:=K.field(p,str(rating if u.ui.draft_elo<0 else u.ui.draft_elo),"400–5000",36,527,w-336,65,Callable(),"chart")
	claim.max_length=4
	claim.name="DarknetBoosterClaimElo"
	var info:=K.prose(p,"Площадка не проверяет заявленный рейтинг. Он не меняет навыки персонажа. Для отклика нужен рейтинг минимум на 100 ELO выше цели заказа.",36,632,w-72,125,21)
	var guide:=info.text
	var action:=K.btn(p,"Сохранить профиль" if registered else "Зарегистрироваться",36,794,w-72,65,func():
		u.ui._service_action("update_claim" if registered else "register",str(int(claim.text)),nick.text),"hot","check")
	action.name="DarknetBoosterUpdateElo" if registered else "DarknetBoosterRegister"
	# Editing a draft does not change eligibility. Recheck the account on
	# clock updates and validate again in the transaction, not per keystroke.
	var gate:={"reason":""}
	var validate:=func():
		var err:String=gate["reason"]
		if err.is_empty():err=D.Handles.error(nick.text)
		if not claim.text.is_valid_int() or int(claim.text)<400 or int(claim.text)>5000:err="Укажи ELO от 400 до 5 000."
		info.text=guide if err.is_empty() else err
		info.add_theme_color_override("font_color",K.MUTED if err.is_empty() else K.GOLD)
		K.enable_hot(action,err.is_empty() and not (registered and rating==int(claim.text) and alias==nick.text.strip_edges()))
	var refresh:=func():
		gate["reason"]=u.ui._registration_block()
		validate.call()
	var edit_name:=func(value:String):
		u.ui.draft_name=value
		validate.call()
	var edit_elo:=func(value:String):
		u.ui.draft_elo=int(value)
		validate.call()
	nick.text_changed.connect(edit_name)
	claim.text_changed.connect(edit_elo)
	K.btn(p,"Другой ник",w-281,367,245,65,func():
		nick.text=D.Handles.PICKS[posmod(D.Handles.PICKS.find(nick.text)+1,D.Handles.PICKS.size())]
		edit_name.call(nick.text),"line","reset")
	K.btn(p,"Мой ELO · %d"%actual,w-281,527,245,65,func():
		if claim.text==str(actual): return
		claim.text=str(actual)
		edit_elo.call(claim.text),"line")
	refresh.call()
	u.valid_form=refresh
	w=u.rw
	p=K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	K.txt(p,"Моя работа",34,37,w-68,54,28,K.WHITE,true)
	var values:=[str(u.service.completed),str(u.service.cancelled),"%d из %d"%[Accounts.free_slots(u.c),Accounts.LIMIT],str(Service.repeat_clients(u.service,"you")),K.usd(u.service.earned)]
	for i in 5:
		K.pair(p,["Выполнено","Сорвано","Свободные слоты","Повторные клиенты","Чистые выплаты"][i],values[i],34,143+i*64,w-68,K.TEAL if i==4 else K.WHITE)
	K.line(p,34,486,w-68)
	K.prose(p,"Для временного аккаунта нужен один свободный слот. Игроки T1 не могут принимать заказы.",34,526,w-68,108,21)
	K.btn(p,"Все показатели работы",34,645,w-68,60,u.more.bind("work"),"line","chart")
	K.btn(p,"Финансы и архив",34,724,w-68,60,u.go.bind("ledger"),"line","ledger")
	K.btn(p,"Условия и риски",34,803,w-68,56,u.go.bind("rules"),"plain","rules")

static func _pulse(u)->void:
	var info:=Status.snapshot(u.service,u.day)
	var w:float=u.w
	var p:=K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	K.txt(p,"Заказы на буст",38,33,w-76,58,32,K.WHITE,true)
	K.txt(p,"Открытые заявки, работа и фактические результаты договоров",39,100,w-78,43,20,K.MUTED)
	var diag: Dictionary = u.service.get("outcome_diagnostics",{})
	var unassigned: Dictionary = diag.get("unassigned",{})
	var activity: Dictionary = u.service.get("market_activity_v2",{})
	var cleared := maxi(0,int(unassigned.get("closed",0))-int(unassigned.get("reasons",{}).get("SERVICE_REMOVED",0)))
	var current := int(activity.get("day",0))==int(u.day)
	var col := (w-124.)/4.
	for i in 4:
		var b:=K.block(p,38+i*(col+16),174,col,142,K.WELL)
		K.stat(b,["В работе","На бирже","Личные заявки","Успешность"][i],[str(info.active),str(info.pending-info.priority),str(info.priority),"%d%%"%info.percent if info.percent>=0 else "—"][i],25,25,col-51,K.TEAL if i==3 else K.WHITE,32)
	K.txt(p,"Закрытые сделки",38,356,w-76,50,27,K.WHITE,true)
	K.txt(p,"%d выполнено   ·   %d сорвано   ·   %d снято до назначения"%[info.done,info.failed,cleared],39,418,w-78,54,25,K.INK,true)
	K.bar(p,39,483,w-78,float(info.done)/maxi(1,int(info.closed)),K.TEAL,12)
	K.txt(p,"Движение рынка",38,548,w-76,49,26,K.WHITE,true)
	var meter := "С обновления NPC разместили: %d."%int(activity.get("npc_posted",0))
	if current:
		meter="Сегодня новых заявок NPC: %d   ·   Подходящих кандидатов в автоподборе: %d   ·   Назначений: %d. "%[activity.get("posted_today",0),activity.get("competing_today",0),activity.get("assigned_today",0)]+meter
	K.prose(p,meter+" Учитываются оплаченные заявки, а не черновики. Успешность считается по закрытым договорам, не по всем заявкам.",39,612,w-78,99,19)
	K.btn(p,"Открыть биржу",38,762,col,65,u.go.bind("jobs"),"hot","jobs")
	K.btn(p,"Исполнители",54+col,762,col,65,u.go.bind("crew"),"line","crew")
	K.btn(p,"Топ месяца",70+2*col,762,col,65,u.go.bind("ranking"),"line","star")
