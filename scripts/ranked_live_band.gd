extends RefCounted

# A bounded, read-only view of the current non-controller LIVE queue. The
# dispatcher discards it on a yield, refusal or roster replacement. It is
# never a source of arrivals or teams and never enters a save or a worker.
const Policy = preload("res://scripts/ranked_search_policy.gd")
const Batch=preload("res://scripts/simulation_batches.gd")
const MIN_QUEUE := 20
const MAX_QUEUE := 512

class AnchorIndex:
	var source: Array
	var remaining: Array
	var entries: Dictionary
	var stamp: int
	var ids := PackedStringArray()
	var by_id := {}
	var bands := PackedInt32Array()
	var by_rating := {}
	var ratings := PackedInt32Array()
	var prefix := PackedInt32Array()
	var neighbours:=PackedFloat64Array()
	# Original slots already removed from the current ordered queue. This
	# index is never retained past a yield or an invitation refusal.
	var retired: Array[int]=[]
	var physical:=true

	# A solo queue with unique physical accounts can delete ten slots
	# directly. Keep source intact for distance ordering. Resolve every
	# position before touching survivors and decline any ambiguous claim.
	func survivors(selected: Array, rows: Array) -> Variant:
		if not physical or not is_same(remaining,rows) or rows.size()+retired.size()!=source.size(): return null
		var slots: Array[int]=[]
		for p in selected:
			var slot:=int(by_id.get(p.id,-1))
			if slot<0 or slot in slots or not is_same(source[slot],p): return null
			var pos:=slot-retired.bsearch(slot)
			if pos<0 or pos>=rows.size() or not is_same(rows[pos],p): return null
			slots.append(slot)
		slots.sort()
		var result:=rows.duplicate()
		for i in range(slots.size()-1,-1,-1):
			var slot:=slots[i]
			var preceding:=retired.bsearch(slot)
			result.remove_at(slot-preceding)
			retired.insert(preceding,slot)
		return result

	func covers(rows: Array, current: Dictionary, now: int, anchor: Dictionary) -> bool:
		if now!=stamp or not is_same(rows,remaining) or not is_same(current,entries): return false
		var slot:=int(by_id.get(anchor.get("id"),-1))
		return slot>=0 and is_same(source[slot],anchor)

	# Only constructed for idle queues without explicit parties or paid
	# pairs. The native list is ordered by distance and already filtered by
	# each neighbour's own radius. Consumed slots can only lower this bound.
	func too_few(search: Dictionary,rows: Array,current: Dictionary,now: int) -> bool:
		if neighbours.is_empty() or search.fixed.size()!=1: return false
		var anchor: Dictionary=search.fixed[0]
		if anchor.id=="you" or not covers(rows,current,now,anchor): return false
		var base:=source.size()+int(by_id[anchor.id])
		var ninth:=int(neighbours[base])+8
		if ninth>=int(neighbours[base+1]): return true
		var radius:=Policy.radius_at(float(anchor.elo),int(search.since),now)
		return absi(int(source[int(neighbours[ninth])].elo)-int(anchor.elo))>radius

	# Only for the dispatcher's synchronous filter after Queue.consume.
	# Every removed account must be explained by this invitation. A rare
	# substitution can come from outside the index. Extra removed aliases
	# invalidate the view. Prefix counts remain conservative upper bounds.
	func consume(selected: Array, survivors: Array, current: Dictionary) -> bool:
		if not is_same(current,entries): return false
		var removed:=0
		for row in selected:
			var id: String=row["id"]
			var slot:=int(by_id.get(id,-1))
			if slot<0: continue
			if not is_same(source[slot],row): return false
			by_id.erase(id)
			bands[slot]=-1
			removed+=1
		if remaining.size()-removed!=survivors.size(): return false
		remaining=survivors
		return true

	func _append_band(out: Array, slots: Array, gap: int, skip: int) -> void:
		for slot: int in slots:
			if slot!=skip and bands[slot]>=gap: out.append(source[slot])

	# Equal-distance ratings on either side of the anchor are ordered by
	# the full account ID, not by Elo sign, insertion order or owner ID.
	func _merge_bands(out: Array, a: Array, b: Array, gap: int, skip: int) -> void:
		var i:=0
		var j:=0
		while i<a.size() or j<b.size():
			var slot: int
			if j==b.size() or (i<a.size() and ids[a[i]]<ids[b[j]]):
				slot=a[i]
				i+=1
			else:
				slot=b[j]
				j+=1
			if slot!=skip and bands[slot]>=gap: out.append(source[slot])

	func pool(anchor: Dictionary, radius: int, need: int) -> Array:
		var out: Array=[]
		if radius<0: return out
		var center:=int(anchor["elo"])
		var skip:=int(by_id[anchor["id"]])
		if not neighbours.is_empty():
			var base:=source.size()+skip
			var first_slot:=int(neighbours[base])
			var end_slot:=int(neighbours[base+1])
			if end_slot-first_slot<need: return out
			for i in range(first_slot,end_slot):
				var slot:=int(neighbours[i])
				if absi(int(source[slot].elo)-center)>radius: break
				if bands[slot]>=0: out.append(source[slot])
			return out
		if ratings.is_empty(): return out
		var first:=ratings.bsearch(center-radius)
		var stop:=ratings.bsearch(center+radius,false)
		# Every viable member must lie inside the anchor's own band, even
		# before intersecting with each entrant's private waiting radius.
		if prefix[stop]-prefix[first]-int(bands[skip]>=0)<need: return out
		var right:=ratings.bsearch(center)
		var left:=right-1
		while left>=first or right<stop:
			var dl:=center-ratings[left] if left>=first else 2147483647
			var dr:=ratings[right]-center if right<stop else 2147483647
			if dl<dr:
				_append_band(out,by_rating[ratings[left]],dl,skip)
				left-=1
			elif dr<dl:
				_append_band(out,by_rating[ratings[right]],dr,skip)
				right+=1
			else:
				_merge_bands(out,by_rating[ratings[left]],by_rating[ratings[right]],dl,skip)
				left-=1
				right+=1
		return out

# Canonical integral ratings and unique presented IDs make (distance, ID)
# a total order. Anything outside that contract, including damaged imported
# rows, stays on the original predicate and original sorting implementation.
static func prepare(rows: Array, entries: Dictionary, now: int, owner_of: Callable) -> AnchorIndex:
	if rows.size()<MIN_QUEUE or rows.size()>MAX_QUEUE: return null
	var index:=AnchorIndex.new()
	index.source=rows
	index.remaining=rows
	index.entries=entries
	index.stamp=now
	index.ids.resize(rows.size())
	index.bands.resize(rows.size())
	if Batch.enabled and Batch.clock_batches and rows.size()<=256:
		var order:=Batch.run(rows,[Batch.NEIGHBOURS,entries,now])
		if order.size()>=2*rows.size()+1 and order[2*rows.size()]==order.size():
			index.neighbours=order
			for i in rows.size():
				index.bands[i]=int(order[i])
				index.by_id[rows[i].id]=i
				if rows[i].id.begins_with("npc_alt_"): index.physical=false
			return index
	index.bands.fill(-1)
	for i in range(rows.size()):
		var p: Variant=rows[i]
		if not p is Dictionary: return null
		var id: Variant=p.get("id")
		var elo: Variant=p.get("elo")
		if not id is String or id.is_empty() or index.by_id.has(id): return null
		if not (elo is int or elo is float) or not is_finite(float(elo)) or absf(float(elo))>10000000 or float(elo)!=floorf(float(elo)): return null
		if id.begins_with("npc_alt_"): index.physical=false
		index.ids[i]=id
		index.by_id[id]=i
		var owner: String=owner_of.call(id) if id.begins_with("npc_alt_") else id
		var ticket: Variant=entries.get(owner)
		if ticket==null and not entries.has(owner): continue
		if not ticket is Dictionary: return null
		if ticket.is_empty() or now>=int(ticket.get("until",0)): continue
		var band:=Policy.radius_at(float(elo),int(ticket.get("since",now)),now)
		if band<0: continue
		index.bands[i]=band
		var rating:=int(elo)
		if not index.by_rating.has(rating): index.by_rating[rating]=[]
		index.by_rating[rating].append(i)
	index.ratings=PackedInt32Array(index.by_rating.keys())
	index.ratings.sort()
	var total:=0
	index.prefix.append(0)
	for rating in index.ratings:
		var slots: Array=index.by_rating[rating]
		if slots.size()>1: slots.sort_custom(func(a: int,b: int) -> bool: return index.ids[a]<index.ids[b])
		total+=slots.size()
		index.prefix.append(total)
	return index
