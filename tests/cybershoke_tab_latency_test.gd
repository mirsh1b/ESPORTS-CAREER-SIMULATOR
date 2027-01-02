extends "res://tests/menu_latency_probe.gd"

# A blocked output sink must not block a live tab switch. The delay is a
# test fixture, and is separate from the real, unmodified tab timings below.
class SlowOutput extends Logger:
	var lock:=Mutex.new()
	var received:=false
	var finished:=false
	var main_thread:=false
	var delay_ms:=350

	func _log_message(message: String,_error: bool) -> void:
		if not message.begins_with("[FTL frame] page:CYBERSHOKE "): return
		lock.lock()
		if received:
			lock.unlock()
			return
		received=true
		main_thread=OS.get_thread_caller_id()==OS.get_main_thread_id()
		lock.unlock()
		OS.delay_msec(delay_ms)
		lock.lock()
		finished=true
		lock.unlock()

	func complete() -> bool:
		lock.lock()
		var done:=finished
		lock.unlock()
		return done

const Views=preload("res://scripts/career_ui/views.gd")

static func _slow_import(site: Script) -> Script:
	OS.delay_msec(1000)
	return site

func _pending_navigation() -> void:
	var site: Script=Views.DMUI
	assert(not Views._pending.has(Views.DM))
	Views._scripts.erase(Views.DM)
	var worker:=Thread.new()
	assert(worker.start(_slow_import.bind(site))==OK)
	Views._pending[Views.DM]=worker
	var start:=Time.get_ticks_usec()
	game.browser_shell.open_site("cybershoke")
	var elapsed:=(Time.get_ticks_usec()-start)/1000.0
	assert(worker.is_alive() and game.page_container.has_node("SiteLoading"))
	game.browser_shell.open_site("home")
	assert(game.active_page=="OVERVIEW")
	while worker.is_alive(): await process_frame
	await process_frame
	assert(game.active_page=="OVERVIEW" and not game.page_container.has_node("SiteLoading"))
	print("PASS: navigation during pending import, stale result ignored, click_ms=",elapsed)
	# Reuse the real script, then verify automatic completion on a fresh visit.
	Views._finish_request(Views.DM)
	Views._scripts.erase(Views.DM)
	worker=Thread.new()
	assert(worker.start(_slow_import.bind(site))==OK)
	Views._pending[Views.DM]=worker
	game.browser_shell.open_site("cybershoke")
	assert(worker.is_alive() and game.page_container.has_node("SiteLoading"))
	var frames:=0
	while game.page_container.has_node("SiteLoading"):
		await process_frame
		frames+=1
		assert(Time.get_ticks_usec()-start<15000000)
	assert(frames>1 and not Views._pending.has(Views.DM))
	assert(game.active_page=="CYBERSHOKE" and game.page_container.has_node("DMPlatformHeader"))
	print("PASS: asynchronous server page completion, frames=",frames)

func _run() -> void:
	await _start_game()
	if not is_instance_valid(game) or not game.startup_complete: return
	await _pending_navigation()
	for i in 4: await process_frame
	var tag:=OS.get_cmdline_user_args()
	phase=tag[0] if not tag.is_empty() else "test"
	await _measure("dm/PERSONAL",game._dm_tab.bind("PERSONAL"))
	while game.session_controller.is_processing(): await process_frame
	var output:=SlowOutput.new()
	if phase.ends_with("5s"): output.delay_ms=5000
	OS.add_logger(output)
	game._ui_stall_last_log.erase("page:CYBERSHOKE")
	# Make the real page exceed the diagnostic threshold even on fast hosts.
	game.page_container.child_entered_tree.connect(func(_node): OS.delay_msec(40),CONNECT_ONE_SHOT)
	var start:=Time.get_ticks_usec()
	game._dm_tab("ANALYTICS")
	var elapsed:=(Time.get_ticks_usec()-start)/1000.0
	var returned_before_write:=not output.complete()
	var deadline:=Time.get_ticks_msec()+output.delay_ms+5000
	var frames:=0
	while not output.complete() and Time.get_ticks_msec()<deadline:
		await process_frame
		frames+=1
	OS.remove_logger(output)
	print("phase=",phase," logger_delay_ms=",output.delay_ms," tab_ms=",elapsed," main_thread=",output.main_thread," returned_before_write=",returned_before_write," frames=",frames)
	assert(output.complete())
	assert(not output.main_thread and returned_before_write and frames>1)
	assert(game.page_container.find_child("DMRivalDirectory",true,false)!=null)
	assert(game.page_container.find_child("DMRivalRecent",true,false)==null)
	var ledger: Dictionary=game.career.cybershoke
	# A populated test profile exercises both sides of the empty-state path.
	var rival: Dictionary=game.career.faceit_players[0]
	ledger.rivalries={rival.id:{"name":rival.name,"meetings":2,"k":14,"d":9,"last_day":11,"recent":[[7,4,10],[7,5,11]]}}
	var previous: Dictionary=ledger.rivalries.duplicate(true)
	for i in 5:
		for tab in ["PERSONAL","ANALYTICS"]:
			await _measure("dm/"+tab,game._dm_tab.bind(tab))
			assert(game.active_page=="CYBERSHOKE" and game.dm_tab==tab)
			var plan:=game.page_container.find_child("DMPlan",true,false) as Label
			assert(plan.text.begins_with("CYBERSHOKE  FREE"))
			var key:="DMRivalries" if tab=="ANALYTICS" else "DMPersonalViewViews"
			assert(game.page_container.find_child(key,true,false)!=null)
			if tab=="ANALYTICS":
				var picker:=game.page_container.find_child("DMRivalPicker",true,false) as OptionButton
				assert(picker.item_count==1 and picker.get_item_metadata(0)==rival.id)
				var rating:=game.page_container.find_child("DMRivalOwnElo",true,false) as Label
				assert(rating.text=="%d ELO"%game.career.elo)
				assert(ledger.rivalries==previous)
	game.queue_free()
	await process_frame
	print("PASS: CYBERSHOKE tabs and slow diagnostic output")
	quit()
