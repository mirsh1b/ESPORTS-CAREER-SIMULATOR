extends SceneTree
const Service=preload("res://scripts/darknet_service.gd")
const Desk=preload("res://scripts/darknet/desk.gd")

class Site:
	var c:Dictionary
	var section:="boost"
	var boost_mode:="work"
	func _job_rows(_s:Dictionary)->Array: return Service.offers(c)
	func _work_block()->String: return Service.player_work_block(c)

func _initialize()->void:
	call_deferred("_run")

func _run()->void:
	quit(0 if _check() else 1)

func _check()->bool:
	var c: Dictionary={"day":1,"player_name":"QA","elo":2000,"matches":25,"pro_career":{"balance":0},"faceit_players":[],"skin_market":{"npc":{}}}
	for i in range(1200,1400):
		var id:="npc_%04d"%i
		c["faceit_players"].append({"id":id,"name":"fictional_%d"%i,"elo":650+i%100,"matches":0,"history":[],"skill":35.0,"career_life":{"club":""}})
		c["skin_market"]["npc"][id]={"balance":500,"reserve":100}
	Service.Accounts.state(c)["signed_in"]=true
	var s:=Service.state(c)
	Service._personal_request(c,1,{})
	assert(s.posted.is_empty())
	assert(Service.set_player_profile(c,2000,"Полночь"))
	s.posted_initialized=true
	Service._personal_request(c,1,{})
	Service._personal_request(c,1,{})
	assert(s.posted.size()==1)
	var job:Dictionary=Service.offers(c)[0]
	assert(job.escrow==job.price and c.skin_market.npc[job.client].balance==500-job.price)
	assert(Service.Business.priority_workers(job,1)==["you"])
	assert(not Service.Business.priority_allows(job,"npc_0001",2))
	assert(Service.Business.reserved_for(job,3).is_empty())
	assert(Service.Business.priority_allows(job,"npc_0001",3))
	var desk:=Desk.new()
	desk.ui=Site.new()
	desk.ui.c=c
	desk.service=s
	desk.c=c
	desk.lw=1040
	desk.rw=590
	desk.right=1066
	desk.stage=Control.new()
	desk.add_child(desk.stage)
	desk._sidebar(296,1055)
	assert(desk.stage.find_child("DarknetBoostPersonal",true,false)!=null)
	for route in ["personal","jobs"]:
		desk.subroute=route if route=="personal" else ""
		desk._resolve()
		assert(desk.route==route)
		desk.body=Control.new()
		desk.add_child(desk.body)
		Desk.ServicePanel.draw(desk)
		assert(desk.jobs.size()==int(route=="personal"))
		assert((desk.body.find_child("DarknetAcceptService_"+str(job.id),true,false)!=null)==(route=="personal"))
	desk.free()
	print("PASS personal and public panels")
	var copy:=c.duplicate(true)
	assert(Service.refund_post(copy,job.id,1))
	assert(copy.skin_market.npc[job.client].balance==500)
	assert(Service.action(c,"bid",job.id,func(_state):return true))
	assert(Service.state(c).active.client==job.client and Service.state(c).posted.is_empty())
	print("PASS personal escrow, exclusive window, refund, bid")
	var sparse:=0
	var busy:=0
	var full:={"posted":{"a":1,"b":1,"c":1,"d":1,"e":1,"f":1}}
	for i in 4096:
		var id:="npc_%04d"%i
		sparse+=int(Service.Workers._seeks_work({},id,100))
		busy+=int(Service.Workers._seeks_work(full,id,100))
	print("AnyELO pool /4096: ",sparse," -> ",busy)
	assert(sparse>2700 and sparse<3200 and busy>sparse and busy<4096)
	return true
