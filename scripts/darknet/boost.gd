extends RefCounted
const K=preload("res://scripts/darknet/ui.gd")
const D=preload("res://scripts/darknet_preview.gd")
const Service=preload("res://scripts/darknet_service.gd")
const Trade=preload("res://scripts/darknet_trade.gd")
const T=preload("res://scripts/darknet_service_terms.gd")
const P=preload("res://scripts/darknet_worker_policy.gd")
const GROUP:=[80,100,130]
const PRESETS:=[50,100,200,500,1000]

static func draw(u)->void:
	match str(u.route):
		"order": _order(u)
		"rates": _rates(u)
		"bids": _bids(u)

static func _slab(p:Control,x:float,y:float,w:float,h:float,ink:Color=K.HOT)->Control:
	var b:=K.block(p,x,y,w,h,K.CARD.lerp(ink,.095),Color(ink,.24),16)
	b.clip_contents=true
	b.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
	K.art(b,"wave",w*.44,0,w*.68,h*1.16,ink)
	return b

static func _start(u)->int:
	return int(u.own[u.state.own].elo) if not u.own.is_empty() else 0

static func _price(u,gap:int)->int:
	var s:=_start(u)
	return P.quote(T.quote(s,s+gap),GROUP[u.state.budget]) if T.valid_new_order(s,s+gap) else 0

static func _order(u)->void:
	var st:Dictionary=u.state
	if not u.active.is_empty():
		K.message(u.body,"У тебя есть действующий договор","Сначала заверши работу на аккаунте заказчика.","К договору",u.go.bind("jobs"))
		return
	if u.own.is_empty():
		K.message(u.body,"Нет аккаунтов для заказа","Зарегистрируй или купи аккаунт FACEIT.","К рынку",u.go.bind("market"))
		return
	var start:=_start(u)
	var gap:=clampi(int(st.gap),50,mini(1000,5000-start))
	var target:=start+gap
	var base:=T.quote(start,target)
	var amount:=_price(u,gap)
	var left:int=u.wallet-amount
	var w:float=u.lw
	var p:=K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	K.txt(p,"Аккаунт FACEIT",36,24,355,61,28,K.WHITE,true)
	var choices:Array=u.own.map(func(a):return "%s    ·    %s ELO"%[a.name,K.fmt(a.elo)])
	K.option(p,choices,st.own,w-395,25,358,59,func(i):st.gap=100;u.ui.form_account=str(u.own[i].id);u.refresh(),20)
	K.line(p,36,112,w-72)
	if not T.valid_new_order(start,start+50):
		K.prose(p,"Для заказа выбери аккаунт, которому доступен прирост от 50 ELO. Максимальная цель: 5 000 ELO.",36,201,w-72,100,24)
		return
	st.gap=gap
	K.txt(p,"Текущий рейтинг",46,136,340,36,19,K.MUTED)
	K.badge(p,start,44,182,76)
	K.txt(p,K.fmt(start),140,179,231,76,45,K.WHITE,true)
	K.ico(p,"arrow",w*.465,195,43,K.DIM)
	var x:=w-463.
	K.txt(p,"Цель в ELO",x,136,235,36,19,K.MUTED)
	K.chip(p,"+%d"%gap,w-161,135,118,K.TEAL,18,34)
	K.badge(p,target,x,183,76)
	K.small(p,"minus","Уменьшить цель на 50",x+98,192,57,u.change.bind("gap",gap-50) if gap>50 else Callable())
	var t:=K.field(p,str(target),"ELO",x+165,182,180,76,func(s):u.change("gap",clampi(int(s)-start,50,mini(1000,5000-start))),"",32)
	t.name="DarknetOrderTarget"
	t.clear_button_enabled=false
	t.add_theme_constant_override("minimum_character_width",3)
	t.size.x=180.
	t.alignment=HORIZONTAL_ALIGNMENT_CENTER
	t.max_length=4
	t.focus_exited.connect(func():
		if p.is_inside_tree() and not p.is_queued_for_deletion() and t.text!=str(target) and t.text.is_valid_int():u.change("gap",clampi(int(t.text)-start,50,mini(1000,5000-start))))
	K.small(p,"plus","Увеличить цель на 50",x+358,192,57,u.change.bind("gap",gap+50) if gap<mini(1000,5000-start) else Callable())
	var width:=(w-120.)/5.
	for i in 5:
		var g:int=PRESETS[i]
		var sel:=gap==g
		var b:=K.hit(p,36+(width+12)*i,295,width,92,"Выбрать прирост +%d ELO"%g,u.change.bind("gap",g) if target-gap+g<=5000 else Callable(),K.PINK if sel else K.WELL,K.PINKEDGE if sel else K.LINE)
		b.name="DarknetTargetPreset_"+str(g)
		K.txt(b,"+%s ELO"%K.fmt(g),5,11,width-10,37,21,K.HOT2 if sel else K.WHITE,true,K.MID)
		K.txt(b,K.usd(_price(u,g)) if T.valid_new_order(start,start+g) else "Недоступно",5,49,width-10,31,18,K.MUTED,false,K.MID)
	K.txt(p,"Бюджет",36,416,w-76,48,27,K.WHITE,true)
	K.txt(p,"Максимальная сумма в резерве",w-546,420,507,40,18,K.MUTED,false,K.END)
	width=(w-100)/3.
	for i in 3:
		var sel:bool=st.budget==i
		var b:=K.hit(p,36+(width+14)*i,481,width,129,"Лимит %d%%"%GROUP[i],u.change.bind("budget",i),K.PINK if sel else K.WELL,K.PINKEDGE if sel else K.LINE)
		K.txt(b,["Эконом","Стандарт","Расширенный"][i],21,16,width-67,42,22,K.HOT2 if sel else K.WHITE,true)
		K.ico(b,"ok" if sel else "coin",width-50,25,24,K.HOT if sel else K.DIM)
		K.txt(b,"До %d%%"%GROUP[i],21,71,width*.46,35,18,K.MUTED)
		K.txt(b,K.usd(P.quote(base,GROUP[i])),width*.44,67,width*.56-22,43,23,K.WHITE,true,K.END)
	K.txt(p,"Выбор исполнителя",36,646,w-72,47,27,K.WHITE,true)
	width=(w-86.)/2.
	for i in 2:
		var sel:bool=st.manual==(i==0)
		var b:=K.hit(p,36+i*(width+14),714,width,146,"Сменить режим подбора",u.change.bind("manual",i==0),K.PINK if sel else K.WELL,K.PINKEDGE if sel else K.LINE)
		K.ico(b,"person" if not i else "filter",24,23,27,K.HOT2 if sel else K.MUTED)
		K.txt(b,"Вручную" if not i else "Автоматически",65,14,width-87,45,22,K.WHITE,true)
		K.prose(b,"Сравнишь цены, сроки и репутацию. Сам выберешь из откликов." if not i else "Система подберёт исполнителя по цене и репутации.",24,72,width-48,70,18,K.MUTED)
	w=u.rw
	p=K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	var hero:=_slab(p,25,25,w-50,171)
	K.txt(hero,"Резерв заказа",26,20,w-101,41,21,K.INK,true)
	K.txt(hero,K.usd(amount),24,61,w-105,77,52,K.WHITE,true)
	K.txt(p,"Расчёт по тарифу",34,214,w-68,49,26,K.WHITE,true)
	var y:=274
	var low:=start
	for i in T.ECONOMY_BOUNDS.size():
		var top:=mini(target,T.ECONOMY_BOUNDS[i])
		if top>low:
			var rate:=int(T.CURRENT_RATES[i])
			var part:=(top-low)*rate
			K.pair(p,"%d ELO × %s"%( [top-low,_cents(rate)] ),_cents(part),34,y,w-68,K.INK,19)
			low=top
			y+=39
		if low>=target: break
	K.line(p,34,425,w-68)
	K.pair(p,"Базовая цена",K.usd(base),34,441,w-68,K.WHITE,20)
	K.pair(p,"Лимит бюджета",str(GROUP[st.budget])+"%",34,482,w-68,K.HOT2,20)
	K.txt(p,"Останется доступно",34,524,w-170,36,20,K.MUTED)
	var balance:=K.txt(p,K.usd(left),w-220,524,186,36,20,K.TEAL,true,K.END)
	K.line(p,34,578,w-68)
	K.ico(p,"clock",33,608,24,K.MUTED)
	K.txt(p,"Поиск: до %d дн.   ·   Работа: %d дн."%[P.search_days(gap),P.standard_days(gap)],71,596,w-101,46,19,K.INK,true)
	var info:=K.prose(p,"",34,651,w-68,110,19,K.MUTED)
	var account:Dictionary=u.own[st.own]
	var uid:=Trade.slot_uid(u.c,"you",str(account.id))
	var post:=K.btn(p,"Разместить заказ · "+K.usd(amount),33,770,w-66,65,func():
		if int(t.text)!=target:return
		var now:=Trade.find(u.c,"you",uid)
		if int(now.get("data",{}).get("elo",-1))!=start:
			u.ui.notice="Рейтинг изменился. Проверь обновлённый резерв."
			u.refresh()
			return
		u.ui._customer_action("post",uid,target,GROUP[st.budget],st.manual),"hot","arrow",22)
	post.name="DarknetPlaceOrder"
	var why:="Срок работы начинается с назначения. Остаток резерва вернётся, если исполнитель предложит цену ниже лимита."
	var refresh:=func():
		var remaining:int=u.wallet-amount
		balance.text=K.usd(remaining)
		balance.add_theme_color_override("font_color",K.TEAL if remaining>=0 else K.HOT)
		var fresh:=Trade.find(u.c,"you",uid)
		var err:=""
		if not t.text.is_valid_int() or int(t.text)!=target:err="Укажи цель от +50 до +1 000 ELO и нажми Enter, чтобы обновить расчёт."
		elif remaining<0:err="Недостаточно средств. Уменьши цель или лимит бюджета."
		elif Trade.state(u.c).listings.has(uid):err="Сначала сними объявление о продаже этого аккаунта."
		elif fresh.is_empty() or not Trade.can_transfer(u.c,"you",fresh):err="Для карьеры нужна привязка FACEIT к LINK. Выбери другой аккаунт."
		elif bool(fresh.get("locked",false)) or amount<=0 or u.ui._host_busy() or not Trade.eligible(u.c,"you",u.day) or Trade.busy(u.c,"you"):err="Сейчас этот аккаунт недоступен. Проверь занятость и ограничения."
		post.disabled=not err.is_empty()
		K.enable_hot(post,not post.disabled)
		info.text=why if err.is_empty() else err
		info.add_theme_color_override("font_color",K.MUTED if err.is_empty() else K.GOLD)
	t.text_changed.connect(func(_value):refresh.call())
	u.valid_form=refresh
	refresh.call()
	K.btn(p,"Состояние рынка",34,841,w-68,44,u.go.bind("pulse"),"plain","chart",17)

static func _cents(cents:int)->String:
	return K.usd(cents/100)+(",%02d"%(cents%100) if cents%100 else "")

static func _rates(u)->void:
	var w:float=u.lw
	var p:=K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	K.txt(p,"Стоимость прироста",33,28,w-67,52,29,K.WHITE,true)
	K.txt(p,"По стандартному тарифу, без надбавки к бюджету",34,88,w-68,34,19,K.MUTED)
	K.line(p,30,146,w-60)
	for i in 6:
		K.txt(p,["Старт","1 ELO","+50","+100","+200","+500"][i],22+i*(w-44)/6.,154,(w-44)/6.,58,19,K.MUTED,true,K.MID)
	var s:=_start(u)
	var possible:=T.valid_new_order(s,s+int(u.state.gap))
	for i in T.ECONOMY_BOUNDS.size():
		var a:=400 if i==0 else int(T.ECONOMY_BOUNDS[i-1])
		var b:int=T.ECONOMY_BOUNDS[i]
		var sel:=s>=a and s<b
		var row:=K.block(p,17,217+62*i,w-34,60,K.PINK if sel else (K.WELL if i%2==0 else K.CLEAR),K.CLEAR,8)
		for j in 6:
			var vx:=K.fmt(a) if j==0 else _cents(T.CURRENT_RATES[i]) if j==1 else K.usd(T.quote(a,a+int(PRESETS[j-2])))
			K.txt(row,vx,5+j*(w-44)/6.,0,(w-44)/6.,60,20,K.HOT2 if sel else K.WHITE if j<2 else K.INK,j<2,K.MID)
	K.txt(p,"Подсвечен диапазон твоего аккаунта. Стоимость в таблице указана от начала диапазона.",30,842,w-60,40,17,K.MUTED)
	w=u.rw
	p=K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	var hero:=_slab(p,24,24,w-48,167)
	K.txt(hero,"Пример заказа" if possible else "Доступные цели",24,26,w-113,39,20,K.INK,true)
	K.txt(hero,"%d → %d ELO"%[s,s+int(u.state.gap)] if possible else "До 5 000 ELO",24,68,w-113,70,34,K.WHITE,true)
	K.pair(p,"Базовая цена",K.usd(T.quote(s,s+int(u.state.gap))) if possible else "—",34,226,w-68,K.WHITE,22)
	K.pair(p,"Твой резерв",K.usd(_price(u,u.state.gap)) if possible else "—",34,278,w-68,K.HOT2,22)
	K.line(p,34,350,w-68)
	for i in 3:
		var y:=380+i*130
		var a:Array=[["От +50 до +1 000 ELO","Цель не может превышать 5 000 ELO. Цена растёт вместе с рейтингом."],["Расчёт по ступеням","Каждый участок считается по своей ставке. Общая сумма округляется вверх до целого доллара."],["Комиссия 20%","Платит исполнитель с заработанной суммы, минимум $1. Старые договоры сохраняют свои условия."]][i]
		K.txt(p,a[0],34,y,w-68,40,22,K.WHITE,true)
		K.prose(p,a[1],34,y+44,w-68,88,18)
	K.btn(p,"Вернуться к заказу",34,797,w-68,65,u.go.bind("order"),"hot","arrow")

static func _bids(u)->void:
	var st:Dictionary=u.state
	var row:Dictionary=u.customer
	var manual:=bool(row.get("manual_choice",false))
	var budget:=int(row.escrow)
	var s:=int(row.start)
	var goal:=int(row.target)
	var w:float=u.lw
	var p:=K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	K.txt(p,"Отклики исполнителей" if manual else "Автоподбор",34,28,w-68,51,30,K.WHITE,true)
	K.txt(p,"Рейтинг указан самими исполнителями. Сравни условия и завершённые договоры.",34,89,w-68,37,19,K.MUTED)
	var groups:Dictionary={}
	if manual:
		for bid in Service.customer_bids(u.c):
			var id:=str(bid.id)
			if not groups.has(id):groups[id]=[]
			groups[id].append(bid)
	var count:=0
	var pg:=clampi(st.bidpage,0,maxi(0,ceili(groups.size()/3.)-1))
	for id in groups.keys().slice(pg*3,pg*3+3):
		var variants:Array=groups[id]
		var bid:Dictionary=variants[0]
		var alias:=D.alias(id,u.c)
		var b:=K.block(p,32,144+count*223,w-64,205,K.WELL,K.LINE,13)
		K.art(b,"tile",21,24,59,59,[K.ICE,K.HOT,K.TEAL][count],[alias.hash()])
		K.txt(b,alias,104,18,306,39,24,K.WHITE,true)
		K.txt(b,"%d ELO   ·   Репутация %d / 100"%[bid.claimed,bid.rating],104,57,457,36,19,K.MUTED)
		K.txt(b,"%d выполнено   ·   %d сорвано"%[bid.get("verified_done",0),bid.get("verified_failed",0)],w-530,28,434,49,19,K.INK,false,K.END)
		var inner:=(w-108.)/variants.size()-12
		for j in variants.size():
			var offer:Dictionary=variants[j]
			var title:=("Встречная: " if offer.flexible else "Стандарт: ")+K.usd(offer.quote)+"   ·   %d дн."%maxi(0,int(offer.due)-u.day)
			var choose:=K.btn(b,title,22+j*(inner+12),118,inner,60,_accept.bind(u,id,offer),"soft" if offer.flexible else "line", "",19)
			choose.tooltip_text="Вернётся из резерва: %s. Матчей по графику: %d / %d."%[K.usd(maxi(0,budget-int(offer.quote))),offer.get("scheduled_maps",0),offer.get("estimated_maps",0)]
		count+=1
	K.pager(p,30,831,w-60,pg,3,groups.size(),func(idx):u.change("bidpage",idx))
	if count==0:
		K.ico(p,"clock",w*.5-36,317,72,K.HOT)
		K.txt(p,"Поиск исполнителя",24,411,w-48,52,32,K.WHITE,true,K.MID)
		K.txt(p,"Пока нет предложений, подходящих под условия." if manual else "Исполнитель будет назначен автоматически.",24,480,w-48,42,20,K.MUTED,false,K.MID)
	w=u.rw
	p=K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	var hero:=_slab(p,25,25,w-50,172)
	K.txt(hero,"Ожидает исполнителя",24,24,w-110,43,21,K.HOT2,true)
	K.txt(hero,"%s → %s ELO"%[K.fmt(s),K.fmt(goal)],24,74,w-106,57,35,K.WHITE,true)
	K.pair(p,"Резерв",K.usd(budget),33,235,w-66,K.WHITE,22)
	K.pair(p,"Поиск","до дня %d"%int(row.get("search_deadline",row.deadline)),33,296,w-66)
	K.pair(p,"Стандартный срок","%d дн."%P.work_term(row),33,354,w-66)
	K.line(p,33,422,w-66)
	K.prose(p,"Встречное предложение дешевле, но срок дольше. При назначении разница вернётся из резерва.",33,459,w-66,144,21,K.INK)
	K.btn(p,"Включить автоподбор" if manual else "Выбирать вручную",33,628,w-66,64,u.ui._customer_action.bind("auto" if manual else "manual"),"line","filter")
	K.btn(p,"Отменить заказ",33,721,w-66,60,u.ui._confirm_contract_close.bind(true),"warn")
	K.btn(p,"Все условия и прогнозы",33,808,w-66,54,u.more.bind("order"),"plain","next")

static func _accept(u,id:String,offer:Dictionary)->void:
	var name:=D.alias(id,u.c)
	var box:Control=u.modal("Принять предложение?",710,355)
	K.prose(box,"%s   ·   %s   ·   %d дн.\nПри назначении исполнителя аккаунт временно перейдёт ему, а остаток резерва вернётся."%[name,K.usd(offer.quote),maxi(0,int(offer.due)-u.day)],37,109,640,113,21,K.INK)
	K.btn(box,"Назад",36,252,174,64,u.close)
	K.btn(box,"Принять условия",230,252,444,64,u.ui._customer_action.bind("choose",id,int(bool(offer.flexible)),100,true,{"quote":int(offer.quote),"due":int(offer.due)}),"hot")
