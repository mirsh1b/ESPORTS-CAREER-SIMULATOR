extends RefCounted
const K=preload("res://scripts/darknet/ui.gd")
const D=preload("res://scripts/darknet_preview.gd")
const Trade=preload("res://scripts/darknet_trade.gd")
const Market=preload("res://scripts/faceit_account_market.gd")

static func draw(u)->void:
	if u.route=="tag":
		_sell(u)
		return
	var st:Dictionary=u.state
	var w:float=u.lw
	var p:=K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	u.offers=D.offers(u.c)
	var list:Array=u.offers.filter(func(a):return a.elo>=st.min and a.elo<=st.max and a.price<=st.price and (str(st.q).is_empty() or (str(a.name)+" "+a.seller+" "+a.lot).to_lower().contains(str(st.q).to_lower())))
	match int(st.sort):
		1: list.reverse()
		2: list.sort_custom(func(a,b):return a.elo>b.elo)
		3: list.sort_custom(func(a,b):return a.listed>b.listed)
	var query:=K.field(p,st.q,"Ник, номер лота или продавец",22,23,w-505,57,func(s):st.q=s.strip_edges();u.change("page",0),"search")
	query.name="DarknetSearch"
	query.tooltip_text="Введи ник, номер лота или продавца и нажми Enter."
	query.text_changed.connect(func(s):
		if s.is_empty() and not str(st.q).is_empty(): st.q=""; u.change("page",0))
	K.option(p,["Дорогие первыми","Дешёвые первыми","По ELO","Сначала новые"],st.sort,w-468,23,255,57,func(i):st.q=query.text.strip_edges();st.sort=i;u.change("page",0))
	var filtered:bool=st.min!=1000 or st.max!=10000 or st.price!=10000000
	K.btn(p,"Фильтры",w-198,23,176,57,func():_filter(u,query.text),"soft" if filtered else "line","filter")
	var names:=["Аккаунт","ELO","Матчи","K/D","Победы","Цена"]
	var centers:=[0.0,.343,.468,.57,.694,.868]
	for j in 6:
		K.txt(p,names[j],32. if j==0 else w*float(centers[j])-83,102,166,43,17,K.MUTED,true,K.START if j==0 else K.MID)
	K.line(p,0,151,w)
	var pg:=clampi(int(st.page),0,maxi(0,ceili(float(list.size())/8.)-1))
	st.page=pg
	var visible:=list.slice(pg*8,pg*8+8)
	var chosen:Dictionary={}
	if not visible.is_empty(): chosen=visible[0]
	for row in visible:
		if row.lot==st.selected: chosen=row
	if chosen.is_empty():
		K.ico(p,"search",(w-64)*.5,335,64,K.DIM)
		K.txt(p,"Подходящих лотов нет",12,423,w-24,50,31,K.WHITE,true,K.MID)
		K.txt(p,"Измени условия поиска или вернись позже.",12,481,w-24,40,20,K.MUTED,false,K.MID)
		K.btn(p,"Сбросить фильтры",(w-280)*.5,550,280,60,_reset.bind(u),"hot","reset")
		var help:=K.block(u.body,u.right,0,u.rw,900,K.CARD,K.LINE,17)
		K.txt(help,"Другие возможности",32,34,u.rw-64,55,30,K.WHITE,true)
		K.prose(help,"Новые предложения могут появляться каждую игровую неделю.",32,116,u.rw-64,90)
		for j in 3:
			var id:String=["jobs","ledger","rules"][j]
			K.btn(help,u.TITLES[id][0],32,235+j*87,u.rw-64,65,u.go.bind(id),"line",id)
	else:
		st.selected=chosen.lot
		for i in visible.size():
			var a:Dictionary=visible[i]
			var sel:bool=a.lot==chosen.lot
			var y:=156+i*83
			if i and not sel and visible[i-1].lot!=chosen.lot: K.line(p,25,y-.5,w-50,K.HAIR)
			var b:=K.hit(p,9,y+2,w-18,79,str(a.seller)+"   /   "+str(a.lot),u.change.bind("selected",a.lot),K.PINK if sel else K.CLEAR,K.PINKEDGE if sel else K.CLEAR,Color("#332533") if sel else K.RISE)
			b.name="DarknetLot_"+str(a.lot)
			if sel: K.block(b,0,17,4,45,K.HOT,K.CLEAR,2)
			K.badge(b,a.elo,19,14,51)
			K.txt(b,a.name,85,7,w*.26-87,34,22,K.WHITE,true)
			var sub:String="Сегодня" if a.listed==u.day else ("%d дн. назад"%(u.day-int(a.listed)))
			if a.own:sub="Твой аккаунт"
			elif not a.available: sub="Владелец занят"
			K.txt(b,sub,85,41,w*.26-90,28,17,K.GOLD if not a.available else K.MUTED)
			var stats:=D.metrics(a.history)
			var vals:=[K.fmt(a.elo),K.fmt(a.matches),stats.kd,stats.wr,K.usd(a.price)]
			for j in 5:
				var col:=K.WHITE if j in [0,4] else K.INK
				if sel and j==4: col=K.HOT2
				K.txt(b,vals[j],w*float(centers[j+1])-81,0,144,79,23 if j==4 else 21,col,j in [0,4],K.MID)
			K.ico(b,"next",w-63,29,21,K.HOT if sel else K.DIM)
		_inspect(u,chosen)
	K.line(p,1,824,w-2)
	K.pager(p,29,841,w-58,pg,8,list.size(),func(i):u.change("page",i))

static func _inspect(u,a:Dictionary)->void:
	var w:float=u.rw
	var p:=K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	var art:=K.block(p,1,1,w-2,177,Color("#302031"),K.CLEAR,16)
	art.clip_contents=true
	art.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	K.art(art,"wave",w*.28,-17,w*.79,234,K.HOT)
	K.block(p,1,177,w-2,3,Color("#302031"),K.CLEAR,0)
	K.txt(p,"ЛОТ  /  "+str(a.lot).left(8).to_upper(),31,21,w-200,30,16,K.HOT2,true)
	K.txt(p,a.name,30,53,w-180,58,39,K.WHITE,true)
	K.txt(p,"%s ELO   ·   Уровень %d"%[K.fmt(a.elo),K.Badge.level(a.elo)],32,116,w-175,38,21,K.INK,true)
	K.badge(p,a.elo,w-152,30,118)
	var stats:=D.metrics(a.history)
	var inner:=w-64
	K.txt(p,"Последние %d матчей"%a.history.size(),32,201,inner-154,45,23,K.WHITE,true)
	K.chip(p,"В продаже" if a.available else "Занят",w-162,206,130,K.TEAL if a.available else K.GOLD)
	for i in 3:
		var col:=inner/3.
		var x:=32+col*i
		var m:=K.block(p,x,264,col-9,88,K.WELL,K.CLEAR,10)
		K.txt(m,["K/D","ADR","Победы"][i],6,9,col-21,26,17,K.MUTED,false,K.MID)
		K.txt(m,[stats.kd,stats.adr,stats.wr][i],6,36,col-21,42,26,K.WHITE,true,K.MID)
	var matches:Array=a.history.slice(maxi(0,a.history.size()-5))
	if matches.is_empty():K.txt(p,"Истории матчей пока нет",24,419,w-48,50,21,K.MUTED,false,K.MID)
	for i in matches.size():
		var r:Dictionary=matches[-1-i]
		var y:=364+i*48
		var won:bool=r.get("won",false)
		var clr:=(K.TEAL if won else K.HOT2) if r.has("won") else K.MUTED
		K.block(p,33,y+17,9,9,clr,K.CLEAR,5)
		K.txt(p,str(r.get("map","—")).capitalize(),57,y,163,43,19,K.INK,true)
		K.txt(p,str(r.get("score","—")).replace(":"," : "),w*.34,y,107,43,20,K.WHITE,true,K.MID)
		K.txt(p,"%d / %d"%[int(r.kills),int(r.deaths)] if r.has("kills") and r.has("deaths") else "—",w*.55,y,94,43,18,K.MUTED,false,K.MID).tooltip_text="Убийства / смерти"
		K.txt(p,("Победа" if won else "Поражение") if r.has("won") else "—",w-179,y,145,43,18,clr,false,K.END)
	K.line(p,32,614,inner)
	var unknown:=maxi(0,int(a.matches)-int(a.wins)-int(a.losses))
	var results:="%d В / %d П"%[a.wins,a.losses]+(" / %d н/д"%unknown if unknown else "")
	K.pair(p,"Матчи: "+str(a.matches),results,32,631,inner,K.INK,18)
	K.pair(p,"Возраст аккаунта","%d дн."%maxi(0,u.day-int(a.created)),32,669,inner,K.INK,18)
	K.pair(p,"Продавец",a.seller,32,707,inner,K.INK,18)
	var uid:=Trade.resolve_lot(u.c,str(a.lot))
	var ok:bool=Trade.can_purchase(u.c,"you",uid,u.day,int(a.price)) and not u.ui._host_busy()
	var label:="Купить за "+K.usd(a.price)
	var hint:="Цена окончательная. Комиссию платит продавец."
	var action:Callable=u.ui._confirm_buy.bind(str(a.lot),int(a.price),str(a.name)) if ok else Callable()
	if a.own:
		label="Изменить объявление"
		action=_manage.bind(u,uid)
		hint="Это твоё объявление. Ты можешь изменить цену или снять лот."
	elif not ok:
		label="Владелец занят" if not a.available else ("Недостаточно средств" if a.price>u.wallet else "Покупка недоступна")
		hint="Проверь баланс, свободный слот и занятость аккаунтов."
	var b:=K.btn(p,label,32,767,inner,64,action,"hot","edit" if a.own else "basket",23)
	b.name="DarknetBuy"
	K.txt(p,hint,24,841,w-48,36,17,K.MUTED,false,K.MID)

static func _manage(u,uid:String)->void:
	u.go("tag")
	for a in D.own_accounts(u.c):
		if Trade.slot_uid(u.c,"you",str(a.id))==uid:u.ui.form_account=str(a.id)

static func _reset(u)->void:
	u.state.merge({"q":"","min":1000,"max":10000,"price":10000000,"sort":0,"page":0},true)
	u.refresh()

static func _filter(u,q:String)->void:
	var dialog:Control=u.modal("Фильтры рынка",760,417)
	var st:Dictionary=u.state
	var entries:=[]
	for i in 3:
		var x:=38+i*232
		K.txt(dialog,["ELO от","ELO до","Цена до, $"][i],x,105,215,34,19,K.MUTED)
		var edit:=K.field(dialog,str([st.min,st.max,st.price][i]),"",x,150,214,58,Callable())
		edit.max_length=8
		entries.append(edit)
	K.prose(dialog,"Продажа доступна от 1 000 ELO. Верхняя граница не может быть ниже начальной.",38,232,676,82)
	K.btn(dialog,"Сбросить",38,324,198,59,_reset.bind(u))
	K.btn(dialog,"Применить",250,324,472,59,func():
		st.q=q.strip_edges()
		st.min=clampi(int(entries[0].text),1000,10000)
		st.max=clampi(int(entries[1].text),st.min,10000)
		st.price=clampi(int(entries[2].text),1,10000000)
		u.change("page",0),"hot").name="DarknetApplyFilters"

static func _sell(u)->void:
	var st:Dictionary=u.state
	if u.own.is_empty():
		K.message(u.body,"Нет аккаунтов для продажи","Для размещения объявления нужен аккаунт FACEIT.","К рынку",u.go.bind("market"))
		return
	var a:Dictionary=u.own[st.own]
	var quote:=int(a.quote)
	var uid:=Trade.slot_uid(u.c,"you",str(a.id))
	var existing:Dictionary=Trade.state(u.c).listings.get(uid,{})
	var draft:Dictionary=D.drafts(u.c).get("sale",{}).get(str(a.id),{})
	var account:=Trade.find(u.c,"you",uid)
	# Mirror the broker's existing cap, including unvalidated boost ELO.
	var pricing_elo:=Market.market_elo(account.get("data",a))
	var cap:=Market.max_listing_price(pricing_elo)
	var amount:=clampi(int(existing.get("price",draft.get("amount",quote))),1,cap)
	var valid_account:=not account.is_empty() and Trade.can_transfer(u.c,"you",account)
	var social:Variant=account.get("data",{}).get("faceit_social",{})
	var friends:Dictionary={}
	if social is Dictionary:
		for key in ["friends","team_friends"]:
			if not social.get(key) is Array:continue
			for peer in social[key]:
				if peer is String and not peer.is_empty() and peer!="you":friends[peer]=true
	var w:float=u.lw
	var p:=K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	K.txt(p,"Какой аккаунт выставить?",38,29,w-76,58,30,K.WHITE,true)
	var first:=floori(st.own/3.0)*3
	if u.own.size()>3:
		K.small(p,"prev","Назад",w-162,29,53,_change_sale.bind(u,first-3) if first>0 else Callable())
		K.small(p,"next","Далее",w-98,29,53,_change_sale.bind(u,first+3) if first+3<u.own.size() else Callable())
	for i in mini(3,u.own.size()-first):
		var entry:Dictionary=u.own[first+i]
		var sel:bool=st.own==first+i
		var b:=K.hit(p,34,113+i*109,w-68,94,entry.name,_change_sale.bind(u,first+i),K.PINK if sel else K.WELL,K.PINKEDGE if sel else K.LINE)
		K.badge(b,entry.elo,25,18,58)
		K.txt(b,entry.name,106,13,310,36,24,K.WHITE,true)
		K.txt(b,K.fmt(entry.elo)+" ELO",106,49,290,32,19,K.MUTED)
		K.stat(b,"Матчи",str(entry.matches),w*.42,9,164,K.WHITE,22)
		K.stat(b,"Оценка рынка",K.usd(int(entry.quote)),w*.63,9,182,K.TEAL,22)
		K.ico(b,"ok" if sel else "next",w-138,33,28,K.HOT if sel else K.DIM)
	K.line(p,36,463,w-72)
	K.txt(p,"Что останется у тебя",38,486,w-76,55,28,K.WHITE,true)
	K.ico(p,"ok",39,576,26,K.TEAL)
	K.prose(p,"Карьера, деньги, навыки персонажа, контакты и переписки в LINK.",83,575,w-140,69,21,K.INK)
	K.ico(p,"rules",39,659,26,K.GOLD)
	K.prose(p,"После продажи потеряешь доступ к друзьям FACEIT (%d), запросам и переписке этого аккаунта. Сохрани важные контакты в LINK."%friends.size(),83,658,w-140,114,21,K.INK)
	K.btn(p,"Контакты LINK",38,790,284,60,Callable(u.ui.host,"_set_social_tab").bind("LINK_DM"),"line","open")
	if u.own.size()==1:K.prose(p,"После продажи последнего аккаунта новая регистрация стоит $100.",362,790,w-412,76,18,K.GOLD)
	w=u.rw
	p=K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	K.txt(p,"Цена объявления",34,31,w-68,52,30,K.WHITE,true)
	K.txt(p,"Максимум  "+K.usd(cap),35,99,w-70,36,19,K.MUTED).name="DarknetSaleCap"
	var field:=K.field(p,str(amount),"$",34,151,w-68,82,Callable(),"coin",30)
	field.name="DarknetSalePrice"
	field.max_length=8
	K.btn(p,"По оценке · "+K.usd(quote),34,254,(w-79)*.56,55,_set_price.bind(field,quote),"line","",18)
	var maximum:=K.btn(p,"Максимум",45+(w-79)*.56,254,(w-79)*.44,55,_set_price.bind(field,cap),"line","",18)
	maximum.name="DarknetSaleMax"
	if not account.is_empty() and pricing_elo<int(a.elo):
		maximum.tooltip_text="Цена считается по %s ELO. Прирост от заказа учитывается после %d матчей." % [K.fmt(pricing_elo),Market.BOOST_VALIDATION_MATCHES]
		maximum.accessibility_description=maximum.tooltip_text
	var summary:=K.block(p,34,346,w-68,183,K.WELL,K.CLEAR,14)
	K.txt(summary,"Комиссия 5%",24,19,w-200,40,19,K.MUTED)
	var fee:=K.txt(summary,"",w-261,19,169,40,21,K.INK,true,K.END)
	K.line(summary,24,80,w-116)
	K.txt(summary,"К получению",24,101,w-215,59,24,K.WHITE,true)
	var net:=K.txt(summary,"",w-315,97,223,66,34,K.TEAL,true,K.END)
	var lock:=""
	if not Market.sale_elo_allowed(int(a.elo)) or quote<=0:lock="Продажа доступна от 1 000 ELO."
	elif bool(a.get("locked",false)) or not u.active.is_empty():lock="Сначала заверши действующий договор."
	elif not valid_account:lock="Для карьеры нужна хотя бы одна привязка FACEIT к LINK. Этот аккаунт нельзя передать."
	K.prose(p,"До покупки аккаунт остаётся у тебя. Объявление действует 28 игровых дней." if lock.is_empty() else lock,34,558,w-68,101,20,K.MUTED if lock.is_empty() else K.GOLD)
	var check:=CheckBox.new()
	K.rect(p,check,33,661,w-66,68)
	check.mouse_filter=Control.MOUSE_FILTER_STOP
	check.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	check.tooltip_text="Понимаю, что потеряю доступ к друзьям FACEIT"
	check.accessibility_name=check.tooltip_text
	check.disabled=not lock.is_empty()
	K.prose(p,check.tooltip_text,83,661,w-125,68,19,K.INK).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var action:=K.btn(p,"Выставить на продажу" if existing.is_empty() else "Изменить цену",34,753,w-68,66,func():u.ui._trade("publish",uid,int(field.text),check.button_pressed),"hot","tag",21)
	action.name="DarknetSaveSale"
	var refresh:=func():
		var amt:=int(field.text)
		var valid:bool=field.text.is_valid_int() and amt>=1 and amt<=cap
		fee.text=K.usd(Trade.fee(amt)) if valid else "—"
		net.text=K.usd(amt-Trade.fee(amt)) if valid else "—"
		action.disabled=not valid or not lock.is_empty() or not check.button_pressed or u.ui._host_busy()
		K.enable_hot(action,not action.disabled)
	field.text_changed.connect(func(_v):refresh.call())
	check.toggled.connect(func(_v):refresh.call())
	u.valid_form=refresh
	refresh.call()
	if not existing.is_empty():K.btn(p,"Снять объявление",34,832,w-68,49,u.ui._trade.bind("cancel",uid,0),"plain")

static func _change_sale(u,i:int)->void:
	u.ui.form_account=str(u.own[i].id)
	u.refresh()

static func _set_price(field:LineEdit,amount:int)->void:
	field.text=str(amount)
	field.text_changed.emit(field.text)
