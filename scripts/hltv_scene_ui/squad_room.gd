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
const STAGE:="res://assets/ui/title_arena/stage.png"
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
	if new_band==band and new_density==density:return
	density=new_density
	var focus:=get_viewport().gui_get_focus_owner()
	var old:=str(focus.name) if is_instance_valid(focus) and is_ancestor_of(focus) else ""
	band=new_band
	K.wipe(self)
	var body:=S.box(S.margins(self,18 if band==2 else 6,10,18 if band==2 else 6,16),false,14)
	_hero(body)
	var split:=S.box(body,band==2,14)
	var left:=S.box(split,false,14)
	left.size_flags_stretch_ratio=2.55
	table_host=left
	_table()
	var rail:=S.box(split,band==1,12)
	rail.size_flags_stretch_ratio=1.0
	_controls(rail)
	_fixture(rail)
	_staff(rail if band==2 and density==2 else body)
	if signed:_calendar(body)
	else:_qualification(body)
	if not old.is_empty():
		var next:=find_child(old,true,false) as Control
		if is_instance_valid(next):next.grab_focus.call_deferred()

func _table()->void:
	var invite:Callable=routes.invite if not signed and invite_reason.is_empty() and Pro.AmateurRoster.can_recruit(ui.career) else Callable()
	Table.build(ui,table_host,members,band==0,invite,invite_reason,_switch_stats if signed else Callable(),scrims)

func _switch_stats(practice:bool)->void:
	if practice==scrims:return
	scrims=practice
	K.wipe(table_host)
	_table()
	var selected:=table_host.find_child("SquadScrims" if scrims else "SquadHLTV",true,false) as Button
	selected.grab_focus.call_deferred()

func _hero(p:Control)->void:
	var hero:=S.panel(p,Color("#13243b"),Color("#314863"))
	hero.name="HLTVSquadIdentity";hero.clip_contents=true
	var arena:=TextureRect.new();arena.texture=load(STAGE) as Texture2D
	arena.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	arena.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	arena.modulate=Color("#a7b6ce");arena.mouse_filter=Control.MOUSE_FILTER_IGNORE;hero.add_child(arena)
	var veil:=TextureRect.new();veil.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	var g:=Gradient.new();g.offsets=PackedFloat32Array([0.0,.42,1.0]);g.colors=PackedColorArray([Color("#102237fa"),Color("#101f34e8"),Color("#102138af")])
	var paint:=GradientTexture2D.new();paint.width=256;paint.height=1;paint.fill_to=Vector2.RIGHT;paint.gradient=g
	veil.texture=paint;veil.mouse_filter=Control.MOUSE_FILTER_IGNORE;hero.add_child(veil)
	var inside:=S.box(S.margins(hero,26,17,26,17),true,20)
	inside.custom_minimum_size.y=107
	var crest:=S.image(inside,K.crest(tag,Art.logo(tag)) if signed else K.symbol("team"),84,84)
	if not signed:crest.modulate=S.ICE
	var nameplate:=S.box(inside,false,0);nameplate.alignment=BoxContainer.ALIGNMENT_CENTER
	var over:=S.text(nameplate,"МОЙ СОСТАВ  /  "+("ПРО-СЦЕНА" if signed else "ЛЮБИТЕЛИ"),16,S.ICE,true)
	over.name="HLTVSquadCaption"
	var heading:=S.text(nameplate,title,45,S.INK,true,true);heading.name="HLTVSquadTeam"
	var marks:=S.box(nameplate,true,8)
	if not tier.is_empty():S.tag(marks,tier,S.GOLD)
	S.tag(marks,"В запасе" if benched else ("В основе" if signed else ("Микс" if active else "Набор игроков")),S.GOLD if benched else S.TEAL)
	if band==2:_portraits(inside)
	var tally:=VBoxContainer.new();tally.alignment=BoxContainer.ALIGNMENT_CENTER
	tally.custom_minimum_size.x=170
	inside.add_child(tally)
	S.text(tally,"ЗАЯВКА",15,S.SUB,true)
	var count:=S.text(tally,"%d / 5"%members.size(),34,S.INK,true);count.name="HLTVSquadCount"
	var ticks:=S.box(tally,true,4)
	for i in 5:
		var dash:=ColorRect.new();dash.custom_minimum_size=Vector2(25,4);dash.color=S.ICE if i<members.size() else Color("#45546a")
		dash.mouse_filter=Control.MOUSE_FILTER_IGNORE;ticks.add_child(dash)

func _portraits(parent:Control)->void:
	# The strip contains only identities the original lineup can disclose. Empty
	# places stay empty, and an account profile is revalidated on the actual click.
	var strip:=S.box(parent,true,4);strip.size_flags_stretch_ratio=1.45
	strip.alignment=BoxContainer.ALIGNMENT_END
	for i in 5:
		var tile:=S.panel(strip,Color("#132438ee"),Color("#38506c"))
		tile.clip_contents=true;tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size.y=132
		if i>=members.size():
			var empty:=S.text(tile,"%02d"%(i+1),23,Color("#66809b"),true)
			empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			continue
		var record:Dictionary=members[i].item
		var photo:Texture2D=null
		if record.known:photo=Art.account_avatar(ui.career,record.id,str(record.get("slot","")) if record.id=="you" else "")
		if photo!=null:
			var image:=S.image(tile,photo,1,1,false);image.size_flags_vertical=Control.SIZE_FILL
		else:
			var icon:=S.image(tile,K.symbol("team"),30,30);icon.size_flags_horizontal=Control.SIZE_SHRINK_CENTER;icon.modulate=S.DIM
		var caption:=ColorRect.new();caption.color=Color("#08131cda");caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
		caption.size_flags_vertical=Control.SIZE_SHRINK_END;caption.custom_minimum_size.y=25;tile.add_child(caption)
		var nick:=S.text(tile,str(record.nick),15,S.INK,true)
		nick.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;nick.size_flags_vertical=Control.SIZE_SHRINK_END
		nick.custom_minimum_size.y=25
		if record.known:
			var buttons:=Control.new();buttons.mouse_filter=Control.MOUSE_FILTER_IGNORE;tile.add_child(buttons)
			Five.profile(ui,buttons,record)
			var link:=buttons.get_child(0) as Button
			if link!=null:
				link.name="HLTVRosterHeroProfile_"+str(i+1)
				link.accessibility_name=link.tooltip_text
				link.icon=null;link.text="";link.custom_minimum_size=Vector2.ZERO
				link.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
				link.add_theme_stylebox_override("hover",K.skin(Color("#62b6f31a"),S.ICE,3))
				link.add_theme_stylebox_override("pressed",K.skin(Color("#62b6f32c"),S.ICE,3))
				link.add_theme_stylebox_override("focus",K.skin(Color.TRANSPARENT,S.ICE,3,2))

func _rail_panel(p:Control,cap:String,icon:String)->VBoxContainer:
	var b:=S.box(S.panel(p,S.SURFACE,S.RULE,16),false,10)
	S.heading(b,cap,icon)
	return b

func _controls(p:Control)->void:
	var b:=_rail_panel(p,"Управление","list")
	b.name="HLTVSquadActions"
	if signed:
		S.action(ui,b,"HLTVRosterClub","Клуб и расписание",routes.club,true,"calendar")
		var pair:=S.box(b,true,7)
		S.action(ui,pair,"HLTVRosterContract","Мой контракт",routes.contract,false,"paper")
		S.action(ui,pair,"HLTVRosterCups","Турниры",routes.cups,false,"cup")
	else:
		S.action(ui,b,"HLTVRosterManage","Управлять составом",routes.manage,true,"team")
		var pair:=S.box(b,true,7)
		if active:S.action(ui,pair,"HLTVRosterSchedule","Расписание",routes.schedule,false,"calendar")
		else:S.action(ui,pair,"HLTVRosterApply","Подать заявку",routes.apply,false,"paper")
		S.action(ui,pair,"HLTVRosterRegister","Кубок и регистрация",routes.register,false,"cup")
		S.action(ui,b,"HLTVRosterOpenCups","Турниры миксов",routes.open_cups,false,"open")
		if active:S.action(ui,b,"HLTVRosterPromotion","Путь в Т3",routes.promotion,false,"arrow")

func _fixture(p:Control)->void:
	var b:=_rail_panel(p,"Ближайший матч" if signed else "Календарь микса","calendar")
	b.name="HLTVSquadFixture"
	if not signed:
		S.text(b,amateur_notes,17,S.SUB,false,true)
		return
	if fixture.is_empty():
		S.text(b,"Ближайший официальный соперник пока не определён.",17,S.SUB,false,true)
		return
	var rival:=str(fixture.opponent)
	Fixtures.opponent_link(ui,b,rival,32)
	var opponent:=b.get_child(-1) as Button
	opponent.name="HLTVSquadOpponent"
	S.text(b,Fixtures.timing(fixture),17,S.ICE,true,true)
	S.text(b,str(fixture.title),16,S.SUB,false,true)

func _staff(p:Control)->void:
	var body:=S.box(S.panel(p,S.BG,S.RULE,13),true,14)
	var title_cell:=S.text(body,"ШТАБ",16,S.ICE,true);title_cell.custom_minimum_size.x=57
	Staff.bar(body,tag,true,_talk if signed else Callable())

func _talk(slot:Dictionary)->void:
	preload("res://scripts/hltv_scene_ui/staff_talk.gd").open(ui,tag,slot,scrims)

func _calendar(p:Control)->void:
	var split:=S.box(p,band!=0,12)
	var schedule:=_rail_panel(split,"Расписание команды","calendar")
	schedule.name="TeamLifePanel"
	var day:=int(ui.career.day)
	var sessions:=Life.day_sessions(ui.career,tag,day)
	if sessions.is_empty():S.text(schedule,"Сегодня нет командных занятий",17,S.SUB,false,true)
	for slot:Dictionary in sessions:
		var at:=int(slot.get("start",Life.TIME))
		var caption:=Calendar.clock_text(at)+" – "+Calendar.clock_text(at+int(slot.get("duration",90)))+"   "+Life.focus_label(slot,true)
		if slot.get("kind","")=="SCRIM":caption+=" · план"
		if slot.get("done",false):caption+=" · старт обработан"
		S.action(ui,schedule,"ClubScheduleSession_"+str(at),caption,Callable(ui,"_open_club_page").bind(tag,5),false,"clock")
	var stats:=Life.summary(ui.career,tag)
	var line:=S.text(schedule,"Тренировки: %d     Праки: %d     Пропуски: %d"%[int(stats.get("training",0)),int(stats.get("scrims",0)),int(stats.get("missed",0))],16,S.SUB,false,true)
	line.tooltip_text="План меняется с календарём. Официальные матчи в приоритете."
	S.action(ui,schedule,"ClubScheduleDetails","Подробное расписание",Callable(ui,"_open_club_page").bind(tag,5),false,"open")
	var events:=_rail_panel(split,"События клуба","cup");events.name="ClubOverviewEvents"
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
	elif apt.is_empty():
		S.text(events,"В истории клуба доступны сохранённые турниры, сетки и результаты.",17,S.SUB,false,true)
	S.action(ui,events,"ClubOverviewHistory","История турниров",Callable(ui,"_open_club_page").bind(tag,3),false,"open")

func _qualification(p:Control)->void:
	var body:=_rail_panel(p,"Личный допуск в Т3","shield")
	body.name="HLTVRosterQualification"
	var columns:=S.box(body,band!=0,12)
	for field in [["Основной FACEIT","elo"],["Сыграно карт","maps"],["Мастерство","skill"]]:
		var key:=str(field[1])
		var actual:Variant=assessment.get("actual_"+key)
		var limit:Variant=assessment.get("required_"+key)
		var group:=S.box(S.panel(columns,S.BG,Color.TRANSPARENT,10),false,3)
		S.text(group,field[0],16,S.SUB,true)
		var value:=str(actual).trim_suffix(".0") if actual!=null else "—"
		if limit!=null and float(limit)>0:value+=" / "+str(limit).trim_suffix(".0")
		elif key=="elo":value+=" ELO · без порога"
		S.text(group,value,21,S.GOLD if actual!=null and limit!=null and float(actual)<float(limit) else S.ICE,true,true)
	var actions:=S.box(body,true,8)
	S.action(ui,actions,"HLTVRosterScout","Скаутинг",routes.scout,false,"search")
	S.action(ui,actions,"HLTVRosterRankings","Рейтинг клубов",routes.ranking,false,"open")
