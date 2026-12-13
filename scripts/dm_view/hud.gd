extends Control
const Flow = preload("res://scripts/dm_view/timeline.gd")
const Stage = preload("res://scripts/dm_view/stage.gd")
const Runner = preload("res://scripts/dm_view/runner.gd")
const Layout = preload("res://scripts/dm_view/layout.gd")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const REG = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const INK := Color("#071515")
const PALE := Color("#afcbc6")
const MILK := Color("#eff8f6")
const TEAL := Color("#4df5ce")
const RED := Color("#ffa076")
const LEMON := Color("#ffdf88")
const GLASS := Color("#071817e6")
const TOP := 75.0
const FOOT := 61.0

const Badge = preload("res://scripts/faceit_level_badge.gd")
const GOLD := Color("#ffda8b")
const MINT := Color("#85e2bb")

var stage: Stage
var flow: Flow
var server := ""
var minutes := 0
var goal := 0
var paused := false
var speed := 1.0
var notice := ""
var notice_clock := 0.0
var ear_clock := 0.0
var ear_at := Vector2.ZERO
var _blockers := []
var _tiles := {}
var _world := Rect2()

# Only visible actors in the current roster can enter the draw list. Retain
# the typography across frames, not a reference to a player or their profile.
class Plate:
	var uid := ""
	var joined := -1
	var kills := -1
	var deaths := -1
	var score := ""
	var score_px := 0
	var score_width := 0.0
	var inline_score := false
	var crowded := false
	var raw := ""
	var nick := ""
	var title_width := 0.0
	var px := 0
	var elo := -1
	var badge: Texture2D
	var level := -1
	var pro := false
	var own := false
	var close := false
	var down := false
	var receipt := ""
	var depth_sq := 0.0
	var content_width := 0.0
	var receipt_width := 0.0
	var offset := Vector2.ZERO
	var anchor := Vector2.ZERO
	var box := Rect2()

var _plates := {}
var _roster_revision := -1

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

func update_notices() -> void:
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
	if limit > 0 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > limit:
		while value.length()>1 and font.get_string_size(value+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > limit:
			value = value.left(-1)
		value += "…"
	if centre: x -= font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*0.5
	draw_string(font,Vector2(x,y).round(),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _box(r: Rect2, tone: Color, radius := 6) -> void:
	var key := "%s/%d"%[tone.to_html(),radius]
	if not _tiles.has(key):
		var tile := StyleBoxFlat.new()
		tile.bg_color = tone
		tile.set_corner_radius_all(radius)
		_tiles[key] = tile
	draw_style_box(_tiles[key],r)

func _screen(point: Vector3) -> Vector2:
	return _world.position + stage.camera.unproject_position(point)*(_world.size/Vector2(stage.size))

func _draw() -> void:
	if not stage or not flow or size.x < 4.0: return
	_world = Rect2(0,TOP,size.x,size.y-TOP-FOOT)
	_blockers.clear()
	if not flow.people.has("you") or not stage.crowd.players.has("you") or not stage.crowd.players["you"].visible:
		draw_rect(Rect2(Vector2.ZERO,size),INK)
		_tag(size.x/2,size.y/2,"Ожидание данных сервера",23,PALE,true)
		return
	if stage.spawn_cut > 0:
		draw_rect(_world,Color(0.73,0.87,0.79,stage.spawn_cut*2.35))
	_header(flow.people["you"])
	_footer()
	_activity()
	_leaders()
	_messages()
	_radar()
	_tags_and_contact()

func _header(own: Dictionary) -> void:
	var w := size.x
	var short := w < 1160
	var tiny := w < 785
	draw_rect(Rect2(0,0,w,TOP),INK)
	draw_rect(Rect2(0,TOP-2,w,2),Color("#39d6ac"))
	var margin := 20.0 if not short else 10.0
	var left := minf(297.0,w*0.207)
	_tag(margin,28,"DEATHMATCH  /  FFA" if not tiny else "FFA",16,TEAL)
	_tag(margin,57,own.name,25 if not short else 19,MILK,false,true,left-margin-6)
	var names := ["МЕСТО","ФРАГИ","СМЕРТИ","K/D","В ГОЛОВУ"]
	var rank := flow.order.find("you")+1
	var hs := str(own.hs)
	if int(own.k)>0 and w>=1390: hs += " · %d%%"%roundi(100.0*float(own.hs)/float(own.k))
	var values := ["%d / %d"%[rank,flow.order.size()],str(own.k),str(own.d),"%.2f"%(float(own.k)/maxi(1,int(own.d))),hs]
	if tiny:
		names = ["K","D","HS"]
		values = [str(own.k),str(own.d),str(own.hs)]
	var cw := minf(166,(w-left-(122.0 if short else 278.0))/names.size())
	for i in names.size():
		var x := left+i*cw
		var tone := Color("#0e302b") if i==1 and not tiny else Color("#0e2423")
		_box(Rect2(x,7,cw-5,58),tone,6)
		_tag(x+cw*0.5-2,27,names[i],15,PALE,true)
		_tag(x+cw*0.5-2,56,values[i],25 if cw>97 and values[i].length()<=7 else 20,MILK,true,true,cw-10)
	var time_value := "%d мин"%minutes if goal == 0 else "%d / %d мин"%[minutes,goal]
	var label := "Пауза" if paused else ("×"+str(roundi(speed)) if is_equal_approx(speed,float(roundi(speed))) else "×"+String.num(speed,2))
	if short:
		_tag(w-66,28,label,16,LEMON if paused else TEAL,true)
		_tag(w-66,56,time_value,14,MILK,true)
	else:
		var x := left+cw*names.size()+30
		_tag(x,27,"ТРЕНИРОВКА",15,PALE)
		_tag(x,55,time_value,21,MILK)
		if w-x > 452:
			_tag(x+196,27,"ИГРОВОЙ НАБОР",15,PALE)
			_tag(x+196,55,own.weapon,21,MILK)
		_box(Rect2(w-112,17,94,40),Color("#173933"))
		_tag(w-65,44,label,19,LEMON if paused else TEAL,true)

func _footer() -> void:
	var w := size.x
	var y := size.y-FOOT
	draw_rect(Rect2(0,y,w,FOOT),INK)
	var left := minf(w*0.274,335)
	_tag(16,y+25,"СЕРВЕР  /  "+server.to_upper(),17,MILK,false,true,left-19)
	var scene := Layout.label(Layout.ground(stage.crowd.players["you"].position))
	_tag(16,y+47,"Шёлковый квартал · "+scene,16,TEAL,false,false,left-19)
	var own := flow.personal
	var activity := "Ожидание первой встречи" if flow.people.size()>1 else "Ждём других игроков"
	var tint := PALE
	if not own.is_empty():
		var win: bool = own.a == "you"
		activity = "#%d   "%own.id + ("Ваш фраг   ›   "+own.victim if win else "Вас убил   ›   "+own.by)
		activity += "    /    "+str(own.weapon)+("    HS" if own.head else "")
		tint = TEAL if win else RED
	var right := minf(w*0.30,482)
	_tag(left,y+24,"ВАША ВСТРЕЧА" if w>870 else "ВСТРЕЧА",15,PALE)
	_tag(left,y+48,activity,18 if w>870 else 15,tint,false,true,w-right-left-10)
	var status := "СОБЫТИЯ   /   "+str(flow.serial)
	if flow.stamp > 0 and right>310:
		status += "     ·     ДО  %02d:%02d"%[floori(float(flow.stamp%1440)/60.0),flow.stamp%60]
	_tag(w-right,y+24,status,15,PALE,false,true,right-12)
	var detail := ("Свёрнуто: %d"%flow.folded) if flow.folded>0 else "По событиям сервера"
	if flow.gap: detail = ("Свёрнуто: %d · сверка"%flow.folded) if flow.folded>0 else "Сверено по таблице"
	# The server does not report damage. Say what the little scale means
	# even for a folded receipt or a resynchronised roster.
	var hp_note := "HP · анимация"
	var hp_w := ceilf(BOLD.get_string_size(hp_note,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)
	if right > hp_w + 80.0:
		_tag(w-right,y+48,detail,17,LEMON if flow.gap else MILK,false,false,right-hp_w-30)
	_tag(w-hp_w-16,y+48,hp_note,15,MINT)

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
			draw_rect(Rect2(area.position+Vector2(12,42),Vector2(262*clampf(player.down_time/player.down_span,0,1),3)),tint)
		_blockers.append(area)
	if notice_clock > 0.0 and w>=960:
		var area := Rect2(w*0.5-172,_world.position.y+13,344,35)
		_box(area,GLASS)
		_tag(w*0.5,area.position.y+24,notice,16,MILK,true,false,324)
		_blockers.append(area)

func _leaders() -> void:
	if size.x < 765 or _world.size.y<402: return
	var n := mini(3,flow.order.size())
	var y := TOP+16
	var w := minf(268,size.x*0.212)
	var card := Rect2(16,y,w,40+n*34)
	_box(card,GLASS,7)
	_blockers.append(card)
	_tag(31,y+23,"ЛИДЕРЫ",15,PALE)
	_tag(w-21,y+23,"K / D",15,PALE,true)
	for j in n:
		var key: String = flow.order[j]
		var row: Dictionary = flow.people[key]
		var tone := TEAL if key == "you" else MILK
		var top := y+32+34*j
		if key == "you": _box(Rect2(20,top,w-8,32),Color("#17403a"),4)
		_tag(32,top+22,str(j+1),17,PALE)
		_tag(55,top+22,row.name,17,tone,false,true,w-132)
		_tag(w-27,top+22,"%d / %d"%[row.k,row.d],16,tone,true)

func _messages() -> void:
	var w := minf(448,size.x*0.349)
	if size.x < 760: w = minf(340.0,size.x-28)
	var n := mini(5 if _world.size.y>560 else 3,flow.feed.size())
	var x := size.x-w-16
	var y := TOP+16
	var card := Rect2(x,y,w,39+n*33)
	_box(card,GLASS,7)
	_blockers.append(card)
	_tag(x+14,y+24,"ЛЕНТА   /   FFA",15,PALE)
	_tag(x+w-56,y+24,"#%d"%flow.serial if flow.serial>0 else "—",16,TEAL,true)
	for i in n:
		var event: Dictionary = flow.feed[i]
		var own: bool = "you" in [event.a,event.b]
		var line := y+34+i*33
		var col := TEAL if event.a=="you" else RED
		if own:
			_box(Rect2(x+4,line,w-8,31),Color("#164139") if event.a=="you" else Color("#432c23"),4)
		var pw := (w-115.0)*0.50
		_tag(x+11,line+21,str(event.id),14,PALE,false,false,48)
		_tag(x+62,line+21,event.by,16,TEAL if event.a=="you" else MILK,false,true,pw-11)
		_tag(x+pw+57,line+21,"›",21,col if own else PALE,true)
		_tag(x+pw+70,line+21,event.victim,16,RED if event.b=="you" else MILK,false,true,pw-7)
		if event.head:
			_box(Rect2(x+w-37,line+5,31,21),Color("#514123"),4)
			_tag(x+w-22,line+21,"HS",14,LEMON,true)

func _radar() -> void:
	if size.x < 936 or _world.size.y < 478: return
	var r := Rect2(16,_world.end.y-153,184,137)
	_box(r,GLASS)
	_blockers.append(r)
	var c := r.get_center()
	var field := Rect2(c-Vector2(85,62),Vector2(170,124))
	var origin := Layout.ground(stage.crowd.players["you"].position)
	var rate := 3.124
	for floor_area: Rect2 in stage.crowd.plan.floors:
		var tile := Rect2(c+(floor_area.position-origin)*rate,floor_area.size*rate)
		if tile.intersects(field): draw_rect(tile.intersection(field),Color("#24534e"))
	for p: Vector2 in Layout.PACKS:
		var marker := c+(p-origin)*rate
		if field.has_point(marker): draw_rect(Rect2(marker-Vector2.ONE*2.5,Vector2.ONE*5),Color("#687e77"))
	if ear_clock>0 and origin.distance_squared_to(ear_at)>0.12:
		var angle := (ear_at-origin).angle()
		var tint := Color(LEMON,0.85*smoothstep(0.0,0.28,ear_clock))
		draw_arc(c,37,angle-0.35,angle+0.35,12,tint,3.0,true)
		draw_arc(c,43,angle-0.27,angle+0.27,11,tint,1.9,true)
	for runner: Runner in stage.crowd.players.values():
		if not runner.visible: continue
		var xz := Layout.ground(runner.position)
		var dot := c+(xz-origin)*rate
		if not field.has_point(dot): continue
		var own := runner.uid == "you"
		if not own:
			var bearing := Layout.ground(stage.crowd.players["you"].transform.basis.x)
			if not stage.crowd.plan.clear(origin,xz) or bearing.dot(origin.direction_to(xz))<0.415: continue
			if origin.distance_squared_to(xz)>15.6*15.6: continue
		var tone := TEAL if own else (LEMON if runner.fired>0.0 else MILK)
		if own:
			var direction := Vector2(-stage.camera.transform.basis.z.x,-stage.camera.transform.basis.z.z).normalized()
			draw_colored_polygon(PackedVector2Array([dot,dot+direction.rotated(-0.49)*26,dot+direction.rotated(0.49)*26]),Color("#42e8cc43"))
		if runner.action_age < 0.256 and not runner.falling:
			var target := Layout.ground(runner.last_target)
			var end := c+(target-origin)*rate
			if field.has_point(end) and stage.crowd.plan.clear(origin,target):
				draw_line(dot,end,Color(LEMON,0.82),1.6,true)
		if runner.falling:
			draw_line(dot+Vector2(-3,3),dot+Vector2(3,-3),RED,1.6,true)
			draw_line(dot-Vector2.ONE*3,dot+Vector2.ONE*3,RED,1.6,true)
		else:
			draw_circle(dot,5.3 if own else 3.3,tone,true,-1,true)

func _on_screen(r: Rect2) -> bool:
	if not _world.encloses(r): return false
	for block: Rect2 in _blockers:
		if block.grow(2).intersects(r): return false
	return true

func _measure_plate(plate: Plate, actor: Runner, small: bool) -> void:
	var row: Dictionary = flow.people[actor.uid]
	# Read both counters from the currently displayed prefix, even when
	# the nickname is cached. Never carry a previous visit across a rejoin.
	var kills := -1
	var deaths := -1
	if row.get("joined") is int and row.joined == actor.since:
		if row.get("k") is int and row.get("d") is int:
			kills = row.k
			deaths = row.d
	var score_px := 19 if small else 16
	if plate.kills != kills or plate.deaths != deaths or plate.score_px != score_px:
		plate.kills = kills
		plate.deaths = deaths
		plate.score_px = score_px
		plate.score = "%d / %d"%[kills,deaths] if kills >= 0 and deaths >= 0 else ""
		plate.score_width = ceilf(BOLD.get_string_size(plate.score,HORIZONTAL_ALIGNMENT_LEFT,-1,score_px).x) if not plate.score.is_empty() else 0.0
	var rating: Variant = row.get("elo",-1)
	var elo := int(rating) if rating is int or rating is float else -1
	if elo != plate.elo:
		plate.elo = elo
		plate.badge = Badge.texture(elo) if elo >= 0 else null
		plate.level = Badge.level(elo) if elo >= 0 else -1
	var contract: Variant = row.get("pro",false)
	plate.pro = contract is bool and contract
	plate.down = actor.falling
	plate.receipt = ""
	if actor.action_age < 0.286 and not flow.feed.is_empty() and actor.action_serial >= int(flow.feed.back().id):
		plate.receipt = "#%d"%actor.action_serial
	# Hysteresis keeps a moving name from constantly changing width at 10 m.
	plate.close = plate.own or plate.depth_sq < (121.0 if plate.close else 100.0)
	var px := (20 if plate.own else (18 if plate.close else 16)) + (3 if small else 0)
	if plate.px == px and plate.raw == actor.nick: return
	plate.px = px
	plate.raw = actor.nick
	var title := actor.nick.replace("\n"," ").replace("\r"," ").strip_edges()
	if title.is_empty(): title = "—"
	var limit := float(px)*(8.3 if plate.close else 6.7)
	var font: Font = BOLD
	var width := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if width > limit:
		# Search by measured width, never an arbitrary byte count. Leave
		# the level and the PRO chip completely outside the ellipsis.
		var first := 0
		var last := title.length()
		while first+1 < last:
			var mid := floori(0.5*(first+last))
			if font.get_string_size(title.left(mid)+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x <= limit:
				first = mid
			else:
				last = mid
		title = title.left(first)+"…"
		width = font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	plate.nick = title
	plate.title_width = ceilf(width)

func _by_priority(a: Plate, b: Plate) -> bool:
	if a.own != b.own: return a.own
	if a.receipt.is_empty() != b.receipt.is_empty(): return b.receipt.is_empty()
	if a.down != b.down: return not a.down
	if a.depth_sq != b.depth_sq: return a.depth_sq < b.depth_sq
	return a.uid < b.uid

func _by_left(a: Rect2, b: Rect2) -> bool:
	return a.position.x < b.position.x

func _place_plate(plate: Plate, dim: Vector2) -> Rect2:
	# Bounded local packing instead of scanning the whole screen. A label
	# in a distant free corner could point at an entirely different person.
	var inside := _world.grow(-5.0)
	if dim.x > inside.size.x or dim.y > inside.size.y: return Rect2()
	var origin := plate.anchor-Vector2(dim.x*0.5,dim.y+5)
	var limit := inside.end-dim
	var direct := Rect2(origin.round(),dim)
	if inside.encloses(direct) and _on_screen(direct): return direct
	var best := Rect2()
	var nearest := INF
	var reach := minf(166.0,dim.x+32.0)
	for lane in [0,-1,-2,1,-3]:
		var y := roundf(clampf(origin.y+float(lane)*(dim.y+5),inside.position.y,limit.y))
		var dy := y-origin.y
		if dy*dy >= nearest: continue
		# A single left-to-right pass finds the nearest open interval
		# in each band. No actor × grid cells × blockers search.
		var first := ceilf(inside.position.x)
		for i in _blockers.size()+1:
			var last := floorf(limit.x)
			var next := first
			if i < _blockers.size():
				var obstacle: Rect2 = _blockers[i]
				if obstacle.position.y > y+dim.y+4 or obstacle.end.y < y-4: continue
				last = minf(last,floorf(obstacle.position.x-dim.x-4))
				next = maxf(first,ceilf(obstacle.end.x+4))
			if first <= last:
				var pos := Vector2(clampf(roundf(origin.x),first,last),y)
				# Give a small preference to the current side of a stack.
				# Never interpolate across other plates or a hidden frame.
				var d := pos.distance_squared_to(origin)+minf(900.0,0.12*(pos-origin).distance_squared_to(plate.offset))
				if d < nearest and absf(pos.x-origin.x) <= reach:
					best = Rect2(pos,dim)
					nearest = d
				if last >= origin.x: break
			first = next
			if first > limit.x or first > origin.x+reach: break
	return best

func _draw_plate(plate: Plate, small: bool, icon: float, chip: float, hp_px: int) -> void:
	var box := plate.box
	var c := box.get_center()
	var near_color := TEAL if plate.own else (GOLD if plate.pro else MILK)
	var ink := RED if plate.down else near_color
	var tint := RED if plate.down else (TEAL if plate.own else MINT)
	var paper := Color("#0a3733f5") if plate.own else Color("#09171df1")
	if plate.down: paper = Color("#311d1bf1")
	_box(box,paper,6)
	var y := box.position.y+icon*0.5+2.0
	var span: float = plate.content_width
	if plate.inline_score: span += 14.0+plate.score_width
	var x := roundf(c.x-span*0.5)
	if plate.inline_score:
		var score_x: float = x+plate.content_width+14.0
		draw_rect(Rect2(score_x-7,y-8,1,16),Color("#75908e"))
		_tag(score_x,y+plate.score_px*0.36,plate.score,plate.score_px,MILK)
	if plate.pro:
		var h := 22.0 if small else 18.0
		_box(Rect2(x,y-h*0.5,chip,h),Color("#f5c46b"),3)
		_tag(x+chip*0.5,y+h*0.273,"PRO",17 if small else 13,Color("#302314"),true)
		x += chip+6
	_tag(x,y+plate.px*0.356,plate.nick,plate.px,ink)
	if plate.badge:
		var badge := Rect2(x+plate.title_width+6,y-icon*0.5,icon,icon)
		draw_texture_rect(plate.badge,badge,false)
		# The original low-rank SVG has a 5-unit numeral in a 24-unit
		# frame. Keep the actual ring, typeset the same rank for small HUDs.
		if plate.level <= 10:
			var number_px := (12 if plate.level == 10 else 15)+(3 if small else 0)
			draw_circle(badge.get_center(),icon*0.282,Color("#1f1f22"),true,-1,true)
			_tag(badge.get_center().x,y+number_px*0.36,str(plate.level),number_px,MILK,true)
	# Visual state only. The one server event is already reflected in
	# Runner.falling. No hit points, damage rolls or secondary timer.
	var line := roundf(box.end.y-(12.0 if small else 10.0))
	var start := box.position.x+9
	var end := box.end.x-9
	var mark := 11.0 if small else 9.0
	draw_rect(Rect2(start,line-1.5,mark,3),tint)
	draw_rect(Rect2(start+mark*0.5-1.5,line-mark*0.5,3,mark),tint)
	_tag(start+mark+4,line+hp_px*0.36,"0" if plate.down else "100",hp_px,tint)
	start += mark+4+hp_px*2.35
	if not plate.inline_score and not plate.score.is_empty():
		end -= plate.score_width
		_tag(end,line+plate.score_px*0.36,plate.score,plate.score_px,MILK)
		end -= 8.0
	if not plate.receipt.is_empty():
		end -= plate.receipt_width
		_tag(end,line+hp_px*0.36,plate.receipt,hp_px,LEMON)
		end -= 6
	_box(Rect2(roundf(start),line-2,maxf(0,end-start),4),Color("#5b4545") if plate.down else tint,2)

func _tags_and_contact() -> void:
	var visible_plates: Array[Plate] = []
	var lens := stage.camera
	var eye := Layout.ground(lens.position)
	var small := get_window().size.y < 900 or get_screen_transform().get_scale().x < 0.77
	var icon := float(Badge.DM_SIZE) + (10.0 if small else 4.0)
	var chip := 44.0 if small else 35.0
	var hp_px := 18 if small else 14
	if _roster_revision != flow.revision:
		_roster_revision = flow.revision
		for uid in _plates.keys():
			if not flow.people.has(uid): _plates.erase(uid)
	for actor: Runner in stage.crowd.players.values():
		if not actor.visible or lens.is_position_behind(actor.position): continue
		if not stage.crowd.plan.clear(eye,Layout.ground(actor.position)): continue
		var neck := actor.to_global(actor.helmet.position)
		if lens.is_position_behind(neck): continue
		var p := _screen(neck)
		if not _world.grow(4).has_point(p):
			var waist := _screen(actor.to_global(actor.body.position))
			if not _world.has_point(waist): continue
		if actor.fired > 0:
			var source := actor.to_global(actor.tip)
			# A visible actor is not evidence that the observer can see
			# both endpoints. Never reveal a contact around a corner.
			if (not lens.is_position_behind(source) and not lens.is_position_behind(actor.last_target)
					and stage.crowd.plan.clear(eye,Layout.ground(source))
					and stage.crowd.plan.clear(eye,Layout.ground(actor.last_target))):
				_flash(_screen(source),_screen(actor.last_target),actor.fired,actor.uid=="you")
		if not flow.people.has(actor.uid) or (actor.falling and actor.drop >= 0.93): continue
		# At corners a turning head and the root can be on opposite sides
		# of an edge. A falling head can also disappear behind low cover.
		if stage.crowd.plan.fraction(eye,Layout.ground(neck),actor.falling and actor.drop>0.4) < 0.999: continue
		if not _plates.has(actor.uid) or _plates[actor.uid].joined != actor.since:
			var item := Plate.new()
			item.uid = actor.uid
			item.joined = actor.since
			item.own = actor.uid == "you"
			_plates[actor.uid] = item
		var plate: Plate = _plates[actor.uid]
		plate.depth_sq = actor.position.distance_squared_to(lens.position)
		plate.anchor = _screen(neck+Vector3.UP*0.226).clamp(_world.position+Vector2.ONE*3,_world.end-Vector2.ONE*3)
		_measure_plate(plate,actor,small)
		visible_plates.append(plate)
		# Reserve the projected face before positioning *any* plate.
		var radius := clampf(p.y-plate.anchor.y,6,56)
		_blockers.append(Rect2(p-Vector2.ONE*radius,Vector2(radius*2,radius*2.35)))
	if visible_plates.is_empty(): return
	visible_plates.sort_custom(_by_priority)
	_blockers.sort_custom(_by_left)
	for plate in visible_plates:
		plate.content_width = plate.title_width + (icon+6.0 if plate.badge else 0.0) + (chip+6.0 if plate.pro else 0.0)
		var floor_width := (111.0 if small else 91.0)
		if not plate.receipt.is_empty():
			plate.receipt_width = ceilf(BOLD.get_string_size(plate.receipt,HORIZONTAL_ALIGNMENT_LEFT,-1,hp_px).x)
			floor_width += 6+plate.receipt_width
		# Prefer nick, FACEIT, then kills / deaths. In groups or on a wide
		# name use the right of the HP rail instead if it saves real space.
		var title_width: float = plate.content_width+18.0
		var dim := Vector2(maxf(floor_width,title_width),icon+hp_px+6)
		var compact_width := dim.x
		# Do not swap the rows every time a single actor steps across
		# the edge of the frame. The camera player's plate gets priority.
		if visible_plates.size() >= 8: plate.crowded = not plate.own
		elif visible_plates.size() <= 5: plate.crowded = false
		plate.inline_score = not plate.score.is_empty()
		if plate.inline_score:
			dim.x = maxf(floor_width,title_width+14.0+plate.score_width)
			# Shorten only the bar (12 px); neither the HP number nor the
			# event id may be clipped to make room for a session score.
			compact_width = maxf(title_width,floor_width-12.0+8.0+plate.score_width)
			if compact_width+6.0 < dim.x and (plate.crowded or dim.x>218.0):
				plate.inline_score = false
				dim.x = compact_width
		plate.box = _place_plate(plate,dim)
		if not plate.box.has_area() and plate.inline_score and compact_width < dim.x:
			plate.inline_score = false
			dim.x = compact_width
			plate.box = _place_plate(plate,dim)
		if not plate.box.has_area(): continue
		plate.offset = plate.box.position-plate.anchor+Vector2(dim.x*0.5,dim.y+5)
		_blockers.insert(_blockers.bsearch_custom(plate.box,_by_left),plate.box)
		# Draw all guides below all names so crossed paths cannot mask text.
		var tail := plate.anchor.clamp(plate.box.position+Vector2(7,0),plate.box.end-Vector2(7,0))
		var color := RED if plate.down else (TEAL if plate.own else (GOLD if plate.pro else MILK))
		draw_line(tail,plate.anchor,Color("#081614bc"),3.2,true)
		draw_line(tail,plate.anchor,color,1.4,true)
		draw_circle(plate.anchor,2.4,color,true,-1,true)
	for plate in visible_plates:
		if plate.box.has_area(): _draw_plate(plate,small,icon,chip,hp_px)

func _flash(a: Vector2, b: Vector2, power: float, local: bool) -> void:
	# A single short glint for the same contact as the feed/score, never
	# a second decorative hit. Keep streaks out of the header and stats.
	var delta := (b-a).normalized()
	var color := Color(1.0,0.85,0.51,power*0.93)
	if _world.grow(-16).has_point(a):
		if _world.has_point(b) and (local or a.distance_squared_to(b)<680000):
			draw_line(a,b,Color(color,0.46*power),1.8,true)
		draw_circle(a,15.2*power,Color(1.0,0.55,0.172,power*0.4),true,-1,true)
		draw_circle(a,6.6*power,color,true,-1,true)
		if delta.length_squared()>0.0 and _world.grow(-39).has_point(a):
			var flick := delta.orthogonal() * 5.5 * power
			draw_colored_polygon(PackedVector2Array([a-flick,a+delta*power*34,a+flick]),color)
	if _world.grow(-19).has_point(b):
		for j in 6:
			var d := delta.rotated(j*1.04+power*0.2)
			draw_line(b+d*4.2,b+d*(9.6+7.5*power),color,2.1,true)
