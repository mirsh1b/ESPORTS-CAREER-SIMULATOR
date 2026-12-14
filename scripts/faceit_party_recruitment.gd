extends RefCounted

# A captain's post lives exactly as long as this live party, never inside
# saved NPC agreements. Applying is not a reservation: the real queue keeps
# running until a human confirms an eligible ticket.
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Queue = preload("res://scripts/shared_faceit_queue.gd")
const LFG = preload("res://scripts/underground_lfg.gd")
const Decisions = preload("res://scripts/npc_party_decisions.gd")
const Sessions = preload("res://scripts/party_sessions.gd")
const LiveKey := &"FaceitCaptainRecruitment"
const DraftKey := &"FaceitCaptainPreferences"
const RANGES := [0,200,500]
const MAX_PENDING := 4
const ASSESS_PER_POLL := 3
const CHECK_PER_POLL := 48

static func stop(ui,account_reset: bool=false) -> void:
	if ui.has_meta(LiveKey): ui.remove_meta(LiveKey)
	if account_reset and ui.has_meta(DraftKey): ui.remove_meta(DraftKey)

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _now(c: Dictionary) -> int:
	return Queue.stamp(int(c.get("day",1)),int(c.get("calendar",{}).get("minute",0)))

# Never infer the account from a nickname; slot and immutable UID must match.
static func captain(ui) -> Array:
	var c: Dictionary=ui.career
	var inventory:=_dict(c.get("faceit_accounts"))
	var slot:=str(inventory.get("active",""))
	var account:=_dict(_dict(inventory.get("own")).get(slot))
	if slot.is_empty() or account.is_empty() or not bool(inventory.get("signed_in",true)): return []
	if bool(account.get("locked",false)) or bool(account.get("darknet_contract",false)): return []
	var uid: Variant=account.get("account_uid")
	if not uid is String or uid.is_empty() or uid!=uid.strip_edges(): return []
	return [slot,uid]

static func roster(ui) -> Array:
	var out: Array=[]
	for raw in ui.party_ids:
		var id:=str(raw)
		out.append([id,Sessions.member_uid(ui.career,id)])
	return out

static func locked(ui) -> bool:
	return ui.match_busy or ui.room_open or ui.activity_busy or ui.planner_running or ui.dm_waiting or ui.role_selecting or ui.close_requested or ui.closing_career or not ui.npc_party_host.is_empty() or Accounts.session_busy(ui.career)

static func host_reason(ui) -> String:
	if not ui.npc_party_host.is_empty(): return "Набором управляет капитан этой пати."
	if ui.party_ids.size()>=Rules.PARTY_LIMIT: return "Все места заняты."
	if locked(ui): return "Сначала заверши текущее действие."
	if captain(ui).is_empty() or not ui._faceit_can_resume(): return "Войди в доступный аккаунт FACEIT."
	if Rules.Moderation.banned(ui.career,"you"): return "Набор недоступен во время блокировки FACEIT."
	var waits:=_dict(_dict(ui.career.get("shared_faceit_queue")).get("cooldown"))
	var remaining:=int(waits.get("you",0))-_now(ui.career)
	if remaining>0: return "После отказа от матча подожди ещё %d мин."%remaining
	return ""

static func current(ui) -> Dictionary:
	if not ui.has_meta(LiveKey): return {}
	var post: Dictionary=ui.get_meta(LiveKey)
	if post["captain"]!=captain(ui) or post["roster"]!=roster(ui): return {}
	if not ui.npc_party_host.is_empty() or ui.party_ids.size()+1>=int(post["target"]): return {}
	return post

static func publish(ui,target: int,role: String,radius: int,pause: bool) -> String:
	var reason:=host_reason(ui)
	if not reason.is_empty(): return reason
	if not current(ui).is_empty(): return "У тебя уже открыт набор."
	if target not in [2,3] or target>Rules.MAX_PARTY_SIZE or target<=ui.party_ids.size()+1: return "Выбери формат со свободным местом."
	if (not role.is_empty() and role not in LFG.ROLES) or radius not in RANGES: return "Проверь условия набора."
	var c: Dictionary=ui.career
	var now:=_now(c)
	reason=Rules.queue_party_reason(c,ui.party_ids)
	if not reason.is_empty(): return str(ui._t(reason))
	for raw in ui.party_ids:
		var id:=str(raw)
		if Sessions.member_replaced(c,ui.party_idle,id) or Sessions.idle_expired(ui.party_idle,id,now): return "Состав изменился. Проверь свою пати."
	# No candidate scan or consent roll here. A new post can get its first
	# reply only after a committed game-time step, never by reopening the tab.
	ui.set_meta(LiveKey,{"captain":captain(ui),"roster":roster(ui),"posted":now,
		"target":target,"role":role,"radius":radius,"pause":pause,
		"next":now+Queue.POLL_MINUTES,"cursor":0,"seen":{},"requests":{},
		"selected":"","page":0,"expired":0,"pick":false})
	return ""

static func _uid(person: Dictionary) -> String:
	var uid: Variant=person.get("account_uid",person.get("faceit_account_uid","faceit_primary_"+str(person.get("id",""))))
	return uid if uid is String and uid==uid.strip_edges() else ""

static func _can_contact(p: Dictionary,s: Dictionary,id: String,now: int) -> bool:
	if id in s.get("muted",[]) or id in s.get("blocked",[]) or id in s.get("invites",[]): return false
	if int(_dict(s.get("invite_cooldown")).get(id,0))>1+floori(float(now)/1440.0): return false
	if int(_dict(s.get("party_cooldown")).get(id,0))>now: return false
	var payload:=_dict(p.get("faceit_account_payload"))
	var peer:=_dict(payload.get("faceit_social",p.get("faceit_social")))
	var blocked: Variant=peer.get("blocked",[])
	return blocked is Array and "you" not in blocked

static func _known_elo(p: Dictionary) -> bool:
	var value: Variant=p.get("elo")
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=0.0

static func _context(ui,now: int) -> Dictionary:
	var c: Dictionary=ui.career
	var s:=Rules.social(c)
	# One account-local read view for this synchronous poll only. bond() fills
	# defaults; a stranger merely considering a post must not enter the save.
	var preview:=s.duplicate()
	preview["bonds"]={}
	preview["requeue_until"]=s["requeue_until"].duplicate()
	var taken:=LFG.locked(c)
	var peers: Array=[]
	for raw in ui.party_ids:
		var id:=str(raw)
		var person:=Rules.contact_profile(c,id)
		if person.is_empty() or not _known_elo(person) or Sessions.member_replaced(c,ui.party_idle,id) or Sessions.idle_expired(ui.party_idle,id,now): return {}
		peers.append(person)
		preview["bonds"][id]=_dict(s["bonds"].get(id)).duplicate()
		taken[Accounts.owner_id(id)]=true
	for raw in Queue.reserved(c): taken[Accounts.owner_id(str(raw))]=true
	for raw in s["invites"]: taken[Accounts.owner_id(str(raw))]=true
	for raw in ui.aim_busy_ids: taken[Accounts.owner_id(str(raw))]=true
	return {"now":now,"day":int(c["day"]),"minute":posmod(now,1440),"social":s,"preview":preview,
		"queue_cooldown":_dict(_dict(c.get("shared_faceit_queue")).get("cooldown")),
		"live":Rules.live_owners(c),"taken":taken,"peers":peers,"aliases":Accounts.aliases_by_owner(c),
		"entries":Queue.entries_of(c),"cooldown":_dict(c.get("underground_lfg",{}).get("cooldown"))}

static func _ticket_valid(ticket: Dictionary,now: int) -> bool:
	var first: Variant=ticket.get("since")
	var last: Variant=ticket.get("until")
	if not (first is int or first is float) or not (last is int or last is float): return false
	return is_finite(float(first)) and is_finite(float(last)) and int(first)<=now and now<int(last)

# A limited visual check is enough to WITHHOLD stale controls while the
# calendar is yielding. Consent and admission use the stronger check below.
static func applicant(ui,request: Dictionary) -> Dictionary:
	var c: Dictionary=ui.career
	var id:=str(request["id"])
	var ticket:=_dict(Queue.entries_of(c).get(id))
	var now:=_now(c)
	if now>=int(request["expires"]) or not _ticket_valid(ticket,now): return {}
	if ticket["since"]!=request["since"] or ticket["until"]!=request["until"]: return {}
	if not LFG.active_primary(c,id): return {}
	var person:=Accounts.owner(c,id)
	if not _known_elo(person) or _uid(person)!=request["uid"] or int(person["elo"])!=request["elo"] or str(person.get("preferred_role",""))!=request["role"]: return {}
	if not _can_contact(person,_dict(c.get("faceit_social")),id,now) or Rules.Moderation.banned(c,id): return {}
	return Accounts.primary_profile(person)

static func _eligible(c: Dictionary,post: Dictionary,ctx: Dictionary,id: String) -> Dictionary:
	var now:=int(ctx["now"])
	var day:=int(ctx["day"])
	var minute:=int(ctx["minute"])
	if ctx["taken"].has(id) or ctx["live"].has(id) or int(ctx["cooldown"].get(id,0))>now: return {}
	if not _ticket_valid(_dict(ctx["entries"].get(id)),now) or not LFG.active_primary(c,id): return {}
	var s: Dictionary=ctx["social"]
	if int(ctx["queue_cooldown"].get(id,0))>now: return {}
	var p:=Accounts.owner(c,id)
	if not _known_elo(p) or _uid(p).is_empty() or not _can_contact(p,s,id,now): return {}
	if not str(post["role"]).is_empty() and str(p.get("preferred_role",""))!=post["role"]: return {}
	if int(post["radius"])>0 and absi(int(c.get("elo",0))-int(p["elo"]))>int(post["radius"]): return {}
	if not Rules.party_rating_compatible(c,p) or LFG.desired_size(id,day,minute)!=post["target"]: return {}
	if not LFG._available(c,p,day,ctx["aliases"]): return {}
	if not Decisions.compatible_candidate(p,ctx["peers"],day,floori(float(now)/Queue.STEP)): return {}
	if not Rules.available(c,id,day,minute): return {}
	# Use a private preview copy: a non-friend has no actual guest permission
	# before the captain accepts. Re-use the ordinary social and busy gates.
	var preview: Dictionary=ctx["preview"]
	preview["bonds"][id]=_dict(s["bonds"].get(id)).duplicate()
	if not id in s["friends"]: preview["requeue_until"][id]=now+180
	if not Rules.party_invite_reason(c,id,false,preview,ctx["live"]).is_empty(): return {}
	return p

static func _remove(post: Dictionary,id: String,expired: bool=false) -> void:
	post["requests"].erase(id)
	if post["selected"]==id:
		# Do not put a different applicant under the same accept button.
		post["selected"]=""
		post["page"]=0
		post["pick"]=true
	if expired: post["expired"]=int(post["expired"])+1

static func _prune(ui,post: Dictionary,ctx: Dictionary) -> bool:
	var changed:=false
	for raw in post["requests"].keys():
		var id:=str(raw)
		if applicant(ui,post["requests"][id]).is_empty() or _eligible(ui.career,post,ctx,id).is_empty():
			_remove(post,id,true)
			changed=true
	return changed

# A small rotating pass over the existing waiting queue, never the world.
# One willingness roll per real arrival, stable across pause, redraw and repost.
static func _arrivals(ui,post: Dictionary,ctx: Dictionary) -> bool:
	var c: Dictionary=ui.career
	var s: Dictionary=ctx["social"]
	var entries: Dictionary=ctx["entries"]
	var now:=int(ctx["now"])
	var seen: Dictionary=post["seen"]
	for key in seen.keys():
		if int(seen[key]["until"])<=now or not entries.has(key): seen.erase(key)
	var next_contact:=_dict(s.get("lfg_captain_next"))
	for key in next_contact.keys():
		if typeof(next_contact[key]) not in [TYPE_INT,TYPE_FLOAT] or int(next_contact[key])<=now: next_contact.erase(key)
	if entries.is_empty() or post["requests"].size()>=MAX_PENDING: return false
	var ids:=entries.keys()
	var checks:=0
	var start:=int(post["cursor"])
	for i in range(mini(CHECK_PER_POLL,ids.size())):
		var index: int=(start+i)%ids.size()
		post["cursor"]=index+1
		var id:=str(ids[index])
		if post["requests"].has(id) or not entries.has(id): continue
		var ticket:=_dict(entries[id])
		if seen.has(id) and seen[id]["since"]==ticket.get("since") and seen[id]["until"]==ticket.get("until"): continue
		var p:=_eligible(c,post,ctx,id)
		if p.is_empty(): continue
		var uid:=_uid(p)
		seen[id]={"since":ticket["since"],"until":ticket["until"]}
		if next_contact.has(uid): continue
		var cold: bool=not id in s["friends"]
		var factors:=Rules._party_acceptance_factors(c,id,cold,true,ui.party_ids,ctx["preview"])
		var chance:=float(factors.get("chance",0.0))
		var roll:=Decisions.roll("captain-lfg/%s/%s/%d"%[post["captain"][1],uid,int(ticket["since"])])
		checks+=1
		if roll<chance:
			var expires:=mini(int(ticket["until"]),now+Decisions.waiting_budget(id))
			post["requests"][id]={"id":id,"uid":uid,"since":ticket["since"],"until":ticket["until"],
				"sent":now,"expires":expires,"role":str(p.get("preferred_role","")),"elo":int(p["elo"])}
			# Separate per-account anti-spam clock. Never change normal invites,
			# friendship, saved stacks or queue reservations on a mere reply.
			next_contact[uid]=now+Rules.PARTY_COOLDOWN_MINUTES
			s["lfg_captain_next"]=next_contact
			return true
		if checks>=ASSESS_PER_POLL: break
	return false

static func tick(ui,occupied: bool) -> void:
	if not ui.has_meta(LiveKey): return
	var now:=_now(ui.career)
	var post:=current(ui)
	var here: bool=ui.active_page=="FACEIT" and ui.faceit_tab=="LFG" and ui.faceit_workspace and not ui.faceit_login_required and not ui._showing_faceit_archive()
	if occupied or post.is_empty() or not host_reason(ui).is_empty() or now<int(post["posted"]):
		stop(ui)
		if here: Sessions.refresh_wait_ui(ui)
		return
	if now<int(post["next"]): return
	post["next"]=now+Queue.POLL_MINUTES
	if Queue.entries_of(ui.career).is_empty() and post["requests"].is_empty(): return
	var ctx:=_context(ui,now)
	if ctx.is_empty():
		stop(ui)
		if here: Sessions.refresh_wait_ui(ui)
		return
	var removed:=_prune(ui,post,ctx)
	var added:=_arrivals(ui,post,ctx)
	if not here or not (removed or added): return
	if added and bool(post["pause"]) and ui.clock_running and not ui._player_boundary_pending and not ui.has_meta("party_waiting"):
		ui._pause_clock(false,true)
	# Never replace a card between mouse-down and release. A stale click
	# still has to pass identity and eligibility checks in decide().
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		Sessions.refresh_wait_ui(ui)
		return
	# Otherwise defer only this panel, not the whole party catalogue.
	var view_ref: WeakRef=post.get("view")
	if view_ref!=null:
		var view: Variant=view_ref.get_ref()
		if is_instance_valid(view) and view.is_inside_tree() and not view.is_queued_for_deletion():
			view.call_deferred("_refresh_captain_inbox")

# Invoked ONLY after _await_player_boundary. No yields between the last check,
# the guest pass and the ordinary queue withdrawal / roster insertion.
static func decide(ui,post: Dictionary,request: Dictionary,accept: bool) -> String:
	var id:=str(request["id"])
	if not is_same(current(ui),post) or not is_same(post["requests"].get(id),request): return "Эта заявка уже закрыта."
	if not accept:
		_remove(post,id)
		return ""
	var reason:=host_reason(ui)
	if not reason.is_empty(): return reason
	var c: Dictionary=ui.career
	var now:=_now(c)
	var ctx:=_context(ui,now)
	if ctx.is_empty() or applicant(ui,request).is_empty() or _eligible(c,post,ctx,id).is_empty():
		_remove(post,id,true)
		return "Заявка больше неактуальна. Игрок недоступен или уже нашёл матч."
	var proposed: Array=ui.party_ids.duplicate()
	if id in proposed or proposed.size()+2>int(post["target"]) or proposed.size()>=Rules.PARTY_LIMIT: return "В этом составе нет места."
	for raw in proposed:
		var peer:=str(raw)
		if not Rules.availability_reason(c,peer,ctx["live"]).is_empty() or not Rules.available(c,peer,int(ctx["day"]),int(ctx["minute"])) or int(ctx["queue_cooldown"].get(Accounts.owner_id(peer),0))>now:
			return "Дождись возвращения напарника или проверь состав."
	proposed.append(id)
	var s: Dictionary=ctx["social"]
	var original: Dictionary=s["requeue_until"]
	s["requeue_until"]=original.duplicate()
	if not id in s["friends"]: s["requeue_until"][id]=maxi(now+180,int(original.get(id,0)))
	reason=Rules.queue_party_reason(c,proposed)
	if not reason.is_empty():
		s["requeue_until"]=original
		return str(ui._t(reason))
	# The NPC already consented on this ticket. Do not send an invitation
	# back, roll a second time, add a friend or start ranked automatically.
	Queue.leave(c,id,now)
	ui.party_ids.append(id)
	s["party_cooldown"][id]=now+15
	Sessions.resolve_plan(c,id,true)
	_remove(post,id)
	if proposed.size()+1>=int(post["target"]):
		stop(ui)
	else:
		post["roster"]=roster(ui)
		var updated:=_context(ui,now)
		if updated.is_empty(): stop(ui)
		else: _prune(ui,post,updated)
	return ""
