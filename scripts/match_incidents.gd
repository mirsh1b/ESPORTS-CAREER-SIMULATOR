extends RefCounted

# Dialogue library and deterministic incident rules. UI can render the same
# event that autonomous NPCs resolve. No dialogue RNG consumes combat RNG.
const Personality = preload("res://scripts/npc_chat_personality.gd")
const VERSION := 1
const MAX_EVENTS := 2
const MIN_ROUNDS := 9
const COOLDOWN_ROUNDS := 6
const ACTIONS := ["FOCUS","RUDE","DUEL","GRIEF","CALM"]
const ACCUSATION_COUNT := 4*16*16*16
const ANSWER_COUNT := 5*16*16*16
const TEXT := {"ru":{"open":["Слушай","Серьёзно","Алло","Брат","Так","Ну ё-моё","Блин","Чувак","Дружище","Смотри","Погоди","Ну камон","Да ладно","Скажи честно","Ну и ну","Послушай"],"body":["что у тебя с игрой?","ты вообще в этой катке?","как мы с этим должны тащить?","ты сегодня не в форме?","можно хоть немного включиться?","что происходит с твоими перестрелками?","ты собираешься проснуться?","я уже устал смотреть на этот счёт.","мы что, вчетвером играем?","у тебя каждый раунд как испытание.","хватит выключаться из игры.","нам нужны твои фраги.","я не понимаю, что с тобой сегодня.","давай уже соберись.","ты же можешь лучше, нет?","ну сколько можно так играть?"],"end":["Давай уже играть.","Соберись наконец.","Нам ещё раунды брать.","Не бросай катку.","Хватит тянуть время.","Мы ещё можем выиграть.","Дальше так нельзя.","Дай хоть какой-то импакт.","Попробуй сосредоточиться.","Нам нужен пятый игрок.","Пора что-то менять.","Не сиди в тильте.","Делай что-нибудь.","Сыграй хотя бы на команду.","У нас ещё есть шанс.","Включайся в следующий раунд."],"reason":["У тебя %s, у меня %s.","Счёт %s против моих %s — ты сам видишь.","Разница в наших фрагах огромная: %s и %s.","Посмотри на табло: %s у тебя, %s у меня."],"aopen":["Ладно","Хорошо","Окей","Слушай","Понял","Да","Ну","Смотри","Так","Ясно","Чувак","Брат","Ну ладно","Серьёзно","Скажу прямо","Короче"],"aend":["Вот и всё.","Дальше увидишь.","Я сказал как есть.","Больше нечего добавить.","Не будем это обсуждать вечно.","Ответ ты получил.","Таково моё решение.","На этом всё.","Я всё сказал.","Повторять не буду.","Надеюсь, понятно.","Понял меня?","Вот мой ответ.","Решай сам.","Без лишних слов.","Точка."],"actions":{"FOCUS":["соберусь и буду играть на максимум","попробую вернуть концентрацию","ещё не всё потеряно, сейчас включусь","следующий раунд сыграю внимательнее","постараюсь исправиться","забуду про счёт и буду играть","буду делать всё, что могу","сейчас главное не сдаться","перестану смотреть на табло","попробую сыграть спокойнее","буду помогать разменами","отдам все силы оставшимся раундам","не собираюсь опускать руки","пора перестать ошибаться","сейчас постараюсь быть полезным","доиграю с полной отдачей"],"RUDE":["сам-то идеальный, что ли?","закрой рот и играй","не тебе меня учить","не выноси мне мозг","следи за своей игрой","хватит ныть в микрофон","меньше слов, больше дела","ты уже достал своим базаром","не строй из себя тренера","себе советы раздавай","я не просил твоих комментариев","попробуй помолчать","твой гонор нам не помогает","не надо мне читать лекции","ты думаешь, табло делает тебя главным?","с таким общением далеко не уедешь"],"DUEL":["после катки сыграем 1 на 1","давай решим это на дуэльном сервере","проверим твой аим после матча","предлагаю дуэль после игры","выйдем на аим после карты","пойдём на 1v1, раз такой уверенный","после матча покажешь уровень в дуэли","давай сравним механику без команды","встретимся в дуэли после катки","не на словах, а в 1 на 1","после матча вызываю тебя на дуэль","проверим, кто сильнее на аиме","сыграем дуэль, если согласен","давай в честный 1v1 после матча","на сервере 1 на 1 продолжим спор","если хочешь доказать — сыграем дуэль"],"GRIEF":["с таким общением я больше не стараюсь","всё, больше не буду выкладываться","играйте без моей помощи","мне уже всё равно на эту карту","я перестану выполнять ваш план","раз так, не ждите от меня разменов","не буду больше подстраиваться под вас","от меня теперь никакой поддержки","хватит, я отказываюсь играть на команду","теперь играйте сами","я больше не собираюсь помогать","не ждите, что я буду тащить эту катку","мне надоело, буду играть только за себя","я забиваю на ваш командный план","сейчас просто доиграю без усилий","больше не хочу выполнять ваши коллы"],"CALM":["давай без криков, сыграем вместе","обсудим ошибки после карты","скажи лучше, какой план на раунд","понимаю, что играю плохо, но не мешай","давай спокойно разберёмся","сейчас важнее командная игра","не будем спорить до конца матча","могу поменяться позицией, если нужно","давай помогать друг другу","нам нужно общение, а не ссора","попробуем вместе взять следующий раунд","давай короткие коллы и без наездов","после игры поговорим","я слышу тебя, но давай без оскорблений","давай не портить игру всей команде","сосредоточимся на победе"]}},"en":{"open":["Listen","Seriously","Hey","Mate","Right","Come on","Damn","Dude","Man","Look","Wait","Honestly","No way","Tell me","Well","Hear me out"],"body":["what is going on with your game?","are you even in this match?","how are we meant to carry this?","are you having an off day?","can you switch on a little?","what is happening in your fights?","are you going to wake up?","I am tired of looking at that score.","are we playing four versus five?","every round looks rough for you.","stop switching off.","we need your frags.","I cannot understand your game today.","get it together.","you can do better, right?","how long is this going to go on?"],"end":["Start playing.","Get it together now.","We still need rounds.","Do not give up.","Stop wasting time.","We can still win.","This cannot continue.","Give us some impact.","Try to focus.","We need our fifth player.","Something has to change.","Do not tilt.","Do something.","At least play for the team.","We still have a chance.","Wake up next round."],"reason":["You are %s, I am %s.","Your %s against my %s says it all.","Our frag lines are miles apart: %s and %s.","Look at the board: %s for you, %s for me."],"aopen":["Fine","Okay","Alright","Listen","Got it","Yeah","Well","Look","Right","Understood","Dude","Mate","All right then","Seriously","Here is the deal","Anyway"],"aend":["That is it.","You will see.","I said what I meant.","Nothing else to add.","No need to debate forever.","You have my answer.","That is my decision.","End of discussion.","I have said enough.","I will not repeat it.","Hope that is clear.","Got it?","That is my answer.","Your call.","No more words.","Period."],"actions":{"FOCUS":["I will focus and give it everything","I will try to regain concentration","I am not done yet","I will be more careful next round","I will try to fix my mistakes","I will stop staring at the scoreboard","I will do what I can","I am not giving up","I will ignore the numbers","I will play more calmly","I will help with trades","I will give everything in the remaining rounds","I am not quitting on this","I will stop making careless mistakes","I will try to be useful","I will finish with full effort"],"RUDE":["you think you are perfect?","shut up and play","you are not my coach","stop getting on my nerves","watch your own game","stop whining on comms","less talk, more play","I am tired of your chatter","stop acting like a coach","take your own advice","I did not ask for your commentary","try being quiet","your ego is not helping","spare me the lecture","you think the scoreboard makes you boss?","that attitude gets us nowhere"],"DUEL":["let us play one versus one after this","settle this on a duel server","show me your aim after the match","I challenge you to a duel after this","let us go to an aim server after the map","one versus one if you are so confident","show your level in a duel after the match","let us compare mechanics without a team","meet me in a duel after this","prove it in a one versus one","I challenge you after this game","let us see who has better aim","we can duel if you agree","a fair one versus one after this","we can continue this on a duel server","prove it in a duel"],"GRIEF":["I am not trying with comms like that","I am done giving full effort","play without my help","I no longer care about this map","I will stop following your plan","do not expect trades from me","I will stop adapting to you","do not expect support from me","I refuse to play for the team now","play on your own","I am done helping","do not expect me to carry this match","I will only play for myself","I am giving up on your team plan","I will finish without trying","I am done following your calls"],"CALM":["let us play together without shouting","review the mistakes after the map","tell me the plan for the round instead","I know I am struggling but do not distract me","let us talk calmly","teamplay matters more right now","let us stop arguing until the end","I can switch positions if needed","let us help each other","we need comms rather than a fight","let us try to win the next round together","short calls, no insults","we can talk after the game","I hear you but stop insulting me","do not ruin it for the whole team","let us focus on winning"]}}}

static func _roll(seed: int,round_no: int,tag: String) -> int:
	return posmod(("%d/%d/%s" % [seed,round_no,tag]).hash(),2147483647)

static func _line(row: Dictionary) -> String:
	return "%d/%d" % [int(row.get("kills",0)),int(row.get("deaths",0))]

static func accusation(variant: int,target: Dictionary,speaker: Dictionary,language: String = "ru") -> String:
	var bank: Dictionary = TEXT.get(language,TEXT["en"])
	var n := posmod(variant,ACCUSATION_COUNT)
	var first := n%16
	var middle := (n>>4)%16
	var last := (n>>8)%16
	var fact := (n>>12)%4
	return "%s, %s %s %s" % [bank["open"][first],bank["body"][middle],bank["reason"][fact]%[_line(target),_line(speaker)],bank["end"][last]]

static func answer(action: String,variant: int,language: String = "ru") -> String:
	var bank: Dictionary = TEXT.get(language,TEXT["en"])
	var n := posmod(variant,4096)
	var replies: Array = bank["actions"].get(action,bank["actions"]["CALM"])
	var reply := str(replies[(n>>4)%16])
	if not reply.ends_with("?") and not reply.ends_with("!"): reply += "."
	return "%s, %s %s" % [bank["aopen"][n%16],reply,bank["aend"][(n>>8)%16]]

static func toxicity(id: String) -> float:
	var t := Personality.traits(id)
	var style := str(t["style"])
	var bias := 0.22 if style=="IMPULSIVE" else (0.10 if style=="COMPETITIVE" else (-0.25 if style in ["CALM","WARM","LOYAL"] else 0.0))
	return clampf((100.0-float(t["patience"]))/100.0*0.65+float(t["ambition"])/100.0*0.18+bias,0.0,1.0)

static func _rank(board: Array,side: int) -> Array:
	var indices := []
	for i in range(board.size()):
		if int(board[i].get("team",-1))==side: indices.append(i)
	indices.sort_custom(func(a: int,b: int) -> bool:
		var x: Dictionary = board[a]
		var y: Dictionary = board[b]
		if int(x["kills"])!=int(y["kills"]): return int(x["kills"])>int(y["kills"])
		if int(x.get("damage",0))!=int(y.get("damage",0)): return int(x.get("damage",0))>int(y.get("damage",0))
		return a<b)
	return indices

# LIVE needs only the speaker and target, not a fully sorted team. Read the
# same kills/damage order, retaining the lowest index for a best tie and
# greatest index for a worst tie, exactly as _rank would.
static func _rank_extremes(board: Array,side: int) -> Vector2i:
	var first := -1
	var last := -1
	var first_kills := 0
	var last_kills := 0
	var first_damage := 0
	var last_damage := 0
	var count := 0
	for i in range(board.size()):
		var row: Dictionary=board[i]
		if int(row.get("team",-1))!=side: continue
		var kills:=int(row["kills"])
		var damage:=int(row.get("damage",0))
		if first<0 or kills>first_kills or (kills==first_kills and damage>first_damage):
			first=i
			first_kills=kills
			first_damage=damage
		if last<0 or kills<last_kills or (kills==last_kills and damage<=last_damage):
			last=i
			last_kills=kills
			last_damage=damage
		count+=1
	return Vector2i(first,last) if count==5 else Vector2i(-1,-1)

# Only compare same-team players and actual recorded performance.
# "human" is excluded until the approved manual dialog is integrated.
static func candidate(board: Array,score: Array,round_no: int,seed: int,history: Array,allow_human: bool = false,muted: Array = [],extremes_only: bool=false) -> Dictionary:
	if board.size()!=10 or round_no<MIN_ROUNDS or history.size()>=MAX_EVENTS: return {}
	if not history.is_empty() and round_no-int(history.back().get("round",0))<COOLDOWN_ROUNDS: return {}
	for offset in range(2):
		var side := (_roll(seed,round_no,"side")+offset)%2
		var speaker_index: int
		var target_index: int
		if extremes_only:
			var pair:=_rank_extremes(board,side)
			if pair.x<0: continue
			speaker_index=pair.x
			target_index=pair.y
		else:
			var ranked := _rank(board,side)
			if ranked.size()!=5: continue
			speaker_index=int(ranked[0])
			target_index=int(ranked[-1])
		var speaker: Dictionary = board[speaker_index]
		var target: Dictionary = board[target_index]
		var sid := str(speaker["id"])
		var tid := str(target["id"])
		if not allow_human and ("you" in [sid,tid]): continue
		if "you" in [sid,tid] and (sid in muted or tid in muted): continue
		var kills := int(target["kills"])
		var deaths := int(target["deaths"])
		var gap := int(speaker["kills"])-kills
		if deaths<7 or gap<7 or float(kills)/maxf(1.0,float(deaths))>0.45: continue
		var heat := toxicity(sid) if sid!="you" else 0.48
		if heat<0.44: continue
		if history.any(func(e): return e.get("speaker")==sid and e.get("target")==tid): continue
		var severity := clampf(float(gap)/20.0+float(deaths-kills)/25.0,0.0,1.0)
		var behind := int(score[1-side])>int(score[side])
		var chance := 0.025+heat*0.065+severity*0.05+(0.025 if behind else 0.0)
		chance *= 1.5 if float(speaker.get("tilt_strength",0.0))>0.0 else 1.0
		if _roll(seed,round_no,sid+tid)%10000>=int(chance*10000): continue
		var variant := _roll(seed,round_no,"accusation/"+sid+tid)%ACCUSATION_COUNT
		return {"round":round_no,"side":side,"speaker":sid,"target":tid,"speaker_index":speaker_index,"target_index":target_index,"speaker_kd":_line(speaker),"target_kd":_line(target),"variant":variant,"heat":heat,"severity":severity}
	return {}

static func choices(event: Dictionary,seed: int) -> Array:
	var actions := ["FOCUS","RUDE","DUEL","GRIEF","CALM"]
	if bool(event.get("grief_forbidden",false)): actions.erase("GRIEF")
	var first := "FOCUS" if str(event.get("speaker",""))!="you" else "CALM"
	actions.erase(first)
	var second := str(actions.pop_at(_roll(seed,int(event["round"]),"choice/2")%actions.size()))
	var third := str(actions[_roll(seed,int(event["round"]),"choice/3")%actions.size()])
	return [first,second,third]

static func automatic(event: Dictionary,seed: int) -> String:
	var id := str(event.get("target",""))
	if id=="you": return "FOCUS"
	var heat := toxicity(id)
	var roll := float(_roll(seed,int(event["round"]),id+"/reply")%10000)/10000.0
	if roll<maxf(0.0,heat-0.6)*0.20 and not bool(event.get("grief_forbidden",false)): return "GRIEF"
	if roll<heat*0.35: return "RUDE"
	if roll<heat*0.50: return "DUEL"
	if roll<0.78: return "FOCUS"
	return "CALM"

# Effects are input modifiers for subsequent real rounds, not score edits.
# NPC and human choices share precisely the same rule table.
static func effect(action: String) -> Dictionary:
	match action:
		"FOCUS": return {"form":2.5,"cohesion":0.015,"trust":1,"tension":-2}
		"RUDE": return {"form":-1.0,"cohesion":-0.055,"trust":-3,"tension":6}
		"DUEL": return {"form":0.5,"cohesion":-0.025,"trust":-1,"tension":3}
		"GRIEF": return {"form":-7.0,"cohesion":-0.13,"trust":-6,"tension":12}
		_: return {"form":0.5,"cohesion":0.035,"trust":2,"tension":-4}
