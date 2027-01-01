extends RefCounted
const ClubBadge = preload("res://scripts/professional_club_badge.gd")

const ClubNames = preload("res://scripts/game_data.gd")

const AgeUI = preload("res://scripts/player_age_ui.gd")
const ContractData = preload("res://scripts/career_contract_data.gd")
const Market = preload("res://scripts/club_market.gd")
const Pro = preload("res://scripts/pro_career.gd")
const World = preload("res://scripts/faceit_world.gd")
const Art = preload("res://scripts/visual_assets.gd")
const TeamBackdrops = preload("res://scripts/team_backdrops.gd")
const Design = preload("res://scripts/cyber_design.gd")
const Layout = preload("res://scripts/interface_ui.gd")
const Roles = preload("res://scripts/role_choice.gd")
const PagedList = preload("res://scripts/paged_list.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Scout = preload("res://scripts/club_scouting.gd")
const Academy = preload("res://scripts/club_academy.gd")
const VisualKit = preload("res://scripts/ui_visuals.gd")
const Kit=preload("res://scripts/hltv_teams/kit.gd")
const INK := Kit.WHITE
const MUTED := Kit.MUTED
const GOLD := Kit.GOLD
const GREEN := Kit.GREEN
const RED := Kit.RED
const BLUE := Kit.SKY


static func competition(ui, parent: Control, tag: String) -> void:
	var c: Dictionary = ui.career
	var data := Market.competition(c,tag)
	ui._career_line(parent,ui._t("ROLE COMPETITION / ")+ui._t(str(data["role"])),true)
	Design.meter(ui,parent,"Отбор",clampf(float(data["score"]),0.0,100.0),Design.CYAN)
	for rival in data["rivals"]:
		var row := HBoxContainer.new()
		parent.add_child(row)
		row.add_child(ui._profile_button(str(rival["id"]),str(rival["name"]),30))
		AgeUI.chip(row,World.profile(c,str(rival["id"])),int(c.get("day",1)),ui.ui_language,Design.CYAN,11)
		var label: Label = ui._label(ui._t("Score %.1f · Role %.1f · Form %.2f") % [rival["score"],rival["skill"],rival["form"]],12,ui.MUTED,false)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
	ui._career_line(parent,"Selection uses role skill, current form and coach trust. A reserve can overtake you.")
	var b := Market.club(c,tag)
	ui._career_line(parent,ui._t("Club cash $%d · daily payroll $%d") % [b["cash"],Market.wage_bill(c,tag)])

# Market UI only. All amounts and events come from the existing saved ledger.
static func _money(value: int, signed: bool=false) -> String:
	var digits:=str(absi(value))
	var grouped:=""
	for i in range(digits.length()):
		if i>0 and (digits.length()-i)%3==0: grouped+=" "
		grouped+=digits[i]
	return ("−" if value<0 else ("+" if signed and value>0 else ""))+"$"+grouped

static func _surface(parent: Control,accent: Color=BLUE,padding: int=10,workspace: String="MARKET") -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin:=Kit.skin(Kit.CARD,Kit.LINE,14) if workspace=="MARKET" else Design.workspace_card(workspace,accent,false)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: skin.set_content_margin(side,padding)
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",7)
	panel.add_child(body)
	return body

# In a horizontal row a clipped label can shrink to a single pixel. Keep
# short dates, totals and headings at their natural width. The adjacent
# description or player name can still use the remaining space.
static func _fixed_text(parent: Control,value: String,px: int,tint: Color,strong: bool=false) -> Label:
	var item:=_text(parent,value,px,tint,strong)
	item.clip_text=false
	item.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	item.add_theme_font_override("font",Layout.TextReadability.overlay_font(strong))
	return item

static func _text(parent: Control,value: String,px: int=14,tint: Color=INK,strong: bool=false,wrap: bool=false) -> Label:
	var item:=Label.new()
	item.text=value
	item.add_theme_font_size_override("font_size",px+3 if px<21 else px)
	item.add_theme_color_override("font_color",tint)
	item.add_theme_font_override("font",Kit.BOLD if strong else Kit.REG)
	if wrap: item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	else:
		item.clip_text=true
		item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		item.tooltip_text=value
		item.mouse_filter=Control.MOUSE_FILTER_PASS
	parent.add_child(item)
	return item

static func _metric(parent: Control,title: String,value: String,tint: Color,px: int=25) -> void:
	var box:=_surface(parent,tint,14)
	box.add_theme_constant_override("separation",3)
	_text(box,title,12,MUTED,true)
	_text(box,value,px,tint,true)

static func _button(ui,parent: Control,title: String,action: Callable,tint: Color=BLUE,primary: bool=false) -> Button:
	var button: Button=ui._button(title,action,primary)
	button.custom_minimum_size=Vector2(0,32)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.clip_text=true
	button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	Design.action(button,primary,tint)
	parent.add_child(button)
	return button

static func _club_name(ui,tag: String) -> String:
	if tag=="FREE": return "Свободный агент"
	if tag.is_empty(): return "—"
	return ClubNames.club_display_name(tag)

static func _choose_club(ui,tag: String) -> void:
	ui.set_meta("market_selected_club",tag)
	ui._show_page("MARKET")

# Search operates on the small club directory only, not the world simulation.
static func _directory(ui,parent: Control,tags: Array,clubs: Dictionary,tag: String,wide: bool) -> void:
	var box:=_surface(parent,GOLD,9)
	box.name="MarketClubDirectory"
	if wide:
		var frame:=box.get_parent() as PanelContainer
		frame.custom_minimum_size.x=clampf(Design.width(ui)*0.25,275,665)
		frame.size_flags_horizontal=Control.SIZE_FILL
	_text(box,"Клубы",25,INK,true)
	var filters:=Design.row(box,not wide or Design.width(ui)>=1880,10)
	var search:=LineEdit.new()
	search.name="MarketClubSearch"
	search.placeholder_text="Найти клуб…"
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.custom_minimum_size.y=52
	search.add_theme_font_override("font",Kit.REG)
	search.add_theme_font_size_override("font_size",19)
	search.text=str(ui.get_meta("market_club_search",""))
	filters.add_child(search)
	var tier:=OptionButton.new()
	tier.name="MarketTierFilter"
	tier.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tier.custom_minimum_size.y=52
	tier.add_theme_font_size_override("font_size",19)
	for title in ["Все уровни","T1","T2","T3"]: tier.add_item(title)
	tier.select(clampi(int(ui.get_meta("market_club_tier",0)),0,3))
	filters.add_child(tier)
	var picker:=OptionButton.new()
	picker.name="MarketClubPicker"
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	picker.clip_text=true
	picker.custom_minimum_size.y=34
	box.add_child(picker)
	var list:=ItemList.new()
	list.name="MarketClubDirectoryList"
	list.custom_minimum_size.y=clampf(Layout.workspace_size(ui).y-366,420,1080)
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.fixed_icon_size=Vector2i(44,44)
	list.add_theme_constant_override("v_separation",18)
	list.add_theme_constant_override("icon_margin",18)
	list.add_theme_font_override("font",Kit.BOLD)
	list.add_theme_font_size_override("font_size",21)
	list.add_theme_color_override("font_color",Kit.INK)
	list.add_theme_stylebox_override("panel",Kit.skin(Kit.CARD))
	list.add_theme_stylebox_override("selected",Kit.skin(Kit.SELECTED,Kit.BLUE,8))
	list.add_theme_stylebox_override("selected_focus",Kit.skin(Kit.SELECTED,Kit.BLUE,8))
	list.add_theme_stylebox_override("hovered",Kit.skin(Kit.HIGH,Kit.LINE,8))
	list.visible=wide
	box.add_child(list)
	var count:=_text(box,"",12,MUTED)
	var refresh:=func():
		var query:=search.text.strip_edges().to_lower()
		var tier_filter:=tier.selected
		picker.clear()
		list.clear()
		var selected_index:=-1
		for option in tags:
			var id:=str(option)
			var name:=_club_name(ui,id)
			var level:=int(clubs[id]["tier"])
			if tier_filter>0 and level!=3-tier_filter: continue
			if not query.is_empty() and not (name+" "+id).to_lower().contains(query): continue
			var title:="%s  ·  %s"%[Pro.TIERS[level],name]
			var icon:=Art.logo(id)
			picker.add_icon_item(icon,title)
			picker.set_item_metadata(picker.item_count-1,id)
			list.add_item(title,icon)
			list.set_item_metadata(list.item_count-1,id)
			if id==tag: selected_index=picker.item_count-1
		picker.disabled=picker.item_count==0
		picker.select(selected_index)
		if selected_index>=0:
			list.select(selected_index)
			list.ensure_current_is_visible.call_deferred()
		count.text="Клубов: %d / %d"%[picker.item_count,tags.size()]
		if picker.item_count==0: count.text="Ничего не найдено"
	search.text_changed.connect(func(value: String):
		ui.set_meta("market_club_search",value)
		refresh.call())
	tier.item_selected.connect(func(index: int):
		ui.set_meta("market_club_tier",index)
		refresh.call())
	picker.item_selected.connect(func(index: int): _choose_club(ui,str(picker.get_item_metadata(index))))
	list.item_selected.connect(func(index: int): _choose_club(ui,str(list.get_item_metadata(index))))
	refresh.call()
	if wide: picker.hide()

static func _club_header(ui,parent: Control,tag: String,b: Dictionary) -> void:
	var tint := Kit.SKY
	var hero:=Design.Portal.hero_body(parent,"NUKE",22)
	hero.name="MarketClubHero"
	var line:=Design.row(hero,Design.width(ui)>=650.0,10)
	line.add_child(Art.view(Art.logo(tag),Vector2(105,105)))
	var identity:=Design.column(line)
	identity.add_theme_constant_override("separation",2)
	_text(identity,"КЛУБ  /  "+Pro.TIERS[int(b["tier"])],12,tint,true)
	_text(identity,_club_name(ui,tag),40,INK,true,true)
	var human: Dictionary=ContractData.state(ui.career)["contract"]
	var count: int=b.get("roster",[]).size()+int(str(human.get("tag",""))==tag)
	_text(identity,"Игроков на контракте: %d"%count,12,MUTED)
	var link:=_button(ui,line,"Профиль клуба →",Callable(ui,"_open_club_page").bind(tag),BLUE)
	link.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	link.custom_minimum_size=Vector2(226,54)
	link.add_theme_font_size_override("font_size",19)
	preload("res://scripts/club_staff_ui.gd").bar(hero,tag,Design.width(ui)<1500)
	if int(b["cash"])<0: _text(hero,"Дефицит бюджета — новые контракты заблокированы.",13,RED,true,true)

static func _category(ui,key: String) -> String:
	match key:
		"sponsor": return "Спонсоры"
		"prizes": return "Призовые"
		"transfer_in": return "Продажи игроков"
		"transfer_out": return "Покупки игроков"
		"wages": return "Зарплаты"
		"operations": return "Расходы клуба"
		"bonuses": return "Бонусы"
	return ui._t(key)

static func _bar(parent: Control,value: int,peak: int,tint: Color) -> void:
	var bar:=ProgressBar.new()
	bar.show_percentage=false
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y=7
	bar.max_value=float(maxi(1,peak))
	bar.value=float(maxi(0,value))
	var background:=Layout.surface(Color("#0e1925"),Color("#24374a"),3)
	var fill:=Layout.surface(tint.darkened(0.17),tint,3)
	for skin in [background,fill]:
		skin.content_margin_top=0
		skin.content_margin_bottom=0
	bar.add_theme_stylebox_override("background",background)
	bar.add_theme_stylebox_override("fill",fill)
	parent.add_child(bar)

static func _breakdown(ui,parent: Control,b: Dictionary,keys: Array,tint: Color,heading: String) -> int:
	var card:=_surface(parent,tint,9)
	var total:=0
	var peak:=1
	for key in keys:
		var value:=int(b.get(key,0))
		total+=value
		peak=maxi(peak,value)
	_text(card,heading,12,tint,true)
	_text(card,_money(total),24,tint,true)
	for key in keys:
		var value:=int(b.get(key,0))
		var row:=Design.row(card,true,6)
		_text(row,_category(ui,str(key)),13,MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var amount:=_fixed_text(row,_money(value),14,INK,true)
		amount.custom_minimum_size.x=86
		amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		_bar(card,value,peak,tint)
	return total

static func _finance(ui,parent: Control,b: Dictionary,tag: String) -> void:
	_club_header(ui,parent,tag,b)
	var tier:=int(b["tier"])
	var payroll:=Market.wage_bill(ui.career,tag)
	var projected:=Market.sponsor_daily(b)-int(Market.OPERATIONS[tier])-payroll
	var sponsor_income:=maxi(1,Market.sponsor_daily(b))
	var payroll_share:=100.0*float(payroll)/float(sponsor_income)
	var cash:=int(b["cash"])
	var runway_text:="Профицит базового потока"
	var runway_color:=GREEN
	if projected<0:
		if cash>0:
			runway_text="Запас примерно на %d дн."%floori(float(cash)/float(absi(projected)))
			runway_color=GOLD
		else:
			runway_text="Касса уже в дефиците"
			runway_color=RED
	var metrics:=Design.row(parent,Design.width(ui)>=650.0,6)
	_metric(metrics,"КАССА КЛУБА",_money(cash),GREEN if cash>=0 else RED,30)
	_metric(metrics,"ЗАРПЛАТЫ / ДЕНЬ",_money(payroll),GOLD)
	_metric(metrics,"ПРОГНОЗ / 7 ДНЕЙ",_money(projected*7,true),GREEN if projected>=0 else RED)
	_metric(metrics,"ФОТ / СПОНСОРЫ","%.0f%%"%payroll_share,RED if payroll_share>=85.0 else GOLD if payroll_share>=65.0 else GREEN)
	var outlook:=_surface(parent,runway_color,9)
	outlook.name="MarketFinancialOutlook"
	var outlook_line:=Design.row(outlook,Design.width(ui)>=800.0,8)
	_fixed_text(outlook_line,"ФИНАНСОВОЕ СОСТОЯНИЕ",12,MUTED,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_fixed_text(outlook_line,runway_text,14,runway_color,true)
	_text(outlook,"Базовый прогноз учитывает спонсорство, операционные расходы и зарплаты; трансферы, призовые и бонусы не включены.",11,MUTED,false,true)
	var split:=Design.row(parent,Design.width(ui)>=1200.0,7)
	var ledger:=_surface(split,BLUE,10)
	ledger.name="MarketFinanceLedger"
	ledger.get_parent().size_flags_stretch_ratio=1.2
	_text(ledger,"ФИНАНСЫ · ЗА ВСЁ ВРЕМЯ",20,INK,true,true)
	var income_keys:=["sponsor","prizes","transfer_in"]
	var expense_keys:=["wages","operations","transfer_out","bonuses"]
	var breakdown:=Design.row(ledger,Design.width(ui)>=1440.0,6)
	var income:=_breakdown(ui,breakdown,b,income_keys,GREEN,"ДОХОДЫ")
	var expenses:=_breakdown(ui,breakdown,b,expense_keys,RED,"РАСХОДЫ")
	var total:=income-expenses
	var net:=Design.row(ledger,true,5)
	_text(net,"Баланс учтённых статей",13,MUTED,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_fixed_text(net,_money(total,true),18,GREEN if total>=0 else RED,true)
	var forecast:=_surface(ledger,BLUE,8)
	_text(forecast,"ЕЖЕДНЕВНЫЙ ДЕНЕЖНЫЙ ПОТОК",12,BLUE,true)
	for entry in [["Спонсоры",Market.sponsor_daily(b)],["Расходы клуба",-int(Market.OPERATIONS[tier])],["Зарплаты",-payroll]]:
		var line:=Design.row(forecast,true,4)
		_text(line,str(entry[0]),13,MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_fixed_text(line,_money(int(entry[1]),true),14,GREEN if int(entry[1])>=0 else RED,true)
	_text(forecast,"Прогноз без трансферов, призовых и бонусов.",11,MUTED,false,true)
	var history:=_surface(split,GOLD,10)
	history.name="MarketTransactionHistory"
	_text(history,"ПОСЛЕДНИЕ ОПЕРАЦИИ",20,GOLD,true,true)
	var entries: Array=b.get("ledger",[])
	_text(history,"Сохранено операций: %d"%entries.size(),12,MUTED)
	# Freeze the displayed rows, not the live ledger which advances with time.
	var records:=entries.filter(func(row): return row is Dictionary).duplicate(true)
	var pager:=preload("res://scripts/virtual_history_page.gd").new()
	pager.name="MarketLedgerList"
	history.add_child(pager)
	pager.setup(records.size(),7,_ledger_page.bind(ui,records))

static func _ledger_page(rows: VBoxContainer,first: int,end: int,ui,entries: Array) -> void:
	if entries.is_empty(): _text(rows,"Пока нет записанных операций.",14,MUTED,false,true)
	for i in range(first,end):
		var raw: Dictionary=entries[i]
		var amount:=int(raw.get("amount",0))
		var line:=Design.row(rows,true,6)
		_fixed_text(line,"День %d"%int(raw.get("day",0)),11,MUTED).custom_minimum_size.x=84
		_text(line,_category(ui,str(raw.get("category",""))),13,INK).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var number:=_fixed_text(line,_money(amount,true),14,GREEN if amount>=0 else RED,true)
		number.custom_minimum_size.x=86
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		Design.separator(rows)

static func _roster_by_name(a: Dictionary,b: Dictionary,names: Dictionary) -> bool:
	var a_id:=str(a.get("id",""))
	var b_id:=str(b.get("id",""))
	var a_name:=str(names.get(a_id,"")).to_lower()
	var b_name:=str(names.get(b_id,"")).to_lower()
	return a_name<b_name if a_name!=b_name else a_id<b_id

# The default grouping uses the already visible lineup membership, not
# individual OVR or a side channel via colors, order or tooltips.
static func _roster_by_lineup(a: Dictionary,b: Dictionary,starters: Dictionary,names: Dictionary) -> bool:
	var a_start:=starters.has(str(a.get("id","")))
	var b_start:=starters.has(str(b.get("id","")))
	if a_start!=b_start: return a_start
	return _roster_by_name(a,b,names)

static func _roster_player_summary(id: String,person: Dictionary,share: float) -> Dictionary:
	var public_share: String="%.1f%% ФОТ"%share
	var pay_tip: String="Доля дневной зарплаты в фонде клуба."
	if id!="you": return {"text":public_share,"ink":MUTED,"tip":pay_tip}
	var ovr:=Attributes.overall(Attributes.ensure(person.duplicate(true)))
	var ink:=GREEN if ovr>=75.0 else (GOLD if ovr>=55.0 else RED)
	return {"text":"%.0f OVR  ·  %s"%[ovr,public_share],"ink":ink,"tip":"Твой общий рейтинг. "+pay_tip,"ovr":ovr}

static func _roster(ui,parent: Control,b: Dictionary,tag: String) -> void:
	_club_header(ui,parent,tag,b)
	var c: Dictionary=ui.career
	var contract_state:=ContractData.state(c)
	var human: Dictionary=contract_state["contract"]
	var signed:=str(human.get("tag",""))==tag
	var starters: Dictionary={}
	for person in Market.lineup(c,tag,signed and int(contract_state["bench_since"])==0):
		starters[person["id"]]=true
	var deals: Array=b["roster"].duplicate(true)
	if signed:
		var player_deal:=human.duplicate(true)
		player_deal["id"]="you"
		player_deal["role"]=str(c.get("preferred_role","ENTRY"))
		deals.append(player_deal)
	var valid_deals: Array=[]
	var visible_names: Dictionary={}
	var overall_total:=0.0
	var overall_count:=0
	var starter_count:=0
	var expiring_contracts:=0
	var expired_contracts:=0
	var today:=int(c.get("day",1))
	for deal in deals:
		var id:=str(deal.get("id",""))
		var person:=World.profile(c,id)
		if person.is_empty() and id!="you": continue
		valid_deals.append(deal)
		visible_names[id]=str(person.get("name",c.get("player_name","")))
		overall_total+=Attributes.overall(Attributes.ensure(person.duplicate(true)))
		overall_count+=1
		if starters.has(id): starter_count+=1
		if deal.has("end"):
			var days_left:=int(deal["end"])-today
			if days_left<0: expired_contracts+=1
			elif days_left<=14: expiring_contracts+=1
	var payroll:=Market.wage_bill(c,tag)
	var card:=_surface(parent,BLUE,11)
	card.name="MarketRosterPanel"
	var heading:=Design.row(card,Design.width(ui)>=900.0,8)
	_fixed_text(heading,"СОСТАВ И КОНТРАКТЫ",19,INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var weekly:=_money(payroll*7)
	_fixed_text(heading,"ФОТ / НЕДЕЛЮ  "+weekly,14,GOLD,true)
	var summary:=Design.row(card,Design.width(ui)>=850.0,7)
	_metric(summary,"ИГРОКОВ",str(valid_deals.size()),BLUE,22)
	_metric(summary,"СРЕДНИЙ OVR","%.1f"% (overall_total/maxi(1,overall_count)),GREEN,22)
	_metric(summary,"ОСНОВА","%d / %d"%[starter_count,valid_deals.size()],GOLD,22)
	_metric(summary,"ФОТ / ДЕНЬ",_money(payroll),GOLD,22)
	_metric(summary,"ИСТЕКАЮТ ЗА 14 ДН.",str(expiring_contracts),RED if expiring_contracts>0 or expired_contracts>0 else GREEN,20)
	if expired_contracts>0 or expiring_contracts>0:
		var warning:=_surface(card,RED if expired_contracts>0 else GOLD,7)
		var warning_text:="%d контракт(ов) уже истекли"%expired_contracts
		if expiring_contracts>0: warning_text+=" · %d истекают в ближайшие 14 дней"%expiring_contracts
		_text(warning,warning_text+" — проверь продление или замену игроков.",12,RED if expired_contracts>0 else GOLD,true,true)
	_scouting(ui,card,b,today)
	var controls:=Design.row(card,Design.width(ui)>=850.0,6)
	var search:=LineEdit.new()
	search.name="MarketRosterSearch"
	search.placeholder_text="Найти игрока или роль…"
	search.custom_minimum_size.y=36
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.text=str(ui.get_meta("market_roster_search",""))
	controls.add_child(search)
	var status:=OptionButton.new()
	status.name="MarketRosterStatusFilter"
	status.custom_minimum_size=Vector2(145,36)
	for title in ["Весь состав","Основа","Запас"]: status.add_item(title)
	status.select(clampi(int(ui.get_meta("market_roster_status",0)),0,2))
	controls.add_child(status)
	var sort:=OptionButton.new()
	sort.name="MarketRosterSort"
	sort.custom_minimum_size=Vector2(165,36)
	for title in ["Основа, затем запас","Зарплата ↓","Контракт истекает","По имени"]: sort.add_item(title)
	sort.select(clampi(int(ui.get_meta("market_roster_sort",0)),0,3))
	controls.add_child(sort)
	_text(card,"Зарплата распределена по силе игроков; общий фонд клуба не меняется.",12,MUTED,false,true)
	var rows:=Layout.bounded_list(card,520,"MarketRosterList")
	var roster_pager:=rows.get_parent() as PagedList
	if is_instance_valid(ui.page_scroll) and roster_pager!=null:
		roster_pager.fit_to_viewport(ui.page_scroll,16.0)
	var render:=func():
		for child in rows.get_children():
			rows.remove_child(child)
			child.queue_free()
		var visible: Array=[]
		var needle:=search.text.strip_edges().to_lower()
		for deal in valid_deals:
			var id:=str(deal.get("id",""))
			var starting:=starters.has(id)
			var role:=str(deal.get("role",""))
			var name:=str(visible_names.get(id,""))
			if status.selected==1 and not starting: continue
			if status.selected==2 and starting: continue
			if not needle.is_empty() and not (name+" "+role+" "+Roles.title(role,ui.ui_language=="ru")).to_lower().contains(needle): continue
			visible.append(deal)
		match sort.selected:
			1:
				visible.sort_custom(func(a: Dictionary,other: Dictionary) -> bool: return int(a.get("daily",0))>int(other.get("daily",0)))
			2:
				visible.sort_custom(func(a: Dictionary,other: Dictionary) -> bool: return int(a.get("end",999999))<int(other.get("end",999999)))
			3: visible.sort_custom(_roster_by_name.bind(visible_names))
			_: visible.sort_custom(_roster_by_lineup.bind(starters,visible_names))
		for deal in visible:
			var id:=str(deal["id"])
			var person:=World.profile(c,id)
			var role:=str(deal.get("role",""))
			var starting:=starters.has(id)
			var daily:=int(deal.get("daily",0))
			var share:=100.0*float(daily)/float(maxi(1,payroll))
			var tile:=TeamBackdrops.surface(rows,tag,9)
			tile.name="MarketRosterPlayer_"+id
			var line:=Design.row(tile,Design.width(ui)>=1120.0,10)
			var player:=Design.row(line,true,9)
			player.custom_minimum_size.x=clampf(Design.width(ui)*0.29,285.0,430.0)
			player.size_flags_stretch_ratio=1.05
			player.add_child(Art.view(Art.account_avatar(c,id),Vector2(62,62)))
			var info:=Design.column(player)
			info.add_theme_constant_override("separation",3)
			var nick: Button=ui._nickname_button(id,str(person.get("name",c.get("player_name",""))),20,INK)
			info.add_child(nick)
			ClubBadge.attach_current(ui,nick,id,true)
			_text(info,Roles.title(role,ui.ui_language=="ru")+"  ·  "+("ОСНОВА" if starting else "ЗАПАС"),13,Roles.ink(role),true)
			var summary_row:=_roster_player_summary(id,person,share)
			var detail:=_text(info,str(summary_row["text"]),12,summary_row["ink"],true)
			detail.name="MarketRosterPayrollShare"
			detail.tooltip_text=str(summary_row["tip"])
			AgeUI.chip(info,person,int(c.get("day",1)),ui.ui_language,BLUE,11)
			var stats:=Design.row(line,Design.width(ui)>=760.0,7)
			stats.size_flags_stretch_ratio=1.75
			if summary_row.has("ovr"): _metric(stats,"ОВЕРАЛЛ","%.0f"%float(summary_row["ovr"]),summary_row["ink"],21)
			_metric(stats,"В НЕДЕЛЮ",_money(daily*7),GOLD,21)
			_metric(stats,"ФОРМА","%.2f"%float(deal.get("form",1.0)),BLUE,21)
			_metric(stats,"КОНТРАКТ","День %d"%int(deal.get("end",0)) if deal.has("end") else "—",INK,21)
		if visible.is_empty():
			_text(rows,"Игроки не найдены. Измени запрос или фильтр.",14,MUTED,false,true)
	search.text_changed.connect(func(value: String):
		ui.set_meta("market_roster_search",value)
		render.call())
	status.item_selected.connect(func(index: int):
		ui.set_meta("market_roster_status",index)
		render.call())
	sort.item_selected.connect(func(index: int):
		ui.set_meta("market_roster_sort",index)
		render.call())
	render.call()

static func _kind_label(ui,kind: String) -> String:
	return {"TRANSFER":"Трансфер","SIGN":"Подписание","RELEASE":"Уход","RENEW":"Продление"}.get(kind,ui._t(kind))

static func _news(ui,parent: Control,events: Array) -> void:
	var card:=_surface(parent,BLUE,10)
	card.name="CyberMarketNews"
	if events.is_empty():
		const Notice=preload("res://scripts/workspace_notice.gd")
		var blank:=Notice.show_in(card,"faceit/profile.webp",BLUE,"Трансферов пока нет","Здесь появятся подписания, переходы и продления контрактов.",385)
		Notice.action(blank,"Рейтинг клубов",BLUE,Callable(ui,"_open_career_page").bind("CLUBS"))
		return
	_text(card,"ТРАНСФЕРНЫЙ ЦЕНТР",22,INK,true)
	_text(card,"Сохранённые переходы · сначала новые",13,MUTED)
	var filters:=Design.row(card,true,6)
	var query:=LineEdit.new()
	query.placeholder_text="Игрок или клуб…"
	query.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filters.add_child(query)
	var kind:=OptionButton.new()
	kind.custom_minimum_size.x=132
	var types:=["","TRANSFER","SIGN","RELEASE","RENEW"]
	for label in ["Все события","Трансферы","Подписания","Уходы","Продления"]: kind.add_item(label)
	filters.add_child(kind)
	var wide:=Design.width(ui)>=1170
	var sides:=Design.Portal.split(card,wide,1.95)
	var rows:=Layout.bounded_list(sides[0],clampf(Layout.workspace_size(ui).y*0.57,400,700),"MarketNewsList")
	var detail:=Design.Portal.section(ui,sides[1],"Карточка перехода")
	var chosen:={"record":{}}
	var records: Array=[]
	for event in events:
		if not event is Dictionary: continue
		var person:=World.profile(ui.career,str(event.get("id","")))
		records.append({"event":event,"name":str(person.get("name",event.get("id","")))})
	var render:=func():
		for child in rows.get_children(): rows.remove_child(child); child.queue_free()
		var needle:=query.text.strip_edges().to_lower()
		var count:=0
		var first: Dictionary={}
		var found:=false
		for record in records:
			var e: Dictionary=record["event"]
			var origin:=str(e.get("from",""))
			var destination:=str(e.get("to",""))
			var event_kind:=str(e.get("kind",""))
			if kind.selected>0 and event_kind!=types[kind.selected]: continue
			if not needle.is_empty() and not (str(record["name"])+" "+origin+" "+destination+" "+_club_name(ui,origin)+" "+_club_name(ui,destination)).to_lower().contains(needle): continue
			if first.is_empty(): first=record
			if is_same(record,chosen.record): found=true
			if wide:
				_transfer_slot(ui,rows,record,detail,chosen)
			else:
				_transfer_row(ui,rows,record,detail,chosen,Design.width(ui)>=890)
			count+=1
		_show_transfer(ui,detail,chosen.record if found else first,chosen)
		if count==0: _text(rows,"Нет подходящих событий.",14,MUTED,false,true)
	var delay:=Timer.new()
	delay.one_shot=true
	delay.wait_time=0.16
	card.add_child(delay)
	delay.timeout.connect(render)
	query.text_changed.connect(func(_value: String): delay.start())
	kind.item_selected.connect(func(_index: int):
		delay.stop()
		render.call())
	render.call()

static func _transfer_row(ui,parent: Control,record: Dictionary,detail: VBoxContainer,chosen: Dictionary,horizontal_path: bool) -> Control:
	var e: Dictionary=record["event"]
	var origin:=str(e.get("from",""))
	var destination:=str(e.get("to",""))
	var event_kind:=str(e.get("kind",""))
	var tile:=_surface(parent,GREEN if event_kind=="SIGN" else GOLD if event_kind=="TRANSFER" else BLUE,7)
	var top:=Design.row(tile,true,12)
	var id:=str(e.get("id",""))
	Design.Portal.picture(top,Design.Portal.portrait(ui,id),64,64)
	var info:=Design.column(top,0.75)
	var nick: Button=ui._nickname_button(id,str(record.name),17,INK)
	info.add_child(nick)
	_text(info,_kind_label(ui,event_kind),13,GOLD,true)
	var path:=Design.row(top,horizontal_path,8)
	path.size_flags_stretch_ratio=1.6
	for index in range(2):
		var club:=origin if index==0 else destination
		if index==1: _fixed_text(path,"→",20,BLUE,true)
		if club!="" and club!="FREE": Design.Portal.picture(path,Art.logo(club),32,32,false)
		var label:=_text(path,_club_name(ui,club),16,INK,true)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label.clip_text=true
		label.tooltip_text=label.text
	var pick: Button=ui._button(_money(int(e.get("fee",0)))+"    ›",_show_transfer.bind(ui,detail,record,chosen),false)
	pick.custom_minimum_size.x=125
	pick.add_theme_color_override("font_color",GREEN)
	pick.tooltip_text="Показать переход · "+str(record.name)
	top.add_child(pick)
	_fixed_text(top,preload("res://scripts/career_calendar.gd").date_text(int(e.get("day",1))),14,MUTED)
	return tile.get_parent() as Control

# Wide cards have a 64px image and 7px vertical padding on either side.
# Placeholders let the standard variable-height pager choose pages before
# loading portraits, logos and buttons. A mounted row can increase the
# recorded height if its actual theme requires more room.
static func _sync_transfer_holder(holder: MarginContainer,build: Callable) -> void:
	if not holder.visible:
		for child in holder.get_children():
			holder.remove_child(child)
			child.queue_free()
		return
	if not holder.is_visible_in_tree() or holder.get_child_count()!=0: return
	var row: Control=build.call()
	holder.custom_minimum_size.y=maxf(holder.custom_minimum_size.y,row.get_combined_minimum_size().y)

static func _transfer_slot(ui,rows: VBoxContainer,record: Dictionary,detail: VBoxContainer,chosen: Dictionary) -> void:
	var holder:=MarginContainer.new()
	holder.custom_minimum_size.y=78.0
	holder.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	holder.hide()
	var build:=_transfer_row.bind(ui,holder,record,detail,chosen,true)
	holder.visibility_changed.connect(_sync_transfer_holder.bind(holder,build))
	rows.add_child(holder)

static func _show_transfer(ui,detail: VBoxContainer,record: Dictionary,chosen: Dictionary) -> void:
	for child in detail.get_children():
		detail.remove_child(child)
		child.queue_free()
	chosen.record=record
	if record.is_empty():
		_text(detail,"Здесь появятся данные о переходе.",16,MUTED,false,true)
		return
	var e: Dictionary=record.event
	var id:=str(e.get("id",""))
	var head:=Design.row(detail,true,16)
	Design.Portal.picture(head,Design.Portal.portrait(ui,id),154,154)
	var info:=Design.column(head)
	_text(info,record.name,25,INK,true,true)
	_text(info,_kind_label(ui,str(e.get("kind",""))),15,BLUE,true,true)
	_text(info,_money(int(e.get("fee",0))),25,GREEN,true,true)
	for entry in [["Прежний клуб","from"],["Новый клуб","to"]]:
		Design.Portal.pair(ui,detail,entry[0],_club_name(ui,str(e.get(entry[1],""))))
	Design.Portal.pair(ui,detail,"Дата перехода",preload("res://scripts/career_calendar.gd").date_text(int(e.get("day",1))))
	var terms: Dictionary=e.get("agreement",{})
	if not terms.is_empty():
		var reasons:={"EXPIRING":"Заканчивался контракт","ROTATION":"Мало игровой практики","PROMOTION":"Переход в дивизион выше","UPGRADE":"Усиление состава"}
		Design.Portal.pair(ui,detail,"Причина",str(reasons.get(terms.reason,"Переход")))
		Design.Portal.pair(ui,detail,"Роль и срок","%s  ·  %d дн."%[terms.role,int(terms.duration)])
		Design.Portal.pair(ui,detail,"В день","%s  →  %s"%[_money(int(terms.previous_daily)),_money(int(terms.daily))])
		if terms.counter:
			Design.Portal.pair(ui,detail,"После переговоров","Первое предложение "+_money(int(terms.initial_bid)))
	if not id.is_empty():
		detail.add_child(ui._profile_button(id,"Открыть профиль игрока   →",30,180))
	if Design.Portal.Motion.enabled(ui): Design.Portal.Motion.reveal(detail)

# The report is a dated observation, not a live reveal of hidden potential.
static func _feature_header(ui,parent: Control,kind: String,kicker: String,title: String,accent: Color) -> void:
	var line:=Design.row(parent,true,8)
	var text:=Design.column(line)
	text.add_theme_constant_override("separation",2)
	_text(text,kicker,11,accent,true,true)
	_text(text,title,19,INK,true,true)
	if Design.width(ui)>=900.0:
		var art:=TextureRect.new()
		art.texture=VisualKit.texture(kind,true)
		art.custom_minimum_size=Vector2(70,52)
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		line.add_child(art)

static func _academy_stat(parent: Control,title: String,value: String) -> void:
	var tile:=_surface(parent,GREEN,6,"ACADEMY")
	tile.add_theme_constant_override("separation",1)
	_text(tile,title,11,MUTED,true,true)
	_text(tile,value,22,GREEN,true,true)

static func _scouting(ui,parent: Control,b: Dictionary,day: int) -> void:
	var c: Dictionary=ui.career
	var market: Dictionary=c.get("club_market",{})
	var report: Dictionary=market.get("scouting_v1",{})
	var index:=Market._profile_index(c)
	var assigned: Dictionary={}
	for club in market.get("clubs",{}).values():
		for deal in club.get("roster",[]): assigned[str(deal["id"])]=true
	var panel:=_surface(parent,BLUE,10,"SCOUTING")
	panel.name="ClubSuccessionPanel"
	_feature_header(ui,panel,"SCOUTING","SCOUT / 01","СКАУТИНГ · ПЛАН СМЕНЫ ПОКОЛЕНИЙ",BLUE)
	var staff:=preload("res://scripts/club_scout_staff.gd").for_club(str(b.get("tag","")))
	if not staff.is_empty():
		var contact:=Design.row(panel,Design.width(ui)>=850.0,8)
		contact.add_child(Art.view(Art.avatar(str(staff["id"])),Vector2(36,36)))
		var person:=_text(contact,"%s  ·  %s"%[staff["name"],staff["job"]],15,INK,true,true)
		person.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var id:=str(staff["id"])
		if not preload("res://scripts/link_faceit_connections.gd")._link_restricted(c,"you",id):
			var profile:=_button(ui,contact,"Скаутинг в LINK",func(): load("res://scripts/club_scout_profile.gd").open(ui,id),Design.VIOLET)
			profile.name="ClubScoutContact"
			profile.tooltip_text="Фокус: "+str(staff["focus"])+". Открыть профиль и написать скауту."
			profile.disabled=profile.disabled or ui.faceit_workspace
	_text(panel,"Наблюдение по реальным матчам. Потенциал и будущий успех неизвестны.",12,MUTED,false,true)
	if report.is_empty():
		_text(panel,"Первый отчёт появится после очередного обзора рынка.",12,MUTED,false,true)
	else:
		_text(panel,"Последний обзор: %d дн. назад · минимум 8 недавних матчей"%maxi(0,day-int(report.get("day",day))),12,BLUE)
	var academy: Dictionary=b.get("academy_v1",{}) if b.get("academy_v1") is Dictionary else {}
	var course_panel:=_surface(panel,GREEN,10,"ACADEMY")
	course_panel.name="ClubAcademyPanel"
	_feature_header(ui,course_panel,"ACADEMY","ACADEMY / DEVELOPMENT","Индивидуальная подготовка",GREEN)
	var trainee: Dictionary=index.get(str(academy.get("id","")),{})
	var course: Dictionary={}
	var pending: Dictionary={}
	if Academy.matches(academy,trainee,str(b.get("tag",""))):
		pending=Academy.pending_or_active(trainee,day)
		course=Academy.active(trainee,day)
	if course.is_empty():
		if not pending.is_empty():
			var line:=Design.row(course_panel,Design.width(ui)>=850.0,6)
			line.add_child(ui._nickname_button(str(trainee["id"]),str(trainee["name"]),14,INK))
			_fixed_text(line,Roles.title(str(pending["role"]),ui.ui_language=="ru"),13,GREEN,true)
			_text(course_panel,"Начало: следующий игровой день · оплачено %s"%_money(int(pending.get("cost",0))),12,BLUE,false,true)
		else: _text(course_panel,"Нет действующего курса. Набор на еженедельном обзоре рынка.",12,MUTED,false,true)
	else:
		var line:=Design.row(course_panel,Design.width(ui)>=850.0,6)
		line.add_child(ui._nickname_button(str(trainee["id"]),str(trainee["name"]),14,INK))
		_fixed_text(line,Roles.title(str(course["role"]),ui.ui_language=="ru"),13,GREEN,true)
		_fixed_text(line,"%d дн. осталось"%maxi(0,int(course["until"])-day),12,BLUE,true)
		var duration:=maxi(1,int(course["until"])-int(course["start"]))
		var elapsed:=clampi(day-int(course["start"]),0,duration)
		_text(course_panel,"КУРС · %d / %d ДНЕЙ"%[elapsed,duration],12,GREEN,true)
		var bar:=ProgressBar.new()
		bar.max_value=duration
		bar.value=elapsed
		bar.show_percentage=false
		bar.custom_minimum_size.y=8
		bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
		bar.add_theme_stylebox_override("background",Layout.surface(Color("#11251f"),Color("#315945"),4))
		bar.add_theme_stylebox_override("fill",Layout.surface(GREEN,GREEN,4))
		course_panel.add_child(bar)
		var stats:=Design.row(course_panel,Design.width(ui)>=1050.0,5)
		_academy_stat(stats,"ЗАНЯТИЙ",str(course["sessions"]))
		_academy_stat(stats,"ПО РОЛИ",str(course["focus_sessions"]))
		_academy_stat(stats,"МИНУТ",str(course["minutes"]))
		_academy_stat(stats,"ОПЛАЧЕНО",_money(int(course["cost"])))
		_text(course_panel,"Курс не гарантирует контракт и не добавляет тренировочное время.",12,MUTED,false,true)
	var last: Variant=b.get("academy_last_report_v1")
	if last is Dictionary and last.has("closed_day"):
		var result:=_surface(course_panel,GREEN,8,"ACADEMY")
		_text(result,"ПОСЛЕДНИЙ ЗАВЕРШЁННЫЙ КУРС",12,BLUE,true)
		var statuses: Dictionary={"ENDED":"Срок окончен","SIGNED":"Подписан контракт","RETIRED":"Карьера завершена","CANCELLED":"Курс отменён"}
		_text(result,"%s · %s · %s"%[str(last.get("name","")),Roles.title(str(last.get("role","")),ui.ui_language=="ru"),str(statuses.get(last.get("outcome",""),"Курс закрыт"))],13,INK,true,true)
		_text(result,"Занятий: %d · целевых: %d · минут: %d · расходы %s"%[int(last.get("sessions",0)),int(last.get("focus_sessions",0)),int(last.get("minutes",0)),_money(int(last.get("cost",0)))],12,MUTED,false,true)
		if last.has("elo_start") and last.has("elo_end"):
			var delta:=int(last["elo_end"])-int(last["elo_start"])
			_text(result,"ELO: %d → %d (%+d) · наблюдение, не оценка эффекта курса"%[int(last["elo_start"]),int(last["elo_end"]),delta],12,GREEN if delta>0 else MUTED,false,true)
		if not str(last.get("signed_club","")).is_empty(): _text(result,"Контракт: "+_club_name(ui,str(last["signed_club"])),12,BLUE,false,true)
	# This weekly overview is not the club's private shortlist. Do not join
	# cached names, ratings or profile links to a new account by person ID.
	var board: Dictionary=report.get("boards",{}).get(str(b.get("tier",0)),{})
	var slots: Array=[]
	var controls:=Design.row(panel,Design.width(ui)>=1000.0,6)
	controls.hide()
	var labels: Dictionary={"VACANT":"Вакансия","EXPIRING":"Контракт истекает","VETERAN":"Возрастной риск","NO_BACKUP":"Нет дублёра","COVERED":"Есть дублёр"}
	for row in Scout.succession(b.get("roster",[]),index,day):
		var role:=str(row["role"])
		var risk:=str(row["risk"])
		var risk_tile:=_surface(panel,Roles.ink(role),6,"SCOUTING")
		var strip:=Design.row(risk_tile,Design.width(ui)>=1000.0,6)
		var role_text:=_fixed_text(strip,Roles.title(role,ui.ui_language=="ru"),13,Roles.ink(role),true)
		role_text.custom_minimum_size.x=165
		var status:=_fixed_text(strip,str(labels.get(risk,risk)),12,GREEN if risk=="COVERED" else GOLD,true)
		status.custom_minimum_size.x=190
		var available: Array=[]
		for candidate in board.get(role,[]):
			if not candidate is Dictionary or not candidate.get("id") is String: continue
			var id:=str(candidate["id"])
			if assigned.has(id) or not index.has(id) or index[id].has("retired_day"): continue
			available.append(candidate)
			if available.size()>=Scout.MAX_PER_ROLE: break
		if available.is_empty():
			_text(strip,"Нет кандидатов в отчёте",12,MUTED,false,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
			continue
		var results:=Design.row(strip,Design.width(ui)>=1000.0,6)
		results.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_fixed_text(results,"Кандидатов в обзоре: %d"%available.size(),13,BLUE)
		slots.append([results,available])
	if slots.is_empty(): return
	controls.show()
	var help:=_text(controls,"В общем обзоре видны только открытые профили. Закрытые и старые записи без подтверждения входят в число кандидатов без имён.",12,MUTED,false,true)
	help.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	# Only an explicit lookup builds the current visibility snapshot once
	# for all five roles. Never retain the snapshot for a later click.
	var reveal_profiles:=func():
		if not is_instance_valid(ui) or not is_same(ui.career,c): return
		var current:=is_same(c.get("club_market",{}).get("scouting_v1"),report)
		var context:=ClubBadge.ui_context(c) if current else {}
		if not current: help.text="Уже вышел новый обзор. Открой раздел заново."
		for slot in slots:
			var results: Control=slot[0]
			for child in results.get_children():
				results.remove_child(child)
				child.queue_free()
			if not current: continue
			var visible_count:=0
			for candidate in slot[1]:
				var id:=str(candidate["id"])
				var mark:=str(candidate.get("scout_public_mark_v1",""))
				var author:=_board_author(c,id,mark,context)
				if author.is_empty(): continue
				var title:=str(author["name"])
				var nick:=_button(ui,results,title,_open_board_profile.bind(ui,c,id,mark,title),BLUE)
				nick.tooltip_text=title+" · Профиль LINK"
				if Scout.Review._integer(candidate.get("elo")) and int(candidate["elo"])>=0:
					nick.tooltip_text+="\nНа дату обзора: %d ELO"%int(candidate["elo"])
				if Scout.Review._integer(candidate.get("confirmed_ranked")) and int(candidate["confirmed_ranked"])>0:
					nick.tooltip_text+=" · подтверждённых карт FACEIT: %d"%int(candidate["confirmed_ranked"])
				visible_count+=1
			var hidden:=int(slot[1].size())-visible_count
			if hidden>0: _text(results,"Без ссылки: %d"%hidden,12,MUTED,false,true)
	var reveal:=_button(ui,controls,"Показать открытые профили",reveal_profiles,BLUE)
	reveal.custom_minimum_size.x=208

static func _board_author(c: Dictionary,id: String,mark: String,context: Dictionary) -> Dictionary:
	if mark.is_empty() or context["verification"].is_empty() or context["affiliations"].has(id): return {}
	var person:=World.RosterLookup.active(c.get("faceit_players",[]),id)
	if Scout.public_mark(person)!=mark: return {}
	return load("res://scripts/link_people.gd")._public_author(c,person,context["verification"])

static func _open_board_profile(ui,c: Dictionary,id: String,mark: String,title: String) -> void:
	if not is_instance_valid(ui) or not is_same(c,ui.career): return
	var author:=_board_author(c,id,mark,ClubBadge.ui_context(c))
	if author.is_empty() or author.get("name")!=title: return
	ui._open_link_identity(id)

const AGENT_PAGE_SIZE:=6

static func _agent_entry(p: Dictionary) -> Dictionary:
	# Only the data this list already reveals participates in ordering.
	# Keep the original transient player reference for the existing age chip.
	var name:=str(p.get("name",""))
	return {"id":str(p.get("id","")),"name":name,"query":name.to_lower(),
		"role":str(p.get("preferred_role","")),"elo":int(p.get("elo",-1)),"player":p}

static func _agent_before(a: Dictionary,b: Dictionary,by_name: bool) -> bool:
	if not by_name and a["elo"]!=b["elo"]: return int(a["elo"])>int(b["elo"])
	if a["query"]!=b["query"]: return str(a["query"])<str(b["query"])
	return str(a["id"])<str(b["id"])

static func _agents(ui,parent: Control,free: Array) -> void:
	var card:=_surface(parent,Design.VIOLET,10)
	card.name="MarketFreeAgents"
	_text(card,"БАЗА СВОБОДНЫХ АГЕНТОВ",22,INK,true)
	var filters:=Design.row(card,Design.width(ui)>=620.0,6)
	var preferences: Dictionary=ui.get_meta("market_agents_view",{})
	var search:=LineEdit.new()
	search.name="MarketAgentQuery"
	search.custom_minimum_size.y=40
	search.placeholder_text="Найти по нику…"
	search.text=str(preferences.get("query",""))
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filters.add_child(search)
	var role:=OptionButton.new()
	role.name="MarketAgentRole"
	role.custom_minimum_size=Vector2(210,40)
	role.add_item("Все роли")
	for id in Roles.ROLES: role.add_item(Roles.title(id,ui.ui_language=="ru"))
	role.select(clampi(int(preferences.get("role",0)),0,role.item_count-1))
	filters.add_child(role)
	var sort:=OptionButton.new()
	sort.name="MarketAgentSort"
	sort.custom_minimum_size=Vector2(150,40)
	sort.add_item("По ELO")
	sort.add_item("По нику")
	sort.select(clampi(int(preferences.get("sort",0)),0,sort.item_count-1))
	filters.add_child(sort)
	# One page of real controls instead of a 20-row list paged a second time.
	var rows:=Design.column(card)
	rows.name="MarketAgentsList"
	rows.add_theme_constant_override("separation",5)
	var pager:=Design.row(card,true,6)
	var view:={"page":int(preferences.get("page",0)),"entries":[]}
	var prev:=_button(ui,pager,"‹ Назад",func(): view["page"]-=1; card.get_meta("agent_render").call())
	prev.name="MarketAgentPrevious"
	var summary:=_fixed_text(pager,"",13,MUTED,true)
	summary.name="MarketAgentCounter"
	summary.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var next:=_button(ui,pager,"Далее ›",func(): view["page"]+=1; card.get_meta("agent_render").call())
	next.name="MarketAgentNext"
	for arrow in [prev,next]:
		arrow.size_flags_horizontal=Control.SIZE_FILL
		arrow.custom_minimum_size=Vector2(126,40)
	var entries:Array=[]
	for p in free: entries.append(_agent_entry(p))
	var orders:={}
	var render:=func():
		var focused:=ui.get_viewport().gui_get_focus_owner() as Control
		for child in rows.get_children(): rows.remove_child(child); child.queue_free()
		var found: Array=view["entries"]
		var pages:=maxi(1,ceili(float(found.size())/AGENT_PAGE_SIZE))
		var page:=clampi(int(view["page"]),0,pages-1)
		view["page"]=page
		summary.text="Игроков: %d · страница %d / %d"%[found.size(),page+1,pages]
		ui.set_meta("market_agents_view",{"query":search.text,"role":role.selected,"sort":sort.selected,"page":page})
		prev.disabled=page==0
		next.disabled=page>=pages-1
		prev.tooltip_text="Первая страница" if prev.disabled else "Предыдущая страница"
		next.tooltip_text="Последняя страница" if next.disabled else "Следующая страница"
		for entry in found.slice(page*AGENT_PAGE_SIZE,(page+1)*AGENT_PAGE_SIZE):
			var key:=str(entry["role"])
			var id:=str(entry["id"])
			var tile:=_surface(rows,Roles.ink(key),6)
			var line:=Design.row(tile,true,8)
			line.add_child(Art.view(Art.account_avatar(ui.career,id),Vector2(32,32)))
			var nick: Button=ui._nickname_button(id,str(entry["name"]),15,INK)
			line.add_child(nick)
			AgeUI.chip(line,entry["player"],int(ui.career.get("day",1)),ui.ui_language,BLUE,11)
			var role_label:=_fixed_text(line,Roles.title(key,ui.ui_language=="ru"),13,Roles.ink(key),true)
			role_label.custom_minimum_size.x=165
			var elo:=_fixed_text(line,"%d ELO"%int(entry["elo"]) if int(entry["elo"])>=0 else "ELO —",15,BLUE,true)
			elo.custom_minimum_size.x=104
			elo.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		if found.is_empty(): _text(rows,"Нет подходящих игроков.",14,MUTED,false,true)
		if focused==prev and prev.disabled and not next.disabled: next.grab_focus()
		if focused==next and next.disabled and not prev.disabled: prev.grab_focus()
	card.set_meta("agent_render",render)
	var filter:=func(reset_page: bool):
		var index:=sort.selected
		if not orders.has(index):
			var ordered:=entries.duplicate()
			ordered.sort_custom(_agent_before.bind(index==1))
			orders[index]=ordered
		var needle:=search.text.strip_edges().to_lower()
		var role_key:=str(Roles.ROLES[role.selected-1]) if role.selected>0 else ""
		var result:Array=[]
		for entry in orders[index]:
			if not needle.is_empty() and not str(entry["query"]).contains(needle): continue
			if not role_key.is_empty() and entry["role"]!=role_key: continue
			result.append(entry)
		view["entries"]=result
		if reset_page: view["page"]=0
		render.call()
	search.text_changed.connect(func(_value: String): filter.call(true))
	role.item_selected.connect(func(_index: int): filter.call(true))
	sort.item_selected.connect(func(_index: int): filter.call(true))
	filter.call(false)

static func build(ui) -> void:
	var c: Dictionary=ui.career
	var s:=Market.state(c)
	Design.Portal.heading(ui.page_container,"Рынок клубов",Design.width(ui)<1500)
	var tabs: HFlowContainer=ui._section_bar("CLUB_MARKET",[["FINANCE","Финансы","Finances"],["ROSTER","Состав","Roster"],["NEWS","Трансферы","Transfer news"],["AGENTS","Свободные агенты","Free agents"]],"FINANCE")
	for button in tabs.get_children():
		if button is Button:
			button.custom_minimum_size=Vector2(146,54)
			button.add_theme_font_size_override("font_size",20)
	var finances: VBoxContainer=ui._section_content("FINANCE")
	var squad: VBoxContainer=ui._section_content("ROSTER")
	var headlines: VBoxContainer=ui._section_content("NEWS")
	var agents_page: VBoxContainer=ui._section_content("AGENTS")
	var tags: Array=s["clubs"].keys()
	tags.sort_custom(func(a,b): return int(s["clubs"][a]["tier"])>int(s["clubs"][b]["tier"]) if int(s["clubs"][a]["tier"])!=int(s["clubs"][b]["tier"]) else _club_name(ui,str(a)).nocasecmp_to(_club_name(ui,str(b)))<0)
	if tags.is_empty():
		_text(finances,"Нет доступных клубов",14,MUTED)
		ui._finish_sections("FINANCE")
		return
	var tag:=str(ui.get_meta("market_selected_club",str(tags[0])))
	if not tag in tags: tag=str(tags[0])
	var wide:=Design.width(ui)>=1050.0
	for section in [finances,squad]:
		section.set_meta("build_market",_club_page.bind(ui,section,tags,s["clubs"],tag,wide,section==finances))
	headlines.set_meta("build_market",_news.bind(ui,headlines,s["news"]))
	agents_page.set_meta("build_market",func(): _agents(ui,agents_page,Market.free_agents(c,false)))
	ui._finish_sections("FINANCE")


static func _club_page(ui,section: Control,tags: Array,clubs: Dictionary,tag: String,wide: bool,finance: bool) -> void:
	var split:=Design.row(section,wide,22)
	_directory(ui,split,tags,clubs,tag,wide)
	var content:=Design.column(split)
	if finance: _finance(ui,content,clubs[tag],tag)
	else: _roster(ui,content,clubs[tag],tag)

static func _loc(_ui,_en: String,ru: String) -> String:
	return ru
