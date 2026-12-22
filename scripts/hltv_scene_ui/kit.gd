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
	if is_same(cached.get("archive"),archive) and is_same(cached.get("source"),maps) and cached.get("revision",[])==revision and cached.get("inventory") is Dictionary:
		return cached
	var inventory: Dictionary={}
	var valid:=Dossier.valid_maps(ui.career,inventory)
	cached={"archive":archive,"source":maps,"revision":revision,"valid":valid,"inventory":inventory}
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
	preload("res://scripts/club_staff_ui.gd").bar(body,tag,true)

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

static func open_results(ui,match_id: int=0) -> void:
	ui.set_meta("hltv_pending_match",match_id)
	ui._open_career_page("PRO_STATS")
	if ui.has_meta("hltv_pending_match"): ui.remove_meta("hltv_pending_match")

const Desk=preload("res://scripts/contracts_kit.gd")
const Five=preload("res://scripts/contracts_lineup.gd")
const Fixtures=preload("res://scripts/hltv_teams/club_fixtures.gd")
