extends "res://scripts/profile_match_details_ui/kit.gd"

# Full-width hit target with the existing thumbnail, result and metrics.
static func wrap(ui,parent: Control,row: HBoxContainer,profile: Dictionary,entry: Dictionary,index: int,minimum_height: float=32.0,party_before_stats: bool=false) -> void:
	var b: Button = ui._button("",func(): open(ui,profile,entry),false)
	b.name = "ProfileMatchRow%d"%index
	b.custom_minimum_size = Vector2(0,minimum_height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = "Открыть статистику матча\n"+MatchDate.description(entry,ui.ui_language=="ru")
	var tint := Editorial.outcome(entry)
	b.add_theme_stylebox_override("normal",Editorial.row_skin(tint,index))
	b.add_theme_stylebox_override("hover",Editorial.row_skin(tint,index,true))
	b.add_theme_stylebox_override("pressed",Editorial.row_skin(tint,index,true,true))
	var margin := MarginContainer.new()
	b.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right"]: margin.add_theme_constant_override("margin_"+edge,8)
	for edge in ["top","bottom"]: margin.add_theme_constant_override("margin_"+edge,4)
	margin.add_child(row)
	var party: Dictionary=entry.get("_history_party",{})
	if not party.is_empty():
		var mark:=_label(ui,row,MatchParties.short_label(party,ui.ui_language=="ru"),11,party["color"],true)
		if party_before_stats: row.move_child(mark,2)
		mark.tooltip_text=MatchParties.tooltip(party,ui.ui_language=="ru")
		b.tooltip_text+="\n"+mark.tooltip_text
	var arrow:=_label(ui,row,"›",18,ORANGE,true)
	arrow.custom_minimum_size.x=12
	arrow.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	arrow.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_pass(margin)
	parent.add_child(b)
	UI.fit_anchored_button(b,margin)

# Read-only archived match page. The trace only paints recorded rounds;
# old saves without a verified sequence still get the score, not a mock replay.
class ArchiveRoundTrace extends Control:
	var order: String
	var marker: String

	func _draw() -> void:
		if order.is_empty() or size.x<=0.0: return
		var step:=size.x/float(order.length())
		var gap:=minf(2.0,step*0.15)
		for index in order.length():
			var ink:=Color("#68d9a1") if order[index]==marker else Color("#ec7883")
			draw_rect(Rect2(index*step,0.0,step-gap,size.y),ink)

	func _get_tooltip(at_position: Vector2) -> String:
		if order.is_empty() or size.x<=0.0: return ""
		var index:=clampi(floori(at_position.x*order.length()/size.x),0,order.length()-1)
		var won:=order.left(index+1).count(marker)
		return "Раунд %d  ·  %d : %d  ·  %s"%[index+1,won,index+1-won,"Победа" if order[index]==marker else "Поражение"]

static func _archive_tab_skin(button: Button,selected: bool) -> void:
	var normal:=_archive_surface(Color("#302219") if selected else Color.TRANSPARENT,10)
	normal.border_width_bottom=3 if selected else 0
	normal.border_color=ORANGE
	var hover:=_archive_surface(Color("#39312b") if selected else Color("#2b2b2b"),10)
	hover.border_width_bottom=3 if selected else 1
	hover.border_color=ORANGE
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",hover)
	button.add_theme_stylebox_override("pressed",hover)
	button.add_theme_stylebox_override("hover_pressed",hover)
	button.add_theme_color_override("font_color",Color("#ff925c") if selected else Color("#c1c1c1"))
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	button.add_theme_color_override("font_focus_color",Color("#ffa575") if selected else Color.WHITE)
	button.add_theme_font_size_override("font_size",15)

static func _archive_text(ui,parent: Control,message: String,px: int,ink: Color) -> Label:
	var label:=_hero_label(ui,parent,message,px,ink)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_shadow_color",Color("#000000aa"))
	label.add_theme_constant_override("shadow_offset_x",0)
	label.add_theme_constant_override("shadow_offset_y",1)
	label.tooltip_text=message
	label.mouse_filter=Control.MOUSE_FILTER_PASS
	return label

static func _archive_stat(ui,row: HBoxContainer,caption: String,value: String,ink: Color,px: int) -> void:
	var group:=VBoxContainer.new()
	group.add_theme_constant_override("separation",0)
	row.add_child(group)
	var key:=_hero_label(ui,group,caption,13,Color("#b2b2b2"))
	key.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var number:=_hero_label(ui,group,value,px,ink)
	number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

static func _archive_backdrop(frame: PanelContainer,map_name: String) -> void:
	if map_name.is_empty(): return
	var layer:=Control.new()
	layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.clip_contents=true
	frame.add_child(layer)
	var art:=Art.view(Art.map_art(map_name),Vector2.ZERO)
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	layer.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.set_anchor(SIDE_RIGHT,0.52,true)
	var gradient:=Gradient.new()
	gradient.offsets=PackedFloat32Array([0.0,0.37,0.68,1.0])
	gradient.colors=PackedColorArray([Color("#090909cd"),Color("#0e0e0ea6"),Color("#14141472"),Color("#1a1a1a")])
	var fade:=GradientTexture2D.new()
	fade.gradient=gradient
	fade.width=256
	fade.height=4
	fade.fill_from=Vector2.ZERO
	fade.fill_to=Vector2.RIGHT
	var shade:=Art.view(fade,Vector2.ZERO)
	shade.stretch_mode=TextureRect.STRETCH_SCALE
	art.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func _archive_hero(ui,parent: Control,card: Dictionary,entry: Dictionary,id: String,side: int,own: int,other: int) -> void:
	var space:=UI.workspace_size(ui)
	var compact:=space.x<1050.0 or space.y<680.0
	var narrow:=space.x<810.0
	var ru:=bool(ui.ui_language=="ru")
	var map_name:=str(card.get("map","")).strip_edges()
	var header:=VBoxContainer.new()
	header.name="ArchiveMatchHeader"
	header.add_theme_constant_override("separation",0)
	parent.add_child(header)
	var frame:=PanelContainer.new()
	frame.add_theme_stylebox_override("panel",_archive_surface(Color("#1a1a1a")))
	header.add_child(frame)
	_archive_backdrop(frame,map_name)
	var padding:=MarginContainer.new()
	for edge in ["left","right"]: padding.add_theme_constant_override("margin_"+edge,12 if compact else 22)
	for edge in ["top","bottom"]: padding.add_theme_constant_override("margin_"+edge,6 if compact else 12)
	frame.add_child(padding)
	var hero:=HBoxContainer.new()
	hero.add_theme_constant_override("separation",10 if compact else 18)
	padding.add_child(hero)
	var info:=VBoxContainer.new()
	info.add_theme_constant_override("separation",0 if compact else 2)
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	hero.add_child(info)
	var serial:=str(entry.get("profile_match_id",entry.get("prehistory_id","—")))
	var duration:=MatchDate.duration_text(entry,ru,card)
	var kicker:="МАТЧ #"+serial
	if not duration.is_empty(): kicker+="   /   "+duration
	_archive_text(ui,info,kicker,13,Color("#ffac7c"))
	_archive_text(ui,info,map_name.to_upper() if not map_name.is_empty() else "—",24 if compact else 30,Color.WHITE)
	var date:=_archive_text(ui,info,MatchDate.interval(entry,ru,card),14,Color("#dedede"))
	date.tooltip_text=_date_line(ui,card,entry)

	var result:=VBoxContainer.new()
	result.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	result.add_theme_constant_override("separation",0)
	hero.add_child(result)
	var excluded:=Archive.EvidenceRules.invalid_legacy(card)
	var state:=ResultBadge.outcome(own,other)
	var tint:=ResultBadge.tint(state)
	var score:=HBoxContainer.new()
	score.name="ArchiveMatchScore"
	score.add_theme_constant_override("separation",8 if compact else 13)
	score.alignment=BoxContainer.ALIGNMENT_CENTER
	result.add_child(score)
	var px:=34 if compact else 46
	_hero_label(ui,score,str(own),px,tint)
	var colon:=_hero_label(ui,score,":",px-8,Color("#999999"))
	colon.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_hero_label(ui,score,str(other),px,Color("#f4f4f4"))
	var verdict:="ПОБЕДА" if state=="WON" else "ПОРАЖЕНИЕ" if state=="LOSE" else "НИЧЬЯ" if state=="DRAW" else "ИТОГ"
	if excluded: verdict="НЕ ЗАЧТЁН"
	var outcome:=_hero_label(ui,result,verdict,13,MUTED if excluded else tint)
	outcome.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

	# Use the recorded identity and actual Elo delta, never today's account
	# stats or the requested reward from an older save.
	var focus: Dictionary={}
	for row in card.get("scoreboard",[]):
		if str(row.get("id",""))==id:
			focus=row
			break
	var aside:=HBoxContainer.new()
	aside.alignment=BoxContainer.ALIGNMENT_END
	aside.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	aside.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	aside.add_theme_constant_override("separation",12 if compact else 16)
	hero.add_child(aside)
	if not focus.is_empty():
		if not narrow:
			var portrait:=Art.view(Art.account_avatar(ui.career,id),Vector2(50,50) if compact else Vector2(68,68))
			portrait.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			aside.add_child(portrait)
		var player:=VBoxContainer.new()
		player.add_theme_constant_override("separation",2 if compact else 5)
		aside.add_child(player)
		var nameplate:=_archive_text(ui,player,str(focus.get("name",id)),15 if compact else 18,Color("#ffa371"))
		nameplate.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		var stats:=HBoxContainer.new()
		stats.add_theme_constant_override("separation",12 if compact else 24)
		player.add_child(stats)
		var stat_px:=16 if compact else 20
		var delta: Variant=null if excluded else Analysis.delta(focus)
		var kda:="%s / %s / %s"%[_metric(focus,"kills"),_metric(focus,"deaths"),_metric(focus,"assists")]
		_archive_stat(ui,stats,"K / D / A",kda,WHITE,stat_px)
		_archive_stat(ui,stats,"RATING",_metric(focus,"rating",2),WHITE,stat_px)
		_archive_stat(ui,stats,"Δ ELO",Analysis.signed(delta),Analysis.delta_color(delta),stat_px)
	var order:=str(card.get("round_order",""))
	var marker:="A" if side==0 else "B"
	if not order.is_empty() and order.length()==own+other and order.count(marker)==own and order.count("B" if side==0 else "A")==other:
		var trace:=ArchiveRoundTrace.new()
		trace.order=order
		trace.marker=marker
		trace.custom_minimum_size.y=6 if compact else 8
		trace.mouse_filter=Control.MOUSE_FILTER_PASS
		header.add_child(trace)

static func build_archive(ui, parent: Control) -> void:
	var context: Dictionary=ui.get_meta("faceit_archive_view",{})
	var card: Dictionary=context.get("card",{})
	var profile: Dictionary=context.get("profile",{})
	var entry: Dictionary=context.get("entry",{})
	var id:=Archive.recorded_id(card,str(profile.get("id","")),entry)
	var side:=0
	for p in card.get("scoreboard",[]):
		if str(p["id"])==id: side=int(p["team"]); break
	var own:=int(card.get("our_score",0) if side==0 else card.get("enemy_score",0))
	var other:=int(card.get("enemy_score",0) if side==0 else card.get("our_score",0))
	_archive_hero(ui,parent,card,entry,id,side,own,other)
	var excluded:=Archive.EvidenceRules.invalid_legacy(card)
	var tight:=UI.workspace_size(ui).y<680.0
	var rail:=PanelContainer.new()
	rail.name="ArchiveNavigation"
	rail.add_theme_stylebox_override("panel",_archive_surface(Color("#1d1d1d"),4))
	parent.add_child(rail)
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",6)
	rail.add_child(line)
	var nav:=HFlowContainer.new()
	nav.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	nav.add_theme_constant_override("h_separation",2)
	nav.add_theme_constant_override("v_separation",2)
	line.add_child(nav)
	var return_stats:=str(context.get("return_page","PROFILE"))=="STATS"
	var return_history:=str(context.get("return_page","PROFILE"))=="MATCHES"
	var back: Button=ui._button("← К истории матчей" if return_history else ("← К статистике" if return_stats else "← Назад к профилю"),func():
		ui.remove_meta("faceit_archive_view")
		if return_history:
			ui._set_faceit_tab("MATCHES")
		elif return_stats:
			ui._show_page("STATS")
		else:
			ui._open_profile(str(profile["id"]),str(context["tab"]),int(context["view"]))
		ui.page_scroll.set_deferred("scroll_vertical",int(context["scroll"])),false)
	back.name="ArchiveBack"
	back.custom_minimum_size=Vector2(184,30 if tight else 34)
	back.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	back.add_theme_font_size_override("font_size",14)
	back.add_theme_stylebox_override("normal",_archive_surface(Color("#2c2c2c"),8,1,4))
	back.add_theme_stylebox_override("hover",_archive_surface(Color("#483021"),8,1,4))
	back.add_theme_color_override("font_hover_color",Color("#ffac80"))
	line.add_child(back)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",6 if tight else 10)
	parent.add_child(body)
	var tab_buttons: Dictionary={}
	var best:=RatingPanel.best_recorded(card)
	var party_info:=MatchParties.index(card,card.get("scoreboard",[]),ui.ui_language=="ru")
	var show:=func(key: String):
		context["section"]=key
		Analysis.clear(body)
		for tab_key in tab_buttons:
			_archive_tab_skin(tab_buttons[tab_key],tab_key==key)
		match key:
			"TABLE":
				_table(ui,parent,body,card["scoreboard"],side,id,own+other,"КОМАНДА ИГРОКА",own,ORANGE,str(best.get("id","")),other,party_info,true,excluded)
				_table(ui,parent,body,card["scoreboard"],1-side,id,own+other,"СОПЕРНИКИ",other,MUTED,str(best.get("id","")),own,party_info,true,excluded)
			"ROUNDS": Analysis.rounds_view(ui,body,card,side)
			"COMPARE": Analysis.comparison(ui,body,card["scoreboard"],id,own+other)
			"ELO": Analysis.elo_history(ui,body,card["scoreboard"],id)
	for tab in [["TABLE","Таблица"],["ROUNDS","Раунды"],["COMPARE","Сравнение"],["ELO","ELO"]]:
		var key: String=tab[0]
		var tab_button: Button=ui._button(str(tab[1]),func(): show.call(key),false)
		tab_button.custom_minimum_size=Vector2(86 if key=="ELO" else 110,32 if tight else 40)
		nav.add_child(tab_button)
		tab_buttons[key]=tab_button
	var section:=str(context.get("section","TABLE"))
	show.call(section if tab_buttons.has(section) else "TABLE")
