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
	for id in Staff.Directory.COACH_CLUBS:
		c.faceit_players.append({"id":id,"name":Staff.Directory.COACHES[Staff.Directory.COACH_CLUBS[id]],"elo":2850,"matches":25,"history":[]})
	Staff.ensure(c)
	var total:int=Staff.Accounts.state(c).minted_elo
	assert(total>0)
	Staff.ensure(c)
	assert(c.faceit_players.size()==96 and Staff.Accounts.state(c).minted_elo==total)
	var seen:={}
	var host:=Host.new()
	root.add_child(host)
	for tag in Staff.Directory.COACHES:
		var strip:=UI.bar(host,tag,true)
		for slot in Staff.Directory.slots(tag):
			var p:=Staff.profile(c,slot.id)
			assert(not p.is_empty() and not p.get("faceit_no_account",false))
			assert(not seen.has(p.name.to_lower()) and Staff.Directory.staff_tag(p)==tag)
			seen[p.name.to_lower()]=true
			assert(Art.facepack_texture(p.id)!=null)
			if Staff.Directory.COACH_CLUBS.has(slot.id):
				assert(p.elo==2850 and p.matches==25)
			else:
				assert(p.matches==0 and p.history.is_empty() and p.preferred_role in Staff.Roles.ROLES)
			var cell:=strip.get_node("ClubScout" if slot.job=="Скаут" else "ClubCoach")
			cell.get_node("StaffProfile").pressed.emit()
			assert(host.opened==p.id)
		strip.free()
	host.free()
	print("STAFF profiles, portraits and links ",seen.size())
	# Pure preference samples, no simulation or calendar advancement.
	var counts:={"FACEIT":0,"DM":0,"AIM":0,"":0}
	for p in c.faceit_players:
		for date in range(1,101):
			var mode:=Activity.staff_mode(p,date)
			counts[mode]+=1
			var span:=Activity.staff_window(p,date)
			if mode.is_empty(): assert(span==Vector2i.ZERO)
			else: assert(span.x>=Activity.work_window(p,date).y and span.y>span.x and span.y<=1440)
	print("STAFF preferences ",counts)
	assert(counts.FACEIT>1000 and counts.FACEIT<3000)
	assert(counts.DM>0 and counts.AIM>0 and counts.DM<500 and counts.AIM<500)
	return true
