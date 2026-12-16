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

static func by_team(career:Dictionary)->Dictionary:
	var today:=int(career.get("day",1))
	var result:Dictionary={}
	for source:Dictionary in _editions(career).values():
		var cup:Dictionary=source.cup
		var tag:=str(cup.champion)
		if not cup.finished or cup.blocked or tag.is_empty() or int(cup.start)>today:continue
		var day:=0
		for match_row:Dictionary in cup.matches:
			if match_row.final and not match_row.live and match_row.winner==tag:
				var final_day:=int(match_row.day)
				if final_day>=int(cup.start) and final_day<=today:day=maxi(day,final_day)
		if not result.has(tag):result[tag]=[]
		result[tag].append({"key":cup.key,"name":cup.name,"tier":cup.tier,"edition":cup.edition,"day":day,"start":cup.start})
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
	var cup:Dictionary=entry.cup
	return entry.raw if cup.finished and not cup.blocked and cup.champion==tag else {}

static func _restore_focus(ui,node_name:String)->void:
	if not is_instance_valid(ui) or not is_instance_valid(ui.page_container) or node_name.is_empty():return
	var button:=ui.page_container.find_child(node_name,true,false) as Button
	if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled:button.grab_focus()

static func _close(ui,dialog:Window,origin:Dictionary)->void:
	if not is_instance_valid(dialog) or dialog.is_queued_for_deletion():return
	dialog.hide()
	dialog.queue_free()
	_restore_focus.call_deferred(ui,str(origin.focus))

static func _return_to_titles(ui,dialog:Window,origin:Dictionary,selected:Button)->void:
	if not is_instance_valid(ui) or not is_instance_valid(dialog) or dialog.is_queued_for_deletion():return
	var still_here:bool=ui.active_page==origin.page and str(ui.section_preferences.get("PRO_SCENE",""))==str(origin.tier)
	if not still_here or not is_instance_valid(ui.page_container) or ui.page_container.find_child("HLTVTeamsDirectory",true,false)==null:
		dialog.queue_free()
		return
	dialog.show()
	if is_instance_valid(selected):selected.grab_focus.call_deferred()

static func _report(ui,dialog:Window,origin:Dictionary,tag:String,row:Dictionary,focus:String,notice:Label)->void:
	if not is_instance_valid(dialog) or not dialog.visible or dialog.is_queued_for_deletion() or Fixture.locked(ui) or ui.get_node_or_null("TournamentResultDialog")!=null:return
	var event:=_edition(ui.career,str(row.key),tag)
	if event.is_empty():
		notice.text="Этот выпуск больше не хранится в архиве."
		notice.show()
		return
	# This is the same result sheet as «Турниры → Архив», not a new
	# standings calculation. Closing it restores this list and its focus.
	var selected:=dialog.find_child(focus,true,false) as Button
	dialog.hide()
	ui.TournamentUI._results(ui,event)
	var report:=ui.get_node_or_null("TournamentResultDialog") as Window
	if report!=null:
		report.set_meta("hltv_title_edition",row.key)
		report.tree_exited.connect(func():_return_to_titles.call_deferred(ui,dialog,origin,selected),CONNECT_ONE_SHOT)
	else:
		_return_to_titles(ui,dialog,origin,selected)

static func open(ui,tag:String,rank_count:int,focus:String)->void:
	if tag.is_empty() or Fixture.locked(ui) or ui.get_node_or_null("HLTVClubTitlesDialog")!=null or ui.get_node_or_null("TournamentResultDialog")!=null:return
	var titles:Array=by_team(ui.career).get(tag,[])
	var counts:=tally(titles)
	var name:=Clubs.club_display_name(tag)
	var origin:={"page":str(ui.active_page),"tier":str(ui.section_preferences.get("PRO_SCENE","")),"focus":focus}
	var dialog:=AcceptDialog.new()
	dialog.name="HLTVClubTitlesDialog"
	dialog.title="Трофеи · "+name
	dialog.theme=Design.page_theme()
	dialog.ok_button_text="Назад"
	dialog.set_meta("team_tag",tag)
	dialog.set_meta("title_keys",titles.map(func(row:Dictionary):return str(row.key)))
	var layout:=VBoxContainer.new()
	layout.add_theme_constant_override("separation",8)
	var view:Vector2=ui.get_viewport_rect().size
	layout.custom_minimum_size.x=minf(620.0,maxf(268.0,view.x-92.0))
	dialog.add_child(layout)
	var heading:=Sheet.row(layout,10)
	heading.add_child(Art.view(Art.logo(tag),Vector2(39,39)))
	Sheet.text(heading,name+" · Выигранные турниры",21,K.WHITE,true,-1)
	var count:="В архиве: %d"%titles.size()
	if rank_count>titles.size():count+=" из %d титулов рейтинга · старые выпуски не сохранились"%rank_count
	var summary:=Sheet.text(layout,count,14,K.MUTED,false,-1)
	summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	summary.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	var legend:=Sheet.text(layout,caption_count(counts,rank_count),14,K.INK,true,-1)
	legend.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	legend.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	var notice:=Sheet.text(layout,"",14,K.GOLD,true,-1)
	notice.hide()
	if titles.is_empty():
		var empty:=Sheet.text(layout,"В доступном архиве нет выигранных выпусков этой команды.",15,K.MUTED,false,-1)
		empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		empty.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	else:
		var scroll:=ScrollContainer.new()
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus=true
		scroll.custom_minimum_size.y=minf(minf(380.0,maxf(110.0,view.y-240.0)),titles.size()*52.0+2.0)
		layout.add_child(scroll)
		var rail:=Sheet.row(scroll,6,false)
		for i in titles.size():
			var row:Dictionary=titles[i]
			var label:=caption(row)
			var focus_name:="HLTVClubTitle_"+str(i)
			var choose:=func():_report.call_deferred(ui,dialog,origin,tag,row,focus_name,notice)
			var item:=Sheet.button(rail,label+"  ↗",choose,"Сетка и итоги: "+label,16)
			item.name=focus_name
			item.set_meta("edition_key",row.key)
			item.alignment=HORIZONTAL_ALIGNMENT_LEFT
			item.clip_text=true
			item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			item.custom_minimum_size.y=46
			item.add_theme_color_override("font_color",TINTS[_tier(str(row.tier))])
	var close:=_close.bind(ui,dialog,origin)
	dialog.confirmed.connect(close)
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	ui.add_child(dialog)
	dialog.popup_centered()
