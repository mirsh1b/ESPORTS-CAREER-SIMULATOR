extends "res://scripts/aim_hub_ui/kit.gd"

# The platform profile uses the same recorded duel ledger as the general profile.
# Never resolve a FACEIT alias to its hidden owner.
static func _profile_card(parent: Control, gap: int=10) -> VBoxContainer:
	var body:=panel(parent,"",LINE,PANEL,14)
	body.add_theme_constant_override("separation",gap)
	return body

static func _profile_caption(parent: Control, text: String, tint: Color=WHITE) -> void:
	parent.add_child(strong_label(text,19,tint,true))

static func _profile_mode_ink(mode: String) -> Color:
	match mode:
		"RIFLE": return ORANGE
		"PISTOL": return SKY
		"AWP": return VIOLET
		_: return MUTED

static func _profile_mode_name(_ui,mode: String) -> String:
	match mode:
		"RIFLE": return "Винтовки"
		"PISTOL": return "Пистолеты"
		"AWP": return "Снайпер"
		_: return mode

# Read-only projection of actual saved results, not a reconstructed Elo curve.
static func profile_round_share(entry: Dictionary) -> Variant:
	var scored := int(entry.get("score",0))
	var conceded := int(entry.get("against",0))
	if scored<0 or conceded<0 or scored+conceded<=0: return null
	return 100.0*float(scored)/float(scored+conceded)

static func _profile_modes(ui,parent: Control,report: Dictionary) -> void:
	var modes:=_profile_card(parent,13)
	modes.name="AimProfileDisciplines"
	_profile_caption(modes,"Дисциплины")
	var total:=0
	for mode in Aim.MODES:
		var record: Dictionary=report["modes"].get(mode,{})
		total+=maxi(0,int(record.get("played",0)))
	var track:=row(modes,2)
	for mode in Aim.MODES:
		var record: Dictionary=report["modes"].get(mode,{})
		var played:=maxi(0,int(record.get("played",0)))
		if played==0: continue
		var segment:=ColorRect.new()
		segment.color=_profile_mode_ink(mode)
		segment.custom_minimum_size.y=7
		segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		segment.size_flags_stretch_ratio=float(played)
		segment.tooltip_text="%s · %.1f%%"%[_profile_mode_name(ui,mode),100.0*float(played)/float(maxi(1,total))]
		track.add_child(segment)
	if total==0:
		var empty:=ColorRect.new()
		empty.color=LINE
		empty.custom_minimum_size.y=7
		empty.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		track.add_child(empty)
	for mode in Aim.MODES:
		var record: Dictionary=report["modes"].get(mode,{})
		var played:=maxi(0,int(record.get("played",0)))
		var wins:=clampi(int(record.get("wins",0)),0,played)
		var tint:=_profile_mode_ink(mode)
		var card:=panel(modes,"",ALT,ALT,11)
		var head:=row(card,9)
		var preview:=Assets.view(Assets.aim_arena_art(mode),Vector2(94,59)) as TextureRect
		preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		head.add_child(preview)
		var info:=column(head,4)
		info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		info.add_child(strong_label(_profile_mode_name(ui,mode),17,tint))
		var share: String="%.1f%%"%(100.0*float(played)/float(total)) if total>0 else "—"
		info.add_child(label("Дуэлей: %d  ·  %s"%[played,share],14,MUTED,true))
		var rate:=column(head,4)
		rate.size_flags_horizontal=Control.SIZE_SHRINK_END
		rate.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		rate.add_child(fixed_label("Победы",14,MUTED,73))
		rate.add_child(fixed_label(winrate(wins,played),18,WHITE,73))
		var bar:=meter(card,float(wins),float(maxi(1,played)),5)
		bar.add_theme_stylebox_override("background",_flat(LINE,3))
		bar.add_theme_stylebox_override("fill",_flat(tint,3))
		bar.tooltip_text="Процент побед в этой дисциплине"
	modes.add_child(label("Доля дуэлей считается по записям с известной дисциплиной.",14,MUTED,true))

static func _profile_history(ui,parent: Control,report: Dictionary) -> void:
	var card := _profile_card(parent,8)
	card.name="AimProfileHistory"
	var header := row(card,6)
	var title := strong_label("История дуэлей",19,WHITE)
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var filter := OptionButton.new()
	filter.name="AimProfileHistoryFilter"
	filter.custom_minimum_size=Vector2(182,34)
	for caption in ["Все дуэли","Рейтинговые","Остальные"]: filter.add_item(caption)
	header.add_child(filter)
	var previous := action(header,"‹",Callable(),false,false,34)
	previous.name="AimProfileHistoryPrevious"
	previous.custom_minimum_size.x=44
	previous.add_theme_font_size_override("font_size",21)
	previous.tooltip_text="Предыдущая страница"
	previous.size_flags_horizontal=Control.SIZE_SHRINK_END
	var count := fixed_label("",15,WHITE,74)
	count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	header.add_child(count)
	var next := action(header,"›",Callable(),false,false,34)
	next.name="AimProfileHistoryNext"
	next.custom_minimum_size.x=44
	next.add_theme_font_size_override("font_size",21)
	next.tooltip_text="Следующая страница"
	next.size_flags_horizontal=Control.SIZE_SHRINK_END
	var body := column(card,3)
	body.name="AimProfileHistoryRows"
	var navigation := {"page":0}
	var recent: Array=report["recent"]
	var page_size := 4 if UISizes.workspace_size(ui).y<860.0 else 6
	var render := func():
		for child in body.get_children():
			body.remove_child(child)
			child.queue_free()
		var rows: Array=recent.filter(func(entry: Dictionary):
			return filter.selected==0 or bool(entry.get("ranked",true))==(filter.selected==1))
		var pages := maxi(1,ceili(float(rows.size())/float(page_size)))
		navigation["page"]=clampi(int(navigation["page"]),0,pages-1)
		var page := int(navigation["page"])
		count.text="%d / %d"%[page+1,pages]
		count.tooltip_text="%d сохранённых дуэлей"%rows.size()
		previous.disabled=page==0
		next.disabled=page>=pages-1
		if rows.is_empty():
			var empty:=column(body,12)
			empty.custom_minimum_size.y=158
			empty.alignment=BoxContainer.ALIGNMENT_CENTER
			var no_results:=strong_label("Пока нет дуэлей за выбранный период" if recent.is_empty() else "Для этого фильтра нет дуэлей",17,MUTED,true)
			no_results.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			empty.add_child(no_results)
			if not recent.is_empty():
				var clear:=action(empty,"Показать все дуэли",func():
					filter.select(0)
					filter.item_selected.emit(0),false,false,37)
				clear.custom_minimum_size.x=212
				clear.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			elif str(ui.get_meta("aim_platform_profile","you"))=="you":
				var start:=action(empty,"Перейти к дуэлям  →",Callable(ui,"_aim_switch_tab").bind("DUELS"),true,false,40)
				start.name="AimProfileOpenDuels"
				UISizes.fit_flow_button(start)
				start.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			return
		var headings := row(body,6)
		var opponent := label("  Соперник",14,MUTED)
		opponent.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		headings.add_child(opponent)
		var wide:=_profile_available_width(ui)>=1350
		if wide: headings.add_child(fixed_label("Формат",14,MUTED,170))
		headings.add_child(fixed_label("Дисциплина",14,MUTED,138))
		headings.add_child(fixed_label("Счёт",14,MUTED,89))
		headings.add_child(fixed_label("Δ Elo",14,MUTED,85))
		headings.add_child(fixed_label("Дата",14,MUTED,122))
		var inset:=Control.new()
		inset.custom_minimum_size.x=3
		headings.add_child(inset)
		for i in range(page*page_size,mini(rows.size(),(page+1)*page_size)):
			var entry: Dictionary=rows[i]
			var won := bool(entry.get("won",false))
			var tint := GREEN if won else RED
			var shell := PanelContainer.new()
			shell.name="AimProfileDuelRow"
			var skin := _flat(ALT if i%2==0 else PANEL,6,9,4)
			shell.add_theme_stylebox_override("panel",skin)
			body.add_child(shell)
			var line := row(shell,6)
			var identity := row(line,9)
			var marker:=fixed_label("В" if won else "П",15,tint,26)
			marker.add_theme_stylebox_override("normal",_flat(Color(tint,0.13),5,4,2))
			marker.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			marker.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			identity.add_child(marker)
			var id := str(entry.get("opponent",""))
			var opponent_name := str(entry.get("name",id))
			if id=="you": opponent_name=str(ui.career.get("player_name","Ты"))
			var person := World.profile(ui.career,id) if not id.is_empty() and not id.begins_with("npc_alt_") else {}
			if not person.is_empty() and not bool(person.get("is_alias",false)):
				avatar(identity,ui,id,34)
				var link := action(identity,opponent_name,Callable(ui,"_aim_open_platform_profile").bind(id),false,false,25)
				link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
				link.alignment=HORIZONTAL_ALIGNMENT_LEFT
				link.add_theme_font_override("font",BOLD)
				link.add_theme_font_size_override("font_size",16)
			else:
				var name_label := label(opponent_name,14,WHITE)
				name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				name_label.tooltip_text=opponent_name
				identity.add_child(name_label)
			var mode := str(entry.get("mode",""))
			if wide: line.add_child(fixed_label("Рейтинговая" if bool(entry.get("ranked",true)) else "Без рейтинга",15,MUTED,170))
			line.add_child(fixed_label(_profile_mode_name(ui,mode),15,_profile_mode_ink(mode),138))
			line.add_child(fixed_label("%d : %d"%[entry["score"],entry["against"]],17,tint,89))
			var delta: Variant=entry.get("delta")
			var ink := MUTED if delta==null or int(delta)==0 else (GREEN if int(delta)>0 else RED)
			line.add_child(fixed_label("%+d"%int(delta) if delta!=null else "—",16,ink,85))
			var date := ProfileDates.date(int(entry["day"]))
			line.add_child(fixed_label("%02d.%02d.%04d"%[date["day"],date["month"],date["year"]],15,MUTED,122))
			for cell in line.get_children():
				if cell is Label: cell.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	previous.pressed.connect(func():
		navigation["page"]=int(navigation["page"])-1
		render.call())
	next.pressed.connect(func():
		navigation["page"]=int(navigation["page"])+1
		render.call())
	filter.item_selected.connect(func(_index: int):
		navigation["page"]=0
		render.call())
	render.call()

# Percentages are not Elo. Use a fixed 0–100% axis and leave gaps for unknown
# round counts. No focus or hit target is added to the surrounding duel rows.
class RoundShareChart extends Control:
	var samples: Array=[]
	var hovered: int=-1
	func _ready() -> void:
		custom_minimum_size.y=141
		mouse_filter=Control.MOUSE_FILTER_PASS
		mouse_exited.connect(func():
			hovered=-1
			queue_redraw()
		)
	func _plot() -> Rect2:
		return Rect2(56,12,maxf(1.0,size.x-66),maxf(1.0,size.y-41))
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var area:=_plot()
			var pick: int=floori((event.position.x-area.position.x)*samples.size()/area.size.x) if area.has_point(event.position) else -1
			if pick!=hovered:
				hovered=pick
				queue_redraw()
	func _draw() -> void:
		var plot:=_plot()
		if samples.is_empty():
			draw_string(TYPE,Vector2(0,size.y*0.52),"Нет сохранённых раундов за этот период",HORIZONTAL_ALIGNMENT_CENTER,size.x,CHART_FONT_SIZE,MUTED)
			return
		for i in range(3):
			var y:=plot.position.y+plot.size.y*i/2.0
			draw_line(Vector2(plot.position.x,y),Vector2(plot.end.x,y),LINE,1.3,true)
			draw_string(TYPE,Vector2(0,y+5),"%d%%"%(100-50*i),HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
		var step:=plot.size.x/samples.size()
		for i in range(samples.size()):
			var sample: Dictionary=samples[i]
			var score: Variant=sample["share"]
			var x:=plot.position.x+step*(float(i)+0.5)
			if score==null:
				draw_string(TYPE,Vector2(x-8,plot.end.y-5),"—",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
				continue
			var h:=plot.size.y*float(score)/100.0
			var y:=plot.end.y-h
			var w:=minf(step*0.65,56.0)
			var ink:=GREEN if bool(sample["won"]) else RED
			draw_rect(Rect2(x-w/2,y,w,h),Color(ink,0.56 if i==hovered else 0.22))
			draw_rect(Rect2(x-w/2,y-2,w,4),ink)
			if step>62 and samples.size()>1:
				draw_string(BOLD,Vector2(x-step/2.0,y-6 if y>22 else y+19),"%d%%"%roundi(float(score)),HORIZONTAL_ALIGNMENT_CENTER,step,CHART_FONT_SIZE,WHITE if i==hovered else ink)
		var initial: String=samples.front()["date"]
		var final: String=samples.back()["date"]
		draw_string(TYPE,Vector2(plot.position.x,plot.end.y+21),initial,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
		if final!=initial:
			draw_string(TYPE,Vector2(plot.position.x,plot.end.y+21),final,HORIZONTAL_ALIGNMENT_RIGHT,plot.size.x,CHART_FONT_SIZE,MUTED)
		var focus:=hovered if hovered>=0 and hovered<samples.size() else samples.size()-1
		var current: Dictionary=samples[focus]
		var score_text: String="%.1f%%"%float(current["share"]) if current["share"]!=null else "—"
		var summary: String="%s    ·    %d : %d    ·    %s"%[current["date"],current["score"],current["against"],score_text]
		if plot.size.x>=520:
			draw_string(BOLD,Vector2(plot.position.x,plot.end.y+21),summary,HORIZONTAL_ALIGNMENT_CENTER,plot.size.x,CHART_FONT_SIZE,WHITE)

static func _profile_performance(ui,parent: Control,report: Dictionary,days: int) -> void:
	var card:=_profile_card(parent,8)
	card.name="AimProfilePerformance"
	var played:=int(report["played"])
	var wins:=int(report["wins"])
	var losses:=int(report["losses"])
	var metrics:=row(card,9)
	metric(metrics,"Пик AIM Elo",str(report["peak"]) if report["peak"]!=null else "—",ORANGE)
	metric(metrics,"Дуэли",str(played))
	metric(metrics,"Победы / поражения","%d / %d"%[wins,losses])
	var summary:=metrics if _profile_available_width(ui)>=1150.0 else row(card,8)
	metric(summary,"Винрейт",winrate(wins,played),GREEN if wins>losses else (RED if losses>wins else WHITE))
	metric(summary,"Выиграно кубков",str(report["titles"]) if report["titles"]!=null else "—",GOLD)
	result_ribbon(card,wins,losses,5)
	if days>0 and (int(report["since"])==0 or int(report["since"])>int(ui.career.get("day",1))-days+1):
		card.add_child(label("Неполный архив: старые результаты могут отсутствовать.",14,GOLD,true))
	elif played==0:
		card.add_child(label("Нет сводных данных за период." if not report["recent"].is_empty() else "Нет записанных дуэлей за период.",14,MUTED,true))
	var trend:=_profile_card(parent,4)
	var heading_row:=row(trend)
	var heading_title:=strong_label("Доля выигранных раундов",19,WHITE)
	heading_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading_row.add_child(heading_title)
	var entries: Array=report["recent"].slice(0,20)
	heading_row.add_child(fixed_label("Последние дуэли: %d"%entries.size(),14,MUTED))
	var graph:=RoundShareChart.new()
	graph.name="AimProfileTrend"
	for entry in entries:
		graph.samples.push_front({
			"share":profile_round_share(entry), "won":entry.get("won",false),
			"score":int(entry.get("score",0)), "against":int(entry.get("against",0)),
			"date":Calendar.date_text(int(entry["day"]))
		})
	trend.add_child(graph)

static func _profile_available_width(ui) -> float:
	var scroll := ui.page_scroll as ScrollContainer
	return scroll.size.x-32.0 if is_instance_valid(scroll) and scroll.size.x>0.0 else ui.get_viewport_rect().size.x-32.0

# Public competition results only; private decision traits stay hidden.
static func _profile_cup_career(ui,parent:Control,book:Dictionary) -> void:
	if book.is_empty(): return
	var card:=column(parent,10)
	card.name="AimProfileCupCareer"
	var header:=row(card,8)
	var heading:=strong_label("Кубки с "+Calendar.date_text(int(book.get("since",1))),17,WHITE)
	heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var picker:=OptionButton.new()
	picker.name="AimCupCareerPeriod"
	picker.custom_minimum_size=Vector2(205,35)
	header.add_child(picker)
	picker.add_item("Вся карьера")
	var months: Dictionary=book.get("months",{})
	var keys: Array=months.keys()
	keys.sort_custom(func(x,y): return int(x)>int(y))
	for key in keys: picker.add_item(ProfileDates.month_title(int(key),ui.ui_language))
	var content:=column(card,9)
	var render:=func(index:int):
		for child in content.get_children():
			content.remove_child(child)
			child.queue_free()
		var totals: Dictionary=book.get("total",{}) if index==0 else months.get(keys[index-1],{})
		var titles:=int(totals.get("titles",0))
		var entries:=int(totals.get("entered",0))
		var net:=int(totals.get("prizes",0))-int(totals.get("fees",0))
		var largest:=int(totals.get("largest_title",0))
		var metrics:=HFlowContainer.new()
		metrics.add_theme_constant_override("h_separation",7)
		metrics.add_theme_constant_override("v_separation",7)
		content.add_child(metrics)
		var figures:=[
			["Титулы / финалы","%d / %d"%[titles,int(totals.get("finals",0))],GOLD],
			["Кубки / победы","%d / %d"%[entries,int(totals.get("wins",0))],WHITE],
			["Доля титулов","%.1f%%"%(100.0*float(titles)/maxi(1,entries)),GOLD],
			["Крупнейшая победа","%d уч."%largest if largest>0 else "—",GOLD],
			["Призовые","$%d"%int(totals.get("prizes",0)),GREEN],
			["Взносы","$%d"%int(totals.get("fees",0)),MUTED],
			["Чистый доход",("+$%d"%net) if net>=0 else ("−$%d"%absi(net)),GREEN if net>0 else RED if net<0 else MUTED],
			["Лучший выигрыш","$%d"%int(totals.get("best_prize",0)),GOLD]
		]
		for pair in figures:
			var tile:=panel(metrics,"",ALT,ALT,10)
			tile.get_parent().custom_minimum_size.x=174
			tile.add_theme_constant_override("separation",3)
			tile.add_child(label(pair[0],14,MUTED,true))
			tile.add_child(strong_label(pair[1],22,pair[2]))
		if index==0:
			for mode in Aim.MODES:
				var record: Dictionary=book.get("modes",{}).get(mode,{})
				if not record.is_empty():
					line(content,_profile_mode_name(ui,mode),"Титулов: %d  ·  Кубков: %d"%[int(record.get("titles",0)),int(record.get("entered",0))],_profile_mode_ink(mode))
	picker.item_selected.connect(render)
	render.call(0)

# Filter once per selected profile period. Paginate in place instead of
# constructing every opponent link and expanding the whole document.
static func _recent_profile_cups(ui,id:String,days:int) -> Array:
	var aim: Dictionary=ui.career.get("aim_hub",{})
	var saved: Variant=aim.get("recent_cups",[]) if id=="you" else aim.get("npc_stats",{}).get(id,{}).get("recent_cups",[])
	var entries: Array=[]
	if not saved is Array: return entries
	var today:=int(ui.career.get("day",1))
	for item in saved:
		if not item is Dictionary: continue
		var age:=today-int(item.get("day",today))
		if age>=0 and (days==0 or age<days): entries.append(item)
	return entries

static func _cup_record(ui,history: Control,item: Dictionary) -> void:
	var entry:=column(history,3)
	var headline:=row(entry,6)
	var mode:=str(item.get("mode",""))
	var day:=int(item.get("day",ui.career.get("day",1)))
	var title:=strong_label(_profile_mode_name(ui,mode)+"   ·   "+Calendar.date_text(day),16,_profile_mode_ink(mode))
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	headline.add_child(title)
	var net:=int(item.get("prize",0))-int(item.get("fee",0))
	var amount:=fixed_label(("+$%d"%net) if net>=0 else ("−$%d"%absi(net)),16,GREEN if net>0 else RED if net<0 else MUTED)
	amount.mouse_filter=Control.MOUSE_FILTER_PASS
	amount.tooltip_text="Приз: $%d   ·   Взнос: $%d"%[int(item.get("prize",0)),int(item.get("fee",0))]
	headline.add_child(amount)
	var champion:=bool(item.get("champion",false))
	var detail:=row(entry,8)
	detail.add_child(fixed_label("Чемпион" if champion else "Побед: %d"%int(item.get("wins",0)),14,GOLD if champion else MUTED))
	var opponents: Variant=item.get("opponents",[])
	if not opponents is Array or opponents.is_empty(): return
	var last: Variant=opponents.back()
	if not last is Dictionary: return
	var other:=str(last.get("id",""))
	if other.is_empty() or other.begins_with("npc_alt_"): return
	var won:=bool(last.get("won",false))
	detail.add_child(fixed_label("·   Победа над" if won else "·   Поражение от",14,GREEN if won else RED))
	var opponent:=profile_link(ui,detail,other,name_for(ui,other),14,WHITE)
	opponent.tooltip_text+=" · Последняя сыгранная пара в этом кубке"

static func _profile_cup_experience(ui,parent:Control,entries:Array) -> void:
	if entries.is_empty(): return
	var card:=column(parent,9)
	card.size_flags_stretch_ratio=0.76
	card.name="AimProfileRecentCups"
	var head:=row(card,6)
	var heading:=strong_label("Последние кубки",18,GOLD)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	head.add_child(heading)
	var previous:=action(head,"‹",Callable(),false,false,35)
	previous.name="AimProfileCupsPrevious"
	previous.tooltip_text="Предыдущие кубки"
	var count:=fixed_label("",15,WHITE,56)
	count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	head.add_child(count)
	var next:=action(head,"›",Callable(),false,false,35)
	next.name="AimProfileCupsNext"
	next.tooltip_text="Следующие кубки"
	for arrow in [previous,next]:
		arrow.custom_minimum_size.x=43
		arrow.size_flags_horizontal=Control.SIZE_SHRINK_END
		arrow.add_theme_font_size_override("font_size",21)
	var history:=column(card,8)
	var per_page:=4
	var last_page:=floori(float(entries.size()-1)/per_page)
	var navigation:={"page":0}
	var render:=func(requested:int):
		var page:=clampi(requested,0,last_page)
		navigation["page"]=page
		previous.disabled=page==0
		next.disabled=page==last_page
		count.text="%d / %d"%[page+1,last_page+1]
		for child in history.get_children():
			history.remove_child(child)
			child.queue_free()
		var first:=page*per_page
		for i in range(first,mini(first+per_page,entries.size())):
			if i>first: history.add_child(HSeparator.new())
			_cup_record(ui,history,entries[i])
	previous.pressed.connect(func(): render.call(int(navigation["page"])-1))
	next.pressed.connect(func(): render.call(int(navigation["page"])+1))
	render.call(0)

# A single compact tournament summary. Detailed month archive and recent
# results are built only on demand; no empty panel for new profiles.
static func _profile_cups_section(ui,parent:Control,id:String,days:int,report:Dictionary) -> void:
	var book:=Aim.cup_career_report(ui.career,id)
	var entries:=_recent_profile_cups(ui,id,days)
	if book.is_empty() and entries.is_empty():
		_profile_history(ui,parent,report)
		return
	var card:=_profile_card(parent)
	card.name="AimProfileCupsSection"
	var bar:=row(card,14)
	bar.add_child(Assets.view(Assets.nav_icon("TOURNAMENTS"),Vector2(24,24)))
	var title:=strong_label("Кубки за карьеру",18,GOLD)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	bar.add_child(title)
	if not book.is_empty():
		var total: Dictionary=book.get("total",{})
		var titles:=fixed_label("Титулов: %d из %d"%[int(total.get("titles",0)),int(total.get("entered",0))],15,WHITE)
		titles.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		bar.add_child(titles)
		var net:=int(total.get("prizes",0))-int(total.get("fees",0))
		var income:=fixed_label("Чистыми: "+(("+$%d"%net) if net>=0 else ("−$%d"%absi(net))),15,GREEN if net>0 else RED if net<0 else MUTED)
		income.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		bar.add_child(income)
	var toggle:=action(bar,"Результаты кубков  →",Callable(),false,false,36)
	toggle.name="AimProfileCupsToggle"
	toggle.custom_minimum_size.x=202
	toggle.size_flags_horizontal=Control.SIZE_SHRINK_END
	var history:=column(parent,0)
	_profile_history(ui,history,report)
	var details:=_profile_card(parent)
	var shell:=details.get_parent() as PanelContainer
	shell.hide()
	toggle.pressed.connect(func():
		if shell.visible:
			shell.hide()
			history.show()
			toggle.text="Результаты кубков  →"
		else:
			if details.get_child_count()==0:
				var columns: BoxContainer=row(details,24) if _profile_available_width(ui)>=1150 else column(details,14)
				_profile_cup_career(ui,columns,book)
				_profile_cup_experience(ui,columns,entries)
			history.hide()
			shell.show()
			toggle.text="←  История дуэлей"
		toggle.tooltip_text=toggle.text)

static func _platform_profile_club(ui,parent: Control,id: String) -> void:
	# This is a player's public AIM profile, not a FACEIT account lookup or
	# a historical team label. Use the same current contract as the ladder.
	if _ladder_player(ui.career,id).is_empty(): return
	var tag := ClubBadge.current(ui,id,true)
	var club := ClubBadge.title(tag)
	if club.is_empty(): return
	var team := row(parent,6)
	team.name="AimProfileClub"
	var mark := Assets.ClubMarks.texture(tag)
	if mark!=null:
		var icon := Assets.view(mark,Vector2(20,20))
		icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		team.add_child(icon)
	var caption := strong_label("Команда · "+club,14,SKY)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	team.add_child(caption)

static func _platform_profile(ui, page: Control) -> void:
	var id := str(ui.get_meta("aim_platform_profile","you"))
	var person := World.profile(ui.career,id)
	# Load lazily: the shared stats service imports AIM, not its platform UI.
	var stats = load("res://scripts/profile_mode_stats.gd")
	var bar := row(page,12)
	var back := action(bar,"←  Назад",Callable(ui,"_aim_back_from_platform_profile"),false,false,38)
	back.name="AimProfileBack"
	back.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size.x=115
	var title := strong_label("Профиль игрока",25,WHITE)
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	var mine := action(bar,"Мой профиль",Callable(ui,"_aim_open_platform_profile").bind("you"),false,id=="you",38)
	mine.name="AimProfileMine"
	mine.size_flags_horizontal=Control.SIZE_SHRINK_END
	UISizes.fit_flow_button(mine)
	if person.is_empty() or id.begins_with("npc_alt_") or bool(person.get("is_alias",false)):
		page.add_child(label("Этот профиль недоступен.",14,MUTED,true))
		return
	var root := column(page,6)
	root.name="AimPlatformProfile"
	root.set_meta("profile_id",id)
	var period := OptionButton.new()
	period.name="ProfileAimPeriod"
	period.custom_minimum_size=Vector2(186,38)
	period.tooltip_text="Период для показателей, графика и истории дуэлей"
	for caption in ["За всё время","За 30 дней","За 365 дней"]: period.add_item(caption)
	period.select(clampi(int(ui.get_meta("profile_aim_period",0)),0,2))
	bar.add_child(period)
	bar.move_child(period,mine.get_index())
	var content := column(root,6)
	content.name="AimProfileRecordedStats"
	var render := func(index: int):
		ui.set_meta("profile_aim_period",index)
		for child in content.get_children():
			content.remove_child(child)
			child.queue_free()
		var days: int=[0,30,365][index]
		var report: Dictionary=stats.duels(ui.career,person,days)
		var layout: BoxContainer=row(content,12) if _profile_available_width(ui)>=1080.0 else column(content,10)
		var left:=column(layout,12)
		if layout is HBoxContainer:
			left.custom_minimum_size.x=clampf(_profile_available_width(ui)*0.27,348.0,590.0)
			left.size_flags_horizontal=Control.SIZE_FILL
		var dossier:=_profile_card(left,14)
		dossier.name="AimProfileDossier"
		var hero:=row(dossier,15)
		avatar(hero,ui,id,90 if _profile_available_width(ui)<1420 else 116)
		var copy:=column(hero,4)
		copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var nickname:=strong_label(str(person.get("name",id)),28,WHITE)
		nickname.mouse_filter=Control.MOUSE_FILTER_PASS
		copy.add_child(nickname)
		var role:=RoleDisplay.preferred(ui.career if id=="you" else person)
		copy.add_child(strong_label(RoleDisplay.title(role,true),16,RoleDisplay.ink(role)))
		_platform_profile_club(ui,copy,id)
		var score:=row(dossier,10)
		var rating:=strong_label(str(report["rating"]),40,ORANGE)
		rating.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		score.add_child(rating)
		var caption:=fixed_label("Текущий AIM Elo",15,MUTED)
		caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		score.add_child(caption)
		var link:=action(dossier,"Профиль LINK  ↗",Callable(ui,"_open_link_identity").bind(id),false,false,39)
		link.name="AimGeneralProfile"
		_profile_modes(ui,left,report)
		var right:=column(layout,11)
		_profile_performance(ui,right,report,days)
		_profile_cups_section(ui,right,id,days,report)
	period.item_selected.connect(render)
	render.call(period.selected)
