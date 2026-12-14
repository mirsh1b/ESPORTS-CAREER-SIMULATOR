extends RefCounted
const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const FaceitPalette = preload("res://scripts/ui_neutral_palette.gd")
const MatchParties = preload("res://scripts/match_party_snapshot.gd")
const RoleDisplay = preload("res://scripts/role_choice.gd")
const MatchFormat = preload("res://scripts/match_score_rules.gd")
const Editorial = preload("res://scripts/profile_editorial.gd")
const RatingV2 = preload("res://scripts/match_rating_v2.gd")
const RatingPanel = preload("res://scripts/rating_performance_ui.gd")

const Art = preload("res://scripts/visual_assets.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const NewsBoard = preload("res://scripts/news_match_scoreboard.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")
const Analysis = preload("res://scripts/profile_match_analysis_ui.gd")
const World = preload("res://scripts/faceit_world.gd")
const Archive = preload("res://scripts/profile_match_archive.gd")
const RankedGrief=preload("res://scripts/ranked_grief.gd")
const ResultBadge=preload("res://scripts/match_result_badge.gd")
const MVPBadge=preload("res://scripts/match_mvp_badge.gd")
const WHITE := Color("#e8e8eb")
const MUTED := FaceitPalette.FACEIT_MUTED
const ORANGE := FaceitPalette.FACEIT_ORANGE
const GREEN := Color("#61d66c")
const RED := Color("#f27479")
static var _bold_font: SystemFont
static var _numeric_font: SystemFont

# Fixed-width digits keep 3- and 4-digit Elo on the same baseline.
static func _number(label: Label,px: int=14) -> void:
	if _numeric_font==null:
		_numeric_font=SystemFont.new()
		_numeric_font.font_names=PackedStringArray(["Consolas","DejaVu Sans Mono","Noto Sans Mono"])
		_numeric_font.font_weight=600
	label.add_theme_font_override("font",_numeric_font)
	label.add_theme_font_size_override("font_size",px)
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

static func _row_height(grid: GridContainer) -> float:
	return float(grid.get_meta("row_height",32.0))

static func _column_width(grid: GridContainer,index: int) -> float:
	var widths: Array=grid.get_meta("column_widths",[106,208,92,190,42,42,42,62,54,68])
	return float(widths[index])

static func _column_flags(index: int) -> int:
	# Leave spare room to the nickname, role and Elo movement, not K/D/A.
	return Control.SIZE_EXPAND_FILL if index in [1,2,3] else Control.SIZE_FILL

static func loc(_ui,ru: String,_en: String) -> String:
	return ru

static func _label(ui,parent: Control,message: String,size: int = 13,tint: Color = WHITE,strong: bool = false) -> Label:
	var label: Label = ui._label(message,size,tint,strong)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

static func _pass(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		if child is Control: _pass(child)

# One identity-preserving resolver for chart points and history rows.
static func history_entry(ui,profile: Dictionary,index: int) -> Dictionary:
	var history: Array=profile.get("history",[])
	if index<0 or index>=history.size() or not history[index] is Dictionary: return {}
	var item: Dictionary=history[index]
	var detail:=item.duplicate()
	var score:=str(item.get("score",""))
	if score.is_empty() and item.has("our_score") and item.has("enemy_score"):
		score="%d:%d"%[int(item["our_score"]),int(item["enemy_score"])]
	detail["score"]=score
	if str(profile.get("id",""))=="you":
		var archive: Array=ui.career.get("match_archive",[])
		var j:=archive.size()-(history.size()-index)
		if j>=0 and j<archive.size() and archive[j] is Dictionary:
			var archived: Dictionary=archive[j]
			var history_id:=str(item.get("profile_match_id",""))
			var archive_id:=str(archived.get("profile_match_id",""))
			var same_id: bool=not history_id.is_empty() and history_id==archive_id
			var compatible_id: bool=history_id.is_empty() or archive_id.is_empty() or same_id
			var compatible_map: bool=str(item.get("map","")).is_empty() or str(archived.get("map","")).is_empty() or str(item["map"])==str(archived["map"])
			var compatible_score: bool=score.is_empty() or str(archived.get("score","")).is_empty() or score==str(archived["score"])
			var same_number: bool=int(archived.get("number",-1))==int(profile.get("matches",0))-(history.size()-1-index)
			var same_stats: bool=int(archived.get("kills",-1))==int(item.get("kills",-2)) and int(archived.get("deaths",-1))==int(item.get("deaths",-2))
			if compatible_id and compatible_map and compatible_score and (same_id or (same_number and same_stats)):
				for key in ["map","score","news_match","profile_match_id","day","delta","started_at","finished_at"]:
					if archived.has(key) and (not detail.has(key) or detail[key]==null or str(detail[key]).is_empty() or (key in ["started_at","finished_at"] and not MatchDate.valid_stamp(detail[key]))):
						detail[key]=archived[key]
	return timed_entry(ui.career,str(profile.get("id","")),detail)

# Resolve only an exact linked archive record (including transferred accounts).
# Do not scan unrelated matches or derive timestamps from scores or duration.
static func timed_entry(c: Dictionary,id: String,entry: Dictionary) -> Dictionary:
	var detail:=entry.duplicate()
	if id.is_empty(): id=str(entry.get("id",""))
	var key:=str(entry.get("profile_match_id",""))
	var card: Dictionary={}
	if not key.is_empty() and not id.is_empty():
		var saved: Variant=c.get("profile_match_archive",{}).get("maps",{}).get(key,{})
		if saved is Dictionary and Archive._matches(saved,Archive.recorded_id(saved,id,entry),entry):
			card=saved
	# Version 2 generated history stores full cards under numeric IDs rather
	# than the regular archive. Use the same identity checks as the report.
	if card.is_empty() and not id.is_empty() and key.is_valid_int():
		var old_archive: Variant=c.get("world_prehistory",{})
		if old_archive is Dictionary and int(old_archive.get("version",0))==2:
			var maps: Variant=old_archive.get("maps",[])
			var index:=int(key)-1
			if maps is Array and index>=0 and index<maps.size() and maps[index] is Dictionary:
				var candidate: Dictionary=maps[index]
				if Archive._matches(candidate,Archive.recorded_id(candidate,id,entry),entry): card=candidate
	if card.is_empty() and not id.is_empty():
		var embedded: Variant=entry.get("news_match",{})
		if embedded is Dictionary and Archive._matches(embedded,Archive.recorded_id(embedded,id,entry),entry): card=embedded
	if card.is_empty() and not id.is_empty() and not key.is_empty(): card=Archive.linked_card(c,id,entry)
	if not card.is_empty():
		card=Archive.party_evidence(c,entry,card)
		var parties:=MatchParties.index(card,card.get("scoreboard",[]),true)
		var party: Dictionary=parties.get(Archive.recorded_id(card,id,entry),{})
		if not party.is_empty(): detail["_history_party"]=party
	var times:=MatchDate.stamps(entry,card)
	for field in ["started_at","finished_at"]:
		detail.erase(field)
		if times.has(field): detail[field]=times[field]
	return detail

# Full-width hit target with the existing thumbnail, result and metrics.
static func wrap(ui,parent: Control,row: HBoxContainer,profile: Dictionary,entry: Dictionary,index: int,minimum_height: float=32.0) -> void:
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
		mark.tooltip_text=MatchParties.tooltip(party,ui.ui_language=="ru")
		b.tooltip_text+="\n"+mark.tooltip_text
	var arrow:=_label(ui,row,"›",18,ORANGE,true)
	arrow.custom_minimum_size.x=12
	arrow.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	arrow.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_pass(margin)
	parent.add_child(b)
	UI.fit_anchored_button(b,margin)

static func _metric(entry: Dictionary,key: String,decimals: int=0) -> String:
	var v: Variant=entry.get(key)
	if not (v is int or v is float) or not is_finite(float(v)): return "—"
	return str(int(v)) if decimals==0 else ("%.1f" if decimals==1 else "%.2f")%float(v)

static func _hero_label(ui,parent: Control,message: String,px: int,tint: Color) -> Label:
	var l := _label(ui,parent,message,px,tint,true)
	l.add_theme_font_size_override("font_size",px)
	if _bold_font==null:
		_bold_font=SystemFont.new()
		_bold_font.font_names=PackedStringArray(["Segoe UI","Noto Sans","DejaVu Sans"])
		_bold_font.font_weight=700
	l.add_theme_font_override("font",_bold_font)
	return l

static func _panel(parent: Control,fill: Color,edge: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",UI.surface(fill,edge,7))
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",4)
	panel.add_child(body)
	return body

# Keep award animations, but reserve horizontal space instead of adding
# a second line to a single player and stretching the entire scoreboard.
static func _inline_award(button: Button,award: String,ru: bool) -> void:
	if award.is_empty(): return
	var badge:=MVPBadge.make(button,award,ru)
	var width:=badge.get_combined_minimum_size().x
	var height:=badge.get_combined_minimum_size().y
	for state in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
		var original:=button.get_theme_stylebox(state)
		var skin:=original.duplicate() as StyleBox
		skin.content_margin_right=maxf(skin.get_content_margin(SIDE_RIGHT),width+10.0)
		button.add_theme_stylebox_override(state,skin)
	badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	badge.offset_left=-width-5.0
	badge.offset_right=-5.0
	badge.offset_top=-height*0.5
	badge.offset_bottom=height*0.5
	button.tooltip_text+=" · "+MVPBadge.description(award,ru)
	button.set_meta("match_award",award)

static func _cell(ui,grid: GridContainer,message: String,width: int,tint: Color,fill: Color,strong: bool=false) -> Label:
	var l := _label(ui,grid,message,14,tint,strong)
	l.add_theme_font_size_override("font_size",14)
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.tooltip_text=message
	var column:=posmod(grid.get_child_count()-1,10)
	l.custom_minimum_size=Vector2(_column_width(grid,column),_row_height(grid))
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal=_column_flags(column)
	l.size_flags_vertical=Control.SIZE_FILL
	if column>=4: _number(l,14)
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.content_margin_left=8 if width==0 else 2
	style.content_margin_right=2
	l.add_theme_stylebox_override("normal",style)
	l.mouse_filter=Control.MOUSE_FILTER_STOP
	return l

static func _date_line(ui,card: Dictionary,entry: Dictionary) -> String:
	return MatchDate.description(entry,ui.ui_language=="ru",card)

static func _name_link(ui,window: Node,grid: GridContainer,p: Dictionary,selected: bool,ink: Color,fill: Color) -> Button:
	var b := Button.new()
	b.name="ProfileMatchNickname_%d"%grid.get_child_count()
	b.text=("▸ " if selected else "")+str(p.get("name",p["id"]))
	b.tooltip_text="Открыть профиль: "+str(p.get("name",p["id"]))
	var mark:=RankedGrief.label(p,ui.ui_language=="ru")
	if not mark.is_empty():
		b.text+="  ·  !"
		b.tooltip_text+="\n"+mark+"\n"+RankedGrief.tooltip(p,ui.ui_language=="ru")
		b.set_meta("grief_target",str(p["grief_target"]))
	b.set_meta("profile_id",str(p["id"]))
	b.set_meta("selected",selected)
	b.custom_minimum_size=Vector2(_column_width(grid,1),_row_height(grid))
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.size_flags_vertical=Control.SIZE_FILL
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text=true
	# Reuse the same persistent FACEIT account identity used by profiles,
	# friends and chat so each player keeps one recognizable portrait.
	b.icon=Art.account_avatar(ui.career,str(p["id"]))
	b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.expand_icon=true
	b.add_theme_constant_override("icon_max_width",clampi(roundi(_row_height(grid)-6.0),22,34))
	b.add_theme_constant_override("h_separation",8)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",14)
	b.add_theme_color_override("font_color",RED if not mark.is_empty() else ink)
	b.add_theme_color_override("font_hover_color",ORANGE)
	b.add_theme_stylebox_override("normal",UI.surface(fill,fill,3))
	b.add_theme_stylebox_override("hover",UI.surface(Color("#473025"),ORANGE,3))
	b.add_theme_stylebox_override("pressed",UI.surface(Color("#54351e"),ORANGE,3))
	b.pressed.connect(_open_match_player.bind(ui,window,p))
	grid.add_child(b)
	return b

static func _elo_cell(ui,window: Node,grid: GridContainer,p: Dictionary,fill: Color,ink: Color) -> void:
	var data := NewsBoard.rating(ui.career,p)
	var elo := int(data["elo"])
	var cell := Button.new()
	cell.name="ProfileMatchElo_%d"%grid.get_child_count()
	cell.custom_minimum_size=Vector2(_column_width(grid,0),_row_height(grid))
	cell.size_flags_horizontal=Control.SIZE_FILL
	cell.size_flags_vertical=Control.SIZE_FILL
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	cell.add_theme_stylebox_override("normal",style)
	cell.add_theme_stylebox_override("hover",UI.surface(Color("#473025"),ORANGE,3))
	cell.add_theme_stylebox_override("pressed",UI.surface(Color("#54351e"),ORANGE,3))
	cell.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	cell.pressed.connect(_open_match_player.bind(ui,window,p))
	grid.add_child(cell)
	var row := HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",5)
	cell.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if elo>0:
		var badge:=Badge.make(elo,ui.ui_language=="ru",25.0)
		badge.custom_minimum_size=Vector2(25,25)
		badge.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		row.add_child(badge)
	else:
		var empty := Control.new()
		empty.custom_minimum_size=Vector2(25,25)
		row.add_child(empty)
	var current := bool(data["current"])
	var value := _label(ui,row,str(elo)+("*" if current else "") if elo>0 else "—",14,ink,true)
	_number(value)
	value.custom_minimum_size.x=62
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	value.size_flags_vertical=Control.SIZE_FILL
	cell.tooltip_text="Текущий Elo: рейтинг на дату матча не сохранён" if current else "ELO перед матчем или сохранённый рейтинг" if elo>0 else "ELO не сохранён"
	cell.tooltip_text+="\n"+"Открыть профиль"
	_pass(row)

static func _table(ui,window: Node,parent: Control,board: Array,side: int,id: String,rounds: int,caption: String,score: int,tint: Color,mvp: String="",other: int=-1,party_info: Dictionary={},archive_skin: bool=false) -> void:
	var team := board.filter(func(p): return int(p.get("team",-1))==side)
	var team_ink:=ResultBadge.tint(ResultBadge.outcome(score,other)) if other>=0 else tint
	var box := _panel(parent,Color("#14191f") if archive_skin else Color("#101c2c"),team_ink.darkened(0.60))
	box.add_theme_constant_override("separation",8 if archive_skin else 4)
	var skin: StyleBoxFlat=box.get_parent().get_theme_stylebox("panel").duplicate()
	skin.border_width_left=3
	skin.content_margin_top=5
	skin.content_margin_bottom=5
	skin.border_color=team_ink.darkened(0.35)
	if archive_skin:
		skin.set_corner_radius_all(10)
		skin.set_border_width_all(1)
		skin.border_width_left=3
		skin.content_margin_left=12
		skin.content_margin_right=12
		skin.content_margin_top=8
		skin.content_margin_bottom=8
	box.get_parent().add_theme_stylebox_override("panel",skin)
	var head := HBoxContainer.new()
	if archive_skin: head.add_theme_constant_override("separation",10)
	box.add_child(head)
	var title := _hero_label(ui,head,caption,18,team_ink)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	ResultBadge.make(head,score,other,ui.ui_language=="ru")
	_hero_label(ui,head,str(score),20,ResultBadge.tint(ResultBadge.outcome(score,other)) if other>=0 else tint)
	var grid := GridContainer.new()
	grid.name="ProfileMatchTeam%d"%side
	grid.columns=10
	grid.add_theme_constant_override("h_separation",1)
	grid.add_theme_constant_override("v_separation",2)
	var viewport: Vector2=ui.get_viewport_rect().size
	var compact:=viewport.x<1100.0
	grid.set_meta("column_widths",[98,158,84,184,34,34,34,52,48,57] if compact else [106,218,100,212,44,44,44,66,60,74])
	var row_height := clampf(floorf((minf(1000.0,viewport.y-54.0)-270.0)/10.0),28.0,64.0)
	grid.set_meta("row_height",clampf(roundf(viewport.y*0.042),32.0,40.0) if archive_skin else row_height)
	grid.set_meta("archive_skin",archive_skin)
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_child(grid)
	var note := MatchParties.team_note(board,side,party_info,ui.ui_language=="ru")
	if not note.is_empty(): _label(ui,box,note,12,MUTED,true)
	var state := {"key":"kills","descending":true}
	_fill_table(ui,window,grid,team,id,rounds,state,mvp,party_info)

static func _fill_table(ui,window: Node,grid: GridContainer,team: Array,id: String,rounds: int,state: Dictionary,mvp: String,party_info: Dictionary={}) -> void:
	if not is_instance_valid(grid) or not is_instance_valid(window): return
	Analysis.clear(grid)
	var archive_skin := bool(grid.get_meta("archive_skin",false))
	var headings := ["LVL / ELO","Игрок","Роль","ELO ДО → ПОСЛЕ","K","D","A","ADR","HS%","Rating"]
	var keys := ["elo","name","role","delta","kills","deaths","assists","adr","hs","rating"]
	for i in range(headings.size()):
		var key: String=keys[i]
		var button := Button.new()
		button.name="ProfileMatchSort_"+key
		button.text=headings[i]+(" ↓" if state["descending"] else " ↑") if state["key"]==key else headings[i]
		button.custom_minimum_size=Vector2(_column_width(grid,i),29)
		button.size_flags_horizontal=_column_flags(i)
		button.clip_text=true
		button.add_theme_font_size_override("font_size",12)
		button.add_theme_color_override("font_color",ORANGE if state["key"]==key else MUTED)
		var header_fill := Color("#1c242c") if archive_skin else Color("#1b2c3e")
		var header_stroke := Color("#2a333d") if archive_skin else Color("#3b5269")
		var head_skin := UI.surface(Color("#38281f") if state["key"]==key else header_fill,ORANGE if state["key"]==key else header_stroke,4)
		head_skin.border_width_bottom=2
		button.add_theme_stylebox_override("normal",head_skin)
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button.tooltip_text="Сортировать: "+headings[i]
		button.pressed.connect(func():
			state["descending"]=not state["descending"] if state["key"]==key else key not in ["name","role"]
			state["key"]=key
			_fill_table.call_deferred(ui,window,grid,team,id,rounds,state,mvp,party_info))
		grid.add_child(button)
	var sorted := Analysis.sorted(ui,team,state["key"],state["descending"],rounds)
	var team_best := MVPBadge.team_mvp(team,mvp) if rounds>0 else ""
	for i in range(sorted.size()):
		var p: Dictionary=sorted[i]
		var selected := str(p["id"])==id
		var ink := ORANGE if selected else WHITE
		var award := MVPBadge.kind(str(p["id"]),mvp if rounds>0 else "",team_best)
		var fill := Color("#3d271b") if selected else Color("#152438") if i%2==0 else Color("#101c2c")
		if archive_skin:
			fill=Color("#39291e") if selected else Color("#1b222a") if i%2==0 else Color("#171d24")
		if not selected and not award.is_empty():
			fill=fill.lerp(Color("#554020") if award=="MVP" else Color("#263b4e"),0.40)
		_elo_cell(ui,window,grid,p,fill,ink)
		var nick := _name_link(ui,window,grid,p,selected,ink,fill)
		var party: Dictionary=party_info.get(str(p["id"]),{})
		nick.text=MatchParties.prefix(party)+nick.text
		MatchParties.decorate(nick,party,ui.ui_language=="ru")
		var grief:=RankedGrief.label(p,ui.ui_language=="ru")
		if selected or not grief.is_empty():
			nick.add_theme_color_override("font_color",RED if not grief.is_empty() else ink)
		_inline_award(nick,award,ui.ui_language=="ru")
		ClubBadge.attach_recorded(ui,nick,p)
		var role := RoleDisplay.recorded(p)
		var role_cell := _cell(ui,grid,role,72,RoleDisplay.ink(role),fill,true)
		role_cell.name="ProfileMatchRole_%d"%i
		role_cell.tooltip_text=RoleDisplay.hint(role,ui.ui_language=="ru")
		var d: Variant=Analysis.delta(p)
		var before: Variant=p.get("elo_before")
		var after: Variant=p.get("elo_after")
		var transition := "%s → %s"%[str(int(before)) if Analysis.number(before) else "—",str(int(after)) if Analysis.number(after) else "—"]
		var tile := PanelContainer.new()
		tile.custom_minimum_size=Vector2(_column_width(grid,3),_row_height(grid))
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical=Control.SIZE_FILL
		var tile_skin:=UI.surface(fill,fill,3)
		tile_skin.content_margin_top=0
		tile_skin.content_margin_bottom=0
		tile.add_theme_stylebox_override("panel",tile_skin)
		grid.add_child(tile)
		var movement := HBoxContainer.new()
		movement.alignment=BoxContainer.ALIGNMENT_CENTER
		movement.add_theme_constant_override("separation",4)
		movement.size_flags_vertical=Control.SIZE_FILL
		tile.add_child(movement)
		var old_elo:=_label(ui,movement,str(int(before)) if Analysis.number(before) else "—",14,MUTED)
		_number(old_elo)
		old_elo.custom_minimum_size.x=54
		old_elo.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		old_elo.size_flags_vertical=Control.SIZE_FILL
		var arrow:=_label(ui,movement,"→",14,MUTED)
		arrow.custom_minimum_size.x=16
		arrow.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		arrow.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var new_elo:=_label(ui,movement,str(int(after)) if Analysis.number(after) else "—",14,WHITE,true)
		_number(new_elo)
		new_elo.custom_minimum_size.x=54
		new_elo.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		new_elo.size_flags_vertical=Control.SIZE_FILL
		var delta_ink := Analysis.delta_color(d)
		var chip := PanelContainer.new()
		chip.custom_minimum_size=Vector2(45,24)
		chip.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var chip_skin:=UI.surface(Color("#172333").lerp(delta_ink,0.18),delta_ink.darkened(0.35),5)
		chip_skin.content_margin_top=1
		chip_skin.content_margin_bottom=1
		chip_skin.content_margin_left=3
		chip_skin.content_margin_right=3
		chip.add_theme_stylebox_override("panel",chip_skin)
		movement.add_child(chip)
		var change := _label(ui,chip,Analysis.signed(d),14,delta_ink,true)
		_number(change)
		change.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		tile.tooltip_text=transition+"  ("+Analysis.signed(d)+")"
		for key in ["kills","deaths","assists"]: _cell(ui,grid,_metric(p,key),42,ink,fill,selected)
		_cell(ui,grid,"%.1f"%(float(p["damage"])/rounds) if _metric(p,"damage")!="—" and rounds>0 else "—",64,ink,fill)
		_cell(ui,grid,"%.0f%%"%(100.0*float(p["headshots"])/float(p["kills"])) if _metric(p,"headshots")!="—" and _metric(p,"kills")!="—" and int(p["kills"])>0 else "—",58,ink,fill)
		var rating_tint := ink
		if _metric(p,"rating",2)!="—":
			var value := float(p["rating"])
			rating_tint=Editorial.WIN if value>=1.15 else Editorial.LOSS if value<0.85 else ink
		if award=="MVP": rating_tint=MVPBadge.GOLD
		elif award=="TEAM MVP": rating_tint=MVPBadge.SILVER
		var rating_fill:=fill.lerp(rating_tint,0.12) if rating_tint!=ink else fill
		_cell(ui,grid,_metric(p,"rating",2),66,rating_tint,rating_fill,true)

static func _open_match_player(ui,window: Node,p: Dictionary) -> void:
	if not is_instance_valid(window): return
	var id := str(p["id"])
	var context := NewsBoard.archive_context(ui,window)
	var current := NewsBoard.current_archive_profile(ui.career,p,context)
	if not window is Window:
		if current.is_empty():
			NewsBoard._archive_player(ui,p,NewsBoard.rating(ui.career,p))
			return
		if ui.match_busy or ui.activity_busy or ui.planner_running or ui.dm_waiting: return
		ui.remove_meta("faceit_archive_view")
		ui._open_profile(id,"FACEIT")
		return
	if not window.visible: return
	if not ui.match_busy and not ui.activity_busy and not ui.planner_running and not ui.dm_waiting and not current.is_empty():
		context=context.duplicate(false)
		context["target"]=id
		ui.set_meta("profile_match_return",context)
	NewsBoard._open_player(ui,window,p)

static func return_to_match(ui) -> bool:
	if not ui.has_meta("profile_match_return"): return false
	var context: Dictionary=ui.get_meta("profile_match_return")
	ui.remove_meta("profile_match_return")
	if context.get("target","")!=ui.profile_id: return false
	var origin: Dictionary=context["profile"]
	ui._open_profile(str(origin["id"]),str(context["tab"]))
	if is_instance_valid(ui.page_scroll): ui.page_scroll.set_deferred("scroll_vertical",int(context["scroll"]))
	open.call_deferred(ui,origin,context["entry"],context["card"])
	return true

static func _summary_metric(ui,parent: Control,title: String,value: String,tint: Color=WHITE) -> void:
	var box:=_panel(parent,Color("#172538").lerp(tint,0.05),Color("#30465e").lerp(tint,0.25))
	box.add_theme_constant_override("separation",1)
	var skin: StyleBoxFlat=box.get_parent().get_theme_stylebox("panel").duplicate()
	skin.border_width_top=2
	skin.border_color=tint.darkened(0.42)
	box.get_parent().add_theme_stylebox_override("panel",skin)
	box.get_parent().size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var caption:=_label(ui,box,title,11,MUTED,true)
	caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var amount:=_hero_label(ui,box,value,22,tint)
	amount.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	amount.tooltip_text=value
	amount.mouse_filter=Control.MOUSE_FILTER_PASS

static func open(ui,profile: Dictionary,entry: Dictionary,frozen: Dictionary={}) -> void:
	if frozen.is_empty() and ui.faceit_workspace and not ui.match_busy and not ui.activity_busy and not ui.planner_running and not ui.dm_waiting and not ui.role_selecting:
		var archived := Archive.resolve(ui.career,str(profile["id"]),entry)
		if not archived.is_empty():
			ui.set_meta("faceit_archive_view",{"profile":profile.duplicate(false),"entry":entry.duplicate(true),"card":archived,"scroll":ui.page_scroll.scroll_vertical,"tab":ui.profile_tab,"view":ui.get_meta("ProfileFACEITView",0),"return_page":"STATS" if ui.active_page=="STATS" else "PROFILE"})
			ui._show_page("FACEIT")
			return
	var role_dialog := ui.get_node_or_null("PlayerRoleChoice") as Window
	if is_instance_valid(role_dialog) and role_dialog.visible: return
	var old: Node=ui.get_node_or_null("ProfileMatchDetails")
	if is_instance_valid(old):
		if not old.is_queued_for_deletion(): return
		ui.remove_child(old)
	var id := str(profile["id"])
	var card := Archive.resolve(ui.career,id,entry) if frozen.is_empty() else frozen
	var window := Window.new()
	window.name="ProfileMatchDetails"
	window.set_meta("return_context",{"profile":{"id":id,"name":str(profile.get("name",id))},"entry":entry.duplicate(true),"card":card.duplicate(true),"tab":str(ui.profile_tab),"scroll":ui.page_scroll.scroll_vertical if is_instance_valid(ui.page_scroll) else 0})
	id=Archive.recorded_id(card,id,entry)
	window.title="FACEIT · Статистика матча"
	window.transient=true
	window.exclusive=true
	window.visible=false
	var close_window := func():
		window.hide()
		window.queue_free()
	window.close_requested.connect(close_window)
	window.window_input.connect(func(event: InputEvent):
		if event.is_action_pressed("ui_cancel"): close_window.call())
	var theme: Theme=ui.theme.duplicate() as Theme if ui.faceit_workspace and ui.theme!=null else Theme.new()
	for key in ["embedded_border","embedded_unfocused_border"]:
		var original := ThemeDB.get_default_theme().get_stylebox(key,"Window") as StyleBoxFlat
		if original!=null:
			var frame := original.duplicate() as StyleBoxFlat
			frame.bg_color=FaceitPalette.FACEIT_RAISED
			frame.border_color=FaceitPalette.FACEIT_LINE
			theme.set_stylebox(key,"Window",frame)
	theme.set_color("title_color","Window",WHITE)
	FaceitPalette.finish_faceit_theme(theme)
	window.theme=theme
	ui.add_child(window)
	var background := PanelContainer.new()
	background.add_theme_stylebox_override("panel",UI.surface(Color("#0c1726"),Color("#2e4965"),5))
	window.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation",6)
	background.add_child(outer)
	# Pin the match summary and navigation; only the selected view may
	# scroll on exceptionally small displays or long historical records.
	var header:=VBoxContainer.new()
	header.name="ProfileMatchPinnedHeader"
	header.add_theme_constant_override("separation",4)
	outer.add_child(header)
	var navigation_row:=HBoxContainer.new()
	navigation_row.add_theme_constant_override("separation",6)
	outer.add_child(navigation_row)
	var nav:=HFlowContainer.new()
	nav.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	nav.name="ProfileMatchNavigation"
	nav.add_theme_constant_override("h_separation",4)
	nav.add_theme_constant_override("v_separation",3)
	navigation_row.add_child(nav)
	var scroll := ScrollContainer.new()
	scroll.name="ProfileMatchScroll"
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	outer.add_child(scroll)
	var body := VBoxContainer.new()
	body.name="ProfileMatchActiveView"
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",5)
	scroll.add_child(body)
	var side := 0
	var score := str(entry.get("score",""))
	var own := -1
	var opponent := -1
	if not card.is_empty():
		for p in card["scoreboard"]:
			if str(p["id"])==id: side=int(p["team"]); break
		own=int(card["our_score"] if side==0 else card["enemy_score"])
		opponent=int(card["enemy_score"] if side==0 else card["our_score"])
		score="%d:%d"%[own,opponent]
	else:
		var parts := score.split(":")
		if parts.size()==2 and parts[0].is_valid_int() and parts[1].is_valid_int():
			own=int(parts[0]); opponent=int(parts[1])
	var known := own>=0 and opponent>=0
	var draw := known and own==opponent
	var won := own>opponent if known else bool(entry.get("won",false))
	var result_known := known or entry.has("won")
	var outcome := "НИЧЬЯ" if draw else ("ПОБЕДА" if won else "ПОРАЖЕНИЕ") if result_known else "РЕЗУЛЬТАТ"
	var tint := MUTED if draw or not result_known else GREEN if won else RED
	var map_name := str(entry.get("map",card.get("map","")))
	var banner := _panel(header,Color("#191c21"),Color("#65402b"))
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation",9)
	banner.add_child(hero)
	if not map_name.is_empty():
		var art := Art.view(Art.map_art(map_name),Vector2(130,58))
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		hero.add_child(art)
	var summary := VBoxContainer.new()
	summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hero.add_child(summary)
	summary.add_theme_constant_override("separation",0)
	var headline:=_hero_label(ui,summary,map_name.to_upper()+"  ·  "+outcome+"  ·  "+MatchFormat.label(MatchFormat.version_of(card if not card.is_empty() else entry)),13,tint)
	headline.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var score_label := _hero_label(ui,summary,score if not score.is_empty() else "—",30,WHITE)
	score_label.name="ProfileMatchScore"
	var date_label := _label(ui,summary,_date_line(ui,card,entry),12,Color("#b9c9d4"))
	date_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	date_label.tooltip_text=date_label.text
	date_label.name="ProfileMatchDate"
	var duration:=MatchDate.duration_text(entry,ui.ui_language=="ru",card)
	if not duration.is_empty():
		var length_label:=_label(ui,summary,("Длительность: " if ui.ui_language=="ru" else "Duration: ")+duration,11,MUTED)
		length_label.name="ProfileMatchDuration"
	var rating_row: Dictionary=entry.duplicate()
	for player in card.get("scoreboard",[]):
		if str(player["id"])==id: rating_row.merge(player,true);break
	if not rating_row.has("name"): rating_row["name"]=str(profile.get("name",id))
	var count:=RatingPanel.round_count(rating_row,maxi(0,own+opponent))
	var parts:=RatingPanel.evidence(rating_row,count)
	var best_player:=RatingPanel.best_recorded(card)
	var quick:=HBoxContainer.new()
	quick.add_theme_constant_override("separation",4)
	quick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hero.add_child(quick)
	var rate:=_metric(rating_row,"rating",2)
	_summary_metric(ui,quick,"RATING",rate,Editorial.WIN if rate!="—" and float(rate)>=1.15 else Editorial.LOSS if rate!="—" and float(rate)<0.85 else WHITE)
	_summary_metric(ui,quick,"K / D / A","%s / %s / %s"%[_metric(rating_row,"kills"),_metric(rating_row,"deaths"),_metric(rating_row,"assists")])
	var delta: Variant=Analysis.delta(rating_row)
	_summary_metric(ui,quick,"Δ ELO",Analysis.signed(delta),Analysis.delta_color(delta))
	var group:=ButtonGroup.new()
	var best:=best_player
	var rounds:=maxi(0,own+opponent)
	var party_info:=MatchParties.index(card,card.get("scoreboard",[]),ui.ui_language=="ru")
	var show_view:=func(key: String):
		for tab_button in group.get_buttons():
			tab_button.set_pressed_no_signal(str(tab_button.name)=="ProfileMatchView_"+key)
		Analysis.clear(body)
		match key:
			"TABLE":
				if card.is_empty():
					var legacy:=_panel(body,Color("#101c2c"),Color("#2e4965"))
					var note:=_label(ui,legacy,"В старом сохранении есть только личная статистика. Полное табло недоступно.",13,MUTED)
					note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
					var details:=GridContainer.new()
					details.columns=4
					legacy.add_child(details)
					for field in ["kills","deaths","assists","headshots","damage","rounds","elo_delta"]:
						_label(ui,details,ui._t(field.to_upper()),12,MUTED)
						_label(ui,details,_metric(entry,field),14)
				else:
					_table(ui,window,body,card["scoreboard"],side,id,rounds,"КОМАНДА ИГРОКА",own,ORANGE,str(best.get("id","")),opponent,party_info)
					_table(ui,window,body,card["scoreboard"],1-side,id,rounds,"СОПЕРНИКИ",opponent,GREEN if opponent>own else MUTED,str(best.get("id","")),own,party_info)
			"RATING":
				RatingPanel.build(body,rating_row,parts,count,ui.ui_language=="ru",str(best.get("id",""))==id,Art.view(Art.account_avatar(ui.career,id),Vector2(40,40)))
			"COMPARE": Analysis.comparison(ui,body,card["scoreboard"],id,rounds)
			"ROUNDS": Analysis.rounds_view(ui,body,card,side)
			"ELO": Analysis.elo_history(ui,body,card["scoreboard"],id)
		FaceitPalette.faceit_controls(body)
		scroll.scroll_vertical=0
		scroll.scroll_horizontal=0
	var tabs: Array=[["TABLE","Таблица"],["RATING","Отчёт Rating"]]
	if not card.is_empty():
		tabs.append_array([["ROUNDS","Раунды"],["COMPARE","Сравнение"],["ELO","ELO · 20 матчей"]])
	for tab in tabs:
		var key: String=tab[0]
		var button:=Button.new()
		button.text=tab[1]
		button.custom_minimum_size=Vector2(134 if key=="ELO" else 104,30)
		button.add_theme_font_size_override("font_size",13)
		button.add_theme_stylebox_override("normal",UI.surface(Color("#20354b"),Color("#2e4965"),4))
		button.add_theme_stylebox_override("hover",UI.surface(Color("#38271e"),ORANGE,4))
		button.add_theme_stylebox_override("pressed",UI.surface(Color("#422818"),ORANGE,4))
		button.add_theme_stylebox_override("hover_pressed",UI.surface(Color("#422818"),ORANGE,4))
		button.add_theme_color_override("font_pressed_color",ORANGE)
		button.pressed.connect(func(): show_view.call(key))
		button.name="ProfileMatchView_"+key
		button.toggle_mode=true
		button.button_group=group
		button.set_pressed_no_signal(key=="TABLE")
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		nav.add_child(button)
	if not best.is_empty():
		var award_header := HBoxContainer.new()
		award_header.add_theme_constant_override("separation",6)
		award_header.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		nav.add_child(award_header)
		MVPBadge.make(award_header,"MVP",ui.ui_language=="ru")
		var star:=_label(ui,award_header,"%s · %.2f"%[best.get("name",best["id"]),float(best["rating"])],13,MVPBadge.GOLD,true)
		star.name="ProfileMatchMVP"
		star.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		star.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		star.custom_minimum_size.x=92
		star.tooltip_text=star.text
	show_view.call("TABLE")
	var close: Button=ui._button("Закрыть",close_window,true)
	close.name="ProfileMatchClose"
	close.custom_minimum_size=Vector2(106,30)
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	close.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	close.add_theme_stylebox_override("normal",UI.surface(Color("#e84e00"),ORANGE,5))
	close.add_theme_stylebox_override("hover",UI.surface(ORANGE,Color("#ffac72"),5))
	close.add_theme_color_override("font_color",Color.WHITE)
	close.add_theme_color_override("font_hover_color",Color.WHITE)
	navigation_row.add_child(close)
	var viewport: Vector2=ui.get_viewport_rect().size
	FaceitPalette.faceit_controls(background)
	background.modulate.a=0.0
	window.popup_centered(Vector2i(maxi(1,mini(1640,int(viewport.x)-32)),maxi(1,mini(1000,int(viewport.y)-54))))
	var reveal := background.create_tween()
	reveal.tween_property(background,"modulate:a",1.0,0.19).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

# Read-only archived match page: never touches the player's live room or result.
static func _archive_tab_skin(button: Button,selected: bool) -> void:
	var fill := Color("#37271d") if selected else Color("#1a2129")
	var stroke := ORANGE if selected else Color("#303943")
	var skin := UI.surface(fill,stroke,7)
	skin.border_width_bottom=2 if selected else 1
	button.add_theme_stylebox_override("normal",skin)
	button.add_theme_stylebox_override("hover",UI.surface(fill.lightened(0.09),ORANGE,7))
	button.add_theme_color_override("font_color",ORANGE if selected else WHITE)


static func _archive_hero(ui,head: VBoxContainer,card: Dictionary,entry: Dictionary,own: int,other: int) -> void:
	var viewport: Vector2=ui.get_viewport_rect().size
	var compact := viewport.x<1130.0
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation",12 if compact else 20)
	head.add_child(hero)
	var map_name:=str(card.get("map",""))
	var artwork:=Art.view(Art.map_art(map_name),Vector2(112,76) if compact else Vector2(224,112))
	artwork.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	artwork.clip_contents=true
	artwork.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	hero.add_child(artwork)
	var info:=VBoxContainer.new()
	info.add_theme_constant_override("separation",4)
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	hero.add_child(info)
	var map_title:=_hero_label(ui,info,map_name.to_upper(),26 if compact else 35,WHITE)
	map_title.clip_text=true
	map_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_label(ui,info,_date_line(ui,card,entry),13,MUTED)
	_label(ui,info,"MATCH #"+str(entry.get("profile_match_id",entry.get("prehistory_id","—"))),12,MUTED,true)
	var score_card:=_panel(hero,Color("#181e25"),Color("#343e49"))
	var frame:=score_card.get_parent() as PanelContainer
	frame.size_flags_horizontal=Control.SIZE_SHRINK_END
	frame.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	frame.custom_minimum_size.x=124 if compact else 180
	var score:=HBoxContainer.new()
	score.alignment=BoxContainer.ALIGNMENT_CENTER
	score.add_theme_constant_override("separation",8)
	score_card.add_child(score)
	var result_tint:=ResultBadge.tint(ResultBadge.outcome(own,other))
	_hero_label(ui,score,str(own),31 if compact else 44,result_tint)
	_hero_label(ui,score,":",22 if compact else 28,MUTED)
	_hero_label(ui,score,str(other),31 if compact else 44,WHITE)
	ResultBadge.make(score_card,own,other,ui.ui_language=="ru")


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
	var head:=_panel(parent,Color("#1b2027"),Color("#3a424c"))
	head.add_theme_constant_override("separation",10)
	var hero_skin: StyleBoxFlat=head.get_parent().get_theme_stylebox("panel").duplicate()
	hero_skin.set_corner_radius_all(11)
	hero_skin.content_margin_left=14
	hero_skin.content_margin_right=14
	hero_skin.content_margin_top=10
	hero_skin.content_margin_bottom=12
	head.get_parent().add_theme_stylebox_override("panel",hero_skin)
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",12)
	head.add_child(line)
	var return_stats:=str(context.get("return_page","PROFILE"))=="STATS"
	var back: Button=ui._button("← К статистике" if return_stats else "← Назад к профилю",func():
		ui.remove_meta("faceit_archive_view")
		if return_stats:
			ui._show_page("STATS")
		else:
			ui._open_profile(str(profile["id"]),str(context["tab"]))
			ui.set_meta("ProfileFACEITView",context["view"])
			ui._show_page("PROFILE")
		ui.page_scroll.set_deferred("scroll_vertical",int(context["scroll"])),false)
	var kicker:=_hero_label(ui,line,"FACEIT  /  ЗАВЕРШЁННЫЙ МАТЧ",13,ORANGE)
	kicker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_child(back)
	_archive_hero(ui,head,card,entry,own,other)
	var nav:=HBoxContainer.new()
	nav.add_theme_constant_override("separation",6)
	parent.add_child(nav)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",10)
	parent.add_child(body)
	var tab_buttons: Dictionary={}
	var best:=RatingPanel.best_recorded(card)
	var party_info:=MatchParties.index(card,card.get("scoreboard",[]),ui.ui_language=="ru")
	var show:=func(key: String):
		Analysis.clear(body)
		for tab_key in tab_buttons:
			_archive_tab_skin(tab_buttons[tab_key],tab_key==key)
		match key:
			"TABLE":
				_table(ui,parent,body,card["scoreboard"],side,id,own+other,"КОМАНДА ИГРОКА",own,ORANGE,str(best.get("id","")),other,party_info,true)
				_table(ui,parent,body,card["scoreboard"],1-side,id,own+other,"СОПЕРНИКИ",other,MUTED,str(best.get("id","")),own,party_info,true)
			"ROUNDS": Analysis.rounds_view(ui,body,card,side)
			"COMPARE": Analysis.comparison(ui,body,card["scoreboard"],id,own+other)
			"ELO": Analysis.elo_history(ui,body,card["scoreboard"],id)
	for tab in [["TABLE","Таблица"],["ROUNDS","Раунды"],["COMPARE","Сравнение"],["ELO","ELO"]]:
		var key: String=tab[0]
		var tab_button: Button=ui._button(str(tab[1]),func(): show.call(key),false)
		tab_button.custom_minimum_size=Vector2(88,34)
		nav.add_child(tab_button)
		tab_buttons[key]=tab_button
	show.call("TABLE")
