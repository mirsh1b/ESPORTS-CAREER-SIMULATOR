extends SceneTree
const L = preload("res://scripts/faceit_monthly_ladder.gd")
const Data = preload("res://scripts/game_data.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
func _initialize() -> void:
	var c:=Data.fresh_career()
	c["day"]=1
	Accounts.state(c)
	c["faceit_players"]=[]
	var key:=L.month(1)
	assert(L.month(31)==key and L.month(32)==key+1)
	var serial:=0
	for i in range(12):
		var id: String="npc_%04d"%i
		var p: Dictionary={"id":id,"name":"P%d"%i,"elo":650+i*10,"skill":35.0,"career_life":{"club":""}}
		c["faceit_players"].append(p)
		for j in range(20-i):
			serial+=1
			assert(L.record(c,p,id,j%2==0,31,str(serial)))
			assert(not L.record(c,p,id,j%2==0,31,str(serial)))
		assert(not L.record(c,p,"npc_alt_%04d_1"%i,true,31,str(serial+1)))
	var pro: Dictionary={"id":"pro","name":"Pro","elo":5000,"career_life":{"club":"T3 CLUB"}}
	c["faceit_players"].append(pro)
	for i in range(9):
		assert(L.record(c,pro,"pro",true,31,str(9000+i)))
		assert(not L.record(c,pro,"pro",true,31,str(9000+i)))
	assert(not L.state(c)["months"][str(key)].has("pro"))
	assert(L.state(c)["global_months"][str(key)]["pro"]["played"]==9)
	assert(not L.standings(c,key,31,true).any(func(row):return row["id"]=="pro"))
	assert(L.record(c,pro,"pro",false,31,"9009"))
	assert(L.standings(c,key,31,true)[0]["id"]=="pro")
	assert(L.standings(c,key,31,true)[0]["prize"]==2500)
	assert(not L.record(c,pro,"npc_alt_0001_1",true,31,"9010"))
	c["_world_generation_active"]=true
	assert(not L.record(c,pro,"pro",true,31,"9010"))
	c.erase("_world_generation_active")
	assert(not L.record(c,{}, "you",true,0,"9000"))
	var rows:=L.standings(c,key,31)
	assert(rows.size()==11 and rows[0]["id"]=="npc_0010")
	assert(rows[0]["elo"]==750 and rows[0]["wins"]==5)
	# A player with more wins and games must not outrank a higher Elo.
	c["faceit_players"][0]["elo"]=780
	assert(L.standings(c,key,31)[0]["id"]=="npc_0000")
	c["faceit_players"][0]["elo"]=650
	assert(L.standings(c,key,31)[0]["id"]=="npc_0010")
	assert(rows[0]["prize"]==250 and rows[9]["prize"]==20)
	var funds:=0
	for p in L.PRIZES: funds+=p
	assert(funds==900 and L.prize_pool(false)==900 and L.prize_pool(true)==9000)
	# Human competes by the same scoring rule; no prize for inactive account.
	c["faceit_accounts"]["signed_in"]=true
	c["faceit_accounts"]["active"]="main"
	c["elo"]=1200
	for j in range(25):
		serial+=1
		assert(L.record(c,c,"you",true,31,str(serial)))
	rows=L.standings(c,key,31)
	assert(rows[0]["id"]=="you" and rows[0]["elo"]==1200)
	assert(rows[1]["id"]=="npc_0010")
	assert(L.standings(c,key,31,true)[1]["id"]=="you")
	# The hero's professional contract has exactly the same OPEN/GLOBAL split.
	var wallet:=L.Contract.state(c)
	var previous_contract: Dictionary=wallet.get("contract",{}).duplicate(true)
	wallet["contract"]={"club":"T3 CLUB"}
	serial+=1
	assert(L.record(c,c,"you",true,31,str(serial)))
	assert(not L.standings(c,key,31).any(func(row):return row["id"]=="you"))
	assert(L.state(c)["months"][str(key)]["you"]["played"]==25)
	assert(L.state(c)["global_months"][str(key)]["you"]["played"]==26)
	assert(L.standings(c,key,31,true)[1]["id"]=="you")
	wallet["contract"]=previous_contract
	assert(not L.record(c,c,"you",true,31,str(serial)))
	assert(L.state(c)["months"][str(key)]["you"]["played"]==25)
	pro["career_life"]["club"]=""
	assert(not L.record(c,pro,"pro",false,31,"9009"))
	assert(not L.state(c)["months"][str(key)].has("pro"))
	pro["career_life"]["club"]="T3 CLUB"
	var before:=int(L.Contract.state(c)["balance"])
	c["day"]=32
	L.close_before(c,32)
	assert(int(c["pro_career"]["balance"])==before+2050)
	assert(int(c["faceit_players"][10]["career_chronicle"]["prizes"])==1380)
	assert(int(pro["career_chronicle"]["prizes"])==2500)
	assert(int(L.state(c)["income"])==250 and int(L.state(c)["global_income"])==1800)
	assert(L.state(c)["archive"][str(key)]["ranking"]=="elo")
	assert(int(c["elo"])==1200)
	assert(L.state(c)["archive"][str(key)]["paid"]==900)
	var global_result: Dictionary=L.state(c)["global_archive"][str(key)]
	assert(global_result["top"][0]["id"]=="pro")
	assert(global_result["top"][0]["played"]==10)
	assert(global_result["own"]["rank"]==2)
	assert(global_result["paid"]==9000 and global_result["pool"]==9000)
	assert(global_result["own"]["prize"]==1800)
	assert(L.state(c)["archive"][str(key)]["pool"]==900)
	assert(global_result["entries"].size()==14)
	assert(L.standings(c,key+1,32,true).is_empty())
	assert(L.standings(c,key+1,32).is_empty())
	var copy: Dictionary=JSON.parse_string(JSON.stringify(c))
	# Godot JSON reads every numeric field as a float. Compare using the
	# serialized representation and also prove the actual loaded archive is
	# byte-for-byte unchanged by re-closing; a visual diff cannot prove either.
	var expected_archive:Dictionary=JSON.parse_string(JSON.stringify(global_result))
	var loaded_bytes:=var_to_bytes(copy.monthly_faceit_ladder.global_archive[str(key)])
	L.close_before(copy,32)
	assert(int(copy["pro_career"]["balance"])==before+2050)
	assert(L.state(copy)["global_archive"][str(key)]==expected_archive)
	assert(var_to_bytes(L.state(copy)["global_archive"][str(key)])==loaded_bytes)
	assert(int(L.state(copy)["global_income"])==1800)
	assert(int(copy["faceit_players"][10]["career_chronicle"]["prizes"])==1380)
	assert(not L.record(copy,copy["faceit_players"][0],"npc_0000",true,31,"9999"))
	assert(L.record(copy,copy["faceit_players"][0],"npc_0000",true,32,"9999"))
	assert(L.state(copy)["months"][str(key+1)]["npc_0000"]["played"]==1)
	# A player below the minimum keeps the actual month history without a prize.
	copy["elo"]=1225
	assert(L.record(copy,copy,"you",true,32,"10000"))
	copy["day"]=63
	L.close_before(copy,63)
	var unqualified: Dictionary=L.state(copy)["archive"][str(key+1)]["own"]
	assert(unqualified["played"]==1 and unqualified["wins"]==1 and unqualified["rank"]==0 and unqualified["prize"]==0)
	assert(unqualified["elo"]==1225)
	assert(int(copy["pro_career"]["balance"])==before+2050)
	# A completely inactive month still closes and remains selectable.
	var next_month:=L.month(63)
	var boundary:=L.Dates.month_bounds(63).y+1
	copy["day"]=boundary
	L.close_before(copy,boundary)
	assert(L.state(copy)["archive"][str(next_month)]["top"].is_empty())
	assert(L.state(copy)["archive"][str(next_month)]["paid"]==0)
	assert(L.state(copy)["global_archive"][str(next_month)]["paid"]==0)
	L.close_before(copy,boundary)
	assert(int(copy["pro_career"]["balance"])==before+2050)
	# Previously finalized prestige-only GLOBAL months never receive backpay.
	var historical:=Data.fresh_career()
	historical["day"]=32
	var old_global: Dictionary={"top":[{"id":"you","rank":1,"prize":0}],"own":{"id":"you","rank":1,"prize":0},"eligible":1,"paid":0,"ranking":"elo"}
	var hs:=L.state(historical)
	hs["global_archive"][str(key)]=old_global.duplicate(true)
	hs["closed_through"]=key
	var historical_balance:=int(L.Contract.state(historical)["balance"])
	L.close_before(historical,32)
	assert(hs["global_archive"][str(key)]==old_global)
	assert(int(L.Contract.state(historical)["balance"])==historical_balance)
	# Legacy migration uses actual settled cards, not seeded history or fake wins.
	var legacy:=Data.fresh_career()
	legacy["day"]=30
	legacy["faceit_players"]=[pro.duplicate(true)]
	legacy["monthly_faceit_ladder"]={"months":{},"archive":{},"closed_through":key-1,"income":0}
	legacy["world_prehistory"]={"version":2,"match_count":1,"start_day":1,"end_day":2}
	var board: Array=[{"id":"pro","name":"Pro","elo_after":5000,"team":0}]
	for i in range(9): board.append({"id":"unknown"+str(i),"team":1,"elo_after":650})
	legacy["profile_match_archive"]={"maps":{
		"3":{"day":29,"our_score":11,"enemy_score":13,"scoreboard":board},
		"1":{"day":1,"our_score":13,"enemy_score":9,"scoreboard":board},
		"2":{"day":5,"our_score":13,"enemy_score":9,"scoreboard":board}}}
	var migrated:=L.state(legacy)
	var recovered: Dictionary=migrated["global_months"][str(key)]["pro"]
	assert(recovered["played"]==2 and recovered["wins"]==1 and recovered["serial"]==3)
	assert(migrated["global_partial"][str(key)] and migrated["months"].is_empty())
	assert(not L.record(legacy,legacy["faceit_players"][0],"pro",true,29,"3"))
	assert(L.record(legacy,legacy["faceit_players"][0],"pro",true,30,"4"))
	assert(L.state(legacy)["global_months"][str(key)]["pro"]["played"]==3)
	# A live room begun on the last day but settled in the next month belongs
	# to the new month even though its history retains the earlier start day.
	var midnight:=Data.fresh_career()
	midnight["day"]=32
	midnight["faceit_players"]=[pro.duplicate(true)]
	L.close_before(midnight,32)
	midnight["profile_match_archive"]={"maps":{"100":{"day":31,"finished_at":31*1440}}}
	assert(L.record(midnight,midnight["faceit_players"][0],"pro",true,31,"100"))
	assert(L.state(midnight)["global_months"][str(key+1)]["pro"]["played"]==1)
	assert(not L.record(midnight,midnight["faceit_players"][0],"pro",true,31,"100"))
	# Old OPEN counters include a generated win, but prove additional
	# pruned real matches. Re-running migration must never add them twice.
	var older:=Data.fresh_career()
	older["day"]=30
	var amateur: Dictionary={"id":"npc_1234","name":"Amateur","elo":2000,"career_life":{"club":""}}
	older["faceit_players"]=[amateur]
	var amateur_board: Array=board.duplicate(true)
	amateur_board[0]={"id":"npc_1234","name":"Amateur","elo_after":2000,"team":0}
	var generated: Dictionary={"day":1,"our_score":13,"enemy_score":9,"scoreboard":amateur_board}
	older["world_prehistory"]={"version":2,"match_count":1,"start_day":1,"end_day":2,"maps":[generated]}
	var month_rows: Dictionary={"npc_1234":{"id":"npc_1234","name":"Amateur","elo":2000,"played":12,"wins":7,"serial":20}}
	older["monthly_faceit_ladder"]={"months":{str(key):month_rows},"archive":{},"closed_through":key-1,"income":0}
	older["profile_match_archive"]={"maps":{"20":{"day":25,"our_score":13,"enemy_score":9,"scoreboard":amateur_board},"21":{"day":30,"our_score":9,"enemy_score":13,"scoreboard":amateur_board}}}
	# First settlement triggers migration after the new card has been stored.
	assert(L.record(older,amateur,"npc_1234",false,30,"21"))
	var newer:=L.state(older)
	assert(newer["global_months"][str(key)]["npc_1234"]["played"]==12)
	assert(newer["global_months"][str(key)]["npc_1234"]["wins"]==6)
	assert(newer["months"][str(key)]["npc_1234"]["played"]==13)
	newer.erase("global_v2")
	assert(L.state(older)["global_months"][str(key)]["npc_1234"]["played"]==12)
	assert(not L.record(older,amateur,"npc_1234",false,30,"21"))
	print("PASS dual monthly ladders, pro and hero parity, qualification, real-result migration, midnight, archive, replay, $900 OPEN and $9000 GLOBAL funds")
	quit()
