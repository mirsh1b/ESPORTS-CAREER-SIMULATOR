extends "res://scripts/aim_hub/common.gd"

const Motivation = preload("res://scripts/aim_hub/motivation.gd")
const Tournament = preload("res://scripts/aim_hub/tournament.gd")

# Read-only: never advance the draw or charge a fee from a UI probe.
static func booking_reason(c: Dictionary,duration: int,allow_withdraw: bool=false) -> String:
	var hub: Variant=c.get("aim_hub")
	if not hub is Dictionary: return ""
	if hub.get("cup",{}).get("status","")=="ACTIVE" and hub["cup"].get("clocked",false):
		return "Идёт твой кубок AIM. Продолжи его в AIM HUB → Кубки."
	if allow_withdraw: return ""
	for reg in hub.get("daily_cups",[]):
		if not reg is Dictionary or reg.get("status","")!="OPEN" or not "you" in reg.get("roster",[]): continue
		var draw:=int(reg.get("close",0))
		if _stamp(c)+duration>=draw:
			return "Кубок AIM в %02d:%02d. Оставь время или отмени заявку в AIM HUB → Кубки."%[posmod(draw,1440)/60,posmod(draw,60)]
	return ""

static func entry_reason(c: Dictionary, event_id: String = "") -> String:
	if Injuries.blocked(c,int(c.get("day",1))): return "INJURED"
	var reg := Tournament.sync_cups(c,event_id)
	return entry_reason_for(c,reg,state(c))

# The LIVE view consumes settled data; it must not start a match on refresh.
static func entry_reason_for(c: Dictionary,reg: Dictionary,s: Dictionary) -> String:
	if Injuries.blocked(c,int(c.get("day",1))): return "INJURED"
	if reg.is_empty():
		return "CLOSED"
	if reg["status"]=="OPEN" and reg["roster"].has("you"):
		return "REGISTERED"
	if reg["status"]=="FINISHED" and reg["roster"].has("you"):
		return "COMPLETED"
	if s["cup"].get("status","")=="ACTIVE":
		return "ACTIVE_CUP"
	for other in s["daily_cups"]:
		if other.get("id","")!=reg.get("id","") and other.get("status","")=="OPEN" and other.get("roster",[]).has("you"):
			return "ACTIVE_CUP"
	if reg["status"]=="PENDING":
		return "NOT_OPEN"
	if reg["status"]!="OPEN":
		return "CLOSED"
	if reg["roster"].size()>=int(reg.get("capacity",8)):
		return "FULL"
	if preload("res://scripts/scrim_slots.gd").blocks_aim(c,"you",int(reg.get("close",0))): return "SCRIM"
	if int(reg.get("interest_version",0))>=6 and _human_occupied(c): return "BUSY"
	if int(s["played"])<5:
		return "QUALIFICATION"
	if str(reg.get("eligibility_band",""))=="ROOKIE" and not Motivation.novice_cup_eligible(c,c):
		return "RATING_LIMIT"
	if int(reg.get("max_elo",0))>0 and Motivation._cup_rating_from_state(s,c)>int(reg["max_elo"]):
		return "RATING_LIMIT"
	if int(Pro.state(c).get("balance",0))<entry_fee(reg): return "NO_MONEY"
	return ""

static func enter_cup(c: Dictionary, mode: String, _seed_value: int, event_id: String = "") -> bool:
	var reg := Tournament.sync_cups(c,event_id)
	if reg.is_empty() or mode!=str(reg["mode"]) or not entry_reason(c,str(reg["id"])).is_empty():
		return false
	if not Tournament._charge_entry(c,reg,"you"): return false
	reg["roster"].append("you")
	if int(reg.get("format_version",0))!=EVENING_VERSION: Tournament.draw_slots(reg)
	return true

static func leave_cup(c: Dictionary, event_id: String = "") -> bool:
	var reg := Tournament.sync_cups(c,event_id)
	if reg.is_empty() or reg["status"]!="OPEN" or not reg["roster"].has("you"):
		return false
	_refund_entry(c,reg,"you")
	reg["roster"].erase("you")
	if int(reg.get("format_version",0))!=EVENING_VERSION: Tournament.draw_slots(reg)
	Tournament._update_registration(c,reg,_stamp(c))
	return true
