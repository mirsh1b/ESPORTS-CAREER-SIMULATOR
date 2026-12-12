extends RefCounted
const K=preload("res://scripts/darknet/ui.gd")
const D=preload("res://scripts/darknet_preview.gd")
const Service=preload("res://scripts/darknet_service.gd")
const Trade=preload("res://scripts/darknet_trade.gd")
const T=preload("res://scripts/darknet_service_terms.gd")
const P=preload("res://scripts/darknet_worker_policy.gd")
const Room=preload("res://scripts/darknet_contract_room.gd")
const Sight=preload("res://scripts/chat_read_visibility.gd")
const STATUS:={"COMPLETED":"Выполнен","EXPIRED":"Срок истёк","BANNED":"Блокировка","CANCELLED":"Отменён","UNASSIGNED":"Не принят","INELIGIBLE":"Недоступен","SERVICE_REMOVED":"Услуга отключена"}

static func _add(items:Array,u,row:Dictionary,executor:String,kind:String)->void:
	var client:=str(row.get("client",""))
	var token:=Room.key(row,executor)
	var key:=token if not token.is_empty() else JSON.stringify([kind,row.get("id",""),client,executor,row.get("closed",0)]).sha256_text()
	var alias:="AnyELO" if client=="you" and executor.is_empty() else D.alias(executor,u.c) if client=="you" else D.private_alias(client)
	var status:="Повторный заказ" if kind=="priority" else "Ищем исполнителя" if executor.is_empty() else "В работе"
	if kind=="archive":status=STATUS.get(str(row.get("status","")),"Архив")
	var count:=Room.unread(row,executor,"you") if Room.participant(row,executor,"you") else 0
	items.append({"row":row,"executor":executor,"token":token,"key":key,"alias":alias,"kind":kind,"status":status,"unread":count})

static func draw(u)->void:
	var st:Dictionary=u.state
	var items:Array=[]
	if not u.customer.is_empty():_add(items,u,u.customer,str(u.customer.get("executor","")),"order")
	if not u.active.is_empty():_add(items,u,u.active,"you","jobs")
	for job in u.ui._job_rows(u.service):
		if Service.Business.priority_workers(job,u.day).has("you"):_add(items,u,job,"","priority")
	for item in Room.history(u.c,"you"):_add(items,u,item.row,item.executor,"archive")
	if items.is_empty():
		K.message(u.body,"Нет активных диалогов","После заключения договора здесь появятся переписка, запросы на продление и итоговые выплаты.","Уведомления и архив",u.more.bind("chat"))
		return
	var x:float=u.w*.366
	var p:=K.block(u.body,0,0,x-25,900,K.CARD,K.LINE,17)
	K.txt(p,"Каналы",27,24,x-85,59,28,K.WHITE,true)
	K.btn(p,"Весь архив",x-269,27,217,55,u.more.bind("chat"),"plain","history",18)
	var page:=clampi(st.chatpage,0,maxi(0,ceili(items.size()/5.)-1))
	var visible:=items.slice(page*5,page*5+5)
	var current:Dictionary=visible[0]
	for row in visible:
		if row.key==st.chat:current=row
	var selected_badge:Control
	for i in visible.size():
		var a:Dictionary=visible[i]
		var sel:bool=a.key==current.key
		var b:=K.hit(p,18,111+i*122,x-61,107,a.alias,u.change.bind("chat",a.key),K.PINK if sel else K.WELL,K.PINKEDGE if sel else K.LINE)
		K.art(b,"tile",20,23,58,58,[K.ICE,K.HOT,K.GOLD,K.TEAL][str(a.alias).hash()%4],[str(a.alias).hash()])
		K.txt(b,a.alias,100,16,x-246,39,20,K.WHITE,true)
		K.txt(b,a.status+"   ·   "+str(a.row.get("target",0))+" ELO",100,57,x-226,33,18,K.TEAL if a.kind!="archive" else K.MUTED)
		if a.unread:
			var badge:=K.chip(b,str(a.unread),x-145,35,55,K.HOT,18,35)
			if sel:selected_badge=badge
	K.prose(p,"Сообщения видны только участникам договора. В архиве отправка отключена.",32,721,x-89,86,18)
	K.pager(p,29,826,x-83,page,5,items.size(),func(i):st.chat="";u.change("chatpage",i))
	var w:float=u.w-x
	p=K.block(u.body,x,0,w,900,K.CARD,K.LINE,17)
	K.ico(p,"lock",31,41,23,K.MUTED)
	K.txt(p,current.alias,76,29,w-500,52,25,K.WHITE,true)
	var dest:="ledger" if current.kind=="archive" else "order" if current.kind=="order" else "jobs"
	K.btn(p,"К сделкам" if dest=="ledger" else "К предложениям" if current.kind=="priority" else "Открыть заказ",w-310,26,275,56,u.go.bind(dest),"line","open",19)
	K.line(p,0,113,w)
	var row:Dictionary=current.row
	var subtitle:="%d → %d ELO"%[int(row.start),int(row.target)]
	if current.kind=="priority":subtitle+="   ·   Приоритет до завтра"
	elif current.kind=="archive":subtitle+="   ·   Закрыт в день %d"%int(row.get("closed",0))
	elif row.get("extension_request",{}).get("status")=="PENDING":subtitle+="   ·   Запрос продления"
	else:subtitle+="   ·   До дня %d"%int(row.get("deadline",u.day))
	K.txt(p,subtitle,34,132,w-91,48,20,K.INK,true)
	if str(current.executor).is_empty():
		K.prose(p,"Новый заказ от постоянного клиента. Приоритет действует до завтра." if current.kind=="priority" else "Заказ размещён. Доступные предложения находятся в разделе буста.",35,240,w-70,148,22)
		return
	if current.unread and st.chat!=current.key:
		K.btn(p,"Открыть переписку · новых %d"%current.unread,34,340,w-68,66,u.change.bind("chat",current.key),"hot","chat")
		return
	_room(u,p,w,current,selected_badge)

static func _room(u,p:Control,w:float,a:Dictionary,badge:Control)->void:
	var row:Dictionary=a.row
	var executor:=str(a.executor)
	var token:=str(a.token)
	var lang:=str(u.ui.host.ui_language)
	var entries:=Room.messages(row,executor,"you",lang)
	var area:VBoxContainer=u.lane(p,28,205,w-56,488)
	var scroll:=area.get_parent() as ScrollContainer
	var observer=Sight.attach(u.ui.host,p,func(indices:Array)->Dictionary:
		if not Room.current_record(u.c,row,executor,"you"):return {}
		var changed:=Room.mark_read(row,executor,"you",indices,int(Sight.stamp(u.c)))
		var remaining:=Room.unread(row,executor,"you")
		u.refresh_attention()
		if is_instance_valid(badge):
			badge.visible=remaining>0
			badge.get_child(0).text=str(remaining)
		return {"changed":changed,"confirmed":Sight.confirmed(Room.messages(row,executor,"you",lang),indices,"index",func(entry):return bool(entry.read))})
	observer.navigation_scroll=scroll
	if entries.is_empty():u.ui._label(area,"Переписка пока пуста.",20,K.MUTED)
	var first:Control
	for entry in entries:
		var mine:=bool(entry.mine)
		var parent:=HBoxContainer.new()
		area.add_child(parent)
		var spacer:=Control.new()
		spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		parent.add_child(spacer)
		var wrap:=PanelContainer.new()
		wrap.add_theme_stylebox_override("panel",K.style(K.PINK if mine else K.RISE,K.CLEAR,12))
		wrap.custom_minimum_size.x=minf(w-100,maxf(312,K.Regular.get_string_size(str(entry.text),K.START,-1,20).x+70))
		if entry.has("quoted_text"):wrap.custom_minimum_size.x=maxf(wrap.custom_minimum_size.x,w*.65)
		parent.add_child(wrap)
		if not mine:parent.move_child(spacer,1)
		var margin:=MarginContainer.new()
		for edge in ["top","bottom","left","right"]:margin.add_theme_constant_override("margin_"+edge,16)
		wrap.add_child(margin)
		var content:=VBoxContainer.new()
		margin.add_child(content)
		var mark:="%s   ·   День %d   ·   %02d:%02d"%["Ты" if mine else a.alias,entry.day,int(entry.minute)/60,int(entry.minute)%60]
		u.ui._label(content,mark,16,K.HOT2 if mine else K.ICE)
		if entry.has("quoted_text"):u.ui._label(content,"↳ "+str(entry.quoted_text),17,K.MUTED)
		u.ui._label(content,str(entry.text),20,K.WHITE)
		if mine:u.ui._label(content,str(Sight.delivery(lang=="ru",entry.read,entry.get("read_minute"))),15,K.MUTED)
		elif not entry.read:
			observer.watch(wrap,int(entry.index),content)
			if first==null:first=wrap
	if first!=null:
		K.btn(p,"К первому непрочитанному",w-393,133,354,48,observer.jump_unread,"plain","chat",17)
		scroll.ensure_control_visible.call_deferred(first)
	else:scroll.set_deferred("scroll_vertical",100000)
	K.line(p,31,720,w-62)
	if a.kind=="archive" or token.is_empty() or entries.size()>=Room.LIMIT:
		K.txt(p,"Лимит канала достигнут" if entries.size()>=Room.LIMIT else "Архив: отправка недоступна",33,764,w-66,51,21,K.MUTED)
		return
	var drafts:Dictionary=u.ui.host.get_meta("darknet_room_drafts",{})
	var field:=K.field(p,str(drafts.get(token,"")),"Сообщение участнику договора",33,757,w-308,65,Callable())
	field.name="DarknetPrivateMessage"
	field.max_length=300
	field.text_changed.connect(func(value):drafts[token]=value;u.ui.host.set_meta("darknet_room_drafts",drafts))
	field.text_submitted.connect(func(_value):u.ui._send_contract_message(token,field))
	K.btn(p,"Отправить",w-258,757,226,65,u.ui._send_contract_message.bind(token,field),"hot","send")
	K.txt(p,"Переписка не меняет условия заказа.",33,834,w-66,38,17,K.MUTED)
