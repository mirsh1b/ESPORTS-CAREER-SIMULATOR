extends RefCounted
const Design = preload("res://scripts/faceit_matchmaking_design.gd")
const FormStrip = preload("res://scripts/faceit_form_strip.gd")
const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const MatchParties = preload("res://scripts/match_party_snapshot.gd")
const RoleDisplay = preload("res://scripts/role_choice.gd")
const RankedGrief=preload("res://scripts/ranked_grief.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const UI = preload("res://scripts/interface_ui.gd")
const SurfacePolish = preload("res://scripts/ui_surface_polish.gd")
const Broadcast = preload("res://scripts/matchroom_broadcast.gd")
const ResultBadge = preload("res://scripts/match_result_badge.gd")
const Odds = preload("res://scripts/ui_match_odds.gd")
const BG := Color("#0e1929")
const EDGE := Color("#304b68")
# FACEIT Match roster only. Use its graphite surfaces, not the career/navy skin.
const ROSTER_FILL := Color("#1b1b1d")
const ROSTER_SELF := Color("#232326")
const ROSTER_RULE := Color("#2d3034")
const ORANGE := Color("#ff5500")
const WHITE := Color("#edf3fa")
const MUTED := Color("#9cb1c8")
const GREEN := Color("#2bd451")
static var _avatar_material: ShaderMaterial
static var _bold_font: SystemFont

static func avatar(ui,p: Dictionary,dimensions: Vector2) -> TextureRect:
	if _avatar_material==null:
		var shader := Shader.new()
		shader.code="shader_type canvas_item; void fragment(){ COLOR.a *= 1.0-smoothstep(0.47,0.5,length(UV-vec2(0.5))); }"
		_avatar_material=ShaderMaterial.new()
		_avatar_material.shader=shader
	var texture: Texture2D=Art.avatar("archive/"+str(p.get("name","FACEIT"))) if bool(p.get("archive_only",false)) else Art.account_avatar(ui.career,str(p.get("id","")),str(p.get("account_id","")))
	var image := Art.view(texture,dimensions)
	image.material=_avatar_material
	return image

static func bold() -> SystemFont:
	if _bold_font==null:
		_bold_font=SystemFont.new()
		_bold_font.font_names=PackedStringArray(["Segoe UI","Noto Sans","DejaVu Sans"])
		_bold_font.font_weight=700
	return _bold_font

static func loc(ui,ru: String,en: String) -> String:
	return ru if ui.ui_language=="ru" else en

static func label(parent: Control,caption: String,px: int=13,ink: Color=WHITE) -> Label:
	var l := Label.new()
	l.text=caption
	l.add_theme_font_size_override("font_size",UI.compact_font(px))
	if px>=14: l.add_theme_font_override("font",bold())
	l.add_theme_color_override("font_color",ink)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func column(parent: Control,stretch: bool=true) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",7)
	if stretch: v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(v)
	return v

static func horizontal(parent: Control,gap: int=7) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",gap)
	parent.add_child(row)
	return row

static func panel(parent: Control,fill: Color=BG) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel",SurfacePolish.card(UI.surface(fill,EDGE,3),ORANGE))
	parent.add_child(p)
	var v := column(p)
	v.add_theme_constant_override("separation",4)
	return v

static func action(parent: Control,caption: String,callback: Callable,primary: bool=false) -> Button:
	var b := Button.new()
	b.text=caption
	b.clip_text=true
	b.add_theme_font_override("font",bold())
	b.custom_minimum_size.y=34
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal",UI.surface(ORANGE if primary else BG,ORANGE if primary else EDGE,5))
	b.add_theme_stylebox_override("hover",UI.surface(Color("#e84e00") if primary else Color("#23374f"),ORANGE,3))
	b.add_theme_stylebox_override("pressed",UI.surface(Color("#c84000") if primary else Color("#293e58"),ORANGE,3))
	b.add_theme_color_override("font_color",WHITE if primary else ORANGE)
	b.add_theme_color_override("font_hover_color",WHITE)
	b.add_theme_stylebox_override("disabled",UI.surface(Color("#101e30"),Color("#29425a"),5))
	b.add_theme_color_override("font_disabled_color",Color("#8da3bc"))
	UI.SurfaceDetails.action(b,ORANGE)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

static func highest_elo_player(team: Array) -> Dictionary:
	var leader: Dictionary={}
	var leader_rating := -2147483648
	var leader_key := ""
	for raw in team:
		if not raw is Dictionary: continue
		var member: Dictionary=raw
		var rating := int(member.get("elo",member.get("elo_before",0)))
		var key := str(member.get("name",""))+"/"+str(member.get("id",""))
		if leader.is_empty() or rating>leader_rating or (rating==leader_rating and key<leader_key):
			leader=member
			leader_rating=rating
			leader_key=key
	return leader

static func header(ui,parent: Control,teams: Array,a: int,b: int,status: String,compact: bool=false) -> Dictionary:
	var box := panel(parent)
	box.name="MatchroomHeader"
	var frame := box.get_parent() as PanelContainer
	frame.add_theme_stylebox_override("panel",Broadcast.skin(Color("#18212d"),Broadcast.HOME,6,true))
	if compact:
		var photo:=TextureRect.new()
		photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		photo.texture=Art.map_art(str(ui.room_result.get("lobby",{}).get("map","MIRAGE")))
		photo.mouse_filter=Control.MOUSE_FILTER_IGNORE
		photo.self_modulate=Color(0.65,0.65,0.65,0.66)
		frame.add_child(photo)
		frame.move_child(photo,0)
		Design.artwork(photo,Design.Treatment.LOBBY,7)
	var row := horizontal(box,10)
	var first_team: Array=teams[0] if teams.size()>0 and teams[0] is Array else []
	var second_team: Array=teams[1] if teams.size()>1 and teams[1] is Array else []
	var first_leader: Dictionary=highest_elo_player(first_team)
	var second_leader: Dictionary=highest_elo_player(second_team)
	var left_stack:=column(row)
	left_stack.add_theme_constant_override("separation",3)
	var left := label(left_stack,"team_"+str(first_leader.get("name","A")),16)
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var left_outcome:=ResultBadge.make(left_stack,-1,-1,ui.ui_language=="ru")
	left_outcome.name="MatchOutcomeHome"
	left_outcome.size_flags_horizontal=Control.SIZE_SHRINK_END
	left.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	left.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	left.add_theme_color_override("font_color",Broadcast.HOME)
	row.add_child(avatar(ui,first_leader,Vector2(42,42)))
	var sa := label(row,str(a),38)
	sa.custom_minimum_size.x=54
	sa.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	sa.add_theme_stylebox_override("normal",Broadcast.skin(Color("#25334a"),Broadcast.HOME,1,true))
	var mid := column(row,false)
	mid.custom_minimum_size.x=300 if ui.get_viewport_rect().size.x>=1200 else 210
	mid.add_theme_constant_override("separation",2)
	var format_text := loc(ui,"BO1 · одна карта","BO1 · best of 1 map")
	var lines := ["5v5 · EU   /   "+format_text,status] if compact else ["5v5 · EU",status,format_text]
	if compact:
		box.add_theme_constant_override("separation",2)
		mid.custom_minimum_size.x=320
	for text in lines:
		var l := label(mid,text,13 if mid.get_child_count()==1 else 11,WHITE if mid.get_child_count()==1 else MUTED)
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var sb := label(row,str(b),38)
	sb.custom_minimum_size.x=54
	sb.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	sb.add_theme_stylebox_override("normal",Broadcast.skin(Color("#223147"),Broadcast.AWAY,1,true))
	row.add_child(avatar(ui,second_leader,Vector2(42,42)))
	var right_stack:=column(row)
	right_stack.add_theme_constant_override("separation",3)
	var right := label(right_stack,"team_"+str(second_leader.get("name","B")),16)
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var right_outcome:=ResultBadge.make(right_stack,-1,-1,ui.ui_language=="ru")
	right_outcome.name="MatchOutcomeAway"
	right_outcome.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	right.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	right.add_theme_color_override("font_color",Broadcast.AWAY)
	var phase := mid.get_child(1) as Label
	var total_a := 0.0
	var total_b := 0.0
	var valid: bool = teams[0].size()==5 and teams[1].size()==5
	for p in teams[0]+teams[1]:
		if int(p.get("elo",p.get("elo_before",0)))<100: valid=false
	for p in teams[0]: total_a+=float(p.get("elo",p.get("elo_before",0)))
	for p in teams[1]: total_b+=float(p.get("elo",p.get("elo_before",0)))
	if valid:
		Odds.add(box,total_a,total_b,ui.ui_language=="ru")
	var combined := label(box,"%d : %d"%[a,b])
	combined.hide()
	combined.set_meta("left",sa)
	combined.set_meta("right",sb)
	combined.set_meta("team_left",left)
	combined.set_meta("team_right",right)
	combined.set_meta("header_frame",frame)
	combined.set_meta("outcome_left",left_outcome)
	combined.set_meta("outcome_right",right_outcome)
	set_score(combined,a,b,false)
	return {"score":combined,"phase":phase}

static func set_score(combined: Label,a: int,b: int,finished: bool,our_ct: bool=false) -> void:
	combined.text="%d : %d"%[a,b]
	var sa := combined.get_meta("left") as Label
	var sb := combined.get_meta("right") as Label
	sa.text=str(a)
	sb.text=str(b)
	var left_tint:=Broadcast.team_tint(0,our_ct)
	var right_tint:=Broadcast.team_tint(1,our_ct)
	sa.add_theme_color_override("font_color",ResultBadge.tint(ResultBadge.outcome(a,b)) if finished else left_tint)
	sb.add_theme_color_override("font_color",ResultBadge.tint(ResultBadge.outcome(b,a)) if finished else right_tint)
	if not combined.has_meta("header_side") or bool(combined.get_meta("header_side"))!=our_ct:
		sa.add_theme_stylebox_override("normal",Broadcast.skin(Color("#25334a"),left_tint,1,true))
		sb.add_theme_stylebox_override("normal",Broadcast.skin(Color("#223147"),right_tint,1,true))
		if combined.has_meta("team_left"):
			var left_name: Label=combined.get_meta("team_left")
			var right_name: Label=combined.get_meta("team_right")
			left_name.add_theme_color_override("font_color",left_tint)
			right_name.add_theme_color_override("font_color",right_tint)
			left_name.tooltip_text=Broadcast.side_caption(0,our_ct)
			right_name.tooltip_text=Broadcast.side_caption(1,our_ct)
			Broadcast.refresh_panel(combined.get_meta("header_frame"),0,our_ct)
		combined.set_meta("header_side",our_ct)
	if combined.has_meta("outcome_left"):
		ResultBadge.update(combined.get_meta("outcome_left") as PanelContainer,a,b,finished)
		ResultBadge.update(combined.get_meta("outcome_right") as PanelContainer,b,a,finished)

static func stat(parent: Control,value: String,caption: String,edge:Color=EDGE,metric: String="") -> void:
	if parent.get_child_count()>0:
		var divider := VSeparator.new()
		var rule := StyleBoxLine.new()
		rule.color=edge
		rule.vertical=true
		rule.thickness=1
		divider.add_theme_constant_override("separation",1)
		divider.add_theme_stylebox_override("separator",rule)
		parent.add_child(divider)
	var cell := column(parent)
	cell.add_theme_constant_override("separation",1)
	var ink:=FormStrip.ink(metric,value,WHITE) if not metric.is_empty() else WHITE
	var amount := label(cell,value,14,ink if value!="—" else MUTED)
	amount.mouse_filter=Control.MOUSE_FILTER_PASS
	if metric=="K/D": amount.name="MatchroomKD"
	amount.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var heading := label(cell,caption,10,MUTED)
	heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.tooltip_text=caption
	amount.tooltip_text=caption+"  ·  "+value

static func player(ui,parent: Control,p: Dictionary,stats: Dictionary,current: bool,open: Callable,extra: Callable=Callable(),side: int=0,compact_archive: bool=false,live_roster: bool=false) -> void:
	var box := panel(parent,Color("#142337"))
	var frame := box.get_parent() as PanelContainer
	var is_self: bool=str(p.get("id",""))=="you"
	frame.add_theme_stylebox_override("panel",Broadcast.skin(Color("#23344a") if is_self else Color("#1d2732"),Broadcast.team_tint(side),3 if live_roster else 4,is_self))
	if compact_archive:
		frame.add_theme_stylebox_override("panel",Broadcast.skin(Color("#101e30"),Broadcast.team_tint(side),5,is_self))
		frame.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		box.add_theme_constant_override("separation",3)
	if live_roster:
		# The tinted border still follows team/half; change only the local card fill.
		var skin:=frame.get_theme_stylebox("panel") as StyleBoxFlat
		skin.bg_color=ROSTER_SELF if is_self else ROSTER_FILL
		skin.set_corner_radius_all(7)
		skin.content_margin_left=12
		skin.content_margin_right=12
		skin.content_margin_top=7
		skin.content_margin_bottom=7
		skin.border_color=Color("#cf6b37") if is_self else Color("#343941").lerp(Broadcast.team_tint(side),0.12)
		skin.border_width_left=3 if is_self else 1
		# Keep the original full roster labels while avoiding excess padding.
		frame.name="MatchroomCompactPlayer"
		frame.set_meta("broadcast_team",side)
		box.add_theme_constant_override("separation",1)
	var row := horizontal(box,6)
	var id := str(p.get("id",""))
	var avatar_size := 42 if live_roster else (36 if compact_archive else 40)
	row.add_child(avatar(ui,p,Vector2(avatar_size,avatar_size)))
	var names := column(row)
	names.add_theme_constant_override("separation",0)
	var nick := action(names,str(p.get("name",id))+(" ♛" if bool(p.get("captain",false)) else ""),open)
	nick.name="MatchroomProfile"
	nick.set_meta("profile_id",id)
	nick.custom_minimum_size.y=19 if compact_archive else 20 if live_roster else 22
	if live_roster: nick.add_theme_font_size_override("font_size",18)
	if compact_archive:
		nick.add_theme_font_size_override("font_size",14)
		nick.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
		nick.add_theme_color_override("font_hover_color",Broadcast.team_tint(side))
	nick.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	nick.alignment=HORIZONTAL_ALIGNMENT_LEFT
	nick.add_theme_color_override("font_color",p.get("name_tint",Color("#ff9156") if live_roster and is_self else WHITE))
	nick.tooltip_text=str(p.get("name",id))
	ClubBadge.attach_recorded(ui,nick,p)
	if p.has("match_party_info"):
		var party: Dictionary=p["match_party_info"]
		nick.text=MatchParties.prefix(party)+nick.text
		MatchParties.decorate(nick,party,ui.ui_language=="ru")
	var assigned := RoleDisplay.recorded(p)
	var displayed := assigned if assigned!="—" else RoleDisplay.preferred(p)
	var inline_role: bool = live_roster and ui.get_viewport_rect().size.x>=1560
	var role := label(row if inline_role else names,ui._t(displayed).capitalize() if live_roster else displayed,11,MUTED if live_roster else RoleDisplay.ink(displayed))
	role.tooltip_text=RoleDisplay.hint(displayed,ui.ui_language=="ru",assigned!="—")
	if not inline_role: role.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	role.mouse_filter=Control.MOUSE_FILTER_PASS
	var mark:=RankedGrief.label(p,ui.ui_language=="ru")
	if not mark.is_empty():
		var warning:=label(names,mark,10,Color("#ff6666"))
		warning.name="RoomConfirmedGrief"
		warning.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		warning.tooltip_text=RankedGrief.tooltip(p,ui.ui_language=="ru")
		warning.mouse_filter=Control.MOUSE_FILTER_PASS
	var elo := int(p.get("elo",-1))
	label(row,(str(elo)+("*" if bool(p.get("elo_current",false)) else "")) if elo>=100 else "—",12,MUTED)
	if elo>=100: row.add_child(Badge.make(elo,ui.ui_language=="ru",Badge.MIN_DISPLAY_SIZE,int(p.get("rank",0))))
	if live_roster and bool(p.get("show_tally",false)):
		var tally:=label(row,"—",15,WHITE)
		tally.name="MatchroomKDA"
		tally.set_meta("account",id)
		tally.tooltip_text="Этот матч · Убийства / смерти / ассисты"
		tally.mouse_filter=Control.MOUSE_FILTER_PASS
		tally.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		tally.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		tally.custom_minimum_size.x=96
	# Archived rooms always expose account-local current form in a compact grid.
	if compact_archive:
		_archive_form(ui,box,p,stats)
		if extra.is_valid(): extra.call(box,p)
		return
	var form_parent: Control=box
	var divider := HSeparator.new()
	var rule := StyleBoxLine.new()
	rule.color=ROSTER_RULE if live_roster else EDGE
	rule.thickness=1
	divider.add_theme_constant_override("separation",1)
	divider.add_theme_stylebox_override("separator",rule)
	form_parent.add_child(divider)
	var headings := horizontal(form_parent,5)
	headings.visible=not bool(p.get("show_tally",false))
	var overall := label(headings,loc(ui,"Всего","Overall"),11,MUTED)
	overall.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var recent := label(headings,loc(ui,"Последние 20 (сейчас)" if current else "Последние 20", "Last 20 (current)" if current else "Last 20"),11,MUTED)
	recent.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	recent.size_flags_stretch_ratio=4.0
	recent.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var metrics := horizontal(form_parent,5)
	if live_roster: box.add_theme_constant_override("separation",3)
	var metric_edge:=ROSTER_RULE if live_roster else EDGE
	var known := int(stats.get("count",0))>0
	var matches: Variant=p.get("matches","—")
	stat(metrics,str(int(matches)) if live_roster and (matches is int or matches is float) else str(matches),"Всего игр" if live_roster else loc(ui,"Матчи","Matches"),metric_edge)
	stat(metrics,"%.0f%%"%float(stats["winrate"]) if known and stats.has("winrate") else "—",loc(ui,"Победы","Win rate"),metric_edge,"WR")
	var kd := "%.2f"%float(stats["kd"]) if known and bool(stats.get("kd_available",false)) else "—"
	var kr := "%.2f"%float(stats["kr"]) if known and bool(stats.get("kr_available",false)) else "—"
	if live_roster:
		stat(metrics,"%.1f"%float(stats["avg_kills"]) if known and stats.has("avg_kills") else "—","K",metric_edge)
		stat(metrics,"%.0f%%"%float(stats["hs"]) if known and stats.has("hs") else "—","HS",metric_edge)
		stat(metrics,kd,"K/D",metric_edge,"K/D")
		stat(metrics,kr,"K/R",metric_edge)
	else:
		stat(metrics,"%.0f/%.0f%%"%[float(stats["avg_kills"]),float(stats["hs"])] if known and stats.has("avg_kills") and stats.has("hs") else "—","K / HS",metric_edge)
		stat(metrics,kd+"/"+kr,"K/D / K/R",metric_edge)
	if live_roster:
		FormStrip.new().setup(box,p.get("recent_rows",[]),10)
	if extra.is_valid(): extra.call(box,p)

# Keep current form visibly separate from the archived match. Missing
# metrics are not zeroes; they simply do not occupy a cell in the grid.
static func _archive_form(ui,parent: Control,p: Dictionary,stats: Dictionary) -> void:
	var form := column(parent)
	form.name="MatchroomCurrentForm"
	form.add_theme_constant_override("separation",2)
	var count := int(stats.get("count",0))
	var caption := label(form,loc(ui,"ФОРМА · %d ИЗ 20","FORM · %d OF 20")%count,10,Color("#91acc9"))
	caption.tooltip_text=loc(ui,"Текущая форма аккаунта, не статистика архивного матча.","Current account form, not the archived match statistics.")
	caption.mouse_filter=Control.MOUSE_FILTER_PASS
	if count<=0:
		caption.text=loc(ui,"ФОРМА · НЕТ ДАННЫХ","FORM · NO DATA")
		return
	var cells: Array=[]
	var matches: Variant=p.get("matches")
	if matches is int or matches is float:
		cells.append([loc(ui,"Матч.","M"),str(int(matches))])
	for spec in [["winrate","WR","%.0f%%"],["avg_kills","K","%.1f"],["hs","HS","%.0f%%"],["kd","K/D","%.2f"],["kr","K/R","%.2f"],["adr","ADR","%.0f"],["rating","RTG","%.2f"]]:
		var key := str(spec[0])
		if key=="kd" and not bool(stats.get("kd_available",false)): continue
		if key=="kr" and not bool(stats.get("kr_available",false)): continue
		var value: Variant=stats.get(key)
		if not (value is int or value is float) or not is_finite(float(value)) or float(value)<0.0: continue
		cells.append([str(spec[1]),str(spec[2])%float(value)])
	var grid := GridContainer.new()
	grid.columns=4
	grid.add_theme_constant_override("h_separation",4)
	grid.add_theme_constant_override("v_separation",2)
	form.add_child(grid)
	for item in cells:
		var cell := horizontal(grid,3)
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var heading := label(cell,str(item[0]),10,Color("#91acc9"))
		# Short metric captions retain their natural width.
		var amount := label(cell,str(item[1]),11,FormStrip.ink(str(item[0]),str(item[1]),WHITE))
		amount.add_theme_font_override("font",bold())
		amount.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		amount.custom_minimum_size.x=23
		amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		amount.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		cell.tooltip_text=str(item[0])+" "+str(item[1])
		cell.mouse_filter=Control.MOUSE_FILTER_PASS

# Active rosters intentionally use the classic two-tier card:
# identity / ELO / level above, full Overall / Last 20 captions below.
# Reuse the same source of statistics and profile actions as archive cards.
static func compact_player(ui,parent: Control,p: Dictionary,stats: Dictionary,open: Callable,extra: Callable,side: int) -> void:
	player(ui,parent,p,stats,false,open,extra,side,false,true)

# Size against the room itself so resizing a live match never rebuilds the chat.
static func room_columns(parent: Control) -> Array:
	var frame := BoxContainer.new()
	frame.name="MatchroomColumns"
	frame.add_theme_constant_override("separation",10)
	parent.add_child(frame)
	var ours := column(frame)
	var sidebar := column(frame)
	var theirs := column(frame)
	sidebar.size_flags_stretch_ratio=0.82
	var arrange := func():
		frame.vertical=parent.size.x<1390
		frame.move_child(sidebar,2 if frame.vertical else 1)
	parent.resized.connect(arrange)
	arrange.call()
	return [ours,sidebar,theirs]

static func layout(parent: Control,wide: bool) -> Array:
	var frame: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	frame.name="MatchroomColumns"
	frame.add_theme_constant_override("separation",16)
	parent.add_child(frame)
	var a := column(frame)
	var middle := column(frame)
	var b := column(frame)
	if not wide: frame.move_child(middle,0)
	return [a,middle,b]

static func map_panel(ui,parent: Control,map_name: String,votes: Dictionary={}) -> void:
	var heading := horizontal(parent,8)
	var name := label(heading,loc(ui,"КАРТА МАТЧА","MATCH MAP"),11,ORANGE)
	name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var veto_frame := PanelContainer.new()
	veto_frame.name="MatchroomMapVetoDetails"
	veto_frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	veto_frame.add_theme_stylebox_override("panel",SurfacePolish.card(UI.surface(Color("#111d2d"),EDGE,7),ORANGE,false))
	parent.add_child(veto_frame)
	veto_frame.hide()
	var veto_info := column(veto_frame)
	if votes.is_empty():
		label(veto_info,loc(ui,"Голоса за карту не сохранены","No map votes were recorded"),11,MUTED)
	else:
		for key in votes:
			var vote_row := horizontal(veto_info,8)
			var map_vote := label(vote_row,str(key),12,WHITE)
			map_vote.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			label(vote_row,str(votes[key]),12,ORANGE)
	var veto := action(heading,loc(ui,"ⓘ ВЕТО","ⓘ VETO"),func(): veto_frame.visible=not veto_frame.visible)
	veto.custom_minimum_size.x=86
	veto.disabled=votes.is_empty()
	veto.tooltip_text=loc(ui,"Нет сохранённых голосов","No recorded votes") if votes.is_empty() else loc(ui,"Показать историю голосования за карту","Show map veto history")
	var map := panel(parent,Color("#17283d"))
	map.name="MatchroomMapHero"
	var map_frame := map.get_parent() as PanelContainer
	var style:=Design.skin(Color("#191d24"),Color("#3a404a"),8,1)
	map_frame.add_theme_stylebox_override("panel",style)
	var picture:=TextureRect.new()
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	picture.texture=Art.map_art(map_name)
	map_frame.add_child(picture)
	map_frame.move_child(picture,0)
	Design.artwork(picture,Design.Treatment.MAP,8)
	var row:=horizontal(map,12)
	row.custom_minimum_size.y=172
	var margin:=MarginContainer.new()
	margin.add_theme_constant_override("margin_left",16)
	margin.add_theme_constant_override("margin_bottom",12)
	margin.size_flags_vertical=Control.SIZE_SHRINK_END
	margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(margin)
	var info := column(margin)
	info.add_theme_constant_override("separation",4)
	var map_title := label(info,map_name.capitalize(),22,Broadcast.INK)
	map_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var details := horizontal(info,6)
	var mode_chip := PanelContainer.new()
	mode_chip.add_theme_stylebox_override("panel",Broadcast.skin(Color("#26384f"),Color("#3c5573"),4,false))
	details.add_child(mode_chip)
	label(mode_chip,"CS2",10,WHITE)
	label(details,"5v5",11,Broadcast.MUTED)
