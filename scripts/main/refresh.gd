extends RefCounted

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

# Expensive ranking and history views update at real simulation boundaries,
# not each rendered frame. Small live controls use their existing fast paths.
func _is_faceit_play_dashboard() -> bool:
	return scene.active_page=="FACEIT" and scene.faceit_tab=="PLAY" and not scene.room_open and not scene.role_selecting and not scene.faceit_login_required and not scene.has_meta("faceit_archive_view")

func _live_page_interval() -> int:
	match scene.active_page:
		"LIVE": return 3
		"CYBERSHOKE": return 0 if scene.dm_tab=="SERVERS" else 15
		"FACEIT": return 0 if scene.faceit_tab in ["ACCOUNTS","AVATARS"] or scene.room_open or scene._showing_faceit_archive() else 15
		"AIM": return 0 if scene.aim_tab=="CUPS" else 15
		"SOCIAL","INBOX","DARKNET": return 15
		"PROFILE": return 15
		"PRO_STATS": return 1440
		"SCENE","CLUBS": return 60
		"LADDER","FACEIT_MONTHLY","FACEIT_SEASON","STATS": return 60
		"TRAINING","CALENDAR","SCRIMS","CAREER","MARKET","SKIN_MARKET","CASE_RUSH","TOURNAMENTS","ROSTER","AWARDS","NEWS": return 30
		_: return 0

func _live_page_stamp() -> int:
	return (int(scene.career.get("day",1))-1)*1440+int(scene.career.get("calendar",{}).get("minute",0))

func _personal_stats_revision() -> int:
	# World matches do not change the active account's personal statistics.
	return hash([State.FaceitAccounts.active_id(scene.career),scene.career.get("elo"),scene.career.get("peak_elo"),scene.career.get("matches"),scene.career.get("wins"),scene.career.get("losses"),scene.career.get("streak"),scene.career.get("stats_totals",{}),scene.career.get("map_stats",{}),scene.career.get("match_archive",[]).size()])

func _live_page_serial() -> int:
	# Official statistics must not rebuild when unrelated FACEIT maps settle.
	if scene.active_page in ["PRO_STATS","SCENE","CLUBS","TOURNAMENTS"]: return int(scene.career.get("pro_stats",{}).get("serial",0))
	return int(scene.career.get("profile_match_archive",{}).get("serial",0))

func _live_page_rendered() -> void:
	if scene.active_page=="STATS": scene.set_meta("personal_stats_ui_revision",_personal_stats_revision())
	scene.last_live_refresh=Time.get_ticks_msec()
	var interval := _live_page_interval()
	scene.live_page_bucket = floori(float(_live_page_stamp())/float(maxi(1,interval)))
	scene.live_page_day = int(scene.career.get("day",1))
	scene.live_page_match_serial = _live_page_serial()
	scene.clock_refresh_due = false

func _mark_live_page_refresh() -> void:
	if scene.active_page=="STATS" and int(scene.get_meta("personal_stats_ui_revision",-1))==_personal_stats_revision(): return
	var interval := _live_page_interval()
	if interval<=0: return
	var bucket := floori(float(_live_page_stamp())/float(interval))
	var day := int(scene.career.get("day",1))
	var serial := _live_page_serial()
	var match_sensitive := scene.active_page in ["LADDER","FACEIT_MONTHLY","FACEIT_SEASON","FACEIT","PRO_STATS","SCENE","CLUBS","TOURNAMENTS","STATS"]
	# The play dashboard updates its online and queue controls in place.
	# Keep the regular 15-game-minute rank/readiness refresh; ignore unrelated
	# NPC match serials here, not on the actual rankings/history pages.
	if _is_faceit_play_dashboard(): match_sensitive=false
	# Profile cards are rebuilt at their existing 15-minute boundary, not
	# on unrelated world matches. Navigation still renders current data.
	# Rankings refresh after a settlement immediately, plus an hourly fallback
	# for eligibility/moderation changes that do not append a match.
	# Do not leave a just-expired invitation cooldown on screen until the
	# next 15-minute bucket. Reuse the normal safe, coalesced page refresh.
	var lfg_due: bool=scene.active_page=="FACEIT" and scene.faceit_tab=="LFG" and not scene.faceit_login_required and not scene.room_open and not scene.role_selecting and not scene._showing_faceit_archive() and _live_page_stamp()>=int(scene.get_meta("FaceitLfgChangeAt",2147483647))
	if not lfg_due and scene.active_page!="STATS" and day==scene.live_page_day and bucket==scene.live_page_bucket and (not match_sensitive or serial==scene.live_page_match_serial): return
	if not scene.clock_refresh_due:
		scene.clock_refresh_due=true
		scene.clock_refresh_not_before=Time.get_ticks_msec()+20

func _live_page_safe() -> bool:
	if not scene._can_refresh_page() or not is_instance_valid(scene.page_container): return false
	# Do not replace an in-progress budgeted directory with another refresh.
	if scene.active_page in ["SCENE","CLUBS"] and scene.get_tree().has_group("hltv_building"): return false
	if (is_instance_valid(scene.exit_dialog) and scene.exit_dialog.visible) or (is_instance_valid(scene.menu_return_confirmation) and scene.menu_return_confirmation.visible): return false
	for child in scene.get_children():
		if child is State.CareerModal and child.visible: return false
	# OptionButton popups, confirmation windows and profile dialogs must not
	# disappear when a new round or a new day is published.
	for child in scene.find_children("*","Window",true,false):
		if child is Window and child.visible: return false
	return true

# These pages are read-only visual projections of already committed career
# data. Rebuilding a large hidden leaderboard/statistics while the apartment
# owns the viewport competes with the 3D frame for no visible result.
# Interactive pages, mail synchronization, market and live-match flows
# retain their original admission/settlement paths.
static func defer_hidden_apartment_page(page:String,apartment_clock:bool,desktop_disabled:bool)->bool:
	return apartment_clock and desktop_disabled and page in [
		"LADDER","FACEIT_MONTHLY","FACEIT_SEASON","STATS"]

func _flush_live_page_refresh() -> bool:
	if not scene.clock_refresh_due: return false
	# Keep the pending flag and all timestamps. The normal flush after
	# returning to the desktop renders the latest committed data once.
	if is_instance_valid(scene.clock_idle) and defer_hidden_apartment_page(
			scene.active_page,scene.clock_idle.apartment_clock,
			scene.process_mode==Node.PROCESS_MODE_DISABLED):
		return false
	var now := Time.get_ticks_msec()
	# Heavy profile and training pages may contain a full archive or many
	# controls. Coalesce successive settlements; live match cadence is unchanged.
	var minimum := 250 if scene.active_page=="LIVE" else (2500 if scene.active_page in ["PRO_STATS","SCENE","CLUBS","TOURNAMENTS","ROSTER","MARKET"] else (1500 if scene.active_page in ["PROFILE","TRAINING","LADDER","FACEIT_MONTHLY","FACEIT_SEASON","CYBERSHOKE"] else State.LIVE_PAGE_MIN_MS))
	if _is_faceit_play_dashboard(): minimum=State.FACEIT_PLAY_REFRESH_MS
	if now<scene.clock_refresh_not_before or now-scene.last_live_refresh<minimum: return false
	# While a popup or active reading interaction protects the page, do not
	# scan the entire control tree every rendered frame. The pending refresh
	# remains queued and resumes within 80 ms after the guard clears.
	if not _live_page_safe():
		scene.clock_refresh_not_before=now+80
		return false
	if scene.active_page in ["SOCIAL","DARKNET"]:
		for observer in scene.get_tree().get_nodes_in_group("chat_read_observers"):
			if is_instance_valid(observer) and observer.protects_refresh(scene):
				scene.clock_refresh_not_before=now+80
				return false
	scene.last_live_refresh=now
	var scroll_x := scene.page_scroll.scroll_horizontal if is_instance_valid(scene.page_scroll) else 0
	var scroll_y := scene.page_scroll.scroll_vertical if is_instance_valid(scene.page_scroll) else 0
	var handled := false
	match scene.active_page:
		"LIVE": handled=State.Views.LiveCenter.refresh(scene)
		"AIM": handled=State.Views.AimUI.refresh_cups(scene)
		"OVERVIEW": handled=true
		"TRAINING": handled=int(scene.get_meta("training_clock_revision",-1))==scene._training_clock_revision()
		"CALENDAR": handled=int(scene.get_meta("calendar_clock_revision",-1))==scene._calendar_clock_revision()
		"SCRIMS":
			var room:=scene.page_container.get_node_or_null("PracticeRoom")
			if is_instance_valid(room):
				room.call("refresh_from_clock")
				handled=true
		"CAREER":
			var contracts:=scene.page_container.get_node_or_null("CareerContractsDesk")
			if is_instance_valid(contracts):
				contracts.call("refresh_from_clock")
				handled=true
		"INBOX":
			State.PlayerMail.sync(scene.career)
			handled=int(scene.get_meta("mail_clock_revision",-1))==scene._mail_clock_revision()
		"CYBERSHOKE":
			if scene.dm_tab=="RECORDS": handled=State.Views.DMUI.refresh_records(scene)
		"SKIN_MARKET","CASE_RUSH":
			var site := scene.page_container.find_child("CaseRushPage" if scene.active_page=="CASE_RUSH" else "SkinMarketPage",true,false)
			if is_instance_valid(site):
				site.call("refresh_from_clock")
				handled=true
		"DARKNET":
			var site := scene.page_container.find_child("DarknetPage",true,false)
			if is_instance_valid(site):
				site.call("refresh_from_clock")
				handled=true
		"SOCIAL":
			if scene.faceit_workspace and scene.social_tab in ["FRIENDS","MESSAGES"] and State.FaceitAccounts.signed_in(scene.career): handled=State.Views.FaceitUI.refresh_contacts(scene)
	if not handled:
		scene.live_page_refreshing=true
		scene._show_page(scene.active_page)
		scene.live_page_refreshing=false
	_live_page_rendered()
	if is_instance_valid(scene.page_scroll):
		scene.page_scroll.set_deferred("scroll_horizontal",scroll_x)
		scene.page_scroll.set_deferred("scroll_vertical",scroll_y)
	return true
