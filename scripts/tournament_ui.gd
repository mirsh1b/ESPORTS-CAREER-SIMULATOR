extends RefCounted

const Sheet = preload("res://scripts/hltv_fixture_view.gd")
const OpenStats = preload("res://scripts/open_circuit_score_ui.gd")

const ClubNames = preload("res://scripts/game_data.gd")

const ContractData = preload("res://scripts/career_contract_data.gd")
const Cups = preload("res://scripts/tournaments.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Hub = preload("res://scripts/club_hub_ui.gd")
const Art = preload("res://scripts/visual_assets.gd")
const TeamBackdrops = preload("res://scripts/team_backdrops.gd")
const Design = preload("res://scripts/cyber_design.gd")
const UIStrings = preload("res://scripts/interface_ui.gd")
const ResultUI = preload("res://scripts/tournament_result_ui.gd")
const Circuit = preload("res://scripts/amateur_circuit.gd")
const Dates = preload("res://scripts/career_calendar.gd")
const Portal = preload("res://scripts/hltv_design.gd")
const TIERS := ["OPEN","T3","T2","T1"]
const NAMES := ["Любители","T3","T2","T1"]
const MAPS := ["INFERNO","ANCIENT","NUKE","MIRAGE"]
const Snapshot = preload("res://scripts/news_event_snapshot.gd")

static func _results(ui,event: Dictionary) -> void:
	var mvp: Dictionary=event.get("mvp",{})
	var summary := {"name":event.get("name",""),"tier":event.get("tier",""),"edition":event.get("edition",0),"champion":event.get("champion",""),"runner_up":event.get("runner_up",""),"mvp":mvp.get("name",""),"mvp_id":mvp.get("id","")}
	if mvp.has("rating"): summary["rating"]=mvp["rating"]
	ResultUI.open_event(ui,summary,Snapshot.cup_card(event),int(event.get("start",0))+3)

static func _line(ui, parent: Control, value: String, color: Color) -> void:
	var label: Label = ui._label(value, 13, color, false)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)

static func build(ui) -> void:
	var c: Dictionary = ui.career
	var s := Cups.state(c)
	var amateur:=Circuit.state(c)
	hub(ui,s,amateur)

static func hub(ui,s: Dictionary,amateur: Dictionary) -> void:
	var head:=Sheet.band(ui.page_container,Sheet.PAPER,38)
	Sheet.chip(ui,head,"HLTV",Sheet.GOLD)
	Sheet.cell(ui,head,"Турниры",-1,Sheet.INK,true,HORIZONTAL_ALIGNMENT_LEFT,19)
	Sheet.cell(ui,head,Dates.display_date(int(ui.career["day"])),0,Sheet.DIM,true)
	Sheet.chip(ui,head,"Старт  "+Dates.clock_text(Cups.Activity.LifeTime.FIXTURE_TIME),Sheet.SKY)
	var pages:=UIStrings.workspace_tabs(ui,ui.page_container,"TournamentWorkspace",["Обзор","Расписание и сетки","Результаты"])
	var tabs:=pages[0].get_parent() as TabContainer
	tabs.add_theme_stylebox_override("panel",Sheet.skin(Sheet.DEEP,Sheet.EDGE,6,6))
	var bar:=tabs.get_tab_bar()
	bar.add_theme_stylebox_override("tab_selected",Sheet.skin(Color("#27425a"),Sheet.SKY,11,5))
	bar.add_theme_stylebox_override("tab_unselected",Sheet.skin(Sheet.PAPER,Sheet.EDGE,11,5))
	bar.add_theme_stylebox_override("tab_hovered",Sheet.skin(Color("#20364b"),Sheet.SKY,11,5))
	Portal.Motion.watch_tabs(tabs,ui)
	var load_page:=func(index: int):
		var body:=pages[index]
		if body.get_child_count()>0: return
		if index==0: _overview(ui,body,tabs,s,amateur)
		else: _filtered(ui,body,s,amateur,index)
	tabs.tab_changed.connect(load_page)
	load_page.call(tabs.current_tab)

static func _overview(ui,body: Control,tabs: TabContainer,s: Dictionary,amateur: Dictionary) -> void:
	var grid:=Sheet.grid(body,260,4)
	for i in range(4): _cover(ui,grid,tabs,s,amateur,i)
	_summary(ui,body,s)

static func open_tier(ui,tier: String) -> void:
	ui.set_meta("TournamentWorkspace",1)
	ui.set_meta("cup_filter_1",TIERS.find(tier)+1)
	ui._open_career_page("TOURNAMENTS")

static func _club_link(ui,parent: Control,tag: String,flex: bool=true,compact: bool=false) -> Button:
	var title:=ClubNames.club_display_name(tag)
	var link:=Sheet.action(ui,parent,"",Callable(ui,"_open_club_page").bind(tag),Sheet.SKY,-1 if flex else 0)
	link.text=title if compact else title+"  ↗"
	link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	link.disabled=tag.is_empty() or Sheet.locked(ui)
	link.tooltip_text="Открыть страницу команды: "+title
	TeamBackdrops.button(link,tag)
	Art.club_button(link,tag,16 if compact else 18)
	return link

static func _summary(ui,parent: Control,s: Dictionary) -> void:
	var c: Dictionary=ui.career
	var box:=Sheet.block(parent,Sheet.SKY)
	box.name="CyberTournamentSummary"
	var top:=Sheet.row(box)
	Sheet.cell(ui,top,"Моя карьера",-1,Sheet.INK,true,HORIZONTAL_ALIGNMENT_LEFT,16)
	Sheet.cell(ui,top,UIStrings.career_status(ContractData.status(c),ui.ui_language),-1,Sheet.SKY,true,HORIZONTAL_ALIGNMENT_RIGHT)
	var metrics:=Sheet.flow(box,10)
	Sheet.chip(ui,metrics,"Трофеи  %d"%int(s["player_titles"]),Sheet.GOLD)
	Sheet.chip(ui,metrics,"Личные призовые  $%d"%int(s["player_prize"]),Sheet.TEAL)
	Sheet.chip(ui,metrics,"Следующая серия  "+Dates.date_text(int(s["next_start"])),Sheet.SKY)
	var day:=int(c["day"])
	for offset in range(15):
		var fixture:=Cups.Activity.regular_fixture(c,day+offset)
		if not fixture.is_empty() and day+offset>int(s["last_day"]):
			var next_match:=Sheet.flow(box)
			Sheet.cell(ui,next_match,"Ближайший матч  ·  "+Dates.display_date(day+offset),0,Sheet.DIM,true)
			_club_link(ui,next_match,str(fixture["tag"]),false)
			Sheet.cell(ui,next_match,"VS",0,Sheet.DIM,true)
			_club_link(ui,next_match,str(fixture["opponent"]),false)
			break
	Sheet.note(ui,box,"Регулярные матчи: ср, сб и вс вне кубковых дней. В T3–T1 играет основной состав клуба, в Open Circuit Cup участвуют любительские пятёрки.")
	var actions:=Sheet.flow(box)
	var advance:=Sheet.action(ui,actions,"END DAY / SLEEP",Callable(ui,"_tournament_day"),Sheet.SKY,0,true)
	advance.disabled=ui.match_busy or ui.activity_busy
	Sheet.action(ui,actions,"AWARDS",Callable(ui,"_show_page").bind("AWARDS"))
	Sheet.action(ui,actions,"CLUB RANKINGS",Callable(ui,"_show_page").bind("CLUBS"))
	Sheet.action(ui,actions,"Любительская сцена",registration.bind(ui),Sheet.TEAL)

static func registration(ui) -> void:
	ui.set_meta("cyber_career_tab","AMATEUR")
	ui.set_meta("contracts_amateur_section","CUP")
	ui._open_career_page("CAREER")

static func _event(s: Dictionary,amateur: Dictionary,i: int) -> Dictionary:
	if i==0: return amateur.get("event",{})
	for e in s.get("events",[]):
		if e.get("tier","")==TIERS[i] and not e.get("finished",false): return e
	return {}

static func _cover(ui,grid: GridContainer,tabs: TabContainer,s: Dictionary,amateur: Dictionary,i: int) -> void:
	var e:=_event(s,amateur,i)
	var tint:=_tier_color(TIERS[i])
	var heading:=str(e.get("name","Open Circuit Cup" if i==0 else Cups.TITLES[i-1]))
	var start:=int(e.get("start",s["next_start"]))
	var stamp:=Dates.date_text(start)+" – "+Dates.date_text(start+3)
	if i==0:
		stamp="Ожидает составы" if e.is_empty() else ("Финал  ·  " if int(e.get("round",0))==1 else "Старт  ·  ")+Dates.date_text(int(e["day"]))
	var prize: String="$%d за победу игроку"%Circuit.PRIZE if i==0 else "$%d  ·  призовой фонд"%int(e.get("prize",Cups.PURSES[i-1]))
	var box:=Sheet.block(grid,tint,Sheet.PAPER,5)
	var cover:=PanelContainer.new()
	cover.custom_minimum_size.y=86
	cover.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	box.add_child(cover)
	Portal.photo(cover,MAPS[i])
	var pad:=MarginContainer.new()
	for side in ["top","bottom","left","right"]: pad.add_theme_constant_override("margin_"+side,7)
	cover.add_child(pad)
	var copy:=Sheet.column(pad,3)
	var status: String="АНОНС" if e.is_empty() else ("ИДЁТ" if start<=int(ui.career.day) else "СКОРО")
	Sheet.cell(ui,copy,NAMES[i].to_upper()+"   /   "+status,-1,tint,true)
	Sheet.cell(ui,copy,heading,-1,Sheet.INK,true,HORIZONTAL_ALIGNMENT_LEFT,18)
	Sheet.cell(ui,copy,stamp,-1,Sheet.INK)
	Sheet.cell(ui,box,prize,-1,tint,true)
	Sheet.cell(ui,box,"4 команды  ·  Две субботы" if i==0 else "3 клуба  ·  Группа BO1 / Финал BO3",-1,Sheet.DIM)
	var go:=func():
		ui.set_meta("cup_filter_1",i+1)
		_clear(tabs.get_tab_control(1))
		tabs.current_tab=1
	var b:=Sheet.action(ui,box,"Расписание и сетка   →",go,tint,-1)
	b.name="CupOpen_"+TIERS[i]

static func _clear(body: Control) -> void:
	for node in body.get_children():
		body.remove_child(node)
		node.queue_free()

static func _filtered(ui,body: Control,s: Dictionary,amateur: Dictionary,index: int,page: int=0) -> void:
	_clear(body)
	var key:="cup_filter_%d"%index
	var choice:=clampi(int(ui.get_meta(key,0)),0,4)
	var bar:=Sheet.flow(body,4)
	for i in range(5):
		var pick:=func():
			ui.set_meta(key,i)
			_filtered(ui,body,s,amateur,index)
			if Portal.Motion.enabled(ui): Portal.Motion.reveal(body)
		var tint:=Sheet.SKY if i==0 else _tier_color(TIERS[i-1])
		Sheet.action(ui,bar,"Все уровни" if i==0 else NAMES[i-1],pick,tint,0 if i<=1 else 58,choice==i)
	var tier:=str(TIERS[choice-1]) if choice>0 else ""
	if index==2:
		_archive(ui,body,s,amateur,tier,page)
		return
	var pending: Array[int]=[]
	var active: Array[Dictionary]=[]
	for i in range(1,4):
		if tier!="" and tier!=TIERS[i]: continue
		var event:=_event(s,amateur,i)
		if event.is_empty(): pending.append(i)
		else: active.append(event)
	# Before the pro draw there are two independent panels, not four copies
	# of the same dates. Stack below their combined readable width.
	var calendar: Control=body
	if tier.is_empty() and pending.size()==3: calendar=Sheet.grid(body,822,2,8)
	if tier in ["","OPEN"]: _open_cup(ui,calendar,amateur.get("event",{}),false)
	if not active.is_empty():
		var gallery:=Sheet.grid(body,422,active.size())
		for event in active: _professional(ui,gallery,event)
	if not pending.is_empty(): _upcoming(ui,calendar,int(s["next_start"]),pending)

static func _teams(ui,tier: String) -> void:
	ui.section_preferences["PRO_SCENE"]=tier
	ui._open_career_page("SCENE")

# All unopened professional tiers use the same next_start. Draw that calendar
# once, without inventing their participants before the actual draw.
static func _upcoming(ui,parent: Control,start: int,tiers: Array[int]) -> void:
	var box:=Sheet.block(parent,Sheet.SKY)
	var top:=Sheet.flow(box,10)
	Sheet.cell(ui,top,"Профессиональные кубки",0,Sheet.INK,true,HORIZONTAL_ALIGNMENT_LEFT,16)
	Sheet.cell(ui,top,"Сетка появится в день старта",0,Sheet.DIM)
	var phases:=Sheet.grid(box,178,4)
	for offset in range(4):
		var day: int=start+offset
		var today:=day==int(ui.career["day"])
		var tint:=Sheet.GOLD if offset==3 else Sheet.SKY
		var tile:=Sheet.block(phases,tint if today or offset==3 else Sheet.EDGE,Sheet.DEEP.lerp(tint,0.11) if today else Sheet.DEEP,4)
		Sheet.cell(ui,tile,("Сегодня  ·  "+Dates.date_text(day)) if today else Dates.display_date(day),-1,Sheet.INK,true)
		var time_row:=Sheet.row(tile,3)
		Sheet.cell(ui,time_row,"Финал BO3" if offset==3 else "BO1  ·  тур %d"%(offset+1),-1,tint,true)
		Sheet.cell(ui,time_row,Dates.clock_text(Cups.Activity.LifeTime.FIXTURE_TIME),0,Sheet.DIM)
	var cups:=Sheet.grid(box,260,tiers.size())
	for i in tiers:
		var tint:=_tier_color(TIERS[i])
		var card:=Sheet.block(cups,tint,Sheet.DEEP,5)
		var head:=Sheet.row(card)
		Sheet.chip(ui,head,TIERS[i],tint)
		Sheet.cell(ui,head,Cups.TITLES[i-1],-1,Sheet.INK,true,HORIZONTAL_ALIGNMENT_LEFT,15)
		Sheet.cell(ui,head,"$%d"%Cups.PURSES[i-1],0,tint,true)
		Sheet.action(ui,card,"Команды "+TIERS[i]+"   →",_teams.bind(ui,TIERS[i]),tint,-1)
	Sheet.note(ui,box,"В каждом уровне три клуба играют друг с другом по одной карте. Два лучших выходят в финал BO3.")

static func _team(e: Dictionary,i: int) -> String:
	return OpenStats.team_name(e,i)

# Sides are registration indices, not names, not array offsets in results.
# A saved reversed fixture must also retain its actual score orientation.
static func _open_result(e: Dictionary,index: int,pair: Array) -> Dictionary:
	var stage:=1 if index==2 else 0
	var results: Array=e.get("results",[])
	for raw in results:
		if not raw is Dictionary or not raw.has("a") or not raw.has("b"): continue
		if int(raw.get("round",stage))!=stage: continue
		var a:=int(raw["a"])
		var b:=int(raw["b"])
		if pair.size()==2:
			if (a==int(pair[0]) and b==int(pair[1])) or (a==int(pair[1]) and b==int(pair[0])): return raw
		elif stage==1 and int(raw.get("round",-1))==1:
			return raw
	# Legacy entries without side metadata are positional only.
	if results.size()>index and results[index] is Dictionary:
		var old: Dictionary=results[index]
		if not old.has("a") and not old.has("b") and int(old.get("round",stage))==stage: return old
	return {}

static func _open_tile(ui,parent: Control,e: Dictionary,index: int,pair: Array) -> void:
	var played:=_open_result(e,index,pair)
	var final:=index==2
	var tint:=Sheet.GOLD if final else Sheet.SKY
	var day:=int(played.get("day",int(e.get("start",0))+(7 if final else 0)))
	var bo:=int(played.get("best_of",e.get("final_bo",1) if final else 1))
	var tile:=Sheet.block(parent,tint if final else Sheet.EDGE,Sheet.DEEP,5)
	var header:=Sheet.row(tile)
	var title: String="Финал" if final else "Полуфинал %d"%(index+1)
	Sheet.cell(ui,header,title+"  ·  BO%d"%bo,-1,tint,true)
	if day>0: Sheet.cell(ui,header,Dates.date_text(day),0,Sheet.DIM)
	var score:=str(played.get("score","")).split(":")
	var technical:=str(played.get("kind",""))=="FORFEIT"
	for side in range(2):
		var id:=int(played.get("a" if side==0 else "b",pair[side] if pair.size()>side else -1))
		var won:=id>=0 and id==int(played.get("winner",-1))
		var team:=OpenStats.slot(e,id)
		var mine:=str(team.get("key",""))=="player"
		var name:=_team(e,id)
		if id<0:
			name="Победитель ПФ %d"%(side+1) if final and pair.is_empty() and played.is_empty() else "Нет участника"
		var line:=Sheet.band(tile,Color("#1a383c") if won else Sheet.PAPER,25)
		var label:=Sheet.cell(ui,line,name,-1,Sheet.TEAL if won else Sheet.INK,won or mine,HORIZONTAL_ALIGNMENT_LEFT,15)
		if not team.is_empty(): label.tooltip_text="%s  ·  Заявка №%d"%[name,id+1]
		if mine: Sheet.chip(ui,line,"ВЫ",Sheet.TEAL)
		var point: String=score[side] if score.size()==2 else ("В" if won else "—")
		Sheet.cell(ui,line,point,33,Sheet.TEAL if won else Sheet.DIM,true,HORIZONTAL_ALIGNMENT_RIGHT,15)
	if technical:
		Sheet.cell(ui,tile,"Технический результат",-1,Sheet.GOLD,true)
	elif not played.is_empty():
		var maps:=PackedStringArray()
		for record in played.get("maps",[]):
			if record is Dictionary: maps.append("%s %s"%[record.get("map",""),record.get("score","")])
		if maps.is_empty() and not str(played.get("map","")).is_empty(): maps.append(str(played["map"]))
		if not maps.is_empty(): Sheet.note(ui,tile,"   ·   ".join(maps))
		OpenStats.map_links(ui,tile,e,played)

static func _open_cup(ui,body: Control,e: Dictionary,archived: bool) -> void:
	var box:=Sheet.block(body,Sheet.TEAL)
	var head:=Sheet.flow(box,9)
	Sheet.chip(ui,head,"ЛЮБИТЕЛИ",Sheet.TEAL)
	Sheet.cell(ui,head,"Open Circuit Cup",0,Sheet.INK,true,HORIZONTAL_ALIGNMENT_LEFT,16)
	Sheet.cell(ui,head,"$%d каждому победителю"%Circuit.PRIZE,0,Sheet.TEAL,true)
	Sheet.cell(ui,head,Dates.clock_text(Circuit.TIME),0,Sheet.DIM,true)
	if not archived:
		Sheet.action(ui,head,"Состав и регистрация   →" if e.is_empty() else "Любительская сцена   →",registration.bind(ui),Sheet.TEAL,0,true)
	if e.is_empty():
		Sheet.note(ui,box,"Четыре пятёрки. Полуфиналы BO1 в субботу, финал BO3 через неделю. Заявки принимает любительская сцена.")
		return
	var bracket:=Sheet.grid(box,260,3)
	_open_tile(ui,bracket,e,0,[0,1])
	_open_tile(ui,bracket,e,1,[2,3])
	_open_tile(ui,bracket,e,2,e.get("finalists",[]))
	if archived:
		var winner:=int(e.get("champion",-1))
		Sheet.cell(ui,box,"Победитель   ·   "+_team(e,winner) if winner>=0 else "Победитель не определён",-1,Sheet.GOLD,true)

static func _professional(ui,events_col: Control,e: Dictionary) -> void:
	var tier:=str(e["tier"])
	var tint:=_tier_color(tier)
	var card:=Sheet.block(events_col,tint)
	var top:=Sheet.flow(card,8)
	Sheet.chip(ui,top,tier,tint)
	Sheet.cell(ui,top,"%s  #%d"%[e["name"],e["edition"]],0,Sheet.INK,true,HORIZONTAL_ALIGNMENT_LEFT,16)
	var start:=int(e["start"])
	Sheet.chip(ui,top,"ИДЁТ" if start<=int(ui.career["day"]) else "СКОРО",Sheet.TEAL if start<=int(ui.career["day"]) else tint)
	Sheet.cell(ui,top,Dates.date_text(start)+" – "+Dates.date_text(start+3),0,Sheet.DIM)
	Sheet.cell(ui,top,"$%d"%int(e["prize"]),0,tint,true)
	var details:=Sheet.action(ui,top,"Сетка и результаты  ↗",_results.bind(ui,e),tint,0,true)
	details.name="TournamentEventDetails_"+tier+"_"+str(e.get("edition",0))
	details.disabled=Sheet.locked(ui)
	details.tooltip_text="Открыть сохранённую сетку, матчи и составы"
	var columns:=Sheet.grid(card,450,2)
	var group:=Sheet.column(columns,3)
	var captions:=Sheet.band(group,Sheet.EDGE,23)
	Sheet.cell(ui,captions,"#",22,Sheet.DIM,true)
	Sheet.cell(ui,captions,"Клуб",-1,Sheet.INK,true)
	Sheet.cell(ui,captions,"В",30,Sheet.TEAL,true,HORIZONTAL_ALIGNMENT_CENTER)
	Sheet.cell(ui,captions,"П",30,Sheet.ROSE,true,HORIZONTAL_ALIGNMENT_CENTER)
	Sheet.cell(ui,captions,"RD",50,Sheet.DIM,true,HORIZONTAL_ALIGNMENT_RIGHT).tooltip_text="Разница раундов"
	var rank:=0
	var ranking:=Cups.standings(e)
	for tag in ranking:
		rank+=1
		var line:=Sheet.band(group,Sheet.DEEP,30)
		Sheet.cell(ui,line,str(rank),22,tint,true)
		var link:=_club_link(ui,line,str(tag))
		link.name="TournamentTeam_"+str(tag)
		var stats: Dictionary=e["table"][tag]
		Sheet.cell(ui,line,str(int(stats["wins"])),30,Sheet.TEAL,true,HORIZONTAL_ALIGNMENT_CENTER)
		Sheet.cell(ui,line,str(int(stats["losses"])),30,Sheet.ROSE,true,HORIZONTAL_ALIGNMENT_CENTER)
		Sheet.cell(ui,line,"%+d"%int(stats["round_diff"]),50,Sheet.DIM,true,HORIZONTAL_ALIGNMENT_RIGHT)
	_pro_fixtures(ui,Sheet.column(columns,3),e,ranking)

static func _pro_fixtures(ui,parent: Control,e: Dictionary,ranking: Array) -> void:
	var first:=int(e["start"])
	var tags: Array=e["teams"]
	var matches: Array=e["matches"]
	var played: Dictionary={}
	var has_final:=false
	for i in range(matches.size()):
		var m: Dictionary=matches[i]
		var final:=bool(m.get("final",false))
		var a:=str(m.get("a",""))
		var b:=str(m.get("b",""))
		if final:
			has_final=true
		else:
			# The player may have started on the second side. Never attach a
			# played score to scheduled left/right labels or show that pair twice.
			for n in range(Cups.PAIRS.size()):
				var pair: Array=Cups.PAIRS[n]
				if tags.size()<=maxi(int(pair[0]),int(pair[1])): continue
				if (tags[pair[0]]==a and tags[pair[1]]==b) or (tags[pair[0]]==b and tags[pair[1]]==a): played[n]=true
		_pro_result(ui,parent,e,m,i)
	for i in range(Cups.PAIRS.size()):
		if played.has(i): continue
		var pair: Array=Cups.PAIRS[i]
		if tags.size()<=maxi(int(pair[0]),int(pair[1])): continue
		_pro_pair(ui,parent,first+i,[tags[pair[0]],tags[pair[1]]],false)
	if not has_final:
		var finalists: Array=e.get("finalists",[])
		# The calendar only pins these names on finals day. Once all three
		# distinct group pairings have settled, use its exact standings order.
		if finalists.is_empty() and played.size()==Cups.PAIRS.size() and not bool(e.get("recovery_blocked",false)):
			finalists=ranking.slice(0,2)
		_pro_pair(ui,parent,first+3,finalists,true)

static func _pro_stamp(ui,line: Control,day: int) -> void:
	var date: String=Dates.date_text(day) if day>0 else "—"
	var time:=Dates.clock_text(Cups.Activity.LifeTime.FIXTURE_TIME)
	var stamp:=Sheet.cell(ui,line,date.left(5)+"   "+time,99,Sheet.DIM)
	stamp.tooltip_text=date+"  ·  "+time

# A clipped sentence could hide both the score and the second team. Only the
# team names may shrink here. The score links to the same event as before.
static func _pro_result(ui,parent: Control,e: Dictionary,m: Dictionary,index: int) -> void:
	var line:=Sheet.row(parent,4)
	var final:=bool(m.get("final",false))
	var technical:=bool(m.get("forfeit",false))
	var a:=str(m.get("a",""))
	var b:=str(m.get("b",""))
	var day:=int(m.get("day",0))
	_pro_stamp(ui,line,day)
	var first:=_club_link(ui,line,a,true,true)
	var ink:=Sheet.GOLD if final or technical else Sheet.SKY
	var link:=Sheet.action(ui,line,"",_results.bind(ui,e),ink,0,true)
	link.name="TournamentMatch_%s_%d_%d"%[str(e.get("tier","")),int(e.get("edition",0)),index]
	link.custom_minimum_size.x=89
	link.disabled=Sheet.locked(ui)
	var second:=_club_link(ui,line,b,true,true)
	var winner:=str(m.get("winner",""))
	if not winner.is_empty() and winner in [a,b]:
		var best: Button=first if winner==a else second
		best.add_theme_color_override("font_color",Sheet.TEAL)
	var caption: String="Финал BO3" if final else "BO1"
	var series: String="%d:%d"%[int(m["a_maps"]),int(m["b_maps"])] if Sheet.recorded(m.get("a_maps")) and Sheet.recorded(m.get("b_maps")) else "—"
	var score: String=series if not technical else "Тех."
	if technical: caption+="   ·   "+("Без победителя" if winner.is_empty() else "Победа: "+ClubNames.club_display_name(winner))
	if not str(m.get("player_tag","")).is_empty(): caption+="   ·   Вы играли"
	var cards: Array=m.get("maps",[])
	for card in cards:
		if not card is Dictionary: continue
		caption+="   ·   "+str(card.get("map","—"))
		if not Sheet.recorded(card.get("a")) or not Sheet.recorded(card.get("b")): continue
		var rounds: String="%d:%d"%[int(card["a"]),int(card["b"])]
		if not final and not technical and cards.size()==1: score=rounds
		else: caption+=" "+rounds
	link.text=score+"  ↗"
	var title: String=ClubNames.club_display_name(a)+"   "+score+"   "+ClubNames.club_display_name(b)
	link.tooltip_text=title+"\n"+caption+"\nОткрыть сетку и результаты турнира"
	var sub:=Sheet.cell(ui,parent,caption,-1,ink if final or technical else Sheet.DIM,false,HORIZONTAL_ALIGNMENT_LEFT,13)
	sub.tooltip_text=title+"\n"+caption

static func _pro_pair(ui,parent: Control,day: int,pair: Array,final: bool) -> void:
	var line:=Sheet.row(parent,4)
	var tint:=Sheet.GOLD if final else Sheet.SKY
	_pro_stamp(ui,line,day)
	if pair.size()==2:
		_club_link(ui,line,str(pair[0]),true,true)
		Sheet.chip(ui,line,"Финал BO3" if final else "BO1",tint,89)
		_club_link(ui,line,str(pair[1]),true,true)
	else:
		Sheet.cell(ui,line,"Два лучших клуба группы",-1,Sheet.DIM)
		Sheet.chip(ui,line,"Финал BO3" if final else "BO1",tint,89)

static func _archive(ui,rail: Control,s: Dictionary,amateur: Dictionary,tier: String,page: int) -> void:
	var events: Array=[]
	for e in s["archive"]:
		if tier=="" or e.get("tier","")==tier: events.append(e)
	if tier in ["","OPEN"]: events.append_array(amateur.get("archive",[]))
	events.sort_custom(func(a,b): return int(a.get("start",0))+(3 if a.has("tier") else 7)>int(b.get("start",0))+(3 if b.has("tier") else 7))
	var history:=Sheet.column(rail,5)
	history.name="CyberCupArchive"
	var head:=Sheet.flow(history,7)
	Sheet.cell(ui,head,"Архив турниров",0,Sheet.INK,true,HORIZONTAL_ALIGNMENT_LEFT,16)
	Sheet.chip(ui,head,"Завершено  %d"%events.size(),Sheet.SKY)
	var pages:=maxi(1,ceili(float(events.size())/6.0))
	page=clampi(page,0,pages-1)
	if pages>1:
		var back:=Sheet.action(ui,head,"‹ Назад",_filtered.bind(ui,rail,s,amateur,2,page-1))
		back.disabled=page==0
		Sheet.cell(ui,head,"%d / %d"%[page+1,pages],0,Sheet.INK,true)
		var next:=Sheet.action(ui,head,"Далее ›",_filtered.bind(ui,rail,s,amateur,2,page+1))
		next.disabled=page+1>=pages
	var visible: Array=events.slice(page*6,page*6+6)
	var includes_bracket: bool=visible.any(func(cup): return not cup.has("tier"))
	var archive_rows:=Sheet.grid(history,818 if includes_bracket else 480,2 if visible.size()>1 else 1)
	archive_rows.name="TournamentArchiveRows"
	for e in visible:
		if e.has("tier"): _pro_archive(ui,archive_rows,e)
		else: _open_cup(ui,archive_rows,e,true)
	if events.is_empty(): Sheet.note(ui,history,"Здесь появятся результаты после первого финала.")

static func _pro_archive(ui,parent: Control,e: Dictionary) -> void:
	var tier:=str(e.get("tier",""))
	var tint:=_tier_color(tier)
	var box:=Sheet.block(parent,tint)
	var top:=Sheet.row(box)
	Sheet.chip(ui,top,tier,tint)
	Sheet.cell(ui,top,str(e.get("name","Турнир")),-1,Sheet.INK,true,HORIZONTAL_ALIGNMENT_LEFT,16)
	var title: String="Финал #%d   ·   %s  ↗"%[e.get("edition",0),Dates.date_text(int(e.get("start",1))+3)]
	var event_link:=Sheet.action(ui,top,title,_results.bind(ui,e),tint)
	event_link.name="TournamentArchiveTitle_"+tier+"_"+str(e.get("edition",0))
	event_link.tooltip_text="Открыть архивный турнир"
	event_link.disabled=Sheet.locked(ui)
	var champion:=str(e.get("champion",""))
	var prize:=int(e.get("prize",0))
	var results:=Sheet.flow(box,7)
	Sheet.cell(ui,results,"Призовой фонд  $%d"%prize,0,Sheet.DIM,true)
	if not champion.is_empty():
		Sheet.chip(ui,results,"Победителю  $%d"%roundi(float(prize)*0.6),Sheet.GOLD)
		_club_link(ui,results,champion,false)
	var bottom:=Sheet.row(box)
	var mvp: Dictionary=e.get("mvp",{})
	if not str(mvp.get("id","")).is_empty():
		var b: Button=ui._profile_button(str(mvp["id"]),"MVP   /   %s   ·   %.2f RTG"%[mvp.get("name",""),mvp.get("rating",0.0)],24,0)
		bottom.add_child(Sheet.dress(b,Sheet.GOLD,-1))
	var grid_link:=Sheet.action(ui,bottom,"Сетка турнира →",_results.bind(ui,e),tint,0,true)
	grid_link.disabled=Sheet.locked(ui)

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

static func _tier_color(tier: String) -> Color:
	if tier=="OPEN": return Sheet.TEAL
	if tier=="T1": return Sheet.GOLD
	return Sheet.VIOLET if tier=="T2" else Sheet.SKY
