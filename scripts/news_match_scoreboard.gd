extends RefCounted

const DecisionUI = preload("res://scripts/decision_ui.gd")
const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const RoleDisplay = preload("res://scripts/role_choice.gd")
const MatchParties = preload("res://scripts/match_party_snapshot.gd")
const RankedGrief=preload("res://scripts/ranked_grief.gd")

const Matchroom = preload("res://scripts/matchroom_layout.gd")
const World = preload("res://scripts/faceit_world.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const Design = preload("res://scripts/cyber_design.gd")
const MVPBadge = preload("res://scripts/match_mvp_badge.gd")
const RatingPanel = preload("res://scripts/rating_performance_ui.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")
const WIDTHS := [52,30,30,30,43]
const ROW_HEIGHT := 42

static func loc(ui,ru: String,en: String) -> String:
	return ru if ui.ui_language=="ru" else en

# A historical match must not borrow a replacement account's current Elo.
static func _valid_elo(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=100 and float(value)<=1000000.0

static func rating(_c: Dictionary,p: Dictionary) -> Dictionary:
	for key in ["elo_before","elo","elo_after"]:
		var value: Variant=p.get(key)
		if _valid_elo(value): return {"elo":int(value),"current":false}
	return {"elo":0,"current":false}

static func _metric(p: Dictionary,key: String) -> String:
	var v: Variant=p.get(key)
	if v is String and v.is_valid_float(): v=float(v)
	if not (v is int or v is float) or not is_finite(float(v)): return "—"
	return "%.2f"%float(v) if key=="rating" else str(int(v))

static func _label(parent: Control,caption: String,width: float,ink: Color,size: int=13) -> Label:
	var label := Label.new()
	label.text=caption
	label.custom_minimum_size.x=width
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",ink)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

static func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	return row

static func _style(background: Color,border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=background
	s.border_color=border
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	return s

static func _archive_player(ui,p: Dictionary,elo: Dictionary,origin:Window=null) -> void:
	var archive := AcceptDialog.new()
	archive.name="NewsArchivedPlayer"
	archive.title=str(p.get("name",p.get("id","")))
	archive.theme=Design.page_theme()
	archive.ok_button_text=loc(ui,"Закрыть","Close")
	var rating_text := str(elo["elo"]) if int(elo["elo"])>0 else "—"
	archive.dialog_text=loc(ui,"Архивная запись. Связь с текущим аккаунтом не подтверждена.\nСохранённая статистика матча:","Archived record. Current account identity is not verified.\nRecorded match statistics:")+"\nELO "+rating_text+" · K/D/A "+_metric(p,"kills")+"/"+_metric(p,"deaths")+"/"+_metric(p,"assists")+" · RTG "+_metric(p,"rating")
	archive.confirmed.connect(archive.queue_free)
	archive.canceled.connect(archive.queue_free)
	archive.close_requested.connect(archive.queue_free)
	if origin:
		# Two exclusive siblings cannot own input at once. Keep the table and
		# its current sort mounted while the archived result has focus.
		origin.hide()
		archive.tree_exited.connect(func():
			if is_instance_valid(origin) and origin.is_inside_tree() and not origin.is_queued_for_deletion():
				origin.popup_centered(origin.size),CONNECT_ONE_SHOT)
	ui.add_child(archive)
	DecisionUI.ask(archive,"FACEIT   /   АРХИВ МАТЧА",DecisionUI.ORANGE,"К матчу" if origin else "Закрыть",504)

# Resolve a live account only from the actual archived match's immutable
# participant UID. Never derive identity from the slot or nickname alone.
static func current_archive_profile(c: Dictionary,p: Dictionary,context: Dictionary) -> Dictionary:
	var entry: Variant=context.get("entry")
	var card: Variant=context.get("card")
	if not entry is Dictionary or not card is Dictionary: return {}
	var match_id := str(entry.get("profile_match_id",""))
	if match_id.is_empty(): return {}
	var record: Dictionary=load("res://scripts/profile_match_archive.gd").record_with_identity(c,match_id)
	var saved: Variant=record.get("card")
	if not saved is Dictionary: return {}
	var snapshot=load("res://scripts/news_event_snapshot.gd")
	var recorded: Dictionary=snapshot.match_card(saved)
	var shown: Dictionary=snapshot.match_card(card)
	if recorded.is_empty() or shown.is_empty(): return {}
	# Read-time party restoration does not change archived account proof.
	for field in ["party_groups","party_groups_complete"]:
		recorded.erase(field)
		shown.erase(field)
	if recorded!=shown: return {}
	var id := str(p.get("id",""))
	var matched := false
	for row in recorded["scoreboard"]:
		if row.get("id")==id and row.get("name")==p.get("name") and row.get("team")==p.get("team"):
			matched=true
			break
	if not matched: return {}
	var stamps: Variant=record.get("identity")
	if not stamps is Dictionary or not stamps.get(id) is Dictionary: return {}
	var stamp: Dictionary=stamps[id]
	if stamp.get("nick")!=p.get("name") or not stamp.get("account_uid") is String or str(stamp["account_uid"]).is_empty(): return {}
	var current := World.profile(c,id)
	if current.is_empty(): return {}
	var current_stamp: Dictionary=load("res://scripts/identity_match_session.gd").capture(c,current)
	if current_stamp.is_empty() or current_stamp.get("slot")!=stamp.get("slot") or current_stamp.get("account_uid")!=stamp["account_uid"]: return {}
	return current

static func archive_context(ui,origin: Node) -> Dictionary:
	if origin is Window:
		return origin.get_meta("return_context",origin.get_meta("news_archive_context",{}))
	return ui.get_meta("faceit_archive_view",{})

static func _open_player(ui,dialog: Window,p: Dictionary) -> void:
	if not is_instance_valid(dialog) or not dialog.visible: return
	var current := current_archive_profile(ui.career,p,archive_context(ui,dialog))
	var elo := rating(ui.career,p)
	if not current.is_empty():
		dialog.hide()
		dialog.queue_free()
		ui._open_profile(str(p["id"]),"FACEIT")
	else:
		# Keep the original match open when only archival evidence exists.
		_archive_player(ui,p,elo,dialog)

static func _team(ui,dialog: Window,parent: Control,board: Array,side: int,focus: String,score: int,other: int,featured: bool,mvp: String="",party_info: Dictionary={}) -> void:
	var panel := PanelContainer.new()
	panel.name="NewsMatchTeam%d"%side
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var team_tint:=Matchroom.Broadcast.team_tint(side)
	var skin:=Matchroom.Broadcast.skin(Color("#18232f"),team_tint,0,true)
	skin.border_width_left=1
	skin.border_width_top=3
	skin.border_color=team_tint.darkened(0.35)
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,6)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",3)
	margin.add_child(column)
	var title := _row(column)
	# Matchroom.header uses the first recorded participant as captain.
	# Keep the same team identity and colour regardless of the news subject.
	var captain: Dictionary={}
	for p in board:
		if int(p["team"])==side:
			captain=p
			break
	var team_name: String="team_"+str(captain.get("name","A" if side==0 else "B"))
	var crest:=Matchroom.avatar(ui,captain,Vector2(29,29))
	crest.mouse_filter=Control.MOUSE_FILTER_IGNORE
	title.add_child(crest)
	var heading := _label(title,team_name,0,team_tint,15)
	heading.add_theme_font_override("font",Matchroom.bold())
	heading.name="NewsMatchTeamName"
	heading.tooltip_text=team_name+(" · "+loc(ui,"Команда героя","Featured team") if featured else "")
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	Matchroom.ResultBadge.make(title,score,other,ui.ui_language=="ru")
	var ink:=Matchroom.ResultBadge.tint(Matchroom.ResultBadge.outcome(score,other))
	var score_label:=_label(title,str(score),27,ink,21)
	score_label.add_theme_font_override("font",Matchroom.bold())
	var headers := _row(column)
	var player := _label(headers,loc(ui,"Игрок","Player"),129,Design.MUTED,11)
	player.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	player.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	var headings := ["ELO","K","D","A","RTG"]
	for i in range(headings.size()): _label(headers,headings[i],WIDTHS[i],Design.MUTED,11)
	_label(headers,"",12,Design.MUTED,11)
	var index := 0
	var team := board.filter(func(p): return int(p["team"])==side)
	var team_best := MVPBadge.team_mvp(team,mvp)
	for p in board:
		if int(p["team"])!=side: continue
		var id := str(p["id"])
		var selected := id==focus
		var tint := Design.CYAN if selected else Design.WHITE
		var elo := rating(ui.career,p)
		var b := Button.new()
		b.name="NewsMatchPlayer%d_%d"%[side,index]
		index+=1
		b.set_meta("profile_id",id)
		b.set_meta("elo",elo["elo"])
		b.set_meta("elo_current",elo["current"])
		var award := MVPBadge.kind(id,mvp,team_best)
		var row_height := ROW_HEIGHT+14 if not RankedGrief.label(p,ui.ui_language=="ru").is_empty() else ROW_HEIGHT
		if not award.is_empty(): row_height+=24
		b.custom_minimum_size=Vector2(0,row_height)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		var accent:=MVPBadge.GOLD if award=="MVP" else MVPBadge.SILVER if award=="TEAM MVP" else team_tint
		var fill:=Color("#1a2934") if index%2==0 else Color("#14212c")
		if selected: fill=Color("#12323d")
		elif award=="MVP": fill=Color("#30271c")
		var normal:=_style(fill,accent.darkened(0.52))
		normal.border_width_left=3 if selected or not award.is_empty() else 1
		b.add_theme_stylebox_override("normal",normal)
		b.add_theme_stylebox_override("hover",_style(fill.lightened(0.13),accent))
		b.add_theme_stylebox_override("pressed",_style(fill.lightened(0.20),accent))
		var keyboard:=_style(Color.TRANSPARENT,accent)
		keyboard.draw_center=false
		keyboard.set_border_width_all(2)
		b.add_theme_stylebox_override("focus",keyboard)
		var shown_name := str(p.get("name",id))
		var mark:=RankedGrief.label(p,ui.ui_language=="ru")
		b.tooltip_text=shown_name+" · "+loc(ui,"Открыть профиль","Open profile")
		if int(elo["elo"])>0:
			b.tooltip_text+="\n"+Badge.description(int(elo["elo"]),ui.ui_language=="ru")+" · "+(loc(ui,"Текущий ELO","Current Elo") if bool(elo["current"]) else loc(ui,"ELO из записи матча","Recorded match Elo"))
		if not mark.is_empty(): b.tooltip_text+="\n"+RankedGrief.tooltip(p,ui.ui_language=="ru")
		b.pressed.connect(_open_player.bind(ui,dialog,p))
		column.add_child(b)
		var pad := MarginContainer.new()
		b.add_child(pad)
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pad.mouse_filter=Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override("margin_left",0)
		pad.add_theme_constant_override("margin_right",0)
		var row := _row(pad)
		if int(elo["elo"])>0:
			var icon := Badge.make(int(elo["elo"]),ui.ui_language=="ru",Badge.MIN_DISPLAY_SIZE)
			icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
			icon.modulate=Color(1.18,1.18,1.18,1.0)
			row.add_child(icon)
		else:
			_label(row,"—",Badge.MIN_DISPLAY_SIZE,Design.MUTED,11)
		var identity:=VBoxContainer.new()
		identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		identity.mouse_filter=Control.MOUSE_FILTER_IGNORE
		identity.add_theme_constant_override("separation",0)
		row.add_child(identity)
		var party: Dictionary=party_info.get(id,{})
		var name := _label(identity,MatchParties.prefix(party)+("★ " if selected else "")+shown_name,86,tint,13)
		MatchParties.decorate(name,party,ui.ui_language=="ru")
		b.tooltip_text+="\n"+MatchParties.tooltip(party,ui.ui_language=="ru")
		name.name="NewsMatchNickname"
		ClubBadge.attach_recorded(ui,name,p)
		name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		name.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var role := RoleDisplay.recorded(p)
		var role_label := _label(identity,role,86,RoleDisplay.ink(role),10)
		role_label.name="NewsMatchRole"
		role_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text+="\n"+RoleDisplay.hint(role,ui.ui_language=="ru")
		if not mark.is_empty():
			var warning:=_label(identity,mark,86,Color("#ff6666"),10)
			warning.name="ArchivedConfirmedGrief"
			warning.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
			warning.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			warning.tooltip_text=RankedGrief.tooltip(p,ui.ui_language=="ru")
		if not award.is_empty():
			var insignia := MVPBadge.make(identity,award,ui.ui_language=="ru")
			insignia.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
			b.tooltip_text+=" · "+MVPBadge.description(award,ui.ui_language=="ru")
		var elo_text := str(elo["elo"])+("*" if bool(elo["current"]) else "") if int(elo["elo"])>0 else "—"
		var elo_label := _label(row,elo_text,WIDTHS[0],tint,12)
		elo_label.name="NewsMatchElo"
		for i in range(4):
			var key: String=["kills","deaths","assists","rating"][i]
			var value:=_metric(p,key)
			var metric_ink:=tint
			if key=="rating" and value!="—":
				var rtg:=float(value)
				metric_ink=MVPBadge.GOLD if award=="MVP" else Color("#91e6ad") if rtg>=1.15 else Color("#f39aa5") if rtg<0.85 else Design.WHITE
			elif key=="kills" and value!="—":
				metric_ink=team_tint
			elif key=="deaths":
				metric_ink=Design.MUTED
			var metric: Label
			if key=="rating":
				metric=_rating_cell(row,value,metric_ink)
			else:
				metric=_label(row,value,WIDTHS[i+1],metric_ink,13)
			if key=="rating" or key=="kills": metric.add_theme_font_override("font",Matchroom.bold())
			metric.name="NewsMatch"+key.capitalize()
		_label(row,"›",12,Design.CYAN,15)

static func build(ui,dialog: Window,parent: Control,card: Dictionary,focus: String,available_width: float) -> void:
	# The saved team index is the canonical display order: team 0 first,
	# team 1 second, exactly as in the header and the room roster.
	# The featured player controls highlighting only, never team order.
	var featured_side := -1
	for p in card["scoreboard"]:
		if str(p["id"])==focus:
			featured_side=int(p["team"])
			break
	var left_score := int(card["our_score"])
	var right_score := int(card["enemy_score"])
	var summary := _label(parent,"%s  ·  %d : %d"%[card["map"],left_score,right_score],0,Design.WHITE,21)
	summary.add_theme_font_override("font",Matchroom.bold())
	summary.name="NewsMatchScore"
	summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	var start_caption:=MatchDate.description(card,ui.ui_language=="ru")
	var date_label:=_label(parent,start_caption,0,Design.MUTED,11)
	date_label.name="NewsMatchStartTime"
	date_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	var teams: BoxContainer=HBoxContainer.new() if available_width>=900.0 else VBoxContainer.new()
	teams.name="NewsMatchTeams"
	teams.add_theme_constant_override("separation",8)
	teams.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(teams)
	var best := RatingPanel.best_recorded(card) if left_score+right_score>0 else {}
	var mvp := str(best.get("id",""))
	var party_info:=MatchParties.index(card,card["scoreboard"],ui.ui_language=="ru")
	_team(ui,dialog,teams,card["scoreboard"],0,focus,left_score,right_score,featured_side==0,mvp,party_info)
	_team(ui,dialog,teams,card["scoreboard"],1,focus,right_score,left_score,featured_side==1,mvp,party_info)
	var note := _label(parent,loc(ui,"ELO — только из записи матча. Без подтверждённого ID доступна архивная карточка.","Recorded match Elo only. Without verified account identity, the historical card remains available."),0,Design.MUTED,11)
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

# The historical room uses recorded results; unavailable recent snapshots are
# explicitly labelled current rather than passed off as historical data.
static func build_room(ui,dialog: Window,parent: Control,card: Dictionary,focus: String,width: float,review: Callable=Callable()) -> void:
	var teams: Array=[[],[]]
	var party_info:=MatchParties.index(card,card["scoreboard"],ui.ui_language=="ru")
	for p in card["scoreboard"]:
		var historical: Dictionary=p.duplicate(false)
		historical["archive_only"]=true
		historical["match_party_info"]=party_info.get(str(p["id"]),{})
		teams[int(p["team"])].append(historical)
	var header := Matchroom.header(ui,parent,teams,int(card["our_score"]),int(card["enemy_score"]),loc(ui,"Завершён","Finished"))
	Matchroom.set_score(header["score"],int(card["our_score"]),int(card["enemy_score"]),true)
	var start_caption:=MatchDate.description(card,ui.ui_language=="ru")
	var date_label:=Matchroom.label(parent,start_caption,11,Design.MUTED)
	date_label.name="NewsMatchRoomStartTime"
	var tabs := Matchroom.horizontal(parent)
	var room := Matchroom.column(parent)
	var scoreboard := Matchroom.column(parent)
	scoreboard.hide()
	var room_tab := Matchroom.action(tabs,loc(ui,"МАТЧ","MATCH ROOM"),func(): room.show(); scoreboard.hide())
	room_tab.name="NewsMatchRoomTab"
	var stats_tab := Matchroom.action(tabs,loc(ui,"ТАБЛИЦА","SCOREBOARD"),func(): room.hide(); scoreboard.show())
	stats_tab.name="NewsMatchStatsTab"
	room_tab.custom_minimum_size=Vector2(125,36)
	stats_tab.custom_minimum_size=Vector2(125,36)
	for tab in [room_tab,stats_tab]:
		tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var group := ButtonGroup.new()
	for tab in [room_tab,stats_tab]:
		tab.toggle_mode=true
		tab.button_group=group
		tab.add_theme_stylebox_override("pressed",_style(Matchroom.ORANGE,Matchroom.ORANGE))
		tab.add_theme_color_override("font_pressed_color",Matchroom.WHITE)
	room_tab.set_pressed_no_signal(true)
	# Prioritize roster width; place overview above the teams on smaller screens.
	var cols := _archive_columns(room,width)
	var best:=RatingPanel.best_recorded(card) if int(card["our_score"])+int(card["enemy_score"])>0 else {}
	var mvp:=str(best.get("id",""))
	for side in range(2):
		var team_best:=MVPBadge.team_mvp(teams[side],mvp)
		var captain: Dictionary=teams[side][0] if not teams[side].is_empty() else {}
		var heading:=Matchroom.label(cols[side*2],"team_"+str(captain.get("name","A" if side==0 else "B")),15,Matchroom.Broadcast.team_tint(side))
		heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		for p in teams[side]:
			var player: Dictionary=p.duplicate(false)
			var elo := rating(ui.career,p)
			player["elo"]=int(elo["elo"])
			player["elo_current"]=bool(elo["current"])
			player["captain"]=p==teams[side][0]
			# Do not substitute current history/matches or avatar for an old slot.
			var award:=MVPBadge.kind(str(p["id"]),mvp,team_best)
			var recorded:=func(box,payload): _recorded_strip(ui,box,payload,side,award,str(payload.get("id",""))==focus)
			Matchroom.player(ui,cols[side*2],player,{},true,_open_player.bind(ui,dialog,p),recorded,side,true)
	var middle: VBoxContainer=cols[1]
	_archive_summary(ui,dialog,middle,card,best,focus)
	_team_comparison(ui,middle,teams)
	if review.is_valid():
		Matchroom.action(middle,loc(ui,"СМОТРЕТЬ РАУНДЫ","WATCH DEMO"),review,true)
	build(ui,dialog,scoreboard,card,focus,width)

static func _archive_columns(parent: Control,width: float) -> Array:
	var columns: BoxContainer=HBoxContainer.new() if width>=1000.0 else VBoxContainer.new()
	columns.name="MatchroomColumns"
	columns.add_theme_constant_override("separation",10)
	parent.add_child(columns)
	var middle := Matchroom.column(columns)
	middle.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	middle.add_theme_constant_override("separation",6)
	var roster_parent: Control=columns
	if width<1000.0:
		var pair: BoxContainer=HBoxContainer.new() if width>=720.0 else VBoxContainer.new()
		pair.add_theme_constant_override("separation",10)
		columns.add_child(pair)
		roster_parent=pair
	var left := Matchroom.column(roster_parent)
	var right := Matchroom.column(roster_parent)
	for roster in [left,right]:
		roster.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		roster.add_theme_constant_override("separation",5)
	if width>=1000.0:
		columns.move_child(left,0)
		left.size_flags_stretch_ratio=1.2
		right.size_flags_stretch_ratio=1.2
		middle.size_flags_stretch_ratio=0.85
	return [left,middle,right]

# Separate the real match performance from the current last-20 form.
static func _recorded_strip(ui,box: Control,p: Dictionary,side: int,award: String,featured: bool) -> void:
	var strip:=PanelContainer.new()
	var tint:=Matchroom.Broadcast.team_tint(side)
	var accent:=MVPBadge.GOLD if award=="MVP" else MVPBadge.SILVER if award=="TEAM MVP" else tint
	var skin:=Matchroom.Broadcast.skin(Color("#14202c"),accent,3,featured or not award.is_empty())
	strip.add_theme_stylebox_override("panel",skin)
	box.add_child(strip)
	var row:=_row(strip)
	var score:=_label(row,"K/D/A "+_metric(p,"kills")+"/"+_metric(p,"deaths")+"/"+_metric(p,"assists"),0,Design.WHITE,12)
	score.add_theme_font_override("font",Matchroom.bold())
	score.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	score.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	score.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var rtg:=_metric(p,"rating")
	var ink:=Design.MUTED if rtg=="—" else MVPBadge.GOLD if award=="MVP" else Color("#91e6ad") if float(rtg)>=1.15 else Color("#f39aa5") if float(rtg)<0.85 else Design.WHITE
	if not award.is_empty():
		var marker:=_label(row,"★ MVP" if award=="MVP" else "✦ TEAM MVP",0,accent,10)
		marker.tooltip_text=MVPBadge.description(award,ui.ui_language=="ru")
		marker.mouse_filter=Control.MOUSE_FILTER_PASS
	_label(row,"RTG "+rtg,0,ink,12)
	strip.tooltip_text=loc(ui,"Статистика именно этого матча","Statistics from this match")
	strip.mouse_filter=Control.MOUSE_FILTER_PASS

static func _archive_summary(ui,dialog: Window,parent: Control,card: Dictionary,best: Dictionary,focus: String) -> void:
	var map_name:=str(card.get("map",""))
	var hero:=Matchroom.panel(parent,Color("#14202c"))
	var image:=Matchroom.Art.view(Matchroom.Art.map_art(map_name),Vector2(0,100))
	image.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero.add_child(image)
	var title:=Matchroom.label(hero,map_name.to_upper(),21,Design.WHITE)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var score:=Matchroom.horizontal(hero,8)
	score.alignment=BoxContainer.ALIGNMENT_CENTER
	var a:=int(card["our_score"])
	var b:=int(card["enemy_score"])
	Matchroom.label(score,str(a),27,Matchroom.ResultBadge.tint(Matchroom.ResultBadge.outcome(a,b)))
	Matchroom.label(score,":",20,Design.MUTED)
	Matchroom.label(score,str(b),27,Matchroom.ResultBadge.tint(Matchroom.ResultBadge.outcome(b,a)))
	var caption:=Matchroom.label(hero,loc(ui,"ИТОГ МАТЧА · %d РАУНДОВ","FINAL RESULT · %d ROUNDS")%(a+b),11,Design.MUTED)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var start_caption:=MatchDate.description(card,ui.ui_language=="ru")
	var date_label:=Matchroom.label(hero,start_caption,10,Design.MUTED)
	date_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if not best.is_empty():
		var spotlight:=Matchroom.panel(parent,Color("#30271c"))
		var frame:=spotlight.get_parent() as PanelContainer
		frame.add_theme_stylebox_override("panel",Matchroom.Broadcast.skin(Color("#30271c"),MVPBadge.GOLD,7,true))
		Matchroom.label(spotlight,loc(ui,"ЛУЧШИЙ ИГРОК МАТЧА","MATCH MVP"),11,MVPBadge.GOLD)
		var row:=Matchroom.horizontal(spotlight,7)
		row.add_child(Matchroom.avatar(ui,best,Vector2(46,46)))
		var info:=Matchroom.column(row)
		var nick:=Matchroom.action(info,str(best.get("name",best.get("id",""))),_open_player.bind(ui,dialog,best))
		nick.name="NewsMatchMVPProfile"
		ClubBadge.attach_recorded(ui,nick,best)
		nick.alignment=HORIZONTAL_ALIGNMENT_LEFT
		nick.custom_minimum_size.y=24
		nick.add_theme_font_size_override("font_size",16)
		nick.add_theme_color_override("font_color",MVPBadge.GOLD)
		nick.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		nick.tooltip_text=loc(ui,"Открыть профиль MVP","Open MVP profile")
		Matchroom.label(info,"RTG "+_metric(best,"rating")+"  ·  "+_metric(best,"kills")+"/"+_metric(best,"deaths")+"/"+_metric(best,"assists"),12,MVPBadge.GOLD)
		if str(best.get("id",""))==focus:
			Matchroom.label(spotlight,loc(ui,"Герой новости","Featured player"),11,Design.MUTED)
	# Archive status is already conveyed by the dialog's source line.

# Small indicator on a fixed 0–2 rating scale, never a new rating calculation.
static func _rating_cell(parent: Control,value: String,ink: Color) -> Label:
	var cell:=VBoxContainer.new()
	cell.custom_minimum_size.x=WIDTHS[4]
	cell.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cell.add_theme_constant_override("separation",1)
	parent.add_child(cell)
	var metric:=_label(cell,value,WIDTHS[4],ink,14)
	if value=="—": return metric
	var meter:=ProgressBar.new()
	meter.max_value=2.0
	meter.step=0.0
	meter.value=clampf(float(value),0.0,2.0)
	meter.show_percentage=false
	meter.custom_minimum_size.y=3
	meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	meter.add_theme_stylebox_override("background",_style(Color("#293847"),Color("#293847")))
	meter.add_theme_stylebox_override("fill",_style(ink,ink))
	cell.add_child(meter)
	return metric

# Compare recorded team totals only when every player has that metric.
static func _team_value(team: Array,key: String,average: bool=false) -> float:
	if team.size()!=5: return -1.0
	var total:=0.0
	for player in team:
		var v: Variant=player.get(key)
		if not (v is int or v is float) or not is_finite(float(v)) or float(v)<0.0: return -1.0
		total+=float(v)
	return total/float(team.size()) if average else total

static func _team_comparison(ui,parent: Control,teams: Array) -> void:
	var box:=Matchroom.panel(parent,Color("#142334"))
	Matchroom.label(box,loc(ui,"СРАВНЕНИЕ КОМАНД","TEAM COMPARISON"),12,Design.WHITE)
	for key in ["kills","assists","rating"]:
		var average: bool=key=="rating"
		var a:=_team_value(teams[0],key,average)
		var b:=_team_value(teams[1],key,average)
		if a<0.0 or b<0.0: continue
		var row:=_row(box)
		var left:=_label(row,"%.2f"%a if average else str(int(a)),42,Matchroom.Broadcast.HOME,14)
		left.add_theme_font_override("font",Matchroom.bold())
		var name:=_label(row,loc(ui,"УБИЙСТВА","KILLS") if key=="kills" else loc(ui,"АССИСТЫ","ASSISTS") if key=="assists" else loc(ui,"СР. RTG","AVG RTG"),0,Design.MUTED,10)
		name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var right:=_label(row,"%.2f"%b if average else str(int(b)),42,Matchroom.Broadcast.AWAY,14)
		right.add_theme_font_override("font",Matchroom.bold())
		var track:=HBoxContainer.new()
		track.add_theme_constant_override("separation",2)
		box.add_child(track)
		for side in range(2):
			var segment:=ColorRect.new()
			segment.color=Matchroom.Broadcast.team_tint(side)
			segment.custom_minimum_size.y=4
			segment.mouse_filter=Control.MOUSE_FILTER_IGNORE
			segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			segment.size_flags_stretch_ratio=maxf(0.01,a if side==0 else b)
			segment.visible=(a if side==0 else b)>0.0
			track.add_child(segment)
		track.visible=a+b>0.0
