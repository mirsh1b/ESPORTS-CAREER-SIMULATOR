extends Control
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT

const Art = preload("res://scripts/visual_assets.gd")
const World = preload("res://scripts/faceit_world.gd")
const Finish = preload("res://scripts/faceit_profile_finish.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")
const INK := Color("#f1f1f1")
const MUTED := Color("#b3b3b3")
const CYAN := Color("#ed9a65")
const GREEN := Color("#78dc9c")
const RED := Color("#f18b91")
var samples: Array = []
var recorded_times: Array = []
var russian := true
var high := 2.0
var hovered := -1
var keyboard_index := -1
var open_match: Callable
signal match_highlighted(index: int)
var external_hover := -1

static func sample_history(profile: Dictionary) -> Array:
	var history: Variant = profile.get("history",[])
	return history.slice(maxi(0,history.size()-20)) if history is Array else []

static func rating_of(entry: Variant) -> float:
	if not entry is Dictionary: return -1.0
	var value: Variant = entry.get("rating")
	return float(value) if (value is int or value is float) and is_finite(float(value)) and float(value)>=0.0 else -1.0

static func maps(profile: Dictionary) -> Array:
	var grouped := {}
	for entry in sample_history(profile):
		if not entry is Dictionary: continue
		var name := str(entry.get("map","")).to_upper()
		if not name in Art.MAPS: continue
		if not grouped.has(name): grouped[name]=[]
		grouped[name].append(entry)
	var result: Array = []
	for name in grouped:
		var stats := World.stats({"history":grouped[name]})
		if int(stats["count"])>0: result.append({"map":name,"stats":stats,"entries":grouped[name]})
	result.sort_custom(func(a: Dictionary,b: Dictionary):
		var ac:=int(a["stats"]["count"])
		var bc:=int(b["stats"]["count"])
		return ac>bc if ac!=bc else str(a["map"])<str(b["map"]))
	return result

func configure(profile: Dictionary,ru: bool,on_match: Callable=Callable(),recorded_entries: Array=[]) -> void:
	samples=sample_history(profile)
	recorded_times=recorded_entries
	open_match=on_match
	hovered=-1
	keyboard_index=-1
	external_hover=-1
	focus_mode=Control.FOCUS_ALL if open_match.is_valid() and not samples.is_empty() else Control.FOCUS_NONE
	russian=ru
	high=2.0
	for entry in samples:
		var rating:=rating_of(entry)
		if rating>=0: high=maxf(high,ceilf(rating*2.0)/2.0)
	custom_minimum_size.y=176
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	mouse_filter=Control.MOUSE_FILTER_PASS
	tooltip_text=" "
	queue_redraw()

func _ready() -> void:
	resized.connect(queue_redraw)
	mouse_exited.connect(func(): _hover(-1))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(func(): _notify_highlight())

func plot() -> Rect2:
	return Rect2(52,16,maxf(1.0,size.x-65),maxf(1.0,size.y-48))

func position_for(i: int,rating: float) -> Vector2:
	var rect:=plot()
	var x:=rect.get_center().x if samples.size()==1 else rect.position.x+rect.size.x*float(i)/maxi(1,samples.size()-1)
	return Vector2(x,rect.end.y-rect.size.y*rating/high)

# Monotone cubic Hermite interpolation: passes through recorded ratings,
# flattens at genuine extrema and cannot create fictitious peaks or dips.
static func _tangent(a: float,b: float) -> float:
	if a*b<=0.0: return 0.0
	return 2.0*a*b/(a+b)

func _curve_segment(i: int) -> PackedVector2Array:
	var a:=rating_of(samples[i-1])
	var b:=rating_of(samples[i])
	var delta:=b-a
	var before:=rating_of(samples[i-2]) if i>=2 else -1.0
	var after:=rating_of(samples[i+1]) if i+1<samples.size() else -1.0
	var m0:=_tangent(a-before,delta) if before>=0.0 else delta
	var m1:=_tangent(delta,after-b) if after>=0.0 else delta
	var points:=PackedVector2Array()
	for step in range(13):
		var t:=float(step)/12.0
		var t2:=t*t
		var t3:=t2*t
		var rating:=clampf((2.0*t3-3.0*t2+1.0)*a+(t3-2.0*t2+t)*m0+(-2.0*t3+3.0*t2)*b+(t3-t2)*m1,minf(a,b),maxf(a,b))
		var pos:=position_for(i-1,rating)
		pos.x=lerpf(position_for(i-1,a).x,position_for(i,b).x,t)
		points.append(pos)
	return points

func _marker(i: int) -> Vector2:
	var rating:=rating_of(samples[i])
	var pos:=position_for(i,maxf(0.0,rating))
	# Unknown ratings are represented separately, below the numeric axis.
	if rating<0.0: pos.y=plot().end.y+8.0
	return pos

func _hit(at: Vector2) -> int:
	var best:=-1
	var distance:=13.0
	for i in range(samples.size()):
		if not samples[i] is Dictionary: continue
		var d:=at.distance_to(_marker(i))
		if d<distance:
			distance=d
			best=i
	return best

func highlighted_index() -> int:
	if hovered>=0: return hovered
	if external_hover>=0: return external_hover
	if keyboard_index>=0: return keyboard_index
	for i in range(samples.size()-1,-1,-1):
		if samples[i] is Dictionary: return i
	return -1

func _notify_highlight() -> void:
	match_highlighted.emit(highlighted_index())
	queue_redraw()

func preview_match(index: int) -> void:
	if external_hover==index: return
	external_hover=index
	if index>=0: keyboard_index=index
	_notify_highlight()

func _hover(index: int) -> void:
	if hovered==index: return
	hovered=index
	if index>=0: keyboard_index=index
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if index>=0 and open_match.is_valid() else Control.CURSOR_ARROW
	_notify_highlight()

func _activate(index: int) -> void:
	if not open_match.is_valid() or index<0 or index>=samples.size() or not samples[index] is Dictionary: return
	keyboard_index=index
	_notify_highlight()
	open_match.call(index)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover(_hit(event.position))
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var index:=_hit(event.position)
		if index>=0 and open_match.is_valid():
			keyboard_index=index
			grab_focus()
			accept_event()
			_activate(index)
	elif event is InputEventKey and event.pressed and open_match.is_valid() and has_focus():
		if event.keycode in [KEY_LEFT,KEY_RIGHT]:
			var direction:=1 if event.keycode==KEY_RIGHT else -1
			var index:=keyboard_index+direction if keyboard_index>=0 else (0 if direction>0 else samples.size()-1)
			while index>=0 and index<samples.size() and not samples[index] is Dictionary:
				index+=direction
			if index>=0 and index<samples.size(): keyboard_index=index
			_notify_highlight()
			accept_event()
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] and not event.echo and keyboard_index>=0:
			accept_event()
			_activate(keyboard_index)

func _draw() -> void:
	if size.x<60 or size.y<45: return
	var rect:=plot()
	var font:=get_theme_default_font()
	# Quiet plotting surface, reference line at 1.00 and readable half-point ticks.
	draw_rect(rect,Color("#191919"))
	var empty_caption:="Нет данных рейтинга" if russian else "No rating data"
	if samples.is_empty():
		draw_string(font,Vector2(rect.position.x,rect.get_center().y+6),empty_caption,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,CHART_FONT_SIZE,MUTED)
		return
	for i in range(samples.size()):
		if i%5!=0 and i!=samples.size()-1: continue
		var x:=position_for(i,0.0).x
		draw_line(Vector2(x,rect.position.y),Vector2(x,rect.end.y),Color("#2a2a2a"),1.0)
	var tick_step:=0.5 if high<=3.0 else ceilf(high/5.0)
	var ticks:=ceili(high/tick_step)
	for tick in range(ticks+1):
		var value:=minf(high,float(tick)*tick_step)
		var y:=rect.end.y-rect.size.y*value/high
		draw_line(Vector2(rect.position.x,y),Vector2(rect.end.x,y),Color("#363636"),1.0)
		draw_string(font,Vector2(1,y+4),"%.1f"%value,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
	var baseline:=rect.end.y-rect.size.y/high
	for x in range(int(rect.position.x),int(rect.end.x),9):
		draw_line(Vector2(x,baseline),Vector2(minf(x+4,rect.end.x),baseline),Color("#818181"),1.0)
	# If the scale does not include 1.0 as a regular tick, label the benchmark.
	if not is_equal_approx(fposmod(1.0,tick_step),0.0):
		draw_string(font,Vector2(1,baseline+4),"1.0",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
	var found:=false
	for i in range(samples.size()):
		if rating_of(samples[i])<0.0: continue
		found=true
		if i==0 or rating_of(samples[i-1])<0.0: continue
		var segment:=_curve_segment(i)
		if rating_of(samples[i])>0.0 or rating_of(samples[i-1])>0.0:
			# Use strips to avoid degenerate polygon triangles at zero ratings.
			for j in range(1,segment.size()):
				var a:=segment[j-1]
				var b:=segment[j]
				var strip:=PackedVector2Array([a,b])
				if b.y<rect.end.y-0.01: strip.append(Vector2(b.x,rect.end.y))
				if a.y<rect.end.y-0.01: strip.append(Vector2(a.x,rect.end.y))
				if strip.size()>=3:
					var colors:=PackedColorArray()
					for vertex in strip:
						var opacity:=0.025+0.15*clampf((rect.end.y-vertex.y)/rect.size.y,0.0,1.0)
						colors.append(Color(CYAN,opacity))
					draw_polygon(strip,colors)
		draw_polyline(segment,Color(CYAN,0.07),7.0,true)
		draw_polyline(segment,Color(CYAN,0.15),4.0,true)
		draw_polyline(segment,CYAN,2.0,true)
	# Paint markers above all segments, preserving exact match positions.
	var active:=highlighted_index()
	for i in range(samples.size()):
		if not samples[i] is Dictionary: continue
		var point:=_marker(i)
		var tint:=GREEN if samples[i].get("won")==true else RED if samples[i].get("won")==false else MUTED
		if i==active:
			draw_rect(Rect2(clampf(point.x-5.0,rect.position.x,rect.end.x-10.0),rect.position.y,10.0,rect.size.y),Color(CYAN,0.035))
			draw_line(Vector2(point.x,rect.position.y),Vector2(point.x,rect.end.y),Color(CYAN,0.34),1.0,true)
			draw_circle(point,10.0,Color(tint,0.09),true,-1,true)
			draw_circle(point,7.5,Color(tint,0.15),true,-1,true)
		if rating_of(samples[i])<0.0:
			draw_arc(point,4.0,0,TAU,20,tint,1.4,true)
		else:
			draw_circle(point,4.5 if i==active else 3.2,Color("#1a1a1a"),true,-1,true)
			draw_circle(point,3.2 if i==active else 2.4,tint,true,-1,true)
		if i==active:
			draw_arc(point,6.0,0,TAU,24,CYAN,1.6,true)
		elif i==samples.size()-1:
			draw_arc(point,5.0,0,TAU,24,Color(CYAN,0.55),1.0,true)
	if active>=0 and rating_of(samples[active])>=0.0:
		var point:=_marker(active)
		var value:="%.2f"%rating_of(samples[active])
		var width:=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x+12.0
		var tag:=Rect2(clampf(point.x-width*0.5,rect.position.x,maxf(rect.position.x,rect.end.x-width)),maxf(0.0,point.y-36.0),width,26.0)
		if point.y-36.0<0.0: tag.position.y=minf(rect.end.y-26.0,point.y+10.0)
		var skin:=Finish.style(Color("#303030"),Color("#616161"),4)
		draw_style_box(skin,tag)
		draw_string(font,tag.position+Vector2(6,19),value,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,INK)
	if not found:
		draw_string(font,Vector2(rect.position.x+8,rect.get_center().y),empty_caption,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
	if not samples.is_empty():
		draw_string(font,Vector2(rect.position.x,rect.end.y+26),"Раньше" if russian else "Earlier",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
		var last: String="Последний матч" if russian else "Latest match"
		draw_string(font,Vector2(rect.end.x-font.get_string_size(last,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x,rect.end.y+26),last,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)

func _get_tooltip(at_position: Vector2) -> String:
	if samples.is_empty(): return ""
	var rect:=plot()
	var hit:=_hit(at_position)
	var i:=hit if hit>=0 else (0 if samples.size()==1 else clampi(roundi((at_position.x-rect.position.x)/rect.size.x*maxi(0,samples.size()-1)),0,samples.size()-1))
	var entry: Variant=samples[i]
	if not entry is Dictionary: return ""
	var rating:=rating_of(entry)
	var score:=str(entry.get("score",""))
	if score.is_empty() and entry.has("our_score") and entry.has("enemy_score"):
		score="%d:%d"%[int(entry["our_score"]),int(entry["enemy_score"])]
	var outcome: String=("Победа" if russian else "Win") if entry.get("won")==true else (("Поражение" if russian else "Loss") if entry.get("won")==false else "—")
	var kd: String="%d / %d"%[int(entry["kills"]),int(entry["deaths"])] if entry.has("kills") and entry.has("deaths") else "—"
	var result: String="%s · %s · %s\nRating: %s  ·  K/D: %s"%[str(entry.get("map","")),score,outcome,"%.2f"%rating if rating>=0 else "—",kd]
	var timed: Dictionary=recorded_times[i] if i<recorded_times.size() and recorded_times[i] is Dictionary else entry
	result+="\n"+MatchDate.description(timed,russian)
	if hit>=0 and open_match.is_valid(): result+="\n"+("Нажмите, чтобы открыть матч" if russian else "Click to open match")
	return result

# Compact map dossier; every number comes from the same last-20 window.
static func _map_stat(parent: Control,caption: String,value: String,tint: Color=INK) -> void:
	var cell:=VBoxContainer.new()
	cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation",1)
	parent.add_child(cell)
	Finish.small_label(cell,caption,MUTED,10)
	Finish.small_label(cell,value,tint,16)

static func map_cards(parent: Control,profile: Dictionary,ru: bool) -> void:
	var data:=maps(profile)
	if data.is_empty():
		Finish.small_label(parent,"Нет записанных карт" if ru else "No recorded maps")
		return
	var flow:=HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",7)
	flow.add_theme_constant_override("v_separation",7)
	parent.add_child(flow)
	for item in data:
		var stats: Dictionary=item["stats"]
		var map_name:=str(item["map"])
		var entries: Array=item["entries"]
		var card:=PanelContainer.new()
		card.name="ProfileMapCard_"+map_name
		card.custom_minimum_size.x=220
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var wr:=float(stats["winrate"])
		var rating:=float(stats["rating"])
		var tint:=GREEN if wr>=50.0 else RED
		var skin:=Finish.style(Color("#232323"),Color("#464646"),7)
		skin.set_content_margin_all(8)
		skin.border_width_top=2
		skin.border_color=Color("#3e3e3e").lerp(tint,0.28)
		card.add_theme_stylebox_override("panel",skin)
		flow.add_child(card)
		var body:=VBoxContainer.new()
		body.add_theme_constant_override("separation",7)
		card.add_child(body)
		var cover:=PanelContainer.new()
		cover.custom_minimum_size.y=67
		cover.clip_contents=true
		cover.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		body.add_child(cover)
		var picture:=Art.view(Art.map_art(map_name),Vector2(1,1))
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.modulate=Color(.58,.57,.53)
		cover.add_child(picture)
		var overlay:=MarginContainer.new()
		overlay.add_theme_constant_override("margin_left",12)
		overlay.add_theme_constant_override("margin_right",12)
		cover.add_child(overlay)
		var meta:=HBoxContainer.new()
		meta.alignment=BoxContainer.ALIGNMENT_CENTER
		overlay.add_child(meta)
		var name_label:=Finish.small_label(meta,map_name.capitalize(),INK,18)
		name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.clip_text=true
		var count:=int(stats["count"])
		var meta_label:=Finish.small_label(meta,("Малая выборка · " if count<3 else "")+str(count)+" матч.",INK,12)
		meta_label.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		meta_label.add_theme_stylebox_override("normal",preload("res://scripts/faceit_profile_dossier.gd").skin(Color("#161716e8"),Color.TRANSPARENT,6,3))
		var metrics:=HBoxContainer.new()
		metrics.add_theme_constant_override("separation",6)
		body.add_child(metrics)
		_map_stat(metrics,"WR","%.0f%%"%wr,tint)
		_map_stat(metrics,"K/D","%.2f"%float(stats["kd"]) if bool(stats.get("kd_available",false)) else "—")
		_map_stat(metrics,"RTG","%.2f"%rating if rating>=0.0 else "—",GREEN if rating>=1.0 else RED if rating>=0.0 else MUTED)
		Finish.percent_meter(body,wr,tint)
		var recent:=HBoxContainer.new()
		recent.add_theme_constant_override("separation",3)
		body.add_child(recent)
		Finish.small_label(recent,"ФОРМА" if ru else "FORM",MUTED,10)
		for entry in entries.slice(maxi(0,entries.size()-5)):
			var result: Variant=entry.get("won")
			var known: bool=result is bool
			var marker:=PanelContainer.new()
			marker.custom_minimum_size=Vector2(17,17)
			var marker_tint:=GREEN if known and bool(result) else RED if known else MUTED
			var marker_skin:=Finish.style(Color("#292929").lerp(marker_tint,0.10),Color("#3e3e3e").lerp(marker_tint,0.35),3)
			marker_skin.set_content_margin_all(1)
			marker.add_theme_stylebox_override("panel",marker_skin)
			recent.add_child(marker)
			var result_label:=Finish.small_label(marker,("W" if bool(result) else "L") if known else "—",marker_tint,10)
			result_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			result_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			marker.tooltip_text=("Победа" if bool(result) else "Поражение") if ru and known else ("Win" if bool(result) else "Loss") if known else ("Нет результата" if ru else "Result unavailable")
		if int(stats["count"])<3:
			Finish.small_label(body,"Малая выборка" if ru else "Small sample",MUTED,10)
