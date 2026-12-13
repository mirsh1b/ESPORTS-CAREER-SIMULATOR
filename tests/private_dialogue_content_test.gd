extends SceneTree

# Minimal saved ledgers only: no user files, world generation, timers, NPC
# progression or defaults that force an invitation to succeed.
const D=preload("res://scripts/social_dialogue.gd")
const S=preload("res://scripts/npc_dialogue_situations.gd")
const C=preload("res://scripts/social_dialogue_catalog.gd")
const M=preload("res://scripts/dialogue_moments.gd")
const T=preload("res://scripts/private_dialogue_turns.gd")
const ID:="npc_0342"

func _initialize() -> void:
	call_deferred("_run")

func _ledger(link: bool=false) -> Dictionary:
	var s:={"dialogue_serial":1,"dm_threads":{ID:[{"source":"DIRECT","text":"Привет!","owner_seen":true,"id":ID,"minute":200,"serial":1}]},
		"shared_matches":{ID:{"recent":[{"map":"Mirage","score":"16:12","day":1,"won":true}]}},
		"dialogue_feed":[],"blocked":[],"muted":[],"bonds":{},"friends":[],"friend_links":{},"link_seen":{}}
	if link: s.owner_uid="link:you"
	return s

func _catalogue(link: bool) -> void:
	var all:=C.groups([],link)
	var indexed:=C.search_index(all)
	var seen:={}
	for group in all:
		if group.title=="Все темы": continue
		var size:=0
		for row in group.rows:
			for text in row.variants:
				var normal:=S.normalized_input(text)
				assert(not seen.has(normal),text)
				seen[normal]=true
				size+=1
				if S.party_intent(text) or S.friend_intent(text):
					assert(not link and row.title in ["Пригласить в пати","Добавить в друзья"],text)
		print("BANK: ",link," ",group.title," ",group.rows.size(),"/",size)
	print("BANK: ",link," unique ",seen.size()," actions ",all.back().rows.size())
	assert(C.search_indexed(indexed,"го фейсит").is_empty()==link)
	assert(not C.search_indexed(indexed,"Как улучшить").is_empty())
	var unavailable:=C.search_index(C.groups([],link,{"allow_party":false,"known":true}))
	assert(C.search_indexed(unavailable,"го фейсит").is_empty())
	var active:=C.search_index(C.groups([],link,{"can_ask":true}))
	assert(not C.search_indexed(active,"подробнее").is_empty())

func _bank() -> void:
	var seen:={}
	var prompts:={}
	var entries:=0
	for key in S.TOPICS:
		var bank: Dictionary=S.TOPICS[key]
		assert(bank.ru.size()==3 and bank.answer_ru.size()==9)
		assert(key in S.FOLLOWUPS and S.FOLLOWUPS[key].size()==3)
		for old in bank.legacy_ru: assert(S.classify(old)==key,old)
		for slot in bank.ru.size():
			var prompt: String=bank.ru[slot]
			assert(S.classify(prompt)==key and S.question_slot(key,prompt)==slot,prompt)
			assert(not S.party_intent(prompt) and not S.friend_intent(prompt),prompt)
			assert(not prompts.has(C.normalize(prompt)),prompt)
			prompts[C.normalize(prompt)]=true
			for i in 3:
				var response:=S.compose(key,"ONLINE","","CALM",i+6,62.0,true,prompt)
				assert(response.ru==bank.answer_ru[slot*3+i],prompt)
				assert(not seen.has(C.normalize(response.ru)),response.ru)
				seen[C.normalize(response.ru)]=true
		for text in S.ELABORATION.get(key,[]):
			assert(not seen.has(C.normalize(text)),text)
			seen[C.normalize(text)]=true
		for pair in S.PERSONAL_TOPICS.get(key,{}).values():
			for text in pair[0]:
				assert(not seen.has(C.normalize(text)),text)
				seen[C.normalize(text)]=true
	print("BANK: questions=",prompts.size()," answers/expansions/voices=",seen.size())
	for channel in T.PAIRS:
		for option in T.PAIRS[channel]:
			entries+=1
			var q: String=option.text
			assert(not S.party_intent(q) and not S.friend_intent(q) and not S.followup_intent(q),q)
			assert(not D.LinkMemory.wants_recall(q),q)
			assert(not S.classify(q) in ["INSULT","APOLOGY","PRAISE","FRIEND"],q)
			assert(not prompts.has(C.normalize(q)),q)
			prompts[C.normalize(q)]=true
			assert(option.next=="END" or T.PAIRS.has(option.next))
			for i in option.answers.size():
				var answer:=T.respond(q,channel,"ONLINE",false,i)
				assert(answer.ru==option.answers[i] and not seen.has(C.normalize(answer.ru)),answer.ru)
				assert(answer.get(T.KEY,"END")==option.next)
				assert(not T.respond(q,"","ONLINE",false,i).has(T.KEY))
				seen[C.normalize(answer.ru)]=true
	print("BANK: contextual choices=",entries," incl. answers ",seen.size())
	assert(entries==32 and seen.size()==516)
	assert(D.Policy.recently_replied([{"source":"DIRECT","reply":"Старый ответ."}],{"ru":"старый ответ"}))

func _exchange(link: bool,first: String,sequence: Array) -> void:
	var c:={"day":1,"calendar":{"minute":202}}
	var s:=_ledger(link)
	var text:=first
	for step in sequence.size():
		var now:=202+step*6
		c.calendar.minute=now
		var old:=int(s.dialogue_serial)
		assert(D.send_text(c,s,ID,text,"ONLINE","",0.0,{},{"friend":true}))
		assert(int(s.dialogue_serial)==old+2)
		var thread:=D.thread_messages(s,ID)
		var reply: Dictionary=thread[0]
		assert(reply.reply_to_serial==thread[1].serial and reply.source=="DIRECT")
		assert(T.current(s,ID,thread,now)=="","Unseen answer disclosed")
		assert(D.mark_visible(s,ID,[reply.serial],now))
		s=JSON.parse_string(JSON.stringify(s))
		thread=D.thread_messages(s,ID)
		var found:=T.current(s,ID,thread,now)
		print("EXAMPLE ",link,": ",text," > ",reply.reply.ru," [",found,"]")
		assert(found==sequence[step],"Wrong turn "+str(sequence[step]))
		assert(T.current(s,ID,thread,now+T.TTL+1)=="")
		assert(T.current(s,"npc_other",thread,now)=="")
		assert(T.current(s,ID,[thread[0],thread[0],thread[1]],now)=="")
		var before:=s.duplicate(true)
		var options:=M.prompts(s,ID,"ONLINE",link,thread,false,now)
		assert(options.size()==3 and before==s)
		if link: assert(not str(options).contains("Mirage"))
		if found!="":
			assert(options[0].text==T.PAIRS[found][0].text, str(options))
			text=options[0].text
	var thread:=D.thread_messages(s,ID)
	s.blocked.append(ID)
	assert(T.current(s,ID,thread,240)=="" and M.prompts(s,ID,"ONLINE",link,thread,false,240).is_empty())
	assert(not D.send_text(c,s,ID,"Привет","ONLINE","",0.0))
	s.blocked.clear()
	s.muted.append(ID)
	assert(not D.send_text(c,s,ID,"Привет","ONLINE","",0.0))

func _actions() -> void:
	for result in ["PARTY INVITATION ACCEPTED","PARTY INVITATION DECLINED","LINK ONLY"]:
		var link: bool=result=="LINK ONLY"
		var c:={"day":1,"calendar":{"minute":203}}
		var s:=_ledger(link)
		var action:={"type":"PARTY","result":result}
		assert(D.send_text(c,s,ID,"Го в пати?","ONLINE","",0.0,action,{"friend":true}))
		var history:=D.thread_messages(s,ID)
		assert(D.mark_visible(s,ID,[history[0].serial],203))
		var branch:=T.current(s,ID,history,203)
		assert(branch==("BRIDGE" if link else ("DECLINE" if result.ends_with("DECLINED") else "ACCEPT")))
		var options:=M.prompts(s,ID,"ONLINE",link,history,true,203)
		for option in options: assert(not S.party_intent(option.text) and not S.friend_intent(option.text))
		assert(not s.has("party") and s.friends.is_empty())
	var c:={"day":1,"calendar":{"minute":203}}
	var cold:=_ledger()
	assert(D.send_text(c,cold,ID,"Ты свободен?","ONLINE","",0.0,{},{"professional":true,"friend":false,"target_respect":99,"authority":0,"sender_elo":650}))
	assert(D.thread_messages(cold,ID)[0].delivery=="UNREAD")
	var s:=_ledger()
	var feed:={}
	for i in 4:
		var row:=D.emit(c,s,ID,"CHECKIN","FRIEND")
		assert(not feed.has(row.voice.ru))
		feed[row.voice.ru]=true
	for i in 4: assert(D.send_text(c,s,ID,"Ты свободен?","ONLINE","",0.0,{},{"friend":true}))
	assert(not D.can_chat_action(c,s,ID,"ONLINE"))
	assert(not D.thread_messages(s,ID)[0].get("reply",{}).has(T.KEY))

func _run() -> void:
	_bank()
	_catalogue(true)
	_catalogue(false)
	_exchange(false,"С чего начнём разбор нашей последней игры на Mirage?",["WIN","REVIEW","NOTES",""])
	_exchange(true,"Разберём вместе повтор?",["REVIEW","NOTES",""])
	_exchange(true,"Ты свободен?",["READY","FORMAT","CONTACT",""])
	_actions()
	print("PASS: private content, exact replies, channel boundaries, cooldown, save roundtrip and read-dependent choices")
	quit()
