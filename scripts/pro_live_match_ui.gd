extends RefCounted
const ClubBadge = preload("res://scripts/professional_club_badge.gd")

const ClubNames = preload("res://scripts/game_data.gd")

const RU = preload("res://scripts/interface/ru.gd").RU
const Art = preload("res://scripts/visual_assets.gd")
const Format = preload("res://scripts/match_score_rules.gd")

const BG := Color("#090f18")
const SURFACE := Color("#111c29")
const SURFACE_ALT := Color("#172536")
const ROW_A := Color("#162535")
const ROW_B := Color("#1e3348")
const LINE := Color("#2a4054")
const INK := Color("#f1f5fb")
const MUTED := Color("#91a4b8")
const FAINT := Color("#6f8398")
const HOME := Color("#ff9a62")
const AWAY := Color("#83b7f2")
const CT_SIDE := Color("#69c8e8")
const T_SIDE := Color("#ff8b45")
const LIVE_RED := Color("#f06464")
const GREEN := Color("#8bd6a7")

static var _bold_font: SystemFont

static func build(ui,parent: Control,session: Dictionary,stage: String="LIVE") -> void:
	_render(ui,parent,session,stage)

static func refresh(ui,parent: Control,session: Dictionary,stage: String="LIVE") -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	_render(ui,parent,session,stage)

static func _font_bold() -> SystemFont:
	if _bold_font==null:
		_bold_font=SystemFont.new()
		_bold_font.font_names=PackedStringArray(["Segoe UI","Noto Sans","DejaVu Sans"])
		_bold_font.font_weight=700
	return _bold_font

static func _label(ui,parent: Control,value: String,size: int,color: Color=INK,strong: bool=false) -> Label:
	var label:=Label.new()
	label.text=value
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	if strong: label.add_theme_font_override("font",_font_bold())
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	# Ellipsis gives labels zero minimum width. Preserve intrinsic widths for
	# inline badges, the HLTV masthead, score separator and round details.
	if not (parent is HBoxContainer or parent is PanelContainer):
		label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return label

static func _skin(fill: Color,tint: Color=LINE,radius: int=8,accented: bool=false) -> StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=Color(tint.r,tint.g,tint.b,0.62 if accented else 0.34)
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(0)
	if accented:
		style.border_width_left=3
		style.shadow_color=Color(tint.r,tint.g,tint.b,0.10)
		style.shadow_size=5
		style.shadow_offset=Vector2(0,2)
	return style

static func _card(parent: Control,fill: Color=SURFACE,tint: Color=LINE,accented: bool=false,padding: int=9) -> VBoxContainer:
	var frame:=PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",_skin(fill,tint,9,accented))
	parent.add_child(frame)
	var margin:=MarginContainer.new()
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,padding)
	frame.add_child(margin)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",6)
	margin.add_child(body)
	return body

static func _h(parent: Control,gap: int=6) -> HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",gap)
	parent.add_child(row)
	return row

static func _v(parent: Control,gap: int=3) -> VBoxContainer:
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",gap)
	parent.add_child(box)
	return box

static func _line(parent: Control,color: Color=LINE) -> void:
	var rule:=ColorRect.new()
	rule.color=color
	rule.custom_minimum_size=Vector2(0,1)
	rule.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(rule)

static func _pill(parent: Control,text: String,tint: Color,fill: Color=Color("#1c2a38"),size: int=10) -> PanelContainer:
	var panel:=PanelContainer.new()
	var pill_style:=_skin(fill,tint,5,false)
	pill_style.set_content_margin_all(4)
	panel.add_theme_stylebox_override("panel",pill_style)
	parent.add_child(panel)
	var label:=_label(null,panel,text,size,tint,true)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size=Vector2(0,20)
	panel.add_child(label)
	return panel

static func _avatar(parent: Control,id: String,tint: Color,size: int=42) -> void:
	var frame:=PanelContainer.new()
	frame.custom_minimum_size=Vector2(size,size)
	frame.add_theme_stylebox_override("panel",_skin(Color("#0c1520"),tint,7,false))
	parent.add_child(frame)
	var image:=Art.view(Art.avatar(id),Vector2(size-4,size-4))
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(image)

static func _event_totals(result: Dictionary) -> Dictionary:
	var board: Array=result.get("scoreboard",[])
	var clutches: Array=[]
	var flashes: Array=[]
	clutches.resize(board.size())
	flashes.resize(board.size())
	clutches.fill(0)
	flashes.fill(0)
	for raw_round in result.get("rounds",[]):
		if not raw_round is Dictionary: continue
		for raw_event in raw_round.get("events",[]):
			if not raw_event is Dictionary: continue
			var actor:=int(raw_event.get("actor",-1))
			if actor<0 or actor>=board.size(): continue
			match str(raw_event.get("type","")):
				"clutch": clutches[actor]+=1
				"flash": flashes[actor]+=1
	return {"clutches":clutches,"flashes":flashes}

static func _team_data(result: Dictionary,session: Dictionary,side: int) -> Dictionary:
	var key: String="0" if side==0 else "1"
	var meta: Dictionary=session.get("team_meta",result.get("team_meta",{})).get(key,{})
	if meta.is_empty():
		var roster: Array=result.get("lobby",{}).get("ours" if side==0 else "theirs",[])
		var fallback: String=str(roster[0].get("team_tag",roster[0].get("club_tag","TEAM")) if not roster.is_empty() else ("TEAM A" if side==0 else "TEAM B"))
		return {"tag":fallback,"name":fallback}
	return meta

static func _score_value(parent: Control,value: String,tint: Color,size: int=48) -> void:
	var label:=_label(null,parent,value,size,tint,true)
	label.custom_minimum_size=Vector2(62,58)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)

static func _team_zero_is_ct(result: Dictionary,session: Dictionary,stage: String) -> bool:
	var rounds: Array=result.get("rounds",[])
	var simulator: Variant=session.get("simulator",null)
	var starts_ct:=bool(simulator.starts_ct) if simulator!=null else false
	if stage=="FINAL" and not rounds.is_empty():
		var last_round: Dictionary=rounds.back()
		var recorded_side:=str(last_round.get("side",""))
		if recorded_side=="CT": return true
		if recorded_side=="T": return false
		return Format.ct_side(starts_ct,maxi(0,rounds.size()-1),Format.version_of(result))
	# For live/halftime/overtime views, show the side of the next round.
	return Format.ct_side(starts_ct,rounds.size(),Format.version_of(result))

static func _side_tint(team_zero_ct: bool,side: int) -> Color:
	var team_is_ct:=team_zero_ct if side==0 else not team_zero_ct
	return CT_SIDE if team_is_ct else T_SIDE

static func _side_caption(team_zero_ct: bool,side: int) -> String:
	var team_is_ct:=team_zero_ct if side==0 else not team_zero_ct
	return "CT · ЗАЩИТА" if team_is_ct else "T · АТАКА"

static func _club_link(ui,parent: Control,tag: String,title: String,tint: Color,size: int=14,right: bool=false) -> Button:
	var link: Button=ui._button(title,Callable(ui,"_open_club_page").bind(tag),false)
	link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	link.alignment=HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	link.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
	link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	link.add_theme_color_override("font_color",tint)
	link.add_theme_color_override("font_hover_color",tint.lightened(0.18))
	link.add_theme_font_size_override("font_size",size)
	link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	link.tooltip_text="Страница команды откроется после завершения активной операции" if link.disabled else title+" · Открыть страницу команды"
	parent.add_child(link)
	return link

static func _team_identity(ui,parent: Control,team: Dictionary,side: int,team_zero_ct: bool,large: bool=true) -> void:
	var tint: Color=_side_tint(team_zero_ct,side)
	var row:=_h(parent,9)
	var logo_size:=58 if large else 40
	var logo:=Art.view(Art.logo(str(team.get("mark",team.get("tag","TEAM")))),Vector2(logo_size,logo_size))
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",2)
	stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var tag:=str(team.get("tag",""))
	var team_name: String = ClubNames.club_display_name(str(team.get("name",tag if not tag.is_empty() else "TEAM")))
	if not tag.is_empty():
		_club_link(ui,stack,tag,team_name,INK,18 if large else 15,side==1)
	else:
		var name_label:=_label(null,stack,team_name,18 if large else 15,INK,true)
		name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if side==1: name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		stack.add_child(name_label)
	var team_label:="КОМАНДА A" if side==0 else "КОМАНДА B"
	var subtitle:=_label(null,stack,team_label+" · "+_side_caption(team_zero_ct,side),9,tint,true)
	if side==1: subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	stack.add_child(subtitle)
	if side==0:
		row.add_child(logo)
		row.add_child(stack)
	else:
		row.add_child(stack)
		row.add_child(logo)

static func _map_tile(parent: Control,map_name: String,rounds_played: int,format_label: String,ru: bool=false) -> void:
	var frame:=PanelContainer.new()
	frame.custom_minimum_size=Vector2(174,108)
	frame.size_flags_horizontal=Control.SIZE_SHRINK_END
	frame.add_theme_stylebox_override("panel",_skin(Color("#0b121b"),LINE,8,false))
	frame.clip_contents=true
	parent.add_child(frame)
	var root:=Control.new()
	root.custom_minimum_size=Vector2(174,108)
	frame.add_child(root)
	var picture:=Art.view(Art.map_art(map_name),Vector2(174,108))
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	root.add_child(picture)
	var shade:=ColorRect.new()
	shade.color=Color(0.025,0.055,0.085,0.70)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var margins:=MarginContainer.new()
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margins.add_theme_constant_override("margin_left",10)
	margins.add_theme_constant_override("margin_right",8)
	margins.add_theme_constant_override("margin_top",7)
	margins.add_theme_constant_override("margin_bottom",8)
	root.add_child(margins)
	var content:=VBoxContainer.new()
	content.alignment=BoxContainer.ALIGNMENT_END
	content.add_theme_constant_override("separation",2)
	margins.add_child(content)
	var caption:=_label(null,content,"КАРТА МАТЧА" if ru else "OFFICIAL MAP",9,Color("#dce8f4"),true)
	content.add_child(caption)
	var title:=_label(null,content,map_name,18,INK,true)
	content.add_child(title)
	var round_prefix:="РАУНД" if ru else "ROUND"
	var progress:=_label(null,content,"%s %02d  /  %s" % [round_prefix,rounds_played,format_label],9,Color("#c1d0df"),true)
	content.add_child(progress)

static func _hero(ui,parent: Control,session: Dictionary,result: Dictionary,stage: String,team_zero_ct: bool) -> void:
	var frame:=_card(parent,Color("#182b40"),Color("#416486"),true,11)
	frame.name="ProBroadcastHero"
	var masthead:=_h(frame,8)
	if ui.get_viewport_rect().size.x>=1050.0: preload("res://scripts/ui_workspace_art.gd").place(masthead,"PRO_LIVE",Vector2(48,29))
	var brand:=_label(null,masthead,"HLTV",22,INK,true)
	masthead.add_child(brand)
	var slash:=_label(null,masthead,"/  МИКСЫ" if session.get("mix_cup",false) else "/  ПРО-СЦЕНА",10,MUTED,true)
	masthead.add_child(slash)
	var tier:=_label(null,masthead,str(session.get("tier","PRO"))+"  ·  "+("ПРАК" if session.get("scrim",false) else "ПРОСМОТР" if bool(session.get("trial_match",false)) else "ОФИЦИАЛЬНЫЙ МАТЧ"),10,Color("#c1d0df"),true)
	tier.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	masthead.add_child(tier)
	var live_now:=stage!="FINAL" and stage!="PRE-MATCH"
	var status_text:="● LIVE" if live_now else ("● СКОРО" if stage=="PRE-MATCH" else "● ЗАВЕРШЁН")
	var status_tint: Color=LIVE_RED if live_now else (HOME if stage=="PRE-MATCH" else GREEN)
	var status_fill:=Color("#271a21")
	if stage=="PRE-MATCH": status_fill=Color("#20252a")
	elif stage=="FINAL": status_fill=Color("#17271f")
	_pill(masthead,status_text,status_tint,status_fill,10)
	_line(frame,Color("#2b4053"))
	var body:=_h(frame,12)
	body.alignment=BoxContainer.ALIGNMENT_CENTER
	var left:=_v(body,3)
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var home:=_team_data(result,session,0)
	_team_identity(ui,left,home,0,team_zero_ct,true)
	var center:=_v(body,3)
	center.custom_minimum_size.x=205
	center.alignment=BoxContainer.ALIGNMENT_CENTER
	var series:=int(session.get("best_of",1))>1 and bool(session.get("mix_cup",false))
	var score_caption:=_label(null,center,"СЧЁТ МАТЧА" if ui.ui_language=="ru" else "MATCH SCORE",8,FAINT,true)
	if series: score_caption.text="СЧЁТ КАРТЫ"
	score_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(score_caption)
	var score:=_h(center,3)
	score.alignment=BoxContainer.ALIGNMENT_CENTER
	_score_value(score,str(result.get("our_score",0)),_side_tint(team_zero_ct,0),48)
	var colon:=_label(null,score,":",32,MUTED,true)
	score.add_child(colon)
	_score_value(score,str(result.get("enemy_score",0)),_side_tint(team_zero_ct,1),48)
	var map_name:=str(session.get("map",result.get("map","MIRAGE"))).to_upper()
	var rounds: Array=result.get("rounds",[])
	var format_caption:=Format.label(Format.version_of(result))+"  ·  BO1"
	if ui.ui_language=="ru": format_caption=Format.label(Format.version_of(result))+"  ·  ОДНА КАРТА"
	if session.get("mix_cup",false): format_caption=Format.label(Format.version_of(result))+"  ·  BO%d"%session.best_of
	var round_text:=_label(null,center,map_name+"  ·  "+format_caption,10,Color("#c6d3e1"),true)
	round_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(round_text)
	var stage_text:=stage
	if ui.ui_language=="ru":
		if stage=="PRE-MATCH": stage_text="ПРЕДМАТЧЕВАЯ СТУДИЯ"
		elif stage=="FINAL": stage_text="КАРТА ЗАВЕРШЕНА" if series else "МАТЧ ЗАВЕРШЁН"
		elif stage.begins_with("HALFTIME"): stage_text="СМЕНА СТОРОН"
		elif stage.begins_with("OVERTIME"): stage_text="ОВЕРТАЙМ · СМЕНА СТОРОН"
		elif stage.begins_with("LIVE"): stage_text=stage.replace("LIVE · ROUND ","МАТЧ ИДЁТ · РАУНД ")
	var phase_tint: Color=GREEN if stage=="FINAL" else Color("#d7b6ff") if stage.begins_with("HALFTIME") or stage.begins_with("OVERTIME") else HOME
	var phase:=_label(null,center,stage_text,10,phase_tint,true)
	phase.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(phase)
	var right:=_v(body,3)
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_team_identity(ui,right,_team_data(result,session,1),1,team_zero_ct,true)
	_map_tile(body,map_name,rounds.size(),Format.label(Format.version_of(result)),ui.ui_language=="ru")
	var meta:=_h(frame,8)
	var opponent:=_label(null,meta,ClubNames.club_display_name(str(session.get("opponent","Соперник"))),10,MUTED,false)
	opponent.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	meta.add_child(opponent)
	var fmt:=Format.label(Format.version_of(result))
	var meta_text:=fmt+"  ·  5v5  ·  "+str(rounds.size())+" ROUNDS"
	if ui.ui_language=="ru": meta_text=fmt+"  ·  5 НА 5  ·  "+str(rounds.size())+" РАУНДОВ"
	meta.add_child(_label(null,meta,meta_text,9,FAINT,true))
	var progress:=ProgressBar.new()
	progress.custom_minimum_size=Vector2(0,4)
	progress.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	progress.show_percentage=false
	progress.max_value=float(maxi(Format.regulation(Format.version_of(result)),maxi(rounds.size(),1)))
	progress.value=float(rounds.size())
	var progress_background:=_skin(Color("#1a2938"),LINE,3,false)
	progress_background.set_content_margin_all(0)
	var progress_fill:=_skin(Color("#79b9ef"),Color("#79b9ef"),3,false)
	progress_fill.set_content_margin_all(0)
	progress.add_theme_stylebox_override("background",progress_background)
	progress.add_theme_stylebox_override("fill",progress_fill)
	frame.add_child(progress)

static func _value(parent: Control,value: String,width: int,color: Color=INK,strong: bool=false) -> void:
	var label:=_label(null,parent,value,11 if not strong else 12,color,strong)
	label.custom_minimum_size.x=width
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)

static func _role_name(player: Dictionary) -> String:
	var key:=str(player.get("role","ИГРОК"))
	return str(RU.get(key,key))

static func _player_role_caption(player: Dictionary) -> String:
	var role:=_role_name(player)
	return role+"  ·  OVR "+str(int(player.get("ovr",0))) if str(player.get("id",""))=="you" else role

static func _team_card(ui,parent: Control,result: Dictionary,session: Dictionary,side: int,stage: String,totals: Dictionary,team_zero_ct: bool) -> void:
	# Team A/B identity stays fixed; its visual accent follows the active CT/T side.
	var tint: Color=_side_tint(team_zero_ct,side)
	var gold:=Color("#e7c56e")
	var team:=_team_data(result,session,side)
	var roster: Array=result.get("lobby",{}).get("ours" if side==0 else "theirs",[])
	var box:=_card(parent,Color("#101b28"),tint,true,8)
	box.name="ProLiveTeamHome" if side==0 else "ProLiveTeamAway"
	var top:=_h(box,8)
	top.add_child(Art.view(Art.logo(str(team.get("mark",team.get("tag","TEAM")))),Vector2(38,38)))
	var title_stack:=_v(top,1)
	title_stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var tag:=str(team.get("tag",""))
	var title_text:=ClubNames.club_display_name(str(team.get("name",tag if not tag.is_empty() else "TEAM")))
	if not tag.is_empty():
		_club_link(ui,title_stack,tag,title_text,INK,16)
	else:
		title_stack.add_child(_label(null,title_stack,title_text,16,INK,true))
	var roster_caption:="СТАРТОВАЯ ПЯТЁРКА  ·  "+str(roster.size())+" ИГРОКОВ" if ui.ui_language=="ru" else "STARTING FIVE  ·  "+str(roster.size())+" PLAYERS"
	title_stack.add_child(_label(null,title_stack,roster_caption,9,tint,true))
	var team_label:="TEAM A" if side==0 else "TEAM B"
	if ui.ui_language=="ru": team_label="КОМАНДА A" if side==0 else "КОМАНДА B"
	if session.get("human_side",-1)==side: team_label="ВАША КОМАНДА"
	_pill(top,team_label,tint,Color("#1b2937"),9)
	_pill(top,_side_caption(team_zero_ct,side),tint,Color("#1b2937"),8)
	_line(box,Color(tint.r,tint.g,tint.b,0.35))
	var heading:=_h(box,2)
	var identity:=_label(null,heading,"ИГРОК" if ui.ui_language=="ru" else "PLAYER",9,MUTED,true)
	identity.custom_minimum_size.x=176
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(identity)
	var columns: Array=[
		["K/D/A","Убийства / смерти / ассисты" if ui.ui_language=="ru" else "Kills / deaths / assists",68],
		["RTG","Рейтинг игрока" if ui.ui_language=="ru" else "Player rating",46],
		["ADR","Средний урон за раунд" if ui.ui_language=="ru" else "Average damage per round",43],
		["KAST","Раунды с убийством, ассистом, выживанием или разменом" if ui.ui_language=="ru" else "Rounds with kill, assist, survival or trade",44],
		["HS","Доля убийств в голову" if ui.ui_language=="ru" else "Headshot percentage",39],
		["OP","Первые дуэли: победы / поражения" if ui.ui_language=="ru" else "Opening duels won / lost",34],
		["CL","Выигранные клатчи" if ui.ui_language=="ru" else "Clutches won",30]
	]
	for spec in columns:
		var header:=_label(null,heading,str(spec[0]),8,FAINT,true)
		header.custom_minimum_size.x=int(spec[2])
		header.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		header.tooltip_text=str(spec[1])
		heading.add_child(header)
	var board: Array=result.get("scoreboard",[])
	var rounds: Array=result.get("rounds",[])
	var count:=rounds.size()
	var first_index:=side*5
	var end_index:=mini(side*5+5,board.size())
	var top_index:=-1
	var top_rating:=-1.0
	if count>0:
		for candidate_index in range(first_index,end_index):
			var candidate: Dictionary=board[candidate_index]
			var candidate_rating:=float(candidate.get("rating",0.0))
			if candidate_rating>top_rating:
				top_rating=candidate_rating
				top_index=candidate_index
	for i in range(first_index,end_index):
		var player: Dictionary=board[i]
		var is_top:=i==top_index
		var row_frame:=PanelContainer.new()
		row_frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var row_fill:=Color("#272a29") if is_top else (ROW_A if i%2==0 else ROW_B)
		var row_border:=gold if is_top else Color(tint.r,tint.g,tint.b,0.18)
		row_frame.add_theme_stylebox_override("panel",_skin(row_fill,row_border,6,is_top))
		box.add_child(row_frame)
		var row:=_h(row_frame,3)
		row.custom_minimum_size.y=52 if is_top else 50
		var identity_stack:=_v(row,1)
		identity_stack.custom_minimum_size.x=132
		identity_stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var name_line:=_h(identity_stack,3)
		name_line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var player_id:=str(player.get("id",""))
		var player_name:=str(player.get("name","UNKNOWN"))
		var player_link: Button=ui._profile_button(player_id,player_name,26,0)
		ClubBadge.attach(ui,player_link,tag,ClubBadge.INLINE_SIZE,true)
		player_link.name="ProLivePlayer_"+player_id
		player_link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		player_link.add_theme_font_size_override("font_size",12)
		name_line.add_child(player_link)
		if is_top:
			var top_label:="ЛИДЕР" if ui.ui_language=="ru" else "TOP"
			if stage=="FINAL" and int(result.get("mvp_index",-1))==i:
				top_label="MVP"
			_pill(name_line,top_label,gold,Color("#302b1d"),7)
		var role_detail:=_label(null,identity_stack,_player_role_caption(player),8,MUTED,false)
		role_detail.name="ProLiveRoleCaption"
		identity_stack.add_child(role_detail)
		var kills:=int(player.get("kills",0))
		var deaths:=int(player.get("deaths",0))
		var assists:=int(player.get("assists",0))
		var rating:=float(player.get("rating",0.0))
		var adr: String=("%.0f" % (float(player.get("damage",0))/float(count))) if count>0 else "—"
		var kast_value:=100.0*float(player.get("kas",0))/maxf(1.0,float(count))
		var kast: String=("%.0f%%" % kast_value) if count>0 else "—"
		var hs_value:=100.0*float(player.get("headshots",0))/maxf(1.0,float(kills))
		var hs: String=("%.0f%%" % hs_value) if kills>0 else "—"
		var op: String="—"
		if count>0: op="%d:%d" % [int(player.get("opening_win",0)),int(player.get("opening_loss",0))]
		var clutch: String="—"
		if count>0: clutch=str(int(totals["clutches"][i]))
		var kda: String="—"
		if count>0: kda="%d/%d/%d" % [kills,deaths,assists]
		var rating_tint:=GREEN if rating>=1.15 else Color("#e69b9b") if rating>0.0 and rating<0.85 else INK
		_value(row,kda,68,INK,true)
		_value(row,("%.2f" % rating) if count>0 else "—",46,gold if is_top else rating_tint,true)
		_value(row,adr,43,INK)
		_value(row,kast,44,GREEN if count>0 and kast_value>=75.0 else INK)
		_value(row,hs,39,INK)
		_value(row,op,34,INK)
		_value(row,clutch,30,INK)

static func _event_label(kind: String,ru: bool) -> String:
	match kind:
		"kill": return "УБИЙСТВО" if ru else "KILL"
		"flash": return "ФЛЕШ-АССИСТ" if ru else "FLASH ASSIST"
		"grenade": return "ГРАНАТА" if ru else "UTILITY"
		"assist": return "АССИСТ" if ru else "ASSIST"
		"clutch": return "КЛАТЧ" if ru else "CLUTCH"
	return kind.to_upper()

static func _round_reason(reason: String,ru: bool) -> String:
	match reason:
		"DEFUSE": return "БОМБА ОБЕЗВРЕЖЕНА" if ru else "BOMB DEFUSED"
		"BOMB EXPLODED": return "ВЗРЫВ БОМБЫ" if ru else "BOMB EXPLODED"
		"ELIMINATION": return "УСТРАНЕНИЕ СОСТАВА" if ru else "TEAM ELIMINATION"
		"TIME EXPIRED": return "ВРЕМЯ ИСТЕКЛО" if ru else "TIME EXPIRED"
	return reason.replace("_"," ")

static func _killfeed(ui,parent: Control,result: Dictionary) -> void:
	var rounds: Array=result.get("rounds",[])
	var ru: bool=ui.ui_language=="ru"
	var box:=_card(parent,Color("#0e1925"),LINE,false,9)
	box.name="ProLiveKillfeed"
	var heading:=_h(box,6)
	var title:=_label(null,heading,"ПОСЛЕДНИЙ РАУНД · ЛЕНТА СОБЫТИЙ" if ru else "LATEST ROUND · KILLFEED",11,INK,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var events: Array=[]
	var latest: Dictionary={}
	if not rounds.is_empty() and rounds.back() is Dictionary:
		latest=rounds.back()
		events=latest.get("events",[])
	var count:=0
	for raw in events:
		if not raw is Dictionary: continue
		if str(raw.get("type","")) in ["kill","flash","grenade","assist","clutch"]: count+=1
	_pill(heading,str(count)+(" СОБЫТИЙ" if ru else " EVENTS"),MUTED,Color("#192838"),8)
	if not latest.is_empty():
		var winner_side:=0 if str(latest.get("winner",""))=="YOU" else 1
		var recorded_side:=str(latest.get("side",""))
		var winner_tint: Color=_side_tint(recorded_side=="CT",winner_side) if recorded_side in ["CT","T"] else MUTED
		var recap:=PanelContainer.new()
		var recap_style:=_skin(Color("#172333"),winner_tint,7,true)
		recap_style.set_content_margin_all(6)
		recap.add_theme_stylebox_override("panel",recap_style)
		box.add_child(recap)
		var recap_row:=_h(recap,7)
		var round_number:=int(latest.get("number",rounds.size()))
		var winner_text:="КОМАНДА A ВЗЯЛА РАУНД %02d" % round_number if winner_side==0 else "КОМАНДА B ВЗЯЛА РАУНД %02d" % round_number
		if not ru:
			winner_text="TEAM A TAKES ROUND %02d" % round_number if winner_side==0 else "TEAM B TAKES ROUND %02d" % round_number
		var headline:=_label(null,recap_row,winner_text,10,winner_tint,true)
		headline.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		recap_row.add_child(headline)
		var reason_text:=_round_reason(str(latest.get("reason","")),ru)
		if not reason_text.is_empty():
			recap_row.add_child(_label(null,recap_row,reason_text,8,MUTED,true))
		var site:=str(latest.get("site",""))
		if not site.is_empty():
			_pill(recap_row,("САЙТ " if ru else "SITE ")+site,Color("#d4c08a"),Color("#28271f"),8)
		var alive_value: Variant=latest.get("alive_counts",[])
		if alive_value is Array and alive_value.size()>=2:
			var alive_text:="%d : %d" % [int(alive_value[0]),int(alive_value[1])]
			_pill(recap_row,("В ЖИВЫХ " if ru else "ALIVE ")+alive_text,winner_tint,Color("#1b2937"),8)
	var flow:=HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",5)
	flow.add_theme_constant_override("v_separation",5)
	box.add_child(flow)
	var board: Array=result.get("scoreboard",[])
	for raw in events:
		if not raw is Dictionary: continue
		var kind:=str(raw.get("type",""))
		if kind not in ["kill","flash","grenade","assist","clutch"]: continue
		var actor:=int(raw.get("actor",-1))
		var target:=int(raw.get("target",-1))
		if actor<0 or actor>=board.size(): continue
		var side:=int(board[actor].get("team",0))
		var recorded_side:=str(latest.get("side",""))
		var tint: Color=_side_tint(recorded_side=="CT",side) if recorded_side in ["CT","T"] else MUTED
		var is_headshot:=bool(raw.get("headshot",false))
		var is_trade:=bool(raw.get("trade",false))
		var event_tint:=Color("#e7c56e") if is_headshot else tint
		var actor_name:=str(board[actor].get("name","Игрок"))
		var target_name:=str(board[target].get("name","—")) if target>=0 and target<board.size() else "—"
		var tile:=PanelContainer.new()
		tile.custom_minimum_size=Vector2(172,50)
		var event_style:=_skin(Color("#172434"),event_tint,6,true)
		event_style.set_content_margin_all(6)
		tile.add_theme_stylebox_override("panel",event_style)
		flow.add_child(tile)
		var body:=_v(tile,1)
		var top:=_h(body,4)
		top.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var badge:=_label(null,top,_event_label(kind,ru),8,event_tint,true)
		badge.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		top.add_child(badge)
		if is_headshot:
			_pill(top,"HS",Color("#e7c56e"),Color("#302b1d"),7)
		if is_trade:
			_pill(top,"РАЗМЕН",GREEN,Color("#1c3028"),7)
		var names:=_h(body,2)
		var event_token:=str(flow.get_child_count())
		var actor_id:=str(board[actor].get("id",""))
		if not actor_id.is_empty():
			var actor_link: Button=ui._profile_button(actor_id,actor_name,18,64)
			actor_link.name="ProLiveKillActor_"+event_token+"_"+actor_id
			actor_link.custom_minimum_size.y=24
			actor_link.add_theme_font_size_override("font_size",9)
			names.add_child(actor_link)
		else:
			names.add_child(_label(null,names,actor_name,9,INK,true))
		names.add_child(_label(null,names,"→",9,MUTED,true))
		var target_id:=str(board[target].get("id","")) if target>=0 and target<board.size() else ""
		if not target_id.is_empty():
			var target_link: Button=ui._profile_button(target_id,target_name,18,64)
			target_link.name="ProLiveKillTarget_"+event_token+"_"+target_id
			target_link.custom_minimum_size.y=24
			target_link.add_theme_font_size_override("font_size",9)
			names.add_child(target_link)
		else:
			names.add_child(_label(null,names,target_name,9,MUTED,false))
		var weapon:=str(raw.get("weapon",""))
		weapon=str({"RIFLE":"ВИНТОВКА","PISTOL":"ПИСТОЛЕТ"}.get(weapon,weapon))
		if not weapon.is_empty():
			body.add_child(_label(null,body,weapon,8,FAINT,false))
			tile.tooltip_text=weapon+" · "+actor_name+" → "+target_name
	if count==0:
		var empty_text:="Первые события появятся после завершения раунда." if ru else "Round events will appear here after the first round."
		var empty:=_label(null,box,empty_text,10,MUTED,false)
		box.add_child(empty)

static func _timeline(ui,parent: Control,result: Dictionary) -> void:
	var rounds: Array=result.get("rounds",[])
	var ru: bool=ui.ui_language=="ru"
	var box:=_card(parent,Color("#0e1925"),LINE,false,9)
	box.name="ProLiveRoundTimeline"
	var heading:=_h(box,6)
	var title:=_label(null,heading,"ХОД МАТЧА" if ru else "MAP TIMELINE",11,INK,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	heading.add_child(_label(null,heading,str(rounds.size())+(" РАУНДОВ" if ru else " ROUNDS"),9,MUTED,true))
	var legend:=_h(box,5)
	_pill(legend,"T · АТАКА" if ru else "T · ATTACK",T_SIDE,Color("#2a211d"),8)
	_pill(legend,"CT · ЗАЩИТА" if ru else "CT · DEFENSE",CT_SIDE,Color("#1c2938"),8)
	var flow:=HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",4)
	flow.add_theme_constant_override("v_separation",4)
	box.add_child(flow)
	var version:=Format.version_of(result)
	var half_length:=Format.half(version)
	var regulation:=Format.regulation(version)
	for i in range(rounds.size()):
		if i==half_length:
			_pill(flow,"СМЕНА СТОРОН" if ru else "SIDE SWITCH",Color("#d7b6ff"),Color("#292337"),8)
		elif i==regulation:
			_pill(flow,"ОВЕРТАЙМ" if ru else "OVERTIME",Color("#d7b6ff"),Color("#292337"),8)
		elif i>regulation and (i-regulation)%3==0:
			var overtime_number:=int((i-regulation)/3)+1
			_pill(flow,("ОТ %d" % overtime_number) if ru else ("OT %d" % overtime_number),Color("#d7b6ff"),Color("#292337"),8)
		var entry: Dictionary=rounds[i]
		var won:=str(entry.get("winner",""))=="YOU"
		var recorded_side:=str(entry.get("side",""))
		var tint: Color=_side_tint(recorded_side=="CT",0 if won else 1) if recorded_side in ["CT","T"] else MUTED
		var tile:=PanelContainer.new()
		tile.custom_minimum_size=Vector2(43,38)
		var round_style:=_skin(Color(tint.r,tint.g,tint.b,0.13),tint,5,false)
		round_style.set_content_margin_all(3)
		tile.add_theme_stylebox_override("panel",round_style)
		var side_text:=str(entry.get("side",""))
		tile.tooltip_text="R%d · %s · %d:%d · %s" % [i+1,side_text,int(entry.get("our_score",0)),int(entry.get("enemy_score",0)),str(entry.get("note",""))]
		flow.add_child(tile)
		var content:=_v(tile,0)
		content.alignment=BoxContainer.ALIGNMENT_CENTER
		var number:=_label(null,content,"%02d" % (i+1),8,MUTED,true)
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(number)
		var score:=_label(null,content,"%d:%d" % [int(entry.get("our_score",0)),int(entry.get("enemy_score",0))],10,tint,true)
		score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(score)

static func _mvp(ui,parent: Control,result: Dictionary,session: Dictionary) -> void:
	var board: Array=result.get("scoreboard",[])
	if board.is_empty(): return
	var index:=clampi(int(result.get("mvp_index",0)),0,board.size()-1)
	var player: Dictionary=board[index]
	var rounds: Array=result.get("rounds",[])
	var round_count:=rounds.size()
	var won:=bool(result.get("won",false))
	if session.get("human_side",0)==1: won=not won
	var tint: Color=GREEN if won else Color("#e5a0a0")
	var gold:=Color("#e7c56e")
	var box:=_card(parent,Color("#14231f") if won else Color("#24191e"),tint,true,10)
	box.name="ProLiveMVP"
	var top:=_h(box,8)
	var stack:=_v(top,2)
	stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var award:="★  ИГРОК КАРТЫ" if session.get("mix_cup",false) and int(session.best_of)>1 else "★  ИГРОК МАТЧА"
	stack.add_child(_label(null,stack,award,9,gold,true))
	var player_id:=str(player.get("id",""))
	var player_name:=str(player.get("name","—"))
	var player_link: Button=ui._profile_button(player_id,player_name,34,0)
	player_link.name="ProLiveMVPProfile"
	player_link.add_theme_font_size_override("font_size",18)
	stack.add_child(player_link)
	var side:=int(player.get("team",0))
	var team:=_team_data(result,session,side)
	var team_tag:=str(team.get("tag",""))
	var team_title:=ClubNames.club_display_name(str(team.get("name",team_tag if not team_tag.is_empty() else "TEAM")))+"  ·  "+_role_name(player)
	if not team_tag.is_empty():
		_club_link(ui,stack,team_tag,team_title,MUTED,9)
	else:
		stack.add_child(_label(null,stack,team_title,9,MUTED,false))
	var rating:=_label(null,top,"%.2f" % float(player.get("rating",0.0)),28,gold,true)
	top.add_child(rating)
	var metrics:=_h(box,6)
	var kills:=int(player.get("kills",0))
	var deaths:=int(player.get("deaths",0))
	var assists:=int(player.get("assists",0))
	var adr: String=("%.0f ADR" % (float(player.get("damage",0))/float(maxi(1,round_count))))
	var kast_value:=100.0*float(player.get("kas",0))/float(maxi(1,round_count))
	var kast: String="%.0f%% KAST" % kast_value
	_pill(metrics,"%d K  /  %d D  /  %d A" % [kills,deaths,assists],INK,Color("#1d2b37"),9)
	_pill(metrics,adr,INK,Color("#1d2b37"),9)
	_pill(metrics,kast,GREEN if kast_value>=75.0 else INK,Color("#1d2b37"),9)
	var outcome:="ПОБЕДА" if won else "ПОРАЖЕНИЕ"
	if ui.ui_language!="ru": outcome="VICTORY" if won else "DEFEAT"
	_pill(box,outcome,tint,Color("#1c2b27") if won else Color("#2d2025"),9)

static func _render(ui,parent: Control,session: Dictionary,stage: String) -> void:
	var simulator: Variant=session.get("simulator",null)
	if simulator==null:
		var error:=_label(null,parent,"Профессиональный матч недоступен.",15,INK,true)
		parent.add_child(error)
		return
	var result: Dictionary=simulator.result
	var board: Array=result.get("scoreboard",[])
	var totals:=_event_totals(result)
	var team_zero_ct:=_team_zero_is_ct(result,session,stage)
	var viewport_width:=preload("res://scripts/interface_ui.gd").workspace_size(ui).x
	var compact:=viewport_width<1450.0
	var stacked_details:=viewport_width<1220.0
	var root:=VBoxContainer.new()
	root.add_theme_constant_override("separation",9)
	root.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(root)
	_hero(ui,root,session,result,stage,team_zero_ct)
	var teams: BoxContainer
	if compact:
		teams=VBoxContainer.new()
	else:
		teams=HBoxContainer.new()
	teams.add_theme_constant_override("separation",9)
	teams.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.add_child(teams)
	_team_card(ui,teams,result,session,0,stage,totals,team_zero_ct)
	_team_card(ui,teams,result,session,1,stage,totals,team_zero_ct)
	var lower: BoxContainer
	if stacked_details:
		lower=VBoxContainer.new()
	else:
		lower=HBoxContainer.new()
	lower.add_theme_constant_override("separation",9)
	lower.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.add_child(lower)
	var feed_column:=VBoxContainer.new()
	feed_column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	feed_column.size_flags_stretch_ratio=1.35
	lower.add_child(feed_column)
	_killfeed(ui,feed_column,result)
	var timeline_column:=VBoxContainer.new()
	timeline_column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	timeline_column.size_flags_stretch_ratio=1.0
	lower.add_child(timeline_column)
	_timeline(ui,timeline_column,result)
	if stage=="FINAL" and not board.is_empty():
		_mvp(ui,root,result,session)

