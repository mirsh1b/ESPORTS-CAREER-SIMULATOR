extends RefCounted
const ClubBadge = preload("res://scripts/professional_club_badge.gd")

const ClubNames = preload("res://scripts/game_data.gd")

const Cups = preload("res://scripts/tournaments.gd")
const HLTVScene = preload("res://scripts/hltv_scene_ui.gd")
const Market = preload("res://scripts/club_market.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Contract = preload("res://scripts/career_contract_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Art = preload("res://scripts/visual_assets.gd")
const TeamBackdrops = preload("res://scripts/team_backdrops.gd")
const D = preload("res://scripts/cyber_design.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Meetings = preload("res://scripts/hltv_teams/meetings.gd")
const Sheet = preload("res://scripts/hltv_statistics/profile_sheet.gd")
const Life = preload("res://scripts/team_life.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const TournamentResult = preload("res://scripts/tournament_result_ui.gd")
const EventSnapshot = preload("res://scripts/news_event_snapshot.gd")
const AMBER := Color("#ffc36b")
const ICE := Color("#9ad5ee")
const INK := Color("#edf4fb")
const NIGHT := Color("#26333f")
static var _display_font: SystemFont

# Compact, self-contained club surfaces; existing shared page theme remains
# unchanged. No animation or image requests are necessary to display them.
class AccentArt extends Control:
	var tint: Color=Color("#d7b87a")
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var w:=size.x
		var h:=size.y
		if w<=0.0 or h<=0.0: return
		for i in range(3):
			var x:=w*(0.78+float(i)*0.07)
			var color:=tint
			color.a=0.045+float(i)*0.012
			draw_colored_polygon(PackedVector2Array([Vector2(x,0),Vector2(x+w*0.055,0),Vector2(x-h*0.42+w*0.055,h),Vector2(x-h*0.42,h)]),color)
		draw_line(Vector2(8,h-1),Vector2(minf(w-8,90),h-1),Color(tint,0.65),2.0,true)

static func card(parent: Control,tint: Color,fill: Color=NIGHT,padding: int=8) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.clip_contents=true
	var skin:=UI.surface(fill,Color("#394957"),2)
	skin.border_width_left=2
	skin.content_margin_left=padding
	skin.content_margin_right=padding
	skin.content_margin_top=padding
	skin.content_margin_bottom=padding
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	var art:=AccentArt.new()
	art.tint=tint
	panel.add_child(art)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",5)
	panel.add_child(body)
	return body

static func caption(parent: Control,value: String,px: int=13,tint: Color=INK,strong: bool=false,wrap: bool=false) -> Label:
	var item:=Label.new()
	item.text=value
	item.add_theme_font_size_override("font_size",px)
	item.add_theme_color_override("font_color",tint)
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if strong:
		if _display_font==null:
			_display_font=SystemFont.new()
			_display_font.font_names=PackedStringArray(["Segoe UI","Noto Sans","DejaVu Sans"])
			_display_font.font_weight=700
		item.add_theme_font_override("font",_display_font)
	if wrap: item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	else:
		item.clip_text=true
		item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		item.tooltip_text=value
		item.mouse_filter=Control.MOUSE_FILTER_PASS
	parent.add_child(item)
	return item

static func stat(parent: Control,title: String,value: String,tint: Color,compact: bool=false) -> void:
	var box:=card(parent,tint,Color("#172737").lerp(tint,0.065),5)
	box.add_theme_constant_override("separation",1)
	var label:=caption(box,title,10 if compact else 11,D.MUTED)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var number:=caption(box,value,19 if compact else 23,tint,true)
	number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	number.custom_minimum_size.x=44

static func set_tab(ui,index: int) -> void:
	ui.set_meta("ClubHubView",index)
	ui._show_page("CLUBS")
	if is_instance_valid(ui.page_scroll): ui.page_scroll.set_deferred("scroll_vertical",0)

static func open_stats(ui,tag: String,player: String="",serial: int=0) -> void:
	if ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting: return
	ui.set_meta("hltv_pending_club_stats",{"club":tag,"player":player,"serial":serial,"tab":int(ui.get_meta("ClubHubView",0))})
	ui._open_career_page("PRO_STATS")
	if ui.has_meta("hltv_pending_club_stats"): ui.remove_meta("hltv_pending_club_stats")

static func _club_header(ui,parent: Control,selected: Dictionary,finance: Dictionary,signed: bool,recent: Array) -> void:
	var tag:=str(selected.tag)
	var metrics:=[
		["Очки",str(int(selected.points)),ICE],
		["Трофеи",str(int(selected.titles)),AMBER],
		["Победы / серии","%d / %d"%[selected.wins,selected.series],INK],
		["Призовые","$%d"%int(selected.prize),D.GREEN],
	]
	var identity:=Sheet.hero(ui,parent,Art.logo(tag),recent,metrics)
	identity.name="ClubHubHero"
	var top:=Sheet.row(identity,16)
	Sheet.text(top,str(selected.name),36,INK,true)
	Sheet.text(top,str(selected.tier)+"    /    №%d в мире"%int(selected.rank),19,ICE,true)
	if signed: Sheet.text(top,"Ваш клуб",17,D.GREEN,true)
	Sheet.text(identity,"Рейтинг %d    ·    Контракты: %d    ·    Касса: $%d"%[selected.rating,finance.get("roster",[]).size()+int(signed),int(finance.get("cash",0))],17,Color("#c1d5e9"))

static func _club_overview(ui,parent: Control,tag: String,starters: Array,recent: Array) -> void:
	var sides:=Sheet.Portal.split(parent,D.width(ui)>=1740,1.39)
	var player:=func(id: String,_nickname: String): open_stats(ui,tag,id)
	var result:=func(serial: int): open_stats(ui,tag,"",serial)
	Sheet.roster(ui,sides[0],tag,starters,player,true)
	var form:=Meetings.new()
	form.custom_minimum_size.y=380
	form.size_flags_vertical=Control.SIZE_EXPAND_FILL
	sides[1].add_child(form)
	form.setup(recent,result)

static func overview_life(ui,parent: Control,tag: String,signed: bool,compact: bool) -> void:
	var wide:=D.width(ui)>=790.0
	var split:=D.row(parent,wide,8)
	var schedule:=Sheet.card(split,18) if ui.active_page=="CLUBS" else card(split,D.GREEN,Color("#13232e"),8)
	schedule.name="TeamLifePanel"
	schedule.get_parent().size_flags_stretch_ratio=1.5
	var title:=D.row(schedule,true,6)
	var heading:=caption(title,"Расписание команды",17 if compact else 20,INK,true)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var more: Button=ui._button("Подробнее →",Callable(ui,"_open_club_page").bind(tag,5) if ui.active_page=="ROSTER" else set_tab.bind(ui,5),false)
	more.custom_minimum_size=Vector2(90,26)
	more.name="ClubScheduleDetails"
	D.action(more,false,D.GREEN)
	title.add_child(more)
	var week:=D.row(schedule,false,5)
	var appointments:=Life.day_sessions(ui.career,tag,int(ui.career["day"]))
	if appointments.is_empty(): caption(week,"Сегодня нет командных занятий",12,D.MUTED,false,true)
	for slot in appointments:
		var tint:=ICE if slot["kind"]=="SCRIM" else D.GREEN
		var heading_text:=Life.focus_label(slot,ui.ui_language=="ru")
		var at:=int(slot.get("start",Life.TIME))
		var duration:=int(slot.get("duration",90))
		var timing:=Calendar.clock_text(at)+" — "+Calendar.clock_text(at+duration)
		if slot["kind"]=="SCRIM": timing+=" · план"
		if bool(slot.get("done",false)): timing+=" · старт обработан"
		var entry: Button=ui._button(heading_text+"\n"+timing,Callable(ui,"_open_club_page").bind(tag,5) if ui.active_page=="ROSTER" else set_tab.bind(ui,5),false)
		entry.name="ClubScheduleSession_"+str(at)
		entry.custom_minimum_size=Vector2(145,52)
		entry.alignment=HORIZONTAL_ALIGNMENT_LEFT
		entry.add_theme_font_size_override("font_size",12)
		entry.tooltip_text="Открыть подробное расписание и протоколы команды"
		TeamBackdrops.button(entry,tag)
		week.add_child(entry)
	var stats:=Life.summary(ui.career,tag)
	var counters:=D.row(schedule,true,5)
	stat(counters,"Тренировки",str(stats.get("training",0)),D.GREEN,true)
	stat(counters,"Пракки",str(stats.get("scrims",0)),ICE,true)
	stat(counters,"Пропуски",str(stats.get("missed",0)),AMBER,true)
	caption(schedule,"План меняется с календарём. Прак может затянуться; официальные матчи в приоритете.",11,D.MUTED,false,true)
	var status:=Sheet.card(split,18) if ui.active_page=="CLUBS" else card(split,ICE,Color("#142331"),8)
	status.name="ClubOverviewEvents"
	caption(status,"События клуба",17 if compact else 20,INK,true)
	var appointment:=Life.appointment(ui.career,tag,int(ui.career["day"]))
	if not appointment.is_empty():
		var training:=str(appointment.get("kind",""))=="TRAIN"
		caption(status,"Сегодня · "+Calendar.clock_text(int(appointment.get("start",Life.TIME)))+" · "+Life.focus_label(appointment,ui.ui_language=="ru"),13,D.GREEN,true,true)
		if signed: caption(status,"Оставь %d энергии"%(Calendar.TRAIN_ENERGY if training else Calendar.MATCH_ENERGY),11,AMBER)
		for t in appointment.get("teams",[]):
			if str(t.get("key",""))!=tag:
				caption(status,"Соперник: "+str(t.get("key","")),12,ICE,false,true)
				break
	events(ui,status,tag,false,true)
	var history: Button=ui._button("История турниров →",Callable(ui,"_open_club_page").bind(tag,3) if ui.active_page=="ROSTER" else set_tab.bind(ui,3),false)
	history.name="ClubOverviewHistory"
	history.custom_minimum_size=Vector2(0,27)
	D.action(history,false,ICE)
	status.add_child(history)

static func loc(_ui, ru: String, _en: String) -> String:
	return ru

static func line(ui, parent: Control, value: String, tint: Color=D.MUTED, size: int=13) -> void:
	var l: Label = ui._label(value,size,tint,false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)

static func choose(ui, tag: String) -> void:
	ui._open_club_page(tag)

static func build(ui) -> void:
	var c: Dictionary = ui.career
	var rankings := Cups.rankings(c)
	var compact: bool = preload("res://scripts/interface_ui.gd").workspace_size(ui).y<700.0
	if not compact and str(ui.get_meta("club_focus_tag","")).is_empty():
		ui._add_page_header("PRO SCENE / CLUB DIRECTORY","Профессиональные команды","Составы, контракты, история и расписание клубов.")
	if rankings.is_empty():
		line(ui,ui.page_container,"Нет доступных команд")
		return
	var wanted := str(ui.get_meta("club_focus_tag",""))
	if wanted.is_empty():
		HLTVScene.ranking_page(ui,ui.page_container,rankings)
		return
	var selected:Dictionary=rankings[0]
	for club in rankings:
		if str(club.tag)==wanted:
			selected=club
			break
	var tag:=str(selected.tag)
	ui.set_meta("club_focus_tag",tag)
	var team:=Pro.team(tag,c)
	var finance:=Market.club(c,tag)
	var contract:=Contract.state(c)
	var signed:=str(contract.contract.get("tag",""))==tag
	var active:=clampi(int(ui.get_meta("ClubHubView",0)),0,5)
	var starters:=Pro.lineup(c,team,signed and int(contract.bench_since)==0) if active in [0,1] and not team.is_empty() else []
	_focused(ui,rankings,selected,finance,contract,starters,active,compact)

# Keep the visual projection separate from club selection and world preparation.
static func _focused(ui,rankings: Array,selected: Dictionary,finance: Dictionary,contract: Dictionary,starters: Array,active: int,compact: bool) -> void:
	var c:Dictionary=ui.career
	var tag:=str(selected.tag)
	var signed:=str(contract.contract.get("tag",""))==tag
	var inset:=MarginContainer.new()
	inset.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for side in ["left","right"]: inset.add_theme_constant_override("margin_"+side,32)
	inset.add_theme_constant_override("margin_top",14)
	ui.page_container.add_child(inset)
	var parent:=Sheet.row(inset,14,false)
	var tags: Array[String] = []
	var toolbar:=Sheet.row(parent,8,D.width(ui)>=860)
	Sheet.button(toolbar,"‹   Рейтинг",Callable(ui,"_open_career_page").bind("CLUBS"))
	var picker := OptionButton.new()
	picker.name = "ClubHubPicker"
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for club in rankings:
		tags.append(str(club["tag"]))
		picker.add_item("#%d · %s · %s"%[club["rank"],club["name"],club["tier"]])
	picker.select(tags.find(tag))
	picker.item_selected.connect(func(i: int): choose(ui,tags[i]))
	picker.add_theme_font_override("font",Sheet.K.BOLD)
	picker.add_theme_font_size_override("font_size",17)
	picker.add_theme_color_override("font_color",INK)
	var pick_style:=Sheet.K.skin(Sheet.K.DARK,Sheet.K.LINE,7)
	pick_style.content_margin_left=15
	picker.add_theme_stylebox_override("normal",pick_style)
	picker.custom_minimum_size.y=42
	toolbar.add_child(picker)
	var i := tags.find(tag)
	Sheet.button(toolbar,"‹",Callable(ui,"_open_club_page").bind(tags[posmod(i-1,tags.size())]),"Предыдущий клуб",23)
	Sheet.button(toolbar,"›",Callable(ui,"_open_club_page").bind(tags[posmod(i+1,tags.size())]),"Следующий клуб",23)
	Sheet.button(toolbar,"Статистика клуба   ↗",open_stats.bind(ui,tag)).name="ClubHubStatsLink"
	Sheet.button(toolbar,"Турниры",Callable(ui,"_show_page").bind("TOURNAMENTS"))
	var brand_accent := TeamBackdrops.accent(tag)
	var recent:=Meetings.recent(HLTVScene.archive_cache(ui),c.get("tournaments",{}),tag)
	_club_header(ui,parent,selected,finance,signed,recent)
	# Only render the selected tab. Navigation expands across the available
	# width on desktop and wraps on narrow layouts without hiding content.
	var tab_nav: Control=null
	if D.width(ui)>=970.0:
		tab_nav=D.row(parent,true,4)
	else:
		var flow:=HFlowContainer.new()
		flow.add_theme_constant_override("h_separation",4)
		flow.add_theme_constant_override("v_separation",4)
		parent.add_child(flow)
		tab_nav=flow
	var labels:=["Обзор","Состав","Финансы","История","Все команды","Расписание"]
	var icons:=["OVERVIEW","ROSTER","CAREER","AWARDS","LADDER","CALENDAR"]
	for n in range(labels.size()):
		var button: Button=ui._button(labels[n],set_tab.bind(ui,n),active==n)
		button.name="ClubHubTab%d"%n
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.custom_minimum_size=Vector2(80,34 if compact else 42)
		button.icon=Art.nav_icon(icons[n],active==n)
		button.expand_icon=true
		button.add_theme_constant_override("icon_max_width",17)
		button.add_theme_font_size_override("font_size",12 if compact else 14)
		D.Portal.tab(button,active==n)
		var tab_skin:=UI.surface(Color("#202b39") if active==n else Color.TRANSPARENT,brand_accent if active==n else Color("#344253"),3)
		tab_skin.set_border_width_all(0)
		tab_skin.border_width_bottom=3 if active==n else 1
		button.add_theme_stylebox_override("normal",tab_skin)
		tab_nav.add_child(button)
	match active:
		0:
			_club_overview(ui,parent,tag,starters,recent)
			overview_life(ui,parent,tag,signed,compact)
		1:
			var card := Sheet.card(parent)
			Sheet.title(card,"Контракты и состав","team")
			# This is a fixed-sized squad, not the global registry. Keep it together.
			var rows:=Sheet.row(card,10,false)
			rows.name="ClubRosterRows"
			if D.width(ui)>=1400:
				var head:=Sheet.row(rows,12)
				Sheet.text(head,"Игрок",16,Sheet.K.MUTED,true,-1)
				Sheet.text(head,"Роль и контракт",16,Sheet.K.MUTED,true,300)
				Sheet.text(head,"FACEIT",16,Sheet.K.MUTED,true,120,Sheet.K.MID)
				var columns:=Sheet.row(head,4)
				columns.size_flags_horizontal=Control.SIZE_SHRINK_END
				Sheet.stat_columns(columns)
			var current:=[]
			for deal in finance.get("roster",[]): current.append({"id":str(deal["id"])})
			if signed: current.append({"id":"you"})
			Sheet.Stint.fill(Sheet.Stint.Periods.new(c),HLTVScene.archive_cache(ui),tag,current)
			var period:={}
			for item in current: period[item.id]=item
			line(ui,card,"Статистика с последнего перехода. Если дата или архив не подтверждены, вместо числа стоит прочерк.",D.MUTED,14)
			var ids := {}
			for p in starters: ids[str(p["id"])]=p
			if signed:
				member(ui,rows,World.profile(c,"you"),contract["contract"],ids.get("you",{}),period.get("you",{}),tag)
			for deal in finance.get("roster",[]):
				var p := World.profile(c,str(deal["id"]))
				if not p.is_empty(): member(ui,rows,p,deal,ids.get(str(deal["id"]),{}),period.get(str(deal["id"]),{}),tag)
			for p in starters:
				if bool(p.get("medical_standin",false)):
					rows.add_child(ui._profile_button(str(p["id"]),str(p["name"])+" · "+"Замена",30,0))
		2:
			var card := Sheet.card(parent)
			Sheet.title(card,"Экономика клуба","market")
			var finance_rows := UI.bounded_list(card,150 if compact else 220,"ClubFinanceRows")
			for pair in [["Касса","cash"],["Спонсоры","sponsor"],["Призовые","prizes"],["Зарплаты","wages"],["Расходы","operations"],["Продажи","transfer_in"],["Покупки","transfer_out"]]:
				line(ui,finance_rows,"%s  ·  $%d"%[pair[0],int(finance.get(pair[1],0))],D.WHITE,14)
			line(ui,card,"Зарплаты в день: $%d"%Market.wage_bill(c,tag),D.GOLD)
			var feed := Sheet.card(parent)
			Sheet.title(feed,"Последние трансферы","market")
			var transfer_rows := UI.bounded_list(feed,105 if compact else 220,"ClubTransferRows")
			var count := 0
			for e in Market.state(c)["news"]:
				if tag not in [str(e.get("from","")),str(e.get("to",""))]: continue
				var p := World.profile(c,str(e.get("id","")))
				var transfer := HBoxContainer.new()
				transfer_rows.add_child(transfer)
				transfer.add_child(ui._nickname_button(str(e.get("id","")),str(p.get("name",e.get("id",""))),14,D.WHITE))
				line(ui,transfer,"%s → %s · $%d"%[e.get("from",""),e.get("to",""),e.get("fee",0)],D.WHITE)
				count+=1
			if count==0: line(ui,transfer_rows,"Трансферов пока нет")
		3:
			var card := Sheet.card(parent)
			Sheet.title(card,"Турнирная история","cup")
			events(ui,UI.bounded_list(card,230 if compact else 380,"ClubHistoryRows"),tag,true)
		4:
			var card := Sheet.card(parent)
			Sheet.title(card,"Рейтинг клубов","list")
			var page_size := 4 if compact else 8
			var pages := maxi(1,ceili(float(rankings.size())/page_size))
			var current := clampi(int(ui.get_meta("club_ranking_page",0)),0,pages-1)
			for club in rankings.slice(current*page_size,(current+1)*page_size):
				var brand := TeamBackdrops.surface(card,str(club["tag"]),4)
				var row := D.row(brand,true,8)
				row.add_child(Art.view(Art.logo(str(club["tag"])),Vector2(34,34)))
				var b: Button = ui._button("#%d  %s · %s"%[club["rank"],club["name"],club["tier"]],Callable(ui,"_open_club_page").bind(str(club["tag"])),false)
				b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				TeamBackdrops.button(b,str(club["tag"]))
				row.add_child(b)
				line(ui,row,str(club["points"]),D.CYAN)
			var nav := D.row(card,true)
			var prev: Button = ui._button("‹",func(): ui.set_meta("club_ranking_page",current-1); ui._show_page("CLUBS"),false)
			prev.disabled=current==0
			nav.add_child(prev)
			line(ui,nav,"%d / %d"%[current+1,pages])
			var next: Button = ui._button("›",func(): ui.set_meta("club_ranking_page",current+1); ui._show_page("CLUBS"),false)
			next.disabled=current>=pages-1
			nav.add_child(next)
		5:
			load("res://scripts/amateur_hub_ui.gd").build_team_life(ui,parent,tag,signed)

static func member(ui,parent: Control,p: Dictionary,deal: Dictionary,assignment: Dictionary,period: Dictionary,tag: String) -> void:
	if p.is_empty(): return
	Sheet.rule(parent)
	var wide:=D.width(ui)>=1400
	var row:=Sheet.row(parent,12,wide)
	var details:=row if wide else Sheet.row(row,12,D.width(ui)>=760)
	var member_link: Button=ui._profile_button(str(p["id"]),str(p["name"]),50,182)
	member_link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	member_link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	member_link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	member_link.add_theme_font_override("font",Sheet.K.BOLD)
	member_link.add_theme_font_size_override("font_size",19)
	member_link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	details.add_child(member_link)
	ClubBadge.attach_current(ui,member_link,str(p["id"]),true)
	var contract:=Sheet.row(details,4,false)
	contract.custom_minimum_size.x=300
	contract.size_flags_horizontal=Control.SIZE_FILL
	var starter:=not assignment.is_empty()
	var roles:=Sheet.RoleLabels.describe(ui.career,str(p.id),assignment if starter else deal,starter)
	Sheet.text(contract,"%s   ·   %s"%["Основа" if starter else "Резерв",roles.heading],17,roles.ink,true)
	if not str(roles.assignment).is_empty():
		Sheet.text(contract,roles.assignment,15,Sheet.K.INK)
	member_link.tooltip_text+="\n"+str(roles.hint)
	var salary:="$%d / нед."%(int(deal.daily)*7) if deal.has("daily") else "—"
	var expiry:=Calendar.date_text(int(deal.end)) if int(deal.get("end",0))>0 else "—"
	Sheet.text(contract,"%.1f OVR   ·   %s   ·   %s"%[Attributes.overall(Attributes.ensure(p.duplicate(true))),salary,expiry],15,Sheet.K.INK,false,-1)
	contract.tooltip_text="Рейтинг игрока, зарплата за неделю и дата окончания контракта"
	HLTVScene.faceit_strip(ui,details,str(p.id),p,false)
	var faceit:=details.get_child(-1) as Button
	faceit.custom_minimum_size=Vector2(120,40)
	faceit.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	faceit.add_theme_font_size_override("font_size",16)
	faceit.add_theme_constant_override("icon_max_width",28)
	if not wide:
		var labels:=Sheet.row(row,4)
		Sheet.stat_columns(labels)
	var stats:=Sheet.button(row,"",open_stats.bind(ui,tag,str(p.id)),"Открыть статистику игрока "+str(p.name))
	stats.name="HLTVPlayerMetrics_"+str(p.id)
	var body:=Sheet.row(stats,4)
	body.mouse_filter=Control.MOUSE_FILTER_IGNORE
	Sheet.stat_columns(body,period if not period.is_empty() else {"id":p.id})
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stats.custom_minimum_size=Vector2(body.get_combined_minimum_size().x,48)
	stats.size_flags_vertical=Control.SIZE_SHRINK_CENTER

static func _open_cup_result(ui,event: Dictionary) -> void:
	var mvp: Dictionary=event.get("mvp",{})
	var summary: Dictionary={"name":event.get("name",""),"tier":event.get("tier",""),"edition":event.get("edition",0),"champion":event.get("champion",""),"runner_up":event.get("runner_up",""),"mvp":mvp.get("name",""),"mvp_id":mvp.get("id","")}
	if mvp.has("rating"): summary["rating"]=mvp["rating"]
	TournamentResult.open_event(ui,summary,EventSnapshot.cup_card(event),int(event.get("start",0))+3)

static func _cup_link(ui,parent: Control,event: Dictionary,title: String,tint: Color) -> void:
	var link: Button=ui._button(title,_open_cup_result.bind(ui,event.duplicate(true)),false)
	link.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
	link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	link.custom_minimum_size.y=34
	link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	link.tooltip_text="Открыть сетку и результаты турнира"
	D.action(link,false,tint)
	parent.add_child(link)

static func events(ui,parent: Control,tag: String,archive: bool,preview: bool=false) -> void:
	var state := Cups.state(ui.career)
	var count := 0
	var today := int(ui.career.get("day",1))
	for offset in range(15):
		var day := today+offset
		if day<=int(state["last_day"]): continue
		var fixture := Cups.Activity.regular_fixture(ui.career,day,tag)
		if fixture.is_empty(): continue
		var weekdays := ["Пн","Вт","Ср","Чт","Пт","Сб","Вс"] if ui.ui_language=="ru" else ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"]
		var upcoming: Button = ui._button("Ближайший тур: %s · день %d · 18:00 · %s  ↗"%[weekdays[Cups.Activity.weekday(day)],day,ClubNames.club_display_name(str(fixture["opponent"]))],Callable(ui,"_open_club_page").bind(str(fixture["opponent"])),false)
		upcoming.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
		upcoming.tooltip_text="Открыть страницу команды-соперника"
		upcoming.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		upcoming.alignment=HORIZONTAL_ALIGNMENT_LEFT
		upcoming.add_theme_color_override("font_color",D.CYAN)
		D.action(upcoming,false,D.CYAN)
		Art.club_button(upcoming,str(fixture["opponent"]))
		parent.add_child(upcoming)
		count+=1
		if preview: return
		break
	for e in state["events"]:
		if tag not in e.get("teams",[]): continue
		count+=1
		_cup_link(ui,parent,e,"%s #%d · день %d  ↗"%[e["name"],e["edition"],e["start"]],D.WHITE)
		if preview: return
		for m in e.get("matches",[]):
			if tag not in [str(m.get("a","")),str(m.get("b",""))]: continue
			var won: bool=(str(m.get("a",""))==tag and int(m.get("a_maps",0))>int(m.get("b_maps",0))) or (str(m.get("b",""))==tag and int(m.get("b_maps",0))>int(m.get("a_maps",0)))
			var text_value: String="%s  %d:%d  %s  ·  %s  ↗"%[ClubNames.club_display_name(str(m.get("a",""))),int(m.get("a_maps",0)),int(m.get("b_maps",0)),ClubNames.club_display_name(str(m.get("b",""))), "ПОБЕДА" if won else "РЕЗУЛЬТАТ"]
			_cup_link(ui,parent,e,text_value,D.GREEN if won else D.RED)
	if archive:
		for e in state["archive"]:
			if tag not in e.get("teams",[]) and str(e.get("champion",""))!=tag: continue
			count+=1
			var champion:=str(e.get("champion",""))==tag
			_cup_link(ui,parent,e,("Чемпион · " if champion else "Архив · ")+str(e.get("name","Турнир"))+" #%d  ↗"%int(e.get("edition",0)),D.GOLD if champion else D.MUTED)
			for m in e.get("matches",[]):
				if tag not in [str(m.get("a","")),str(m.get("b",""))]: continue
				var won: bool=(str(m.get("a",""))==tag and int(m.get("a_maps",0))>int(m.get("b_maps",0))) or (str(m.get("b",""))==tag and int(m.get("b_maps",0))>int(m.get("a_maps",0)))
				var archived_match: String="%s  %d:%d  %s  ↗"%[ClubNames.club_display_name(str(m.get("a",""))),int(m.get("a_maps",0)),int(m.get("b_maps",0)),ClubNames.club_display_name(str(m.get("b","")))]
				_cup_link(ui,parent,e,archived_match,D.GREEN if won else D.RED)
	if count==0: line(ui,parent,"Пока нет турнирных записей")
