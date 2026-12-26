extends RefCounted

## Team titles are a view of the actual retained tournament archive. The
## ranking's lifetime counter remains intact even after old editions roll off.
const Cups=preload("res://scripts/hltv_statistics/cup_index.gd")
const K=preload("res://scripts/hltv_teams/kit.gd")
const Meta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Sheet=preload("res://scripts/hltv_statistics/profile_sheet.gd")
const Design=preload("res://scripts/cyber_design.gd")
const Fixture=preload("res://scripts/hltv_fixture_view.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Clubs=preload("res://scripts/game_data.gd")
const TIERS:=["T1","T2","T3"]
const TINTS:={"T1":K.GOLD,"T2":Color("#cfd8e9"),"T3":Color("#e79a68"),"OPEN":K.MUTED,"?":K.DIM}

static func _editions(career:Dictionary)->Dictionary:
	# Reuse CupIndex validation and archive-first edition identity without
	# scanning the much larger individual-map archive on ranking navigation.
	var known:Dictionary={}
	var source:Variant=career.get("tournaments",{})
	if source is Dictionary:
		for field in ["archive","events"]:
			for raw in Cups._list(source.get(field)):
				if not raw is Dictionary:continue
				var cup:=Cups._snapshot(raw)
				if not cup.is_empty() and not known.has(cup.key):
					known[cup.key]={"cup":cup,"raw":raw}
	return known

# A recovered/cancelled or not-yet-settled edition is not an award. Old completed
# saves may legitimately have a champion but no retained final or map protocol.
static func _confirmed(entry:Dictionary,tag:String,today:int)->bool:
	var cup:Dictionary=entry.cup
	if tag.is_empty() or cup.champion!=tag or not cup.finished or cup.blocked or int(cup.start)>today:return false
	if str(entry.raw.get("status","")).to_upper()=="CANCELLED":return false
	for m:Dictionary in cup.matches:
		if m.final and not m.live and m.winner==tag and int(m.day)>today:return false
	return true

static func by_team(career:Dictionary)->Dictionary:
	var today:=int(career.get("day",1))
	var result:Dictionary={}
	for source:Dictionary in _editions(career).values():
		var cup:Dictionary=source.cup
		var tag:=str(cup.champion)
		if not _confirmed(source,tag,today):continue
		var day:=0
		var final:Dictionary={}
		for match_row:Dictionary in cup.matches:
			if match_row.final and not match_row.live and match_row.winner==tag:
				var final_day:=int(match_row.day)
				if final_day>=int(cup.start) and final_day<=today and final_day>=day:
					day=final_day
					final=match_row
		if not result.has(tag):result[tag]=[]
		var receipt:={"key":cup.key,"name":cup.name,"tier":cup.tier,"edition":cup.edition,"day":day,"start":cup.start}
		if not final.is_empty():
			var on_a:=str(final.a)==tag
			receipt["opponent"]=final.b if on_a else final.a
			if not final.forfeit and int(final.a_maps)>=0 and int(final.b_maps)>=0:
				receipt["score"]="%d : %d"%[final.a_maps,final.b_maps] if on_a else "%d : %d"%[final.b_maps,final.a_maps]
		result[tag].append(receipt)
	for rows:Array in result.values():
		rows.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
			var da:=int(a.day) if int(a.day)>0 else int(a.start)
			var db:=int(b.day) if int(b.day)>0 else int(b.start)
			if da!=db:return da>db
			if int(a.start)!=int(b.start):return int(a.start)>int(b.start)
			return str(a.key)<str(b.key))
	return result

static func _tier(value:String)->String:
	var tier:=value.to_upper()
	if tier in TIERS:return tier
	if tier in ["OPEN","AMATEUR"]:return "OPEN"
	return "?"

static func tally(rows:Array)->Dictionary:
	var counts:={"T1":0,"T2":0,"T3":0,"OPEN":0,"?":0,"archive":rows.size()}
	for row:Dictionary in rows:counts[_tier(str(row.tier))]+=1
	return counts

static func caption_count(counts:Dictionary,rank_count:int)->String:
	var visible:=int(counts.get("archive",0))
	var out:="T1 золото: %d · T2 серебро: %d · T3 бронза: %d"%[counts.get("T1",0),counts.get("T2",0),counts.get("T3",0)]
	if int(counts.get("OPEN",0))>0:out+=" · Любители: %d"%counts.OPEN
	if int(counts.get("?",0))>0:out+=" · Тир не указан: %d"%counts["?"]
	if rank_count>visible:out+=" · Без архивной записи: %d"%(rank_count-visible)
	return out

static func tier_counts(p:Control,counts:Dictionary,x:float,y:float,w:float,h:float,px:int=13)->void:
	var part:=floorf(w/3.0)
	for i in TIERS.size():
		var tier:String=TIERS[i]
		var n:=int(counts.get(tier,0))
		var tint:Color=TINTS[tier] if n>0 else K.DIM
		var start:=x+part*i
		K.icon(p,"cup",start+1,y+(h-9)*0.5,9,tint)
		K.txt(p,"%s %d"%[tier,n],start+11,y,part-11,h,px-1 if n>=10 else px,tint if n>0 else K.MUTED,true,K.MID)

static func caption(row:Dictionary)->String:
	var tier:=_tier(str(row.tier))
	var level:=tier if tier in TIERS else ("Любители" if tier=="OPEN" else "Тир не указан")
	var date:=Meta.Calendar.date_text(int(row.day) if int(row.day)>0 else int(row.start))
	return "%s · %s%s · %s  #%d"%[level,"" if int(row.day)>0 else "Старт ",date,row.name,row.edition]

static func _edition(career:Dictionary,key:String,tag:String)->Dictionary:
	# Resolve again when opened. Neither a same-name edition nor a stale
	# live copy is permitted to substitute for the selected archive result.
	var entry:Dictionary=_editions(career).get(key,{})
	if entry.is_empty():return {}
	return entry.raw if _confirmed(entry,tag,int(career.get("day",1))) else {}

static func _restore_focus(ui,node_name:String)->void:
	if not is_instance_valid(ui) or not is_instance_valid(ui.page_container) or node_name.is_empty():return
	var button:=ui.page_container.find_child(node_name,true,false) as Button
	if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled:button.grab_focus()

static func _close(ui,dialog:Window,origin:Dictionary)->void:
	if not is_instance_valid(dialog) or dialog.is_queued_for_deletion():return
	dialog.hide()
	dialog.queue_free()
	_restore_focus.call_deferred(ui,str(origin.focus))

static func _return_to_titles(owner_ref:WeakRef,dialog_ref:WeakRef,origin:Dictionary,key:String)->void:
	var ui=owner_ref.get_ref()
	var dialog=dialog_ref.get_ref()
	if not is_instance_valid(ui) or not is_instance_valid(dialog) or dialog.is_queued_for_deletion():return
	var still_here:bool=ui.active_page==origin.page and str(ui.section_preferences.get("PRO_SCENE",""))==str(origin.tier)
	if not still_here or not is_instance_valid(ui.page_container) or ui.page_container.find_child("HLTVTeamsDirectory",true,false)==null:
		dialog.queue_free()
		return
	dialog.show()
	# A resize can rebuild hidden rows. Resolve the immutable edition after the rebuild.
	dialog.focus_edition.call_deferred(key)

static func _report(ui,dialog:Window,origin:Dictionary,tag:String,row:Dictionary,_focus:String,notice:Label)->void:
	if not is_instance_valid(dialog) or not dialog.visible or dialog.is_queued_for_deletion() or Fixture.locked(ui) or ui.get_node_or_null("TournamentResultDialog")!=null:return
	var event:=_edition(ui.career,str(row.key),tag)
	if event.is_empty():
		notice.text="Этот выпуск больше не хранится в архиве."
		notice.show()
		return
	# This is the same result sheet as «Турниры → Архив», not a new
	# standings calculation. Closing it restores this list and its focus.
	var window_ref:WeakRef=weakref(dialog)
	var owner_ref:WeakRef=weakref(ui)
	var edition_key:=str(row.key)
	dialog.hide()
	ui.TournamentUI._results(ui,event)
	var report:=ui.get_node_or_null("TournamentResultDialog") as Window
	if report!=null:
		report.set_meta("hltv_title_edition",row.key)
		report.tree_exited.connect(_return_to_titles.bind(owner_ref,window_ref,origin,edition_key),CONNECT_ONE_SHOT|CONNECT_DEFERRED)
	else:
		_return_to_titles(owner_ref,window_ref,origin,edition_key)

static func open(ui,tag:String,rank_count:int,focus:String)->void:
	if tag.is_empty() or Fixture.locked(ui) or ui.get_node_or_null("HLTVClubTitlesDialog")!=null or ui.get_node_or_null("TournamentResultDialog")!=null:return
	var titles:Array=by_team(ui.career).get(tag,[])
	var counts:=tally(titles)
	var name:=Clubs.club_display_name(tag)
	var origin:={"page":str(ui.active_page),"tier":str(ui.section_preferences.get("PRO_SCENE","")),"focus":focus}
	var dialog = (load("res://scripts/hltv_teams/heritage/hall_window.gd") as Script).new()
	dialog.name="HLTVClubTitlesDialog"
	dialog.setup(tag,name,titles,counts,rank_count,caption_count(counts,rank_count))
	dialog.leave.connect(_close.bind(ui,dialog,origin))
	dialog.read_edition.connect(func(row:Dictionary,item:String,notice:Label):_report.call_deferred(ui,dialog,origin,tag,row,item,notice))
	var shade:=ColorRect.new()
	shade.name="HLTVTrophyBackdrop";shade.color=Color("#050a14ba")
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE;shade.z_index=120
	ui.add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.tree_exiting.connect(shade.queue_free,CONNECT_ONE_SHOT)
	ui.add_child(dialog)
	dialog.fit_parent()
	ui.get_viewport().size_changed.connect(dialog.fit_parent)
	# Passing a rectangle to popup() clamps logical canvas coordinates to physical monitor pixels.
	dialog.popup()
	dialog.fit_parent()
