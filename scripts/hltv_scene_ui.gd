extends RefCounted
const ClubBadge = preload("res://scripts/professional_club_badge.gd")

const ClubNames = preload("res://scripts/game_data.gd")

# HLTV-inspired editorial directory. All positions, teams and news are read
# from the existing career; the UI neither advances time nor creates results.
const UI = preload("res://scripts/interface_ui.gd")
const D = preload("res://scripts/cyber_design.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Contract = preload("res://scripts/career_contract_data.gd")
const Stats = preload("res://scripts/pro_stats.gd")
const Dossier = preload("res://scripts/identity_pro_dossier.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const INK := Color("#e6edf5")
const MUTED := Color("#a1afbf")
const BLUE := Color("#89caff")
const LINE := Color("#354758")
const DARK := Color("#162331")
const ROW := Color("#203245")
const HEADER := Color("#29435c")
const TILE := Color("#1b2a37")
const ELO_INK := Color("#d9c18e")
const METRIC_SPECS := [["K/D","kd","Убийства / смерти"],["ADR","adr","Средний урон за раунд"],["AVG","avg_kills","Среднее число убийств за карту"],["RTG","rating","Средний рейтинг официальных карт"]]
const PER_PAGE := 20
const CARD_PAGE := 6
const RANK_PAGE := 30
const RAIL_WIDTH := 360.0
const ROW_BUDGET_USEC := 2000
const ROW_BATCH_LIMIT := 3
const SORT_KEYS := ["rank","rating","wins","titles","name"]

static func block(parent: Control, fill: Color, padding: int=8) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin := UI.surface(fill,LINE,3)
	skin.bg_color=fill
	skin.border_color=LINE
	skin.set_border_width_all(1)
	skin.set_content_margin_all(padding)
	skin.shadow_size=0
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",4)
	panel.add_child(body)
	return body

static func text(ui,parent: Control,value: String,px: int=13,tint: Color=INK,strong: bool=false,expand: bool=false) -> Label:
	var item: Label=ui._label(value,px,tint,strong)
	item.text=value
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_size_override("font_size",px)
	item.add_theme_color_override("font_color",tint)
	if expand:
		item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		item.autowrap_mode=TextServer.AUTOWRAP_OFF
		item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		item.tooltip_text=value
	parent.add_child(item)
	return item

static func heading(ui,parent: Control,value: String,detail: String="") -> VBoxContainer:
	var bar := block(parent,HEADER,5)
	var frame := bar.get_parent() as PanelContainer
	var skin := frame.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	skin.border_width_left=3
	skin.border_color=BLUE.darkened(0.35)
	frame.add_theme_stylebox_override("panel",skin)
	var row := HBoxContainer.new()
	bar.add_child(row)
	text(ui,row,value,17,INK,true,true)
	if not detail.is_empty(): text(ui,row,detail,12,MUTED)
	return bar

static func link(ui,parent: Control,value: String,callback: Callable,expand: bool=false) -> Button:
	var item: Button=ui._button("",callback,false)
	item.text=value
	item.tooltip_text=value
	item.custom_minimum_size.y=32
	item.add_theme_font_size_override("font_size",13)
	item.alignment=HORIZONTAL_ALIGNMENT_LEFT
	item.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	item.clip_text=true
	item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if expand: item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for state in ["normal","hover","pressed","hover_pressed"]:
		var fill := DARK if state=="normal" else HEADER
		var skin := UI.surface(fill,LINE if state=="normal" else BLUE,3)
		skin.bg_color=fill
		skin.border_color=LINE if state=="normal" else BLUE
		skin.set_content_margin_all(6)
		skin.shadow_size=0
		item.add_theme_stylebox_override(state,skin)
	item.add_theme_color_override("font_color",INK)
	item.add_theme_color_override("font_hover_color",BLUE)
	parent.add_child(item)
	return item

# Aggregate once per official archive revision, not once per player tile.
# All HLTV views share one validated archive per career revision. No copied
# scoreboards, no persistent save data, no bypass of identity validation.
static func archive_cache(ui) -> Dictionary:
	var raw: Variant=ui.career.get("pro_stats",{})
	var archive: Dictionary=raw if raw is Dictionary else {}
	var maps: Variant=archive.get("maps",[])
	var revision := [int(ui.career.get("day",1)),int(archive.get("serial",0)),maps.size() if maps is Array else 0]
	var cached: Dictionary=ui.get_meta("hltv_archive_cache",{})
	if is_same(cached.get("archive"),archive) and is_same(cached.get("source"),maps) and cached.get("revision",[])==revision:
		return cached
	cached={"archive":archive,"source":maps,"revision":revision,"valid":Dossier.valid_maps(ui.career)}
	ui.set_meta("hltv_archive_cache",cached)
	return cached

static func filtered(ui,days: int=0,tier: String="",map_name: String="",event_name: String="",team: String="") -> Array:
	var valid: Array=archive_cache(ui)["valid"]
	if days<=0 and tier.is_empty() and map_name.is_empty() and event_name.is_empty() and team.is_empty(): return valid.duplicate()
	return Stats.filter_validated(valid,int(ui.career.get("day",1)),days,tier,map_name,event_name,team)

static func archive_groups(ui,key: String) -> Array:
	var cached := archive_cache(ui)
	var field := "groups_"+key
	if not cached.has(field): cached[field]=Stats.groups(cached["valid"],key)
	return cached[field]

static func player_index(ui) -> Dictionary:
	var cached := archive_cache(ui)
	if not cached.has("players"):
		var index := {}
		for entry in Stats.rankings(cached["valid"]):
			index[str(entry["id"])]=entry
		cached["players"]=index
	return cached["players"]

# Only one aggregate for the current filter combination. Sorting/paging and
# changing the minimum map count do not rescan all scoreboards.
static func ranked_players(ui,maps: Array,opts: Dictionary) -> Array:
	var cached := archive_cache(ui)
	var key := [int(opts.get("days",0)),str(opts.get("tier","")),str(opts.get("map","")),str(opts.get("event","")),str(opts.get("team",""))]
	var totals: Array
	if key==[0,"","","",""]:
		totals=player_index(ui).values()
	else:
		if cached.get("rank_filter",[])!=key:
			cached["rank_filter"]=key
			cached["rank_totals"]=Stats.rankings(maps,1,"","rating",str(opts.get("team","")))
		totals=cached["rank_totals"]
	return Stats.select_rankings(totals,int(opts.get("min",1)),str(opts.get("query","")),str(opts.get("sort","rating")))

static func metric(p: Dictionary,key: String) -> String:
	if int(p.get("maps",0))<=0: return "—"
	return ("%.1f" if key in ["adr","avg_kills"] else "%.2f")%float(p.get(key,0))

static func open_player(ui,id: String) -> void:
	ui.set_meta("hltv_pending_player",id)
	ui._open_career_page("PRO_STATS")
	if ui.has_meta("hltv_pending_player"): ui.remove_meta("hltv_pending_player")

# FACEIT is account rating, not the professional OVR or official match rating.
# The human's primary account is the same one used by Pro.lineup.
static func faceit_elo(ui,id: String,profile: Dictionary={}) -> int:
	if id.is_empty(): return -1
	if id=="you": return int(Accounts.primary(ui.career,"elo",-1))
	var person: Dictionary=profile
	if person.is_empty() or bool(person.get("_ui_roster_preview",false)):
		person=Accounts.alias_record(ui.career,id) if id.begins_with("npc_alt_") else Accounts.owner(ui.career,id)
	if person.is_empty() or bool(person.get("faceit_no_account",false)) or person.has("retired_day"): return -1
	return int(person.get("elo",-1))

static func faceit_strip(ui,parent: Control,id: String,profile: Dictionary={},expand: bool=true) -> void:
	var elo := faceit_elo(ui,id,profile)
	var caption := "%d ELO"%elo if elo>=100 else "FACEIT —"
	var b := link(ui,parent,caption,Callable(ui,"_open_context_profile").bind(id,"FACEIT"),expand)
	b.name="HLTVFaceitRank_"+id
	compact_skin(b,TILE)
	b.custom_minimum_size=Vector2(92,22)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL if expand else Control.SIZE_FILL
	b.alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size",12)
	b.add_theme_color_override("font_color",ELO_INK if elo>=100 else MUTED)
	if elo>=100:
		b.icon=LevelBadge.texture(elo)
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",20)
		b.tooltip_text=LevelBadge.description(elo,true)+"\nОткрыть профиль FACEIT"
	else:
		b.tooltip_text="Нет доступного рейтинга FACEIT"
		b.disabled=true

# All four values are one button: the decorative grid never intercepts input.
static func player_metrics(ui,parent: Control,id: String,profile: Dictionary={}) -> void:
	faceit_strip(ui,parent,id,profile)
	var p: Dictionary=player_index(ui).get(id,{})
	var b := link(ui,parent,"",open_player.bind(ui,id),true)
	b.name="HLTVPlayerMetrics_"+id
	b.custom_minimum_size=Vector2(96,60)
	b.tooltip_text="Официальные карты: %d\nK/D — убийства / смерти; ADR — урон за раунд; AVG — убийства за карту; RTG — рейтинг движка. Открыть статистику."%int(p.get("maps",0))
	var inset := MarginContainer.new()
	inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for edge in ["left","right","top","bottom"]: inset.add_theme_constant_override("margin_"+edge,4)
	b.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var grid := GridContainer.new()
	grid.columns=2
	grid.mouse_filter=Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation",4)
	grid.add_theme_constant_override("v_separation",1)
	inset.add_child(grid)
	for spec in [["K/D","kd"],["ADR","adr"],["AVG","avg_kills"],["RTG","rating"]]:
		var cell := VBoxContainer.new()
		cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation",0)
		grid.add_child(cell)
		var key := str(spec[1])
		var label := text(ui,cell,str(spec[0]),10,MUTED,true)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var tint := INK if not p.is_empty() else MUTED
		if key=="rating" and not p.is_empty():
			var rating := float(p.get("rating",0))
			tint=D.GREEN if rating>=1.15 else (D.RED if rating<0.90 else INK)
		var value := text(ui,cell,metric(p,key),13,tint,true)
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	# Button is not a Container; its child minimum does not propagate automatically.
	var minimum := inset.get_combined_minimum_size()
	b.custom_minimum_size=Vector2(maxf(96.0,minimum.x),maxf(60.0,minimum.y))

static func masthead(ui,parent: Control,active: String) -> void:
	var mast := block(parent,DARK,5)
	var nav := HFlowContainer.new()
	nav.add_theme_constant_override("h_separation",5)
	nav.add_theme_constant_override("v_separation",4)
	mast.add_child(nav)
	var brand := text(ui,nav,"HLTV",26,BLUE,true)
	brand.custom_minimum_size=Vector2(70,28)
	brand.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	brand.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	for entry in [["Команды","SCENE"],["Рейтинг","CLUBS"],["Турниры","TOURNAMENTS"],["Статистика","PRO_STATS"],["Контракты","CAREER"],["Состав","ROSTER"],["Рынок клубов","MARKET"]]:
		var b := link(ui,nav,str(entry[0]),Callable(ui,"_open_career_page").bind(str(entry[1])))
		b.custom_minimum_size=Vector2(155 if str(entry[1])=="MARKET" else 122,28)
		b.alignment=HORIZONTAL_ALIGNMENT_CENTER
		D.Portal.tab(b,str(entry[1])==active)
	var results := link(ui,nav,"Результаты",open_results.bind(ui,0))
	results.custom_minimum_size=Vector2(124,34)
	results.alignment=HORIZONTAL_ALIGNMENT_CENTER
	D.Portal.tab(results,false)

static func rank_index(rankings: Array) -> Dictionary:
	var result := {}
	for entry in rankings: result[str(entry["tag"])]=entry
	return result

static func _club_row(ui,parent: Control,team: Dictionary,rank: Dictionary,contract: Dictionary,alternate: bool,context: Dictionary={}) -> void:
	var tag := str(team.get("tag",""))
	if tag.is_empty(): return
	var body := block(parent,ROW if alternate else DARK,8)
	body.name="HLTVSceneTeam_"+tag
	var frame := body.get_parent() as PanelContainer
	var team_skin := frame.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	team_skin.border_width_left=3
	team_skin.border_color=BLUE.darkened(0.45)
	frame.add_theme_stylebox_override("panel",team_skin)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation",10)
	body.add_child(head)
	var position := text(ui,head,"#%d"%int(rank["rank"]) if rank.has("rank") else "—",22,BLUE,true)
	position.custom_minimum_size.x=48
	position.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	position.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var title := link(ui,head,str(team.get("name",tag))+"  ›",Callable(ui,"_open_club_page").bind(tag),true)
	title.name="HLTVSceneClub_"+tag
	title.icon=Art.logo(tag)
	title.expand_icon=true
	title.add_theme_constant_override("icon_max_width",38)
	title.add_theme_font_size_override("font_size",19)
	title.custom_minimum_size.y=46
	title.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	title.tooltip_text=str(team.get("name",tag))+" · Открыть клуб"
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation",1)
	head.add_child(details)
	text(ui,details,"%d очков"%int(rank["points"]) if rank.has("points") else "Нет очков",15,INK,true)
	text(ui,details,"Рейтинг состава · %d"%int(team.get("rating",rank.get("rating",0))),11,MUTED)
	var tier := str(team.get("tier",rank.get("tier","")))
	if not tier.is_empty(): text(ui,details,tier,11,BLUE,true)
	if tag==str(contract.get("tag","")): text(ui,body,"ВАША КОМАНДА",11,D.GREEN,true)
	var roster := GridContainer.new()
	# D.width excludes the shell, but not the directory rails.
	var available := D.width(ui)
	if available>=1500.0: available-=560.0
	elif available>=1180.0: available-=300.0
	roster.columns=5 if available>=660.0 else (3 if available>=400.0 else 2)
	roster.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	roster.add_theme_constant_override("h_separation",5)
	roster.add_theme_constant_override("v_separation",4)
	body.add_child(roster)
	var own: bool=tag==str(contract.get("tag","")) and int(Contract.state(ui.career)["bench_since"])==0
	var lineup: Array=team["_ui_lineup"] if not own and team.has("_ui_lineup") else Pro.lineup(ui.career,team,own)
	for member in lineup:
		var id := str(member.get("id",""))
		var nick := str(member.get("name",id))
		var tile := block(roster,TILE,4)
		tile.add_theme_constant_override("separation",3)
		var player: Button=ui._profile_button(id,nick,48,96)
		ClubBadge.attach_current(ui,player,id,true,ClubBadge.INLINE_SIZE,context)
		player.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		player.custom_minimum_size.y=46
		player.add_theme_font_size_override("font_size",13)
		var player_skin := UI.surface(TILE,LINE,3)
		player_skin.bg_color=TILE
		player_skin.set_border_width_all(0)
		player_skin.set_content_margin_all(4)
		player.add_theme_stylebox_override("normal",player_skin)
		var hover_skin := UI.surface(HEADER,BLUE,3)
		hover_skin.bg_color=HEADER
		hover_skin.set_content_margin_all(4)
		player.add_theme_stylebox_override("hover",hover_skin)
		tile.add_child(player)
		player_metrics(ui,tile,id,member)
	if lineup.is_empty(): text(ui,roster,"Состав пока не опубликован",12,MUTED)

# The catalog spends its space on clubs, not repeated headings and card chrome.
static var _compact_styles: Dictionary={}

static func compact_skin(button: Button,fill: Color=Color.TRANSPARENT) -> void:
	button.add_theme_font_size_override("font_size",12)
	button.clip_text=true
	button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var tint := fill if state in ["normal","disabled"] else HEADER
		if not _compact_styles.has(tint):
			var skin := UI.surface(tint,LINE,2)
			skin.bg_color=tint
			skin.set_border_width_all(0)
			skin.set_content_margin_all(2)
			_compact_styles[tint]=skin
		button.add_theme_stylebox_override(state,_compact_styles[tint])

static func catalog_width(ui) -> float:
	var available := D.width(ui)
	return available-RAIL_WIDTH-8.0 if available>=1400.0 else available

static func compact_player(ui,parent: Control,member: Dictionary,index: Dictionary,context: Dictionary={}) -> void:
	var id := str(member.get("id",""))
	var nick := str(member.get("name",id))
	var p: Dictionary=index.get(id,{})
	var cell := VBoxContainer.new()
	cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cell.custom_minimum_size.x=116
	cell.add_theme_constant_override("separation",1)
	parent.add_child(cell)
	# Five roster cells share the width remaining after the fixed club column.
	# Inline rank on wide tables, stacked rank only where it would truncate names.
	var inline_rank := catalog_width(ui)>=1130.0
	var identity: Control=cell
	if inline_rank:
		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation",3)
		header.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cell.add_child(header)
		identity=header
	var player: Button=ui._profile_button(id,nick,24,76 if inline_rank else 90)
	ClubBadge.attach_current(ui,player,id,true,ClubBadge.INLINE_SIZE,context)
	player.name="HLTVCompactPlayer_"+id
	player.icon=D.Portal.portrait(ui,id)
	player.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	compact_skin(player)
	player.custom_minimum_size.y=44
	player.add_theme_constant_override("icon_max_width",38)
	identity.add_child(player)
	faceit_strip(ui,identity,id,member,not inline_rank)
	var b := link(ui,cell,"",open_player.bind(ui,id),true)
	b.name="HLTVPlayerMetrics_"+id
	compact_skin(b,TILE)
	b.custom_minimum_size.y=30
	b.tooltip_text="%s · %d карт\nK/D %s · ADR %s\nAVG %s · RTG %s\nОткрыть статистику"%[nick,int(p.get("maps",0)),metric(p,"kd"),metric(p,"adr"),metric(p,"avg_kills"),metric(p,"rating")]
	var values := HBoxContainer.new()
	values.mouse_filter=Control.MOUSE_FILTER_IGNORE
	values.add_theme_constant_override("separation",1)
	b.add_child(values)
	values.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for spec in METRIC_SPECS:
		var key := str(spec[1])
		var value := metric(p,key)
		# Integers in the dense list, full precision on hover and in the profile.
		if key in ["adr","avg_kills"] and int(p.get("maps",0))>0:
			value="%.0f"%float(p.get(key,0))
		var tint := MUTED if value=="—" else INK
		if key=="rating" and value!="—":
			var rating := float(p.get(key,0))
			tint=D.GREEN if rating>=1.15 else (D.RED if rating<0.90 else INK)
		var column := VBoxContainer.new()
		column.mouse_filter=Control.MOUSE_FILTER_IGNORE
		column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation",0)
		values.add_child(column)
		var title := text(ui,column,str(spec[0]),10,MUTED,true,true)
		title.tooltip_text=str(spec[2])
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var label := text(ui,column,value,12,tint,key=="rating",true)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	b.custom_minimum_size.y=maxf(30.0,values.get_combined_minimum_size().y)

static func compact_club_row(ui,parent: Control,team: Dictionary,rank: Dictionary,contract: Dictionary,index: Dictionary,alternate: bool,context: Dictionary={}) -> void:
	var tag := str(team.get("tag",""))
	if tag.is_empty(): return
	var body := block(parent,ROW if alternate else DARK,3)
	body.name="HLTVSceneTeam_"+tag
	var available := catalog_width(ui)
	var horizontal := available>=825.0
	var row := D.row(body,horizontal,4)
	var identity := HBoxContainer.new()
	identity.add_theme_constant_override("separation",3)
	identity.custom_minimum_size.x=192 if horizontal else 0
	identity.size_flags_horizontal=Control.SIZE_FILL if horizontal else Control.SIZE_EXPAND_FILL
	row.add_child(identity)
	var position := text(ui,identity,"#%d"%int(rank["rank"]) if rank.has("rank") else "—",15,BLUE,true)
	position.custom_minimum_size.x=38
	position.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	position.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var club := VBoxContainer.new()
	club.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	club.add_theme_constant_override("separation",0)
	identity.add_child(club)
	var title := link(ui,club,str(team.get("name",tag)),Callable(ui,"_open_club_page").bind(tag),true)
	title.name="HLTVSceneClub_"+tag
	compact_skin(title)
	title.icon=Art.logo(tag)
	title.expand_icon=true
	title.add_theme_constant_override("icon_max_width",23)
	title.custom_minimum_size.y=25
	title.add_theme_font_size_override("font_size",16)
	title.tooltip_text=str(team.get("name",tag))+" · Открыть клуб"
	var detail := "%s · %d оч. · %d OVR"%[str(team.get("tier",rank.get("tier","—"))),int(rank.get("points",0)),int(team.get("rating",rank.get("rating",0)))]
	var own := tag==str(contract.get("tag",""))
	if own: detail="● "+detail
	var caption := text(ui,club,detail,10,D.GREEN if own else MUTED,false,true)
	caption.tooltip_text=detail
	var roster := GridContainer.new()
	roster.columns=5 if horizontal or available>=620.0 else (3 if available>=380.0 else 2)
	roster.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	roster.add_theme_constant_override("h_separation",4)
	roster.add_theme_constant_override("v_separation",2)
	row.add_child(roster)
	var human:=own and int(Contract.state(ui.career)["bench_since"])==0
	var lineup: Array=team["_ui_lineup"] if not human and team.has("_ui_lineup") else Pro.lineup(ui.career,team,human)
	for member in lineup: compact_player(ui,roster,member,index,context)
	if lineup.is_empty(): text(ui,roster,"Состав пока не опубликован",12,MUTED)

# Ranking is a real table; no roster lookups or avatar allocation for its rows.
static func _rank_cell(ui,parent: Control,value: String,width: float,tint: Color=MUTED,strong: bool=false) -> Label:
	var item := text(ui,parent,value,14,tint,strong)
	item.custom_minimum_size.x=width
	item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	item.autowrap_mode=TextServer.AUTOWRAP_OFF
	item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return item

static func _rank_row(ui,parent: Control,team: Dictionary,wide: bool,alternate: bool,header: bool=false) -> void:
	var box := block(parent,HEADER if header else (ROW if alternate else DARK),3)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	box.add_child(row)
	_rank_cell(ui,row,"В мире" if header else "#%d"%int(team.rank) if team.get("rank")!=null and int(team.rank)>0 else "—",56,BLUE,true)
	if header:
		text(ui,row,"Команда",14,INK,true,true)
	else:
		var tag := str(team.get("tag",""))
		var title := link(ui,row,str(team.get("name",tag)),Callable(ui,"_open_club_page").bind(tag),true)
		title.name="HLTVSceneClub_"+tag
		title.icon=Art.logo(tag)
		title.expand_icon=true
		title.add_theme_constant_override("icon_max_width",40)
		compact_skin(title)
		title.custom_minimum_size.y=48
		title.add_theme_font_size_override("font_size",16)
	_rank_cell(ui,row,"Тир" if header else str(team.get("tier","—")),44,BLUE,header)
	_rank_cell(ui,row,"Очки" if header else str(int(team.get("points",0))),78,INK,true)
	_rank_cell(ui,row,"Состав" if header else str(int(team.get("rating",0))),66,INK,header)
	if wide:
		_rank_cell(ui,row,"Победы" if header else "%d / %d"%[int(team.get("wins",0)),int(team.get("series",0))],94,D.GREEN if not header else MUTED,header)
		_rank_cell(ui,row,"Трофеи" if header else str(int(team.get("titles",0))),68,D.GOLD if not header else MUTED,header)

static func _render(ui,list: VBoxContainer,teams: Array,ranks: Dictionary,state: Dictionary,counter: Label,previous: Button,next: Button) -> void:
	# A detached/old list owns no live row jobs. Search/sort cancel the old timer.
	if list.is_in_group("hltv_building"): list.remove_from_group("hltv_building")
	list.custom_minimum_size.y=0.0
	for child in list.get_children():
		if child is Timer: child.stop()
		list.remove_child(child)
		child.queue_free()
	var query := str(state.get("query","")).strip_edges().to_lower()
	var tier := str(state.get("tier",""))
	var filtered: Array=[]
	for team in teams:
		var tag := str(team.get("tag",""))
		var rank: Dictionary=ranks.get(tag,{})
		if not tier.is_empty() and str(rank.get("tier",team.get("tier","")))!=tier: continue
		if not query.is_empty() and not (str(team.get("name","")).to_lower().contains(query) or tag.to_lower().contains(query)): continue
		filtered.append(team)
	var ranking: bool=bool(state.get("ranking",false))
	var sort_key := str(state.get("sort","rank"))
	filtered.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var ra: Dictionary=ranks.get(str(a.get("tag","")),{})
		var rb: Dictionary=ranks.get(str(b.get("tag","")),{})
		if sort_key=="name":
			var na:=str(a.get("name","")).to_lower()
			var nb:=str(b.get("name","")).to_lower()
			if na!=nb: return na<nb
		elif sort_key!="rank":
			var va:=int(ra.get(sort_key,a.get(sort_key,0)))
			var vb:=int(rb.get(sort_key,b.get(sort_key,0)))
			if va!=vb: return va>vb
		var pa:=int(ra.get("rank",99999))
		var pb:=int(rb.get("rank",99999))
		if pa!=pb: return pa<pb
		return str(a.get("tag",""))<str(b.get("tag","")))
	var compact := bool(state.get("compact",true))
	var page_size := RANK_PAGE if ranking else (PER_PAGE if compact else CARD_PAGE)
	var pages := maxi(1,ceili(float(filtered.size())/float(page_size)))
	var page := clampi(int(state.get("page",0)),0,pages-1)
	state["page"]=page
	var first := page*page_size
	counter.text="%d–%d / %d"%[first+1 if not filtered.is_empty() else 0,mini(first+page_size,filtered.size()),filtered.size()]
	counter.tooltip_text="Страница %d из %d. Показаны номера строк; места клубов — среди всех тиров."%[page+1,pages]
	previous.disabled=page==0
	next.disabled=page>=pages-1
	var contract: Dictionary=Contract.state(ui.career)["contract"]
	var wide := D.width(ui)>=780.0
	if ranking and not filtered.is_empty(): _rank_row(ui,list,{},wide,false,true)
	var index: Dictionary=player_index(ui) if compact and not ranking and not filtered.is_empty() else {}
	var context:=ClubBadge.ui_context(ui.career,false) if not ranking and not filtered.is_empty() else {}
	if not ranking and compact and not filtered.is_empty():
		var legend := block(list,HEADER,4)
		var guide := text(ui,legend,"МЕСТО / КЛУБ / ОЧКИ  ·  FACEIT: уровень и ELO  ·  K/D: убийства/смерти  ·  ADR: урон/раунд  ·  AVG: убийства/карта  ·  RTG: рейтинг",11,INK,true)
		guide.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if filtered.is_empty():
		var empty := block(list,DARK)
		text(ui,empty,"Команды не найдены" if not query.is_empty() else "Нет команд в этой категории",14,MUTED)
		state.erase("_render_height")
		return
	# Keep the old vertical extent while a clock refresh streams the same page.
	# This preserves the user's scroll position, even before the last row exists.
	var height_key := [page,query,tier,sort_key,compact,ranking]
	if bool(ui.get("live_page_refreshing")) and state.get("_height_key",[])==height_key:
		list.custom_minimum_size.y=float(state.get("_render_height",0.0))
	var job := {"cursor":first,"end":mini(first+page_size,filtered.size()),"teams":filtered,"ranks":ranks,"ranking":ranking,"compact":compact,"wide":wide,"contract":contract,"index":index,"context":context,"height_key":height_key}
	# A frame-local budget, not a reduction in page size. All rows remain clickable.
	# Keep construction synchronous when used in an unattached editor preview.
	if not list.is_inside_tree():
		while int(job["cursor"])<int(job["end"]):
			_append_rows(ui,list,job)
		return
	list.add_to_group("hltv_building")
	var timer := Timer.new()
	timer.name="HLTVRowBudget"
	timer.wait_time=0.001
	timer.one_shot=false
	list.add_child(timer)
	timer.timeout.connect(_row_tick.bind(ui,list,job,state,timer))
	_row_tick(ui,list,job,state,timer)
	if not timer.is_queued_for_deletion(): timer.start()

static func _append_rows(ui,list: VBoxContainer,job: Dictionary) -> void:
	var started := Time.get_ticks_usec()
	var count := 0
	while int(job["cursor"])<int(job["end"]):
		var i := int(job["cursor"])
		var team: Dictionary=job["teams"][i]
		var rank: Dictionary=job["ranks"].get(str(team.get("tag","")),{})
		if bool(job["ranking"]):
			_rank_row(ui,list,team,bool(job["wide"]),i%2==1)
		elif bool(job["compact"]):
			compact_club_row(ui,list,team,rank,job["contract"],job["index"],i%2==1,job["context"])
		else:
			_club_row(ui,list,team,rank,job["contract"],i%2==1,job["context"])
		job["cursor"]=i+1
		count+=1
		if count>=ROW_BATCH_LIMIT or Time.get_ticks_usec()-started>=ROW_BUDGET_USEC: break

static func _row_tick(ui,list: VBoxContainer,job: Dictionary,state: Dictionary,timer: Timer) -> void:
	if not is_instance_valid(list) or not list.is_inside_tree() or not is_instance_valid(timer) or timer.is_queued_for_deletion(): return
	_append_rows(ui,list,job)
	if int(job["cursor"])<int(job["end"]): return
	timer.stop()
	list.remove_from_group("hltv_building")
	list.custom_minimum_size.y=0.0
	state["_height_key"]=job["height_key"]
	var content_height := 0.0
	var visible_rows := 0
	for child in list.get_children():
		if child is Control and child.visible:
			content_height+=child.get_combined_minimum_size().y
			visible_rows+=1
	state["_render_height"]=content_height+maxi(0,visible_rows-1)*list.get_theme_constant("separation")
	timer.queue_free()

static func _query_changed(query: String,ui,list: VBoxContainer,teams: Array,ranks: Dictionary,state: Dictionary,counter: Label,previous: Button,next: Button) -> void:
	state["query"]=query
	state["page"]=0
	_render(ui,list,teams,ranks,state,counter,previous,next)

static func _tier_changed(index: int,ui,list: VBoxContainer,teams: Array,ranks: Dictionary,state: Dictionary,counter: Label,previous: Button,next: Button) -> void:
	var filters := ["","T1","T2","T3"]
	state["tier"]=filters[clampi(index,0,filters.size()-1)]
	state["page"]=0
	_render(ui,list,teams,ranks,state,counter,previous,next)

static func _sort_changed(index: int,ui,list: VBoxContainer,teams: Array,ranks: Dictionary,state: Dictionary,counter: Label,previous: Button,next: Button) -> void:
	state["sort"]=SORT_KEYS[clampi(index,0,SORT_KEYS.size()-1)]
	state["page"]=0
	_render(ui,list,teams,ranks,state,counter,previous,next)

static func _turn(delta: int,ui,list: VBoxContainer,teams: Array,ranks: Dictionary,state: Dictionary,counter: Label,previous: Button,next: Button) -> void:
	state["page"]=int(state["page"])+delta
	_render(ui,list,teams,ranks,state,counter,previous,next)

static func directory(ui,parent: Control,source: Array,ranks: Dictionary,filter_tier: bool=false,scope: String="ranking") -> void:
	var teams: Array=source.duplicate()
	teams.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var ra: int=int(ranks.get(str(a.get("tag","")),{}).get("rank",99999))
		var rb: int=int(ranks.get(str(b.get("tag","")),{}).get("rank",99999))
		if ra!=rb: return ra<rb
		return str(a.get("tag",""))<str(b.get("tag","")))
	var controls := block(parent,DARK,4)
	var filters := HFlowContainer.new()
	filters.add_theme_constant_override("h_separation",6)
	filters.add_theme_constant_override("v_separation",5)
	controls.add_child(filters)
	var search := LineEdit.new()
	search.name="HLTVSceneSearch"
	search.placeholder_text="Поиск команды или тега…"
	search.add_theme_font_size_override("font_size",13)
	search.clear_button_enabled=true
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.custom_minimum_size=Vector2(170,30)
	filters.add_child(search)
	var tier_picker := OptionButton.new()
	if filter_tier:
		tier_picker.add_item("Все тиры")
		for tier in ["Tier 1","Tier 2","Tier 3"]: tier_picker.add_item(tier)
		filters.add_child(tier_picker)
	else:
		tier_picker.free()
	var sort_picker := OptionButton.new()
	sort_picker.name="HLTVSceneSort"
	for title in ["По месту в мире","По рейтингу состава","По победам","По трофеям","По названию"]: sort_picker.add_item(title)
	sort_picker.custom_minimum_size=Vector2(146,30)
	filters.add_child(sort_picker)
	var list := VBoxContainer.new()
	list.name="HLTVSceneDirectory"
	list.add_theme_constant_override("separation",2)
	var pager := HBoxContainer.new()
	pager.add_theme_constant_override("separation",8)
	pager.custom_minimum_size.x=210
	filters.add_child(pager)
	parent.add_child(list)
	var previous := Button.new()
	previous.text="‹"
	previous.tooltip_text="Предыдущая страница"
	previous.custom_minimum_size=Vector2(32,30)
	previous.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	pager.add_child(previous)
	var counter := text(ui,pager,"",12,MUTED,true,true)
	counter.custom_minimum_size.x=104
	counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	counter.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var next := Button.new()
	next.text="›"
	next.tooltip_text="Следующая страница"
	next.custom_minimum_size=Vector2(32,30)
	next.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	pager.add_child(next)
	var state_key := "hltv_directory_"+scope
	var state: Dictionary=ui.get_meta(state_key,{"page":0,"query":"","tier":"","sort":"rank"})
	state["ranking"]=filter_tier
	if not filter_tier:
		var density := OptionButton.new()
		density.name="HLTVDensity"
		density.add_item("Список · 20")
		density.add_item("Карточки · 6")
		density.custom_minimum_size=Vector2(122,30)
		filters.add_child(density)
		density.select(0 if bool(state.get("compact",true)) else 1)
		density.item_selected.connect(func(selected: int):
			state["compact"]=selected==0
			state["page"]=0
			_render(ui,list,teams,ranks,state,counter,previous,next))
	sort_picker.select(maxi(0,SORT_KEYS.find(str(state.get("sort","rank")))))
	ui.set_meta(state_key,state)
	search.text=str(state.get("query",""))
	if filter_tier:
		var selected := ["","T1","T2","T3"].find(str(state.get("tier","")))
		tier_picker.select(maxi(0,selected))
	var debounce := Timer.new()
	debounce.one_shot=true
	debounce.wait_time=0.16
	search.add_child(debounce)
	debounce.timeout.connect(func(): _query_changed(search.text,ui,list,teams,ranks,state,counter,previous,next))
	search.text_changed.connect(func(value: String):
		state["query"]=value
		state["page"]=0
		debounce.start())
	search.text_submitted.connect(func(value: String):
		debounce.stop()
		_query_changed(value,ui,list,teams,ranks,state,counter,previous,next))
	if filter_tier:
		tier_picker.item_selected.connect(_tier_changed.bind(ui,list,teams,ranks,state,counter,previous,next))
	sort_picker.item_selected.connect(_sort_changed.bind(ui,list,teams,ranks,state,counter,previous,next))
	previous.pressed.connect(_turn.bind(-1,ui,list,teams,ranks,state,counter,previous,next))
	next.pressed.connect(_turn.bind(1,ui,list,teams,ranks,state,counter,previous,next))
	_render(ui,list,teams,ranks,state,counter,previous,next)

# Cache a small set of validated official results, not full scoreboards.
# Refresh only when the archive changes or the world moves to a new day.
# A five-row sidebar does not need to sort thousands of archived maps.
static func latest_maps(maps: Array,limit: int) -> Array:
	var recent: Array=[]
	for entry in maps:
		var pos := recent.size()
		while pos>0:
			var prior: Dictionary=recent[pos-1]
			if int(entry["day"])<int(prior["day"]) or (int(entry["day"])==int(prior["day"]) and int(entry["id"])<=int(prior["id"])): break
			pos-=1
		if pos>=limit: continue
		recent.insert(pos,entry)
		if recent.size()>limit: recent.pop_back()
	return recent

static func recent_results(ui) -> Array:
	var cached := archive_cache(ui)
	if cached.has("recent"): return cached["recent"]
	var results := latest_maps(cached["valid"],5)
	var preview: Array=[]
	for m in results.slice(0,5):
		preview.append({"id":m["id"],"day":m["day"],"a":m["a"],"b":m["b"],"score_a":m["score_a"],"score_b":m["score_b"],"map":m["map"]})
	cached["recent"]=preview
	return preview

static func open_results(ui,match_id: int=0) -> void:
	ui.set_meta("hltv_pending_match",match_id)
	ui._open_career_page("PRO_STATS")
	if ui.has_meta("hltv_pending_match"): ui.remove_meta("hltv_pending_match")

static func result_team(ui,parent: Control,tag: String,won: bool) -> void:
	var b := link(ui,parent,ClubNames.club_display_name(tag),Callable(ui,"_open_club_page").bind(tag),true)
	b.icon=Art.logo(tag)
	b.expand_icon=true
	compact_skin(b)
	b.custom_minimum_size.y=25
	b.add_theme_constant_override("icon_max_width",20)
	b.add_theme_font_size_override("font_size",12)
	b.add_theme_color_override("font_color",D.GREEN if won else INK)
	b.tooltip_text=ClubNames.club_display_name(tag)+" · Открыть клуб"
	if not ClubBadge.known(tag):
		b.disabled=true
		b.tooltip_text=ClubNames.club_display_name(tag)+" · Клуб больше не доступен"

static func result_score(ui,parent: Control,m: Dictionary,value: String,suffix: String="",won: bool=false) -> Button:
	var score := link(ui,parent,value,open_results.bind(ui,int(m["id"])))
	score.name="HLTVRecentResult_"+str(m["id"])+suffix
	score.custom_minimum_size=Vector2(62 if suffix.is_empty() else 34,26)
	score.add_theme_font_size_override("font_size",14)
	score.add_theme_color_override("font_color",D.GREEN if won else INK)
	var skin := UI.surface(Color("#101e2b"),BLUE.darkened(0.5),3)
	skin.bg_color=Color("#101e2b")
	skin.set_content_margin_all(4)
	score.add_theme_stylebox_override("normal",skin)
	score.alignment=HORIZONTAL_ALIGNMENT_CENTER
	score.tooltip_text="%s · %s · Открыть протокол"%[Calendar.date_text(int(m["day"])),str(m["map"])]
	return score

static func result_preview(ui,parent: Control,club: String="") -> void:
	heading(ui,parent,"Последние результаты")
	var box := block(parent,DARK)
	var results := recent_results(ui)
	if not club.is_empty():
		results=filtered(ui,0,"","","",club)
		results.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			return int(a["day"])>int(b["day"]) if int(a["day"])!=int(b["day"]) else int(a["id"])>int(b["id"]))
		results=results.slice(0,5)
	for m in results:
		var result_card := block(box,ROW,3)
		result_card.add_theme_constant_override("separation",1)
		var a_won := int(m["score_a"])>int(m["score_b"])
		var b_won := int(m["score_b"])>int(m["score_a"])
		if club.is_empty() or D.width(ui)<720.0:
			# Compact editorial scoreboards leave each club the full row width.
			var home := HBoxContainer.new()
			home.add_theme_constant_override("separation",4)
			result_card.add_child(home)
			result_team(ui,home,str(m["a"]),a_won)
			result_score(ui,home,m,str(m["score_a"]),"_home",a_won)
			var away := HBoxContainer.new()
			away.add_theme_constant_override("separation",4)
			result_card.add_child(away)
			result_team(ui,away,str(m["b"]),b_won)
			result_score(ui,away,m,str(m["score_b"]),"_away",b_won)
		else:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation",4)
			result_card.add_child(line)
			result_team(ui,line,str(m["a"]),a_won)
			result_score(ui,line,m,"%d:%d"%[m["score_a"],m["score_b"]])
			result_team(ui,line,str(m["b"]),b_won)
		var detail := text(ui,result_card,"%s · %s"%[Calendar.date_text(int(m["day"])),str(m["map"])],11,MUTED)
		detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if results.is_empty():
		var empty := text(ui,box,"Нет сыгранных официальных карт",12,MUTED)
		empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	link(ui,box,"Все результаты →",open_results.bind(ui,0),true)

static func rank_sidebar(ui,parent: Control,rankings: Array) -> void:
	heading(ui,parent,"МИРОВОЙ РЕЙТИНГ")
	var box := block(parent,DARK)
	for club in rankings.slice(0,10):
		var b := link(ui,box,"#%d  %s  ·  %d"%[int(club["rank"]),str(club["name"]),int(club["points"])],Callable(ui,"_open_club_page").bind(str(club["tag"])),true)
		b.icon=Art.logo(str(club["tag"]))
		b.expand_icon=true
		compact_skin(b)
		b.custom_minimum_size.y=26
		b.add_theme_constant_override("icon_max_width",20)
	link(ui,box,"Весь рейтинг →",Callable(ui,"_open_career_page").bind("CLUBS"),true)

static func sidebar(ui,parent: Control,rankings: Array,life: Dictionary,include_rank: bool=true) -> void:
	if include_rank: rank_sidebar(ui,parent,rankings)
	result_preview(ui,parent)
	heading(ui,parent,"ПОСЛЕДНИЕ НОВОСТИ")
	var news := block(parent,DARK)
	for event in life.get("events",[]).slice(0,5):
		text(ui,news,Calendar.date_text(maxi(1,int(event.get("day",1)))),11,BLUE,true)
		var title := text(ui,news,UI.event_text(str(event.get("text","")),ui.ui_language),13,INK)
		title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		news.add_child(HSeparator.new())
	if life.get("events",[]).is_empty(): text(ui,news,"Событий пока нет",12,MUTED)
	link(ui,news,"Все новости →",Callable(ui,"_select_page_section").bind("NEWS"),true)
	heading(ui,parent,"РАЗДЕЛЫ")
	var nav := block(parent,DARK)
	link(ui,nav,"Статистика и результаты",Callable(ui,"_show_page").bind("PRO_STATS"),true)
	link(ui,nav,"Турниры и расписание",Callable(ui,"_show_page").bind("TOURNAMENTS"),true)

static func tier_page(ui,parent: Control,tier_data: Dictionary,elo: int,rankings: Array,ranks: Dictionary,life: Dictionary) -> void:
	var teams: Array=tier_data["teams"]
	var threshold := int(tier_data["threshold"])
	var tier := str(tier_data["tier"])
	var detail := "%d команд · допуск %d ELO"%[teams.size(),threshold]
	var bar := heading(ui,parent,"%s / %s"%[tier,str(tier_data["subtitle"])],detail)
	var header_row := bar.get_child(0) as HBoxContainer
	text(ui,header_row,"Доступен" if elo>=threshold else "Закрыт",11,D.GREEN if elo>=threshold else MUTED,true)
	var cup:=link(ui,header_row,"Кубок "+tier+"   →",_open_cup.bind(ui,tier))
	cup.custom_minimum_size.x=122
	var wide := D.width(ui)>=1400.0
	var layout := D.row(parent,wide,8)
	var content := D.column(layout)
	content.add_theme_constant_override("separation",3)
	directory(ui,content,teams,ranks,false,tier)
	if wide:
		var rail := D.column(layout)
		rail.size_flags_horizontal=Control.SIZE_FILL
		rail.custom_minimum_size.x=RAIL_WIDTH
		_leader(ui,rail,rankings)
		sidebar(ui,rail,rankings,life)
	else:
		var summaries := D.row(layout,D.width(ui)>=760.0,8)
		var left_summary := D.column(summaries)
		rank_sidebar(ui,left_summary,rankings)
		var right_summary := D.column(summaries)
		sidebar(ui,right_summary,rankings,life,false)

static func ranking_page(ui,parent: Control,rankings: Array) -> void:
	heading(ui,parent,"Рейтинг команд Counter-Strike","%d клубов"%rankings.size())
	var note := text(ui,parent,"Позиции по официальным результатам игрового мира; рейтинг состава показан отдельно.",13,MUTED)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if D.width(ui)>=1170 and not rankings.is_empty():
		var sides:=D.Portal.split(parent,true,2.4)
		directory(ui,sides[0],rankings,rank_index(rankings),true)
		_leader(ui,sides[1],rankings)
	else: directory(ui,parent,rankings,rank_index(rankings),true)

static func _leader(ui,parent: Control,rankings: Array) -> void:
	if rankings.is_empty(): return
	var best: Dictionary=rankings[0]
	var tag:=str(best["tag"])
	var card:=D.Portal.section(ui,parent,"Лидер рейтинга")
	var hero:=PanelContainer.new()
	hero.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	card.add_child(hero)
	D.Portal.photo(hero,"ANCIENT")
	D.Portal.picture(hero,Art.logo(tag),198,0,false)
	var title:=link(ui,card,"#%d    %s   ↗"%[int(best.get("rank",1)),ClubNames.club_display_name(tag)],Callable(ui,"_open_club_page").bind(tag),true)
	title.add_theme_font_size_override("font_size",23)
	D.Portal.pair(ui,card,"Очки",str(best.get("points",0)),BLUE)
	D.Portal.pair(ui,card,"Трофеи",str(best.get("titles",0)),D.GOLD)
	var cache:=archive_cache(ui)
	if cache.get("leader_tag","")!=tag:
		cache["leader_tag"]=tag
		cache["leader_maps"]=latest_maps(filtered(ui,0,"","","",tag),5)
	if not cache.get("leader_maps",[]).is_empty():
		text(ui,card,"Последние карты",15,MUTED)
		var form:=D.row(card,true)
		for m in cache.leader_maps:
			var win: bool=(m.a==tag)==(int(m.score_a)>int(m.score_b))
			var btn:=link(ui,form,"В" if win else "П",open_results.bind(ui,int(m.id)),true)
			btn.alignment=HORIZONTAL_ALIGNMENT_CENTER
			btn.add_theme_color_override("font_color",D.GREEN if win else D.RED)
			btn.tooltip_text="%s  ·  %s  %d:%d  %s"%[m.map,m.a,m.score_a,m.score_b,m.b]

static func roster_page(ui,active: bool,members: Array,report: Dictionary,tag: String="",lineup: Array=[]) -> void:
	var c: Dictionary=ui.career
	var team: Dictionary=Contract.state(c)["amateur"]
	var title:=str(team.get("name","")) if active else "Свободный агент"
	var signed:=not tag.is_empty()
	var count:=mini(5,lineup.size() if signed else 1+members.size())
	if signed:
		title=ClubNames.club_display_name(tag)
		ui._add_page_header("HLTV",title,"Профессиональная сцена   /   %s   /   %d из 5"%["Ты в запасе" if int(Contract.state(c)["bench_since"])>0 else "Основной состав",count])
	else:
		ui._add_page_header("HLTV",title,"Любительская сцена   /   %s   /   %d из 5"%["Основной состав" if active else "Сбор команды",count])
	var grid:=GridContainer.new()
	var width:=D.width(ui)
	grid.columns=5 if width>=1150 else (3 if width>=720 else (2 if width>=480 else 1))
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",12)
	ui.page_container.add_child(grid)
	var height:=clampf(width/grid.columns-42,165,325)
	for i in range(5):
		var body:=D.Portal.section(ui,grid,"")
		if i>=count:
			var empty: Button=ui._button("Открыть клуб" if signed else "+   Пригласить",Callable(ui,"_open_club_page").bind(tag) if signed else _amateur.bind(ui),false)
			empty.custom_minimum_size.y=height
			body.add_child(empty)
			body.add_child(ui._label("Свободное место  ·  %d / 5"%(i+1),16,MUTED,true))
			continue
		var id: String=str(lineup[i]["id"]) if signed else ("you" if i==0 else str(members[i-1]))
		var human:=id=="you"
		var p: Dictionary=c if human else Accounts.owner(c,id)
		var nick:=str(c.get("player_name","Ты")) if human else str(p.get("name",id))
		var picture:=Button.new()
		picture.custom_minimum_size.y=height
		picture.tooltip_text=nick
		picture.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		body.add_child(picture)
		var image:=D.Portal.picture(picture,D.Portal.portrait(ui,id),0)
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var b: Button=ui._profile_button(id,nick+("   ·   ТЫ" if human else ""),30,112,"",true)
		b.add_theme_font_size_override("font_size",19)
		b.custom_minimum_size.y=42
		body.add_child(b)
		picture.disabled=b.disabled
		picture.pressed.connect(func(): b.pressed.emit())
		if signed:
			var roles:=preload("res://scripts/hltv_teams/role_labels.gd").describe(c,id,lineup[i],true)
			var caption:Label=ui._label(roles.heading,15,roles.ink,true)
			body.add_child(caption)
			if not str(roles.assignment).is_empty(): body.add_child(ui._label(roles.assignment,15,INK,false))
			picture.tooltip_text+="\n"+str(roles.hint)
		else:
			var role:=str(p.get("preferred_role",""))
			body.add_child(ui._label(preload("res://scripts/role_choice.gd").title(role,true) if not role.is_empty() else "Роль не выбрана",15,BLUE,true))
		var history: Array=Accounts.primary(c,"faceit_history",[]) if human else p.get("history",[])
		var stats:=preload("res://scripts/faceit_recent_stats.gd").stats({"history":history})
		var elo:=faceit_elo(ui,id,p)
		var row:=D.row(body,true,4)
		for spec in [["ELO",str(elo) if elo>=0 else "—"],["ADR","%.1f"%stats.adr if stats.adr>=0 else "—"],["K/D","%.2f"%stats.kd if stats.kd_available else "—"]]:
			var col:=D.column(row)
			col.add_theme_constant_override("separation",1)
			col.add_child(ui._label(spec[0],13,MUTED,true))
			col.add_child(ui._label(spec[1],19,D.GREEN if spec[0]=="K/D" else INK,true))
			col.tooltip_text="FACEIT · последние 20 матчей"
	if signed:
		var actions:=D.row(ui.page_container,width>=700)
		for entry in [["Клуб и расписание",Callable(ui,"_open_club_page").bind(tag)],["Мой контракт",_contract.bind(ui)],["Турниры",Callable(ui,"_open_career_page").bind("TOURNAMENTS")]]:
			var action: Button=ui._button(entry[0],entry[1],actions.get_child_count()==0)
			action.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			actions.add_child(action)
		ui._roster_club_schedule(tag,width<1050)
		return
	var lower:=D.row(ui.page_container,width>=850,14)
	var cup:=D.Portal.section(ui,lower,"Open Circuit Cup",D.GOLD)
	var event:=preload("res://scripts/amateur_circuit.gd").current(c)
	var stage:="Состав и регистрация"
	if not event.is_empty():
		stage=("Финал" if int(event.get("round",0))==1 else "Полуфиналы")+"   /   "+Calendar.date_text(int(event["day"]))+"   ·   18:00"
		if preload("res://scripts/amateur_format.gd").human_index(event)<0: stage+="   ·   Без твоей команды"
	D.Portal.banner(ui,cup,stage,"Четыре команды   /   Любительская сцена","SCENE")
	var actions:=D.row(cup,width>=620)
	for entry in [["Состав и регистрация",_amateur.bind(ui)],["Open Circuit Cup   →",_open_cup.bind(ui,"OPEN")]]:
		var action: Button=ui._button(entry[0],entry[1],actions.get_child_count()==0)
		action.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		actions.add_child(action)
	var goals:=D.Portal.section(ui,lower,"Отчёт скаута   /   Путь в T3")
	for item in [["ELO основного аккаунта","elo"],["Карты на основе","maps"],["Сила игрока","skill"]]:
		var value:=float(report.get("actual_"+item[1],0))
		var limit:=float(report.get("required_"+item[1],0))
		var tint:=D.GREEN if value>=limit else D.GOLD
		D.Portal.pair(ui,goals,item[0],str(value).trim_suffix(".0")+" / "+str(limit).trim_suffix(".0") if limit>0 else "%d · без порога"%value,tint)
		goals.add_child(ui._progress(100.0*value/limit if limit>0 else 100.0,tint))
	goals.add_child(ui._button("Профессиональная сцена   →",Callable(ui,"_open_career_page").bind("SCENE"),false))

static func _amateur(ui) -> void:
	ui.set_meta("cyber_career_tab","AMATEUR")
	ui._open_career_page("CAREER")

static func _open_cup(ui,tier: String) -> void:
	ui.set_meta("TournamentWorkspace",1)
	ui.set_meta("cup_filter_1",["","OPEN","T3","T2","T1"].find(tier))
	ui._open_career_page("TOURNAMENTS")

static func _contract(ui) -> void:
	ui.set_meta("cyber_career_tab","DYNAMICS")
	ui.set_meta("CareerDynamicsViews",0)
	ui._open_career_page("CAREER")
