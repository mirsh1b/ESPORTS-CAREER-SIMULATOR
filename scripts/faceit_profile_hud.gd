extends Control
const FormStrip = preload("res://scripts/faceit_form_strip.gd")

# Paint the profile identity once per resize. No shader, timer or game-state writes.
const WHITE := Color("#f1f1f1")
const MUTED := Color("#b3b3b3")
const ORANGE := Color("#ff5500")
const CYAN := Color("#8bc9ec")
const GREEN := Color("#78dc9c")
const RED := Color("#f18b91")
const Finish = preload("res://scripts/faceit_profile_finish.gd")
const SurfacePolish = preload("res://scripts/ui_surface_polish.gd")
const Insights = preload("res://scripts/faceit_profile_insights.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const BanCalendar = preload("res://scripts/career_calendar.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Layout = preload("res://scripts/interface_ui.gd")
var crest: Texture2D

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	if size.x<1.0 or size.y<1.0: return
	# Low-contrast diagonal texture and warm edge lighting, behind real controls.
	for i in range(32):
		var f:=float(i)/32.0
		draw_rect(Rect2(size.x*f,0,size.x/32.0+1,size.y),Color(0.35,0.12,0.035,0.14*f*f))
	# Fine etched grid at the right edge, kept behind the real header labels.
	if size.x>=700:
		for i in range(12):
			var x:=size.x-28.0*float(i)
			draw_line(Vector2(x,0),Vector2(x,size.y),Color(0.65,0.44,0.30,0.035),1.0)
		for y in range(24,int(size.y),24):
			draw_line(Vector2(size.x*0.68,y),Vector2(size.x,y),Color(0.65,0.44,0.30,0.035),1.0)
	for i in range(5):
		var x:=size.x*(0.43+0.15*float(i))
		var slant:=size.y*0.72
		draw_colored_polygon(PackedVector2Array([Vector2(x,0),Vector2(x+42,0),Vector2(x+42-slant,size.y),Vector2(x-slant,size.y)]),Color(0.86,0.32,0.10,0.035+0.009*i))
		draw_line(Vector2(x,0),Vector2(x-slant,size.y),Color(0.95,0.36,0.12,0.13),1.0,true)
	if crest!=null and size.x>=700.0:
		var extent:=minf(size.y*0.88,166.0)
		var center:=Vector2(size.x*0.76,size.y*0.5)
		for i in range(3):
			draw_arc(center,extent*0.52+float(i)*9.0,0,TAU,64,Color(1.0,0.43,0.15,0.07),1.0,true)
		draw_texture_rect(crest,Rect2(center-Vector2.ONE*extent*0.5,Vector2.ONE*extent),false,Color(1,1,1,0.23))
	# A short bright leading edge, not a fully illuminated outline.
	draw_rect(Rect2(10,0,maxf(0,size.x-20),1),Color("#703a23"))
	draw_rect(Rect2(10,0,minf(maxf(0,size.x-20),124.0),2),ORANGE)

static func words(ui,en: String,ru: String) -> String:
	return ru if ui.ui_language=="ru" else en

static func label(ui,parent: Control,value: String,px: int=13,color: Color=WHITE,strong: bool=false) -> Label:
	var l: Label=ui._label("",px,color,strong)
	l.text=value
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	parent.add_child(l)
	return l

static func shell(ui,body: VBoxContainer,accent: Color=Color("#393939"),fill: Color=Color("#1a1a1a"),padding: int=8) -> void:
	var margin:=body.get_parent() as MarginContainer
	var box:=margin.get_parent() as PanelContainer
	var surface: StyleBoxFlat=ui._make_style(fill,accent,9)
	box.add_theme_stylebox_override("panel",SurfacePolish.card(surface,accent))
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,padding)
	body.add_theme_constant_override("separation",5)

static func button(ui,b: Button,primary: bool=false) -> void:
	var ink:=Color("#ff711f") if primary else Color("#404040")
	b.add_theme_stylebox_override("normal",ui._make_style(Color("#b83e0b") if primary else Color("#272727"),ink,6))
	b.add_theme_stylebox_override("hover",ui._make_style(Color("#de5417") if primary else Color("#373737"),ORANGE,6))
	b.add_theme_stylebox_override("pressed",ui._make_style(Color("#8b320c"),ORANGE,6))
	var focus:=Finish.style(Color.TRANSPARENT,Color("#ffb27b"),6)
	focus.set_border_width_all(2)
	focus.draw_center=false
	b.add_theme_stylebox_override("focus",focus)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_color_override("font_color",WHITE)
	b.add_theme_color_override("font_hover_color",WHITE)
	b.add_theme_color_override("font_pressed_color",WHITE)
	b.custom_minimum_size.y=maxf(30.0,b.custom_minimum_size.y)
	Layout.fit_flow_button(b)

static func panel(ui,parent: Control,title: String="",accent: Color=Color("#393939")) -> VBoxContainer:
	var box:=PanelContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	var margin:=MarginContainer.new()
	box.add_child(margin)
	var body:=VBoxContainer.new()
	margin.add_child(body)
	shell(ui,body,accent)
	if not title.is_empty(): label(ui,body,title,12,MUTED,true)
	return body

static func metric(ui,parent: Control,title: String,value: String,tint: Color=WHITE,percentage: float=-1.0) -> void:
	var tile:=panel(ui,parent)
	tile.add_theme_constant_override("separation",4)
	var surface := tile.get_parent().get_parent() as PanelContainer
	surface.custom_minimum_size=Vector2(125,70)
	var style := surface.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	style.bg_color=Color("#222222").lerp(tint,0.055)
	style.set_border_width_all(0)
	style.set_corner_radius_all(3)
	surface.add_theme_stylebox_override("panel",style)
	label(ui,tile,title,11,MUTED,true)
	var number:=label(ui,tile,value,24,tint,true)
	number.name="ProfileHudMetricValue"
	Finish.percent_meter(tile,percentage,tint if tint!=WHITE else CYAN)

static func first_match(ui,parent: Control,_compact: bool) -> void:
	var body:=panel(ui,parent)
	body.name="FaceitFirstMatch"
	shell(ui,body,Color("#54382c"),Color("#1b1b1c"),16)
	var intro:=HFlowContainer.new()
	intro.add_theme_constant_override("h_separation",16)
	body.add_child(intro)
	var copy:=VBoxContainer.new()
	copy.custom_minimum_size.x=340
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	intro.add_child(copy)
	label(ui,copy,"Первый матч FACEIT",24,WHITE,true)
	var hint:=label(ui,copy,"После игры здесь появятся результаты, рейтинг и статистика по картам.",15,MUTED)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var play: Button=ui._button("Перейти к игре  ›",Callable(ui,"_faceit_open_play"),true)
	play.custom_minimum_size=Vector2(212,42)
	play.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	play.disabled=ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running
	intro.add_child(play)

static func summary(ui,parent: Control,stats: Dictionary) -> void:
	var dossier=preload("res://scripts/faceit_profile_dossier.gd")
	var bar:=panel(ui,parent)
	bar.name="ProfileHudSummary"
	var frame:=bar.get_parent().get_parent() as PanelContainer
	var sl:=dossier.skin(Color("#21201f"),Color("#3a3532"),0,0,5)
	sl.border_color=ORANGE
	sl.set_border_width_all(0)
	sl.border_width_left=3
	frame.add_theme_stylebox_override("panel",sl)
	var flow:=GridContainer.new()
	flow.columns=6
	flow.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation",0)
	flow.add_theme_constant_override("v_separation",5)
	bar.add_child(flow)
	var played:=int(stats["count"])>0
	var rating:=float(stats["rating"])
	var rows:=[["RATING","%.2f"%rating if rating>=0 else "—","Средний рейтинг"],["K/D","%.2f"%float(stats["kd"]) if bool(stats.get("kd_available",false)) else "—","Убийства / смерти"],["ADR","%.1f"%float(stats["adr"]) if float(stats["adr"])>=0 else "—","Урон за раунд"],["HS","%.0f%%"%float(stats["hs"]) if played and int(stats.get("kills",0))>0 else "—","Попадания в голову"],["WIN RATE","%.1f%%"%float(stats["winrate"]) if played else "—","Доля побед"],["ФРАГИ / МАТЧ","%.1f"%float(stats["avg_kills"]) if played else "—","В среднем"]]
	for i in rows.size():
		var tile:=PanelContainer.new()
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var cell_style:=dossier.skin(Color("#29231f") if i==0 else Color.TRANSPARENT,Color("#393735"),12,9,0)
		cell_style.set_border_width_all(0)
		cell_style.border_width_left=1 if i>0 else 0
		tile.add_theme_stylebox_override("panel",cell_style)
		flow.add_child(tile)
		var cell:=dossier.v(tile,2) as VBoxContainer
		dossier.line(cell,rows[i][0],12,MUTED,true)
		var metric:=str(rows[i][0])
		if metric=="RATING": metric="RTG"
		if metric=="WIN RATE": metric="WR"
		var ink:=FormStrip.ink(metric,rows[i][1],WHITE) if metric in ["RTG","K/D","WR"] else WHITE
		var value:=dossier.line(cell,rows[i][1],43,ink,true) as Label
		value.name="ProfileHudMetricValue"
		value.tooltip_text=str(rows[i][2])+" · "+str(stats["count"])+" матчей в выборке"
		dossier.line(cell,rows[i][2],13,MUTED)
	var resize:=func():
		var span:=flow.size.x
		var physical:=float(dossier.readable_width(flow))
		var n:=3 if physical<940 else 6
		if span<335: n=2
		if flow.columns!=n: flow.columns=n
	flow.resized.connect(resize)
	resize.call_deferred()

static func performance(ui,parent: Control,p: Dictionary,resolved: Dictionary={},map_host: Control=null,form_host: Control=null) -> Control:
	var body:=panel(ui,parent)
	var heading:=HBoxContainer.new()
	body.add_child(heading)
	label(ui,heading,"Динамика рейтинга",19,WHITE,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var history:=Insights.sample_history(p)
	if not history.is_empty(): label(ui,heading,"RTG / МАТЧ",12,MUTED)
	body.name="ProfileHudTrend"
	var values: Array=[]
	for item in history:
		var value:=Insights.rating_of(item)
		if value>=0.0: values.append(value)
	var chart:=Insights.new()
	chart.name="ProfileHudRatingChart"
	# Capture the exact archived row for each chart point, even when another
	# match is added while the profile is open. Never resolve by rating alone.
	var match_details=load("res://scripts/profile_match_details_ui.gd")
	var entries: Array=[]
	var offset:=maxi(0,p.get("history",[]).size()-history.size())
	for i in range(history.size()):
		var entry: Dictionary=match_details.history_entry(ui,p,offset+i)
		resolved[offset+i]=entry
		entries.append(entry)
	var open_entry:=func(index: int):
		if index>=0 and index<entries.size() and not entries[index].is_empty():
			match_details.open(ui,p,entries[index])
	chart.configure(p,ui.ui_language=="ru",open_entry,entries)
	body.add_child(chart)
	var size_chart:=func():
		if not is_instance_valid(chart):return
		var narrow:=preload("res://scripts/faceit_profile_dossier.gd").readable_width(ui.page_scroll)<990
		chart.custom_minimum_size.y=380.0 if narrow else 204.0
		chart.set_meta("dossier_large_axes",narrow)
		chart.queue_redraw()
	chart.resized.connect(size_chart)
	size_chart.call_deferred()
	if not values.is_empty():
		var insight:=HFlowContainer.new()
		insight.add_theme_constant_override("h_separation",12)
		body.add_child(insight)
		label(ui,insight,words(ui,"Best %.2f","Лучший %.2f")%float(values.max()),12,CYAN,true)
		var total:=0.0
		for value in values: total+=float(value)
		label(ui,insight,words(ui,"Average %.2f","Средний %.2f")%(total/float(values.size())),12,MUTED)
		var last:=Insights.rating_of(history.back())
		label(ui,insight,words(ui,"Latest ","Последний ")+("%.2f"%last if last>=0.0 else "—"),12,MUTED)
	if not history.is_empty():
		_trend_preview(ui,body,chart,entries,open_entry)
	var form:=HBoxContainer.new()
	form.name="FaceitDossierFormLine"
	form.add_theme_constant_override("separation",4)
	if form_host!=null and not history.is_empty():
		label(ui,form_host,"ФОРМА · ПОСЛЕДНИЕ %d"%mini(10,history.size()),12,MUTED,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		form_host.add_child(form)
	else:
		body.add_child(form)
		form.visible=not history.is_empty()
		label(ui,form,"ФОРМА",11,MUTED,true)
	for i in range(maxi(0,history.size()-10),history.size()):
		var item: Variant=history[i]
		if not item is Dictionary:
			label(ui,form,"—",12,MUTED)
			continue
		var known: bool=item.get("won") is bool
		var won:=bool(item.get("won",false))
		var tint:=GREEN if known and won else RED if known else MUTED
		var tile:=Button.new()
		tile.name="ProfileFormMatch%d"%i
		tile.text=("W" if won else "L") if known else "—"
		tile.custom_minimum_size=Vector2(24,22)
		tile.add_theme_font_size_override("font_size",11)
		for state in ["normal","hover","pressed","focus"]:
			var skin:=Finish.style(Color("#20312b") if known and won else Color("#35232a") if known else Color("#2a2a2a"),tint if state!="normal" else Color("#404040"),4)
			skin.set_content_margin_all(2)
			if state=="focus": skin.draw_center=false
			tile.add_theme_stylebox_override(state,skin)
		tile.add_theme_color_override("font_color",tint)
		tile.add_theme_color_override("font_hover_color",WHITE)
		tile.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		tile.tooltip_text="Выбрать матч"+"\n"+MatchDate.description(entries[i],ui.ui_language=="ru")
		tile.mouse_entered.connect(chart.preview_match.bind(i))
		tile.mouse_exited.connect(chart.preview_match.bind(-1))
		tile.pressed.connect(chart.select_match.bind(i))
		form.add_child(tile)
		var regular:=tile.get_theme_stylebox("normal") as StyleBoxFlat
		var highlighted:=regular.duplicate() as StyleBoxFlat
		highlighted.border_color=CYAN
		highlighted.bg_color=regular.bg_color.lerp(CYAN,0.15)
		var select_tile:=func(index: int):
			tile.add_theme_stylebox_override("normal",highlighted if index==i else regular)
		chart.match_highlighted.connect(select_tile)
		select_tile.call(chart.highlighted_index())
	var map_panel:=panel(ui,map_host if map_host!=null else parent)
	var map_heading:=label(ui,map_panel,"Карты в выборке",19,WHITE,true)
	map_heading.tooltip_text="Последние %d учтённых матчей"%history.size()
	map_panel.name="ProfileHudMapPool"
	Insights.map_cards(map_panel,p,ui.ui_language=="ru")
	return chart

# Fixed-size inline preview: hover never moves surrounding cards or obscures the curve.
static func _trend_preview(ui,parent: Control,chart,entries: Array,open_entry: Callable) -> void:
	var preview:=panel(ui,parent)
	preview.name="ProfileHudTrendPreview"
	shell(ui,preview,Color("#3b3b39"),Color("#252625"),9)
	var preview_head:=HBoxContainer.new()
	preview_head.add_theme_constant_override("separation",5)
	preview.add_child(preview_head)
	var selected:=label(ui,preview_head,words(ui,"SELECTED MATCH","ВЫБРАННЫЙ МАТЧ"),10,CYAN,true)
	selected.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var match_position:=label(ui,preview_head,"—",10,MUTED,true)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	preview.add_child(row)
	var image:=TextureRect.new()
	image.custom_minimum_size=Vector2(72,62)
	image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	row.add_child(image)
	var info:=VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",2)
	row.add_child(info)
	var title:=label(ui,info,"—",16,WHITE,true)
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var subtitle:=label(ui,info,"—",11,MUTED)
	subtitle.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var timing:=Finish.match_time(info,{},ui.ui_language=="ru")
	timing.name="ProfileHudTrendTime"
	var rating_tile:=PanelContainer.new()
	rating_tile.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var rating_skin:=Finish.style(Color("#182128"),Color("#3a5362"),5)
	rating_skin.set_content_margin_all(7)
	rating_tile.add_theme_stylebox_override("panel",rating_skin)
	row.add_child(rating_tile)
	var rtg:=VBoxContainer.new()
	rtg.add_theme_constant_override("separation",1)
	rating_tile.add_child(rtg)
	label(ui,rtg,"RTG",10,MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var number:=label(ui,rtg,"—",23,CYAN,true)
	number.custom_minimum_size.x=49
	number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var activate:=func():
		var index:=int(preview.get_meta("match_index",-1))
		if index>=0: open_entry.call(index)
	var action: Button=ui._button("›",activate,false)
	action.name="ProfileDossierOpenSelected"
	action.custom_minimum_size=Vector2(32,44)
	action.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	action.add_theme_font_size_override("font_size",22)
	button(ui,action)
	action.tooltip_text=words(ui,"Open match details","Открыть статистику матча")
	row.add_child(action)
	# Keep the arrow focusable. The transparent pointer target sits above
	# labels whose mouse filters may change during the readability pass.
	var card_hit:=TextureButton.new()
	card_hit.name="ProfileTrendCardHit"
	card_hit.focus_mode=Control.FOCUS_NONE
	card_hit.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	card_hit.pressed.connect(activate)
	var surface:=preview.get_parent().get_parent() as PanelContainer
	surface.add_child(card_hit)
	var update:=func(index: int):
		preview.set_meta("match_index",index)
		var e: Dictionary=entries[index] if index>=0 and index<entries.size() else {}
		action.disabled=e.is_empty()
		card_hit.disabled=action.disabled
		match_position.text="%02d / %02d"%[index+1,entries.size()] if index>=0 and not e.is_empty() else "—"
		var map_name:=str(e.get("map","")).to_upper()
		image.texture=Insights.Art.map_art(map_name) if map_name in Insights.Art.MAPS else null
		title.text=("%s  %s"%[map_name,str(e.get("score",""))]).strip_edges() if not e.is_empty() else "—"
		var outcome:=words(ui,"WIN","ПОБЕДА") if e.get("won")==true else (words(ui,"LOSS","ПОРАЖЕНИЕ") if e.get("won")==false else "—")
		var kd: String="%d/%d"%[int(e["kills"]),int(e["deaths"])] if e.has("kills") and e.has("deaths") else "—"
		subtitle.text=outcome+"  ·  K/D "+kd
		Finish.update_match_time(timing,e,ui.ui_language=="ru",true)
		action.tooltip_text=words(ui,"Open match details","Открыть статистику матча")+"\n"+timing.tooltip_text
		card_hit.tooltip_text=action.tooltip_text
		subtitle.add_theme_color_override("font_color",GREEN if e.get("won")==true else RED if e.get("won")==false else MUTED)
		var rating:=Insights.rating_of(e)
		number.text="%.2f"%rating if rating>=0.0 else "—"
		var rating_tint:=GREEN if rating>=1.0 else RED if rating>=0.0 else MUTED
		number.add_theme_color_override("font_color",rating_tint)
		var skin:=rating_skin.duplicate() as StyleBoxFlat
		skin.border_color=Color("#3a5362").lerp(rating_tint,0.35)
		skin.bg_color=Color("#182128").lerp(rating_tint,0.065)
		rating_tile.add_theme_stylebox_override("panel",skin)
	chart.match_highlighted.connect(update)
	update.call(chart.highlighted_index())
	var legend:=HFlowContainer.new()
	legend.add_theme_constant_override("h_separation",10)
	parent.add_child(legend)
	label(ui,legend,"● "+words(ui,"Win","Победа"),11,GREEN)
	label(ui,legend,"● "+words(ui,"Loss","Поражение"),11,RED)
	label(ui,legend,"○ "+words(ui,"No rating","Нет рейтинга"),11,MUTED)
	label(ui,legend,"Двойной клик или Enter — открыть",11,MUTED)

# Restriction card is a real responsive Godot layout, not a screenshot.
static func account_status(ui,parent: Control,p: Dictionary) -> void:
	var sanction := Moderation.ban_details(ui.career,str(p["id"]))
	var active := not sanction.is_empty()
	var account := panel(ui,parent)
	account.name="ProfileHudAccountStatus"
	shell(ui,account,Color("#63323e") if active else Color("#29463d"),Color("#21191f") if active else Color("#202020"),10)
	account.add_theme_constant_override("separation",10)
	var surface := account.get_parent().get_parent() as PanelContainer
	var skin := surface.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	skin.border_width_left=4
	skin.border_color=Color("#b45465") if active else Color("#47836a")
	surface.add_theme_stylebox_override("panel",skin)
	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation",10)
	account.add_child(top)
	var symbol := label(ui,top,"!" if active else "✓",24,RED if active else GREEN,true)
	symbol.custom_minimum_size=Vector2(42,42)
	symbol.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	symbol.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	symbol.add_theme_stylebox_override("normal",Finish.style(Color("#492630") if active else Color("#224537"),Color("#824252") if active else Color("#42785d"),8))
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	label(ui,heading,words(ui,"FACEIT  /  ACCOUNT SECURITY","FACEIT  /  БЕЗОПАСНОСТЬ АККАУНТА"),11,MUTED,true)
	var headline := label(ui,heading,words(ui,"Matchmaking suspended","Матчмейкинг заблокирован") if active else words(ui,"Account in good standing","Нет активных ограничений"),18,RED if active else GREEN,true)
	headline.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if not active: return
	var expiry := int(sanction["until"])
	var today := int(ui.career["day"])
	var remaining := maxi(0,expiry-today)
	var started := int(sanction.get("started",0))
	var reason := str(sanction.get("reason",""))
	var reasons := {"CHEATING":words(ui,"Cheating","Использование читов"),"SMURFING":words(ui,"Smurfing","Смурфинг"),"ACCOUNT BUYING":words(ui,"Account buying","Покупка аккаунта"),"TOXICITY":words(ui,"Toxicity","Токсичное поведение"),"GRIEFING":words(ui,"Griefing","Саботаж матча")}
	var reason_box := panel(ui,account)
	shell(ui,reason_box,Color("#51343f"),Color("#2b2028"),9)
	label(ui,reason_box,words(ui,"REASON FOR RESTRICTION","ПРИЧИНА БЛОКИРОВКИ"),10,MUTED,true)
	var reason_label := label(ui,reason_box,str(reasons.get(reason,words(ui,"Unavailable in history","Нет данных в истории"))),16,WHITE,true)
	reason_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if reason=="CHEATING":
		var kind := str(sanction.get("cheat_type",""))
		var kinds := {"LEGIT":words(ui,"Legit Hack · subtle assistance","Legit Hack · скрытая помощь"),"WH":words(ui,"Wallhack · visibility through walls","Wallhack · видимость через стены"),"AIM":words(ui,"Aimbot · automated aiming","Aimbot · автоматическое наведение"),"RAGE":words(ui,"Rage Hack · aggressive cheating","Rage Hack · агрессивное использование читов")}
		label(ui,reason_box,words(ui,"DETECTED CHEAT TYPE","ОБНАРУЖЕННЫЙ ТИП ЧИТОВ"),10,MUTED,true)
		var cheat_label := label(ui,reason_box,str(kinds.get(kind,words(ui,"Type unavailable in sanction history","Тип не сохранился в истории блокировки"))),14,RED if kinds.has(kind) else MUTED,true)
		cheat_label.name="ProfileBanCheatType"
		cheat_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	account.add_child(grid)
	var date_tile := panel(ui,grid)
	shell(ui,date_tile,Color("#51343f"),Color("#18171e"),10)
	date_tile.get_parent().get_parent().custom_minimum_size.x=190
	label(ui,date_tile,words(ui,"ACCESS RESTORED","РАЗБЛОКИРОВКА"),10,MUTED,true)
	label(ui,date_tile,BanCalendar.date_text(expiry),25,WHITE,true).name="ProfileBanExpiry"
	label(ui,date_tile,"00:00  ·  "+words(ui,"Game time","Игровое время"),11,MUTED)
	var remaining_tile := panel(ui,grid)
	shell(ui,remaining_tile,Color("#51343f"),Color("#18171e"),10)
	remaining_tile.get_parent().get_parent().custom_minimum_size.x=140
	label(ui,remaining_tile,words(ui,"TIME REMAINING","ОСТАЛОСЬ ДНЕЙ"),10,MUTED,true)
	label(ui,remaining_tile,str(remaining),28,RED,true).name="ProfileBanRemaining"
	label(ui,remaining_tile,words(ui,"Calendar days","Календарные дни"),11,MUTED)
	if started>0 and expiry>started and today>=started:
		var total := expiry-started
		var elapsed := clampi(today-started,0,total)
		var progress := HFlowContainer.new()
		account.add_child(progress)
		label(ui,progress,words(ui,"SUSPENSION PROGRESS","СРОК НАКАЗАНИЯ"),10,MUTED,true)
		var progress_text := label(ui,progress,"%d / %d"%[elapsed,total],12,WHITE,true)
		progress_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		progress_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		var meter := Finish.meter(account,float(elapsed)/float(total),RED)
		meter.custom_minimum_size.y=8
		meter.name="ProfileBanProgress"
		var dates := HFlowContainer.new()
		account.add_child(dates)
		label(ui,dates,words(ui,"Started: ","Начало: ")+BanCalendar.date_text(started),11,MUTED)
		var end_label := label(ui,dates,words(ui,"Ends: ","Конец: ")+BanCalendar.date_text(expiry),11,MUTED)
		end_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		end_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var foot := label(ui,account,words(ui,"Ranked matchmaking is unavailable until the restriction expires.","Рейтинговые матчи недоступны до окончания блокировки."),12,MUTED)
	foot.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

static func tabs(ui,t: TabContainer) -> void:
	for spec in [["tab_selected",Color("#1a1b1b"),ORANGE],["tab_hovered",Color("#2b2b2b"),Color("#685443")],["tab_unselected",Color("#111212"),Color("#393939")]]:
		var style: StyleBoxFlat=ui._make_style(spec[1],spec[2],5)
		style.content_margin_left=12
		style.content_margin_right=12
		style.set_border_width_all(0)
		style.border_width_bottom=3 if spec[0]=="tab_selected" else 0
		style.set_corner_radius_all(2)
		style.content_margin_top=6
		style.content_margin_bottom=6
		t.add_theme_stylebox_override(spec[0],style)
	t.add_theme_color_override("font_selected_color",WHITE)
	t.add_theme_color_override("font_unselected_color",MUTED)
	t.add_theme_constant_override("h_separation",4)
	t.add_theme_stylebox_override("panel",preload("res://scripts/faceit_profile_dossier.gd").skin(Color.TRANSPARENT,Color.TRANSPARENT,0,9))
