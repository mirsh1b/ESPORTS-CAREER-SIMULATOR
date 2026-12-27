extends SceneTree

const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Mod = preload("res://scripts/faceit_moderation.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Calendar = preload("res://scripts/career_calendar.gd")

func _initialize() -> void:
	var c := Data.fresh_career()
	World.ensure_world(c)
	var aliases: Dictionary = Accounts.state(c)["npc"]
	assert(not aliases.is_empty())
	var id := str(aliases.keys()[0])
	var owner := Accounts.owner_id(id)
	var social := Rules.social(c)
	social["rivals"][id] = {"played": 1, "wins": 0}
	social["moderation_encounters"] = {id: 1}
	assert(not Accounts.can_investigate(c, id, "ASK"))
	assert(Accounts.investigate_method(c, id, "HISTORY"))
	assert(not Accounts.investigate_method(c, id, "STYLE"))
	social["shared_matches"][id] = {"played":6,"wins":5,"recent":[],"conflicts":0}
	social["bonds"][id] = {"trust":85}
	social["friend_requests"][id] = {"status":"INCOMING","due":int(c["day"])+3}
	assert(Rules.respond_friend(c,id,true))
	for day in range(2, 60):
		if not str(Accounts.investigation(c, id)["revealed"]).is_empty():
			break
		c["day"] = day
		assert(Accounts.investigate_method(c, id, "STYLE" if day % 3 == 0 else ("CONTACTS" if day % 3 == 1 else "ASK")))
	assert(Accounts.investigation(c, id)["revealed"] == owner)
	assert(Accounts.investigation(c, id)["confidence"] == 100)
	var day := int(c["day"])
	social["moderation_encounters"][id] = day
	assert(Mod.submit_player(c, id, "SMURFING"))
	assert(not Mod.submit_player(c, id, "SMURFING"))
	assert(not Mod.submit_player(c, "you", "SMURFING"))
	assert(Mod._submit(c, "npc_0001", id, "SMURFING", day))
	assert(Mod._submit(c, "npc_0002", id, "SMURFING", day + 1))
	Mod.review(c, day + 2)
	assert(Mod.personal_cases(c)[0]["status"] == "PENDING")
	Mod.review(c, day + 3)
	assert(Mod.personal_cases(c)[0]["status"] != "PENDING")
	var rng := RandomNumberGenerator.new()
	rng.seed = 182713
	var sanctions := 0
	for j in range(50000):
		sanctions += int(rng.randf() < Mod.BAN_CHANCE)
	assert(sanctions > 100 and sanctions < 400)
	assert(not Mod._verified(c, "npc_0000", "SMURFING"))
	assert(not Mod._verified(c, id, "CHEATING"))
	assert(Mod._verified(c, id, "SMURFING"))
	# Exercise the actual review branch deterministically, without changing production odds.
	var forced := Data.fresh_career()
	World.ensure_world(forced)
	var key := Mod._case_key(id, "SMURFING")
	var serial := 1
	while serial < 10000:
		rng.seed = ("%s/%d/%d" % [key, serial, 4]).hash()
		if rng.randf() < Mod.BAN_CHANCE:
			break
		serial += 1
	assert(serial < 10000)
	Mod.state(forced)["serial"] = serial - 1
	assert(Mod._submit(forced, "npc_0000", id, "SMURFING", 1))
	assert(Mod._submit(forced, "npc_0001", id, "SMURFING", 2))
	assert(Mod._submit(forced, "npc_0002", id, "SMURFING", 2))
	Mod.review(forced, 4)
	assert(Mod.banned(forced, id, 4))
	assert(Mod.state(forced)["total_bans"] == 1)
	forced["day"]=4
	var details := Mod.ban_details(forced,id)
	assert(details["reason"]=="SMURFING" and int(details["started"])==4)
	assert(int(details["until"])==Mod.ban_until(forced,owner))
	var copy: Dictionary = JSON.parse_string(JSON.stringify(forced))
	assert(Mod.ban_details(copy,id)==details)
	copy["faceit_moderation"].erase("ban_details")
	assert(Mod.ban_details(copy,id)["reason"]=="SMURFING")
	copy["day"]=int(details["until"])
	assert(Mod.ban_details(copy,id).is_empty())
	assert(Calendar.date_text(78)=="16.02.2027")
	# Low Elo and ordinary stats alone cannot substantiate a cheating case.
	assert(not Mod._verified(forced,"npc_0000","CHEATING"))

	Mod.review(forced, 4)
	assert(Mod.state(forced)["total_bans"] == 1)
	Mod.state(c)["bans"][owner] = day + 10
	c["day"] = day + 4
	assert(Mod.banned(c, id) and Mod.banned(c, owner))
	assert(World.make_lobby(c, [id], "MIRAGE", 42).is_empty())
	var lobby := World.make_lobby(c, [], "MIRAGE", 42)
	for p in lobby["ours"] + lobby["theirs"]:
		assert(Accounts.owner_id(str(p["id"])) != owner)
	Mod.state(c)["bans"]["you"] = day + 10
	assert(World.make_lobby(c, [], "MIRAGE", 42).is_empty())
	assert(not Calendar.reason(c, "FACEIT").is_empty())
	c["pro_career"]["balance"] = Accounts.REGISTRATION_FEE
	assert(Accounts.create(c, "Mod_Test_Alt"))
	assert(c["pro_career"]["balance"] == 0)
	assert(Mod.banned(c, "you"))
	var restored: Dictionary = JSON.parse_string(JSON.stringify(c))
	assert(Mod.banned(restored, "you"))
	assert(not Mod.banned(restored, "you", day + 10))
	# Actual losses, duplicate claims, wrong teams, wins and account switching.
	var refund := Data.fresh_career()
	World.ensure_world(refund)
	var target := str(Accounts.state(refund)["npc"].keys()[0])
	var other := str(Accounts.state(refund)["npc"].keys()[1])
	var match_lobby := {"ours":[{"id":"you"}],"theirs":[{"id":target},{"id":other}]}
	refund["elo"] = 400
	refund["matches"] = 1
	refund["match_archive"] = [{"number":1,"delta":-7}]
	Mod.record_player_loss(refund,match_lobby,{"won":false,"elo_delta":-7})
	Mod.record_player_loss(refund,match_lobby,{"won":false,"elo_delta":-7})
	refund["matches"] = 2
	Mod.record_player_loss(refund,match_lobby,{"won":true,"elo_delta":25})
	refund["matches"] = 3
	Mod.record_player_loss(refund,{"ours":[{"id":"you"},{"id":target}],"theirs":[]},{"won":false,"elo_delta":-25})
	assert(Mod.state(refund)["loss_ledger"].size()==2)
	assert(Mod._submit(refund,"you:main",target,"SMURFING",1))
	assert(Mod._submit(refund,"you:main",other,"SMURFING",1))
	for accused in [target,other]:
		assert(Mod._submit(refund,"npc_0001",accused,"SMURFING",2))
		assert(Mod._submit(refund,"npc_0002",accused,"SMURFING",2))
	assert(Mod._submit(refund,"you:main",target,"CHEATING",1))
	assert(Mod._submit(refund,"npc_0001",target,"CHEATING",2))
	assert(Mod._submit(refund,"npc_0002",target,"CHEATING",2))
	refund["pro_career"]["balance"] = Accounts.REGISTRATION_FEE
	assert(Accounts.create(refund,"Refund_Alt"))
	assert(refund["pro_career"]["balance"] == 0)
	var alt_elo := int(refund["elo"])
	# Persist pending claims and then review on another account.
	refund = JSON.parse_string(JSON.stringify(refund))
	Mod.review(refund,4)
	assert(int(refund["elo"])==alt_elo)
	assert(int(Accounts.primary(refund,"elo",0))==407)
	assert(int(Mod.state(refund)["total_refunded_elo"])==7)
	assert(Accounts.switch(refund,"main"))
	assert(int(refund["elo"])==407 and int(refund["match_archive"][0]["elo_refunded"])==7)
	assert(int(refund["matches"])==3)
	Mod.review(refund,5)
	assert(int(refund["elo"])==407)
	var credited := 0
	for item in Mod.personal_cases(refund):
		credited += int(item["elo_refund"])
	assert(credited==7)
	var mail_count := 0
	for message in refund["player_mail"]["messages"]:
		if message["subject"]=="FACEIT_ELO_REFUND": mail_count += 1
	assert(mail_count==1)
	print("PASS: exact FACEIT Elo refund, save/reload, account isolation and no double compensation")
	print("PASS: staged investigation, report cooldown, independent reporters, delayed review, rare sanction rate, ban enforcement, account switching and save.")
	quit()
