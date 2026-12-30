extends "res://scripts/link_sections/kit.gd"

const AccountsModule = preload("res://scripts/link_sections/accounts.gd")

# A calendar cell summarizes retained public evidence, never offline status.
# Different units stay separate; the combined view counts active platforms.
static func _calendar_credit(days: Dictionary,day: Variant,key: String,amount: int,first: int,today: int) -> void:
	if not (day is int or day is float) or not is_finite(float(day)) or float(day)!=floorf(float(day)) or int(day)<first or int(day)>today or amount<=0: return
	var d := int(day)
	var entry: Dictionary=days.get(d,{})
	entry[key]=int(entry.get(key,0))+amount
	days[d]=entry

static func _calendar_day_valid(value: Variant,first: int,today: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floorf(float(value)) and int(value)>=first and int(value)<=today

static func _calendar_match_fingerprint(row: Dictionary) -> String:
	return JSON.stringify([
		int(row.get("day",0)),str(row.get("map","")).to_upper(),str(row.get("score","")),
		int(row.get("kills",-1)),int(row.get("deaths",-1)),int(row.get("assists",-1)),
		str(row.get("rating","")),int(row.get("elo_before",-1)),int(row.get("elo_after",-1)),
		int(row.get("finished_at",-1)),int(row.get("number",-1))
	])

# Histories from old saves can overlap after account migration. Deduplicate by
# the real match id first, then by the complete recorded scoreboard fingerprint.
static func _calendar_add_match(out: Array,indexes: Dictionary,raw: Variant,first: int,today: int) -> void:
	if not raw is Dictionary: return
	var row: Dictionary=raw
	if not _calendar_day_valid(row.get("day",0),first,today): return
	if bool(row.get("generated_history",false)) or row.has("prehistory_id"): return
	var match_id:=str(row.get("profile_match_id",row.get("match_id","")))
	var map_name:=str(row.get("map","")).strip_edges()
	var score:=str(row.get("score","")).strip_edges()
	if match_id.is_empty() and map_name.is_empty() and score.is_empty(): return
	var fingerprint:="row:"+_calendar_match_fingerprint(row)
	var identity:="match:"+match_id if not match_id.is_empty() else fingerprint
	var existing_index:=int(indexes.get(identity,indexes.get(fingerprint,-1)))
	if existing_index>=0 and existing_index<out.size():
		var existing: Dictionary=out[existing_index]
		for field in row:
			if not existing.has(field) or existing[field]==null or (existing[field] is String and str(existing[field]).is_empty()):
				existing[field]=row[field]
		out[existing_index]=existing
		indexes[identity]=existing_index
		indexes[fingerprint]=existing_index
		return
	var copy: Dictionary=row.duplicate(true)
	var new_index:=out.size()
	out.append(copy)
	indexes[identity]=new_index
	indexes[fingerprint]=new_index

static func _calendar_faceit_matches(c: Dictionary,id: String,p: Dictionary,first: int,today: int) -> Array:
	var histories: Array=[]
	if id=="you":
		# The self profile is private to the player. Its active FACEIT history is
		# stored in faceit_history, not in the public-account history field.
		var profile_history: Variant=p.get("history",[])
		if profile_history is Array: histories.append(profile_history)
		# Reading the calendar must not initialise or migrate the account ledger.
		var active_slot:=str(c.get("faceit_accounts",{}).get("active","main"))
		if not active_slot.is_empty():
			var own_accounts: Variant=c.get("faceit_accounts",{}).get("own",{})
			var account: Variant=own_accounts.get(active_slot,{}) if own_accounts is Dictionary else {}
			var legacy_data: Variant=account.get("data",{}) if account is Dictionary else {}
			for key in ["faceit_history","history","match_archive"]:
				var rows: Variant=c.get(key,[])
				if rows is Array and not rows.is_empty():
					histories.append(rows)
				elif legacy_data is Dictionary:
					var old_rows: Variant=legacy_data.get(key,[])
					if old_rows is Array: histories.append(old_rows)
	elif LinkConnections.public_npc(c,p):
		for key in ["history","faceit_history","match_archive"]:
			var rows: Variant=p.get(key,[])
			if rows is Array: histories.append(rows)
		var payload: Variant=p.get("faceit_account_payload",{})
		if payload is Dictionary:
			for key in ["history","match_archive"]:
				var rows: Variant=payload.get(key,[])
				if rows is Array: histories.append(rows)
	else:
		return []
	var out: Array=[]
	var indexes: Dictionary={}
	for history in histories:
		if not history is Array: continue
		for raw in history:
			_calendar_add_match(out,indexes,raw,first,today)
	# A real archived scoreboard can outlive a short legacy history array.
	# For the human profile, only use this fallback when there is one owned
	# FACEIT account, so results from separate accounts are never mixed.
	var recover_archive:=id!="you"
	if id=="you":
		var inventory: Variant=c.get("faceit_accounts",{}).get("own",{})
		recover_archive=inventory is Dictionary and inventory.size()<=1
	if recover_archive:
		var archive: Variant=c.get("profile_match_archive",{})
		var maps: Variant=archive.get("maps",{}) if archive is Dictionary else {}
		if maps is Dictionary:
			for key in maps:
				var card: Variant=maps[key]
				if not card is Dictionary or not _calendar_day_valid(card.get("day",0),first,today): continue
				var board: Variant=card.get("scoreboard",[])
				if not board is Array: continue
				for player in board:
					if not player is Dictionary or str(player.get("id",""))!=id: continue
					var side:=int(player.get("team",-1))
					var a:=int(card.get("our_score",-1))
					var b:=int(card.get("enemy_score",-1))
					if side not in [0,1] or a<0 or b<0: break
					var own:=a if side==0 else b
					var against:=b if side==0 else a
					var recovered: Dictionary=player.duplicate(true)
					recovered.merge({
						"id":id,"day":int(card["day"]),"map":str(card.get("map","")),
						"score":"%d:%d"%[own,against],"won":own>against,
						"profile_match_id":str(key),"team":side,
						"our_score":own,"enemy_score":against,"rounds":a+b
					},true)
					for field in ["started_at","finished_at"]:
						if card.has(field): recovered[field]=card[field]
					_calendar_add_match(out,indexes,recovered,first,today)
					break
	out.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var ad:=int(a.get("day",0))
		var bd:=int(b.get("day",0))
		if ad!=bd: return ad>bd
		return int(a.get("finished_at",0))>int(b.get("finished_at",0))
	)
	return out

static func _calendar_since(report: Dictionary) -> int:
	var since:=maxi(0,int(report.get("since",0)))
	if since>0: return since
	var rows: Variant=report.get("days",{})
	if rows is Dictionary:
		for key in rows:
			var text_key:=str(key)
			if not text_key.is_valid_int(): continue
			var day:=int(text_key)
			if day>0 and (since==0 or day<since): since=day
	return since

static func _calendar_data(c: Dictionary,id: String,p: Dictionary,first: int,today: int,faceit_matches: Array=[]) -> Dictionary:
	var days := {}
	var daily = preload("res://scripts/mode_daily_stats.gd")
	var dm_state: Dictionary=c.get("cybershoke",{}) if c.get("cybershoke",{}) is Dictionary else {}
	var aim_state: Dictionary=c.get("aim_hub",{}) if c.get("aim_hub",{}) is Dictionary else {}
	var dm_report: Dictionary=daily.report(dm_state,id,today,90)
	var aim_report: Dictionary=daily.report(aim_state,id,today,90)
	var dm_since:=_calendar_since(dm_report)
	var aim_since:=_calendar_since(aim_report)
	for stamp in dm_report.get("days",{}):
		var entry: Variant=dm_report["days"][stamp]
		if not entry is Dictionary: continue
		var minutes:=0
		for row in entry.get("weapons",{}).values():
			if row is Array and row.size()>=4: minutes+=maxi(0,int(row[0]))
		_calendar_credit(days,int(stamp),"dm",minutes,first,today)
	for stamp in aim_report.get("days",{}):
		var entry: Variant=aim_report["days"][stamp]
		if not entry is Dictionary: continue
		_calendar_credit(days,int(stamp),"aim",int(entry.get("played",0)),first,today)
		_calendar_credit(days,int(stamp),"cups",int(entry.get("titles",0)),first,today)

	# Older saves kept exact completed DM sessions plus compact 15-minute
	# comparison windows. Merge them by day with max(), never double-count both.
	var legacy_dm_minutes: Dictionary={}
	if id=="you":
		var dm_history: Variant=dm_state.get("history",[])
		if dm_history is Array:
			for session in dm_history:
				if not session is Dictionary: continue
				var session_day: Variant=session.get("day",0)
				if not _calendar_day_valid(session_day,first,today): continue
				if dm_since>0 and int(session_day)>=dm_since: continue
				var minutes:=maxi(0,int(session.get("minutes",0)))
				if minutes>0:
					legacy_dm_minutes[int(session_day)]=int(legacy_dm_minutes.get(int(session_day),0))+minutes
	var sample_dm_minutes: Dictionary={}
	var samples_root: Variant=dm_state.get("comparison_samples",{})
	var samples: Variant=samples_root.get(id,[]) if samples_root is Dictionary else []
	if samples is Array:
		var weapons: Array=["AK-47","M4A1-S","M4A4","AWP","Desert Eagle","USP-S","Glock-18"]
		for sample in samples:
			if not sample is Array or sample.size()!=8: continue
			var sample_day: Variant=sample[0]
			if not _calendar_day_valid(sample_day,first,today): continue
			if dm_since>0 and int(sample_day)>=dm_since: continue
			var map_index: Variant=sample[1]
			if not (map_index is int or map_index is float) or not is_finite(float(map_index)) or float(map_index)!=floorf(float(map_index)) or int(map_index)<0 or int(map_index)>=preload("res://scripts/dm_view/maps/catalog.gd").ARCHIVE.size(): continue
			if not str(sample[2]) in weapons: continue
			var day_key:=int(sample_day)
			sample_dm_minutes[day_key]=int(sample_dm_minutes.get(day_key,0))+15
	var legacy_dm_days: Dictionary=legacy_dm_minutes.duplicate()
	for sample_day in sample_dm_minutes:
		legacy_dm_days[int(sample_day)]=maxi(int(legacy_dm_days.get(int(sample_day),0)),int(sample_dm_minutes[sample_day]))
	for legacy_day in legacy_dm_days:
		_calendar_credit(days,int(legacy_day),"dm",int(legacy_dm_days[legacy_day]),first,today)

	# Older AIM saves recorded every completed duel in the result history. New
	# daily buckets supersede those rows from their own start day onward.
	var legacy_duels: Array=[]
	if id=="you":
		var personal_history: Variant=aim_state.get("history",[])
		if personal_history is Array: legacy_duels=personal_history
	else:
		var npc_history: Variant=aim_state.get("npc_history",[])
		if npc_history is Array:
			for row in npc_history:
				if row is Dictionary and (str(row.get("a",""))==id or str(row.get("b",""))==id):
					legacy_duels.append(row)
		if legacy_duels.is_empty():
			var npc_stats: Variant=aim_state.get("npc_stats",{})
			var person_stats: Variant=npc_stats.get(id,{}) if npc_stats is Dictionary else {}
			var recent: Variant=person_stats.get("recent",[]) if person_stats is Dictionary else []
			if recent is Array: legacy_duels=recent
	for duel in legacy_duels:
		if not duel is Dictionary: continue
		var duel_day: Variant=duel.get("day",0)
		if not _calendar_day_valid(duel_day,first,today): continue
		if aim_since>0 and int(duel_day)>=aim_since: continue
		_calendar_credit(days,duel_day,"aim",1,first,today)

	var matches: Array=faceit_matches if not faceit_matches.is_empty() else _calendar_faceit_matches(c,id,p,first,today)
	for entry in matches:
		if entry is Dictionary:
			_calendar_credit(days,entry.get("day",0),"faceit",1,first,today)

	var serials := {}
	var maps: Array=c.get("pro_stats",{}).get("maps",[])
	for raw in maps:
		if raw is Dictionary and (raw.get("id") is int or raw.get("id") is float):
			var serial := int(raw["id"])
			serials[serial]=int(serials.get(serial,0))+1
	var evidence = preload("res://scripts/identity_pro_evidence.gd")
	for raw in maps:
		if not raw is Dictionary or not raw.get("rows") is Array or int(raw.get("id",0))<=0 or int(serials.get(int(raw.get("id",0)),0))!=1: continue
		var day: Variant=raw.get("day")
		if not _calendar_day_valid(day,first,today): continue
		var board: Array=[]
		var played := false
		for row in raw["rows"]:
			if not row is Array or row.size()<11: break
			board.append({"id":row[0],"team":row[2],"rating":row[9]})
			if row[0]==id: played=true
		if played and evidence.board_valid(board): _calendar_credit(days,day,"pro",1,first,today)

	# Current saves persist completed professional sessions per participant.
	# The human profile is a view, so its ledger lives on the career dictionary.
	var activity_owner: Dictionary=c if id=="you" else Accounts.owner(c,id)
	if activity_owner.is_empty(): activity_owner=p
	var activity_state: Variant=activity_owner.get("npc_activity",{})
	var calendar_history: Variant=activity_state.get("calendar",{}) if activity_state is Dictionary else {}
	if calendar_history is Dictionary:
		for stamp in calendar_history:
			var day_text:=str(stamp)
			if not day_text.is_valid_int(): continue
			var activity_day:=int(day_text)
			var record: Variant=calendar_history[stamp]
			if not record is Dictionary: continue
			for key in ["pro_individual_sessions","pro_individual_minutes","pro_team_sessions","pro_team_minutes","pro_demo","pro_tactics","pro_opponent","pro_bootcamp","pro_scrims"]:
				var amount: Variant=record.get(key,0)
				if amount is int or amount is float:
					if is_finite(float(amount)): _calendar_credit(days,activity_day,key,maxi(0,int(amount)),first,today)

	# Older saves kept exact participants for scrim reports, but not for team
	# practice. Backfill only scoreboards that prove this player took part.
	var club_state: Variant=c.get("club_market",{})
	var clubs: Variant=club_state.get("clubs",{}) if club_state is Dictionary else {}
	var team_state: Variant=c.get("team_life",{})
	var team_logs: Variant=team_state.get("teams",{}) if team_state is Dictionary else {}
	var legacy_scrims: Dictionary={}
	if clubs is Dictionary and team_logs is Dictionary:
		for team_key in team_logs:
			if not clubs.has(team_key): continue
			var log: Variant=team_logs[team_key]
			if not log is Dictionary: continue
			var history: Variant=log.get("history",[])
			if not history is Array: continue
			for event in history:
				if not event is Dictionary or str(event.get("kind",""))!="SCRIM": continue
				var event_day: Variant=event.get("day",0)
				if not _calendar_day_valid(event_day,first,today): continue
				var scrim_day:=int(event_day)
				var report: Variant=event.get("report",{})
				if not report is Dictionary: continue
				var board: Variant=report.get("board",[])
				if not board is Array: continue
				var played_scrim:=false
				for row in board:
					if row is Dictionary and str(row.get("id",""))==id:
						played_scrim=true
						break
				if played_scrim: legacy_scrims[scrim_day]=int(legacy_scrims.get(scrim_day,0))+1
	for raw_day in legacy_scrims:
		var scrim_day:=int(raw_day)
		var current: Variant=days.get(scrim_day,{})
		var recorded:=int(current.get("pro_scrims",0)) if current is Dictionary else 0
		_calendar_credit(days,scrim_day,"pro_scrims",maxi(0,int(legacy_scrims[raw_day])-recorded),first,today)
	return days

static func _calendar_level(entry: Dictionary,mode: int) -> int:
	match mode:
		1: return mini(4,int(entry.get("faceit",0)))
		2:
			var minutes := int(entry.get("dm",0))
			return mini(4,ceili(float(minutes)/30.0))
		3: return mini(4,maxi(int(entry.get("aim",0)),int(entry.get("cups",0))))
		4:
			var pro_level := int(entry.get("pro",0))+int(entry.get("pro_individual_sessions",0))+int(entry.get("pro_team_sessions",0))+int(entry.get("pro_scrims",0))
			return mini(4,pro_level)
	var total := 0
	for key in ["faceit","dm"]:
		total+=int(int(entry.get(key,0))>0)
	var has_pro_activity := int(entry.get("pro",0))+int(entry.get("pro_individual_sessions",0))+int(entry.get("pro_team_sessions",0))+int(entry.get("pro_scrims",0))
	total+=int(has_pro_activity>0)
	total+=int(int(entry.get("aim",0))>0 or int(entry.get("cups",0))>0)
	return total

static func _calendar_ru_word(count: int,one: String,few: String,many: String) -> String:
	var last_two:=posmod(count,100)
	if last_two>=11 and last_two<=14: return many
	var last:=posmod(count,10)
	if last==1: return one
	if last>=2 and last<=4: return few
	return many

static func _calendar_map_word(count: int) -> String:
	return _calendar_ru_word(count,"карта","карты","карт")

static func _calendar_detail(ui,day: int,entry: Dictionary) -> String:
	var calendar = preload("res://scripts/career_calendar.gd")
	var date: String=calendar.display_date(day,str(ui.ui_language))
	if entry.is_empty(): return date+" · "+"Нет доступных записей"
	var parts := PackedStringArray()
	if entry.has("faceit"):
		var matches_count:=maxi(0,int(entry["faceit"]))
		parts.append("FACEIT: %d %s."%[matches_count,_calendar_ru_word(matches_count,"матч","матча","матчей")])
	if entry.has("dm"): parts.append("DM: "+"%d мин."%int(entry["dm"]))
	if entry.has("aim"):
		var duels_count:=maxi(0,int(entry["aim"]))
		parts.append("AIM: %d %s"%[duels_count,_calendar_ru_word(duels_count,"дуэль","дуэли","дуэлей")])
	if entry.has("cups"):
		var cups_count:=maxi(0,int(entry["cups"]))
		parts.append("AIM: %d %s"%[cups_count,_calendar_ru_word(cups_count,"кубок","кубка","кубков")])
	if entry.has("pro"):
		var official_maps:=int(entry["pro"])
		parts.append("HLTV: %d %s"%[official_maps,_calendar_map_word(official_maps)])
	if entry.has("pro_individual_minutes"): parts.append("Инд. тренировка: %d мин."%int(entry["pro_individual_minutes"]))
	if entry.has("pro_team_minutes"): parts.append("Команда: %d мин."%int(entry["pro_team_minutes"]))
	if entry.has("pro_demo"): parts.append("Разбор демо: %d"%int(entry["pro_demo"]))
	if entry.has("pro_tactics"): parts.append("Тактика: %d"%int(entry["pro_tactics"]))
	if entry.has("pro_opponent"): parts.append("Подготовка соперника: %d"%int(entry["pro_opponent"]))
	if entry.has("pro_bootcamp"): parts.append("Буткемп: %d"%int(entry["pro_bootcamp"]))
	if entry.has("pro_scrims"):
		var scrim_maps:=int(entry["pro_scrims"])
		parts.append("Прак: %d %s"%[scrim_maps,_calendar_map_word(scrim_maps)])
	return date+" · "+" / ".join(parts)

static func _calendar_skin(tint: Color,level: int,focused: bool=false) -> StyleBoxFlat:
	var fill := Color("#202735") if level==0 else Color("#161e29").lerp(tint,0.22+0.19*level)
	var skin := style(fill,tint if focused else fill.lightened(0.10))
	skin.set_corner_radius_all(3)
	skin.set_content_margin_all(0)
	if focused:
		skin.draw_center=false
		skin.set_border_width_all(2)
	return skin

static func _calendar_archive_row(ui,parent: Control,name: String,title: String,summary: String,context: String,tint: Color,open: Callable) -> void:
	var item := button(ui,parent,"",open,tint)
	item.name=name
	item.custom_minimum_size.y=58
	item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	item.clip_contents=true
	item.tooltip_text="%s · %s\n%s\nОткрыть сохранённый отчёт"%[title,summary,context]
	item.accessibility_name="Открыть отчёт: %s, %s. %s"%[title,summary,context]
	var inset := MarginContainer.new()
	inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for edge in ["left","right"]: inset.add_theme_constant_override("margin_"+edge,12)
	for edge in ["top","bottom"]: inset.add_theme_constant_override("margin_"+edge,5)
	item.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body := VBoxContainer.new()
	body.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.alignment=BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation",1)
	inset.add_child(body)
	var line := HBoxContainer.new()
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.add_child(line)
	var heading := label(line,title,15,INK,true)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.autowrap_mode=TextServer.AUTOWRAP_OFF
	heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var metric := label(line,summary+"   ›",14,tint,true)
	metric.autowrap_mode=TextServer.AUTOWRAP_OFF
	metric.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var context_line := label(body,context,12,MUTED)
	context_line.autowrap_mode=TextServer.AUTOWRAP_OFF
	context_line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	context_line.mouse_filter=Control.MOUSE_FILTER_IGNORE

static func _calendar_training_reports(ui,parent: Control,id: String,p: Dictionary,day: int,mode: int,counts: Dictionary) -> void:
	if mode not in [0,2,3]: return
	if id==str(p.get("id","")) and not id.is_empty() and not id.begins_with("npc_alt_") and not bool(p.get("is_alias",false)):
		var data = load("res://scripts/profile_mode_stats.gd")
		if mode in [0,2]:
			var visits: Array=data.dated_dm_visits(ui.career,id,day)
			var minutes:=int(counts.get("dm",0))
			if mode==2 or minutes>0 or not visits.is_empty():
				var heading := label(parent,"CYBERSHOKE · Отчёты: %d"%visits.size(),16,CYAN,true)
				heading.name="LinkActivityCalendarDMHeading"
				if minutes>0:
					label(parent,"Учтено за день: %d мин. Отчёты идут по дате начала захода."%minutes if not visits.is_empty() else "Учтено за день: %d мин."%minutes,12,MUTED)
				if visits.is_empty():
					var empty := "За этот день нет сохранённых сессий."
					if minutes>0: empty="Остался только дневной итог: отдельных отчётов в архиве нет." if id=="you" else "Доступно суммарное время. Личные отчёты игрока не публикуются."
					label(parent,empty,12,MUTED)
				else:
					var ui_report = load("res://scripts/dm_session_report_ui.gd")
					var arena = load("res://scripts/cybershoke.gd")
					var period = load("res://scripts/dm_period_view.gd")
					var open := func(session: Dictionary): ui_report.open_visit(ui,session)
					for i in range(visits.size()):
						var session: Dictionary=visits[i]
						var time: Dictionary=ui_report.visit_clock(session)
						var title: String=arena.Maps.history_label(session)
						var score: String=period.score(session)
						var detail: String="%s · Фраги / смерти %s"%[ui_report.visit_stamp(session),score]
						_calendar_archive_row(ui,parent,"LinkActivityCalendarDM_%d"%i,title,str(time["elapsed"]),detail,CYAN,open.bind(session))
		if mode in [0,3]:
			var duels: Array=data.dated_aim_duels(ui.career,p,day)
			var count:=int(counts.get("aim",0))
			if mode==3 or count>0 or int(counts.get("cups",0))>0 or not duels.is_empty():
				var heading := label(parent,"AIM HUB · Дуэли в архиве: %d"%duels.size(),16,PURPLE,true)
				heading.name="LinkActivityCalendarAimHeading"
				if duels.is_empty():
					label(parent,"Учтено за день: %d. Счёт и разбор дуэлей не сохранились."%count if count>0 else "За этот день в архиве нет дуэлей.",12,MUTED)
				else:
					if count>duels.size(): label(parent,"В календаре учтено %d, но доступен не весь архив дуэлей."%count,12,MUTED)
					var aim = load("res://scripts/aim_hub_ui.gd")
					var open := func(duel: Dictionary): aim.open_calendar_duel(ui,duel)
					for i in range(duels.size()):
						var duel: Dictionary=duels[i]
						var score: String="%d:%d"%[duel["our_score"],duel["enemy_score"]]
						var tint:=PURPLE if duel["our_score"]==duel["enemy_score"] else (Color("#73d5a1") if bool(duel["won"]) else RED)
						var detail:=PackedStringArray()
						for key in ["map","mode","calendar_kind"]:
							var value:=str(duel.get(key,"")).strip_edges()
							if not value.is_empty(): detail.append(value)
						if duel.has("elo_delta"): detail.append("Elo %+d"%int(duel["elo_delta"]))
						_calendar_archive_row(ui,parent,"LinkActivityCalendarAim_%d"%i,str(duel["name"]),score," · ".join(detail) if not detail.is_empty() else "Сохранённый результат",tint,open.bind(duel))

static func _activity_calendar(ui,parent: Control,id: String,p: Dictionary) -> void:
	if id.is_empty() or id.begins_with("npc_alt_") or bool(p.get("is_alias",false)): return
	var c: Dictionary=ui.career
	var today := int(c.get("day",1))
	var first := maxi(1,today-89)
	var faceit_matches:=_calendar_faceit_matches(c,id,p,first,today)
	var data := _calendar_data(c,id,p,first,today,faceit_matches)
	var card := AccountsModule._identity_card(parent,CYAN)
	card.name="LinkActivityCalendar"
	var heading:=Desk.h(card)
	label(heading,"Календарь активности",22,INK).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var calendar = preload("res://scripts/career_calendar.gd")
	var dates = preload("res://scripts/career_dates.gd")
	label(card,calendar.date_text(first)+" — "+calendar.date_text(today)+" · "+"до 90 игровых дней",13,MUTED)
	var filter := OptionButton.new()
	filter.name="LinkActivityCalendarFilter"
	for name in ["Все площадки","FACEIT","CYBERSHOKE","AIM HUB","HLTV / PRO"]: filter.add_item(name)
	filter.custom_minimum_size.x=204
	Desk.action(filter,false,"",204)
	heading.add_child(filter)
	var summary := label(card,"",15,INK)
	var detail := label(card,"",13,INK)
	detail.name="LinkActivityCalendarSelectedDay"
	var cells: Dictionary={}
	var selection:={"day":today,"mode":0}
	if not faceit_matches.is_empty(): selection["day"]=int(faceit_matches[0].get("day",today))
	# The pending clock refresh resumes after the report closes. Retain the
	# chosen date and filter only for that refresh of the same visible profile.
	var focus_key := &"link_calendar_refresh_focus"
	var pending: Variant=ui.get_meta(focus_key,{})
	if ui.has_meta(focus_key): ui.remove_meta(focus_key)
	if ui.get("live_page_refreshing")==true and pending is Dictionary and pending.get("id")==id and is_same(pending.get("career"),c):
		selection["day"]=clampi(int(pending["day"]),first,today)
		selection["mode"]=clampi(int(pending["mode"]),0,filter.item_count-1)
		filter.select(int(selection["mode"]))
	var remember := func():
		if is_instance_valid(ui) and ui.get("live_page_refreshing")==true and is_same(ui.career,c):
			ui.set_meta(focus_key,{"id":id,"career":c,"day":selection["day"],"mode":selection["mode"]})
	card.tree_exiting.connect(remember,Object.CONNECT_ONE_SHOT)
	var match_heading:=label(card,"",16,CYAN,true)
	match_heading.name="LinkActivityCalendarMatchHeading"
	var match_list:=VBoxContainer.new()
	match_list.name="LinkActivityCalendarMatchList"
	match_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	match_list.add_theme_constant_override("separation",6)
	card.add_child(match_list)
	var training := Desk.v(card,7)
	training.name="LinkActivityCalendarTrainingList"
	var render_matches := func(day: int):
		for child in match_list.get_children():
			match_list.remove_child(child)
			child.queue_free()
		var selected: Array=[]
		for entry in faceit_matches:
			if int(entry.get("day",0))==day: selected.append(entry)
		match_heading.text="FACEIT · матчи за "+calendar.date_text(day)+" · "+str(selected.size())
		if selected.is_empty():
			var empty_text: String="За выбранную дату матчей FACEIT в архиве нет."
			if faceit_matches.is_empty(): empty_text="За последние 90 игровых дней в этом сохранении не найдено доступных записей FACEIT."
			label(match_list,empty_text,12,MUTED)
			return
		var open_match := func(entry: Dictionary):
			load("res://scripts/profile_match_details_ui.gd").open(ui,{"id":id,"name":str(p.get("name",id))},entry)
		for index in range(selected.size()):
			var entry: Dictionary=load("res://scripts/profile_match_details_ui.gd").timed_entry(ui.career,id,selected[index])
			var won_value: Variant=entry.get("won")
			var tint:=CYAN
			var outcome: String="МАТЧ"
			if won_value is bool:
				if bool(won_value):
					tint=Color("#73d5a1")
					outcome="ПОБЕДА"
				else:
					tint=RED
					outcome="ПОРАЖЕНИЕ"
			var map_name:=str(entry.get("map","FACEIT MATCH")).to_upper()
			var score:=str(entry.get("score",""))
			if score.is_empty() and entry.has("our_score") and entry.has("enemy_score"):
				score="%d:%d"%[int(entry["our_score"]),int(entry["enemy_score"])]
			if score.is_empty(): score="— : —"
			var match_button:=button(ui,match_list,"",open_match.bind(entry.duplicate(true)),tint)
			match_button.name="LinkActivityCalendarMatch_%d"%index
			match_button.custom_minimum_size=Vector2(0,82)
			match_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			match_button.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
			match_button.clip_contents=true
			match_button.tooltip_text="Открыть сохранённую статистику матча"
			var inset:=MarginContainer.new()
			inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
			match_button.add_child(inset)
			inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			for edge in ["left","right"]: inset.add_theme_constant_override("margin_"+edge,8)
			for edge in ["top","bottom"]: inset.add_theme_constant_override("margin_"+edge,5)
			var line:=HBoxContainer.new()
			line.mouse_filter=Control.MOUSE_FILTER_IGNORE
			line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			line.add_theme_constant_override("separation",9)
			inset.add_child(line)
			var picture:=Art.view(Art.map_art(map_name),Vector2(62,42))
			picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
			picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
			picture.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			line.add_child(picture)
			var info:=VBoxContainer.new()
			info.mouse_filter=Control.MOUSE_FILTER_IGNORE
			info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			info.alignment=BoxContainer.ALIGNMENT_CENTER
			info.add_theme_constant_override("separation",2)
			line.add_child(info)
			var title_row:=HBoxContainer.new()
			title_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
			title_row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			title_row.add_theme_constant_override("separation",6)
			info.add_child(title_row)
			var outcome_label:=label(title_row,outcome,11,tint,true)
			outcome_label.autowrap_mode=TextServer.AUTOWRAP_OFF
			outcome_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			var map_label:=label(title_row,map_name,13,INK,true)
			map_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			map_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			var score_label:=label(title_row,score,16,INK,true)
			score_label.autowrap_mode=TextServer.AUTOWRAP_OFF
			score_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			var stats:=PackedStringArray()
			if entry.has("kills") and entry.has("deaths"):
				stats.append("K/D/A %d/%d/%d"%[int(entry.get("kills",0)),int(entry.get("deaths",0)),int(entry.get("assists",0))])
			var rating: Variant=entry.get("rating")
			if rating is int or rating is float:
				stats.append("RTG %.2f"%float(rating))
			var delta: Variant=entry.get("elo_delta_actual",entry.get("delta"))
			if delta==null and entry.has("elo_before") and entry.has("elo_after"):
				delta=int(entry["elo_after"])-int(entry["elo_before"])
			if delta is int or delta is float:
				stats.append("ELO %+d"%int(delta))
			if stats.is_empty(): stats.append("Открыть сохранённую статистику ›")
			var stats_label:=label(info," · ".join(stats),11,MUTED)
			stats_label.autowrap_mode=TextServer.AUTOWRAP_OFF
			stats_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			stats_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var times_label:=label(info,preload("res://scripts/match_datetime.gd").interval(entry,ui.ui_language=="ru"),11,MUTED)
			times_label.name="LinkActivityMatchTime%d"%index
			times_label.autowrap_mode=TextServer.AUTOWRAP_OFF
			times_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			times_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
			match_button.tooltip_text+="\n"+preload("res://scripts/match_datetime.gd").description(entry,ui.ui_language=="ru")
	var render_day := func(day: int,mode: int):
		var show_faceit:=mode in [0,1]
		match_heading.visible=show_faceit
		match_list.visible=show_faceit
		if show_faceit: render_matches.call(day)
		for child in training.get_children():
			training.remove_child(child)
			child.queue_free()
		_calendar_training_reports(ui,training,id,p,day,mode,data.get(day,{}))
	var legend := label(card,"",12,MUTED)
	legend.name="LinkActivityCalendarLegend"
	var refresh := func(mode: int):
		var tint: Color=[Color("#69d6a5"),Color("#ff864b"),CYAN,PURPLE,Color("#79b5e8")][clampi(mode,0,4)]
		var active := 0
		for day in cells:
			var cell: Button=cells[day]
			var level := _calendar_level(data.get(day,{}),mode)
			active+=int(level>0)
			var focused: bool=int(day)==int(selection["day"])
			cell.add_theme_stylebox_override("normal",_calendar_skin(tint,level,focused))
			cell.add_theme_stylebox_override("hover",_calendar_skin(tint,level,focused))
			cell.add_theme_stylebox_override("pressed",_calendar_skin(tint,level,focused))
			cell.add_theme_stylebox_override("focus",_calendar_skin(tint,level,true))
			var ink:=Color("#f4f6fb") if level>0 or focused else MUTED
			cell.add_theme_color_override("font_color",ink)
			cell.add_theme_color_override("font_hover_color",Color.WHITE)
			cell.add_theme_color_override("font_pressed_color",Color.WHITE)
			cell.add_theme_color_override("font_focus_color",Color.WHITE)
		summary.text="Дней с записями: %d / %d"%[active,today-first+1]
		var notes := ["Яркость: число площадок (1–4)","Яркость: 1–4+ матчей","Яркость: интервалы по 30 мин., максимум 4","Яркость: дуэли или кубки (1–4+)","Яркость: карты, тренировки и праки (1–4+)"]
		legend.text=str(notes[clampi(mode,0,4)])+" · "+"Серый: нет доступных записей, не обязательно отдых."
		legend.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var select_day := func(day: int):
		selection["day"]=day
		detail.text=_calendar_detail(ui,day,data.get(day,{}))
		render_day.call(day,filter.selected)
		refresh.call(filter.selected)
	var grid:=GridContainer.new()
	grid.name="LinkActivityCalendarGrid"
	grid.columns=7
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	card.add_child(grid)
	card.move_child(grid,summary.get_index()+1)
	card.move_child(legend,grid.get_index()+1)
	for name in (["Пн","Вт","Ср","Чт","Пт","Сб","Вс"] if ui.ui_language=="ru" else ["M","T","W","T","F","S","S"]):
		var day_header:=label(grid,name,11,MUTED,true)
		day_header.custom_minimum_size.y=20
		day_header.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		day_header.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		day_header.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	for offset in range(int(dates.weekday(first))):
		var leading_blank:=Control.new()
		leading_blank.custom_minimum_size.y=34
		leading_blank.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		grid.add_child(leading_blank)
	for day in range(first,today+1):
		var cell:=Button.new()
		cell.name="LinkActivityCalendarDay%d"%day
		cell.text=str(dates.date(day).get("day",day))
		cell.custom_minimum_size=Vector2(0,34)
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cell.add_theme_font_size_override("font_size",13)
		cell.alignment=HORIZONTAL_ALIGNMENT_CENTER
		cell.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		var tip:=_calendar_detail(ui,day,data.get(day,{}))
		cell.tooltip_text=tip
		cell.pressed.connect(select_day.bind(day))
		grid.add_child(cell)
		cells[day]=cell
	for offset in range(posmod(7-int(dates.weekday(first))-(today-first+1),7)):
		var trailing_blank:=Control.new()
		trailing_blank.custom_minimum_size.y=34
		trailing_blank.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		grid.add_child(trailing_blank)
	select_day.call(int(selection["day"]))
	filter.item_selected.connect(func(mode: int):
		selection["mode"]=mode
		refresh.call(mode)
		render_day.call(int(selection["day"]),mode))
