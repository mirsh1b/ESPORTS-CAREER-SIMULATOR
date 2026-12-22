extends "res://scripts/aim_hub_ui/kit.gd"

const Bracket = preload("res://scripts/aim_hub_ui/bracket.gd")
const CupCards = preload("res://scripts/aim_hub_ui/cup_cards.gd")
const Cups = preload("res://scripts/aim_hub_ui/cups.gd")

static func _tab_name(ui, tab: String) -> String:
	match tab:
		"DUELS": return "Дуэли"
		"CUPS": return "Кубки"
		"HISTORY": return "История"
		"MONTHLY": return "Ладдер месяца"
		"PROFILES": return "Профили"
		_: return "Ладдер"

# Keep dense secondary content on a separate local tab instead of below
# the primary matchmaking/cup actions. Hidden tabs never define min size.
static func subviews(ui,parent: Control,key: String,titles: Array) -> Array:
	var tabs := TabContainer.new()
	tabs.name = key+"Views"
	tabs.use_hidden_tabs_for_min_size = false
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(tabs)
	var views: Array = []
	for i in range(titles.size()):
		var view := VBoxContainer.new()
		view.add_theme_constant_override("separation",6)
		tabs.add_child(view)
		tabs.set_tab_title(i,str(titles[i]))
		views.append(view)
	tabs.current_tab = clampi(int(ui.get_meta(key,0)),0,views.size()-1)
	tabs.tab_changed.connect(func(index: int): ui.set_meta(key,index))
	return views

class ArenaMark extends Control:
	var ink := Color("#ff922f")
	var glyph := "TARGET"
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var center := size*0.5
		var radius := minf(size.x,size.y)*0.34
		if radius<=0.0: return
		if glyph=="CHART":
			var origin := center+Vector2(-radius*0.9,radius*0.8)
			draw_line(origin,origin+Vector2(0,-radius*1.65),Color(ink,0.6),1.5,true)
			draw_line(origin,origin+Vector2(radius*1.8,0),Color(ink,0.6),1.5,true)
			for i in range(3):
				var height := radius*(0.62+0.43*i)
				var rect := Rect2(origin+Vector2(radius*(0.2+0.54*i),-height),Vector2(radius*0.36,height))
				draw_rect(rect,Color(ink,0.24))
				draw_rect(rect,ink,false,1.3,true)
			return
		if glyph=="HISTORY":
			draw_arc(center,radius,0,TAU,48,ink,2.0,true)
			draw_arc(center,radius*1.21,-PI*0.3,PI*1.15,32,Color(ink,0.3),1.0,true)
			draw_line(center,center+Vector2(0,-radius*0.58),ink,2.0,true)
			draw_line(center,center+Vector2(radius*0.46,radius*0.18),ink,2.0,true)
			draw_circle(center,2.0,ink)
			return
		if glyph=="CUP":
			var rim := center+Vector2(0,-radius*0.72)
			var bowl := PackedVector2Array([rim+Vector2(-radius*0.58,0),rim+Vector2(radius*0.58,0),center+Vector2(radius*0.40,radius*0.30),center+Vector2(0,radius*0.56),center+Vector2(-radius*0.40,radius*0.30)])
			draw_colored_polygon(bowl,Color(ink,0.22))
			draw_polyline(PackedVector2Array([bowl[0],bowl[1],bowl[2],bowl[3],bowl[4],bowl[0]]),ink,1.8,true)
			draw_arc(rim+Vector2(-radius*0.63,radius*0.39),radius*0.37,PI*0.5,PI*1.5,24,ink,1.8,true)
			draw_arc(rim+Vector2(radius*0.63,radius*0.39),radius*0.37,-PI*0.5,PI*0.5,24,ink,1.8,true)
			draw_line(bowl[3],center+Vector2(0,radius*0.94),ink,2.0,true)
			draw_line(center+Vector2(-radius*0.48,radius*0.94),center+Vector2(radius*0.48,radius*0.94),ink,2.0,true)
			return
		if glyph=="CASH":
			for i in range(3):
				var c := center+Vector2((i-1)*radius*0.65,(1-i)*radius*0.35)
				draw_circle(c,radius*0.62,Color("#25203c"))
				draw_arc(c,radius*0.62,0,TAU,48,ink,2,true)
				draw_arc(c-Vector2(0,radius*0.12),radius*0.20,0.0,PI*1.5,20,ink,1.8,true)
				draw_arc(c+Vector2(0,radius*0.12),radius*0.20,PI,PI*2.5,20,ink,1.8,true)
				draw_line(c-Vector2(0,radius*0.39),c+Vector2(0,radius*0.39),ink,1.7,true)
			return
		for i in range(3):
			draw_arc(center,radius*(0.62+0.20*i),0,TAU,64,Color(ink,0.16+0.18*i),1.5,true)
		for i in range(4):
			var d := Vector2.RIGHT.rotated(i*PI*0.5)
			draw_line(center+d*radius*0.74,center+d*radius*1.35,ink,2.4,true)
		draw_circle(center,3.0,ink)
		for i in range(3):
			var x := size.x*0.76+float(i)*7.0
			draw_line(Vector2(x,size.y*0.12),Vector2(x-12,size.y*0.36),Color(ink,0.3),1.0,true)

static func mark(parent: Control, extent: Vector2, tint: Color = ORANGE, glyph: String = "TARGET") -> void:
	var art := ArenaMark.new()
	art.custom_minimum_size = extent
	art.ink = tint
	art.glyph = glyph
	parent.add_child(art)

# Aim's native brand strip: static range markings, no background processing.
class HeroPattern extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		if size.x<1040.0 or size.y<12.0: return
		var center := Vector2(size.x*0.47,size.y*0.5)
		var radius := size.y*0.4
		var step := 20.0
		var columns := mini(19,floori(size.x*0.16/step))
		for x in range(-columns,columns+1):
			var strength := 1.0-absf(float(x)/columns)
			var pos := center+Vector2(x*step,0)
			var ink := Color(SKY,0.12*strength)
			draw_line(pos-Vector2(0,radius),pos+Vector2(0,radius),ink,1)
			draw_line(pos-Vector2(0,4),pos+Vector2(0,4),Color(SKY,0.4*strength),1)
		for y in [-1,0,1]:
			var pos := center+Vector2(0,y*step)
			draw_line(pos-Vector2(columns*step,0),pos+Vector2(columns*step,0),Color(SKY,0.10),1)
		for k in range(4):
			var a := PI*0.5*k
			var axis := Vector2.RIGHT.rotated(a)
			draw_arc(center,radius,a+0.12,a+PI/2.0-0.12,18,Color(ORANGE,0.38),1.2,true)
			draw_line(center+axis*radius*0.5,center+axis*radius*1.12,Color(ORANGE,0.68),1.8,true)
		draw_arc(center,radius*0.65,0,TAU,48,Color(ORANGE,0.25),1,true)
		draw_circle(center,2,Color(ORANGE,0.8),true,-1,true)

class ArenaBrand extends Control:
	func _draw() -> void:
		var center := Vector2(size.y,size.y)*0.5
		var radius := size.y*0.36
		for i in range(4):
			var angle := i*PI*0.5
			var axis := Vector2.RIGHT.rotated(angle)
			draw_arc(center,radius,angle+0.20,angle+PI*0.5-0.20,16,ORANGE,3.8,true)
			draw_line(center+axis*radius*0.53,center+axis*radius*1.26,ORANGE,2.4,true)
		draw_circle(center,radius*0.19,WHITE,true,-1,true)
		var px := int(size.y*0.91)
		var pos := Vector2(size.y+9,roundf((size.y+BRAND.get_ascent(px)-BRAND.get_descent(px))*0.5))
		draw_string(BRAND,pos,"AIM",HORIZONTAL_ALIGNMENT_LEFT,-1,px,WHITE)
		pos.x += BRAND.get_string_size("AIM ",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		draw_string(BRAND,pos,"HUB",HORIZONTAL_ALIGNMENT_LEFT,-1,px,ORANGE)

static func _divider(parent: Control, tall: bool = false) -> void:
	var divider := ColorRect.new()
	divider.color = LINE
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tall:
		divider.custom_minimum_size = Vector2(1,24)
		divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		divider.custom_minimum_size.y = 1
	parent.add_child(divider)

static func brand_bar(parent: Control, subtitle: String, compact: bool = false, dense: bool = false) -> HBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",_flat(PANEL,10,14 if dense else 16,5 if dense else 8))
	parent.add_child(frame)
	frame.add_child(HeroPattern.new())
	var hero := column(frame,0)
	hero.name = "AimHero"
	var bar := row(hero,12 if compact or dense else 16)
	var wordmark := ArenaBrand.new()
	wordmark.name = "AimHubLogo"
	if dense:
		bar.custom_minimum_size.y = 38 if compact else 42
		wordmark.custom_minimum_size = Vector2(134,34) if compact else Vector2(148,38)
	else:
		bar.custom_minimum_size.y = 40 if compact else 48
		wordmark.custom_minimum_size = Vector2(140,36) if compact else Vector2(169,44)
	wordmark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wordmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(wordmark)
	if not compact: _divider(bar,true)
	var section := label(subtitle if not compact else "",15,MUTED)
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(section)
	return bar

# Keep the arena alive while the player checks the draw: switching views
# must neither restart the current replay nor navigate away from AIM.
static func _live_cup(ui,page: Control,s: Dictionary) -> void:
	var hero := row(page,12)
	var arena := column(page,0)
	var tournament := column(page,0)
	tournament.hide()
	_live_duel(ui,arena,hero)
	var toggle := action(hero,"Сетка и участники  →",Callable(),false,false,42)
	toggle.name = "AimCupSwitchView"
	toggle.toggle_mode = true
	toggle.custom_minimum_size.x = 212
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_END
	toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	toggle.tooltip_text = "Открыть турнир. Дуэль продолжится без паузы."
	toggle.toggled.connect(func(show_draw: bool) -> void:
		arena.visible = not show_draw
		tournament.visible = show_draw
		toggle.text = "←  Вернуться к дуэли" if show_draw else "Сетка и участники  →"
		toggle.tooltip_text = "Показать арену" if show_draw else "Открыть турнир. Дуэль продолжится без паузы.")
	Cups._cups(ui,tournament,s)

static func _live_cup_title(ui) -> String:
	# Use the pre-map snapshot, not the next stage or a projected winner.
	var cup: Dictionary = ui.get_meta("aim_display_cup",{})
	var title := "Кубковая дуэль"
	for event in ui.career.get("aim_hub",{}).get("daily_cups",[]):
		if str(event["id"])==str(cup.get("id",ui.aim_cup_id)):
			title = CupCards._cup_title(ui,CupCards._cup_class_fund(event))
			break
	if int(cup.get("capacity",0))>=2:
		var rounds := Bracket._round_captions(ui,int(cup["capacity"]))
		var stage := int(cup.get("stage",-1))
		if stage>=0 and stage<rounds.size(): title += "   ·   "+str(rounds[stage])
	return title

static func _live_duel(ui,parent: Control,cup_hero: HBoxContainer=null) -> void:
	var session: Dictionary = ui.aim_live_session
	var mode := str(session.get("mode","RIFLE"))
	var compact := UISizes.workspace_size(ui).x<1100
	var cup := is_instance_valid(cup_hero)
	var live := panel(parent,"",LINE,PANEL,12 if cup else 16)
	live.name = "AimLive"
	live.add_theme_constant_override("separation",10 if cup else 14)
	var hero := cup_hero if cup else row(live,12)
	mark(hero,Vector2(42,42),ORANGE)
	var title := column(hero,2)
	var kind := str({"RANKED":"Рейтинговая","CUP":"Кубковая","CHALLENGE":"Товарищеская","MONEY":"Денежная"}.get(session.get("type",""),"Текущая"))
	title.add_child(strong_label(_live_cup_title(ui) if cup else kind+" дуэль",22))
	title.add_child(label("%s   ·   %s"%[mode,str(session.get("map","Арена"))],16,MUTED))
	var opponent := strong_label("Соперник   ·   "+str(session.get("opponent_name","Соперник")),18)
	opponent.name = "AimLiveOpponent"
	opponent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opponent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hero.add_child(opponent)
	var combat := LiveDuelView.new() as Control
	combat.name = "AimLiveCombat"
	combat.connect("result_visible",func() -> void: refresh_live_duel(ui))
	combat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	combat.call("configure",Assets.aim_arena_art(mode),str(session.get("player_name","Игрок")),str(session.get("opponent_name","Соперник")),mode,str(session.get("map","")))
	# The cup arena owns the remaining viewport, after the real browser,
	# toolbar and timeline heights. Fit the hall, players and HUD together.
	var stage := Control.new()
	if cup:
		ViewportFit.attach(ui,live.get_parent() as Control)
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.custom_minimum_size.y = 214.0
	else:
		var space := UISizes.workspace_size(ui)
		var arena_height := clampf(minf(space.y-326.0,space.x*0.304),214.0,638.0)
		var flat_height := clampf(minf(space.y-500.0,space.x*0.2),214.0,428.0)
		stage.custom_minimum_size.y = arena_height
		combat.connect("flat_mode_changed", func(flat: bool) -> void:
			stage.custom_minimum_size.y = flat_height if flat else arena_height)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	live.add_child(stage)
	stage.add_child(combat)
	stage.resized.connect(func():
		var view := stage.size
		if cup:
			var aspect := LiveDuelView.ArenaStage.DESIGN_ASPECT
			view.x = minf(view.x,view.y*aspect)
			view.y = view.x/aspect
			combat.position = (stage.size-view)*0.5
		var factor := maxf(1.0,minf(view.y/214.0,view.x/960.0))
		combat.size = view/factor
		combat.scale = Vector2.ONE*factor)
	# Keep references local to this specific replay, including after a resize.
	var hud := {"combat":combat}
	var state := row(live,8)
	for item in [["AimLiveStatus",ORANGE,HORIZONTAL_ALIGNMENT_LEFT],["AimLiveRound",WHITE,HORIZONTAL_ALIGNMENT_CENTER],["AimLiveTime",MUTED,HORIZONTAL_ALIGNMENT_RIGHT]]:
		var field := strong_label("",16,item[1])
		field.name = item[0]
		field.horizontal_alignment = item[2]
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		state.add_child(field)
		hud[item[0]]=field
	var progress := meter(live,0.0,100.0,6)
	progress.name = "AimLiveProgress"
	var timeline := GridContainer.new()
	timeline.name = "AimLiveTimeline"
	timeline.columns = 13 if compact else 25
	timeline.add_theme_constant_override("h_separation",5)
	timeline.add_theme_constant_override("v_separation",5)
	for i in 25:
		var tile := PanelContainer.new()
		tile.name = "AimLiveRound%d"%i
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size.y = 40
		var number := strong_label("",15,MUTED)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tile.add_child(number)
		timeline.add_child(tile)
	live.add_child(timeline)
	hud["progress"]=progress
	hud["timeline"]=timeline
	hud["skins"]=[_flat(PANEL.lerp(GREEN,0.14),6),_flat(PANEL.lerp(RED,0.14),6),_flat(ALT,6)]
	live.set_meta("aim_hud",hud)
	live.add_child(label("%d мин разминка   ·   %d мин на раунд   ·   перерыв после 12-го раунда"%[Calendar.AIM_WARMUP_MINUTES,Calendar.AIM_ROUND_MINUTES],15,MUTED,true))
	refresh_live_duel(ui)

static func refresh_live_duel(ui) -> void:
	if not is_instance_valid(ui.page_container): return
	var live: Control = ui.page_container.find_child("AimLive",true,false) as Control
	if not is_instance_valid(live): return
	var session: Dictionary = ui.aim_live_session
	if session.is_empty(): return
	var score: Array = session.get("score",[0,0])
	var rounds: Array = session.get("rounds",[])
	var phase := str(session.get("phase","WARMUP"))
	var current := int(session.get("current_round",0))
	var elapsed := int(session.get("elapsed_minutes",0))
	var total := int(session.get("duration_minutes",Calendar.AIM_MAX_MINUTES))
	var hud: Dictionary=live.get_meta("aim_hud",{})
	if hud.is_empty(): return
	var combat := hud["combat"] as Control
	if is_instance_valid(combat):
		combat.call("set_score",score)
		var last_event: Variant = session.get("last_event",{})
		if last_event is Dictionary and not last_event.is_empty():
			combat.call("play_event",last_event,phase in ["HALFTIME","FINISHED"])
		# The stored result is final before the camera starts. Do not spoil
		# the replay in the score strip, status, tooltip or round timeline.
		if combat.call("round_pending") and not rounds.is_empty():
			score = combat.call("visible_score")
			rounds = rounds.slice(0,rounds.size()-1)
	var status: Label = hud["AimLiveStatus"] as Label
	if is_instance_valid(status):
		match phase:
			"WARMUP": status.text = "РАЗМИНКА  ·  10 МИН"
			"HALFTIME": status.text = "ПЕРЕРЫВ  ·  ПОСЛЕ 12 РАУНДОВ"
			"FINISHED": status.text = "МАТЧ ЗАВЕРШЁН"
			_:
				# Same left/right order as the player panels after the break.
				var first := 1 if current>12 else 0
				status.text = "В ЭФИРЕ   ·   %d : %d"%[int(score[first]),int(score[1-first])]
	var round_label: Label = hud["AimLiveRound"] as Label
	if is_instance_valid(round_label):
		if phase=="FINISHED":
			round_label.text = "ИТОГ  ·  %d РАУНДОВ"%rounds.size()
		elif current>0:
			round_label.text = "РАУНД %d  ·  ДО 13 ПОБЕД"%current
		else:
			round_label.text = "РАЗМИНКА"
	var time_label: Label = hud["AimLiveTime"] as Label
	if is_instance_valid(time_label):
		if phase=="FINISHED":
			time_label.text = "Матч занял %d игровых минут"%elapsed
		else:
			time_label.text = "Игровое время  ·  %d / %d мин"%[elapsed,total]
	var progress: ProgressBar = hud["progress"] as ProgressBar
	if is_instance_valid(progress): progress.value = float(ui.activity_progress)
	var timeline := hud["timeline"] as GridContainer
	if is_instance_valid(timeline):
		for i in range(timeline.get_child_count()):
			var tile: PanelContainer = timeline.get_child(i) as PanelContainer
			# The camera may reveal a point between two clock publications.
			# Repaint only newly visible/changed results, never a pending round.
			var side := int(int(rounds[i])!=0) if i<rounds.size() else 2
			tile.visible = phase!="FINISHED" or i<rounds.size()
			if int(tile.get_meta("aim_side",-1))==side: continue
			tile.set_meta("aim_side",side)
			var mark: Label = tile.get_child(0) as Label
			if i<rounds.size():
				var won := int(rounds[i])==0
				var tint: Color = GREEN if won else RED
				mark.text = "%02d %s"%[i+1,"+" if won else "−"]
				tile.tooltip_text = "Раунд %d · %s"%[i+1,"Победа" if won else "Поражение"]
				mark.add_theme_color_override("font_color",tint)
			else:
				mark.text = "%02d"%(i+1)
				tile.tooltip_text = ""
				mark.add_theme_color_override("font_color",MUTED)
			tile.add_theme_stylebox_override("panel",hud["skins"][side])
