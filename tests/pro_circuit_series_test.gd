extends SceneTree
# Two isolated engine series, no calendar skip or campaign simulation.
const Cups=preload("res://scripts/tournaments.gd")
const S=Cups.Schedule
const T=preload("res://scripts/life_activity_time.gd")
const UI=preload("res://scripts/tournament_ui.gd")

class Host extends Control:
	var page_scroll:ScrollContainer

func _initialize()->void:
	call_deferred("_run")

func _run()->void:
	var c:=Cups.Data.fresh_career()
	c.player_name="Circuit QA"
	c.world_seed=11072
	var first:=S.Circuit.anchor(183)
	c.day=first-1
	Cups.World.ensure_world(c,Callable(),false)
	var s:=Cups.state(c)
	s.pro_calendar={"first_anchor":first-14,"version":1}
	S.create(s,first-14,[])
	assert(s.next_start==first)
	c.day=first-3
	s.last_day=c.day
	var issued:=JSON.stringify(s.events)
	await Cups.advance(c,false)
	assert(JSON.stringify(s.events)==issued and S.upgraded(s))
	c.day=first-1
	s.last_day=first-2
	Cups.prepare_draw(c,c.day)
	assert(JSON.stringify(s.events)==issued)
	for old in s.events: old.finished=true
	Cups.prepare_draw(c,c.day)
	Cups.prepare_draw(c,c.day)
	assert(s.edition==2 and s.next_start>first)
	print("PASS: preserved legacy draw, one transition to GSL")
	assert(s.events.size()==3 and s.events[2].major)
	var e:Dictionary=s.events[2]
	var view:=UI._studio_entry(e,"T1","active",s,c.day)
	assert(view.series.size()==27 and view.slots==16)
	var studio:=preload("res://scripts/hltv_tournament_studio.gd").new()
	var parent:=Host.new()
	root.add_child(parent)
	parent.add_child(studio)
	studio.ui=parent
	studio.route=func(_action,_event,_match,_tag): pass
	studio._bracket(studio,view)
	assert(studio.find_children("Game_*","Button",true,false).size()==27)
	parent.free()
	print("PASS: live draw, 27 bracket buttons and Major")
	for x in s.events:
		for q in x.qualifiers:
			q.winner=q.a
			q.status="WALKOVER"
	S.Circuit.resolve(s.events)
	c.day=first
	var opening:Dictionary=S.bracket(s.events[0])[0]
	var result:=Cups._series(c,s.events[0],opening.a,opening.b,first,false,false,opening.best_of)
	assert(not result.forfeit and maxi(result.a_maps,result.b_maps)==2)
	print("PASS: synchronous BO3 maps=",result.maps.size())
	c.day=first+5
	var box:Dictionary=S.bracket(e).back()
	await Cups._clock_series(c,s,e,e.teams[0],e.teams[1],c.day,true,false,self,box)
	assert(s.pending_series.size()==1 and int(s.pending_series[0].target)==3)
	var at:=T.stamp(c.day,S.club_time(c,c.day))
	while not s.pending_series.is_empty():
		at=Cups.next_finish(c,at)
		assert(at!=T.NONE)
		await Cups.finish_due(c,at,self)
	var final:Dictionary=e.matches.back()
	assert(not final.forfeit and final.best_of==5 and maxi(final.a_maps,final.b_maps)==3)
	assert(s.pending_people.is_empty())
	print("PASS: clocked BO5 maps=",final.maps.size()," series=",final.a_maps,"-",final.b_maps)
	quit()
