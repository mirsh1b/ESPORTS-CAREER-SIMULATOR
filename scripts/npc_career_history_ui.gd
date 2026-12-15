extends RefCounted
const Calendar = preload("res://scripts/career_calendar.gd")
const Data = preload("res://scripts/game_data.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")
const HUD = preload("res://scripts/faceit_profile_hud.gd")
const Finish = preload("res://scripts/faceit_profile_finish.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const Graph = preload("res://scripts/npc_career_history_chart.gd")
const MatchDetails = preload("res://scripts/profile_match_details_ui.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Pro = preload("res://scripts/pro_career.gd")
const AwardsUI = preload("res://scripts/awards_ui.gd")
const SeasonUI = preload("res://scripts/faceit_season_ui.gd")
const INK := Color("#dbe6f2")
const MUTED := Color("#9aa9bb")
const GREEN := Color("#bcf06a")
const RED := Color("#f27479")
const PAGE_SIZE := 6

static func words(_ui,_en: String,ru: String) -> String:
	return ru

static func line(ui,parent: Control,text: String,tint: Color=INK, font_size: int=13, strong: bool=false) -> Label:
	var label: Label = ui._label(text,font_size,tint,strong)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

static func _metric(ui, parent: Control, heading: String, value: String, hint: String="") -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 100
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",1)
	parent.add_child(box)
	line(ui,box,heading,MUTED,11)
	var label := line(ui,box,value,INK,20,true)
	label.tooltip_text=hint
	label.mouse_filter=Control.MOUSE_FILTER_PASS

static func build(ui,parent: Control,p: Dictionary) -> Dictionary:
	var report := Chronicle.report(ui.career,p)
	var id:=str(p.get("id",""))
	report["profile_id"]=id
	if id!="you": report["samples"]=_public_samples(report["samples"])
	var root := HUD.panel(ui,parent,"ХРОНИКА КАРЬЕРЫ / ДОСЬЕ ИГРОКА",Color("#a34c25"))
	root.name = "NPCCareerChronicle"
	root.add_theme_constant_override("separation",6)
	var summary := HFlowContainer.new()
	summary.add_theme_constant_override("h_separation",12)
	summary.add_theme_constant_override("v_separation",4)
	root.add_child(summary)
	var peak:=int(p.get("elo",0))
	for sample in report["samples"]: peak=maxi(peak,int(sample[1]))
	HUD.metric(ui,summary,"ПИК ELO В АРХИВЕ",str(peak),HUD.ORANGE)
	HUD.metric(ui,summary,"МАТЧИ ЗА КАРЬЕРУ",str(int(p.get("matches",0))))
	HUD.metric(ui,summary,"УЧТЁННАЯ ЗАРПЛАТА","$%d"%int(report["wages"]),HUD.GREEN)
	HUD.metric(ui,summary,"УЧТЁННЫЕ ПРИЗОВЫЕ","$%d"%int(report["prizes"]),HUD.CYAN)
	var note := line(ui,root,"Данные с игрового дня %d · более ранние сведения могут отсутствовать" % int(report["since"]),MUTED,11)
	note.tooltip_text="Если в старом сохранении нет сведений об OVR, зарплатах или командах, они не отображаются." if id=="you" else "Если в старом сохранении нет сведений о рейтинге, зарплатах или командах, они не отображаются."
	note.mouse_filter=Control.MOUSE_FILTER_PASS
	root.add_child(HSeparator.new())
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation",4)
	tabs.add_theme_constant_override("v_separation",4)
	root.add_child(tabs)
	var body := VBoxContainer.new()
	body.name="ChronicleBody"
	body.add_theme_constant_override("separation",5)
	root.add_child(body)
	var options := {"OVERVIEW":"Динамика","TEAMS":"Команды","MATCHES":"Лучшие матчи","PHASES":"Подъёмы и спады","SEASONS":"Сезоны","HONORS":"Награды"}
	report["seasons"] = archived_seasons(ui.career,id)
	for key in options:
		var section := str(key)
		var button: Button = ui._button(str(options[key]),_render.bind(ui,body,report,id,section,0),false)
		button.name="ChronicleTab"+section
		button.toggle_mode=true
		button.custom_minimum_size.y=28
		HUD.button(ui,button,section=="OVERVIEW")
		tabs.add_child(button)
	_render(ui,body,report,id,"OVERVIEW",0)
	return report

static func _open_match_record(ui,id: String,entry: Dictionary) -> void:
	var profile: Dictionary={}
	if id=="you": profile=ui.career.duplicate(false)
	else: profile=Accounts.owner(ui.career,Accounts.owner_id(id)).duplicate(false)
	if profile.is_empty(): profile={"id":id,"name":id}
	if not profile.has("id"): profile["id"]=Accounts.owner_id(id)
	if not profile.has("name"): profile["name"]=str(profile.get("player_name",profile["id"]))
	MatchDetails.open(ui,profile,entry.duplicate(true))

static func _open_team_record(ui,tag: String) -> void:
	var club: Dictionary=Pro.team(tag,ui.career)
	if not club.is_empty(): ui._open_club_page(tag)

static func highlights(ui,parent: Control,report: Dictionary) -> void:
	var card:=HUD.panel(ui,parent,"АРХИВ / ЛУЧШИЙ МАТЧ",Color("#465c65"))
	card.name="CareerBestMatchHud"
	var best: Array=report.get("best",[])
	if best.is_empty():
		line(ui,card,"Пока нет записанных матчей с рейтингом.",MUTED,12)
		return
	var entry: Dictionary=best[0]
	var identity:=HBoxContainer.new()
	card.add_child(identity)
	var map_name:=str(entry.get("map",""))
	if map_name in Art.MAPS: identity.add_child(Art.view(Art.map_art(map_name),Vector2(66,42)))
	var title:=VBoxContainer.new()
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.add_child(title)
	line(ui,title,map_name if not map_name.is_empty() else "Матч",INK,16,true)
	line(ui,title,str(entry.get("source",""))+" · "+str(entry.get("score","")),MUTED,12)
	var metrics:=HFlowContainer.new()
	metrics.add_theme_constant_override("h_separation",10)
	card.add_child(metrics)
	_metric(ui,metrics,"RATING","%.2f"%float(entry["rating"]))
	_metric(ui,metrics,"K/D/A","%d/%d/%d"%[int(entry["kills"]),int(entry["deaths"]),int(entry["assists"])])
	if int(entry.get("day",-999999))!=-999999:
		line(ui,card,"Дата: "+archive_date(int(entry["day"])),MUTED,11)
	var profile_id:=str(report.get("profile_id",""))
	if not profile_id.is_empty():
		var open_match: Button=ui._button("ОТКРЫТЬ ПРОТОКОЛ МАТЧА  ↗",_open_match_record.bind(ui,profile_id,entry.duplicate(true)),false)
		open_match.tooltip_text="Открыть сохранённый протокол; недостающие данные не подменяются"
		open_match.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		HUD.button(ui,open_match)
		card.add_child(open_match)

static func _render(ui,body: VBoxContainer,report: Dictionary,id: String,section: String,page: int) -> void:
	var tabs: Node=body.get_parent().get_child(body.get_index()-1)
	for tab in tabs.get_children():
		if tab is Button:
			var active: bool=tab.name=="ChronicleTab"+section
			tab.set_pressed_no_signal(active)
			HUD.button(ui,tab,active)
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	body.set_meta("section",section)
	body.set_meta("page",page)
	match section:
		"OVERVIEW": _overview(ui,body,report)
		"TEAMS": _list(ui,body,report,id,section,page,report["teams"].duplicate())
		"MATCHES": _list(ui,body,report,id,section,page,report["best"].duplicate())
		"PHASES": _list(ui,body,report,id,section,page,report["phases"].duplicate())
		"SEASONS": _seasons(ui,body,report,id,page)
		"HONORS":
			var awards:=HUD.panel(ui,body,"ТУРНИРНЫЕ НАГРАДЫ",Color("#645333"))
			AwardsUI.profile(ui,awards,id)
			var seasonal:=HUD.panel(ui,body,"НАГРАДЫ FACEIT",Color("#465c65"))
			SeasonUI.profile(ui,seasonal,id)
			if seasonal.get_child_count()==1:
				line(ui,seasonal,"Пока нет зафиксированных наград сезона.",MUTED,12)

# The graph model for a public NPC contains no hidden third column.
# Keep the saved chronicle and the controlled player's graph intact.
static func _public_samples(points: Array) -> Array:
	var visible: Array=[]
	for point in points:
		if point is Array and point.size()>=2: visible.append([point[0],point[1]])
	return visible

static func _overview(ui,body: Control,report: Dictionary) -> void:
	var points: Array=report["samples"]
	var own: bool=str(report.get("profile_id",""))=="you"
	var charts := HFlowContainer.new()
	charts.add_theme_constant_override("h_separation",12)
	charts.add_theme_constant_override("v_separation",6)
	body.add_child(charts)
	for column in ([1,2] if own else [1]):
		var chart_box := HUD.panel(ui,charts)
		(chart_box.get_parent().get_parent() as Control).custom_minimum_size.x=238
		line(ui,chart_box,"ELO" if column==1 else "OVR",INK,14,true)
		var graph := Graph.new()
		graph.name="CareerEloGraph" if column==1 else "CareerOvrGraph"
		graph.setup(points,column,str(ui.ui_language))
		chart_box.add_child(graph)
		var known: Array=points.filter(func(row): return float(row[column])>=0.0)
		if known.size()<2:
			line(ui,chart_box,"Недостаточно данных",MUTED,11)
		else:
			var divisor := 1.0 if column==1 else 10.0
			var best := -INF
			var worst := INF
			for row in known:
				best=maxf(best,float(row[column])/divisor)
				worst=minf(worst,float(row[column])/divisor)
			var delta := (float(known[-1][column])-float(known[0][column]))/divisor
			line(ui,chart_box,"Пик %.1f · мин. %.1f · %+.1f" % [best,worst,delta],GREEN if delta>=0 else RED,11)
	if points.is_empty():
		line(ui,body,"Динамика за 28 дней: пока мало данных.",MUTED,12)
		return
	var current: Array=points[-1]
	var previous: Array=[]
	for sample in points:
		if int(sample[0])>=int(current[0])-28 and float(sample[2 if own else 1])>=0.0:
			previous=sample
			break
	if previous.is_empty() or int(previous[0])>=int(current[0]):
		line(ui,body,"Динамика за 28 дней: пока мало данных.",MUTED,12)
		return
	var days:=int(current[0])-int(previous[0])
	var elo_delta:=int(current[1])-int(previous[1])
	if own:
		var ovr_delta:=(float(current[2])-float(previous[2]))/10.0
		line(ui,body,"Изменение за %d дн.: OVR %+.1f · ELO %+d" % [days,ovr_delta,elo_delta],GREEN if ovr_delta>=0 else RED,12)
	else:
		line(ui,body,"Изменение за %d дн.: ELO %+d" % [days,elo_delta],GREEN if elo_delta>=0 else RED,12)

static func _list(ui,body: VBoxContainer,report: Dictionary,id: String,section: String,page: int,rows: Array) -> void:
	if rows.is_empty():
		line(ui,body,"Пока нет записей.",MUTED)
		return
	if section!="MATCHES": rows.reverse()
	var pages := maxi(1,ceili(float(rows.size())/PAGE_SIZE))
	page=clampi(page,0,pages-1)
	var start := page*PAGE_SIZE
	var finish := mini(rows.size(),start+PAGE_SIZE)
	if pages>1:
		var pager:=HBoxContainer.new()
		body.add_child(pager)
		var prev: Button=ui._button("←",_render.bind(ui,body,report,id,section,page-1),false)
		prev.name="ChroniclePrev"
		prev.disabled=page==0
		HUD.button(ui,prev)
		prev.custom_minimum_size.x=38
		pager.add_child(prev)
		HUD.label(ui,pager,"%d / %d · %d %s" % [page+1,pages,rows.size(),"записей"],12,MUTED).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var next: Button=ui._button("→",_render.bind(ui,body,report,id,section,page+1),false)
		next.name="ChronicleNext"
		next.disabled=page>=pages-1
		HUD.button(ui,next)
		next.custom_minimum_size.x=38
		pager.add_child(next)

	for i in range(start,finish):
		var row = rows[i]
		var entry := HUD.panel(ui,body)
		var item: Control
		if section=="MATCHES":
			if not row is Dictionary: continue
			var head:=HBoxContainer.new()
			head.add_theme_constant_override("separation",10)
			entry.add_child(head)
			var rank_label:=HUD.label(ui,head,"#%02d"%(i+1),15,HUD.ORANGE,true)
			rank_label.custom_minimum_size.x=38
			var map_name:=str(row["map"])
			if map_name in Art.MAPS: head.add_child(Art.view(Art.map_art(map_name),Vector2(70,42)))
			var info:=VBoxContainer.new()
			info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			head.add_child(info)
			item=line(ui,info,map_name+"  ·  "+str(row["score"]),INK,16,true)
			var match_date:=MatchDate.format(row.get("started_at",-1))
			var date_caption: String
			if int(row["day"])==-999999:
				date_caption="Время начала не сохранено" if match_date.is_empty() else MatchDate.label(row.get("started_at",-1),ui.ui_language=="ru")
			else:
				date_caption=archive_date(int(row["day"]))+"  ·  "+match_date if not match_date.is_empty() else archive_date(int(row["day"]))+"  ·  Время начала не сохранено"
			line(ui,info,str(row["source"])+"  ·  "+date_caption,MUTED,11)
			var open_match: Button=ui._button("ОТКРЫТЬ МАТЧ  ↗",_open_match_record.bind(ui,id,row.duplicate(true)),false)
			open_match.name="ChronicleMatchDetails_"+str(i)
			open_match.custom_minimum_size.y=30
			open_match.tooltip_text="Открыть подробный протокол матча"
			HUD.button(ui,open_match)
			info.add_child(open_match)
			var kda:=VBoxContainer.new()
			kda.custom_minimum_size.x=92
			head.add_child(kda)
			HUD.label(ui,kda,"K/D/A",10,MUTED)
			HUD.label(ui,kda,"%d/%d/%d"%[int(row["kills"]),int(row["deaths"]),int(row["assists"])],18,INK,true)
			var rating:=VBoxContainer.new()
			head.add_child(rating)
			rating.custom_minimum_size.x=65
			HUD.label(ui,rating,"РЕЙТИНГ",10,MUTED)
			HUD.label(ui,rating,"%.2f"%float(row["rating"]),22,HUD.CYAN,true)
		else:
			if not row is Array or row.size()!=2: continue
			var until := int(rows[i-1][0]) if i>0 else int(report["day"])
			var value := str(row[1])
			var title := value
			var color := INK
			if section=="TEAMS":
				if value.is_empty(): title="Свободный агент"
				elif value.begins_with("MIX:"): title="Микс · "+value.substr(4)
				else: title=club_name(value)
			else:
				title="Кризис мотивации" if value=="SETBACK" else ("Подъём" if value=="FOCUSED" else "Стабильный период")
				color=RED if value=="SETBACK" else (GREEN if value=="FOCUSED" else MUTED)
			var timeline:=HBoxContainer.new()
			entry.add_child(timeline)
			if section=="TEAMS" and not value.is_empty() and not value.begins_with("MIX:"):
				timeline.add_child(Art.view(Art.logo(value),Vector2(34,34)))
			var content:=VBoxContainer.new()
			content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			timeline.add_child(content)
			if section=="TEAMS" and not value.is_empty() and not value.begins_with("MIX:") and not Pro.team(value,ui.career).is_empty():
				var team_link: Button=ui._button(title+"  ↗",_open_team_record.bind(ui,value),false)
				team_link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				team_link.alignment=HORIZONTAL_ALIGNMENT_LEFT
				team_link.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
				team_link.tooltip_text=title+" · Открыть страницу команды"
				HUD.button(ui,team_link)
				content.add_child(team_link)
				item=team_link
			else:
				item=line(ui,content,title,color,15,true)
			var start_day:=int(row[0])
			# Transitions mark the first day of the next stage; duration is exclusive of that boundary.
			var span:=maxi(0,until-start_day+(1 if i==0 else 0))
			var dates:=archive_date(start_day)+" — "+archive_date(maxi(start_day,until-(0 if i==0 else 1)))
			line(ui,content,dates+"  ·  "+"%d дн."%span,MUTED,11)
			if i==0:
				var latest:=HUD.label(ui,timeline,"ПОСЛЕДНЯЯ ЗАПИСЬ",10,HUD.CYAN,true)
				latest.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		item.name="ChronicleRecord"+str(i)
		item.custom_minimum_size.y=30 if item is Button else 22

# Prehistory days can be negative, so Calendar.date_text's clamp to day 1 is unsuitable.
static func archive_date(day: int) -> String:
	var date:=Time.get_datetime_dict_from_unix_time(Calendar.EPOCH+(day-1)*86400)
	return "%02d.%02d.%04d"%[int(date["day"]),int(date["month"]),int(date["year"])]

static func club_name(tag: String) -> String:
	for division in Data.scene_rosters():
		for team in division["teams"]:
			if str(team["tag"])==tag: return str(team["name"])
	return tag

# Only the retained top-20 and own-account archive can support a season card.
# Partial seasons remain visible but never become medals. Missing ranks stay unknown.
static func archived_seasons(c: Dictionary,id: String) -> Array:
	var key:=id
	if id=="you":
		var active:=str(c.get("faceit_accounts",{}).get("active",""))
		if active.is_empty(): return []
		key="you:"+active
	var result: Array=[]
	var archive: Variant=c.get("faceit_season_awards",{}).get("archive",{})
	if not archive is Dictionary: return result
	for season in archive.values():
		if not season is Dictionary: continue
		var row: Dictionary={}
		var own: Variant=season.get("own",{})
		if own is Dictionary and own.get(key) is Dictionary: row=own[key]
		else:
			var top: Variant=season.get("top",[])
			if top is Array:
				for candidate in top:
					if candidate is Dictionary and str(candidate.get("id",""))==key:
						row=candidate
						break
		if row.is_empty() or int(row.get("rank",0))<=0: continue
		result.append({"number":int(season.get("number",0)),"rank":int(row["rank"]),"elo":int(row.get("elo",0)),"gain":int(row.get("gain",0)),"played":int(row.get("played",0)),"partial":bool(season.get("partial",true)),"start_day":int(season.get("tracked_from",season.get("start_day",1))),"end_day":int(season.get("end_day",1))})
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a["partial"]!=b["partial"]: return not bool(a["partial"])
		if a["rank"]!=b["rank"]: return int(a["rank"])<int(b["rank"])
		if a["elo"]!=b["elo"]: return int(a["elo"])>int(b["elo"])
		return int(a["number"])>int(b["number"]))
	return result

static func _seasons(ui,body: VBoxContainer,report: Dictionary,id: String,page: int) -> void:
	var rows: Array=report.get("seasons",[])
	var note:=line(ui,body,"Итоговые позиции в архиве · сначала полные сезоны. Хранятся топ-20 и собственные аккаунты.",MUTED,11)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if rows.is_empty():
		line(ui,body,"Для этого аккаунта пока нет итоговых позиций в архиве.",MUTED,13)
		return
	var pages:=maxi(1,ceili(float(rows.size())/PAGE_SIZE))
	page=clampi(page,0,pages-1)
	body.set_meta("page",page)
	if pages>1:
		var pager:=HBoxContainer.new()
		body.add_child(pager)
		var prev: Button=ui._button("←",_render.bind(ui,body,report,id,"SEASONS",page-1),false)
		prev.name="ChroniclePrev"
		prev.disabled=page==0
		HUD.button(ui,prev)
		prev.custom_minimum_size.x=38
		pager.add_child(prev)
		HUD.label(ui,pager,"%d / %d"%[page+1,pages],12,MUTED).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var next: Button=ui._button("→",_render.bind(ui,body,report,id,"SEASONS",page+1),false)
		next.name="ChronicleNext"
		next.disabled=page>=pages-1
		HUD.button(ui,next)
		next.custom_minimum_size.x=38
		pager.add_child(next)
	var flow:=HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",8)
	flow.add_theme_constant_override("v_separation",8)
	body.add_child(flow)
	for i in range(page*PAGE_SIZE,mini(rows.size(),(page+1)*PAGE_SIZE)):
		var r: Dictionary=rows[i]
		var partial:=bool(r["partial"])
		var tint:=Color("#d4ad5d") if int(r["rank"])==1 and not partial else HUD.CYAN if not partial else MUTED
		var card:=HUD.panel(ui,flow,"",tint.darkened(0.55))
		card.name="ChronicleSeason%d"%int(r["number"])
		(card.get_parent().get_parent() as Control).custom_minimum_size.x=220
		var header:=HBoxContainer.new()
		card.add_child(header)
		HUD.label(ui,header,"СЕЗОН %d"%int(r["number"]),13,INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		HUD.label(ui,header,"#%d"%int(r["rank"]),25,tint,true)
		line(ui,card,"НЕПОЛНЫЙ УЧЁТ" if partial else "ЧЕМПИОН" if int(r["rank"])==1 else "ИТОГОВАЯ ПОЗИЦИЯ",tint,11,true)
		HUD.label(ui,card,"%d ELO"%int(r["elo"]),23,INK,true)
		line(ui,card,"%+d ELO  ·  "%int(r["gain"])+"%d матчей"%int(r["played"]),HUD.GREEN if int(r["gain"])>0 else RED if int(r["gain"])<0 else MUTED,12)
		line(ui,card,archive_date(int(r["start_day"]))+" — "+archive_date(int(r["end_day"])),MUTED,11)

static func details(ui,parent: Control) -> VBoxContainer:
	var content:=VBoxContainer.new()
	content.name="ChronicleProfileDetails"
	content.add_theme_constant_override("separation",6)
	var toggle: Button=ui._button("Подробности профиля"+"  ▾",func(): pass,false)
	toggle.name="ChronicleDetailsToggle"
	toggle.toggle_mode=true
	toggle.toggled.connect(func(open: bool):
		content.visible=open
		toggle.text="Скрыть подробности профиля"+"  ▴" if open else "Подробности профиля"+"  ▾"
	)
	parent.add_child(toggle)
	parent.add_child(content)
	content.hide()
	return content
