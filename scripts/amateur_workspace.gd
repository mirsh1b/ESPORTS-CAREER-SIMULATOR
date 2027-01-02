extends VBoxContainer

## One visible workspace at a time; large directories own just the current
## page of controls. Only transient view state is kept on the browser root.
const K=preload("res://scripts/contracts_kit.gd")
const D=preload("res://scripts/cyber_design.gd")
const Five=preload("res://scripts/contracts_lineup.gd")
const Hub=preload("res://scripts/amateur_hub_ui.gd")
const Directory=preload("res://scripts/amateur_directory.gd")
const R=preload("res://scripts/amateur_roster.gd")
const P=preload("res://scripts/pro_career.gd")
const A=preload("res://scripts/faceit_accounts.gd")
const Dates=preload("res://scripts/career_calendar.gd")
const Schedule=preload("res://scripts/amateur_schedule.gd")
const SECTIONS:={"TEAM":"Пятёрка","INVITE":"Набор","MIX":"Вакансии","REPLIES":"Отклики","CUP":"Турниры","SCHEDULE":"Расписание","PROMOTION":"Путь в Т3"}
var ui
var current: String
var active: bool
var lock: String
var lock_message: String
var members: Array
var club: Dictionary
var editing: Dictionary
var live_tip: Label
var notices: Label
var contents: VBoxContainer
var list: VBoxContainer
var records: Array=[]
var options: Dictionary={}
var expanded: String=""
var expanded_detail: VBoxContainer
var expanded_toggle: Button
var expanded_roster_ids: Array=[]
var terms_box: VBoxContainer
var terms_day:=-1
var pending:=false
var last_busy:=false

func setup(host) -> void:
	ui=host
	name="CareerAmateurGroup"
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",6)
	build()

func build() -> void:
	K.clear(self)
	records.clear()
	expanded=""
	pending=false
	var c: Dictionary=ui.career
	var s:=P.state(c)
	editing=R.draft(c)
	active=R.active(c)
	club=s["amateur"] if active else {}
	members=R.members(c).duplicate()
	lock=R.recruitment_lock(c)
	current=str(ui.get_meta("contracts_amateur_section","TEAM"))
	if current=="MIX": expanded=str(ui.get_meta("contracts_open_mix",""))
	if not SECTIONS.has(current) or (not active and current in ["PROMOTION","SCHEDULE"]):
		current="TEAM"
	ui.set_meta("contracts_amateur_section",current)
	var promotion: Dictionary=Hub.Promotion.state(c)["offer"] if active else {}
	var offered: bool=active and promotion.get("status","") in ["PENDING","ACCEPTED"]
	var header:=K.block(self,K.TEAL,15)
	var top:=D.row(header,D.width(ui)>=580,7)
	if D.width(ui)>=580:
		var crest:=Hub.crest(str(club.get("name","Open Circuit Cup")))
		crest.custom_minimum_size=Vector2(44,48)
		top.add_child(crest)
	var title:=Directory.team_title(club,str(club.get("origin_mix",""))) if active else "Сбор команды"
	if lock=="CONTRACT": title="Любительская сцена"
	var heading:=K.cell(ui,top,title,-1,K.INK,true,HORIZONTAL_ALIGNMENT_LEFT,22)
	if active and club.has("origin_mix"):
		heading.tooltip_text+="\nДо вступления: %d карт, %d побед, %d трофеев"%[int(club.get("prior_maps",0)),int(club.get("prior_wins",0)),int(club.get("prior_titles",0))]
	if lock!="CONTRACT": K.line(ui,top,"Состав   %d / 5"%[1+members.size()],K.TEAL,15,true)
	if active:
		K.line(ui,top,"Карт: %d   ·   Побед: %d   ·   Трофеев: %d"%[int(club.get("matches",0)),int(club.get("wins",0)),int(club.get("titles",0))],K.DIM,14)
	if offered and current!="PROMOTION": K.button(ui,top,"Предложение Т3",_choose.bind("PROMOTION"),true)
	elif not active and current!="TEAM" and lock.is_empty() and members.size()==4:
		K.button(ui,top,"К созданию команды",_choose.bind("TEAM"),true)
	lock_message=Directory.reason(lock)
	if lock=="MATCHES": lock_message+="   ·   сыграно %d / 10"%int(A.primary(c,"matches",0))
	if lock_message.is_empty():
		if current=="INVITE" and members.size()>=4:
			if not active or not str(club.get("origin_mix","")).is_empty(): lock_message="Все 5 мест заняты. Для приглашения нужно свободное место."
			elif club.get("reserves",[]).size()>=2: lock_message="Основная пятёрка и оба места в запасе заняты."
			else: K.line(ui,header,"Основа укомплектована. Следующее приглашение — в запас.",K.TEAL,14,true,true)
		if current=="MIX" and active: lock_message="Ты уже в команде. Можно посмотреть другие составы."
	if not lock_message.is_empty(): K.line(ui,header,lock_message,K.GOLD,14,true,true)
	live_tip=K.line(ui,header,"Для изменения состава и подачи заявки поставь время на паузу.",K.DIM,14,false,true)
	var nav:=K.flow(self)
	for key in SECTIONS:
		if not active and key in ["SCHEDULE","PROMOTION"]: continue
		var b:=K.tab(ui,nav,str(SECTIONS[key]),_choose.bind(key),key==current)
		b.name="AmateurView"+str(key)
		K.glyph(b,{"TEAM":"team","INVITE":"search","MIX":"list","REPLIES":"note","CUP":"cup","SCHEDULE":"calendar","PROMOTION":"crown"}[key])
	var notice:=str(ui.get_meta("amateur_notice",""))
	if ui.has_meta("amateur_notice"): ui.remove_meta("amateur_notice")
	notices=K.line(ui,self,notice,K.GOLD,14,true,true)
	notices.visible=not notice.is_empty()
	terms_box=D.column(self)
	terms_box.visible=false
	terms_day=int(c.day)
	contents=K.block(self,K.EDGE,15) if current in ["TEAM","INVITE","MIX","REPLIES"] else D.column(self)
	contents.add_theme_constant_override("separation",5)
	match current:
		"TEAM": _team()
		"INVITE","MIX": _directory()
		"REPLIES":
			records=Directory.replies(c,editing,club,members)
			options=ui.get_meta("amateur_view_REPLIES",{})
			K.line(ui,contents,"Последний ответ на каждое приглашение и заявку, а также уходы из команды.",K.DIM,14,false,true)
			list=D.column(contents)
			_page()
		"CUP": Hub.build_circuit(ui,contents,not lock.is_empty())
		"SCHEDULE":
			_week_panel()
			Hub.build_team_life(ui,contents,Hub.TeamLife.own_key(c),true)
		"PROMOTION": Hub.build_promotion(ui,contents,not lock.is_empty())
	clock_controls(true)

func _choose(key: String) -> void:
	if not is_inside_tree(): return
	ui.set_meta("contracts_amateur_section",key)
	build()
	K.top(ui)

func _message(value: String) -> void:
	notices.text=value
	notices.visible=not value.is_empty()

func refresh_visible() -> void:
	if terms_day!=int(ui.career.day) and (current=="TEAM" or terms_box.visible):
		build()
		return
	# A live interval can change a friend's rating or a mix while the user
	# browses. No hidden list is rebuilt and filters retain focus/order.
	if current not in ["INVITE","MIX"] or not is_instance_valid(list): return
	var c: Dictionary=ui.career
	if R.recruitment_lock(c)!=lock or R.active(c)!=active or R.members(c)!=members:
		# An eligibility or membership change affects the page header and
		# action controls, even when the visible mix rows compare equal.
		build()
		return
	var fresh:=Directory.contacts(c,members) if current=="INVITE" else Directory.teams(c,"OWN" if active else lock)
	if fresh!=records:
		records=fresh
		_page()
		return
	if current=="MIX" and not expanded.is_empty():
		var ids:=_mix_roster(expanded)
		if ids!=expanded_roster_ids or not is_instance_valid(expanded_detail):
			_page()
			return
		# An unchanged directory does not imply unchanged FACEIT consent or
		# form. Re-run the canonical roster renderer, not the whole list.
		_refresh_expanded_roster(ids,D.width(ui))

func clock_controls(force: bool=false) -> void:
	if not is_instance_valid(contents) or not is_instance_valid(live_tip): return
	var busy:=K.busy(ui)
	if not force and busy==last_busy: return
	last_busy=busy
	live_tip.visible=busy and lock.is_empty() and current in ["TEAM","INVITE","MIX","CUP","PROMOTION"]
	# This runs on a transition, never once per player per frame.
	for b in contents.find_children("*","Button",true,false)+terms_box.find_children("*","Button",true,false):
		if b is Button and b.has_meta("amateur_action"):
			b.disabled=busy or not bool(b.get_meta("amateur_action"))

func _mutable() -> bool:
	if not is_inside_tree() or pending or ui.active_page!="CAREER": return false
	if K.busy(ui):
		_message("Поставь время на паузу и дождись завершения текущего действия.")
		return false
	var current_lock:=R.recruitment_lock(ui.career)
	if not current_lock.is_empty():
		_message(Directory.reason(current_lock))
		return false
	return true

func _done(message: String,section: String="") -> void:
	pending=true
	if not section.is_empty(): ui.set_meta("contracts_amateur_section",section)
	Hub.refresh(ui,message)

func _team() -> void:
	var c: Dictionary=ui.career
	var width:=D.width(ui)
	var hero:=D.row(contents,width>=690,6)
	K.line(ui,hero,Five.fixtures(c),K.INK,15,true,true)
	var actions:=D.row(hero,width>=410,5)
	actions.size_flags_horizontal=Control.SIZE_SHRINK_END if width>=690 else Control.SIZE_EXPAND_FILL
	if not active and lock!="CONTRACT":
		K.button(ui,actions,"Подать заявку  →",_choose.bind("MIX"),true)
	K.button(ui,actions,"Турниры",_choose.bind("CUP"),active)
	if active: K.button(ui,actions,"Чат в LINK",Hub.MixUI.open.bind(ui))
	if active: K.button(ui,actions,"Календарь",Callable(ui,"_open_career_page").bind("CALENDAR"))
	if lock=="CONTRACT":
		K.line(ui,contents,"Состав клуба и календарь доступны в разделе «Мой состав». Здесь можно изучать любительские команды и сетку.",K.DIM,14,false,true)
		K.button(ui,contents,"Мой состав",Callable(ui,"_open_career_page").bind("ROSTER"),true)
		return
	var joined:=active and not str(club.get("origin_mix","")).is_empty()
	var can_edit:=not joined and lock.is_empty()
	var entries:=["you"]+members
	Five.build(ui,contents,entries,width,_confirm_remove if can_edit else Callable(),_choose.bind("INVITE") if lock.is_empty() else Callable(),false,joined)
	if not active and not members.is_empty():
		var agreed:=PackedStringArray()
		for id in members:
			agreed.append("%s · %d дн."%[A.owner(c,id).get("name",id),int(editing.requests.get(id,{}).get("days",3))])
		K.line(ui,contents,"После создания команды    "+"     ".join(agreed),K.TEAL,14,false,true)
	if active:
		if not joined: _reserve_panel(can_edit)
		_term_list(can_edit)
		var footer:=D.row(contents,width>=620,6)
		var subtitle:="За состав отвечает капитан микса." if joined else "Свою пятёрку можно менять между кубками."
		var missing:=R.match_reason(c)
		if not missing.is_empty(): subtitle=Directory.reason(missing)
		K.line(ui,footer,subtitle,K.DIM,14,false,true)
		if lock.is_empty():
			var exit:=K.button(ui,footer,"Покинуть состав",_confirm_leave)
			exit.set_meta("amateur_action",true)
	else:
		var footer:=D.row(contents,width>=620,6)
		var title:=LineEdit.new()
		title.name="AmateurTeamName"
		title.placeholder_text="Название команды  ·  2–24 символа"
		title.max_length=24
		title.text=str(editing.get("name",""))
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		title.custom_minimum_size.y=32
		footer.add_child(title)
		var create:=K.button(ui,footer,"Создать команду",_found.bind(title),true)
		create.name="CareerCreateAmateur"
		create.clip_text=false
		create.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		create.custom_minimum_size.y=40
		title.text_changed.connect(_title_changed.bind(create))
		_toggle_create(title.text,create)
		K.line(ui,contents,"Для своей команды нужно согласие четырёх друзей. Можно вместо этого присоединиться к готовому миксу во «Вакансиях».",K.DIM,14,false,true)

func _title_changed(value: String,create: Button) -> void:
	editing["name"]=value
	_toggle_create(value,create)

func _toggle_create(value: String,create: Button) -> void:
	var available:=lock.is_empty() and members.size()==4 and value.strip_edges().length()>=2 and value.strip_edges().length()<=24
	create.set_meta("amateur_action",available)
	create.disabled=not available or K.busy(ui)
	create.tooltip_text="Создать команду" if available else "Нужно название из 2–24 символов и четыре согласившихся друга."

func _found(title: LineEdit) -> void:
	if not _mutable(): return
	if P.create_amateur(ui.career,title.text): _done("Команда создана","TEAM")
	else: _message("Проверь название и согласие четырёх разных игроков. Состав мог измениться.")

func _confirm_remove(id: String) -> void:
	if not _mutable(): return
	var reserve: bool=active and id in club.get("reserves",[])
	var title:="Убрать из запаса?" if reserve else ("Освободить место в основе?" if active else "Убрать из заявки?")
	var hint:="Игрок покинет команду." if active else "Игрок выйдет из будущего состава."
	K.confirm(ui,self,title,_player_caption(id)+"\n"+hint+" Срок повторного приглашения сохранится.","Убрать",_remove.bind(id))

func _player_caption(id: String) -> String:
	var player:=A.owner(ui.career,id)
	return "%s  ·  %s"%[player.get("name",id),Five.Role.title(Five.Role.preferred(player),true)]

func _remove(id: String) -> void:
	if not _mutable(): return
	if R.remove(ui.career,id): _done("Место свободно.")
	else: _message("Состав изменился. Сейчас освободить это место нельзя.")

func _confirm_leave() -> void:
	if not _mutable(): return
	K.confirm(ui,self,"Покинуть команду?","Ты выйдешь из состава «%s». Результаты команды останутся в карьере."%str(club.get("name","")),"Покинуть",_leave)

func _leave() -> void:
	if not _mutable(): return
	if R.leave(ui.career): _done("Ты вышел из команды.","TEAM")
	else: _message("Сейчас покинуть команду нельзя.")

func _directory() -> void:
	var teams:=current=="MIX"
	options=ui.get_meta("amateur_view_"+current,{})
	var tools:=K.flow(contents,6)
	var query:=LineEdit.new()
	query.name="AmateurDirectoryQuery"
	query.placeholder_text="Название команды" if teams else "Ник FACEIT"
	query.text=str(options.get("q",""))
	query.clear_button_enabled=true
	query.max_length=48
	query.custom_minimum_size=Vector2(270,46)
	query.add_theme_font_override("font",K.Portal.Kit.REG)
	query.add_theme_font_size_override("font_size",19)
	query.add_theme_stylebox_override("normal",K.Portal.surface(K.DEEP,K.EDGE,8))
	query.add_theme_stylebox_override("focus",K.Portal.surface(K.DEEP,K.SKY,8))
	query.text_changed.connect(_filter.bind("q"))
	tools.add_child(query)
	if not teams:
		var roles:=["Все роли"]
		for role in Five.Role.ROLES: roles.append(Five.Role.title(str(role),true))
		K.picker(tools,roles,int(options.get("role",0)),"Предпочитаемая роль",_filter.bind("role"))
	var states:=["Все команды","Могу подать заявку","Только 4 / 5"] if teams else ["Все друзья","Можно пригласить","Недоступные"]
	K.picker(tools,states,int(options.get("show",0)),"Доступность",_filter.bind("show"))
	var sorts:=["Сначала вакансии","Победы ↓","Карты ↓","Название А–Я"] if teams else ["Сначала доступные","ELO ↓","Матчи ↓","Ник А–Я"]
	K.picker(tools,sorts,int(options.get("sort",0)),"Сортировка",_filter.bind("sort"))
	K.button(ui,tools,"Сбросить",_reset).custom_minimum_size.y=46
	list=D.column(contents)
	list.add_theme_constant_override("separation",3)
	var c: Dictionary=ui.career
	if teams:
		records=Directory.teams(c,"OWN" if active else lock)
	else:
		records=Directory.contacts(c,members)
	_page()

func _reset() -> void:
	if current=="MIX": ui.set_meta("contracts_open_mix","")
	ui.set_meta("amateur_view_"+current,{})
	build()

func _filter(value: Variant,key: String) -> void:
	options[key]=value
	options["page"]=0
	expanded=""
	_page()

func _jump(index: int) -> void:
	options["page"]=index
	expanded=""
	_page()
	K.top(ui)

func _page() -> void:
	expanded_detail=null
	expanded_toggle=null
	expanded_roster_ids=[]
	K.clear(list)
	var width:=D.width(ui)
	var teams:=current=="MIX"
	var replies:=current=="REPLIES"
	var small:=width<720.0
	var rows:=records if replies else Directory.filtered(records,teams,options)
	if not teams and not replies and not lock_message.is_empty():
		var mode:=int(options.get("show",0))
		if mode==1: rows=[]
		elif mode==2: rows=Directory.filtered(records,false,options.merged({"show":0},true))
	var chunk:=K.page_size(ui,small)
	var pages:=maxi(1,ceili(float(rows.size())/chunk))
	var page:=clampi(int(options.get("page",0)),0,pages-1)
	if teams and not expanded.is_empty():
		var found:=false
		for i in range(rows.size()):
			if rows[i]["id"]==expanded:
				page=floori(float(i)/chunk)
				found=true
				break
		if not found:
			expanded=""
			_message("Этой команды уже нет в списке.")
	options["page"]=page
	ui.set_meta("amateur_view_"+current,options)
	var bar:=D.row(list,true)
	var count:="Отклики" if replies else ("Команды" if teams else "Друзья FACEIT")
	var summary:="%s   ·   %d"%[count,rows.size()]
	if rows.size()!=records.size(): summary+=" из %d"%records.size()
	if teams and width>=620:
		var total:=0
		for data in records:
			if int(data["count"])==4: total+=1
		summary+="   ·   Вакансий: %d"%total
	K.line(ui,bar,summary,K.SKY,14,true,true)
	if pages>1: K.pager(ui,bar,page,pages,_jump)
	if rows.is_empty():
		if teams: ui.set_meta("contracts_open_mix","")
		var msg:="Ничего не найдено. Измени фильтры или сбрось поиск."
		if records.is_empty():
			msg="Ответов пока нет." if replies else ("В мире ещё нет любительских команд." if teams else "Нет свободных контактов в списке. Друзей можно найти на FACEIT.")
		elif not lock_message.is_empty() and int(options.get("show",0))==1:
			msg="Сейчас нет доступных действий. Выбери первый фильтр доступности, чтобы посмотреть весь список."
		const Notice=preload("res://scripts/workspace_notice.gd")
		var blank:=Notice.show_in(list,"maps/inferno.png",K.TEAL,"Отклики" if replies else ("Поиск микса" if teams else "Сбор команды"),msg,245)
		if teams or replies: Notice.action(blank,"К составу",K.TEAL,_choose.bind("TEAM"))
		if records.is_empty() and not replies and not teams:
			var next:=K.flow(list)
			K.button(ui,next,"Друзья на FACEIT",Callable(ui,"_open_faceit_social").bind("FRIENDS"))
			K.button(ui,next,"Вакансии команд",_choose.bind("MIX"),true)
		return
	if teams:
		ui.set_meta("contracts_open_mix",expanded)
		_team_header(width)
	elif not replies:
		if small:
			K.line(ui,list,"Игрок   ·   роль   ·   ELO",K.DIM,13,true)
		else:
			var heading:=Five.table_row(list,0)
			heading.custom_minimum_size.y=24
			K.cell(ui,heading,"Игрок",-1,K.DIM,true)
			_contact_columns(heading,{},width)
			K.cell(ui,heading,"Приглашение",227,K.DIM,true,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in range(page*chunk,mini(rows.size(),(page+1)*chunk)):
		var data: Dictionary=rows[i]
		if replies: _reply(data,i,width)
		elif teams: _mix(data,i,width)
		else: _contact(data,i,width)
	clock_controls(true)

func _contact_columns(row: Control,item: Dictionary,width: float) -> void:
	var remaining:=width-235
	var role_width:=Five.role_width(remaining)
	if item.is_empty():
		K.cell(ui,row,"Роль",role_width,K.DIM)
		K.cell(ui,row,"ELO",82 if remaining>=545 else 58,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
		if remaining>=870: K.cell(ui,row,"Матчи",68,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
		if remaining>=760: K.cell(ui,row,"ADR",58,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
		if remaining>=545: K.cell(ui,row,"K/D",52,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
		if remaining>=660: K.cell(ui,row,"Победы",82,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
		if remaining>=840: K.cell(ui,row,"Форма  ·  5",108,K.DIM,false,HORIZONTAL_ALIGNMENT_CENTER).tooltip_text="Пять последних матчей. Новый справа."
	else:
		Five.role_cell(ui,row,str(item["role"]),role_width)
		Five.elo_cell(ui,row,item,remaining)
		if remaining>=870: K.cell(ui,row,str(item["matches"]) if int(item["matches"])>=0 else "—",68,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
		if remaining>=545: Five.form(ui,row,item,remaining>=760,remaining>=660,remaining>=840)

func _contact(item: Dictionary,index: int,width: float) -> void:
	var row:=Five.table_row(list,index)
	Five.profile(ui,row,item)
	_contact_columns(row,item,width)
	var controls:=row
	if width<720:
		controls=Five.table_row(list,index)
		var total:=int(item["matches"])
		if width>=440: K.cell(ui,controls,"Матчей: %d"%total if total>=0 else "Матчей: —",-1,K.DIM)
		if width>=545: Five.form(ui,controls,item,false,true)
	var why:=str(item["why"])
	if not why.is_empty() or not lock_message.is_empty():
		_state(controls,why if not why.is_empty() else "—",width)
		return
	var id:=str(item["id"])
	var invite:=_action(controls,"В запас" if active and members.size()==4 else "Пригласить",_invite.bind(id,str(item["uid"])),width)
	invite.name="AmateurInvite_"+id

func _state(parent: Control,why: String,width: float) -> void:
	var tag:=K.cell(ui,parent,why,227 if width>=720 else -1,K.DIM if why=="—" else K.GOLD,false,HORIZONTAL_ALIGNMENT_RIGHT,13)
	tag.tooltip_text=why if why!="—" else lock_message

func _action(parent: Control,title: String,cb: Callable,width: float) -> Button:
	var spot:=D.row(parent,true,0)
	spot.custom_minimum_size.x=227 if width>=720 else 0
	spot.size_flags_horizontal=Control.SIZE_FILL if width>=720 else Control.SIZE_EXPAND_FILL
	spot.alignment=BoxContainer.ALIGNMENT_END
	var b:=K.button(ui,spot,title,cb,true)
	b.set_meta("amateur_action",true)
	return b

func _invite(id: String,uid: String) -> void:
	if not _mutable(): return
	var target:=Five.contact(id,R.Rules.contact_profile(ui.career,id))
	if not bool(target["known"]) or target["uid"]!=uid:
		_message("Профиль изменился. Открой список заново.")
		return
	_terms(id,uid,str(target.nick),false)

func _term_list(can_edit: bool) -> void:
	var bar:=K.flow(contents)
	K.line(ui,bar,"Обязательства",K.TEAL,14,true)
	for id in members+club.get("reserves",[]):
		var nick:=str(A.owner(ui.career,str(id)).get("name",id))
		var until:=R.Commitment.until_day(club,str(id))
		var left:=until-int(ui.career.day)
		var text:=nick+" · "+("по "+Dates.date_text(until-1) if left>0 else "свободен")
		if can_edit and left<=2 and int(ui.career.day)>int(club.get("commitments",{}).get(id,{}).get("start",0)):
			var button:=K.button(ui,bar,text+" · Обсудить",_terms.bind(str(id),"",nick,true))
			button.set_meta("amateur_action",true)
		else:
			K.line(ui,bar,text,K.DIM if left>2 else K.GOLD,14)
	K.line(ui,contents,"До указанной даты включительно игрок не уйдёт в клуб. Потом он останется в миксе, но сможет принять предложение.",K.DIM,13,false,true)

func _terms(id: String,uid: String,nick: String,renew: bool) -> void:
	if not _mutable(): return
	var proposal:=R.proposal(ui.career,id)
	K.clear(terms_box)
	terms_box.visible=true
	var panel:=K.block(terms_box,K.TEAL,12)
	K.line(ui,panel,nick+"  ·  "+("Продление" if renew else "Срок в составе"),K.TEAL,18,true,true)
	if int(proposal.days)==0:
		K.line(ui,panel,proposal.why+" Вернёмся к разговору с "+Dates.date_text(R.Commitment.until_day(club,id)+7)+".",K.GOLD,14,false,true)
		K.button(ui,panel,"Закрыть",terms_box.hide)
		K.top(ui)
		return
	K.line(ui,panel,"«%s»"%proposal.why,K.INK,16,false,true)
	var start:=int(ui.career.day)
	if renew: start=maxi(start,R.Commitment.until_day(club,id))
	var hint:="Срок начнётся после создания команды." if not active else "Отсчёт с "+Dates.date_text(start)+"."
	K.line(ui,panel,hint+" В этот период игрок не перейдёт в клуб.",K.DIM,14,false,true)
	var bar:=K.flow(panel,10)
	K.line(ui,bar,"Готов на срок до %d дн."%int(proposal.days),K.TEAL,16,true)
	var reply:=K.line(ui,panel,"",K.GOLD,16,true,true)
	reply.hide()
	for days in R.Commitment.TERMS:
		var action:=_agree.bind(id,uid,nick,renew,days)
		if days>int(proposal.days):
			action=_counter.bind(reply,int(proposal.days))
		var term:=K.button(ui,bar,"%d дн."%days,action,days==int(proposal.days))
		term.custom_minimum_size=Vector2(104,46)
		term.add_theme_font_size_override("font_size",19)
		term.tooltip_text=("Предложить %d дн." if days>int(proposal.days) else "Договориться на %d дн.")%days
		term.set_meta("amateur_action",true)
	K.button(ui,bar,"Отмена",terms_box.hide).custom_minimum_size=Vector2(112,46)
	K.top(ui)

func _counter(reply: Label,limit: int) -> void:
	reply.text="«Так долго не готов. Давай на %d дн. или меньше?»"%limit
	reply.show()

func _agree(id: String,uid: String,nick: String,renew: bool,days: int) -> void:
	if not _mutable(): return
	if terms_day!=int(ui.career.day):
		build()
		return
	if renew:
		var answer:=R.renew_term(ui.career,id,days)
		var msg:="Договорились по "+Dates.date_text(R.Commitment.until_day(club,id)-1) if answer=="ACCEPTED" else Directory.reason(answer)
		_done(nick+" · "+msg)
		return
	var target:=Five.contact(id,R.Rules.contact_profile(ui.career,id))
	if not bool(target["known"]) or target["uid"]!=uid:
		_message("Профиль изменился. Открой список заново.")
		return
	var result:=R.invite(ui.career,id,days)
	var message:=Directory.reason(result)
	if result=="ACCEPTED": message=("Вступил в запас" if id in club.get("reserves",[]) else "Принял приглашение")+" · %d дн."%days
	elif result=="DECLINED": message="Отклонил приглашение. Повтор с "+Dates.date_text(int(ui.career["day"])+R.Cooldown)
	_done(str(target["nick"])+"  ·  "+message)

func _team_header(width: float) -> void:
	if width<720: return
	var row:=Five.table_row(list,0)
	row.custom_minimum_size.y=24
	K.cell(ui,row,"Команда  ·  нажми для состава",-1,K.DIM,true)
	K.cell(ui,row,"Игроки",68,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
	K.cell(ui,row,"Карты",68,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
	K.cell(ui,row,"Победы",68,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
	if width>=920: K.cell(ui,row,"Титулы",68,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
	K.cell(ui,row,"Заявка",227,K.DIM,true,HORIZONTAL_ALIGNMENT_RIGHT)

func _mix(item: Dictionary,index: int,width: float) -> void:
	var row:=Five.table_row(list,index)
	var key:=str(item["id"])
	var vacancy:=int(item["count"])==4
	var b:=K.button(ui,row,("▾   " if expanded==key else "›   ")+str(item["nick"]),_expand.bind(key))
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text=true
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.tooltip_text=str(item["nick"])+" · Состав"
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	K.cell(ui,row,"%d / 5"%int(item["count"]),68,K.TEAL if vacancy else K.DIM,true,HORIZONTAL_ALIGNMENT_RIGHT)
	if width>=720:
		for field in ["matches","wins","titles"]:
			if field=="titles" and width<920: continue
			K.cell(ui,row,str(item[field]),68,K.INK,false,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		row=Five.table_row(list,index)
		if width>=475: K.cell(ui,row,"%d карт  ·  %d побед"%[item["matches"],item["wins"]],175,K.DIM)
	var why:=str(item["why"])
	if why.is_empty():
		var apply:=_action(row,"Подать заявку",_apply.bind(key,int(item["roster_stamp"])),width)
		apply.name="AmateurApply_"+key
	else:
		_state(row,"Вакансия   ·   4/5" if vacancy and not lock_message.is_empty() else why,width)
	if key==expanded:
		expanded_detail=K.block(list,K.SKY,5)
		expanded_detail.name="AmateurExpandedRoster"
		expanded_toggle=b
		_refresh_expanded_roster(_mix_roster(key),width)

func _mix_roster(key: String) -> Array:
	var squad: Dictionary=ui.career.get("living_world",{}).get("mixes",{}).get(key,{})
	return squad.get("roster",[])

func _refresh_expanded_roster(ids: Array,width: float) -> void:
	var focus:=get_viewport().gui_get_focus_owner()
	var focus_id:=""
	if is_instance_valid(focus) and expanded_detail.is_ancestor_of(focus):
		focus_id=str(focus.get_meta("profile_id",""))
	expanded_roster_ids=ids.duplicate()
	K.clear(expanded_detail)
	if ids.is_empty():
		K.line(ui,expanded_detail,"Состав недоступен.",K.DIM)
	else:
		Five.build(ui,expanded_detail,ids,width-20,Callable(),Callable(),false,true,ids.size())
		K.line(ui,expanded_detail,"Статистика FACEIT показана только для открытых или предоставленных профилей.",K.DIM,13,false,true)
	if not focus_id.is_empty():
		for node in expanded_detail.find_children("*","Button",true,false):
			if node is Button and node.get_meta("profile_id","")==focus_id and node.is_visible_in_tree() and not node.disabled:
				node.grab_focus()
				return
		# After consent is withdrawn, never leave focus on a stale profile
		# or jump into another player's row.
		if is_instance_valid(expanded_toggle) and expanded_toggle.is_visible_in_tree():
			expanded_toggle.grab_focus()

func _expand(key: String) -> void:
	expanded="" if expanded==key else key
	_page()
	if not expanded.is_empty(): get_tree().process_frame.connect(_focus_team.bind(key),CONNECT_ONE_SHOT)

func _focus_team(key: String) -> void:
	if not is_inside_tree() or current!="MIX" or key!=expanded or not is_instance_valid(ui.page_scroll): return
	var detail:=list.find_child("AmateurExpandedRoster",true,false) as Control
	if is_instance_valid(detail) and detail.is_visible_in_tree(): ui.page_scroll.ensure_control_visible(detail)

func _apply(key: String,stamp: int) -> void:
	if not _mutable(): return
	var squad: Dictionary=ui.career.get("living_world",{}).get("mixes",{}).get(key,{})
	var ids: Array=squad.get("roster",[]).duplicate()
	if hash(ids)!=stamp:
		_message("Состав изменился. Проверь игроков и подай заявку ещё раз.")
		refresh_visible()
		return
	if not members.is_empty():
		K.confirm(ui,self,"Подать заявку?","Если команда примет тебя, твой черновой состав будет распущен.","Подать заявку",_send.bind(key,ids))
	else: _send(key,ids)

func _send(key: String,ids: Array) -> void:
	if not _mutable(): return
	var squad: Dictionary=ui.career.get("living_world",{}).get("mixes",{}).get(key,{})
	if squad.is_empty() or ids!=squad.get("roster",[]):
		_message("Состав изменился. Проверь игроков и подай заявку ещё раз.")
		return
	var title:=Directory.team_title(squad,key)
	var result:=R.apply_to_mix(ui.career,key)
	if result=="ACCEPTED":
		_done("Ты в составе «%s»."%title,"TEAM")
	elif result=="DECLINED":
		_done(title+"  ·  Заявка отклонена. Повтор с "+Dates.date_text(int(ui.career["day"])+R.Cooldown))
	else: _done(title+"  ·  "+Directory.reason(result))

func _review_team(key: String) -> void:
	# Locate the row by stable key, never by a potentially repeated team name.
	ui.set_meta("contracts_open_mix",key)
	ui.set_meta("amateur_view_MIX",{})
	_choose("MIX")
	if not expanded.is_empty(): get_tree().process_frame.connect(_focus_team.bind(key),CONNECT_ONE_SHOT)

func _reply(item: Dictionary,index: int,width: float) -> void:
	var row:=Five.table_row(list,index)
	var day:=int(item["day"])
	K.cell(ui,row,Dates.date_text(day) if day>0 else "—",94,K.DIM)
	if width>=620: K.cell(ui,row,str(item["type"]),120,K.SKY,true)
	var account: Dictionary=item.get("profile",{})
	var target:=str(item.get("target",""))
	if bool(account.get("known",false)): Five.profile(ui,row,account)
	elif not target.is_empty():
		var b:=K.button(ui,row,str(item["label"])+"   ›",_review_team.bind(target))
		b.clip_text=true
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.tooltip_text="Открыть состав «%s»"%str(item["label"])
	else: K.cell(ui,row,str(item["label"]),-1,K.INK,true)
	if width<620:
		row=Five.table_row(list,index)
		K.cell(ui,row,str(item["type"]),107,K.SKY)
	var status:=str(item["status"])
	var outcome:=Directory.reason(status)
	if outcome.is_empty(): outcome="Нет ответа в записи"
	if bool(item["member"]): outcome+="   ·   в составе"
	elif status=="DECLINED" and day>0 and day+R.Cooldown>int(ui.career["day"]): outcome+="   ·   повтор с "+Dates.date_text(day+R.Cooldown)
	K.cell(ui,row,outcome,258 if width>=620 else -1,K.TEAL if status=="ACCEPTED" else K.GOLD,false,HORIZONTAL_ALIGNMENT_RIGHT)

func _reserve_panel(can_edit: bool) -> void:
	var reserves: Array=club.get("reserves",[])
	var bar:=K.flow(contents)
	K.line(ui,bar,"Запас  %d / 2"%reserves.size(),K.TEAL,14,true)
	if can_edit and reserves.size()<2 and members.size()==4:
		K.button(ui,bar,"+ Пригласить в запас",_choose.bind("INVITE"))
	if club.has("promotion_note"): K.line(ui,contents,str(club.promotion_note),K.GOLD,13,false,true)
	if reserves.is_empty(): return
	var cards:=K.flow(contents,12)
	for id in reserves:
		var card:=K.block(cards,K.TEAL,9,K.DEEP)
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",12)
		card.add_child(row)
		var person:=A.owner(ui.career,str(id))
		var role:=Five.Role.preferred(person)
		K.cell(ui,row,str(person.get("name",id)),-1,K.INK,true,HORIZONTAL_ALIGNMENT_LEFT,18).custom_minimum_size.x=150
		K.line(ui,row,Five.Role.title(role,true),Five.Role.ink(role),16,true)
		if not can_edit: continue
		var swap:=MenuButton.new()
		swap.text="В основу вместо…  ▾"
		swap.flat=false
		swap.custom_minimum_size.y=46
		swap.add_theme_font_override("font",K.Portal.Kit.BOLD)
		swap.add_theme_font_size_override("font_size",18)
		swap.add_theme_color_override("font_color",K.SKY)
		swap.add_theme_stylebox_override("normal",K.Portal.surface(K.PAPER,K.EDGE,8))
		for state in ["hover","pressed","hover_pressed","focus"]:
			swap.add_theme_stylebox_override(state,K.Portal.surface(Color("#284661"),K.SKY,8))
		var popup:=swap.get_popup()
		K.style_popup(popup)
		for member in members: popup.add_item(_player_caption(str(member)))
		popup.index_pressed.connect(_swap.bind(str(id),members.duplicate()))
		row.add_child(swap)
		K.button(ui,row,"Убрать из запаса",_confirm_remove.bind(id)).custom_minimum_size.y=46

func _swap(index: int,id: String,options_list: Array) -> void:
	if not _mutable() or index<0 or index>=options_list.size(): return
	if R.swap_reserve(ui.career,id,str(options_list[index])): _done("Состав обновлён","TEAM")

func _week_panel() -> void:
	var panel:=K.block(contents,K.TEAL,6)
	var captain:=str(club.get("origin_mix","")).is_empty()
	var week:=Schedule.week(club)
	var start:=Schedule.preferred(club)
	var head:=K.flow(panel)
	K.line(ui,head,"План недели",K.INK,16,true)
	K.button(ui,head,"− 30 мин",_shift.bind(-30)).disabled=not captain or start<=960
	K.line(ui,head,Dates.clock_text(start),K.TEAL,16,true)
	K.button(ui,head,"+ 30 мин",_shift.bind(30)).disabled=not captain or start>=1260
	var row:=K.flow(panel)
	for i in 7:
		var b:=K.button(ui,row,"%s · %s"%[Schedule.DAYS[i],Schedule.LABELS[week[i]]],_cycle.bind(i),week[i] in ["TRAIN","SCRIM"])
		b.disabled=not captain
		b.name="TeamDay%d"%i
		b.tooltip_text="Нажми для смены занятия. Индивидуальный день оставляет время для личных тренировок."
	K.line(ui,panel,"Нажимай дни для смены занятий. Новый план начнёт действовать завтра. Ищем общее окно с 16 до 23 ч. Кубок важнее прака." if captain else "Расписание выбирает капитан микса.",K.DIM,13,false,true)
	var stats:=Hub.TeamLife.summary(ui.career,Hub.TeamLife.own_key(ui.career))
	var five:=Schedule.current_five(ui.career)
	var tactics: Array=[]
	for map_name in five.get("maps",{}): tactics.append("%s %d"%[map_name,int(five.maps[map_name])])
	K.line(ui,panel,"Сыгранность пятёрки · %d совместных занятий и карт   /   Репутация у скаутов · %d из 100"%[int(five.get("sessions",0)),int(stats.get("scout_reputation",0))],K.TEAL,14,true,true)
	if not tactics.is_empty(): K.line(ui,panel,"Тактика по картам   ·   "+ "   ·   ".join(tactics),K.INK,14,false,true)
	var rules=preload("res://scripts/match_controller_rules.gd")
	K.line(ui,panel,"Мотивация · %s  /  развитие %.1f%%  /  сила %+.2f"%[rules.mood(ui.career),100.0*rules.training_factor(ui.career),rules.motivation_modifier(ui.career)],K.DIM,14,false,true)
	var rows: Array=[]
	for id in ["you"]+members+club.get("reserves",[]):
		var person: Dictionary=ui.career if id=="you" else A.owner(ui.career,id)
		var attendance: Dictionary=stats.get("attendance",{}).get(id,{})
		var label: String="Ты" if id=="you" else str(person.get("name",id))
		if id!="you": label+=" ("+rules.temperament(person)+")"
		rows.append("%s %d/%d"%[label,int(attendance.get("present",0)),int(attendance.get("planned",0))])
	K.line(ui,panel,"Посещаемость   ·   "+"   ·   ".join(rows),K.DIM,13,false,true)
	var notice:=str(ui.career.get("team_life",{}).get("notice",""))
	if not notice.is_empty(): K.line(ui,panel,notice,K.GOLD,14,true,true)

func _cycle(i: int) -> void:
	if not _mutable() or not R.active(ui.career) or not str(club.get("origin_mix","")).is_empty(): return
	var week:=Schedule.week(club)
	var keys:=Schedule.LABELS.keys()
	week[i]=keys[(keys.find(week[i])+1)%keys.size()]
	club["week_v1"]=week
	_done("План недели обновлён","SCHEDULE")

func _shift(delta: int) -> void:
	if not _mutable() or not R.active(ui.career) or not str(club.get("origin_mix","")).is_empty(): return
	club["preferred_time"]=clampi(Schedule.preferred(club)+delta,960,1260)
	_done("Предпочтительное время обновлено","SCHEDULE")
