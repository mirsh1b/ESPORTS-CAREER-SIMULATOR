extends RefCounted

## Category counters are cumulative positive magnitudes. The cash balance has
## a starting capital; the dated ledger is capped, so neither is a period total.
const Sheet = preload("res://scripts/hltv_statistics/profile_sheet.gd")
const K = preload("res://scripts/hltv_teams/kit.gd")
const Section = preload("res://scripts/hltv_teams/club_sections.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Market = preload("res://scripts/club_market.gd")
const MarketView = preload("res://scripts/club_market_ui.gd")
const Names = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const INCOMING := [["sponsor","Спонсоры"],["prizes","Призовые"],["transfer_in","Продажи игроков"]]
const OUTGOING := [["wages","Зарплаты"],["bonuses","Бонусы"],["operations","Расходы клуба"],["transfer_out","Покупки игроков"]]

static func build(ui,parent: Control,tag: String,finance: Dictionary,compact: bool) -> void:
	var width:=UI.workspace_size(ui).x
	var wide:=width>=1340
	var overview:=Sheet.row(parent,14,wide)
	overview.name="ClubFinanceRows"
	var cash:=Sheet.card(overview,19)
	Sheet.title(cash,"Касса клуба","market")
	var balance: Variant=finance.get("cash")
	Sheet.text(cash,MarketView._money(int(balance)) if balance!=null else "—",36,K.RED if balance!=null and int(balance)<0 else K.WHITE,true)
	Sheet.rule(cash)
	Section.pair(cash,"Зарплаты в день",MarketView._money(Market.wage_bill(ui.career,tag)),K.GOLD)
	Section.note(cash,"В кассе учтён стартовый капитал. Доходы и расходы показаны за всё время.")
	var totals:=Sheet.row(overview,14,width>=930)
	totals.size_flags_stretch_ratio=2.1
	_flow(totals,finance,INCOMING,"Поступления",K.GREEN)
	_flow(totals,finance,OUTGOING,"Выплаты",K.RED)
	var feed:=Sheet.card(parent,19)
	var events: Array=[]
	for event in Market.state(ui.career).get("news",[]):
		if event is Dictionary and tag in [str(event.get("from","")),str(event.get("to",""))]:
			events.append(event)
	Sheet.title(feed,"Последние трансферы","team","В ленте: %d"%events.size() if not events.is_empty() else "")
	Sheet.rule(feed)
	if events.is_empty():
		Section.empty(feed,"В ленте клуба пока нет сделок","Здесь появятся переходы игроков, подписания и продления контрактов.")
		return
	var rows:=UI.bounded_list(feed,210 if compact else 310,"ClubTransferRows")
	for event in events:
		_transfer(ui,rows,tag,event,width>=980)

static func _flow(parent: Control,finance: Dictionary,items: Array,title: String,ink: Color) -> void:
	var card:=Sheet.card(parent,19)
	var header:=Sheet.row(card,10)
	Sheet.text(header,title,21,K.WHITE,true,-1)
	var total:=0
	var known:=true
	for spec in items:
		if finance.get(spec[0])==null: known=false
		else: total+=int(finance[spec[0]])
	Sheet.text(header,MarketView._money(total) if known else "—",23,ink,true)
	# A segment and its dot use the same swatch. Never draw a share from
	# missing legacy data, and don't fabricate a minimum for zero amounts.
	var bar:=Sheet.row(card,2)
	bar.custom_minimum_size.y=7
	if not known or total<=0:
		_segment(bar,K.LINE,1.0)
	for i in items.size():
		var spec: Array=items[i]
		var value: Variant=finance.get(spec[0])
		var accent:=ink.lerp(K.HIGH,i*0.19)
		if known and total>0 and int(value)>0:
			_segment(bar,accent,float(value)/float(total))
		var row:=Sheet.row(card,10)
		var dot:=ColorRect.new()
		dot.color=accent
		dot.custom_minimum_size=Vector2(8,8)
		dot.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		Section.pair(row,spec[1],MarketView._money(int(value)) if value!=null else "—")

static func _segment(bar: Control,color: Color,ratio: float) -> void:
	var segment:=ColorRect.new()
	segment.color=color
	segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	segment.size_flags_stretch_ratio=ratio
	bar.add_child(segment)

static func _transfer(ui,rows: Control,tag: String,event: Dictionary,wide: bool) -> void:
	var entry:=Sheet.row(rows,7,false)
	var row:=Sheet.row(entry,12,wide)
	var player:=Sheet.row(row,14)
	player.size_flags_stretch_ratio=1.2
	var origin:=str(event.get("from",""))
	var destination:=str(event.get("to",""))
	var kind:=str(event.get("kind",""))
	var incoming:=destination==tag
	var action:="Пришёл" if incoming else "Ушёл"
	var tint:=K.GREEN if incoming else K.GOLD
	if kind=="RENEW" or origin==destination:
		action="Продление"
		tint=K.SKY
	elif kind=="TRANSFER": action="Покупка" if incoming else "Продажа"
	elif kind=="SIGN": action="Подписание"
	elif kind=="RELEASE": action="Уход"
	elif kind in ["AGE_LIMIT","RETIRED"]: action="Завершил"
	Sheet.text(player,Section.date(int(event.get("day",0))),16,K.MUTED,false,106)
	Section.badge(player,action,tint)
	var id:=str(event.get("id",""))
	var person:=World.profile(ui.career,id) if not id.is_empty() else {}
	var nickname:=str(person.get("name",event.get("name","Игрок недоступен")))
	var link: Button=ui._nickname_button(id,nickname,17,K.WHITE)
	link.custom_minimum_size.y=38
	link.add_theme_font_override("font",K.BOLD)
	player.add_child(link)
	var metadata:=Sheet.row(row,12)
	var route:=Names.club_display_name(origin)
	if destination!=origin and not destination.is_empty():
		route+="   →   "+Names.club_display_name(destination)
	Sheet.text(metadata,route,16,K.INK,false,-1)
	var fee: Variant=event.get("fee")
	var amount:="—"
	var color:=K.MUTED
	if fee!=null and int(fee)>0 and origin!=destination:
		color=K.RED if incoming else K.GREEN
		amount=MarketView._money(-int(fee) if incoming else int(fee),true)
	elif fee!=null and kind in ["TRANSFER","SIGN"]:
		amount="Без выплаты"
	Sheet.text(metadata,amount,17,color,true)
	Sheet.rule(entry)
