extends Control
const Scoreboard = preload("res://scripts/dm_view/scoreboard.gd")
const Flow = preload("res://scripts/dm_view/timeline.gd")
const Stage = preload("res://scripts/dm_view/stage.gd")
const Runner = preload("res://scripts/dm_view/runner.gd")
const MissAccent = preload("res://scripts/dm_view/miss_accent.gd")
const Airshot = preload("res://scripts/airshot_overlay.gd")
const Layout = preload("res://scripts/dm_view/layout.gd")
const MapRadar = preload("res://scripts/dm_view/maps/radar.gd")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const REG = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const INK := Color("#09181d")
const PALE := Color("#afcbc6")
const MILK := Color("#eff8f6")
const TEAL := Color("#4df5ce")
const RED := Color("#ffa076")
const LEMON := Color("#ffdf88")
const GLASS := Color("#071817e6")
const TOP := 70.0
const FOOT := 58.0

const Badge = preload("res://scripts/faceit_level_badge.gd")
const GOLD := Color("#ffda8b")
const MINT := Color("#85e2bb")

var stage: Stage
var flow: Flow
var server := ""
var minutes := 0
var elapsed_seconds := 0
var lag_seconds := 0
var orbit_active := false
var goal := 0
var paused := false
var speed := 1.0
var notice := ""
var notice_clock := 0.0
var ear_clock := 0.0
var ear_at := Vector2.ZERO
# Store the same two-pixel clearance once per occupied box, not once
# for each subsequent placement attempt against that box.
var _blockers: Array[Rect2] = []
var _plate_bounds := Rect2()
var _projection_scale := Vector2.ONE
var _tiles := {}
var _runs: Array[Scoreboard.LabelFit] = []
var _run_index := 0
var _world := Rect2()
var _feed_items: Array[Dictionary] = []

# Last formatted scalars, never the scoreboard, people or event objects.
# Keep reading the presented prefix each frame, including on a resize, a
# pause, or a switch to a different match with the same revision number.
const HEADINGS := ["МЕСТО","ФРАГИ","СМЕРТИ","K/D","HS  /  HS %"]
const SMALL_HEADINGS := ["K","D","HS %"]

class Readout:
	var elo := -1
	var badge: Texture2D
	var level := -1
	var level_text := ""
	var name_raw := ""
	var name_text := ""
	var kills := 0
	var deaths := 0
	var heads := 0
	var rank := 0
	var count := 0
	var values := []
	var small_values := []
	var seconds := -1
	var target := -1
	var stamp := ""
	var multiplier := 0.0
	var pace := ""
	var lag := 0
	var lag_text := ""
	var map := ""
	var map_text := ""
	var serial := -1
	var status := ""
	var encounter_id := -1
	var won := false
	var peer := ""
	var weapon := ""
	var head := false
	var encounter := ""
	var chain_raw := ""
	var chain_name := ""
	var chain_ticks := -1
	var chain_count := -1
	var chain_wide := false
	var chain_detail := ""
	# At most three messages are laid out; retain just their numeric labels.
	var line_counts: Array[int] = [0,0,0]
	var line_badges: Array[String] = ["","",""]

var _readout := Readout.new()

# Harness-only visual switch. Do not write to the session, controls or
# saved preferences. Keep header, footer and actual contact effects identical.
var clean_view := false:
	set(value):
		if clean_view==value: return
		clean_view = value
		queue_redraw()

# Projected sizes follow FOV/window/zoom, not arbitrary world distance.
# Dropping a band takes eight extra points, so an archway doesn't cause
# alternating full / compact plates with every step of the character.
const BANDS := [0.0,56.0,108.0,184.0]
var _paint_index := 0

var _pinned_id := -1
var _pinned_until := -1

# Retain typography only for a matching visit. The current projection and
# visibility are re-evaluated for each frame, never smoothed through walls.
class Plate:
	var uid := ""
	var joined := -1
	var life := -1
	var last_draw := -1
	var pin_world := Vector3.ZERO
	var kills := -1
	var deaths := -1
	var score := ""
	var score_px := 0
	var score_width := 0.0
	var raw := ""
	var nick := ""
	var clean_title := "—"
	# A blocked full plate retries a short plate in the same socket.
	# Preserve one fit for each layout rather than evicting each other.
	var fits: Array[Scoreboard.LabelFit] = [Scoreboard.LabelFit.new(),Scoreboard.LabelFit.new()]
	var title_width := 0.0
	var title_limit := 0
	var px := 0
	var elo := -1
	var badge: Texture2D
	var level := -1
	var level_text := ""
	var pro := false
	var own := false
	var recent := false
	var depth_sq := 0.0
	var band := -1
	var model_height := 0.0
	var width_cap := 0.0
	var pose_age := 0.0
	var brief_until := 0.0
	var anchor := Vector2.ZERO
	var silhouette := Rect2()
	var box := Rect2()
	var compact := false
	var layout_valid := false
	var extent := Vector2.ZERO
	var draw_level := false
	var draw_pro := false
	var draw_score := false
	var icon := 0.0
	var chip := 0.0
	var full_title := 0.0
	var down_alpha := 0.0

var _projected_plates: Array[Plate] = []
var _plates := {}
# Fixed glyphs only (0, PRO and level numbers). Never retain actor names here.
var _plate_centres := {}
var _roster_revision := -1
var _miss := MissAccent.new()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func sample_ear(delta: float) -> void:
	ear_clock = maxf(0.0,ear_clock-delta)
	var loud := 0.0
	for signal_row in flow.footsteps:
		if signal_row[0]!="you" and signal_row[2]>loud:
			loud = signal_row[2]
			ear_clock = 0.333
			ear_at = signal_row[1]

func clear_unseen_cues() -> void:
	# Leave the verified feed, last encounter and scoreboard intact. Only
	# the brief cues belong to the visible viewport that received them.
	flow.joined.clear()
	flow.left.clear()
	notice = ""
	notice_clock = 0.0
	ear_clock = 0.0
	_pinned_id = int(flow.personal.get("id",-1))
	_pinned_until = -1

func update_notices() -> void:
	# Several events can be presented in one frame. Select our encounter
	# from the same authoritative prefix, not merely the last global event.
	if flow.personal.is_empty():
		_pinned_id = -1
		_pinned_until = -1
	elif _pinned_id!=int(flow.personal.id):
		_pinned_id = int(flow.personal.id)
		_pinned_until = elapsed_seconds+3
	var arrivals := flow.joined.size()
	var departures := flow.left.size()
	if arrivals + departures > 0:
		var pieces := PackedStringArray()
		if arrivals > 0:
			pieces.append(("В игре: "+str(flow.joined[0])) if arrivals==1 else ("Вошли: %d"%arrivals))
		if departures > 0:
			pieces.append(("Вышел: "+str(flow.left[0])) if departures==1 else ("Вышли: %d"%departures))
		notice = "    /    ".join(pieces)
		notice_clock = 1.42
		flow.joined.clear()
		flow.left.clear()

func _tag(x: float, y: float, value: String, px: int, color: Color, centre := false, bold := true, limit := -1.0) -> void:
	var font: Font = BOLD if bold else REG
	if limit >= 0.0 or centre:
		var run := Scoreboard.measured(_runs, _run_index, font, value, limit, px, centre)
		_run_index += 1
		value = run.display
		x -= run.midpoint
	draw_string(font,Vector2(x,y).round(),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _message_width(value: String, px: int) -> float:
	var run := Scoreboard.measured(_runs,_run_index,BOLD,value,-1.0,px,true)
	_run_index += 1
	return ceilf(run.midpoint*2.0)

func _box(r: Rect2, tone: Color, radius := 6) -> void:
	draw_style_box(Scoreboard.rounded_box(_tiles,tone,radius),r)

func _screen(point: Vector3) -> Vector2:
	return _world.position + stage.camera.unproject_position(point)*_projection_scale

func _draw() -> void:
	_run_index = 0
	if not stage or not flow or size.x < 4.0: return
	_world = Rect2(0,TOP,size.x,size.y-TOP-FOOT)
	_blockers.clear()
	if not flow.people.has("you") or not stage.crowd.players.has("you") or not stage.crowd.players["you"].visible:
		_plates.clear()
		draw_rect(Rect2(Vector2.ZERO,size),INK)
		_tag(size.x/2,size.y/2-24,"CYBERSHOKE    /    FFA    ·    "+server,17,TEAL,true)
		_tag(size.x/2,size.y/2+12,"Ожидание данных сервера",24,MILK,true)
		_tag(size.x/2,size.y/2+43,"Пауза" if paused else "Табло доступно по TAB",17,PALE,true,false)
		return
	_projection_scale = _world.size/Vector2(stage.size)
	_plate_bounds = _world.grow(-5.0)
	if stage.spawn_cut > 0:
		draw_rect(_world,Color(0.73,0.87,0.79,stage.spawn_cut*2.35))
	_header(flow.people["you"])
	_footer()
	if not clean_view:
		_activity()
		_messages()
		_radar()
	_tags_and_contact()

func _header(own: Dictionary) -> void:
	var w := size.x
	var short := w<1160
	var tiny := w<805
	var margin := 12.0 if short else 19.0
	var left := minf(353.0,w*0.215)
	var clock_w := 172.0 if tiny else (258.0 if short else 316.0)
	var gear_w := clampf(w*0.123,176.0,265.0) if w>=1390 else 0.0
	draw_rect(Rect2(0,0,w,TOP),INK)
	draw_rect(Rect2(0,TOP-2,w,2),Color("#26514f"))
	if goal>0:
		draw_rect(Rect2(0,TOP-2,w*clampf(float(elapsed_seconds)/(goal*60.0),0,1),2),TEAL)
	var identity_x := margin
	var elo := int(own.get("elo",-1))
	if elo>=0 and left>=212:
		if _readout.elo!=elo:
			_readout.elo = elo
			_readout.badge = Badge.texture(elo)
			_readout.level = Badge.level(elo)
			_readout.level_text = str(_readout.level)
		draw_texture_rect(_readout.badge,Rect2(margin,13,43,43),false)
		var level := _readout.level
		if level<=10:
			draw_circle(Vector2(margin+21.5,34.5),12.1,Color("#1f1f22"),true,-1,true)
			_tag(margin+21.5,40,_readout.level_text,15 if level==10 else 18,MILK,true)
		identity_x += 54
	var pro := bool(own.get("pro",false))
	var show_hp := left-identity_x>=228
	var caption_size := 15 if short else Scoreboard.CAPTION
	_tag(identity_x,25,"FFA   /   ВЫ   ·   PRO" if pro else "FFA   /   ВЫ",caption_size,GOLD if pro else TEAL,false,true,left-identity_x-(76 if show_hp else 8))
	if show_hp:
		var down: bool = stage.crowd.players["you"].falling
		_tag(left-13-34,25,"HP 0" if down else "HP 100",caption_size,RED if down else MINT,true)
	var raw := str(own.name)
	if _readout.name_raw!=raw:
		_readout.name_raw = raw
		_readout.name_text = raw.replace("\n"," ").replace("\r"," ")
	_tag(identity_x,54,_readout.name_text,20 if short else 24,MILK,false,true,left-identity_x-8)
	var k := int(own.k)
	var d := int(own.d)
	var heads := int(own.hs)
	var rank := flow.order.find("you")
	var count := flow.order.size()
	if (_readout.values.is_empty() or _readout.kills!=k or _readout.deaths!=d
			or _readout.heads!=heads or _readout.rank!=rank or _readout.count!=count):
		_readout.kills = k
		_readout.deaths = d
		_readout.heads = heads
		_readout.rank = rank
		_readout.count = count
		var place := "%d / %d"%[rank+1,count] if rank>=0 else "—"
		var rate := Scoreboard.hs_percent(k,heads)
		_readout.small_values = [str(k),str(d),rate]
		_readout.values = [place,_readout.small_values[0],_readout.small_values[1],Scoreboard.ratio(k,d),"%d  ·  %s"%[heads,rate]]
	var headings := SMALL_HEADINGS if tiny else HEADINGS
	var values := _readout.small_values if tiny else _readout.values
	var cell := (w-left-clock_w-gear_w)/headings.size()
	for i in headings.size():
		var x := left+i*cell
		var hot := i==(0 if tiny else 1)
		if hot: _box(Rect2(x+3,6,cell-6,TOP-14),Color("#103731"),5)
		else: draw_rect(Rect2(x,15,1,39),Color("#214046"))
		var rate_only := not tiny and cell<128 and i==4
		var value: String = _readout.small_values[2] if rate_only else values[i]
		_tag(x+cell*0.5,24,"HS %" if rate_only else headings[i],14 if short else caption_size,PALE,true,true,cell-9)
		_tag(x+cell*0.5,53,value,24 if cell>116 and value.length()<=8 else 19,TEAL if hot else MILK,true,true,cell-9)
	if gear_w>0:
		var gx := w-clock_w-gear_w
		draw_rect(Rect2(gx,15,1,39),Color("#214046"))
		_tag(gx+gear_w/2,24,"НАБОР",caption_size,PALE,true)
		_tag(gx+gear_w/2,53,str(own.weapon),20,MILK,true,true,gear_w-20)
	var cx := w-clock_w
	draw_rect(Rect2(cx,15,1,39),Color("#214046"))
	if _readout.pace.is_empty() or _readout.multiplier!=speed:
		_readout.multiplier = speed
		_readout.pace = "×"+(str(roundi(speed)) if is_equal_approx(speed,float(roundi(speed))) else String.num(speed,2))
	if _readout.seconds!=elapsed_seconds or _readout.target!=goal or _readout.stamp.is_empty():
		_readout.seconds = elapsed_seconds
		_readout.target = goal
		_readout.stamp = Scoreboard.clock(elapsed_seconds,goal)
	var state := "Пауза" if paused else _readout.pace
	var time_value := _readout.stamp
	var lag := lag_seconds>0 and not paused
	if lag and _readout.lag!=lag_seconds:
		_readout.lag = lag_seconds
		_readout.lag_text = "Догоняем: +%d с"%lag_seconds
	var caption := _readout.lag_text if lag else "ВРЕМЯ СЕССИИ"
	if tiny:
		_tag(cx+clock_w*0.5,24,caption if lag else state,15,LEMON if paused or lag else TEAL,true)
		_tag(cx+clock_w*0.5,52,time_value,17,MILK,true,true,clock_w-8)
	else:
		var badge_w := 74.0 if short else 87.0
		var clock_x := cx+margin
		var available := clock_w-3*margin-badge_w
		_tag(clock_x,24,caption,caption_size,LEMON if lag else PALE,false,true,available)
		_tag(clock_x,53,time_value,19 if short else 22,MILK,false,true,available)
		_box(Rect2(w-margin-badge_w,15,badge_w,38),Color("#463923") if paused else Color("#153d39"))
		_tag(w-margin-badge_w*0.5,41,state,17 if short else 19,LEMON if paused else TEAL,true)

func _key_hint(x: float,y: float,key: String,word: String,active: bool=false) -> void:
	_box(Rect2(x,y,48,21),TEAL if active else Color("#244049"),4)
	_tag(x+24,y+16,key,14,INK if active else MILK,true)
	_tag(x+58,y+16,word,15,TEAL if active else PALE)

func _footer() -> void:
	var w := size.x
	var y := size.y-FOOT
	draw_rect(Rect2(0,y,w,FOOT),INK)
	draw_rect(Rect2(0,y,w,1),Color("#24534e"))
	var left := minf(w*0.262,360.0)
	var hints := 153.0 if w>=960 else 0.0
	var status_w := minf(w*0.305,466.0)
	var info_x := w-status_w-hints
	var location: Vector3 = stage.crowd.players["you"].position
	var area := stage.crowd.plan.label(Layout.ground(location),location.y)
	if _readout.map_text.is_empty() or _readout.map!=server:
		_readout.map = server
		_readout.map_text = "FFA    /    "+server.to_upper()
	_tag(16,y+23,_readout.map_text,16,TEAL,false,true,left-25)
	_tag(16,y+46,area,16,MILK,false,true,left-25)
	var own := flow.personal
	var activity := "Ждём первую встречу" if flow.people.size()>1 else "Ждём других игроков"
	var tint := PALE
	if not own.is_empty():
		var win: bool = own.a == "you"
		var peer: String = own.victim if win else own.by
		if (_readout.encounter_id!=own.id or _readout.won!=win or _readout.peer!=peer
				or _readout.weapon!=own.weapon or _readout.head!=own.head or _readout.encounter.is_empty()):
			_readout.encounter_id = own.id
			_readout.won = win
			_readout.peer = peer
			_readout.weapon = str(own.weapon)
			_readout.head = own.head
			_readout.encounter = "#%d   "%own.id + ("Ваш фраг   ›   " if win else "Вас убил   ›   ")+peer
			_readout.encounter += "    /    "+_readout.weapon+("    HS" if own.head else "")
		activity = _readout.encounter
		tint = TEAL if win else RED
	_tag(left,y+23,"ПОСЛЕДНЯЯ ВСТРЕЧА" if w>870 else "ВСТРЕЧА",15,PALE)
	_tag(left,y+46,activity,18 if w>870 else 15,tint,false,true,info_x-left-12)
	if _readout.serial!=flow.serial or _readout.status.is_empty():
		_readout.serial = flow.serial
		_readout.status = "СОБЫТИЯ   /   "+str(flow.serial)
	_tag(info_x,y+23,_readout.status,15,PALE,false,true,status_w-12)
	var detail := ("Свёрнуто: %d"%flow.folded) if flow.folded>0 else "По событиям сервера"
	if flow.gap: detail = ("Свёрнуто: %d · сверка"%flow.folded) if flow.folded>0 else "Сверено по таблице"
	# HP is a visual signal, never an independent damage counter.
	var hp_x := w-hints-142
	if status_w>257:
		_tag(info_x,y+46,detail,16,LEMON if flow.gap else MILK,false,false,hp_x-info_x-9)
	else:
		hp_x = info_x
	_tag(hp_x,y+46,"HP · анимация",15,MINT)
	if hints>0:
		_key_hint(w-hints+8,y+6,"TAB","Табло")
		_key_hint(w-hints+8,y+31,"ПКМ","Обзор",orbit_active)

func _activity() -> void:
	var player: Runner = stage.crowd.players["you"]
	var w := size.x
	if paused or player.falling or player.spawn_age < 0.217 and player.life>1:
		var tint := RED if player.falling else TEAL
		var message := "Возвращение в игру" if player.falling else "Снова в игре"
		if player.falling and player.drop < 0.76 and flow.personal.get("id",-1)==player.fallen_on:
			message = "Вас убил " + str(flow.personal.by)
		if paused:
			tint = LEMON
			message = "Пауза"
		var area := Rect2(w*0.5-143,_world.end.y-74,286,52)
		_box(area,GLASS)
		_tag(area.get_center().x,area.position.y+31,message,19,tint,true,true,260)
		if player.falling and not paused:
			draw_rect(Rect2(area.position+Vector2(12,42),Vector2(262*clampf(player.down_time/maxf(0.001,player.down_span),0,1),3)),tint)
		_blockers.append(area.grow(2))
	if notice_clock > 0.0 and w>=960:
		var width := minf(324.0,w*0.31)
		var area := Rect2(14,_world.position.y+13,width,33)
		_box(area,GLASS)
		_tag(area.get_center().x,area.position.y+23,notice,16,MILK,true,false,width-20.0)
		_blockers.append(area.grow(2))

func _messages() -> void:
	if flow.feed.is_empty() or size.x<514: return
	var capacity := 3 if _world.size.y>=470 and size.x>=940 else 2
	var events := _feed_items
	if _pinned_until>=elapsed_seconds and not flow.personal.is_empty() and _pinned_id==int(flow.personal.id):
		events.append(flow.personal)
	for entry: Dictionary in flow.feed:
		if events.size()>=capacity: break
		if not events.is_empty() and entry.id==events[0].id: continue
		events.append(entry)
	var w := clampf(size.x*0.30,218,347)
	var x := size.x-w-14
	var y := TOP+13
	var box := Rect2(x,y,w,31*events.size())
	var summary := flow.quick_chain()
	_blockers.append(box.grow(2))
	for i in events.size():
		var event := events[i]
		var win: bool = event.a=="you"
		var loss: bool = event.b=="you"
		var line := y+31*i
		var tint := TEAL if win else (RED if loss else PALE)
		var paper := Color("#104537f5") if win else (Color("#512824f5") if loss else Color("#07161ddb"))
		_box(Rect2(x,line,w,29),paper,4)
		if win or loss: draw_rect(Rect2(x,line+3,3,23),tint)
		var half := (w-72.0)*0.5
		var f := Scoreboard.CAPTION if w>280 else 15
		var name_width := half
		if not summary.is_empty() and event.id!=summary.id:
			var count := flow.quick_count(event)
			if count>1:
				if _readout.line_counts[i]!=count:
					_readout.line_counts[i] = count
					_readout.line_badges[i] = "×%d"%count
				var badge := _readout.line_badges[i]
				var span := _message_width(badge,14)
				name_width = maxf(0.0,half-span-5)
				_tag(x+10+half-span,line+20,badge,14,GOLD)
		_tag(x+10,line+20,"ВЫ" if win else str(event.by),f,TEAL if win else MILK,false,true,name_width)
		_tag(x+half+20,line+21,"›",21,tint,true)
		_tag(x+half+31,line+20,"ВЫ" if loss else str(event.victim),f,RED if loss else MILK,false,true,half)
		if event.head:
			_box(Rect2(x+w-37,line+4,31,21),Color("#514123"),4)
			_tag(x+w-22,line+20,"HS",14,LEMON,true)
	if not summary.is_empty(): _quick_summary(summary,x,y+31*events.size(),w)
	events.clear()

# Keep the ordinary feed and the pinned personal event intact.
func _quick_summary(row: Dictionary, x: float, y: float, w: float) -> void:
	if y+29>_world.end.y: return
	var own: bool = row.actor=="you"
	var raw := "ВЫ" if own else str(row.by)
	if raw!=_readout.chain_raw:
		_readout.chain_raw = raw
		_readout.chain_name = raw.replace("\n"," ").replace("\r"," ")
	var ticks: int = row.tick-row.first
	var count: int = row.count
	var wide := w>254
	if _readout.chain_ticks!=ticks or _readout.chain_count!=count or _readout.chain_wide!=wide:
		_readout.chain_ticks = ticks
		_readout.chain_count = count
		_readout.chain_wide = wide
		var seconds := ("%.1f"%(float(ticks)/Flow.Trail.HZ)).replace(".",",")
		_readout.chain_detail = ("Серия ×%d за %s с" if wide else "×%d за %s с")%[count,seconds]
	var detail := _readout.chain_detail
	var px := 16 if w>280 else 14
	var right := _message_width(detail,px)
	var bar := Rect2(x,y,w,29)
	_blockers.append(bar.grow(2))
	_box(bar,Color("#103731f5") if own else Color("#392f1df5"),4)
	_tag(x+10,y+20,_readout.chain_name,px,MILK,false,true,maxf(0.0,w-right-28))
	_tag(x+w-10-right,y+20,detail,px,TEAL if own else GOLD)

func _radar() -> void:
	var compact := size.x < 936.0 or _world.size.y < 478.0
	if compact and (size.x < 600.0 or _world.size.y < 265.0): return
	var radar_scale := 0.68 if compact else 1.0
	var panel_size := Vector2(184,137)*radar_scale
	var r := Rect2(Vector2(16.0,_world.end.y-16.0-panel_size.y),panel_size)
	# Keep the middle of a small arena free. The feed and respawn panel
	# have already registered their actual bounds before the radar draws.
	if compact:
		var room := r.grow(6.0)
		if not _world.encloses(room): return
		for reserved: Rect2 in _blockers:
			if room.intersects(reserved): return
	_box(r,GLASS)
	_blockers.append(r.grow(2))
	var c := r.get_center()
	var field := Rect2(c-Vector2(85,62)*radar_scale,Vector2(170,124)*radar_scale)
	var observer: Runner = stage.crowd.players["you"]
	var origin := Layout.ground(observer.position)
	var bearing := Layout.ground(observer.transform.basis.x)
	# Scale both the drawing rectangle and pixels per metre. The compact
	# map covers the same streets; neither range nor sightings grow.
	var rate := 3.124*radar_scale
	var plan := stage.crowd.plan
	MapRadar.draw(self,plan,field,origin,rate)
	_tag(field.end.x-11,field.position.y+11,"N",11,PALE)
	if ear_clock>0 and origin.distance_squared_to(ear_at)>0.12:
		var angle := (ear_at-origin).angle()
		var tint := Color(LEMON,0.85*smoothstep(0.0,0.28,ear_clock))
		draw_arc(c,37.0*radar_scale,angle-0.35,angle+0.35,12,tint,3.0*radar_scale,true)
		draw_arc(c,43.0*radar_scale,angle-0.27,angle+0.27,11,tint,1.9*radar_scale,true)
	for runner: Runner in stage.crowd.render_order:
		if not runner.visible: continue
		var xz := Layout.ground(runner.position)
		var dot := c+(xz-origin)*rate
		if not field.has_point(dot): continue
		var own := runner.uid == "you"
		if not own:
			if origin.distance_squared_to(xz)>15.6*15.6: continue
			if bearing.dot(origin.direction_to(xz))<0.415 or not plan.open_view(observer.position,runner.position): continue
		var tone := TEAL if own else (LEMON if runner.fired>0.0 else MILK)
		if own:
			var camera_back := stage.camera.transform.basis.z
			var direction := Vector2(-camera_back.x,-camera_back.z).normalized()
			var cone := 26.0*radar_scale
			draw_colored_polygon(PackedVector2Array([dot,dot+direction.rotated(-0.49)*cone,dot+direction.rotated(0.49)*cone]),Color("#42e8cc43"))
			# The small line follows the runner; the translucent cone
			# above follows the camera when it orbits the runner.
			draw_line(dot+bearing*(5.2*radar_scale),dot+bearing*(12.3*radar_scale),TEAL,1.9*radar_scale,true)
		if runner.action_age < 0.256 and not runner.falling:
			var target := Layout.ground(runner.last_target)
			var end := c+(target-origin)*rate
			if field.has_point(end) and (plan.accent_clear(observer.position+Vector3.UP*1.48,runner.last_target) if plan.atlas else plan.clear(origin,target)):
				draw_line(dot,end,Color(LEMON,0.82),1.6*radar_scale,true)
		if runner.falling:
			draw_line(dot+Vector2(-3,3)*radar_scale,dot+Vector2(3,-3)*radar_scale,RED,1.6*radar_scale,true)
			draw_line(dot-Vector2.ONE*(3.0*radar_scale),dot+Vector2.ONE*(3.0*radar_scale),RED,1.6*radar_scale,true)
		else:
			draw_circle(dot,(5.3 if own else 3.3)*radar_scale,tone,true,-1,true)

func _on_screen(r: Rect2) -> bool:
	if not _world.encloses(r): return false
	for block: Rect2 in _blockers:
		if block.intersects(r): return false
	return true

func _measure_plate(plate: Plate, actor: Runner, small: bool) -> void:
	var row: Dictionary = flow.people[actor.uid]
	var kills := -1
	var deaths := -1
	if row.get("joined") is int and row.joined==actor.since:
		if row.get("k") is int and row.get("d") is int:
			kills = row.k
			deaths = row.d
	var score_px := 17 if small else 15
	if plate.kills!=kills or plate.deaths!=deaths or plate.score_px!=score_px:
		plate.layout_valid = false
		plate.kills = kills
		plate.deaths = deaths
		plate.score_px = score_px
		plate.score = "%d / %d"%[kills,deaths] if kills>=0 and deaths>=0 else ""
		plate.score_width = ceilf(BOLD.get_string_size(plate.score,HORIZONTAL_ALIGNMENT_LEFT,-1,score_px).x) if not plate.score.is_empty() else 0.0
	var rating: Variant = row.get("elo",-1)
	var elo := int(rating) if rating is int or rating is float else -1
	if elo!=plate.elo:
		plate.layout_valid = false
		plate.elo = elo
		plate.badge = Badge.texture(elo) if elo>=0 else null
		plate.level = Badge.level(elo) if elo>=0 else -1
		plate.level_text = str(plate.level)
	var contract: Variant = row.get("pro",false)
	var is_pro: bool = contract is bool and contract
	if is_pro!=plate.pro:
		plate.layout_valid = false
		plate.pro = is_pro
	plate.recent = actor.action_serial>=0 and actor.action_age<0.30
	plate.pose_age = actor.spawn_age
	# Never exceed the figure's projected standing height in width. Make
	# expansion slightly harder than contraction to prevent edge flicker.
	if plate.width_cap>plate.model_height or plate.model_height>=plate.width_cap+16.0:
		plate.width_cap = 12.0*floorf(plate.model_height/12.0)
		plate.layout_valid = false
	var previous_band := plate.band
	plate.band = maxi(0,plate.band)
	while plate.band<3 and plate.model_height>=BANDS[plate.band+1]: plate.band+=1
	while plate.band>0 and plate.model_height<BANDS[plate.band]-8.0: plate.band-=1
	if previous_band!=plate.band: plate.layout_valid = false
	if plate.raw!=actor.nick:
		plate.layout_valid = false
		plate.raw = actor.nick
		plate.clean_title = plate.raw.replace("\n"," ").replace("\r"," ").strip_edges()
		if plate.clean_title.is_empty(): plate.clean_title = "—"
		plate.title_limit = -1

func _by_priority(a: Plate, b: Plate) -> bool:
	# Active silhouettes and nearby names win; our own identity and full
	# score are already anchored in the header. A fallen marker goes last.
	if (a.down_alpha>0)!=(b.down_alpha>0): return a.down_alpha<=0
	if a.own!=b.own: return not a.own
	if a.recent!=b.recent: return a.recent
	if a.depth_sq!=b.depth_sq: return a.depth_sq<b.depth_sq
	return a.uid<b.uid

func _dimensions(plate: Plate,small: bool,brief: bool) -> Vector2:
	# Only intrinsic metrics are invariant. Projection, placement and priority are
	# recalculated every frame; _measure_plate tracks small via score_px.
	var compact := brief or plate.band<3 or plate.own
	if plate.layout_valid and plate.compact==compact: return plate.extent
	plate.layout_valid = false
	plate.compact = compact
	var far := plate.band<2
	var cap := minf(256.0,plate.width_cap)
	if far: cap = minf(96.0,cap)
	elif plate.compact: cap = minf(214.0,cap)
	if cap<46.0: return Vector2.ZERO
	var px := (15 if far else (16 if plate.compact else 18))+(2 if small else 0)
	plate.icon = (22.0 if far else (25.0 if plate.compact else 27.0))+(4.0 if small else 0.0)
	plate.chip = 38.0 if small else 34.0
	var padding := 14.0 if plate.compact else 18.0
	var room := cap-padding
	plate.draw_level = plate.badge!=null and room>=plate.icon+38.0
	if not plate.draw_level and plate.compact: plate.icon = float(px+1)
	var level_space := plate.icon+5.0 if plate.draw_level else 0.0
	room -= level_space
	# Omit detail instead of squashing the type. Full K, D, HS and FACEIT
	# values remain on TAB even where a distant figure is only a few pixels.
	plate.draw_score = not plate.score.is_empty() and not far
	var score_space := 0.0
	if plate.compact:
		plate.draw_score = plate.draw_score and room>=plate.score_width+56.0
		if plate.draw_score: score_space = plate.score_width+11.0
	elif cap<plate.score_width+98.0:
		plate.draw_score = false
	room -= score_space
	plate.draw_pro = plate.pro and not far and room>=plate.chip+45.0
	var pro_space := plate.chip+5.0 if plate.draw_pro else 0.0
	room -= pro_space
	var limit := floori(minf(room,px*7.0))
	if plate.title_limit!=limit or plate.px!=px:
		plate.px = px
		plate.title_limit = limit
		var run := Scoreboard.measured(plate.fits,int(plate.compact),BOLD,plate.clean_title,limit,px,true)
		plate.nick = run.display
		plate.title_width = ceilf(run.midpoint*2.0)
	if plate.nick.is_empty() or plate.nick=="…": return Vector2.ZERO
	plate.full_title = plate.title_width+level_space+pro_space+score_space
	var width := plate.full_title+padding
	if not plate.compact:
		width = maxf(width,98.0+(plate.score_width if plate.draw_score else 0.0))
	var height := plate.icon+(6.0 if plate.compact else (23.0 if small else 20.0))
	plate.extent = Vector2(width,height)
	plate.layout_valid = true
	return plate.extent

func _place_plate(plate: Plate,dim: Vector2) -> Rect2:
	if dim.x<=0.0: return Rect2()
	# One local socket, never a search across lanes or another player's
	# shoulder. A shorter version can fit in the SAME socket when crowded.
	var pos := plate.anchor-Vector2(dim.x*0.5,dim.y+5)
	if plate.own:
		# Over-the-shoulder view: keep the lane between the player's face
		# and the centre of the frame unobstructed, including during orbit.
		var shoulder := plate.silhouette.position
		pos = shoulder+Vector2(-dim.x-11.0,plate.model_height*0.31-dim.y*0.5)
		if pos.x+dim.x>_world.get_center().x-_world.size.x*0.1: return Rect2()
	var area := Rect2(pos.round(),dim)
	if not _plate_bounds.encloses(area) or not _on_screen(area): return Rect2()
	return area

func _plate_tag(x: float, y: float, value: String, px: int, tint: Color) -> void:
	# Projection can reorder plates every frame. Centre by glyph and size,
	# not by this frame's draw ordinal in the variable-width HUD text runs.
	if not _plate_centres.has(value): _plate_centres[value] = {}
	var widths: Dictionary = _plate_centres[value]
	if not widths.has(px):
		widths[px] = BOLD.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*0.5
	_tag(x-float(widths[px]),y,value,px,tint)

func _draw_plate(plate: Plate,small: bool) -> void:
	var box := plate.box
	var c := box.get_center()
	if plate.down_alpha>0:
		# No traveling corpse card. A visual 0 stays on the last standing
		# socket, fades with the original pose, and cannot follow a respawn.
		var color := Color(RED,plate.down_alpha)
		draw_rect(box,Color(INK,0.86*plate.down_alpha))
		draw_rect(Rect2(c.x-10,c.y-1,8,2),color)
		draw_rect(Rect2(c.x-7,c.y-4,2,8),color)
		_plate_tag(c.x+6,c.y+5,"0",15,color)
		return
	var tint := TEAL if plate.own else MINT
	var ink := TEAL if plate.own else (GOLD if plate.pro else MILK)
	_box(box,Color("#093533ec") if plate.own else Color("#09171dea"),5)
	var y := box.position.y+plate.icon*0.5+2.0
	var x := roundf(c.x-plate.full_title*0.5)
	if plate.draw_pro:
		var h := 19.0 if small else 17.0
		_box(Rect2(x,y-h*0.5,plate.chip,h),GOLD,3)
		_plate_tag(x+plate.chip*0.5,y+h*0.265,"PRO",15 if small else 13,Color("#302314"))
		x += plate.chip+5.0
	_tag(x,y+plate.px*0.356,plate.nick,plate.px,ink)
	x += plate.title_width
	if plate.draw_level:
		var icon := plate.icon
		var badge := Rect2(x+5,y-icon*0.5,icon,icon)
		draw_texture_rect(plate.badge,badge,false)
		if plate.level<=10:
			var number_px := roundi(icon*(0.42 if plate.level==10 else 0.50))
			draw_circle(badge.get_center(),icon*0.282,Color("#1f1f22"),true,-1,true)
			_plate_tag(badge.get_center().x,y+number_px*0.36,plate.level_text,number_px,MILK)
		x += icon+5.0
	if plate.compact:
		if plate.draw_score:
			draw_rect(Rect2(x+5,y-7,1,14),Color("#75908e"))
			_tag(x+11,y+plate.score_px*0.36,plate.score,plate.score_px,MILK)
		draw_rect(Rect2(box.position.x+6,box.end.y-3,box.size.x-12,2),tint)
		return
	# No invented damage. Live near actors retain the visual 100 and their
	# event-derived score. At range the same state is a thin line only.
	var hp_px := 16 if small else 14
	var line := roundf(box.end.y-(11.0 if small else 10.0))
	var start := box.position.x+9
	var end := box.end.x-9
	draw_rect(Rect2(start,line-1,9,2),tint)
	draw_rect(Rect2(start+3.5,line-4.5,2,9),tint)
	_tag(start+13,line+hp_px*0.36,"100",hp_px,tint)
	start += 13+hp_px*2.35
	if plate.draw_score:
		end -= plate.score_width
		_tag(end,line+plate.score_px*0.36,plate.score,plate.score_px,MILK)
		end -= 8.0
	draw_rect(Rect2(start,line-1.5,maxf(0,end-start),3),tint)

func _guard(body: Vector2,head: Vector2,feet: Vector2,projected: float) -> Rect2:
	# The original guard covered only a few pixels of the forehead. Protect
	# head, shoulders and torso even when this actor has no readable label.
	var pad := clampf(projected*0.18,7.0,_world.size.x*0.13)
	var top := head.y-clampf(projected*0.106,5.0,72.0)
	var left := minf(head.x,minf(body.x,feet.x))-pad
	var right := maxf(head.x,maxf(body.x,feet.x))+pad
	var bottom := maxf(body.y,maxf(head.y+7,feet.y))
	return Rect2(left,top,right-left,bottom-top)

func clear_misses() -> void:
	_miss.clear()

func sample_misses(dt: float,animate: bool) -> void:
	var display := Vector2(size.x,size.y-TOP-FOOT)
	_miss.step(stage,flow,dt,display,animate and not paused and speed<=4.0 and lag_seconds==0)
	# The deferred draw uses streaks only. End this frame's borrow even
	# when the effect declined a paused, occluded or skipped sample.
	if is_instance_valid(stage) and stage.crowd: stage.crowd.visible_preparations.clear()

func _draw_misses() -> void:
	var lens := stage.camera
	var plan := stage.crowd.plan
	for streak in _miss.streaks:
		if streak.age<0.0: continue
		# Recheck the camera after an orbit. Never draw the old line over
		# cover solely because it was visible from the previous eye.
		if lens.is_position_behind(streak.origin) or lens.is_position_behind(streak.tip): continue
		if not plan.accent_clear(lens.global_position,streak.origin) or not plan.accent_clear(lens.global_position,streak.tip): continue
		Airshot.draw(self,_world,_screen(streak.origin),_screen(streak.tip),streak.age/MissAccent.LIFETIME,streak.weight)

func _tags_and_contact() -> void:
	_draw_misses()
	_paint_index += 1
	var visible_plates := _projected_plates
	var outer := _world.grow(4)
	var lens := stage.camera
	var lens_position := lens.position
	var lens_world := lens.global_position
	var plan := stage.crowd.plan
	var eye := Layout.ground(lens_position)
	var small := get_window().size.y<900 or get_screen_transform().get_scale().x<0.77
	if _roster_revision!=flow.revision:
		_roster_revision = flow.revision
		for uid in _plates.keys():
			if not flow.people.has(uid): _plates.erase(uid)
	for actor: Runner in stage.crowd.render_order:
		if not actor.visible: continue
		var origin := actor.position
		if lens.is_position_behind(origin): continue
		# Godot's to_global is this same transform applied to the point.
		# Neither the actor nor the lens moves during this draw pass.
		var frame := actor.global_transform
		var neck := frame*actor.helmet.position
		if lens.is_position_behind(neck): continue
		var p := _screen(neck)
		var waist := Vector2.ZERO
		var check_waist := not outer.has_point(p)
		if check_waist:
			waist = _screen(frame*actor.body.position)
			if not _world.has_point(waist): continue
		if plan.atlas:
			if not plan.accent_clear(lens_world,neck): continue
		elif not plan.clear(eye,Layout.ground(origin)): continue
		if actor.fired>0 or actor.burst_glow>0.0:
			var source := frame*actor.tip
			# A visible actor is not evidence that the observer can see
			# both endpoints. Never reveal a contact around a corner.
			if (not lens.is_position_behind(source) and not lens.is_position_behind(actor.last_target)
					and plan.accent_clear(lens_world,source)
					and plan.accent_clear(lens_world,actor.last_target)
					and plan.accent_clear(source,actor.last_target)
					and (not actor.burst or _burst_visible(actor,source))):
				_flash(_screen(source),_screen(actor.last_target),actor.fired,actor.uid=="you",actor.burst_glow)
		if clean_view or not flow.people.has(actor.uid): continue
		# A turning head can already be on the hidden side of a corner.
		if not plan.atlas and plan.obscured(eye,Layout.ground(neck),actor.falling and actor.drop>0.4): continue
		var feet := _screen(origin)
		var projected := clampf(feet.y-p.y,0.0,_world.size.y*1.25)
		if not check_waist: waist = _screen(frame*actor.body.position)
		var body := _guard(waist,p,feet,projected)
		_blockers.append(body.grow(2))
		if not _world.has_point(p): continue
		if flow.people[actor.uid].get("joined",-1)!=actor.since: continue
		var plate := _plates.get(actor.uid) as Plate
		if not plate or plate.joined!=actor.since or plate.life!=actor.life:
			if actor.falling: continue
			plate = Plate.new()
			plate.uid = actor.uid
			plate.joined = actor.since
			plate.life = actor.life
			plate.own = actor.uid=="you"
			_plates[actor.uid] = plate
		plate.box = Rect2()
		plate.depth_sq = origin.distance_squared_to(lens_position)
		plate.model_height = projected
		plate.silhouette = body
		plate.down_alpha = 0.0
		if actor.falling:
			# Only a label actually shown on the preceding frame may fade.
			# Reproject that standing point; do not follow the collapsing
			# skeleton, switch sides, or reappear after an intervening occluder.
			if plate.own or plate.last_draw!=_paint_index-1 or actor.down_time>=0.15 or actor.drop>=0.35: continue
			if plate.pin_world.distance_squared_to(neck)>0.62*0.62 or lens.is_position_behind(plate.pin_world): continue
			if not (plan.accent_clear(lens_world,plate.pin_world) if plan.atlas else plan.clear(eye,Layout.ground(plate.pin_world))): continue
			plate.anchor = _screen(plate.pin_world)
			plate.down_alpha = 1.0-smoothstep(0.0,0.15,actor.down_time)
			if plate.down_alpha<=0.01: continue
		else:
			plate.pin_world = neck+Vector3.UP*0.20
			if lens.is_position_behind(plate.pin_world): continue
			plate.anchor = _screen(plate.pin_world)
			plate.anchor.y = minf(plate.anchor.y,body.position.y)
			_measure_plate(plate,actor,small)
			if plate.band==0: continue
		visible_plates.append(plate)
	visible_plates.sort_custom(_by_priority)
	for plate in visible_plates:
		if plate.down_alpha>0:
			plate.box = _place_plate(plate,Vector2(32,21))
		else:
			var brief := plate.pose_age<plate.brief_until
			plate.box = _place_plate(plate,_dimensions(plate,small,brief))
			if not plate.box.has_area() and not plate.compact:
				# Use the same pose clock, not a second animation timer. Do
				# not retry a blocked tall plate on every single frame.
				plate.brief_until = plate.pose_age+0.20
				plate.box = _place_plate(plate,_dimensions(plate,small,true))
		if not plate.box.has_area(): continue
		plate.last_draw = _paint_index
		_blockers.append(plate.box.grow(2))
		_draw_plate(plate,small)
	visible_plates.clear()

func _burst_visible(actor: Runner, source: Vector3) -> bool:
	# Don't chase a falling model or hold the actor's heading for an effect.
	# If the original framing breaks, drop the glow rather than turning back.
	var accent := actor.burst
	var peer: Runner = stage.crowd.players.get(accent.peer)
	if not is_instance_valid(peer) or not peer.visible or not peer.falling: return false
	if peer.life!=accent.life or peer.since!=accent.joined or peer.fallen_on!=accent.serial: return false
	# Space admits the standing body's yaw on the map independently of pitch.
	var base := Layout.ground(actor.position)
	var feet := Layout.ground(peer.position)
	var offset := feet-base
	var bearing := Layout.ground(actor.transform.basis.x)
	if offset.length_squared()<=0.000001 or bearing.length_squared()<=0.000001: return false
	var line := offset.normalized()
	var muzzle := Layout.ground(source)
	var art := actor.transform*actor.marker.transform
	return (bearing.normalized().dot(line)>=0.94 and art.basis.x.dot(art.origin.direction_to(actor.last_target))>=0.96
			and line.dot(muzzle.direction_to(feet))>=0.0
			and stage.crowd.plan.accent_clear(actor.position+Vector3.UP*1.48,source)
			and stage.crowd.plan.open_view(actor.position,peer.position))

func _flash(a: Vector2, b: Vector2, power: float, local: bool, glow: float=0.0) -> void:
	# Only the source has a longer envelope. Neither the original streak
	# nor the endpoint ever lights up again for an additional accent.
	var delta := (b-a).normalized()
	var color := Color(1.0,0.85,0.51,power*0.93)
	if _world.grow(-16).has_point(a):
		if power>0.0 and _world.has_point(b) and (local or a.distance_squared_to(b)<680000):
			draw_line(a,b,Color(color,0.46*power),1.8,true)
		var light := maxf(power,glow)
		var ember := Color(1.0,0.85-0.09*glow,0.51-0.13*glow,light*0.93)
		draw_circle(a,15.2*light,Color(1.0,0.55,0.172,light*0.4),true,-1,true)
		draw_circle(a,6.6*light,ember,true,-1,true)
		if delta.length_squared()>0.0 and _world.grow(-39).has_point(a):
			var flick := delta.orthogonal()*(5.5+2.0*glow)*light
			draw_colored_polygon(PackedVector2Array([a-flick,a+delta*light*(34.0+2.0*glow),a+flick]),ember)
	if power>0.0 and _world.grow(-19).has_point(b):
		for j in 6:
			var d := delta.rotated(j*1.04+power*0.2)
			draw_line(b+d*4.2,b+d*(9.6+7.5*power),color,2.1,true)
