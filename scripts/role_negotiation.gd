extends RefCounted

const Allocation = preload("res://scripts/role_allocation.gd")
const Voice = preload("res://scripts/role_swap_voice.gd")

# A reaction is a behavioral state, not just a dialogue variant.
# Five independent 3-bit dispositions cover every team member.
const STYLES = ["BALANCED", "SHOW SKILL", "TEAM FIRST", "FIRM"]
const REACTIONS = ["LEADS", "SUPPORTS", "ACCEPTS", "NEGOTIATES", "RELUCTANT", "FRUSTRATED", "ARGUES", "WITHDRAWS"]
const STRESS = [-1.4, -0.8, 0.0, 0.5, 1.2, 2.0, 3.2, 4.0]
const COMMITMENT = [1.0, 0.8, 0.5, 0.25, -0.2, -0.5, -0.8, -1.0]
const RELATION = [2, 2, 1, 0, 0, -1, -2, -2]
const LINES = [
	["I can call the setup.", "Let's organize the opening.", "I'll coordinate rotations."],
	["Works for me. I'll help.", "Good plan. I'll cover you.", "Let's make this work."],
	["Fine by me.", "Okay, locked.", "Ready."],
	["Can we review the setup?", "Let's agree on the trade.", "Can we swap later if needed?"],
	["Not my best spot, but okay.", "I would prefer something else.", "I'll try to fill."],
	["I'm not comfortable here.", "This isn't the setup I wanted.", "We need a better plan."],
	["I disagree with that call.", "Why are we forcing this setup?", "We should rethink these roles."],
	["I'll play, but don't expect calls.", "I'm staying out of the discussion.", "Just start the match."]
]

static func disposition(seed: int, slot: int) -> int:
	return (seed >> (3 * slot)) & 7

static func preference_weight(id: String, slot: int, context: Dictionary) -> float:
	if context.is_empty():
		return 0.0
	var affinity := float(context.get("relationships", {}).get(id, 0))
	var mood := float(disposition(int(context.get("seed", 0)), slot))
	var style := str(context.get("style", "BALANCED"))
	return clampf(mood * 1.7 - affinity * 0.4 + (4.0 if style == "TEAM FIRST" else 0.0), -5.0, 18.0)

# A dispute exists only when multiple teammates want the same role.
# Derive claims from the actual request, not the career preference of the human.
static func claims(team: Array, requested: String = "") -> Dictionary:
	return Allocation.claims(Allocation.requests(team,requested))

static func evaluate(team: Array, assignments: Dictionary, positions: Dictionary, preferred_positions: Dictionary, context: Dictionary) -> Dictionary:
	var reactions := {}
	var chat: Array = []
	var exchange: Dictionary = {}
	var vector := PackedStringArray()
	var friction := 0.0
	var commitment := 0.0
	var slot := 0
	var seed := int(context.get("seed", 0))
	var style := str(context.get("style", "BALANCED"))
	var requested := str(context.get("requested_role",""))
	var actor := str(context.get("actor_id","you"))
	var wanted_roles: Dictionary = context["role_requests"] if context.has("role_requests") else Allocation.requests(team,requested,actor)
	var role_claims := Allocation.claims(wanted_roles)
	var disputes: Array = []
	for role in role_claims:
		if role_claims[role].size()<2: continue
		var winner := ""
		for id in assignments:
			if assignments[id]==role:
				winner = str(id)
				break
		disputes.append({"role":role,"claimants":role_claims[role].duplicate(),"winner":winner})
	var authority := team_authority(team)
	for p in team:
		var id := str(p["id"])
		var raw_state := disposition(seed, slot)
		var state := raw_state
		slot += 1
		var role := str(assignments[id])
		var wanted := str(wanted_roles[id])
		var role_conflict := role != wanted
		var ct_conflict := str(positions[id]) != str(preferred_positions[id])
		var affinity := float(context.get("relationships", {}).get(id, 0))
		var personality := absi(id.hash()) % 100
		var temper := 1.3 if personality < 14 else (0.65 if personality < 48 else 0.9)
		var stress := float(STRESS[state]) + (2.5 * temper if role_conflict else -0.5) + (0.8 * temper if ct_conflict else 0.0) - affinity * 0.12
		var mastery: Dictionary = p.get("role_skills", {})
		var base_skill := float(p.get("skill",34.0))
		var gap := float(mastery.get(wanted,base_skill)) - float(mastery.get(role,base_skill))
		var contenders: Array = role_claims.get(wanted,[])
		var contested := role_conflict and contenders.size()>1
		var actor_took_role := contested and id!=actor and str(assignments.get(actor,""))==wanted
		var escalation := 0.0
		if contested:
			# Stronger role attachment for snipers/entry players and experienced
			# specialists; calm personalities and friendships moderate the fight.
			var role_heat := 1.65 if wanted in ["AWP","ENTRY"] else 1.10
			var experience: Dictionary = p.get("role_matches",{})
			var attachment := clampf(maxf(0.0,gap)*0.065+log(1.0+maxf(0.0,float(experience.get(wanted,0))))*0.12,0.0,2.1)
			escalation = role_heat*temper+attachment+float(contenders.size()-2)*0.35
			if actor_took_role and bool(context.get("insist",false)): escalation += 1.1
			escalation -= clampf(affinity*0.11,-0.65,0.9)
			if style=="TEAM FIRST": escalation -= 1.1
			if style=="SHOW SKILL" and actor_took_role and gap<=3.0: escalation -= 0.6
			if style=="FIRM": escalation += 0.8
			if str(context.get("backed_id",""))==id: escalation -= 1.0
			escalation = clampf(escalation,0.0,4.0)
			# Do not convert every disagreement into toxicity: each NPC keeps
			# their original disposition, with a bounded upward shift.
			state = mini(7,raw_state+int(escalation>=1.0)+int(escalation>=2.6))
			stress += escalation
		if style == "SHOW SKILL":
			stress -= 0.9 if gap <= 3.0 else -0.5
		elif style == "TEAM FIRST":
			stress -= 1.3
		elif style == "FIRM":
			stress += 1.2 if role_conflict or ct_conflict else 0.15
		if str(context.get("backed_id", "")) == id:
			stress -= 1.6
		if p.has("respect") and (role_conflict or ct_conflict):
			stress -= clampf((authority-float(p["respect"]))*0.045,-2.5,3.5)
		stress = clampf(stress, -2.5, 8.0)
		var effort := clampf(float(COMMITMENT[raw_state])*0.35+float(COMMITMENT[state])*0.65 - stress * 0.08, -1.5, 1.5)
		var relation := clampi(int(RELATION[state]) + (1 if style == "TEAM FIRST" else 0) - int(role_conflict and stress > 3.0) - int(actor_took_role and state>=6), -3, 3)
		reactions[id] = {"state": REACTIONS[state], "stress": stress, "commitment": effort, "relationship_delta": relation, "role_conflict": role_conflict, "ct_conflict": ct_conflict,"contested":contested,"wanted":wanted,"escalation":escalation}
		# Signature records the underlying independent dispositions, even when
		# multiple dispositions escalate to the same visible reaction.
		vector.append(str(raw_state))
		friction += stress
		commitment += effort
		# The controller supplies their own chat; their mechanical reaction is
		# nevertheless evaluated by the same five-member rules.
		if id=="you": continue
		var reply: Dictionary = context.get("swap_answer",{})
		if reply.get("id","")==id and reply.roles==assignments:
			exchange={"id":id,"index":chat.size()}
			chat.append("%s: %s" % [p.name,Voice.reply(p,wanted,reply.accepted,seed,affinity)])
			continue
		# With two claimants the actor can give up the role by selecting
		# the vacant alternative. Never promise a swap in a three-way dispute.
		if actor=="you" and actor_took_role and contenders.size()==2 and state in [3,4] and gap>=Allocation.MASTERY_GAP and not context.has("swap_answer"):
			reactions[id]["asks_swap"]=true
			var human: Dictionary={}
			for member in team:
				if member.id==actor:
					human=member
					break
			exchange=Voice.request(p,wanted,role,human,seed,affinity,state)
			exchange.id=id
			exchange.index=chat.size()
			chat.append("%s: %s %s" % [p.name,exchange.title,exchange.reason])
			continue
		var line: String = LINES[state][absi(("%s:%d:%s:%s" % [id, seed, role, positions[id]]).hash()) % 3]
		if contested and state>=3:
			var dispute_lines := ["Can I have my main role?","I practice this role every day.","Why do I always have to fill?","I am better on my main role.","I queued to play my main role.","Fine. But I wanted my main role."]
			line = dispute_lines[posmod(("%s/%d/role-dispute" % [id,seed]).hash(),2)+2*int(state>=5)]
			if state==7: line = "Fine. But I wanted my main role."
			chat.append("%s: %s %s." % [p["name"],"I wanted",wanted])
		chat.append("%s: %s %s / CT %s." % [p["name"], line, role, positions[id]])
	var result := {"reactions": reactions, "signature": "-".join(vector), "friction": clampf(friction, -5.0, 24.0), "commitment": commitment / maxf(1.0, slot), "chat": chat,"disputes":disputes}
	if not exchange.is_empty(): result.swap_dialogue=exchange
	return result


# Each response remains possible, but stable personalities and past relationships
# bias how frequently the NPC starts a match in each state.
static func roll_seed(team: Array, relationships: Dictionary, rng: RandomNumberGenerator) -> int:
	var seed := 0
	var slot := 0
	var authority := team_authority(team)
	for p in team:
		var id := str(p["id"])
		var bucket := absi(id.hash()) % 100
		var weights: Array = [1, 2, 3, 3, 4, 5, 6, 3] if bucket < 14 else ([5, 6, 5, 3, 2, 1, 1, 1] if bucket < 48 else [1, 2, 5, 3, 4, 2, 1, 5])
		var affinity := float(relationships.get(id, 0))
		if p.has("respect"):
			affinity += clampf((authority-float(p["respect"]))*0.16,-12.0,12.0)
		var total := 0.0
		for i in range(8):
			weights[i] = maxf(0.25, float(weights[i]) + affinity * (3.5 - i) * 0.09)
			total += float(weights[i])
		var point := rng.randf() * total
		var selected := 7
		for i in range(8):
			point -= float(weights[i])
			if point <= 0.0:
				selected = i
				break
		seed |= selected << (slot * 3)
		slot += 1
	return seed


static func team_authority(team: Array) -> float:
	var total := 0.0
	for member in team:
		total += float(member.get("respect",0.0))
	return total/maxf(1.0,float(team.size()))
