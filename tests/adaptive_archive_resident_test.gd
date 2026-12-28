extends SceneTree
# File-only synthetic coverage. No real career, calendar or matches. The
# optional native phase constructs one section exactly on the size boundary.
const Native=preload("res://scripts/career_native_archive_read.gd")
const Cold=preload("res://scripts/cold_match_archive.gd")
const Codec=preload("res://scripts/career_save_codec.gd")
const Stream=preload("res://scripts/career_checkpoint_stream.gd")
const F=Native.FIELD
const C=Native.COLD
var checks:=0
var failures:=0
var original_bytes:=0

func check(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL adaptive archive: ",reason)

func _initialize() -> void:
	call_deferred("_run")

func records(id: String,pad: String) -> Dictionary:
	return {id:{"card":{"day":3,"map":"猫 / Мираж","our_score":13,"enemy_score":9,"scoreboard":[{"kills":19,"deaths":4,"rating":1.375}]},"identity":{"private_uid":"Игра 🦊","pad":pad},"dialogue":[[1,2,3,"é"]]}}

func page(id: String,pad: String) -> Dictionary:
	var raw:=JSON.stringify(records(id,pad),"",true,true).to_utf8_buffer()
	return {"bytes":float(raw.size()),"digest":Codec._raw_digest(raw),"zstd":Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_ZSTD))}

func career() -> Dictionary:
	return {"player_name":"Архив","elo":675.0,"day":3.0,F:{"maps":{},C:{"version":1.0,"index":{"m":"p"},"pages":{"p":page("m","")}}}}

func writer_contract() -> void:
	var archive:={"maps":{},"identity_by_match":{},"dialogue_by_match":{}}
	var live:={"player_name":"Архив","elo":675,"day":3,F:archive}
	for i in Stream.LARGE_ROWS:
		var id:=str(i+1)
		var entry: Dictionary=records(id,id.sha256_text())[id]
		archive.maps[id]=entry.card
		archive.identity_by_match[id]=entry.identity
		archive.dialogue_by_match[id]=entry.dialogue
	Cold.archive_unreferenced(archive,{})
	var state:=Cold.live_state(live)
	var old:=Cold.snapshot(live)
	var pid: String=state.index["1"]
	var plain: Dictionary=Cold.prepare_for_write(live).career
	var small: Dictionary=Cold.prepare_for_write(live,Stream.LARGE_ROWS+1).career
	check(not Cold.has_runtime_pages(plain) and not Cold.has_runtime_pages(small),"portable and below-threshold writers")
	var prepared:=Cold.prepare_for_write(live,Stream.LARGE_ROWS)
	var candidate: Dictionary=prepared.career
	check(Cold.has_runtime_pages(candidate)==Native.resident_allowed(),"new page follows runtime policy")
	if Native.resident_allowed():
		var body: Variant=Cold.live_state(candidate).pages[pid].zstd
		var original: String=Cold.live_state(plain).pages[pid].zstd
		check(body is Native.ResidentBody and body.size()==Marshalls.base64_to_raw(original).size(),"new page retains only compressed bytes")
	check(not Cold.has_runtime_pages(live) and old.pages[pid].has("records"),"no compaction before acknowledgement")
	check(var_to_bytes(Cold.portable_for_fallback(candidate))==var_to_bytes(plain),"exact new page bodies")
	var path:=ProjectSettings.globalize_path("user://new_archive_%d"%Time.get_ticks_usec())
	var checkpoint:=Stream.new().write_checkpoint(path,candidate)
	check(not checkpoint.is_empty() and Codec.verify_digest(path,checkpoint.digest),"published page digest")
	check(Codec.read_text(path)==JSON.stringify(plain,"",true,true),"portable bytes after write")
	Cold.apply_compaction(state,prepared.replacements)
	check(is_same(state.pages[pid],checkpoint.page_sources[pid]) and old.pages[pid].has("records"),"shared committed pages, detached prior snapshot")
	check(Cold.record_for(archive,"1")==Cold.record_for(plain[F],"1"),"private proof and dialogue preserved")
	var repeated:=Stream.new().write_checkpoint(path+".next",live,path,checkpoint,{},true)
	check(repeated.get("unchanged",false) and repeated.get("reused_pages",0)==state.pages.size(),"all committed pages reused")
	Cold.clear_cache()
	DirAccess.remove_absolute(path)
	print("ADAPTIVE PHASE new pages complete checks=",checks," failures=",failures)

func portable_contract() -> void:
	var stock:=career()
	var candidate:=stock.duplicate(true)
	var p: Dictionary=candidate[F][C]["pages"]["p"]
	p["zstd"]=Native.ResidentBody.new(p["zstd"].to_ascii_buffer())
	check(Cold.is_resident_page(p) and not Cold.is_disk_page(p),"in-memory bytes only, no locator")
	check(var_to_bytes(Cold.materialize_page(p))==var_to_bytes(stock[F][C]["pages"]["p"]),"portable key order/numeric types/body text")
	check(Stream.fallback_json(candidate)==Stream.fallback_json(stock),"monolithic fallback never stringifies a runtime object")
	check(Cold.has_runtime_pages(candidate) and not Cold.has_disk_pages(candidate),"portable RAM lifetime")
	check(not Cold.is_resident_page({"zstd":[75,76,85,118]}),"cannot forge a runtime body with a JSON array")
	var ordinary:=Cold.record_for(stock[F],"m")
	check(not ordinary.is_empty() and var_to_bytes(Cold.record_for(candidate[F],"m"))==var_to_bytes(ordinary),"history including private evidence/ordered types")
	var card:=Cold.card(candidate[F],"m")
	check(not card.has("identity") and card.get("map")=="猫 / Мираж","public scoreboard excludes evidence")
	card["map"]="другое"
	check(Cold.card(candidate[F],"m").get("map")=="猫 / Мираж","detached public result")
	var good: String=p["digest"]
	p["digest"]="0".repeat(64)
	check(Cold.card(candidate[F],"m").is_empty(),"underlying page digest still checked on access")
	p["digest"]=good
	var snap:=Cold.snapshot(candidate)
	check(p.is_read_only() and is_same(snap["pages"]["p"],p),"only sealed page may be shared")
	var base:=ProjectSettings.globalize_path("user://adaptive_archive_%d"%Time.get_ticks_usec())
	for tables in [false,true]:
		if tables:
			var roster: Array=[]
			for i in 128: roster.append({"id":"n%d"%i})
			for c in [stock,candidate]:
				c["faceit_players"]=roster
				c["identity_knowledge_v1"]={}
		var name:=base+("3" if tables else "2")
		var one:=Stream.new().write_checkpoint(name,stock)
		var two:=Stream.new().write_checkpoint(name+".b",candidate)
		check(not one.is_empty() and one.get("digest")==two.get("digest"),"unchanged logical framed bytes")
		check(FileAccess.get_sha256(name)==FileAccess.get_sha256(name+".b"),"unchanged physical "+("NRZ3" if tables else "NRZ2"))
		var wire:=Codec.read_dictionary(name+".b")
		check(wire[F][C]["pages"]["p"]["zstd"] is String and wire[F][C]["pages"]["p"]["zstd"]==stock[F][C]["pages"]["p"]["zstd"],"ordinary read_dictionary exposes original string")
		check(JSON.parse_string(Codec.read_text(name+".b"))==wire,"legacy read_text remains portable")
		check(not Cold.has_runtime_pages(Codec.read_dictionary_with_file_digest(name+".b")["data"]),"generic digest reader stays portable")
		check(not Cold.has_runtime_pages(Codec.read_dictionary_with_file_digest(name+".b",Callable(),Callable(),Callable(),true)["data"]),"small full game restore stays stock")
		for path in [name,name+".b"]: DirAccess.remove_absolute(path)
	Cold.clear_cache()
	print("ADAPTIVE PHASE portable complete checks=",checks," failures=",failures)

func build_packet(pages: Dictionary,index: Dictionary) -> Dictionary:
	var wire: PackedByteArray='{"profile_match_archive":{"early":"日本 🦊","cold_match_archive_v1":{"version":'.to_utf8_buffer()
	var version_at:=wire.size()
	wire.append_array(('1,"index":'+JSON.stringify(index,"",false,true)+',"pages":{').to_utf8_buffer())
	var body_at:=-1
	var ref_at:=-1
	for id in pages:
		if body_at>=0: wire.append(44)
		wire.append_array((JSON.stringify(id)+":").to_ascii_buffer())
		var text:=JSON.stringify(pages[id],"",false,true)
		if body_at<0: body_at=wire.size()+text.find("KLUv/")
		wire.append_array(text.to_ascii_buffer())
	wire.append_array('}},"late":[1.125,"Игра"]}}'.to_utf8_buffer())
	var spaces:=PackedByteArray()
	if wire.size()<Native.RESIDENT_SECTION_MIN:
		spaces.resize(Native.RESIDENT_SECTION_MIN-wire.size())
		spaces.fill(32)
		wire.append_array(spaces)
	# Locate just the first known index reference; no whole-source Unicode conversion.
	var prefix:=wire.slice(version_at,version_at+80).get_string_from_ascii()
	ref_at=version_at+prefix.find('"p0"')+1
	return {"wire":wire,"version_at":version_at,"body_at":body_at,"ref_at":ref_at}

func native_contract() -> void:
	check(Native.resident_enabled(),"current verified native V3 capability is required")
	if not Native.resident_enabled(): return
	var noise:=PackedByteArray()
	noise.resize(768*1024)
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	for at in range(0,noise.size(),4): noise.encode_u32(at,rng.randi())
	var pad:=Marshalls.raw_to_base64(noise)
	var pages: Dictionary={}
	var index: Dictionary={}
	while original_bytes<Native.RESIDENT_BODY_MIN:
		var n:=pages.size()
		var id:="m%d"%n
		var pid:="p%d"%n
		var p:=page(id,pad)
		original_bytes+=p["zstd"].length()
		index[id]=pid
		pages[pid]=p
	var fixture:=build_packet(pages,index)
	var wire: PackedByteArray=fixture["wire"]
	check(wire.size()==Native.RESIDENT_SECTION_MIN,"boundary fixture has exact byte size")
	check(Native.try_resident(wire.slice(0,wire.size()-1)).is_empty(),"32 MiB minus one stays stock")
	var got:=Native.try_resident(wire)
	check(not got.is_empty(),"exact 32 MiB and real packed data accepted")
	if got.is_empty(): return
	check(got[F]["early"]=="日本 🦊" and got[F]["late"]==[1.125,"Игра"],"ordinary Unicode before and after untouched")
	var total:=0
	for k in pages:
		var live: Dictionary=got[F][C]["pages"][k]
		check(Cold.is_resident_page(live),"actual ASCII resident body")
		check(var_to_bytes(Cold.materialize_page(live))==var_to_bytes(pages[k]),"original string, fields, order, number type")
		total+=live["zstd"].size()
	check(original_bytes==total,"all original ASCII stored at one byte per character")
	check(Cold.card(got[F],"m0").get("map")=="猫 / Мираж","actual native → public history path")
	got.clear()
	# Original source remains available on every decline. Change only a
	# single source byte per case, then restore it before the next test.
	for pair in [[fixture["body_at"],35],[fixture["body_at"]+6,63],[fixture["version_at"],50],[fixture["ref_at"],113]]:
		var pos: int=pair[0]
		var old:=int(wire[pos])
		wire[pos]=pair[1]
		check(Native.try_resident(wire).is_empty(),"malformed body, version or missing referenced page falls back")
		wire[pos]=old
	var last: Variant=pages.keys().back()
	pages.erase(last)
	index.erase(index.keys().back())
	check(Native.try_resident(build_packet(pages,index)["wire"]).is_empty(),"large section with less than 16 MiB eligible bodies stays stock")
	for flag in [Native.RESIDENT_DISABLE,"NR_DISABLE_NATIVE","NR_EXPERIMENT_NATIVE_ARCHIVE_PARSE","NR_EXPERIMENT_LOAD_ARCHIVE_LITERALS","NR_ENABLE_DISK_COLD_PAGES"]:
		var existed:=OS.has_environment(flag)
		var prior:=OS.get_environment(flag)
		OS.set_environment(flag,"1")
		check(not Native.resident_enabled() and Native.try_resident(wire).is_empty(),"explicit experiment/disable retains authority: "+flag)
		if existed: OS.set_environment(flag,prior)
		else: OS.unset_environment(flag)
	print("ADAPTIVE PHASE native complete section_bytes=",wire.size()," resident_bytes=",total)

func _run() -> void:
	portable_contract()
	writer_contract()
	if not OS.get_cmdline_user_args().has("--portable-only"): native_contract()
	print("ADAPTIVE_ARCHIVE_RESULT checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
