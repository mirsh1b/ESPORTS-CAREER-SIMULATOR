extends RefCounted
const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const QualificationIdentity = preload("res://scripts/identity_qualification.gd")
const ConnectionPalette = preload("res://scripts/ui_neutral_palette.gd")
const RoleDisplay = preload("res://scripts/role_choice.gd")
const CareerStats = preload("res://scripts/career_stats.gd")
const Editorial = preload("res://scripts/profile_editorial.gd")
const BanCalendar = preload("res://scripts/career_calendar.gd")
const ScoutHUD = preload("res://scripts/profile_scout_hud.gd")
const ProfileHUD = preload("res://scripts/faceit_profile_hud.gd")
const ProfileLiveMatch = preload("res://scripts/profile_live_match.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const Sessions = preload("res://scripts/party_sessions.gd")
const Special = preload("res://scripts/special_npc.gd")
const ChemistryUI = preload("res://scripts/team_chemistry_ui.gd")
const Memories = preload("res://scripts/career_memories.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Respect = preload("res://scripts/player_respect.gd")
const SkinUI = preload("res://scripts/skin_market_ui.gd")
const NPCRelationships = preload("res://scripts/npc_parties.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const RuntimeUI = preload("res://scripts/interface_ui.gd")
const VirtualHistory=preload("res://scripts/virtual_history_page.gd")

const AwardsUI = preload("res://scripts/awards_ui.gd")
const FaceitSeasonUI = preload("res://scripts/faceit_season_ui.gd")

const ProfileLayout = preload("res://scripts/profile_layout.gd")
const ModeStatsUI = preload("res://scripts/profile_mode_stats_ui.gd")
const ChronicleUI = preload("res://scripts/npc_career_history_ui.gd")
const Portal = preload("res://scripts/faceit_portal.gd")
const MatchmakingDesign = preload("res://scripts/faceit_matchmaking_design.gd")
const PrivateThread = preload("res://scripts/private_thread_ui.gd")
const LinkRequest = preload("res://scripts/faceit_link_request_ui.gd")
const LinkSender = preload("res://scripts/identity_communication.gd")
const SocialDesign = preload("res://scripts/faceit_social_design.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")

const Rules = preload("res://scripts/faceit_rules.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
const World = preload("res://scripts/faceit_world.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const BoostEvidence = preload("res://scripts/identity_boost_evidence.gd")
const EncounterMemory = preload("res://scripts/identity_encounter_memory.gd")
const DisclosureHistory = preload("res://scripts/identity_disclosure_history.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Roles = preload("res://scripts/role_system.gd")
const Art = preload("res://scripts/visual_assets.gd")
const RivalLevelBadge = preload("res://scripts/faceit_level_badge.gd")
const GREEN := Color(0.76, 0.96, 0.28)
const WHITE := Color(0.91, 0.94, 0.97)
const MUTED := Color(0.60, 0.65, 0.71)
const RED := Color(0.96, 0.31, 0.34)
const BUSY_PRESENCE := ["IN TOURNAMENT","PREPARING FOR TOURNAMENT","TEAM MATCH DAY","IN MATCH","AIM DUEL","DEATHMATCH","TEAM PRACTICE","TRAINING","STREAMING"]
static var _activity_icons: Dictionary = {}

# The online strip consumes a committed runtime projection. There is no
# wall-clock TTL: calendar settlements reconcile time-dependent eligibility;
# queue/lobby transitions update their changed owners at the same game minute.
static func _online_cache(ui) -> Dictionary:
	var cache: Dictionary=ui.get_meta("faceit_online_ui_cache",{})
	if not is_same(cache.get("career"),ui.career) or cache.get("account","")!=Accounts.active_id(ui.career):
		return {}
	return cache

static func _remember_online(ui,projection: Dictionary) -> Dictionary:
	var population:=Rules.projection_population(ui.career,projection)
	ui.set_meta("faceit_online_ui_cache",{"career":ui.career,"account":Accounts.active_id(ui.career),"projection":projection,"population":population})
	return population

static func update_online_label(ui, label: Label, supplied: Dictionary={}) -> void:
	var population:=supplied
	if population.is_empty():
		var cache:=_online_cache(ui)
		# A cooperative clock step may have yielded during a world mutation.
		# Reuse its last committed presentation until the step publishes.
		if bool(ui.get_meta("faceit_online_sampling",false)) or bool(ui.clock_step_active):
			population=cache.get("population",{})
			if population.is_empty(): return
		elif bool(ui.live_page_refreshing) and not cache.is_empty():
			population=cache["population"]
		else:
			# Explicit page navigation may follow arbitrary same-minute activity,
			# moderation or account changes. Reconcile rather than guess.
			population=_remember_online(ui,Rules.online_projection(ui.career))
	var current_elo:=int(ui.career.get("elo",650))
	# A repeated queue notification with identical data should not traverse
	# the full level-tile tree and update theme resources again.
	var previous: Dictionary=label.get_meta("faceit_rendered_population",{})
	var previous_elo:=int(label.get_meta("faceit_rendered_elo",-1))
	if previous==population and previous_elo==current_elo: return
	label.set_meta("faceit_rendered_population",population)
	label.set_meta("faceit_rendered_elo",current_elo)
	var online_caption := str(population["online"])
	if label.text!=online_caption: label.text=online_caption
	var frame: Node = label
	while frame!=null and frame.name!="FaceitActivitySummary": frame=frame.get_parent()
	if frame==null: return
	var playing := frame.find_child("FaceitPlayingCount",true,false) as Label
	var queue := frame.find_child("FaceitSearchingCount",true,false) as Label
	if is_instance_valid(playing):
		var playing_caption := str(population["in_match"])
		if playing.text!=playing_caption: playing.text=playing_caption
	if is_instance_valid(queue):
		var queue_caption := str(population["searching"])
		if queue.text!=queue_caption: queue.text=queue_caption
	var levels: Array=population["queue_levels"]
	var total := maxi(1,int(population["searching"]))
	var own_level := Rules.level(current_elo)
	var own_count := frame.find_child("FaceitOwnQueueLevel",true,false) as Label
	if is_instance_valid(own_count):
		var own_caption: String=Portal.words(ui,"YOUR LVL %d · %d","Уровень %d · в поиске %d")%[own_level,int(levels[own_level-1])]
		if own_count.text!=own_caption: own_count.text=own_caption
		var own_hint: String=Portal.words(ui,"Searching at your official FACEIT level, including you if queued.","Ищут на вашем официальном уровне FACEIT, включая вас, если вы в поиске.")
		if own_count.tooltip_text!=own_hint: own_count.tooltip_text=own_hint
	# _online_finish returns independent level counts. A tile depends on
	# its count, its share denominator and whether this is our own level.
	# Keep publishing every population event, but don't search or restyle
	# ten rows on a change limited to the online/in-match counters.
	var before: Array=previous.get("queue_levels",[])
	var prior_total:=maxi(1,int(previous.get("searching",0)))
	var prior_level:=Rules.level(previous_elo)
	var grid:=frame.find_child("FaceitQueueElo",true,false) as GridContainer
	for i in range(10):
		var amount := int(levels[i])
		if before.size()==10 and int(before[i])==amount and (amount==0 or prior_total==total) and (i+1==prior_level)==(i+1==own_level):
			continue
		var tile_name: String="FaceitQueueLevel%d"%(i+1)
		var tile: PanelContainer=null
		if is_instance_valid(grid) and i<grid.get_child_count():
			tile=grid.get_child(i) as PanelContainer
		if not is_instance_valid(tile) or tile.name!=tile_name:
			tile=frame.find_child(tile_name,true,false) as PanelContainer
		if not is_instance_valid(tile): continue
		var count := tile.find_child("Count",true,false) as Label
		var bar := tile.find_child("Share",true,false) as ProgressBar
		var badge := tile.find_child("Badge",true,false) as TextureRect
		if is_instance_valid(count):
			var next_text := str(amount)
			if count.text!=next_text: count.text=next_text
			var ink := Color("#ffc18c") if i+1==own_level and amount>0 else (WHITE if amount>0 else Color("#737d8b"))
			if count.get_theme_color("font_color")!=ink: count.add_theme_color_override("font_color",ink)
		var share := 100.0*float(amount)/float(total)
		if is_instance_valid(bar) and bar.value!=share: bar.value=share
		if is_instance_valid(badge) and badge.modulate!=Color(1.25,1.25,1.25,1.0): badge.modulate=Color(1.25,1.25,1.25,1.0)
		var lower := 0 if i==0 else int(Rules.LEVEL_MAX[i-1])+1
		var elo_range := "%d–%d"%[lower,int(Rules.LEVEL_MAX[i])] if i<9 else "%d+"%lower
		var hint: String=Portal.words(ui,"Level %d · %s ELO · %d searching","Уровень %d · %s ELO · ищут: %d")%[i+1,elo_range,amount]
		hint+="\n"+Portal.words(ui,"Share of queue: %.1f%%","Доля очереди: %.1f%%")%share
		if i+1==own_level: hint+="\n"+Portal.words(ui,"Your current level","Ваш текущий уровень")
		if i==9: hint+="\n"+Portal.words(ui,"Includes extended levels 11–20","Включая расширенные уровни 11–20")
		if tile.tooltip_text!=hint: tile.tooltip_text=hint
		var skin := tile.get_theme_stylebox("panel") as StyleBoxFlat
		if skin!=null:
			var own := i+1==own_level
			var border := Portal.ORANGE if own else (Color("#3d4958") if amount>0 else Color("#2a3039"))
			var surface := Color("#35251c") if own else (Color("#222a35") if amount>0 else Color("#191e26"))
			if skin.border_color!=border: skin.border_color=border
			if skin.bg_color!=surface: skin.bg_color=surface
			var top := 2 if own else 1
			if skin.border_width_top!=top: skin.border_width_top=top
	label.tooltip_text=Portal.words(ui,"Available NPCs: %d · Confirming: %d","Доступны для FACEIT: %d · Подтверждают матч: %d")%[population["available"],population["accepting"]]
	label.mouse_filter=Control.MOUSE_FILTER_PASS

# Small original vector UI glyphs. Rasterize once and reuse across pages.
static func _activity_icon(key: String,tint: Color) -> Texture2D:
	if _activity_icons.has(key): return _activity_icons[key] as Texture2D
	var shape := ""
	match key:
		"FaceitOnlineCount":
			shape='<circle cx="9" cy="7" r="3"/><path d="M3 19v-2a6 6 0 0 1 12 0v2M16 4a3 3 0 0 1 0 6M18 13a5 5 0 0 1 3 4v2"/>'
		"FaceitPlayingCount":
			shape='<circle cx="12" cy="12" r="7"/><path d="M12 2v5m0 10v5M2 12h5m10 0h5"/><circle cx="12" cy="12" r="1"/>'
		_:
			shape='<circle cx="10" cy="10" r="6"/><path d="m15 15 6 6M7 10h6m-3-3v6"/>'
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24"><g fill="none" stroke="#%s" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>'%[tint.to_html(false),shape]
	var image := Image.new()
	if image.load_svg_from_string(svg)!=OK: return null
	var texture := ImageTexture.create_from_image(image)
	_activity_icons[key]=texture
	return texture

static func _activity_metric(ui,parent: Control,title: String,key: String,tint: Color) -> Label:
	var cell := PanelContainer.new()
	cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	parent.add_child(cell)
	var values := HBoxContainer.new()
	values.add_theme_constant_override("separation",5)
	cell.add_child(values)
	var icon := TextureRect.new()
	icon.texture=_activity_icon(key,tint)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size=Vector2(17,17)
	icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	values.add_child(icon)
	var details := VBoxContainer.new()
	details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation",0)
	values.add_child(details)
	var caption: Label=ui._label(title,16 if MatchmakingDesign.roomy(ui) else 12,MUTED,false)
	caption.clip_text=true
	details.add_child(caption)
	var number: Label=ui._label("—",30 if MatchmakingDesign.roomy(ui) else 20,tint,true)
	number.name=key
	details.add_child(number)
	return number

static func _queue_activity(ui,card: Control) -> void:
	var spacious := MatchmakingDesign.roomy(ui)
	var frame := PanelContainer.new()
	frame.name="FaceitActivitySummary"
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	card.add_child(frame)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",17 if spacious else 4)
	frame.add_child(body)
	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override("separation",4)
	body.add_child(metrics)
	var online := _activity_metric(ui,metrics,Portal.words(ui,"ONLINE","В СЕТИ"),"FaceitOnlineCount",GREEN)
	_activity_metric(ui,metrics,Portal.words(ui,"IN MATCH","В МАТЧАХ"),"FaceitPlayingCount",Color("#8ac5ed"))
	_activity_metric(ui,metrics,Portal.words(ui,"SEARCHING","ИЩУТ"),"FaceitSearchingCount",Portal.ORANGE)
	var section := HBoxContainer.new()
	section.add_theme_constant_override("separation",4)
	body.add_child(section)
	var title: Label=ui._label(Portal.words(ui,"QUEUE BY LEVEL","ПОИСК ПО УРОВНЯМ"),15 if spacious else 12,MUTED,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.clip_text=true
	title.tooltip_text=Portal.words(ui,"NPC main-account ELO; your active ELO. Extended levels are grouped under 10.","ELO основных аккаунтов NPC, ваш активный ELO. Расширенные уровни объединены с 10-м.")
	title.mouse_filter=Control.MOUSE_FILTER_PASS
	section.add_child(title)
	var own_chip := PanelContainer.new()
	var chip_skin: StyleBoxFlat=ui._make_style(Color("#36271e"),Color("#795038"),4)
	chip_skin.content_margin_left=5
	chip_skin.content_margin_right=5
	own_chip.add_theme_stylebox_override("panel",chip_skin)
	section.add_child(own_chip)
	var own_count: Label=ui._label("",15 if spacious else 12,Color("#ffc18c"),true)
	own_count.name="FaceitOwnQueueLevel"
	own_count.mouse_filter=Control.MOUSE_FILTER_PASS
	own_chip.add_child(own_count)
	var levels := GridContainer.new()
	levels.name="FaceitQueueElo"
	levels.columns=5
	levels.add_theme_constant_override("h_separation",9 if spacious else 4)
	levels.add_theme_constant_override("v_separation",9 if spacious else 4)
	body.add_child(levels)
	for i in range(10):
		var tile := PanelContainer.new()
		tile.name="FaceitQueueLevel%d"%(i+1)
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size.x=40
		tile.mouse_filter=Control.MOUSE_FILTER_PASS
		var level_tint:=Color("#ff6779") if i==9 else Color("#e8af65") if i>=3 else Color("#69d788")
		var tile_skin: StyleBoxFlat=ui._make_style(Color("#112239").lerp(level_tint,0.09),Color("#345678").lerp(level_tint,0.35),4)
		tile_skin.content_margin_left=2
		tile_skin.content_margin_right=2
		tile_skin.content_margin_top=2
		tile_skin.content_margin_bottom=1
		tile.add_theme_stylebox_override("panel",tile_skin)
		levels.add_child(tile)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation",0)
		column.mouse_filter=Control.MOUSE_FILTER_IGNORE
		tile.add_child(column)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation",12 if spacious else 4)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(row)
		var representative := 500 if i==0 else int(Rules.LEVEL_MAX[i-1])+1
		var badge := TextureRect.new()
		badge.name="Badge"
		badge.texture=Portal.LevelBadge.texture(representative)
		badge.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		badge.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.custom_minimum_size=Vector2(39,39) if spacious else Vector2(24,24)
		badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(badge)
		var count: Label=ui._label("—",19 if spacious else 14,WHITE,true)
		count.name="Count"
		count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		count.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(count)
		var share := ProgressBar.new()
		share.name="Share"
		share.show_percentage=false
		share.max_value=100
		share.step=0.0
		share.custom_minimum_size.y=3
		share.mouse_filter=Control.MOUSE_FILTER_IGNORE
		share.add_theme_stylebox_override("background",ui._make_style(Color("#1a3450"),Color("#1a3450"),0))
		share.add_theme_stylebox_override("fill",ui._make_style(Color("#ff4655") if i==9 else Color("#f0ba52") if i>=3 else Color("#69d788"),Color.TRANSPARENT,0))
		column.add_child(share)
	# Lifetime belongs to this page. Re-resolve after an awaited scan;
	# a tab switch or layout rebuild may already have detached the label.
	ui.set_meta("faceit_counter_label",weakref(online))
	if not ui.is_inside_tree() or ui.match_busy or ui.activity_busy or ui.clock_step_active or ui.live_page_refreshing or bool(ui.get_meta("faceit_online_sampling",false)):
		update_online_label(ui,online)
	else:
		_online_after_navigation(ui,online)

# Paint the new site before scanning its full roster. The clock keeps its
# own awaited scan: this optional reader must never own its sampling flag,
# delay a queue event or overwrite a newer population on the same label.
static func _online_after_navigation(ui,label: Label) -> void:
	var owner: WeakRef=weakref(ui)
	var control: WeakRef=weakref(label)
	var source: Dictionary=ui.career
	var account:=Accounts.active_id(source)
	var tree: SceneTree=ui.get_tree()
	var current:=func() -> bool:
		var page=owner.get_ref()
		var counter:=control.get_ref() as Label
		if not is_instance_valid(page) or not is_instance_valid(counter): return false
		if not counter.is_inside_tree() or counter.is_queued_for_deletion() or counter.has_meta("faceit_rendered_population"): return false
		if page.active_page!="FACEIT" or page.closing_career or page.clock_step_active or bool(page.get_meta("faceit_online_sampling",false)): return false
		if source.has("_calendar_checkpoint_inflight") or not is_same(source,page.career) or account!=Accounts.active_id(source): return false
		return is_instance_valid(page.page_container) and _online_label(page)==counter
	await tree.process_frame
	if not current.call(): return
	var projection: Dictionary=await Rules.online_projection_cooperative(source,tree,current)
	if projection.is_empty() or not current.call(): return
	update_online_label(ui,label,_remember_online(ui,projection))

static func _online_label(ui) -> Label:
	if ui.has_meta("faceit_counter_label"):
		var counter_ref: WeakRef=ui.get_meta("faceit_counter_label")
		var cached:=counter_ref.get_ref() as Label
		if is_instance_valid(cached) and not cached.is_queued_for_deletion() and ui.page_container.is_ancestor_of(cached):
			return cached
	return ui.page_container.find_child("FaceitOnlineCount",true,false) as Label

static func refresh_online(ui,cooperative: bool=false,queue_event: bool=false) -> void:
	if not is_instance_valid(ui.page_container): return
	var label := _online_label(ui)
	if not is_instance_valid(label) or label.is_queued_for_deletion(): return
	if bool(ui.get_meta("faceit_online_sampling",false)):
		if queue_event: ui.set_meta("faceit_online_pending_event",true)
		return
	if not cooperative:
		var cache:=_online_cache(ui)
		var population: Dictionary={}
		if queue_event:
			# Queue/lobby events are explicitly committed by the caller.
			population=_remember_online(ui,Rules.online_projection_events(ui.career,cache.get("projection",{})))
		elif bool(ui.clock_step_active) or bool(ui.live_page_refreshing):
			population=cache.get("population",{})
		else:
			population=_remember_online(ui,Rules.online_projection(ui.career))
		if not population.is_empty(): update_online_label(ui,label,population)
		return
	# Awaited inside the owning clock step. Do not start a parallel writer or
	# publish partially calculated values while the population scan yields.
	var source: Dictionary=ui.career
	var account:=Accounts.active_id(source)
	ui.set_meta("faceit_online_sampling",true)
	var projection: Dictionary=await Rules.online_projection_cooperative(source,ui.get_tree())
	if not is_instance_valid(ui): return
	ui.remove_meta("faceit_online_sampling")
	var pending_event:=bool(ui.get_meta("faceit_online_pending_event",false))
	if ui.has_meta("faceit_online_pending_event"): ui.remove_meta("faceit_online_pending_event")
	if not is_same(source,ui.career) or account!=Accounts.active_id(ui.career): return
	# A queue mutation arriving while the read yielded must not be dropped.
	if pending_event: projection=Rules.online_projection_events(source,projection)
	var population:=_remember_online(ui,projection)
	if ui.active_page!="FACEIT" or not is_instance_valid(ui.page_container): return
	label=_online_label(ui)
	if is_instance_valid(label) and not label.is_queued_for_deletion():
		update_online_label(ui,label,population)

# These are team seats filled by matchmaking, never invitation buttons.
static func _closed_party_seat(ui,content: VBoxContainer,index: int,spacious: bool) -> void:
	var closed:=VBoxContainer.new()
	closed.name="FaceitLockedSlot%d"%index
	closed.size_flags_vertical=Control.SIZE_EXPAND_FILL
	closed.alignment=BoxContainer.ALIGNMENT_CENTER
	closed.add_theme_constant_override("separation",8)
	content.add_child(closed)
	var mark:=TextureRect.new()
	mark.texture=SocialDesign.Icons.icon("FILTERS")
	mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.custom_minimum_size.y=40 if spacious else 26
	mark.modulate=Color("#b28a78")
	closed.add_child(mark)
	var caption: Label=ui._label(Portal.words(ui,"Locked","Нельзя"),18 if spacious else 14,Color("#d8c6bd"),true)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	closed.add_child(caption)
	var hint: Label=ui._label(Portal.words(ui,"Party limit: %d","До %d игроков")%Rules.MAX_PARTY_SIZE,12,MUTED,false)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	closed.add_child(hint)

static func party(ui, card: Control) -> void:
	var spacious := MatchmakingDesign.roomy(ui)
	var state:=Rules.social(ui.career)
	var header:=HBoxContainer.new()
	card.add_child(header)
	var intro:=VBoxContainer.new()
	intro.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	intro.add_theme_constant_override("separation",1)
	header.add_child(intro)
	var amount: int=ui.party_ids.size()+1
	var mode: String=Portal.words(ui,"SOLO","СОЛО") if amount==1 else Portal.words(ui,"TRIO","ТРИО") if amount==Rules.MAX_PARTY_SIZE else Portal.words(ui,"PARTY","ГРУППА")
	var total:=mini(Rules.MAX_PARTY_SIZE,int(ui.npc_party_host.get("target",Rules.MAX_PARTY_SIZE)))
	var title: Label=ui._label("Группа    ·    %d / %d"%[amount,total],28 if spacious else 18,WHITE,true)
	MatchmakingDesign.SiteArt.heading(title,Portal.ORANGE)
	title.tooltip_text=mode
	intro.add_child(title)
	var npc_led: bool=not ui.npc_party_host.is_empty()
	if npc_led:
		var captain_status: Label=ui._label(ui._npc_party_caption(),13,Portal.ORANGE,true)
		captain_status.name="NpcPartyCaptainStatus"
		captain_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		intro.add_child(captain_status)
		var events: Array=ui.npc_party_host.get("events",[])
		for message in events.slice(maxi(0,events.size()-2)):
			var last_message: Label=ui._label(str(message),13,MUTED,false)
			last_message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			intro.add_child(last_message)
	# One action slot: do not leave a disabled party finder next to a tiny exit.
	if npc_led or not ui.party_ids.is_empty():
		var searching: bool=ui.match_busy and ui.pending_lobby.is_empty() and not ui.room_open and not ui.role_selecting
		var cancels_search: bool=npc_led and searching
		var leave := Portal.orange_button(ui,Portal.words(ui,"Leave party","Покинуть пати"),Callable(ui,"_leave_party_from_panel").bind(npc_led,cancels_search,ui.queue_generation),false)
		leave.name="FaceitLeaveNpcParty" if npc_led else "FaceitLeaveOwnParty"
		leave.disabled=ui.queue_cancel_pending or ui.activity_busy or ui.dm_waiting or ui.planner_running or ui.room_open or ui.role_selecting or (ui.match_busy and not cancels_search)
		leave.custom_minimum_size=Vector2(196,44) if spacious else Vector2(145,34)
		leave.clip_text=false
		leave.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		leave.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		leave.add_theme_stylebox_override("normal",MatchmakingDesign.skin(Color("#322322"),Color("#bd624c"),7,7,true))
		leave.add_theme_color_override("font_color",Color("#ffb8a4"))
		if npc_led and not ui.match_busy:
			var actions := VBoxContainer.new()
			actions.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			actions.add_theme_constant_override("separation",5)
			header.add_child(actions)
			actions.add_child(ui._npc_party_ready_button())
			actions.add_child(leave)
		else:
			header.add_child(leave)
		var hint := ""
		if ui.queue_cancel_pending: hint="Завершаем отмену поиска…"
		elif cancels_search: hint="При выходе твой поиск отменится."
		elif searching: hint="Чтобы выйти, сначала отмени поиск."
		elif ui.match_busy: hint="Сейчас нельзя выйти: матч уже найден."
		elif ui.has_meta("party_waiting"): hint="Ожидание прекратится. Время продолжит идти." if ui.clock_running else "Ожидание прекратится. Пауза сохранится."
		if not hint.is_empty():
			leave.tooltip_text=hint
			var detail: Label=ui._label(hint,13,MUTED,false)
			detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			intro.add_child(detail)
	else:
		var browse: Button=ui._button(Portal.words(ui,"FIND A PARTY","НАЙТИ ГРУППУ"),Callable(ui,"_open_npc_parties"),false)
		browse.name="FaceitBrowseParties"
		browse.disabled=ui.match_busy or ui.activity_busy
		browse.custom_minimum_size=Vector2(214,44) if spacious else Vector2(145,30)
		browse.clip_text=false
		browse.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		browse.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		browse.tooltip_text=Portal.words(ui,"Browse available NPC parties","Посмотреть доступные группы NPC")
		header.add_child(browse)
	# Keep every legacy member accessible without opening the locked seats.
	if amount>Rules.MAX_PARTY_SIZE:
		var excess:=HFlowContainer.new()
		card.add_child(excess)
		excess.add_child(ui._label(ui._t("PARTY TOO LARGE"),13,Portal.ORANGE,true))
		if not npc_led:
			for raw in ui.party_ids.slice(World.PARTY_LIMIT):
				var extra_id:=str(raw)
				var extra:=World.profile(ui.career,extra_id)
				var kick: Button=ui._button("×  "+str(extra.get("name",extra_id)),Callable(ui,"_toggle_party").bind(false,extra_id),false)
				kick.name="FaceitRemoveParty_"+extra_id
				kick.disabled=ui.match_busy or ui.activity_busy
				excess.add_child(kick)
	var roster:=HFlowContainer.new()
	roster.name="FaceitPartySlots"
	roster.add_theme_constant_override("h_separation",12 if spacious else 5)
	roster.add_theme_constant_override("v_separation",5)
	card.add_child(roster)
	var portrait_size := 192.0 if spacious else 86.0
	var ids: Array=["","","you","",""]
	var positions: Array=[1,0]
	for i in range(mini(World.PARTY_LIMIT,ui.party_ids.size())): ids[positions[i]]=str(ui.party_ids[i])
	for i in range(5):
		var id:=str(ids[i])
		var profile:=World.profile(ui.career,id) if not id.is_empty() and id!="you" else {}
		var occupied:=id=="you" or not profile.is_empty()
		var tile:=PanelContainer.new()
		tile.name="FaceitPartySlot%d"%i
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size=Vector2(104,portrait_size+100)
		tile.add_theme_stylebox_override("panel",MatchmakingDesign.skin(Color("#26354a") if id=="you" else Color("#1b232d") if occupied else Color("#171d25"),Portal.ORANGE if id=="you" else Color("#3d5365") if occupied else Color("#333b47"),8,4,id=="you"))
		roster.add_child(tile)
		var surface := tile.get_theme_stylebox("panel") as StyleBoxFlat
		surface.set_meta("lobby_surface",true)
		surface.bg_color = Color("#30211c") if id=="you" else Color("#11141b")
		surface.border_color = Portal.ORANGE if id=="you" else Color("#343944")
		var content:=VBoxContainer.new()
		content.add_theme_constant_override("separation",2)
		tile.add_child(content)
		var slot_header:=HBoxContainer.new()
		slot_header.add_theme_constant_override("separation",3)
		content.add_child(slot_header)
		var tag: Label=ui._label(Portal.words(ui,"YOU","ТЫ") if id=="you" else ("КАПИТАН" if npc_led and id==str(ui.npc_party_host.get("leader","")) else Portal.words(ui,"SEAT %02d","СЛОТ %02d")%(i+1)),13,Portal.ORANGE if id=="you" else MUTED,true)
		tag.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		slot_header.add_child(tag)
		if i>=Rules.MAX_PARTY_SIZE:
			surface.bg_color=Color("#151619")
			surface.border_color=Color("#363334")
			_closed_party_seat(ui,content,i,spacious)
			continue
		if occupied and id!="you" and not npc_led:
			var remove: Button=Portal.orange_button(ui,"×",Callable(ui,"_toggle_party").bind(false,id),false)
			remove.name="FaceitRemoveParty_"+id
			remove.tooltip_text=Portal.words(ui,"Remove from party","Убрать из группы")
			remove.disabled=ui.match_busy or ui.activity_busy
			remove.custom_minimum_size=Vector2(25,23)
			slot_header.add_child(remove)
		if occupied:
			var nick:=Accounts.nickname(ui.career) if id=="you" else str(profile.get("name",id))
			var picture:=MatchmakingDesign.portrait(content,Art.account_avatar(ui.career,id),portrait_size,Callable(ui,"_open_context_profile").bind(id),id=="you",nick+" · "+Portal.words(ui,"Open profile","Открыть профиль"))
			picture.set_meta("profile_id",id)
			var name_link: Button=ui._nickname_button(id,nick,21 if spacious else 15,WHITE,true)
			name_link.alignment=HORIZONTAL_ALIGNMENT_CENTER
			name_link.custom_minimum_size.y=23
			content.add_child(name_link)
			var preferred := RoleDisplay.preferred(ui.career if id=="you" else profile)
			var role_label: Label=ui._label(preferred,15 if spacious else 12,RoleDisplay.ink(preferred),true)
			role_label.name="FaceitPartyRole"
			role_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			role_label.tooltip_text=RoleDisplay.hint(preferred,ui.ui_language=="ru",false)
			content.add_child(role_label)
			var rating:=int(ui.career["elo"]) if id=="you" else int(profile.get("elo",0))
			var level_row:=HBoxContainer.new()
			level_row.alignment=BoxContainer.ALIGNMENT_CENTER
			level_row.add_theme_constant_override("separation",5)
			content.add_child(level_row)
			if rating>=100:
				var badge:=Portal.LevelBadge.make(rating,ui.ui_language=="ru",28.0)
				badge.modulate=Color(1.25,1.25,1.25,1.0)
				level_row.add_child(badge)
			var elo: Label=ui._label("%d ELO"%rating if rating>=100 else "—",15,WHITE,true)
			elo.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			level_row.add_child(elo)
			if id!="you":
				var status:=Rules.public_presence(ui.career,id,Rules.presence(ui.career,id,ui.party_ids))
				var pause := Sessions.break_caption(ui.career,id,ui.ui_language=="ru")
				var status_label: Label=ui._label(ui._t(status) if pause.is_empty() else pause,13,presence_color(status) if pause.is_empty() else Portal.ORANGE,false)
				status_label.tooltip_text=presence_text(ui,id,status) if pause.is_empty() else pause
				if not pause.is_empty():
					status_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
				else:
					status_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
					status_label.clip_text=true
				status_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				content.add_child(status_label)
				var series_text:=Sessions.Series.summary(state.get("party_sessions",{}),id,ui.ui_language)
				if not series_text.is_empty():
					var series_label: Label=ui._label(series_text,10,Portal.ORANGE,true)
					series_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
					series_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
					content.add_child(series_label)
		else:
			var invite:=Portal.orange_button(ui,"",Callable(ui,"_set_social_tab").bind("FRIENDS"),false)
			invite.name="FaceitEmptySlot"+str(i)
			invite.custom_minimum_size=Vector2(0,portrait_size+58)
			invite.size_flags_vertical=Control.SIZE_EXPAND_FILL
			var center := VBoxContainer.new()
			center.mouse_filter=Control.MOUSE_FILTER_IGNORE
			center.alignment=BoxContainer.ALIGNMENT_CENTER
			center.add_theme_constant_override("separation",10)
			invite.add_child(center)
			center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			var icon := TextureRect.new()
			icon.texture=MatchmakingDesign.invite_icon()
			icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
			icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size.y=62 if spacious else 40
			icon.modulate=Color("#b9c3d2")
			center.add_child(icon)
			var free: Label=ui._label("Пригласить",18 if spacious else 13,WHITE,true)
			free.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			free.mouse_filter=Control.MOUSE_FILTER_IGNORE
			center.add_child(free)
			invite.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			invite.add_theme_stylebox_override("hover",MatchmakingDesign.skin(Color("#283442"),Portal.ORANGE,7,4,true))
			invite.disabled=ui.match_busy or ui.activity_busy or npc_led
			if invite.disabled: center.modulate=Color("#707580")
			invite.tooltip_text=Portal.words(ui,"Invite a friend","Пригласить друга")
			content.add_child(invite)
			if not id.is_empty():
				var remove: Button=Portal.orange_button(ui,Portal.words(ui,"REMOVE UNAVAILABLE SLOT","ОСВОБОДИТЬ СЛОТ"),Callable(ui,"_toggle_party").bind(false,id),false)
				remove.disabled=ui.match_busy or ui.activity_busy
				content.add_child(remove)
	if ui.has_meta("party_waiting"):
		Sessions.button(ui,card,Portal.words(ui,"Stop waiting","Прекратить ожидание"),Sessions.cancel_wait.bind(ui),ui.match_busy or ui.activity_busy)
	elif Sessions.break_wait_possible(ui.career,ui.party_ids):
		Sessions.button(ui,card,Portal.words(ui,"Wait for teammates","Дождаться напарников"),Sessions.wait_for_break.bind(ui),ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running or ui.clock_running or npc_led)
	var friends: Array = sorted_friends(state)
	var contract: Dictionary=ui.career.get("darknet_service",{}).get("active",{})
	var paid_partner:=str(contract.get("helper_account",""))
	if not paid_partner.is_empty() and Accounts.active_id(ui.career)==str(contract.get("slot","")) and not paid_partner in friends:
		friends.push_front(paid_partner)
	# Occupied cards already own the remove action. Avoid duplicate controls.
	for id in ui.party_ids: friends.erase(id)
	var row:=HFlowContainer.new()
	row.add_theme_constant_override("h_separation",6)
	row.add_theme_constant_override("v_separation",4)
	card.add_child(row)
	var live_ids:=World.live_ids(ui.career)
	for i in range(mini(4,friends.size())):
		var id: String = friends[i]
		var p := World.profile(ui.career, id)
		if p.is_empty():
			continue
		var toggle := CheckButton.new()
		toggle.name = "FaceitPartyInvite_"+id
		var friend_status:=_social_status(ui,id,live_ids)
		toggle.text = str(p["name"])
		if spacious:
			toggle.custom_minimum_size.y=44
			toggle.add_theme_stylebox_override("normal",MatchmakingDesign.skin(Color("#22252c"),Color("#42444d"),7,6))
			toggle.add_theme_font_size_override("font_size",16)
		toggle.add_theme_color_override("font_color",presence_color(friend_status))
		toggle.button_pressed = ui.party_ids.has(id)
		var reason := "PARTY FULL" if ui.party_ids.size()>=World.PARTY_LIMIT else Rules.party_invite_reason(ui.career,id,false,state)
		toggle.disabled = npc_led or ui.match_busy or ui.activity_busy or p.has("retired_day") or (not toggle.button_pressed and (ui.party_ids.size() >= World.PARTY_LIMIT or not reason.is_empty()))
		toggle.tooltip_text = "Состав собирает капитан." if npc_led else presence_text(ui,id,friend_status)+("\n"+ui._t(reason) if not reason.is_empty() else "")
		toggle.toggled.connect(ui._toggle_party.bind(id))
		row.add_child(toggle)
	var invitations: Button = Portal.orange_button(ui,Portal.words(ui,"Friends (%d)","Друзья (%d)") % (state["invites"].size()+_open_request_count(state)),Callable(ui,"_set_social_tab").bind("INVITES"),false)
	invitations.name = "FaceitPartyInvitations"
	invitations.disabled = ui.match_busy or ui.activity_busy
	row.add_child(invitations)
	Sessions.button(ui,row,"Напарники и стаки",ui._set_social_tab.bind("PARTNERS"),ui.match_busy or ui.activity_busy)
	if not ui.social_notice.is_empty():
		var notice: Label=ui._label(ui.social_notice,15 if spacious else 12,Portal.ORANGE,false)
		notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		card.add_child(notice)

static func season_summary(ui, card: Control) -> void:
	var s := Rules.sync_season(ui.career)
	var days_left := Rules.season_days_left(ui.career)
	var gain := int(ui.career["elo"])-int(s["own_start"])
	card.add_child(ui._label(ui._t("SEASON %02d  ·  %d DAYS LEFT") % [int(s["number"]), days_left], 12, GREEN, true))
	card.add_child(ui._label(ui._t("Season ELO change: %+d") % gain, 12, WHITE, true))
	card.add_child(ui._button("ТОП-20 СЕЗОНА FACEIT", Callable(ui, "_show_page").bind("FACEIT_SEASON"), false))
	var elo := int(ui.career["elo"])
	card.add_child(ui._label(ui._t("Next season reset (3000 cap): %d → %d (%+d)") % [elo, Rules.reset_elo(elo), Rules.reset_elo(elo) - elo], 12, MUTED, false))
	if int(s.get("last_reset", 0)) > 0:
		card.add_child(ui._label(ui._t("Previous season reset: -%d ELO") % int(s["last_reset"]), 12, MUTED, false))
	var target := Rules.next_elo(int(ui.career["elo"]))
	if target > int(ui.career["elo"]):
		card.add_child(ui._label(ui._t("%d ELO to %s") % [target-int(ui.career["elo"]), Rules.label(target)], 12, MUTED, false))

# Social hub: render only the selected section. Search and contact selection
# update locally instead of rebuilding the entire page.
static func _link_style(bg: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	return style

static func _link_button(ui, label_text: String, action: Callable, selected: bool, accent: Color) -> Button:
	var button: Button = ui._button(label_text,action,false)
	var normal := _link_style(accent.darkened(0.72) if selected else Color("#171a25"),accent.darkened(0.40) if selected else Color("#2b303d"))
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",_link_style(accent.darkened(0.58) if selected else Color("#272b39"),accent.darkened(0.25)))
	var pressed := _link_style(accent.darkened(0.55),accent)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("hover_pressed",pressed)
	button.add_theme_color_override("font_color",Color("#eeeaff") if selected else Color("#c4cbdc"))
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	button.add_theme_color_override("font_pressed_color",Color.WHITE)
	button.add_theme_color_override("font_hover_pressed_color",Color.WHITE)
	button.add_theme_color_override("font_focus_color",Color("#eeeaff") if selected else Color("#c4cbdc"))
	button.disabled = ui.match_busy or ui.activity_busy
	return button

static func _link_divider() -> HSeparator:
	var separator := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color=Color("#2b3345")
	line.thickness=1
	separator.add_theme_stylebox_override("separator",line)
	separator.add_theme_constant_override("separation",8)
	return separator

static func _link_label(value: String, font_size: int, color: Color = WHITE) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",font_size)
	if font_size>=17: label.add_theme_font_override("font",LinkSections.heading_font())
	label.add_theme_color_override("font_color",color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

static func _link_panel(parent: Control, bg: Color, ratio: float = 1.0) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.size_flags_stretch_ratio = ratio
	frame.add_theme_stylebox_override("panel",_link_style(bg,Color("#252b3b")))
	parent.add_child(frame)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",10)
	frame.add_child(body)
	return body

const LinkDesk = preload("res://scripts/link_workspace_ui.gd")

static func _link_nav_item(ui, nav: VBoxContainer, title: String, icon: String, node_name: String, action: Callable, selected: bool=false) -> void:
	var button:=_link_button(ui,title,action,selected,LinkDesk.ACCENT)
	button.name=node_name
	nav.add_child(button)
	LinkDesk.action(button,false,icon,0,true)
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y=43
	button.clip_text=true
	button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	button.tooltip_text=title
	button.set_meta("link_active",selected)
	button.accessibility_name=("Текущий раздел: " if selected else "")+title
	button.add_theme_constant_override("h_separation",12)
	button.add_theme_color_override("font_color",LinkDesk.TEXT if selected else Color("#cec9d9"))
	button.add_theme_color_override("icon_normal_color",LinkDesk.ACCENT if selected else LinkDesk.DIM)
	if selected:
		var skin:=LinkDesk.box(Color("#3c3156"),Color("#544275"))
		skin.border_width_left=3
		skin.border_color=Color("#8164af")
		button.add_theme_stylebox_override("normal",skin)
		button.add_theme_font_override("font",LinkSections.heading_font())

# An identity opened from a LINK list is a drill-in, not the user's own
# profile. Keep the originating route highlighted without changing that route.
static func _link_selection(ui, page: String) -> String:
	if page!="SOCIAL": return page
	var tab := str(ui.social_tab)
	if tab!="LINK_PROFILE" or str(ui.get_meta("link_public_identity","you"))=="you": return tab
	var origin: Dictionary=ui.get_meta("link_identity_origin",{})
	if bool(origin.get("faceit_workspace",false)): return ""
	var route := str(origin.get("page",""))
	if route in ["NEWS","AWARDS"]: return route
	var origin_tab := str(origin.get("tab",""))
	return origin_tab if route=="SOCIAL" and origin_tab!="LINK_PROFILE" else ""

static func _link_navigation(ui, nav: VBoxContainer, page: String) -> void:
	nav.name="LinkNavigation"
	var selected := _link_selection(ui,page)
	nav.add_theme_constant_override("separation",5)
	var brand:=LinkDesk.h(nav,10)
	brand.custom_minimum_size.y=73
	LinkDesk.glyph(brand,"LINK",44)
	var wordmark:=LinkDesk.v(brand,0)
	wordmark.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	wordmark.add_child(_link_label("LINK",29,LinkDesk.TEXT))
	wordmark.add_child(_link_label("Социальная сеть",14,LinkDesk.DIM))
	nav.add_child(_link_divider())
	var private_inbox=preload("res://scripts/link_private_inbox.gd")
	var total:=Dialogue.total_unread(private_inbox.existing_state(ui.career))
	var groups:=LinkGroupsUI.G.invite_count(ui.career)+LinkGroupsUI.G.total_unread(ui.career)
	var tab:=Callable(ui,"_set_social_tab")
	_link_nav_item(ui,nav,"Сообщения"+("  ·  %d"%total if total else ""),"MESSAGES","LinkPrivateNav",tab.bind("LINK_DM"),selected=="LINK_DM")
	_link_nav_item(ui,nav,"Поиск людей","LFG","LinkPeopleNav",tab.bind("LINK_PEOPLE"),selected=="LINK_PEOPLE")
	_link_nav_item(ui,nav,"Группы"+("  ·  %d"%groups if groups else ""),"GROUPS","LinkGroupsNav",tab.bind("GROUPS"),selected=="GROUPS")
	_link_nav_item(ui,nav,"Мой профиль","LINK_PROFILE","LinkIdentityNav",tab.bind("LINK_PROFILE"),selected=="LINK_PROFILE")
	_link_nav_item(ui,nav,"Справочник","GUIDE","LinkGuideNav",tab.bind("LINK_GUIDE"),selected=="LINK_GUIDE")
	nav.add_child(_link_divider())
	nav.add_child(_link_label("   СООБЩЕСТВА",12,LinkDesk.DIM))
	_link_nav_item(ui,nav,"LINK Classic","COMMUNITY","LinkSection_CLASSIC",tab.bind("COMMUNITY"),selected=="COMMUNITY")
	_link_nav_item(ui,nav,"Штаб команды","PARTNERS","LinkSection_HQ",tab.bind("LINK_HQ"),selected=="LINK_HQ")
	nav.add_child(_link_divider())
	nav.add_child(_link_label("   КАРЬЕРА",12,LinkDesk.DIM))
	_link_nav_item(ui,nav,"Личные события","EVENTS","LinkOpenNEWS",Callable(ui,"_open_career_page").bind("NEWS"),selected=="NEWS")
	_link_nav_item(ui,nav,"Награды","AWARDS","LinkOpenAWARDS",Callable(ui,"_open_career_page").bind("AWARDS"),selected=="AWARDS")
	var spacer:=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	nav.add_child(spacer)
	nav.add_child(_link_divider())
	nav.add_child(_link_label("   FACEIT   ↗",12,Color("#edb487")))
	_link_nav_item(ui,nav,"Друзья FACEIT","FRIENDS","FaceitSocialBack",Callable(ui,"_open_faceit_social").bind("FRIENDS"))
	_link_nav_item(ui,nav,"Заявки в друзья","INCOMING","LinkFaceitRequests",Callable(ui,"_open_faceit_social").bind("INCOMING"))

const LinkSections = preload("res://scripts/link_sections.gd")
const LinkVisuals = preload("res://scripts/link_visuals.gd")
const LinkGroupsUI = preload("res://scripts/link_group_ui.gd")

# Every LINK route gets the same brand, sidebar, content inset and theme.
# This is a view factory only: no route, role, identity or inbox state writes.
static func link_page(ui, page: String) -> VBoxContainer:
	ui.shell_topbar.hide()
	ui.shell_background.color=LinkDesk.BG
	ui.page_scroll.add_theme_stylebox_override("panel",LinkDesk.box(LinkDesk.BG,LinkDesk.BG,0,0,0))
	var root := HBoxContainer.new()
	root.name="LinkWorkspace"
	root.theme=preload("res://scripts/cyber_design.gd").page_theme("SOCIAL")
	root.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation",10)
	root.custom_minimum_size.y=maxf(320.0,ui.page_scroll.size.y-16.0)
	ui.page_container.add_child(root)
	var view_width: float=ui.get_viewport_rect().size.x
	var rail_width := 248.0 if view_width>=1180.0 else (214.0 if view_width>=900.0 else 188.0)
	var nav_scroll := ScrollContainer.new()
	nav_scroll.name="LinkNavigationScroll"
	nav_scroll.custom_minimum_size.x=rail_width
	nav_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	nav_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	nav_scroll.follow_focus=true
	root.add_child(nav_scroll)
	var nav := _link_panel(nav_scroll,LinkDesk.SURFACE,0.20)
	_link_navigation(ui,nav,page)
	var content := VBoxContainer.new()
	content.name="LinkContent"
	content.set_meta("link_content_width",maxf(300.0,view_width-40.0-10.0-rail_width))
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",8)
	root.add_child(content)
	return content

static func _link_social(ui) -> void:
	# Old browser history can contain the former combined workspace.
	if ui.social_tab=="PARTNERS": ui.social_tab="LINK_HQ"
	if not ui.social_tab in ["COMMUNITY","LINK_PROFILE","GROUPS","LINK_GUIDE","LINK_DM","LINK_HQ","LINK_PEOPLE"]: ui.social_tab="LINK_DM"
	var content := link_page(ui,"SOCIAL")
	if not ui.social_notice.is_empty():
		var notice := _link_label(ui._t(ui.social_notice),13,Color("#73e7c7"))
		notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(notice)
	match ui.social_tab:
		"LINK_DM": load("res://scripts/link_private_ui.gd").build(ui,content)
		"LINK_PEOPLE":
			var directory = load("res://scripts/link_people.gd").new()
			content.add_child(directory)
			directory.setup(ui)
		"LINK_PROFILE": LinkSections.identity(ui,content)
		"LINK_GUIDE": LinkSections.communication_guide(ui,content)
		"GROUPS": LinkGroupsUI.build(ui,content,{})
		"COMMUNITY": LinkSections.classic(ui,content,{})
		"LINK_HQ": LinkSections.hq(ui,content)

static func link_guest(ui) -> void:
	_link_social(ui)

static func social(ui) -> void:
	if not ui.faceit_workspace:
		_link_social(ui)
		return
	var state := Rules.social(ui.career)
	if not ui.social_tab in ["FRIENDS","INCOMING","OUTGOING","INVITES","MESSAGES","COMMUNITY","FILTERS","RIVALS","PARTNERS"]: ui.social_tab="FRIENDS"
	# Party Hub has its own compact navigation and explicit back links.
	if ui.social_tab=="PARTNERS":
		Sessions.build(ui,ui.page_container)
		return
	var tabs := HFlowContainer.new()
	tabs.name = "SocialTabs"
	tabs.add_theme_constant_override("h_separation",5)
	tabs.add_theme_constant_override("v_separation",4)
	ui.fixed_page_bar.add_child(tabs)
	for item in [["FRIENDS","FRIENDS"],["INCOMING","INCOMING REQUESTS"],["OUTGOING","OUTGOING REQUESTS"],["INVITES","PARTY INVITES"],["MESSAGES","MESSAGES"],["COMMUNITY","COMMUNITIES"],["FILTERS","FILTERS"],["RIVALS","RIVALS"],["PARTNERS","Напарники"]]:
		var key := str(item[0])
		var title: String = str({"FRIENDS":"Друзья","INCOMING":"Входящие","OUTGOING":"Исходящие","INVITES":"Приглашения","MESSAGES":"Диалоги","COMMUNITY":"Сообщества","FILTERS":"Фильтры","RIVALS":"Соперники","PARTNERS":"Напарники","LFG":"Поиск пати"}[key])
		if key == "INVITES":
			var pending: int = state["invites"].size()+state["duel_offers"].size()
			if pending > 0:
				title += " (%d)" % pending
		if key in ["INCOMING","OUTGOING"]:
			var open := 0
			for request in Rules.request_rows(state,"IN" if key=="INCOMING" else "OUT"):
				open += int(request.get("status","") in ["PENDING","INCOMING"])
			if open>0:
				title += " (%d)" % open
		if key=="MESSAGES":
			var unread:=Dialogue.total_unread(state)
			if unread>0: title+=" (%d)"%unread
		var tab: Button = ui._button(title, Callable(ui, "_set_social_tab").bind(key), ui.social_tab == key) if ui.faceit_workspace else _link_button(ui,title,Callable(ui,"_set_social_tab").bind(key),ui.social_tab==key,Color("#a890ff"))
		tab.name = "SocialTab" + key
		SocialDesign.action(tab,ui.social_tab==key,key)
		tab.custom_minimum_size.y=32
		if ui.social_tab!=key:
			tab.add_theme_stylebox_override("normal",SocialDesign.skin(Color("#1b1b1b"),Color("#1b1b1b"),10,5))
		else:
			var active := SocialDesign.skin(Color("#302219"),Color("#302219"),10,5)
			active.border_width_bottom=3
			active.border_color=SocialDesign.ORANGE
			tab.add_theme_stylebox_override("normal",active)
			tab.add_theme_color_override("font_color",SocialDesign.ORANGE)
			tab.add_theme_color_override("icon_normal_color",SocialDesign.ORANGE)
		tabs.add_child(tab)
	# Rivals need neither a friend-presence scan nor the party toolbar.
	if ui.social_tab=="RIVALS":
		_rival_list(ui,state)
		return
	if ui.social_tab=="COMMUNITY":
		community(ui)
		return
	var live := World.live_ids(ui.career)
	var contacts := _contacts(ui,state,live)
	SocialDesign.header(ui,contacts)
	match ui.social_tab:
		"INCOMING":
			_social_requests(ui,state,"IN")
		"OUTGOING":
			_social_requests(ui,state,"OUT")
		"INVITES":
			_social_invites(ui, state)
		"MESSAGES":
			_social_workspace(ui,state,contacts)
		"FILTERS":
			_social_filters(ui, state)
		_:
			_social_workspace(ui, state, contacts)

static func _social_status(ui, id: String, live: Variant,context: Variant=null) -> String:
	return Rules.public_presence(ui.career,id,Rules.presence(ui.career,id,ui.party_ids,live),context)

static func is_busy_presence(status: String) -> bool:
	return status in BUSY_PRESENCE

static func presence_color(status: String) -> Color:
	if status in ["ONLINE","PARTY","QUEUED FOR FACEIT"]:
		return GREEN
	if is_busy_presence(status):
		return Color("#ffb35a")
	return RED if status in ["BANNED","INJURED"] else MUTED

static func presence_text(ui, id: String, status: String) -> String:
	var shown := Rules.public_presence(ui.career,id,status)
	var detail := Rules.presence_detail(ui.career,id,shown)
	return ui._t(shown)+(" · "+detail if not detail.is_empty() else "")

# Cheap change detection on clock steps; never rebuild the entire site on
# every simulated minute. Actual actions still revalidate on click.
static func presence_signature(ui) -> String:
	if ui.active_page=="SOCIAL" and not ui.faceit_workspace:
		if ui.social_tab=="GROUPS":
			return preload("res://scripts/link_group_store.gd").signature(ui.career,str(ui.get_meta("LinkGroupRoom","elo:2000")))
		return ""
	var s := Rules.social(ui.career)
	var ids: Array = s["friends"].duplicate()
	ids.append_array(s["invites"])
	ids.append_array(s["duel_offers"].keys())
	ids.append_array(s["friend_requests"].keys())
	ids.append_array(ui.party_ids)
	if ui.active_page=="SOCIAL" and ui.social_tab=="MESSAGES":
		ids.append_array(s.get("dm_threads",{}).keys())
		if not ui.social_contact_id.is_empty():
			ids.append(ui.social_contact_id)
	if ui.active_page=="PROFILE" and ui.profile_id!="you":
		ids.append(ui.profile_id)
	var live := Rules.live_owners(ui.career)
	var projection: Dictionary={}
	var seen := {}
	var signature := PackedStringArray()
	for raw in ids:
		var id := str(raw)
		if seen.has(id):
			continue
		seen[id] = true
		var status := Rules.public_presence(ui.career,id,Rules.presence(ui.career,id,ui.party_ids,live),projection)
		var detail := Rules.presence_detail(ui.career,id,status)
		# Waiting counters change with the clock, but don't force a full
		# interface rebuild on each three-minute simulation quantum.
		if status=="QUEUED FOR FACEIT":
			detail = str(floori(float(detail.trim_suffix("′"))/5.0))
		signature.append("%s:%s:%s" % [id,status,detail])
		if status in ["ONLINE","QUEUED FOR FACEIT"]:
			signature.append(Rules.party_invite_reason(ui.career,id,false,s,live))
	signature.append(str(ui.party_ids))
	signature.append(str(s["invites"]))
	if ui.social_tab=="PARTNERS" and ui.active_page=="SOCIAL":
		signature.append(str(s.get("party_sessions",{}).get("plans",{})))
		signature.append(str(s.get("party_sessions",{}).get("series",{})))
		signature.append(str(s.get("party_sessions",{}).get("stacks",{})))
	signature.append(str(s["duel_offers"]))
	for id in s["friend_requests"]:
		signature.append(str(id)+":"+str(s["friend_requests"][id].get("status","")))
	if ui.social_tab in ["INCOMING","OUTGOING"]:
		signature.append(str(ui.career["day"]))
	if ui.active_page=="SOCIAL":
		signature.append(str(s["dialogue_serial"]))
	return "|".join(signature)


static func _contacts(ui, s: Dictionary, live: Variant) -> Array:
	var contacts: Array = []
	var projection: Dictionary={}
	var ids: Array = s["friends"].duplicate()
	if ui.social_tab=="MESSAGES":
		if not ui.social_contact_id.is_empty() and not ui.social_contact_id in ids:
			ids.append(ui.social_contact_id)
		var threads: Dictionary=s.get("dm_threads",{})
		var thread_ids: Array=threads.keys().filter(func(id): return threads[id] is Array and not threads[id].is_empty() and threads[id][0] is Dictionary)
		thread_ids.sort_custom(func(a,b):
			var first := int(threads[a][0].get("serial",0))
			var second := int(threads[b][0].get("serial",0))
			return first>second if first!=second else str(a)<str(b))
		for target in thread_ids.slice(0,80):
			if not target in ids:
				ids.append(target)
		for msg in s["dialogue_feed"]:
			var target := str(msg.get("id",""))
			if ids.size()>=80:
				break
			if not target in ids:
				ids.append(target)
	for raw in ids:
		var id := str(raw)
		var is_friend := Rules.is_friend_in(ui.career,s,id)
		if not is_friend and (ui.social_tab!="MESSAGES" or not Rules.can_message_in(ui.career,s,id)):
			continue
		var p := World.profile(ui.career, id)
		if p.is_empty():
			continue
		var bond := Dialogue.bond(s, id)
		var status := _social_status(ui, id, live,projection)
		var priority := 0 if status == "PARTY" else (1 if status in ["ONLINE","QUEUED FOR FACEIT"] else (2 if is_busy_presence(status) else 3))
		var latest: Array=Dialogue.thread_messages(s,id) if ui.social_tab=="MESSAGES" else []
		contacts.append({"id":id,"name":str(p["name"]),"elo":int(p["elo"]),"friend":is_friend,"status":status,"priority":priority,"favorite":bool(bond["favorite"]),"trust":int(bond["trust"]),"unread":Dialogue.unread(s,id) if ui.social_tab=="MESSAGES" else 0,"last_serial":int(latest[0].get("serial",0)) if not latest.is_empty() else 0})
	contacts.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if bool(a["favorite"]) != bool(b["favorite"]):
			return bool(a["favorite"])
		if ui.social_tab=="MESSAGES":
			if (int(a["unread"])>0)!=(int(b["unread"])>0): return int(a["unread"])>0
			if int(a["last_serial"])!=int(b["last_serial"]): return int(a["last_serial"])>int(b["last_serial"])
		if int(a["priority"]) != int(b["priority"]):
			return int(a["priority"]) < int(b["priority"])
		if int(a["trust"]) != int(b["trust"]):
			return int(a["trust"]) > int(b["trust"])
		return str(a["id"]) < str(b["id"]))
	return contacts

static func _social_workspace(ui, s: Dictionary, contacts: Array, parent: Control = null) -> void:
	if parent==null: parent=ui.page_container
	if ui.faceit_workspace and parent==ui.page_container:
		parent.size_flags_vertical=Control.SIZE_EXPAND_FILL
		# Both the page and its margin must participate in available-height
		# layout. The shell resets these on every route change.
		var margin:=parent.get_parent() as MarginContainer
		if is_instance_valid(margin): margin.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var workspace: BoxContainer
	if ui.faceit_workspace:
		workspace=BoxContainer.new()
		workspace.vertical=true
		workspace.resized.connect(SocialDesign.responsive_columns.bind(workspace,ui.page_scroll))
		SocialDesign.responsive_columns.call_deferred(workspace,ui.page_scroll)
	else:
		workspace=HBoxContainer.new() if ui.page_scroll.size.x>=880.0 else VBoxContainer.new()
	workspace.name = "SocialWorkspace" if ui.social_tab=="FRIENDS" else "SocialMessagesWorkspace"
	workspace.add_theme_constant_override("separation", 10)
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(workspace)
	var left: VBoxContainer = ui._card(workspace, "КОНТАКТЫ", "", 0)
	var right: VBoxContainer = ui._card(workspace, "", "", 0)
	right.name = "SocialContactDetails"
	var link: bool = not ui.faceit_workspace
	(left.get_parent().get_parent() as Control).size_flags_stretch_ratio = 0.58 if link else 0.53
	(right.get_parent().get_parent() as Control).size_flags_stretch_ratio = 1.42 if link else 1.47
	if link:
		for column in [left,right]:
			var frame: PanelContainer = column.get_parent().get_parent() as PanelContainer
			frame.add_theme_stylebox_override("panel",_link_style(Color("#111622"),Color("#252b3b")))
		left.add_theme_constant_override("separation",10)
		left.get_child(0).add_theme_font_size_override("font_size",19)
		left.get_child(0).add_theme_font_override("font",LinkSections.heading_font())
		(left.get_child(0) as Label).text = "Диалоги" if ui.ui_language=="ru" and ui.social_tab=="MESSAGES" else "Messages" if ui.social_tab=="MESSAGES" else ui._t("FRIENDS")
	else:
		for column in [left,right]:
			var frame: PanelContainer=column.get_parent().get_parent() as PanelContainer
			frame.add_theme_stylebox_override("panel",SocialDesign.skin(SocialDesign.SURFACE,SocialDesign.EDGE,0,0))
		left.add_theme_constant_override("separation",8)
		left.get_child(0).add_theme_font_size_override("font_size",19)
		(left.get_child(0) as Label).text="Контакты"
		right.add_theme_constant_override("separation",9)
	var search := LineEdit.new()
	search.name = "SocialSearch"
	search.placeholder_text = ("Поиск собеседников" if ui.ui_language=="ru" else "Search conversations") if ui.social_tab=="MESSAGES" else (ui._t("SEARCH FRIENDS") if link else "Поиск по нику")
	search.clear_button_enabled = true
	search.text = ui.social_filter
	if link:
		search.custom_minimum_size.y=39
		search.add_theme_font_size_override("font_size",15)
		search.add_theme_stylebox_override("normal",_link_style(Color("#1b2130"),Color("#343b50")))
	if not link:
		search.custom_minimum_size.y=38
		search.add_theme_stylebox_override("normal",SocialDesign.skin(Color("#141414"),SocialDesign.EDGE,10,6))
		search.add_theme_stylebox_override("focus",SocialDesign.skin(Color("#141414"),SocialDesign.ORANGE,10,6))
	left.add_child(search)
	var filter := OptionButton.new()
	filter.name = "SocialStatusFilter"
	for item in ["ALL FRIENDS","AVAILABLE NOW","PINNED FRIENDS","IN TOURNAMENT","BUSY FRIENDS"]:
		filter.add_item(ui._t(item))
	filter.add_item("В матче")
	filter.add_item("Не в сети")
	filter.select(clampi(int(ui.social_status_filter),0,6))
	if link: filter.custom_minimum_size.y=34
	else: SocialDesign.action(filter)
	left.add_child(filter)
	if not link:
		var quick_filters := HBoxContainer.new()
		quick_filters.name="FaceitQuickStatusFilters"
		quick_filters.add_theme_constant_override("separation",4)
		left.add_child(quick_filters)
		var group := ButtonGroup.new()
		group.allow_unpress=true
		for entry in [[0,"Все"],[1,"В сети"],[5,"В матче"],[6,"Не в сети"]]:
			var mode_id := int(entry[0])
			var chip := Button.new()
			chip.text=str(entry[1])
			chip.toggle_mode=true
			chip.button_group=group
			chip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			SocialDesign.action(chip)
			chip.add_theme_font_size_override("font_size",12)
			chip.custom_minimum_size.y=29
			chip.add_theme_stylebox_override("normal",SocialDesign.skin(Color("#202020"),Color("#343434"),4,3))
			chip.add_theme_stylebox_override("pressed",SocialDesign.skin(Color("#38271e"),SocialDesign.ORANGE,4,3))
			chip.set_pressed_no_signal(filter.selected==mode_id)
			quick_filters.add_child(chip)
			chip.pressed.connect(func():
				filter.select(mode_id)
				filter.item_selected.emit(mode_id))
			filter.item_selected.connect(func(index: int): chip.set_pressed_no_signal(index==mode_id))
	var results: Label = ui._label("", 11, MUTED, false)
	results.name = "SocialContactResults"
	left.add_child(results)
	var list := ItemList.new()
	list.name = "SocialContactList"
	list.custom_minimum_size = Vector2(0, clampf(ui.page_scroll.size.y*0.42,160.0,380.0) if link else clampf(ui.page_scroll.size.y*0.34,140.0,300.0))
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.fixed_icon_size = Vector2i(42,42) if link else Vector2i(36,36)
	list.max_columns = 1
	list.allow_reselect = true
	list.auto_height = false
	list.add_theme_constant_override("v_separation", 6)
	list.add_theme_font_size_override("font_size", 15)
	if not link:
		list.size_flags_vertical=Control.SIZE_EXPAND_FILL
		list.add_theme_stylebox_override("panel",SocialDesign.skin(Color("#171717"),SocialDesign.EDGE,6,6))
		list.add_theme_stylebox_override("selected",ui._make_style(Color("#372a23"),Color("#ff9251"),5))
		list.add_theme_stylebox_override("selected_focus",ui._make_style(Color("#372a23"),Color("#ff9251"),5))
	if link:
		list.size_flags_vertical=Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("v_separation",12)
		list.add_theme_stylebox_override("panel",_link_style(Color("#111622"),Color("#111622")))
		list.add_theme_stylebox_override("selected",_link_style(Color("#302553"),Color("#8e75da")))
		list.add_theme_stylebox_override("selected_focus",_link_style(Color("#302553"),Color("#8e75da")))
	left.add_child(list)
	if link or contacts.size()<=80:
		# Retain the native ItemList as the selection/filter model; visible rows
		# use native buttons with separate name, preview and presence labels.
		list.hide()
		var cards_scroll := ScrollContainer.new()
		cards_scroll.name="LinkContactScroll" if link else "FaceitContactScroll"
		cards_scroll.custom_minimum_size.y=clampf(ui.page_scroll.size.y*0.42,160.0,380.0) if link else clampf(ui.page_scroll.size.y*0.46,180.0,450.0)
		cards_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
		cards_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		left.add_child(cards_scroll)
		var cards := VBoxContainer.new()
		cards.name="LinkContactCards" if link else "FaceitContactCards"
		cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cards.add_theme_constant_override("separation",6 if link else 3)
		cards_scroll.add_child(cards)
	var known := false
	for contact in contacts:
		known = known or contact["id"] == ui.social_contact_id
	if not known:
		ui.social_contact_id = ""
		ui.social_show_inquiry = false
	_fill_contacts(ui, list, results, contacts,s)
	_social_detail(ui, right, s, contacts)
	workspace.set_meta("contacts",contacts)
	search.text_changed.connect(func(value: String):
		contacts.assign(_contacts(ui,s,Rules.live_owners(ui.career)))
		ui.social_filter = value
		_fill_contacts(ui, list, results, contacts)
		_social_detail(ui, right, s, contacts))
	filter.item_selected.connect(func(index: int):
		contacts.assign(_contacts(ui,s,Rules.live_owners(ui.career)))
		ui.social_status_filter = index
		_fill_contacts(ui, list, results, contacts)
		_social_detail(ui, right, s, contacts))
	list.item_selected.connect(func(index: int):
		ui.social_contact_id = str(list.get_item_metadata(index))
		contacts.assign(_contacts(ui,s,Rules.live_owners(ui.career)))
		ui.social_show_inquiry = false
		_link_highlight_contacts(list)
		_social_detail(ui, right, s, contacts))

# When the user is typing in search, update the existing list in place
# instead of destroying the focused input or losing their filter.
static func refresh_contacts(ui) -> bool:
	var workspace := ui.page_container.find_child("SocialWorkspace" if ui.social_tab=="FRIENDS" else "SocialMessagesWorkspace",true,false) as Control
	if not is_instance_valid(workspace):
		return false
	var list := workspace.find_child("SocialContactList",true,false) as ItemList
	var results := workspace.find_child("SocialContactResults",true,false) as Label
	var right := workspace.find_child("SocialContactDetails",true,false) as Control
	if not is_instance_valid(list) or not is_instance_valid(results) or not is_instance_valid(right):
		return false
	var state := Rules.social(ui.career)
	var contacts: Array = workspace.get_meta("contacts",[])
	contacts.assign(_contacts(ui,state,Rules.live_owners(ui.career)))
	_fill_contacts(ui,list,results,contacts,state)
	_social_detail(ui,right,state,contacts)
	if ui.faceit_workspace: SocialDesign.refresh(ui,contacts)
	return true

static func _fill_contacts(ui, list: ItemList, results: Label, contacts: Array, prepared: Dictionary={}) -> void:
	list.clear()
	var club_context:=ClubBadge.ui_context(ui.career)
	var social_state:=Rules.social(ui.career) if prepared.is_empty() else prepared
	var card_parent := list.get_parent().find_child("FaceitContactCards" if ui.faceit_workspace else "LinkContactCards",true,false) as VBoxContainer
	var card_scroll := card_parent.get_parent() as ScrollContainer if card_parent!=null and ui.faceit_workspace else null
	var saved_scroll := card_scroll.scroll_vertical if card_scroll!=null else 0
	if card_parent!=null:
		for child in card_parent.get_children():
			card_parent.remove_child(child)
			child.queue_free()
	var query: String = str(ui.social_filter).strip_edges().to_lower()
	var mode: int = ui.social_status_filter
	for contact in contacts:
		if not query.is_empty() and not str(contact["name"]).to_lower().contains(query):
			continue
		if mode == 1 and not contact["status"] in ["ONLINE","PARTY","QUEUED FOR FACEIT"]:
			continue
		if mode == 2 and not bool(contact["favorite"]):
			continue
		if mode==3 and contact["status"] not in ["IN TOURNAMENT","PREPARING FOR TOURNAMENT","TEAM MATCH DAY"]:
			continue
		if mode==4 and contact["status"] in ["ONLINE","PARTY","QUEUED FOR FACEIT"]:
			continue
		if mode==5 and contact["status"]!="IN MATCH":
			continue
		if mode==6 and contact["status"]!="OFFLINE":
			continue
		var id:=str(contact["id"])
		# Contacts already contain a public projection from _contacts().
		var shown:=Rules.public_presence(ui.career,id,str(contact["status"]),club_context)
		var detail:=Rules.presence_detail(ui.career,id,shown)
		var status_text: String=ui._t(shown)+(" · "+detail if not detail.is_empty() else "")
		var avatar:=Art.account_avatar(ui.career,id)
		var text := "%s%s · %d · %s" % ["★ " if bool(contact["favorite"]) else "",contact["name"],contact["elo"],status_text]
		var index := list.item_count
		var restricted: bool=id in social_state["muted"] or Rules._blocked(social_state,id)
		if restricted:
			status_text="Без звука" if id in social_state["muted"] else "Заблокирован"
			text="%s · %s"%[contact["name"],status_text]
		var pending:=0 if restricted else Dialogue.unread(social_state,id)
		if pending>0: text+="  (%d)"%pending
		list.add_item(text,avatar)
		list.set_item_metadata(index, contact["id"])
		if card_parent!=null:
			var history:=[] if restricted else Dialogue.thread_messages(social_state,id).filter(func(item): return item.get("id")==id)
			var preview := "Нет сообщений" if ui.ui_language=="ru" else "No messages yet"
			if not history.is_empty():
				preview=Dialogue.message_text(history[0],ui.ui_language).replace("\n"," ").left(160)
				text += "\n"+preview
			if restricted: preview="Переписка приостановлена"
			var presence := presence_color(str(contact["status"]))
			if str(contact["status"]) in ["ONLINE","PARTY","QUEUED FOR FACEIT"]: presence=Color("#48d98b")
			if restricted: presence=SocialDesign.MUTED
			var display_name := ("★ " if bool(contact["favorite"]) else "")+str(contact["name"])
			var unread := pending
			var time_text := ""
			if not history.is_empty():
				time_text=PrivateThread.time_of(history[0].get("minute"))
			var card: Button
			if ui.faceit_workspace:
				card=SocialDesign.contact_card(ui,card_parent,avatar,display_name,preview,status_text,presence,int(contact["elo"]),unread,time_text)
				var caption:=card.find_child("SocialPreview",true,false) as Label
				if is_instance_valid(caption):
					caption.set_meta("previous",preview)
					var draft:=str(ui.social_drafts.get(id,"")).strip_edges()
					if not draft.is_empty() and not restricted:
						caption.text="Черновик: "+draft
						caption.add_theme_color_override("font_color",SocialDesign.ORANGE)
			else:
				if unread>0: display_name += "  (%d)"%unread
				if not time_text.is_empty(): display_name += "  ·  "+time_text
				card=LinkVisuals.contact_card(card_parent,avatar,display_name,preview,"%d Elo · %s"%[int(contact["elo"]),status_text],presence,false)
			card.name=("FaceitContact_%s" if ui.faceit_workspace else "LinkContact_%s")%str(contact["id"])
			card.set_meta("contact_index",index)
			var contact_nickname:=card.find_child("ContactNickname",true,false) as Label
			if contact_nickname!=null:
				ClubBadge.attach_current(ui,contact_nickname,str(contact["id"]),false,ClubBadge.INLINE_SIZE,club_context)
			card.tooltip_text=text
			card.pressed.connect(func():
				list.select(index)
				_link_highlight_contacts(list)
				list.item_selected.emit(index))
		list.set_item_tooltip(index, text)
		list.set_item_custom_fg_color(index,Color("#e8eaf4") if not ui.faceit_workspace else presence_color(str(contact["status"])))
		if str(contact["id"]) == ui.social_contact_id:
			list.select(index)
	if list.get_selected_items().is_empty():
		ui.social_show_inquiry = false
		ui.social_contact_id = ""
	results.text = "%d / %d · %s" % [list.item_count,contacts.size(),ui._t("CONTACTS")] if list.item_count > 0 else ui._t("No matching friends.")
	_link_highlight_contacts(list)
	if card_scroll!=null: card_scroll.set_deferred("scroll_vertical",saved_scroll)

static func _link_highlight_contacts(list: ItemList) -> void:
	var cards := list.get_parent().find_child("LinkContactCards",true,false) as VBoxContainer
	var faceit := false
	if cards==null:
		cards=list.get_parent().find_child("FaceitContactCards",true,false) as VBoxContainer
		faceit=true
	if cards==null: return
	var selected := list.get_selected_items()
	for card in cards.get_children():
		if card is Button:
			var active := int(card.get_meta("contact_index",-1)) in selected
			if faceit: SocialDesign.contact_style(card,active)
			else: LinkVisuals.contact_style(card,active)

# Merely browsing contacts must not open (and later mark as read) the
# first thread. Cards below use the same filtered list as explicit clicks.
static func _dialogue_start(ui, panel: Control, contacts: Array) -> void:
	var workspace:=ui.page_container.find_child("SocialWorkspace" if ui.social_tab=="FRIENDS" else "SocialMessagesWorkspace",true,false) as Control
	if not is_instance_valid(workspace): return
	var list:=workspace.find_child("SocialContactList",true,false) as ItemList
	if not is_instance_valid(list): return
	var wrapper:=ScrollContainer.new()
	wrapper.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	wrapper.size_flags_vertical=Control.SIZE_EXPAND_FILL
	wrapper.custom_minimum_size.y=190
	panel.add_child(wrapper)
	var body:=LinkDesk.v(wrapper,12)
	body.name="SocialInboxOverview"
	LinkDesk.line(body,"ЛИЧНАЯ ПЕРЕПИСКА  /  FACEIT",15,SocialDesign.ORANGE)
	var title:="Выбери собеседника" if list.item_count>0 else "Нет подходящих контактов"
	body.add_child(SocialDesign.caption(ui,title,28,SocialDesign.INK,true))
	var hint:=SocialDesign.caption(ui,"Открой диалог, чтобы прочитать сообщения или позвать игрока в пати." if list.item_count>0 else "Измени условия поиска или найди игрока в рейтинге.",16,SocialDesign.MUTED)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(hint)
	var current: Dictionary={}
	for row in contacts: current[str(row.id)]=row
	for index in mini(list.item_count,5):
		var id:=str(list.get_item_metadata(index))
		var contact: Dictionary=current.get(id,{})
		if contact.is_empty(): continue
		var item:=SocialDesign.surface(body,Color("#232323"),SocialDesign.EDGE,16,11)
		var bar:=LinkDesk.h(item,12)
		bar.add_child(LinkVisuals.avatar(Art.account_avatar(ui.career,id),46))
		var namebar:=LinkDesk.v(bar,2)
		LinkDesk.line(namebar,str(contact.name),18,SocialDesign.INK)
		var state:=Rules.social(ui.career)
		var restricted: bool=Rules._blocked(state,id) or id in state.get("muted",[])
		var status: String=str(contact.status)
		LinkDesk.line(namebar,"Переписка приостановлена" if restricted else presence_text(ui,id,status),14,SocialDesign.MUTED if restricted else presence_color(status))
		var unread:=0 if restricted else Dialogue.unread(state,id)
		if unread>0: LinkDesk.line(bar,"Новых: %d"%unread,15,SocialDesign.ORANGE,false)
		var open:=PrivateThread.action(bar,"Открыть",false,false,"MESSAGES")
		open.name="OpenThread"+str(index)
		open.pressed.connect(func():
			if not is_instance_valid(list) or index>=list.item_count or str(list.get_item_metadata(index))!=id: return
			list.select(index)
			list.item_selected.emit(index))
	if list.item_count==0:
		var find: Button=ui._button("Найти игроков",Callable(ui,"_show_page").bind("LADDER"),true)
		SocialDesign.action(find,true,"LFG")
		find.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		body.add_child(find)

static func _social_detail(ui, panel: Control, s: Dictionary, contacts: Array) -> void:
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	var id: String = ui.social_contact_id
	var contact: Dictionary = {}
	for row in contacts:
		if row["id"] == id:
			contact = row
			break
	if contact.is_empty():
		_dialogue_start(ui,panel,contacts)
		return
	var p := World.profile(ui.career, id)
	if p.is_empty():
		return
	var busy: bool=ui.match_busy or ui.activity_busy or ui.planner_running or ui.room_open or ui.dm_waiting or ui.role_selecting
	var account:=Accounts.active_id(ui.career)
	var status:=str(contact["status"])
	var restricted: bool=id in s["muted"] or id in s["blocked"] or Rules.is_blocked(ui.career,id)
	var current_teammate:=World.current_team_friend_ids(ui.career,"you").has(id)
	var bond:=Dialogue.bond(s,id)
	var wide: bool=ui.page_scroll.size.x>=1450.0
	var columns:=LinkDesk.h(panel,12)
	columns.name="FaceitThreadWorkspace"
	columns.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var chat:=LinkDesk.v(columns,10)
	chat.name="FaceitConversation"
	var header:=LinkDesk.h(chat,12)
	var status_tint:=SocialDesign.MUTED if restricted else presence_color(status)
	header.add_child(LinkVisuals.avatar(Art.account_avatar(ui.career,id),58,status_tint))
	var identity:=LinkDesk.v(header,2)
	var namebar:=LinkDesk.h(identity,10)
	var nick: Button=ui._nickname_button(id,str(p["name"]),24,WHITE,true)
	nick.clip_text=true
	nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	nick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	nick.alignment=HORIZONTAL_ALIGNMENT_LEFT
	nick.tooltip_text=str(p["name"])
	namebar.add_child(nick)
	var presence_bar:=LinkDesk.h(identity,10)
	SocialDesign.rank_line(ui,presence_bar,int(p["elo"]),26.0)
	var public_status:=("Без звука" if id in s["muted"] else "Заблокирован") if restricted else presence_text(ui,id,status)
	var presence_label:=LinkDesk.line(presence_bar,public_status,15,status_tint)
	presence_label.name="SocialPresence"
	presence_label.mouse_filter=Control.MOUSE_FILTER_PASS
	presence_label.tooltip_text=public_status
	var profile_action: Button=ui._button("Профиль FACEIT",Callable(ui,"_open_profile").bind(id,"FACEIT"),false)
	SocialDesign.action(profile_action,false,"LINK_PROFILE")
	profile_action.name="SocialOpenNativeProfile"
	profile_action.disabled=busy
	header.add_child(profile_action)
	var more:=MenuButton.new()
	more.text=ui._t("MORE")
	SocialDesign.action(more)
	more.disabled=busy
	header.add_child(more)
	var menu:=more.get_popup()
	if Rules.is_friend(ui.career,id):
		menu.add_item(ui._t("UNPIN FRIEND" if bool(bond["favorite"]) else "PIN FRIEND"),0)
	menu.add_item(ui._t("UNMUTE" if id in s["muted"] else "MUTE"),1)
	if Accounts.encountered(ui.career,id): menu.add_item(ui._t("ACCOUNT INVESTIGATION"),2)
	if Rules.is_friend(ui.career,id) and not current_teammate:
		menu.add_separator()
		menu.add_item(ui._t("UNFRIEND"),3)
	menu.id_pressed.connect(_social_menu_action.bind(ui,panel,s,contacts,id,str(p["name"])))
	var side_scroll:=ScrollContainer.new()
	side_scroll.name="SocialDetailScroll"
	side_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	if wide:
		columns.add_child(side_scroll)
		side_scroll.custom_minimum_size.x=293
		side_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		side_scroll.size_flags_stretch_ratio=0.36
	else:
		var toggle:=PrivateThread.action(header,"Детали",false)
		toggle.name="SocialDetailsToggle"
		toggle.toggle_mode=true
		side_scroll.visible=false
		side_scroll.custom_minimum_size.y=175
		chat.add_child(side_scroll)
		toggle.toggled.connect(func(open: bool): side_scroll.visible=open)
	var details:=SocialDesign.surface(side_scroll,Color("#202021"),SocialDesign.EDGE,12,12)
	details.add_theme_constant_override("separation",10)
	var label:=LinkDesk.line(details,"ОБ ИГРОКЕ",14,SocialDesign.ORANGE)
	label.add_theme_font_override("font",LinkSections.heading_font())
	var about:=SocialDesign.flow(details)
	LinkSections.chip(about,ui._t(Rules.professional_label(ui.career,id)),Color("#c9c6c2"))
	var links=load("res://scripts/link_faceit_connections.gd")
	if links.person_fields_visible(ui.career,p) and not restricted:
		AgeUI.chip(about,p,int(ui.career.get("day",1)),ui.ui_language,Color("#ffb37b"))
		if Accounts.owner_id(id)==id and status!="RETIRED":
			var person:=Accounts.owner(ui.career,id)
			var day:=int(ui.career.get("day",1))
			var category:=Activity.display_category(person)
			LinkDesk.line(details,"%s  ·  Сегодня %d  ·  За неделю %d"%[ui._t(category),Activity.count(person,day),Activity.week_count(person,day)],14,SocialDesign.MUTED)
	var actions:=LinkDesk.v(details,7)
	var joined: bool=ui.party_ids.has(id)
	var invite: Button=ui._button("Убрать из пати" if joined else "Пригласить в пати",Callable(ui,"_toggle_party").bind(not joined,id),not joined)
	SocialDesign.action(invite,not joined,"INVITES")
	invite.name="SocialPartyAction"
	var reason:=Rules.party_invite_reason(ui.career,id)
	invite.disabled=busy or (not joined and (restricted or ui.party_ids.size()>=World.PARTY_LIMIT or not reason.is_empty()))
	var invite_reason: String=ui._t("Finish the current activity first.") if busy else ui._t("PARTY FULL") if not joined and ui.party_ids.size()>=World.PARTY_LIMIT else ui._t("PLAYER UNAVAILABLE") if restricted or (not reason.is_empty() and status not in ["ONLINE","QUEUED FOR FACEIT","PARTY"]) else ui._t(reason)
	RuntimeUI.set_button_hint(invite,invite_reason)
	actions.add_child(invite)
	if not joined and invite.disabled and not invite_reason.is_empty():
		var note:=SocialDesign.caption(ui,invite_reason,13,SocialDesign.MUTED)
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		actions.add_child(note)
	var join_party: Button=ui._button("Найти пати игрока",Callable(ui,"_open_npc_parties").bind(id),false)
	SocialDesign.action(join_party,false,"GROUPS")
	join_party.name="AskJoinNpcParty"
	join_party.disabled=busy or restricted or not ui.party_ids.is_empty() or status not in ["ONLINE","QUEUED FOR FACEIT"]
	RuntimeUI.set_button_hint(join_party,ui._t("Finish the current activity first.") if busy else ui._t("LEAVE YOUR PARTY FIRST") if not ui.party_ids.is_empty() else ui._t("PLAYER UNAVAILABLE"))
	actions.add_child(join_party)
	if not restricted:
		_faceit_request_button(ui,actions,s,p)
	var last:=PrivateThread.Moments.shared(s,id) if not restricted else {}
	var discuss: Button
	if not last.is_empty(): discuss=_recent_together(ui,details,last)
	LinkSections.divider(details)
	var relation:=LinkDesk.v(details,7)
	LinkDesk.line(relation,"ОТНОШЕНИЯ",14,SocialDesign.ORANGE)
	LinkDesk.line(relation,ui._t(Dialogue.relationship(s,id))+"  ·  "+ui._t(Dialogue.style(id)),15,SocialDesign.INK)
	for entry in [["TRUST","trust",Color("#63d6a1")],["CHEMISTRY","chemistry",Color("#83b9ff")],["TENSION","tension",Color("#ee8b7b")]]:
		SocialDesign.relation_meter(ui,relation,ui._t(entry[0]),int(bond[entry[1]]),entry[2])
	var initiative:=Rules.Reciprocity.summary(s,id,int(ui.career["day"]))
	if int(initiative["outgoing"])+int(initiative["played"])+int(initiative["incoming"])>0:
		var reciprocity:=LinkDesk.line(relation,"Пати за 30 дней: ты %d · друг %d"%[initiative["outgoing"],initiative["incoming"]],14,MUTED)
		reciprocity.name="PartyReciprocity"
		reciprocity.mouse_filter=Control.MOUSE_FILTER_PASS
		reciprocity.tooltip_text="Дни с принятыми твоими приглашениями: %d\nДни, когда играли в пати: %d\nДни с встречными приглашениями: %d"%[initiative["outgoing"],initiative["played"],initiative["incoming"]]
	var active:=func() -> bool:
		return is_instance_valid(ui) and ui.active_page=="SOCIAL" and ui.faceit_workspace and ui.social_tab in ["FRIENDS","MESSAGES"] and ui.social_contact_id==id and Accounts.active_id(ui.career)==account and is_same(s,Rules.social(ui.career))
	var on_read:=func(serials: Array) -> Dictionary:
		if not active.call(): return {}
		if Rules._blocked(s,id) or id in s.get("muted",[]): return {}
		var changed:=Dialogue.mark_visible(s,id,serials,Dialogue.minute(ui.career),ui.career)
		if changed:
			var workspace=ui.page_container.find_child("SocialMessagesWorkspace" if ui.social_tab=="MESSAGES" else "SocialWorkspace",true,false)
			if is_instance_valid(workspace):
				var list:=workspace.find_child("SocialContactList",true,false) as ItemList
				var results:=workspace.find_child("SocialContactResults",true,false) as Label
				if list!=null and results!=null: _fill_contacts(ui,list,results,contacts)
			var nav:=ui.fixed_page_bar.find_child("SocialTabMESSAGES",true,false) as Button
			var total:=Dialogue.total_unread(s)
			if nav!=null: nav.text="Диалоги"+(" (%d)"%total if total>0 else "")
		return {"changed":changed,"confirmed":PrivateThread.Reads.confirmed(Dialogue.thread_messages(s,id),serials,"serial",func(row): return Dialogue.owner_read(s,id,row))}
	var link_sender_uid:=LinkSender.active_uid(ui.career)
	var link_peer_uid: String=links.faceit_profile_uid(p)
	var extra:=func(column: Control,row: Dictionary):
		var reply: Variant=row.get("reply")
		if row.get("source")=="DIRECT" and reply is Dictionary and reply.get("link_shared",false)==true and links.faceit_shared_message_open(ui.career,p,row):
			var shortcut: Button=ui._button("Открыть профиль LINK",LinkRequest.open_shared.bind(ui,id,link_peer_uid,link_sender_uid),false)
			shortcut.name="SocialSharedLinkProfile"
			SocialDesign.action(shortcut,false,"LINK_PROFILE")
			column.add_child(shortcut)
	var transcript:=SocialDesign.surface(chat,Color("#141415"),Color("#313131"),13,10)
	(transcript.get_parent() as PanelContainer).size_flags_vertical=Control.SIZE_EXPAND_FILL
	PrivateThread.history(ui,transcript,s,id,false,Art.account_avatar(ui.career,id),"faceit-social-dm:"+account+":"+id,on_read,extra)
	var eligible: bool=not busy and Rules.can_message(ui.career,id)
	var guard:=func() -> bool:
		return active.call() and not ui.match_busy and not ui.activity_busy and not ui.planner_running and not ui.room_open and not ui.dm_waiting and not ui.role_selecting
	var edited:=func(value: String):
		if value.is_empty(): ui.social_drafts.erase(id)
		else: ui.social_drafts[id]=value
		var card:=ui.page_container.find_child("FaceitContact_"+id,true,false) as Button
		if is_instance_valid(card):
			var preview:=card.find_child("SocialPreview",true,false) as Label
			if is_instance_valid(preview):
				preview.text=str(preview.get_meta("previous","")) if value.strip_edges().is_empty() else "Черновик: "+value.strip_edges()
				preview.add_theme_color_override("font_color",SocialDesign.MUTED if value.strip_edges().is_empty() else SocialDesign.ORANGE)
	var commit:=func(input: LineEdit):
		if not Rules.can_message(ui.career,id): return
		# Capture the account and selected conversation before dispatch.
		input.editable=false
		_submit_message.call_deferred(ui,id,input,account,s)
	var open_topics:=func(input: LineEdit):
		if not Rules.can_message(ui.career,id): return
		var current: Dictionary=World.profile(ui.career,id)
		if current.is_empty(): return
		var shown:=Rules.public_presence(ui.career,id,Rules.presence(ui.career,id,ui.party_ids))
		var options:=Dialogue.suggestions(ui.career,s,id,shown,0.0,ui.ui_language)
		load("res://scripts/social_dialogue_menu.gd").open(ui,id,input,current,presence_text(ui,id,shown),ui._t(Dialogue.relationship(s,id)),int(bond["trust"]),options)
	var allow_party: bool=not invite.disabled and not joined and ui.npc_party_host.is_empty()
	var composer:=PrivateThread.compose(ui,chat,s,id,false,status,str(ui.social_drafts.get(id,"")),eligible,guard,edited,commit,open_topics,allow_party)
	composer.set_meta("link_peer_uid",link_peer_uid)
	composer.set_meta("link_sender_uid",link_sender_uid)
	if is_instance_valid(discuss):
		discuss.disabled=not eligible
		discuss.pressed.connect(func():
			if not guard.call() or not Rules.can_message(ui.career,id): return
			if PrivateThread.Moments.shared(s,id)!=last: return
			PrivateThread.draft(composer,PrivateThread.Moments.review_prompt(last)))
	if not restricted: PrivateThread.highlights(ui,details,chat,s,id,false)
	if ui.social_show_inquiry and Accounts.encountered(ui.career,id):
		account_inquiry(ui,panel,id,true)
	RuntimeUI.stabilize_layout(panel)

static func _recent_together(ui, parent: Control, game: Dictionary) -> Button:
	LinkSections.divider(parent)
	LinkDesk.line(parent,"ПОСЛЕДНЯЯ ИГРА ВМЕСТЕ",14,SocialDesign.ORANGE)
	var card:=PanelContainer.new()
	card.name="SocialLatestSharedMap"
	card.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	card.custom_minimum_size.y=95
	parent.add_child(card)
	if str(game.map).to_upper() in Art.MAP_PHOTOS:
		var image:=TextureRect.new()
		image.texture=Art.map_art(str(game.map))
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.mouse_filter=Control.MOUSE_FILTER_IGNORE
		card.add_child(image)
	var overlay:=SocialDesign.surface(card,Color("#101013c4"),Color("#544640"),13,11)
	var heading:=LinkDesk.h(overlay,5)
	var arena:=LinkDesk.line(heading,str(game.map),21,WHITE)
	arena.tooltip_text=str(game.map)
	arena.mouse_filter=Control.MOUSE_FILTER_PASS
	var discuss:=PrivateThread.action(heading,"Обсудить",false,false,"MESSAGES")
	discuss.name="PrivateDiscussMap"
	discuss.custom_minimum_size.y=30
	discuss.add_theme_font_size_override("font_size",14)
	discuss.tooltip_text="Вставить в черновик вопрос о последней совместной игре."
	var score:=str(game.score)
	if game.won is bool: score+=("   Победа" if game.won else "   Поражение")
	var footer:=LinkDesk.h(overlay,8)
	LinkDesk.line(footer,score,17,SocialDesign.ONLINE if game.won==true else WHITE)
	if game.has("day") and int(game.day)<=int(ui.career.get("day",1)):
		LinkDesk.line(footer,"День %d"%int(game.day),14,SocialDesign.INK,false)
	return discuss

static func _faceit_request_button(ui, actions: Control, s: Dictionary, p: Dictionary) -> void:
	var link_action:=LinkRequest.new()
	link_action.name="SocialOpenLinkProfile"
	link_action.configure(ui,p,false,s)
	SocialDesign.action(link_action,false,"LINK_PROFILE")
	link_action.add_theme_stylebox_override("normal",SocialDesign.skin(Color("#292335"),Color("#68528d"),10,5))
	link_action.add_theme_color_override("font_color",Color("#d9c7ff"))
	actions.add_child(link_action)

static func _submit_message(ui,id: String,input: LineEdit, account: String, state: Dictionary) -> void:
	if not is_instance_valid(ui) or not is_instance_valid(input) or not input.is_visible_in_tree() or input.is_queued_for_deletion(): return
	if ui.active_page!="SOCIAL" or not ui.faceit_workspace or ui.social_tab not in ["MESSAGES","FRIENDS"] or ui.social_contact_id!=id or Accounts.active_id(ui.career)!=account or not is_same(state,Rules.social(ui.career)): return
	if ui.match_busy or ui.activity_busy or ui.planner_running or ui.room_open or ui.dm_waiting or ui.role_selecting or not Rules.can_message(ui.career,id): return
	var value:=input.text.strip_edges()
	if not value.is_empty() and LinkRequest.can_submit(ui,id,input,value): ui._send_social_message(id,value)
	if is_instance_valid(input) and input.is_visible_in_tree(): input.editable=true

static func _social_menu_action(action: int, ui, panel: Control, s: Dictionary, contacts: Array, id: String, nickname: String) -> void:
	if not is_instance_valid(ui) or not is_instance_valid(panel):
		return
	if ui.match_busy or ui.activity_busy:
		return
	if action == 0:
		ui._favorite_friend(id)
	elif action == 1:
		ui._set_npc_restriction(id,"muted",not (id in s["muted"]))
	elif action == 2:
		if Accounts.encountered(ui.career,id):
			ui.social_show_inquiry = not ui.social_show_inquiry
			# Do not destroy/rebuild the emitting popup during its own signal.
			Callable(_social_detail).call_deferred(ui,panel,s,contacts)
	elif action == 3:
		var confirm := ConfirmationDialog.new()
		confirm.title = ui._t("UNFRIEND")
		confirm.dialog_text = ui._t("Remove this friend?") + " " + nickname
		panel.add_child(confirm)
		confirm.confirmed.connect(Callable(ui,"_set_friend").bind(id,false))
		confirm.canceled.connect(confirm.queue_free)
		confirm.popup_centered()


static func _open_request_count(state: Dictionary) -> int:
	var total := 0
	for request in state["friend_requests"].values():
		total += int(request.get("status","") in ["PENDING","INCOMING"])
	return total

# FACEIT requests: compact inbox, pending actions first, chronological archive.
# Only presentation changes here; Rules owns request lifetime and eligibility.
static func _request_surface(parent: Control, fill: Color, edge: Color, padding: int, accent: Color = Color.TRANSPARENT) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin := StyleBoxFlat.new()
	skin.bg_color=fill
	skin.border_color=edge if accent==Color.TRANSPARENT else accent
	skin.set_border_width_all(1)
	if accent!=Color.TRANSPARENT: skin.border_width_left=3
	skin.set_corner_radius_all(4)
	skin.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",5)
	panel.add_child(stack)
	return stack

static func _request_metric(ui, parent: Control, caption: String, value: String, tint: Color) -> Label:
	var tile := _request_surface(parent,Color("#212121"),Color("#343434"),10)
	var panel := tile.get_parent() as PanelContainer
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x=125
	tile.add_child(ui._label(caption,12,MUTED,true))
	var count: Label=ui._label(value,24,tint,true)
	tile.add_child(count)
	return count

static func _request_status_caption(ui, entry: Dictionary, direction: String) -> String:
	var ru: bool=ui.ui_language=="ru"
	var status := str(entry.get("status",""))
	match status:
		"INCOMING": return "Требует ответа" if ru else "Needs your response"
		"PENDING": return "Ожидает ответа" if ru else "Awaiting response"
		"ACCEPTED": return "Принята" if ru else "Accepted"
		"DECLINED": return "Отклонена" if ru else "Declined"
		"EXPIRED":
			if direction=="OUT" and not entry.has("read_minute"): return "Истекла · без ответа" if ru else "Expired · no response"
			return "Истекла" if ru else "Expired"
		"CANCELLED": return "Отменена" if ru else "Cancelled"
		"FRIENDSHIP ENDED": return "Дружба завершена" if ru else "Friendship ended"
	return ui._t(status)

static func _request_row(ui, parent: Control, entry: Dictionary, p: Dictionary, direction: String, day: int, live: Variant) -> Dictionary:
	var id := str(entry["id"])
	var ru: bool=ui.ui_language=="ru"
	var status := str(entry.get("status",""))
	var active := status in ["PENDING","INCOMING"]
	var orange := Color("#ff780d")
	var tint := orange if active else (Color("#74d89c") if status=="ACCEPTED" else (Color("#ef9292") if status=="DECLINED" else MUTED))
	var card := _request_surface(parent,Color("#22201e") if active else Color("#1c1c1c"),Color("#333333"),9,orange if active else Color.TRANSPARENT)
	card.name="Request_"+id
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",16)
	flow.add_theme_constant_override("v_separation",6)
	card.add_child(flow)
	var identity := VBoxContainer.new()
	identity.custom_minimum_size.x=205
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation",2)
	flow.add_child(identity)
	var profile: Button=ui._profile_button(id,str(p["name"]),44,205,"",true)
	profile.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	profile.add_theme_color_override("font_color",WHITE)
	profile.add_theme_color_override("font_hover_color",orange)
	profile.add_theme_font_size_override("font_size",16)
	identity.add_child(profile)
	var presence := Rules.presence(ui.career,id,ui.party_ids,live)
	var public_status := Rules.public_presence(ui.career,id,presence)
	var presence_label: Label=ui._label("● "+presence_text(ui,id,presence),12,presence_color(public_status),false)
	presence_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	presence_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	presence_label.tooltip_text=presence_text(ui,id,presence)
	identity.add_child(presence_label)
	var rating := HBoxContainer.new()
	rating.custom_minimum_size.x=112
	rating.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	rating.add_theme_constant_override("separation",6)
	flow.add_child(rating)
	var elo := int(p["elo"])
	rating.add_child(Portal.LevelBadge.make(elo,ru,34.0))
	var score := VBoxContainer.new()
	score.add_theme_constant_override("separation",1)
	rating.add_child(score)
	score.add_child(ui._label("ELO",10,MUTED,true))
	score.add_child(ui._label(str(elo),18,WHITE,true))
	var result := VBoxContainer.new()
	result.custom_minimum_size.x=168
	result.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	result.add_theme_constant_override("separation",3)
	flow.add_child(result)
	result.add_child(ui._label("СТАТУС" if ru else "STATUS",10,MUTED,true))
	var label: Label=ui._label(_request_status_caption(ui,entry,direction),13,tint,true)
	label.name="RequestStatus_"+id
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	result.add_child(label)
	if status=="PENDING" and not entry.has("read_minute"):
		result.add_child(ui._label("Не прочитано" if ru else "Unread",11,MUTED,false))
	var dates := VBoxContainer.new()
	dates.custom_minimum_size.x=172
	dates.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	dates.add_theme_constant_override("separation",2)
	flow.add_child(dates)
	var sent := int(entry.get("sent",day))
	dates.add_child(ui._label(("День %d · %d дн. назад" if ru else "Day %d · %d days ago")%[sent,maxi(0,day-sent)],12,WHITE,false))
	if not active and entry.has("resolved"):
		dates.add_child(ui._label(("Завершено: день %d" if ru else "Resolved: day %d")%int(entry["resolved"]),11,MUTED,false))
	elif active and entry.has("expires"):
		dates.add_child(ui._label(("Срок до дня %d" if ru else "Expires day %d")%int(entry["expires"]),11,MUTED,false))
	if active:
		# Preserve the existing guarded callbacks, restrictions and busy states.
		friendship_controls(ui,card,id)
		return {"panel":card.get_parent(),"flow":flow,"status":label,"dates":dates}
	return {}

static func _social_requests(ui,state: Dictionary,direction: String, parent: Control = null) -> void:
	if parent==null: parent=ui.page_container
	var ru: bool=ui.ui_language=="ru"
	var incoming := direction=="IN"
	var requests := VBoxContainer.new()
	requests.name="SocialIncomingRequests" if incoming else "SocialOutgoingRequests"
	requests.add_theme_constant_override("separation",9)
	parent.add_child(requests)
	var orange := Color("#ff780d")
	var rows := Rules.request_rows(state,direction)
	var pending: Array=[]
	var archive: Array=[]
	for entry in rows:
		if entry.get("status","") in ["PENDING","INCOMING"]: pending.append(entry)
		else: archive.append(entry)
	var header := _request_surface(requests,Color("#201d1b"),Color("#3d3027"),12,orange)
	header.add_child(ui._label(("Входящие запросы" if incoming else "Исходящие запросы") if ru else ("Incoming requests" if incoming else "Outgoing requests"),25,WHITE,true))
	var intro: Label=ui._label(("Управляй заявками в друзья и просматривай историю." if incoming else "Следи за отправленными заявками и ответами игроков.") if ru else ("Manage friend requests and review your history." if incoming else "Track sent requests and player responses."),13,MUTED,false)
	intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	header.add_child(intro)
	var metrics := HFlowContainer.new()
	metrics.add_theme_constant_override("h_separation",8)
	metrics.add_theme_constant_override("v_separation",6)
	requests.add_child(metrics)
	var pending_count:=_request_metric(ui,metrics,"ОЖИДАЮТ" if ru else "PENDING",str(pending.size()) if incoming else "%d / 20"%pending.size(),orange)
	var archive_count:=_request_metric(ui,metrics,"ИСТОРИЯ" if ru else "HISTORY",str(archive.size()),WHITE)
	if not incoming:
		_request_metric(ui,metrics,"СЕГОДНЯ" if ru else "SENT TODAY","%d / 5"%int(state["request_count"]),WHITE)
		var limits: Label=ui._label("Срок действия исходящей заявки: 14 игровых дней" if ru else "Outgoing requests expire after 14 in-game days",12,MUTED,false)
		limits.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		requests.add_child(limits)
	var day := int(ui.career["day"])
	var live := Rules.live_owners(ui.career)
	var active_list := VBoxContainer.new()
	active_list.add_theme_constant_override("separation",5)
	requests.add_child(active_list)
	var active_title: Label=ui._label(("АКТИВНЫЕ ЗАЯВКИ · %d" if ru else "ACTIVE REQUESTS · %d")%pending.size(),15,orange,true)
	active_list.add_child(active_title)
	var cards: Dictionary={}
	for entry in pending:
		var p := World.profile(ui.career,str(entry["id"]))
		if p.is_empty(): continue
		cards[str(entry["id"])]=_request_row(ui,active_list,entry,p,direction,day,live)
	if cards.is_empty():
		var empty := _request_surface(active_list,Color("#1b1b1b"),Color("#333333"),12)
		empty.add_child(ui._label("Нет заявок, требующих ответа." if ru else "No requests awaiting a response.",13,MUTED,false))
	var history := VBoxContainer.new()
	history.add_theme_constant_override("separation",5)
	requests.add_child(history)
	var history_title: Label=ui._label(("ИСТОРИЯ ЗАЯВОК · %d" if ru else "REQUEST HISTORY · %d")%archive.size(),15,WHITE,true)
	history.add_child(history_title)
	var archived: Dictionary={}
	for entry in archive:
		var p := World.profile(ui.career,str(entry["id"]))
		if p.is_empty(): continue
		_request_row(ui,history,entry,p,direction,day,live)
		archived[str(entry["id"])]=true
	var placeholder: Control
	if archived.is_empty():
		var empty := _request_surface(history,Color("#1b1b1b"),Color("#333333"),12)
		empty.add_child(ui._label("Завершённых заявок пока нет." if ru else "No completed requests yet.",13,MUTED,false))
		placeholder=empty.get_parent() as Control
	if incoming:
		var statuses: Dictionary={}
		for entry in rows: statuses[entry["id"]]=entry.get("status","")
		requests.set_meta("incoming_view",{
			"day":day,"slot":Accounts.active_id(ui.career),"statuses":statuses,"cards":cards,"archived":archived,
			"active":active_list,"history":history,"placeholder":placeholder,"pending_count":pending_count,
			"archive_count":archive_count,"active_title":active_title,"history_title":history_title})

# Declining doesn't change the friend roster. Keep the existing profile, presence
# and Elo controls and move this one row in the same order as Rules.request_rows.
# If another request also changed, let the normal page render reconcile it.
static func refresh_declined_request(ui,id: String) -> bool:
	if ui.active_page!="SOCIAL" or not ui.faceit_workspace or ui.social_tab!="INCOMING": return false
	if ui.faceit_login_required or not Accounts.signed_in(ui.career): return false
	if not is_instance_valid(ui.page_container) or not is_instance_valid(ui.fixed_page_bar): return false
	var requests:=ui.page_container.get_node_or_null("SocialIncomingRequests") as VBoxContainer
	var tab:=ui.fixed_page_bar.get_node_or_null("SocialTabs/SocialTabINCOMING") as Button
	var notice:=ui.page_container.find_child("SocialActionNotice",true,false) as Label
	if requests==null or tab==null or notice==null: return false
	var view: Dictionary=requests.get_meta("incoming_view",{})
	if view.get("slot")!=Accounts.active_id(ui.career) or view.get("day")!=ui.career.get("day"): return false
	var statuses: Dictionary=view["statuses"]
	var cards: Dictionary=view["cards"]
	var archived: Dictionary=view["archived"]
	if statuses.get(id)!="INCOMING" or not cards.has(id): return false
	var rows:=Rules.request_rows(ui.career["faceit_social"],"IN")
	if rows.size()!=statuses.size(): return false
	var pending:=0
	var position:=1 # History heading occupies the first row.
	var target: Dictionary={}
	for row in rows:
		var key:=str(row["id"])
		if key==id:
			if row.get("status")!="DECLINED" or not row.has("resolved"): return false
			target=row
		elif row.get("status","")!=statuses.get(key): return false
		elif row.get("status","") in ["INCOMING","PENDING"]: pending+=1
		elif target.is_empty() and archived.has(key): position+=1
	if target.is_empty(): return false
	var item: Dictionary=cards[id]
	var panel: Control=item["panel"]
	if not is_instance_valid(panel) or panel.is_queued_for_deletion(): return false
	var ru: bool=ui.ui_language=="ru"
	var history: VBoxContainer=view["history"]
	var card:=_request_surface(history,Color("#1c1c1c"),Color("#333333"),9)
	card.name="Request_"+id
	history.move_child(card.get_parent(),position)
	item["flow"].reparent(card,false)
	var status: Label=item["status"]
	status.text=_request_status_caption(ui,target,"IN")
	status.add_theme_color_override("font_color",Color("#ef9292"))
	var dates: VBoxContainer=item["dates"]
	if dates.get_child_count()>1: dates.get_child(1).queue_free()
	dates.add_child(ui._label(("Завершено: день %d" if ru else "Resolved: day %d")%int(target["resolved"]),11,MUTED,false))
	panel.hide()
	panel.queue_free()
	cards.erase(id)
	archived[id]=true
	statuses[id]="DECLINED"
	if is_instance_valid(view["placeholder"]):
		view["placeholder"].queue_free()
		view["placeholder"]=null
	if cards.is_empty():
		var empty:=_request_surface(view["active"],Color("#1b1b1b"),Color("#333333"),12)
		empty.add_child(ui._label("Нет заявок, требующих ответа." if ru else "No requests awaiting a response.",13,MUTED,false))
	var done:=rows.size()-pending
	view["pending_count"].text=str(pending)
	view["archive_count"].text=str(done)
	view["active_title"].text=("АКТИВНЫЕ ЗАЯВКИ · %d" if ru else "ACTIVE REQUESTS · %d")%pending
	view["history_title"].text=("ИСТОРИЯ ЗАЯВОК · %d" if ru else "REQUEST HISTORY · %d")%done
	tab.text=ui._t("Входящие"+(" (%d)"%pending if pending>0 else ""))
	tab.tooltip_text=tab.text
	notice.text=ui._t(ui.social_notice)
	notice.visible=true
	ConnectionPalette.faceit_controls(card.get_parent())
	return true

static func _social_invites(ui, state: Dictionary, parent: Control = null) -> void:
	if parent==null: parent=ui.page_container
	if state["invites"].is_empty() and not state["duel_offers"].is_empty(): ui.set_meta("SocialOffer",1)
	var views := RuntimeUI.workspace_tabs(ui,parent,"SocialOffer",["Пати (%d)"%state["invites"].size(),"1×1 (%d)"%state["duel_offers"].size()] if ui.ui_language=="ru" else ["Party (%d)"%state["invites"].size(),"1v1 (%d)"%state["duel_offers"].size()])
	var inbox: VBoxContainer = ui._card(views[0], "ВХОДЯЩИЕ ПРИГЛАШЕНИЯ В ПАТИ", "%d ОЖИДАЮТ ОТВЕТА" % state["invites"].size(), 0)
	inbox.name = "SocialInvites"
	if state["invites"].is_empty():
		inbox.add_child(ui._label("Пока нет приглашений. Друзья могут сами позвать тебя в игру." if ui.ui_language=="ru" else "No invitations. Friends can invite you to play.", 12, MUTED, false))
	for id in state["invites"]:
		var p := World.profile(ui.career, str(id))
		if p.is_empty():
			continue
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 8)
		inbox.add_child(row)
		var name_label: Button = ui._nickname_button(str(id),ui._t("%s · expires day %d") % [p["name"], int(state["invite_expiry"].get(id, 0))],13,WHITE)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		if state["opponent_party_offers"].has(id):
			row.add_child(ui._label("Соперник оценил твою игру" if ui.ui_language=="ru" else "Impressed opponent",11,GREEN,true))
		elif state.get("reciprocal_offers",{}).has(id):
			var initiative: Label = ui._label("Сам зовёт в пати" if ui.ui_language=="ru" else "Invited you to play",11,GREEN,true)
			initiative.name = "ReciprocalInvite_"+str(id)
			initiative.tooltip_text = "Помнит ваши совместные игры и приглашения." if ui.ui_language=="ru" else "Remembers your previous games and invitations."
			row.add_child(initiative)
		elif state["requeue_offers"].has(id):
			row.add_child(ui._label("ХОЧЕТ СЫГРАТЬ СНОВА",11,GREEN,true))
		var accept: Button = ui._button("ПРИНЯТЬ", Callable(ui, "_respond_invite").bind(str(id), true), true)
		var status := Rules.presence(ui.career,str(id),ui.party_ids)
		row.add_child(ui._label(presence_text(ui,str(id),status),12,presence_color(status),true))
		var reason := Rules.party_accept_reason(ui.career,str(id))
		accept.disabled = ui.match_busy or ui.activity_busy or (ui.party_ids.size() >= World.PARTY_LIMIT and not ui.party_ids.has(id)) or not reason.is_empty()
		accept.tooltip_text = ui._t(reason) if not reason.is_empty() else accept.text
		row.add_child(accept)
		if not reason.is_empty():
			row.add_child(ui._label(ui._t(reason),11,MUTED,false))
		var decline: Button = ui._button("ОТКЛОНИТЬ", Callable(ui, "_respond_invite").bind(str(id), false), false)
		decline.disabled = ui.match_busy or ui.activity_busy
		row.add_child(decline)

	if state["duel_offers"].is_empty():
		var empty: VBoxContainer=ui._card(views[1],"ВЫЗОВЫ НА 1×1" if ui.ui_language=="ru" else "1V1 CHALLENGES","",0)
		empty.add_child(ui._label("Нет активных вызовов" if ui.ui_language=="ru" else "No active challenges",13,MUTED,false))
	else:
		duel_challenges(ui,views[1],{},"DuelOfferAccept_")

static func _social_filters(ui, state: Dictionary, parent: Control = null) -> void:
	if parent==null: parent=ui.page_container
	var restrictions: VBoxContainer = ui._card(parent, "ФИЛЬТРЫ ОБЩЕНИЯ", "", 0)
	restrictions.name = "SocialFilters"
	if state["muted"].is_empty() and state["blocked"].is_empty():
		restrictions.add_child(ui._label("Нет игроков в списке ограничений.", 13, MUTED, false))
	for kind in ["muted", "blocked"]:
		for id in state[kind]:
			var p := World.profile(ui.career, str(id))
			if p.is_empty():
				continue
			var button: Button = ui._button("%s · %s" % [p["name"], "СНЯТЬ МУТ" if kind == "muted" else "РАЗБЛОКИРОВАТЬ"], Callable(ui, "_set_npc_restriction").bind(str(id), kind, false), false)
			button.disabled = ui.match_busy or ui.activity_busy
			restrictions.add_child(button)


static func _life_profile(ui, parent: Control, p: Dictionary) -> void:
	var life: Dictionary = p.get("career_life", {})
	if life.is_empty():
		return
	var day := int(ui.career["day"])
	var development := Attributes.ensure(p)
	var years := Attributes.age_on_day(development,int(p.get("retired_day",day)))
	var club := str(life["club"])
	var mix_id := str(life["mix"])
	var world: Dictionary = ui.career.get("living_world", {})
	var mix: Dictionary = world.get("mixes", {}).get(mix_id, {})
	var current := club if not club.is_empty() else str(mix.get("name", "FREE AGENT"))
	var card: VBoxContainer = ui._card(parent, "КАРЬЕРА ИГРОКА", "ПОСТОЯННЫЙ ID / НЕЗАВИСИМАЯ КАРЬЕРА", 0)
	card.add_child(ui._label(ui._t("%d years  ·  %s  ·  Form %.1f / 100  ·  Peak Elo %d") % [years, current, float(Form.ensure(p)["form"]), int(life["peak_elo"])], 13, WHITE, true))
	card.add_child(ui._label(ui._t("Training days %d  ·  Pro maps %d  ·  Pro wins %d") % [int(life["training"]), int(life["pro_maps"]), int(life["pro_wins"])], 13, MUTED, false))
	pro_game_panel(ui,card,development)
	if int(life["pro_maps"]) > 0:
		card.add_child(ui._label(ui._t("Professional rating %.2f") % (float(life["pro_rating_sum"]) / float(life["pro_maps"])), 13, MUTED, false))
	if not life["offer"].is_empty():
		card.add_child(ui._label(ui._t("Contract offer: %s") % life["offer"]["club"], 13, GREEN, true))
	var ru: bool = ui.ui_language=="ru"
	if not p.has("retired_day"):
		var focus := Activity.training_focus(p,day)
		var focus_text: String = (["Низкая","Обычная","Высокая"] if ru else ["Low","Normal","High"])[focus+1]
		var prospect := Attributes.prospect_kind(p)
		if not prospect.is_empty():
			ui._add_prospect_badge(card,prospect)
			match Attributes.prospect_phase(p,day):
				"SETBACK": focus_text = "Кризис мотивации" if ru else "Career slump"
				"FOCUSED": focus_text = "Серьёзно тренируется" if ru else "Highly focused"
		card.add_child(ui._label(("Текущая мотивация: " if ru else "Current training focus: ")+str(focus_text),13,MUTED,false))
	var contacts: Array = life.get("social_bonds",{}).keys()
	for id in life.get("relations",{}):
		if not contacts.has(id): contacts.append(id)
	var rows: Array = []
	for id in contacts:
		var other := World.profile(ui.career,str(id))
		if other.is_empty(): continue
		var bond := NPCRelationships.bond(p,other)
		var rank := 300 if bond["status"]=="FRIEND" else (200 if bond["status"]=="FORMER" else 0)
		if rank==0 and int(bond["games"])==0 and int(bond["tension"])<20: continue
		rows.append({"id":str(id),"name":str(other["name"]),"bond":bond,"rank":rank+int(bond["trust"])})
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return int(a["rank"])>int(b["rank"]) if a["rank"]!=b["rank"] else str(a["id"])<str(b["id"]))
	if not rows.is_empty():
		card.add_child(ui._label("ДРУЗЬЯ И ЗНАКОМЫЕ" if ru else "FRIENDS AND CONTACTS",15,WHITE,true))
	for entry in rows:
		var bond: Dictionary=entry["bond"]
		var row := VBoxContainer.new()
		card.add_child(row)
		var state := str(bond["status"])
		var status := ("Друг" if ru else "Friend") if state=="FRIEND" else (("Бывший друг" if ru else "Former friend") if state=="FORMER" else ("Знакомый" if ru else "Contact"))
		if state=="FRIEND" and int(bond["trust"])>=80: status="Близкий друг" if ru else "Close friend"
		var link: Button=ui._button(str(entry["name"])+" · "+ui._t(status),Callable(ui,"_open_profile").bind(str(entry["id"]),"CAREER"),false)
		link.name="NPCBond_"+str(entry["id"])
		link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(link)
		row.add_child(ui._label(("Доверие %d/100 · Напряжение %d/100 · Карт в пати %d" if ru else "Trust %d/100 · Tension %d/100 · Party maps %d")%[int(bond["trust"]),int(bond["tension"]),int(bond["games"])],12,MUTED,false))
	for event in life["events"].slice(0, 5):
		card.add_child(ui._label(ui._t("DAY %d  ·  %s") % [int(event["day"]), RuntimeUI.event_text(str(event["text"]),ui.ui_language)], 12, MUTED, false))

# Public, account-scoped connection directory. Never resolve a hidden account
# into its owner identity, or turn pending invitations into friendships.
static func _profile_friend_ids(ui,id: String) -> Array:
	var team_ids: Array=World.team_friend_ids(ui.career,id)
	var raw: Array=Rules.social(ui.career)["friends"].duplicate() if id=="you" else World.public_npc_friends(ui.career,id)
	for member in team_ids:
		if not raw.has(member): raw.append(member)
	var unique := {}
	for member in raw:
		var key := str(member)
		if key.is_empty() or key==id: continue
		if id=="you" and not Rules.is_friend(ui.career,key) and not team_ids.has(key): continue
		if key=="you" and Rules.is_blocked(ui.career,id): continue
		if key=="you" and not Rules.is_friend(ui.career,id) and not team_ids.has("you"): continue
		unique[key]=true
	if id!="you" and (Rules.is_friend(ui.career,id) or team_ids.has("you")): unique["you"]=true
	return unique.keys()

static func _connection_loc(_ui,ru: String,_en: String) -> String:
	return ru

static func _connection_style(ui,bg: Color,edge: Color,radius: int=8,pad: int=8) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color=ConnectionPalette.faceit_surface(bg) if ui.faceit_workspace else bg
	skin.border_color=ConnectionPalette.faceit_surface(edge) if ui.faceit_workspace else edge
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(radius)
	skin.set_content_margin_all(pad)
	return skin

static func _connection_chip(ui,parent: Control,caption: String,tint: Color,tooltip: String = "") -> void:
	var chip := PanelContainer.new()
	chip.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	chip.tooltip_text=tooltip
	chip.add_theme_stylebox_override("panel",_connection_style(ui,tint.darkened(0.82),tint.darkened(0.42),6,4))
	var label: Label=ui._label(caption,10,tint,true)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	chip.add_child(label)
	parent.add_child(chip)

static func _connection_button(ui,b: Button,tint: Color,active: bool=false) -> void:
	b.add_theme_stylebox_override("normal",_connection_style(ui,Color("#233448").lerp(tint,0.12) if active else Color("#162331"),tint if active else Color("#304252"),7,7))
	b.add_theme_stylebox_override("hover",_connection_style(ui,Color("#263747"),tint,7,7))
	b.add_theme_stylebox_override("pressed",_connection_style(ui,Color("#29414d"),tint,7,7))
	b.add_theme_stylebox_override("hover_pressed",_connection_style(ui,Color("#29414d"),tint,7,7))
	var focus := _connection_style(ui,Color.TRANSPARENT,tint,7,0)
	focus.draw_center=false
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_color_override("font_color",WHITE)
	b.add_theme_color_override("font_hover_color",WHITE)
	b.add_theme_color_override("font_pressed_color",WHITE)
	b.custom_minimum_size.y=34
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND

static func _connection_snapshot(ui,id: String,kind: String) -> Dictionary:
	var edges: Dictionary=Rules.Followers.graph(ui.career).get(Rules.Followers.key(ui.career,id),{}) if kind=="FOLLOWERS" else {}
	var ids: Array=edges.keys() if kind=="FOLLOWERS" else _profile_friend_ids(ui,id)
	var visible: Array=[]
	var hidden:=0
	var seen: Dictionary={}
	var my_friends: Dictionary={}
	var own_social: Dictionary=Rules.social(ui.career) if Accounts.signed_in(ui.career) else {}
	var team_ids: Array=World.current_team_friend_ids(ui.career,id)
	var current_user_team_ids: Array=[]
	var former_user_team_ids: Array=[]
	if Accounts.signed_in(ui.career):
		current_user_team_ids=World.current_team_friend_ids(ui.career,"you")
		var saved_team_ids: Variant=own_social.get("team_friends",[])
		if saved_team_ids is Array:
			for saved_team_id in saved_team_ids:
				var former_id := str(saved_team_id)
				if not former_id.is_empty() and not current_user_team_ids.has(former_id) and not Rules.is_blocked(ui.career,former_id):
					former_user_team_ids.append(former_id)
		for friend in own_social["friends"]:
			if not Rules.is_blocked(ui.career,str(friend)): my_friends[str(friend)]=true
		for friend in World.team_friend_ids(ui.career,"you"):
			if not Rules.is_blocked(ui.career,str(friend)): my_friends[str(friend)]=true
	for raw in ids:
		var account := str(raw)
		var target := account
		if account.begins_with("you:"):
			if account!=Rules.Followers.key(ui.career,"you") or not Accounts.signed_in(ui.career):
				hidden+=1
				continue
			target="you"
		elif account=="you" and not Accounts.signed_in(ui.career):
			hidden+=1
			continue
		if seen.has(target): continue
		var p := World.profile(ui.career,target)
		if p.is_empty():
			hidden+=1
			continue
		seen[target]=true
		var entry: Dictionary={"id":target,"name":str(p.get("name","—")),"elo":int(p.get("elo",0)),"since":int(edges.get(raw,0)),"role":str(p.get("preferred_role","")),"known":my_friends.has(target),"teammate":team_ids.has(target),"former_teammate":former_user_team_ids.has(target),"following":Accounts.signed_in(ui.career) and Rules.Followers.follows(ui.career,Rules.Followers.key(ui.career,target),Rules.Followers.key(ui.career,"you"))}
		if Accounts.signed_in(ui.career) and my_friends.has(target):
			var friendship := Dialogue.friendship(ui.career,own_social,target)
			entry["friend_level"] = int(friendship.get("level",1))
			entry["friend_days"] = int(friendship.get("days",0))
			entry["friend_matches"] = int(friendship.get("matches",0))
			entry["friend_trust"] = int(Dialogue.bond(own_social,target).get("trust",40))
		visible.append(entry)
	visible.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if kind=="FOLLOWERS" and int(a["since"])!=int(b["since"]): return int(a["since"])>int(b["since"])
		return str(a["name"]).nocasecmp_to(str(b["name"]))<0 if str(a["name"]).nocasecmp_to(str(b["name"]))!=0 else str(a["id"])<str(b["id"]))
	return {"rows":visible,"hidden":hidden,"total":ids.size()}

static func _connection_row(ui,parent: Control,entry: Dictionary,kind: String,close: Callable,tint: Color) -> void:
	var id := str(entry["id"])
	var panel := PanelContainer.new()
	var skin := _connection_style(ui,Color("#152331"),Color("#293d4d"),8,8)
	skin.border_width_left=3
	var status := Rules.public_presence(ui.career,id,Rules.presence(ui.career,id,ui.party_ids)) if id!="you" else ""
	skin.border_color=presence_color(status).darkened(0.35) if not status.is_empty() else (ConnectionPalette.FACEIT_LINE if ui.faceit_workspace else Color("#344b5a"))
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",10)
	panel.add_child(line)
	line.add_child(Art.view(Art.account_avatar(ui.career,id),Vector2(48,48)))
	var info := VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",2)
	line.add_child(info)
	var name_line := HBoxContainer.new()
	name_line.add_theme_constant_override("separation",6)
	info.add_child(name_line)
	var name_label: Label=ui._label("",17,WHITE,true)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	name_label.text=str(entry["name"])
	name_label.tooltip_text=name_label.text
	name_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	name_line.add_child(name_label)
	if bool(entry.get("teammate",false)):
		var team_hint := "Текущий профессиональный состав · автоматически добавлен в друзья FACEIT" if ui.ui_language=="ru" else "Current professional roster · automatic FACEIT friend"
		if bool(entry.get("known",false)):
			team_hint += (" · доверие %d/100" if ui.ui_language=="ru" else " · trust %d/100") % int(entry.get("friend_trust",40))
		_connection_chip(ui,name_line,"СОСТАВ · ДРУГ" if ui.ui_language=="ru" else "TEAM · FRIEND",Color("#83d5b5"),team_hint)
	elif bool(entry.get("former_teammate",false)):
		var former_hint := ("Раньше были в одном профессиональном составе; дружба сохранилась после трансфера · доверие %d/100" if ui.ui_language=="ru" else "Former professional teammates; friendship survived the transfer · trust %d/100") % int(entry.get("friend_trust",40))
		_connection_chip(ui,name_line,"БЫВШИЙ СОСТАВ" if ui.ui_language=="ru" else "FORMER TEAM",Color("#d6b27b"),former_hint)
	elif bool(entry.get("known",false)):
		var friend_hint := ("Уже в твоём списке друзей · доверие %d/100" if ui.ui_language=="ru" else "Already in your FACEIT friends list · trust %d/100") % int(entry.get("friend_trust",40))
		_connection_chip(ui,name_line,"ДРУГ" if ui.ui_language=="ru" else "FRIEND",Color("#83d5b5"),friend_hint)
	elif bool(entry.get("following",false)):
		_connection_chip(ui,name_line,"ПОДПИСКА" if ui.ui_language=="ru" else "FOLLOWING",tint)
	var sub := ("Твой аккаунт" if ui.ui_language=="ru" else "Your account") if id=="you" else presence_text(ui,id,status)
	var state_label: Label=ui._label(("●  " if not status.is_empty() else "")+sub,12,presence_color(status) if not status.is_empty() else MUTED,false)
	state_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	state_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(state_label)
	var details := PackedStringArray()
	var role := str(entry.get("role",""))
	if not role.is_empty(): details.append(ui._t(role))
	if bool(entry.get("known",false)):
		var level_names := ["","Друг","Приятель","Близкий друг","Давний друг"] if ui.ui_language=="ru" else ["","Friend","Established friend","Close friend","Longtime friend"]
		var friend_level := clampi(int(entry.get("friend_level",1)),1,4)
		var friend_detail := "%s · %d дн. · %d матчей" % [level_names[friend_level],int(entry.get("friend_days",0)),int(entry.get("friend_matches",0))] if ui.ui_language=="ru" else "%s · %d days · %d matches" % [level_names[friend_level],int(entry.get("friend_days",0)),int(entry.get("friend_matches",0))]
		details.append(friend_detail)
	if kind=="FOLLOWERS" and int(entry["since"])>0:
		details.append(("С " if ui.ui_language=="ru" else "Since ")+BanCalendar.date_text(int(entry["since"])))
	if not details.is_empty():
		var detail: Label=ui._label(" · ".join(details),11,MUTED,false)
		detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_child(detail)
	var score := VBoxContainer.new()
	score.add_theme_constant_override("separation",1)
	score.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	line.add_child(score)
	var elo_label: Label=ui._label(str(entry["elo"]) if int(entry["elo"])>0 else "—",17,tint,true)
	elo_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	score.add_child(elo_label)
	var level: Label=ui._label("ELO · "+Rules.label(int(entry["elo"])) if int(entry["elo"])>0 else "ELO",11,MUTED,false)
	level.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	score.add_child(level)
	var open: Button=ui._button("Профиль ›" if ui.ui_language=="ru" else "Profile ›",func():
		if ui.match_busy or ui.activity_busy or ui.planner_running or ui.dm_waiting or ui.room_open or ui.role_selecting: return
		if World.profile(ui.career,id).is_empty(): return
		close.call()
		ui.set_meta("ProfileATTRIBUTESView",0)
		ui.set_meta("ProfileFACEITView",0)
		ui._open_profile(id),false)
	_connection_button(ui,open,tint)
	open.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	line.add_child(open)

static func _connection_render(ui,body: VBoxContainer,scroll: ScrollContainer,entries: Array,query: String,page: int,count: Label,previous: Button,next: Button,kind: String,close: Callable,tint: Color,sort_mode: int=0,known_only: bool=false) -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var matches: Array=[]
	var needle := query.strip_edges().to_lower()
	for entry in entries:
		if known_only and not bool(entry.get("known",false)): continue
		if needle.is_empty() or str(entry["name"]).to_lower().contains(needle): matches.append(entry)
	if sort_mode==1:
		matches.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			if int(a["elo"])!=int(b["elo"]): return int(a["elo"])>int(b["elo"])
			return str(a["id"])<str(b["id"]))
	elif sort_mode==2:
		matches.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			var order := str(a["name"]).nocasecmp_to(str(b["name"]))
			return order<0 if order!=0 else str(a["id"])<str(b["id"]))
	var pages := maxi(1,ceili(float(matches.size())/12.0))
	var current := clampi(page,0,pages-1)
	body.set_meta("connection_page",current)
	previous.disabled=current==0
	next.disabled=current>=pages-1
	previous.visible=pages>1
	next.visible=pages>1
	count.text="%d–%d из %d"%[current*12+1,mini(matches.size(),(current+1)*12),matches.size()] if not matches.is_empty() else "0 / 0"
	scroll.scroll_vertical=0
	if matches.is_empty():
		var empty := PanelContainer.new()
		empty.add_theme_stylebox_override("panel",_connection_style(ui,Color("#142330"),Color("#2b3c4b"),9,18))
		body.add_child(empty)
		var msg: Label=ui._label("Никого не найдено" if not needle.is_empty() else ("Пока нет доступных подписчиков" if kind=="FOLLOWERS" else "Пока нет доступных друзей"),15,MUTED,true)
		msg.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		empty.add_child(msg)
		return
	for entry in matches.slice(current*12,(current+1)*12):
		_connection_row(ui,body,entry,kind,close,tint)

static func _open_connections(ui,id: String,kind: String) -> void:
	if is_instance_valid(ui.get_node_or_null("ProfileConnections")): return
	var owner := World.profile(ui.career,id)
	if owner.is_empty(): return
	var snapshots := {"FOLLOWERS":_connection_snapshot(ui,id,"FOLLOWERS"),"FRIENDS":_connection_snapshot(ui,id,"FRIENDS")}
	var state := {"kind":kind}
	var tint := ConnectionPalette.FACEIT_ORANGE if ui.faceit_workspace else Color("#78c9c4")
	var window := Window.new()
	window.name="ProfileConnections"
	window.title="Социальные связи"
	window.transient=true
	window.exclusive=true
	window.visible=false
	ui.add_child(window)
	var close := func():
		window.hide()
		window.queue_free()
	window.close_requested.connect(close)
	window.window_input.connect(func(event: InputEvent):
		if event.is_action_pressed("ui_cancel"): close.call())
	var surface := PanelContainer.new()
	surface.add_theme_stylebox_override("panel",_connection_style(ui,Color("#0c1722"),Color("#355064"),10,16))
	window.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation",10)
	surface.add_child(outer)
	var header := PanelContainer.new()
	var header_skin := _connection_style(ui,Color("#182b3b"),tint.darkened(0.45),9,12)
	header_skin.border_width_left=3
	header.add_theme_stylebox_override("panel",header_skin)
	outer.add_child(header)
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation",12)
	header.add_child(hero)
	hero.add_child(Art.view(Art.account_avatar(ui.career,id),Vector2(58,58)))
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hero.add_child(heading)
	heading.add_child(ui._label("СОЦИАЛЬНЫЕ СВЯЗИ"+"  ·  FACEIT",12,tint,true))
	var owner_label: Label=ui._label("",21,WHITE,true)
	owner_label.text=str(owner.get("name","—"))
	owner_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.add_child(owner_label)
	var total: Label=ui._label("",29,tint,true)
	hero.add_child(total)
	var switch_row := HBoxContainer.new()
	switch_row.add_theme_constant_override("separation",6)
	outer.add_child(switch_row)
	var tabs: Dictionary={}
	for tab in ["FOLLOWERS","FRIENDS"]:
		var tab_title := "Подписчики" if tab=="FOLLOWERS" else "Друзья"
		var tab_button := Button.new()
		tab_button.name="ConnectionsTab_"+tab
		tab_button.text="%s  ·  %d"%[tab_title,int(snapshots[tab]["total"])]
		tab_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tab_button.custom_minimum_size.y=38
		tabs[tab]=tab_button
		switch_row.add_child(tab_button)
	var filters := HFlowContainer.new()
	filters.add_theme_constant_override("h_separation",6)
	outer.add_child(filters)
	var search := LineEdit.new()
	search.name="ConnectionSearch"
	search.placeholder_text="Поиск по никнейму…"
	search.clear_button_enabled=true
	search.custom_minimum_size.y=38
	search.add_theme_stylebox_override("normal",_connection_style(ui,Color("#142432"),Color("#365061"),7,9))
	search.add_theme_stylebox_override("focus",_connection_style(ui,Color("#182c3b"),tint,7,9))
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.custom_minimum_size.x=150
	filters.add_child(search)
	var sorting := OptionButton.new()
	sorting.name="ConnectionSort"
	sorting.add_item("По умолчанию",0)
	sorting.add_item("По ELO",1)
	sorting.add_item("По имени",2)
	sorting.custom_minimum_size=Vector2(130,38)
	sorting.add_theme_stylebox_override("normal",_connection_style(ui,Color("#142432"),Color("#365061"),7,8))
	filters.add_child(sorting)
	var known := CheckButton.new()
	known.name="ConnectionKnownOnly"
	known.text="Мои друзья"
	known.visible=Accounts.signed_in(ui.career) and id!="you"
	filters.add_child(known)
	var note: Label=ui._label("",12,MUTED,false)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	outer.add_child(note)
	var scroll := ScrollContainer.new()
	scroll.name="ConnectionListScroll"
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var body := VBoxContainer.new()
	body.name="ConnectionRows"
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",5)
	scroll.add_child(body)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation",6)
	outer.add_child(footer)
	var count: Label=ui._label("",12,MUTED,true)
	count.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	footer.add_child(count)
	var previous := Button.new()
	previous.text="‹"
	_connection_button(ui,previous,tint)
	footer.add_child(previous)
	var next := Button.new()
	next.text="›"
	_connection_button(ui,next,tint)
	footer.add_child(next)
	var done: Button=ui._button("Закрыть",close,false)
	_connection_button(ui,done,tint)
	footer.add_child(done)
	var render := func(page: int):
		var current_kind := str(state["kind"])
		var snapshot: Dictionary=snapshots[current_kind]
		total.text=str(snapshot["total"])
		note.visible=int(snapshot["hidden"])>0
		note.text="%d аккаунтов недоступны для просмотра."%int(snapshot["hidden"])
		for tab in tabs: _connection_button(ui,tabs[tab],tint,tab==current_kind)
		_connection_render(ui,body,scroll,snapshot["rows"],search.text,page,count,previous,next,current_kind,close,tint,sorting.get_selected_id(),known.button_pressed)
	for tab in tabs:
		tabs[tab].pressed.connect(func():
			state["kind"]=tab
			render.call(0))
	search.text_changed.connect(func(_value: String): render.call(0))
	sorting.item_selected.connect(func(_index: int): render.call(0))
	known.toggled.connect(func(_pressed: bool): render.call(0))
	previous.pressed.connect(func(): render.call(int(body.get_meta("connection_page",0))-1))
	next.pressed.connect(func(): render.call(int(body.get_meta("connection_page",0))+1))
	render.call(0)
	var viewport: Vector2=ui.get_viewport_rect().size
	window.popup_centered(Vector2i(mini(710,int(viewport.x*0.94)),mini(720,int(viewport.y*0.91))))

static func profile(ui) -> void:
	# The old career-person dossier is no longer a navigable screen.
	if not ui.faceit_workspace:
		ui._open_profile(ui.profile_id)
		return
	var id: String = ui.profile_id
	var p := World.profile(ui.career, id)
	if p.is_empty():
		ProfileLayout.tab_bar(ui)
		ui.page_container.add_child(ui._label("Игрок не найден.",16,RED,true))
		return
	# Resolve account ownership once for this synchronous render, after any
	# legacy account repair. Nothing here is shared with a later click or tick;
	# the LINK button still validates again when the player actually clicks it.
	Accounts.state(ui.career)
	var row_context := ClubBadge.ui_context(ui.career)
	var verification: Dictionary = row_context["verification"]
	# A private FACEIT account must not act as a shortcut to the person dossier.
	var alias_account := bool(p.get("is_alias",false)) or id.begins_with("npc_alt_")
	var person_visible: bool=id=="you" or (not alias_account and (not ui.faceit_workspace or LinkSections.faceit_connection(ui.career,p,verification)))
	if alias_account and not ui.faceit_workspace:
		# Even an old general-profile route cannot turn an alias into a person.
		ui.faceit_workspace=true
	if not person_visible and str(ui.profile_tab) not in ["FACEIT","SOCIAL"]:
		ui.profile_tab="FACEIT"
		ui.set_meta("ProfileFACEITView",0)
	# Old history and legacy callers can still carry retired universal tabs.
	if str(ui.profile_tab) not in ["FACEIT","SOCIAL","MODES","CAREER","CHEMISTRY"]:
		ui.profile_tab="FACEIT"
		ui.set_meta("ProfileFACEITView",0)
	# Normalize old persisted/caller-selected social routes before drawing any tabs.
	if ui.faceit_workspace and str(ui.profile_tab)=="SOCIAL":
		ui.profile_tab="FACEIT"
		ui.set_meta("ProfileFACEITView",3 if ui.room_open else (5 if id!="you" else 4))
	# The dedicated chemistry page has its own identity and data header.
	# Avoid duplicate social controls and keep the compact layout at 720p.
	if ui.profile_tab=="CHEMISTRY":
		ProfileLayout.tab_bar(ui,verification)
		ui.top_title.text = ProfileLayout.localized_text(ui,"PLAYER PROFILE","ПРОФИЛЬ ИГРОКА") + " · " + str(p["name"])
		ChemistryUI.build(ui,ui.page_container,p)
		return
	var recent := World.stats(p)
	# Reuse this render's account views, not a persistent/cross-career cache.
	var show_compare: bool = ui.faceit_workspace and str(ui.profile_tab)=="FACEIT" and not p.has("retired_day")
	var page_ladder: Array = World.account_ladder(ui.career) if show_compare else []
	var rank := World.account_rank_in(page_ladder,id,int(p["elo"])) if show_compare else World.account_rank(ui.career,id)
	# One official archive selection per profile build. All overview and
	# history panels read the same snapshot, including an empty selection.
	var recorded_maps: Array=[] if ui.faceit_workspace else ProfileLayout.official_maps(ui,p)
	var development := Attributes.ensure(p)
	var unified_faceit: bool = ui.faceit_workspace and str(ui.profile_tab)=="FACEIT"
	var compact_history: bool = id!="you" and not bool(p.get("is_alias",false)) and (ui.profile_tab=="CAREER" or (p.has("retired_day") and ui.profile_tab!="SOCIAL" and not unified_faceit))
	if ui.faceit_workspace:
		var club_tag := ProfileLayout.club_tag(ui.career,p)
		Portal.profile_banner(ui,p,rank,club_tag,ProfileLayout.club_name(club_tag) if not club_tag.is_empty() else "",verification)

	else:
		if Accounts.signed_in(ui.career):
			var controls: Container = HBoxContainer.new() if ui.page_scroll.size.x>=820.0 else HFlowContainer.new()
			controls.add_theme_constant_override("separation",8)
			ui.page_container.add_child(controls)
			if id == "you":
				var avatar_button: Button = ui._button("СМЕНИТЬ АВАТАР",Callable(ui,"_set_faceit_tab").bind("AVATARS"),false)
				avatar_button.disabled = ui.match_busy or ui.activity_busy or ui.room_open
				RuntimeUI.fit_flow_button(avatar_button)
				controls.add_child(avatar_button)
			else:
				friendship_controls(ui,controls,id)
				if controls is HBoxContainer:
					for child in controls.get_children():
						if child is Label: child.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var medical := Injuries.describe(p,int(ui.career.get("day",1)),ui.ui_language=="ru")
	if person_visible and not medical.is_empty():
		var injury_label: Label = ui._label(medical,14,RED,true)
		injury_label.name = "ProfileInjuryStatus"
		injury_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ui.page_container.add_child(injury_label)
	var compact_row := HFlowContainer.new()
	compact_row.name = "ChronicleSocialHeader" if compact_history else "ProfileSocialHeader"
	compact_row.add_theme_constant_override("h_separation",8)
	compact_row.add_theme_constant_override("v_separation",4)
	var social_slot := ui.page_container.find_child("ProfileHudSocialSlot",true,false) as Control if ui.faceit_workspace else null
	if social_slot!=null: social_slot.add_child(compact_row)
	else: ui.page_container.add_child(compact_row)
	var social_header: Control = compact_row
	if id!="you":
		var status := Rules.public_presence(ui.career,id,Rules.presence(ui.career,id,ui.party_ids))
		social_header.add_child(ui._label(presence_text(ui,id,status),13,presence_color(status),true))
		ProfileLiveMatch.add_button(ui,social_header,id)
		if Accounts.signed_in(ui.career):
			var message_button: Button = ui._button("НАПИСАТЬ",Callable(ui,"_open_social_contact").bind(id),true)
			message_button.name = "ProfileMessage"
			message_button.disabled = ui.match_busy or ui.activity_busy or not Rules.can_message(ui.career,id)
			social_header.add_child(message_button)
	var follower_id := Rules.Followers.key(ui.career,id)
	var follower_row: Control = social_header
	var follower_label: Button = ui._button("Подписчики · %d ›"%Rules.Followers.count(ui.career,follower_id),_open_connections.bind(ui,id,"FOLLOWERS"),false)
	follower_label.name = "ProfileFollowers"
	follower_row.add_child(follower_label)
	var friend_list: Button=ui._button("Друзья · %d ›"%_profile_friend_ids(ui,id).size(),_open_connections.bind(ui,id,"FRIENDS"),false)
	friend_list.name="ProfileFriends"
	follower_row.add_child(friend_list)
	if id!="you" and Accounts.signed_in(ui.career):
		var following := Rules.Followers.follows(ui.career,follower_id,Rules.Followers.key(ui.career,"you"))
		var follow: Button = ui._button("ОТПИСАТЬСЯ" if following else "ПОДПИСАТЬСЯ",Callable(ui,"_set_follow").bind(id,not following),not following)
		follow.name = "ProfileFollowButton"
		follow.disabled = ui.match_busy or ui.activity_busy
		follower_row.add_child(follow)
	ProfileLayout.tab_bar(ui,verification)
	var inventory_button: Button = ui._button("ИНВЕНТАРЬ" if ui.ui_language=="ru" else "INVENTORY",func(): SkinUI.open_profile(ui,p),false)
	inventory_button.name = "ProfileInventory"
	inventory_button.disabled = ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running
	follower_row.add_child(inventory_button)
	for control in social_header.get_children():
		control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if control is Button:
			control.custom_minimum_size.y = 30
			if control.name=="ProfileWatchLive":
				ProfileHUD.button(ui,control,true)
				ProfileLiveMatch.fit_caption(control)
			elif social_slot!=null: ProfileHUD.button(ui,control)
	ui.top_title.text = ProfileLayout.localized_text(ui,"PLAYER PROFILE","ПРОФИЛЬ ИГРОКА") + " · " + str(p["name"])
	if ui.profile_tab=="MODES":
		ModeStatsUI.build(ui,ui.page_container,p)
		return
	var profile_content: Control = ui.page_container
	var overview: Control=profile_content
	var about: Control=profile_content
	var analysis: Control=profile_content
	var extra: Control=profile_content
	var training: Control=profile_content
	var metrics: Control=profile_content
	var maps: Control=profile_content
	var relations: Control=null
	var training_index := -1
	if compact_history:
		if str(ui.profile_tab)=="CAREER":
			var career_columns:=HFlowContainer.new()
			career_columns.add_theme_constant_override("h_separation",10)
			career_columns.add_theme_constant_override("v_separation",8)
			ui.page_container.add_child(career_columns)
			var chronicle:=VBoxContainer.new()
			chronicle.custom_minimum_size.x=560
			chronicle.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			chronicle.size_flags_stretch_ratio=3.0
			career_columns.add_child(chronicle)
			var report:=ChronicleUI.build(ui,chronicle,p)
			var contract:=VBoxContainer.new()
			contract.custom_minimum_size.x=220
			contract.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			career_columns.add_child(contract)
			ProfileLayout.career(ui,contract,p)
			ChronicleUI.highlights(ui,contract,report)
		else: ChronicleUI.build(ui,ui.page_container,p)
		profile_content=ChronicleUI.details(ui,ui.page_container)
		# Keep details reachable on a short screen; the full content still unfolds below.
		if str(ui.profile_tab)=="CAREER":
			var toggle:=ui.page_container.find_child("ChronicleDetailsToggle",true,false) as Button
			var target:=ui.page_container.find_child("ProfileContractHud",true,false) as Control
			if toggle!=null and target!=null:
				var side: Node=target.get_parent().get_parent().get_parent()
				toggle.reparent(side,false)
				toggle.toggled.connect(func(open: bool):
					if open: ui.page_scroll.call_deferred("ensure_control_visible",profile_content))
		overview=profile_content
		about=profile_content
		analysis=profile_content
		extra=profile_content
		training=profile_content
	else:
		var captions: Array = ["Обзор","Информация","История и сравнение","Подробнее"] if ui.ui_language=="ru" else ["Overview","About","History & comparison","Details"]
		if not ui.faceit_workspace and str(ui.profile_tab) in ["ATTRIBUTES","FACEIT"]:
			captions[2]="ПРО-матчи" if ui.ui_language=="ru" else "Pro matches"
		if str(ui.profile_tab)=="SOCIAL":
			captions[2]="Связи и матчи" if ui.ui_language=="ru" else "Connections & matches"
			captions[3]="Аккаунт и жалобы" if ui.ui_language=="ru" else "Account & reports"
		elif unified_faceit:
			captions[2]="Матчи" if ui.ui_language=="ru" else "Matches"
			captions[3]="Аккаунт и жалобы" if ui.ui_language=="ru" else "Account & reports"
		if str(ui.profile_tab)=="ATTRIBUTES" and id=="you":
			captions.append("Тренировки" if ui.ui_language=="ru" else "Training")
		var metrics_index := -1
		var maps_index := -1
		# General character skills are a single subtab, separate from pro maps.
		if not ui.faceit_workspace and str(ui.profile_tab)=="ATTRIBUTES":
			metrics_index=captions.size()
			captions.append("Навыки" if ui.ui_language=="ru" else "Skills")
		# Map knowledge is private and is rendered only for the controlled player.
		if str(ui.profile_tab)=="ATTRIBUTES" and id=="you":
			maps_index=captions.size()
			captions.append("Карты" if ui.ui_language=="ru" else "Maps")
		var scout_index := -1
		if id!="you" and str(ui.profile_tab)=="FACEIT":
			scout_index = captions.size()
			captions.append("Навыки" if ui.ui_language=="ru" else "Skills")
		var relation_index := -1
		if unified_faceit:
			relation_index=captions.size()
			captions.append("Отношения" if ui.ui_language=="ru" else "Relationships")
		# Keep quick player development and recovery controls inside the active
		# FACEIT profile. The old ATTRIBUTES route is no longer a top-level profile.
		if unified_faceit and id=="you":
			training_index=captions.size()
			captions.append("Тренировки" if ui.ui_language=="ru" else "Training")
		var views := RuntimeUI.workspace_tabs(ui,profile_content,"Profile"+str(ui.profile_tab)+"View",captions)
		if relation_index>=0:
			relations=views[relation_index]
			relations.name="ProfileRelationships"
		if not ui.faceit_workspace: ProfileLayout.style_subtabs(views[0].get_parent() as TabContainer)
		if ui.faceit_workspace: ProfileHUD.tabs(ui,views[0].get_parent() as TabContainer)
		if scout_index>=0: _scouted_attributes(ui,views[scout_index],p,development,id,verification,person_visible)
		overview=views[0]
		about=views[1]
		about.name="ProfileAboutList"
		# The dedicated FACEIT match tab has its own responsive pager. Do not
		# constrain that pager inside a second 280px list.
		var no_pro_maps: bool=not ui.faceit_workspace and str(ui.profile_tab)=="ATTRIBUTES" and recorded_maps.is_empty()
		analysis=views[2] if unified_faceit or no_pro_maps else RuntimeUI.bounded_list(views[2],280,"ProfileAnalysisList")
		extra=RuntimeUI.bounded_list(views[3],280,"ProfileDetailList")
		if training_index>=0:
			training=RuntimeUI.bounded_list(views[training_index],320,"ProfileTrainingList")
		elif str(ui.profile_tab)=="ATTRIBUTES" and id=="you":
			training=RuntimeUI.bounded_list(views[4],280,"ProfileTrainingList")
		else:
			training=extra
		metrics=views[metrics_index] if metrics_index>=0 else overview
		maps=views[maps_index] if maps_index>=0 else extra
		if str(ui.profile_tab)=="SOCIAL" and ui.room_open:
			(views[0].get_parent() as TabContainer).current_tab=3
	# Flow layout responds to the actual page width (not the whole window).
	# Two columns on desktop, stacked when the sidebar or UI scaling leaves less space.
	var hud_overview: bool=ui.faceit_workspace and str(ui.profile_tab)=="FACEIT" and not compact_history
	if hud_overview:
		ProfileHUD.summary(ui,overview,recent)
		if id=="you" and p.get("history",[]).is_empty(): ProfileHUD.first_match(ui,overview,true)
	var columns := HFlowContainer.new()
	columns.name = "ProfileColumns"
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("h_separation",10)
	columns.add_theme_constant_override("v_separation",10)
	overview.add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 300
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.9
	columns.add_child(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 360
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.2
	if not compact_history and not ui.faceit_workspace and str(ui.profile_tab) in ["ATTRIBUTES","FACEIT","SOCIAL"]:
		(metrics if str(ui.profile_tab)!="SOCIAL" else analysis).add_child(right)
	else:
		columns.add_child(right)
	# A chart point, the five-match preview and the archive refer to the same
	# exact history index. Resolve each linked card and party once per render.
	var recorded_entries: Dictionary={}
	if hud_overview:
		var trend_chart:=ProfileHUD.performance(ui,left,p,recorded_entries)
		Portal._history_list(ui,right,p,true,trend_chart,recorded_entries)
		ProfileHUD.account_status(ui,right,p)
	elif ui.faceit_workspace:
		Portal.profile_metrics(ui,left,p,recent,rank)
	else:
		ProfileLayout.hero(ui,left,p,recent,development,rank,recorded_maps)
	if id=="you":
		var role_panel: VBoxContainer = ui._card(right if hud_overview else left,"ИГРОВАЯ РОЛЬ" if ui.ui_language=="ru" else "PLAYING ROLE","",0)
		var role_row := HBoxContainer.new()
		role_panel.add_child(role_row)
		var role_name: Label=ui._label(Roles.Choice.title(str(ui.career["preferred_role"]),ui.ui_language=="ru")+" · "+str(ui.career["preferred_role"]),16,WHITE,true)
		role_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		role_name.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		role_row.add_child(role_name)
		var role_change: Button = ui._button("Сменить роль" if ui.ui_language=="ru" else "Change role",Callable(ui,"_open_role_choice").bind(false),false)
		role_change.name = "CharacterChangeRole"
		role_change.disabled = ui.match_busy or ui.activity_busy or ui.planner_running
		role_change.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		role_change.clip_text=false
		role_change.custom_minimum_size.y=30
		role_row.add_child(role_change)
	if not ui.faceit_workspace and str(ui.profile_tab)=="CAREER":
		ProfileLayout.CharacterLinks.pro_card(ui,left,p,ProfileLayout.club_tag(ui.career,p),recorded_maps)
	# Above secondary reputation and activity panels; in FACEIT this is the
	# first card of the right column, so the existing match list stays intact.
	if person_visible:
		ProfileLayout.biography(ui,(right if ui.faceit_workspace else left) if compact_history else about,p)
		var respect := Respect.breakdown(ui.career,p,-1,true)
		var respect_card: VBoxContainer = ui._card(left if compact_history else about,"УВАЖЕНИЕ" if ui.ui_language=="ru" else "RESPECT","",0)
		respect_card.add_child(ui._label("%.0f / 100 · %s" % [float(respect["score"]),Respect.tier(float(respect["score"]),ui.ui_language)],19,WHITE,true))
		var respect_detail: Label = ui._label(("FACEIT %.0f · Проф. сцена %.0f · Трофеи %.0f · Награды %.0f" if ui.ui_language=="ru" else "FACEIT %.0f · Pro scene %.0f · Trophies %.0f · Awards %.0f") % [respect["faceit"],respect["professional"],respect["trophies"],respect["annual"]],12,MUTED,false)
		respect_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		respect_card.add_child(respect_detail)
		respect_card.add_child(ui._label(("Подписчики: +%.1f уважения" if ui.ui_language=="ru" else "Followers: +%.1f respect") % float(respect["followers"]),12,MUTED,false))
		respect_card.add_child(ui._label(("Скины: +%.1f уважения" if ui.ui_language=="ru" else "Skins: +%.1f respect") % float(respect.get("skins",0.0)),12,MUTED,false))
		if float(respect["legacy"])>0.0:
			respect_card.add_child(ui._label(("Наследие %.0f" if ui.ui_language=="ru" else "Legacy %.0f") % float(respect["legacy"]),13,WHITE,true))
	var followers: Dictionary = Rules.Followers.graph(ui.career).get(follower_id,{})
	if not followers.is_empty():
		var fan_card: VBoxContainer = ui._card(left if compact_history else about,"Последние подписчики" if ui.ui_language=="ru" else "Recent followers","",0)
		var fan_ids := followers.keys()
		fan_ids.sort_custom(func(a,b): return int(followers[a])>int(followers[b]))
		for raw in fan_ids.slice(0,8):
			var fan_id := str(raw)
			if fan_id.begins_with("you:"):
				# Only the active public account name may be shown here.
				if fan_id==Rules.Followers.key(ui.career,"you"):
					fan_card.add_child(ui._label(Accounts.nickname(ui.career),12,WHITE,false))
				continue
			var fan := World.profile(ui.career,fan_id)
			if not fan.is_empty():
				fan_card.add_child(ui._profile_button(fan_id,str(fan["name"]),24,120,"",true,row_context))
	if p.has("retired_day"):
		ProfileLayout.label(ui,left,"RETIRED",15,MUTED,true)
		var retirement_parent: Control=analysis if unified_faceit else right
		var retirement: VBoxContainer = ui._card(retirement_parent,"АРХИВ КАРЬЕРЫ","История завершивших карьеру игроков сохраняется.",0)
		if person_visible:
			retirement.add_child(ui._label("%s %d · %s %d" % [ui._t("RETIREMENT DAY"),int(p["retired_day"]),ui._t("AGE"),int(development["age"])],13,WHITE,true))
			retirement.add_child(ui._label("%s · %d ELO · %d %s" % [str(p.get("last_club","")),int(p["elo"]),int(p["matches"]),ui._t("MATCHES")],13,MUTED,false))
			var life: Dictionary = p.get("career_life", {})
			retirement.add_child(ui._label("%s: %d ELO · %s: %d" % [ui._t("PEAK ELO"),int(p.get("peak_elo",life.get("peak_elo",p["elo"]))),ui._t("OFFICIAL MAPS"),int(life.get("pro_maps",0))],13,WHITE,false))
		ProfileLayout.history(ui,retirement_parent,p,recorded_maps)
		# Retired players can still review authentic stored FACEIT scoreboards.
		if str(ui.profile_tab)=="FACEIT":
			_profile_matches(ui,retirement_parent,p,false,recorded_entries)
		if unified_faceit and relations!=null:
			_faceit_relationships(ui,relations,p,id,row_context)
			_faceit_account_reports(ui,extra,id)
		if not compact_history and person_visible:
			var honors: VBoxContainer = ui._card(extra if unified_faceit else profile_content,"НАГРАДЫ КАРЬЕРЫ","",0)
			AwardsUI.profile(ui,honors,id)
			FaceitSeasonUI.profile(ui,honors,id)
		return
	if id!="you" and person_visible:
		var person := Accounts.owner(ui.career,id)
		if not person.is_empty():
			var day := int(ui.career["day"])
			var activity_card: VBoxContainer = ui._card(left if compact_history else about,"АКТИВНОСТЬ FACEIT","",0)
			var group := Activity.display_category(person)
			activity_card.add_child(ui._label("%s · %s %d" % [ui._t(group),ui._t("TODAY"),Activity.count(person,day)],13,WHITE,true))
			activity_card.add_child(ui._label("%s %d" % [ui._t("THIS WEEK"),Activity.week_count(person,day)],12,MUTED,false))
			if Accounts.owner_id(id)==id:
				var today := Activity.day_type(person,day)
				if today!="NORMAL":
					activity_card.add_child(ui._label(ui._t(today),12,GREEN,true))
				var window := Activity.schedule(person,day)
				if group=="ATHLETE" and Accounts.owner_id(id)==id:
					activity_card.add_child(ui._label(ui._t(str(Activity.Athlete.config(person)["sport"]))+" · "+ui._t(Activity.Athlete.day_kind(person,day)),13,GREEN,true))
					for offset in range(7):
						var d := day+offset
						var w := Activity.schedule(person,d)
						var hours := "%02d:%02d–%02d:%02d"%[floori(float(w.x)/60.0),w.x%60,floori(float(w.y)/60.0),w.y%60] if w!=Vector2i.ZERO else "—"
						var line: Label = ui._label("%s %d · %s · %s"%[ui._t("DAY"),d,ui._t(Activity.Athlete.day_kind(person,d)),hours],12,MUTED,false)
						line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
						activity_card.add_child(line)
				else:
					activity_card.add_child(ui._label("%s %02d:%02d–%02d:%02d" % [ui._t("QUEUE WINDOW"),floori(float(window.x)/60.0),window.x%60,floori(float(window.y)/60.0),window.y%60],12,MUTED,false))
			var follow: Button = ui._button("НЕ СЛЕДИТЬ" if ui.live_world.is_following(ui.career,id) else "СЛЕДИТЬ",Callable(ui,"_toggle_live_follow").bind(id),false)
			follow.disabled = ui.match_busy or ui.activity_busy
			activity_card.add_child(follow)
	# Public statistics may indicate an anomaly, not hidden purchase truth.
	if id!="you" and World.public_rating_anomaly(p,recent):
		ProfileLayout.label(ui,left,ProfileLayout.localized_text(ui,"Unusual rating / recent results · not proof.","Необычное соотношение рейтинга и результатов · не доказательство."),12,Color("#f4bd63"),true)
	if Accounts.suspected(p,recent):
		ProfileLayout.label(ui,left,ProfileLayout.localized_text(ui,"Potential smurf · not proof.","Возможный смурф · не доказательство."),12,Color("#f4bd63"),true)
	if Moderation.banned(ui.career,id):
		var suspension: String=ui._t("FACEIT matchmaking suspended.")
		if id=="you": suspension+=" · "+BanCalendar.date_text(Moderation.ban_until(ui.career,id))
		ProfileLayout.label(ui,left,suspension,12,RED,true)
	match str(ui.profile_tab):
		"FACEIT":
			if not hud_overview:
				var cards := GridContainer.new()
				cards.columns = 3 if not ui.faceit_workspace and ui.page_scroll.size.x>=820.0 else 2
				cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				right.add_child(cards)
				ui._add_stat_card(cards,"ELO",str(int(p["elo"])),Rules.label(int(p["elo"])))
				ui._add_stat_card(cards,"ELO ЗА СЕЗОН","%+d" % Rules.season_gain(ui.career,p),"Изменение рейтинга в текущем сезоне")
				ui._add_stat_card(cards,"МАТЧИ",str(int(p["matches"])),"Всего за карьеру")
				ui._add_stat_card(cards,"ДОЛЯ ПОБЕД","%.1f%%" % float(recent["winrate"]) if int(recent["count"])>0 else "—","Последние 20")
				ui._add_stat_card(cards,"ПОПАДАНИЯ В ГОЛОВУ","%.0f%%" % float(recent["hs"]) if int(recent["count"])>0 else "—","Последние 20")
				ui._add_stat_card(cards,"СРЕДНЕЕ УБИЙСТВ","%.1f" % float(recent["avg_kills"]) if int(recent["count"])>0 else "—","Последние 20")
			if not hud_overview:
				ProfileLayout.history(ui,analysis,p)
			_profile_matches(ui,analysis,p,unified_faceit,recorded_entries)
			if unified_faceit:
				# Keep comparison in About; the match archive has its own destination.
				ProfileLayout.compare(ui,about,p,page_ladder,rank,row_context)
				if relations!=null: _faceit_relationships(ui,relations,p,id,row_context)
				_faceit_account_reports(ui,extra,id)
			var season: VBoxContainer = ui._card(extra,"СЕЗОН FACEIT","",0)
			FaceitSeasonUI.profile(ui,season,id)
			# The controlled player's profile keeps role-specific practice and
			# the familiar rest action; other players remain read-only.
			if training_index>=0:
				role_card(ui,training,p,true,true)
				condition_card(ui,training,p,true)
				ScoutHUD.own_elo_history(ui,training,p,verification)
		"CAREER":
			if not compact_history: ProfileLayout.career(ui,right,p)
			if not bool(p.get("is_alias",false)):
				_life_profile(ui,profile_content,p)
			if not compact_history:
				var honors: VBoxContainer = ui._card(profile_content,"НАГРАДЫ КАРЬЕРЫ","",0)
				AwardsUI.profile(ui,honors,id)
				FaceitSeasonUI.profile(ui,honors,id)
		"SOCIAL":
			_profile_social(ui,RuntimeUI.bounded_list(right,260,"ProfileRelationList"),p,id)
			if id!="you":
				var state := Rules.social(ui.career)
				var rival := Memories.dictionary(state["rivals"].get(id))
				if int(rival.get("played",0))>0:
					_rival_card(ui,analysis,state,id,rival)
				else:
					analysis.add_child(ui._label("Очные встречи пока не записаны." if ui.ui_language=="ru" else "No head-to-head matches recorded yet.",13,MUTED,false))
			if _recognition_available(ui,id):
				account_inquiry(ui,extra,id,false)
			if id!="you" and Accounts.encountered(ui.career,id):
				report_panel(ui,extra,id)
		_:
			if id=="you":
				ProfileLayout.role_radar(ui,extra,p)
				ProfileLayout.attributes(ui,right,development,p)
			else:
				_scouted_attributes(ui,right,p,development,id)
			if ui.faceit_workspace:
				ProfileLayout.history(ui,analysis,p)
				ProfileLayout.compare(ui,analysis,p,World.account_ladder(ui.career),rank)
			else:
				ProfileLayout.CharacterLinks.pro_card(ui,analysis,p,ProfileLayout.club_tag(ui.career,p),recorded_maps)
				ProfileLayout.match_desk(ui,analysis,p,recorded_maps,true)
			if ui.faceit_workspace and id=="you" and Accounts.signed_in(ui.career):
				var profile_side := VBoxContainer.new()
				profile_side.custom_minimum_size.x = 225
				profile_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				columns.add_child(profile_side)
				Portal.profile_sidebar(ui,profile_side)
			if id=="you": ProfileLayout.map_knowledge(ui,maps,development)
			# Keep the existing role training and rest actions available to the controlled player.
			if id=="you":
				role_card(ui,training,p,true)
				condition_card(ui,training,p,true)


static func _scouted_attributes(ui,parent: Control,p: Dictionary,development: Dictionary,id: String,verification: Dictionary={},person_visible: bool=false) -> void:
	# Never expose a prior identity through an alternate account before its creation.
	var first_day:=maxi(1,int(p.get("account_created",1))) if bool(p.get("is_alias",false)) else 1
	ScoutHUD.build(ui,parent,development,id,first_day,p,verification,person_visible)

# The unified FACEIT profile reuses all existing social actions and permissions.
static func _faceit_relationships(ui,parent: Control,p: Dictionary,id: String,row_context: Dictionary) -> void:
	var content := HFlowContainer.new()
	content.add_theme_constant_override("h_separation",10)
	content.add_theme_constant_override("v_separation",8)
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(content)
	var social := VBoxContainer.new()
	social.custom_minimum_size.x=300
	social.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	social.size_flags_stretch_ratio=1.2
	content.add_child(social)
	_profile_social(ui,social,p,id,row_context)
	if id!="you":
		var history := VBoxContainer.new()
		history.custom_minimum_size.x=300
		history.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		content.add_child(history)
		var state := Rules.social(ui.career)
		var rival := Memories.dictionary(state["rivals"].get(id))
		if int(rival.get("played",0))>0:
			_rival_card(ui,history,state,id,rival)
		else:
			var empty: VBoxContainer=ui._card(history,"Очные встречи" if ui.ui_language=="ru" else "Head-to-head","",0)
			empty.add_child(ui._label("Очные встречи пока не записаны." if ui.ui_language=="ru" else "No head-to-head matches recorded yet.",13,MUTED,false))

# Personal memory remains available across account switches, but does not
# grant the active account friendship or reporting privileges.
static func _recognition_available(ui,id: String) -> bool:
	if id.is_empty() or id=="you": return false
	if Accounts.encountered(ui.career,id): return true
	if not ui.faceit_workspace: return false
	var uid:=BoostEvidence.account_uid(ui.career,World.profile(ui.career,id))
	var raw_history: Variant=ui.career.get("faceit_history",[])
	if uid.is_empty(): return false
	var day:=int(ui.career.get("day",1))
	if EncounterMemory.has_encounter(ui.career,"you",uid,raw_history if raw_history is Array else [],day): return true
	if not DisclosureHistory.comparison(ui.career,"you",uid)["first_days"].is_empty(): return true
	var known:=BoostEvidence.Suspicion.summary(ui.career,"you",uid,day)
	return int(known["support"])+int(known["counter"])+int(known["rumors"])+int(known.get("ambiguous",0))>0

static func _faceit_account_reports(ui,parent: Control,id: String) -> void:
	if _recognition_available(ui,id):
		account_inquiry(ui,parent,id,false)
	if id!="you" and Accounts.encountered(ui.career,id):
		report_panel(ui,parent,id)

static func _profile_social(ui, parent: Control, p: Dictionary, id: String, row_context: Dictionary = {}) -> void:
	var info: VBoxContainer = ui._card(parent, "ДАННЫЕ ИГРОКА", "", 0)
	if id != "you":
		var profile_social:=Rules.social(ui.career)
		info.add_child(ui._label(ui._t("Personality: %s  ·  Relationship: %+d") % [ui._t(Rules.personality(id)), int(profile_social["relationships"].get(id,0))], 13, WHITE, true))
		var friend := Rules.is_friend_in(ui.career,profile_social,id)
		friendship_controls(ui,info,id)
		if friend:
			friendship_history_panel(ui,info,id,World.current_team_friend_ids(ui.career,"you").has(id))
		var members: Array=load("res://scripts/underground_lfg.gd").members(ui.career,id)
		if not members.is_empty():
			var names := PackedStringArray()
			for member in members:
				names.append(str(World.profile(ui.career,str(member)).get("name",member)))
			info.add_child(ui._label(ui._t("NPC PARTY")+": "+" + ".join(names),12,GREEN,true))
		var join: Button = ui._button("НАЙТИ ПАТИ ИГРОКА",Callable(ui,"_open_npc_parties").bind(id),false)
		join.disabled = ui.match_busy or ui.activity_busy or not ui.party_ids.is_empty()
		info.add_child(join)
		if not ui.social_notice.is_empty():
			info.add_child(ui._label(ui.social_notice,12,MUTED,false))
		var friends_card: VBoxContainer = ui._card(parent,"ДРУЗЬЯ NPC","",0)
		var friends := World.public_npc_friends(ui.career,id)
		for member in friends:
			friends_card.add_child(ui._profile_button(str(member),str(World.profile(ui.career,str(member)).get("name",member)),24,120,"",true,row_context))
		if friends.is_empty():
			friends_card.add_child(ui._label("НЕТ ДРУЗЕЙ NPC",12,MUTED,false))
		if friend:
			info.add_child(ui._button("НАПИСАТЬ", Callable(ui, "_open_social_contact").bind(id), true))
			var joined: bool = id in ui.party_ids
			var invite: Button = ui._button("УДАЛИТЬ ИЗ ПАТИ" if joined else "ПРИГЛАСИТЬ В ПАТИ",Callable(ui,"_toggle_party").bind(not joined,id),not joined)
			var reason := "PARTY FULL" if not joined and ui.party_ids.size()>=World.PARTY_LIMIT else Rules.party_invite_reason(ui.career,id,false,profile_social)
			invite.disabled = ui.match_busy or ui.activity_busy or (not joined and (not reason.is_empty() or ui.party_ids.size()>=World.PARTY_LIMIT))
			invite.tooltip_text = ui._t(reason) if not reason.is_empty() else invite.text
			info.add_child(invite)
			bond_panel(ui, info, id)
		info.add_child(ui._label(ui._t("TEAMMATE REPUTATION: %d / 100") % Rules.reputation(ui.career, id), 13, GREEN, true))
		for kind in ["muted", "blocked"]:
			var enabled: bool = id in profile_social[kind]
			var restriction: Button = ui._button(("СНЯТЬ МУТ" if enabled else "ЗАМЬЮТИТЬ") if kind == "muted" else ("РАЗБЛОКИРОВАТЬ" if enabled else "ЗАБЛОКИРОВАТЬ"), Callable(ui, "_set_npc_restriction").bind(id, kind, not enabled), false)
			restriction.disabled = ui.activity_busy or (ui.match_busy and kind == "blocked")
			info.add_child(restriction)
		var shared: Dictionary = profile_social["shared_matches"].get(id, {})
		var shared_card: VBoxContainer = ui._card(parent, "ИГРАЛИ ВМЕСТЕ", "%d МАТЧЕЙ · %d ПОБЕД" % [int(shared.get("played", 0)), int(shared.get("wins", 0))], 0)
		var rival: Dictionary = Memories.dictionary(profile_social["rivals"].get(id))
		shared_card.add_child(ui._label(ui._t("Against: %d games · %d wins | Disputes: %d") % [int(rival.get("played", 0)), int(rival.get("wins", 0)), int(shared.get("conflicts", 0))], 12, WHITE, true))
		if int(shared.get("rated", 0)) > 0:
			shared_card.add_child(ui._label(ui._t("Average teammate rating: %.2f") % (float(shared.get("rating_sum", 0.0)) / int(shared["rated"])), 12, WHITE, true))
		var feedback := HFlowContainer.new()
		shared_card.add_child(feedback)
		for positive in [true, false]:
			var vote: Button = ui._button("ПОХВАЛИТЬ КОМАНДНУЮ ИГРУ" if positive else "ОТРИЦАТЕЛЬНО ОЦЕНИТЬ КОМАНДНУЮ ИГРУ", Callable(ui, "_rate_teammate").bind(id, positive), positive)
			vote.disabled = ui.match_busy or ui.activity_busy or not Rules.can_rate(ui.career, id)
			feedback.add_child(vote)
		var entries: Array = shared.get("recent", []).duplicate()
		entries.reverse()
		for entry in entries:
			shared_card.add_child(ui._label(ui._t("Day %d · %s · %s %s · %s · %s") % [int(entry["day"]), entry["map"], "WIN" if entry["won"] else "LOSS", entry.get("score", ""), entry.get("role", ""), entry.get("reaction", "")], 12, MUTED, false))
	else:
		season_summary(ui, info)


const MatchDetails = preload("res://scripts/profile_match_details_ui.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")
const MatchTimeFinish = preload("res://scripts/faceit_profile_finish.gd")

static func _profile_matches(ui, parent: Control, p: Dictionary, fill_viewport: bool = false, resolved: Dictionary={}) -> void:
	var history: Array = p.get("history", [])
	var entries: Dictionary={}
	for i in range(history.size()-1,-1,-1):
		if entries.size()>=20: break
		if not history[i] is Dictionary: continue
		var entry: Dictionary = resolved[i] if resolved.has(i) else MatchDetails.history_entry(ui,p,i)
		# Older history can lack headshots or the final result.
		# Keep it reviewable without inventing unavailable stats.
		if not entry.has("map") or not (entry.has("kills") or entry.has("score") or entry.has("profile_match_id") or entry.has("prehistory_id")): continue
		entries[i]=entry

	var log: VBoxContainer = ui._card(parent, "ПОСЛЕДНИЕ МАТЧИ", "ПОСЛЕДНИЕ 20 УЧТЁННЫХ РЕЗУЛЬТАТОВ", 0)
	var rows := RuntimeUI.bounded_list(log,185,"ProfileRecentMatches")
	if fill_viewport:
		# This tab is exclusively the match archive. All rows remain clickable;
		# resizing only changes page boundaries, not the history or its order.
		rows.get_parent().fit_to_viewport(ui.page_scroll,24.0)
	if entries.is_empty():
		log.add_child(ui._label("Пока нет учтённых матчей.",12,MUTED,false))
		return
	var pending:=entries.keys()
	var tabs:=parent.get_parent() as TabContainer
	if not fill_viewport or tabs==null or tabs.get_current_tab_control()==parent:
		# Mixed layouts and a restored active archive must be complete now.
		_append_match_rows(ui,rows,p,entries,pending,false)
		return

	# The hidden FACEIT archive has up to 20 full-width buttons and hundreds of
	# controls. Spread mounting over frames, not one spike on the next tab click.
	# An early activation drains the remaining rows before drawing that tab.
	tabs.tab_changed.connect(func(index: int):
		if index>=0 and tabs.get_tab_control(index)==parent and not pending.is_empty():
			_append_match_rows(ui,rows,p,entries,pending,true))
	_prepare_hidden_matches(ui,rows,p,entries,pending)

static func _prepare_hidden_matches(ui,rows: Control,p: Dictionary,entries: Dictionary,pending: Array) -> void:
	var tree:=rows.get_tree()
	while not pending.is_empty():
		await tree.process_frame
		if not is_instance_valid(rows) or not rows.is_inside_tree() or rows.is_queued_for_deletion(): return
		# Soft budget, always finish the current button. No timers or polling
		# remain after the final row; leaving the page discards unfinished work.
		_append_match_rows(ui,rows,p,entries,pending,true,Time.get_ticks_usec()+1400)

static func _append_match_rows(ui,rows: Control,p: Dictionary,entries: Dictionary,pending: Array,polish: bool,deadline: int=0) -> void:
	while not pending.is_empty():
		var i: int=pending.pop_front()
		var entry: Dictionary=entries[i]
		var tint := Editorial.outcome(entry)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",6)
		var result: Label=ui._label(("W" if bool(entry["won"]) else "L") if entry.get("won") is bool else "—",12,tint,true)
		result.custom_minimum_size.x=23
		result.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		Editorial.cell(result,tint,i,false,true)
		row.add_child(result)
		var thumb := Art.view(Art.map_art(str(entry.get("map",""))),Vector2(58,38))
		thumb.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		thumb.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(thumb)
		var map_info:=VBoxContainer.new()
		map_info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		map_info.add_theme_constant_override("separation",1)
		row.add_child(map_info)
		var map_label: Label=ui._label(str(entry.get("map","—")).capitalize(),13,WHITE,true)
		map_label.autowrap_mode=TextServer.AUTOWRAP_OFF
		map_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		map_info.add_child(map_label)
		var date_label:=MatchTimeFinish.match_time(map_info,entry,ui.ui_language=="ru")
		date_label.name="ProfileHistoryMatchTime%d"%i
		var score_label: Label=ui._label(str(entry.get("score","—")),12,tint,true)
		score_label.custom_minimum_size.x=45
		score_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(score_label)
		var kd: Label=ui._label("%s / %s"%[str(entry.get("kills","—")),str(entry.get("deaths","—"))],12,WHITE,false)
		kd.custom_minimum_size.x=52
		kd.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(kd)
		var rating: Variant=entry.get("rating")
		var valid: bool=(rating is int or rating is float) and is_finite(float(rating)) and float(rating)>=0.0
		var rtg: Label=ui._label("%.2f"%float(rating) if valid else "—",12,Editorial.WIN if valid and float(rating)>=1.15 else WHITE,true)
		rtg.custom_minimum_size.x=40
		rtg.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(rtg)
		MatchDetails.wrap(ui,rows,row,p,entry,i,60.0)
		if polish:
			# These rows were added after _show_page's normal finishing pass.
			var button:=rows.get_child(-1)
			RuntimeUI.stabilize_layout(button)
			ConnectionPalette.faceit_controls(button)
		if deadline>0 and Time.get_ticks_usec()>=deadline: return


static func duel_block_reason(ui,id: String) -> String:
	var ru: bool=ui.ui_language=="ru"
	if ui.match_busy or ui.activity_busy or ui.planner_running: return "Сначала закончи текущее занятие" if ru else "Finish the current activity first"
	if not ui.party_ids.is_empty(): return "Выйди из пати FACEIT перед дуэлью" if ru else "Leave your FACEIT party before the duel"
	var reason := Rules.duel_offer_reason(ui.career,id)
	if reason=="PLAYER UNAVAILABLE":
		var status := Rules.presence(ui.career,id)
		if status in ["ONLINE","TRAINING"]:
			return "Соперник занят или исчерпал лимит дуэлей. Попробуй позже." if ru else "Opponent is busy or has reached the duel limit. Try later."
		return ("Соперник сейчас: " if ru else "Opponent is currently: ")+str(ui._t(status))
	if not reason.is_empty(): return ui._t(reason)
	return ui._t(ui._calendar_reason("AIM_DUEL"))

# Hand-built compact arena panel; shared across FACEIT, invitations and AIM HUB.
static func _duel_panel(parent: Control,fill: Color,line: Color,radius: int,padding: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=line
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left=padding
	style.content_margin_right=padding
	style.content_margin_top=padding
	style.content_margin_bottom=padding
	panel.add_theme_stylebox_override("panel",style)
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	panel.add_child(column)
	return column

static func _duel_identity(ui,parent: Control,id: String,person: Dictionary,is_self: bool) -> void:
	var tile := _duel_panel(parent,Color("#1b2029"),Color("#343c4a"),8,10)
	tile.add_child(ui._label(("ТЫ" if ui.ui_language=="ru" else "YOU") if is_self else ("СОПЕРНИК" if ui.ui_language=="ru" else "OPPONENT"),10,MUTED,true))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",9)
	tile.add_child(line)
	var picture := Art.view(Art.account_avatar(ui.career,id),Vector2(48,48))
	line.add_child(picture)
	var text := VBoxContainer.new()
	text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation",2)
	line.add_child(text)
	var nick := Accounts.nickname(ui.career) if is_self else str(person.get("name",id))
	var name_button: Button=ui._nickname_button(id,nick,17,WHITE)
	text.add_child(name_button)
	var elo := int(person.get("elo",ui.career.get("elo",0) if is_self else 0))
	var rank_line := HBoxContainer.new()
	rank_line.add_theme_constant_override("separation",5)
	text.add_child(rank_line)
	if elo>=100: rank_line.add_child(Portal.LevelBadge.make(elo,ui.ui_language=="ru",31.0))
	var level: Label=ui._label("%d ELO"%elo if elo>=100 else "—",12,Color("#aeb6c5"),true)
	level.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	level.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rank_line.add_child(level)

static func _duel_update_card(ui,card: PanelContainer,pending: Dictionary) -> void:
	var id := str(card.get_meta("duel_id",""))
	var outcome: Dictionary=card.get_meta("duel_outcome",{})
	var entry: Dictionary=pending.get(id,{})
	var ru: bool=ui.ui_language=="ru"
	var status := card.find_child("DuelCardStatus",true,false) as Label
	var note := card.find_child("DuelCardHint",true,false) as Label
	var play := card.find_child("DuelCardPlay",true,false) as Button
	# The externally named button is kept for automation and accessibility tests.
	if play==null:
		play=card.find_child(str(card.get_meta("duel_play_name","")),true,false) as Button
	var cancel := card.find_child("DuelCardCancel",true,false) as Button
	var actions := card.find_child("DuelCardActions",true,false) as HBoxContainer
	if entry.is_empty():
		var labels := {"REFUSED":"ОТКАЗ" if ru else "DECLINED","UNAVAILABLE":"НЕДОСТУПЕН" if ru else "UNAVAILABLE","LIMIT":"ЛИМИТ ВЫЗОВОВ" if ru else "CHALLENGE LIMIT","PLAYED":"СЫГРАНО" if ru else "PLAYED","CANCELLED":"ОТМЕНЕНО" if ru else "CANCELLED","EXPIRED":"СРОК ИСТЁК" if ru else "EXPIRED"}
		var details := {"REFUSED":"Соперник не согласился на дуэль." if ru else "The opponent declined your challenge.","UNAVAILABLE":"Соперник не может принять вызов." if ru else "The opponent cannot accept the challenge.","LIMIT":"У тебя уже есть два активных вызова." if ru else "Two challenges are already active.","PLAYED":"Результат сохранён в истории AIM HUB." if ru else "Result saved in AIM HUB history.","CANCELLED":"Ты отменил договорённость." if ru else "You cancelled the agreement.","EXPIRED":"Срок действия договорённости истёк." if ru else "The challenge has expired."}
		var key := str(outcome.get("status",""))
		status.text=str(labels.get(key,"ВЫЗОВ ЗАКРЫТ" if ru else "CHALLENGE CLOSED"))
		status.add_theme_color_override("font_color",GREEN if key=="PLAYED" else MUTED)
		note.text=str(details.get(key,"Приглашение больше не действует." if ru else "This invitation is no longer active."))
		actions.visible=false
		return
	var reason := duel_block_reason(ui,id)
	status.text=("ГОТОВ К ИГРЕ" if ru else "READY TO PLAY") if reason.is_empty() else ("ВЫЗОВ ПРИНЯТ · ОЖИДАНИЕ" if ru else "ACCEPTED · WAITING")
	status.add_theme_color_override("font_color",Color("#7be2a5") if reason.is_empty() else Color("#ffb268"))
	var expires := int(entry.get("expires",int(ui.career.get("day",1))+2))
	var date := BanCalendar.display_date(expires,ui.ui_language)
	note.text=(("Договорённость до %s. "%date if ru else "Agreement expires %s. "%date)+reason) if not reason.is_empty() else (("Соперник согласен. Доступно до %s." if ru else "Opponent accepted. Available until %s.")%date)
	actions.visible=true
	play.disabled=not reason.is_empty()
	play.tooltip_text=reason if not reason.is_empty() else ("Запустить 1×1 в AIM HUB" if ru else "Launch 1v1 in AIM HUB")
	cancel.disabled=ui.match_busy or ui.activity_busy or ui.planner_running

static func refresh_duel_challenges(ui) -> void:
	if not is_instance_valid(ui.page_container) or ui.match_busy or ui.activity_busy: return
	var cards: Array=ui.page_container.find_children("DuelCard_*","PanelContainer",true,false)
	if cards.is_empty(): return
	var pending: Dictionary=Rules.social(ui.career)["duel_offers"]
	for card in cards:
		_duel_update_card(ui,card,pending)
	for group in ui.page_container.find_children("PostMatchDuelChallenges","VBoxContainer",true,false):
		var counter := group.find_child("DuelChallengeCount",true,false) as Label
		if counter==null: continue
		var active := 0
		for card in group.find_children("DuelCard_*","PanelContainer",true,false):
			active+=int(pending.has(str(card.get_meta("duel_id",""))))
		counter.text=_duel_count_text(active,ui.ui_language=="ru")

static func _duel_count_text(active: int,ru: bool) -> String:
	return ("%d АКТИВНЫЙ" if active==1 else "%d АКТИВНЫХ")%active if ru else "%d ACTIVE"%active

static func duel_challenges(ui,parent: Control,result: Dictionary={},play_prefix: String="PostMatchDuelPlay_") -> void:
	if not Accounts.signed_in(ui.career): return
	var pending: Dictionary=Rules.social(ui.career)["duel_offers"]
	var ids: Array=[]
	var outcomes: Dictionary={}
	if result.is_empty():
		ids=pending.keys()
	else:
		var lobby: Dictionary=result.get("lobby",{})
		for p in lobby.get("ours",[])+lobby.get("theirs",[]):
			var id := str(p.get("id",""))
			if pending.has(id) and not id in ids: ids.append(id)
		for incident in result.get("incidents",[]):
			var challenge: Dictionary=incident.get("duel_challenge",{})
			if challenge.is_empty(): continue
			var id := str(challenge.get("id",""))
			if id.is_empty(): continue
			outcomes[id]=challenge
			if not id in ids: ids.append(id)
	if ids.is_empty(): return
	var ru: bool=ui.ui_language=="ru"
	var box := VBoxContainer.new()
	box.name="PostMatchDuelChallenges"
	box.add_theme_constant_override("separation",10)
	parent.add_child(box)
	var heading := HBoxContainer.new()
	box.add_child(heading)
	var title: Label=ui._label("ДУЭЛИ ПОСЛЕ МАТЧА" if ru else "POST-MATCH CHALLENGES",18,WHITE,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	heading.add_child(title)
	var count: Label=ui._label(_duel_count_text(ids.filter(func(id): return pending.has(id)).size(),ru),11,Color("#ff9a54"),true)
	count.name="DuelChallengeCount"
	heading.add_child(count)
	for raw in ids:
		var id := str(raw)
		var person := World.profile(ui.career,id)
		var outcome: Dictionary=outcomes.get(id,{})
		if person.is_empty(): person={"name":str(outcome.get("name",id))}
		var body := _duel_panel(box,Color("#151922"),Color("#65503d") if pending.has(id) else Color("#343c48"),12,14)
		var card := body.get_parent() as PanelContainer
		card.name="DuelCard_"+id
		card.set_meta("duel_id",id)
		card.set_meta("duel_outcome",outcome)
		card.set_meta("duel_play_name",play_prefix+id)
		var head := HFlowContainer.new()
		head.add_theme_constant_override("h_separation",12)
		head.add_theme_constant_override("v_separation",3)
		body.add_child(head)
		head.add_child(ui._label("AIM HUB  /  ДУЭЛИ 1 НА 1",13,Color("#ff9a54"),true))
		var status: Label=ui._label("",12,GREEN,true)
		status.name="DuelCardStatus"
		head.add_child(status)
		var versus := HBoxContainer.new()
		versus.add_theme_constant_override("separation",8)
		body.add_child(versus)
		_duel_identity(ui,versus,"you",World.player_profile(ui.career),true)
		var vs: Label=ui._label("VS",20,Color("#ff9a54"),true)
		vs.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		vs.custom_minimum_size.x=30
		vs.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		versus.add_child(vs)
		_duel_identity(ui,versus,id,person,false)
		var info := HFlowContainer.new()
		info.add_theme_constant_override("h_separation",12)
		body.add_child(info)
		for text in ["RIFLE",("15 МИН" if ru else "15 MIN"),("БЕЗ ELO" if ru else "UNRANKED")]:
			info.add_child(ui._badge(text,Color("#272e3a"),Color("#d3dae5")))
		var note: Label=ui._label("",12,MUTED,false)
		note.name="DuelCardHint"
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		body.add_child(note)
		var actions := HBoxContainer.new()
		actions.name="DuelCardActions"
		actions.add_theme_constant_override("separation",8)
		body.add_child(actions)
		var play: Button=Portal.orange_button(ui,"СЫГРАТЬ 1×1  →" if ru else "PLAY 1V1  →",Callable(ui,"_respond_duel_offer").bind(id,true),true)
		play.name=play_prefix+id
		play.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		play.custom_minimum_size.y=44
		play.add_theme_font_size_override("font_size",15)
		actions.add_child(play)
		var cancel: Button=Portal.orange_button(ui,"Отменить" if ru else "Cancel",Callable(ui,"_respond_duel_offer").bind(id,false),false)
		cancel.name="DuelCardCancel"
		cancel.custom_minimum_size=Vector2(100,44)
		actions.add_child(cancel)
		_duel_update_card(ui,card,pending)

static func post_match(ui, parent: Control, result: Dictionary) -> void:
	duel_challenges(ui,parent,result)
	var card: VBoxContainer = ui._card(parent, "ПОСЛЕ МАТЧА", "ЧАТ КОМАНДЫ / РЕЗУЛЬТАТЫ ГОЛОСОВАНИЯ", 0)
	var plan: Dictionary = result.get("lobby", {}).get("role_plan_ours", {})
	if plan.has("signature"):
		card.add_child(ui._label(ui._t("Negotiation: %s · commitment %+.2f · tension %.1f") % [plan.get("style", "BALANCED"), float(plan.get("commitment", 0.0)), float(plan["friction"])], 12, GREEN, true))
	var localized: bool=ui.ui_language=="ru" and result.has("team_chat_ru")
	for line in result.get("team_chat_ru" if localized else "team_chat", []):
		if Rules.visible_chat(ui.career, result.get("lobby", {}).get("ours", []), str(line)):
			card.add_child(ui._label(str(line) if localized else Dialogue.localize_legacy(str(line),ui.ui_language), 13, MUTED, false))
	var lobby: Dictionary = result.get("lobby", {})
	var state := Rules.social(ui.career)
	for note in Memories.array(result.get("rival_notes")):
		var id := str(note.get("id",""))
		if not id in state["muted"] and not id in state["blocked"]:
			var remark: Label = ui._label(str(note.get("name",id))+": "+_rival_remark(ui,str(note.get("kind",""))),13,WHITE,false)
			remark.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if str(note.get("kind",""))==Special.REMARK: remark.name="EvilArthasWinRemark"
			card.add_child(remark)
	var new_followers: Array = result.get("new_followers",[])
	for follower in new_followers:
		var id := str(follower)
		var person := World.profile(ui.career,id)
		if person.is_empty():
			continue
		var notice := HFlowContainer.new()
		card.add_child(notice)
		notice.add_child(ui._profile_button(id,str(person["name"]),24))
		notice.add_child(ui._label("Подписался на тебя" if ui.ui_language=="ru" else "Followed you",12,GREEN,true))
	var offers: Array = result.get("social_offers",[])
	for offer in offers:
		var id := str(offer.get("id",""))
		var p := World.profile(ui.career,id)
		if p.is_empty() or Rules.is_blocked(ui.career,id):
			continue
		var kind := str(offer.get("type",""))
		if kind=="DUEL": continue # direct launch card above
		var active: bool = not Rules.is_muted(ui.career,id) if kind=="MESSAGE" else (id in state["duel_offers"] if kind=="DUEL" else (id in state["invites"] if kind=="PARTY" else Rules.friend_status(ui.career,id)=="INCOMING"))
		if not active:
			continue
		var notice := HFlowContainer.new()
		card.add_child(notice)
		notice.add_child(ui._profile_button(id,str(p["name"]),24))
		notice.add_child(ui._label(("НАПИСАЛ ТЕБЕ" if ui.ui_language=="ru" else "SENT YOU A MESSAGE") if kind=="MESSAGE" else (("ВЫЗВАЛ НА 1×1" if ui.ui_language=="ru" else "CHALLENGED YOU TO 1V1") if kind=="DUEL" else ("ХОЧЕТ СЫГРАТЬ СНОВА" if kind=="PARTY" else "SENT YOU A FRIEND REQUEST")),12,GREEN,true))
		notice.add_child(ui._label(str(offer.get("reason","ОСТАВИЛ ХОРОШЕЕ ВПЕЧАТЛЕНИЕ")),11,MUTED,false))
		if kind=="MESSAGE":
			notice.add_child(ui._button("НАПИСАТЬ",Callable(ui,"_open_social_contact").bind(id),false))
		else:
			notice.add_child(ui._button("ПРИГЛАШЕНИЯ" if kind in ["PARTY","DUEL"] else "ВХОДЯЩИЕ ЗАПРОСЫ",Callable(ui,"_open_duel_offers") if kind=="DUEL" else Callable(ui,"_set_social_tab").bind("INVITES" if kind=="PARTY" else "INCOMING"),false))
	for key in ["map_votes"]:
		var values: Dictionary = lobby.get(key, {})
		if not values.is_empty():
			var parts := PackedStringArray()
			for option in values:
				parts.append("%s %d" % [option, int(values[option])])
			card.add_child(ui._label("  ·  ".join(parts), 12, WHITE, false))
	if not lobby.is_empty():
		var reports: VBoxContainer = ui._card(parent, "ЖАЛОБА НА ИГРОКА", "Выбери игрока, чтобы открыть форму жалобы.", 0)
		var row := HFlowContainer.new()
		reports.add_child(row)
		for p in lobby.get("ours", []) + lobby.get("theirs", []):
			if p["id"] != "you":
				var report: Button = ui._profile_button(str(p["id"]), str(p["name"]), 22,120,"SOCIAL")
				report.name = "FaceitReport_" + str(p["id"])
				row.add_child(report)
		var rematch: Button = ui._button("РЕВАНШ С ТЕМ ЖЕ СОСТАВОМ", Callable(ui, "_request_rematch"), true)
		var reason: String = ui._calendar_reason("FACEIT")
		rematch.disabled = ui.match_busy or ui.activity_busy or not reason.is_empty()
		rematch.tooltip_text = ui._t(reason) if not reason.is_empty() else rematch.text
		card.add_child(rematch)
	card.add_child(ui._button("ДРУЗЬЯ И ПРИГЛАШЕНИЯ", Callable(ui, "_set_social_tab").bind("INVITES"), false))



static func _role_kd_panel(ui,parent: Control,role: String,period: String,summary: Dictionary,tint: Color) -> void:
	var panel := PanelContainer.new()
	panel.name="RoleKD_%s_%s"%[role,period]
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.y=62
	var available := bool(summary.get("available",false))
	var kd := float(summary.get("kd",-1.0))
	var maps := int(summary.get("matches",0))
	var kills := int(summary.get("kills",0))
	var deaths := int(summary.get("deaths",0))
	var value_ink := MUTED
	if available:
		value_ink=Color("#a8e66a") if kd>=1.15 else (Color("#e7c879") if kd>=0.95 else Color("#ed8982"))
	var skin := StyleBoxFlat.new()
	skin.bg_color=Color(tint.r,tint.g,tint.b,0.055)
	skin.border_color=Color(tint.r,tint.g,tint.b,0.19)
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(7)
	skin.content_margin_left=10
	skin.content_margin_right=10
	skin.content_margin_top=7
	skin.content_margin_bottom=7
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",3)
	panel.add_child(stack)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation",6)
	stack.add_child(heading)
	var period_label: Label = ui._label(ui._t(period),9,tint,true)
	period_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(period_label)
	heading.add_child(ui._label(ui._t("%d maps")%maps,9,MUTED,true))
	var detail := HBoxContainer.new()
	detail.add_theme_constant_override("separation",7)
	stack.add_child(detail)
	detail.add_child(ui._label("%.2f"%kd if available else "—",18,value_ink,true))
	detail.add_child(ui._label("K/D",9,MUTED,true))
	var totals: Label = ui._label("K %d   ·   D %d"%[kills,deaths],9,MUTED,false)
	totals.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	totals.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	totals.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	detail.add_child(totals)
	panel.tooltip_text=ui._t("%d maps · %d kills / %d deaths")%[maps,kills,deaths]

static func _role_mastery_bar(value: float,tint: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value=0.0
	bar.max_value=100.0
	bar.value=clampf(value,0.0,100.0)
	bar.show_percentage=false
	bar.custom_minimum_size.y=7
	bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var track := StyleBoxFlat.new()
	track.bg_color=Color("#343434")
	track.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color=tint
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background",track)
	bar.add_theme_stylebox_override("fill",fill)
	return bar

static func role_card(ui, parent: Control, p: Dictionary, editable: bool, compact: bool = false) -> void:
	Roles.init_profile(p)
	var card: VBoxContainer = ui._card(parent,"ROLE MASTERY",ui._t("PREFERRED: %s · INDIVIDUAL PROFICIENCY") % p["preferred_role"],0)
	var rows: VBoxContainer = RuntimeUI.bounded_list(card,300,"TrainingRoleList") if compact else card
	rows.add_theme_constant_override("separation",8)
	var current_day := int(ui.career.get("day",1))
	for role in Roles.ROLES:
		var tint: Color=RoleDisplay.ink(role)
		var is_preferred: bool=p["preferred_role"]==role
		var group: BoxContainer = HBoxContainer.new() if compact else VBoxContainer.new()
		group.add_theme_constant_override("separation",8)
		rows.add_child(group)
		var role_panel := PanelContainer.new()
		role_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var shell := StyleBoxFlat.new()
		var training_view: bool=str(ui.active_page)=="TRAINING" and not ui.faceit_workspace
		shell.bg_color=(Color("#39291e") if is_preferred else Color("#27202b")) if training_view else (Color("#202020") if is_preferred else Color("#1b1b1b"))
		shell.border_color=(Color("#ff922f") if is_preferred else Color("#514052")) if training_view else (Color(tint.r,tint.g,tint.b,0.40) if is_preferred else Color("#343434"))
		shell.set_border_width_all(1)
		shell.set_corner_radius_all(8)
		shell.content_margin_left=9
		shell.content_margin_right=10
		shell.content_margin_top=8
		shell.content_margin_bottom=8
		role_panel.add_theme_stylebox_override("panel",shell)
		group.add_child(role_panel)
		var frame := HBoxContainer.new()
		frame.add_theme_constant_override("separation",9)
		role_panel.add_child(frame)
		var accent := ColorRect.new()
		accent.color=Color(tint.r,tint.g,tint.b,0.88)
		accent.custom_minimum_size=Vector2(3,0)
		accent.size_flags_vertical=Control.SIZE_EXPAND_FILL
		frame.add_child(accent)
		var content := VBoxContainer.new()
		content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation",6)
		frame.add_child(content)
		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation",8)
		content.add_child(header)
		var identity := VBoxContainer.new()
		identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		identity.add_theme_constant_override("separation",1)
		header.add_child(identity)
		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation",7)
		identity.add_child(title_row)
		title_row.add_child(ui._label(ui._t(role),13,tint,true))
		if is_preferred:
			title_row.add_child(ui._label(ui._t("MAIN ROLE"),8,Color("#d6f39c"),true))
		var description: Label=ui._label(ui._t(str(Roles.DESCRIPTIONS[role])),10,MUTED,false)
		description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		identity.add_child(description)
		var mastery := HBoxContainer.new()
		mastery.add_theme_constant_override("separation",4)
		mastery.alignment=BoxContainer.ALIGNMENT_END
		header.add_child(mastery)
		var skill := Roles.skill(p,role)
		mastery.add_child(ui._label("%.1f"%skill,16,WHITE,true))
		mastery.add_child(ui._label("/ 100",9,MUTED,true))
		mastery.add_child(ui._label("· %d"%int(p["role_matches"].get(role,0)),9,MUTED,false))
		content.add_child(_role_mastery_bar(skill,tint))
		var periods := HBoxContainer.new()
		periods.add_theme_constant_override("separation",7)
		content.add_child(periods)
		_role_kd_panel(ui,periods,role,"30D",CareerStats.role_kd(ui.career,role,30,current_day),tint)
		_role_kd_panel(ui,periods,role,"365D",CareerStats.role_kd(ui.career,role,365,current_day),tint)
		if editable:
			var actions: Container=VBoxContainer.new() if compact else HBoxContainer.new()
			actions.add_theme_constant_override("separation",6)
			if compact: actions.custom_minimum_size.x=205
			group.add_child(actions)
			var choose: Button=ui._button("ВЫБРАНО" if is_preferred else "ВЫБРАТЬ РОЛЬ",Callable(ui,"_set_preferred_role").bind(role),is_preferred)
			choose.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or is_preferred
			RuntimeUI.set_button_hint(choose,ui._t("This role is already preferred.") if is_preferred else ui._t("Finish the current activity first."))
			actions.add_child(choose)
			var train: Button=ui._button("ТРЕНИРОВАТЬ РОЛЬ",Callable(ui,"_train_role").bind(role),false)
			train.disabled=ui.match_busy or ui.activity_busy or not ui._calendar_reason("TRAINING").is_empty() or skill>=99.0 or float(Attributes.progress_state(Attributes.ensure(ui.career))["used"]) >= Attributes.DAILY_PRACTICE_LIMIT-0.00001
			if train.disabled:
				var training_reason: String=ui._t("Finish the current activity first.") if ui.match_busy or ui.activity_busy else ui._t(ui._calendar_reason("TRAINING"))
				if training_reason.is_empty():
					training_reason=ui._t("Role mastery has reached its training limit.") if skill>=99.0 else ui._t("Daily training limit reached.")
				RuntimeUI.set_button_hint(train,training_reason)
			actions.add_child(train)


static func _community_surface(parent: Control, fill: Color, edge: Color, minimum: float = 0.0, accent: bool = false) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = minimum
	var skin := MatchmakingDesign.skin(fill, edge, 10, 11, accent)
	panel.add_theme_stylebox_override("panel", skin)
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	panel.add_child(body)
	return body

static func _community_text(ui, parent: Control, value: String, size: int, tint: Color, strong: bool = false) -> Label:
	var item: Label = ui._label(value, size, tint, strong)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(item)
	return item

static func _community_flow(parent: Control) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	parent.add_child(flow)
	return flow

static func _community_button(ui, parent: Control, value: String, action: Callable, primary: bool, disabled: bool, reason: String = "") -> Button:
	var button: Button = ui._button(value, action, primary)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(120, 36)
	button.disabled = disabled
	parent.add_child(button)
	if disabled and not reason.is_empty():
		RuntimeUI.set_button_hint(button, reason)
	return button

static func _community_requirement(ui, parent: Control, caption: String, value: String, met: bool) -> void:
	var cell := _community_surface(parent, Color("#161616"), Color("#383838"), 130)
	_community_text(ui, cell, caption, 12, MUTED, true)
	_community_text(ui, cell, value, 21, WHITE, true)
	_community_text(ui, cell, "ВЫПОЛНЕНО" if met else "НЕ ВЫПОЛНЕНО", 12, Color("#69d6a5") if met else Color("#ff9251"), true)

static func _community_progress(ui, parent: Control, caption: String, current: int, goal: int, tint: Color) -> void:
	var value := "%d / %d" % [current, goal] if current <= goal else "%d · цель %d" % [current, goal]
	_community_text(ui, parent, "%s  ·  %s" % [caption, value], 14, WHITE, true)
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = goal
	bar.value = clampi(current, 0, goal)
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.add_theme_stylebox_override("background", MatchmakingDesign.skin(Color("#101010"), Color("#343434"), 3, 0))
	bar.add_theme_stylebox_override("fill", MatchmakingDesign.skin(tint, tint, 3, 0))
	parent.add_child(bar)

static func community(ui, parent: Control = null) -> void:
	if parent == null: parent = ui.page_container
	var s := Rules.social(ui.career)
	var q: Dictionary = s["qualification"]
	var joined := str(s["community"])
	var status := str(q.get("status", "NOT ENTERED"))
	var busy: bool = ui.match_busy or ui.activity_busy
	var locked := status == "ACTIVE"
	var busy_reason := "Сначала заверши текущее занятие." if busy else ("Нельзя сменить сообщество во время отбора." if locked else "")
	var season := Rules.season_number(ui.career)
	var attempt_used := int(q.get("season", 0)) == season
	var elo := int(ui.career.get("elo", 0))
	var matches := int(ui.career.get("matches", 0))
	var played := int(q.get("played", 0))
	var wins := int(q.get("wins", 0))
	var orange := Color("#ff5500")
	var success := Color("#69d6a5")

	var hero := _community_surface(parent, Color("#231b17"), Color("#784125"), 0, true)
	var hero_row := _community_flow(hero)
	var intro := VBoxContainer.new()
	intro.custom_minimum_size.x = 320
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.size_flags_stretch_ratio = 4.0
	intro.add_theme_constant_override("separation", 3)
	hero_row.add_child(intro)
	_community_text(ui, intro, "FACEIT  /  СООБЩЕСТВА  /  СЕЗОН %d" % season, 12, Color("#ff9251"), true)
	_community_text(ui, intro, "Найди свою команду", 29, WHITE, true)
	_community_text(ui, intro, "Играй с единомышленниками и заслужи внимание скаутов.", 14, MUTED)
	var nav := VBoxContainer.new()
	nav.custom_minimum_size.x = 170
	nav.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nav.add_theme_constant_override("separation", 5)
	hero_row.add_child(nav)
	_community_button(ui, nav, "НАЙТИ ИГРОКОВ", Callable(ui, "_show_page").bind("LADDER"), false, false)
	var back := _community_button(ui, nav, "НАЗАД В FACEIT", Callable(ui, "_faceit_open_play"), false, busy, busy_reason)
	back.name = "FaceitSocialBack"
	if not ui.social_notice.is_empty():
		_community_text(ui, hero, ui.social_notice, 13, success, true)

	# One population scan, not one full scan per card; UI-only, no world generation.
	var counts: Dictionary = {}
	for community_name in Rules.COMMUNITIES:
		counts[community_name] = 0
	for person in ui.career.get("faceit_players", []):
		if not person is Dictionary: continue
		var id := str(person.get("id", ""))
		if id.is_empty() or id == "you": continue
		var assigned := Rules.community_for(id)
		counts[assigned] = int(counts.get(assigned, 0)) + 1

	var section := _community_flow(parent)
	var heading := _community_text(ui, section, "Любительские сообщества", 22, WHITE, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var membership := _community_text(ui, section, "Твоё сообщество: %s" % (joined if not joined.is_empty() else "не выбрано"), 14, Color("#ff9251"), true)
	membership.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	membership.autowrap_mode = TextServer.AUTOWRAP_OFF
	var clubs := _community_flow(parent)
	var descriptors := {
		"OPEN MIX": ["01 / MIX", "Открытое сообщество для знакомств и совместной игры.", Color("#ff5500")],
		"TACTICAL HUB": ["02 / HUB", "Площадка для поиска партнёров по командной игре.", Color("#75b8ff")],
		"NIGHT OWLS": ["03 / NIGHT", "Сообщество для тех, кто ищет компанию на FACEIT.", Color("#b39bf7")]
	}
	for community_name in Rules.COMMUNITIES:
		var name := str(community_name)
		var selected := joined == name
		var details: Array = descriptors.get(name, ["FACEIT", "Любительское сообщество FACEIT.", orange])
		var tint: Color = details[2]
		var club := _community_surface(clubs, Color("#2a211c") if selected else Color("#1b1b1b"), orange if selected else tint.darkened(0.55), 220, true)
		club.name = "CommunityCard_" + name.replace(" ", "_")
		_community_text(ui, club, str(details[0]), 12, tint, true)
		_community_text(ui, club, name, 23, WHITE, true)
		_community_text(ui, club, str(details[1]), 14, MUTED)
		var actions := _community_flow(club)
		var population := _community_text(ui, actions, "%d игроков" % (int(counts.get(name, 0)) + int(selected)), 17, WHITE, true)
		population.autowrap_mode = TextServer.AUTOWRAP_OFF
		population.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var join := _community_button(ui, actions, "ТЫ УЧАСТНИК" if selected else ("СМЕНИТЬ СООБЩЕСТВО" if not joined.is_empty() else "ВСТУПИТЬ"), Callable(ui, "_join_community").bind(name), not selected and joined.is_empty(), busy or locked or selected, "Ты уже состоишь в этом сообществе." if selected else busy_reason)
		join.name = "CommunityJoin_" + name.replace(" ", "_")

	var lower := _community_flow(parent)
	var qualifier := _community_surface(lower, Color("#1b1b1b"), Color("#784125"), 390, true)
	_community_text(ui, qualifier, "ОТБОР  /  ПУТЬ К ПРОФИ", 12, Color("#ff9251"), true)
	_community_text(ui, qualifier, "Отбор перспективных игроков", 24, WHITE, true)
	_community_text(ui, qualifier, "Выиграй 3 из следующих 5 матчей FACEIT. Одна попытка в сезон.", 15, MUTED)
	var requirements := _community_flow(qualifier)
	_community_requirement(ui, requirements, "РЕЙТИНГ ELO", "%d / 1400" % elo, elo >= 1400)
	_community_requirement(ui, requirements, "МАТЧИ FACEIT", "%d / 15" % matches, matches >= 15)
	_community_requirement(ui, requirements, "СООБЩЕСТВО", "Есть" if not joined.is_empty() else "Нет", not joined.is_empty())
	var status_text: String = {"ACTIVE":"Отбор в процессе", "QUALIFIED":"Отбор пройден", "FAILED":"Отбор не пройден"}.get(status, "Отбор не начат")
	var status_tint := success if status == "QUALIFIED" else (RED if status == "FAILED" else (orange if locked else MUTED))
	_community_text(ui, qualifier, status_text + (" · сезон %d" % int(q.get("season", 0)) if int(q.get("season", 0)) > 0 else "") + " · наград: %d" % int(s["qualification_titles"]), 14, status_tint, true)
	var progress_row := _community_flow(qualifier)
	for item in [["Матчи отбора", played, 5, orange], ["Победы", wins, 3, success]]:
		var progress_column := VBoxContainer.new()
		progress_column.custom_minimum_size.x = 145
		progress_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		progress_column.add_theme_constant_override("separation", 3)
		progress_row.add_child(progress_column)
		_community_progress(ui, progress_column, str(item[0]), int(item[1]), int(item[2]), item[3])
	var reason := ""
	if busy: reason = "Сначала заверши текущее занятие."
	elif joined.is_empty(): reason = "Вступи в одно из сообществ выше."
	elif elo < 1400: reason = "Не хватает %d ELO для допуска." % (1400 - elo)
	elif matches < 15: reason = "Осталось сыграть %d матчей FACEIT." % (15 - matches)
	elif locked: reason = "Отбор уже идёт: играй следующие матчи FACEIT."
	elif attempt_used: reason = "Попытка в этом сезоне уже использована."
	var enter := _community_button(ui, qualifier, "НАЧАТЬ ОТБОР" if not locked else "ОТБОР В ПРОЦЕССЕ", Callable(ui, "_enter_qualification"), true, not reason.is_empty(), reason)
	enter.name = "CommunityQualificationEnter"
	_community_text(ui, qualifier, reason if not reason.is_empty() else "Все условия выполнены. Можно начать отбор.", 14, Color("#ff9251") if not reason.is_empty() else success, true)
	var scout_until := QualificationIdentity.until(ui.career, "you", int(ui.career["day"]), q)
	if scout_until > 0:
		_community_text(ui, qualifier, "Личный приоритет скаутинга до дня %d. Обычные условия допуска действуют." % scout_until, 13, success, true)

	var own := _community_surface(lower, Color("#1b1b1b"), Color("#393939"), 250)
	_community_text(ui, own, "МОЁ СООБЩЕСТВО", 12, MUTED, true)
	if joined.is_empty():
		_community_text(ui, own, "Ты пока не участник", 22, WHITE, true)
		_community_text(ui, own, "Выбери одно из трёх сообществ. После вступления здесь появятся твой прогресс и игроки сообщества.", 14, MUTED)
		return
	_community_text(ui, own, joined, 23, WHITE, true)
	var progress: Dictionary = s["community_stats"].get(joined, {})
	var points := int(progress.get("points", 0))
	var rank := Rules.community_rank(points)
	var rank_text: String = {"CORE MEMBER":"Активист", "REGULAR":"Постоянный участник", "NEW MEMBER":"Новичок"}.get(rank, rank)
	_community_text(ui, own, rank_text + " · %d очков" % points, 18, success, true)
	_community_text(ui, own, "Победы: %d / %d матчей" % [int(progress.get("wins", 0)), int(progress.get("played", 0))], 14, MUTED)
	_community_text(ui, own, "Игроки сообщества", 17, WHITE, true)
	var shown := 0
	for person in World.ladder(ui.career):
		var id := str(person["id"])
		if id == "you" or Rules.community_for(id) != joined or Rules.is_blocked(ui.career, id): continue
		var profile: Button = ui._profile_button(id, "%s · %d ELO · %s" % [person["name"], person["elo"], ui._t(str(person.get("preferred_role", "")))], 30,120,"",true)
		profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		own.add_child(profile)
		shown += 1
		if shown >= 5: break
	if shown == 0:
		_community_text(ui, own, "Нет доступных профилей сообщества.", 14, MUTED)
	_community_button(ui, own, "ПОКИНУТЬ СООБЩЕСТВО", Callable(ui, "_join_community").bind(""), false, busy or locked, busy_reason)

const ProGame = preload("res://scripts/pro_game_skill.gd")

static func pro_game_panel(ui,parent: Control,development: Dictionary) -> void:
	var ru: bool=ui.ui_language=="ru"
	var value := ProGame.level(development)
	var card: VBoxContainer=ui._card(parent,"УРОВЕНЬ ПРО-ИГРЫ" if ru else "PRO PLAY LEVEL","",0)
	card.name="ProGameSkill"
	var heading: Label=ui._label("%.1f / 99 · %s"%[value,ProGame.label(value,ru)],17,GREEN,true)
	heading.name="ProGameLevel"
	heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card.add_child(heading)
	card.add_child(ui._progress(value,GREEN))
	var factors := HFlowContainer.new()
	factors.add_theme_constant_override("h_separation",10)
	card.add_child(factors)
	for tier in ["T3","T2","T1"]:
		var penalty := roundi((1.0-ProGame.multiplier(value,tier))*100.0)
		factors.add_child(ui._label("%s: −%d%%"%[tier,penalty] if penalty>0 else "%s: 0%%"%tier,12,RED if penalty>0 else GREEN,true))
	var hint: Label=ui._label("Адаптация к про-сцене. Растёт только после официальных карт, даже при поражении. Не меняет OVR или FACEIT. Проценты — штраф к боевой эффективности, не к рейтингу." if ru else "Professional adaptation. Grows only after official maps, even losses. Does not change OVR or FACEIT. Percentages are combat-power penalties, not rating penalties.",12,MUTED,false)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card.add_child(hint)

static func attribute_panel(ui, parent: Control, development: Dictionary) -> void:
	var current_day := maxi(1,int(ui.career.get("day",development.get("age_day",1))))
	var historical_day := current_day-30
	var current_state := Attributes.history_snapshot(development,current_day)
	var historical_state := Attributes.history_at(development,historical_day)
	if current_state.is_empty():
		return
	var ru: bool=ui.ui_language=="ru"
	var history_bar := HBoxContainer.new()
	history_bar.name="TrainingHistoryBar"
	history_bar.add_theme_constant_override("separation",10)
	history_bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(history_bar)
	var current_roots: Array[Control]=[]
	var historical_roots: Array[Control]=[]
	var history_button: Button = ui._button("30 ДНЕЙ НАЗАД" if ru else "30 DAYS AGO",Callable(ui,"_toggle_training_history").bind(history_bar,current_roots,historical_roots,historical_day),false)
	history_button.name="TrainingHistoryToggle"
	history_button.custom_minimum_size=Vector2(178,36)
	history_button.disabled=historical_state.is_empty()
	history_button.tooltip_text=("Показать точные характеристики на 30 игровых дней раньше." if ru else "Show the exact player attributes from 30 in-game days earlier.")
	history_bar.add_child(history_button)
	var history_hint: Label = ui._label("",12,MUTED,false)
	history_hint.name="TrainingHistoryHint"
	history_hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	history_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	history_bar.add_child(history_hint)
	if historical_state.is_empty():
		var rows: Variant=development.get("history_v1",[])
		var first_day := current_day
		if rows is Array and not rows.is_empty() and rows[0] is Dictionary:
			first_day=int(rows[0].get("day",current_day))
		var remaining := maxi(0,first_day+30-current_day)
		history_hint.text=("История накапливается с игрового дня %d · первый точный срез будет доступен через %d дн." if ru else "History is collecting from game day %d · the first exact snapshot will be available in %d days.")%[first_day,remaining]
	else:
		history_hint.text=("Текущие значения · день %d · доступен срез за день %d" if ru else "Current values · day %d · snapshot available for day %d")%[current_day,historical_day]
	var compact: bool=ui.page_scroll.size.x<860.0
	if compact:
		var views: Array[VBoxContainer]=RuntimeUI.workspace_tabs(ui,parent,"TrainingSkill",["Обзор","Механика","Игровой интеллект","Карты"] if ru else ["Overview","Mechanics","Game intelligence","Maps"])
		for index in range(views.size()):
			var current_root := VBoxContainer.new()
			current_root.name="TrainingSkillCurrent_%d"%index
			views[index].add_child(current_root)
			current_roots.append(current_root)
			_attribute_page(ui,current_root,current_state,index)
			if not historical_state.is_empty():
				var historical_root := VBoxContainer.new()
				historical_root.name="TrainingSkillHistory_%d"%index
				historical_root.visible=false
				views[index].add_child(historical_root)
				historical_roots.append(historical_root)
				_attribute_page(ui,historical_root,historical_state,index)
	else:
		var current_root := VBoxContainer.new()
		current_root.name="TrainingSkillCurrent"
		parent.add_child(current_root)
		current_roots.append(current_root)
		_attribute_page(ui,current_root,current_state,-1)
		if not historical_state.is_empty():
			var historical_root := VBoxContainer.new()
			historical_root.name="TrainingSkillHistory"
			historical_root.visible=false
			parent.add_child(historical_root)
			historical_roots.append(historical_root)
			_attribute_page(ui,historical_root,historical_state,-1)


static func _attribute_page(ui,parent: Control,state: Dictionary,group_index: int) -> void:
	if group_index<=0:
		_attribute_summary(ui,parent,state)
	if group_index<0:
		var grid := GridContainer.new()
		grid.columns=3
		grid.add_theme_constant_override("h_separation",15)
		grid.add_theme_constant_override("v_separation",10)
		parent.add_child(grid)
		for group in ["MECHANICS","GAME INTELLIGENCE","MAP KNOWLEDGE"]:
			_attribute_group(ui,grid,state,group)
	elif group_index>0:
		var group_name: String=["MECHANICS","GAME INTELLIGENCE","MAP KNOWLEDGE"][group_index-1]
		_attribute_group(ui,parent,state,group_name)


static func _attribute_summary(ui,parent: Control,state: Dictionary) -> void:
	var identity: VBoxContainer=ui._card(parent,"ХАРАКТЕРИСТИКИ ИГРОКА","Индивидуальное развитие и специализация",0)
	var description: Label=ui._label(ui._t("%.1f OVR · Age %d · Potential %.0f · Consistency %.0f")%[float(state["ovr"]),int(state["age"]),float(state["potential"]),float(state["consistency"])],15,GREEN,true)
	description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	identity.add_child(description)
	pro_game_panel(ui,identity,state)
	var growth: Label=ui._label("%s %.1f  ·  %s %d  ·  %s %.1f"%[ui._t("AGE CEILING"),float(state["age_ceiling"]),ui._t("PROJECTED PEAK AGE"),int(state["peak_age"]),ui._t("CAREER PEAK OVR"),float(state["peak_ovr"])],14,WHITE,true)
	growth.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	identity.add_child(growth)
	var workload: Label=ui._label("%s %d  ·  %s %.2f"%[ui._t("TRAINING SESSIONS"),int(state["training_sessions"]),ui._t("PRACTICE XP PER DAY"),float(state["training_pace"])],12,MUTED,false)
	workload.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	identity.add_child(workload)


static func _attribute_group(ui,parent: Control,state: Dictionary,group: String) -> void:
	var panel: VBoxContainer=ui._card(parent,group,"",0)
	panel.name="TrainingSkillGroup_"+group.replace(" ","_")
	var values: Dictionary=state["attributes"] if group in ["MECHANICS","GAME INTELLIGENCE"] else state["maps"]
	var keys: Array=Attributes.MECHANICS if group=="MECHANICS" else (Attributes.MENTAL if group=="GAME INTELLIGENCE" else Attributes.MAPS)
	for key in keys:
		var line := HBoxContainer.new()
		panel.add_child(line)
		var label: Label=ui._label(str(Attributes.LABELS.get(key,key)),12,WHITE,false)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.add_child(label)
		line.add_child(ui._label("%.1f"%float(values[key]),12,Color("#ffd27a") if str(ui.active_page)=="TRAINING" and not ui.faceit_workspace else GREEN,true))
		var meter: ProgressBar=ui._progress(float(values[key]),Color("#ff922f") if str(ui.active_page)=="TRAINING" and not ui.faceit_workspace else GREEN)
		meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		meter.custom_minimum_size.x=45
		line.add_child(meter)
		line.move_child(meter,1)


static func _friendship_stat(ui,parent: Control,caption: String,value: String,tint: Color) -> void:
	var tile := PanelContainer.new()
	tile.custom_minimum_size=Vector2(112,56)
	tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel",_connection_style(ui,Color("#111c28"),Color("#2b3b4b"),8,7))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",1)
	tile.add_child(stack)
	stack.add_child(ui._label(caption,10,MUTED,true))
	stack.add_child(ui._label(value,17,tint,true))
	parent.add_child(tile)

static func _friendship_progress_row(ui,parent: Control,caption: String,value: String,ratio: float,tint: Color) -> void:
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",3)
	var heading := HBoxContainer.new()
	var name_label: Label=ui._label(caption,10,MUTED,false)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(name_label)
	heading.add_child(ui._label(value,10,WHITE,true))
	stack.add_child(heading)
	var meter: ProgressBar=ui._progress(clampf(ratio,0.0,1.0)*100.0,tint)
	meter.custom_minimum_size=Vector2(0,6)
	meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	meter.show_percentage=false
	stack.add_child(meter)
	parent.add_child(stack)

static func friendship_history_panel(ui,parent: Control,id: String,current_teammate: bool = false) -> void:
	var state := Rules.social(ui.career)
	if not Rules.is_friend(ui.career,id):
		return
	var history := Dialogue.friendship(ui.career,state,id)
	var bond := Dialogue.bond(state,id)
	var ru: bool = ui.ui_language=="ru"
	var names := ["","Друг","Приятель","Близкий друг","Давний друг"] if ru else ["","Friend","Established friend","Close friend","Longtime friend"]
	var level := clampi(int(history.get("level",1)),1,4)
	var saved_team_friends: Variant = state.get("team_friends",[])
	var former_teammate: bool = not current_teammate and saved_team_friends is Array and id in saved_team_friends
	var title := ""
	if current_teammate:
		title = "ИСТОРИЯ КОМАНДНОЙ ДРУЖБЫ" if ru else "TEAMMATE HISTORY"
	elif former_teammate:
		title = "ИСТОРИЯ БЫВШИХ ТОВАРИЩЕЙ" if ru else "FORMER TEAMMATE HISTORY"
	else:
		title = "ИСТОРИЯ ДРУЖБЫ" if ru else "FRIENDSHIP HISTORY"
	var subtitle := "%s · %d %s · %d %s" % [names[level],int(history.get("days",0)),"дн." if ru else "days",int(history.get("matches",0)),"совместных матчей" if ru else "shared matches"]
	var panel: VBoxContainer=ui._card(parent,title,subtitle,0)
	panel.name="FriendshipChronicle_"+id
	panel.add_theme_constant_override("separation",9)

	var trust := clampi(int(bond.get("trust",40)),0,100)
	var chemistry := clampi(int(bond.get("chemistry",0)),0,100)
	var tension := clampi(int(bond.get("tension",0)),0,100)
	var bond_row := HFlowContainer.new()
	bond_row.add_theme_constant_override("h_separation",5)
	bond_row.add_theme_constant_override("v_separation",4)
	_connection_chip(ui,bond_row,("ДОВЕРИЕ %d" if ru else "TRUST %d") % trust,Color("#83d5b5") if trust>=50 else Color("#aeb8c6"))
	_connection_chip(ui,bond_row,("ХИМИЯ %d" if ru else "CHEMISTRY %d") % chemistry,Color("#8fc9ed"))
	_connection_chip(ui,bond_row,("НАПРЯЖЕНИЕ %d" if ru else "TENSION %d") % tension,Color("#e6a16c") if tension>=35 else Color("#aeb8c6"))
	_connection_chip(ui,bond_row,"СВЯЗЬ СТАБИЛЬНА" if ru and bool(history.get("active",false)) else ("ЕСТЬ НАПРЯЖЕНИЕ" if ru else ("RELATIONSHIP STABLE" if bool(history.get("active",false)) else "RELATIONSHIP STRAINED")),Color("#83d5b5") if bool(history.get("active",false)) else Color("#e6a16c"))
	panel.add_child(bond_row)

	var stats := GridContainer.new()
	stats.columns=2
	stats.add_theme_constant_override("h_separation",6)
	stats.add_theme_constant_override("v_separation",6)
	stats.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_friendship_stat(ui,stats,"ДНЕЙ ДРУЖБЫ" if ru else "FRIENDSHIP AGE",str(int(history.get("days",0))),Color("#e9c27b"))
	_friendship_stat(ui,stats,"СОВМЕСТНЫЕ МАТЧИ" if ru else "MATCHES TOGETHER",str(int(history.get("matches",0))),Color("#8fc9ed"))
	_friendship_stat(ui,stats,"ДНИ ОБЩЕНИЯ" if ru else "DAYS IN CONTACT",str(int(history.get("contact_days",0))),Color("#83d5b5"))
	_friendship_stat(ui,stats,"УРОВЕНЬ СВЯЗИ" if ru else "FRIENDSHIP LEVEL",str(level)+"/4",Color("#c1a8f3"))
	panel.add_child(stats)

	if level<4:
		var requirements_by_level: Array=[[7.0,5.0,3.0,50.0],[30.0,12.0,8.0,65.0],[90.0,25.0,15.0,75.0]]
		var requirements: Array=requirements_by_level[level-1]
		var days := int(history.get("days",0))
		var matches := int(history.get("matches",0))
		var contacts := int(history.get("contact_days",0))
		var age_progress := clampf(float(days)/requirements[0],0.0,1.0)
		var match_progress := clampf(float(matches)/requirements[1],0.0,1.0)
		var contact_progress := clampf(float(contacts)/requirements[2],0.0,1.0)
		var experience_progress := maxf(match_progress,contact_progress)
		var trust_progress := clampf(float(trust)/requirements[3],0.0,1.0)
		var progress := minf(age_progress,minf(experience_progress,trust_progress))
		var next_level_name: String = names[level+1]
		var progress_header := HBoxContainer.new()
		var progress_title: Label=ui._label(("ДО СЛЕДУЮЩЕГО УРОВНЯ · %s" if ru else "NEXT LEVEL · %s") % next_level_name.to_upper(),11,WHITE,true)
		progress_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		progress_header.add_child(progress_title)
		progress_header.add_child(ui._label("%d%%" % roundi(progress*100.0),12,GREEN,true))
		panel.add_child(progress_header)
		_friendship_progress_row(ui,panel,"Срок дружбы" if ru else "Friendship age","%d / %d дн." % [days,int(requirements[0])] if ru else "%d / %d days" % [days,int(requirements[0])],age_progress,Color("#e9c27b"))
		_friendship_progress_row(ui,panel,"Совместные матчи" if ru else "Shared matches","%d / %d" % [matches,int(requirements[1])],match_progress,Color("#8fc9ed"))
		_friendship_progress_row(ui,panel,"Дни общения" if ru else "Contact days","%d / %d" % [contacts,int(requirements[2])],contact_progress,Color("#83d5b5"))
		_friendship_progress_row(ui,panel,"Доверие" if ru else "Trust","%d / %d" % [trust,int(requirements[3])],trust_progress,Color("#c1a8f3"))
		panel.add_child(ui._label("Для повышения достаточно выполнить норму матчей ИЛИ дней общения." if ru else "Reach either the shared-match target OR the contact-day target; age and trust are also required.",10,MUTED,false))
	else:
		_connection_chip(ui,panel,"МАКСИМАЛЬНЫЙ УРОВЕНЬ" if ru else "MAXIMUM FRIENDSHIP LEVEL",Color("#e9c27b"))

	var events := Dialogue.friendship_timeline(state,id)
	var imported_team_history := false
	for saved_event in events:
		if saved_event is Dictionary and str(saved_event.get("key",""))=="TEAM_HISTORY_IMPORTED":
			imported_team_history=true
			break
	var spells: Array=history.get("team_spells",[])
	var valid_spells: Array=[]
	var total_team_days := 0
	var last_club := ""
	var current_day := int(ui.career.get("day",1))
	for spell in spells:
		if not spell is Dictionary:
			continue
		valid_spells.append(spell)
		var joined := int(spell.get("joined_day",current_day))
		var left := int(spell.get("left_day",-1))
		total_team_days+=maxi(0,(left if left>=0 else current_day)-joined)
		var club_name := str(spell.get("club",""))
		if not club_name.is_empty():
			last_club=club_name
	if not valid_spells.is_empty() or former_teammate:
		var team_card := PanelContainer.new()
		team_card.add_theme_stylebox_override("panel",_connection_style(ui,Color("#111c28"),Color("#344a58"),8,8))
		var team_body := VBoxContainer.new()
		team_body.add_theme_constant_override("separation",4)
		team_card.add_child(team_body)
		var team_header := HBoxContainer.new()
		var team_title: Label=ui._label("КОМАНДНАЯ ИСТОРИЯ" if ru else "ROSTER HISTORY",10,MUTED,true)
		team_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		team_header.add_child(team_title)
		var team_status_caption := ("СЕЙЧАС ВМЕСТЕ" if ru else "CURRENT TEAMMATES") if current_teammate else ("БЫВШИЕ ТОВАРИЩИ" if ru else "FORMER TEAMMATES")
		_connection_chip(ui,team_header,team_status_caption,Color("#83d5b5") if current_teammate else Color("#d6b27b"))
		team_body.add_child(team_header)
		var team_summary := "Периодов в составе: %d · Вместе: %d дн." % [valid_spells.size(),total_team_days] if ru else "%d roster spells · %d days together" % [valid_spells.size(),total_team_days]
		if imported_team_history:
			team_summary="Состав восстановлен из старого сохранения; точные даты до восстановления неизвестны." if ru else "Roster restored from an older save; exact dates before restoration are unknown."
		elif valid_spells.is_empty():
			team_summary="Были в одном составе; точные даты не сохранились." if ru else "Former teammates; exact dates were not retained."
		if not last_club.is_empty():
			team_summary+=" · "+last_club
		team_body.add_child(ui._label(team_summary,11,WHITE,false))
		panel.add_child(team_card)

	events.reverse()
	var event_section := VBoxContainer.new()
	event_section.add_theme_constant_override("separation",5)
	var event_header := HBoxContainer.new()
	var event_heading: Label=ui._label("ХРОНИКА ОТНОШЕНИЙ" if ru else "RELATIONSHIP TIMELINE",11,WHITE,true)
	event_heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	event_header.add_child(event_heading)
	event_header.add_child(ui._label(("СОБЫТИЯ · %d" if ru else "EVENTS · %d") % events.size(),10,MUTED,true))
	event_section.add_child(event_header)
	var shown := 0
	for event in events:
		if shown>=5:
			break
		if not event is Dictionary:
			continue
		var key := str(event.get("key",""))
		var event_title := ""
		var event_tint := Color("#8fc9ed")
		match key:
			"FRIEND_ADDED":
				event_title="Добавили друг друга в друзья" if ru else "Became FACEIT friends"
			"FRIENDSHIP_IMPORTED":
				event_title="История дружбы восстановлена из старого сохранения" if ru else "Friendship restored from an older save"
			"TEAM_JOINED":
				event_title="Попали в один состав" if ru else "Joined the same roster"
				event_tint=Color("#83d5b5")
			"TEAM_HISTORY_IMPORTED":
				event_title="История состава восстановлена из старого сохранения" if ru else "Roster history restored from an older save"
				event_tint=Color("#d6b27b")
			"TEAM_REJOINED":
				event_title="Снова стали товарищами по команде" if ru else "Rejoined the same roster"
				event_tint=Color("#83d5b5")
			"TEAM_LEFT":
				event_title="Разошлись по командам, сохранив дружбу" if ru else "Moved to different teams; friendship stayed"
				event_tint=Color("#e6a16c")
			"FIRST_MATCH":
				event_title="Первый совместный матч" if ru else "First match together"
			"FIRST_POSITIVE_CONTACT":
				event_title="Первый хороший разговор" if ru else "First positive conversation"
				event_tint=Color("#83d5b5")
			"CONTACTS_5","CONTACTS_10","CONTACTS_20","CONTACTS_40":
				event_title="Дней общения: %d" % int(event.get("count",0)) if ru else "%d days in contact" % int(event.get("count",0))
			"MATCHES_5","MATCHES_10","MATCHES_25","MATCHES_50","MATCHES_100":
				event_title="Совместных матчей: %d" % int(event.get("count",0)) if ru else "%d matches together" % int(event.get("count",0))
			"FRIENDSHIP_LEVEL_2","FRIENDSHIP_LEVEL_3","FRIENDSHIP_LEVEL_4":
				var milestone_level := int(event.get("level",int(key.get_slice("_",2))))
				event_title="Новый уровень дружбы: %s" % names[clampi(milestone_level,1,4)] if ru else "Friendship reached: %s" % names[clampi(milestone_level,1,4)]
				event_tint=Color("#e9c27b")
		if event_title.is_empty():
			continue
		var club := str(event.get("club",""))
		var day_text := "ДЕНЬ %d" % int(event.get("day",0)) if ru else "DAY %d" % int(event.get("day",0))
		var event_card := PanelContainer.new()
		var event_skin := _connection_style(ui,Color("#101a25"),Color("#2a3948"),7,6)
		event_skin.border_width_left=3
		event_skin.border_color=event_tint
		event_card.add_theme_stylebox_override("panel",event_skin)
		var event_row := HBoxContainer.new()
		event_row.add_theme_constant_override("separation",8)
		event_card.add_child(event_row)
		var day_badge := PanelContainer.new()
		day_badge.add_theme_stylebox_override("panel",_connection_style(ui,event_tint.darkened(0.82),event_tint.darkened(0.4),6,5))
		day_badge.add_child(ui._label(day_text,9,event_tint,true))
		event_row.add_child(day_badge)
		var event_copy := VBoxContainer.new()
		event_copy.add_theme_constant_override("separation",1)
		event_copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		event_row.add_child(event_copy)
		var event_label: Label=ui._label(event_title,11,WHITE,true)
		event_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		event_copy.add_child(event_label)
		if not club.is_empty() and key in ["TEAM_JOINED","TEAM_REJOINED","TEAM_LEFT"]:
			event_copy.add_child(ui._label(club,10,MUTED,false))
		event_section.add_child(event_card)
		shown+=1
	if shown==0:
		event_section.add_child(ui._label("История будет пополняться после матчей и общения." if ru else "History will grow as you play and stay in touch.",11,MUTED,false))
	elif events.size()>shown:
		event_section.add_child(ui._label("Ещё %d более ранних событий" % (events.size()-shown) if ru else "%d earlier events not shown" % (events.size()-shown),10,MUTED,false))
	panel.add_child(_link_divider())
	panel.add_child(event_section)

static func friendship_controls(ui,parent: Control,id: String) -> void:
	var ru: bool = ui.ui_language=="ru"
	if Rules.is_blocked(ui.career,id):
		var blocked_row := HFlowContainer.new()
		blocked_row.add_theme_constant_override("h_separation",7)
		parent.add_child(blocked_row)
		_connection_chip(ui,blocked_row,"ИГРОК ЗАБЛОКИРОВАН" if ru else "PLAYER BLOCKED",RED)
		var unblock: Button=ui._button("РАЗБЛОКИРОВАТЬ" if ru else "UNBLOCK",Callable(ui,"_set_npc_restriction").bind(id,"blocked",false),false)
		unblock.disabled=ui.match_busy or ui.activity_busy
		_connection_button(ui,unblock,Color("#83d5b5"),true)
		blocked_row.add_child(unblock)
		return

	if World.current_team_friend_ids(ui.career,"you").has(id):
		var teammate_row := HFlowContainer.new()
		teammate_row.add_theme_constant_override("h_separation",7)
		parent.add_child(teammate_row)
		_connection_chip(ui,teammate_row,"ТОВАРИЩ ПО КОМАНДЕ · ДРУГ FACEIT" if ru else "TEAMMATE · FACEIT FRIEND",GREEN)
		var muted := Rules.is_muted(ui.career,id)
		var mute_button: Button=ui._button(("РАЗМЬЮТИТЬ" if muted else "ЗАГЛУШИТЬ") if ru else ("UNMUTE" if muted else "MUTE"),Callable(ui,"_set_npc_restriction").bind(id,"muted",not muted),false)
		mute_button.disabled=ui.match_busy or ui.activity_busy
		_connection_button(ui,mute_button,Color("#83d5b5") if muted else Color("#8fc9ed"),muted)
		teammate_row.add_child(mute_button)
		var block_button: Button=ui._button("ЗАБЛОКИРОВАТЬ" if ru else "BLOCK",Callable(ui,"_set_npc_restriction").bind(id,"blocked",true),false)
		block_button.disabled=ui.match_busy or ui.activity_busy
		_connection_button(ui,block_button,RED)
		teammate_row.add_child(block_button)
		return

	var status := Rules.friend_status(ui.career,id)
	var reason := Rules.friend_request_reason(ui.career,id)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",7)
	row.add_theme_constant_override("v_separation",5)
	parent.add_child(row)
	if status=="FRIEND":
		var remove: Button=ui._button("УДАЛИТЬ ИЗ ДРУЗЕЙ" if ru else "REMOVE FRIEND",Callable(ui,"_set_friend").bind(id,false),false)
		remove.disabled=ui.match_busy or ui.activity_busy
		_connection_button(ui,remove,RED)
		row.add_child(remove)
		var block_button: Button=ui._button("ЗАБЛОКИРОВАТЬ" if ru else "BLOCK",Callable(ui,"_set_npc_restriction").bind(id,"blocked",true),false)
		block_button.disabled=ui.match_busy or ui.activity_busy
		_connection_button(ui,block_button,RED)
		row.add_child(block_button)
		var state := Rules.social(ui.career)
		var history := Dialogue.friendship(ui.career,state,id)
		var bond := Dialogue.bond(state,id)
		var level := clampi(int(history.get("level",1)),1,4)
		var names := ["","Друг","Приятель","Близкий друг","Давний друг"] if ru else ["","Friend","Established friend","Close friend","Longtime friend"]
		var status_row := HFlowContainer.new()
		status_row.add_theme_constant_override("h_separation",6)
		parent.add_child(status_row)
		_connection_chip(ui,status_row,names[level].to_upper(),GREEN if level>=3 and bool(history.get("active",false)) else Color("#aeb8c6"))
		_connection_chip(ui,status_row,("ДОВЕРИЕ %d/100" if ru else "TRUST %d/100") % int(bond.get("trust",40)),Color("#83d5b5"))
		_connection_chip(ui,status_row,("%d МАТЧЕЙ" if ru else "%d MATCHES") % int(history.get("matches",0)),Color("#8fc9ed"))
		return

	if status=="PENDING":
		_connection_chip(ui,row,"ОЖИДАЕМ ОТВЕТА" if ru else "AWAITING RESPONSE",Color("#d6b27b"))
		var cancel: Button=ui._button("ОТМЕНИТЬ ЗАПРОС" if ru else "CANCEL REQUEST",Callable(ui,"_cancel_friend_request").bind(id),false)
		cancel.disabled=ui.match_busy or ui.activity_busy
		_connection_button(ui,cancel,Color("#d6b27b"))
		row.add_child(cancel)
		return

	if status=="INCOMING":
		var accept: Button=ui._button("ПРИНЯТЬ ЗАПРОС В ДРУЗЬЯ" if ru else "ACCEPT FRIEND REQUEST",Callable(ui,"_respond_friend_request").bind(id,true),true)
		var eligibility := Rules.friend_accept_reason(ui.career,id)
		accept.disabled=ui.match_busy or ui.activity_busy or not eligibility.is_empty()
		accept.tooltip_text=ui._t(eligibility) if not eligibility.is_empty() else accept.text
		_connection_button(ui,accept,Color("#83d5b5"),true)
		row.add_child(accept)
		var decline: Button=ui._button("ОТКЛОНИТЬ" if ru else "DECLINE",Callable(ui,"_respond_friend_request").bind(id,false),false)
		decline.disabled=ui.match_busy or ui.activity_busy
		_connection_button(ui,decline,RED)
		row.add_child(decline)
		return

	var request: Button=ui._button("ОТПРАВИТЬ ЗАПРОС В ДРУЗЬЯ" if ru else "SEND FRIEND REQUEST",Callable(ui,"_set_friend").bind(id,true),true)
	request.disabled=ui.match_busy or ui.activity_busy or not reason.is_empty()
	_connection_button(ui,request,Color("#83d5b5"),true)
	row.add_child(request)
	if not reason.is_empty():
		var explanation: Label=ui._label(ui._t(reason),11,MUTED,false)
		explanation.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(explanation)
	var state := Rules.social(ui.career)
	var impression: Label=ui._label(Rules.impression_label(ui.career,id),12,GREEN if Rules.friend_interest(ui.career,id)>=0.35 else MUTED,false)
	impression.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(impression)
	var shared_record: Variant=state.get("shared_matches",{}).get(id,{})
	var played := int(shared_record.get("played",0)) if shared_record is Dictionary else 0
	var trust := int(Dialogue.bond(state,id).get("trust",40))
	parent.add_child(ui._label(("%s: %d · %s: %d/100" if ru else "%s: %d · %s: %d/100") % [("ИГРАЛИ ВМЕСТЕ" if ru else "GAMES TOGETHER"),played,("ДОВЕРИЕ" if ru else "TRUST"),trust],11,MUTED,false))
	if status in ["DECLINED","EXPIRED","CANCELLED","FRIENDSHIP ENDED"]:
		var status_text := status
		if ru:
			match status:
				"DECLINED": status_text="ОТКЛОНЁН"
				"EXPIRED": status_text="ИСТЁК"
				"CANCELLED": status_text="ОТМЕНЁН"
				"FRIENDSHIP ENDED": status_text="ДРУЖБА ПРЕКРАЩЕНА"
		parent.add_child(ui._label(("ПОСЛЕДНИЙ ЗАПРОС: " if ru else "LAST REQUEST: ")+status_text,10,MUTED,false))


static func sorted_friends(s: Dictionary) -> Array:
	var ids: Array = s["friends"].duplicate()
	ids.sort_custom(func(a, b) -> bool:
		var x := Dialogue.bond(s, str(a))
		var y := Dialogue.bond(s, str(b))
		if bool(x["favorite"]) != bool(y["favorite"]):
			return bool(x["favorite"])
		return int(x["trust"]) > int(y["trust"]))
	return ids


static func bond_panel(ui, card: Control, id: String) -> void:
	var s := Rules.social(ui.career)
	var value := Dialogue.bond(s, id)
	card.add_child(ui._label("%s · %s" % [ui._t(Dialogue.relationship(s, id)), ui._t(Dialogue.style(id))], 14, GREEN, true))
	for item in [["TRUST", "trust"], ["CHEMISTRY", "chemistry"], ["TENSION", "tension"]]:
		card.add_child(ui._label("%s: %d / 100" % [ui._t(item[0]), int(value[item[1]])], 12, WHITE, true))
		card.add_child(ui._progress(float(value[item[1]]), RED if item[1] == "tension" else GREEN))
	var traits := Dialogue.traits(id)
	card.add_child(ui._label("%s: %d · %s: %d · %s: %d" % [ui._t("PATIENCE"), int(traits["patience"]), ui._t("SOCIABILITY"), int(traits["sociability"]), ui._t("AMBITION"), int(traits["ambition"])], 11, MUTED, false))
	card.add_child(ui._button("ОТКРЕПИТЬ ДРУГА" if bool(value["favorite"]) else "ЗАКРЕПИТЬ ДРУГА", Callable(ui, "_favorite_friend").bind(id), false))


static func conversation(ui, parent: Control) -> void:
	var s := Rules.social(ui.career)
	var id: String = ui.social_contact_id
	if not Rules.is_friend(ui.career, id):
		id = ""
	var card: VBoxContainer = ui._card(parent, "СООБЩЕНИЯ", "ЛИЧНЫЕ РЕАКЦИИ / ПАМЯТЬ О ДРУЗЬЯХ", 0)
	if not id.is_empty():
		var p := World.profile(ui.career, id)
		if not p.is_empty():
			card.add_child(ui._button("ВСЕ СООБЩЕНИЯ", Callable(ui, "_clear_social_contact"), false))
			card.add_child(ui._nickname_button(id,str(p["name"]),22,WHITE,true))
			bond_panel(ui, card, id)
			var buttons := HFlowContainer.new()
			card.add_child(buttons)
			for action in Dialogue.ACTIONS:
				var button: Button = ui._button(ui._t(action), Callable(ui, "_social_action").bind(id, action), action == "CHECKIN")
				button.disabled = ui.match_busy or ui.activity_busy or not Dialogue.can_contact(ui.career, s, id) or Rules.presence(ui.career,id,ui.party_ids) not in ["ONLINE","PARTY","QUEUED FOR FACEIT"]
				buttons.add_child(button)
			card.add_child(ui._label("Одно действие в переписке за игровой час.", 11, MUTED, false))
			if Accounts.encountered(ui.career, id):
				account_inquiry(ui, card, id, true)
	var count := 0
	for msg in s["dialogue_feed"]:
		if not id.is_empty() and msg["id"] != id:
			continue
		if msg["id"] in s["blocked"] or msg["id"] in s["muted"]:
			continue
		var p := World.profile(ui.career, str(msg["id"]))
		if p.is_empty():
			continue
		var row := VBoxContainer.new()
		card.add_child(row)
		var heading := "%s · %s · D%d %02d:%02d" % [p["name"], ui._t(str(msg["source"])), floori(float(msg["minute"]) / 1440.0) + 1, floori(float(int(msg["minute"]) % 1440) / 60.0), int(msg["minute"]) % 60]
		row.add_child(ui._label(heading, 12, GREEN, true))
		var body: Label = ui._label(Dialogue.message_text(msg,ui.ui_language), 14, WHITE, false)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(body)
		count += 1
		if count >= 12:
			break
	if count == 0:
		card.add_child(ui._label("Сообщений пока нет. Выбери друга, чтобы начать переписку.", 12, MUTED, false))

static func condition_card(ui, parent: Control, profile: Dictionary, editable: bool) -> void:
	var state := Form.ensure(profile)
	var card: VBoxContainer = ui._card(parent,"ТЕКУЩЕЕ СОСТОЯНИЕ","ВРЕМЕННОЕ СОСТОЯНИЕ / ПОСТОЯННЫЙ OVR НЕ МЕНЯЕТСЯ",0)
	var base := float(profile.get("skill",34.0))
	var effective := Form.effective_ovr(base,state)
	var modifier := Form.modifier(state)
	var medical := Injuries.describe(profile,int(ui.career.get("day",1)),ui.ui_language=="ru")
	if not medical.is_empty():
		var injury_label: Label = ui._label(medical,14,RED,true)
		injury_label.name = "ConditionInjuryStatus"
		injury_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(injury_label)
	var training_view: bool=str(ui.active_page)=="TRAINING" and not ui.faceit_workspace
	if training_view:
		card.add_theme_constant_override("separation",9)
		var status: Label=ui._label(ui._t(Form.label(state)),14,GREEN if modifier>=0.0 else RED,true)
		card.add_child(status)
		var readings := HFlowContainer.new()
		readings.add_theme_constant_override("h_separation",8)
		readings.add_theme_constant_override("v_separation",6)
		card.add_child(readings)
		var ru: bool=ui.ui_language=="ru"
		for item in [[("БАЗОВЫЙ OVR" if ru else "BASE OVR"),"%.1f"%base,Color("#ff922f")],[("ГОТОВНОСТЬ" if ru else "READINESS"),"%.1f"%effective,Color("#b39aff")],[("ВЛИЯНИЕ ФОРМЫ" if ru else "FORM EFFECT"),"%+.1f"%modifier,GREEN if modifier>=0.0 else RED]]:
			var tile: VBoxContainer=ui._card(readings,"","",0)
			tile.add_theme_constant_override("separation",3)
			var padding := tile.get_parent() as MarginContainer
			padding.add_theme_constant_override("margin_top",5)
			padding.add_theme_constant_override("margin_bottom",5)
			padding.add_theme_constant_override("margin_left",8)
			padding.add_theme_constant_override("margin_right",8)
			tile.add_child(ui._label(str(item[0]),11,MUTED,true))
			tile.add_child(ui._label(str(item[1]),24,item[2],true))
	else:
		card.add_child(ui._label(ui._t("%s · %.1f OVR / %.1f readiness · %+.1f power") % [ui._t(Form.label(state)),base,effective,modifier],16,GREEN if modifier>=0.0 else RED,true))
	for key in ["form","fatigue","confidence"]:
		var row := HBoxContainer.new()
		card.add_child(row)
		var condition_labels := {"form":"ФОРМА","fatigue":"УСТАЛОСТЬ","confidence":"УВЕРЕННОСТЬ"}
		var heading: Label = ui._label(str(condition_labels.get(key,str(key).to_upper())),12,WHITE,true)
		heading.custom_minimum_size.x = 115
		row.add_child(heading)
		var color := RED if (key=="fatigue" and float(state[key])>55.0) or (key!="fatigue" and float(state[key])<40.0) else GREEN
		var bar: ProgressBar = ui._progress(float(state[key]),color)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(bar)
		row.add_child(ui._label("%.1f / 100" % float(state[key]),12,MUTED,true))
	if editable:
		card.add_child(ui._label("Матчи и тренировки накапливают усталость. Отдых снижает её на 8 пунктов, восемь часов сна — на 48. При усталости 60 матчмейкинг и тренировки недоступны.",12,MUTED,false))
		var rest: Button = ui._button("ОТДЫХ 60 МИН",Callable(ui,"_calendar_rest"),true)
		rest.disabled = ui.match_busy or ui.activity_busy or not ui._calendar_reason("REST").is_empty()
		card.add_child(rest)
		var history: Array = state["history"]
		if not history.is_empty():
			var recent := PackedStringArray()
			for i in range(maxi(0,history.size()-7),history.size()):
				recent.append(str(roundi(float(history[i]["form"]))))
			card.add_child(ui._label("НЕДАВНЯЯ ФОРМА  ·  "+"  /  ".join(recent),12,WHITE,true))


static func accounts(ui, parent: Control) -> void:
	var state := Accounts.state(ui.career)
	var card: VBoxContainer = ui._card(parent, "АККАУНТЫ FACEIT", "УПРАВЛЕНИЕ АККАУНТАМИ", 0)
	card.add_child(ui._label(ui._t("ACTIVE") + ": " + Accounts.nickname(ui.career), 16, GREEN, true))
	card.add_child(ui._label("Навыки и карьера общие. ELO, друзья и история матчей у каждого аккаунта отдельные.", 12, MUTED, false))
	for id in state["own"]:
		var account: Dictionary = state["own"][id]
		var row := HFlowContainer.new()
		card.add_child(row)
		row.add_child(ui._label(ui._t("%s · %s · %d ELO · %d matches") % [str(account["name"]), ui._t("MAIN ACCOUNT" if id == "main" else "ALT ACCOUNT"), int(Accounts.value(ui.career, id, "elo", 650)), int(Accounts.value(ui.career, id, "matches", 0))], 13, WHITE, true))
		var active: bool = id == state["active"]
		var button: Button = ui._button("АКТИВЕН" if active else "СМЕНИТЬ АККАУНТ", Callable(ui, "_account_action").bind("switch", id), false)
		button.disabled = active or ui.match_busy or ui.activity_busy or ui.room_open
		row.add_child(button)
	var can_rename := Accounts.active_id(ui.career) == "main" and int(ui.career["matches"]) == 0
	if Accounts.free_slots(ui.career)>0 or can_rename:
		var entry := LineEdit.new()
		entry.placeholder_text = ui._t("FACEIT nickname")
		entry.max_length = 20
		card.add_child(entry)
		var actions := HFlowContainer.new()
		card.add_child(actions)
		if Accounts.free_slots(ui.career)>0:
			var create: Button = ui._button("СОЗДАТЬ АККАУНТ · $100", func(): ui._account_action("create", entry.text), true)
			create.disabled = ui.match_busy or ui.activity_busy or ui.room_open or not Accounts.can_afford_registration(ui.career)
			actions.add_child(create)
		if can_rename:
			var rename: Button = ui._button("ЗАДАТЬ НИКНЕЙМ ОСНОВНОГО АККАУНТА", func(): ui._account_action("rename", entry.text), false)
			rename.disabled = ui.match_busy or ui.activity_busy or ui.room_open
			actions.add_child(rename)
	if not ui.social_notice.is_empty():
		card.add_child(ui._label(ui.social_notice, 12, MUTED, false))

# Account control changes are a separate hypothesis from owning a smurf.
static func boost_inquiry(ui,parent: Control,id: String) -> void:
	var profile:=World.profile(ui.career,id)
	var uid:=BoostEvidence.account_uid(ui.career,profile)
	if uid.is_empty(): return
	var day:=int(ui.career.get("day",1))
	var ru: bool=ui.ui_language=="ru"
	var card: VBoxContainer=ui._card(parent,"ЧАСТНЫЙ РАЗГОВОР" if ru else "PRIVATE CONVERSATION","Только мнение знакомого, не доказательство" if ru else "A contact's opinion, not proof",0)
	card.name="BoostSuspicion"
	# Choose a real contact; do not reveal which NPC holds private evidence
	# before the player actually asks them.
	var picker:=OptionButton.new()
	picker.name="BoostRumorContact"
	picker.clip_text=true
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var social:=Rules.social(ui.career)
	var friends: Array=social.get("friends",[])
	for friend in friends:
		if not friend is String or friend==id or friend in social.get("blocked",[]) or friend in social.get("muted",[]): continue
		var contact:=Rules.contact_profile(ui.career,friend)
		if contact.is_empty(): continue
		picker.add_item(str(contact.get("name",friend)))
		picker.set_item_metadata(picker.item_count-1,friend)
	if picker.item_count>0:
		card.add_child(picker)
		var request := func():
			if picker.selected>=0: ui.call("_ask_boost_contact",id,str(picker.get_item_metadata(picker.selected)))
		var ask: Button=ui._button("Спросить знакомого" if ru else "Ask a contact",request,false)
		ask.name="BoostRumorAsk"
		ask.disabled=ui.match_busy or ui.activity_busy
		card.add_child(ask)
	else:
		var empty: Label=ui._label("Нет доступных знакомых для разговора." if ru else "No available contacts to ask.",12,MUTED,false)
		empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		card.add_child(empty)
	var notice: Dictionary=ui.get_meta("boost_contact_notice",{})
	if notice.get("uid")==uid and int(notice.get("day",0))==day:
		var message: Label=ui._label(str(notice.get("text","")),12,MUTED,false)
		message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		card.add_child(message)

static func account_inquiry(ui, parent: Control, id: String, direct: bool) -> void:
	# Do not present the old hidden-owner shortlist or guessed confidence as
	# evidence. Preserve its saved rows until stage 5/6 migration is defined.
	var recognition=load("res://scripts/identity_recognition_ui.gd")
	recognition.build(ui,parent,World.profile(ui.career,id),id)
	if Accounts.encountered(ui.career,id): boost_inquiry(ui,parent,id)
	if not direct and Rules.is_friend(ui.career,id):
		parent.add_child(ui._button("НАПИСАТЬ",Callable(ui,"_open_social_contact").bind(id),true))
	elif not direct and Accounts.encountered(ui.career,id) and not Rules.is_blocked(ui.career,id):
		friendship_controls(ui,parent,id)

static func report_panel(ui, parent: Control, id: String) -> void:
	var card: VBoxContainer = ui._card(parent, "ПОЖАЛОВАТЬСЯ НА ИГРОКА", "Жалобы рассматриваются. Одних подозрений недостаточно.", 0)
	var picker := OptionButton.new()
	picker.name = "FaceitReportReason"
	for reason in Moderation.REASONS:
		picker.add_item(ui._t(reason))
	card.add_child(picker)
	var available := false
	for index in range(Moderation.REASONS.size()):
		var reason: String = Moderation.REASONS[index]
		if not Moderation.can_report(ui.career, id, reason):
			picker.set_item_disabled(index, true)
		elif not available:
			picker.select(index)
			available = true
	var submit: Button = ui._button("ОТПРАВИТЬ ЖАЛОБУ", func(): ui._submit_faceit_report(id, Moderation.REASONS[picker.selected]), false)
	submit.name = "FaceitReportSubmit"
	submit.disabled = ui.match_busy or ui.activity_busy or not available
	picker.item_selected.connect(func(index: int): submit.disabled = ui.match_busy or ui.activity_busy or not Moderation.can_report(ui.career, id, Moderation.REASONS[index]))
	card.add_child(submit)
	if not available:
		card.add_child(ui._label("Жалоба недоступна: нужен недавний матч или действует период ожидания.", 11, MUTED, false))
	for item in Moderation.personal_cases(ui.career):
		if item["target"] == id and bool(item["outgoing"]):
			card.add_child(ui._label("#%d · %s · %s" % [int(item["number"]), ui._t(str(item["reason"])), ui._t(str(item["status"]))], 12, MUTED, false))
			if int(item.get("elo_refund", 0)) > 0:
				card.add_child(ui._label(("+%d ELO возвращено" if ui.ui_language=="ru" else "+%d ELO refunded") % int(item["elo_refund"]), 13, GREEN, true))

static func moderation_center(ui, parent: Control) -> void:
	preload("res://scripts/faceit_reports_ui.gd").build(ui,parent)

static func _rival_remark(ui, kind: String) -> String:
	var ru: bool = ui.ui_language=="ru"
	match kind:
		Special.REMARK: return Special.remark(str(ui.ui_language))
		"REVENGE": return "Ладно, реванш за тобой. Увидимся в следующей катке." if ru else "Alright, you got your revenge. See you next match."
		"RESPECT": return "Хорошо стрелял. В следующий раз будет сложнее." if ru else "Nice shots. Next time won't be so easy."
		"TEASE": return "Опять попались друг другу? Придётся тебе ещё потренироваться." if ru else "You again? Looks like you need more practice."
		"FAMILIAR": return "Снова знакомые лица. Увидимся ещё." if ru else "Familiar faces again. See you around."
		_: return ""

static func _rival_status_text(ui, s: Dictionary, id: String) -> String:
	var status := Memories.rivalry_status(s,id,int(ui.career["day"]))
	var ru: bool = ui.ui_language=="ru"
	var labels := {"ENCOUNTER":"Знакомый соперник" if ru else "Familiar opponent","RIVAL":"Соперник" if ru else "Rival","RESPECT":"Уважительное соперничество" if ru else "Respectful rivalry","TENSE":"Напряжённые отношения" if ru else "Tense rivalry","FRIEND":"Друг и соперник" if ru else "Friend & rival","DORMANT":"Давно не встречались" if ru else "Inactive rivalry","BLOCKED":"Заблокирован" if ru else "Blocked"}
	return str(labels.get(status,status))

static func _rival_card(ui, parent: Control, s: Dictionary, id: String, r: Dictionary) -> void:
	var ru: bool = ui.ui_language=="ru"
	var card: VBoxContainer = ui._card(parent,"ЛИЧНОЕ СОПЕРНИЧЕСТВО" if ru else "HEAD TO HEAD",_rival_status_text(ui,s,id),0)
	card.name = "RivalHistory"
	var played := int(r.get("played",0))
	var wins := clampi(int(r.get("wins",0)),0,played)
	var metrics := HFlowContainer.new()
	metrics.add_theme_constant_override("h_separation",6)
	card.add_child(metrics)
	_rival_metric(ui,metrics,"Матчи" if ru else "Matches",str(played),WHITE)
	_rival_metric(ui,metrics,"Победы" if ru else "Wins",str(wins),GREEN)
	_rival_metric(ui,metrics,"Поражения" if ru else "Losses",str(played-wins),RED)
	var tracked := int(r.get("tracked",0))
	_rival_metric(ui,metrics,"Личные K/D" if ru else "Direct K/D","%d / %d"%[int(r.get("kills",0)),int(r.get("deaths",0))] if tracked>0 else "—",Portal.ORANGE)
	card.add_child(ui._label(("Личная статистика: %d из %d карт" if ru else "Direct stats: %d of %d maps") % [tracked,played],12,MUTED,false))
	var thread := Memories.array(Memories.dictionary(s.get("dm_threads")).get(id))
	card.add_child(ui._label(("Сообщений в истории: %d" if ru else "Retained messages: %d") % thread.size(),12,MUTED,false))
	if not thread.is_empty():
		var chat: Button = ui._button("ПЕРЕПИСКА" if ru else "OPEN CHAT",Callable(ui,"_open_social_contact").bind(id),false)
		chat.disabled = not Rules.can_message(ui.career,id)
		card.add_child(chat)
	var recent:=Memories.array(r.get("recent"))
	if not recent.is_empty():
		card.add_child(ui._label(("История встреч · %d" if ru else "Encounter history · %d")%recent.size(),12,MUTED,true))
		var pager:=VirtualHistory.new()
		pager.name="RivalEncounterHistory"
		card.add_child(pager)
		pager.setup(recent.size(),6,_rival_history_page.bind(ui,s,id,recent,recent.size(),ru))

static func _rival_history_page(history_parent: VBoxContainer,first: int,last: int,ui,s: Dictionary,id: String,recent: Array,count: int,ru: bool) -> void:
	for offset in range(first,last):
		var index:=count-1-offset
		if index<0 or index>=recent.size() or not recent[index] is Dictionary: continue
		var entry: Dictionary=recent[index]
		var match_row := VBoxContainer.new()
		match_row.add_theme_constant_override("separation",1)
		history_parent.add_child(match_row)
		var line := ("День %d" if ru else "Day %d")%int(entry.get("day",0))+" · "+str(entry.get("map",""))+" · "+(("ПОБЕДА" if ru else "WIN") if bool(entry.get("won",false)) else ("ПОРАЖЕНИЕ" if ru else "LOSS"))+" · "+str(entry.get("score",""))
		if bool(entry.get("known",false)): line += " · %d/%d"%[int(entry.get("kills",0)),int(entry.get("deaths",0))]
		var label: Label = ui._label(line,12,GREEN if bool(entry.get("won",false)) else RED,false)
		match_row.add_child(label)
		if entry.has("remark") and not id in s.get("blocked",[]) and not id in s.get("muted",[]):
			var quote: Label = ui._label(_rival_remark(ui,str(entry["remark"])),12,MUTED,false)
			quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			match_row.add_child(quote)

static func _rival_metric(ui,parent: Control,title: String,value: String,tint: Color) -> void:
	var tile := PanelContainer.new()
	tile.custom_minimum_size.x = 94
	tile.add_theme_stylebox_override("panel",RuntimeUI.surface(Color("#1c2d42") if ui.faceit_workspace else Color("#1b2836"),Color("#35516e") if ui.faceit_workspace else Color("#2b3c4d"),5))
	parent.add_child(tile)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",0)
	tile.add_child(col)
	var caption: Label = ui._label(title,12,MUTED,false)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(caption)
	var number: Label = ui._label(value,19,tint,true)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(number)

static func _rival_list(ui,s: Dictionary, parent: Control = null) -> void:
	if parent==null: parent=ui.page_container
	var ru: bool = ui.ui_language=="ru"
	var card: VBoxContainer = ui._card(parent,"ЛИЧНЫЕ СОПЕРНИКИ" if ru else "PERSONAL RIVALS","",0)
	card.name = "PersonalRivals"
	var desc: Label = ui._label("После трёх очных матчей здесь появятся знакомые противники. Список не влияет на подбор игроков." if ru else "Opponents appear after three head-to-head matches. This list does not influence matchmaking.",12,MUTED,false)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(desc)
	var rows: Array = []
	for raw in Memories.dictionary(s.get("rivals")):
		var id := str(raw)
		var r := Memories.dictionary(s["rivals"][id])
		if int(r.get("played",0))>=3: rows.append({"id":id,"record":r})
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var ar: Dictionary = a["record"]
		var br: Dictionary = b["record"]
		var ap := int(ar.get("played",0))
		var bp := int(br.get("played",0))
		if ap != bp: return ap>bp
		return str(a["id"])<str(b["id"]))
	# Count opponents, not global matches: one match can include multiple rivals.
	var leading := 0
	var trailing := 0
	for entry in rows:
		var record: Dictionary = entry["record"]
		var played := int(record.get("played",0))
		var wins := clampi(int(record.get("wins",0)),0,played)
		if wins>played-wins: leading+=1
		elif wins<played-wins: trailing+=1
	var overview := HFlowContainer.new()
	overview.add_theme_constant_override("h_separation",8)
	overview.add_theme_constant_override("v_separation",4)
	card.add_child(overview)
	_rival_metric(ui,overview,"Соперников",str(rows.size()),Portal.ORANGE)
	_rival_metric(ui,overview,"Ведёте по победам",str(leading),Color("#65db9a"))
	_rival_metric(ui,overview,"Равный счёт",str(rows.size()-leading-trailing),WHITE)
	_rival_metric(ui,overview,"Уступаете",str(trailing),Color("#ff737b"))
	var toolbar := HFlowContainer.new()
	toolbar.add_theme_constant_override("h_separation",8)
	card.add_child(toolbar)
	var find: Button = ui._button("НАЙТИ ИГРОКОВ",Callable(ui,"_show_page").bind("LADDER"),false)
	find.custom_minimum_size.y = 30
	toolbar.add_child(find)
	var back: Button = ui._button("НАЗАД В FACEIT",Callable(ui,"_faceit_open_play"),false)
	back.name = "FaceitSocialBack"
	back.disabled = ui.match_busy or ui.activity_busy
	back.custom_minimum_size.y = 30
	toolbar.add_child(back)
	if rows.is_empty():
		card.add_child(ui._label("Пока нет постоянных соперников." if ru else "No regular rivals yet.",14,MUTED,false))
		return
	var list := VBoxContainer.new()
	list.name = "RivalList"
	list.add_theme_constant_override("separation",4)
	card.add_child(list)
	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(nav)
	var prev := Button.new()
	prev.text = "‹"
	prev.custom_minimum_size = Vector2(36,28)
	prev.name = "RivalPrevious"
	nav.add_child(prev)
	var counter: Label = ui._label("",12,MUTED,true)
	counter.name = "RivalPageCounter"
	nav.add_child(counter)
	var next := Button.new()
	next.text = "›"
	next.custom_minimum_size = Vector2(36,28)
	next.name = "RivalNext"
	nav.add_child(next)
	# Only build one visible page of avatar/profile controls. No lost records.
	var page_size := 6 if ui.get_viewport_rect().size.y<820.0 else 8
	var pages := maxi(1,ceili(float(rows.size())/float(page_size)))
	var page := clampi(int(ui.get_meta("rival_list_page_"+Accounts.active_id(ui.career),0)),0,pages-1)
	var show_page := func(index: int):
		index = clampi(index,0,pages-1)
		ui.set_meta("rival_list_page_"+Accounts.active_id(ui.career),index)
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		for entry in rows.slice(index*page_size,(index+1)*page_size):
			_rival_row(ui,list,s,entry)
		RuntimeUI.stabilize_layout(list)
		prev.disabled = index==0
		next.disabled = index==pages-1
		counter.text = "%d / %d" % [index+1,pages]
		nav.set_meta("page",index)
		nav.visible = pages>1
		ui.page_scroll.queue_sort.call_deferred()
	prev.pressed.connect(func(): show_page.call(int(nav.get_meta("page",0))-1))
	next.pressed.connect(func(): show_page.call(int(nav.get_meta("page",0))+1))
	show_page.call(page)

# Keep each metric together when the workspace becomes narrower.
static func _rival_column(ui, parent: Control, title: String, width: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = width
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation",2)
	parent.add_child(col)
	col.add_child(ui._label(title,11,MUTED,true))
	return col

static func _rival_row(ui,parent: Control,s: Dictionary,entry: Dictionary) -> void:
	var id := str(entry["id"])
	var r: Dictionary = entry["record"]
	var p := World.profile(ui.career,id)
	var nickname := str(p.get("name",r.get("name",id)))
	var played := maxi(0,int(r.get("played",0)))
	var wins := clampi(int(r.get("wins",0)),0,played)
	var losses := played-wins
	var tracked := clampi(int(r.get("tracked",0)),0,played)
	var status_key := Memories.rivalry_status(s,id,int(ui.career.get("day",1)))
	var status_tint := Portal.ORANGE
	match status_key:
		"TENSE": status_tint = Color("#ff737b")
		"FRIEND", "RESPECT": status_tint = Color("#65db9a")
		"DORMANT", "BLOCKED": status_tint = MUTED
	var surface := PanelContainer.new()
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#211d1b")
	skin.border_color = status_tint.darkened(0.52)
	skin.set_border_width_all(1)
	skin.border_width_left = 3
	skin.set_corner_radius_all(8)
	skin.content_margin_left = 12
	skin.content_margin_right = 12
	skin.content_margin_top = 8
	skin.content_margin_bottom = 8
	surface.add_theme_stylebox_override("panel",skin)
	parent.add_child(surface)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",16)
	row.add_theme_constant_override("v_separation",8)
	surface.add_child(row)
	var identity := _rival_column(ui,row,"СОПЕРНИК",220)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if p.is_empty():
		var missing := HBoxContainer.new()
		identity.add_child(missing)
		missing.add_child(Art.view(Art.account_avatar(ui.career,id),Vector2(46,46)))
		var caption: Label = ui._label(nickname,15,WHITE,true)
		caption.custom_minimum_size.x = 145
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.tooltip_text = nickname
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		missing.add_child(caption)
	else:
		var button: Button = ui._profile_button(id,nickname,56,220,"RIVAL",true)
		button.name = "RivalProfile_"+id
		button.custom_minimum_size.y = 52
		button.add_theme_font_size_override("font_size",15)
		identity.add_child(button)
	var rating := _rival_column(ui,row,"FACEIT · ELO",136)
	var elo := int(p.get("elo",0))
	if elo>0:
		var rank_row := HBoxContainer.new()
		rank_row.add_theme_constant_override("separation",7)
		rating.add_child(rank_row)
		rank_row.add_child(RivalLevelBadge.make(elo,true,36.0))
		var values := VBoxContainer.new()
		values.add_theme_constant_override("separation",0)
		rank_row.add_child(values)
		var number: Label = ui._label(str(elo),20,WHITE,true)
		number.name = "RivalElo"
		values.add_child(number)
		var own_elo := int(ui.career.get("elo",0))
		if own_elo>0:
			var diff := elo-own_elo
			var delta: Label = ui._label(("%+d" % diff) if diff!=0 else "0",12,Portal.ORANGE if diff>0 else MUTED,true)
			delta.tooltip_text = "Разница ELO с вашим текущим аккаунтом"
			values.add_child(delta)
	else:
		rating.add_child(ui._label("—",20,MUTED,true))
		rating.add_child(ui._label("Нет данных",11,MUTED,false))
	var record := _rival_column(ui,row,"ОЧНЫЕ МАТЧИ · %d"%played,145)
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation",6)
	record.add_child(result)
	result.add_child(ui._label("%d В"%wins,17,Color("#65db9a"),true))
	result.add_child(ui._label("/",14,MUTED,false))
	result.add_child(ui._label("%d П"%losses,17,Color("#ff737b"),true))
	var winrate := roundi(100.0*float(wins)/float(maxi(1,played)))
	record.add_child(ui._label("%d%% побед"%winrate,12,Color("#65db9a") if wins>losses else (Color("#ff737b") if wins<losses else WHITE),true))
	var kd := _rival_column(ui,row,"ЛИЧНЫЕ K/D",112)
	var kills := maxi(0,int(r.get("kills",0)))
	var deaths := maxi(0,int(r.get("deaths",0)))
	kd.add_child(ui._label("%d / %d"%[kills,deaths] if tracked>0 else "—",17,WHITE if tracked>0 else MUTED,true))
	var coverage: Label = ui._label("%d из %d карт"%[tracked,played] if tracked>0 else "Нет статистики",11,MUTED,false)
	coverage.tooltip_text = "Убийства и смерти только против этого соперника"
	kd.add_child(coverage)
	var form := _rival_column(ui,row,"ПОСЛЕДНИЕ ВСТРЕЧИ",142)
	var recent := Memories.array(r.get("recent"))
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation",3)
	form.add_child(chips)
	for raw in recent.slice(maxi(0,recent.size()-5)):
		if not raw is Dictionary or not raw.has("won"): continue
		var won := bool(raw.get("won",false))
		var chip := PanelContainer.new()
		chip.custom_minimum_size = Vector2(23,23)
		var chip_skin := StyleBoxFlat.new()
		chip_skin.bg_color = Color("#19392b") if won else Color("#45242b")
		chip_skin.set_corner_radius_all(4)
		chip.add_theme_stylebox_override("panel",chip_skin)
		chip.tooltip_text = ("Победа" if won else "Поражение")+" · "+str(raw.get("map",""))+" · "+str(raw.get("score",""))
		chips.add_child(chip)
		var letter: Label = ui._label("В" if won else "П",12,Color("#76e6a8") if won else Color("#ff8990"),true)
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip.add_child(letter)
	if chips.get_child_count()==0: chips.add_child(ui._label("Нет истории",12,MUTED,false))
	var last_day := int(r.get("last_day",0))
	form.add_child(ui._label("Последняя: день %d"%last_day if last_day>0 else "Дата неизвестна",11,MUTED,false))
	var relation := _rival_column(ui,row,"ОТНОШЕНИЯ",190)
	relation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var status: Label = ui._label(_rival_status_text(ui,s,id),13,status_tint,true)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.tooltip_text = status.text
	relation.add_child(status)
	if not p.is_empty():
		relation.add_child(ui._label("Нажмите на ник для истории",11,MUTED,false))
