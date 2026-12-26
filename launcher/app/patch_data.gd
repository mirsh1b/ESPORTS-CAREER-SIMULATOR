extends RefCounted

const BLOCK := 1048576
const MAX_CHUNKS := 10000

static func digest(data: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish().hex_encode()

static func valid(chunks: Variant, size: int) -> bool:
	if not chunks is Array or chunks.is_empty() or chunks.size()>MAX_CHUNKS: return false
	# Check all 64 characters in native code. A valid digest produces no
	# match object, and each worker owns its own matcher for the whole index.
	var non_hex := RegEx.create_from_string("[^0-9a-f]")
	var total := 0
	for entry in chunks:
		if not entry is Array or entry.size()!=2: return false
		var length = entry[0]
		if not (length is int or length is float) or not is_finite(float(length)) or float(length)!=floor(float(length)) or length<1 or length>BLOCK: return false
		var hash: Variant = entry[1]
		if not hash is String or hash.length()!=64 or non_hex.search(hash)!=null: return false
		total+=int(length)
		if total>size: return false
	return total==size

# Same format-4 resource boundaries as the publisher. This also indexes old
# installations that predate incremental updates. Unknown packs use a fixed
# block fallback, so the unchanged engine can still be reused safely.
static func spans(input: FileAccess) -> Array:
	var size := input.get_length()
	var cuts := {0:true,size:true}
	if size>=52:
		input.seek(size-12)
		var pack_size := input.get_64()
		var start := size-12-pack_size
		if start>0 and pack_size>=44 and input.get_buffer(4).get_string_from_ascii()=="GDPC":
			input.seek(start)
			var magic := input.get_buffer(4).get_string_from_ascii()
			var version := input.get_32()
			input.seek(start+20)
			var flags := input.get_32()
			var base := input.get_64()
			var directory := input.get_64()
			if magic=="GDPC" and version==4 and (flags&1)==0 and base>=40 and base<=directory and directory<pack_size-4:
				var resource_cuts := {start:true,start+base:true,start+directory:true,size-12:true}
				input.seek(start+directory)
				var count := input.get_32()
				var good := count<=MAX_CHUNKS
				for i in range(count if good else 0):
					if input.get_position()+4>size-12:
						good=false
						break
					var name_length := input.get_32()
					if name_length<1 or name_length>16384 or input.get_position()+name_length+36>size-12:
						good=false
						break
					input.seek(input.get_position()+name_length)
					var offset := input.get_64()
					var length := input.get_64()
					input.seek(input.get_position()+20)
					if offset>directory-base or length>directory-base-offset:
						good=false
						break
					resource_cuts[start+base+offset]=true
				if good: cuts.merge(resource_cuts,true)
	var ordered := cuts.keys()
	ordered.sort()
	var result: Array = []
	for i in range(ordered.size()-1):
		var first := int(ordered[i])
		var end := int(ordered[i+1])
		for offset in range(first,end,BLOCK):
			result.append([offset,mini(BLOCK,end-offset)])
	return result

static func read_at(input: FileAccess, offset: int, length: int) -> PackedByteArray:
	input.seek(offset)
	return input.get_buffer(length)

static func source_map(input: FileAccess, chunks: Variant) -> Dictionary:
	var lookup := {}
	if valid(chunks,input.get_length()):
		var offset := 0
		for item in chunks:
			var length := int(item[0])
			lookup[str(item[1])]=[offset,length]
			offset+=length
	else:
		for span in spans(input):
			var data := read_at(input,span[0],span[1])
			if data.size()==int(span[1]): lookup[digest(data)]=span
	return lookup

# Runs on a private worker. Only staging is written; the installed EXE is
# opened read-only. Verify each reused chunk (even if its manifest is trusted).
# Previously staged chunks are checked again after interruption or restart.
static func prepare(old_path: String, old_chunks: Variant, stage: String, chunks: Array, size: int) -> Dictionary:
	if not valid(chunks,size): return {"error":"Invalid patch index"}
	var old := FileAccess.open(old_path,FileAccess.READ)
	var lookup := source_map(old,old_chunks) if old!=null else {}
	var output := FileAccess.open(stage,FileAccess.READ_WRITE) if FileAccess.file_exists(stage) else null
	var resumed := output!=null and output.get_length()==size
	if not resumed:
		if output!=null: output.close()
		output=FileAccess.open(stage,FileAccess.WRITE_READ)
		if output==null or output.resize(size)!=OK: return {"error":"Cannot allocate staging file"}
	var missing: Array = []
	var offset := 0
	var bytes := 0
	var reused := 0
	var resumed_bytes := 0
	for item in chunks:
		var length := int(item[0])
		var hash := str(item[1])
		var good := false
		if resumed:
			var saved := read_at(output,offset,length)
			if saved.size()==length and digest(saved)==hash:
				good=true
				resumed_bytes+=length
		if not good and old!=null and lookup.has(hash):
			var span: Array=lookup[hash]
			if int(span[1])==length:
				var data := read_at(old,int(span[0]),length)
				if data.size()==length and digest(data)==hash:
					output.seek(offset)
					output.store_buffer(data)
					if output.get_error()!=OK: return {"error":"Cannot write staging file"}
					good=true
					reused+=length
		if not good:
			# Group adjacent missing chunks, but never download unrelated bytes.
			if missing.is_empty() or int(missing.back()["last"])+1!=offset or int(missing.back()["size"])+length>8*BLOCK:
				missing.append({"first":offset,"last":offset-1,"size":0,"chunks":[]})
			var job: Dictionary=missing.back()
			job["last"]=offset+length-1
			job["size"]=int(job["size"])+length
			job["chunks"].append([length,hash])
			bytes+=length
		offset+=length
	output.flush()
	if output.get_error()!=OK: return {"error":"Cannot flush staging file"}
	output.close()
	if old!=null: old.close()
	return {"missing":missing,"bytes":bytes,"reused":reused,"resumed":resumed_bytes}

static func apply_range(stage: String, path: String, job: Dictionary) -> bool:
	var input := FileAccess.open(path,FileAccess.READ)
	if input==null or input.get_length()!=int(job["size"]): return false
	var data := input.get_buffer(int(job["size"]))
	input.close()
	if data.size()!=int(job["size"]): return false
	var offset := 0
	for item in job["chunks"]:
		var length := int(item[0])
		if digest(data.slice(offset,offset+length))!=str(item[1]): return false
		offset+=length
	if offset!=data.size(): return false
	var output := FileAccess.open(stage,FileAccess.READ_WRITE)
	if output==null or int(job["first"])+data.size()>output.get_length(): return false
	output.seek(int(job["first"]))
	output.store_buffer(data)
	output.flush()
	var ok := output.get_error()==OK
	output.close()
	return ok
