extends RefCounted

# Shared combat inputs. No controller identity, display name or fame bonus.
const VERSION := 5

static func motivation(p: Dictionary) -> float:
	var raw: Variant = p.get("dynamic_career",{})
	var value: Variant = raw.get("motivation",70.0) if raw is Dictionary else 70.0
	return clampf(float(value),0.0,100.0) if (value is int or value is float) and is_finite(float(value)) else 70.0

const TEMPERAMENTS := ["Амбициозный","Стабильный","Эмоциональный","Трудоголик","Командный","Одиночка"]
const MOODS := ["Выгорание","Кризис","Спад","Норма","Подъём","Вдохновение","Пик мотивации"]
const LEVELS := [0.0,20.0,40.0,60.0,70.0,75.0,85.0,95.0,100.0]
const LEARNING := [0.70,0.80,0.90,1.0,1.0,1.04,1.08,1.12,1.12]
const COMBAT := [-5.0,-3.0,-1.5,0.0,0.0,0.5,1.5,2.5,2.5]
const EVENTS := {"PEAK":3.0,"AMATEUR":6.0,"CHAMPION":10.0,"INVITE":3.0,"FAIL":-4.0,
	"CONTRACT":12.0,"BENCHED":-8.0,"RELEASED":-12.0,"GOAL":5.0}

static func temperament(p: Dictionary) -> String:
	var id:=str(p.get("id","you"))
	if not id.begins_with("npc_"): return ""
	return TEMPERAMENTS[posmod((id+"/motivation/v1").hash(),TEMPERAMENTS.size())]

static func mood(p: Dictionary) -> String:
	var m:=motivation(p)
	return MOODS[int(m>=20)+int(m>=40)+int(m>=60)+int(m>=75)+int(m>=85)+int(m>=95)]

static func _curve(value: float, points: Array) -> float:
	for i in range(1,LEVELS.size()):
		if value<=LEVELS[i]:
			return lerpf(points[i-1],points[i],smoothstep(LEVELS[i-1],LEVELS[i],value))
	return points.back()

static func training_factor(p: Dictionary) -> float:
	return _curve(motivation(p),LEARNING)

static func motivation_modifier(p: Dictionary) -> float:
	return _curve(motivation(p),COMBAT)

static func _state(p: Dictionary) -> Dictionary:
	if not p.get("dynamic_career") is Dictionary: p["dynamic_career"]={}
	return p["dynamic_career"]

static func _add(p: Dictionary, amount: float) -> void:
	var s:=_state(p)
	s["motivation"]=snappedf(clampf(motivation(p)+amount,0.0,100.0),0.01)

# Personal long-run level belongs to the physical player, independent of
# roster, active account, match results and the global random stream.
static func baseline(p: Dictionary) -> float:
	var id:=str(p.get("id","you"))
	if not id.begins_with("npc_"): return 70.0
	if id.begins_with("npc_alt_"): id=load("res://scripts/faceit_accounts.gd").owner_id(id)
	return 63.0+posmod((id+"/motivation/base/v1").hash(),22)

const DAILY_RETENTION:=0.92
const WIN_RETENTION:=0.93
const RUN_RETENTION:=0.95

static func _retention(s: Dictionary,last: int,day: int) -> float:
	# Count only dates in (last, day]. A streak or trophy replaces the
	# single-win benefit on overlapping dates. Skipped days still expire.
	var inspired:=maxi(0,mini(day,int(s.get("inspired_until",last)))-last)
	var win:=int(s.get("last_win_day",last-2))+1
	var single:=int(win>last+inspired and win<=day)
	return pow(RUN_RETENTION,inspired)*pow(WIN_RETENTION,single)*pow(DAILY_RETENTION,day-last-inspired-single)

static func _inspire(s: Dictionary,day: int,duration: int) -> void:
	s["inspired_until"]=maxi(int(s.get("inspired_until",day)),day+duration)

static func daily(p: Dictionary,day: int) -> void:
	var s:=_state(p)
	var last:=int(s.get("motivation_day",s.get("last_day",day-1)))
	if day<=last: return
	s["motivation_day"]=day
	var target:=baseline(p)
	if not s.has("motivation"): s["motivation"]=target
	var gap:=target-motivation(p)
	# A good result must never slow recovery from a slump.
	var retention:=_retention(s,last,day) if gap<0.0 else pow(DAILY_RETENTION,day-last)
	_add(p,gap*(1.0-retention))
	var tired:=float(p.get("condition",{}).get("fatigue",0.0))>=60.0
	s["overload_days"]=(int(s.get("overload_days",0))+1 if last==day-1 else 1) if tired else 0
	if int(s["overload_days"])>=2: _add(p,-2.0)

static func milestone(p: Dictionary,kind: String,day: int) -> void:
	if not EVENTS.has(kind): return
	var s:=_state(p)
	# A scouting batch and a streak of Elo records are one achievement each day.
	if kind in ["INVITE","PEAK"]:
		var key:="motivation_"+kind
		if int(s.get(key,-1))==day: return
		s[key]=day
	if kind in ["AMATEUR","CHAMPION"]:
		_inspire(s,day,5 if kind=="AMATEUR" else 7)
	var scale:=1.0
	match temperament(p):
		"Амбициозный": scale=1.35
		"Командный": scale=1.4 if kind in ["CHAMPION","AMATEUR","BENCHED","RELEASED"] else 0.9
		"Одиночка": scale=1.4 if kind=="PEAK" else 0.8
	_add(p,float(EVENTS[kind])*scale)

static func record_training(p: Dictionary,day: int,fatigue: float,units: float = 1.0) -> void:
	var s:=_state(p)
	s["last_action"]=day
	if temperament(p)=="Трудоголик" and fatigue<65.0 and int(s.get("enjoyed_training",-1))!=day and units>0.0:
		_add(p,0.5)
		s["enjoyed_training"]=day

static func match_delta(rating: float, won: bool) -> float:
	return (clampf((rating-1.0)*5.0,-2.0,2.0)+(1.0 if won else -1.0)) if is_finite(rating) else 0.0

static func record_match(p: Dictionary, day: int, rating: float, won: bool) -> void:
	if not is_finite(rating): return
	var s:=_state(p)
	if won:
		var elapsed:=day-int(s.get("last_win_day",day-3))
		var consecutive:=int(s.get("win_streak",0)) if elapsed>=0 and elapsed<=2 else 0
		s["last_win_day"]=day
		s["win_streak"]=mini(3,consecutive+1)
		if s.win_streak==3: _inspire(s,day,3)
	else:
		s["win_streak"]=0
	var diff:=match_delta(rating,won)
	var result:=1.0 if won else -1.0
	match temperament(p):
		"Стабильный": diff*=0.6
		"Эмоциональный": diff*=1.4
		"Командный": diff=1.4*result+0.7*(diff-result)
		"Одиночка": diff=0.6*result+1.2*(diff-result)
	var prior:=float(s.get("match_change",0.0)) if int(s.get("match_day",-1))==day else 0.0
	var next:=clampf(prior+diff,-6.0,6.0)
	var before:=motivation(p)
	_add(p,next-prior)
	s["match_change"]=prior+(motivation(p)-before)
	s["match_day"]=day
	s["last_action"]=day

static func record_recovery(p: Dictionary, day: int, kind: String) -> void:
	var s:=_state(p)
	s["last_action"]=day
	if kind!="REST" or int(s.get("last_recovery",-1))==day: return
	var gap:=baseline(p)-motivation(p)
	if gap<=0.0: return
	_add(p,minf(2.0,gap))
	s["last_recovery"]=day
	s["recovery_count"]=1

# Every premade teammate contributes the existing 0.10 per additional member.
# Merge overlapping/duplicate group records without paying for the same link twice.
static func party_bonus(lobby: Dictionary, roster: Array, side: int) -> float:
	if roster.size()!=10 or side not in [0,1]: return 0.0
	var by_id := {}
	for i in range(5): by_id[str(roster[side*5+i]["id"])]=i
	var groups: Array=lobby.get("party_groups",[]).duplicate() if lobby.get("party_groups",[]) is Array else []
	if lobby.get("party_ids",[]) is Array and not lobby.get("party_ids",[]).is_empty():
		groups.append(["you"]+lobby["party_ids"])
	var labels := [0,1,2,3,4]
	var links := 0
	for group in groups:
		if not group is Array: continue
		var members: Array=[]
		for id in group:
			if by_id.has(str(id)): members.append(int(by_id[str(id)]))
		if members.size()<2: continue
		var first: int=labels[members[0]]
		for i in range(1,members.size()):
			var other: int=labels[members[i]]
			if first==other: continue
			for j in range(5):
				if labels[j]==other: labels[j]=first
			links+=1
	return float(links)*0.10

# Ranked loss state is shared by all controllers. A reaction is a preference,
# not immunity from tilt when the person keeps playing.
static func record_ranked(p: Dictionary, delta: int, day: int) -> void:
	var state: Dictionary = p.get("ranked_psychology",{})
	var elapsed := day-int(state.get("last_day",day))
	var streak := int(state.get("losses",0)) if elapsed>=0 and elapsed<=3 else 0
	streak = mini(8,streak+1) if delta<0 else (0 if delta>0 else streak)
	if delta>0 and day<=int(state.get("until",0)) and str(state.get("reaction","")) in ["CHASE","REST","TRAIN"]:
		state["recovery_wins"]=int(state.get("recovery_wins",0))+1
		if int(state["recovery_wins"])>=2:
			state["reaction"]=""
			state["until"]=0
	elif delta<0:
		state["recovery_wins"]=0
	state["losses"]=streak
	state["last_day"]=day
	if delta<0 and streak>=3 and day>int(state.get("until",0)):
		var style := posmod((str(p.get("id","you"))+"/ranked-personality").hash(),100)
		state["reaction"]="TRAIN" if style<40 else ("REST" if style<75 else "CHASE")
		state["until"]=day+1
	p["ranked_psychology"]=state
