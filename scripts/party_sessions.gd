extends RefCounted
const Rules = preload("res://scripts/faceit_rules.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
const World = preload("res://scripts/faceit_world.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Queue = preload("res://scripts/shared_faceit_queue.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Portal = preload("res://scripts/faceit_portal.gd")
const Series = preload("res://scripts/party_series.gd")
const Motion = preload("res://scripts/ui_motion.gd")
const Decisions = preload("res://scripts/npc_party_decisions.gd")

static func state(c: Dictionary) -> Dictionary:
	return _session_state(Rules.social(c))

static func _session_state(social: Dictionary) -> Dictionary:
	if not social.get("party_sessions") is Dictionary:
		social["party_sessions"] = {"plans":{},"stacks":{}}
	var s: Dictionary = social["party_sessions"]
	for key in ["plans","stacks","requests","breaks"]:
		if not s.get(key) is Dictionary: s[key] = {}
	return s

# A live party is not persisted across career reloads. Remove only the
# active session/guest permission; appointments and saved stacks survive.
static func clear_departed(c: Dictionary,members: Array) -> void:
	if members.is_empty() or not Accounts.has_account(c): return
	var social := Rules.social(c)
	var session: Variant=social.get("party_sessions")
	for id in members:
		social["requeue_until"].erase(id)
		if session is Dictionary:
			for field in ["breaks","series"]:
				var rows: Variant=session.get(field)
				if rows is Dictionary: rows.erase(id)

static func member_uid(c: Dictionary,id: String) -> String:
	var p:=Rules.contact_profile(c,id)
	if p.is_empty(): return ""
	return str(p.get("account_uid",p.get("faceit_account_uid",id)))

# Do not reset the deadline on redraws, failed searches, or repeated breaks.
# A known return can extend this waiting period, but only within the existing
# two-hour autonomous LFG session horizon.
static func sync_idle(c: Dictionary,party: Array,waiting: Dictionary,reset: bool=false) -> void:
	var removed: Array=[]
	for id in waiting.keys():
		if not id in party:
			removed.append(id)
			waiting.erase(id)
	clear_departed(c,removed)
	if party.is_empty(): return
	var now:=Dialogue.minute(c)
	var known_return:=now
	var live:=Rules.live_owners(c)
	for raw in party:
		var id:=str(raw)
		var pause:=Rules.party_break(c,id,Rules.presence(c,id,party,live))
		if not pause.is_empty(): known_return=maxi(known_return,int(pause["until"]))
	for raw in party:
		var id:=str(raw)
		var budget:=Decisions.waiting_budget(Accounts.owner_id(id))
		if not waiting.has(id):
			waiting[id]={"uid":member_uid(c,id),"since":now,"until":now+budget,"played":0}
		elif reset and not member_replaced(c,waiting,id):
			waiting[id]["since"]=now
			waiting[id]["until"]=now+budget
		var row: Dictionary=waiting[id]
		var deadline:=mini(int(row["since"])+120,known_return+budget)
		# Extend only for a real break; using the current time would make
		# every ordinary tick renew the deadline forever.
		if known_return>now and now<int(row["until"]): row["until"]=maxi(int(row["until"]),deadline)

static func idle_expired(waiting: Dictionary,id: String,now: int) -> bool:
	return waiting.has(id) and now>=int(waiting[id]["until"])

static func member_replaced(c: Dictionary,waiting: Dictionary,id: String) -> bool:
	if not waiting.has(id): return false
	var uid:=member_uid(c,id)
	return uid.is_empty() or uid!=str(waiting[id]["uid"])

# Same continuation choice as autonomous NPC stacks. An agreed series
# or a valid paid contract keeps its terms and ordinary availability gates.
static func decide_own_rematch(c: Dictionary,party: Array,waiting: Dictionary,won: bool) -> Array:
	var departed: Array=[]
	var social:=Rules.social(c)
	var sessions: Dictionary=social.get("party_sessions",{})
	var series: Dictionary=sessions.get("series",{})
	var now:=Dialogue.minute(c)
	for raw in party.duplicate():
		var id:=str(raw)
		if not waiting.has(id) or member_replaced(c,waiting,id): continue
		var row: Dictionary=waiting[id]
		var played:=int(row.get("played",0))+1
		row["played"]=played
		if series.has(id) or Rules.paid_partner(c,id): continue
		var person:=Accounts.owner(c,id)
		if Queue.LFG.wants_next(person,now,played,won): continue
		Series.say(c,id,"Я на этом закончу, спасибо за игру.","I'm done for now, thanks for the game.","BUSY")
		party.erase(id)
		departed.append(id)
	clear_departed(c,departed)
	return departed

static func eligible(c: Dictionary,id: String) -> bool:
	var social:=Rules.social(c)
	return id in social["friends"] and _eligible_friend(c,id,social)

# The hub already iterates the account's normalized friend list. Do not
# rerun migration, offer expiration and team reconciliation for each row.
static func _eligible_friend(c: Dictionary,id: String,s: Dictionary) -> bool:
	var p := Accounts.owner(c,id)
	if Rules.Social._blocked(s,id) or id in s["muted"] or p.is_empty() or p.has("retired_day") or Moderation.banned(c,id): return false
	var b := Dialogue.bond(s,id)
	return int(b["trust"])>20 and int(b["tension"])<80 and not bool(p.get("faceit_no_account",false))

# Forecast only: future matches, fatigue and commitments may change availability.
static func next_slot(c: Dictionary,id: String,window: int = 0) -> int:
	if not eligible(c,id): return -1
	var now := Dialogue.minute(c)
	var p := Accounts.owner(c,id)
	var start := (floori(float(now)/30.0)+1)*30
	for at in range(start,now+1440*3,30):
		var day := floori(float(at)/1440.0)+1
		var minute := posmod(at,1440)
		if window>0 and (day!=int(c["day"])+window-1 or minute<1080): continue
		if minute<Calendar.MORNING or minute>=Calendar.NIGHT-45: continue
		if Activity.can_play(c,p,day,minute): return at
	return -1

static func schedule(c: Dictionary,id: String,window: int = 0,requested: int = 0, exact_at: int = -1) -> bool:
	if not Accounts.signed_in(c) or not eligible(c,id): return false
	# Forecasts must not promise a meeting that current rating rules forbid.
	var profile := Rules.contact_profile(c,id)
	if profile.is_empty(): return false
	if not Rules.party_rating_compatible(c,profile) and not Rules._current_team_mate(c,id) and not Rules.mixed_friend_day(c,Rules.social(c),id): return false
	var session := state(c)
	var plans: Dictionary = session["plans"]
	if int(session["requests"].get(id,-1))==int(c["day"]): return false
	if plans.has(id) or plans.size()>=4: return false
	var at := next_slot(c,id,window) if exact_at<0 else exact_at
	if at<0: return false
	if exact_at>=0:
		var now := Dialogue.minute(c)
		var minute := posmod(at,1440)
		if at<=now or at>now+1440*3 or minute<Calendar.MORNING or minute>=Calendar.NIGHT-45: return false
		if not Activity.can_play(c,Accounts.owner(c,id),floori(float(at)/1440.0)+1,minute): return false
	var target := Series.capacity(c,id,at,requested) if requested>0 else 0
	if requested>0 and target<=0: return false
	var s := Rules.social(c)
	var bond := Dialogue.bond(s,id)
	var chance := clampf(0.35+float(bond["trust"])*0.007+float(bond["chemistry"])*0.002-float(bond["tension"])*0.006,0.1,0.95)
	var day := int(c["day"])
	var roll := float(posmod((id+str(day)+"/appointment").hash(),1000))/1000.0
	session["requests"][id] = day
	if roll>=chance: return false
	plans[id] = {"at":at,"expires":at+90,"notified":false,"owns_invite":false,"target":target}
	return true

static func cancel(c: Dictionary,id: String) -> void:
	var plans: Dictionary = state(c)["plans"]
	if not plans.has(id): return
	var plan: Dictionary = plans[id]
	var social := Rules.social(c)
	if bool(plan.get("owns_invite",false)) and int(social["invite_expiry"].get(id,-1))==int(plan.get("invite_day",-2)):
		social["invites"].erase(id)
		social["invite_expiry"].erase(id)
	plans.erase(id)

# Activate before the first match can start; declining removes the pending agreement.
static func resolve_plan(c: Dictionary,id: String,accepted: bool) -> void:
	var social := Rules.social(c)
	if not social.has("party_sessions"): return
	var session := state(c)
	var plan: Dictionary = session["plans"].get(id,{})
	if plan.is_empty(): return
	var now := Dialogue.minute(c)
	if not accepted or now>=int(plan["expires"]) or not eligible(c,id):
		cancel(c,id)
		return
	if now<int(plan["at"]): return
	var target := int(plan.get("target",0))
	if target>0 and not Series.active(session).has(id) and Rules.presence(c,id) in ["ONLINE","ON BREAK",Queue.STATUS] and Rules.party_reason(c,id).is_empty():
		var n := Series.start(c,session,id,target)
		if n>0: Series.say(c,id,"Давай сыграем до %d матч(а)." % n,"Let’s play up to %d game(s)." % n)
	cancel(c,id)

static func tick(c: Dictionary,party: Array) -> void:
	if not Accounts.signed_in(c): return
	var social := Rules.social(c)
	if not social.has("party_sessions") and party.is_empty(): return
	var session := state(c)
	var plans: Dictionary = session["plans"]
	var now := Dialogue.minute(c)
	Series.tick(c,session,party)
	for id in session["requests"].keys():
		if int(session["requests"][id])<int(c["day"]): session["requests"].erase(id)
	for raw in plans.keys():
		var id := str(raw)
		var plan: Dictionary = plans[id]
		if now>=int(plan["expires"]) or not eligible(c,id):
			cancel(c,id)
			continue
		if id in party:
			resolve_plan(c,id,true)
			continue
		if now<int(plan["at"]) or bool(plan["notified"]) or party.size()>=World.PARTY_LIMIT or social["invites"].size()>=3: continue
		if not Rules.party_accept_reason(c,id).is_empty(): continue
		var proposed := party.duplicate()
		proposed.append(id)
		if not Rules.validate_party(c,proposed).is_empty(): continue
		if not id in social["invites"]:
			social["invites"].append(id)
			social["invite_expiry"][id] = int(c["day"])+1
			plan["owns_invite"] = true
			plan["invite_day"] = int(c["day"])+1
			Series.say(c,id,"Я освободился, готов к нашей игре!","I’m free and ready for our game!")
		plan["notified"] = true
	var breaks: Dictionary = session["breaks"]
	for id in breaks.keys():
		if not id in party: breaks.erase(id)
	for raw in party:
		var id := str(raw)
		var status := Rules.presence(c,id,party)
		var pause := Rules.party_break(c,id,status)
		if not pause.is_empty():
			var until := int(pause["until"])
			if not breaks.has(id) and pause["reason"]!="REST":
				var ru := "Отойду поесть." if pause["reason"]=="MEAL" else "Ненадолго отойду по делам."
				var en := "Grabbing some food." if pause["reason"]=="MEAL" else "Need to step away briefly."
				Series.say(c,id,ru+" Вернусь примерно в "+time_text(until)+".",en+" Back around "+time_text(until)+".","BUSY")
			breaks[id] = until
		elif breaks.has(id):
			if now<=int(breaks[id])+120 and status in ["PARTY","ONLINE",Queue.STATUS] and Rules.party_reason(c,id).is_empty():
				Series.say(c,id,"Я вернулся с перерыва. Готов к следующей катке!","Back from my break. Ready for the next game!")
			breaks.erase(id)

static func break_caption(c: Dictionary,id: String,ru: bool) -> String:
	var pause := Rules.party_break(c,id,Rules.presence(c,id))
	if pause.is_empty(): return ""
	return Rules.party_absence_label(str(pause["reason"]),ru)+(" · около " if ru else " · around ")+time_text(int(pause["until"]))

static func break_wait_possible(c: Dictionary,party: Array) -> bool:
	var has_break := false
	for raw in party:
		var id := str(raw)
		var status := Rules.presence(c,id,party)
		if not Rules.party_break(c,id,status).is_empty():
			has_break = true
		elif not status in ["ONLINE","PARTY",Queue.STATUS]:
			return false
	return has_break

static func refresh_wait_ui(ui) -> void:
	ui.clock_refresh_due=true
	ui.clock_refresh_not_before=Time.get_ticks_msec()+20

static func wait_for_break(ui) -> void:
	if ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running or ui.clock_running or not break_wait_possible(ui.career,ui.party_ids): return
	ui.set_meta("party_waiting",ui.party_ids.duplicate())
	ui._toggle_clock()
	if not ui.clock_running: ui.remove_meta("party_waiting")
	refresh_wait_ui(ui)

static func cancel_wait(ui) -> void:
	if not ui.has_meta("party_waiting"): return
	ui._pause_clock(true,true)
	refresh_wait_ui(ui)

static func finish_wait(ui) -> void:
	if not ui.has_meta("party_waiting"): return
	var same: bool = ui.get_meta("party_waiting")==ui.party_ids
	if not ui.clock_running or not same or not break_wait_possible(ui.career,ui.party_ids):
		var ready: bool = same and not ui.party_ids.is_empty()
		for raw in ui.party_ids:
			if Rules.presence(ui.career,str(raw),ui.party_ids) not in ["ONLINE","PARTY",Queue.STATUS]: ready=false
		ui.remove_meta("party_waiting")
		if ui.clock_running: ui._pause_clock()
		if ready: ui.social_notice=Portal.words(ui,"All teammates are back. Ready to search.","Все напарники вернулись. Можно искать матч.")
		refresh_wait_ui(ui)

static func save_stack(c: Dictionary,title: String,members: Array) -> bool:
	var name := title.strip_edges()
	if name.length()<2 or name.length()>24 or members.is_empty() or members.size()>World.PARTY_LIMIT: return false
	var stacks: Dictionary = state(c)["stacks"]
	if stacks.size()>=5 and not stacks.has(name): return false
	var owners := {}
	for raw in members:
		var id := str(raw)
		var owner := Accounts.owner_id(id)
		if owners.has(owner) or not eligible(c,id): return false
		owners[owner]=true
	if stacks.has(name): return false
	for existing in stacks.values():
		if same_members(existing["members"],members): return false
	stacks[name]={"members":members.duplicate(),"matches":0,"wins":0,"last_day":0}
	return true

static func same_members(a: Array,b: Array) -> bool:
	if a.size()!=b.size(): return false
	for id in a:
		if not id in b: return false
	return true

static func record_match(c: Dictionary,party: Array,won: bool) -> void:
	if not Rules.social(c).has("party_sessions"): return
	var session := state(c)
	Series.record(session,party)
	for stack in session["stacks"].values():
		if same_members(stack["members"],party):
			stack["matches"] = int(stack["matches"])+1
			stack["wins"] = int(stack["wins"])+int(won)
			stack["last_day"] = int(c["day"])

# Reject an oversized saved roster as a whole. Never silently invite only
# its first members, trim the save, or drop someone from the live party.
static func _stack_fits(members: Array,party: Array) -> bool:
	if members.size()>World.PARTY_LIMIT: return false
	var proposed:=party.duplicate()
	for id in members:
		if id not in proposed: proposed.append(id)
	return proposed.size()<=World.PARTY_LIMIT

static func invite_stack(c: Dictionary,name: String,party: Array) -> int:
	if not Accounts.signed_in(c): return 0
	var stack: Dictionary = state(c)["stacks"].get(name,{})
	if not _stack_fits(stack.get("members",[]),party): return 0
	var joined := 0
	for raw in stack.get("members",[]):
		var id := str(raw)
		if id in party or party.size()>=World.PARTY_LIMIT or not eligible(c,id): continue
		var proposed := party.duplicate()
		proposed.append(id)
		if not Rules.validate_party(c,proposed).is_empty() or not Rules.party_invite_reason(c,id).is_empty(): continue
		if Rules.request_party(c,id,true,false)!="PARTY INVITATION ACCEPTED": continue
		Queue.leave(c,id,Dialogue.minute(c))
		party.append(id)
		joined+=1
	return joined

static func candidates(c: Dictionary,query: String,role: String,availability: String = "ANY") -> Array:
	var result: Array = []
	var q := query.strip_edges().to_lower()
	var social := Rules.social(c)
	var elo := int(c.get("elo",650))
	var live := Rules.live_owners(c) if availability=="ONLINE" else {}
	for p in c.get("faceit_players",[]):
		var id := str(p.get("id",""))
		var diff := absi(int(p.get("elo",650))-elo)
		if id in social["blocked"] or id in social["muted"] or Moderation.banned(c,id) or bool(p.get("faceit_no_account",false)) or p.has("retired_day") or not Rules.party_rating_compatible(c,p): continue
		var nickname := str(p.get("faceit_name",p.get("name",id)))
		if not q.is_empty() and not nickname.to_lower().contains(q): continue
		if role!="ANY" and str(p.get("preferred_role",""))!=role: continue
		if availability=="ONLINE" and Rules.presence(c,id,[],live) not in ["ONLINE",Queue.STATUS]: continue
		if availability in ["MORNING","DAY","NIGHT"] and Activity.chronotype(p)!=availability: continue
		result.append({"id":id,"name":nickname,"elo":int(p.get("elo",650)),"role":str(p.get("preferred_role","")),"score":diff-100*int(id in social["friends"])-mini(80,int(social["shared_matches"].get(id,{}).get("played",0))*10)})
	result.sort_custom(func(a,b): return int(a["score"])<int(b["score"]) if a["score"]!=b["score"] else str(a["id"])<str(b["id"]))
	return result.slice(0,20)

static func start_now(c: Dictionary,id: String,party: Array,requested: int) -> bool:
	if not Accounts.signed_in(c) or not id in party or not eligible(c,id): return false
	var s := state(c)
	if Series.active(s).has(id) or s["plans"].has(id) or int(s["requests"].get(id,-1))==int(c["day"]): return false
	if Rules.presence(c,id,party) not in ["PARTY","ONLINE","ON BREAK",Queue.STATUS] or not Rules.party_reason(c,id).is_empty(): return false
	if Series.capacity(c,id,Dialogue.minute(c),requested)<=0: return false
	var bond := Dialogue.bond(Rules.social(c),id)
	var day := int(c["day"])
	var chance := clampf(0.35+float(bond["trust"])*0.007+float(bond["chemistry"])*0.002-float(bond["tension"])*0.006,0.1,0.95)
	s["requests"][id] = day
	if float(posmod((id+str(day)+"/appointment").hash(),1000))/1000.0>=chance: return false
	var n := Series.start(c,s,id,requested)
	if n<=0: return false
	Series.say(c,id,"Договорились, сыграем до %d матч(а), если ничего не помешает." % n,"Agreed, up to %d game(s) if nothing comes up." % n)
	return true

static func refusal(ui,id: String,window: int) -> String:
	var c: Dictionary = ui.career
	var reason := Rules.party_invite_reason(c,id)
	if reason=="PARTY ELO GAP TOO LARGE":
		return ui._t(reason)+" · "+Portal.words(ui,"A future opening is not a rating exception.","Свободное время не отменяет ограничения рейтинга.")
	var detail := Rules.presence_detail(c,id,Rules.presence(c,id))
	var next := next_slot(c,id,window)
	var alternative := next_slot(c,id) if next<0 and window>0 else next
	var text: String = ui._t(reason)+(" · "+detail if not detail.is_empty() else "") if not reason.is_empty() else Portal.words(ui,"Could not agree on the requested session","Не удалось договориться на выбранное время")
	if alternative>=0:
		text += " · "+Portal.words(ui,"Possible next window: ","Возможное окно: ")+time_text(alternative)
	else:
		text += " · "+Portal.words(ui,"No predicted opening in the next 3 days","Нет прогнозируемого окна в ближайшие 3 дня")
	return text

static func time_text(at: int) -> String:
	return "%s %s" % [Calendar.date_text(floori(float(at)/1440.0)+1),Calendar.clock_text(posmod(at,1440))]

static func button(ui,parent: Control,title: String,callback: Callable,disabled: bool = false) -> Button:
	var b: Button = ui._button(title,callback,false)
	b.disabled = disabled
	parent.add_child(b)
	return b

static func panel(ui,parent: Control,accent: bool = false) -> VBoxContainer:
	var content := Portal.panel(ui,parent)
	var frame := content.get_parent().get_parent() as PanelContainer
	frame.add_theme_stylebox_override("panel",ui._make_style(Color("#22262d") if accent else Color("#191c21"),Color("#a65026") if accent else Color("#343a43"),8))
	return content

static func heading(ui,parent: Control,title: String,sub: String) -> void:
	Portal.line(ui,parent,title,20,Portal.WHITE,true)
	Portal.line(ui,parent,sub,12,Color("#a6b0bd"))

static func metric(ui,parent: Control,value: String,title: String) -> void:
	var tile := panel(ui,parent)
	Portal.line(ui,tile,value,23,Portal.WHITE,true)
	Portal.line(ui,tile,title,11,Color("#a6b0bd"))

static func player_row(ui,parent: Control,id: String,p: Dictionary,status: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	parent.add_child(row)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation",2)
	row.add_child(identity)
	var profile: Button = ui._profile_button(id,str(p.get("faceit_name",p.get("name",id))),40,100)
	profile.add_theme_font_size_override("font_size",16)
	identity.add_child(profile)
	var detail := Rules.presence_detail(ui.career,id,status)
	var tint := Color("#83d6a5") if status in ["ONLINE","PARTY",Queue.STATUS] else Color("#ffb56e") if status in ["ON BREAK","IN MATCH"] else Color("#a6b0bd")
	Portal.line(ui,identity,"● "+ui._t(status)+(" · "+detail if not detail.is_empty() else ""),12,tint,true)
	var rank := VBoxContainer.new()
	rank.add_theme_constant_override("separation",1)
	row.add_child(rank)
	var rating := HBoxContainer.new()
	rank.add_child(rating)
	var elo := int(p.get("elo",0))
	rating.add_child(Portal.LevelBadge.make(elo,ui.ui_language=="ru",32))
	Portal.line(ui,rating,"%d ELO" % elo,15,Portal.WHITE,true)
	Portal.line(ui,rank,str(p.get("preferred_role","")),11,Color("#a6b0bd"),true)

static func series_progress(ui,parent: Control,entry: Dictionary) -> void:
	var progress := ProgressBar.new()
	progress.show_percentage = false
	progress.max_value = maxi(1,int(entry["target"]))
	progress.value = int(entry["played"])
	progress.custom_minimum_size.y = 7
	progress.add_theme_stylebox_override("background",ui._make_style(Color("#353c45"),Color("#353c45"),3))
	progress.add_theme_stylebox_override("fill",ui._make_style(Portal.ORANGE,Portal.ORANGE,3))
	parent.add_child(progress)

# Compact Party Hub: the visible section alone is constructed. No hidden
# profile trees, duplicate actions, or unsolicited discovery scans.
const HUB_INK := Color("#101b2c")
const HUB_SURFACE := Color("#172a42")
const HUB_EDGE := Color("#345575")
const HUB_MINT := Color("#65dfae")
const HUB_GOLD := Color("#ffb76e")
const HUB_BLUE := Color("#81b8fb")
const HUB_RED := Color("#f18b91")
const HUB_MUTED := Color("#9aafc7")
const HUB_PAGE_SIZE := 6

static func _hub_box(ui,parent: Control,tint: Color = HUB_EDGE) -> VBoxContainer:
	var body := Portal.panel(ui,parent)
	var frame := body.get_parent().get_parent() as PanelContainer
	var skin := _hub_skin(tint,0.085,0.48)
	skin.bg_color=HUB_SURFACE.lerp(tint,0.045)
	skin.set_corner_radius_all(10)
	skin.set_content_margin_all(0)
	skin.border_width_left=3
	skin.shadow_size=0
	frame.add_theme_stylebox_override("panel",skin)
	body.add_theme_constant_override("separation",8)
	var margin := body.get_parent() as MarginContainer
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,14 if edge in ["left","right"] else 10)
	return body

static func _hub_skin(tint: Color, strength: float, border: float) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color=HUB_INK.lerp(tint,strength)
	skin.border_color=tint.darkened(border)
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(7)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: skin.set_content_margin(side,10 if side in [SIDE_LEFT,SIDE_RIGHT] else 5)
	return skin

static func _hub_action(ui,parent: Control,title: String,callback: Callable,tint: Color=HUB_BLUE,disabled: bool=false,selected: bool=false) -> Button:
	var b := Button.new()
	b.text=title
	b.custom_minimum_size.y=38
	b.mouse_default_cursor_shape=Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	b.disabled=disabled
	b.tooltip_text=title
	b.add_theme_font_size_override("font_size",13)
	var normal := _hub_skin(tint,0.22 if selected else 0.075,0.18 if selected else 0.52)
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",_hub_skin(tint,0.28,0.08))
	b.add_theme_stylebox_override("pressed",_hub_skin(tint,0.35,0.0))
	b.add_theme_stylebox_override("hover_pressed",_hub_skin(tint,0.35,0.0))
	b.add_theme_stylebox_override("disabled",_hub_skin(HUB_MUTED,0.03,0.65))
	var focus := _hub_skin(tint,0.0,0.0)
	focus.draw_center=false
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_color_override("font_color",tint.lightened(0.18))
	b.add_theme_color_override("font_hover_color",Color.WHITE)
	b.add_theme_color_override("font_pressed_color",Color.WHITE)
	b.add_theme_color_override("font_disabled_color",HUB_MUTED.darkened(0.16))
	parent.add_child(b)
	var fade := func(on: bool):
		if b.disabled: return
		var previous: Variant=b.get_meta("hub_tween") if b.has_meta("hub_tween") else null
		if previous is Tween and previous.is_valid(): previous.kill()
		var active: bool=selected or (b.toggle_mode and b.button_pressed)
		var fill := HUB_INK.lerp(tint,0.29 if on else (0.22 if active else 0.075))
		var edge := tint if on else tint.darkened(0.18 if active else 0.52)
		if not ui.animate_pages:
			normal.bg_color=fill
			normal.border_color=edge
			return
		var t := b.create_tween().set_parallel(true)
		t.tween_property(normal,"bg_color",fill,0.15)
		t.tween_property(normal,"border_color",edge,0.15)
		b.set_meta("hub_tween",t)
	b.mouse_entered.connect(func(): fade.call(true))
	b.mouse_exited.connect(func(): fade.call(false))
	if callback.is_valid(): b.pressed.connect(callback)
	return b

static func _hub_flow(parent: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation",8)
	row.add_theme_constant_override("v_separation",5)
	parent.add_child(row)
	return row

static func _hub_option(parent: Control,items: Array,selected: int=0) -> OptionButton:
	var option := OptionButton.new()
	for item in items: option.add_item(str(item))
	option.select(clampi(selected,0,items.size()-1))
	option.custom_minimum_size.y=34
	option.add_theme_stylebox_override("normal",_hub_skin(HUB_BLUE,0.06,0.58))
	option.add_theme_stylebox_override("hover",_hub_skin(HUB_BLUE,0.17,0.18))
	parent.add_child(option)
	return option

static func _hub_empty(ui,parent: Control,title: String,detail: String) -> void:
	var box := _hub_box(ui,parent)
	Portal.line(ui,box,title,17,Portal.WHITE,true)
	Portal.line(ui,box,detail,12,HUB_MUTED)

static func _hub_identity(ui,parent: Control,id: String,p: Dictionary,status: String) -> VBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",9)
	parent.add_child(row)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation",2)
	row.add_child(identity)
	var nick: Button=ui._profile_button(id,str(p.get("faceit_name",p.get("name",id))),38,0)
	nick.name="PartyHubProfileLink"
	nick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	nick.custom_minimum_size=Vector2(105,34)
	nick.add_theme_font_size_override("font_size",15)
	var clean := StyleBoxEmpty.new()
	clean.content_margin_left=0
	clean.content_margin_right=4
	nick.add_theme_stylebox_override("normal",clean)
	nick.add_theme_stylebox_override("hover",_hub_skin(HUB_BLUE,0.12,0.58))
	identity.add_child(nick)
	var detail := Rules.presence_detail(ui.career,id,status)
	var tint := HUB_MINT if status in ["ONLINE","PARTY",Queue.STATUS] else HUB_GOLD if status in ["ON BREAK","IN MATCH"] else HUB_MUTED
	var presence := Portal.line(ui,identity,"● "+ui._t(status)+(" · "+detail if not detail.is_empty() else ""),12,tint,true)
	presence.tooltip_text=presence.text
	presence.autowrap_mode=TextServer.AUTOWRAP_OFF
	presence.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	presence.clip_text=true
	var rating := HBoxContainer.new()
	rating.custom_minimum_size.x=116
	rating.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	rating.add_theme_constant_override("separation",6)
	row.add_child(rating)
	var elo := int(p.get("elo",0))
	rating.add_child(Portal.LevelBadge.make(elo,ui.ui_language=="ru",36))
	var numbers := VBoxContainer.new()
	rating.add_child(numbers)
	Portal.line(ui,numbers,"%d ELO"%elo,16,Color("#e0edff"),true)
	Portal.line(ui,numbers,ui._t(str(p.get("preferred_role",""))),11,HUB_MUTED)
	return identity

static func _hub_friends(ui,parent: Control,s: Dictionary,social: Dictionary,busy: bool,planned: bool) -> void:
	var controls := _hub_box(ui,parent)
	Portal.line(ui,controls,Portal.words(ui,"Upcoming sessions","Запланируй совместную игру") if not planned else Portal.words(ui,"Your arrangements","Твои договорённости"),18,Portal.WHITE,true)
	var options := _hub_flow(controls)
	var window := _hub_option(options,[Portal.words(ui,"Next available","Ближайшее время"),Portal.words(ui,"Tonight","Сегодня вечером"),Portal.words(ui,"Tomorrow evening","Завтра вечером")],int(ui.get_meta("PartyHubWindow",0)))
	window.name="PartySeriesWindow"
	var amount := _hub_option(options,[Portal.words(ui,"1 game","1 матч"),Portal.words(ui,"Up to 2 games","До 2 матчей"),Portal.words(ui,"Up to 3 games","До 3 матчей"),Portal.words(ui,"Up to 4 games","До 4 матчей")],int(ui.get_meta("PartyHubAmount",1)))
	amount.name="PartySeriesAmount"
	window.item_selected.connect(func(i: int): ui.set_meta("PartyHubWindow",i))
	amount.item_selected.connect(func(i: int): ui.set_meta("PartyHubAmount",i))
	options.visible=not planned
	var filter_bar := _hub_flow(controls)
	filter_bar.visible=not planned
	var query := LineEdit.new()
	query.name="PartyHubFriendSearch"
	query.placeholder_text=Portal.words(ui,"Find a friend by nickname","Найти напарника по нику")
	query.text=str(ui.get_meta("PartyHubFriendQuery",""))
	query.custom_minimum_size=Vector2(200,38)
	query.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	query.add_theme_stylebox_override("normal",_hub_skin(HUB_BLUE,0.06,0.55))
	query.add_theme_stylebox_override("focus",_hub_skin(HUB_BLUE,0.10,0.08))
	filter_bar.add_child(query)
	var availability := _hub_option(filter_bar,[Portal.words(ui,"All friends","Все друзья"),Portal.words(ui,"Online / break","В сети / перерыв"),Portal.words(ui,"In my party","В моей группе"),Portal.words(ui,"Available to invite","Можно пригласить")],int(ui.get_meta("PartyHubFriendFilter",0)))
	availability.name="PartyHubFriendFilter"
	var ordering := _hub_option(filter_bar,[Portal.words(ui,"Availability","По доступности"),Portal.words(ui,"Closest Elo","По разнице ELO"),Portal.words(ui,"Most games together","По общим матчам"),Portal.words(ui,"Nickname","По нику")],int(ui.get_meta("PartyHubFriendSort",0)))
	ordering.name="PartyHubFriendSort"
	var friends: Array=social["friends"].duplicate()
	var active := Series.active(s)
	if planned:
		for id in s["plans"].keys()+active.keys():
			if not id in friends: friends.append(id)
	# Only the visible page instantiates profile widgets.
	var live := Rules.live_owners(ui.career)
	var rows: Array[Dictionary]=[]
	var ready := 0
	for raw in friends:
		var id := str(raw)
		var has_plan: bool=s["plans"].has(id) or active.has(id)
		if has_plan!=planned or (not planned and not _eligible_friend(ui.career,id,social)): continue
		var status := Rules.presence(ui.career,id,ui.party_ids,live)
		var available: bool=status in ["ONLINE","PARTY",Queue.STATUS,"ON BREAK"]
		ready+=int(available)
		var profile := World.profile(ui.career,id)
		var nickname := str(profile.get("faceit_name",profile.get("name",id)))
		var proposed: Array=ui.party_ids.duplicate()
		if not id in proposed: proposed.append(id)
		var invite_reason := Rules.party_invite_reason(ui.career,id,false,social,live) if available and not id in ui.party_ids else ""
		if available and not id in ui.party_ids and invite_reason.is_empty(): invite_reason=Rules.validate_party(ui.career,proposed)
		rows.append({"id":id,"name":nickname,"elo_gap":absi(int(profile.get("elo",0))-int(ui.career.get("elo",650))),"games":int(social["shared_matches"].get(id,{}).get("played",0)),"status":status,"ready":available,"party":id in ui.party_ids,"invitable":available and not id in ui.party_ids and invite_reason.is_empty(),"invite_reason":invite_reason,"at":int(s["plans"].get(id,{}).get("at",2147483647)),"series":active.has(id)})
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if planned:
			if a["series"]!=b["series"]: return bool(a["series"])
			if a["at"]!=b["at"]: return int(a["at"])<int(b["at"])
		if a["party"]!=b["party"]: return bool(a["party"])
		if a["ready"]!=b["ready"]: return bool(a["ready"])
		return str(a["id"])<str(b["id"]))
	var summary := Portal.line(ui,controls,"",13,HUB_MUTED,true)
	var page_key := "PartyHubSessionPage" if planned else "PartyHubFriendPage"
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation",8)
	parent.add_child(list)
	var pager := _hub_flow(parent)
	var previous := _hub_action(ui,pager,"‹",Callable(),HUB_BLUE,true)
	var counter := Portal.line(ui,pager,"",13,HUB_MUTED,true)
	var next := _hub_action(ui,pager,"›",Callable(),HUB_BLUE,true)
	var draw := func(requested_page: int):
		var filtered: Array=rows.duplicate()
		if not planned:
			var term := query.text.strip_edges().to_lower()
			filtered=filtered.filter(func(row: Dictionary) -> bool:
				if not term.is_empty() and not str(row["name"]).to_lower().contains(term): return false
				match availability.selected:
					1: return bool(row["ready"])
					2: return bool(row["party"])
					3: return bool(row["invitable"])
				return true)
			if ordering.selected!=0:
				filtered.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
					match ordering.selected:
						1:
							if a["elo_gap"]!=b["elo_gap"]: return int(a["elo_gap"])<int(b["elo_gap"])
						2:
							if a["games"]!=b["games"]: return int(a["games"])>int(b["games"])
						3:
							if a["name"]!=b["name"]: return str(a["name"]).to_lower()<str(b["name"]).to_lower()
					return str(a["id"])<str(b["id"]))
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		var pages := maxi(1,ceili(float(filtered.size())/HUB_PAGE_SIZE))
		var page := clampi(requested_page,0,pages-1)
		ui.set_meta(page_key,page)
		_hub_draw_friend_page(ui,list,filtered.slice(page*HUB_PAGE_SIZE,(page+1)*HUB_PAGE_SIZE),s,social,busy,planned,window,amount)
		summary.text=Portal.words(ui,"%d online / on break · %d shown of %d","В сети / на перерыве: %d · найдено %d из %d")%[ready,filtered.size(),rows.size()] if not planned else Portal.words(ui,"%d arrangements","Договорённостей: %d")%rows.size()
		counter.text="%d / %d"%[page+1,pages]
		pager.visible=pages>1
		previous.disabled=page==0
		next.disabled=page==pages-1
		previous.mouse_default_cursor_shape=Control.CURSOR_ARROW if previous.disabled else Control.CURSOR_POINTING_HAND
		next.mouse_default_cursor_shape=Control.CURSOR_ARROW if next.disabled else Control.CURSOR_POINTING_HAND
	previous.pressed.connect(func(): draw.call(int(ui.get_meta(page_key,0))-1))
	next.pressed.connect(func(): draw.call(int(ui.get_meta(page_key,0))+1))
	query.text_changed.connect(func(value: String): ui.set_meta("PartyHubFriendQuery",value); draw.call(0))
	availability.item_selected.connect(func(value: int): ui.set_meta("PartyHubFriendFilter",value); draw.call(0))
	ordering.item_selected.connect(func(value: int): ui.set_meta("PartyHubFriendSort",value); draw.call(0))
	if not planned:
		_hub_action(ui,filter_bar,Portal.words(ui,"Reset","Сбросить"),func():
			query.text=""
			availability.select(0)
			ordering.select(0)
			ui.set_meta("PartyHubFriendQuery","")
			ui.set_meta("PartyHubFriendFilter",0)
			ui.set_meta("PartyHubFriendSort",0)
			draw.call(0),HUB_BLUE)
	draw.call(int(ui.get_meta(page_key,0)))
	Portal.line(ui,parent,Portal.words(ui,"Times are forecasts; NPCs keep their own commitments.","Время встречи — прогноз: NPC сохраняют свои дела и отдых."),11,HUB_MUTED)

static func _hub_draw_friend_page(ui,list: Control,rows: Array,s: Dictionary,social: Dictionary,busy: bool,planned: bool,window: OptionButton,amount: OptionButton) -> void:
	var visible_count := 0
	for row in rows:
		var id := str(row["id"])
		var has_plan: bool=s["plans"].has(id) or Series.active(s).has(id)
		var p := World.profile(ui.career,id)
		if p.is_empty():
			if planned and s["plans"].has(id):
				var missing := _hub_box(ui,list,HUB_GOLD.darkened(0.4))
				Portal.line(ui,missing,Portal.words(ui,"Unavailable profile","Профиль недоступен")+" · "+id,13,HUB_MUTED)
				_hub_action(ui,missing,Portal.words(ui,"Cancel","Отменить"),func(): cancel(ui.career,id); ui._save_faceit_social(),HUB_RED,busy)
				visible_count+=1
			continue
		visible_count+=1
		var status := str(row["status"])
		var entry := _hub_box(ui,list,HUB_MINT if id in ui.party_ids else (HUB_GOLD if has_plan else HUB_BLUE if bool(row.get("ready",false)) else HUB_EDGE))
		var line: BoxContainer = HBoxContainer.new() if ui.page_scroll.size.x>=650 else VBoxContainer.new()
		line.add_theme_constant_override("separation",12)
		entry.add_child(line)
		var person := VBoxContainer.new()
		person.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		person.add_theme_constant_override("separation",3)
		line.add_child(person)
		_hub_identity(ui,person,id,p,status)
		var history: Dictionary=social["shared_matches"].get(id,{})
		var played := int(history.get("played",0))
		var wins := int(history.get("wins",0))
		var bond := Dialogue.friendship(ui.career,social,id)
		var record := VBoxContainer.new()
		record.add_theme_constant_override("separation",2)
		if ui.page_scroll.size.x>=1020:
			line.add_child(record)
			record.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			record.custom_minimum_size.x=164
		else:
			person.add_child(record)
		var caption := Portal.words(ui,"%d games · %d%% wins","%d игр · %d%% побед")%[played,roundi(100.0*wins/maxi(1,played))] if played>0 else Portal.words(ui,"No games together yet","Пока не играли вместе")
		Portal.line(ui,record,caption,12,HUB_MINT if played>0 and wins*2>=played else HUB_MUTED)
		var trust := clampi(int(bond["level"]),0,4)
		var gap := absi(int(p.get("elo",0))-int(ui.career.get("elo",650)))
		Portal.line(ui,record,Portal.words(ui,"Elo difference: %d","Разница ELO: %d")%gap,11,HUB_MUTED)
		var bond_label := Portal.line(ui,record,Portal.words(ui,"Bond ","Дружба ")+"●".repeat(trust)+"○".repeat(4-trust),11,HUB_GOLD,true)
		bond_label.tooltip_text=Portal.words(ui,"Friendship %d/4","Дружба %d/4")%trust
		var actions := VBoxContainer.new()
		actions.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		if line is HBoxContainer: actions.custom_minimum_size.x=154
		line.add_child(actions)
		var series_text := Series.summary(s,id,ui.ui_language)
		if not series_text.is_empty():
			Portal.line(ui,actions,series_text,13,HUB_GOLD,true)
			series_progress(ui,actions,s["series"][id])
		elif s["plans"].has(id):
			var plan: Dictionary=s["plans"][id]
			Portal.line(ui,actions,time_text(int(plan["at"])),14,HUB_GOLD,true)
			if int(plan.get("target",0))>0: Portal.line(ui,actions,Portal.words(ui,"Up to %d games","До %d игр")%int(plan["target"]),11,HUB_MUTED)
			_hub_action(ui,actions,Portal.words(ui,"Cancel","Отменить"),func(): cancel(ui.career,id); ui._save_faceit_social(),HUB_RED,busy)
		else:
			var requested_today := int(s["requests"].get(id,-1))==int(ui.career["day"])
			var action := _hub_action(ui,actions,Portal.words(ui,"Agree now","Согласовать серию") if id in ui.party_ids else Portal.words(ui,"Arrange games  ›","Договориться  ›"),func():
				if not ui.npc_party_host.is_empty(): return
				var ok := start_now(ui.career,id,ui.party_ids,amount.selected+1) if id in ui.party_ids else schedule(ui.career,id,window.selected,amount.selected+1)
				ui.social_notice=Portal.words(ui,"Session agreed, subject to availability","Договорились, с учётом доступности") if ok else refusal(ui,id,window.selected)
				if ok: ui.set_meta("PartyHubView",1)
				ui._save_faceit_social(),HUB_GOLD,busy or requested_today)
			action.name="PartySchedule_"+id
			if requested_today: action.tooltip_text=Portal.words(ui,"Already asked today","Сегодня уже предложили игру")
			if id in ui.party_ids:
				_hub_action(ui,actions,Portal.words(ui,"Remove from party","Убрать из группы"),ui._toggle_party.bind(false,id),HUB_RED,busy)
			elif bool(row.get("ready",false)):
				var reason := str(row.get("invite_reason",""))
				var invite := _hub_action(ui,actions,Portal.words(ui,"Invite now","Пригласить сейчас"),ui._toggle_party.bind(true,id),HUB_MINT,busy or not bool(row.get("invitable",false)))
				if not reason.is_empty(): invite.tooltip_text=ui._t(reason)
				elif busy: invite.tooltip_text=Portal.words(ui,"Finish the current activity first","Сначала закончи текущее действие")
	if visible_count==0:
		_hub_empty(ui,list,Portal.words(ui,"No active arrangements","Нет договорённостей") if planned else Portal.words(ui,"No available friends","Нет подходящих друзей"),Portal.words(ui,"Arrangements will appear here after a friend accepts.","Договорённость появится здесь после согласия друга.") if planned else Portal.words(ui,"Use the search tab to meet players.","Новых игроков можно найти во вкладке поиска."))

static func _hub_stacks(ui,parent: Control,s: Dictionary,busy: bool) -> void:
	var form := _hub_box(ui,parent)
	var controls := _hub_flow(form)
	var title := LineEdit.new()
	title.text=str(ui.get_meta("PartyHubStackDraft",""))
	title.text_changed.connect(func(value: String): ui.set_meta("PartyHubStackDraft",value))
	title.placeholder_text=Portal.words(ui,"Roster name","Название состава")
	title.max_length=24
	title.name="PartyStackName"
	title.custom_minimum_size=Vector2(220,34)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	controls.add_child(title)
	_hub_action(ui,controls,Portal.words(ui,"Save party","Сохранить группу"),func():
		if not ui.npc_party_host.is_empty(): return
		var saved := save_stack(ui.career,title.text,ui.party_ids)
		if saved: ui.set_meta("PartyHubStackDraft","")
		ui.social_notice=Portal.words(ui,"Roster saved","Состав сохранён") if saved else Portal.words(ui,"Choose friends, a unique name and roster (max 5).","Нужны друзья, уникальное название и состав (до 5 стаков).")
		ui._save_faceit_social(),HUB_MINT,busy or ui.party_ids.is_empty() or ui.party_ids.size()>World.PARTY_LIMIT)
	if ui.party_ids.is_empty(): Portal.line(ui,form,Portal.words(ui,"Invite a friend first to save your party.","Сначала пригласите друга в группу."),12,HUB_MUTED)
	if s["stacks"].is_empty():
		_hub_empty(ui,parent,Portal.words(ui,"No saved rosters","Нет сохранённых стаков"),Portal.words(ui,"Save a party to bring the same players together again.","Сохраните группу, чтобы быстро собрать знакомый состав снова."))
	for raw in s["stacks"].keys():
		var name := str(raw)
		var entry := _hub_box(ui,parent,HUB_BLUE.darkened(0.5))
		var stack: Dictionary=s["stacks"][name]
		Portal.line(ui,entry,name,18,Portal.WHITE,true)
		Portal.line(ui,entry,Portal.words(ui,"%d games · %d wins","%d игр · %d побед")%[stack["matches"],stack["wins"]],12,HUB_MUTED)
		var fits:=_stack_fits(stack["members"],ui.party_ids)
		if not fits:
			Portal.line(ui,entry,"В пати до трёх игроков вместе с тобой. Пригласи нужных напарников по одному или освободи места.",13,HUB_GOLD)
		var members := _hub_flow(entry)
		for member in stack["members"]:
			var id := str(member)
			var p := World.profile(ui.career,id)
			_hub_action(ui,members,str(p.get("name",id))+" · "+ui._t(Rules.presence(ui.career,id,ui.party_ids)),ui._toggle_party.bind(true,id),HUB_BLUE,busy or id in ui.party_ids or ui.party_ids.size()>=World.PARTY_LIMIT or not Rules.party_invite_reason(ui.career,id).is_empty())
		var actions := _hub_flow(entry)
		_hub_action(ui,actions,Portal.words(ui,"Assemble roster","Собрать стак"),func():
			if not ui.npc_party_host.is_empty(): return
			ui.social_notice=Portal.words(ui,"%d joined. Others are unavailable or declined.","Присоединились: %d. Остальные недоступны или отказались.")%invite_stack(ui.career,name,ui.party_ids)
			ui._save_faceit_social(),HUB_MINT,busy or not fits or ui.party_ids.size()>=World.PARTY_LIMIT)
		_hub_action(ui,actions,Portal.words(ui,"Remove","Удалить"),func(): s["stacks"].erase(name); ui._save_faceit_social(),HUB_RED,busy)

static func _hub_discovery(ui,parent: Control,busy: bool) -> void:
	var form := _hub_box(ui,parent)
	var filters := _hub_flow(form)
	var search := LineEdit.new()
	search.name="PartnerSearch"
	search.text=str(ui.get_meta("PartyHubSearch",""))
	search.text_changed.connect(func(value: String): ui.set_meta("PartyHubSearch",value))
	search.placeholder_text=Portal.words(ui,"Nickname (optional)","Никнейм (необязательно)")
	search.custom_minimum_size=Vector2(190,34)
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filters.add_child(search)
	var role := _hub_option(filters,[Portal.words(ui,"Any role","Любая роль"),"ENTRY","RIFLER","AWP","SUPPORT","IGL"],int(ui.get_meta("PartyHubRole",0)))
	role.item_selected.connect(func(i: int): ui.set_meta("PartyHubRole",i))
	var availability := _hub_option(filters,[Portal.words(ui,"Any schedule","Любое расписание"),Portal.words(ui,"Online now","В сети сейчас"),Portal.words(ui,"Morning","Утро"),Portal.words(ui,"Daytime","День"),Portal.words(ui,"Night","Ночь")],int(ui.get_meta("PartyHubAvailability",0)))
	availability.item_selected.connect(func(i: int): ui.set_meta("PartyHubAvailability",i))
	var results := VBoxContainer.new()
	results.name="PartnerSearchResults"
	results.add_theme_constant_override("separation",6)
	var run := func():
		for child in results.get_children():
			results.remove_child(child)
			child.queue_free()
		var found := candidates(ui.career,search.text,"ANY" if role.selected==0 else role.get_item_text(role.selected),["ANY","ONLINE","MORNING","DAY","NIGHT"][availability.selected])
		if found.is_empty():
			_hub_empty(ui,results,Portal.words(ui,"No matches","Никого не найдено"),Portal.words(ui,"Try different filters.","Попробуйте другие фильтры."))
			return
		Portal.line(ui,results,Portal.words(ui,"Results: %d (up to 20)","Найдено: %d (до 20)")%found.size(),13,HUB_MINT,true)
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation",5)
		results.add_child(list)
		var pages := maxi(1,ceili(float(found.size())/HUB_PAGE_SIZE))
		var pager := _hub_flow(results)
		pager.set_meta("page",0)
		var counter := Portal.line(ui,pager,"1 / %d"%pages,13,HUB_MUTED,true)
		var prev := _hub_action(ui,pager,"‹",Callable(),HUB_BLUE,true)
		var next := _hub_action(ui,pager,"›",Callable(),HUB_BLUE,pages==1)
		pager.visible=pages>1
		var draw := func(delta: int):
			var page := clampi(int(pager.get_meta("page",0))+delta,0,pages-1)
			pager.set_meta("page",page)
			for child in list.get_children():
				list.remove_child(child)
				child.queue_free()
			var live := Rules.live_owners(ui.career)
			for row in found.slice(page*HUB_PAGE_SIZE,(page+1)*HUB_PAGE_SIZE):
				var id := str(row["id"])
				var p := World.profile(ui.career,id)
				if p.is_empty(): continue
				var result := _hub_box(ui,list,HUB_BLUE)
				_hub_identity(ui,result,id,p,Rules.presence(ui.career,id,[],live))
				Portal.line(ui,result,Portal.words(ui,"Elo difference: %d","Разница ELO: %d")%absi(int(p.get("elo",0))-int(ui.career.get("elo",650))),12,HUB_MUTED)
			counter.text="%d / %d"%[page+1,pages]
			prev.disabled=page==0
			next.disabled=page==pages-1
			prev.mouse_default_cursor_shape=Control.CURSOR_ARROW if prev.disabled else Control.CURSOR_POINTING_HAND
			next.mouse_default_cursor_shape=Control.CURSOR_ARROW if next.disabled else Control.CURSOR_POINTING_HAND
		prev.pressed.connect(draw.bind(-1))
		next.pressed.connect(draw.bind(1))
		draw.call(0)
	_hub_action(ui,filters,Portal.words(ui,"Find players  ›","Найти игроков  ›"),run,HUB_MINT,busy)
	search.text_submitted.connect(func(_value: String): 
		if not busy: run.call())
	parent.add_child(results)
	Portal.line(ui,results,Portal.words(ui,"Search by compatible Elo, role and availability.","Поиск по совместимому ELO, роли и расписанию."),12,HUB_MUTED)

static func build(ui,parent: Control) -> void:
	var social := Rules.social(ui.career)
	var s := _session_state(social)
	var busy: bool=ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running or ui.clock_running or not ui.npc_party_host.is_empty()
	var header := _hub_flow(parent)
	var back := _hub_action(ui,header,Portal.words(ui,"‹ FACEIT","‹ FACEIT"),ui._faceit_open_play,HUB_BLUE,ui.match_busy or ui.activity_busy or ui.planner_running)
	back.name="PartyHubBack"
	_hub_action(ui,header,Portal.words(ui,"‹ Social","‹ Общение"),Callable(ui,"_set_social_tab").bind("FRIENDS"),HUB_BLUE,ui.match_busy or ui.activity_busy or ui.planner_running)
	var hero := _hub_box(ui,parent,HUB_BLUE)
	Portal.line(ui,hero,"FACEIT  /  PARTY HUB",12,HUB_BLUE,true)
	Portal.line(ui,hero,Portal.words(ui,"Teammates & stacks","Напарники и стаки"),27,Portal.WHITE,true)
	Portal.line(ui,hero,Portal.words(ui,"Find players, arrange games and build a reliable roster.","Находи игроков, договаривайся о матчах и собирай свой состав."),13,HUB_MUTED)
	if not ui.npc_party_host.is_empty():
		Portal.line(ui,hero,ui._npc_party_caption(),13,HUB_GOLD,true)
		_hub_action(ui,hero,"Покинуть пати NPC",ui._leave_npc_host_party,HUB_RED,ui.match_busy or ui.activity_busy or ui.planner_running)
	elif not ui.party_ids.is_empty():
		_hub_action(ui,hero,Portal.words(ui,"Leave party","Покинуть пати"),Callable(ui,"_leave_own_party"),HUB_RED,ui.match_busy or ui.activity_busy or ui.planner_running)
	var roster := _hub_flow(hero)
	var count: int=ui.party_ids.size()+1
	var seats := "●".repeat(mini(count,Rules.MAX_PARTY_SIZE))+"○".repeat(maxi(0,Rules.MAX_PARTY_SIZE-count))
	Portal.line(ui,roster,seats+"  "+Portal.words(ui,"Group %d/%d","Группа %d/%d")%[count,Rules.MAX_PARTY_SIZE],16,HUB_MINT,true)
	if count>Rules.MAX_PARTY_SIZE: Portal.line(ui,roster,ui._t("PARTY TOO LARGE"),13,HUB_GOLD)
	for raw in ui.party_ids:
		var member_id := str(raw)
		var member := World.profile(ui.career,member_id)
		var member_button: Button=ui._profile_button(member_id,str(member.get("faceit_name",member.get("name",member_id))),30,100)
		roster.add_child(member_button)
		var pause := break_caption(ui.career,member_id,ui.ui_language=="ru")
		if not pause.is_empty(): Portal.line(ui,roster,pause,12,HUB_GOLD,true)
	if ui.party_ids.is_empty():
		Portal.line(ui,roster,Portal.words(ui,"Solo · two free slots","Соло · два свободных места"),12,HUB_MUTED)
	elif ui.has_meta("party_waiting"):
		_hub_action(ui,roster,Portal.words(ui,"Stop waiting","Прекратить ожидание"),cancel_wait.bind(ui),HUB_GOLD,ui.match_busy or ui.activity_busy)
	elif break_wait_possible(ui.career,ui.party_ids):
		_hub_action(ui,roster,Portal.words(ui,"Wait for teammates","Дождаться напарников"),wait_for_break.bind(ui),HUB_MINT,busy)
	if not ui.social_notice.is_empty():
		var notice := _hub_box(ui,parent,HUB_GOLD.darkened(0.35))
		var notice_row := _hub_flow(notice)
		Portal.line(ui,notice_row,ui._t(ui.social_notice),13,HUB_GOLD,true)
		_hub_action(ui,notice_row,Portal.words(ui,"Dismiss","Закрыть"),func(): ui.social_notice=""; notice.get_parent().get_parent().queue_free(),HUB_GOLD)
	var nav := _hub_flow(parent)
	nav.name="PartyHubTabs"
	var content := VBoxContainer.new()
	content.name="PartyHubContent"
	content.add_theme_constant_override("separation",8)
	parent.add_child(content)
	var render := func(index: int):
		var changed: bool = content.get_child_count()>0 and int(ui.get_meta("PartyHubView",0))!=index
		ui.set_meta("PartyHubView",index)
		for child in content.get_children():
			content.remove_child(child)
			child.queue_free()
		for child in nav.get_children():
			if child is Button:
				var active_tab: bool=int(child.get_meta("hub_index",-1))==index
				child.set_pressed_no_signal(active_tab)
				var tint: Color=child.get_meta("hub_tint",HUB_BLUE)
				var hover_tween: Variant=child.get_meta("hub_tween") if child.has_meta("hub_tween") else null
				if hover_tween is Tween and hover_tween.is_valid(): hover_tween.kill()
				var skin := child.get_theme_stylebox("normal") as StyleBoxFlat
				skin.bg_color=HUB_INK.lerp(tint,0.22 if active_tab else 0.075)
				skin.border_color=tint if active_tab else tint.darkened(0.52)
		match index:
			0: _hub_friends(ui,content,s,social,busy,false)
			1: _hub_friends(ui,content,s,social,busy,true)
			2: _hub_stacks(ui,content,s,busy)
			3: _hub_discovery(ui,content,busy)
		if changed and Motion.enabled(ui): Motion.reveal(content,0.12,0.86)
		elif not Motion.enabled(ui): Motion.reset(content)
	var captions := [Portal.words(ui,"My teammates","Мои напарники"),Portal.words(ui,"Sessions","Договорённости")+" · "+str(s["plans"].size()+s.get("series",{}).size()),Portal.words(ui,"Stacks","Стаки")+" · "+str(s["stacks"].size())+"/5",Portal.words(ui,"Find players","Поиск")]
	var colors := [HUB_BLUE,HUB_GOLD,HUB_MINT,Color("#c1a8ff")]
	var group := ButtonGroup.new()
	for i in range(captions.size()):
		var tab := _hub_action(ui,nav,captions[i],render.bind(i),colors[i])
		tab.name="PartyHubTab"+str(i)
		tab.toggle_mode=true
		tab.button_group=group
		tab.set_meta("hub_index",i)
		tab.set_meta("hub_tint",colors[i])
		tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	render.call(clampi(int(ui.get_meta("PartyHubView",0)),0,3))
