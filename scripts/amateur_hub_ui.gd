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
const D = preload("res://scripts/cyber_design.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Art = preload("res://scripts/visual_assets.gd")
const INK := Color("#dbe8f5")
const LIME := Color("#b1e675")
const AMBER := Color("#e9b86c")
const SURFACE := Color("#152331")
const K=preload("res://scripts/contracts_kit.gd")
const Five=preload("res://scripts/contracts_lineup.gd")
const Names=preload("res://scripts/game_data.gd")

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

static func refresh(ui,message: String="") -> void:
	ui.set_meta("amateur_notice",message)
	var saves: Node=ui.get_tree().root.get_node_or_null("SaveManager")
	if saves!=null and not bool(saves.stage_career(ui.career)):
		ui.set_meta("amateur_notice","Ошибка сохранения. Изменения пока только в памяти.")
	var desk: Node=ui.page_container.get_node_or_null("CareerContractsDesk")
	if is_instance_valid(desk) and desk.has_method("refresh_amateur"):
		desk.call("refresh_amateur")
	else: ui._show_page("CAREER")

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
	var desk: VBoxContainer=load("res://scripts/amateur_workspace.gd").new()
	parent.add_child(desk)
	desk.call("setup",ui)

static func team_name(e: Dictionary,i: int) -> String:
	return OpenStats.team_name(e,i)

static func fixture(ui,parent: Control,e: Dictionary,stage: int,a: int,b: int) -> void:
	var played: Dictionary={}
	for row in e["results"]:
		if int(row["round"])==stage and int(row["a"])==a and int(row["b"])==b: played=row
	var human:=Circuit.Format.human_index(e)
	var card:=K.block(parent,K.TEAL if human>=0 and human in [a,b] else K.EDGE,6,K.DEEP)
	label(ui,card,"ПОЛУФИНАЛ  /  BO1" if stage==0 else "ФИНАЛ  /  BO%d"%int(e.get("final_bo",1)),11,LIME,true)
	for index in [a,b]:
		var won: bool=not played.is_empty() and int(played["winner"])==index and index>=0
		K.line(ui,card,("✓  " if won else "    ")+team_name(e,index),LIME if won else INK,14,won,true)
	if not played.is_empty():
		if played["kind"]=="PLAYED":
			label(ui,card,"Итог"+"  ·  "+str(played["score"]),16,LIME,true)
			if not played.get("maps",[]).is_empty():
				for map_row in played["maps"]:
					label(ui,card,str(map_row["map"])+"  ·  "+str(map_row["score"])+"  ·  "+team_name(e,int(map_row["winner"])),12,D.MUTED)
			elif not str(played.get("map","")).is_empty(): label(ui,card,str(played["map"]),12,D.MUTED)
			OpenStats.map_links(ui,card,e,played)
		else: label(ui,card,"Технический результат",12,AMBER,true)
	else: label(ui,card,Calendar.date_text(Circuit.Format.final_day(e) if stage==1 else int(e["start"]))+"  ·  18:00",12,D.MUTED)

const MixUI=preload("res://scripts/link_mix_ui.gd")

static func _register(ui,day: int,room: String) -> void:
	if K.busy(ui): return
	if Circuit.Ballot.apply(ui.career,day,room): refresh(ui,"Заявка отправлена. Подтверждение придёт в чат микса.")
	else: refresh(ui,"Условия изменились. Проверь состав и срок заявки.")

static func _open_month(ui) -> void:
	ui.set_meta("hltv_tours_calendar_day",int(ui.career.day))
	ui.set_meta("hltv_tours_mode",3)
	ui.set_meta("TournamentWorkspace",0)
	ui._open_career_page("TOURNAMENTS")

static func build_circuit(ui,parent: Control,_locked: bool) -> void:
	var c: Dictionary=ui.career
	var panel:=K.block(parent,K.SKY)
	var head:=D.row(panel,D.width(ui)>=710,6)
	K.heading(ui,head,"Турниры миксов","cup",K.TEAL)
	K.button(ui,head,"Календарь турниров",_open_month.bind(ui))
	var s:=Circuit.state(c)
	var e:=Circuit.current(c)
	var room:=Circuit.Ballot.Groups.team_key(c)
	if R.active(c):
		K.button(ui,head,"Чат микса в LINK" if Circuit.Ballot.Groups.registered(c) else "Создать профиль LINK",MixUI.open.bind(ui),true)
	else: K.line(ui,panel,"Для участия собери пятёрку или вступи в микс.",K.GOLD,14,true,true)
	K.line(ui,panel,"Заявки до 22:00 накануне. Полуфиналы и финал в разные дни в 18:00. Формат финала зависит от кубка.",K.DIM,14,false,true)
	if s.archive.is_empty(): K.line(ui,panel,"Первый розыгрыш только для ROOKIE.",K.GOLD,14,true,true)
	var cups:=D.row(panel,D.width(ui)>=860,9)
	for day in Circuit.Format.upcoming(c):
		var draw:=Circuit.Format.edition(day)
		var row:=K.block(cups,K.TEAL if draw.final_bo==3 else K.GOLD,9,K.DEEP)
		var choice:=Circuit.Ballot.decision(c,day)
		K.line(ui,row,str(draw.name),K.INK,17,true,true)
		K.line(ui,row,"%s   ·   18:00   ·   BO1"%Calendar.date_text(day),K.DIM,14,false,true)
		K.line(ui,row,"Финал   ·   %s   ·   BO%d"%[Calendar.date_text(day+1),draw.final_bo],K.SKY,14,true,true)
		K.line(ui,row,K.cash(int(draw.prize))+" каждому победителю",K.TEAL,14,true,true)
		var status:=str(choice.get("status",""))
		if status.is_empty() and Circuit.Ballot.captain(c)=="you":
			var reason:=Circuit.Ballot.entry_reason(c,day)
			if not reason.is_empty():
				K.line(ui,row,reason,K.GOLD,14,true,true)
				continue
			var register:=K.button(ui,row,"Подать заявку",_register.bind(ui,day,room),true)
			register.name="AmateurRegisterCup_%d"%day
			register.set_meta("amateur_action",true)
		elif R.active(c):
			var caption: String={"ENTER":"Заявка подана","VOTE":"Голосование в LINK","PASS":"Пропускаем"}.get(status,"Решение в чате микса")
			K.line(ui,row,caption,K.SKY,14,true,true)
	if e.is_empty():
		if s["archive"].is_empty(): return
		e=s["archive"][0]
		K.line(ui,panel,"Прошлый розыгрыш   ·   чемпион: "+team_name(e,int(e.get("champion",-1))),K.GOLD,15,true,true)
	else:
		var next:=D.row(panel,D.width(ui)>=640,6)
		var reserve:=Circuit.player_reserve(c,int(e["day"]))
		var subtitle:=Five.fixtures(c)
		if reserve>0: subtitle+="   ·   резерв %d карт / %d энергии"%[reserve,reserve*Calendar.MATCH_ENERGY]
		K.line(ui,next,subtitle,K.SKY,14,true,true)
		K.button(ui,next,"Календарь",Callable(ui,"_open_career_page").bind("CALENDAR"))
	K.line(ui,panel,"%s   ·   $%d каждому победителю"%[e.get("name","Open Circuit Cup"),e.get("prize",Circuit.PRIZE)],K.INK,16,true,true)
	if e.get("teams",[]).size()<4: return
	var bracket:=D.row(panel,D.width(ui)>=810,6)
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
	return Names.club_display_name(key) if not key.begins_with("mix_") else "Команда из архива"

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
	var title: String="КУБОК · ПРОТОКОЛ" if kind=="CUP" else "ПРАК · ПРОТОКОЛ" if kind=="SCRIM" else ("ТРЕНИРОВКА · ОТЧЁТ" if kind=="TRAIN" else "ОТМЕНА · ОТЧЁТ")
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
	var title:="Кубок" if kind=="CUP" else "Прак" if kind=="SCRIM" else ("Пропуск" if kind=="MISSED" else "Тренировка")
	var subtitle:=str(event.get("detail",""))
	if not report.is_empty():
		var opponent:=_team_title(c,str(report.get("opponent_key",report.get("opponent",""))),report.get("opponent_team",{}))
		subtitle=opponent+"   ·   "+str(report.get("own",0))+":"+str(report.get("enemy",0))+"   ·   "+subtitle
	var row:=Five.table_row(parent,index)
	K.cell(ui,row,Calendar.date_text(int(event.get("day",0))),94,K.DIM)
	K.cell(ui,row,title,108,K.SKY if kind=="SCRIM" else (K.GOLD if kind=="MISSED" else K.TEAL),true)
	var b:=K.button(ui,row,(subtitle if not subtitle.is_empty() else "Подробности")+"   ›",_open_history.bind(ui,detail,c,key,event))
	b.name="TeamLifeHistoryEvent_%d_%d"%[int(event.get("day",0)),index]
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text=true
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL

static func _open_history(ui,detail: VBoxContainer,c: Dictionary,key: String,event: Dictionary) -> void:
	_show_history_detail(ui,detail,c,key,event)
	K.top(ui)

static func _open_session(ui,detail: VBoxContainer,c: Dictionary,key: String,slot: Dictionary) -> void:
	_show_session_detail(ui,detail,c,slot,key)
	K.top(ui)

static func _change_team_history_page(page: int,ui,parent: Control,key: String,own: bool) -> void:
	var pages: Dictionary=ui.get_meta("TeamLifeHistoryPages",{})
	pages[key]=maxi(0,page)
	ui.set_meta("TeamLifeHistoryPages",pages)
	K.clear(parent)
	build_team_life(ui,parent,key,own)
	K.top(ui)

static func build_team_life(ui,parent: Control,key: String,own: bool) -> void:
	var c: Dictionary=ui.career
	var detail:=surface(ui,parent,true)
	detail.name="TeamLifeEventDetail"
	_hide_detail(detail)
	var panel:=K.block(parent,K.SKY,6)
	panel.name="TeamLifePanel"
	var stats:=TeamLife.summary(c,key)
	var summary:="Тренировки: %d   ·   Праки: %d   ·   Пропуски: %d"%[int(stats.get("training",0)),int(stats.get("scrims",0)),int(stats.get("missed",0))]
	var head:=D.row(panel,D.width(ui)>=610)
	K.heading(ui,head,"Сегодня   ·   "+Calendar.date_text(int(c.day)),"calendar")
	K.line(ui,head,summary,K.DIM,14,false,true)
	K.button(ui,head,"Календарь",Callable(ui,"_open_career_page").bind("CALENDAR"))
	var appointments:=TeamLife.day_sessions(c,key,int(c["day"]))
	if appointments.is_empty(): K.line(ui,panel,"На сегодня нет командных занятий.",K.DIM,14,false,true)
	for slot in appointments:
		var at:=int(slot.get("start",TeamLife.TIME))
		var scrim:=str(slot.get("kind","TRAIN"))=="SCRIM"
		var duration:=int(slot.get("duration",100 if scrim else 90))
		var row:=D.row(panel,D.width(ui)>=610,6)
		K.line(ui,row,Calendar.clock_text(at)+" – "+Calendar.clock_text(at+duration),K.SKY,14,true)
		var heading:=TeamLife.focus_label(slot,true)
		for other in slot.get("teams",[]):
			if str(other["key"])!=key: heading+="   ·   "+_team_title(c,str(other["key"]))
		K.line(ui,row,heading,K.INK,14,false,true)
		if bool(slot.get("done",false)): K.line(ui,row,"Старт обработан",K.DIM)
		elif own: K.line(ui,row,"%d энергии"%(Calendar.MATCH_ENERGY if scrim else Calendar.TRAIN_ENERGY),K.GOLD)
		var tile:=K.button(ui,row,"Составы   ›",_open_session.bind(ui,detail,c,key,slot))
		tile.name="TeamLifeSession_%d"%at
	var history: Array=stats.get("history",[])
	var pages: Dictionary=ui.get_meta("TeamLifeHistoryPages",{})
	var chunk:=K.page_size(ui)
	var count:=maxi(1,ceili(float(history.size())/chunk))
	var page:=clampi(int(pages.get(key,0)),0,count-1)
	var bar:=D.row(parent,true)
	K.line(ui,bar,"История команды   ·   %d"%history.size(),K.INK,15,true,true)
	if count>1: K.pager(ui,bar,page,count,_change_team_history_page.bind(ui,parent,key,own))
	if stats.has("history_full_since"):
		K.line(ui,parent,"Полная история с игрового дня %d."%int(stats["history_full_since"]),K.DIM,13,false,true)
	if stats.has("history_may_be_truncated_before"):
		K.line(ui,parent,"До дня %d в старой версии могли сохраниться не все записи."%int(stats["history_may_be_truncated_before"]),K.GOLD,13,false,true)
	if history.is_empty(): K.line(ui,parent,"Пока нет завершённых занятий и матчей.",K.DIM,14,false,true)
	for index in range(page*chunk,mini(history.size(),(page+1)*chunk)):
		_history_button(ui,parent,history[index],index,c,key,detail)

static func _promotion(ui,accepted: bool) -> void:
	if K.busy(ui) or not R.can_recruit(ui.career): return
	if Promotion.accept(ui.career,accepted):
		refresh(ui,"Предложение принято." if accepted else "Предложение отклонено.")
	else: refresh(ui,"Предложение недоступно. Проверь срок, привязку и состав.")

static func build_promotion(ui,parent: Control,locked: bool) -> void:
	var c: Dictionary=ui.career
	var panel:=K.block(parent,K.SKY)
	panel.name="TeamPromotionPanel"
	K.heading(ui,panel,"Выход в Т3","crown",K.GOLD)
	var offer: Dictionary=Promotion.state(c)["offer"]
	var status:=str(offer.get("status",""))
	var active_offer: bool=status in ["PENDING","ACCEPTED"]
	if active_offer:
		var head:=D.row(panel,D.width(ui)>=590,6)
		K.line(ui,head,Names.club_display_name(str(offer["tag"]))+"   ·   "+Calendar.date_text(int(offer["day"])),K.INK,17,true,true)
		K.line(ui,head,"Тебе $%d в день"%int(offer["human"].get("daily",0)),K.TEAL,14,true)
		var entries:=[]
		for role in offer["team"]["roles"]:
			entries.append({"id":str(offer["team"]["roles"][role]),"role":str(role)})
		Five.build(ui,panel,entries,D.width(ui)-22,Callable(),Callable(),true)
		var ready:=P.profile_link_ready(c)
		if not ready:
			K.line(ui,panel,"Восстанови привязку FACEIT к LINK, чтобы оформить переход. Публиковать связь не обязательно.",K.GOLD,14,false,true)
			K.button(ui,panel,"Привязать FACEIT к LINK",Callable(ui,"_open_pro_link_setup"),true)
		if status=="ACCEPTED":
			K.line(ui,panel,"Принято. Ждём трансферного окна." if ready else "Предложение принято, оформление приостановлено.",K.GOLD,14,true,true)
		elif int(c["day"])>=int(offer.get("day",0)):
			K.line(ui,panel,"Срок ответа уже истёк.",K.GOLD)
		elif not locked:
			var actions:=K.flow(panel)
			var accept:=K.button(ui,actions,"Принять предложение",_promotion.bind(ui,true),true)
			accept.set_meta("amateur_action",ready)
			var decline:=K.button(ui,actions,"Отказаться",_promotion.bind(ui,false))
			decline.set_meta("amateur_action",true)
	elif not status.is_empty(): K.line(ui,panel,"Предыдущее предложение закрыто.",K.DIM)
	var proof:=Promotion.evidence(c,"player",["you"]+R.members(c))
	var wr:=100.0*int(proof["wins"])/maxi(1,int(proof["maps"]))
	K.line(ui,panel,"Путь в Т3 всей пятёркой",K.INK,16,true)
	var grid:=GridContainer.new()
	grid.columns=4 if D.width(ui)>=830 else 2
	panel.add_child(grid)
	for goal in [["Карты кубка",int(proof["maps"]),Promotion.MIN_MAPS],["Победы",int(proof["wins"]),Promotion.MIN_WINS],["Трофеи",int(proof["titles"]),Promotion.MIN_TITLES],["Победы, %",wr,55]]:
		var item:=D.column(grid)
		item.add_theme_constant_override("separation",3)
		var achieved:=float(goal[1])>=float(goal[2])
		var color:=K.TEAL if achieved else K.GOLD
		K.line(ui,item,"%s   ·   %.0f / %d"%[goal[0],goal[1],goal[2]],color,14,true,true)
		item.add_child(ui._progress(clampf(100.0*float(goal[1])/maxf(1.0,float(goal[2])),0,100),color))
	K.line(ui,panel,"В зачёт идут только сыгранные карты кубка этой пятёркой. Для перехода нужны бюджет клуба и истекающие контракты.",K.DIM,14,false,true)
