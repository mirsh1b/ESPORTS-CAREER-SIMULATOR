extends RefCounted
const K=preload("res://scripts/darknet/ui.gd")
const D=preload("res://scripts/darknet_preview.gd")
const Service=preload("res://scripts/darknet_service.gd")
const Trade=preload("res://scripts/darknet_trade.gd")
const T=preload("res://scripts/darknet_service_terms.gd")
const P=preload("res://scripts/darknet_worker_policy.gd")
const Room=preload("res://scripts/darknet_contract_room.gd")
const Directory=preload("res://scripts/darknet_executor_directory.gd")
const MarketPanel=preload("res://scripts/darknet/market.gd")
const Channels=preload("res://scripts/darknet/channels.gd")
const Ranking=preload("res://scripts/darknet/ranking.gd")
const MONTHS:=["Январь","Февраль","Март","Апрель","Май","Июнь","Июль","Август","Сентябрь","Октябрь","Ноябрь","Декабрь"]

static func draw(u)->void:
	match str(u.route):
		"ledger": _ledger(u)
		"sales": _sales(u)
		"crew","report": _crew(u)
		"ranking": Ranking.draw(u)
		"rules": _rules(u)
		"chat": Channels.draw(u)

# The annual ledger includes old periods even when individual contract
# records are no longer retained. Never infer turnover from the visible page.
static func _accounts(u)->Array:
	var result:Array=[]
	for deal in Trade.state(u.c).history.values():
		if not deal is Dictionary:continue
		var sold:bool=deal.get("seller")=="you"
		if not sold and deal.get("buyer")!="you":continue
		var amount:=int(deal.get("price",0))
		var fee:=int(deal.get("fee",0))
		result.append([int(deal.get("day",0)),"Продажа аккаунта" if sold else "Покупка аккаунта","%s   ·   %d ELO"%[str(deal.get("name","—")),int(deal.get("elo",0))],amount-fee if sold else -amount,amount,fee,"Продавец" if sold else "Покупатель",0])
	result.sort_custom(func(a,b):return a[0]>b[0])
	return result

static func _activity(u)->Array:
	var data:=_accounts(u)
	for key in ["history","npc_history"]:
		for row in u.service[key]:
			if not row is Dictionary:continue
			var worker:bool=key=="history"
			if not worker and row.get("client")!="you":continue
			var paid:=int(row.get("executor_paid",row.get("paid",0)))
			var cost:=paid+int(row.get("helper_paid",0))+int(row.get("fee",0))
			var amount:=int(row.get("escrow",cost))
			var result:="%s → %s ELO"%[K.fmt(int(row.get("start",0))),K.fmt(int(row.get("final_elo",row.get("start",0))))]
			data.append([int(row.get("closed",0)),"Выплата за буст" if worker else "Заказ буста",result,paid if worker else -cost,amount,int(row.get("fee",0)),"Исполнитель" if worker else "Заказчик",int(row.get("maps",0))])
	for receipt in Service.BoosterRanking.paid_receipts(u.service):
		var place := "Топ месяца · #%d"%receipt["place"]
		var paid := int(receipt["paid"])
		data.append([int(receipt["day"]),"Приз AnyELO",place,paid,paid,0,"Исполнитель",0])
	data.sort_custom(func(a,b):return a[0]>b[0])
	return data

static func _ledger(u)->void:
	var st:Dictionary=u.state
	var w:float=u.lw
	var p:=K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	K.txt(p,"История операций",32,30,w-365,54,30,K.WHITE,true)
	var data:=_activity(u)
	var periods:Array=u.service.get("business_months",{}).get("you",{}).keys()
	for item in data:
		if int(item[0])<=0:continue
		var key:=Service.Business.month_key(item[0])
		if key not in periods:periods.append(key)
	var current:=Service.Business.month_key(u.day)
	if current not in periods:periods.append(current)
	periods.sort()
	periods.reverse()
	periods.push_front("")
	var labels:=["Всё время"]
	for code in periods.slice(1):labels.append(MONTHS[clampi(int(str(code).right(2)),1,12)-1]+" "+str(code).left(4))
	st.period=clampi(int(st.period),0,periods.size()-1)
	var span:=str(periods[st.period])
	K.option(p,labels,st.period,w-295,26,262,59,func(i):st.cashpage=0;u.change("period",i))
	var rows:=data.filter(func(r):return (span.is_empty() or (int(r[0])>0 and Service.Business.month_key(int(r[0]))==span)) and (st.fin==0 or (st.fin==1 and r[6]=="Исполнитель") or (st.fin==2 and r[6]=="Заказчик") or (st.fin==3 and r[6] in ["Продавец","Покупатель"])))
	var names:=["Все","Работа","Мои заказы","Аккаунты"]
	for i in 4:
		var step:=(w-55)/4.
		K.btn(p,names[i],30+i*step,117,step-9,51,_fin.bind(u,i),"soft" if st.fin==i else "plain","",19)
	K.line(p,0,192,w)
	K.txt(p,"День",35,207,90,42,18,K.MUTED,true)
	K.txt(p,"Операция",154,207,276,42,18,K.MUTED,true)
	K.txt(p,"Роль",w*.515,207,213,42,18,K.MUTED,true)
	K.txt(p,"Сумма",w-269,207,189,42,18,K.MUTED,true,K.END)
	var pg:=clampi(st.cashpage,0,maxi(0,ceili(rows.size()/5.)-1))
	var visible:=rows.slice(pg*5,pg*5+5)
	for i in visible.size():
		var a:Array=visible[i]
		var pos:bool=int(a[3])>=0
		var b:=K.hit(p,14,264+i*104,w-28,98,"Разбор сделки",_cash_detail.bind(u,a))
		K.txt(b,str(a[0]),26,0,76,98,22,K.MUTED,true)
		K.txt(b,a[1],141,13,w*.512-158,35,22,K.WHITE,true)
		K.txt(b,a[2],141,52,w*.512-158,30,18,K.MUTED)
		K.txt(b,a[6],w*.515-14,0,204,98,20,K.INK)
		K.txt(b,("+" if pos else "")+K.usd(a[3]),w-295,0,202,98,25,K.TEAL if pos else K.HOT2,true,K.END)
		K.ico(b,"next",w-84,37,22,K.DIM)
		K.line(b,17,101,w-62,K.HAIR)
	if rows.is_empty(): K.txt(p,"За выбранный период операций нет",20,419,w-40,89,26,K.MUTED,true,K.MID)
	K.btn(p,"Подробный архив",30,815,307,58,u.more.bind("deals"),"line","ledger",18)
	K.pager(p,384,820,w-416,pg,5,rows.size(),func(i):u.change("cashpage",i))
	w=u.rw
	p=K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	var totals:=Service.Business.totals(u.service,"you",span)
	var earned:=int(totals.earned)
	var spent:=int(totals.spent)
	var difference:=earned-spent
	var done:=int(totals.completed)
	var failed:=int(totals.failed)
	K.txt(p,"Финансы бустера",33,28,w-66,56,28,K.WHITE,true)
	K.txt(p,labels[st.period],34,89,w-68,41,20,K.MUTED)
	var summary:=K.block(p,33,157,w-66,162,K.WELL,K.LINE)
	K.stat(summary,"Итог по бусту",("+" if difference>0 else "")+K.usd(difference),24,24,w-112,K.TEAL if difference>=0 else K.HOT2,37)
	K.bar(summary,24,124,w-114,1. if spent+earned>0 else 0.,K.HOT,13)
	if earned>0:K.block(summary,24,124,(w-114)*earned/maxi(1,earned+spent),13,K.TEAL,K.CLEAR,7)
	K.pair(p,"Чистые выплаты",K.usd(earned),34,359,w-68,K.TEAL,21)
	K.pair(p,"Расходы на буст",K.usd(spent),34,418,w-68,K.HOT2,21)
	K.line(p,34,486,w-68)
	K.pair(p,"Выполнено / сорвано","%d / %d"%[done,failed],34,519,w-68)
	K.pair(p,"Матчей за работу",str(totals.maps),34,572,w-68)
	K.pair(p,"Успешность","%d%%"%roundi(100.*done/(done+failed)) if done+failed else "—",34,625,w-68)
	K.prose(p,"Здесь только закрытые договоры. Продажа аккаунтов и текущий резерв не входят в доход от буста.",34,699,w-68,100,18)
	K.btn(p,"Статистика за год",34,812,w-68,57,_year.bind(u,span),"line","chart",19)

static func _fin(u,i:int)->void:
	u.state.cashpage=0
	u.change("fin",i)

static func _year(u,period:String)->void:
	var year:=period.left(4) if not period.is_empty() else Service.Business.month_key(u.day).left(4)
	var years:Array=[Service.Business.month_key(u.day).left(4)]
	for month in Service.Business.months(u.service,"you"):
		var name:=str(month).left(4)
		if name not in years:years.append(name)
	if year not in years:years.append(year)
	years.sort()
	years.reverse()
	var p:Control=u.modal("Финансы бустера · "+year,1028,596)
	var names:=["Янв","Фев","Мар","Апр","Май","Июн","Июл","Авг","Сен","Окт","Ноя","Дек"]
	var periods:=Service.Business.year_months(u.service,"you",year)
	var total:=Service.Business.totals(u.service,"you",year)
	var top:=1
	for item in periods:top=maxi(top,maxi(int(item.spent),int(item.earned)))
	for i in 12:
		var x:=42+i*79
		K.txt(p,names[i],x,367,67,43,18,K.MUTED,false,K.MID)
		K.block(p,x+13,164,42,183,K.WELL,K.CLEAR,7)
		var row:Dictionary=periods[i]
		if not row.earned and not row.spent:K.txt(p,"—",x,289,67,36,19,K.DIM,false,K.MID)
		for j in 2:
			var amount:=int(row.spent if j else row.earned)
			if not amount:continue
			var bar:=maxf(3.,183.*amount/top)
			K.block(p,x+13+j*21,347-bar,18,bar,K.HOT if j else K.TEAL,K.CLEAR,5)
		var tip:="%s: выплаты %s, расходы %s"%[names[i],K.usd(row.earned),K.usd(row.spent)]
		K.hit(p,x,156,67,248,tip,_period.bind(u,year,i+1),K.CLEAR,K.CLEAR,Color(K.ICE,.12))
	K.chip(p,"Выплаты  "+K.usd(total.earned),45,96,301,K.TEAL,19)
	K.chip(p,"Расходы  "+K.usd(total.spent),364,96,301,K.HOT2,19)
	K.txt(p,"Нажми на месяц для подробного отчёта. Пустые месяцы отмечены прочерком.",44,434,941,44,19,K.MUTED)
	K.option(p,years,years.find(year),44,504,274,54,func(i):_year(u,years[i]))
	K.btn(p,"Подробный отчёт",598,504,386,54,_period.bind(u,year,0),"line","ledger")

static func _period(u,year:String,month:int)->void:
	u.ui.finance_year=year
	u.ui.finance_month=month
	u.more("year")

static func _cash_detail(u,a:Array)->void:
	var p:Control=u.modal(a[1],754,562)
	K.txt(p,a[2],36,101,673,51,24,K.WHITE,true)
	K.pair(p,"День закрытия",str(a[0]) if a[0] else "—",36,180,682)
	K.pair(p,"Роль",a[6],36,236,682)
	K.pair(p,"Цена",K.usd(a[4]),36,292,682)
	K.pair(p,"Комиссия по сделке",K.usd(a[5]),36,348,682)
	K.line(p,36,407,682)
	K.pair(p,"Итог для тебя",K.usd(a[3]),36,437,682,K.TEAL if int(a[3])>0 else K.HOT2,24)
	K.txt(p,"Комиссию платит продавец или исполнитель.",36,497,681,33,17,K.MUTED)

static func _sales(u)->void:
	var w:float=u.lw
	var p:=K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	K.txt(p,"В продаже",34,31,w-68,57,29,K.WHITE,true)
	var count:=0
	var listings:Dictionary=Trade.state(u.c).listings
	for i in u.own.size():
		var a:Dictionary=u.own[i]
		var uid:=Trade.slot_uid(u.c,"you",str(a.id))
		if listings.get(uid,{}).get("seller")!="you":continue
		var b:=K.block(p,33,107+count*108,w-66,100,K.WELL,K.LINE)
		K.badge(b,a.elo,24,29,55)
		K.txt(b,a.name,101,19,250,39,23,K.WHITE,true)
		K.txt(b,K.fmt(a.elo)+" ELO",101,60,250,29,19,K.MUTED)
		K.txt(b,K.usd(int(listings[uid].price)),w*.36,22,157,70,26,K.WHITE,true)
		K.btn(b,"Изменить",w-497,28,210,59,MarketPanel._manage.bind(u,uid),"line","edit")
		K.btn(b,"Снять",w-275,28,185,59,u.ui._trade.bind("cancel",uid,0),"warn")
		count+=1
	if count==0:
		K.ico(p,"tag",w*.5-29,285,58,K.DIM)
		K.txt(p,"Сейчас лотов нет",28,374,w-56,60,32,K.WHITE,true,K.MID)
		K.btn(p,"Выставить аккаунт",w/2.-163,483,326,65,u.go.bind("tag"),"hot","plus")
	K.line(p,34,660,w-68)
	K.txt(p,"Старые черновики",34,700,w-68,55,26,K.WHITE,true)
	var draft:=D.drafts(u.c)
	var number:int=draft.get("sale",{}).size()+draft.get("boost",{}).size()
	K.txt(p,"Черновиков: %d"%number if number else "Нет сохранённых черновиков.",34,772,w-391,52,19,K.MUTED)
	K.btn(p,"Подробный архив",w-346,766,310,64,u.more.bind("deals"),"line","ledger",18)
	w=u.rw
	p=K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	K.txt(p,"История сделок",34,34,w-68,58,27,K.WHITE,true)
	var deals:=_accounts(u)
	if deals.is_empty():K.txt(p,"Пока нет завершённых сделок",34,175,w-68,85,21,K.MUTED)
	for i in mini(2,deals.size()):
		var a:Array=deals[i]
		var b:=K.hit(p,22,137+i*115,w-44,103,a[1],_cash_detail.bind(u,a),K.WELL)
		K.txt(b,a[1],21,16,299,38,21,K.WHITE,true)
		K.txt(b,a[2],21,58,327,31,18,K.MUTED)
		K.txt(b,K.usd(a[3]),w-218,19,148,65,23,K.TEAL if int(a[3])>=0 else K.HOT2,true,K.END)
	K.btn(p,"Все сделки",34,415,w-68,61,u.go.bind("ledger"),"line","ledger")
	K.prose(p,"После продажи навыки и деньги остаются у персонажа. Профессиональная карьера требует сохранить хотя бы одну привязку FACEIT к LINK.",34,562,w-68,166,19)
	K.btn(p,"Правила и риски",34,794,w-68,62,u.go.bind("rules"),"plain","rules")

static func _rules(u)->void:
	var info:=[
		["rules","Блокировка аккаунта","Санкции могут повлиять на доступ к FACEIT и карьеру. Если аккаунт блокируют при выполнении заказа, деньги возвращаются заказчику.",K.HOT2],
		["wallet","Резерв и выплата","По новым договорам исполнитель платит 20% от заработанного, минимум $1. Выплата зависит от пройденных ступеней ELO. Лимита матчей нет. Старые договоры сохраняют свои условия.",K.TEAL],
		["person","Владение аккаунтом","Навыки не переходят к покупателю. Продав последний аккаунт, ты потеряешь доступ к FACEIT до покупки или регистрации другого. Регистрация стоит $100.",K.ICE],
		["star","Репутация и конкуренция","Заявленный ELO может отличаться от настоящего. Изучи историю работы. Цена не гарантирует результат: после 2 500 ELO стоимость буста резко растёт.",K.GOLD]
	]
	var w:float=(u.w-26)*.5
	for i in 4:
		var a:Array=info[i]
		var b:=K.block(u.body,(w+26)*(i%2),463*(i/2),w,437,K.CARD,K.LINE,17)
		var pin:=K.block(b,37,35,61,61,Color(a[3],.1))
		K.ico(pin,a[0],14,14,33,a[3])
		K.txt(b,a[1],37,125,w-74,59,30,K.WHITE,true)
		K.prose(b,a[2],37,210,w-74,146,21,K.INK)
		K.btn(b,["К заказам","Узнать тариф","Мои аккаунты","К исполнителям"][i],32,352,283,55,u.go.bind(["jobs","rates","tag","crew"][i]),"plain","arrow")

static func _crew(u)->void:
	var st:Dictionary=u.state
	var w:float=u.lw
	var p:=K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	p.name="DarknetExecutorDirectory"
	if u.route=="report":
		for worker in Directory.roster(u.c):
			if worker.alias==st.exec:
				_report(u,p,worker)
				return
	var f:=K.field(p,st.eq,"Ник исполнителя",25,25,w-600,57,func(s):st.epage=0;u.change("eq",s.strip_edges()),"search")
	f.text_changed.connect(func(v):
		if v=="" and st.eq!="": st.epage=0;u.change("eq",""))
	K.option(p,["По репутации","По ELO","По заказам","По заработку","По цене"],st.esort,w-560,25,244,57,func(i):st.epage=0;u.change("esort",i),18)
	K.option(p,["Действующие","Принимают заказы","В работе","Перерыв","Архив"],st.efilter,w-301,25,276,57,func(i):st.epage=0;u.change("efilter",i),18)
	var roster:=Directory.roster(u.c)
	var ready := roster.filter(func(r):return r.status=="idle").size()
	var busy := roster.filter(func(r):return r.status=="busy").size()
	var archived := roster.filter(Directory._is_archive).size()
	var totals := K.txt(p,"Профилей: %d   ·   Готовы к отклику: %d   ·   В работе: %d   ·   Архив: %d"%[roster.size(),ready,busy,archived],32,96,w-64,36,17,K.ICE,true)
	totals.name="AnyELOCatalogCounts"
	totals.tooltip_text="Профиль не означает доступный отклик. Допуск зависит от аккаунта, занятости, режима работы и условий конкретного заказа."
	var rows:=roster.filter(func(r):
		var status:=str(r.status)
		var archive:=Directory._is_archive(r)
		if not str(st.eq).strip_edges().is_empty() and not str(r.alias).to_lower().contains(str(st.eq).strip_edges().to_lower()):return false
		return (st.efilter==0 and not archive) or (st.efilter==1 and status=="idle") or (st.efilter==2 and status=="busy") or (st.efilter==3 and not archive and not status in ["idle","busy"]) or (st.efilter==4 and archive))
	var key:=str(["rating","elo","done","earned","tariff"][st.esort])
	rows.sort_custom(func(a,b):
		if a[key]==b[key]:return str(a.alias)<str(b.alias)
		return int(a[key])<int(b[key]) if key=="tariff" else int(a[key])>int(b[key]))
	var pg:=clampi(st.epage,0,maxi(0,ceili(rows.size()/7.)-1))
	st.epage=pg
	var visible:=rows.slice(pg*7,pg*7+7)
	for i in 4:
		K.txt(p,["Исполнитель","Репутация","Выполнено","Тариф"][i],32 if not i else [0.,.345,.55,.762][i]*w,141,w*.18,38,17,K.MUTED,true,K.START if not i else K.MID)
	K.line(p,0,186,w)
	if visible.is_empty():
		K.txt(p,"Таких исполнителей нет",26,379,w-52,55,27,K.WHITE,true,K.MID)
		K.btn(p,"Сбросить фильтры",w*.5-160,484,320,61,func():st.eq="";u.change("efilter",0),"hot")
		var empty:=K.block(u.body,u.right,0,u.rw,900,K.CARD,K.LINE,17)
		K.prose(empty,"Проверь ник или выбери другой статус.",32,38,u.rw-64,110,22,K.INK)
		return
	var selected:Dictionary=visible[0]
	for row in visible:
		if row.alias==st.exec:selected=row
	st.exec=str(selected.alias)
	for i in visible.size():
		var q:=_presentation(visible[i])
		var index:=str(q[0])
		var chosen:bool=st.exec==index
		var b:=K.hit(p,11,194+i*88,w-22,85,q[0],u.change.bind("exec",index),K.PINK if chosen else K.CLEAR,K.PINKEDGE if chosen else K.CLEAR)
		K.art(b,"tile",21,15,54,54,[K.ICE,K.TEAL,K.HOT,K.GOLD][index.hash()%4],[str(q[0]).hash()])
		K.txt(b,q[0],96,9,w*.285-66,36,22,K.WHITE,true)
		K.txt(b,q[6],96,45,w*.285-66,31,17,K.TEAL if q[6]=="Готов к отклику" else K.MUTED)
		for j in 3:
			K.txt(b,["%d / 100"%q[2],"%d из %d"%[q[3],q[3]+q[4]],"%d%%"%q[5]][j],float([.345,.55,.762][j])*w-11,0,w*.18,85,21,K.TEAL if j==0 else K.INK,true,K.MID)
		K.ico(b,"next",w-64,31,23,K.DIM)
	K.line(p,0,827,w)
	K.pager(p,29,843,w-58,pg,7,rows.size(),func(i):u.change("epage",i))
	_profile_sidebar(u,_presentation(selected))

static func _presentation(row:Dictionary)->Array:
	var names:={"idle":"Готов к отклику","busy":"В работе","banned":"Блокировка","archived":"Архив","ineligible":"Недоступен","no_account":"Нет аккаунта","paused":"Перерыв","left":"Покинул профессию","career_break":"Карьерный перерыв","not_accepting":"Не принимает заказы"}
	return [row.alias,row.elo,row.rating,row.done,row.failed,row.tariff,str(names.get(str(row.status),"Недоступен")),row.earned,row.repeat_clients]

static func _profile_sidebar(u,a:Array,full:bool=false)->void:
	var w:float=u.rw
	var p:=K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	K.art(p,"tile",34,35,82,82,[K.ICE,K.TEAL,K.HOT,K.GOLD][str(u.state.exec).hash()%4],[str(a[0]).hash()])
	K.txt(p,a[0],140,30,w-178,51,31,K.WHITE,true)
	K.txt(p,"Заявлено %s ELO"%K.fmt(a[1]) if int(a[1])>=0 else "Нет заявленного ELO",140,84,w-177,33,19,K.MUTED)
	K.line(p,34,152,w-68)
	K.pair(p,"Репутация","%d / 100"%a[2],34,188,w-68,K.TEAL,23)
	K.bar(p,34,248,w-68,float(a[2])/100.,K.TEAL)
	for i in 5:
		K.pair(p,["Выполнено","Сорвано","Успешность","Повторные клиенты","Тариф"][i],[str(a[3]),str(a[4]),"%d%%"%roundi(100.*a[3]/(a[3]+a[4])) if a[3]+a[4]>0 else "—",str(a[8]),"%d%%"%a[5]][i],34,299+54*i,w-68)
	K.line(p,34,585,w-68)
	K.pair(p,"Заработок",K.usd(a[7]),34,619,w-68,K.WHITE,22)
	K.prose(p,"Рейтинг указан исполнителем. Репутация не гарантирует выполнение заказа.",34,697,w-68,86,19)
	K.btn(p,"Все исполнители" if full else "Профиль и история",34,798,w-68,64,u.go.bind("crew" if full else "report"),"line","prev" if full else "arrow")

static func _report(u,p:Control,worker:Dictionary)->void:
	var w:float=u.lw
	var rows:=Directory.history_rows(u.c,worker)
	var own:=Room.history(u.c,"you",str(worker.worker_id))
	K.txt(p,"Наше сотрудничество",36,34,w-72,60,28,K.WHITE,true)
	var note:="Совместных договоров не сохранено." if own.is_empty() else "Совместных договоров: %d."%own.size()
	if worker.worker_id=="you":note="Это твой профиль."
	if not worker.order.is_empty():note+=" Сейчас в работе: %s → %s ELO."%[K.fmt(worker.order.get("start",0)),K.fmt(worker.order.get("target",0))]
	K.prose(p,note+" Личные записи видны только тебе.",36,117,w-72,88,20)
	K.line(p,36,227,w-72)
	K.txt(p,"История заказов",36,254,w-394,52,27,K.WHITE,true)
	K.btn(p,"Вся история",w-346,253,304,58,_history.bind(u,worker.alias,""),"line","history",19)
	K.txt(p,"Последние записи   ·   Имена заказчиков скрыты",36,323,w-72,42,19,K.MUTED)
	if rows.is_empty():K.txt(p,"Сохранённых записей пока нет",36,493,w-72,75,24,K.MUTED,false,K.MID)
	for i in mini(4,rows.size()):
		var item:Dictionary=rows[i]
		var b:=K.hit(p,29,400+i*115,w-58,103,"Разбор заказа",_history.bind(u,worker.alias,item.key),K.WELL)
		K.txt(b,"День %d"%item.closed if int(item.get("closed",0)) else "Дата неизвестна",23,18,254,36,20,K.INK,true)
		var total:="%s → %s ELO"%[K.fmt(item.start),K.fmt(item.target)] if item.has("start") and item.has("target") else "Итоговая запись"
		K.txt(b,total,23,56,299,32,18,K.MUTED)
		K.chip(b,str(Channels.STATUS.get(str(item.status),"Не выполнен")),w*.392,33,197,K.TEAL if item.status=="COMPLETED" else K.GOLD)
		K.txt(b,K.usd(item.paid),w-388,16,232,69,24,K.WHITE,true,K.END)
		K.ico(b,"next",w-117,40,22,K.DIM)
	_profile_sidebar(u,_presentation(worker),true)

static func _history(u,alias:String,token:String)->void:
	u.ui.host.set_meta("darknet_executor_route",{"alias":alias,"page":0,"filter":0,"order":token})
	u.more("directory")
