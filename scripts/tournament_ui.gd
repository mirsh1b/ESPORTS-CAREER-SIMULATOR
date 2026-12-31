extends "res://scripts/tournament_ui/kit.gd"

static func restore_result(ui,origin: Dictionary) -> void:
	if not is_instance_valid(ui) or not ui.is_inside_tree() or ui.active_page!="TOURNAMENTS": return
	ui.page_scroll.set_deferred("scroll_vertical",int(origin.get("scroll",0)))
	if not bool(origin.get("modal",false)):
		_focus.call_deferred(ui.page_container,str(origin.get("focus","")))
		return
	var reference: Dictionary=origin.get("event",{})
	if reference.is_empty(): return
	# The archive is authoritative if the exact edition still has a live copy.
	for where in ["archive","events"]:
		var stored: Array=ui.career.get("tournaments",{}).get(where,[])
		for event in stored:
			if event is Dictionary and ReportRoutes.identity(event)==reference:
				_results(ui,event,origin)
				return

static func build(ui) -> void:
	var c: Dictionary = ui.career
	var s := Cups.state(c).duplicate(false)
	# Preview is a UI projection; never append these controls/fields to a save.
	# Project the first registration in a private copy for new careers
	# opened before the official clock has activated the calendar.
	var forecast:=s.duplicate(false)
	if not Cups.Schedule.enabled(forecast):
		Cups.Schedule.activate(forecast,int(c.day)+int(int(c.get("calendar",{}).get("minute",0))>=Dates.CUP_TIME))
	s["ui_cup_calendar"]=Cups.calendar_preview({"tournaments":forecast},6)
	var amateur:=Circuit.state(c)
	hub(ui,s,amateur)

static func hub(ui,s: Dictionary,amateur: Dictionary) -> void:
	var nav := VBoxContainer.new()
	nav.name="TournamentStudioNavigation"
	ui.page_container.add_child(nav)
	var pages:=UIStrings.workspace_tabs(ui,ui.page_container,"TournamentWorkspace",["Обзор","Расписание и сетки","Результаты"])
	var tabs:=pages[0].get_parent() as TabContainer
	tabs.tabs_visible=false
	tabs.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var studio:=Studio.new()
	pages[0].add_child(studio)
	var mode:=_studio_mode(ui)
	var load_page:=func(index: int):
		if index>0 and pages[index].get_child_count()==0: _filtered(ui,pages[index],s,amateur,index)
	var switch_page:=func(index: int):
		if Sheet.locked(ui):return
		if index==1 and not studio.events.is_empty() and not ui.has_meta("tournament_event_key"):
			var selected:=studio._event(studio.current_id)
			if selected.origin in ["preview","active"]:
				studio._set_page(1)
				return
		tabs.current_tab=index
		load_page.call(index)
		ui.page_scroll.set_deferred("scroll_vertical",0)
	var show_navigation:=func(index: int):
		_clear(nav)
		studio.build_navigation(nav,index,switch_page)
	tabs.tab_changed.connect(load_page)
	tabs.tab_changed.connect(show_navigation)
	var route:=_studio_route.bind(ui,tabs,pages,s,amateur)
	var pick_mode:=func(selected: int):
		if selected not in range(1,6) or not is_instance_valid(ui) or ui.active_page!="TOURNAMENTS": return
		_store_studio_mode(ui,selected)
		studio.change_view(selected)
		tabs.current_tab=0
		show_navigation.call(0)
		_focus.call_deferred(nav,"TournamentMode%d"%selected)
		ui.page_scroll.set_deferred("scroll_vertical",0)
	studio.setup(ui,_studio_events(ui,s,amateur),int(ui.career["day"]),mode,route,pick_mode)
	show_navigation.call(tabs.current_tab)
	load_page.call(tabs.current_tab)
	# Keep the career tools and ranking links available below the studio.
	_summary(ui,pages[0],s)
	if ui.has_meta("LinkMixCupDestination"):
		load("res://scripts/link_mix_cup_ui.gd").show_destination(ui,tabs,pages,_open_cup)

static func _studio_mode(ui) -> int:
	if ui.has_meta("hltv_tours_mode"): return clampi(int(ui.get_meta("hltv_tours_mode")),1,5)
	var config:=ConfigFile.new()
	var candidate:=1
	if config.load(_studio_config(ui))==OK:
		var stored: Variant=config.get_value("interface","view",1)
		if stored is int and int(stored) in range(1,6): candidate=int(stored)
	ui.set_meta("hltv_tours_mode",candidate)
	return candidate

static func _studio_config(ui) -> String:
	return str(ui.preferences_path)+".tournament-view.cfg"

static func _store_studio_mode(ui,mode: int) -> void:
	if _studio_mode(ui)==mode: return
	ui.set_meta("hltv_tours_mode",mode)
	# This is only an interface preference; no career save or simulation.
	var config:=ConfigFile.new()
	config.set_value("interface","view",mode)
	config.save(_studio_config(ui))

static func _studio_events(ui,s: Dictionary,amateur: Dictionary) -> Array[Dictionary]:
	var today:=int(ui.career["day"])
	var rows: Array[Dictionary]=[]
	var seen: Dictionary={}
	for i in range(TIERS.size()):
		var tier: String=TIERS[i]
		var live:=_event(s,amateur,i)
		if not live.is_empty() and (i!=0 or int(live.get("start",0))>0):
			var entry:=_studio_entry(live,tier,"active",s,today)
			rows.append(entry)
			seen[entry.id]=true
		if i==0:
			for cup in _mix_previews(ui,live):
				var open:=_studio_entry(cup,tier,"preview",s,today)
				rows.append(open)
				seen[open.id]=true
			continue
		var found:=false
		for preview in s.get("ui_cup_calendar",[]):
			if not preview is Dictionary or preview.get("tier","")!=tier or not _playoff(preview): continue
			if bool(preview.get("finished",false)) or int(preview.get("end",0))<today: continue
			if seen.has(_event_key(preview,i)): continue
			var prospect:=_studio_entry(preview,tier,"preview",s,today)
			rows.append(prospect)
			seen[prospect.id]=true
			found=true
		if not found and live.is_empty():
			var date:=int(s.get("next_start",0))
			var horizon:=({"start":date,"edition":int(s.get("edition",0))+1} if date>0 else {})
			rows.append(_studio_entry(horizon,tier,"placeholder",s,today))
	# Keep exact archive editions (including old groups) searchable.
	var archive: Array[Dictionary]=[]
	for bucket in [s.get("archive",[]),amateur.get("archive",[])]:
		for event in bucket:
			if not event is Dictionary or str(event.get("tier","OPEN")) not in TIERS: continue
			var entry:=_studio_entry(event,str(event.get("tier","OPEN")),"archive",s,today)
			if seen.has(entry.id):
				# An archived exact edition is the authority if both copies exist.
				rows=rows.filter(func(e: Dictionary) -> bool: return e.id!=entry.id)
				archive=archive.filter(func(e: Dictionary) -> bool: return e.id!=entry.id)
			seen[entry.id]=true
			archive.append(entry)
	archive.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a.end)>int(b.end))
	rows.append_array(archive)
	return rows

static func _studio_entry(event: Dictionary,tier: String,origin: String,s: Dictionary,today: int) -> Dictionary:
	var i:=TIERS.find(tier)
	var title:=str(event.get("name","Open Circuit Cup" if i==0 else Cups.TITLES[i-1]))
	var prize:=int(event.get("prize",Circuit.PRIZE)) if i==0 else int(event.get("prize",Cups.PURSES[i-1]))
	var e:=StudioData.row(event,tier,origin,title,prize,_end_day(event),today)
	if tier=="OPEN":
		e.series=StudioData.open_rows(event,e,origin=="archive")
	elif _playoff(event):
		var schedule:=_playoff_slots(event)
		var official:=Playoffs.receipts(event)
		var in_progress:=_playoff_live(s,event)
		for slot in schedule:
			var id:=str(slot.get("id",""))
			var code:=str(slot.get("stage",""))
			var phase:=Cups.Circuit.STAGES
			if not phase.has(code): continue
			var saved:=Playoffs.match_for(slot,official)
			var active: Dictionary=in_progress.slots.get(id,{}) if saved.is_empty() else {}
			var recipe:=saved if not saved.is_empty() else active
			var status: String="live" if not active.is_empty() else ("technical" if bool(saved.get("forfeit",false)) else ("done" if not saved.is_empty() else ("unconfirmed" if str(slot.get("state","")) in ["VOID","DONE"] else "next")))
			var match_view:Dictionary=StudioData.match_row(id,str(phase[code]),int(slot.get("day",0)),int(slot.get("best_of",1)),str(slot.get("a","")),str(slot.get("b","")),status,recipe,Dates.clock_text(int(slot.get("minute",1080))),["","QF","SF","FINAL"].find(code))
			if code in ["OPEN","LOWER","UPPER","DECIDER"]:
				var group:=int(slot.slot)/2 if code=="OPEN" else int(slot.slot)
				match_view["group"]=group
				match_view.stage="Группа %s · %s"%["ABCD"[group],phase[code]]
			match_view["feeds"]=slot.get("from",[]).duplicate()
			e.series.append(match_view)
		for q in event.get("qualifiers",[]):
			if not q is Dictionary: continue
			var id:=str(q.get("id",""))
			var status:=str(q.get("status",""))
			var a:=str(q.get("a",""))
			var b:=str(q.get("b",""))
			if id.is_empty() or a.is_empty() or b.is_empty() or a==b: continue
			var state_code: String="live" if in_progress.qualifiers.has(id) else str({"PLAYED":"done","WALKOVER":"technical","VOID":"unconfirmed"}.get(status,"next"))
			var report: Dictionary={}
			if state_code=="done" and str(q.get("winner","")) in [a,b]:
				report={"a_maps":1 if q.winner==a else 0,"b_maps":1 if q.winner==b else 0}
			e.qualifiers.append(StudioData.match_row(id,"Квалификация",int(q.get("day",0)),1,a,b,state_code,report,StudioData.fixture_hour(),0))
	elif int(event.get("start",0))>0:
		var slots:=_pro_schedule(event,s,_ranked(event))
		for j in range(slots.size()):
			var slot: Dictionary=slots[j]
			var report: Dictionary=slot.get("match",{})
			var final:=bool(slot.get("final",false))
			var status: String="live" if bool(slot.get("live",false)) else ("technical" if bool(report.get("forfeit",false)) else ("done" if not report.is_empty() else ("unconfirmed" if origin=="archive" else "next")))
			var id:=str(report.get("id",""))
			if id.is_empty(): id="%s-legacy-%d"%[e.id,j]
			var row:=StudioData.match_row(id,"Финал" if final else "Групповой этап",int(report.get("day",slot.day)),3 if final else 1,str(slot.a),str(slot.b),status,report,StudioData.fixture_hour(),j)
			if final: e.series.append(row)
			else: e.qualifiers.append(row)
	for m in e.series+e.qualifiers:
		if m.status=="live":
			e.state="live"
			e.phase=m.stage
			break
	return e

static func _studio_route(kind: String,row: Dictionary,selection: Dictionary,focus: String,ui,tabs: TabContainer,pages: Array[VBoxContainer],s: Dictionary,amateur: Dictionary) -> void:
	if row.is_empty() or not is_instance_valid(ui) or ui.active_page!="TOURNAMENTS" or Sheet.locked(ui): return
	if kind=="link":
		Mix.open(ui)
		return
	if kind=="registration":
		registration(ui)
		return
	if kind in ["schedule","series","results"]: ui.page_scroll.set_deferred("scroll_vertical",0)
	var origin:=str(row.origin)
	var tier:=str(row.source.get("tier","OPEN" if row.tier=="AM" else row.tier))
	var index:=TIERS.find(tier)
	if index<0: return
	var event: Dictionary=row.source
	var match_row: Dictionary=selection.get("series",{}) if kind=="map" else selection
	if kind=="map" and tier=="OPEN":
		var idx:=int(match_row.index)
		var pair: Array=event.get("finalists",[]) if idx==2 else [idx*2,idx*2+1]
		var played:=_open_result(event,idx,pair)
		var board:=int(selection.map.get("board_index",-1))
		if board>=0 and board<played.get("maps",[]).size() and OpenStats._has_board(played.maps[board]):
			OpenStats._open(ui,event,played,board)
		return
	if kind=="map" or (kind=="series" and match_row.get("status","") in ["done","technical"] and tier!="OPEN"):
		var records:=_snapshot_records(event)
		var facts:=ReportRoutes.facts(ui,event,records)
		var receipt:=_studio_match_receipt(records,match_row)
		if kind=="map":
			var wanted: Dictionary=selection.get("map",{})
			for actual in receipt.get("maps",[]):
				var rid:=int(actual.get("report_id",0))
				if rid<=0 or not facts.confirmed_ids.has(rid): continue
				var exact_id:=int(wanted.get("serial",0))
				if (exact_id==0 or int(actual.get("map_id",0))==exact_id) and str(actual.get("map",""))==str(wanted.get("name","")) and str(actual.get("a",""))==str(wanted.get("a","")) and str(actual.get("b",""))==str(wanted.get("b","")):
					ReportRoutes.queue(rid,focus.validate_node_name(),ui,event)
					return
			_results(ui,event)
			return
		var series_key:=str(receipt.get("series_report_key",""))
		if not series_key.is_empty():
			ReportRoutes.queue(series_key,focus.validate_node_name(),ui,event)
			return
		if str(match_row.get("stage",""))=="Квалификация":
			for qualifier in event.get("qualifiers",[]):
				if qualifier is Dictionary and str(qualifier.get("id",""))==str(match_row.get("id","")) and facts.confirmed_ids.has(int(qualifier.get("map_id",0))):
					ReportRoutes.queue(int(qualifier["map_id"]),focus.validate_node_name(),ui,event)
					return
		_results(ui,event)
		return
	if origin=="archive":
		if tier!="OPEN":
			_results(ui,event)
		else:
			tabs.current_tab=2
			_clear(pages[2])
			var back:=Desk.action(ui,pages[2],"Ко всем результатам",func(): _filtered(ui,pages[2],s,amateur,2),Desk.GOLD)
			back.name="StudioOpenArchiveBack"
			_open_cup(ui,pages[2],event,true)
		return
	if kind=="results" and not event.is_empty() and origin=="active" and tier!="OPEN":
		_results(ui,event)
		return
	if kind=="results" and tier!="OPEN":
		ui.set_meta("cup_filter_2",index+1)
		tabs.current_tab=2
		_filtered(ui,pages[2],s,amateur,2)
		return
	ui.set_meta("cup_filter_1",index+1)
	ui.set_meta("tournament_event_key",_event_key(event,index))
	var stage:=int(match_row.get("index",-1)) if kind=="series" else -1
	if tier=="OPEN" and stage>=0: stage=3 if stage==2 else 0
	ui.set_meta("tournament_stage",stage)
	tabs.current_tab=1
	_filtered(ui,pages[1],s,amateur,1)

static func _studio_match_receipt(records: Array,m: Dictionary) -> Dictionary:
	var matches: Array[Dictionary]=[]
	for record in records:
		if not record is Dictionary: continue
		if str(record.get("id",""))==str(m.get("id","")) or (not str(m.get("id","")).is_empty() and int(record.get("day",0))==int(m.get("day",-1)) and _pair_matches(record,m)):
			matches.append(record)
	return matches[0] if matches.size()==1 else {}

static func _newest(s: Dictionary,amateur: Dictionary) -> Dictionary:
	var latest: Dictionary={}
	var end_day: int=0
	for archive in [s.get("archive",[]),amateur.get("archive",[])]:
		for event in archive:
			if not event is Dictionary: continue
			var day:=_end_day(event)
			if day>end_day:
				latest=event
				end_day=day
	return latest

static func open_tier(ui,tier: String) -> void:
	ui.set_meta("TournamentWorkspace",1)
	ui.set_meta("cup_filter_1",TIERS.find(tier)+1)
	ui.remove_meta("tournament_event_key")
	ui.remove_meta("tournament_stage")
	ui._open_career_page("TOURNAMENTS")

static func _summary(ui,parent: Control,s: Dictionary) -> void:
	var c: Dictionary=ui.career
	var margin:=MarginContainer.new()
	margin.add_theme_constant_override("margin_left",32)
	margin.add_theme_constant_override("margin_right",32)
	margin.add_theme_constant_override("margin_bottom",46)
	parent.add_child(margin)
	var box:=Desk.card(margin,Desk.LINE,Desk.PANEL,7)
	box.name="CyberTournamentSummary"
	var summary:=Sheet.flow(box,22)
	Sheet.cell(ui,summary,"  Моя карьера",0,Desk.INK,true,HORIZONTAL_ALIGNMENT_LEFT,22)
	Sheet.cell(ui,summary,UIStrings.career_status(ContractData.status(c),ui.ui_language),0,Desk.SILVER,true,HORIZONTAL_ALIGNMENT_LEFT,19)
	Sheet.cell(ui,summary,"Трофеи  %d"%int(s["player_titles"]),0,Desk.SILVER,true,HORIZONTAL_ALIGNMENT_LEFT,19)
	Sheet.cell(ui,summary,"Личные призовые  $"+Desk.Kit.grouped(int(s["player_prize"])),0,Desk.SILVER,true,HORIZONTAL_ALIGNMENT_LEFT,19)
	Sheet.cell(ui,summary,"Про-кубок  "+Desk.date(_next_pro_start(s,int(c["day"]))),0,Desk.SILVER,false,HORIZONTAL_ALIGNMENT_LEFT,17)
	var spacer:=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	summary.add_child(spacer)
	var day:=int(c["day"])
	for offset in range(15):
		var fixture:=Cups.Activity.regular_fixture(c,day+offset)
		if not fixture.is_empty() and day+offset>int(s["last_day"]):
			var next_match:=Sheet.flow(box,8)
			Sheet.cell(ui,next_match,"Ближайший клубный матч  ·  "+Dates.display_date(day+offset),0,Desk.SILVER,true)
			_club_link(ui,next_match,str(fixture["tag"]),false)
			Sheet.cell(ui,next_match,"×",0,Desk.SILVER,true)
			_club_link(ui,next_match,str(fixture["opponent"]),false)
			break
	for item in [["Следующий день",Callable(ui,"_tournament_day")],["Награды",Callable(ui,"_show_page").bind("AWARDS")],["Рейтинг клубов",Callable(ui,"_show_page").bind("CLUBS")],["Любительская сцена",registration.bind(ui)]]:
		var link:=Desk.action(ui,summary,item[0],item[1])
		link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		link.add_theme_font_override("font",Desk.Kit.REG)
		link.add_theme_font_size_override("font_size",22)
		link.add_theme_color_override("font_color",Desk.Kit.SKY)
		if item[0]=="Следующий день": link.disabled=ui.match_busy or ui.activity_busy

static func clubs(ui) -> void:
	Hub.build(ui)

static func legacy_rankings(ui) -> void:
	ui._add_page_header("PRO SCENE / EU CLUBS", "Club rankings", "One combined club table. Cup placements award points; higher-tier events are worth more.")
	var grid := GridContainer.new()
	grid.columns = 2 if Design.width(ui)>=1000.0 else 1
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.page_container.add_child(grid)
	var rankings := Cups.rankings(ui.career)
	var page_size := grid.columns*2
	var pages := maxi(1,ceili(float(rankings.size())/float(page_size)))
	var current := clampi(int(ui.get_meta("club_ranking_page",0)),0,pages-1)
	for team in rankings.slice(current*page_size,(current+1)*page_size):
		var card := TeamBackdrops.banner(grid,str(team["tag"]),8)
		var row := HBoxContainer.new()
		card.add_child(row)
		row.add_child(Art.view(Art.logo(team["tag"]), Vector2(50,50)))
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(column)
		var team_link: Button=ui._button("#%d  %s  /  %s  ↗"%[team["rank"],team["name"],team["tier"]],Callable(ui,"_open_club_page").bind(str(team["tag"])),false)
		team_link.name="LegacyClubRank_"+str(team["tag"])
		team_link.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
		team_link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		team_link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		team_link.tooltip_text=str(team["name"])+" · Открыть страницу команды"
		team_link.add_theme_font_size_override("font_size",17)
		TeamBackdrops.button(team_link,str(team["tag"]))
		column.add_child(team_link)
		column.add_child(ui._label(ui._t("%d POINTS  ·  %d TITLES  ·  %d/%d SERIES WON  ·  $%d PRIZE") % [team["points"], team["titles"], team["wins"], team["series"], team["prize"]], 12, ui.MUTED, false))
		var roster := HFlowContainer.new()
		card.add_child(roster)
		var active: Dictionary = ContractData.state(ui.career)["contract"]
		for p in Pro.lineup(ui.career, Pro.team(team["tag"]), str(active.get("tag", "")) == str(team["tag"]) and int(ContractData.state(ui.career)["bench_since"]) == 0):
			roster.add_child(ui._profile_button(str(p["id"]), str(p["name"]), 26, 0))
	var pager := HFlowContainer.new()
	ui.page_container.add_child(pager)
	var previous: Button=ui._button("PREVIOUS",func(): ui.set_meta("club_ranking_page",current-1); ui._show_page("CLUBS"),false)
	previous.name="ClubRankPrevious"
	previous.disabled=current==0
	pager.add_child(previous)
	pager.add_child(ui._label("%d / %d"%[current+1,pages],12,ui.MUTED,true))
	var next: Button=ui._button("NEXT",func(): ui.set_meta("club_ranking_page",current+1); ui._show_page("CLUBS"),false)
	next.name="ClubRankNext"
	next.disabled=current>=pages-1
	pager.add_child(next)
	pager.add_child(ui._button("VIEW TOURNAMENTS", Callable(ui, "_show_page").bind("TOURNAMENTS"), true))

static func _loc(_ui,_en: String,ru: String) -> String:
	return ru
