extends "res://scripts/aim_hub_ui/kit.gd"

# Original vector trophies: three silhouettes, not a generic currency icon.
# No runtime texture downloads, timers or animated redraws.
# Cup graphics are drawn at their actual display size. The larger variant
# illustrates the empty draw; it never creates pretend matches or players.
class CupEmblem extends Control:
	var tier:=0
	var ink:=Color("#7dd2ed")
	var poster:=false

	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _facet(points:PackedVector2Array,fill:Color) -> void:
		draw_colored_polygon(points,fill)
		points.append(points[0])
		draw_polyline(points,fill,0.8,true)

	func _draw() -> void:
		var scale_factor:=minf(size.x/(390.0 if poster else 196.0),size.y/(286.0 if poster else 196.0))
		if scale_factor<=0.0: return
		draw_set_transform(size*0.5,0.0,Vector2.ONE*scale_factor)
		var gold:=ink.lightened(0.61)
		var dark:=ink.darkened(0.58)
		var mid:=ink.darkened(0.24)
		if poster:
			for ring in range(10,0,-1):
				draw_circle(Vector2.ZERO,62.0+ring*8.0,Color(ink,0.012),true,-1.0,true)
			for r in [88.,100.,122.]:
				draw_arc(Vector2.ZERO,r,0.,TAU,96,Color(ink,0.14),1.0,true)
			# Bracket filaments expand with the poster. Keep the emblem itself
			# square, leaving the timing and action text outside its drawing area.
			var reach:=minf(568.,size.x/(scale_factor*2.)-12.)
			for side in [-1.,1.]:
				for half in [-1.,1.]:
					var anchor:=Vector2(side*134.,half*41.)
					var a:=Vector2(side*76.,0.)
					draw_polyline([a,Vector2(side*103.,0.),Vector2(side*103.,anchor.y),anchor],Color(ink,.52),1.6,true)
					for offset in [-23.,23.]:
						var target:=Vector2(side*182.,anchor.y+offset)
						draw_polyline([anchor,Vector2(side*152.,anchor.y),Vector2(side*152.,target.y),target],Color(ink,.41),1.5,true)
						draw_circle(target,2.4,Color(ink,.8),true,-1.,true)
						if reach>292.:
							var branch:=Vector2(side*224.,target.y)
							draw_line(target,branch,Color(ink,.32),1.5,true)
							for end in [-12.,12.]:
								var leaf:=Vector2(side*268.,branch.y+end)
								draw_polyline([branch,Vector2(branch.x,leaf.y),leaf],Color(ink,.22),1.4,true)
								var length:float=(reach-268.)*(.46 if absf(leaf.y)>64. else .66)
								draw_line(leaf,leaf+Vector2(side*length,0.),Color(ink,.09),1.2,true)
								draw_circle(leaf,2.,Color(ink,.35),true,-1.,true)
					draw_circle(anchor,3.,ink,true,-1.,true)
				for k in range(3):
					var p:=Vector2(side*(149.+k*17.),0.)
					draw_line(p-Vector2(3,0),p+Vector2(3,0),Color(ink,.3),1.2,true)
				if reach>416.:
					for k in range(9):
						var point:=Vector2(side*(reach-k*9.),0.)
						draw_line(point-Vector2(0,5),point+Vector2(0,5),Color(ink,.4-.04*k),1.5,true)
			for k in range(16):
				var v:=Vector2.from_angle(k*TAU/16.)
				draw_line(v*86.,v*(94. if k%4==0 else 90.),Color(ink,.5),1.4,true)
			draw_arc(Vector2.ZERO,100.,2.34,3.8,28,Color(ink,.67),1.6,true)
			draw_arc(Vector2.ZERO,100.,-1.18,-.25,28,Color(ink,.67),1.6,true)
		else:
			draw_circle(Vector2.ZERO,93,Color(ink,0.055),true,-1.,true)
			draw_arc(Vector2.ZERO,91,-2.36,.1,44,Color(ink,.28),2.,true)
			draw_arc(Vector2.ZERO,91,.76,3.24,44,Color(ink,.28),2.,true)

		# Two metal handles, with a different silhouette for each class.
		for signum in [-1,1]:
			var x:=float(signum)
			if tier==1:
				for wing in 3:
					var y:float=-51.+wing*19.
					_facet([Vector2(x*37,y),Vector2(x*(87.-wing*9.),y-14),Vector2(x*(71.-wing*9.),y+6),Vector2(x*29,y+17)],ink.darkened(.14*wing))
			else:
				var handle:=PackedVector2Array([Vector2(x*45,-49),Vector2(x*74,-49),Vector2(x*69,-20),Vector2(x*58,-5),Vector2(x*27,9)])
				draw_polyline(handle,dark,11.,true)
				draw_polyline(handle,ink,6.,true)
				draw_line(handle[0],handle[1],gold,3.,true)
				if tier==2:
					for k in 4:
						var y:float=-10.+k*12.
						_facet([Vector2(x*(66.-k*10.),y),Vector2(x*(80.-k*9.),y-8),Vector2(x*(70.-k*10.),y+7),Vector2(x*(53.-k*10.),y+13)],mid.lightened(k*.08))
		_facet([Vector2(-12,10),Vector2(12,10),Vector2(10,39),Vector2(30,53),Vector2(-30,53),Vector2(-10,39)],mid)
		_facet([Vector2(-8,12),Vector2(0,12),Vector2(0,41),Vector2(-21,51),Vector2(-29,51),Vector2(-10,38)],gold)
		_facet([Vector2(-38,53),Vector2(38,53),Vector2(43,70),Vector2(-43,70)],dark)
		_facet([Vector2(-38,53),Vector2(-13,53),Vector2(-20,70),Vector2(-43,70)],mid)
		draw_line(Vector2(-38,53),Vector2(38,53),gold,4.,true)
		draw_line(Vector2(-45,72),Vector2(45,72),ink,5.,true)
		draw_line(Vector2(-14,62),Vector2(14,62),ink,3.,true)
		var top:=49. if tier==0 else 55.
		_facet([Vector2(-top,-57),Vector2(top,-57),Vector2(39,-7),Vector2(20,15),Vector2(0,23),Vector2(-20,15),Vector2(-39,-7)],mid)
		_facet([Vector2(-top,-57),Vector2(-25,-57),Vector2(-17,-6),Vector2(0,23),Vector2(-20,15),Vector2(-39,-7)],ink)
		_facet([Vector2(-top,-57),Vector2(-39,-57),Vector2(-29,-6),Vector2(-39,-7)],gold)
		_facet([Vector2(19,-57),Vector2(top,-57),Vector2(39,-7),Vector2(20,15),Vector2(0,23),Vector2(19,-8)],dark)
		_facet([Vector2(-top,-56),Vector2(34,-56),Vector2(-35,-31)],Color(gold,.31))
		draw_line(Vector2(-top-4,-59),Vector2(top+4,-59),ink,10.,true)
		draw_line(Vector2(-top-4,-63),Vector2(top+4,-63),gold,3.,true)
		match tier:
			0:
				draw_arc(Vector2(0,-22),13.,0.,TAU,32,gold,3.5,true)
				draw_circle(Vector2(0,-22),5.,gold,true,-1.,true)
			1:
				for y in [-32.,-19.]:
					draw_polyline([Vector2(-15,y),Vector2(0,y+11),Vector2(15,y)],gold,5.,true)
			_:
				_facet([Vector2(-19,-34),Vector2(-9,-23),Vector2(0,-39),Vector2(9,-23),Vector2(19,-34),Vector2(14,-12),Vector2(-14,-12)],gold)
				draw_line(Vector2(-14,-7),Vector2(14,-7),gold,3.,true)
		draw_set_transform(Vector2.ZERO)

static func _cup_ink(fund:int) -> Color:
	return Color("#ffcd68") if fund>=200 else (Color("#b7a0ff") if fund>=50 else Color("#81d6ed"))

# The event class is independent of its live prize pool.
static func _cup_class_fund(cup:Dictionary) -> int:
	if int(cup.get("format_version",0))==Aim.EVENING_VERSION:
		match int(cup.get("entry_fee",0)):
			0: return 10
			2: return 50
			5: return 200
	return Aim.prize_pool(cup)

static func _cup_title(_ui,fund:int) -> String:
	match fund:
		10: return "Кубок новичков"
		50: return "Кубок претендентов"
		200: return "Кубок мастеров"
		_: return "Ежедневный кубок"

static func _cup_status(_ui,status:String) -> String:
	match status:
		"OPEN": return "Запись открыта"
		"PENDING": return "Скоро"
		"STARTED","ACTIVE": return "Идёт турнир"
		"FINISHED","CHAMPION","ELIMINATED": return "Завершён"
		"CANCELLED": return "Отменён"
		"EXPIRED": return "Время вышло"
		_: return "Нет данных"

static func _cup_status_color(status:String) -> Color:
	match status:
		"OPEN": return GREEN
		"ACTIVE","STARTED": return ORANGE
		"CANCELLED","EXPIRED": return RED
		_: return MUTED

static func _cup_skin(fill:Color,x:int=0,y:int=0,radius:int=10,edge:Color=Color.TRANSPARENT) -> StyleBoxFlat:
	var skin:=StyleBoxFlat.new()
	skin.bg_color=fill
	skin.set_corner_radius_all(radius)
	skin.content_margin_left=x
	skin.content_margin_right=x
	skin.content_margin_top=y
	skin.content_margin_bottom=y
	if edge.a>0:
		skin.border_color=edge
		skin.set_border_width_all(1)
	return skin

static func _cup_section(parent:Control,fill:Color=PANEL,pad:int=16,gap:int=12) -> VBoxContainer:
	var box:=PanelContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel",_cup_skin(fill,pad,pad,12))
	parent.add_child(box)
	return column(box,gap)

static func _cup_rule(parent:Control) -> void:
	var rule:=ColorRect.new()
	rule.color=LINE
	rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rule.custom_minimum_size.y=1
	parent.add_child(rule)

static func _cup_chip(parent:Control,caption:String,ink:Color) -> void:
	var chip:=PanelContainer.new()
	chip.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	chip.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	chip.add_theme_stylebox_override("panel",_cup_skin(PANEL.lerp(ink,.12),10,5,8))
	parent.add_child(chip)
	chip.add_child(fixed_label(caption,14,ink))

static func _cup_bar(parent:Control,value:float,maximum:float,ink:Color,height:int=6) -> ProgressBar:
	var bar:=meter(parent,value,maximum,height)
	bar.add_theme_stylebox_override("background",_cup_skin(LINE,0,0,3))
	bar.add_theme_stylebox_override("fill",_cup_skin(ink,0,0,3))
	return bar

static func _cup_art(parent:Control,fund:int,extent:float,large:bool=false) -> CupEmblem:
	var art:=CupEmblem.new()
	art.tier=2 if fund>=200 else (1 if fund>=50 else 0)
	art.ink=_cup_ink(fund)
	art.poster=large
	art.custom_minimum_size=Vector2(extent,extent)
	art.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	parent.add_child(art)
	return art

static func _cup_info(parent:Control,key:String,value:String,tint:Color=WHITE) -> void:
	var info:=row(parent,10)
	var caption:=label(key,16,MUTED,true)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	info.add_child(caption)
	var result:=fixed_label(value,17,tint)
	result.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	result.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	info.add_child(result)

static func _cup_countdown(ui,reg:Dictionary,now:int) -> String:
	var status:=str(reg.get("status",""))
	if status not in ["OPEN","PENDING"]: return _cup_status(ui,status)
	var stamp:=int(reg["open"] if status=="PENDING" else reg["close"])
	var remaining:=maxi(0,stamp-now)
	var clock:="%02d:%02d"%[remaining/60,remaining%60]
	return "До записи "+clock if status=="PENDING" else "До старта "+clock

# The whole tile remains a native focusable button. All of its children
# are decorative and must pass pointer input through to the tile.
static func _cup_tile_passive(node:Node) -> void:
	if node is Control: node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child in node.get_children(): _cup_tile_passive(child)

static func _cup_card(ui,parent:Control,event:Dictionary,selected:bool,now:int) -> void:
	var id:=str(event["id"])
	var compact:=float(ui.page_scroll.size.x)<1600.
	var class_fund:=_cup_class_fund(event)
	var ink:=_cup_ink(class_fund)
	var status:=str(event["status"])
	var capacity:=maxi(1,int(event["capacity"]))
	var enrolled:Array=event["roster"]
	var fee:=Aim.entry_fee(event)
	var frame:=PanelContainer.new()
	frame.name="AimCupCard_"+id
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	parent.add_child(frame)
	var pick:=Button.new()
	pick.name="AimCupSelect_"+id
	pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pick.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	pick.disabled=ui.match_busy or ui.activity_busy
	pick.pressed.connect(Callable(ui,"_aim_pick_cup").bind(id))
	var title:=_cup_title(ui,class_fund)
	var start:=Calendar.clock_text(int(event["close"])%1440)
	pick.tooltip_text="%s · %s\nЗапись с %s · старт %s"%[title,event["mode"],_cup_stamp(int(event["open"])),start]
	pick.accessibility_name="%s, %s. Старт %s. Заявок %d из %d."%[title,event["mode"],start,enrolled.size(),capacity]
	for mode in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var hovered:bool=mode in ["hover","pressed","hover_pressed"]
		var fill:=Color("#33261f") if selected else PANEL
		var edge:=ORANGE if selected else (LINE.lightened(.20) if hovered else Color.TRANSPARENT)
		var skin:=_cup_skin(fill.lightened(.04) if hovered else fill,0,0,12,edge)
		if selected: skin.set_border_width_all(2)
		if mode=="focus":
			skin=_cup_skin(Color.TRANSPARENT,0,0,12,WHITE)
			skin.set_border_width_all(2)
		pick.add_theme_stylebox_override(mode,skin)
	frame.add_child(pick)
	# The illustration is already bundled with AIM HUB. It is decorative:
	# the level, fee, start time, members and pool below all come from this event.
	var backdrop:=TextureRect.new()
	backdrop.texture=load("res://assets/aim/arena_%s.svg"%str(event.mode).to_lower()) if str(event.mode) in ["RIFLE","AWP","PISTOL"] else null
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.self_modulate=Color(1.,1.,1.,.17 if selected else .09)
	pick.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.anchor_left=.38
	backdrop.offset_top=2;backdrop.offset_bottom=-2;backdrop.offset_right=-2
	var margin:=MarginContainer.new()
	pick.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right"]:margin.add_theme_constant_override("margin_"+edge,13)
	for edge in ["top","bottom"]:margin.add_theme_constant_override("margin_"+edge,7)
	var head:=row(margin,9)
	_cup_art(head,class_fund,48 if compact else 57)
	var names:=column(head,2)
	names.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var heading:=strong_label(title,18 if compact else 21,WHITE)
	heading.tooltip_text=title;names.add_child(heading)
	names.add_child(label("%s · BO1 → BO3 · %s"%[event.mode,start],15,ink))
	names.add_child(label("Взнос: "+("$%d"%fee if fee>0 else "бесплатно"),14,MUTED))
	var phase:=column(head,2)
	phase.size_flags_horizontal=Control.SIZE_SHRINK_END
	phase.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var pool:=fixed_label("$%d"%Aim.prize_pool(event),21,WHITE)
	pool.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;phase.add_child(pool)
	var roster:=fixed_label("%d / %d"%[enrolled.size(),capacity],14,MUTED)
	roster.tooltip_text="Участники";roster.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;phase.add_child(roster)
	var state:=_cup_status(ui,status)
	if status=="OPEN":
		if enrolled.has("you"):state="Ты в списке"
		elif enrolled.size()>=capacity:state="Мест нет"
	elif status=="STARTED" and enrolled.has("you"):state="Мой кубок"
	var tag:=fixed_label("● "+state,13,ORANGE if selected else _cup_status_color(status))
	tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;phase.add_child(tag)
	var countdown:=fixed_label(_cup_countdown(ui,event,now),13,MUTED)
	countdown.name="AimCupCountdown";countdown.visible=status in ["OPEN","PENDING"]
	countdown.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;phase.add_child(countdown)
	_cup_tile_passive(margin)
	var needed:=margin.get_combined_minimum_size()
	pick.custom_minimum_size=Vector2(maxf(330. if compact else 408.,needed.x),maxf(88.,needed.y))

static func cup_pairs(cup: Dictionary) -> Array:
	var stages: Array = []
	var capacity := int(cup.get("capacity",8))
	var entrants: Array = cup.get("roster", []).duplicate() if cup.get("roster", []) is Array else []
	for stage in range(Aim.rounds_for(capacity)):
		stages.append([])
		var played: Array = cup.get("results", []).filter(func(r) -> bool: return r is Dictionary and int(r.get("stage",-1)) == stage)
		var next: Array = []
		for i in range((capacity >> 1) >> stage):
			var pair := {"a": str(entrants[i*2]) if i*2 < entrants.size() else "", "b": str(entrants[i*2+1]) if i*2+1 < entrants.size() else "", "score":"—:—", "winner":""}
			var current: Array=cup.get("clock_slots",[])
			if i < played.size():
				pair = played[i]
			elif stage==int(cup.get("stage",-1)) and i<current.size() and not current[i].is_empty():
				pair=current[i]
			elif Aim.is_final(cup,stage):
				pair["best_of"] = 3
				if cup.get("status","")=="ACTIVE" and Aim.is_final(cup):
					var series := Aim.final_series(cup)
					if not series.is_empty():
						pair["a"] = series["a"]
						pair["b"] = series["b"]
						pair["score"] = "%d:%d" % series["wins"]
						pair["maps"] = series["maps"]
			# Add display metadata on a shallow copy, never mutate saved results.
			pair=pair.duplicate()
			pair["stage"]=stage
			pair["match_index"]=i
			stages[stage].append(pair)
			next.append(str(pair.get("winner","")))
		entrants = next
	return stages

# The complete bracket uses one coordinate system for all match cards
# and connectors; varying font metrics cannot displace the winner paths.
