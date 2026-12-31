extends SceneTree
const Rules=preload("res://scripts/ranked_match_rules.gd")
const Common=preload("res://scripts/faceit_world/common.gd")
const Archive=preload("res://scripts/profile_match_archive.gd")
const Review=preload("res://scripts/club_scout_review.gd")
const Recovery=preload("res://scripts/combat_history_recovery.gd")
const Evidence=preload("res://scripts/identity_ranked_person_evidence.gd")
const Encounters=preload("res://scripts/identity_encounters.gd")
const Cold=preload("res://scripts/cold_match_archive.gd")
const Receipt=preload("res://scripts/identity_background_receipt.gd")
const Detail=preload("res://scripts/profile_match_details_ui.gd")
const Refunds=preload("res://scripts/faceit_refund_ledger.gd")
const Results=preload("res://scripts/faceit_result_recovery.gd")
const ProfileElo=preload("res://scripts/profile_skill_elo.gd")

func _fixture() -> Dictionary:
	var board:=[]
	var stamp:={}
	for j in 10:
		var id:="npc_%04d"%j
		var amount:=20 if j<5 else -20
		board.append({"id":id,"team":int(j>=5),"name":id,"elo_before":1006,"elo_after":1006+amount,
			"elo_delta_actual":amount,"role":"AWP","rating":1.1,"kills":10,"damage":975,"rounds":23})
		stamp[id]={"operator_id":id,"slot":id,"account_uid":"faceit_primary_"+id,"nick":id,"owner_id":id}
	var card:={"scoreboard":board,"day":34,"map":"ANCIENT","our_score":13,"enemy_score":10}
	return {"day":35,"elo":1004,"matches":955,"combat_history_recovery_v1":Recovery.VERSION,
		"profile_match_archive":{"maps":{"1":card},"identity_by_match":{"1":stamp}}}

func _view(c: Dictionary) -> Dictionary:
	return {"day":35,"cards":c.profile_match_archive.maps,"stamps":c.profile_match_archive.identity_by_match,
		"sides":{},"reports":{},"official":{},"main":{}}

func _report(c: Dictionary,index: int) -> Dictionary:
	var row: Dictionary=c.profile_match_archive.maps["1"].scoreboard[index].duplicate()
	row.merge({"won":index<5,"profile_match_id":"1","map":"ANCIENT","day":34})
	return Review.report(_view(c),{"id":row.id,"history":[row],"preferred_role":"AWP"})

func _rollback_once() -> void:
	var c:=_fixture()
	c.erase("combat_history_recovery_v1")
	var card: Dictionary=c.profile_match_archive.maps["1"]
	var row: Dictionary=card.scoreboard[0]
	row.merge({"id":"you","kills":1,"damage":1264,"elo_before":1004,"elo_after":980,"elo_delta_actual":-24},true)
	card.our_score=35
	card.enemy_score=37
	c.matches=956
	c.elo=2957
	var entry:=row.duplicate()
	entry.merge({"profile_match_id":"1","day":34,"won":false,"rounds":72},true)
	c.faceit_history=[entry]
	c.match_archive=[entry.duplicate()]
	var migration:=Recovery.migrate(c)
	assert(migration.changed and migration.matches==1 and c.matches==955 and c.elo==2981)
	assert(c.faceit_history.is_empty() and c.match_archive.is_empty())
	var saved: Dictionary=JSON.parse_string(JSON.stringify(c))
	assert(Cold.card(saved.profile_match_archive,"1").combat_rollback_v1)
	assert(not Recovery.migrate(saved).changed and saved.matches==955 and saved.elo==2981)
	print("PASS one rollback across two references, retained card, reload 955 / 2981")

func _initialize() -> void:
	_rollback_once()
	var c:=_fixture()
	var a: Dictionary=c.profile_match_archive
	var card: Dictionary=a.maps["1"]
	var row: Dictionary=card.scoreboard[5].duplicate()
	var hash_before:=Receipt._card_hash(card,a.identity_by_match["1"])
	var person:={"id":row.id,"elo":993,"matches":0,"history":[]}
	Common._append(person,row,22)
	assert(row.elo_at_start==1006 and row.elo_external_delta==-13)
	assert(person.elo==1015 and row.elo_before==993 and row.elo_after==1015 and row.elo_delta_actual==22)
	assert(Rules.settled(row))
	Archive.record_elo(c,"1",row)
	assert(card.scoreboard[5].elo_at_start==1006 and Rules.settled(card.scoreboard[5]))
	assert(not hash_before.is_empty() and Receipt._card_hash(card,a.identity_by_match["1"])==hash_before)
	assert(_report(c,0).opposition==1006)
	var floor_row:={"elo_before":501}
	Rules.settle(floor_row,402,400)
	assert(floor_row.elo_delta_actual==-2 and floor_row.elo_external_delta==-99 and Rules.settled(floor_row))
	Rules.settle(floor_row,501,512)
	assert(not floor_row.has("elo_at_start") and not floor_row.has("elo_external_delta"))
	print("PASS settlement, separate kickoff and correction, receipt and floor")
	c=_fixture()
	card=c.profile_match_archive.maps["1"]
	card.scoreboard[5].elo_delta_actual=-33
	assert(_report(c,0).ranked==1 and _report(c,5).ranked==0)
	assert(Review._ranked_card(_view(c),"1").members.size()==9)
	card.scoreboard[5].erase("elo_after")
	assert(_report(c,0).ranked==0)
	card.scoreboard[5].elo_after=986
	c.profile_match_archive.identity_by_match["1"]["npc_0005"].account_uid="faceit_primary_npc_0000"
	assert(_report(c,0).ranked==0)
	print("PASS isolate inconsistent participant, reject unfinished or duplicate identity")
	c=_fixture()
	a=c.profile_match_archive
	card=a.maps["1"]
	card.scoreboard[0].damage=2000
	assert(Recovery._bad_card(card) and Rules.invalid_legacy(card))
	assert(_report(c,0).ranked==0 and Evidence.summary(c,"npc_0000").maps==0)
	assert(Refunds._rolled_back(c,{"match_id":"1"}))
	card.combat_flow_version=3
	assert(not Refunds._rolled_back(c,{"match_id":"1"}))
	assert(not Rules.invalid_legacy(card) and _report(c,0).ranked==1)
	card.erase("combat_flow_version")
	var frozen:=card.duplicate(true)
	Cold.archive_unreferenced(a,{})
	assert(Refunds._rolled_back(c,{"match_id":"1"}))
	assert(Cold.has_id(a,"1") and Cold.card(a,"1")==frozen)
	assert(Encounters._prepare_match(c,"1",35).is_empty())
	for i in 2: assert(not Recovery.migrate(c).changed)
	assert(c.elo==1004 and c.matches==955 and Cold.card(a,"1")==frozen)
	print("PASS legacy hot/cold exclusion, modern exception, idempotent recovery")
	quit()
