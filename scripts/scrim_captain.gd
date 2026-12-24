extends RefCounted

const Room=preload("res://scripts/team_scrims.gd")
const Ballot=preload("res://scripts/mix_ballot.gd")
const Mail=preload("res://scripts/player_mail.gd")
const Market=preload("res://scripts/club_market.gd")
const Activity=preload("res://scripts/npc_activity.gd")

# Use the actual five, including role cover, rather than a reserve IGL.
static func identity(c: Dictionary,context: Dictionary={}) -> String:
	var tag:=Room.key(c)
	if tag.is_empty(): return ""
	if c.pro_career.contract.is_empty(): return Ballot.captain(c)
	if int(c.pro_career.get("bench_since",0))>0: return ""
	if context.is_empty(): context=Market.lineup_context(c,true)
	var appointed:=str(context.clubs.get(tag,{}).get("captain",""))
	var leader:=""
	for member in Market.lineup(c,tag,true,Callable(),context,true):
		if member.id==appointed: return appointed
		if member.role=="IGL" or (leader.is_empty() and member.id!="you"):
			leader=member.id
	return leader

static func nickname(c: Dictionary,id: String) -> String:
	if id=="you": return "Ты"
	if id.is_empty(): return "Капитан"
	return str(Room.Team.A.owner(c,id).get("name","Капитан"))

static func _announce(c: Dictionary,slot: Dictionary) -> void:
	var author:=Ballot.Inbox.author(c,slot.captain_id)
	var message:="Договорился о праке с %s. Играем %s в %s на %s. В момент старта подтверди участие."%[
		slot.name,Room.Calendar.date_text(slot.day),Room.Calendar.clock_text(slot.start),slot.map]
	Mail.send(c,"scrim:"+slot.id,"CAREER",nickname(c,slot.captain_id),"SCRIM_BOOKED",message,slot.club)
	if author.is_empty(): return
	author.merge({"at":(int(c.day)-1)*1440+int(c.calendar.minute),"event":"SCRIM","kind":"NPC","text":message})
	Ballot.Groups.append(c,Ballot.Groups.team_key(c),author)

static func _free(c: Dictionary,tag: String,day: int) -> bool:
	if Activity.LifePhase.offseason(day): return false
	var schedule:=Room.Team.pro_schedule(c,tag,day)
	return not schedule.fixture and not schedule.rest_day

# The daily plan supplies incoming offers. Also look ahead when there is no
# booking yet, so the player doesn't need to open the site to start a search.
static func tick(c: Dictionary) -> void:
	var club:=Room.key(c)
	if club.is_empty() or c.get("_world_generation_active",false): return
	var life:=Room.Team.state(c)
	var pro: bool=not c.pro_career.contract.is_empty()
	var roster: Dictionary=c.get("club_market",{}).get("clubs",{}).get(club,{}) if pro else Ballot.team(c)
	var stamp:=[c.day,club,c.get("preferred_role",""),roster.get("captain",""),roster.get("roster",[]).size(),
		c.pro_career.get("bench_since",0),not c.pro_career.get("trial",{}).is_empty(),life.plan.get("invites",[]).size()]
	if life.get("captain_review",[])==stamp: return
	life["captain_review"]=stamp
	if int(c.pro_career.get("bench_since",0))>0 or (not pro and not Ballot.ready(c)): return
	if Room.Team.Injuries.blocked(c,c.day): return
	var context:=Market.lineup_context(c,true) if pro else {}
	var leader:=identity(c,context)
	if leader in ["","you"]: return
	Room.reconcile(c)
	var booked:=Room.upcoming(c)
	var today:=booked.any(func(s):return s.day==c.day)
	for offer in Room.invitations(c):
		if today or (pro and (not _free(c,club,c.day) or not _free(c,offer.rival,c.day))):
			offer["answered"]=true
			continue
		var result:=Room._request(c,offer.rival,offer.day,offer.start,offer.map,true,leader,context)
		offer["answered"]=true
		if result.ok:
			_announce(c,result.slot)
			today=true
	if today or not booked.is_empty(): return
	var times: Array=[870,1080,960,1140] if pro else [1080,1140,1200,1110]
	var weekdays: Array=[1,3,4] if pro else [3,4]
	for day in range(int(c.day)+1,int(c.day)+Room.Slots.DAYS):
		if not Activity.weekday(day) in weekdays: continue
		if pro and day>=int(c.pro_career.contract.end): break
		if pro and not _free(c,club,day): continue
		var rivals:=Room.opponents(c,day)
		if rivals.is_empty(): break
		var seed:=("%s/%d"%[leader,day]).hash()
		for i in 4:
			var at: int=times[posmod(seed+i,times.size())]
			var rival: Dictionary=rivals[i%rivals.size()]
			if pro and not _free(c,rival.tag,day): continue
			var map_name: String=Room.Team.Attr.MAPS[posmod(seed+i,Room.Team.Attr.MAPS.size())]
			var result:=Room._request(c,rival.tag,day,at,map_name,false,leader,context)
			if result.ok:
				_announce(c,result.slot)
				return
