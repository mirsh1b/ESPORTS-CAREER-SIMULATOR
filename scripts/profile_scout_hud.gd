extends RefCounted
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
const HUD=preload("res://scripts/faceit_profile_hud.gd")
const Finish=preload("res://scripts/faceit_profile_finish.gd")
const Attributes=preload("res://scripts/player_attributes.gd")
const Rules=preload("res://scripts/faceit_rules.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const EloTrail=preload("res://scripts/profile_skill_elo.gd")
const HISTORY_INK=Color("#ff8b45")
static var _slider_icons: Dictionary={}

# Radar and uncertainty bars draw only the values already visible to the scout.
class Radar extends Control:
	var rows: Array=[]
	var captions: Array=[]
	func _ready() -> void:
		custom_minimum_size=Vector2(220,210)
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var center:=size*0.5
		var radius:=minf(size.x*0.26,size.y*0.31)
		var axes: Array[int]=[0,5,9,7,6]
		var vectors:=PackedVector2Array()
		for i in range(5):
			var angle:=-PI/2.0+TAU*float(i)/5.0
			vectors.append(Vector2(cos(angle),sin(angle)))
		for step in [0.25,0.5,0.75,1.0]:
			var ring:=PackedVector2Array()
			for axis in vectors: ring.append(center+axis*radius*float(step))
			ring.append(ring[0])
			draw_polyline(ring,Color("#344653"),1.0,true)
		var lows:=PackedVector2Array()
		var highs:=PackedVector2Array()
		var font:=get_theme_default_font()
		for i in range(5):
			var axis:=vectors[i]
			draw_line(center,center+axis*radius,Color("#344653"),1.0,true)
			var item: Dictionary=rows[axes[i]]
			var point:=center+axis*(radius+17.0)
			var caption:=str(captions[i])
			var width:=font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x
			draw_string(font,Vector2(clampf(point.x-width/2.0,0.0,maxf(0.0,size.x-width)),point.y+4),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,Color("#a8b4c3"))
			if item["known"]:
				var lo:=center+axis*radius*float(item["low"])/100.0
				var hi:=center+axis*radius*float(item["high"])/100.0
				lows.append(lo)
				highs.append(hi)
				draw_line(lo,hi,Color("#55d8e8"),3.0,true)
				if not lo.is_equal_approx(hi): draw_circle(lo,3.0,Color("#ff8b45"),true,-1,true)
				draw_circle(hi,3.0,Color("#55d8e8"),true,-1,true)
		if highs.size()==5:
			var area:=0.0
			for i in range(5): area+=highs[i].cross(highs[(i+1)%5])
			if absf(area)>0.01: draw_colored_polygon(highs,Color(0.33,0.85,0.91,0.10))
			highs.append(highs[0])
			lows.append(lows[0])
			draw_polyline(highs,Color("#55d8e8"),1.6,true)
			if lows!=highs: draw_polyline(lows,Color("#ff8b45"),1.2,true)

class RangeBar extends Control:
	var item: Dictionary={}
	func _ready() -> void:
		custom_minimum_size.y=7
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var y:=size.y/2.0
		var start:=4.0
		var span:=maxf(0.0,size.x-8.0)
		draw_line(Vector2(start,y),Vector2(start+span,y),Color("#303c48"),4.0,true)
		if not bool(item.get("known",false)): return
		var lo:=start+span*float(item["low"])/100.0
		var hi:=start+span*float(item["high"])/100.0
		draw_line(Vector2(start,y),Vector2(lo,y),Color("#3d6975"),4.0,true)
		draw_line(Vector2(lo,y),Vector2(hi,y),Color("#55d8e8"),4.0,true)
		if is_equal_approx(lo,hi):
			draw_circle(Vector2(hi,y),3.0,Color("#55d8e8"),true,-1,true)
		else:
			draw_circle(Vector2(lo,y),2.6,Color("#ff8b45"),true,-1,true)
			draw_circle(Vector2(hi,y),2.6,Color("#55d8e8"),true,-1,true)

static func evidence(development: Dictionary,count: float) -> Array:
	var out: Array=[]
	var keys:=Attributes.MECHANICS+Attributes.MENTAL
	var values: Dictionary=development.get("attributes",{})
	for i in range(keys.size()):
		var item: Dictionary={"known":false,"low":0,"high":0}
		if count>=i+1 and values.has(keys[i]):
			var actual:=float(values[keys[i]])
			var spread:=maxf(0.0,20.0-count)
			item={"known":true,"low":maxi(0,floori(actual-spread)) if spread>0 else roundi(actual),"high":mini(100,ceili(actual+spread)) if spread>0 else roundi(actual)}
		out.append(item)
	return out

# Old saves already use history_v1 when available. Do not invent dates,
# reconstruct individual attributes from OVR, or write new historical values.
static func _earliest_day(development: Dictionary,today: int,minimum: int) -> int:
	var archived:=Attributes.NpcPages.first_day(development,minimum,today)
	if archived<today: return archived
	var history: Variant=development.get("history_v1",[])
	if not history is Array: return today
	for row in history:
		if not row is Dictionary: continue
		var d: Variant=row.get("day")
		if not (d is int or d is float) or not is_finite(float(d)): continue
		var day:=int(d)
		if day>=minimum and day<today and not Attributes.history_snapshot_from_entry(row).is_empty(): return day
	return today

static func _slider_icon(fill: Color,edge: Color) -> Texture2D:
	var key:=fill.to_html(false)+edge.to_html(false)
	if _slider_icons.has(key): return _slider_icons[key]
	var svg: String='<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 22 22"><circle cx="11" cy="11" r="9" fill="#%s" stroke="#%s" stroke-width="2"/><circle cx="11" cy="11" r="3" fill="#202020"/></svg>'%[fill.to_html(false),edge.to_html(false)]
	var pixels:=Image.new()
	if pixels.load_svg_from_string(svg)!=OK: return null
	var texture:=ImageTexture.create_from_image(pixels)
	if _slider_icons.size()>=3: _slider_icons.clear()
	_slider_icons[key]=texture
	return texture

static func _history_style(fill: Color) -> StyleBoxFlat:
	var skin:=StyleBoxFlat.new()
	skin.bg_color=fill
	skin.set_corner_radius_all(3)
	skin.content_margin_top=3
	skin.content_margin_bottom=3
	return skin

static func _history_control(ui,parent: Control,first: int,today: int,points: Dictionary,only_elo: bool=false) -> Dictionary:
	var ru: bool=ui.ui_language=="ru"
	var panel:=HUD.panel(ui,parent,"",Color("#624332"))
	panel.name="ScoutHistoryPanel"
	HUD.shell(ui,panel,Color("#624332"),Color("#211e1c"),12)
	var heading:=HFlowContainer.new()
	heading.add_theme_constant_override("h_separation",10)
	heading.add_theme_constant_override("v_separation",5)
	panel.add_child(heading)
	var caption:="ИСТОРИЯ НАВЫКОВ  /  АРХИВ" if ru else "SKILL HISTORY  /  ARCHIVE"
	if only_elo: caption="ИСТОРИЯ FACEIT ELO" if ru else "FACEIT ELO HISTORY"
	var title:=HUD.label(ui,heading,caption,13,HISTORY_INK,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var date:=HUD.label(ui,heading,"",20,HUD.WHITE,true)
	date.name="ScoutHistoryDate"
	var age:=HUD.label(ui,heading,"",13,HISTORY_INK,true)
	age.name="ScoutHistoryAge"
	var trail:=EloTrail.new()
	trail.mount(ui,panel,first,today,points)
	var slider:=HSlider.new()
	slider.name="ScoutHistorySlider"
	slider.min_value=first
	slider.max_value=today
	slider.step=1
	slider.value=today
	slider.editable=first<today
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y=30
	slider.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if slider.editable else Control.CURSOR_ARROW
	slider.add_theme_stylebox_override("slider",_history_style(Color("#423a35")))
	slider.add_theme_stylebox_override("grabber_area",_history_style(Color("#8c583a")))
	slider.add_theme_stylebox_override("grabber_area_highlight",_history_style(HISTORY_INK))
	slider.add_theme_icon_override("grabber",_slider_icon(HISTORY_INK,Color("#ffd09c")))
	slider.add_theme_icon_override("grabber_highlight",_slider_icon(Color("#ffc68e"),Color("#fff0d6")))
	slider.add_theme_icon_override("grabber_disabled",_slider_icon(Color("#77716d"),Color("#938c84")))
	panel.add_child(slider)
	var foot:=HFlowContainer.new()
	foot.add_theme_constant_override("h_separation",7)
	foot.add_theme_constant_override("v_separation",5)
	panel.add_child(foot)
	var span:=("С %s  ·  %d дн. архива" if ru else "Since %s  ·  %d days")%[Calendar.date_text(first),today-first]
	var earliest:=HUD.label(ui,foot,span if first<today else ("Архив пока не накоплен" if ru else "No history yet"),12,HUD.MUTED,true)
	earliest.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for offset in [30,7,0]:
		var shortcut:=("СЕГОДНЯ" if ru else "TODAY") if offset==0 else ("−%d ДН." if ru else "−%d DAYS")%offset
		var button: Button=ui._button(shortcut,func(): slider.value=today-offset,offset==0)
		button.custom_minimum_size=Vector2(86,30)
		button.disabled=today-offset<first or first==today
		button.tooltip_text=("Показать текущие значения" if ru else "Show current values") if offset==0 else ("Перейти на %d игровых дней назад" if ru else "Go back %d game days")%offset
		foot.add_child(button)
	var status:=HUD.label(ui,panel,"",12,HUD.MUTED)
	status.name="ScoutHistoryStatus"
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return {"slider":slider,"date":date,"age":age,"status":status,"elo":trail,"ru":ru}

static func _select_day(controls: Dictionary,day: int,today: int) -> void:
	var ru: bool=controls["ru"]
	controls["date"].text=Calendar.date_text(day)
	controls["age"].text=("СЕГОДНЯ" if ru else "TODAY") if day==today else ("%d ДН. НАЗАД" if ru else "%d DAYS AGO")%(today-day)
	controls["elo"].select_day(day)

# The active player has Training, not a scout tab. Do not invent a timeline
# or displace training controls when no historical rating has been retained.
static func own_elo_history(ui,parent: Control,profile: Dictionary,verification: Dictionary) -> void:
	if profile.get("id")!="you": return
	var today:=maxi(1,int(ui.career.get("day",1)))
	var points:=EloTrail.observations(ui.career,profile,verification,true,1,today)
	if points.size()<2 or not points.has(today): return
	var first:=int(points.keys().min())
	var controls:=_history_control(ui,parent,first,today,points,true)
	controls["status"].text="Только записи активного аккаунта. Пробелы означают, что за эти дни нет данных." if controls["ru"] else "Active account only. Gaps indicate missing records."
	var slider: HSlider=controls["slider"]
	slider.value_changed.connect(func(value: float): _select_day(controls,roundi(value),today))
	_select_day(controls,today,today)

static func _apply_history_view(day: int,today: int,first: int,development: Dictionary,count: float,controls: Dictionary,radar: Radar,numbers: Array,bars: Array,coverage: Label) -> void:
	var status: Label=controls["status"]
	_select_day(controls,day,today)
	var snapshot:=development if day==today else Attributes.history_at(development,day)
	var rows:=evidence(snapshot,count)
	var known:=0
	for i in range(rows.size()):
		var item: Dictionary=rows[i]
		var label: Label=numbers[i]
		var bar: RangeBar=bars[i]
		var visible_value:=bool(item["known"])
		if visible_value: known+=1
		var reading: String=(str(item["low"]) if item["low"]==item["high"] else "%d–%d"%[item["low"],item["high"]]) if visible_value else "—"
		if label.text!=reading: label.text=reading
		var tint:=HUD.CYAN if visible_value else HUD.MUTED
		if label.get_theme_color("font_color")!=tint: label.add_theme_color_override("font_color",tint)
		var hint: String=("Точное значение" if item["low"]==item["high"] else "Диапазон оценки") if visible_value else ("Нет сохранённого среза" if snapshot.is_empty() else "Недостаточно данных скаутинга")
		if label.tooltip_text!=hint: label.tooltip_text=hint
		if bar.item!=item:
			bar.item=item
			bar.queue_redraw()
	if radar.rows!=rows:
		radar.rows=rows
		radar.queue_redraw()
	coverage.text="Оценено %d из %d навыков"%[known,rows.size()]
	if day!=today and snapshot.is_empty():
		status.text="На эту дату нет точного среза навыков. Выбери другой день."
		status.add_theme_color_override("font_color",HISTORY_INK)
	elif day!=today:
		status.text="Архивная оценка с учётом текущей изученности игрока. Счётчики матчей выше относятся к сегодняшнему дню."
		status.add_theme_color_override("font_color",HUD.MUTED)
	elif first==today:
		status.text="Прошлые характеристики в этом сохранении пока недоступны. Новые записи будут появляться по мере игры." if count>=1.0 else "Сыграй с игроком или против него, чтобы открыть оценки навыков."
		status.add_theme_color_override("font_color",HUD.MUTED)
	else:
		status.text="Передвинь ползунок, чтобы посмотреть сохранённые характеристики за конкретный игровой день."
		status.add_theme_color_override("font_color",HUD.MUTED)

static func build(ui,parent: Control,development: Dictionary,id: String,first_allowed_day: int=1,profile: Dictionary={},verification: Dictionary={},person_visible: bool=false) -> void:
	var social:=Rules.social(ui.career)
	var together:=int(social.get("shared_matches",{}).get(id,{}).get("played",0))
	var against:=int(social.get("rivals",{}).get(id,{}).get("played",0))
	var progress:=Rules.scouting_progress(ui.career,id)
	# Skill evidence advances with the same accelerated, relationship-weighted study.
	var count:=progress/5.0
	var fully_known:=progress>=100.0
	# Never round partial knowledge up to 100%; exact disclosure uses the same threshold.
	var displayed_progress:=100 if fully_known else clampi(floori(progress),0,99)
	var ru: bool=ui.ui_language=="ru"
	var rows:=evidence(development,count)
	var hero:=HUD.panel(ui,parent,"",Color("#486674"))
	hero.name="ProfileScoutHud"
	HUD.shell(ui,hero,Color("#486674"),Color("#17212a"),12)
	var report_title:=HUD.label(ui,hero,"Навыки игрока" if ru else "Player skills",21,HUD.WHITE,true)
	report_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var known_count:=0
	for item in rows:
		if bool(item["known"]): known_count+=1
	var coverage:=HUD.label(ui,hero,("Оценено %d из %d навыков" if ru else "%d of %d skills assessed")%[known_count,rows.size()],13,HUD.CYAN,true)
	coverage.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var top:=HFlowContainer.new()
	top.add_theme_constant_override("h_separation",8)
	top.add_theme_constant_override("v_separation",8)
	hero.add_child(top)
	HUD.metric(ui,top,"ИЗУЧЕННОСТЬ" if ru else "KNOWLEDGE","%d%%"%displayed_progress,HUD.CYAN,progress)
	HUD.metric(ui,top,"ВМЕСТЕ" if ru else "TOGETHER",str(together))
	HUD.metric(ui,top,"ПРОТИВ" if ru else "AGAINST",str(against))
	var note:=HUD.label(ui,hero,"Союзники изучаются быстрее врагов; пати даёт максимальный прирост. Знания угасают очень медленно." if ru else "Allies are learned faster than opponents; party matches give the strongest boost. Knowledge fades very slowly.",12,HUD.MUTED)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var today:=maxi(1,int(ui.career.get("day",1)))
	# Existing scouting disclosure rules still apply; history is retrospective,
	# not an unrestricted view into a character's hidden underlying skills.
	var first:=_earliest_day(development,today,maxi(1,first_allowed_day)) if count>=1.0 else today
	var points:=EloTrail.observations(ui.career,profile,verification,person_visible,first,today) if profile.get("id")==id else {}
	var history_controls:=_history_control(ui,parent,first,today,points)
	var numbers: Array=[]
	var bars: Array=[]
	var names: Array=["Стрельба","Реакция","Контроль спрея","Передвижение","Прицеливание","Понимание игры","Позиционирование","Гранаты","Коммуникация","Клатчи"] if ru else ["Aim","Reaction","Spray","Movement","Crosshair","Game sense","Positioning","Utility","Communication","Clutch"]
	var columns:=HFlowContainer.new()
	columns.add_theme_constant_override("h_separation",8)
	columns.add_theme_constant_override("v_separation",8)
	parent.add_child(columns)
	var radar_panel:=HUD.panel(ui,columns,"ПРОФИЛЬ НАВЫКОВ" if ru else "SKILL PROFILE",Color("#4a626c"))
	(radar_panel.get_parent().get_parent() as Control).custom_minimum_size.x=238
	var radar:=Radar.new()
	radar.name="ScoutHudRadar"
	radar.rows=rows
	radar.captions=["Аим","Игра","Клатч","Гранаты","Позиция"] if ru else ["Aim","Sense","Clutch","Utility","Position"]
	radar_panel.add_child(radar)
	var key_text: String
	if fully_known:
		key_text="Голубой — точные значения навыков" if ru else "Cyan: exact skill values"
	else:
		key_text="Оранжевый — нижняя оценка · голубой — верхняя" if ru else "Orange: lower estimate · cyan: upper"
	var key:=HUD.label(ui,radar_panel,key_text,12,HUD.MUTED)
	key.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if count==0:
		var empty:=HUD.label(ui,radar_panel,"Пока нет совместных или очных матчей." if ru else "No matches together or against yet.",12,HUD.MUTED)
		empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for group in range(2):
		var col:=HUD.panel(ui,columns,("МЕХАНИКА" if ru else "MECHANICS") if group==0 else ("ИГРОВОЙ ИНТЕЛЛЕКТ" if ru else "GAME IQ"))
		(col.get_parent().get_parent() as Control).custom_minimum_size.x=235
		for i in range(group*5,group*5+5):
			var item: Dictionary=rows[i]
			var cell:=HUD.panel(ui,col)
			HUD.shell(ui,cell,Color("#3a5360") if item["known"] else Color("#303c48"),Color("#1c2933") if item["known"] else Color("#1b222a"),8)
			cell.add_theme_constant_override("separation",3)
			var line:=HBoxContainer.new()
			cell.add_child(line)
			var title:=HUD.label(ui,line,str(names[i]),12,HUD.WHITE,true)
			title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			var value: String="—"
			if item["known"]: value=str(item["low"]) if item["low"]==item["high"] else "%d–%d"%[item["low"],item["high"]]
			var number:=HUD.label(ui,line,value,16,HUD.CYAN if item["known"] else HUD.MUTED,true)
			number.name="ScoutHudSkill_%d"%i
			number.custom_minimum_size.x=54
			number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			numbers.append(number)
			number.tooltip_text=("Точное значение" if ru else "Exact value") if item["known"] and item["low"]==item["high"] else (("Диапазон оценки" if ru else "Estimated range") if item["known"] else ("Недостаточно данных" if ru else "Not enough evidence"))
			number.mouse_filter=Control.MOUSE_FILTER_PASS
			var range_bar:=RangeBar.new()
			range_bar.item=item
			cell.add_child(range_bar)
			bars.append(range_bar)
	var slider: HSlider=history_controls["slider"]
	# Retain a selected archive date during automatic profile refreshes.
	# Store only one current profile selection, never an expanding ID cache.
	var route_key:=str(ui.career.get("player_name",""))+"/"+id
	var selection: Dictionary=ui.get_meta("scout_history_selection",{})
	var chosen_day:=today
	if bool(ui.get("live_page_refreshing")) and selection.get("key","")==route_key:
		chosen_day=clampi(int(selection.get("day",today)),first,today) if not bool(selection.get("live",true)) else today
	slider.set_value_no_signal(chosen_day)
	ui.set_meta("scout_history_selection",{"key":route_key,"day":chosen_day,"live":chosen_day==today})
	# Drag events can arrive faster than frames. Publish only the latest day
	# once per deferred turn; leave the native thumb responsive immediately.
	var pending: Dictionary={"queued":false}
	slider.value_changed.connect(func(value: float):
		var selected:=roundi(value)
		ui.set_meta("scout_history_selection",{"key":route_key,"day":selected,"live":selected==today})
		if pending["queued"]: return
		pending["queued"]=true
		var publish:=func():
			pending["queued"]=false
			if not is_instance_valid(slider) or slider.is_queued_for_deletion() or not slider.is_inside_tree(): return
			_apply_history_view(roundi(slider.value),today,first,development,count,history_controls,radar,numbers,bars,coverage)
		publish.call_deferred()
	)
	_apply_history_view(chosen_day,today,first,development,count,history_controls,radar,numbers,bars,coverage)
