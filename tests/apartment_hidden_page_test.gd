extends SceneTree
## The 3D apartment never loses a pending read-only desktop page refresh.
## No career generation, simulation, saves or world mutation.
func _initialize():call_deferred("_run")
func _run():
	var Main=load("res://scripts/main.gd")
	var Refresh=load("res://scripts/main/refresh.gd")
	var game=Main.new()
	for page in ["LADDER","FACEIT_MONTHLY","FACEIT_SEASON","STATS"]:
		assert(Refresh.defer_hidden_apartment_page(page,true,true))
		assert(not Refresh.defer_hidden_apartment_page(page,false,true))
		assert(not Refresh.defer_hidden_apartment_page(page,true,false))
	for page in ["INBOX","LIVE","FACEIT","SOCIAL","CAREER","MARKET","AIM","CYBERSHOKE","PRO_STATS"]:
		assert(not Refresh.defer_hidden_apartment_page(page,true,true))
	game.active_page="LADDER"
	game.clock_refresh_due=true
	game.clock_refresh_not_before=0
	game.last_live_refresh=0
	game.clock_idle.apartment_clock=true
	game.process_mode=Node.PROCESS_MODE_DISABLED
	assert(not game._flush_live_page_refresh())
	assert(game.clock_refresh_due and game.clock_refresh_not_before==0 and game.last_live_refresh==0)
	game.clock_idle.apartment_clock=false
	game.free()
	print("PASS: hidden apartment ranking deferral keeps pending invalidation; interactive routes unchanged")
	quit()
