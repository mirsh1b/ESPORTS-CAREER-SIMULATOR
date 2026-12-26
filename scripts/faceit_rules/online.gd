extends "res://scripts/faceit_rules/common.gd"

const Social = preload("res://scripts/faceit_rules/social.gd")

# This is simulated queue time, not the computer's clock.
static func online_at(id: String, day: int, hour: int) -> bool:
	var bucket := absi(("%s:%d" % [id, day]).hash()) % 100
	var limit := 75 if hour>=17 and hour<=23 else (48 if hour>=10 else (40 if hour<3 else 32))
	return bucket < limit

static func night_queue(hour: int) -> bool:
	return hour >= 22 or hour < 8

# Elite queues have a smaller population, so allow broader individual Elo gaps
# from the first stage. Keep the low-rating daytime queue narrow.
static func base_search_radius(elo: float) -> int:
	return RankedPolicy.base_radius(elo)

static func search_ranges(career: Dictionary, party: Array = []) -> Array:
	var total := float(career.get("elo",650))
	var count := 1
	for id in party:
		var profile := contact_profile(career,str(id))
		if not profile.is_empty():
			total += float(profile.get("elo",650))
			count += 1
	return RankedPolicy.ranges(total/float(count),Social.queue_hour(career))

static func available(career: Dictionary, id: String, day: int, minute: int) -> bool:
	return Activity.can_account(career,id,day,minute)

# Count actual people, never account aliases or a generated display number.
# Ready-to-play and in-session are separate, non-overlapping populations.
# Both the exact synchronous API and the budgeted presentation path use the
# same accumulator. Existing simulation callers never receive a coroutine.
static func _online_context(career: Dictionary) -> Dictionary:
	var human: Dictionary=career.get("shared_faceit_queue",{}).get("human",{})
	var phase:=str(human.get("phase",""))
	var reserved: Dictionary={}
	for raw in SharedQueue.reserved(career):
		reserved[Accounts.owner_id(str(raw))]=true
	var party: Dictionary={}
	if phase=="SEARCHING":
		for raw in human.get("party",[]):
			party[Accounts.owner_id(str(raw))]=true
	return {"day":int(career.get("day",1)),"minute":int(career.get("calendar",{}).get("minute",Social.queue_hour(career)*60)),"live":live_owners(career),"queue":SharedQueue.entries_of(career),"phase":phase,"reserved":reserved,"party":party,"seen":{},"available":0,"in_match":0,"accepting":0,"searching":0,"queue_elo_bands":[0,0,0,0],"queue_levels":[0,0,0,0,0,0,0,0,0,0]}

static func _online_scan(career: Dictionary,players: Array,begin: int,end: int,s: Dictionary,fixtures: Activity.FixtureView=null) -> void:
	var day:=int(s["day"])
	var minute:=int(s["minute"])
	var phase:=str(s["phase"])
	var live: Dictionary=s["live"]
	var reserved: Dictionary=s["reserved"]
	var queue: Dictionary=s["queue"]
	var party: Dictionary=s["party"]
	var seen: Dictionary=s["seen"]
	var track:=s.has("members")
	var members: Dictionary=s.get("members",{})
	var retired: Dictionary=career.get("npc_generations",{}).get("retired",{})
	var available:=int(s["available"])
	var in_match:=int(s["in_match"])
	var accepting:=int(s["accepting"])
	var searching:=int(s["searching"])
	var elo_bands: Array=s["queue_elo_bands"]
	var queue_levels: Array=s["queue_levels"]
	for i in range(begin,end):
		var p: Dictionary=players[i]
		var id:=Accounts.owner_id(str(p.get("id","")))
		if id.is_empty() or id=="you" or seen.has(id) or bool(p.get("faceit_no_account",false)) or p.has("retired_day") or bool(p.get("retired",false)) or retired.has(id): continue
		seen[id]=true
		var member:=Vector2i.ZERO
		if live.has(id) or (phase=="PLAYING" and reserved.has(id)):
			in_match+=1
			member.x=3
		elif reserved.has(id):
			accepting+=1
			member.x=4
		elif not Moderation.banned(career,id,day) and Activity.can_play(career,p,day,minute,false,fixtures):
			available+=1
			member.x=1
			if queue.has(id) or party.has(id):
				searching+=1
				var elo:=int(p.get("elo",650))
				member=Vector2i(2,elo)
				elo_bands[queue_elo_band(elo)]+=1
				queue_levels[level(elo)-1]+=1
		if track: members[id]=member
	s["available"]=available
	s["in_match"]=in_match
	s["accepting"]=accepting
	s["searching"]=searching

static func _online_finish(career: Dictionary,s: Dictionary) -> Dictionary:
	var available:=int(s["available"])
	var in_match:=int(s["in_match"])
	var accepting:=int(s["accepting"])
	var searching:=int(s["searching"])
	var phase:=str(s["phase"])
	var elo_bands: Array=s["queue_elo_bands"].duplicate()
	var queue_levels: Array=s["queue_levels"].duplicate()
	var self_online:=int(Accounts.signed_in(career))
	var self_match:=int(self_online>0 and phase=="PLAYING")
	var self_offer:=int(self_online>0 and phase=="OFFER")
	if self_online>0 and phase=="SEARCHING":
		searching+=1
		var own_elo:=int(career.get("elo",650))
		elo_bands[queue_elo_band(own_elo)]+=1
		queue_levels[level(own_elo)-1]+=1
	return {"online":available+in_match+accepting+self_online,"available":available,"in_session":in_match+accepting,"self":self_online,"in_match":in_match+self_match,"accepting":accepting+self_offer,"searching":searching,"queue_elo_bands":elo_bands,"queue_levels":queue_levels}

static func online_snapshot(career: Dictionary) -> Dictionary:
	var s:=_online_context(career)
	var players: Array=career.get("faceit_players",[])
	_online_scan(career,players,0,players.size(),s,Activity.fixture_view(int(s["minute"])))
	return _online_finish(career,s)

static func online_snapshot_cooperative(career: Dictionary,tree: SceneTree) -> Dictionary:
	var s:=_online_context(career)
	var players: Array=career.get("faceit_players",[])
	var slice_started:=Time.get_ticks_usec()
	# Share only team-wide fixture lookups; every owner's live availability
	# still runs the original predicate. Never carry the view across a yield.
	var fixtures:=Activity.fixture_view(int(s["minute"]))
	for begin in range(0,players.size(),16):
		_online_scan(career,players,begin,mini(begin+16,players.size()),s,fixtures)
		if Time.get_ticks_usec()-slice_started>=4000:
			fixtures=null
			await tree.process_frame
			fixtures=Activity.fixture_view(int(s["minute"]))
			slice_started=Time.get_ticks_usec()
	return _online_finish(career,s)

# Main-account rating for the owner-level queue, not a promise of lobby compatibility.
static func queue_elo_band(elo: int) -> int:
	if elo<1000: return 0
	if elo<2000: return 1
	if elo<3000: return 2
	return 3

# A runtime projection for the UI, never saved and never read by matchmaking.
# Keep the owner contribution, not a second NPC state machine. Queue and lobby
# events change only affected owners; time-dependent gates are reconciled on
# committed clock boundaries using exactly the original availability predicate.
static func _projection_context(career: Dictionary) -> Dictionary:
	var s:=_online_context(career)
	# Queue entries are mutable; only membership matters for this projection.
	s["queue"]=s["queue"].duplicate()
	s["members"]={}
	var roster: Array=career.get("faceit_players",[])
	s["roster_size"]=roster.size()
	s["roster"]=roster
	return s

static func online_projection(career: Dictionary) -> Dictionary:
	var s:=_projection_context(career)
	var players: Array=career.get("faceit_players",[])
	_online_scan(career,players,0,players.size(),s,Activity.fixture_view(int(s["minute"])))
	return s

static func online_projection_cooperative(career: Dictionary,tree: SceneTree,current: Callable=Callable()) -> Dictionary:
	var s:=_projection_context(career)
	var players: Array=career.get("faceit_players",[])
	var started:=Time.get_ticks_usec()
	var fixtures:=Activity.fixture_view(int(s["minute"]))
	for begin in range(0,players.size(),16):
		_online_scan(career,players,begin,mini(begin+16,players.size()),s,fixtures)
		if Time.get_ticks_usec()-started>=4000:
			fixtures=null
			await tree.process_frame
			# A navigation-only reader can become stale while yielding. The
			# authoritative calendar call supplies no guard and always finishes.
			if current.is_valid() and not current.call(): return {}
			fixtures=Activity.fixture_view(int(s["minute"]))
			started=Time.get_ticks_usec()
	return s

static func projection_population(career: Dictionary,s: Dictionary) -> Dictionary:
	return _online_finish(career,s)

static func _projection_contribution(s: Dictionary,row: Vector2i,delta: int) -> void:
	match row.x:
		1,2:
			s["available"]+=delta
			if row.x==2:
				s["searching"]+=delta
				s["queue_elo_bands"][queue_elo_band(row.y)]+=delta
				s["queue_levels"][level(row.y)-1]+=delta
		3: s["in_match"]+=delta
		4: s["accepting"]+=delta

# Called after a committed queue/lobby mutation at the same game minute.
# Membership changes are the event payload. Recheck affected owners with the
# normal scanner and subtract their previous contribution before adding the new.
static func online_projection_events(career: Dictionary,previous: Dictionary) -> Dictionary:
	var s:=_projection_context(career)
	if previous.is_empty() or int(previous.get("day",-1))!=int(s["day"]) or int(previous.get("minute",-1))!=int(s["minute"]) or int(previous.get("roster_size",-1))!=int(s["roster_size"]) or not is_same(previous.get("roster"),s["roster"]):
		return online_projection(career)
	var changed: Dictionary={}
	for field in ["queue","party","reserved","live"]:
		var old: Dictionary=previous[field]
		var current: Dictionary=s[field]
		for id in old:
			if not current.has(id): changed[id]=true
		for id in current:
			if not old.has(id): changed[id]=true
	if previous["phase"]!=s["phase"]:
		for id in previous["reserved"]: changed[id]=true
		for id in s["reserved"]: changed[id]=true
	# Keep the NPC-only counters; _online_finish adds the signed-in human
	# and copies the level arrays so repeated reads cannot accumulate the player.
	for field in ["available","in_match","accepting","searching"]:
		s[field]=previous[field]
	# Copy-on-write: no mutation of a previously published projection. A no-op
	# event can share the previous containers because subsequent writes detach.
	for field in ["queue_elo_bands","queue_levels","members"]:
		s[field]=previous[field] if changed.is_empty() else previous[field].duplicate()
	var members: Dictionary=s["members"]
	var fixtures:=Activity.fixture_view(int(s["minute"])) if not changed.is_empty() else null
	for raw in changed:
		var id:=str(raw)
		if id=="you" or id.is_empty(): continue
		var old_row: Vector2i=members.get(id,Vector2i.ZERO)
		_projection_contribution(s,old_row,-1)
		members.erase(id)
		var person:=Accounts.owner(career,id)
		if person.is_empty(): continue
		# A fresh seen set ensures the normal scanner will count this owner
		# once and reject retired or account-less people just like reconciliation.
		_online_scan(career,[person],0,1,s,fixtures)
	return s

static func online_count(career: Dictionary) -> int:
	return int(online_snapshot(career)["online"])

static func role_coverage(team: Array) -> int:
	var seen := {}
	for p in team:
		seen[str(p.get("preferred_role", "ENTRY"))] = true
	return seen.size()
