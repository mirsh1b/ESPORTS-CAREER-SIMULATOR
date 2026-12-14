extends RefCounted

const Sheet = preload("res://scripts/hltv_fixture_view.gd")
const OpenStats = preload("res://scripts/open_circuit_score_ui.gd")
const PracticeData = preload("res://scripts/game_data.gd")
const PracticeAccounts = preload("res://scripts/faceit_accounts.gd")
# Hand-built Godot controls, not a raster mockup. All values come from the save.
const Circuit = preload("res://scripts/amateur_circuit.gd")
const TeamLife = preload("res://scripts/team_life.gd")
const Promotion = preload("res://scripts/team_promotion.gd")
const R = preload("res://scripts/amateur_roster.gd")
const P = preload("res://scripts/pro_career.gd")
const A = preload("res://scripts/faceit_accounts.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
const D = preload("res://scripts/cyber_design.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Art = preload("res://scripts/visual_assets.gd")
const INK := Color("#dbe8f5")
const LIME := Color("#b1e675")
const AMBER := Color("#e9b86c")
const SURFACE := Color("#152331")
const TEAM_HISTORY_PAGE_SIZE := 20

static func loc(_ui,_en: String,ru: String) -> String:
	return ru

static func label(ui,parent: Control,value: String,size: int=13,tint: Color=INK,strong: bool=false) -> Label:
	var l: Label = ui._label(value,size,tint,strong)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func surface(ui,parent: Control,strong: bool=false) -> VBoxContainer:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style: StyleBoxFlat = ui._make_style(SURFACE if strong else Color("#101c28"),LIME.darkened(0.50) if strong else Color("#304353"),8)
	style.border_width_left = 3 if strong else 1
	box.add_theme_stylebox_override("panel",style)
	parent.add_child(box)
	var pad := MarginContainer.new()
	for edge in ["left","right","top","bottom"]: pad.add_theme_constant_override("margin_"+edge,10)
	box.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",6)
	pad.add_child(col)
	return col

static func button(ui,parent: Control,title: String,callback: Callable,disabled: bool=false,primary: bool=false) -> Button:
	var b: Button = ui._button(title,callback,primary)
	D.action(b,primary,LIME)
	b.disabled = disabled
	parent.add_child(b)
	return b

static func text_reason(ui,key: String) -> String:
	var ru := {"ACCEPTED":"Согласен","DECLINED":"Пока отказался","COOLDOWN":"Недавно приглашён","PRO CLUB":"Профессиональный контракт","OTHER TEAM":"Уже в другой команде","OTHER CAREER":"Другая карьера","CONTACT":"Нужен контакт","RELATIONSHIP":"Недостаточно доверия","SUSPENDED":"Дисквалифицирован","RETIRED":"Завершил карьеру","IDENTITY":"Основной профиль","FULL":"Состав заполнен","LOCKED":"Недоступно","INCOMPLETE":"Нужна полная пятёрка","ROSTER CHANGED":"Состав изменился","NO VACANCY":"Нет свободного места","CUP LOCK":"Состав участвует в кубке","RATING GAP":"Слишком большая разница ELO"}
	return str(ru.get(key,key)) if ui.ui_language=="ru" else key.capitalize()

static func refresh(ui,message: String="") -> void:
	ui.set_meta("amateur_notice",message)
	var saves: Node = ui.get_tree().root.get_node_or_null("SaveManager")
	if saves!=null and not bool(saves.stage_career(ui.career)): ui.set_meta("amateur_notice","Не удалось сохранить")
	ui._show_page("CAREER")

static func player(ui,parent: Control,id: String,allow_remove: bool,busy: bool) -> void:
	var p: Dictionary = ui.career if id=="you" else A.owner(ui.career,id)
	var row := surface(ui,parent,id=="you")
	var head := HBoxContainer.new()
	row.add_child(head)
	var name := str(p.get("player_name",p.get("faceit_name",p.get("name",id)))) if id=="you" else str(p.get("faceit_name",p.get("name",id)))
	var profile: Button = ui._profile_button(id,name,38,100)
	profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(profile)
	label(ui,head,str(p.get("preferred_role","—")),12,LIME,true)
	label(ui,row,"%d ELO   ·   OVR %.0f" % [int(A.primary(ui.career,"elo",650)) if id=="you" else int(p.get("elo",0)),float(p.get("skill",0))],12,D.MUTED)
	if id=="you": label(ui,row,"Игрок состава" if not str(P.state(ui.career)["amateur"].get("origin_mix","")).is_empty() else "Основатель / игрок",11,LIME)
	elif allow_remove: button(ui,row,"Освободить слот",func():
		R.remove(ui.career,id)
		refresh(ui),busy)

static func crest(title: String) -> TextureRect:
	# Original vector crest, deterministic for each team name; no external art.
	var hue := Color.from_hsv(float(posmod(title.hash(),360))/360.0,0.44,0.86).to_html(false)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="104" viewBox="0 0 96 104"><path d="M48 4 87 18 82 66 48 98 14 66 9 18Z" fill="#0c1721" stroke="#%s" stroke-width="3"/><path d="M48 13 77 25 73 62 48 86 23 62 19 25Z" fill="#%s" fill-opacity="0.16"/><path d="M24 37 48 26 72 37 48 60Z" fill="#%s"/><path d="M26 51 48 74 70 51 48 62Z" fill="#dbe8f5"/><path d="M48 9 48 20M48 78 48 91" stroke="#dbe8f5" stroke-width="2"/></svg>'%[hue,hue,hue]
	var image := Image.new()
	var view := TextureRect.new()
	if image.load_svg_from_string(svg)==OK: view.texture=ImageTexture.create_from_image(image)
	view.custom_minimum_size=Vector2(70,76)
	view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return view

static func build(ui,parent: Control) -> void:
	var c: Dictionary = ui.career
	var s := P.state(c)
	var d := R.draft(c)
	var a: Dictionary = s["amateur"]
	var active := R.active(c)
	var roster := R.members(c)
	var busy: bool = ui.match_busy or ui.activity_busy or ui.room_open or ui.clock_running or not R.can_recruit(c)
	var hero := surface(ui,parent,true)
	var headline:=D.row(hero,true,14)
	headline.add_child(crest(str(a["name"]) if active else "NEXT ROUND"))
	var identity:=D.column(headline)
	label(ui,identity,"NEXT ROUND   /   ЛЮБИТЕЛЬСКАЯ ЛИГА",11,LIME,true)
	label(ui,identity,str(a["name"]) if active else "Собери свою пятёрку",26,INK,true)
	label(ui,identity,"Любительский состав · тренируйтесь вместе, выступайте в кубках и заслужите профессиональный контракт." if active else "Собери свою пятёрку или подай заявку в существующий состав.",13,D.MUTED)
	var metrics := GridContainer.new()
	metrics.columns = 2 if D.width(ui)<900 else 4
	hero.add_child(metrics)
	D.metric(ui,metrics,"Состав","%d / 5" % (1+roster.size()),LIME)
	D.metric(ui,metrics,"Карты",str(a.get("matches",0)) if active else "0")
	D.metric(ui,metrics,"Победы",str(a.get("wins",0)) if active else "0")
	D.metric(ui,metrics,"Трофеи",str(a.get("titles",0)) if active else "0",AMBER)
	if active and not str(a.get("origin_mix","" )).is_empty():
		label(ui,hero,"Существующий состав · до вступления: %d карт / %d побед / %d трофеев"%[int(a.get("prior_maps",0)),int(a.get("prior_wins",0)),int(a.get("prior_titles",0))],12,D.MUTED)
	var notice := str(ui.get_meta("amateur_notice",""))
	if not notice.is_empty(): label(ui,hero,notice,13,AMBER,true)
	if active:
		var dashboard:=D.row(parent,D.width(ui)>=1100,10)
		var schedule_col:=D.column(dashboard,1.3)
		var promotion_col:=D.column(dashboard,1.0)
		build_team_life(ui,schedule_col,TeamLife.own_key(c),true)
		build_promotion(ui,promotion_col,busy)
	build_circuit(ui,parent,busy)
	var columns := D.row(parent,D.width(ui)>=850,12)
	var left := D.column(columns,1.0)
	var right := D.column(columns,1.2)
	label(ui,left,"01  /  ОСНОВНАЯ ПЯТЁРКА",14,LIME,true)
	player(ui,left,"you",false,busy)
	for raw in roster: player(ui,left,str(raw),not active or str(a.get("origin_mix","")).is_empty(),busy)
	for i in range(4-roster.size()):
		var empty := surface(ui,left)
		label(ui,empty,"СВОБОДНЫЙ СЛОТ %02d" % (roster.size()+i+2),13,D.MUTED,true)
	if not active:
		var title := LineEdit.new()
		title.name = "AmateurTeamName"
		title.placeholder_text = "Название команды"
		title.max_length = 24
		title.text = str(d["name"])
		left.add_child(title)
		var create := button(ui,left,"СОЗДАТЬ КОМАНДУ",func():
			if P.create_amateur(c,title.text): refresh(ui,"Команда создана")
			else: refresh(ui,"Проверь четырёх согласившихся игроков и название"),busy or roster.size()!=4 or title.text.strip_edges().length()<2,true)
		create.name = "CareerCreateAmateur"
		title.text_changed.connect(func(value: String):
			d["name"] = value
			create.disabled = busy or roster.size()!=4 or value.strip_edges().length()<2)
	else:
		var why := R.match_reason(c)
		if not why.is_empty(): label(ui,left,text_reason(ui,why),12,AMBER)
		button(ui,left,"Покинуть состав",func(): refresh(ui,"Команда покинута" if R.leave(c) else "Сейчас выйти нельзя"),busy)
	label(ui,right,"02  /  ЦЕНТР НАБОРА",14,LIME,true)
	if not R.can_recruit(c):
		label(ui,right,"Состав зафиксирован до завершения кубка." if Circuit.Format.human_index(Circuit.current(c))>=0 else "Нужно 10 матчей на основном аккаунте. Нельзя участвовать во время просмотра в клубе или при действующем контракте.",13,AMBER)
	var social := Rules.social(c)
	var day := int(c["day"])
	var shown := 0
	for raw in social["friends"]:
		var id := str(raw)
		if id in roster: continue
		var p := A.owner(c,id)
		if p.is_empty(): continue
		shown += 1
		var item := surface(ui,right)
		var row := HBoxContainer.new()
		item.add_child(row)
		var profile: Button = ui._profile_button(id,str(p.get("faceit_name",p.get("name",id))),34,100)
		profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(profile)
		label(ui,row,str(p.get("preferred_role","—")),12,LIME,true)
		var bond := Dialogue.bond(social,id)
		label(ui,item,"%d ELO  ·  OVR %.0f  ·  %s %d" % [int(p.get("elo",0)),float(p.get("skill",0)),"Доверие",int(bond["trust"])],12,D.MUTED)
		var reason := R.reason(c,id)
		var request: Dictionary = d["requests"].get(id,{})
		var until := int(request.get("day",-7))+R.Cooldown
		if reason.is_empty() and day<until: reason = "COOLDOWN"
		if not reason.is_empty(): label(ui,item,text_reason(ui,reason)+(" · %d %s" % [until-day,"дн."] if reason=="COOLDOWN" else ""),12,AMBER)
		var invite := button(ui,item,"Пригласить в состав",func(): refresh(ui,text_reason(ui,R.invite(c,id))),busy or roster.size()>=4 or not reason.is_empty())
		invite.name = "AmateurInvite_"+id
	if shown==0: label(ui,right,"Знакомься с игроками на FACEIT, чтобы расширить выбор.",13,D.MUTED)
	label(ui,parent,"03  /  ЖИВАЯ ЛЮБИТЕЛЬСКАЯ СЦЕНА",14,LIME,true)
	var mixes: Dictionary = c.get("living_world",{}).get("mixes",{})
	if mixes.is_empty(): label(ui,parent,"Команды NPC формируются во время еженедельной симуляции карьеры.",13,D.MUTED)
	for key in mixes:
		var mix: Dictionary=mixes[key]
		var card := surface(ui,parent)
		label(ui,card,str(mix.get("name","—")),15,INK,true)
		label(ui,card,"%d игроков   /   %d карт   /   %d побед" % [mix.get("roster",[]).size(),int(mix.get("maps",0)),int(mix.get("wins",0))],12,D.MUTED)
		if mix.get("roster",[]).size()==4 and not active:
			var why:=R.join_reason(c,str(key))
			label(ui,card,"ОТКРЫТА ВАКАНСИЯ / ЗАЯВКА",12,LIME,true)
			if not why.is_empty(): label(ui,card,text_reason(ui,why),12,AMBER)
			var apply:=button(ui,card,"Подать заявку",func(): refresh(ui,text_reason(ui,R.apply_to_mix(c,str(key)))),busy or not why.is_empty(),true)
			apply.name="AmateurApply_"+str(key)

static func team_name(e: Dictionary,i: int) -> String:
	return OpenStats.team_name(e,i)

static func fixture(ui,parent: Control,e: Dictionary,stage: int,a: int,b: int) -> void:
	var played: Dictionary={}
	for row in e["results"]:
		if int(row["round"])==stage and int(row["a"])==a and int(row["b"])==b: played=row
	var human:=Circuit.Format.human_index(e)
	var card:=surface(ui,parent,human>=0 and human in [a,b])
	label(ui,card,"ПОЛУФИНАЛ  /  BO1" if stage==0 else "ФИНАЛ  /  BO%d"%int(e.get("final_bo",1)),11,LIME,true)
	for index in [a,b]:
		var won: bool=not played.is_empty() and int(played["winner"])==index and index>=0
		label(ui,card,("✓  " if won else "    ")+team_name(e,index),14,LIME if won else INK,won)
	if not played.is_empty():
		if played["kind"]=="PLAYED":
			label(ui,card,"Итог"+"  ·  "+str(played["score"]),16,LIME,true)
			if not played.get("maps",[]).is_empty():
				for map_row in played["maps"]:
					label(ui,card,str(map_row["map"])+"  ·  "+str(map_row["score"])+"  ·  "+team_name(e,int(map_row["winner"])),12,D.MUTED)
			elif not str(played.get("map","")).is_empty(): label(ui,card,str(played["map"]),12,D.MUTED)
			OpenStats.map_links(ui,card,e,played)
		else: label(ui,card,"Технический результат",12,AMBER,true)
	else: label(ui,card,Calendar.date_text(int(e["start"])+7*stage)+"  ·  18:00",12,D.MUTED)

static func build_circuit(ui,parent: Control,busy: bool) -> void:
	var c: Dictionary=ui.career
	var panel:=surface(ui,parent,true)
	label(ui,panel,"ОТКРЫТЫЙ КУБОК ЛИГИ",19,INK,true)
	label(ui,panel,"4 команды  /  полуфиналы BO1  /  финал BO3  /  $150 каждому победителю",12,D.MUTED)
	var s:=Circuit.state(c)
	var e:=Circuit.current(c)
	if e.is_empty():
		var opponents:=Circuit.candidates(c)
		label(ui,panel,"Регистрация до пятницы. Если не вступишь, кубок разыграют другие команды.",12,D.MUTED)
		if s["archive"].is_empty():
			label(ui,panel,"ПЕРВЫЙ КУБОК: только ROOKIE · каждый игрок ниже 1000 ELO. Полупрофессиональный уровень и выше допускается со второго выпуска.",12,AMBER,true)
		else:
			label(ui,panel,"Со второго выпуска снимается ограничение ROOKIE по ELO. Действующие клубные контракты по-прежнему исключают игрока из любительской сетки.",12,D.MUTED)
		label(ui,panel,"Подходящие соперники: %d / 3"%opponents.size(),13,LIME,true)
		label(ui,panel,"Матчи проходят в 18:00 по расписанию. Оставь время и энергию на игру.",12,D.MUTED)
		var b:=button(ui,panel,"ЗАРЕГИСТРИРОВАТЬСЯ",func(): refresh(ui,"Регистрация подтверждена" if Circuit.register(c) else "Регистрация недоступна"),busy or opponents.size()!=3 or int(c["day"])<int(s["next_registration"]),true)
		b.name="AmateurRegisterCup"
		if not s["archive"].is_empty():
			var last: Dictionary=s["archive"][0]
			label(ui,panel,"Последний чемпион: "+team_name(last,int(last["champion"])),13,AMBER,true)
			e=last
	if e.is_empty(): return
	if not Circuit.current(c).is_empty():
		label(ui,panel,"Следующий раунд: "+Calendar.date_text(int(e["day"]))+" 18:00",14,LIME,true)
		var maps:=Circuit.player_reserve(c,int(e["day"]))
		if maps>0: label(ui,panel,"Резерв: %d карт / %d энергии"%[maps,maps*Calendar.MATCH_ENERGY],12,AMBER,true)
		elif Circuit.Format.human_index(e)<0: label(ui,panel,"Кубок NPC — результаты появятся здесь.",12,D.MUTED)
		button(ui,panel,"ОТКРЫТЬ КАЛЕНДАРЬ",ui._open_career_page.bind("CALENDAR"),ui.activity_busy or ui.match_busy)
	var bracket:=D.row(panel,D.width(ui)>=850,8)
	fixture(ui,bracket,e,0,0,1)
	fixture(ui,bracket,e,0,2,3)
	var finalists: Array=e.get("finalists",[])
	fixture(ui,bracket,e,1,int(finalists[0]) if finalists.size()==2 else -1,int(finalists[1]) if finalists.size()==2 else -1)

static func _clear_detail(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

static func _team_title(c: Dictionary,key: String,snapshot: Dictionary={}) -> String:
	var saved_name:=str(snapshot.get("name","")).strip_edges()
	if not saved_name.is_empty(): return saved_name
	var mixes: Dictionary=c.get("living_world",{}).get("mixes",{})
	var mix: Dictionary=mixes.get(key,{})
	if not str(mix.get("name","")).is_empty(): return str(mix["name"])
	var amateur: Dictionary=c.get("pro_career",{}).get("amateur",{})
	if key==TeamLife.own_key(c) and not amateur.is_empty():
		return str(amateur.get("name","Твоя команда"))
	var club: Dictionary=P.team(key,c)
	return str(club.get("name",key))

static func _hide_detail(detail: VBoxContainer) -> void:
	detail.visible=false
	var frame: Node=detail.get_parent().get_parent() if detail.get_parent()!=null and detail.get_parent().get_parent()!=null else null
	if frame is Control: (frame as Control).visible=false

static func _team_detail_title(ui,parent: Control,c: Dictionary,key: String,title: String,accent: Color) -> void:
	# A link only needs a catalogue hit, not a reconstruction of today's market.
	if key.is_empty() or PracticeData.scene_club(key,c).is_empty():
		Sheet.cell(ui,parent,title,-1,accent,true,HORIZONTAL_ALIGNMENT_LEFT,16)
		return
	var link:=Sheet.action(ui,parent,"",Callable(ui,"_open_club_page").bind(key),accent,-1)
	link.text=title+"  ↗"
	link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	link.disabled=Sheet.locked(ui)
	link.tooltip_text=title+" · Открыть страницу команды"
	link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	link.add_theme_color_override("font_color",accent)
	link.add_theme_font_size_override("font_size",15)
	Art.club_button(link,key,18)

# A session stores person IDs, not account slots. Resolve the exact active
# participant (including new generations), never by nickname, alias or old seat.
static func _practice_account(c: Dictionary,id: String,verification: Variant=null) -> Dictionary:
	if id.is_empty() or id=="you" or id.begins_with("npc_alt_"): return {}
	var p: Dictionary=PracticeAccounts.RosterLookup.active(c.get("faceit_players",[]),id)
	if p.is_empty() or bool(p.get("faceit_no_account",false)) or p.has("retired_day") or bool(p.get("retired",false)): return {}
	if not PracticeAccounts.LinkConsent.person_fields_visible(c,p,"you",verification): return {}
	return p

static func _practice_elo(c: Dictionary,id: String,account: Dictionary) -> String:
	# A live rating belongs only to a planned five. Reports keep their own stats.
	var value: Variant=PracticeAccounts.primary(c,"elo",null) if id=="you" else account.get("elo")
	return str(int(value)) if Sheet.recorded(value) else "—"

static func _open_practice_profile(ui,id: String,uid: String) -> void:
	# A sale or a revoked link while this panel was open invalidates the shortcut.
	if id!="you":
		var current:=_practice_account(ui.career,id)
		if current.is_empty() or uid.is_empty() or PracticeAccounts.LinkConsent.primary_uid(current)!=uid: return
	ui._open_context_profile(id)

static func _practice_member(ui,line: Control,c: Dictionary,id: String,player_name: String,account: Dictionary,accent: Color) -> void:
	if id!="you" and account.is_empty():
		Sheet.cell(ui,line,player_name,-1,Sheet.INK,false,HORIZONTAL_ALIGNMENT_LEFT,15)
		return
	var uid: String="" if id=="you" else PracticeAccounts.LinkConsent.primary_uid(account)
	var profile:=Sheet.action(ui,line,"",_open_practice_profile.bind(ui,id,uid),accent,-1)
	profile.text="Вы  ·  "+player_name if id=="you" else player_name
	profile.tooltip_text="Открыть профиль · "+player_name
	profile.set_meta("profile_id",id)
	profile.icon=Art.account_avatar(c,id,"main" if id=="you" else "")
	profile.expand_icon=true
	profile.alignment=HORIZONTAL_ALIGNMENT_LEFT
	profile.add_theme_constant_override("icon_max_width",20)
	profile.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	profile.add_theme_color_override("font_color",accent if id=="you" else Sheet.INK)
	profile.add_theme_font_size_override("font_size",15)

static func _practice_columns(ui,table: Control,stats: bool,ratings: bool) -> void:
	var line:=Sheet.band(table,Sheet.EDGE,24)
	Sheet.cell(ui,line,"Игрок",-1,Sheet.INK,true)
	Sheet.cell(ui,line,"Роль",112,Sheet.DIM,true)
	if stats:
		Sheet.stats_titles(ui,line)
	elif ratings:
		var elo:=Sheet.cell(ui,line,"ELO",64,Sheet.INK,true,HORIZONTAL_ALIGNMENT_RIGHT)
		elo.tooltip_text="Текущий ELO основного аккаунта FACEIT · прочерк, если рейтинг недоступен"

static func _team_detail(ui,parent: Control,c: Dictionary,title: String,key: String,tier: String,entries: Array,planned: Array,accent: Color,verification: Dictionary,ratings: bool=false) -> void:
	var box:=Sheet.block(parent,accent,Sheet.PAPER,5)
	var header:=Sheet.row(box)
	_team_detail_title(ui,header,c,key,title,accent)
	if not tier.is_empty(): Sheet.chip(ui,header,ui._t(tier),accent)
	var stats:=not entries.is_empty()
	var rows: Array=entries if stats else planned
	if rows.is_empty():
		Sheet.note(ui,box,"В этой записи состав не сохранён.")
		return
	# Keep the role and stat columns at readable widths even in a small
	# sidebar. Only this roster scrolls if a single column no longer fits.
	var table:=Sheet.column(Sheet.viewport(box),2)
	table.custom_minimum_size.x=530 if stats else (344 if ratings else 280)
	_practice_columns(ui,table,stats,ratings)
	var sum_elo:=0
	var known:=0
	for i in range(rows.size()):
		if not rows[i] is Dictionary: continue
		var raw: Dictionary=rows[i]
		var id:=str(raw.get("id",""))
		var player_name:=str(raw.get("name","—"))
		var fill:=Sheet.DEEP if i%2==0 else Color("#1b2e40")
		var line:=Sheet.band(table,fill.lerp(accent,0.12) if id=="you" else fill,30)
		var account:=_practice_account(c,id,verification)
		_practice_member(ui,line,c,id,player_name,account,accent)
		var role:=str(raw.get("role",""))
		Sheet.cell(ui,line,ui._t(role) if not role.is_empty() else "—",112,Sheet.DIM)
		if stats:
			Sheet.stats_values(ui,line,raw)
		elif ratings:
			var elo:=_practice_elo(c,id,account)
			Sheet.cell(ui,line,elo,64,Sheet.INK,true,HORIZONTAL_ALIGNMENT_RIGHT)
			if elo.is_valid_int():
				known+=1
				sum_elo+=int(elo)
	if known==5 and rows.size()==known:
		Sheet.chip(ui,header,"Ср. ELO  %d"%roundi(float(sum_elo)/float(known)),accent)

static func _round_text(data: Dictionary) -> String:
	var info:=PackedStringArray()
	var side:=str(data.get("side",""))
	var site:=str(data.get("site",""))
	if not side.is_empty(): info.append(side)
	if not site.is_empty(): info.append(site)
	info.append("Фраги %d:%d"%[int(data.get("own_kills",0)),int(data.get("enemy_kills",0))])
	var alive:=int(data.get("own_alive",-1))
	var enemy_alive:=int(data.get("enemy_alive",-1))
	if alive>=0 and enemy_alive>=0: info.append("Живы %d:%d"%[alive,enemy_alive])
	var note:=str(data.get("note",""))
	if not note.is_empty(): info.append(note)
	var reason:=str(data.get("reason",""))
	if not reason.is_empty(): info.append("Завершение: "+reason)
	return "  ·  ".join(info)

static func _focus_round(summary: Label,note: Label,data: Dictionary) -> void:
	var won:=bool(data.get("won",false))
	summary.text="Раунд %02d   /   %s   ·   %d : %d"%[int(data.get("number",0)),"Победа" if won else "Поражение",int(data.get("own_score",0)),int(data.get("enemy_score",0))]
	summary.tooltip_text=summary.text
	summary.add_theme_color_override("font_color",Sheet.TEAL if won else Sheet.ROSE)
	note.text=_round_text(data)

static func _round_timeline(ui,parent: Control,report: Dictionary) -> void:
	var rounds: Array=report.get("round_log",[])
	if rounds.is_empty(): return
	var box:=Sheet.block(parent,Sheet.EDGE,Sheet.DEEP,5)
	Sheet.cell(ui,box,"Раундов: %d    /    + победа    − поражение"%rounds.size(),-1,Sheet.INK,true)
	var strip:=Sheet.flow(box,3)
	var summary:=Sheet.cell(ui,box,"",-1,Sheet.INK,true)
	var note:=Sheet.note(ui,box,"")
	var group:=ButtonGroup.new()
	var last: Button
	var latest: Dictionary={}
	for raw in rounds:
		if not raw is Dictionary: continue
		var won:=bool(raw.get("won",false))
		var tint:=Sheet.TEAL if won else Sheet.ROSE
		var number:=int(raw.get("number",0))
		var b:=Sheet.action(ui,strip,"%02d%s"%[number,"+" if won else "−"],_focus_round.bind(summary,note,raw),tint,42)
		b.toggle_mode=true
		b.button_group=group
		b.add_theme_color_override("font_color",tint)
		b.add_theme_stylebox_override("normal",Sheet.skin(Sheet.DEEP.lerp(tint,0.09),Sheet.EDGE,4,2))
		b.tooltip_text="Раунд %d · %s · %d:%d\n%s"%[number,"Победа" if won else "Поражение",int(raw.get("own_score",0)),int(raw.get("enemy_score",0)),_round_text(raw)]
		last=b
		latest=raw
	if last!=null:
		last.button_pressed=true
		_focus_round(summary,note,latest)

static func _detail_heading(ui,detail: VBoxContainer,title: String,tint: Color) -> HFlowContainer:
	_clear_detail(detail)
	detail.visible=true
	detail.add_theme_constant_override("separation",5)
	if detail.get_parent() is Control and detail.get_parent().get_parent() is Control:
		(detail.get_parent().get_parent() as Control).visible=true
	var header:=Sheet.row(detail)
	Sheet.cell(ui,header,title,-1,tint,true,HORIZONTAL_ALIGNMENT_LEFT,16)
	var close:=Sheet.action(ui,header,"Скрыть  ×",_hide_detail.bind(detail),Sheet.SKY,92)
	close.tooltip_text="Закрыть подробности"
	return Sheet.flow(detail,8)

static func _show_history_detail(ui,detail: VBoxContainer,c: Dictionary,key: String,event: Dictionary) -> void:
	var kind:=str(event.get("kind",""))
	var report: Dictionary=event.get("report",{})
	var day:=int(event.get("day",0))
	var tint:=Sheet.SKY if kind=="SCRIM" else (Sheet.GOLD if kind=="MISSED" else Sheet.TEAL)
	var title: String="ПРАК · ПРОТОКОЛ" if kind=="SCRIM" else ("ТРЕНИРОВКА · ОТЧЁТ" if kind=="TRAIN" else "ОТМЕНА · ОТЧЁТ")
	var info:=_detail_heading(ui,detail,title,tint)
	var verification:=PracticeAccounts.LinkConsent.visibility_snapshot(c)
	if day>0: Sheet.cell(ui,info,Calendar.display_date(day),0,Sheet.DIM,true)
	if report.is_empty():
		var team: Dictionary=event.get("team",{})
		var team_key:=str(team.get("key",key))
		var team_name:=_team_title(c,team_key,team)
		var description:=str(event.get("detail",""))
		if not description.is_empty(): Sheet.note(ui,detail,description,Sheet.INK)
		if kind=="MISSED":
			Sheet.note(ui,detail,"Команду не удалось собрать. Матч или тренировка не запускались.",Sheet.GOLD)
		else:
			Sheet.note(ui,detail,"Сохранённое занятие команды. Результаты не создавались.")
		_team_detail(ui,detail,c,team_name,team_key,str(team.get("tier","")),[],team.get("members",[]),Sheet.TEAL,verification)
		return
	var own_team: Dictionary=report.get("own_team",event.get("team",{}))
	var rival_team: Dictionary=report.get("opponent_team",{})
	var own_key:=str(own_team.get("key",key))
	var rival_key:=str(rival_team.get("key",report.get("opponent_key",report.get("opponent",""))))
	var own_name:=_team_title(c,own_key,own_team)
	var rival_name:=_team_title(c,rival_key,rival_team)
	var won:=bool(report.get("won",false))
	var result_ink:=Sheet.TEAL if won else Sheet.ROSE
	var map_name:=str(report.get("map",""))
	if not map_name.is_empty():
		var image:=Art.view(Art.map_art(map_name),Vector2(54,28))
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.clip_contents=true
		info.add_child(image)
		Sheet.cell(ui,info,map_name.to_upper(),0,Sheet.INK,true)
	if int(report.get("rounds",0))>0: Sheet.cell(ui,info,"Раундов: %d"%int(report["rounds"]),0,Sheet.DIM)
	Sheet.chip(ui,info,"ПОБЕДА" if won else "ПОРАЖЕНИЕ",result_ink)
	var score:=Sheet.band(detail,Sheet.DEEP,36)
	_team_detail_title(ui,score,c,own_key,own_name,Sheet.INK)
	Sheet.cell(ui,score,"%d : %d"%[int(report.get("own",0)),int(report.get("enemy",0))],96,result_ink,true,HORIZONTAL_ALIGNMENT_CENTER,21)
	_team_detail_title(ui,score,c,rival_key,rival_name,Sheet.INK)
	var teams:=Sheet.grid(detail,558,2)
	var own_board: Array=report.get("board",[])
	var rival_board: Array=report.get("opponent_board",[])
	_team_detail(ui,teams,c,own_name,own_key,str(own_team.get("tier","")),own_board,own_team.get("members",[]),Sheet.TEAL,verification)
	_team_detail(ui,teams,c,rival_name,rival_key,str(rival_team.get("tier","")),rival_board,rival_team.get("members",[]),Sheet.SKY,verification)
	if rival_board.is_empty() and rival_team.is_empty():
		Sheet.note(ui,detail,"В старой записи есть соперник и счёт, но нет его индивидуальной таблицы.")
	_round_timeline(ui,detail,report)

static func _show_session_detail(ui,detail: VBoxContainer,c: Dictionary,session: Dictionary,key: String) -> void:
	var scrim:=str(session.get("kind","TRAIN"))=="SCRIM"
	var done:=bool(session.get("done",false))
	var title: String="ЗАПЛАНИРОВАННЫЙ ПРАК" if scrim else "ЗАПЛАНИРОВАННОЕ ЗАНЯТИЕ"
	if done: title="ПРАК · СОСТАВ ПО ПЛАНУ" if scrim else "ЗАНЯТИЕ · СОСТАВ ПО ПЛАНУ"
	var info:=_detail_heading(ui,detail,title,Sheet.SKY if scrim else Sheet.TEAL)
	var at:=int(session.get("start",TeamLife.TIME))
	var duration:=int(session.get("duration",100 if scrim else 90))
	var day:=int(c.get("team_life",{}).get("plan",{}).get("day",c.get("day",1)))
	Sheet.chip(ui,info,Calendar.clock_text(at)+" – "+Calendar.clock_text(at+duration),Sheet.SKY)
	Sheet.cell(ui,info,"%d мин"%duration,0,Sheet.INK,true)
	Sheet.cell(ui,info,Calendar.display_date(day),0,Sheet.DIM)
	Sheet.cell(ui,info,TeamLife.focus_label(session,ui.ui_language=="ru"),0,Sheet.DIM)
	var booked: Array=session.get("teams",[])
	var verification:=PracticeAccounts.LinkConsent.visibility_snapshot(c)
	var teams:=Sheet.grid(detail,373,2 if booked.size()>1 else 1)
	for team in booked:
		if not team is Dictionary: continue
		# Use the scheduled IDs/roles, not a freshly selected lineup.
		var snapshot:=TeamLife.team_snapshot(c,team)
		var team_key:=str(snapshot.get("key",""))
		var team_name:=_team_title(c,team_key,snapshot)
		var accent:=Sheet.TEAL if team_key==key else Sheet.SKY
		_team_detail(ui,teams,c,team_name,team_key,str(snapshot.get("tier","")),[],snapshot.get("members",[]),accent,verification,not done)

static func _history_button(ui,parent: Control,event: Dictionary,index: int,c: Dictionary,key: String,detail: VBoxContainer) -> void:
	var kind:=str(event.get("kind",""))
	var report: Dictionary=event.get("report",{})
	var tint:=D.CYAN if kind=="SCRIM" else (AMBER if kind=="MISSED" else LIME)
	var title: String="Прак" if kind=="SCRIM" else ("Отмена" if kind=="MISSED" else "Тренировка")
	var subtitle:=str(event.get("detail",""))
	if not report.is_empty():
		var opponent:=_team_title(c,str(report.get("opponent_key",report.get("opponent",""))),report.get("opponent_team",{}))
		subtitle+="  ·  "+opponent+"  ·  "+str(report.get("own",0))+":"+str(report.get("enemy",0))
	var b:=Button.new()
	b.name="TeamLifeHistoryEvent_%d_%d"%[int(event.get("day",0)),index]
	b.text=""
	b.custom_minimum_size=Vector2(0,62)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.focus_mode=Control.FOCUS_ALL
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.tooltip_text="Открыть подробности события"
	b.add_theme_stylebox_override("normal",ui._make_style(Color("#172737"),Color("#34495a"),6))
	b.add_theme_stylebox_override("hover",ui._make_style(Color("#22394b"),tint,6))
	b.add_theme_stylebox_override("pressed",ui._make_style(Color("#1b3040"),tint,6))
	b.pressed.connect(_show_history_detail.bind(ui,detail,c,key,event.duplicate(true)))
	parent.add_child(b)
	var margin:=MarginContainer.new()
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,7)
	b.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content:=VBoxContainer.new()
	content.mouse_filter=Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation",2)
	margin.add_child(content)
	var heading:=D.row(content,true,6)
	var caption:=label(ui,heading,title,13,tint,true)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label(ui,heading,Calendar.date_text(int(event.get("day",0))),11,D.MUTED)
	var desc:=label(ui,content,subtitle,12,INK)
	desc.mouse_filter=Control.MOUSE_FILTER_IGNORE
	desc.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

static func _change_team_history_page(ui,parent: Control,key: String,own: bool,page: int) -> void:
	var pages: Dictionary=ui.get_meta("TeamLifeHistoryPages",{})
	pages[key]=maxi(0,page)
	ui.set_meta("TeamLifeHistoryPages",pages)
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	build_team_life(ui,parent,key,own)
	if is_instance_valid(ui.page_scroll): ui.page_scroll.set_deferred("scroll_vertical",0)

static func build_team_life(ui,parent: Control,key: String,own: bool) -> void:
	var c: Dictionary=ui.career
	var panel:=surface(ui,parent,true)
	panel.name="TeamLifePanel"
	label(ui,panel,"ЖИЗНЬ КОМАНДЫ  /  РАСПИСАНИЕ",19,INK,true)
	var detail:=surface(ui,parent,true)
	detail.name="TeamLifeEventDetail"
	detail.visible=false
	if detail.get_parent() is Control and detail.get_parent().get_parent() is Control: (detail.get_parent().get_parent() as Control).visible=false
	var week:=D.row(panel,false,6)
	var appointments:=TeamLife.day_sessions(c,key,int(c["day"]))
	if appointments.is_empty(): label(ui,week,"Сегодня нет командных занятий",12,D.MUTED)
	for slot in appointments:
		var kind:=str(slot.get("kind","TRAIN"))
		var at:=int(slot.get("start",TeamLife.TIME))
		var duration:=int(slot.get("duration",100 if kind=="SCRIM" else 90))
		var heading:=TeamLife.focus_label(slot,ui.ui_language=="ru")
		var timing:=Calendar.clock_text(at)+" — "+Calendar.clock_text(at+duration)
		var tile:=Button.new()
		tile.name="TeamLifeSession_%d"%at
		tile.text=""
		tile.custom_minimum_size=Vector2(0,54)
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		tile.tooltip_text="Открыть составы и детали занятия"
		tile.add_theme_stylebox_override("normal",ui._make_style(Color("#142635"),Color("#3a6573"),6))
		tile.add_theme_stylebox_override("hover",ui._make_style(Color("#203b4a"),D.CYAN,6))
		tile.pressed.connect(_show_session_detail.bind(ui,detail,c,slot.duplicate(true),key))
		week.add_child(tile)
		var inset:=MarginContainer.new()
		inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
		for edge in ["left","right","top","bottom"]: inset.add_theme_constant_override("margin_"+edge,6)
		tile.add_child(inset)
		inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var tile_body:=VBoxContainer.new()
		tile_body.mouse_filter=Control.MOUSE_FILTER_IGNORE
		tile_body.add_theme_constant_override("separation",2)
		inset.add_child(tile_body)
		label(ui,tile_body,heading,12,D.CYAN if kind=="SCRIM" else LIME,true)
		label(ui,tile_body,timing+"  ·  ПОДРОБНОСТИ ↗",11,INK)
	label(ui,panel,"Нужна свободная пятёрка; официальные матчи важнее.",12,D.MUTED)
	var stats:=TeamLife.summary(c,key)
	var tiles:=GridContainer.new()
	tiles.columns=3 if D.width(ui)>=700 else 2
	panel.add_child(tiles)
	D.metric(ui,tiles,"Тренировки",str(stats.get("training",0)),LIME)
	D.metric(ui,tiles,"Пракки",str(stats.get("scrims",0)),D.CYAN)
	D.metric(ui,tiles,"Пропуски",str(stats.get("missed",0)),AMBER)
	var session:=TeamLife.appointment(c,key,int(c["day"]))
	if not session.is_empty():
		var scheduled:=str(session["kind"])
		var appointment:=surface(ui,panel,true)
		label(ui,appointment,"СЕГОДНЯ "+Calendar.clock_text(int(session.get("start",TeamLife.TIME)))+" · ЗАПЛАНИРОВАНО",11,LIME,true)
		label(ui,appointment,TeamLife.focus_label(session,ui.ui_language=="ru"),16,INK,true)
		if own: label(ui,appointment,"Оставь %d энергии"%(Calendar.TRAIN_ENERGY if scheduled=="TRAIN" else Calendar.MATCH_ENERGY),12,AMBER)
		for t in session["teams"]:
			if t["key"]==key: continue
			var rival: Dictionary=c.get("living_world",{}).get("mixes",{}).get(str(t["key"]),{})
			label(ui,appointment,"Соперник: "+str(rival.get("name",_team_title(c,str(t["key"])))),13,D.CYAN,true)
		button(ui,appointment,"Открыть составы и подробности ↗",_show_session_detail.bind(ui,detail,c,session.duplicate(true),key),false)
	var history: Array=stats.get("history",[])
	label(ui,panel,"ИСТОРИЯ КОМАНДЫ · %d"%history.size(),14,INK,true)
	if stats.has("history_full_since"):
		label(ui,panel,"Полная история сохраняется с игрового дня %d."%int(stats["history_full_since"]),11,D.MUTED)
	if stats.has("history_may_be_truncated_before"):
		label(ui,panel,"Записи до игрового дня %d могли быть ограничены старой версией."%int(stats["history_may_be_truncated_before"]),11,AMBER)
	if history.is_empty():
		label(ui,panel,"Пока нет завершённых занятий и матчей.",12,D.MUTED)
	else:
		var history_pages: Dictionary=ui.get_meta("TeamLifeHistoryPages",{})
		var page_count:=maxi(1,ceili(float(history.size())/float(TEAM_HISTORY_PAGE_SIZE)))
		var history_page:=clampi(int(history_pages.get(key,0)),0,page_count-1)
		var history_start:=history_page*TEAM_HISTORY_PAGE_SIZE
		var history_end:=mini(history.size(),history_start+TEAM_HISTORY_PAGE_SIZE)
		for i in range(history_start,history_end):
			var event: Dictionary=history[i]
			_history_button(ui,panel,event,i,c,key,detail)
		if page_count>1:
			var pager:=D.row(panel,true,6)
			var previous: Button=ui._button("‹",_change_team_history_page.bind(ui,parent,key,own,history_page-1),false)
			previous.name="TeamLifeHistoryPrevious"
			previous.disabled=history_page==0
			previous.custom_minimum_size.x=42
			D.action(previous,false,D.CYAN)
			pager.add_child(previous)
			var page_label:=label(ui,pager,"Страница %d / %d · %d событий" % [history_page+1,page_count,history.size()],12,D.MUTED,true)
			page_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			page_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			var next: Button=ui._button("›",_change_team_history_page.bind(ui,parent,key,own,history_page+1),false)
			next.name="TeamLifeHistoryNext"
			next.disabled=history_page>=page_count-1
			next.custom_minimum_size.x=42
			D.action(next,false,D.CYAN)
			pager.add_child(next)
static func build_promotion(ui,parent: Control,busy: bool) -> void:
	var c: Dictionary=ui.career
	var panel:=surface(ui,parent,true)
	panel.name="TeamPromotionPanel"
	label(ui,panel,"ПУТЬ В TIER 3  /  ВСЕЙ ПЯТЁРКОЙ",19,INK,true)
	var proof:=Promotion.evidence(c,"player",["you"]+R.members(c))
	var grid:=GridContainer.new()
	grid.columns=3 if D.width(ui)>=1100 else 2
	panel.add_child(grid)
	D.metric(ui,grid,"Карты кубка","%d / %d"%[int(proof["maps"]),Promotion.MIN_MAPS],LIME)
	D.metric(ui,grid,"Победы","%d / %d"%[int(proof["wins"]),Promotion.MIN_WINS],LIME)
	D.metric(ui,grid,"Трофеи","%d / %d"%[int(proof["titles"]),Promotion.MIN_TITLES],AMBER)
	var wr:=100.0*int(proof["wins"])/maxi(1,int(proof["maps"]))
	label(ui,panel,"Победы %.0f%% / 55%%"%wr,13,LIME if wr>=55 else D.MUTED,true)
	panel.add_child(ui._progress(clampf(100.0*wr/55.0,0.0,100.0),LIME))
	label(ui,panel,"В зачёт идут только реальные карты кубка этой пятёркой.",12,D.MUTED)
	label(ui,panel,"Клубу нужны истекающие контракты и достаточный бюджет.",12,D.MUTED)
	var offer: Dictionary=Promotion.state(c)["offer"]
	var status:=str(offer.get("status",""))
	if status in ["PENDING","ACCEPTED"]:
		label(ui,panel,str(offer["tag"])+"  ·  "+Calendar.date_text(int(offer["day"])),20,AMBER,true)
		for role in offer["team"]["roles"]:
			var id:=str(offer["team"]["roles"][role])
			var p:=A.owner(c,id)
			panel.add_child(ui._profile_button(id,str(p.get("name",id))+" · "+str(role),28,80))
		label(ui,panel,"Твоя зарплата: $%d/день"%int(offer["human"].get("daily",0)),14,LIME,true)
		if status=="ACCEPTED":
			var link_ready := P.profile_link_ready(c)
			if link_ready:
				label(ui,panel,"Принято · ждём трансферного окна",13,AMBER,true)
			else:
				label(ui,panel,"Переход принят, но оформление приостановлено: восстанови привязку FACEIT к LINK. Предложение не будет потеряно.",13,AMBER,true)
				button(ui,panel,"Восстановить привязку FACEIT ↔ LINK",Callable(ui,"_open_pro_link_setup"),busy,true)
		else:
			var link_ready := P.profile_link_ready(c)
			if not link_ready:
				label(ui,panel,"Перед переходом в профессиональную команду нужно привязать аккаунт FACEIT к профилю LINK. Публиковать связь не обязательно.",13,AMBER,true)
				button(ui,panel,"Привязать FACEIT к LINK",Callable(ui,"_open_pro_link_setup"),busy,true)
			var actions:=D.row(panel,true,8)
			button(ui,actions,"Принять предложение",func(): refresh(ui,"Предложение принято" if Promotion.accept(c,true) else "Предложение недоступно"),busy or not link_ready,true)
			button(ui,actions,"Отказаться",func(): Promotion.accept(c,false); refresh(ui),busy)
	elif not status.is_empty(): label(ui,panel,"Предыдущее предложение закрыто",12,D.MUTED)
