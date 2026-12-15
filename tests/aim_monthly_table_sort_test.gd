extends SceneTree

const Table = preload("res://scripts/aim_monthly_ui.gd")

func _ids(rows: Array) -> Array:
	return rows.map(func(row: Dictionary): return row["id"])

func _initialize() -> void:
	# A stored official order is independent of every display column.
	var rows := [
		{"id":"a","elo":92,"played":10,"wins":3,"losses":7},
		{"id":"b","elo":88,"played":4,"wins":3,"losses":1},
		{"id":"c","elo":80,"played":20,"wins":4,"losses":16},
		{"id":"d","elo":80,"played":8,"wins":6,"losses":2},
		{"id":"old"},
	]
	var archive := {"rows":rows,"awards":{"a":150,"b":250,"c":40,"d":100}}
	var before := JSON.stringify(archive)
	var expected := [
		["elo",true,["a","b","c","d","old"]],
		["elo",false,["c","d","b","a","old"]],
		["played",true,["c","a","d","b","old"]],
		["wins",true,["d","c","a","b","old"]],
		["losses",false,["b","d","a","c","old"]],
		["winrate",true,["b","d","a","c","old"]],
		["winrate",false,["c","a","b","d","old"]],
		["prize",true,["b","a","d","c","old"]],
		["prize",false,["c","d","a","b","old"]],
		["rank",false,["a","b","c","d","old"]],
	]
	for spec in expected:
		assert(_ids(Table._sorted_rows(rows,spec[0],spec[1],true,archive))==spec[2],str(spec))
	var sorted := Table._sorted_rows(rows,"wins",true,true,archive)
	assert(sorted[0]["id"]=="d" and sorted[0]["_monthly_rank"]==4 and sorted[0]["_monthly_prize"]==100)
	assert(sorted.back()["_monthly_prize"]==null,"An unknown prize is not zero or today's payout")
	assert(Table._sorted_rows(rows,"prize",true,false,{})[0]["_monthly_prize"]==250)
	assert(Table._sorted_rows(rows,"prize",true,true,{"rows":rows})[0]["_monthly_prize"]==250,"Legacy month keeps its fixed historical prize schedule")
	assert(JSON.stringify(archive)==before,"The official archive and its awards are read-only")
	print("PASS: AIM monthly column sorting, unknown values last, exact stable winrate ties, official rank and prizes unchanged")
	quit()
