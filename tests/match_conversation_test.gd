extends SceneTree

const Chat=preload("res://scripts/faceit_match_chat.gd")
const UI=preload("res://scripts/faceit_match_chat_ui.gd")
const Words=preload("res://scripts/match_conversation.gd")
const Identity=preload("res://scripts/identity_match_session.gd")
const Sim=preload("res://scripts/match_simulator.gd")
const Voices=preload("res://scripts/match_voice.gd")

class Room extends Control:
	var page_scroll: ScrollContainer
	var ui_language="ru"
	var career: Dictionary={}
	var match_busy=true
	var room_simulator
	var view: Control
	func _refresh_match_chat():
		UI.refresh(self,view,room_simulator.result,match_busy)
	func _select_page_section(_id): pass

var failures:=0
var checks:=0
func check(condition: bool, label: String) -> void:
	checks+=1
	if not condition:
		failures+=1
		if failures<=10: printerr("FAIL ",label)

func setup(revision: int=18,seed_value: int=12) -> Dictionary:
	var lobby:={"ranked_grief_v1":true,Chat.KEY:{},"_faceit_chat_revision":revision}
	var result:={"scoreboard":[],"rounds":[]}
	for i in 10:
		var id: String="you" if i==0 else "test_"+str(i)
		var nick: String="Frame Tamer" if i==1 else "Player"+str(i)
		result.scoreboard.append({"team":int(i>=5),"id":id,"name":nick,"role":"AWP","elo_before":2262})
		lobby[Chat.KEY][id]={"pro":false,"public_pro":false,"elo":2262,"voice":{"style":"WARM","sociability":85,"patience":60,"ambition":75}}
	var state:=Chat.begin(result,lobby,seed_value)
	return {"result":result,"state":state}

func _initialize(): _run.call_deferred()

func _round_parity() -> void:
	var teams: Array=[[],[]]
	for i in 10:
		var id:="npc_%04d"%(i+17)
		var handle:=Identity.ChatPersonality.original_name(id)
		teams[int(i>=5)].append({"id":id,"name":handle,"public_handle":handle,"elo":2000,"skill":65.0,"preferred_role":["RIFLER","IGL","SUPPORT","AWP","ENTRY"][i%5],"matches":40})
	var lobby:={"map":"NUKE","ours":teams[0],"theirs":teams[1],"our_avg":2000.0,"enemy_avg":2000.0,
		"auto_role_seed":417,"ranked_grief_v1":true,"grief_day":12,"round_balance_model":7}
	var career:={"player_name":"QA","day":12,"elo":2000,"skill":62.0,"preferred_role":"AWP"}
	var before:=Sim.new()
	var after:=Sim.new()
	var latest:=Sim.new()
	Identity.freeze({},lobby,teams[0],teams[1])
	latest.start_match(career.duplicate(true),"NUKE",7325,lobby.duplicate(true))
	check(latest.match_chat_state.get("revision")==19 and latest.match_chat_state.roster[0].voice.has("match_personal"),"current version frozen with public roster")
	lobby["_faceit_chat_revision"]=17
	before.start_match(career.duplicate(true),"NUKE",7325,lobby.duplicate(true))
	lobby["_faceit_chat_revision"]=18
	after.start_match(career.duplicate(true),"NUKE",7325,lobby.duplicate(true))
	check(before.match_chat_state.get("revision")==17 and after.match_chat_state.get("revision")==18,"both chat revisions active")
	for i in 10:
		var historical:=before.play_round()
		check(var_to_bytes(historical)==var_to_bytes(after.play_round()),"round events and economy")
		check(before.rng.state==after.rng.state and before.result.scoreboard==after.result.scoreboard,"combat RNG and scoreboard")
		check(var_to_bytes(historical)==var_to_bytes(latest.play_round()),"v19 round events and economy")
		check(after.rng.state==latest.rng.state and after.result.scoreboard==latest.result.scoreboard,"new voices do not change RNG or scoreboard")
	check(not after.result.get("match_chat",[]).is_empty(),"live messages")
	print("CHAT PROGRESS: ten simulator rounds compared")

func _addressed() -> void:
	for id in ["npc_0030","npc_0017","npc_900370"]:
		var nick:=Identity.ChatPersonality.original_name(id)
		var profile:={"id":id,"name":nick,"public_handle":nick}
		var speaker:=Identity._chat_profile({},profile,Identity.capture({},profile))
		var plan: String=Voices.Lines.TACTICS[nick][0]
		var seen:=false
		for seed_value in range(1,17):
			var room:=setup(19,seed_value)
			room.state.rows.clear()
			room.state.roster[1].merge({"id":id,"name":nick,"voice":speaker.voice},true)
			room.result.scoreboard[1].merge({"id":id,"name":nick},true)
			var sim:=Sim.new()
			sim.finished=false
			sim.result=room.result
			sim.match_chat_state=room.state
			check(sim.send_match_chat("@"+nick+" какой план?","TEAM"),"send to "+nick)
			var opening:={"number":1,"winner":"YOU","our_score":1,"enemy_score":0,"events":[],"player_rounds":[]}
			sim.result.rounds.append(opening)
			Chat.advance(room.state,sim.result,opening,false)
			var row: Dictionary=room.state.rows.back()
			if row.ru!=plan: continue
			check(row.channel=="TEAM" and row.reply_to==1 and row.speaker_id==id and Chat.visible(room.result,true).is_empty(),"addressed reply stays private")
			print("CHAT PROGRESS: ",nick," — ",row.ru)
			seen=true
			break
		check(seen,"missing personal plan for "+nick)

func _catalog() -> void:
	var topics: Array=["PLAN","CLUTCH","LOSS","PRAISE","FLASH_CALL","RIVAL_CLUTCH","HELLO","FLASH","CLOSE","APOLOGY","TRADE","DRY"]
	var covered: Dictionary={}
	var unique: Dictionary={}
	var counts: Dictionary={}
	var rng:=RandomNumberGenerator.new()
	rng.seed=12356
	var lines:=0
	var available_count:=0
	var latin:=RegEx.new()
	latin.compile("[a-zA-Z]")
	for slot in Identity.StreamerCatalog.TOTAL:
		var id:=Identity.StreamerCatalog.seed_identity(slot)
		var ref: Dictionary=Identity.ReferenceNames.REAL_PROFILES.get(id,Identity.StreamerCatalog.lookup_profile(id))
		if ref.is_empty(): continue
		var handle:=Identity.ChatPersonality.original_name(id)
		var category: String=ref.get("category","STREAMER")
		var profile:={"id":id,"name":handle,"public_handle":handle,"npc_category":category,"role":ref.get("role","RIFLER")}
		var account:=Identity.capture({},profile)
		var voice: Dictionary=Identity._chat_profile({},profile,account).voice
		if ref.get("cs2_media_guest_v1",false):
			var guest:=profile.duplicate()
			guest.faceit_no_account=true
			check(Identity.capture({},guest).is_empty(),"no invented guest account")
		elif ref.get("account_buyer",false):
			var buyer:=profile.duplicate()
			buyer.account_buyer=true
			check(not Identity._chat_profile({},buyer,account).voice.has("match_personal"),"no signature on purchased account")
		else: available_count+=1
		var bank: Dictionary={}
		for topic in topics:
			var variants:=Voices.choices(voice,topic)
			if variants.is_empty(): continue
			bank[topic]=variants
			lines+=variants.size()
			for line in variants:
				var rendered: String=Words._format(line,"Тестовый игрок",{}).ru
				check(rendered.length()<=120 and not rendered.contains("{") and not rendered.contains("://"),"format "+handle)
				check(latin.search(rendered.replace("CS","").replace("AWP",""))==null,"untranslated "+rendered)
			var rival: bool=topic=="RIVAL_CLUTCH"
			var team: bool=topic not in ["RIVAL_CLUTCH","HELLO","CLUTCH","CLOSE"]
			var heard:=false
			for attempt in 12:
				var text:=Voices.select(voice,"CLUTCH" if rival else topic,not rival,team,rng)
				if text in variants:
					heard=true
					break
			check(heard,"unreachable "+handle+" "+topic)
		check(bank.size()>=3,"missing repertoire "+id+" "+handle)
		check(Voices.select(voice,"PLAN",true,false,rng)=="" and Voices.select(voice,"FLASH_CALL",false,true,rng)=="","no tactical leak "+id)
		unique[JSON.stringify(bank)]=true
		covered[handle]=true
		counts[category]=counts.get(category,0)+1
		account.nick="Новый ник"
		check(not Identity._chat_profile({},profile,account).voice.has("match_personal"),"anonymous "+id)
		account.nick=handle
		account.owner_id="you"
		check(not Identity._chat_profile({},profile,account).voice.has("match_personal"),"borrowed "+id)
	for entries in [Voices.Lines.TACTICS,Voices.Lines.GUESTS,Voices.Lines.CROSSOVER,Voices.Lines.HIGHLIGHTS]:
		for handle in entries: check(covered.has(handle),"unknown catalog handle "+handle)
	check(unique.size()==covered.size() and covered.size()>=665,"distinct repertoires across the catalog")
	print("CHAT PROGRESS: ",counts," profiles, ",covered.size()," handles, ",unique.size()," repertoires, ",lines," lines, ",available_count," without account exclusions")

func _run() -> void:
	_catalog()
	_addressed()
	_round_parity()
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	var profile:={"id":"npc_0043","public_handle":"s1mple","npc_category":"PRO"}
	var identity:={"owner_id":profile.id,"operator_id":profile.id,"account_uid":"demo","nick":"s1mple"}
	var public_voice:=Identity._chat_profile({},profile,identity)
	check(public_voice.voice.match_lines==Words.PUBLIC.s1mple,"public voice")
	profile.is_alias=true
	var anonymous:=Identity._chat_profile({},profile,identity)
	check(not anonymous.voice.has("match_lines") and not anonymous.public_pro,"hidden account")
	var recognized: Dictionary={}
	for slot in Identity.StreamerCatalog.TOTAL:
		var uid:=Identity.StreamerCatalog.seed_identity(slot)
		var handle:=Identity.ChatPersonality.original_name(uid)
		if not Words.PUBLIC.has(handle): continue
		var named:={"id":uid,"public_handle":handle}
		var account:={"owner_id":uid,"operator_id":uid,"account_uid":"demo","nick":handle}
		var stamp:=Identity._chat_profile({},named,account)
		if stamp.voice.get("match_lines")==Words.PUBLIC[handle]: recognized[handle]=true
		account.nick="Другой ник"
		check(not Identity._chat_profile({},named,account).voice.has("match_lines"),"renamed "+handle)
	for id in Words.PUBLIC:
		check(recognized.has(id),"real catalog match "+id)
		var seen: Dictionary={}
		var voice:={"style":"CALM","match_lines":Words.freeze(id)}
		for i in 10:
			for key in ["HELLO","CLUTCH","LOSS"]:
				seen[Words.moment(voice,key,"N",{},true,false,"IGL",rng).ru]=true
			seen[Words.reply(voice,"PRAISE","PLAYER","N",true,false,rng).ru]=true
		for line in Words.PUBLIC[id]:
			check(seen.has(line.replace("{n}","N")),"personal "+id)
	for topic in Words.MOMENTS:
		for same_side in [true,false]:
			for i in 8:
				var text: String=Words.moment(public_voice.voice,topic,"QA",{"score":"8:8","kills":3,"previous":"4:8"},same_side,false,"ENTRY",rng).ru
				check(not text.is_empty() and not text.contains("{") and text.length()<=120,"moment "+topic)
	for phrase in ["не хорош","спасибо, но нет","найс бот","не дай флешку","какой план идиот","что попало"]:
		check(Words.intent(phrase,"TEAM").is_empty(),"mixed or unknown text")
	check(Words.intent("Го вместе!","TEAM")=="RESET" and Words.intent("Го вместе!","ALL")=="","channel")
	for role in Words.ROLE_PLANS:
		var heard:=false
		for i in 12:
			var plan:=Words.reply({"style":"WARM"},"PLAN","PLAYER","N",true,false,rng,role,true)
			if plan.ru==Words.ROLE_PLANS[role]: heard=true
		check(heard,"role-specific plan "+role)
	for caption in UI.QUICK: check(not Words.intent(caption,"TEAM").is_empty(),"quick reply "+caption)
	print("CHAT PROGRESS: voices, topic banks and account isolation")

	var old:=setup(17)
	var fresh:=setup()
	check(old.state.revision==17 and fresh.state.revision==18,"frozen revision")
	check(Chat.begin({}, {}, 12).is_empty(),"no invented replay")
	var candidates: Array=[["PLANT",1,"TEAM",{}],["COMEBACK",1,"TEAM",{}],["CLUTCH",6,"ALL",{}]]
	Words.prioritize(candidates,fresh.state)
	check(candidates[0][0]=="CLUTCH" and candidates[1][0]=="COMEBACK","event priority")
	var second:=setup()
	for n in range(1,17):
		var entry:={"number":n,"winner":"YOU" if n%2 else "OPPONENT","our_score":ceili(n*0.5),"enemy_score":floori(n*0.5),"events":[],"player_rounds":[]}
		if n==3: entry.events.append({"type":"clutch","actor":1})
		if n==7: entry.events.append({"type":"flash","actor":2})
		if n==8: entry.events.append({"type":"grief","actor":6,"target":7})
		for game in [old,fresh,second]:
			var settled:=entry.duplicate(true)
			game.result.rounds.append(settled)
			Chat.advance(game.state,game.result,settled,false)
		check(fresh.state.rows==second.state.rows,"repeatability")
	check(fresh.result.match_chat_grief_recorded and fresh.result.match_chat.size()<=fresh.result.match_chat_limit,"incident and budget")
	check(Chat.visible(fresh.result,true).all(func(row): return row.channel=="ALL"),"spectator")
	check(Chat.visible(fresh.result).all(func(row): return row.channel=="ALL" or row.side==0),"private")
	# JSON decodes integral serial and round fields as floats.
	check(JSON.parse_string(JSON.stringify(Chat.visible(fresh.result)))==Chat.visible(JSON.parse_string(JSON.stringify(fresh.result))),"stored transcript")
	print("CHAT PROGRESS: settled rounds, replay, privacy and limits")

	var answered:=false
	for seed_value in range(1,9):
		var direct:=setup(18,seed_value)
		direct.state.rows.clear()
		Chat._append(direct.state,1,0,"TEAM","HELLO",0,{"ru":"Ку!"})
		check(Chat.player_message(direct.state,direct.result,"@Frame Tamer какой план?","TEAM",1),"quote recent greeting")
		check(not Chat._reply_v2(direct.state,2,rng),"no stale tactical replies")
		var opening:={"number":1,"winner":"YOU","our_score":1,"enemy_score":0,"events":[],"player_rounds":[]}
		direct.result.rounds.append(opening)
		Chat.advance(direct.state,direct.result,opening,false)
		if direct.state.rows.size()==3:
			var answer: Dictionary=direct.state.rows.back()
			answered=answer.speaker_id=="test_1" and answer.reply_to==2 and answer.channel=="TEAM"
			check(not Chat._available(direct.state,1,2,3),"no endless exchange")
			break
	check(answered,"recent speaker can answer a quoted question")

	var demo:=setup()
	demo.state.rows.clear()
	check(Chat.player_message(demo.state,demo.result,"@Frame Tamer дай флешку","TEAM"),"player send")
	check(not Chat.player_message(demo.state,demo.result,"ещё","ALL"),"one per round")
	check(demo.state.rows[0].target_id=="test_1","spaced mention")
	for n in 10:
		if Chat._reply_v2(demo.state,1,rng): break
	check(demo.state.rows.size()==2 and demo.state.rows.back().reply_to==1 and demo.state.rows.back().ru in Words.ANSWERS.FLASH_CALL,"contextual reply")
	check(Chat._mention_v17(demo.state,"@Frame Tamer @Player2 ку","ALL").actor==-2,"ambiguous mention")
	demo.result.rounds.append({})
	check(not Chat.player_message(demo.state,demo.result,"@Frame Tamer спасибо","ALL",2),"no cross-channel reply")
	check(not Chat.player_message(demo.state,demo.result,"@Player2 спасибо","TEAM",2),"no spoofed quote")
	var ui:=Room.new()
	root.add_child(ui)
	ui.size=Vector2(1050,760)
	ui.room_simulator=Sim.new()
	ui.room_simulator.result=demo.result
	ui.room_simulator.match_chat_state=demo.state
	ui.room_simulator.finished=false
	var column:=VBoxContainer.new()
	column.size=ui.size
	ui.add_child(column)
	var view:=UI.build(ui,column,demo.result,true)
	ui.view=view
	await process_frame
	var input:=view.find_child("ChatInput",true,false) as LineEdit
	var send:=view.find_child("ChatSend",true,false) as Button
	var channel:=view.find_child("ChatChannel",true,false) as OptionButton
	input.text="Только своим"
	channel.select(1)
	channel.item_selected.emit(1)
	check(input.text.is_empty() and not view.get_node("ChatQuick").get_child(5).visible,"no private draft or team calls in public")
	input.text="Всем"
	channel.select(0)
	channel.item_selected.emit(0)
	check(input.text=="Только своим" and view.get_node("ChatQuick").get_child(5).visible,"private draft restored")
	input.clear()
	UI._prepare_reply(view,demo.state.rows[1])
	check(input.text=="@Frame Tamer " and view.get_node("ChatReply").visible,"reply preview")
	view.get_node("ChatQuick").get_child(2).pressed.emit()
	check(input.text=="@Frame Tamer Спасибо" and demo.state.rows.size()==2,"draft only")
	send.pressed.emit()
	check(input.text.is_empty() and demo.state.rows.back().reply_to==2 and send.disabled,"send and cooldown")
	var filter:=view.find_child("ChatFilter",true,false) as OptionButton
	filter.select(1)
	filter.item_selected.emit(1)
	check(view.find_child("ChatMessages",true,false).get_child_count()==1,"empty channel")
	var spec:=UI.build(ui,column,demo.result,true,true)
	check(spec.find_child("ChatInput",true,false)==null and spec.get_node("ChatMessages").get_child_count()==1,"no private messages for viewer")
	var preview:=UI.build(ui,column,demo.result,true,false,true)
	check(preview.get_node("ChatMessages").get_child_count()==3,"compact view")
	UI.Rules.social(ui.career).muted.append("test_1")
	UI.refresh(ui,preview,demo.result,true,false,true)
	check(preview.get_node("ChatMessages").get_child_count()==2,"muted account")
	ui.queue_free()
	await process_frame
	print("MATCH CHAT: ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)
