extends RefCounted

# A read-only seven-day projection. Every block comes from team_life; no
# exhibition fixtures, generated opponents or calendar writes in this view.
const U=preload("res://scripts/scrim_design.gd")
const Room=preload("res://scripts/team_scrims.gd")
const Cal=Room.Calendar
const Team=Room.Team
const AXIS=48
const MONTHS=["января","февраля","марта","апреля","мая","июня","июля","августа","сентября","октября","ноября","декабря"]

static func period(day: int)->String:
	var a:=Cal.Dates.date(day)
	var b:=Cal.Dates.date(day+Room.Slots.DAYS-1)
	var end:="%d %s %d"%[b.day,MONTHS[int(b.month)-1],b.year]
	if a.year!=b.year: return Cal.date_text(day)+" — "+Cal.date_text(day+Room.Slots.DAYS-1)
	return ("%d"%a.day if a.month==b.month else "%d %s"%[a.day,MONTHS[int(a.month)-1]])+" — "+end

static func day_entries(c: Dictionary,tag: String,day: int)->Array:
	var entries: Array=[]
	for e in Team.day_sessions(c,tag,day):
		if e.get("done",false) or (day==c.day and int(e.start)<int(c.calendar.minute)): continue
		entries.append(e)
	return entries

static func tail(parent: Control,left: String,right: String="")->void:
	# A single wrapped paragraph needs a full-width VBox child; an HBox can
	# otherwise allocate a zero-width minimum to clipped wrapping text.
	if right.is_empty():
		var rules:=U.note(parent,left)
		rules.name="ScrimBookingRules"
		rules.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		rules.clip_text=false
		return
	var line:=U.row(parent,8)
	var l:=U.label(line,left,12,U.DIM,false,true)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if not right.is_empty(): U.label(line,right,12,U.DIM)

static func _day_button(parent: Control,desk,at: int,has_event: bool)->void:
	var label: String="Сегодня" if at==int(desk.ui.career.day) else ("Завтра" if at==int(desk.ui.career.day)+1 else Cal.weekday_text(at))
	var active: bool=at==desk.day
	var b:=U.button(parent,label+"\n"+Cal.date_text(at).left(5),desk._date.bind(at),active,false,true)
	b.name="ScrimDate%d"%at
	b.custom_minimum_size.y=U.floor_size(parent,50,40)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.tooltip_text=Cal.display_date(at)
	b.accessibility_name=b.tooltip_text+(" · есть план" if has_event else "")
	for state in ["normal","hover","pressed"]:
		var bg:=U.ACTIVE if active else U.DARK
		var skin:=U.H.skin(bg if state=="normal" else bg.lightened(.075),U.MINT if active else U.EDGE,0)
		skin.set_border_width_all(0)
		skin.border_width_right=1
		skin.border_width_bottom=2 if active else 1
		skin.set_content_margin_all(4)
		b.add_theme_stylebox_override(state,skin)
	if has_event:
		var dot:=ColorRect.new()
		dot.color=U.MINT
		dot.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(dot)
		dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		dot.offset_left=-10;dot.offset_right=-6;dot.offset_top=7;dot.offset_bottom=11

static func strip(parent: Control,desk,c: Dictionary,days: Array,axis: bool)->void:
	var head:=U.row(parent,0)
	if axis:
		var clock:=U.label(head,"ЧАС",10,U.DIM,true)
		clock.custom_minimum_size.x=U.floor_size(parent,AXIS,38)
		clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for i in Room.Slots.DAYS:
		_day_button(head,desk,int(c.day)+i,not days[i].is_empty())

static func _lane(parent: Control,day: int,desk)->Control:
	var lane:=Control.new()
	lane.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	lane.clip_contents=true
	parent.add_child(lane)
	var pick:=U.button(lane,"",desk._date.bind(day),false,false)
	pick.name="ScrimLane%d"%day
	pick.tooltip_text=Cal.display_date(day)
	pick.accessibility_name="План на "+Cal.date_text(day)
	pick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for state in ["normal","hover","pressed"]:
		var s:=U.H.skin((Color("#142d30") if day==desk.day else Color("#101d28")).lightened(0.026 if state!="normal" else 0.0),U.EDGE,0)
		s.set_border_width_all(0);s.border_width_right=1;s.set_content_margin_all(0)
		pick.add_theme_stylebox_override(state,s)
	return lane

static func _event(lane: Control,desk,e: Dictionary,day: int,first: int,last: int)->void:
	var booked:=bool(e.get("booked",false))
	var name:=str(e.get("name","")) if booked else Team.focus_label(e,true)
	var stamp:=Cal.clock_text(int(e.start))
	var meta:=stamp+(" · "+str(e.get("map","")) if booked else "")
	var active: bool=booked and day==desk.day and str(e.get("id",""))==desk.focus_slot
	var b:=Button.new()
	b.name="PracticeBooked" if booked else "PracticeGathering"
	b.accessibility_name=Cal.date_text(day)+" · "+meta+" · "+name
	b.tooltip_text=b.accessibility_name
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.clip_contents=true
	b.pressed.connect(desk._calendar_event.bind(day,str(e.get("id","")) if booked else ""))
	lane.add_child(b)
	var fraction:=clampf(float(int(e.start)-first)/(last-first),0.0,0.96)
	var duration:=int(e.get("duration",Room.Slots.LENGTH if booked else 60))
	b.anchor_left=0;b.anchor_right=1
	b.anchor_top=fraction;b.anchor_bottom=minf(1.0,fraction+maxf(.14,float(duration)/(last-first)))
	b.offset_left=3;b.offset_right=-3;b.offset_top=1;b.offset_bottom=-1
	var accent:=U.MINT if booked else Color("#8fc0d8")
	for state in ["normal","hover","pressed"]:
		var fill:=Color("#1a3b36") if booked else Color("#223646")
		var s:=U.H.skin(fill if state=="normal" else fill.lightened(.08),accent if active else accent.darkened(.47),3)
		s.set_content_margin_all(0);s.border_width_left=3
		b.add_theme_stylebox_override(state,s)
	var pos:=VBoxContainer.new()
	pos.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pos.alignment=BoxContainer.ALIGNMENT_CENTER
	pos.add_theme_constant_override("separation",0)
	b.add_child(pos)
	pos.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pos.offset_left=6;pos.offset_right=-4
	for row in [[meta,11,accent],[name,13,U.INK]]:
		var l:=U.label(pos,row[0],row[1],row[2],true,true)
		l.mouse_filter=Control.MOUSE_FILTER_IGNORE

static func render(parent: Control,desk,c: Dictionary,days: Array,week_bookings: int)->void:
	var body:=U.card(parent,U.DARK,U.EDGE,0)
	body.name="PracticeWeekCalendar"
	body.add_theme_constant_override("separation",0)
	strip(body,desk,c,days,true)
	var first:=600
	var last:=1380
	var count:=0
	for entries in days:
		count+=entries.size()
		for e in entries:
			first=mini(first,floori(float(e.start)/120.0)*120)
			last=maxi(last,mini(1440,int(e.start)+int(e.get("duration",100))))
	if count>0:
		var plot:=U.row(body,0)
		plot.name="PracticeWeekPlot"
		plot.custom_minimum_size.y=U.floor_size(parent,280 if desk.wide else 255,235)
		var ticks:=Control.new()
		ticks.custom_minimum_size.x=U.floor_size(parent,AXIS,38)
		plot.add_child(ticks)
		var lanes: Array=[]
		for i in Room.Slots.DAYS: lanes.append(_lane(plot,int(c.day)+i,desk))
		for at in range(first,last-20,120):
			var fraction:=float(at-first)/(last-first)
			var l:=U.label(ticks,Cal.clock_text(at),11,U.DIM)
			l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			l.anchor_left=0;l.anchor_right=1;l.anchor_top=fraction;l.anchor_bottom=fraction
			l.offset_top=1;l.offset_bottom=U.floor_size(parent,17,14)
			for lane in lanes:
				var rule:=ColorRect.new()
				rule.color=U.EDGE;rule.color.a=.42
				rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
				lane.add_child(rule)
				rule.anchor_left=0;rule.anchor_right=1;rule.anchor_top=fraction;rule.anchor_bottom=fraction
				rule.offset_bottom=1
		for i in Room.Slots.DAYS:
			for e in days[i]: _event(lanes[i],desk,e,int(c.day)+i,first,last)
	else:
		var empty:=U.card(body,U.TILE,U.EDGE,16)
		U.label(empty,"На неделю пока нет броней",18,U.INK,true)
		U.note(empty,"Выбери дату. После согласования здесь появятся карта и соперник.")
	var foot:=U.card(body,U.DARK,U.EDGE,8)
	tail(foot,"Согласовано карт: %d    /    7 дней"%week_bookings,"Игровое время")

static func windows(parent: Control,desk,c: Dictionary)->void:
	var card:=U.card(parent)
	card.name="PracticeQuickWindows"
	var head:=U.row(card,8)
	U.label(head,"Свободные окна на "+Cal.date_text(desk.day).left(5),17,U.INK,true,true)
	U.button(head,"Все окна",desk._open.bind(1))
	var options:=Room.time_options(c,desk.day)
	var wrap:=HFlowContainer.new()
	wrap.add_theme_constant_override("h_separation",5)
	card.add_child(wrap)
	var count:=0
	for at in range(600,1261,30):
		if not str(options.get(at,"")).is_empty(): continue
		var b:=U.button(wrap,Cal.clock_text(at),desk._quick.bind(at))
		b.name="ScrimQuick%d"%at
		count+=1
		if count==6: break
	if count==0: U.note(card,"На эту дату нет доступных окон. Попробуй другой день.")
	else: U.note(card,"Выбери старт, затем карту и соперника. Выбор времени не создаёт бронь.")
