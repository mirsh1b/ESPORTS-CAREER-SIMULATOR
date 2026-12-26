extends SceneTree

# Fixed packets only, no calendar advancement, no simulated matches.
const Batch=preload("res://scripts/simulation_batches.gd")
const Policy=preload("res://scripts/ranked_search_policy.gd")

func _initialize() -> void: call_deferred("_run")

func _reference(rows: Array,entries: Dictionary,now: int) -> PackedFloat64Array:
	var n:=rows.size()
	var radii:=PackedInt32Array()
	var out:=PackedFloat64Array()
	out.resize(2*n+1)
	for row in rows:
		var ticket: Dictionary=entries.get(row.id,{})
		radii.append(Policy.radius_at(row.elo,ticket.since,now) if not ticket.is_empty() and ticket.until>now else -1)
	for i in n:
		out[i]=radii[i]
		out[n+i]=out.size()
		var center: int=rows[i].elo
		var slots: Array=[]
		for j in n:
			if j!=i and abs(int(rows[j].elo)-center)<=radii[j]: slots.append(j)
		slots.sort_custom(func(a,b):
			var da:=absi(int(rows[a].elo)-center)
			var db:=absi(int(rows[b].elo)-center)
			return da<db if da!=db else str(rows[a].id)<str(rows[b].id))
		for slot in slots: out.append(slot)
	out[2*n]=out.size()
	return out

func _run() -> void:
	if not Batch.available:
		print("PASS NEIGHBOURS packet regression: native module absent (no native result)")
		quit()
		return
	var rng:=RandomNumberGenerator.new()
	rng.seed=123456
	var digest:=HashingContext.new()
	assert(digest.start(HashingContext.HASH_SHA256)==OK)
	var counts:=0
	for mode in 5:
		for n in [2,20,80,128,256]:
			var rows:Array=[]
			var entries:Dictionary={}
			var now:=1230 if mode<3 else 1380
			for i in n:
				var id: String=("npc_%04d"%i if i%7 else "玩家é_%04d"%i)
				var elo:=600+rng.randi_range(0,49)*50
				if mode==0 and i==0: elo=-10000000
				if mode==0 and i==n-1: elo=10000000
				rows.append({"id":id,"elo":elo})
				if mode==1 or i%11==0: continue # all absent, or sparse
				var wait:=rng.randi_range(3,14) if mode<3 else rng.randi_range(3,59)
				if mode==2 and i%3==0: wait=20 # mixed stage and ties
				if mode==4: wait=2 # all radii negative, including overnight
				entries[id]={"since":now-wait,"until":now+1 if i%5 else now}
			var bytes:=var_to_bytes([rows,entries])
			var rng_before:=rng.state
			var expected:=_reference(rows,entries,now)
			var actual:=Batch.run(rows,[Batch.NEIGHBOURS,entries,now])
			assert(actual==expected and var_to_bytes(actual)==var_to_bytes(expected),"packet mismatch mode=%d n=%d"%[mode,n])
			assert(var_to_bytes([rows,entries])==bytes and rng.state==rng_before)
			digest.update(actual.to_byte_array())
			counts+=1
		print("NEIGHBOURS stage=",mode," packets=",counts)
	# Malformed identities, ratings and tickets still reject the native batch.
	var normal: Array=[{"id":"npc_0001","elo":1400},{"id":"npc_0002","elo":1500}]
	for bad in [{"id":"npc_0001","elo":1500},{"id":"npc_alt_0001_1","elo":1500},{"id":"npc_0002","elo":1500.5}]:
		assert(Batch.run([normal[0],bad],[Batch.NEIGHBOURS,{},600]).is_empty())
	assert(Batch.run(normal,[Batch.NEIGHBOURS,{"npc_0001":{}},600]).is_empty())
	print("PASS NEIGHBOURS packet regression: ",counts," exact packets sha256=",digest.finish().hex_encode()," no state/RNG changes")
	quit()
