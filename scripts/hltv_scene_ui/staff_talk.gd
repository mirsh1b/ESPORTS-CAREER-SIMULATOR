extends "res://scripts/career_modal.gd"
## A private briefing for the player's current club. All data is read-only.
const S=preload("res://scripts/hltv_scene_ui/squad_kit.gd")
const Reports=preload("res://scripts/hltv_scene_ui/squad_stats.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Role=preload("res://scripts/role_choice.gd")
const Staff=preload("res://scripts/club_staff.gd")
const Inbox=preload("res://scripts/link_private_inbox.gd")
const Fixtures=preload("res://scripts/hltv_teams/club_fixtures.gd")
const Life=preload("res://scripts/team_life.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Names=preload("res://scripts/game_data.gd")
const DRILLS:={
	"AWP":"После первого выстрела уходи за укрытие. Попроси флешку перед повторным выходом и заранее назови вторую позицию.",
	"ENTRY":"Перед выходом назови первый угол и дождись флешки. Договорись, кто идёт следом на размен.",
	"SUPPORT":"Попроси энтри назвать момент выхода. Отработайте две флешки с одной позиции и проверьте, не слепишь ли ты своих.",
	"RIFLER":"Держи дистанцию для размена. На следующем праке проверь, успеваешь ли ты выйти на контакт сразу за первым игроком.",
	"IGL":"Заранее назови запасной выход на случай ранней потери. После первого контакта собери информацию и дай короткий колл."
}
var host
var career:Dictionary
var tag:String
var staff:Dictionary
var scout:Dictionary
var fixture:Dictionary
var rival:String
var maps:Array=[]
var personal:Dictionary
var practice:bool
var ink:Color
var answer:BoxContainer
var topics:Array[Button]=[]

static func open(ui,club:String,slot:Dictionary,scrims:bool)->void:
	if ui.active_page!="ROSTER" or Fixtures.Section.blocked(ui) or ui.has_node("SquadStaffTalk"):return
	if club.is_empty() or ui.career.get("pro_career",{}).get("contract",{}).get("tag","")!=club:return
	var dialog=load("res://scripts/hltv_scene_ui/staff_talk.gd").new()
	dialog.name="SquadStaffTalk"
	dialog.host=ui
	dialog.career=ui.career
	dialog.tag=club
	dialog.staff=slot
	dialog.practice=scrims
	dialog.scout=Staff.Scouts.person(slot.id)
	dialog.eyebrow_text="HLTV   /   "+Names.club_display_name(club).to_upper()+"   /   ШТАБ"
	dialog.heading_text="Разговор с тренером" if dialog.scout.is_empty() else "Отчёт скаута"
	dialog.fit_content=true
	dialog.desired_size=Vector2(890,640)
	dialog.canceled.connect(dialog.queue_free)
	ui.add_child(dialog)
	dialog.popup_centered()

func _current()->bool:
	return is_instance_valid(host) and is_same(host.career,career) and host.active_page=="ROSTER" and career.get("pro_career",{}).get("contract",{}).get("tag","")==tag and not Fixtures.Section.blocked(host)

func _can_write()->bool:
	return not Inbox.LinkConsent._link_restricted(career,"you",staff.id) and not Inbox.author(career,staff.id).is_empty()

func _go(link:bool)->void:
	if not _current() or (link and not _can_write()):
		_cancel()
		return
	hide()
	queue_free()
	if link:host._open_link_dm(staff.id)
	elif scout.is_empty():host._open_club_page(tag,5)
	else:host._open_club_page(rival)

func _build_content()->void:
	var coach:=scout.is_empty()
	ink=S.ICE if coach else S.TEAL
	_eyebrow.add_theme_color_override("font_color",ink)
	var identity:=S.box(S.margins(S.panel(_body,Color(ink,.07),Color(ink,.24)),16,12,16,12),true,18)
	S.image(identity,Art.portrait(staff.id),86,86)
	var info:=S.box(identity,false,4)
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	S.text(info,staff.name,27,S.INK,true,true)
	var details:=str(Staff.Catalog.PEOPLE.get(staff.id,{}).get("full","")) if coach else "%s  ·  %s"%[scout.focus,Staff.Scouts.hours(scout)]
	S.text(info,details,17,S.SUB,false,true)
	if coach:
		var periods:=Reports.Stint.Periods.new(career)
		personal=Reports.scrims(career,tag,[{"id":"you"}],periods).you if practice else Reports.official(host,tag,[{"id":"you"}],periods).you
		S.tag(identity,"В запасе" if int(career.pro_career.get("bench_since",0))>0 else "В основе",ink)
	else:
		fixture=Fixtures.nearest(career,tag)
		rival=str(fixture.get("opponent",""))
		if not rival.is_empty():
			maps=Reports.Archive.filtered(host,0,"","","",rival)
			Reports.Order.sort_latest(maps)
			maps=maps.slice(0,20)
		var online:=Staff.Scouts.presence(career,staff.id)=="ONLINE"
		S.tag(identity,"На связи" if online else "Не в сети",ink if online else S.DIM)
	var options:=["Последний прак" if practice else "Карта HLTV","Моя роль","План на сегодня"] if coach else ["Соперник","Карты соперника","Критерии отбора"]
	_sharpen_labels(identity)
	var row:=S.box(_body,true,8)
	for i in options.size():
		var tab:=action(options[i],"secondary",_select.bind(i))
		tab.name="StaffTopic"+str(i)
		tab.custom_minimum_size.y=47
		tab.add_theme_font_size_override("font_size",S.font_px(row,18))
		tab.toggle_mode=true
		tab.add_theme_stylebox_override("pressed",S.style(Color(ink,.17),ink,6,6))
		tab.add_theme_color_override("font_pressed_color",ink)
		row.add_child(tab)
		topics.append(tab)
	var panel:=S.panel(_body,S.BG,S.RULE,18)
	panel.custom_minimum_size.y=164
	answer=S.box(panel,false,12)
	answer.name="StaffAnswer"
	_select(0)
	_safe_button=action("Закрыть","secondary",_cancel)
	_safe_button.name="StaffClose"
	_actions.add_child(_safe_button)
	if coach or not rival.is_empty():
		var more:=action("Расписание" if coach else "Клуб соперника","secondary",_go.bind(false))
		more.name="StaffDetails"
		_actions.add_child(more)
	var chat:=action("Написать в LINK","primary",_go.bind(true))
	chat.name="StaffLink"
	chat.disabled=not _can_write()
	if chat.disabled:chat.tooltip_text="Переписка с этим сотрудником недоступна"
	_actions.add_child(chat)

func _select(index:int)->void:
	if not _current():
		_cancel()
		return
	for i in topics.size():topics[i].set_pressed_no_signal(i==index)
	S.K.wipe(answer)
	if scout.is_empty():_coach(index)
	else:_report(index)
	_sharpen_labels(answer)

func _sharpen_labels(section:Control)->void:
	for item:Label in section.find_children("*","Label",true,false):
		item.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		item.add_theme_font_override("font",ModalText.overlay_font(item.get_theme_font("font")==S.K.BOLD))

func _say(title:String,body:String)->void:
	S.text(answer,title,22,ink,true,true)
	S.text(answer,body,19,S.INK,false,true)

func _coach(index:int)->void:
	match index:
		0:
			if personal.last_five.is_empty():
				_say("Нет отчёта о праках" if practice else "Нет отчёта HLTV","У меня пока нет полного отчёта о твоих картах за этот период в клубе. Давай начнём с твоей роли и плана на сегодня.")
				return
			var last:Dictionary=personal.last_five.back()
			var title:="%s   ·   %s   ·   %s"%[last.map,last.score,Calendar.date_text(last.day)]
			var line:="Рейтинг "+("%.2f"%last.rating if last.has("rating") else "—")
			if last.has_all(["kills","deaths"]):line+="   ·   Убийства / смерти  %d / %d"%[last.kills,last.deaths]
			_say(title,line)
			var tip:="Выбери два выигранных раунда. Что из этого мы сможем повторить против другой защиты?" if last.won else "Посмотри первые два проигранных оружейных раунда. Где можно было сыграть в паре и сохранить размен?"
			S.text(answer,tip,18,S.SUB,false,true)
		1:
			var role:=Role.recorded(career.pro_career.contract)
			_say("По контракту · "+Role.title(role,true),DRILLS.get(role,"Пока в контракте нет закреплённой роли. Перед праком договорись с капитаном, какую позицию ты берёшь."))
			if personal.count>0:
				var summary:=("Праки" if practice else "HLTV")+"   ·   Карт %d"%personal.count
				if personal.has("rating"):summary+="   ·   Рейтинг %.2f"%personal.rating
				if personal.adr>=0:summary+="   ·   ADR %.1f"%personal.adr
				if personal.has("kast"):summary+="   ·   KAST %.1f%%"%personal.kast
				S.text(answer,summary,17,S.SUB,true,true)
		2:
			var slot:=Life.appointment(career,tag,int(career.day))
			if slot.is_empty():
				_say("На сегодня занятий больше нет","Проверь календарь официальных матчей. Если вечер свободен, пересмотри одну карту вместе с напарником.")
				return
			var cost:=Calendar.TRAIN_ENERGY if slot.kind=="TRAIN" else Calendar.MATCH_ENERGY
			var start:=int(slot.get("start",Life.TIME))
			_say("%s   ·   %s – %s"%[Life.focus_label(slot,true),Calendar.clock_text(start),Calendar.clock_text(start+int(slot.get("duration",90)))],"К началу занятия оставь %d энергии. Проверь расписание перед стартом, у официальных матчей приоритет."%cost)

func _report(index:int)->void:
	if index==2:
		_say(scout.method_title,scout.method_note)
		S.text(answer,scout.method_tip,18,S.SUB,false,true)
		return
	if rival.is_empty():
		_say("Ждём жеребьёвку","В ближайшем расписании пока нет соперника. Когда появится пара, я соберу результаты и разберу карты.")
		return
	var club:=Names.club_display_name(rival)
	if maps.is_empty():
		_say(club+"   ·   "+Fixtures.timing(fixture),"У соперника пока нет официальных карт в архиве HLTV. Состав можно посмотреть на странице клуба.")
		return
	var pool:={}
	var wins:=0
	for m in maps:
		var won:bool=(m.a==rival)==(int(m.score_a)>int(m.score_b))
		wins+=int(won)
		var key:=str(m.map) if not str(m.map).is_empty() else "Без названия"
		if not pool.has(key):pool[key]={"played":0,"wins":0}
		pool[key].played+=1
		pool[key].wins+=int(won)
	if index==0:
		_say(club+"   ·   "+Fixtures.timing(fixture),"Последние карты HLTV   ·   Победы %d   ·   Поражения %d"%[wins,maps.size()-wins])
		var leaders:=Reports.Stats.rankings(maps,ceili(maps.size()/2.0),"","rating",rival)
		if not leaders.is_empty():
			var best:Dictionary=leaders.front()
			S.text(answer,"%s   ·   Рейтинг %.2f   ·   Карт %d\nЛидер по рейтингу среди тех, кто сыграл хотя бы половину этих карт."%[best.name,best.rating,best.maps],18,S.SUB,false,true)
		return
	S.text(answer,"%s   ·   Самые частые карты   ·   Всего сыграно %d"%[club,maps.size()],21,ink,true,true)
	var keys:=pool.keys()
	keys.sort_custom(func(a,b):return pool[a].played>pool[b].played)
	for key in keys.slice(0,3):
		var data:Dictionary=pool[key]
		var line:=S.box(answer,true,14)
		S.cell(line,key,156,17,S.INK,true)
		var bar:=ProgressBar.new()
		bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size.y=9
		bar.show_percentage=false
		bar.max_value=data.played
		bar.value=data.wins
		bar.add_theme_stylebox_override("background",S.style(S.RAISED))
		bar.add_theme_stylebox_override("fill",S.style(ink))
		line.add_child(bar)
		S.cell(line,"Победы  %d / %d"%[data.wins,data.played],165,17,S.INK,true,true)
