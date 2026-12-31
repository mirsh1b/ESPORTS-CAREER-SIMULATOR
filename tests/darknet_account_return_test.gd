extends SceneTree

const Service=preload("res://scripts/darknet_service.gd")
const Accounts=Service.Accounts
const Trade=Service.Trade
const Checkpoint=Service.Checkpoint

func _initialize()->void:
	call_deferred("_run")

func _career()->Dictionary:
	var c: Dictionary={"day":1,"player_name":"QA","elo":2000,"matches":25,"pro_career":{"balance":0},"faceit_players":[],"skin_market":{"npc":{}}}
	for i in range(1200,1400):
		var id:="npc_%04d"%i
		c.faceit_players.append({"id":id,"name":"fictional_%d"%i,"elo":650+i%100,"matches":0,"history":[],"skill":35.0,"career_life":{"club":""}})
		c.skin_market.npc[id]={"balance":500,"reserve":100}
	Accounts.state(c).signed_in=true
	assert(Service.set_player_profile(c,2000,"Полночь"))
	Service.state(c).posted_initialized=true
	Service._personal_request(c,1,{})
	return c

func _finish(c: Dictionary,job: Dictionary)->void:
	var delta:=int(job.target)-int(job.start)
	c.elo=job.target
	c.matches+=1
	Service.record_match(c,{"profile_match_id":"quick_finish","elo_delta":delta})
	assert(Service.progress(c).status=="READY")

class Host extends Control:
	signal committed
	var page_scroll:=ScrollContainer.new()
	var page_container:=VBoxContainer.new()
	var career: Dictionary
	var clock_step_active:=false
	var active_page:="DARKNET"
	var match_busy:=false
	var activity_busy:=false
	var planner_running:=false
	var room_open:=false
	var closing_career:=false
	var close_requested:=false
	var resets:=0

	func _ready()->void:
		add_child(page_scroll)
		var margin:=MarginContainer.new()
		page_scroll.add_child(margin)
		margin.add_child(page_container)

	func _reset_faceit_account_view(_logged_out: bool)->void:
		resets+=1

	func _await_player_boundary()->bool:
		await committed
		return true

func _run()->void:
	quit(0 if await _check() else 1)

func _check()->bool:
	var save:=Callable(root.get_node("SaveManager"),"stage_career")
	var c:=_career()
	var job: Dictionary=Service.offers(c)[0]
	var owner:=Service.LinkConsent.Identity.uid_for(job.client)
	var request:={"source":"DIRECT","link_request_uid":job.uid}
	c.link_private_inbox={"version":1,"people":{owner:{"owner_uid":owner,"dm_threads":{},"dialogue_feed":[request]}}}
	c.faceit_followers={job.client:{"npc_0099":1},"npc_0099":{job.client:1}}
	var archive:={"rows":[{"day":1}]}
	var observers:={"entry":[1,2,3]}
	c.world_prehistory=archive
	c.identity_knowledge_v1=observers
	# A validation failure after transfer must not change any live branch.
	c.player_name=""
	var before:=JSON.stringify(c)
	assert(not Service.action(c,"bid",job.id,save))
	assert(JSON.stringify(c)==before)
	c.player_name="QA"
	var reference:=c.duplicate(true)
	var persist:=func(_state): return true
	assert(Service.action(reference,"bid",job.id,persist))
	print("PASS: failed bid rolled back including LINK and followers")

	var host:=Host.new()
	host.career=c
	root.add_child(host)
	var site:=preload("res://scripts/darknet_ui.gd").new()
	host.page_container.add_child(site)
	site.setup(host)
	site.desktop.go("personal")
	await process_frame
	await process_frame
	var bid:=site.find_child("DarknetAcceptService_"+str(job.id),true,false) as Button
	assert(is_instance_valid(bid) and not bid.disabled)
	bid.pressed.emit()
	var submit: Button
	for button in site.desktop.sheet.find_children("*","Button",true,false):
		if button.tooltip_text=="Отправить отклик": submit=button
	assert(is_instance_valid(submit))
	submit.pressed.emit()
	await process_frame
	assert(host.resets==1 and site.desktop.route=="active" and c==reference)
	assert(is_same(c.world_prehistory,archive) and is_same(c.identity_knowledge_v1,observers))
	assert(c.link_private_inbox.people[owner].dialogue_feed[0].link_request_uid=="")
	print("PASS: confirmed UI bid matches isolated transfer without copying world archives")

	# Cancelling a reloaded, inactive loan must leave the chosen slot alone.
	var cancelled: Dictionary=JSON.parse_string(JSON.stringify(c))
	assert(Accounts.sign_in(cancelled,"main"))
	var cancelled_reference:=cancelled.duplicate(true)
	assert(Service.action(cancelled,"cancel","",save))
	assert(Service.action(cancelled_reference,"cancel","",persist))
	assert(cancelled==cancelled_reference and Accounts.active_id(cancelled)=="main")
	assert(Trade.find(cancelled,job.client,job.uid).data.elo==job.start)
	assert(cancelled.skin_market.npc[job.client].balance==500)
	print("PASS: cancellation after reload restores original owner and escrow")

	_finish(c,job)
	_finish(reference,job)
	site.desktop.refresh()
	await process_frame
	var claim:=site.find_child("DarknetClaimService",true,false) as Button
	assert(is_instance_valid(claim) and not claim.disabled)
	for marker in [Checkpoint.CALENDAR_KEY,Checkpoint.KEY]:
		c[marker]=true
		before=JSON.stringify(c)
		assert(not Service.action(c,"claim","",save))
		assert(not Service.action(c,"cancel","",save))
		assert(JSON.stringify(c)==before)
		c.erase(marker)
	c.player_name=""
	before=JSON.stringify(c)
	assert(not Service.action(c,"claim","",save))
	assert(JSON.stringify(c)==before)
	c.player_name="QA"
	print("PASS: blocked and rejected returns leave the loan and wallets intact")

	# Even the same slot and UID must not let an old click close a new loan.
	host.clock_step_active=true
	claim.pressed.emit()
	var active: Dictionary=Service.state(c).active
	active.settlement_serial+=1
	host.committed.emit()
	assert(not site._service_pending and host.resets==1 and c.pro_career.balance==0)
	active.settlement_serial-=1
	c[Checkpoint.CALENDAR_KEY]=true
	claim.pressed.emit()
	claim.pressed.emit()
	assert(site._service_pending and host.resets==1 and c.pro_career.balance==0)
	c.erase(Checkpoint.CALENDAR_KEY)
	host.clock_step_active=false
	host.committed.emit()
	await process_frame
	assert(Service.action(reference,"claim","",persist))
	assert(c==reference and host.resets==2 and site.desktop.route=="jobs")
	assert(is_same(c.world_prehistory,archive) and is_same(c.identity_knowledge_v1,observers))
	assert(Accounts.active_id(c)=="main" and Accounts.signed_in(c) and c.elo==2000)
	assert(Trade.find(c,job.client,job.uid).data.elo==job.target)
	assert(c.pro_career.balance>0 and not Service.action(c,"claim","",save))
	assert(c==reference)
	host.queue_free()
	await process_frame
	print("PASS: double click during clock update returns one account and pays once")
	return true
