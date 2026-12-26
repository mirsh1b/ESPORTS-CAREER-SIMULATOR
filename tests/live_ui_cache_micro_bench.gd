extends "res://tests/live_ui_cache_exact_test.gd"
const REPEAT:=7
func summarize(label: String,before:Array[int],after:Array[int],count: int) -> void:
	before.sort(); after.sort()
	print("%s runs=%d old_us=%.2f new_us=%.2f reduction=%.2f%%"%[label,REPEAT,before[3]/float(count),after[3]/float(count),100.0*(1.0-float(after[3])/before[3])])
func text_rounds(font: Font,frames:Array,fast:bool) -> Array:
	var cache:=TextFit.new()
	var out: Array=[]
	for frame in frames:
		var values: Array=[]
		for row in frame:
			if fast:
				var fit=cache.fit(font,row[0],row[1],row[2].size.x,row[2].size.y>=21,Broadcast.CHART_FONT_SIZE)
				values.append([fit[0],fit[1],roundf(row[2].get_center().y+float(fit[2]))])
			else: values.append(old_fit(font,row[0],row[1],row[2],false))
		out.append(values)
	return out
func text_bench(misses: int) -> void:
	var regular:=load("res://assets/career_home/inter/Inter_400Regular.ttf") as Font
	var font:=FontVariation.new(); font.base_font=regular; font.variation_embolden=0.52
	var labels=["Матч-центр","Средний ELO  ·  2251","FACEIT · Матч в процессе","Выбери другую карту, диапазон ELO или фильтр.","Публичных сообщений пока нет","player_Alexander", "ПОДВЕДЕНИЕ ИТОГОВ","Договорённость до 11.12.2026", "17 : 13", "14 раундов"]
	var frames: Array=[]
	for f in 12:
		var rows: Array=[]
		for i in 80:
			var caption: String=labels[i%labels.size()]
			if i<misses: caption+=" · %d"%(f*80+i)
			rows.append([caption,12+i%4,Rect2(i%4*120,i/4*24,90+i%3*30,24)])
		frames.append(rows)
	var expected:=text_rounds(font,frames,false)
	assert(expected==text_rounds(font,frames,true))
	var old: Array[int]=[]; var new: Array[int]=[]
	for run in REPEAT:
		for k in 2:
			var fast:=bool((run+k)%2)
			var start:=Time.get_ticks_usec()
			var result:=text_rounds(font,frames,fast)
			var elapsed:=Time.get_ticks_usec()-start
			assert(result==expected)
			if fast: new.append(elapsed)
			else: old.append(elapsed)
	summarize("text changed=%d/80"%misses,old,new,frames.size())
func sort_bench(n: int,mutate: bool) -> void:
	var c={"live_faceit":{"active":[]}}
	for i in n: c.live_faceit.active.append({"id":str(i),"lobby":{"our_avg":850.0+((i*457)%2700),"enemy_avg":950.0+((i*457)%2700)}})
	var old: Array[int]=[]; var new: Array[int]=[]
	for run in REPEAT:
		var expected: Array=[]; var expected_c:=c.duplicate(true)
		var baseline:=Live.new()
		for j in 40:
			if mutate and j%4==0: expected_c.live_faceit.active[0].lobby.our_avg+=30.0
			expected.append(old_order(expected_c,baseline))
		for k in 2:
			var fast:=bool((run+k)%2)
			var raw:=c.duplicate(true); var live:=Live.new(); live.all_games(raw)
			var got: Array=[]
			var start:=Time.get_ticks_usec()
			for j in 40:
				if mutate and j%4==0: raw.live_faceit.active[0].lobby.our_avg+=30.0
				got.append(live.all_games(raw) if fast else old_order(raw,live))
			var elapsed:=Time.get_ticks_usec()-start
			assert(got==expected and var_to_bytes(raw)==var_to_bytes(expected_c))
			if fast: new.append(elapsed)
			else: old.append(elapsed)
	summarize("sort n=%d mutate=%s"%[n,mutate],old,new,40)
func projection_bench() -> void:
	var old: Array[int]=[]; var new: Array[int]=[]
	var c:=fixture(5,1000)
	for run in REPEAT:
		var expected: Dictionary={}; var ref:=c.duplicate(true)
		Activity.clear_runtime_memos(); seed(S)
		expected=original_projection(ref); var expected_rng:=randi()
		for k in 2:
			var fast:=bool((run+k)%2)
			var raw:=c.duplicate(true); Activity.clear_runtime_memos(); seed(S)
			var start:=Time.get_ticks_usec()
			var got:=Online.online_projection(raw) if fast else original_projection(raw)
			var elapsed:=Time.get_ticks_usec()-start
			assert(got==expected and var_to_bytes(raw)==var_to_bytes(ref) and randi()==expected_rng)
			if fast:new.append(elapsed)
			else:old.append(elapsed)
	summarize("online n=%d"%c.faceit_players.size(),old,new,1)
func _run() -> void:
	text_bench(20); text_bench(40)
	for n in [32,128,512]:
		sort_bench(n,false); sort_bench(n,true)
	projection_bench()
	print("PASS: live UI cache microbenchmark")
	quit()
