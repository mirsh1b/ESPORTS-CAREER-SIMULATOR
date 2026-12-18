extends Control
const CAPTION := preload("res://scripts/ui_text_readability.gd").CAPTION
## Read-only overlay. Both order and rows come from the same presented prefix
## as the feed, never the committed tail, career stats or a second counter.
const Flow = preload("res://scripts/dm_view/timeline.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const REG = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const PAPER := Color("#0c1a21fa")
const INK := Color("#091c1c")
const TEXT := Color("#f0f7fa")
const MUTED := Color("#abc1c6")
const TEAL := Color("#53f3c9")
const SKY := Color("#9fcff5")
const GOLD := Color("#ffda8b")
const WARM := Color("#ffac91")
const PODIUM := [GOLD, Color("#c2d9ec"), Color("#e8aa87")]
const TITLES := ["#", "Игрок", "FACEIT", "K", "D", "+/−", "K/D", "HS", "HS %"]
# Only the one-minute studio supplies these labels. A career retains FACEIT/Elo.
var practice_ratings := {}
var _flow: Flow
var _revision := -1
var _serial := -1
var _server := ""
var _seconds := -1
var _lag := 0
var _goal := -1
var _paused := false
var _held := false
var _start := 0
var _capacity := 0
var _boxes := {}

# Each draw reuses the same slots. Refit only when a label's actual inputs
# change; names, scores, font sizes and resize limits are checked individually.
# Storage is bounded by the largest visible layout, not the length of a match.
class LabelFit:
	var face: Font
	var px: int
	var limit: float
	var raw: String
	var display: String
	var centred: bool
	var midpoint: float
	var baseline: float

var _runs: Array[LabelFit] = []
var _run_index := 0

static func measured(runs: Array[LabelFit], index: int, face: Font, value: String, limit: float, px: int, centred: bool) -> LabelFit:
	if index == runs.size():
		runs.append(LabelFit.new())
	var run := runs[index]
	if run.face == face and run.px == px and run.raw == value and run.limit == limit and run.centred == centred:
		return run
	if run.face != face or run.px != px:
		run.baseline = (face.get_ascent(px) - face.get_descent(px)) * 0.5
	run.face = face
	run.px = px
	run.raw = value
	run.limit = limit
	run.centred = centred
	run.display = fitted(face, value, limit, px) if limit >= 0.0 else value
	run.midpoint = face.get_string_size(run.display, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5 if centred else 0.0
	return run

func _init() -> void:
	name = "DMTabScoreboard"
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	hide()

static func ratio(kills: int, deaths: int) -> String:
	return "%.2f"%(float(kills)/deaths) if kills>=0 and deaths>0 else "—"

static func hs_percent(kills: int, heads: int) -> String:
	return "%d%%"%roundi(100.0*heads/kills) if kills>0 and heads>=0 and heads<=kills else "—"

# Use only paid/presented session clocks, never a renderer-owned timer.
# The sub-minute remainder is a fallback, not an addition to elapsed_ticks.
static func session_seconds(active: Dictionary) -> int:
	if active.has("elapsed_ticks"):
		return floori(maxi(0,int(active.elapsed_ticks))/float(Trail.HZ))
	if active.has("elapsed_seconds"):
		return floori(maxf(0.0,float(active.elapsed_seconds)))
	return maxi(0,int(active.get("minutes",0)))*60+floori(maxi(0,int(active.get("live_ticks",0)))/float(Trail.HZ))

static func session_time(summary: Dictionary,goal: int=0,final_time: bool=false) -> String:
	if not summary.has("elapsed_ticks") and not summary.has("elapsed_seconds") and not summary.has("live_ticks"):
		# Older minute-only entries do not contain a per-second clock.
		var minutes := str(int(summary.get("minutes",0)))
		return minutes+(" / %d"%goal if goal>0 else "")+" мин"
	var stamp := clock(session_seconds(summary),goal)
	if final_time:
		# A very short visit may legitimately end below one second.
		var ticks := int(summary.get("elapsed_ticks",roundi(float(summary.get("elapsed_seconds",0))*Trail.HZ)))
		if ticks>0 and ticks%Trail.HZ!=0: stamp+=","+str(ticks%Trail.HZ)
	return stamp

static func clock(seconds: int, goal: int) -> String:
	var elapsed := "%02d:%02d"%[floori(seconds/60.0),seconds%60]
	return elapsed+" / %02d:00"%goal if goal>0 else elapsed

func present(flow: Flow, server: String, seconds: int, goal: int, paused: bool, held: bool, lag: int) -> void:
	if visible and _flow==flow and _revision==flow.revision and _serial==flow.serial and _seconds==seconds and _lag==lag and _paused==paused and _held==held and _goal==goal and _server==server:
		return
	if not visible or _flow!=flow:
		_start = 0
		_capacity = 0
	_flow = flow
	_revision = flow.revision
	_serial = flow.serial
	_server = server
	_seconds = seconds
	_lag = lag
	_goal = goal
	_paused = paused
	_held = held
	show()
	queue_redraw()

func dismiss() -> void:
	_flow = null
	hide()

# Only needed if the user has scrolled most of the arena offscreen.
func scroll_lines(direction: int) -> bool:
	if not visible or not _flow or _capacity<=0 or _capacity>=_flow.order.size(): return false
	_start = clampi(_start+direction*3,0,_flow.order.size()-_capacity)
	queue_redraw()
	return true

# Fixed 8-bit HUD palettes, radii 1..12. Keep the same RGBA and
# radius tuple without allocating the HTML string and a format array.
static func rounded_box(cache: Dictionary, tone: Color, radius: int) -> StyleBoxFlat:
	var key := (tone.to_rgba32() << 8) | radius
	var tile := cache.get(key) as StyleBoxFlat
	if tile==null:
		tile = StyleBoxFlat.new()
		tile.bg_color = tone
		tile.set_corner_radius_all(radius)
		cache[key] = tile
	return tile

func _box(r: Rect2, tone: Color, radius: int=6) -> void:
	draw_style_box(rounded_box(_boxes,tone,radius),r)

# Shared with the HUD. A long player name must never displace a badge
# or score. Bound glyph measurements logarithmically, even for old names.
static func fitted(face: Font,value: String,w: float,px: int) -> String:
	if w<=0.0: return ""
	if face.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=w: return value
	var low := 0
	var high := value.length()
	while low+1<high:
		var mid := floori((low+high)*0.5)
		if face.get_string_size(value.left(mid)+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=w:
			low = mid
		else:
			high = mid
	if low==0 and face.get_string_size("…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w: return ""
	return value.left(low)+"…"

func _text(x: float, y: float, w: float, value: String, px: int, tint: Color, align := HORIZONTAL_ALIGNMENT_CENTER, strong := true) -> void:
	if w<5: return
	if size.x>=1160 and w>=60 and px>=15: px=maxi(px,CAPTION)
	var face: Font = BOLD if strong else REG
	var run := measured(_runs, _run_index, face, value, w, px, false)
	_run_index += 1
	draw_string(face,Vector2(x,y + run.baseline).round(),run.display,align,floorf(w),px,tint)

func _draw() -> void:
	_run_index = 0
	if not _flow or size.x<320.0 or size.y<155.0: return
	var count := _flow.order.size()
	var compact := size.y<600.0 or size.x<1000.0
	var inset := 9.0 if compact else 20.0
	var head := 48.0 if compact else 76.0
	var foot := 31.0 if compact else 45.0
	var cols := 29.0 if compact else 36.0
	var room := size.y-inset*2-head-foot-cols
	# A short, wide viewport gets two contiguous rank ranges instead of
	# tiny type. A regular 16:9 desktop fits all twenty in a single list.
	var split := size.x>=1170 and count>=8 and room<count*29.0
	var lanes := 2 if split else 1
	var lines := maxi(1,ceili(float(count)/lanes))
	var page_lines := mini(lines,maxi(1,floori(room/25.0)))
	var height := minf(48.0,floorf(room/page_lines))
	var width := minf(size.x-inset*2.0,1730.0 if split else 1392.0)
	var total := head+cols+height*page_lines+foot
	var origin := ((size-Vector2(width,total))*0.5).floor()
	var x := origin.x
	var y := origin.y
	_capacity = page_lines*lanes
	_start = clampi(_start,0,maxi(0,count-_capacity))
	draw_rect(Rect2(Vector2.ZERO,size),Color("#031115ad"))
	_box(Rect2(origin+Vector2(0,5),Vector2(width,total)),Color("#030b1099"),12)
	_box(Rect2(origin,Vector2(width,total)),PAPER,12)
	draw_rect(Rect2(x+12,y,width-24,3),TEAL)
	_banner(x,y,width,head)
	if count==0:
		_text(x,y+head+(cols+height)/2,width,"Ждём состав сервера",18,MUTED)
	else:
		var gap := 10.0 if split else 0.0
		var lane_width := floorf((width-16.0-gap)/lanes)
		for lane in lanes:
			_lane(x+8+lane*(lane_width+gap),y+head,lane_width,cols,height,_start+lane*page_lines,page_lines)
	var base := y+total-foot*0.5
	var guide := "Отпустите TAB, чтобы вернуться" if _held else "Нажмите на табло, чтобы закрыть"
	if count>_capacity:
		guide = "%d–%d из %d  ·  прокрутка колёсиком"%[_start+1,_start+_capacity,count]
	_text(x+19,base,minf(422.0,width-38),guide,15 if compact else 17,TEAL,HORIZONTAL_ALIGNMENT_LEFT)
	if width>=858:
		var note := "K/D без смертей и HS% без фрагов — прочерк"
		if width>1280: note += "   ·   Больше фрагов, при равенстве — меньше смертей"
		_text(x+410,base,width-429,note,15,MUTED,HORIZONTAL_ALIGNMENT_RIGHT,false)

func _banner(x: float,y: float,w: float,h: float) -> void:
	var cy := y+h*0.5+1
	var small := h<60.0 or w<900.0
	var live := "ПАУЗА" if _paused else "В ИГРЕ"
	if w<655:
		_compact_banner(x,cy,w,live)
		return
	_box(Rect2(x+17,cy-14,84,28),Color("#453b26") if _paused else Color("#104238"))
	_text(x+18,cy,82,live,15,GOLD if _paused else TEAL)
	var place := _flow.order.find("you")
	var rank := "ВЫ   #"+str(place+1) if place>=0 else "СОСТАВ"
	var session := clock(_seconds,_goal)
	var label := "FFA   /   "+_server if small or w<1080 else "DEATHMATCH    /    "+_server
	_text(x+118,cy,w-(705 if _lag>0 and w>=960 else 516),label,19 if small else 24,TEXT,HORIZONTAL_ALIGNMENT_LEFT)
	if _lag>0 and w>=960:
		_text(x+w-575,cy,184,"Догоняем: +%d с"%_lag,16,GOLD)
	_text(x+w-390,cy,148,session,17,MUTED)
	draw_rect(Rect2(x+w-237,cy-13,1,26),Color("#385054"))
	_text(x+w-234,cy,123,"Игроков: %d"%_flow.order.size(),17,TEXT)
	_box(Rect2(x+w-108,cy-16,92,32),Color("#154239"))
	_text(x+w-108,cy,92,rank,17,TEAL)

func _compact_banner(x: float,cy: float,width: float,live: String) -> void:
	# The arena HUD is hidden while TAB is open. Keep the actual elapsed
	# time readable even when the map name and secondary fields must yield.
	var clock_px := 15
	var status_width := 68.0
	var map_x := x+13.0+status_width+10.0
	var limit := width-158.0
	var session := clock(_seconds,_goal)
	var clock_width: float = ceilf(BOLD.get_string_size(session,HORIZONTAL_ALIGNMENT_LEFT,-1,clock_px).x)+5.0
	if _goal>0 and clock_width>limit:
		session = clock(_seconds,0)
		clock_width = ceilf(BOLD.get_string_size(session,HORIZONTAL_ALIGNMENT_LEFT,-1,clock_px).x)+5.0
	clock_width = maxf(62.0,clock_width)
	var clock_x := x+width-clock_width-13.0
	var map_width := maxf(0.0,clock_x-map_x-9.0)
	var title := _server
	if map_width>=130.0: title += "  ·  "+str(_flow.order.size())
	if map_width>=215.0: title = "FFA  /  "+title
	_box(Rect2(x+13,cy-14,status_width,28),Color("#453b26") if _paused else Color("#104238"))
	_text(x+13,cy,status_width,live,15,GOLD if _paused else TEAL)
	_text(map_x,cy,map_width,title,16,TEXT,HORIZONTAL_ALIGNMENT_LEFT)
	_text(clock_x,cy,clock_width,session,clock_px,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)

func _lane(x: float,y: float,width: float,heading: float,height: float,first: int,count: int) -> void:
	var widths := PackedFloat32Array([62,0,161,96,96,94,115,91,191])
	if width<1140: widths = PackedFloat32Array([47,0,124,66,66,74,89,61,97])
	if width<848: widths = PackedFloat32Array([38,0,99,53,53,0,75,0,72])
	if width<532: widths = PackedFloat32Array([32,0,62,40,40,0,61,0,58])
	if width<405: widths = PackedFloat32Array([25,0,38,33,33,0,46,0,51])
	var name_width := width
	for column in widths: name_width -= column
	widths[1] = maxf(0,name_width)
	var offsets := PackedFloat32Array()
	var edge := x
	draw_rect(Rect2(x,y,width,heading-2),Color("#182d34"))
	for i in widths.size():
		offsets.append(edge)
		var room := widths[i]
		var caption: String = TITLES[i]
		if i==2 and room<80: caption = "LVL"
		if i==2 and room>=120: caption = "FACEIT  ·  ELO"
		if i==2 and not practice_ratings.is_empty(): caption = "OVR"
		if i in [3,4] and width>=1140: caption = "Фраги" if i==3 else "Смерти"
		if i==1:
			_text(edge+7,y+heading*0.5,room-7,caption,16,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
		elif room>0:
			_text(edge,y+heading*0.5,room,caption,15,TEAL if i==3 else MUTED)
		edge += room
	var px := clampi(floori(height*0.6),16,21)
	if width<848: px = mini(18,px)
	if width<532: px = 14
	for line in count:
		var index := first+line
		if index>=_flow.order.size(): break
		var uid: String = _flow.order[index]
		if not _flow.people.has(uid): continue
		var row: Dictionary = _flow.people[uid]
		var own := uid=="you"
		var cy := y+heading+(line+0.5)*height
		var fill := Color("#14453e") if own else (Color("#10232b") if line%2==0 else Color("#0d1d25"))
		draw_rect(Rect2(x,cy-height/2,width,height-1),fill)
		if own: draw_rect(Rect2(x,cy-height/2,4,height-1),TEAL)
		var medal: Color = PODIUM[index] if index<3 else MUTED
		_text(x,cy,widths[0],str(index+1),px,TEAL if own else medal)
		_name_cell(offsets[1]+7,cy,widths[1]-11,height,row,own,px)
		if practice_ratings.is_empty():
			_badge(offsets[2],cy,widths[2],height,int(row.get("elo",-1)),px)
		else:
			var rating := str(practice_ratings.get(uid,"—"))
			if widths[2]<99: rating = rating.get_slice(" ",0)
			_text(offsets[2],cy,widths[2],rating,mini(16,px),TEAL if own else TEXT)
		var k := int(row.get("k",-1))
		var d := int(row.get("d",-1))
		var hs := int(row.get("hs",-1))
		_text(offsets[3],cy,widths[3],str(k) if k>=0 else "—",px,TEAL if own else TEXT)
		_text(offsets[4],cy,widths[4],str(d) if d>=0 else "—",px,MUTED)
		if widths[5]>0:
			var diff := "%+d"%(k-d) if k>=0 and d>=0 else "—"
			_text(offsets[5],cy,widths[5],diff,px,TEAL if k>d else (WARM if k<d else MUTED))
		_text(offsets[6],cy,widths[6],ratio(k,d),px,TEAL if d>0 and k>d else TEXT)
		if widths[7]>0: _text(offsets[7],cy,widths[7],str(hs) if hs>=0 and k>=hs else "—",px,MUTED)
		var rate := hs_percent(k,hs)
		if widths[8]>140:
			var track := Rect2(offsets[8]+82,cy-3,widths[8]-102,6)
			_box(track,Color("#263b43"),3)
			if rate!="—" and hs>0:
				track.size.x *= float(hs)/k
				_box(track,TEAL if own else SKY,2)
		_text(offsets[8],cy,minf(80,widths[8]),rate,px,TEAL if own else TEXT)

func _name_cell(x: float,y: float,width: float,height: float,row: Dictionary,own: bool,px: int) -> void:
	var pro := row.get("pro",false) is bool and bool(row.get("pro",false))
	var legend := practice_ratings.is_empty() and bool(row.get("dm_legend",false))
	var chip_h := minf(height-5,24.0)
	var chip_px := 14 if width>153 else 12
	var nick := str(row.get("name","")).replace("\n"," ").replace("\r"," ").strip_edges()
	if own and width>=114:
		_box(Rect2(x,y-chip_h/2,40,chip_h),TEAL,4)
		_text(x,y,40,"ВЫ",chip_px,INK)
		x += 47
		width -= 47
	if pro and width>=82:
		_box(Rect2(x,y-chip_h/2,43,chip_h),GOLD,4)
		_text(x,y,43,"PRO",chip_px,INK)
		x += 50
		width -= 50
	if legend:
		var full := width>=168
		var chip_width := 90.0 if full else 31.0
		if width>=chip_width+56.0:
			_box(Rect2(x,y-chip_h/2,chip_width,chip_h),GOLD,4)
			_text(x,y,chip_width,"DM LEGEND" if full else "DM",12,INK)
			x += chip_width+6
			width -= chip_width+6
		else:
			# Preserve the nickname on tiny windows.
			_box(Rect2(x,y-chip_h/2,3,chip_h),GOLD,1)
			x += 6
			width -= 6
	_text(x,y,width,nick if not nick.is_empty() else "—",px,TEAL if own else (GOLD if pro or legend else TEXT),HORIZONTAL_ALIGNMENT_LEFT)

func _badge(x: float,y: float,w: float,h: float,elo: int,px: int) -> void:
	if elo<0:
		_text(x,y,w,"—",px,MUTED)
		return
	var dim := minf(35.0,h-2)
	var cx := x+(w*0.5 if w<80 else maxf(18.0,(w-54.0)*0.5))
	var centre := Vector2(cx,y).round()
	draw_texture_rect(Badge.texture(elo),Rect2(centre-Vector2.ONE*dim*0.5,Vector2.ONE*dim),false)
	var level := Badge.level(elo)
	if level<=10:
		draw_circle(centre,dim*0.285,Color("#1f1f22"),true,-1,true)
		_text(cx-dim/2,y,dim,str(level),roundi(dim*(0.39 if level==10 else 0.47)),TEXT)
	if w>=80:
		var start := cx+dim*0.5+6
		_text(start,y,x+w-start-3,str(elo),mini(19,px),TEXT,HORIZONTAL_ALIGNMENT_LEFT)
