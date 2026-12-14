extends RefCounted

## Shared read-only labels for official maps. No inferred kickoff, duration or tier.
const Order=preload("res://scripts/official_map_order.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const K=preload("res://scripts/hltv_teams/kit.gd")
const COLORS:={"T1":K.GOLD,"T2":K.SKY,"T3":Color("#e79a68")}

static func tier(data:Dictionary)->String:
	var value:=str(data.get("tier","")).to_upper()
	return value if COLORS.has(value) else "—"

static func tint(data:Dictionary)->Color:
	return COLORS.get(tier(data),K.MUTED)

static func badge(parent:Control,data:Dictionary,x:float,y:float)->void:
	var ink:=tint(data)
	var chip:=K.block(parent,x,y,63,29,Color(ink,0.11),Color(ink,0.32),6)
	K.icon(chip,"cup",6,5,18,ink)
	K.txt(chip,tier(data),25,0,33,29,15,ink,true,K.MID)

static func end_stamp(m:Dictionary)->int:
	return Order.end_stamp(m)

static func end_day(m:Dictionary)->int:
	return Order.end_day(m)

static func time_text(m:Dictionary)->String:
	var at:=end_stamp(m)
	return Calendar.clock_text(at%1440) if at>=0 else "—"

static func date_time(m:Dictionary)->String:
	return Calendar.date_text(end_day(m))+"  "+time_text(m)

static func latest_first(a:Dictionary,b:Dictionary)->bool:
	return Order.latest_first(a,b)
