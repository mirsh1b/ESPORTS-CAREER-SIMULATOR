extends RefCounted
const Staff = preload("res://scripts/club_staff.gd")
# Compact weekly reports based on observed public results, not latent talent.
# No extra fixtures, skill awards, salary grants or invented observations.
const ClubRoles=preload("res://scripts/club_role_plan.gd")
const Roles=preload("res://scripts/role_system.gd")
const MAX_PER_ROLE:=3
const Review=preload("res://scripts/club_scout_review.gd")

static func evidence(p: Dictionary,day: int) -> Dictionary:
	if Staff.is_staff(str(p.get("id",""))): return {}
	var age:=int(p.get("development",{}).get("age",0))
	if age<16 or age>23 or p.has("retired_day") or bool(p.get("retired",false)): return {}
	var history: Array=p.get("history",[]) if p.get("history") is Array else []
	var maps:=0
	var sum:=0.0
	var by_role: Dictionary={}
	for row in history:
		if not row is Dictionary or not row.has("day") or row.has("prehistory_id"): continue
		var observed_day:=int(row["day"])
		if observed_day>day or observed_day<day-56: continue
		var rating: Variant=row.get("rating")
		if not (rating is int or rating is float) or not is_finite(float(rating)) or float(rating)<0.0: continue
		maps+=1
		sum+=float(rating)
		var role:=str(row.get("role",""))
		if role in Roles.ROLES:
			var tally: Dictionary=by_role.get(role,{"maps":0,"sum":0.0})
			tally["maps"]=int(tally["maps"])+1
			tally["sum"]=float(tally["sum"])+float(rating)
			by_role[role]=tally
	var life: Dictionary=p.get("career_life",{})
	var amateur:=maxi(0,int(life.get("amateur_maps",0)))
	var amateur_sum:=float(life.get("amateur_rating_sum",0.0))
	if not is_finite(amateur_sum) or amateur_sum<0.0: amateur=0; amateur_sum=0.0
	# No extrapolation from best-of-career highlights or unplayed games.
	if maps<8: return {}
	var mean:=sum/float(maps)
	var confidence:=minf(1.0,float(maps)/20.0)
	var bonus:=clampf((mean-1.0)*8.0,-2.0,4.0)*confidence
	# Evidence affects scouting priority only, never actual combat.
	return {"id":str(p["id"]),"name":str(p.get("name",p["id"])),"age":age,"elo":int(p.get("elo",0)),"day":day,"maps":maps,"rating":snappedf(mean,0.01),"by_role":by_role,"amateur_maps":amateur,"amateur_rating":snappedf(amateur_sum/float(maxi(1,amateur)),0.01),"bonus":bonus}

static func priority(report: Dictionary,role: String) -> float:
	var tally: Dictionary=report.get("by_role",{}).get(role,{})
	var maps:=int(tally.get("maps",0))
	if maps>=4:
		var mean:=float(tally["sum"])/float(maps)
		return clampf((mean-1.0)*8.0,-2.0,4.0)*minf(1.0,float(maps)/12.0)
	return float(report.get("bonus",0.0))*0.5

# One board per tier, not 48 copies of the same reports. Fixed maximum of
# 45 entries across the scene, rebuilt only during the real market review.
static func start(day: int) -> Dictionary:
	var boards: Dictionary={}
	for tier in range(3):
		var roles: Dictionary={}
		for role in Roles.ROLES: roles[role]=[]
		boards[str(tier)]=roles
	return {"day":day,"boards":boards,"reports":{}}

# Fix the public binding at observation time. No raw account identifiers
# in the board; an absent marker is never a permission on an old save.
# This is a match key only. Ownership and consent are verified again in
# the directory before display AND before navigation.
const Access = preload("res://scripts/link_faceit_connections.gd")
static func public_mark(p: Dictionary) -> String:
	if not Access.npc_connected(p) or not Access.npc_pro_linkable(p): return ""
	return ("club-board-v1/"+str(p["id"])+"/"+Access.primary_uid(p)).sha256_text()

# Separable so the existing market job can yield between candidates.
# Visibility must not affect who the staff actually assess or select.
static func observe(board: Dictionary,p: Dictionary,w: Dictionary) -> void:
	var row:=evidence(p,int(board["day"]))
	if row.is_empty(): return
	var marker:=public_mark(p)
	if not marker.is_empty():
		row["scout_public_mark_v1"]=marker
		row["confirmed_ranked"]=int(Review.report(w,p)["ranked"])
	board["reports"][row["id"]]=row
	for role in Roles.ROLES:
		if not Review.role_seen(Review.report(w,p),role): continue
		for tier in range(3):
			var list: Array=board["boards"][str(tier)][role]
			var item:=row.duplicate()
			item["priority"]=Review.grade(w,p,role,tier)
			list.append(item)
			list.sort_custom(func(a,b):return float(a["priority"])>float(b["priority"]) if float(a["priority"])!=float(b["priority"]) else str(a["id"])<str(b["id"]))
			if list.size()>MAX_PER_ROLE: list.pop_back()

static func build(pool: Array,day: int,review: Dictionary={}) -> Dictionary:
	var w:=review if review.has("official") else Review.window({},day)
	var board:=start(day)
	for p in pool: observe(board,p,w)
	return board

# Contract expiry and age are risk indicators, not a retirement prediction.
# Return one incumbent per role, without mutating any contract.
static func succession(roster: Array,index: Dictionary,day: int) -> Array:
	var result: Array=[]
	for role in Roles.ROLES:
		var rows: Array=[]
		for d in roster:
			if str(d.get("role",""))!=role: continue
			var p: Dictionary=index.get(str(d.get("id","")),{})
			if p.is_empty(): continue
			rows.append({"id":str(p["id"]),"name":str(p.get("name",p["id"])),"age":int(p.get("development",{}).get("age",0)),"days":int(d.get("end",day))-day})
		var risk: String="COVERED"
		if rows.is_empty(): risk="VACANT"
		elif rows.size()==1:
			if int(rows[0]["days"])<=28: risk="EXPIRING"
			elif int(rows[0]["age"])>=30: risk="VETERAN"
			else: risk="NO_BACKUP"
		result.append({"role":role,"risk":risk,"members":rows})
	return result
