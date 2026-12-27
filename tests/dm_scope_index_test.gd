extends SceneTree

const DM=preload("res://scripts/cybershoke.gd")
const Index=preload("res://scripts/dm_scope_index.gd")

func _initialize() -> void:
	call_deferred("_run")

func _check_tie_order() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=223015
	var prefix_us:=0
	var sort_us:=0
	var resolved:=0
	for size in [2,15,16,17,31,32,33,159,257,8001]:
		for mode in 5:
			var rows: Dictionary={}
			for i in size:
				var k:=rng.randi_range(0,8) if mode!=0 else 0
				var d:=rng.randi_range(0,4) if mode!=0 else 4
				var protected: bool=i%7==1 or (mode==4 and i<size-2)
				rows[str(i)]={"id":"you" if protected else str(i),"k":float(k),"d":float(d)}
			var book:={"record_scopes":rows}
			Index.weakest(book)
			# Replacing and recycling storage must preserve insertion order.
			rows["0"]={"id":"npc_0","k":0,"d":4}
			Index.changed(book,"0")
			rows.erase("1")
			Index.changed(book,"1")
			rows["new"]={"id":"npc_new","k":0,"d":4}
			Index.changed(book,"new")
			assert(Index.weakest(book).is_empty())
			var t:=Time.get_ticks_usec()
			var chosen: String=Index._lookup(book)._first_partition() if Engine.get_version_info().get("hash","")==Index.SORT_ENGINE_HASH else ""
			if chosen.is_empty():
				chosen=Index.sorted_weakest(book)
			else:
				resolved+=1
			prefix_us+=Time.get_ticks_usec()-t
			t=Time.get_ticks_usec()
			var expected: String=DM.Records._scope_prune_order(rows,1)[0]
			sort_us+=Time.get_ticks_usec()-t
			assert(chosen==expected and Index.sorted_weakest(book)==expected)
	if Engine.get_version_info().get("hash","")==Index.SORT_ENGINE_HASH: assert(resolved>=40)
	print("DM_TIES books=50 resolved=",resolved," full_sort_us=",sort_us," prefix_us=",prefix_us)

func _run() -> void:
	_check_tie_order()
	var book:=DM.state({})
	var rows: Dictionary=book.record_scopes
	for i in DM.RECORD_SCOPE_CAP:
		rows[str(i)]={"id":"you" if i==0 else "npc_"+str(i),"k":i,"d":0}
	var original:=book.duplicate(true)
	var c: Dictionary={"cybershoke":book}
	var reference: Dictionary={"cybershoke":original}
	var before:=0
	var after:=0
	var frontier: DM.ScopePruneFrontier
	for i in 180:
		if i%DM.CAPACITY==0:
			frontier=DM.ScopePruneFrontier.new()
			frontier.reuse_index=false
		var p:={"id":"probe_"+str(i),"name":"QA","elo":650,"weapon":"AK-47","sample_minutes":15,"sample_density":120,"sample_k":40+i,"sample_d":4,"sample_hs":1,"sample_opposition":0}
		var t:=Time.get_ticks_usec()
		DM._score(reference,p,0,15,original,frontier)
		before+=Time.get_ticks_usec()-t
		t=Time.get_ticks_usec()
		DM._score(c,p,0,15,book)
		after+=Time.get_ticks_usec()-t
		if i%60==59:
			assert(var_to_bytes(book)==var_to_bytes(original))
			print("DM_INDEX windows=",i+1," before_us=",before," after_us=",after)
	assert(rows.has("0"))
	# Update the minimum in place, remove and reinsert, then force an
	# exact tie. The protected player must never enter the candidate set.
	var key:=Index.weakest(book)
	assert(not key.is_empty())
	rows[key]={"id":"npc_probe","k":9999.0,"d":0.0}
	Index.changed(book,key)
	var next:=Index.weakest(book)
	assert(next!=key and next!="")
	rows[key]=rows[next].duplicate()
	Index.changed(book,key)
	assert(Index.weakest(book)=="")
	var expected:=rows.duplicate()
	for k in DM._scope_prune_reference(expected,expected.keys()):
		if expected[k].id!="you":
			expected.erase(k)
			break
	DM._prune_records(book,1)
	assert(rows==expected)
	var arena:=DM.record_book(book,true,true)
	arena.record_scopes={"x":{"id":"you","k":0},"y":{"k":5.0},"z":{"k":6}}
	assert(Index.weakest(arena)=="y")
	var other:=book.duplicate(true)
	other.record_scopes={"a":{"k":1},"b":{"k":2}}
	assert(Index.weakest(other)=="a")
	other.record_scopes={"c":{"k":2},"d":{"k":1}}
	assert(Index.weakest(other)=="d")
	other.record_scopes={"bad":{"k":"1"}}
	assert(Index.weakest(other)=="")
	# All equal, multiple protected records, replacements in place and
	# reinsertions at the end must use the exact same unstable permutation.
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	for size in [2,15,16,17,65,257,8001]:
		var tied: Dictionary={}
		var probe:={"record_scopes":tied}
		for i in size:
			tied[str(i)]={"id":"you" if i%7==0 else "npc","k":0,"d":0}
		for pass_index in 4:
			var winner:=""
			for key_id in DM._scope_prune_reference(tied,tied.keys()):
				if tied[key_id].id!="you":
					winner=key_id
					break
			var unique:=Index.weakest(probe)
			assert((Index.sorted_weakest(probe) if unique.is_empty() else unique)==winner)
			for i in size:
				var id:=str(i)
				if i%13==0:
					tied.erase(id)
					Index.changed(probe,id)
				tied[id]={"id":"you" if i%7==0 else "npc","k":rng.randi_range(0,3),"d":float(rng.randi_range(0,3))}
				Index.changed(probe,id)
	Index.clear()
	assert(Index.weakest(arena)=="y")
	Index.clear()
	print("PASS DM index, original order, ties, updates, protected rows, separate books, legacy fallback")
	quit()
