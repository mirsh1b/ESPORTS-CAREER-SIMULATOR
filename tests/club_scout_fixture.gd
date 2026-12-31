extends RefCounted

const Accounts = preload("res://scripts/faceit_accounts.gd")
const Channels = preload("res://scripts/link_channel_store.gd")
const Consent = preload("res://scripts/link_faceit_connections.gd")
const Vacancy = preload("res://scripts/club_scout_vacancy.gd")
const Roles = preload("res://scripts/role_system.gd")
const Market = preload("res://scripts/club_market.gd")

# Isolated test data only. Pure, already-settled FACEIT scoreboards; never
# issue an invitation, add pro appearances, override an assessment or run RNG.
static func ranked(c: Dictionary,count: int,rating: float) -> void:
	var account: Dictionary=Accounts.state(c)["own"]["main"]
	var uid:=str(account["account_uid"])
	# Signing requires a connection. Use the actual private flow and never
	# publish this account to justify a scout dialogue in the fixture.
	var signed_in:=Accounts.sign_in(c,"main")
	var registered:=bool(Channels.state(c)["registered"]) or Channels.register(c,"Academy")
	var linked:=Consent.change_own(c,"main",uid,"CONNECT")
	assert(signed_in and registered and linked and not Consent.own_public(account))
	var archive:=preload("res://scripts/profile_match_archive.gd").state(c)
	if not archive.get("identity_by_match") is Dictionary: archive["identity_by_match"]={}
	c["faceit_history"]=[]
	for i in range(count):
		var serial:=int(archive.get("serial",0))+1
		while archive["maps"].has(str(serial)) or archive["identity_by_match"].has(str(serial)): serial+=1
		archive["serial"]=serial
		var key:=str(serial)
		var day:=maxi(1,int(c["day"])-count+1+i)
		var map_name: String=["MIRAGE","ANCIENT","NUKE"][i%3]
		var board: Array=[]
		var stamp: Dictionary={}
		for j in range(10):
			var id:="you" if j==0 else "npc_scout_fixture_%d"%j
			var before:=int(c["elo"]) if j==0 else 2300
			var change:=25 if j<5 else -25
			board.append({"id":id,"name":id,"team":int(j>=5),"rating":rating if j==0 else 1.0,
				"kills":15,"deaths":15,"assists":3,"damage":1600,
				"role":str(c.get("preferred_role","ENTRY")) if j==0 else "RIFLER",
				"elo_before":before,"elo_after":before+change,"elo_delta_actual":change})
			stamp[id]={"operator_id":id,"owner_id":id,"nick":id,
				"slot":"main" if j==0 else id,"account_uid":uid if j==0 else "faceit_primary_"+id}
		# Current-engine damage can exceed 100 per kill. Unversioned cards
		# with these values belong to the legacy combat rollback test.
		archive["maps"][key]={"combat_flow_version":3,"scoreboard":board,"day":day,"map":map_name,"our_score":13,"enemy_score":10}
		archive["identity_by_match"][key]=stamp
		var row: Dictionary=board[0].duplicate()
		row.merge({"won":true,"rounds":23,"day":day,"map":map_name,"score":"13:10","profile_match_id":key})
		c["faceit_history"].append(row)

# A legal five with one starter per position and a real rotation place.
# Keep the sponsor on the roster even when the seed listed him as a sixth.
# No fabricated invitation, grade, budget, salary or available applicant.
static func opening(c: Dictionary,club: Dictionary,sponsor: String="") -> void:
	var deals: Array=club["roster"]
	assert(deals.size()>=5)
	var chosen:=deals.slice(0,5)
	if not sponsor.is_empty() and not chosen.any(func(d): return d["id"]==sponsor):
		for extra in deals.slice(5):
			if extra["id"]!=sponsor: continue
			var target:=0
			for i in range(5):
				if chosen[i]["role"]==extra["role"]: target=i
			chosen[target]=extra
			break
	var missing: Array=Roles.ROLES.duplicate()
	var flexible: Array=[]
	for d in chosen:
		if d["role"] in missing: missing.erase(d["role"])
		else: flexible.append(d)
	for i in range(flexible.size()): flexible[i]["role"]=missing[i]
	club["roster"]=chosen
	var request:=Vacancy.position(Vacancy.plan(c,club,int(c["day"])),str(c["preferred_role"]))
	assert(request.get("seats")==2 and request.get("coverage")==1 and request["kind"]!="RENEW")

static func rotation(c: Dictionary,tier: int) -> void:
	var count:=0
	for club in Market.state(c)["clubs"].values():
		if club["tier"]!=tier or club["roster"].size()<5: continue
		opening(c,club)
		count+=1
		if count==3: break
	assert(count==3)
