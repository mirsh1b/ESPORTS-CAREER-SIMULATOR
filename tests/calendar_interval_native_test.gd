extends SceneTree
# Deterministic contract for live personal reservations. The same calls are made
# while the native route is unavailable/disabled and after every in-place edit.
const T=preload("res://scripts/life_activity_time.gd")
const A=preload("res://scripts/npc_activity.gd")
var checks:=0
var failed:=0
var admitted:=[0,0,0,0]
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		if failed<9: printerr("FAIL calendar intervals: ",label)
func vector(p: Dictionary,day: int,minute: int,base: Vector2i) -> Array:
	var now:=T.stamp(day,minute)
	return [T.status(p,day,minute),T.latest_end(p),T.minutes_before_next(T.entries(p),now,85),A._shift_meal(p,day,base,minute)]
func check_pair(p: Dictionary,day: int,minute: int,base: Vector2i) -> void:
	T.native_queries_enabled=false
	var expected:=vector(p,day,minute,base)
	T.native_queries_enabled=true
	var got:=vector(p,day,minute,base)
	for i in 4: check(got[i]==expected[i],"query %d day %d min %d"%[i,day,minute])
func _initialize() -> void:
	if not T.native_available():
		printerr("Calendar interval test requires ABI v1 to verify actual routing.")
		quit(2)
		return
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234675
	for day in [-140,0,1,5,21,140,365,3654]:
		var origin:=T.stamp(day,0)
		for size in [0,1,2,3,7,17,64,65]:
			var rows: Array=[]
			for i in size:
				var start:=origin+rng.randi_range(-240,1500)
				var finish:=start+rng.randi_range(-4,600)
				rows.append({"start":float(start)+0.4 if i%2 else start,"end":float(finish)+0.6 if i%3 else finish,"kind":["SLEEPING","TRAINING","IN MATCH","РАБОТА","仕事"][i%5]})
			var player:={"life_intervals":rows}
			var image:=var_to_bytes(player)
			for minute in range(-1,1500,31):
				check_pair(player,day,minute,Vector2i((720 if minute<1080 else 1080),15))
			for i in mini(size,9):
				var s:=int(rows[i].start)-origin
				var e:=int(rows[i].end)-origin
				for minute in [s-1,s,e-1,e,e+1]:
					check_pair(player,day,minute,Vector2i(s,17))
			check(image==var_to_bytes(player),"no mutation or reorder")
	# Chains given in reverse time order, overlapping same-minute reservations,
	# reloaded float days, carried overnight, and modal update during a query series.
	var day:=8
	var origin:=T.stamp(day,0)
	var spans: Array=[]
	for i in range(12,-1,-1): spans.append({"start":origin+720+i*15,"end":origin+736+i*15,"kind":"TRAINING"})
	var player:={"life_intervals":spans}
	for phase in 5:
		for minute in [719,720,735,736,749,899,900,915,916,918,960,1439,1440]:
			check_pair(player,day,minute,Vector2i(720,15))
		match phase:
			0: spans[7]["kind"]="SLEEPING"
			1: spans.insert(0,{"start":origin+710,"end":origin+1008,"kind":"FIRST"})
			2: spans.reverse()
			3: spans.erase(spans[0])
	# Each op must genuinely admit valid data, and refuse legacy conversions
	# without partial writes; missing boundaries retain get(key,NONE).
	var at:=origin+728
	for op in 4:
		var argument:=15 if op==3 else (85 if op==2 else 0)
		var r:=T.query_native(spans,op,at,argument,origin+1440)
		if r!=T.NATIVE_REFUSED: admitted[op]+=1
		check(r!=T.NATIVE_REFUSED,"accepted native mode %d"%op)
	for row in [17,{},{"end":origin+900},{"start":str(origin+710),"end":str(origin+880),"kind":"IN MATCH"},{"start":float(origin+709)+0.5,"end":float(origin+750)+0.5,"kind":&"SLEEPING"},{"start":origin+700,"end":1.0e18,"kind":"TRAINING"}]:
		var unusual:={"life_intervals":[{"start":0,"end":1,"kind":"X"},row,{"start":1,"end":2,"kind":"Y"}]}
		for minute in [0,700,721,800,890,1439]:check_pair(unusual,day,minute,Vector2i(720,15))
	var refuse:=[{"start":"8000","end":"10000","kind":"MATCH"}]
	for op in 4: check(T.query_native(refuse,op,at,15,origin+1440)==T.NATIVE_REFUSED,"safe fallback %d"%op)
	print("CALENDAR_INTERVAL_CONTRACT ",JSON.stringify({"checks":checks,"failed":failed,"admitted":admitted}))
	quit(1 if failed else 0)
