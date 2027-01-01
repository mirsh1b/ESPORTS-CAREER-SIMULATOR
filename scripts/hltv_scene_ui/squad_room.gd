extends VBoxContainer
## My lineup: a view of the career-selected five. All mutation and navigation stay in
## their existing controllers. Only reflow at an actual workspace breakpoint.
const S=preload("res://scripts/hltv_scene_ui/squad_kit.gd")
const Table=preload("res://scripts/hltv_scene_ui/squad_table.gd")
const K=preload("res://scripts/hltv_teams/kit.gd")
const Five=preload("res://scripts/contracts_lineup.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Names=preload("res://scripts/game_data.gd")
const Fixtures=preload("res://scripts/hltv_teams/club_fixtures.gd")
const Staff=preload("res://scripts/club_staff_ui.gd")
const Pro=preload("res://scripts/pro_career.gd")
const Contract=preload("res://scripts/career_contract_data.gd")
const UI=preload("res://scripts/interface_ui.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Life=preload("res://scripts/team_life.gd")
const History=preload("res://scripts/hltv_teams/club_history.gd")
var prefer_cards:=true
var cards:=false
var ui
var tag:String
var title:String
var signed:bool
var active:bool
var benched:bool
var tier:String
var members:Array
var assessment:Dictionary
var routes:Dictionary
var fixture:Dictionary
var amateur_notes:String
var invite_reason:String
var band:=-1
var queued:=false
var density:=-1
var columns:=5
var small_cards:=false
var scrims:=false
var table_host:BoxContainer

func setup(host,on_team:bool,entries:Array,report:Dictionary,team_tag:String,callbacks:Dictionary)->void:
	ui=host;tag=team_tag;active=on_team;signed=not tag.is_empty();routes=callbacks
	var s:=Contract.state(ui.career)
	var amateur:Dictionary=s.amateur
	benched=signed and int(s.bench_since)>0
	tier=str(s.contract.get("tier","")) if signed else ""
	title=Names.club_display_name(tag) if signed else (str(amateur.get("name","")) if active else "Сбор команды")
	if title.strip_edges().is_empty():title="Любительская команда" if active else "Сбор команды"
	members=Table.snapshot(ui,entries,tag,active and not signed and not str(amateur.get("origin_mix","")).is_empty())
	assessment=report
	if signed:fixture=Fixtures.nearest(ui.career,tag)
	else:
		amateur_notes=Five.fixtures(ui.career)
		var lock:=Pro.AmateurRoster.recruitment_lock(ui.career)
		invite_reason=str({"MATCHES":"Для приглашений нужно 10 матчей на основном аккаунте FACEIT.","TRIAL":"Во время испытательного срока набор недоступен.","CUP LOCK":"Состав зафиксирован на время турнира.","CONTRACT":"Контракт не позволяет набирать любительскую команду."}.get(lock,""))
	name="HLTVMySquad"
	prefer_cards=bool(ui.get_meta("hltv_squad_cards",true))
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",12)
	resized.connect(_queue_reflow)
	get_viewport().size_changed.connect(_queue_reflow)
	_reflow()

func _queue_reflow()->void:
	if not queued:
		queued=true
		_reflow.call_deferred()

func _reflow()->void:
	queued=false
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(ui):return
	var area:=UI.workspace_size(ui)
	var width:=size.x if size.x>100 else area.x
	var raster:=get_viewport().get_stretch_transform().get_scale().abs().x
	var pixel_width:=width*raster
	var new_band:=2 if width>=1480 and pixel_width>=1190 else (1 if width>=1000 and pixel_width>=810 else 0)
	var new_density:=0 if raster<.55 else (1 if raster<.74 else 2)
	var next_columns:=clampi(floori((width-44.0)/360.0),2,5)
	var next_small:=width/next_columns<401
	if new_band==band and new_density==density and columns==next_columns and small_cards==next_small:return
	columns=next_columns
	small_cards=next_small
	density=new_density
	band=new_band
	_render()

func _render()->void:
	var focus:=get_viewport().gui_get_focus_owner()
	var old:=str(focus.name) if is_instance_valid(focus) and is_ancestor_of(focus) else ""
	K.wipe(self)
	var edge:=33 if band==2 else 12
	var body:=S.box(S.margins(self,edge,18,edge,29),false,20)
	cards=signed and prefer_cards and band>0
	_identity(body)
	var side:=not cards and band==2
	var split:=S.box(body,side,20)
	table_host=S.box(split)
	table_host.size_flags_stretch_ratio=2.79
	_table()
	var rail:=S.box(split,not side and band==2,18)
	if signed:
		_fixture(rail,side)
		_calendar(rail,side)
	else:
		_controls(rail)
		var calendar:=_rail_panel(rail,"Календарь микса","calendar")
		calendar.name="HLTVSquadFixture"
		S.text(calendar,amateur_notes,19,S.SUB,false,true)
		var staff:=_rail_panel(rail,"Штаб","team")
		Staff.bar(staff,tag,true)
		_qualification(body)
	if not old.is_empty():
		var next:=find_child(old,true,false) as Control
		if is_instance_valid(next):next.grab_focus.call_deferred()

func _table()->void:
	var invite:Callable=routes.invite if not signed and invite_reason.is_empty() and Pro.AmateurRoster.can_recruit(ui.career) else Callable()
	Table.build(ui,table_host,members,band==0,invite,invite_reason,_switch_stats if signed else Callable(),scrims,_switch_layout,cards,columns,small_cards)

func _switch_layout(want_cards:bool)->void:
	if prefer_cards==want_cards:return
	prefer_cards=want_cards
	ui.set_meta("hltv_squad_cards",want_cards)
	_render()

func _switch_stats(practice:bool)->void:
	if practice==scrims:return
	scrims=practice
	K.wipe(table_host)
	_table()
	var selected:=table_host.find_child("SquadScrims" if scrims else "SquadHLTV",true,false) as Button
	selected.grab_focus.call_deferred()

func _ancient(hero:PanelContainer)->void:
	hero.clip_contents=true
	hero.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image:=S.image(hero,load("res://assets/maps/ancient.webp"),1,1,true)
	image.size_flags_vertical=Control.SIZE_FILL
	var g:=Gradient.new()
	g.offsets=PackedFloat32Array([0.0,.33,1.0])
	g.colors=PackedColorArray([Color("#101f31"),Color("#101f31dd"),Color("#101f3128")])
	var paint:=GradientTexture2D.new()
	paint.width=256
	paint.height=1
	paint.fill_to=Vector2.RIGHT
	paint.gradient=g
	var fade:=S.image(hero,paint,1,1)
	fade.stretch_mode=TextureRect.STRETCH_SCALE
	fade.size_flags_vertical=Control.SIZE_FILL

func _identity(parent:Control)->void:
	var hero:=S.surface(parent,0,Color.TRANSPARENT if cards else S.PAPER,Color.TRANSPARENT)
	hero.name="HLTVSquadIdentity"
	if not cards:_ancient(hero)
	var inset:=0 if cards else 34
	var inside:=S.box(S.margins(hero,inset,0,inset,0),band==2,18)
	inside.custom_minimum_size.y=83 if cards else 146
	inside.alignment=BoxContainer.ALIGNMENT_CENTER
	var row:=S.box(inside,true,18)
	var extent:=81 if cards else 98
	var crest:=S.image(row,K.crest(tag,Art.logo(tag)) if signed else K.symbol("team"),extent,extent)
	if not signed:crest.modulate=S.BLUE
	var nameplate:=S.box(row)
	nameplate.alignment=BoxContainer.ALIGNMENT_CENTER
	var state:="В запасе" if benched else ("В основе" if signed else ("Микс" if active else "Набор игроков"))
	var caption:="МОЙ СОСТАВ   /   "+(tier if signed and not tier.is_empty() else ("ПРО-СЦЕНА" if signed else "ЛЮБИТЕЛИ"))
	if not cards:caption+="   /   "+state.to_upper()
	S.eyebrow(nameplate,caption).name="HLTVSquadCaption"
	var heading:=S.title(nameplate,title,47 if cards else 56)
	if not signed:
		heading.clip_text=false
		heading.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	heading.name="HLTVSquadTeam"
	heading.tooltip_text=title
	heading.mouse_filter=Control.MOUSE_FILTER_PASS
	if cards:
		var chip:=S.surface(row,7,Color(S.GOLD if benched else S.BLUE,.13),Color.TRANSPARENT,8)
		chip.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		chip.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		var text:=S.text(chip,state,18,S.GOLD if benched else S.BLUE,true)
		text.custom_minimum_size.x=101
		text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		nameplate.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		nameplate.custom_minimum_size.x=clampf(S.TITLE.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,47).x+10,220,630)
	if not signed:return
	var controls:=S.box(inside,true,17)
	controls.name="HLTVSquadActions"
	controls.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if band==2:controls.size_flags_horizontal=Control.SIZE_SHRINK_END
	for item in [["HLTVRosterContract","Мой контракт",routes.contract,200],["HLTVRosterCups","Турниры",routes.cups,147],["HLTVRosterClub","Клуб и расписание",routes.club,294]]:
		var primary:bool=item[0]=="HLTVRosterClub"
		var button:=S.action(ui,controls,item[0],item[1],item[2],primary,"open" if primary else "")
		button.alignment=HORIZONTAL_ALIGNMENT_CENTER
		button.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		button.custom_minimum_size=Vector2(item[3] if band>0 else 0,61)
		button.size_flags_stretch_ratio=item[3]/200.0
		button.add_theme_font_size_override("font_size",S.font_px(parent,24 if band==2 else 21))
		button.add_theme_stylebox_override("normal",S.style(S.BLUE if primary else Color("#ffffff08"),Color.TRANSPARENT if primary else S.EDGE,12,9))

func _rail_panel(p:Control,cap:String,icon:String)->VBoxContainer:
	var b:=S.box(S.surface(p,20),false,13)
	S.heading(b,cap,icon)
	return b

func _controls(p:Control)->void:
	var b:=_rail_panel(p,"Управление","list")
	b.name="HLTVSquadActions"
	S.action(ui,b,"HLTVRosterManage","Управлять составом",routes.manage,true,"team")
	var pair:=S.box(b,true,7)
	if active:S.action(ui,pair,"HLTVRosterSchedule","Расписание",routes.schedule,false,"calendar")
	else:S.action(ui,pair,"HLTVRosterApply","Подать заявку",routes.apply,false,"paper")
	S.action(ui,pair,"HLTVRosterRegister","Кубок и регистрация",routes.register,false,"cup")
	S.action(ui,b,"HLTVRosterOpenCups","Турниры миксов",routes.open_cups,false,"open")
	if active:S.action(ui,b,"HLTVRosterPromotion","Путь в Т3",routes.promotion,false,"arrow")

func _fixture(p:Control,side:bool)->void:
	var shell:=S.surface(p)
	shell.size_flags_stretch_ratio=1.2
	shell.custom_minimum_size.y=320 if side else 204
	if not side:_ancient(shell)
	var b:=S.box(S.margins(shell,29,18,29,18),false,15)
	b.alignment=BoxContainer.ALIGNMENT_CENTER
	b.name="HLTVSquadFixture"
	S.eyebrow(b,"СЛЕДУЮЩИЙ МАТЧ"+("   /   "+tier if not tier.is_empty() else ""))
	if fixture.is_empty():
		S.text(b,"Ближайший официальный соперник пока не определён.",21,S.SUB,false,true)
		return
	var rival:=str(fixture.opponent)
	var match_row:=S.box(b,true,17)
	if side:
		match_row.custom_minimum_size.y=156
		for team in [tag,rival]:
			var team_col:=S.box(match_row,false,9)
			team_col.alignment=BoxContainer.ALIGNMENT_CENTER
			var logo:=S.image(team_col,K.crest(team,Art.logo(team)),91,91)
			logo.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN if team==tag else Control.SIZE_SHRINK_END
			if team==tag:
				S.title(team_col,title,26)
				var vs:=S.title(match_row,"VS",35,S.MUTED)
				vs.custom_minimum_size.x=58
				vs.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			else:_opponent(team_col,rival,true)
		S.rule(b)
	else:_opponent(match_row,rival,false)
	var day:=int(fixture.day)
	var d:=Calendar.Dates.date(day)
	var month_names:=preload("res://scripts/career_home_clock.gd").MONTHS
	var date:="%d %s"%[int(d.day),month_names[int(d.month)-1]]
	var when:="Идёт матч" if fixture.get("playing",false) else Calendar.clock_text(int(fixture.get("minute",Fixtures.Clock.FIXTURE_TIME)))
	var timing:=S.box(b,true,20)
	var date_label:=S.text(timing,date if side else date+"    ·    "+when,26,S.INK,side)
	date_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if side:S.cell(timing,when,170,26,S.BLUE,false,true)
	timing.mouse_filter=Control.MOUSE_FILTER_PASS
	timing.tooltip_text=Fixtures.timing(fixture)+" · "+str(fixture.title)

func _opponent(parent:Control,rival:String,side:bool)->void:
	Fixtures.opponent_link(ui,parent,rival,57)
	var opponent:=parent.get_child(-1) as Button
	opponent.name="HLTVSquadOpponent"
	opponent.custom_minimum_size=Vector2(0,34 if side else 58)
	S.link_style(opponent,26 if side else 35,S.INK,S.TITLE)
	if side:
		opponent.icon=null
		opponent.alignment=HORIZONTAL_ALIGNMENT_RIGHT
	else:opponent.add_theme_constant_override("h_separation",18)

func _talk(slot:Dictionary)->void:
	preload("res://scripts/hltv_scene_ui/staff_talk.gd").open(ui,tag,slot,scrims)

func _calendar(p:Control,side:bool)->void:
	var schedule:=S.box(S.surface(p,23 if side else 29),false,13 if side else 17)
	schedule.name="TeamLifePanel"
	schedule.alignment=BoxContainer.ALIGNMENT_CENTER
	if side:S.title(schedule,"Сегодня",27)
	else:S.eyebrow(schedule,"СЕГОДНЯ")
	var day:=int(ui.career.day)
	var sessions:=Life.day_sessions(ui.career,tag,day)
	if sessions.is_empty():
		var today:=S.title(schedule,"Командных занятий нет",22 if side else 26,S.MUTED if side else S.INK)
		today.custom_minimum_size.y=36
	for slot:Dictionary in sessions:
		var at:=int(slot.get("start",Life.TIME))
		var caption:=Calendar.clock_text(at)+" – "+Calendar.clock_text(at+int(slot.get("duration",90)))+"   "+Life.focus_label(slot,true)
		if slot.get("kind","")=="SCRIM":caption+=" · план"
		if slot.get("done",false):caption+=" · старт обработан"
		S.action(ui,schedule,"ClubScheduleSession_"+str(at),caption,Callable(ui,"_open_club_page").bind(tag,5),false,"clock")
	var stats:=Life.summary(ui.career,tag)
	var details:=S.action(ui,schedule,"ClubScheduleDetails","Подробное расписание   →",Callable(ui,"_open_club_page").bind(tag,5))
	details.tooltip_text="Тренировки: %d     Праки: %d     Пропуски: %d"%[int(stats.get("training",0)),int(stats.get("scrims",0)),int(stats.get("missed",0))]
	S.link_style(details,26)
	var events:=S.box(S.surface(p,23 if side else 29),false,13 if side else 17)
	events.name="ClubOverviewEvents"
	events.alignment=BoxContainer.ALIGNMENT_CENTER
	S.eyebrow(events,"ШТАБ И СОБЫТИЯ")
	var slots:=Staff.Staff.slots(tag)
	var coach:Dictionary=slots.front() if not slots.is_empty() else {}
	if coach.has("id"):
		var talk:=S.action(ui,events,"SquadTalkCoach","Тренер    "+str(coach.name),_talk.bind(coach))
		talk.tooltip_text="Поговорить с тренером · "+str(coach.name)
		S.link_style(talk,26,S.INK,S.TITLE)
	else:S.title(events,"Тренер не назначен",24,S.MUTED)
	var actions:=S.box(events,true,26)
	if slots.size()>1 and slots[1].has("id"):
		var scout:=S.action(ui,actions,"SquadTalkScout","Скаутинг",_talk.bind(slots[1]))
		scout.tooltip_text="Запросить отчёт · "+str(slots[1].name)
		scout.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		scout.custom_minimum_size.x=132
		S.link_style(scout,22 if side else 26)
	var history:=S.action(ui,actions,"ClubOverviewHistory","История турниров   →",Callable(ui,"_open_club_page").bind(tag,3))
	S.link_style(history,22 if side else 26)
	var apt:=Life.appointment(ui.career,tag,day)
	if not apt.is_empty():
		var training:=str(apt.get("kind",""))=="TRAIN"
		S.text(events,"Сегодня · "+Calendar.clock_text(int(apt.get("start",Life.TIME)))+" · "+Life.focus_label(apt,true),17,S.ICE,true,true)
		S.text(events,"Оставь %d энергии"%(Calendar.TRAIN_ENERGY if training else Calendar.MATCH_ENERGY),16,S.GOLD)
		for opponent in apt.get("teams",[]):
			if str(opponent.get("key",""))!=tag:
				S.text(events,"Соперник: "+str(opponent.get("key","")),16,S.SUB,false,true)
				break
	# Upcoming opponent, timing and link already live in the match rail.
	# Don't rescan the edition archive when there is a known fixture.
	if fixture.is_empty():
		History.preview(ui,events,tag,Callable(load("res://scripts/club_hub_ui.gd"),"_open_cup_result"))

func _qualification(p:Control)->void:
	var body:=_rail_panel(p,"Личный допуск в Т3","shield")
	body.name="HLTVRosterQualification"
	var columns:=S.box(body,band!=0,12)
	for field in [["Основной FACEIT","elo"],["Сыграно карт","maps"],["Мастерство","skill"]]:
		var key:=str(field[1])
		var actual:Variant=assessment.get("actual_"+key)
		var limit:Variant=assessment.get("required_"+key)
		var group:=S.box(S.surface(columns,13,S.BG,Color.TRANSPARENT,9),false,4)
		S.text(group,field[0],16,S.SUB,true)
		var value:=str(actual).trim_suffix(".0") if actual!=null else "—"
		if limit!=null and float(limit)>0:value+=" / "+str(limit).trim_suffix(".0")
		elif key=="elo":value+=" ELO · без порога"
		S.text(group,value,21,S.GOLD if actual!=null and limit!=null and float(actual)<float(limit) else S.ICE,true,true)
	var actions:=S.box(body,true,8)
	S.action(ui,actions,"HLTVRosterScout","Скаутинг",routes.scout,false,"search")
	S.action(ui,actions,"HLTVRosterRankings","Рейтинг клубов",routes.ranking,false,"open")
