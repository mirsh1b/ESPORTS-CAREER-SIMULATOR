extends RefCounted
const K=preload("res://scripts/darknet/ui.gd")
const D=preload("res://scripts/darknet_preview.gd")
const Service=preload("res://scripts/darknet_service.gd")
const Trade=preload("res://scripts/darknet_trade.gd")
const T=preload("res://scripts/darknet_service_terms.gd")
const P=preload("res://scripts/darknet_worker_policy.gd")
const View=preload("res://scripts/darknet_contract_panel.gd")

static func _slab(p:Control,x:float,y:float,w:float,h:float,ink:Color=K.HOT)->Control:
	var b:=K.block(p,x,y,w,h,K.CARD.lerp(ink,.095),Color(ink,.24),16)
	b.clip_contents=true
	b.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
	K.art(b,"wave",w*.44,0,w*.68,h*1.16,ink)
	return b

static func draw(u)->void:
	var customer:bool=u.route=="client"
	var row:Dictionary=u.customer if customer else u.active
	var progress:=Service.customer_progress(u.c,row) if customer else Service.progress(u.c)
	var m:=View.metrics(row,progress,u.day)
	var status:=str(progress.get("status","MISSING"))
	if status=="MISSING" or not P.is_boost(row) or int(m.goal)<=0:
		# Legacy and unavailable loans have their own close/refund controls.
		u.draw_more="order" if customer else "job"
		u._full()
		return
	var s:=int(row.start)
	var goal:=int(row.target)
	var elapsed:=int(m.elapsed)
	var term:=int(m.duration)
	var escrow:=int(row.get("escrow",0))
	var alias:=D.alias(str(row.executor),u.c) if customer else D.private_alias(str(row.client))
	var now:=int(progress.get("elo",s))
	var gain:=int(m.earned)
	var paired:=not str(row.get("helper","")).is_empty()
	var close:=T.settlement(row,gain,status=="READY",status in ["BANNED","SERVICE_REMOVED"])
	var full:=T.settlement(row,goal-s,true)
	var share:=Service.Ledger.share(int(full.paid),paired) if not customer else 0
	var points:Array=[]
	var first_day:=int(row.get("accepted",u.day))
	var last_day:=first_day
	var history:Variant=row.get("recent_results",[])
	if history is Array:
		for i in range(history.size()-1,-1,-1):
			var item:Variant=history[i]
			if not item is Dictionary or not item.has("elo"):continue
			if points.is_empty():
				first_day=int(item.get("day",first_day))
				if m.maps==history.size():
					points.append(s)
					first_day=int(row.get("accepted",first_day))
			points.append(int(item.elo))
			last_day=int(item.get("day",u.day))
	var summary:=str({"WAITING":"Начало работы","ON_TRACK":"По графику","BEHIND":"Отставание","READY":"Цель достигнута","BANNED":"Блокировка","EXPIRED":"Срок истёк","INELIGIBLE":"Нет допуска"}.get(m.pace,"В работе"))
	var w:float=u.lw
	var p:=K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	K.txt(p,"Рейтинг по договору",34,25,w-350,62,30,K.WHITE,true)
	K.chip(p,summary,w-235,37,201,K.ICE if m.pace=="WAITING" else K.TEAL if m.pace in ["ON_TRACK","READY"] else K.GOLD,19,39)
	K.txt(p,("Исполнитель   ·   " if customer else "Заказчик   ·   ")+alias,35,90,w-70,36,19,K.MUTED)
	K.line(p,34,146,w-68)
	var inner:=w-68
	for i in 3:
		var x:=34+inner*i/3.
		var n:=int([s,now,goal][i])
		K.badge(p,n,x,182,69)
		K.txt(p,["Старт","Сейчас","Цель"][i],x+87,174,inner/3.-92,30,19,K.MUTED)
		K.txt(p,K.fmt(n)+" ELO",x+87,206,inner/3.-92,52,28,K.TEAL if i==1 else K.WHITE,true)
	var graph:=K.block(p,33,292,inner,268,K.WELL,K.CLEAR,12)
	if points.size()>=2:
		K.art(graph,"trend",46,42,inner-99,164,K.TEAL,points)
		K.txt(graph,"День %d"%first_day,31,211,198,41,17,K.DIM)
		K.txt(graph,"Засчитано матчей: %d"%m.maps,22,211,inner-44,41,18,K.MUTED,false,K.MID)
		K.txt(graph,"День %d"%last_day,inner-192,211,157,41,17,K.DIM,false,K.END)
		K.chip(graph,"%+d ELO"%(now-s),48,57,141,K.TEAL if now>=s else K.HOT2,17,34)
	else:
		K.ico(graph,"chart",inner*.5-23,58,46,K.ICE)
		K.txt(graph,"Недостаточно данных для графика" if m.maps else "Пока нет засчитанных матчей",24,119,inner-48,57,25,K.WHITE,true,K.MID)
		K.txt(graph,"Засчитано матчей: %d"%m.maps if m.maps else "Здесь появится график ELO после первой игры.",24,180,inner-48,33,19,K.MUTED,false,K.MID)
	K.pair(p,"Засчитано","+%d из %d ELO"%[gain,goal-s],34,589,inner,K.TEAL,21)
	K.bar(p,34,641,inner,float(gain)/(goal-s))
	K.pair(p,"Время работы","%d из %d дн."%[elapsed,term],34,684,inner,K.ICE,21)
	K.bar(p,34,734,inner,float(elapsed)/term,K.ICE)
	K.btn(p,"Журнал договора",34,797,inner*.48,62,u.more.bind("order" if customer else "job"),"line","history")
	K.btn(p,"Парный буст",w-34-inner*.48,797,inner*.48,62,u.go.bind("duo"),"line","duo").name="DarknetOpenDuo"
	w=u.rw
	p=K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	var hero:=_slab(p,24,24,w-48,172,K.ICE)
	K.txt(hero,"До срока",27,20,w-109,44,21,K.INK,true)
	K.txt(hero,"%d дн."%m.remaining,24,68,w-109,67,46,K.WHITE,true)
	K.txt(p,"Если закрыть сейчас",34,226,w-68,52,26,K.WHITE,true)
	K.pair(p,"Резерв",K.usd(escrow),34,309,w-68)
	K.pair(p,"Заработано",K.usd(close.gross),34,364,w-68)
	K.pair(p,"Комиссия",K.usd(-int(close.fee)),34,419,w-68,K.HOT2)
	K.pair(p,"Возврат заказчику",K.usd(close.refund),34,474,w-68)
	K.line(p,34,533,w-68)
	K.pair(p,"Исполнителям" if customer and paired else "Исполнителю" if customer else "Тебе",K.usd(int(progress.get("payable",0))),34,557,w-68,K.TEAL,23)
	K.pair(p,"За всю работу",K.usd(int(full.paid)-share),34,613,w-68,K.WHITE,21)
	var ext:Dictionary=row.get("extension_request",{})
	var key:="order" if customer else "job"
	var helper:="Доля напарника сейчас: %s. "%K.usd(int(progress.get("helper_payable",0))) if paired and not customer else ""
	if ext.get("status")=="PENDING":
		K.btn(p,"Продление на %d дн. · "%int(ext.get("days",0))+("Ответить" if customer else "Ожидает ответа"),34,681,w-68,55,u.more.bind(key),"soft","clock",18)
	elif not customer and ext.is_empty() and Service.extension_available(u.c,row,"you",u.day):
		K.btn(p,"Запросить ещё %d дн."%Service.Business.extension_days(row),34,681,w-68,55,u.ui._service_action.bind("extend",""),"line","clock",18)
	else:
		K.prose(p,helper+"Расчёт зависит от условий договора и прогресса в матчах.",34,675,w-68,82,18)
	if customer:
		K.btn(p,"Написать исполнителю",34,763,w-68,56,u.go.bind("chat"),"line","chat")
	else:
		var action:=K.btn(p,"Вернуть аккаунт и получить оплату",34,763,w-68,56,u.ui._service_action.bind("claim","") if status=="READY" else Callable(),"hot" if status=="READY" else "line","check" if status=="READY" else "lock",18)
		action.name="DarknetClaimService"
		if status!="READY":action.tooltip_text="Выплата доступна после выполнения условий договора."
	K.btn(p,"Отменить заказ" if customer else "Отменить и вернуть аккаунт",34,824,w-68,55,u.ui._confirm_contract_close.bind(customer),"plain","",18)
