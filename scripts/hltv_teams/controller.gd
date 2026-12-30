extends RefCounted

const Views = preload("res://scripts/career_ui/views.gd")

## One isolated, read-only view over the same world, profile and stats sources.
## Never move directory data to the career or reuse the initial game rosters.
const RosterMatches = preload("res://scripts/hltv_teams/roster_matches.gd")
const Series = preload("res://scripts/hltv_statistics/series_index.gd")
const Titles = preload("res://scripts/hltv_teams/titles.gd")
const Nav = preload("res://scripts/hltv_teams/navigation.gd")
const Page = preload("res://scripts/hltv_teams/directory.gd")
const Scene = preload("res://scripts/hltv_scene_ui.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Portal = preload("res://scripts/hltv_design.gd")
const Level = preload("res://scripts/faceit_level_badge.gd")
const Contracts = preload("res://scripts/career_contract_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Life = preload("res://scripts/living_world.gd")
const Cups = preload("res://scripts/tournaments.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Strength = preload("res://scripts/hltv_teams/strength.gd")
const Age = preload("res://scripts/player_age_ui.gd")
const RankRoute=preload("res://scripts/hltv_teams/rank_route.gd")
const TIERS := ["T3","T2","T1"]

static func handles(ui,page_id: String) -> bool:
	if page_id=="PRO_STATS": return true
	if page_id=="CLUBS": return str(ui.get_meta("club_focus_tag","")).is_empty()
	if page_id!="SCENE": return false
	var section:=str(ui.section_preferences.get("PRO_SCENE","T3"))
	return section in TIERS or section==Page.ALL_TEAMS or section in Page.COMMUNITY

# Preserve native tabs, address/status and global time controls. The directory and
# pro statistics routes own full-width local navigation. Restore the normal gutters
# on leaving; main.gd already resets top/bottom margins and vertical flags.
static func shell(ui,enabled: bool) -> void:
	var margin:=ui.page_container.get_parent() as MarginContainer
	if not enabled:
		if margin.has_meta("hltv_full_width"):
			margin.remove_meta("hltv_full_width")
			for edge in ["margin_left","margin_right"]: margin.add_theme_constant_override(edge,14)
		return
	ui.shell_sidebar.hide()
	ui.shell_topbar.hide()
	margin.set_meta("hltv_full_width",true)
	for edge in ["margin_left","margin_right","margin_top","margin_bottom"]: margin.add_theme_constant_override(edge,0)
	margin.size_flags_vertical=Control.SIZE_EXPAND_FILL
	ui.page_container.size_flags_vertical=Control.SIZE_EXPAND_FILL
	ui.page_scroll.add_theme_stylebox_override("panel",StyleBoxEmpty.new())

static func secondary(ui,key: String) -> void:
	ui.shell_sidebar.hide()
	ui.shell_topbar.hide()
	var nav:=Nav.new()
	ui.fixed_page_bar.add_child(nav)
	nav.setup(key,func(target: String):
		if target!=key or key=="CLUBS": _route(target,{},ui))

static func build(ui) -> void:
	var tier:=str(ui.section_preferences.get("PRO_SCENE","T3"))
	var ranking:bool=ui.active_page=="CLUBS"
	if not ranking and tier in Page.COMMUNITY:
		# These sections read the current career directly. They don't need
		# league standings, transfers, or a new round of roster calculations.
		var source: Variant=ui.career.get("living_world" if tier in ["MIXES","NEWS"] else "npc_generations",{})
		if tier=="MIXES" and source is Dictionary: source=source.get("mixes",{})
		if not source is Dictionary: source={}
		_mount_view(ui,tier,false,{"teams":[],"source":source,"career":ui.career if tier=="NEWS" else {},"official_maps":Scene.archive_cache(ui).valid if tier=="NEWS" else [],"person":_person.bind(ui),"hint":_profile_hint.bind(ui)})
		return
	World.ensure_world(ui.career)
	var divisions:=Life.scene(ui.career,Life.UI_ALL_TIERS if ranking or tier==Page.ALL_TEAMS else tier,ranking)
	mount(ui,divisions,Cups.rankings(ui.career,divisions))

static func mount(ui,divisions: Array,rankings: Array) -> void:
	var ranking:bool=ui.active_page=="CLUBS"
	var tier:=str(ui.section_preferences.get("PRO_SCENE","T3"))
	if tier not in TIERS and tier!=Page.ALL_TEAMS: tier=str(ui.get_meta("hltv_last_tier","T3"))
	if not ranking: ui.set_meta("hltv_last_tier",tier)
	# Read recorded dates before any legacy contract defaults are applied.
	var periods := RosterMatches.new(ui.career)
	var pro:=Contracts.state(ui.career)
	var own:=str(pro["contract"].get("tag",""))
	var index:=Scene.rank_index(rankings)
	var titles:=Titles.by_team(ui.career)
	var cycle := Cups.Data.tier_cycle(ui.career)
	var teams:Array=[]
	var thresholds:Dictionary={}
	var all_teams:=not ranking and tier==Page.ALL_TEAMS
	var included_tags:Dictionary={}
	var profiles:Dictionary={}
	for person in ui.career.get("faceit_players",[]):
		if not profiles.has(person.id): profiles[person.id]=person
	for division in divisions:
		var t:=str(division.tier)
		if all_teams and t not in TIERS: continue
		thresholds[t]=int(division.threshold)
		for club in division.teams:
			var tag:=str(club.tag)
			if all_teams:
				if tag.is_empty() or included_tags.has(tag): continue
				included_tags[tag]=true
			var rank:Dictionary=index.get(tag,{})
			# Source fields are only a short-lived view; never decorate a save.
			var item:Dictionary={"tag":tag,"name":str(club.name),"tier":t,"own":tag==own,"lineup":[],"source":club,"human":tag==own and int(pro["bench_since"])==0}
			var ids:Array=club.get("player_ids",[])
			if item.human:
				_lineup(ui,item)
				ids=item.lineup.map(func(p):return p.id)
			item.merge(Strength.calculate(ui.career,ids,profiles,t))
			var record: Dictionary = cycle.get("board",{}).get(tag,{})
			item["cycle_cups"] = int(record.get("cups",0))
			item["cycle_points"] = int(record.get("points",0))
			item["previous_tier"] = str(cycle.get("moved",{}).get(tag,""))
			for field in ["rank","points","wins","series","titles","prize"]:
				if rank.has(field): item[field]=rank[field]
			var recorded:Array=titles.get(tag,[])
			item["recent_titles"]=recorded.slice(0,2)
			item["trophy_counts"]=Titles.tally(recorded)
			# As in a single tier, only resolve the light searchable roster
			# projection here; portraits, details and widgets stay page-budgeted.
			if not ranking and (tier==t or all_teams): _lineup(ui,item)
			teams.append(item)
	_mount_view(ui,tier,ranking,{"elo":int(ui.career.get("elo",650)),"tiers":thresholds,"teams":teams,"cycle":int(cycle.get("played",0)),"cycle_length":Cups.Divisions.ROUNDS,"roster":func(club:Dictionary):_lineup(ui,club),"prepare":_prepare.bind(ui,periods),"meetings":_meetings.bind(ui),"hint":_profile_hint.bind(ui),"motion":bool(ui.animate_pages)})

static func _person(id: String,ui) -> Dictionary:
	var profile:=World.profile(ui.career,id)
	if profile.is_empty(): return {"id":id,"name":"Игрок недоступен","available":false,"elo":-1,"age":""}
	return {"id":id,"name":str(profile.get("name",id)),"available":true,
		"age":Age.caption(profile,int(ui.career.get("day",1)),ui.ui_language),
		"elo":Scene.faceit_elo(ui,id,profile),"portrait":Portal.portrait.bind(ui,id)}

static func _mount_view(ui,tier: String,ranking: bool,model: Dictionary) -> void:
	if not ranking and tier not in ["GENERATIONS","NEWS"]: ui.set_meta("hltv_last_team_tab",tier)
	var state_key:="hltv_directory_ranking" if ranking else "hltv_directory_"+tier
	var view:Dictionary=ui.get_meta(state_key,{})
	ui.set_meta(state_key,view)
	var page:Page
	if ranking:
		# Do not load the heritage art and fonts when opening the ordinary club directory.
		page=Views.HLTVRanking.new()
	else:page=Page.new()
	page.name="HLTVTeamsDirectory"
	page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	page.size_flags_vertical=Control.SIZE_EXPAND_FILL
	page.custom_minimum_size.y=730
	ui.page_container.add_child(page)
	page.route_requested.connect(_route.bind(ui))
	page.setup(model,tier,ranking,view)

static func _lineup(ui,team: Dictionary) -> void:
	if not team.has("source"): return
	var original: Dictionary=team.source
	team.erase("source")
	var members:Array=[]
	if team.human:
		members=Pro.lineup(ui.career,original,true)
	elif original.has("_ui_lineup"):
		members=original._ui_lineup
	else:
		# Life.scene has already resolved the market lineup, including eligibility.
		# Read its current IDs, not seed names and not a second market traversal.
		var ids:Array=original.get("player_ids",[])
		var names:Array=original.get("players",[])
		for i in mini(ids.size(),names.size()):
			members.append({"id":ids[i],"name":names[i],"_ui_roster_preview":true})
	for person in members:
		var id:=str(person.get("id",""))
		if id.is_empty(): continue
		team.lineup.append({"id":id,"name":str(person.get("name",id)),"role":person.get("role",""),"elo":Scene.faceit_elo(ui,id,person)})

# Portraits, official stats and form are only resolved for the selected club
# or an actually shown card, not for all 48 lineups on a directory refresh.
static func _prepare(team: Dictionary,details: bool,ui,periods: RosterMatches) -> void:
	if team.is_empty(): return
	if not team.has("logo"): team.logo=Art.logo(team.tag)
	if not details or team.has("ready"): return
	team.ready=true
	_lineup(ui,team)
	# Match counts and map statistics use the same uninterrupted club stint.
	var archive:=Scene.archive_cache(ui)
	preload("res://scripts/hltv_statistics/stint_stats.gd").fill(periods,archive,team.tag,team.lineup)
	for member in team.lineup:
		member.roles=preload("res://scripts/hltv_teams/role_labels.gd").describe(ui.career,member.id,member,true)
		member.photo=Portal.portrait(ui,member.id)
		member.level=Level.level(member.elo) if member.elo>=100 else 0
		member.badge=Level.texture(member.elo) if member.elo>=100 else null

static func _meetings(tag: String,ui) -> Array:
	var cache:=Scene.archive_cache(ui)
	return Series.for_club(Series.catalog(ui.career,cache),tag,5)

static func _meetings_origin(ui,focus:String)->Dictionary:
	return {"page":ui.active_page,"tier":ui.section_preferences.get("PRO_SCENE","T3"),
		"scroll":ui.page_scroll.scroll_vertical if is_instance_valid(ui.page_scroll) else 0,"focus":focus}

static func _profile_hint(b: Button,p: Dictionary,ui) -> void:
	b.set_meta("profile_id",p.id)
	b.disabled=World.profile(ui.career,p.id).is_empty()
	b.mouse_entered.connect(Callable(ui,"_hltv_profile_hint").bind(b,p.id,p.name))
	var caption:=b.tooltip_text
	b.mouse_exited.connect(func(): b.tooltip_text=caption)

static func _route(key: String,payload: Dictionary,ui) -> void:
	if ui.match_busy or ui.activity_busy or ui.role_selecting or ui.room_open or ui.dm_waiting: return
	if key in TIERS or key in [Page.ALL_TEAMS,"SCENE"]:
		if key!="SCENE":RankRoute.set_tier(ui,key)
		ui._open_career_page("CLUBS")
		return
	if key=="RANK_FILTER":
		if is_instance_valid(ui.browser_shell):ui.browser_shell.observe()
		return
	if key in Page.COMMUNITY:
		ui.section_preferences["PRO_SCENE"]=key
		ui._open_career_page("SCENE")
		return
	match key:
		"CLUB": ui._open_club_page(str(payload.tag))
		"FACEIT": ui._open_context_profile(str(payload.id),"FACEIT")
		"PROFILE": ui._open_context_profile(str(payload.id))
		"METRICS": Scene.open_player(ui,str(payload.id))
		"CUP": Scene._open_cup(ui,str(payload.tier))
		"TITLES": Titles.open(ui,str(payload.tag),int(payload.get("count",-1)),str(payload.get("focus","")))
		"MEETING":
			ui.set_meta("hltv_meeting_origin",_meetings_origin(ui,"MeetingMap_"+str(payload.id)))
			Scene.open_results(ui,int(payload.id))
			if ui.has_meta("hltv_meeting_origin"): ui.remove_meta("hltv_meeting_origin")
		"MEETING_SERIES","MEETING_ARCHIVE":
			var origin:=_meetings_origin(ui,str(payload.get("focus","HLTVAllMeetings")))
			origin.key=str(payload.get("key",""))
			origin.tag=str(payload.get("tag",""))
			if origin.key.is_empty() and origin.tag.is_empty():return
			ui.set_meta("hltv_pending_series_route",origin)
			ui._open_career_page("PRO_STATS")
			if ui.has_meta("hltv_pending_series_route"):ui.remove_meta("hltv_pending_series_route")
		"RESULTS": Scene.open_results(ui,int(payload.get("id",0)))
		"CLUBS","PRO_STATS","TOURNAMENTS","ROSTER","CAREER","MARKET": ui._open_career_page(key)
