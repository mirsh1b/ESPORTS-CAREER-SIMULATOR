extends "res://scripts/cybershoke_ui/kit.gd"

const Training = preload("res://scripts/cybershoke_ui/training.gd")

# Checking a plain server list should not compile the 3D maps and HUD.
static func _observer(root: Node) -> Variant:
	var node:=root.get_node_or_null("DMObservation")
	return node if node!=null and is_instance_of(node,Views.DMArena) else null

# Pulse delivery needs only the already active server. Leave migration,
# server metrics, the roster tree and all page controls to the full refresh.
static func sync_arena(ui, update_training: bool=true, ending_visit: bool=false) -> void:
	if ui.active_page!="CYBERSHOKE" or ui.dm_tab!="SERVERS" or not is_instance_valid(ui.page_container): return
	var arena: Variant = _observer(ui.page_container)
	if not is_instance_valid(arena):
		if update_training:
			var tree := _server_control(ui.page_container,"DMScoreboard") as Tree
			if is_instance_valid(tree) and tree.has_meta("dm_training_pulse"):
				var pulse: Callable = tree.get_meta("dm_training_pulse")
				if pulse.is_valid(): pulse.call()
		return
	if arena.is_queued_for_deletion(): return
	var state: Dictionary = ui.career.get("cybershoke",{})
	var active: Dictionary = state.get("session",{})
	var servers: Array = state.get("servers",[])
	var index := int(active.get("server",-1))
	if index<0 or index>=servers.size() or not servers[index] is Dictionary: return
	var rows: Variant = servers[index].get("rows")
	if not rows is Array: return
	arena.sync(active,rows)
	if ending_visit: arena.finish_voice(active)
	if update_training and not arena.display.visible and arena.training_live.is_valid():
		arena.training_live.call()

static func _viewed_clock(stamp: int) -> String:
	if stamp<0: return "● ПРОСМОТР"
	var minute := posmod(stamp,1440)
	return "● ПРОСМОТР  /  %02d:%02d"%[floori(float(minute)/60.0),minute%60]

static func _viewed_changed(tree: Tree,view: int,server: Dictionary,state: Dictionary) -> bool:
	var rows: Array = server.get("rows",[])
	var key := Vector3i(view,int(server.get("last",-1)),rows.size())
	if key!=tree.get_meta(&"dm_viewed_stamp",Vector3i(-1,-1,-1)): return true
	var titles := Vector2i(int(state.get("legend_revision",0)),int(state.get("arena_records",{}).get("legend_revision",0)))
	if titles!=tree.get_meta("dm_title_revisions",Vector2i(-1,-1)): return true
	# A same-minute swap can leave the clock and the row count unchanged.
	# Reuse the existing scalar pulse snapshot; don't sort or build profiles.
	var displayed: Array = tree.get_meta(&"dm_score_snapshot",[])
	if displayed.size()!=rows.size(): return true
	for i in rows.size():
		if displayed[i][0]!=rows[i].id or displayed[i][1]!=rows[i].get("joined_at",-1): return true
	return false

# The separate training pane shows the selected server and our own visit.
# The play loop, not this view, publishes the other servers' snapshots.
static func _training_pulse(ui,tree: Tree,stat: Label,values: Array[Label]) -> void:
	if not is_instance_valid(tree) or tree.is_queued_for_deletion(): return
	var parent := tree.get_parent() as Control
	# An empty table is hidden by a standby message, not by the arena.
	if not is_instance_valid(parent) or not parent.is_visible_in_tree(): return
	var state: Dictionary = ui.career.get("cybershoke",{})
	var active: Dictionary = state.get("session",{})
	var servers: Array = state.get("servers",[])
	var home := int(active.get("server",-1))
	var view := int(ui.dm_server)
	if home<0 or home>=servers.size() or view<0 or view>=servers.size(): return
	if not servers[view] is Dictionary or not servers[view].get("rows") is Array: return
	_sync_map_picker(ui,ui.page_container)
	# _select(false) calls this in the same frame it reveals the roster,
	# even when DM is paused. Consume a hidden full refresh before paint.
	if tree.has_meta(&"dm_roster_full_due") or home==view or _viewed_changed(tree,view,servers[view],state):
		var prior: Vector3i = tree.get_meta(&"dm_viewed_stamp",Vector3i(-1,-1,-1))
		_render_roster(ui,tree,state,prior.x==view)
	_session_numbers(stat,values,active,true)
	Training._weapon_category(ui.page_container,ui.dm_weapon,active)
	# A selector can change in the middle of a confirmed packet. Clear the
	# one-off hint once, on the ordinary UI pulse, never on a separate timer.
	if stat.has_meta(&"dm_pending_choice") and not active.has("queued_setup"):
		var choice: Array = stat.get_meta(&"dm_pending_choice")
		stat.remove_meta(&"dm_pending_choice")
		var hint := (choice[2] as WeakRef).get_ref() as Label
		if is_instance_valid(hint):
			if active.get("weapon")==choice[0] and active.get("style")==choice[1]:
				hint.text="Применено: %s · %s"%[choice[0],style_name(ui,choice[1])]
			else:
				hint.text="Сейчас: %s · %s"%[active.get("weapon","—"),style_name(ui,str(active.get("style","")))]
			if not str(choice[3]).is_empty(): hint.text=str(choice[3])+" · "+hint.text

# Stable IDs + visit stamps protect against a leave followed by a rejoin
# under the same name. Preserve selection and hover on live re-ranking.
static func _patch_scores(tree: Tree,rows: Array,active: Dictionary) -> bool:
	var head := tree.get_root()
	if head==null or tree.columns!=10 or head.get_child_count()!=rows.size(): return false
	var by_id := {}
	var cursor := head.get_first_child()
	while cursor!=null:
		by_id[str(cursor.get_metadata(0))] = cursor
		cursor=cursor.get_next()
	if by_id.size()!=rows.size(): return false
	for row in rows:
		var old := by_id.get(str(row.id)) as TreeItem
		if not old or old.get_metadata(5)!=row.get("joined_at",-1) or old.get_metadata(2)!=row.get("weapon","—"): return false
	cursor = head.get_first_child()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var item: TreeItem = by_id[str(row.id)]
		if item!=cursor: item.move_before(cursor)
		cursor=item.get_next()
		var own: bool = row.id=="you"
		if item.get_text(0)!=str(i+1):
			item.set_text(0,str(i+1))
			if not own:
				for col in range(tree.columns-1): item.set_custom_bg_color(col,ALT if i%2==1 else PANEL)
		_patch_metrics(item,row,active)
	return true

static func _patch_metrics(item: TreeItem, row: Dictionary, active: Dictionary) -> void:
	var values := _numbers(row)
	var changed := false
	for j in values.size():
		if item.get_text(5+j)==values[j]: continue
		item.set_text(5+j,values[j])
		changed = true
	if changed: _score_hint(item,row,active)

static func _score_hint(item: TreeItem,row: Dictionary,active: Dictionary) -> void:
	var hint := "HS за всё пребывание: "+_live_hs(row)
	if row.id=="you":
		var weapon := str(row.get("weapon","—"))
		var selected: Dictionary = active.get("weapon_stats",{}).get(weapon,{})
		hint += "\n"+weapon+" · HS "+_live_hs(selected)+" · K "+str(int(selected.get("k",0)))
		item.set_tooltip_text(2,hint)
	item.set_tooltip_text(8,hint)
	item.set_custom_color(8,MUTED if int(row.k)==0 else item.get_custom_color(5))

static func refresh(ui,ledger: Dictionary={}) -> void:
	if ui.active_page!="CYBERSHOKE":
		return
	var c: Dictionary = ui.career
	var s := DM.state(c) if ledger.is_empty() else ledger
	var root: Control = ui.page_container
	var plan := _server_control(root,"DMPlan") as Label
	# One synchronous pass, never retained across a tick, purchase or page change.
	var now := 0
	var reserve_limit := -1
	if is_instance_valid(plan):
		now = DM.stamp(c)
		var paid := DM._tier_at(s,now)
		var member := "PRO" if DM.player_pro(c) else paid
		reserve_limit = DM.PUBLIC_CAPACITY if member=="FREE" else DM.CAPACITY
		var days := ceili(float(int(s["expires"])-now)/1440.0)
		plan.text = "CYBERSHOKE  "+member+(" · %d дн."%days if member in ["PREMIUM","ELITE"] else "")
		# PRO grants verified access. Keep the paid balance and expiry in the
		# tooltip too, because that subscription is independent of the contract.
		var hint := "Контракт Tier 1. " if member=="PRO" else ""
		hint+="Тариф: "+paid+(" · %d дн."%days if paid!="FREE" else "")
		if plan.tooltip_text!=hint: plan.tooltip_text=hint
		plan.mouse_filter=Control.MOUSE_FILTER_STOP
		if str(plan.get_meta("dm_rendered_membership",""))!=member:
			plan.add_theme_color_override("font_color",membership_color(member))
			plan.add_theme_stylebox_override("normal",style(membership_fill(member),membership_color(member),5))
			plan.set_meta("dm_rendered_membership",member)
	if ui.dm_tab=="COACH":
		if root.get_meta("dm_coach_revision",[])!=coach_revision(c) and not ui.activity_busy and not ui.match_busy and not ui.planner_running:
			ui.call_deferred("_dm_refresh_coach")
	if ui.dm_tab!="SERVERS":
		return
	for i in range(DM.MAPS.size()):
		var count := _server_control(root,"DMCount%d"%i) as Label
		if is_instance_valid(count):
			var metrics := DM._summary_at(c,s["servers"][i]["rows"],now,reserve_limit) if reserve_limit>=0 else DM.server_summary(c,i)
			var pros := int(metrics["verified_pros"])
			count.text = "%d/%d  ·  PRO %d"%[s["servers"][i]["rows"].size(),DM.CAPACITY,pros]
			var occupancy: int = s["servers"][i]["rows"].size()
			_stable_ink(count,Studio.GOLD if occupancy>=DM.PUBLIC_CAPACITY else GREEN)
			var seats := _server_control(root,"DMSeats%d"%i) as HBoxContainer
			if is_instance_valid(seats) and int(seats.get_meta(&"dm_occupancy",-1))!=occupancy:
				seats.set_meta(&"dm_occupancy",occupancy)
				for slot in range(seats.get_child_count()):
					var cell := seats.get_child(slot) as ColorRect
					cell.color = (ICE if slot>=DM.PUBLIC_CAPACITY else GREEN) if slot<occupancy else (Color("#3a304c") if slot>=DM.PUBLIC_CAPACITY else EDGE)
			var line := _server_control(root,"DMMetrics%d"%i) as Label
			if is_instance_valid(line):
				var eta := int(metrics["eta"])
				var wait := "Очередь ≈%d мин"%eta if eta>0 else ("Нет прогноза ожидания" if eta<0 else "Без очереди")
				line.text = "Средний ELO  %s     /     %s"%[str(metrics["avg_elo"]) if int(metrics["avg_elo"])>=0 else "—",wait]
				var details := "Средний ELO · механика /100 без формы · среднее время на сервере (мин) · ожидаемая очередь для вашего тарифа. Прогноз по текущим выходам, не гарантия."
				details += "\n"+"Механика: %.0f · Средняя сессия: %d мин"%[float(metrics["mechanics"]),int(metrics["avg_minutes"])] if float(metrics["mechanics"])>=0 and int(metrics["avg_minutes"])>=0 else ""
				if not metrics["groups"].is_empty(): details += "\n"+"Одноклубники онлайн: "+", ".join(metrics["groups"])
				if line.tooltip_text!=details: line.tooltip_text=details
			var access := _server_control(root,"DMAccess%d"%i) as Label
			if is_instance_valid(access):
				var caption := ""
				var access_hint := ""
				if occupancy>=DM.CAPACITY:
					caption = "Очередь"
					access_hint="Сервер заполнен: очередь для всех тарифов."
				elif occupancy>=DM.PUBLIC_CAPACITY:
					caption = "Резерв"
					access_hint="FREE: очередь. Платные тарифы и PRO могут войти через резерв."
				else:
					caption = "Свободно: %d"%(DM.PUBLIC_CAPACITY-occupancy)
					access_hint="Свободные обычные места."
				if not metrics["groups"].is_empty():
					caption += " · "+("Сбор "+str(metrics["camp_groups"][0]) if not metrics["camp_groups"].is_empty() else str(metrics["groups"][0]))
					access_hint += "\n"+"Реально присутствующие одноклубники: "+", ".join(metrics["groups"])
				if access.text!=caption: access.text=caption
				if access.tooltip_text!=access_hint: access.tooltip_text=access_hint
	var active: Dictionary = s["session"]
	var connected := not active.is_empty()
	if connected: sync_arena(ui,false)
	var tree := _server_control(root,"DMScoreboard") as Tree
	if not is_instance_valid(tree): return
	# A visible arena covers the roster, even if its selected server
	# differs from our active one. Leave the first build alone; the live
	# callback refreshes this tree when its entire panel is shown again.
	var arena: Variant = _observer(root)
	var roster_panel := tree.get_parent() as Control
	if (connected and is_instance_valid(roster_panel) and not roster_panel.is_visible_in_tree()
			and is_instance_valid(arena) and arena.is_visible_in_tree() and arena.training_live.is_valid()
			and is_instance_valid(arena.display) and arena.display.visible and not arena.is_queued_for_deletion()
			and tree.columns==10 and tree.get_root()!=null):
		tree.set_meta(&"dm_roster_full_due",true)
	else:
		_render_roster(ui,tree,s)
		if not connected or not is_instance_valid(arena) or (is_instance_valid(arena.display) and not arena.display.visible):
			Training._weapon_category(root,ui.dm_weapon,active)
	Training._render_training(ui,s,active,connected)

# Source dictionaries mutate in place. Keep only scalar values and the
# displayed index (never an actor, profile, or TreeItem) on this tree.
static func _remember_scores(tree: Tree, source: Array, ordered: Array, mode: int) -> void:
	var positions := {}
	for i in ordered.size():
		positions[str(ordered[i].id)] = i
	if positions.size() != source.size():
		tree.set_meta(&"dm_score_order",-1)
		return
	var previous: Array = []
	for row: Dictionary in source:
		previous.append([row.id, row.get("joined_at",-1), row.get("weapon","—"), row.get("elo"),
			row.get("k"), row.get("d"), row.get("hs"), row.get("name"), row.get("pro"), positions[str(row.id)]])
	tree.set_meta(&"dm_score_snapshot", previous)
	tree.set_meta(&"dm_score_order", mode)

static func _score_ahead(a: Dictionary,b: Dictionary,sort_mode: int) -> bool:
	if sort_mode in [3,4]:
		# An undefined ratio sorts after the known values either way.
		if (int(a.d)==0)!=(int(b.d)==0): return int(a.d)>0
		var ka := int(a.k)*int(b.d)
		var kb := int(b.k)*int(a.d)
		if ka!=kb: return ka>kb if sort_mode==3 else ka<kb
	if int(a["k"])!=int(b["k"]): return int(a["k"])>int(b["k"])
	if int(a["d"])!=int(b["d"]): return int(a["d"])<int(b["d"])
	return str(a["id"])<str(b["id"])

# The snapshot is keyed by source slot, not display order. Reuse the
# current order only when every slot is still present and every adjacent
# pair is strictly ahead by the very same comparator as the full sort.
static func _still_in_score_order(head: TreeItem,source: Array,previous: Array,mode: int) -> bool:
	if source.size()>DM.CAPACITY or (mode!=0 and mode!=3 and mode!=4): return false
	var ordered := []
	ordered.resize(source.size())
	for i in source.size():
		var row: Dictionary = source[i]
		var old: Array = previous[i]
		if not old[9] is int or not row.id is String or row.id.is_empty(): return false
		var rank := int(old[9])
		if rank<0 or rank>=source.size() or ordered[rank]!=null: return false
		# Non-negative 31-bit counts keep both ratio products exact. Other
		# inputs (including old JSON floats) retain the original sort path.
		var k: Variant = row.get("k")
		var d: Variant = row.get("d")
		if not k is int or not d is int or k<0 or d<0 or k>2147483647 or d>2147483647: return false
		ordered[rank] = row
	var item := head.get_first_child()
	for i in ordered.size():
		var row: Dictionary = ordered[i]
		if i>0 and not _score_ahead(ordered[i-1],row,mode): return false
		if not item or item.get_metadata(0)!=row.id or item.get_text(0)!=str(i+1): return false
		if item.get_metadata(2)!=row.get("weapon","—") or item.get_metadata(5)!=row.get("joined_at",-1): return false
		item = item.get_next()
	return item==null

static func _pulse_scores(tree: Tree, source: Array, mode: int, active: Dictionary) -> int:
	if tree.columns != 10 or int(tree.get_meta(&"dm_score_order",-1)) != mode:
		return ScorePatch.FULL
	var head := tree.get_root()
	if head == null or head.get_child_count() != source.size():
		return ScorePatch.FULL
	var previous: Array = tree.get_meta(&"dm_score_snapshot", [])
	if previous.size() != source.size():
		return ScorePatch.FULL
	var dirty: Array[int] = []
	var rank_changed := false
	for i in source.size():
		if not previous[i] is Array or previous[i].size()!=10: return ScorePatch.FULL
		var old: Array = previous[i]
		var row: Dictionary = source[i]
		if old[0] != row.id or old[1] != row.get("joined_at",-1) or old[2] != row.get("weapon","—") or old[3] != row.get("elo"):
			return ScorePatch.FULL
		if old[7] != row.get("name") or old[8] != row.get("pro"):
			return ScorePatch.FULL
		var totals_changed: bool = old[4] != row.get("k") or old[5] != row.get("d")
		if totals_changed and mode!=1 and mode!=2: rank_changed = true
		if totals_changed or old[6] != row.get("hs"): dirty.append(i)
	# Scores cannot change ELO order; HS alone never ranks.
	if rank_changed and not _still_in_score_order(head,source,previous,mode): return ScorePatch.SORT
	for i in dirty:
		var old: Array = previous[i]
		var row: Dictionary = source[i]
		var index := int(old[9])
		if index<0 or index>=source.size(): return ScorePatch.FULL
		var item := head.get_child(index)
		if not item or item.get_metadata(0)!=str(row.id) or item.get_metadata(5)!=old[1] or item.get_metadata(2)!=old[2]:
			return ScorePatch.FULL
		_patch_metrics(item,row,active)
		old[4] = row.get("k")
		old[5] = row.get("d")
		old[6] = row.get("hs")
	return ScorePatch.DONE

static func _render_roster(ui,tree: Tree,s: Dictionary,pulse: bool=false) -> void:
	var c: Dictionary = ui.career
	var root: Control = ui.page_container
	var active: Dictionary = s["session"]
	var connected := not active.is_empty()
	var view := int(ui.dm_server)
	var server: Dictionary = s["servers"][view]
	var source: Array = server["rows"]
	var stamp := int(server.get("last",-1))
	var home := int(active.get("server",-1))
	var browsing := connected and home>=0 and home<DM.MAPS.size() and home!=view
	var seen := Vector3i(view,stamp,source.size())
	if tree.get_meta(&"dm_viewed_stamp",Vector3i(-1,-1,-1))!=seen:
		tree.set_meta(&"dm_viewed_stamp",seen)
		if browsing:
			var chip := _server_control(root,"DMViewedClock") as Label
			if is_instance_valid(chip):
				var caption := _viewed_clock(stamp)
				if chip.text!=caption: chip.text=caption
	var sort_mode := clampi(int(ui.get_meta("dm_roster_sort",1)),0,4)
	# Live K/D is intentionally unavailable before joining a server.
	if not connected and sort_mode in [3,4]:
		sort_mode = 1
		ui.set_meta("dm_roster_sort",sort_mode)
	# A competitor on another server can take a podium without changing
	# any local scores. Skip the fast patch once when that happens.
	var titles := Vector2i(int(s.get("legend_revision",0)),int(s.get("arena_records",{}).get("legend_revision",0)))
	if tree.get_meta("dm_title_revisions",Vector2i(-1,-1))!=titles:
		tree.set_meta("dm_title_revisions",titles)
		pulse = false
	if tree.has_meta(&"dm_roster_full_due"):
		tree.remove_meta(&"dm_roster_full_due")
		pulse = false
	if pulse and connected:
		var patch := _pulse_scores(tree,source,sort_mode,active)
		if patch == ScorePatch.DONE: return
		pulse = patch == ScorePatch.SORT
	var rows := source.duplicate()
	if sort_mode in [1,2]:
		rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			var ea := int(a["elo"])
			var eb := int(b["elo"])
			if ea==eb: return str(a["id"])<str(b["id"])
			return ea>eb if sort_mode==1 else ea<eb)
	elif connected:
		rows.sort_custom(_score_ahead.bind(sort_mode))
	if pulse and _patch_scores(tree,rows,active):
		_remember_scores(tree,source,rows,sort_mode)
		return
	var standby := tree.get_parent().get_node_or_null("DMRosterStandby") as Control
	if is_instance_valid(standby):
		standby.visible=rows.is_empty()
		tree.visible=not rows.is_empty()
	var scrollbar: VScrollBar
	for child in tree.get_children(true):
		if child is VScrollBar:
			scrollbar = child
			break
	var scroll := scrollbar.value if is_instance_valid(scrollbar) else 0.0
	var sorting := _server_control(root,"DMRosterSort") as OptionButton
	if is_instance_valid(sorting):
		sorting.set_item_disabled(3,not connected)
		sorting.set_item_disabled(4,not connected)
		sorting.select(sort_mode)
	# Keep existing TreeItems when the visible identity order is unchanged.
	# Every live cell and tooltip is still updated below, even within a minute.
	var head := tree.get_root()
	var existing: Array[TreeItem] = []
	if head!=null:
		var child := head.get_first_child()
		while child!=null:
			existing.append(child)
			child=child.get_next()
	var reuse := head!=null and existing.size()==rows.size() and int(tree.get_meta("dm_rendered_columns",-1))==tree.columns
	if reuse:
		for i in range(rows.size()):
			if str(existing[i].get_metadata(0))!=str(rows[i]["id"]):
				reuse=false
				break
	if not reuse:
		tree.clear()
		existing.clear()
		head=tree.create_item()
		tree.set_meta("dm_rendered_columns",tree.columns)
	var stripe := 0
	var strong := UISizes.strong_font(tree.get_theme_font("font"))
	var icon_width := LoadoutArt.scoreboard_width(false)
	var classic: Dictionary = s.get("legends",{})
	var arena: Dictionary = s.get("arena_records",{}).get("legends",{})
	var now := DM.stamp(c) if not rows.is_empty() else 0
	var time_at := stamp if browsing and stamp>=0 else now
	for p in rows:
		var item: TreeItem = existing[stripe] if reuse else tree.create_item(head)
		for col in range(tree.columns-1):
			item.set_custom_bg_color(col,ALT if stripe%2==1 else PANEL)
		stripe+=1
		var own: bool = p["id"]=="you"
		var legend := classic.has(str(p["id"])) or arena.has(str(p["id"]))
		var tint := ICE if own else (GREEN if bool(p.get("pro",false)) or legend else WHITE)
		var tag := " · DM LEGEND" if legend else ""
		var person: Dictionary = c if own else World.profile(c,str(p["id"]))
		var nickname := str(p["name"])+(" (вы)" if own else "")+tag
		var weapon := str(p.get("weapon","—"))
		var data := [str(stripe),AgeUI.append_caption(nickname,person,int(c.get("day",1)),ui.ui_language),"Deagle" if weapon=="Desert Eagle" else weapon,str(int(p["elo"])),str(LevelBadge.level(int(p["elo"])))]
		if connected:
			data.append_array(_numbers(p))
		var member := DM.display_status(c,person,now)
		data.append(member)
		for j in range(data.size()):
			var value := str(data[j])
			var ink := display_status_color(member) if j==data.size()-1 else tint
			if not reuse:
				_cell(item,j,value,ink)
			else:
				if item.get_text(j)!=value: item.set_text(j,value)
				# Reset base colors: weapon and HS exceptions are applied below.
				item.set_custom_color(j,ink)
		item.set_custom_bg_color(data.size()-1,display_status_fill(member))
		if not reuse:
			for col in [1,3,data.size()-1]: item.set_custom_font(col,strong)
		item.set_tooltip_text(data.size()-1,"CYBERSHOKE "+member)
		var weapon_col := 2
		if weapon in DM.WEAPONS:
			item.set_icon(weapon_col,LoadoutArt.scoreboard_icon(weapon))
			item.set_icon_max_width(weapon_col,icon_width)
			item.set_custom_color(weapon_col,LoadoutArt.scoreboard_tint(weapon))
		elif reuse:
			item.set_icon(weapon_col,null)
		item.set_text_alignment(weapon_col,HORIZONTAL_ALIGNMENT_LEFT)
		item.set_tooltip_text(weapon_col,weapon+" · "+"Текущее оружие")
		if connected:
			item.set_metadata(2,weapon)
			item.set_metadata(5,p.get("joined_at",-1))
			_score_hint(item,p,active)
		item.set_icon(0,LevelBadge.texture(int(p["elo"])))
		item.set_icon_max_width(0,24)
		item.set_text_alignment(0,HORIZONTAL_ALIGNMENT_LEFT)
		item.set_text_alignment(1,HORIZONTAL_ALIGNMENT_LEFT)
		item.set_icon(1,Art.account_avatar(c,str(p["id"])))
		item.set_icon_max_width(1,24)
		item.set_metadata(0,str(p["id"]))
		if not reuse:
			for col in range(tree.columns): item.set_selectable(col,true)
		if own:
			for col in range(tree.columns): item.set_custom_bg_color(col,Color("#20453f"))
		var hint := "Открыть профиль: "+str(p["name"])
		if legend: hint+="\nDM LEGEND · "+_legend_note(s,str(p["id"]))
		var age_hint := AgeUI.hint(person,int(c.get("day",1)),ui.ui_language)
		if not age_hint.is_empty(): hint+="\n"+age_hint
		if connected and not own and p.has("joined_at"):
			hint+="\n"+"На сервере: %d мин"%maxi(0,time_at-int(p["joined_at"]))
		if connected and not own and p.get("rhythm") is Dictionary:
			if not hint.is_empty(): hint+="\n"
			hint+=_rhythm_text(ui,p["rhythm"])
		if not own and not str(p.get("habit","")).is_empty():
			hint+="\n"+"Привычка: "+_habit_name(ui,str(p["habit"]))
		if not own and str(p.get("training_focus","")) in ["OPENING","MECHANICS"]:
			if not hint.is_empty(): hint+="\n"
			hint+="План: первые дуэли" if p["training_focus"]=="OPENING" else "План: слабая механика"
		if not own and not str(p.get("club","")).is_empty():
			if not hint.is_empty(): hint+="\n"
			hint+="Команда: "+str(p["club"])
		if bool(p.get("pro",false)) and not own:
			var profile := Rules.contact_profile(c,str(p["id"]))
			if not profile.is_empty():
				var window := DM.pro_window(c,profile,int(c.get("day",1)))
				if not hint.is_empty(): hint+="\n"
				hint+="Обычное игровое время DM: "+Calendar.clock_text(window.x)+"–"+Calendar.clock_text(window.y)
		if not hint.is_empty():
			item.set_tooltip_text(0,hint)
			item.set_tooltip_text(1,hint)
	if not reuse and is_instance_valid(scrollbar):
		scrollbar.set_deferred("value",scroll)
	if connected:
		_remember_scores(tree,source,rows,sort_mode)
	else:
		tree.set_meta(&"dm_score_order",-1)
	var info := _server_control(root,"DMRosterInfo") as Label
	var table_hint := "K/D и HS% после входа" if not connected else ("Состав выбранного сервера" if browsing else "В игре · текущая сессия")
	info.text = ("%d/%d · " % [rows.size(),DM.CAPACITY])+table_hint
