extends RefCounted

const Badge = preload("res://scripts/faceit_level_badge.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")
const WARM := Color("#ff5500")
const MUTED := Color("#b3b3b3")
const WHITE := Color("#f3f3f3")
const GREEN := Color("#78dc9c")
const RED := Color("#f18b91")

# Display thresholds are shared with the actual badge; level 20 is open-ended.
static func rank_progress(elo: int) -> Dictionary:
	var thresholds: Array = Rules.LEVEL_MAX.duplicate()
	thresholds.append_array(Badge.EXTENDED_MAX)
	var level := Badge.level(elo)
	if level > thresholds.size():
		return {"level":level,"next":-1,"remaining":0,"fraction":1.0}
	var lower := 0 if level==1 else int(thresholds[level-2])+1
	var upper := int(thresholds[level-1])+1
	return {"level":level,"next":upper,"remaining":maxi(0,upper-elo),"fraction":clampf(float(elo-lower)/float(maxi(1,upper-lower)),0.0,1.0)}

static func style(fill: Color,border: Color,radius: int=7) -> StyleBoxFlat:
	var box:=StyleBoxFlat.new()
	box.bg_color=fill
	box.border_color=border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	return box

static func small_label(parent: Control,caption: String,tint: Color=MUTED,px: int=11) -> Label:
	var l:=Label.new()
	l.text=caption
	l.add_theme_color_override("font_color",tint)
	l.add_theme_font_size_override("font_size",px)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func meter(parent: Control,fraction: float,tint: Color) -> ProgressBar:
	var bar:=ProgressBar.new()
	bar.show_percentage=false
	bar.max_value=1.0
	bar.step=0.0
	bar.value=clampf(fraction,0.0,1.0)
	bar.custom_minimum_size.y=5
	bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background",style(Color("#2f2f2f"),Color("#2f2f2f"),2))
	bar.add_theme_stylebox_override("fill",style(tint,tint,2))
	parent.add_child(bar)
	return bar

static func rank_meter(parent: Control,elo: int,ru: bool) -> void:
	var p:=rank_progress(elo)
	var line:=small_label(parent,("До ур. %d: %d ELO" if ru else "To lvl %d: %d ELO")%[int(p["level"])+1,int(p["remaining"])] if int(p["next"])>=0 else ("Высший уровень" if ru else "Highest level"))
	line.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	line.name="ProfileHudRankProgress"
	meter(parent,float(p["fraction"]),WARM).name="ProfileHudRankMeter"

static func portrait(parent: Control,image: Control,tint: Color=WARM) -> void:
	var panel:=PanelContainer.new()
	panel.name="ProfileHudPortraitFrame"
	panel.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var s:=style(Color("#191919"),Color(tint.r,tint.g,tint.b,0.8),9)
	s.set_border_width_all(2)
	s.set_content_margin_all(4)
	panel.add_theme_stylebox_override("panel",s)
	parent.add_child(panel)
	panel.add_child(image)

# Percent bars always use a genuine 0–100 scale; other metrics have no fake gauge.
static func percent_meter(parent: Control,value: float,tint: Color) -> void:
	if is_finite(value) and value>=0.0 and value<=100.0:
		meter(parent,value/100.0,tint)

static func result_badge(l: Label,won: bool) -> void:
	l.custom_minimum_size=Vector2(27,24)
	l.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	l.add_theme_stylebox_override("normal",style(Color("#19382c") if won else Color("#39242b"),Color("#315b45") if won else Color("#643a42"),5))

# Shared compact date/time treatment for every FACEIT profile row.
static func match_time(parent: Control,entry: Dictionary,ru: bool=true,compact: bool=false) -> Label:
	var l:=small_label(parent,"",Color("#b9c9d4"),11)
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text=true
	l.add_theme_constant_override("line_spacing",1)
	update_match_time(l,entry,ru,compact)
	return l

static func update_match_time(l: Label,entry: Dictionary,ru: bool=true,compact: bool=false) -> void:
	l.text=MatchDate.interval(entry,ru) if compact and MatchDate.stamps(entry).size()==2 else MatchDate.display_lines(entry,ru)
	l.tooltip_text=MatchDate.description(entry,ru)
	var duration:=MatchDate.duration_text(entry,ru)
	if not duration.is_empty(): l.tooltip_text+="\n"+("Длительность: " if ru else "Duration: ")+duration
	l.add_theme_color_override("font_color",Color("#b9c9d4") if not MatchDate.stamps(entry).is_empty() else MUTED)
