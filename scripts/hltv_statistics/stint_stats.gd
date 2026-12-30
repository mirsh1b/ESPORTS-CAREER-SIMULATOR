extends RefCounted

## HLTV view rows only. The period resolver knows about renewals, transfers,
## returning loanees and incomplete archives. Reuse its exact fixture index.
const Periods = preload("res://scripts/hltv_teams/roster_matches.gd")
const Stats = preload("res://scripts/pro_stats.gd")
const FIELDS := ["maps","kd","adr","avg_kills","rating"]

static func fill(periods: Periods,cache: Dictionary,tag: String,lineup: Array) -> void:
	var maps:=current_maps(periods,cache,tag,lineup)
	var members:={}
	for member in lineup: members[member.id]=member
	for total in Stats.rankings(maps):
		for key in FIELDS: members[total.id][key]=total[key]

# Shared with My squad so the form strip and the club totals cover the same stint.
static func current_maps(periods: Periods,cache: Dictionary,tag: String,lineup: Array) -> Array:
	# A club report may carry historical totals. Never display them beside
	# current-contract match counts, including for a player with no new maps.
	for member in lineup:
		for key in FIELDS: member.erase(key)
		member.erase("club_matches")
		member.erase("stint_start")
	periods.annotate(cache,tag,lineup)
	var eligible := {}
	for member in lineup:
		if member.has("club_matches") and member.has("stint_start"):
			eligible[member.id]=member
			member.maps=0
	if eligible.is_empty(): return []
	var stint_maps := []
	for m in cache.roster_fixtures.clubs.get(tag,[]):
		var side := 0 if m.a==tag else 1
		var rows := []
		for row in m.rows:
			if int(row[Stats.SIDE])!=side: continue
			var id: String=row[Stats.ID]
			if eligible.has(id) and int(m.day)>=int(eligible[id].stint_start):
				rows.append(row)
		if rows.is_empty(): continue
		# Keep the original round totals and scoring formulas; no saved map
		# is edited, nor are combat stats recomputed from rounded UI values.
		var copy: Dictionary=m.duplicate()
		copy.rows=rows
		stint_maps.append(copy)
	return stint_maps
