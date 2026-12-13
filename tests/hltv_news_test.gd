extends SceneTree
# Static feed only: no game startup, save, simulation tick or season setup.
const News=preload("res://scripts/hltv_teams/news.gd")

func _initialize()->void:
	var rows:=[
		{"day":2,"id":"a","text":"Sam formed team_Sam_1."},
		{"day":2,"id":"b","text":"Sam formed team_Sam_1."},
		{"day":2,"id":"b","text":"Sam formed team_Sam_1.","at":123},
		{"day":2,"id":"a","text":"Sam added Bob to friends."},
		{"day":2,"id":"b","text":"Bob added Sam to friends."},
		{"day":2,"id":"a","text":"Sam removed Bob from friends."},
		{"day":2,"id":"b","text":"Bob removed Sam from friends."},
		{"day":2,"id":"a","text":"Joined team_Sam_1."},
		{"day":2,"id":"b","text":"Joined team_Sam_1."},
		{"day":1,"id":"a","text":"Sam added Bob to friends."},
		{"day":1,"id":"z","text":"legacy event"},
		{"day":1,"id":"z","text":"legacy event"},
	]
	var saved:=rows.duplicate(true)
	var feed:=News.entries(rows)
	assert(rows==saved)
	assert(feed.size()==8)
	assert(feed[0].type=="teams" and feed[1].type=="teams")
	assert(feed[2].title=="Sam и Bob стали друзьями." and feed[3].title=="Sam и Bob больше не в друзьях.")
	assert(feed[4].actor=="a" and feed[5].actor=="b")
	assert(feed[6].day==1 and feed[7].title=="legacy event")
	assert(News.entries(null).is_empty() and News.entries([null,{}]).is_empty())
	print("HLTV news: OK")
	quit()
