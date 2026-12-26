extends VBoxContainer

## Keep the existing mail/CAREER filter keys. A list item is an inexpensive
## comparison line; only the selected offer needs a budget or agent quote.
const Desk=preload("res://scripts/contracts_desk/visual.gd")
const K=preload("res://scripts/contracts_kit.gd")
const D=preload("res://scripts/cyber_design.gd")
const C=preload("res://scripts/cyber_career_ui.gd")
const P=preload("res://scripts/pro_career.gd")
const Names=preload("res://scripts/game_data.gd")
const Dates=preload("res://scripts/career_calendar.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Five=preload("res://scripts/contracts_lineup.gd")

var ui
var manager: Callable
var selected: String
var mail_target: String
var filter: String
var rows: Array=[]
var desk: VBoxContainer
var note: Label
var trial_map: Button
var trial_reason: Label
var day: int

func setup(host,show_agent: Callable) -> void:
	ui=host
	manager=show_agent
	name="CyberTransferInbox"
	add_theme_constant_override("separation",6)
	mail_target=str(ui.get_meta("contracts_mail_offer",""))
	if ui.has_meta("contracts_mail_offer"): ui.remove_meta("contracts_mail_offer")
	selected=mail_target if not mail_target.is_empty() else str(ui.get_meta("career_open_offer",""))
	filter=str(ui.get_meta("career_offer_filter","ALL"))
	if not filter in ["ALL","CONTRACTS","TRIALS"]: filter="ALL"
	_build()

func _entry(kind: String,data: Dictionary) -> Dictionary:
	return {"key":"%s/%s/%d"%[kind,str(data.get("tag","")),int(data.get("expires",0))],"kind":kind,"data":data}

func _build() -> void:
	var focus:=Desk.focused_key(self)
	K.clear(self)
	rows.clear()
	day=int(ui.career["day"])
	var s:=P.state(ui.career)
	var running: Dictionary=s["trial"]
	var offers: Array=s["offers"]
	var invitations: Array=s["invitations"]
	var has_active:=not running.is_empty() and not bool(running.get("offer",false))
	var trials:=invitations.size()+int(has_active)
	var all_count:=offers.size()+trials
	var bar:=K.flow(self)
	bar.name="CareerOfferFilters"
	for item in [["ALL","Все",all_count],["CONTRACTS","Контракты",offers.size()],["TRIALS","Просмотры",trials]]:
		var key:=str(item[0])
		var b:=K.tab(ui,bar,"%s  ·  %d"%[item[1],item[2]],_filter.bind(key),filter==key)
		b.name="CareerFilter"+key
		b.set_meta("offer_filter",key)
		Desk.tab(b,filter==key)
	Desk.action(K.button(ui,bar,"Агент и переход  ›",manager),false,true)
	note=K.line(ui,self,"",K.GOLD,14,true,true)
	note.visible=false
	if filter!="TRIALS":
		for offer in offers: rows.append(_entry("OFFER",offer))
	if filter!="CONTRACTS":
		for invite in invitations: rows.append(_entry("TRIAL",invite))
		if has_active: rows.append(_entry("ACTIVE",running))
	rows.sort_custom(func(a: Dictionary,b: Dictionary):
		if a["kind"]=="ACTIVE" or b["kind"]=="ACTIVE": return a["kind"]=="ACTIVE" and b["kind"]!="ACTIVE"
		var left:=int(a["data"].get("expires",0))
		var right:=int(b["data"].get("expires",0))
		return left<right if left!=right else str(a["key"])<str(b["key"]))
	desk=D.column(self)
	if not mail_target.is_empty():
		var exact:=false
		for entry in rows:
			if entry["key"]==mail_target and int(entry["data"].get("expires",0))>day: exact=true
		if not exact:
			note.text="Предложение из письма больше недоступно."
			note.visible=true
			K.button(ui,desk,"Посмотреть действующие предложения",_filter.bind("ALL"))
			return
		ui.set_meta("career_open_offer",mail_target)
		mail_target=""
	if rows.is_empty():
		var empty:=Desk.sheet(desk)
		Desk.heading(empty,"Предложений пока нет","paper")
		K.line(ui,empty,"Здесь будут приглашения на просмотр и условия контрактов." if all_count==0 else "В этом разделе нет предложений.",K.DIM,15,false,true)
		if all_count>0: K.button(ui,empty,"Все предложения",_filter.bind("ALL"))
		else: K.button(ui,empty,"Агент и переход",manager)
	else:
		var found:=false
		for row in rows:
			if row["key"]==selected: found=true
		if not found: selected=str(rows[0]["key"])
		_render(s)
	if all_count>0 or not invitations.is_empty() or not running.is_empty():
		var decline:=K.button(ui,self,"Отказаться от всех возможностей",_ask_all)
		Desk.action(decline,false,true)
	if not focus.is_empty():Desk.restore_focus.call_deferred(self,focus,"CareerFilter"+filter)

func _filter(key: String) -> void:
	mail_target=""
	filter=key
	selected=""
	ui.set_meta("career_offer_filter",key)
	_build()

func _pick(key: String) -> void:
	selected=key
	ui.set_meta("career_open_offer",key)
	_render(P.state(ui.career))

func _render(s: Dictionary) -> void:
	var focus:=Desk.focused_key(desk)
	K.clear(desk)
	trial_map=null
	trial_reason=null
	var wide:=D.width(ui)>=1100.0
	var split:=D.row(desk,wide,12)
	var left:=Desk.sheet(split,Desk.Inset,13)
	left.get_parent().size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	var right:=Desk.sheet(split)
	right.get_parent().size_flags_stretch_ratio=1.55
	var current: Dictionary=rows[0]
	var index:=0
	for i in range(rows.size()):
		if rows[i]["key"]==selected:
			index=i
			current=rows[i]
			break
	var limit:=clampi(K.page_size(ui),3,7) if wide else 3
	var page:=floori(float(index)/limit)
	var pages:=ceili(float(rows.size())/limit)
	var header:=D.row(left,true,6)
	var list_title:=Desk.heading(header,"Входящие предложения","paper",Desk.Ice)
	list_title.name="ContractOfferListHeading"
	if pages>1: K.pager(ui,header,page,pages,_switch_page.bind(limit))
	Desk.rule(left)
	var columns:=D.row(left,true,8)
	Desk.label(columns,"Клуб",14,Desk.Muted,true)
	if D.width(ui)>=600:
		var pay:=Desk.label(columns,"Условия",14,Desk.Muted,true)
		pay.custom_minimum_size.x=122
		pay.size_flags_horizontal=Control.SIZE_SHRINK_END
	var expiry:=Desk.label(columns,"Осталось",14,Desk.Muted,true)
	expiry.custom_minimum_size.x=77
	expiry.size_flags_horizontal=Control.SIZE_SHRINK_END
	expiry.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for i in range(page*limit,mini(rows.size(),(page+1)*limit)):
		var slot_data: Dictionary=rows[i]["data"]
		var slot_kind:=str(rows[i]["kind"])
		var slot_tag:=str(slot_data["tag"])
		var summary:="Идёт просмотр" if slot_kind=="ACTIVE" else "Просмотр"
		if slot_kind=="OFFER":summary=K.cash(int(slot_data.get("daily",0))*7)+" / нед."
		var row:=D.row(left,true,8)
		var b:=K.tab(ui,row,Names.club_display_name(slot_tag),_pick.bind(str(rows[i]["key"])),i==index)
		b.name="CareerChoice%d"%i
		Desk.tab(b,i==index)
		b.icon=Art.logo(slot_tag)
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",25)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text=true
		b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.tooltip_text+=" · "+summary+" · срок "+Dates.date_text(int(slot_data.get("expires",0)))
		if D.width(ui)>=600: K.cell(ui,row,summary,122,Desk.Text)
		var remaining:=int(slot_data.get("expires",0))-day
		K.cell(ui,row,"%d дн."%maxi(0,remaining),77,Desk.Gold if remaining<=2 else Desk.Muted,false,HORIZONTAL_ALIGNMENT_RIGHT)
		if i+1<mini(rows.size(),(page+1)*limit):Desk.rule(left)
	var data: Dictionary=current["data"]
	var tag:=str(data["tag"])
	var kind:=str(current["kind"])
	var expires:=int(data.get("expires",0))
	right.name="CareerContractOffers" if kind=="OFFER" else "CareerTrialOffers"
	var row:=D.row(right,true,8)
	Desk.label(row,"Ответить до  "+Dates.date_text(expires),16,Desk.Gold,true,true)
	Desk.action(K.button(ui,row,"Открыть клуб  ›",Callable(ui,"_open_club_page").bind(tag)),false,true)
	# The native staff strip links the actual coach and assigned scout.
	preload("res://scripts/club_staff_ui.gd").bar(right,tag,D.width(ui)<2140)

	if expires<=day:
		K.line(ui,right,"Срок истёк. Дождись обновления списка.",K.GOLD,14,false,true)
		if not focus.is_empty():Desk.restore_focus.call_deferred(desk,focus,"CareerChoice%d"%index)
		return
	if kind=="OFFER":
		C.offer(ui,right,data,s)
	else:
		K.line(ui,right,"Просмотр   ·   "+Names.club_display_name(tag),K.INK,17,true,true)
		C.referral(ui,right,data)
		if kind=="ACTIVE":
			var count:=int(data.get("games",0))
			var rating:="%.2f"%(float(data.get("rating_sum",0.0))/count) if count>0 else "—"
			var stats:=D.row(right,true,8)
			K.figure(ui,stats,"Сыграно карт","%d / 3"%count)
			K.figure(ui,stats,"Средний рейтинг",rating,K.TEAL)
			right.add_child(ui._progress(100.0*count/3.0,K.SKY))
			ui._career_button(right,"PLAY TRIAL MAP","trial_match","",true)
			trial_map=right.get_child(-1) as Button
			trial_reason=K.line(ui,right,"",K.GOLD,14,false,true)
			update_match()
		else:
			K.line(ui,right,"Три карты. После принятия есть 10 игровых дней.",K.DIM,14,false,true)
			if s["trial"].is_empty(): ui._career_button(right,"Принять приглашение","trial",tag,true)
			else: K.line(ui,right,"Сначала заверши действующий просмотр или реши вопрос с предложением по нему.",K.GOLD,14,false,true)
	if kind!="ACTIVE":
		var decline:=K.button(ui,right,"Отклонить только это",_ask_one.bind(kind,tag,expires))
		decline.name="ContractDeclineOne"
		Desk.action(decline,false,true)
	if not focus.is_empty():Desk.restore_focus.call_deferred(desk,focus,"CareerChoice%d"%index)

func update_match() -> void:
	if not is_instance_valid(trial_map) or not trial_map.is_inside_tree() or not is_instance_valid(trial_reason): return
	var why:=Dates.reason(ui.career,"TRIAL")
	trial_map.disabled=ui.match_busy or ui.activity_busy or not why.is_empty()
	trial_reason.text=ui._t(why) if not why.is_empty() else ""
	trial_reason.visible=not why.is_empty()

func _switch_page(page: int,limit: int) -> void:
	if page>=0 and page*limit<rows.size(): _pick(str(rows[page*limit]["key"]))
	K.top(ui)

func _ask_one(kind: String,tag: String,expires: int) -> void:
	K.confirm(ui,self,"Отклонить предложение?","Только %s. Другие предложения останутся. Следующий поиск скаутов не раньше чем через 7 дней."%Names.club_display_name(tag),"Отклонить",_decline.bind(kind,tag,expires))

func _decline(kind: String,tag: String,expires: int) -> void:
	if K.busy(ui):
		note.text="Сначала поставь время на паузу и заверши текущее действие."
		note.visible=true
		return
	if P.decline_one(ui.career,kind,tag,expires):
		C._save_refresh(ui)
	else:
		note.text="Срок или условия предложения изменились."
		note.visible=true

func _ask_all() -> void:
	K.confirm(ui,self,"Отказаться от всех возможностей?","Все предложения и приглашения будут отклонены. Текущий просмотр, если он начат, тоже завершится.","Отказаться от всех",Callable(ui,"_career_action").bind("decline",""))
