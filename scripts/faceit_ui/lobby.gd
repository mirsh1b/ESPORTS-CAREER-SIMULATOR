extends "res://scripts/faceit_ui/kit.gd"

const Friendships = preload("res://scripts/faceit_ui/friendships.gd")
const Requests = preload("res://scripts/faceit_ui/requests.gd")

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

# Display positions only. A null seat belongs to matchmaking, "" can be invited into.
# The party array stays in its original order: first teammate left, second right.
static func _party_seats(members:Array,capacity:int)->Array:
	var seats:Array=[null,null,"you",null,null]
	var order:=[1,3,0,4]
	for i in range(clampi(capacity-1,0,order.size())):
		seats[order[i]]=str(members[i]) if i<members.size() else ""
	return seats

# These are team seats filled by matchmaking, never invitation buttons.
static func _closed_party_seat(ui,content: VBoxContainer,index: int,spacious: bool,capacity:int) -> void:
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
	var hint: Label=ui._label(Portal.words(ui,"Party limit: %d","До %d игроков")%capacity,12,MUTED,false)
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
	var total:=clampi(int(ui.npc_party_host.get("target",Rules.MAX_PARTY_SIZE)),1,Rules.MAX_PARTY_SIZE)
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
	var visible_capacity:=maxi(total,mini(amount,Rules.MAX_PARTY_SIZE))
	var ids:=_party_seats(ui.party_ids,visible_capacity)
	for i in range(5):
		var id:=str(ids[i]) if ids[i]!=null else ""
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
		if ids[i]==null:
			surface.bg_color=Color("#151619")
			surface.border_color=Color("#363334")
			_closed_party_seat(ui,content,i,spacious,total)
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
	var friends: Array = Friendships.sorted_friends(state)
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
	var invitations: Button = Portal.orange_button(ui,Portal.words(ui,"Friends (%d)","Друзья (%d)") % (state["invites"].size()+Requests._open_request_count(state)),Callable(ui,"_set_social_tab").bind("INVITES"),false)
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
