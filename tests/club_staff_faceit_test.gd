extends SceneTree
const Staff=preload("res://scripts/faceit_world/staff.gd")
const UI=preload("res://scripts/club_staff_ui.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const Art=preload("res://scripts/visual_assets.gd")

class Host extends Control:
	var opened:=""
	func _open_profile(id:String,tab:String)->void:
		assert(tab=="FACEIT")
		opened=id

func _initialize()->void:
	call_deferred("_run")

func _run()->void:
	quit(0 if _check() else 1)

func _check()->bool:
	var c:=preload("res://scripts/game_data.gd").fresh_career()
	assert(Staff.Streamers.roster_profile("npc_900014").name=="OverDrive")
	for id in Staff.Catalog.PEOPLE:
		if not id.begins_with("npc_staff_"):
			c.faceit_players.append({"id":id,"name":Staff.Catalog.PEOPLE[id].name,"elo":2850,"matches":25,"history":[]})
	var old:Dictionary={"id":"npc_coach_AUR","name":"Старый профиль","staff_start":9,"elo":2471,"matches":11,"history":[{"day":1}]}
	c.faceit_players.append(old)
	c.club_market={"clubs":{"AUR":{"coach_id":old.id}}}
	Staff.ensure(c)
	var total:int=Staff.Accounts.state(c).minted_elo
	assert(total>0)
	Staff.ensure(c)
	assert(c.faceit_players.size()==49 and Staff.Accounts.state(c).minted_elo==total)
	assert(c.club_market.clubs.AUR.coach_id=="npc_staff_9086" and old.matches==11 and old.elo==2471 and old.history==[{"day":1}])
	assert(not old.has("staff_start") and Staff.Directory.staff_tag(old).is_empty())
	var restored:Dictionary=JSON.parse_string(JSON.stringify(c))
	Staff.ensure(restored)
	assert(restored.faceit_players.size()==49 and int(Staff.Accounts.state(restored).minted_elo)==total)
	assert(Staff.profile(restored,"npc_coach_AUR").history.size()==1)
	assert(Staff.profile(restored,"npc_staff_9086").history.is_empty())
	var seen:={}
	var photos:={}
	var host:=Host.new()
	root.add_child(host)
	for tag in Staff.Directory.Scouts.STAFF:
		var strip:=UI.bar(host,tag,true)
		for slot in Staff.Directory.slots(tag):
			var cell:=strip.get_node("ClubScout" if slot.job=="Скаут" else "ClubCoach")
			var target:=str(slot.get("profile",slot.get("id","")))
			if target.is_empty():
				if slot.job=="Скаут":
					assert(Staff.Directory.Scouts.person(slot.id).faceit_no_account and cell.has_node("StaffProfile"))
				else:
					assert(tag in ["VRS036","VRS011","BCG"] and not cell.has_node("StaffProfile"))
				continue
			var p:=Staff.profile(c,target)
			assert(not p.is_empty() and not p.get("faceit_no_account",false))
			assert(not seen.has(p.name.to_lower()) and Staff.Directory.staff_tag(p)==tag)
			seen[p.name.to_lower()]=true
			var photo:=Art.facepack_texture(p.id)
			assert(photo!=null and photo.get_size()==Vector2(256,256))
			assert(Art.portrait(p.id)==photo and Staff.Directory.job(p)==slot.job)
			var digest:=photo.get_image().get_data().hex_encode().sha256_text()
			assert(not photos.has(digest))
			photos[digest]=true
			if slot.job=="Скаут":
				assert(Art.avatar("npc_scout_"+str(tag))==photo)
			assert(p.name==Staff.Catalog.PEOPLE[target].name)
			if not target.begins_with("npc_staff_"):
				assert(p.elo==2850 and p.matches==25 and Art.facepack_texture(p.id)!=null)
			else:
				assert(p.matches==0 and p.history.is_empty() and p.preferred_role in Staff.Roles.ROLES)
				assert(abs(int(p.development.age)-int(Staff.Catalog.PEOPLE[target].age))<=1)
			cell.get_node("StaffProfile").pressed.emit()
			assert(host.opened==p.id)
		strip.free()
	host.free()
	assert(seen.size()==48)
	print("STAFF profiles, portraits and links ",seen.size())
	# Pure preference samples, no simulation or calendar advancement.
	var counts:={"FACEIT":0,"DM":0,"AIM":0,"":0}
	for p in c.faceit_players:
		if not p.has("staff_start"): continue
		for date in range(1,101):
			var mode:=Activity.staff_mode(p,date)
			counts[mode]+=1
			var span:=Activity.staff_window(p,date)
			if mode.is_empty(): assert(span==Vector2i.ZERO)
			else: assert(span.x>=Activity.work_window(p,date).y and span.y>span.x and span.y<=1440)
	print("STAFF preferences ",counts)
	assert(counts.FACEIT>500 and counts.FACEIT<1500)
	assert(counts.DM>0 and counts.AIM>0 and counts.DM<250 and counts.AIM<250)
	return true
