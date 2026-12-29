extends SceneTree
const Privacy = preload("res://scripts/link_faceit_connections.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
func _initialize() -> void:
	var p := {"id":"npc_0001","name":"Player One","elo":2000,"link_faceit_public_uid":"faceit_primary_npc_0001"}
	var q := {"id":"npc_0002","name":"Player Two","elo":2000}
	var a := {"account_uid":"faceit_you_main","owner":"you"}
	var b := {"account_uid":"faceit_you_alt_1","owner":"you"}
	var c := {"faceit_players":[p,q],"faceit_accounts":{"account_schema_v5":true,"own":{"main":a,"alt_1":b},"npc":{},"active":"main","signed_in":true},"link_channels":{"registered":true,"nickname":"Test User","link_uid":"link:you"}}
	var you := {"id":"you"}
	var before := c.duplicate(true)
	var verification:=Privacy.visibility_snapshot(c)
	check(Privacy.person_fields_visible(c,p,"you",verification),"verified public account")
	check(not Privacy.person_fields_visible(c,q,"you",verification),"private account stays hidden")
	var conflict:=c.duplicate(true)
	conflict.faceit_players[1].faceit_account_uid="faceit_primary_npc_0001"
	check(not Privacy.person_fields_visible(conflict,p,"you",Privacy.visibility_snapshot(conflict)),"conflicting UID stays hidden")
	check(Privacy.public_npc(c,p),"public NPC")
	check(not Privacy.public_npc(c,q),"private NPC")
	check(c==before,"read-only")
	check(not Privacy.visible(c,you),"not connected")
	check(not Privacy.change_own(c,"main",a.account_uid,"PUBLISH"),"cannot publish without connection")
	check(not Privacy.change_own(c,"alt_1",b.account_uid,"CONNECT"),"inactive cannot connect")
	check(Privacy.change_own(c,"main",a.account_uid,"CONNECT"),"connect")
	check(Privacy.visible(c,you),"owner sees private")
	check(not Privacy.visible(c,you,q.id),"other cannot see private")
	check(Privacy.change_own(c,"main",a.account_uid,"PUBLISH"),"publish")
	check(Privacy.visible(c,you,q.id),"public visible")
	check(not Privacy.own_connected(c,"alt_1"),"other slot private")
	var saved: Dictionary=JSON.parse_string(JSON.stringify(c))
	check(Privacy.visible(saved,you,q.id),"JSON roundtrip")
	c.faceit_accounts.signed_in=false
	check(not Privacy.change_own(c,"main",a.account_uid,"PUBLISH"),"signed out cannot publish")
	check(Privacy.change_own(c,"main",a.account_uid,"HIDE"),"signed out can hide")
	check(not Privacy.visible(c,you,q.id),"hide")
	c.faceit_accounts.signed_in=true
	check(Privacy.change_own(c,"main",a.account_uid,"PUBLISH"),"republish")
	c.darknet_service={"active":{"uid":a.account_uid,"slot":"main","client":q.id,"kind":"BOOST"}}
	check(not Privacy.visible(c,you),"loan blocked")
	check(not Privacy.change_own(c,"main",a.account_uid,"CONNECT"),"loan cannot connect")
	check(Privacy.change_own(c,"main",a.account_uid,"DISCONNECT"),"loan can revoke")
	c.erase("darknet_service")
	check(not Privacy.visible(c,you),"return needs consent")
	c.faceit_accounts.npc["npc_alt_0002_1"]={"owner":q.id,"account_uid":a.account_uid}
	check(not Privacy.change_own(c,"main",a.account_uid,"CONNECT"),"duplicate UID fails closed")
	c.faceit_accounts.npc.clear()
	p.faceit_account_uid="changed_uid"
	check(not Privacy.public_npc(c,p),"stale NPC marker")
	p.erase("faceit_account_uid")
	p.locked=true
	check(not Privacy.public_npc(c,p),"locked NPC")
	p.erase("locked")
	p.retired_day=7
	check(not Privacy.public_npc(c,p),"retired NPC")
	p.erase("retired_day")
	c.darknet_service={"npc_active":[]}
	check(not Privacy.public_npc(c,p),"malformed loan state")
	c.erase("darknet_service")
	check(not Privacy.change_own(c,"main","stale_uid","CONNECT"),"stale callback")
	c.link_channels.link_uid="wrong"
	check(not Privacy.change_own(c,"main",a.account_uid,"CONNECT"),"invalid LINK identity")
	check(not Privacy.public_npc(c,{"id":"npc_alt_0001_1","name":"Alt","is_alias":true}),"alias private")
	c.link_channels.link_uid="link:you"
	check(Privacy.change_own(c,"main",a.account_uid,"CONNECT"),"reconnect")
	check(Privacy.share_own(c,"main",a.account_uid,q.id,true),"selective own consent")
	check(Privacy.visible(c,you,q.id),"recipient sees connection")
	check(not Privacy.visible(c,you,p.id),"other observer cannot see")
	check(not Privacy.own_public(a),"selective not public")
	check(not Privacy.share_own(c,"main",a.account_uid,"npc_alt_0001_1",true),"invalid recipient")
	var snapshot: Dictionary=JSON.parse_string(JSON.stringify(c))
	check(Privacy.visible(snapshot,you,q.id),"selective JSON persistence")
	c.faceit_accounts.active="alt_1"
	check(not Privacy.visible(c,you,q.id),"different slot not disclosed")
	check(Privacy.share_own(c,"main",a.account_uid,q.id,false),"inactive revoke")
	c.faceit_accounts.active="main"
	check(not Privacy.visible(c,you,q.id),"revocation")
	check(Privacy.share_own(c,"main",a.account_uid,q.id,true),"grant again")
	check(Privacy.change_own(c,"main",a.account_uid,"DISCONNECT"),"disconnect removes grant")
	check(not a.has("link_disclosure"),"no stale recipient")
	var puid := Privacy.primary_uid(p)
	var stale := p.duplicate(true)
	check(Privacy.change_npc(c,p.id,puid,"HIDE"),"NPC hide")
	check(not Privacy.public_npc(c,stale),"stale public profile denied")
	check(Privacy.npc_visible(c,p,p.id),"NPC own private")
	check(not Privacy.npc_visible(c,p,"you"),"private NPC not visible")
	check(Privacy.share_npc(c,p.id,puid,"you",true),"NPC selective grant")
	check(Privacy.visible(c,p),"player receives disclosure")
	check(not Privacy.npc_visible(c,p,q.id),"other NPC denied")
	check(not Privacy.public_npc(c,p),"grant not public")
	check(Privacy.share_npc(c,p.id,puid,"you",false),"NPC revoke")
	check(not Privacy.visible(c,p),"NPC revoke effective")
	check(Privacy.change_npc(c,p.id,puid,"PUBLISH"),"NPC publish")
	check(Privacy.visible(c,p,q.id),"NPC public")
	check(Privacy.change_npc(c,p.id,puid,"DISCONNECT"),"NPC disconnect")
	check(not Privacy.visible(c,p),"NPC disconnect effective")
	p.account_buyer=true
	check(Privacy.change_npc(c,p.id,puid,"CONNECT"),"legal purchased NPC account can connect")
	check(Privacy.change_npc(c,p.id,puid,"PUBLISH"),"legal purchased NPC account can publish")
	check(Privacy.public_npc(c,p),"same explicit rules")
	p.faceit_account_uid="other_uid"
	check(not Privacy.visible(c,p),"changed UID invalidates consent")
	print("IDENTITY_PRIVACY checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
