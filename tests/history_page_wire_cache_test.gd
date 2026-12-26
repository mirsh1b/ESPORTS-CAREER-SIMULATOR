extends SceneTree
# Fixed profile rows only. No career progression, match generation or saves in use.
const Pages=preload("res://scripts/npc_history_pages.gd")
const Rows=preload("res://scripts/career_row_codec.gd")
const Snapshot=preload("res://scripts/profile_history_snapshot.gd")

func _initialize() -> void: _run.call_deferred()

func _page(offset: int,growth: bool,early: bool=false) -> Dictionary:
	var input: Array=[]
	for i in 128:
		var day:=offset+i+1
		if growth:
			var aim:=55.123456789012345+i*0.000123456789
			input.append({"day":day,"ovr":aim,"age":23,"potential":70.0,"consistency":52.25,"age_ceiling":32,"peak_age":24,"peak_ovr":aim,"training_sessions":i,"training_pace":1.0,"pro_game_xp":i*0.000123,"attributes":{"aim":aim,"reaction":63.123456789},"maps":{"MIRAGE":aim,"NUKE":51.5}})
		else:
			var row:={"day":day,"action":"MATCH" if i%2 else "REST","form":60+i%11,"fatigue":10+i%6,"confidence":70+i%9}
			if not early: row["strain"]=i%8
			input.append(row)
	return Pages._pack(input,input.size(),growth)

func _profile(id: String) -> Dictionary:
	var growth:Array=[_page(0,true),_page(128,true)]
	var form:Array=[_page(0,false,true),_page(128,false)]
	growth.make_read_only()
	form.make_read_only()
	return {"id":id,"elo":1000,"development":{"history_v1":[{"day":257,"aim":0.123456789012345}],Pages.FIELD:growth},"condition":{"history":[{"day":257,"form":55.0}],Pages.FIELD:form}}

func _snapshot(roster: Snapshot.Roster,p: Dictionary) -> Dictionary:
	return Snapshot.capture(roster,[p],false)[0]

func _encode(p: Dictionary,before: Rows.GrowthIndex=null) -> Rows.GrowthIndex:
	var next:=Rows.GrowthIndex.new()
	var ref:=Rows.encode(Rows.PLAYERS,p)
	var actual:=Rows.encode(Rows.PLAYERS,p,before,next)
	assert(ref==actual,"the complete row's exact wire bytes must match")
	assert(next.page_cache!=null and next.page_cache.bytes<=Pages.WireCache.LIMIT_BYTES and next.page_cache.entries.size()<=Pages.WireCache.LIMIT_PAGES)
	return next

func _run() -> void:
	var p:=_profile("npc_cache")
	var roster:=Snapshot.Roster.new()
	var original:=_snapshot(roster,p)
	var prior:=_encode(original)
	assert(prior.page_cache.hits==0 and prior.page_cache.entries.size()>=2)
	p.elo+=1
	var second:=_snapshot(roster,p)
	var next:=_encode(second,prior)
	assert(next.page_cache.hits==prior.page_cache.entries.size(),"same pages should hit even when another profile field changes")
	# PackedArray alias from read-only Dictionary really is mutable. A
	# deep-owned snapshot must stay unchanged, and the next proof must miss.
	var before: PackedFloat64Array=original.development[Pages.FIELD][0].attributes.aim.duplicate()
	var alias: PackedFloat64Array=p.development[Pages.FIELD][0].attributes.aim
	alias[1]+=0.01
	assert(original.development[Pages.FIELD][0].attributes.aim==before)
	var dirty:=_snapshot(roster,p)
	var replaced:=_encode(dirty,next)
	assert(replaced.page_cache.hits==next.page_cache.entries.size()-1,"packed-array alias edit invalidates the wire entry")
	# Late correction/renewal, unknown owner, changed page order and malformed
	# mutable pages never inherit an encoded result from another data version.
	var foreign:=_profile("npc_other")
	var moved:=_encode(_snapshot(roster,foreign),replaced)
	assert(moved.page_cache.hits==0)
	var reversed:Array=p.development[Pages.FIELD].duplicate()
	reversed.reverse()
	reversed.make_read_only()
	p.development[Pages.FIELD]=reversed
	var reordered:=_encode(_snapshot(roster,p),replaced)
	assert(reordered.page_cache.hits<replaced.page_cache.entries.size())
	var frame: Dictionary=p.condition[Pages.FIELD][0].duplicate(true)
	var direct_cache:=Pages.WireCache.new()
	direct_cache.owner=p.id
	var reference: Variant=Pages._form_wire(frame)
	assert(JSON.stringify(Pages._cached_wire(frame,false,0,reordered.page_cache,direct_cache),"",true,true)==JSON.stringify(reference,"",true,true))
	assert(direct_cache.entries.is_empty())
	# Mutable current history must not be shared with the writer snapshot.
	p.development.history_v1[0].aim=99.0
	assert(original.development.history_v1[0].aim!=99.0)
	print("PASS history page wire cache exact row bytes, packed-array alias, owner, reorder, mutable fallback, bound; hits=",next.page_cache.hits," dirty_hits=",replaced.page_cache.hits)
	quit()
