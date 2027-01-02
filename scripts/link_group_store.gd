extends RefCounted

# Career-local group rooms. Access is derived from the primary FACEIT account
# and the current contract, never from browser state or an editable UI label.
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Identity = preload("res://scripts/identity_link.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Special = preload("res://scripts/special_npc.gd")
const Voice = preload("res://scripts/link_chat_voice.gd")
const Pacing = preload("res://scripts/link_chat_pacing.gd")
const Living = preload("res://scripts/link_living_groups.gd")
const Discussion = preload("res://scripts/link_group_discussion.gd")
const ROOMS := ["elo:2000","elo:3000","tier:T3","tier:T2","tier:T1"]
const MAX_GROUPS := 12
const MAX_MEMBERS := 12
const MAX_POSTS := 120

static func state(c: Dictionary) -> Dictionary:
	if not c.get("link_groups") is Dictionary: c["link_groups"]={}
	var s: Dictionary=c["link_groups"]
	for key in ["groups","history","last_npc","read","pending_replies"]:
		if not s.get(key) is Dictionary: s[key]={}
	if not s.get("next_id") is int and not s.get("next_id") is float: s["next_id"]=1
	Discussion.migrate(s)
	return s

static func registered(c: Dictionary) -> bool:
	return bool(c.get("link_channels",{}).get("registered",false))

static func club_tier(c: Dictionary, tag: String) -> String:
	if tag.is_empty(): return ""
	var value: Variant=c.get("club_market",{}).get("clubs",{}).get(tag,{}).get("tier",-1)
	if (value is int or value is float) and int(value)>=0 and int(value)<3: return ["T3","T2","T1"][int(value)]
	var tier := str(c.get("living_world",{}).get("clubs",{}).get(tag,{}).get("tier",""))
	return tier if tier in ["T3","T2","T1"] else ""

static func team_key(c: Dictionary) -> String:
	var pro: Dictionary=c.get("pro_career",{})
	var deal: Dictionary=pro.get("contract",{})
	var tag := str(deal.get("tag",""))
	if not tag.is_empty() and int(c.get("day",1))<int(deal.get("end",2147483647)): return "team:"+tag
	var amateur: Dictionary=pro.get("amateur",{})
	if not amateur.is_empty() and not bool(amateur.get("archived",false)) and not str(amateur.get("name","")).is_empty():
		var ids: Array=amateur.get("roster",[]).duplicate()
		ids.sort()
		return "team:amateur:"+str([amateur["name"],ids]).sha256_text().left(20)
	return ""

static func player_tier(c: Dictionary) -> String:
	var key := team_key(c)
	if key.is_empty() or key.begins_with("team:amateur:"): return ""
	var tier := club_tier(c,key.trim_prefix("team:"))
	return tier if not tier.is_empty() else str(c.get("pro_career",{}).get("contract",{}).get("tier",""))

static func team_member(c: Dictionary, key: String, p: Dictionary) -> bool:
	if key.is_empty() or key!=team_key(c): return false
	if key.begins_with("team:amateur:"):
		return str(p.get("id","")) in c.get("pro_career",{}).get("amateur",{}).get("roster",[])
	return str(p.get("career_life",{}).get("club",""))==key.trim_prefix("team:")

static func allowed(c: Dictionary, key: String) -> bool:
	if not registered(c) or key.is_empty(): return false
	if key in ROOMS:
		if key.begins_with("elo:"): return int(Accounts.value(c,"main","elo",0))>=int(key.trim_prefix("elo:"))
		return player_tier(c)==key.trim_prefix("tier:")
	if key.begins_with("team:"): return key==team_key(c)
	if not key.begins_with("group:"): return false
	var group: Dictionary=state(c)["groups"].get(key,{})
	return not group.is_empty() and (not Living.npc_group(group) or bool(group.get("player_member",false)))

static func owned_count(c: Dictionary) -> int:
	var count := 0
	for group in state(c)["groups"].values():
		if not Living.npc_group(group): count+=1
	return count

static func visible_keys(c: Dictionary) -> Array:
	var keys: Array=[]
	if not registered(c): return keys
	var s := state(c)
	for key in s["groups"]:
		if Living.visible(c,s["groups"][key]): keys.append(key)
	return keys

static func invite_count(c: Dictionary) -> int:
	var count := 0
	if not registered(c): return count
	for row in state(c)["groups"].values():
		if Living.pending(c,row): count+=1
	return count

static func pending(c: Dictionary,key: String) -> bool:
	return registered(c) and Living.pending(c,state(c)["groups"].get(key,{}))

static func accept(c: Dictionary,key: String) -> bool:
	if not pending(c,key): return false
	var row: Dictionary=state(c)["groups"][key]
	row["player_member"]=true
	row["invite_until"]=0
	# Private history before joining is not disclosed.
	row["joined_at"]=(int(c.get("day",1))-1)*1440+int(c.get("calendar",{}).get("minute",0))
	row["joined_seq"]=int(state(c).get("message_seq",0))
	mark_read(c,key)
	return true

static func decline(c: Dictionary,key: String) -> bool:
	if not pending(c,key): return false
	state(c)["groups"][key]["invite_until"]=0
	return true

static func leave(c: Dictionary,key: String) -> bool:
	if not allowed(c,key) or not key.begins_with("group:"): return false
	var row: Dictionary=state(c)["groups"][key]
	if not Living.npc_group(row): return false
	row["player_member"]=false
	row["invite_until"]=0
	row["invite_again"]=int(c.get("day",1))+30
	state(c)["read"].erase(key)
	state(c)["pending_replies"].erase(key)
	return true

static func unread(c: Dictionary,key: String) -> int:
	if not allowed(c,key): return 0
	var s := state(c)
	var group: Dictionary=s["groups"].get(key,{})
	var last := maxi(int(s["read"].get(key,0)),int(group.get("joined_seq",0)))
	var inbox=load("res://scripts/link_private_inbox.gd")
	var social: Dictionary=inbox.existing_state(c)
	var count := 0
	for row in s["history"].get(key,[]):
		var id := str(row.get("id",""))
		if id!="you" and id not in social.get("blocked",[]) and id not in social.get("muted",[]) and int(row.get("seq",0))>last and not bool(row.get("player_seen",false)): count+=1
	return count

static func mark_read(c: Dictionary,key: String) -> void:
	if not allowed(c,key): return
	var rows := messages(c,key)
	if not rows.is_empty():
		var seen: Dictionary=state(c)["read"]
		seen[key]=maxi(int(seen.get(key,0)),int(rows.back().get("seq",0)))


static func invite_reason(c: Dictionary, id: String) -> String:
	var inbox=load("res://scripts/link_private_inbox.gd")
	if not registered(c) or id=="you" or inbox.author(c,id).is_empty(): return "UNAVAILABLE"
	if not inbox.reciprocal(c,"you",id): return "NOT FRIEND"
	return "" if inbox.group_contact(c,id) else "DECLINED"

static func invite_candidates(c: Dictionary) -> Array:
	var inbox=load("res://scripts/link_private_inbox.gd")
	var s: Dictionary=inbox.existing_state(c)
	if s.is_empty(): return []
	return inbox.known(c,s).filter(func(id): return invite_reason(c,str(id)).is_empty())

static func name_problem(groups:Dictionary,raw:String) -> String:
	var name:=raw.strip_edges()
	if name.length()<2 or name.length()>32: return "Название должно содержать от 2 до 32 символов."
	for i in range(name.length()):
		if name.unicode_at(i)<32 or name.unicode_at(i) in [127,0x2028,0x2029,0x202d,0x202e]: return "Убери специальные символы из названия."
	for group in groups.values():
		if not Living.npc_group(group) and str(group.get("name","")).nocasecmp_to(name)==0: return "Группа с таким названием уже есть."
	return ""

static func create(c: Dictionary, raw: String) -> String:
	var name := raw.strip_edges()
	var s := state(c)
	if not registered(c) or owned_count(c)>=MAX_GROUPS or not name_problem(s["groups"],name).is_empty(): return ""
	var serial := maxi(1,int(s["next_id"]))
	while s["groups"].has("group:%d"%serial): serial+=1
	var key := "group:%d"%serial
	s["next_id"]=serial+1
	s["groups"][key]={"name":name,"members":[],"created":int(c.get("day",1))}
	return key

static func invite(c: Dictionary, key: String, id: String) -> bool:
	if not key.begins_with("group:") or not allowed(c,key) or Living.npc_group(state(c)["groups"][key]) or not invite_reason(c,id).is_empty(): return false
	var members: Array=state(c)["groups"][key]["members"]
	if id in members or members.size()>=MAX_MEMBERS-1: return false
	members.append(id)
	var group: Dictionary=state(c)["groups"][key]
	var joined: Dictionary=group.get("member_join_seq",{})
	joined[id]=int(state(c).get("message_seq",0))
	group["member_join_seq"]=joined
	return true

static func remove(c: Dictionary, key: String, id: String) -> bool:
	if not key.begins_with("group:") or not allowed(c,key) or Living.npc_group(state(c)["groups"][key]): return false
	var members: Array=state(c)["groups"][key]["members"]
	if not id in members: return false
	members.erase(id)
	var group: Dictionary=state(c)["groups"][key]
	if group.get("member_join_seq") is Dictionary: group["member_join_seq"].erase(id)
	return true

static func delete(c: Dictionary, key: String) -> bool:
	if not key.begins_with("group:") or not allowed(c,key) or Living.npc_group(state(c)["groups"][key]): return false
	var s := state(c)
	s["groups"].erase(key)
	s["history"].erase(key)
	s["last_npc"].erase(key)
	s["read"].erase(key)
	s["pending_replies"].erase(key)
	return true

static func signature(c: Dictionary, key: String) -> String:
	var s := state(c)
	var history := messages(c,key)
	var last: Dictionary=history.back() if not history.is_empty() else {}
	var current: Dictionary=s["groups"].get(key,{})
	var visible := visible_keys(c)
	var counts := {}
	for room in visible+ROOMS: counts[room]=unread(c,str(room))
	var receipts: Array=[]
	for row in history:
		if row is Dictionary and row.get("id")=="you":
			var summary:=reader_summary(row)
			receipts.append([row.get("seq",0),summary["count"],summary["last"]])
	return str([registered(c),key,allowed(c,key),team_key(c),player_tier(c),int(Accounts.value(c,"main","elo",0)),history.size(),last.get("seq",0),last.get("at",0),visible,invite_count(c),counts,receipts,Living.plan_status(current,int(c.get("day",1)),int(c.get("calendar",{}).get("minute",0)))])

static func messages(c: Dictionary, key: String) -> Array:
	if not allowed(c,key): return []
	var s := state(c)
	var rows: Array=s["history"].get(key,[])
	var group: Dictionary=s["groups"].get(key,{})
	if Living.npc_group(group):
		var result: Array=[]
		for row in rows:
			if int(row.get("seq",0))<=int(group.get("joined_seq",0)): continue
			var copy: Dictionary=row.duplicate(true)
			if int(copy.get("reply_to",{}).get("seq",0))<=int(group.get("joined_seq",0)): copy.erase("reply_to")
			result.append(copy)
		return result
	return rows

static func append(c: Dictionary, key: String, entry: Dictionary) -> void:
	var s := state(c)
	var rows: Array=s["history"].get(key,[])
	s["message_seq"]=int(s.get("message_seq",0))+1
	entry["seq"]=s["message_seq"]
	rows.append(entry)
	while rows.size()>MAX_POSTS: rows.pop_front()
	s["history"][key]=rows

static func message_by_seq(c: Dictionary,key: String,seq: int) -> Dictionary:
	if seq<=0: return {}
	for msg in messages(c,key):
		if int(msg.get("seq",0))==seq: return msg
	return {}

static func toggle_reaction(c: Dictionary,key: String,seq: int,reaction: String) -> bool:
	if reaction not in ["+1","GG"] or message_by_seq(c,key,seq).is_empty(): return false
	for msg in state(c)["history"].get(key,[]):
		if int(msg.get("seq",0))!=seq: continue
		if msg.get("reaction","")==reaction: msg.erase("reaction")
		else: msg["reaction"]=reaction
		return true
	return false

static func send(c: Dictionary, key: String, raw: String, quote_seq: int=0,prompt_topic: String="") -> bool:
	var value := raw.strip_edges()
	if not allowed(c,key) or value.is_empty() or value.length()>300: return false
	var stamp := (int(c.get("day",1))-1)*1440+int(c.get("calendar",{}).get("minute",0))
	var rows := messages(c,key)
	if not rows.is_empty() and rows.back().get("id","")=="you" and rows.back().get("text","")==value and int(rows.back().get("at",-1))==stamp: return false
	var entry := Identity.player_author(c["link_channels"])
	if entry.is_empty(): return false
	entry.merge({"text":value,"at":stamp,"kind":"PLAYER"})
	if quote_seq>0:
		var quote := message_by_seq(c,key,quote_seq)
		if quote.is_empty(): return false
		entry["reply_to"]={"seq":quote_seq,"name":str(quote.get("name","")),"ru":str(quote.get("text",quote.get("ru",""))).left(160),"en":str(quote.get("text",quote.get("en",""))).left(160)}
	if prompt_topic in Discussion.TOPICS: entry["prompt_topic"]=prompt_topic
	append(c,key,entry)
	if key.begins_with("group:") and prompt_topic!="PLAN":
		Discussion.schedule(state(c),key,entry)
	return true

# Deferred chat is independent of matchmaking and never changes bonds, Elo,
# availability or the result of a match. Called only as game time advances.
static func tick(c: Dictionary,status_for: Callable) -> bool:
	if not c.get("link_groups") is Dictionary: return false
	var s := state(c)
	var stamp := (int(c.get("day",1))-1)*1440+int(c.get("calendar",{}).get("minute",0))
	var visited:=_read_visits(c,s,stamp,status_for)
	for key in s["pending_replies"].keys():
		if not allowed(c,str(key)):
			s["pending_replies"].erase(key)
			continue
		var job: Dictionary=s["pending_replies"][key]
		if stamp>=int(job.get("expires",0)):
			s["pending_replies"].erase(key)
			continue
		if stamp<int(job.get("due",0)): continue
		var source := message_by_seq(c,str(key),int(job.get("source",0)))
		if source.is_empty() or source.get("id","")!="you":
			s["pending_replies"].erase(key)
			continue
		var group: Dictionary=s["groups"][key]
		var reply := Discussion.choose(c,str(key),group,job,source,messages(c,str(key)),stamp,status_for)
		if reply.is_empty():
			job["due"]=stamp+30
			continue
		var token := "chat:%s:%d:%d"%[str(key),int(source["seq"]),int(job.get("turn",0))]
		var author := Identity.npc_author(str(reply["id"]),Accounts.owner(c,str(reply["id"])))
		if author.is_empty():
			job["due"]=stamp+30
			continue
		reply.merge(author,true)
		# Only the actual quoted message has evidence of being read by this NPC.
		var quoted_seq:=int(reply.get("reply_to",{}).get("seq",0))
		if quoted_seq>0: _record_reader(c,s,str(key),str(author["id"]),quoted_seq,stamp,"REPLY")
		append(c,str(key),reply)
		Pacing.record(c,str(key),str(reply["id"]),token,stamp)
		if not Discussion.continue_thread(job,reply,stamp): s["pending_replies"].erase(key)
		return true
	return visited

# Bounded, deterministic NPC activity from actual settled matches. Do not
# consume simulation RNG, reveal alternate owners or invent real-person quotes.
static func observe(c: Dictionary, match_id: String, result: Dictionary, people: Dictionary, day: int, minute: int) -> bool:
	if match_id.is_empty() or Pacing.seen(c,match_id): return false
	var s := state(c)
	Living.observe(c,s,match_id,result,people,day,minute)
	var stamp := (day-1)*1440+clampi(minute,0,1439)
	# A real proposed session may be announced once; respect the same caps.
	for key in s["groups"]:
		var group: Dictionary=s["groups"][key]
		var plan: Dictionary=group.get("plan",{})
		var owner := str(group.get("owner",""))
		if plan.get("created_match","")!=match_id or not people.has(owner) or not Pacing.allowed(c,key,owner,stamp): continue
		var author := Identity.npc_author(owner,people[owner])
		if author.is_empty(): continue
		author.merge({"at":stamp,"kind":"NPC","match_id":match_id,"ru":"Если завтра у всех получится, соберёмся между 18 и 22. Посмотрим по расписанию.","en":"If everyone is free tomorrow, let's try between 18:00 and 22:00. Depends on our schedules.","event":"PLAN"})
		append(c,key,author)
		Pacing.record(c,key,owner,match_id,stamp)
		return true
	if posmod((match_id+"/link-groups").hash(),100)>=8: return false
	var team := team_key(c)
	var candidates := {}
	for row in result.get("scoreboard",[]):
		if not row is Dictionary: continue
		var id := str(row.get("id",""))
		if not id.begins_with("npc_") or id.begins_with("npc_alt_") or not people.has(id) or Special.is_identity(id): continue
		var p: Dictionary=people[id]
		if p.has("public_handle") or p.has("reference_stats") or bool(p.get("streamer_pack",false)) or p.has("retired_day") or int(row.get("team",-1)) not in [0,1] or str(row.get("name","")).is_empty(): continue
		if Identity.npc_author(id,p).is_empty(): continue
		var keys: Array=[]
		for limit in [2000,3000]:
			if not bool(p.get("faceit_no_account",false)) and int(p.get("elo",0))>=limit: keys.append("elo:%d"%limit)
		var tier := club_tier(c,str(p.get("career_life",{}).get("club","")))
		if not tier.is_empty(): keys.append("tier:"+tier)
		if team_member(c,team,p): keys.append(team)
		for key in s["groups"]:
			if id in s["groups"][key]["members"]: keys.append(key)
		for key in keys:
			if not Pacing.allowed(c,key,id,stamp): continue
			if not candidates.has(key): candidates[key]=[]
			candidates[key].append(row)
	# Prefer private rooms when a real member has something to say. Otherwise
	# rotate ranked rooms deterministically; never broadcast the same match.
	var keys: Array=candidates.keys()
	keys.sort_custom(func(a,b):
		var pa := Pacing.lane(str(a))=="private"
		var pb := Pacing.lane(str(b))=="private"
		if pa!=pb: return pa
		return (match_id+str(a)).hash()<(match_id+str(b)).hash())
	for key in keys:
		var history: Array=s["history"].get(key,[])
		if history.any(func(old): return old.get("match_id","")==match_id): continue
		var rows: Array=candidates[key]
		var row := Voice.select_author(rows,match_id+str(key))
		var id := str(row["id"])
		var line := Voice.match_message(id,match_id,row,result)
		line.merge(Identity.npc_author(id,people[id]),true)
		line.merge({"at":stamp,"kind":"NPC","match_id":match_id})
		if Pacing.lane(str(key))=="private" and not history.is_empty():
			var previous: Dictionary=history.back()
			if previous.get("id","")!=id and previous.get("kind","")=="NPC" and stamp-int(previous.get("at",stamp))<=1440 and posmod((match_id+str(key)+"/reply").hash(),100)<60:
				line["reply_to"]={"seq":int(previous.get("seq",0)),"name":str(previous.get("name","")),"ru":str(previous.get("ru","")),"en":str(previous.get("en",""))}
				# Only refer to the real earlier message. The new text already
				# contains the new result, so don't repeat a stock introduction.
				if previous.get("event","")!="PLAN":
					var won := str(line.get("event","")).ends_with("WIN")
					var old_won := str(previous.get("event","")).ends_with("WIN")
					var choice := posmod((match_id+id+"/context").hash(),3)
					var ru: Array=["Неплохо, у меня тоже победа.","Хороший результат. Моя карта тоже удачная.","Похоже, у нас обоих сегодня удачная игра."] if old_won and won else ["У тебя получилось лучше, у меня луз.","Поздравляю, а мне в этот раз не повезло.","Круто, что забрал. У меня другой итог."] if old_won else ["У меня тоже поражение.","Понимаю, моя карта тоже не задалась.","Похожая история, тоже не взял карту."] if not won else ["Бывает. У меня карта получилась лучше.","Не самый приятный результат. Я свою карту забрал.","Сочувствую. У меня на этот раз победа."]
					var en: Array=["Nice, I won too.","Good result. My map went well too.","Looks like both of us had a good game."] if old_won and won else ["You did better; I lost.","Congrats, mine didn't go so well.","Nice win. My result was different."] if old_won else ["I lost too.","I get it; my map didn't go well either.","Similar story, I didn't take the map either."] if not won else ["It happens. Mine went better.","Rough result. I took my map.","Sorry to hear it. I won this time."]
					if str(previous.get("event","")).ends_with("WIN") or str(previous.get("event","")).ends_with("LOSS"):
						line["ru"]=str(ru[choice])+" "+str(line["ru"])
						line["en"]=str(en[choice])+" "+str(line["en"])
		append(c,str(key),line)
		s["last_npc"][key]=stamp
		Pacing.record(c,str(key),id,match_id,stamp)
		return true
	return false


static func player_read(c: Dictionary,key: String,row: Dictionary) -> bool:
	var s:=state(c)
	var joined:=int(s["groups"].get(key,{}).get("joined_seq",0))
	return row.get("id")=="you" or bool(row.get("player_seen",false)) or int(row.get("seq",0))<=maxi(joined,int(s["read"].get(key,0)))

static func mark_visible(c: Dictionary,key: String,serials: Array,now: int) -> bool:
	if not allowed(c,key): return false
	var s:=state(c)
	var social: Dictionary=load("res://scripts/link_private_inbox.gd").existing_state(c)
	var changed:=false
	for row in s["history"].get(key,[]):
		if not row is Dictionary or not int(row.get("seq",-1)) in serials or player_read(c,key,row): continue
		if row.get("id") in social.get("blocked",[]) or row.get("id") in social.get("muted",[]): continue
		if int(row.get("at",now+1))>now or int(row.get("at",-1))<0: continue
		row["player_seen"]=true
		row["player_read_minute"]=now
		changed=true
	return changed

static func total_unread(c: Dictionary) -> int:
	var keys:=visible_keys(c)+ROOMS
	var team:=team_key(c)
	if not team.is_empty(): keys.append(team)
	var count:=0
	for key in keys: count+=unread(c,str(key))
	return count


# A member may silently open a private group without participating in a
# discussion. Public/ranked rooms are not enumerated: no invented audience.
static func _record_reader(c: Dictionary,s: Dictionary,key: String,reader: String,seq: int,stamp: int,source: String) -> bool:
	if reader=="you" or seq<=0 or source not in ["VISIT","REPLY"]: return false
	var group: Dictionary=s["groups"].get(key,{})
	if group.is_empty() or reader not in group.get("members",[]): return false
	var joined: Dictionary=group.get("member_join_seq",{})
	if seq<=int(joined.get(reader,0)): return false
	var inbox=load("res://scripts/link_private_inbox.gd")
	if inbox.author(c,reader).is_empty(): return false
	var social: Dictionary=inbox.existing_state(c,reader)
	for row in s["history"].get(key,[]):
		if not row is Dictionary or int(row.get("seq",0))!=seq: continue
		var sender:=str(row.get("id",""))
		if sender==reader or sender.is_empty() or int(row.get("at",stamp+1))>stamp: return false
		if sender in social.get("blocked",[]) or sender in social.get("muted",[]): return false
		var readers: Variant=row.get("readers",{})
		if not readers is Dictionary or readers.has(reader): return false
		readers[reader]=stamp
		row["readers"]=readers
		var sources: Dictionary=row.get("reader_sources",{}) if row.get("reader_sources",{}) is Dictionary else {}
		sources[reader]=source
		row["reader_sources"]=sources
		return true
	return false

static func _read_visits(c: Dictionary,s: Dictionary,stamp: int,status_for: Callable) -> bool:
	if not status_for.is_valid(): return false
	var hour:=floori(float(stamp)/60.0)
	if hour<=int(s.get("read_visit_hour",-1)): return false
	s["read_visit_hour"]=hour
	var keys: Array=s["groups"].keys()
	if keys.is_empty(): return false
	var cursor:=posmod(int(s.get("read_visit_cursor",0)),keys.size())
	var changed:=false
	# Two rooms and one member per room per clock hour, at most six newly
	# read posts per visit. Never catch up by replaying missed hours.
	for offset in range(mini(2,keys.size())):
		var key:=str(keys[(cursor+offset)%keys.size()])
		s["read_visit_cursor"]=(cursor+offset+1)%keys.size()
		if not key.begins_with("group:"): continue
		var group: Dictionary=s["groups"][key]
		var members: Array=group.get("members",[])
		var rows: Array=s["history"].get(key,[])
		if members.is_empty() or rows.is_empty(): continue
		var member_cursor:=posmod(int(group.get("read_member_cursor",0)),members.size())
		group["read_member_cursor"]=(member_cursor+1)%members.size()
		var reader:=str(members[member_cursor])
		if reader=="you" or not reader.begins_with("npc_"): continue
		var visits: Dictionary=group.get("read_visits",{})
		if stamp-int(visits.get(reader,-10000))<120: continue
		var inbox=load("res://scripts/link_private_inbox.gd")
		var p: Dictionary=inbox.person(c,reader)
		if p.is_empty() or inbox.author(c,reader).is_empty(): continue
		var dialogue=load("res://scripts/social_dialogue.gd")
		var traits: Dictionary=dialogue.traits(reader)
		var attention=load("res://scripts/npc_chat_attention.gd")
		var status:=str(status_for.call(reader))
		if not attention.visit(reader,key,status,stamp,traits): continue
		var budget:=int(attention.budget(status,traits))
		var joined: Dictionary=group.get("member_join_seq",{})
		var count:=0
		for i in range(rows.size()-1,-1,-1):
			var row: Variant=rows[i]
			if not row is Dictionary: continue
			var seq:=int(row.get("seq",0))
			if seq<=int(joined.get(reader,0)) or not attention.mature(reader,key,int(row.get("at",stamp+1)),stamp,seq,status): continue
			if _record_reader(c,s,key,reader,seq,stamp,"VISIT"):
				count+=1
				changed=true
			if count>=budget: break
		visits[reader]=stamp
		# Membership removals must not leave a growing per-room visit map.
		for id in visits.keys():
			if id not in members: visits.erase(id)
		group["read_visits"]=visits
	return changed

# UI projection of recorded readers. Unknown/legacy receipt times are not
# substituted; current names are not used to rewrite a historical author.
static func reader_summary(row: Dictionary) -> Dictionary:
	var readers: Variant=row.get("readers",{})
	var sources: Variant=row.get("reader_sources",{})
	var result:={"count":0,"visits":0,"replies":0,"last":-1}
	if not readers is Dictionary: return result
	for id in readers:
		var at: Variant=readers[id]
		if not id is String or not id.begins_with("npc_") or id.begins_with("npc_alt_") or not (at is int or at is float) or not is_finite(float(at)) or int(at)<int(row.get("at",0)): continue
		result["count"]+=1
		result["last"]=maxi(int(result["last"]),int(at))
		var source:=str(sources.get(id,"")) if sources is Dictionary else ""
		if source=="VISIT": result["visits"]+=1
		elif source=="REPLY": result["replies"]+=1
	return result
