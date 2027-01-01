extends "res://tests/darknet_customer_test.gd"

const Checkpoint=preload("res://scripts/identity_checkpoint.gd")
var validator: Callable

func _initialize() -> void:
	_run.call_deferred()

func _compare(c: Dictionary,label: String,action: Callable) -> void:
	var archive: Array=c.world_prehistory
	var reference:=c.duplicate(true)
	var start:=Time.get_ticks_usec()
	assert(action.call(reference,func(_view): return true))
	print("phase=full action=",label," ms=",(Time.get_ticks_usec()-start)/1000.0)
	var bad:=c.duplicate(true)
	bad.player_name=""
	var original:=bad.duplicate(true)
	assert(not action.call(bad,validator))
	assert(bad==original)
	assert(Accounts.can_stage(c,validator))
	start=Time.get_ticks_usec()
	assert(action.call(c,validator))
	print("phase=staged action=",label," ms=",(Time.get_ticks_usec()-start)/1000.0)
	assert(is_same(c.world_prehistory,archive))
	assert(c==reference)

func _run() -> void:
	validator=Callable(root.get_node("SaveManager"),"stage_career")
	var c:=fixture()
	c.world_prehistory=[]
	for i in 10000: c.world_prehistory.append({"id":i,"rows":[i,{"value":i}]})
	var uid:=Trade.slot_uid(c,"you","main")
	var post:=func(v,p): return Service.customer_action(v,"post",uid,750,p,130,true)
	c[Checkpoint.CALENDAR_KEY]=true
	assert(not post.call(c,validator))
	c.erase(Checkpoint.CALENDAR_KEY)
	_compare(c,"post",post)
	_compare(c,"auto",func(v,p): return Service.customer_action(v,"auto","",0,p))
	_compare(c,"refund",func(v,p): return Service.customer_action(v,"cancel","",0,p))
	assert(post.call(c,validator))
	var bid: Dictionary=Service.customer_bids(c)[0]
	_compare(c,"choose",func(v,p): return Service.customer_action(v,"choose",bid.id,int(bid.flexible),p,130,true,bid))
	assert(not Accounts.has_account(c))
	_compare(c,"return",func(v,p): return Service.customer_action(v,"cancel","",0,p))
	assert(Trade.slot_uid(c,"you","main")==uid)
	c.elo=1500
	_compare(c,"publish",func(v,p): return Trade.action(v,"publish",uid,5,p,true))
	_compare(c,"withdraw",func(v,p): return Trade.action(v,"cancel",uid,0,p))
	var seller: String=c.faceit_players[1].id
	var other:=Trade.slot_uid(c,seller,seller)
	c.faceit_social={"friends":[seller],"friendship_v2":true}
	c.faceit_players[0].faceit_social={"friends":[seller],"friendship_v2":true}
	assert(Trade.publish(c,seller,other,10,1))
	var lot:=Trade.public_lot(Trade.state(c).listings[other])
	_compare(c,"buy",func(v,p): return Trade.action(v,"buy",lot,10,p))
	var slots: Dictionary=Accounts.state(c).own
	var bought: String=slots.keys()[1]
	var history: Array=slots[bought].data.faceit_history
	for i in 5000: history.append({"day":i,"score":[13,9]})
	_compare(c,"logout",func(v,p): return Accounts.transition(v,"logout","","",p)=="OK")
	assert(is_same(history,Accounts.state(c).own[bought].data.faceit_history))
	_compare(c,"switch",func(v,p): return Accounts.transition(v,"switch",bought,"",p)=="OK")
	print("PASS: staged account actions match isolated copies and roll back on rejection")
	quit()
