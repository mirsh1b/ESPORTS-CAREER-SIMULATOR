extends SceneTree
const Trade=preload("res://scripts/darknet_trade.gd")
const Accounts=preload("res://scripts/faceit_accounts.gd")
const Fans=preload("res://scripts/faceit_followers.gd")
var saved: Dictionary={}
func _persist(c: Dictionary)->bool:
	saved=JSON.parse_string(JSON.stringify(c))
	return true
func _reject(_c: Dictionary)->bool: return false
func _initialize()->void:
	var seller:={"id":"npc_0994","name":"fictional_seller","elo":3500,"skill":85.0,"matches":300,"history":[{"won":true,"kills":20,"deaths":10}],"career_life":{"ambition":80,"club":""}}
	var buyer:={"id":"npc_0995","name":"fictional_buyer","elo":1000,"skill":34.0,"matches":10,"history":[],"career_life":{"club":""}}
	var c:={"day":21,"player_name":"QA","elo":1000,"matches":10,"skill":42.0,"faceit_history":[{"kills":9}],"pro_career":{"balance":30000},"faceit_players":[seller,buyer],"skin_market":{"npc":{"npc_0994":{"balance":0,"reserve":0},"npc_0995":{"balance":1000,"reserve":0}}}}
	Accounts.state(c)
	Trade.state(c)
	seller["faceit_social"]={"friends":["npc_0995"],"friendship_v2":true,"blocked":["npc_0996"],"dm_threads":{"npc_0995":[{"text":"old message"}]}}
	seller["faceit_avatar_choice"]=7
	assert(Fans.set_follow(c,"npc_0994","npc_0995",true,2))
	assert(Fans.set_follow(c,"npc_0995","npc_0994",true,3))
	assert(Fans.set_follow(c,"you:main","npc_0995",true,4))
	var uid:=Trade.slot_uid(c,"npc_0994","npc_0994")
	assert(not Trade.publish(c,"npc_0995",uid,3000,21))
	seller["darknet_contract"]=true
	assert(not Trade.publish(c,"npc_0994",uid,3000,21))
	seller.erase("darknet_contract")
	c["darknet_service"]={"posted":{"legacy":{"uid":uid}}}
	assert(not Trade.publish(c,"npc_0994",uid,3000,21))
	c.erase("darknet_service")
	assert(not Trade.publish(c,"npc_0994",uid,20000,21))
	assert(Trade.publish(c,"npc_0994",uid,3000,21))
	c["darknet_service"]={"posted":{"legacy":{"uid":uid}}}
	assert(not Trade.can_purchase(c,"you",uid,21))
	c.erase("darknet_service")
	var lot:=Trade.public_lot(Trade.state(c)["listings"][uid])
	var before:=JSON.stringify(c)
	assert(not Trade.action(c,"buy",lot,3000,_reject))
	assert(JSON.stringify(c)==before)
	assert(not Trade.action(c,"buy",lot,2999,_persist))
	assert(Trade.action(c,"buy",lot,3000,_persist))
	assert(c["pro_career"]["balance"]==27000)
	assert(c["skin_market"]["npc"]["npc_0994"]["balance"]==2850)
	assert(Trade.state(c)["fees"]==150)
	assert(Trade.inventory(c,"npc_0994").is_empty())
	assert(Trade.person(c,"npc_0994")["skill"]==85.0)
	assert(c["skill"]==42.0 and c["elo"]==1000)
	assert(Trade.find(c,"you",uid)["data"]["elo"]==3500)
	assert(Trade.find(c,"you",uid)["data"]["faceit_history"][0]["kills"]==20)
	assert(not Trade.action(c,"buy",lot,3000,_persist))
	var bought:=Trade.find(c,"you",uid)
	Accounts.state(c)["own"][bought["slot"]]["darknet_contract"]=true
	assert(not Trade.publish(c,"you",uid,1000,21,true))
	Accounts.state(c)["own"][bought["slot"]].erase("darknet_contract")
	assert(Accounts.sign_in(c,str(bought["slot"])))
	assert(c["elo"]==3500)
	var key: String=Fans.key(c,"you")
	assert(Fans.count(c,key)==1 and Fans.follows(c,"npc_0995",key))
	assert(Fans.count(c,"npc_0994")==0 and Fans.count(c,"you:main")==1)
	# A sale preserves account sanctions, but only the previous holder's
	# archive may retain friends and private messages.
	assert(c.faceit_social.friends.is_empty() and c.faceit_social.blocked==["npc_0996"])
	assert(c.faceit_social.get("dm_threads",{}).is_empty())
	var archive: Dictionary=c.faceit_transfer_social_archive[str(Trade.state(c).serial)]
	assert(archive.account_uid==uid and archive.seller=="npc_0994" and archive.buyer=="you")
	assert(archive.social.friends==["npc_0995"] and archive.social.blocked==["npc_0996"])
	assert(archive.social.dm_threads.npc_0995[0].text=="old message")
	assert(saved.faceit_transfer_social_archive[str(Trade.state(c).serial)].social==archive.social)
	assert(Accounts.avatar_choice(c)==7)
	var candidate:=Trade.person(c,"npc_0995")
	var old_uid:=Trade.slot_uid(c,"npc_0995","npc_0995")
	candidate["elo"]=999
	assert(not Trade.publish(c,"npc_0995",old_uid,50,21))
	candidate["elo"]=1000
	assert(not Trade.publish(c,"npc_0995",old_uid,150,21))
	assert(Trade.publish(c,"npc_0995",old_uid,50,21))
	candidate["elo"]=999
	assert(not Trade.can_purchase(c,"npc_0994",old_uid,21))
	candidate["elo"]=1000
	var low:=Trade.slot_uid(c,"npc_0995","npc_0995")
	assert(Trade.purchase(c,"npc_0994",low,21))
	assert(Trade.person(c,"npc_0994")["skill"]==85.0 and Trade.person(c,"npc_0994")["elo"]==1000)
	assert(Trade.inventory(c,"npc_0995").is_empty())
	var p:=Trade.person(c,"npc_0995")
	c["skin_market"]["npc"]["npc_0995"]["balance"]=99
	assert(not Trade.register_npc(c,p,22))
	c["skin_market"]["npc"]["npc_0995"]["balance"]=100
	assert(Trade.register_npc(c,p,22))
	assert(p["elo"]==650 and p["skill"]==34.0 and p["matches"]==0)
	assert(c["skin_market"]["npc"]["npc_0995"]["balance"]==0)
	var original:=Trade.slot_uid(c,"you","main")
	assert(Trade.publish(c,"you",original,45,22,true))
	assert(Trade.publish(c,"you",original,60,22,true))
	assert(Trade.cancel(c,"you",original))
	assert(not Trade.purchase(c,"npc_0994",original,22))
	assert(Trade.publish(c,"you",uid,1000,22,true))
	assert(Trade.purchase(c,"npc_0994",uid,22))
	assert(Trade.find(c,"you",uid).is_empty())
	assert(Trade.find(c,"npc_0994",uid)["data"]["elo"]==3500)
	var acquired:=Trade.find(c,"npc_0994",uid)
	var alias: Dictionary=Accounts.state(c)["npc"][acquired["slot"]]
	alias["darknet_contract"]=true
	assert(not Trade.publish(c,"npc_0994",uid,1000,22))
	alias.erase("darknet_contract")
	assert(c["elo"]==1000 and not Accounts.signed_in(c))
	assert(not Trade.publish(c,"you",original,60,22))
	assert(Trade.publish(c,"you",original,60,22,true))
	assert(Trade.purchase(c,"npc_0994",original,22))
	assert(not Accounts.has_account(c))
	assert(not Trade.purchase(c,"npc_0994",original,22))
	c=JSON.parse_string(JSON.stringify(c))
	assert(not Accounts.has_account(c))
	assert(Trade.inventory(c,"you").is_empty())
	assert(Trade.inventory(c,"npc_0994").size()==3)
	assert(not Trade.can_purchase(c,"npc_0994","missing",22))
	assert(Accounts.create(c,"QA_return"))
	for n in [4,5]:
		var sold:=Trade.slot_uid(c,"you",Accounts.active_id(c))
		assert(not Trade.publish(c,"you",sold,1,22,true))
		c["elo"]=1000
		assert(Trade.publish(c,"you",sold,1,22,true))
		assert(Trade.purchase(c,"npc_0994",sold,22))
		assert(Trade.inventory(c,"npc_0994").size()==n)
		assert(Accounts.create(c,"QA_return%d"%n))
	var replacement:=Trade.slot_uid(c,"you",Accounts.active_id(c))
	assert(not Trade.publish(c,"you",replacement,1,22,true))
	assert(Trade.find(c,"you",replacement)["data"]["elo"]==650)
	c["elo"]=1000
	assert(Trade.publish(c,"you",replacement,1,22,true))
	assert(not Trade.purchase(c,"npc_0994",replacement,22))
	print("PASS: genuine account transfer, last-account loss, paid reentry, stable UID, rollback, commission and slot limit")
	quit()
