extends RefCounted
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
const Rating = preload("res://scripts/match_rating_v2.gd")

const INK := Color("#f1f3f5")
const MUTED := Color("#9da6b2")
const EDGE := Color("#303640")
const ACCENT := Color("#ff8b45")
const COLORS := [Color("#ff9654"),Color("#ffc17d"),Color("#77a8ed"),Color("#9caeed"),Color("#c39aef"),Color("#59c7b1"),Color("#82cf8c")]
const NAMES_EN := ["Eliminations","Damage","Survival","KAST","Impact","Teamplay","Objective"]
const NAMES_RU := ["Убийства","Урон","Выживаемость","KAST","Важность фрагов","Командная игра","Бомба"]
const DESCRIPTIONS_EN := ["Kills per round","Damage per round","Rounds survived","Kill, assist, survival or traded","Context of kills and converted clutches","Assists and trades","Plants and defuses"]
const DESCRIPTIONS_RU := ["Убийства за раунд","Урон за раунд","Доля раундов без смерти","Убийство, помощь, выживание или размен","Контекст фрагов и выигранные клатчи","Помощь и размены","Установка и разминирование"]
static var _font: SystemFont

static func _text(ru: bool, a: String, b: String) -> String:
	return a if ru else b

static func _style(fill: Color, outline: Color, pad: int=0, radius: int=8) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=outline
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	for edge in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: s.set_content_margin(edge,pad)
	return s

static func _panel(parent: Control, fill: Color, outline: Color, pad: int=12) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",_style(fill,outline,pad))
	parent.add_child(panel)
	var content:=VBoxContainer.new()
	content.add_theme_constant_override("separation",7)
	panel.add_child(content)
	return content

static func _label(parent: Control, value: String, px: int=13, tint: Color=INK, strong: bool=false) -> Label:
	var l:=Label.new()
	l.text=value
	l.add_theme_color_override("font_color",tint)
	l.add_theme_font_size_override("font_size",px)
	if strong:
		if _font==null:
			_font=SystemFont.new()
			_font.font_names=PackedStringArray(["Inter","Segoe UI","Noto Sans","DejaVu Sans"])
			_font.font_weight=700
		l.add_theme_font_override("font",_font)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func _spacer(parent: Control) -> void:
	var gap:=Control.new()
	gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(gap)

static func _grade(value: float,ru: bool) -> String:
	if value>=2.20: return _text(ru,"ИСКЛЮЧИТЕЛЬНО","EXCEPTIONAL")
	if value>=1.50: return _text(ru,"ДОМИНИРОВАНИЕ","DOMINANT")
	if value>=1.25: return _text(ru,"ОЧЕНЬ СИЛЬНО","EXCELLENT")
	if value>=1.10: return _text(ru,"ХОРОШАЯ ИГРА","STRONG")
	if value>=0.95: return _text(ru,"СТАБИЛЬНО","SOLID")
	if value>=0.80: return _text(ru,"НИЖЕ СРЕДНЕГО","BELOW AVERAGE")
	return _text(ru,"ТРУДНЫЙ МАТЧ","TOUGH MATCH")

static func _tint(value: float) -> Color:
	return Color("#80dda7") if value>=1.10 else (INK if value>=0.95 else (Color("#efbc76") if value>=0.80 else Color("#f28a91")))

static func _metric(parent: Control, title: String, value: String, subtitle: String) -> void:
	var tile:=_panel(parent,Color("#191e26"),EDGE,10)
	tile.get_parent().custom_minimum_size.x=128
	_label(tile,title,11,MUTED,true)
	var metric:=_label(tile,value,23,INK,true)
	metric.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	metric.tooltip_text=value
	metric.mouse_filter=Control.MOUSE_FILTER_PASS
	var note:=_label(tile,subtitle,11,MUTED)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

static func _valid_number(value: Variant) -> bool:
	return Rating.valid_number(value)

static func _count(row: Dictionary,key: String) -> String:
	return str(int(row[key])) if _counter(row,key,1000000000.0) else "—"

# UI validation only. Never repair or recalculate an old recorded score.
static func version(row: Dictionary) -> int:
	return Rating.recorded_version(row)

static func round_count(row: Dictionary, known: int=0) -> int:
	if known>0: return known
	var raw: Variant=row.get("rounds")
	return int(raw) if _valid_number(raw) and float(raw)==floorf(float(raw)) and float(raw)<=1000000.0 else 0

static func _counter(row: Dictionary,key: String,limit: float) -> bool:
	var raw: Variant=row.get(key)
	return _valid_number(raw) and float(raw)==floorf(float(raw)) and float(raw)<=limit

static func evidence(row: Dictionary, rounds: int) -> Array:
	if version(row)!=2 or rounds<=0 or not _valid_number(row.get("rating")): return []
	if not _counter(row,"kills",5.0*rounds) or not _counter(row,"deaths",rounds) or not _counter(row,"kas",rounds): return []
	for field in ["damage"]+Rating.FIELDS:
		if not _valid_number(row.get(field)): return []
	return Rating.components(row,rounds)

# An explicit frozen MVP takes precedence. Tied legacy records do not invent one.
static func best_recorded(card: Dictionary) -> Dictionary:
	var board: Variant=card.get("scoreboard",[])
	if not board is Array: return {}
	var winner: Dictionary={}
	var tied:=false
	var complete:=true
	var recorded:=str(card.get("mvp_id",""))
	for raw in board:
		if not raw is Dictionary or not _valid_number(raw.get("rating")) or not raw.get("id") is String or str(raw["id"]).is_empty():
			complete=false
			continue
		if not recorded.is_empty() and str(raw["id"])==recorded: return raw
		if winner.is_empty() or float(raw["rating"])>float(winner["rating"]):
			winner=raw;tied=false
		elif float(raw["rating"])==float(winner["rating"]): tied=true
	# Do not replace an unavailable recorded MVP with another player, or infer
	# an award from an incomplete scoreboard.
	return {} if not recorded.is_empty() or tied or not complete else winner

static func match_mvp_index(result: Dictionary, players: int, rounds: int) -> int:
	var raw: Variant=result.get("mvp_index")
	if rounds<=0 or players<=0 or not Rating.valid_count(raw,float(players-1)): return -1
	if result.has("mvp") and (not result["mvp"] is String or str(result["mvp"]).is_empty()): return -1
	return int(raw)

static func _scale(parent: Control,value: float,tint: Color) -> void:
	var rail:=Control.new()
	rail.name="RatingScale"
	rail.custom_minimum_size.y=42
	rail.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(rail)
	rail.resized.connect(rail.queue_redraw)
	rail.draw.connect(func():
		var width:=maxf(0.0,rail.size.x-12.0)
		var thresholds: Array[float]=[0.0,0.80,0.95,1.10,1.25,1.50,2.20]
		var tones: Array[Color]=[Color("#bd616b"),Color("#ce9c63"),Color("#8b96a6"),Color("#79ba9a"),Color("#5bc79d"),Color("#3d9b78")]
		for i in range(tones.size()):
			var x:=6.0+width*thresholds[i]/2.20
			var next:=6.0+width*thresholds[i+1]/2.20
			rail.draw_rect(Rect2(x,7.0,maxf(0.0,next-x-1.0),5.0),tones[i])
		var reference:=6.0+width/2.20
		rail.draw_line(Vector2(reference,3),Vector2(reference,16),INK,1.0,true)
		var current:=6.0+width*clampf(value/2.20,0.0,1.0)
		rail.draw_circle(Vector2(current,9.5),5.0,Color("#11151b"),true,-1.0,true)
		rail.draw_circle(Vector2(current,9.5),3.0,tint,true,-1.0,true)
		var font:=rail.get_theme_default_font()
		var labels:= ["0.00","1.00","2.20+"]
		var xs:= [0.0,reference,rail.size.x]
		for i in range(3):
			var text_width:=font.get_string_size(labels[i],HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x
			var text_x:=clampf(float(xs[i])-text_width*0.5,0.0,maxf(0.0,rail.size.x-text_width))
			rail.draw_string(font,Vector2(text_x,35.0),labels[i],HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED))

# parts is the actual rating model's seven additive components, or an empty array
# for older/incomplete records. Presentation never reconstructs missing evidence.
static func build(parent: Control,row: Dictionary,parts: Array,rounds: int,ru: bool,mvp: bool=false,avatar: Control=null) -> Control:
	var shell:=_panel(parent,Color("#11151b"),Color("#3a414c"),14)
	var root:=shell.get_parent() as Control
	root.name="RatingPerformancePanel"
	var header:=HFlowContainer.new()
	header.add_theme_constant_override("h_separation",10)
	shell.add_child(header)
	_label(header,_text(ru,"ИНДИВИДУАЛЬНЫЙ ОТЧЁТ","PERFORMANCE REPORT"),12,ACCENT,true)
	_spacer(header)
	_label(header,_text(ru,"MVP МАТЧА","MATCH MVP") if mvp and rounds>0 else ("%d %s"%[rounds,_text(ru,"РАУНДОВ","ROUNDS")] if rounds>0 else _text(ru,"АРХИВ","ARCHIVE")),11,MUTED,true)
	var columns:=HFlowContainer.new()
	columns.add_theme_constant_override("h_separation",10)
	columns.add_theme_constant_override("v_separation",10)
	shell.add_child(columns)
	var lead:=_panel(columns,Color("#1c2028"),Color("#3b414b"),14)
	lead.get_parent().custom_minimum_size.x=220
	lead.get_parent().size_flags_stretch_ratio=0.65
	var model:=version(row)
	var available:=_valid_number(row.get("rating"))
	var value:=float(row.get("rating",0.0)) if available else 0.0
	var tint:=_tint(value) if available else MUTED
	_label(lead,"RATING %d.0"%model if model>0 else "RATING · —",12,MUTED,true)
	var big:=_label(lead,"%.2f"%value if available else "—",60,tint,true)
	big.name="RatingValue"
	big.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	big.tooltip_text=big.text
	big.mouse_filter=Control.MOUSE_FILTER_PASS
	_label(lead,_grade(value,ru) if available and model==2 and rounds>0 else (_text(ru,"ИСТОРИЧЕСКАЯ ОЦЕНКА","HISTORICAL RATING") if available and model==1 else _text(ru,"НЕТ ДЕТАЛИЗАЦИИ","NO BREAKDOWN")),12,tint,true)
	if available and model==2 and rounds>0:
		_label(lead,"%+.2f  ·  %s 1.00"%[value-1.0,_text(ru,"ориентир","reference")],13,tint)
		_scale(lead,value,tint)
	var separator:=HSeparator.new()
	lead.add_child(separator)
	var identity:=HBoxContainer.new()
	identity.add_theme_constant_override("separation",8)
	lead.add_child(identity)
	if avatar!=null: identity.add_child(avatar)
	var name_label:=_label(identity,str(row.get("name",row.get("id","PLAYER"))),17,INK,true)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.tooltip_text=name_label.text
	name_label.custom_minimum_size.x=0
	name_label.mouse_filter=Control.MOUSE_FILTER_PASS
	var role_label:=_label(lead,str(row.get("role","—")),12,MUTED,true)
	role_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_label(lead,_text(ru,"Оценка за сыгранные раунды","Based on completed rounds"),11,MUTED)
	var breakdown:=_panel(columns,Color("#151a22"),EDGE,12)
	breakdown.get_parent().custom_minimum_size.x=285
	breakdown.get_parent().size_flags_stretch_ratio=1.35
	_label(breakdown,_text(ru,"ИЗ ЧЕГО СОСТОИТ RATING","RATING BREAKDOWN"),12,INK,true)
	var complete:=model==2 and parts.size()==7 and rounds>0 and available
	var total:=0.0
	if complete:
		for part in parts:
			if not _valid_number(part): complete=false;break
			total+=float(part)
		if absf(total-value)>0.00501: complete=false
	if complete:
		var band:=HBoxContainer.new()
		band.add_theme_constant_override("separation",2)
		band.custom_minimum_size.y=8
		band.name="RatingContributionBand"
		breakdown.add_child(band)
		for i in range(7):
			if float(parts[i])<=0.0: continue
			var segment:=ColorRect.new()
			segment.color=COLORS[i]
			segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			segment.size_flags_stretch_ratio=float(parts[i])/maxf(total,0.001)
			segment.mouse_filter=Control.MOUSE_FILTER_IGNORE
			band.add_child(segment)
		var names: Array=NAMES_RU if ru else NAMES_EN
		var descriptions: Array=DESCRIPTIONS_RU if ru else DESCRIPTIONS_EN
		for i in range(7):
			var line:=HBoxContainer.new()
			line.name="RatingComponent%d"%i
			line.add_theme_constant_override("separation",7)
			breakdown.add_child(line)
			var dot:=ColorRect.new()
			dot.color=COLORS[i]
			dot.custom_minimum_size=Vector2(7,7)
			dot.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			line.add_child(dot)
			var label:=_label(line,names[i],12,MUTED)
			label.custom_minimum_size.x=108
			label.tooltip_text=descriptions[i]+" · %.1f%%"%(100.0*float(parts[i])/maxf(total,0.001))
			label.mouse_filter=Control.MOUSE_FILTER_PASS
			var bar:=ProgressBar.new()
			bar.show_percentage=false
			bar.max_value=maxf(total,0.001)
			bar.step=0.0
			bar.value=float(parts[i])
			bar.custom_minimum_size=Vector2(30,7)
			bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			bar.add_theme_stylebox_override("background",_style(Color("#292f39"),Color("#292f39"),0,3))
			bar.add_theme_stylebox_override("fill",_style(COLORS[i],COLORS[i],0,3))
			line.add_child(bar)
			var amount:=_label(line,"+%.3f"%float(parts[i]),13,INK,true)
			amount.custom_minimum_size.x=58
			amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		if total>0.0:
			var strongest:=0
			for i in range(1,7):
				if float(parts[i])>float(parts[strongest]): strongest=i
			var highlight:=_panel(breakdown,Color("#1e2530"),EDGE,6)
			var top:=_label(highlight,_text(ru,"НАИБОЛЬШИЙ ВКЛАД","LARGEST CONTRIBUTION")+"  ·  "+str(names[strongest])+"  %.1f%%"%(100.0*float(parts[strongest])/total),11,COLORS[strongest],true)
			top.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		_label(breakdown,_text(ru,"Сумма вкладов · округление до 0,01","Sum of contributions · rounded to 0.01"),11,MUTED)
	else:
		var note:=_label(breakdown,_text(ru,"Подробный вклад не сохранён. Исторический Rating оставлен без изменений.","Detailed contribution unavailable. Original recorded rating is preserved."),13,MUTED)
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var metrics:=HFlowContainer.new()
	metrics.add_theme_constant_override("h_separation",8)
	metrics.add_theme_constant_override("v_separation",8)
	shell.add_child(metrics)
	var left:=HBoxContainer.new()
	var right:=HBoxContainer.new()
	for pair in [left,right]:
		pair.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		pair.add_theme_constant_override("separation",8)
		metrics.add_child(pair)
	_metric(left,"K / D / A","%s / %s / %s"%[_count(row,"kills"),_count(row,"deaths"),_count(row,"assists")],_text(ru,"Итог матча","Match totals"))
	_metric(left,"ADR","%.1f"%(float(row["damage"])/rounds) if rounds>0 and _valid_number(row.get("damage")) else "—",_text(ru,"Урон / раунд","Damage / round"))
	_metric(right,"KAST","%.1f%%"%(100.0*float(row["kas"])/rounds) if rounds>0 and _counter(row,"kas",rounds) else "—",_text(ru,"Вклад / раунд","Round participation"))
	_metric(right,"KPR","%.2f"%(float(row["kills"])/rounds) if rounds>0 and _counter(row,"kills",5.0*rounds) else "—",_text(ru,"Убийства / раунд","Kills / round"))
	return root
