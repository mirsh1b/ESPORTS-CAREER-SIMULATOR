extends SceneTree
const Mail = preload("res://scripts/player_mail.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Tryouts = preload("res://scripts/club_tryouts.gd")
const Network = preload("res://scripts/career_network.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
var game: Control
var body: Control

func _initialize() -> void:
	call_deferred("_run")

func press(id: String) -> void:
	var button := body.find_child(id,true,false) as Button
	assert(is_instance_valid(button) and not button.disabled and button.is_visible_in_tree(),"Unavailable "+id)
	button.pressed.emit()
	await process_frame
	await process_frame

func letter(c: Dictionary,kind: String,tag: String) -> Dictionary:
	for m in Mail.state(c)["messages"]:
		if m["kind"]==kind and m["tag"]==tag: return m
	return {}

# Use a copy of the real initialized world, never change the user's career.
# Controlled scoreboards exercise the ordinary three-map trial decision.
func check_club_referral(source: Dictionary) -> void:
	var c := source.duplicate(true)
	var p := Pro.state(c)
	for key in ["contract","trial","loan"]:
		p[key]={}
	p["invitations"]=[]
	p["offers"]=[]
	p["professionalism"]=85.0
	p["tournament_maps"]=15
	c["matches"]=50
	c["elo"]=2200
	preload("res://tests/club_scout_fixture.gd").ranked(c,20,1.20)
	var dev: Dictionary=c["development"]
	for key in dev["attributes"]:
		dev["attributes"][key]=65.0
	dev["consistency"]=85.0
	for key in c["role_skills"]:
		c["role_skills"][key]=70.0
	var social := Rules.social(c)
	var sponsor_id := ""
	var tag := ""
	for person in c["faceit_players"]:
		var id := str(person["id"])
		var club_tag := str(person.get("career_life",{}).get("club",""))
		var club: Dictionary=c.get("club_market",{}).get("clubs",{}).get(club_tag,{})
		if int(club.get("tier",-1))==0 and Network.valid_person(c,social,id):
			for row in club.get("roster",[]):
				if str(row.get("id",""))==id:
					sponsor_id=id
					tag=club_tag
					break
		if not sponsor_id.is_empty(): break
	assert(not sponsor_id.is_empty(),"No T3 sponsor in initialized world")
	if not sponsor_id in social["friends"]:
		social["friends"].append(sponsor_id)
	social["friend_links"][sponsor_id]={"day":1,"contact_days":15,"earned_level":4,"matches_at_start":0}
	Dialogue.bond(social,sponsor_id)["trust"]=95
	Dialogue.bond(social,sponsor_id)["tension"]=0
	Network.state(c)["club_until"].erase(tag)
	var club: Dictionary=c["club_market"]["clubs"][tag]
	preload("res://tests/club_scout_fixture.gd").opening(c,club,sponsor_id)
	social.shared_matches[sponsor_id]={"played":5,"our_rated":5,"our_rating_sum":5.75,"wins":3,"recent":[{"day":c.day}]}
	# First confirm that a friend cannot bypass the club's budget.
	club["cash"]=0
	assert(not Pro.recommended_trial(c,sponsor_id))
	club["cash"]=10000000
	# Or the minimum experience requirements.
	c["matches"]=0
	assert(not Pro.recommended_trial(c,sponsor_id))
	c["matches"]=50
	var sponsor_only:={"roster":[{"id":sponsor_id}]}
	var shared: Dictionary=social.shared_matches[sponsor_id]
	shared.played=4
	shared.our_rated=4
	assert(Tryouts.recommend_human(c,sponsor_only).is_empty())
	assert(not Pro.recommended_trial(c,sponsor_id))
	shared.played=5
	shared.our_rated=5
	shared.our_rating_sum=5.74
	assert(Tryouts.recommend_human(c,sponsor_only).is_empty())
	assert(not Pro.recommended_trial(c,sponsor_id))
	shared.our_rating_sum=5.75
	assert(Tryouts.recommend_human(c,sponsor_only).get("recommended_by")==sponsor_id)
	assert(Pro.recommended_trial(c,sponsor_id),"Qualified player was not referred")
	assert(not Pro.recommended_trial(c,sponsor_id),"Duplicate trial")
	var invite: Dictionary=p["invitations"][0]
	assert(invite["source"]=="NETWORK" and invite["recommended_by"]==sponsor_id)
	assert(not letter(c,"TRIAL",tag).is_empty())
	assert(Pro.start_trial(c,tag))
	assert(p["trial"]["recommended_by"]==sponsor_id)
	var fail := c.duplicate(true)
	var result := {"player_rating":0.45,"won":false,"opponent":"Trial opponent","map":"MIRAGE","our_score":5,"enemy_score":13}
	for i in range(3):
		Pro.record(fail,true,result)
	assert(Pro.state(fail)["trial"].is_empty() and Pro.state(fail)["offers"].is_empty(),"Friendship guaranteed a contract despite poor performance")
	var failed:=Pro.state(fail)
	assert(not Pro.ScoutDesk.can_review(failed,tag,c.day+29,c.day+1))
	assert(Pro.ScoutDesk.can_review(failed,tag,c.day+30,c.day+1))
	result["player_rating"]=1.25
	result["won"]=true
	result["our_score"]=13
	result["enemy_score"]=5
	for i in range(3):
		Pro.record(c,true,result)
	assert(p["trial"]["offer"] and p["offers"].size()==1)
	assert(p["offers"][0]["recommended_by"]==sponsor_id)
	assert(Pro.sign(c,tag),"Qualified trial did not produce a signable contract")
	assert(p["contract"]["recommended_by"]==sponsor_id)
	print("PASS: actual club recommendation, budget/experience gates, failed and successful three-map trial, contract provenance")

func _aim_mail_label(id: String) -> String:
	var label := body.find_child(id,true,false) as Label
	assert(label!=null,"Missing mailbox label "+id)
	return label.text

func _check_aim_monthly_mail(c: Dictionary) -> void:
	var old_monthly: Variant = c.get("aim_monthly")
	var monthlies: Dictionary = old_monthly.duplicate(true) if old_monthly is Dictionary else {}
	monthlies["archives"] = [{"start":1,"end":31,"tracked_from":1,"closed_day":32,"matches":26,"rows":[{"id":"fixture_winner","name":"QA","elo":501,"played":26,"wins":20,"losses":6},{"id":"you","name":"MailProbe","elo":421,"played":26,"wins":6,"losses":20}],"fund":400,"awards":{"fixture_winner":250,"you":150},"paid_days":{"fixture_winner":32,"you":32}}]
	c["aim_monthly"] = monthlies
	var before_credit := int(c.get("pro_career",{}).get("balance",0))
	var before_archive := JSON.stringify(monthlies["archives"])
	var legacy := "Февраль 2027: итоги за 9 дуэлей. Сохранённый текст старого уведомления."
	var samples := [
		{"id":"paid","date":32,"detail":"","terms":{"month":1,"rank":2,"elo":421,"played":26,"prize":150}},
		{"id":"no_award","date":63,"detail":"","terms":{"month":32.0,"rank":993.0,"elo":20.0,"played":8.0,"prize":0.0}},
		{"id":"legacy","date":91,"detail":legacy,"terms":{}},
	]
	for sample in samples:
		Mail.send(c,"qa_aim_monthly_"+str(sample["id"]),"INFO","AIM HUB","AIM_MONTHLY_RESULT",str(sample["detail"]),"",0,int(sample["date"]),sample["terms"])
		var m: Dictionary = Mail.state(c)["messages"][0]
		assert(not m["read"])
		game.call("_show_page","INBOX")
		await process_frame
		await process_frame
		await press("MailFilter_ALL")
		await press("MailOpen_"+str(m["id"]))
		assert(m["read"] and m["terms"]==sample["terms"])
		if sample["id"]=="legacy":
			assert(body.find_child("MailAimMonthly",true,false)==null and _aim_mail_label("MailAimMonthlyLegacyText")==legacy)
		else:
			assert(body.find_child("MailAimMonthly",true,false)!=null)
			var paid: bool = sample["id"]=="paid"
			assert(_aim_mail_label("MailAimMonthlyPeriod")==("Декабрь 2026" if paid else "Январь 2027"))
			assert(_aim_mail_label("MailAimMonthlyRank")==("#2" if paid else "#993"))
			assert(_aim_mail_label("MailAimMonthlyElo")==("421" if paid else "20"))
			assert(_aim_mail_label("MailAimMonthlyDuels")==("26" if paid else "8"))
			assert(_aim_mail_label("MailAimMonthlyPrize")==("$150" if paid else "$0"))
			assert(_aim_mail_label("MailAimMonthlySettlement")==("Зачислено на баланс · 01.01.2027" if paid else "Без денежного приза."))
			assert(_aim_mail_label("MailAimMonthlyNote").contains("Общий AIM Elo сохранён"))
			var archive_link := body.find_child("MailEvent",true,false) as Button
			if paid: assert(archive_link!=null and archive_link.text=="Итоги этого месяца")
		await press("MailClose")
		assert(body.find_child("MailList",true,false)!=null)
	assert(int(c.get("pro_career",{}).get("balance",0))==before_credit and JSON.stringify(monthlies["archives"])==before_archive)
	if old_monthly==null: c.erase("aim_monthly")
	else: c["aim_monthly"] = old_monthly
	print("PASS: structured AIM month paid and zero-prize cards, exact old letter, unchanged archive/payment, normal mailbox read/back")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var folder := "user://mail_test_%d" % Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	var file := FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"MailProbe","elo":1550,"day":100}))
	file.close()
	var menu := (load("res://scenes/menu.tscn") as PackedScene).instantiate() as Control
	menu.set("settings_path",folder.path_join("settings.cfg"))
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu)
	current_scene=menu
	var deadline := Time.get_ticks_msec()+30000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline: await process_frame
	assert(bool(menu.get("menu_boot_complete")))
	menu.call("_open_slot",1)
	deadline=Time.get_ticks_msec()+120000
	while current_scene==menu and Time.get_ticks_msec()<deadline: await process_frame
	assert(current_scene!=menu and current_scene!=null)
	game=current_scene as Control
	assert(bool(game.get("startup_complete")))
	await preload("res://tests/career_computer.gd").enter(self)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1280,720)
	var c: Dictionary=game.get("career")
	var p := Pro.state(c)
	p["invitations"]=[{"tag":"POL","expires":110},{"tag":"NAVI","expires":110}]
	p["offers"]=[{"tag":"NTH","tier":"T3","expires":101,"daily":20,"duration":56,"win_bonus":10}]
	p["trial"]={}
	Mail.sync(c)
	# Stress the retention policy with a separate copy, so UI fixture
	# ordering and save round-trip assertions stay unchanged.
	var flood := c.duplicate(true)
	var preserved := letter(flood,"TRIAL","POL")
	var preserved_id := int(preserved["id"])
	for i in range(Mail.LIMIT+20):
		Mail.send(flood,"flood:%d"%i,"INFO","Test","NOTICE")
	assert(Mail.state(flood)["messages"].size()==Mail.LIMIT)
	assert(not Mail.find(flood,preserved_id).is_empty(),"Active invitation evicted by routine notices")
	assert(not Mail.opportunity(flood,Mail.find(flood,preserved_id)).is_empty())
	# Repair a legacy save whose active letter was evicted before this fix.
	Mail.state(flood)["messages"].erase(Mail.find(flood,preserved_id))
	assert(Mail.state(flood)["seen"].has(Mail.opportunity_key("TRIAL","POL",110)))
	Mail.sync(flood)
	var repaired := letter(flood,"TRIAL","POL")
	assert(not repaired.is_empty() and not Mail.opportunity(flood,repaired).is_empty())
	var count: int = Mail.state(flood)["messages"].size()
	Mail.sync(flood)
	assert(Mail.state(flood)["messages"].size()==count)
	# Flood past the dedup index limit too. No duplicate actionable mail.
	for i in range(Mail.LIMIT*5):
		Mail.send(flood,"index-flood:%d"%i,"INFO","Test","NOTICE")
	Mail.sync(flood)
	var copies := 0
	for m in Mail.state(flood)["messages"]:
		if m["kind"]=="TRIAL" and m["tag"]=="POL":
			copies+=1
	assert(copies==1,"Duplicate active invitation after dedup index pruning")
	var before: int = Mail.state(c)["messages"].size()
	Mail.sync(c)
	assert(Mail.state(c)["messages"].size()==before,"Duplicate mail")
	var a := letter(c,"TRIAL","POL")
	var b := letter(c,"TRIAL","NAVI")
	var offer := letter(c,"OFFER","NTH")
	assert(not a.is_empty() and not b.is_empty() and not offer.is_empty())
	game.call("_show_page","INBOX")
	await process_frame
	await process_frame
	body=game.get("page_container")
	assert(body.find_child("PlayerMailbox",true,false)!=null)
	assert(body.find_child("MailList",true,false)!=null and body.find_child("MailDetail",true,false)==null)
	assert(body.get_child_count()==2,"Mailbox must contain only the title and letter list")
	assert(body.find_child("MailPrev",true,false)==null,"Do not show pagination for one page")
	await press("MailFilter_NETWORK")
	var network_box := body.find_child("PlayerMailbox",true,false) as VBoxContainer
	assert(network_box!=null and network_box.find_child("MailList",true,false)!=null)
	for child in network_box.get_children():
		assert(not child is Label,"The connections folder must contain letters, not statistics")
	await press("MailFilter_OFFERS")
	assert(body.find_child("MailDeadline_"+str(offer["id"]),true,false)!=null)
	await press("MailOpen_"+str(b["id"]))
	assert(body.find_child("MailExpiryDetail",true,false)!=null)
	assert(b["read"])
	assert(body.find_child("MailList",true,false)==null and body.find_child("MailDetail",true,false)!=null)
	assert(body.find_child("MailFilter_ALL",true,false)==null)
	await press("MailDecline")
	assert(b["status"]=="DECLINED" and p["invitations"].size()==1)
	await press("MailClose")
	assert(body.find_child("MailList",true,false)!=null and body.find_child("MailDetail",true,false)==null)
	await press("MailOpen_"+str(a["id"]))
	await press("MailAccept")
	assert(a["status"]=="ACCEPTED" and p["trial"]["tag"]=="POL")
	await press("MailClose")
	await press("MailOpen_"+str(offer["id"]))
	assert(body.find_child("MailAccept",true,false)!=null)
	var archive_offer := body.find_child("MailArchive",true,false) as Button
	assert(archive_offer!=null and archive_offer.disabled and archive_offer.tooltip_text.contains("\n"))
	if DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/mail-contract-1280.png")==OK)
	c["day"]=101
	Mail.sync(c)
	assert(offer["status"]=="EXPIRED")
	game.call("_show_page","INBOX")
	await process_frame
	await process_frame
	assert(body.find_child("MailAccept",true,false)==null)
	await press("MailArchive")
	assert(offer["archived"])
	await press("MailFilter_ARCHIVE")
	await press("MailOpen_"+str(offer["id"]))
	await press("MailArchive")
	assert(not offer["archived"])
	# Exercise the real contract action, not merely the presence of its button.
	var accounts=preload("res://scripts/faceit_accounts.gd")
	var channels=preload("res://scripts/link_channel_store.gd")
	var consent=preload("res://scripts/link_faceit_connections.gd")
	assert(accounts.sign_in(c,"main"))
	if not channels.state(c).registered: assert(channels.register(c,"MailProbe"))
	assert(consent.change_own(c,"main",accounts.state(c).own.main.account_uid,"CONNECT"))
	assert(Pro.profile_link_ready(c))
	var deal := Pro.terms("LBC")
	deal["expires"]=111
	deal["win_bonus"]=1
	p["offers"]=[deal]
	Mail.sync(c)
	var signing := letter(c,"OFFER","LBC")
	assert(not signing.is_empty())
	game.call("_show_page","INBOX")
	await process_frame
	await process_frame
	await press("MailFilter_ALL")
	await press("MailOpen_"+str(signing["id"]))
	await press("MailAccept")
	assert(signing["status"]=="ACCEPTED" and p["contract"]["tag"]=="LBC","Signing from mailbox did not create contract")
	await press("MailClose")
	# Real NPC profiles and an actual incoming request, then the new mailbox
	# folder and accept button. This is not a fake informational letter.
	var social := Rules.social(c)
	var contacts: Array = []
	for person in c["faceit_players"]:
		var id := str(person["id"])
		if not id in social["friends"] and Network.valid_person(c,social,id):
			contacts.append(person)
		if contacts.size()==2:
			break
	assert(contacts.size()==2)
	var sponsor: Dictionary = contacts[0]
	var target: Dictionary = contacts[1]
	var sponsor_id := str(sponsor["id"])
	var target_id := str(target["id"])
	social["friends"].append(sponsor_id)
	social["friend_links"][sponsor_id]={"day":1,"contact_days":15,"earned_level":4,"matches_at_start":0}
	Dialogue.bond(social,sponsor_id)["trust"]=90
	Dialogue.bond(social,sponsor_id)["tension"]=0
	for pair in [[sponsor,target],[target,sponsor]]:
		var life: Dictionary=pair[0]["career_life"]
		if not life.has("social_bonds"): life["social_bonds"]={}
		life["social_bonds"][pair[1]["id"]]={"status":"FRIEND","trust":85,"tension":0,"since":1}
	social["friend_requests"].erase(target_id)
	social["friend_cooldown"].erase(target_id)
	assert(Network.introduce(c,social,sponsor_id,target_id))
	var introduction := letter(c,"INTRO",target_id)
	assert(not introduction.is_empty())
	game.call("_show_page","INBOX")
	await process_frame
	await process_frame
	await press("MailFilter_NETWORK")
	await press("MailOpen_"+str(introduction["id"]))
	assert(body.find_child("MailContact",true,false)!=null)
	await press("MailAccept")
	assert(introduction["status"]=="ACCEPTED" and target_id in social["friends"])
	await press("MailClose")
	await press("MailFilter_ALL")
	await press("MailReadAll")
	assert(Mail.unread(c)==0)
	assert(saves.call("save_career",c))
	var loaded: Dictionary=saves.call("load_career")
	assert(Mail.find(loaded,int(a["id"]))["status"]=="ACCEPTED")
	assert(Mail.unread(loaded)==0)
	assert(Mail.find(loaded,int(introduction["id"]))["status"]=="ACCEPTED")
	assert(target_id in Rules.social(loaded)["friends"])
	check_club_referral(loaded)
	assert(Pro.state(loaded)["contract"]["tag"]=="LBC" and Mail.find(loaded,int(signing["id"]))["status"]=="ACCEPTED")
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/mail-inbox-1280.png")==OK)
	await _check_aim_monthly_mail(c)
	var planner=preload("res://scripts/career_planner.gd")
	planner.Contract.state(c)["dm_coach_until"]=planner.DM.stamp(c)+planner.Coach.TERM
	# Exercise the new career scouting accordion and live planning preview
	# within the same initialized real game, in both languages and sizes.
	for resolution in [Vector2i(1280,720),Vector2i(1600,900)]:
		root.size=resolution
		game.call("_set_ui_preferences","ru" if resolution.x==1280 else "en",1.0,false,false)
		game.call("_show_page","CAREER")
		await process_frame
		await process_frame
		body=game.get("page_container")
		await press("CareerTabDYNAMICS")
		assert(body.find_child("CareerDynamicsViewsTabs",true,false)!=null)
		await press("CareerDynamicsViewsTab2")
		if body.find_child("ScoutTierT3",true,false)!=null: await press("ScoutTierT3")
		var factors := body.find_child("ScoutFactors_T3",true,false) as Control
		assert(factors!=null and not factors.visible and factors.get_child_count()==9)
		await press("ScoutToggle_T3")
		assert(factors.visible)
		await press("ScoutToggle_T3")
		assert(not factors.visible)
		assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
		game.call("_show_page","CALENDAR")
		await process_frame
		await process_frame
		body=game.get("page_container")
		var workload := body.find_child("PlannerWorkload",true,false) as Label
		var matches := body.find_child("PlannerMatchCount",true,false) as SpinBox
		assert(workload!=null and matches!=null)
		var old := workload.text
		var original := matches.value
		matches.value=0 if original>0 else 1
		assert(workload.text!=old)
		matches.value=original
		assert(workload.text==old)
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png("res://test-output/mail-planner-%d.png"%resolution.x)==OK)
	print("PASS: career scouting accordion, deadline labels and live planner workload at two resolutions")
	game.queue_free()
	await process_frame
	saves.call("leave_slot")
	assert(saves.call("delete_slot",1))
	print("PASS: real career mailbox, deduplication, independent decline, trial acceptance, expiry, archive, read counts and save round trip")
	# Normal window closing stops music before the audio server exits.
	# Exercise the same cleanup for a test-driven shutdown.
	var music := root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"):
		music.call("shutdown")
		await create_timer(0.2).timeout
	quit()
