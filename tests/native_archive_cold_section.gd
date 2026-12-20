extends SceneTree

const Native = preload("res://scripts/career_native_archive_read.gd")
const COLD := "cold_match_archive_v1"
const FIELD := "profile_match_archive"
var checks:=0
var failed:=0
var used:=0
var declines:=0
func check(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		printerr("CHECK FAILED: ",reason)
func classify(raw: String,used_expected: bool,label:String) -> Dictionary:
	var source:=raw.to_utf8_buffer()
	var stock:=JSON.new()
	check(stock.parse(raw)==OK,label+" stock valid")
	var fast:=Native.try_parse(source)
	var active:=not fast.is_empty()
	check(active==used_expected,label+" native participation")
	var resolved: Dictionary=fast if active else stock.data
	check(var_to_bytes(resolved)==var_to_bytes(stock.data),label+" ordered complete Godot Variant bytes")
	check(source==raw.to_utf8_buffer(),label+" input immutable")
	if active: used+=1
	else: declines+=1
	return resolved
func _initialize() -> void:
	if not Native.enabled():
		printerr("Set NR_EXPERIMENT_NATIVE_ARCHIVE_PARSE=1 and load NRNativeCoreV1.archive_cold_section_v2"); quit(1);return
	var page:={"bytes":170,"digest":"keep-verbatim","zstd":"A+/Z=:"}
	var cold:={"index":{"match:1":"p1","match:2":"p1","match:3":"page-123","match:4":"page-123","":"p1"},"pages":{"p1":page,"page-123":page.duplicate()},"version":1}
	var tree:={FIELD:{COLD:cold,"current":{"label":"Игра 日本語🦊 é","num":2.71828,"tiny":0.000000000033,"escaped":"quote\"slash\\end\n\t","braces":"[]}{"},"literal":null,"end":[false,true]}}
	var base:=JSON.stringify(tree,"",false,true)
	var stock:=classify(base,true,"mixed UTF-8/decimals in generic remainder")
	var flat:=JSON.stringify({FIELD:{COLD:cold}},"",false,true)
	classify(flat,true,"no generic remainder")
	for whitespace in [" ","\t","\n","\r\n"]:
		classify(flat.replace('":','"'+whitespace+':'+whitespace)+whitespace,true,"JSON whitespace")
	var generic:={"Unicode/🍉":["ä\"猫","\\x",0.125,null,[],{}],"key,":true,"mix":{"brackets":"{[,]","nested":[3]}}
	var preceding:=JSON.stringify(generic,"",false,true).substr(1).left(-1)
	var needle:='"cold_match_archive_v1":'
	classify(flat.replace(needle,preceding+","+needle),true,"cold LAST after escaped Unicode and containers")
	classify(base.replace(needle,preceding+","+needle),true,"cold MIDDLE with two exact tails")
	classify(base.replace(needle,'"current":"early",'+needle),true,"ordinary duplicate crosses cold")
	classify(base.replace(needle,'"cold_match_archiv\\u0065_v1":null,'+needle),false,"escaped earlier duplicate cold")
	classify(base.replace(needle,'"cold_match_archive_v1":{},'+needle),false,"earlier malformed duplicate cold")
	classify(base.replace(needle,'"before":[{"weird }":"\\"test"}],'+needle),true,"object close inside preceding string")
	var row: Dictionary=stock[FIELD][COLD]["pages"]["p1"]
	check(typeof(row["bytes"])==TYPE_FLOAT,"JSON numbers are floats")
	row["zstd"]="local mutation"
	check(stock[FIELD][COLD]["pages"]["page-123"]["zstd"]=="A+/Z=:","mutable page isolation")
	stock[FIELD][COLD]["index"]["match:1"]+="suffix"
	check(stock[FIELD][COLD]["index"]["match:2"]=="p1","shared value buffer is copy-on-write")
	for replacement in ['"bytes":1.25','"bytes":-0.0','"bytes":1.5e9','"bytes":2147483648','"bytes":170.00','"extra_bytes":170','"bytes":"170"']:
		classify(base.replace('"bytes":170',replacement),false,"stock fallback: "+replacement)
	for replacement in ['"zstd":"кириллица"','"zstd":"\\u0041"','"zstd":"A\\"B"','"zstd":"A\\/B"','"zstd":["A"]','"zstd":"","zstd":"last"']:
		classify(flat.replace('"zstd":"A+/Z=:"',replacement),false,"stock fallback: "+replacement)
	classify(flat.replace('"match:2":"p1"','"match:1":"p1"'),false,"duplicate index id")
	classify(base.replace('"literal":null','"cold_match_archive_v1":{"latest":1}'),false,"duplicate archive key")
	classify(base.replace('"literal":null','"cold_match_archiv\\u0065_v1":null'),false,"escaped later cold key")
	classify(flat.left(-1)+',"profile_match_archive":{"later":2}}',false,"duplicate root")
	classify('{"unknown":0,"profile_match_archive":'+JSON.stringify({COLD:cold},"",false,true)+'}',false,"unknown root")
	classify(base.replace('"current":', '"extra":null,"extra":false,"current":'),true,"remainder duplicate ordered by Godot")
	classify(base.replace('"current":','"cold":null,"current":'),true,"ordinary sibling name not reserved")
	classify(flat.replace('{"index":','{"extra":1,"index":'),false,"future cold schema")
	classify(flat.replace('"p1":{','"ä":{'),false,"old Unicode page key")
	classify(flat.replace('"match:1":','"необычный":'),false,"old Unicode match id")
	classify('{"profile_match_archive":{"cold_match_archive_v1":{"pages":{},"version":0.0,"index":{}}}}',true,"noncanonical member order and empty maps")
	classify('{"profile_match_archive":{"cold_match_archive_v1":{"pages":{"x":{"zstd":"","digest":"xxx","bytes":2147483647}},"version":1,"index":{}}}}',true,"boundary integer and unordered page")
	var deep: String=base.replace('"literal":null','"literal":'+'['.repeat(40)+'null'+']'.repeat(40))
	classify(deep,false,"deep tail belongs to stock nesting limit")
	for broken in [base.left(-1),base.left(-2),base+"junk",flat+"{}",base.replace('"pages":{','"pages":['),base.replace('"index":{','"index":{,'),base.replace('"pages":{','"pages":{} "bad":{')]:
		var packet: Variant=ClassDB.class_call_static(Native.CORE,Native.METHOD,broken.to_utf8_buffer())
		check(packet is Dictionary and packet.is_empty(),"malformed incomplete boundary not accepted")
	var repeated_body: String="Az+/1020".repeat(1024)
	var pages: Dictionary={}
	var index: Dictionary={}
	for i in 64:
		var pid:="p"+str(i)
		pages[pid]={"bytes":4000+i,"digest":"a".repeat(64),"zstd":repeated_body+str(i)}
		for j in 32: index["m%d-%d"%[i,j]]=pid
	var big:=JSON.stringify({FIELD:{COLD:{"index":index,"pages":pages,"version":1},"rest":{"text":"★","data":[1.125,7,-0.5]}}},"",false,true)
	classify(big,true,"64-page sizeable synthetic")
	# Optional public, deterministic fixed synthetic sample; the self-contained fixture
	# above always runs. No actual user save is needed/read for this test.
	var arg:=OS.get_environment("NR_ARCHIVE_COMPONENT_SAMPLE")
	if not arg.is_empty():
		var fixture:=FileAccess.get_file_as_string(arg)
		var data:=classify(fixture,true,"provided test-only archive fragment")
		check(data[FIELD][COLD]["pages"].size()>0,"sample contains eager pages")
	print("NATIVE_ARCHIVE_TEST ",JSON.stringify({"checks":checks,"failed":failed,"native":used,"fallback":declines}))
	quit(1 if failed>0 else 0)
