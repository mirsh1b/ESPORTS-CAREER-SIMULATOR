extends SceneTree

const Art=preload("res://scripts/visual_assets.gd")
const Marks=preload("res://scripts/club_marks.gd")
const Data=preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var seen:={}
	var issues:=[]
	var illustrated:=0
	for division in Data.SCENE_ROSTERS:
		for team in division.teams:
			var tag:=str(team.tag)
			if not Marks.MARKS.has(tag) or Marks.resolve(team.name)!=tag:
				issues.append("Missing team: "+tag)
				continue
			if Marks.MARKS[tag].begins_with("illustrated/"): illustrated+=1
			var icon:=Art.logo(tag)
			if icon==null or icon.get_width()!=Marks.SIDE or icon.get_height()!=Marks.SIDE:
				issues.append("Missing asset: "+tag)
				continue
			if Art.logo(" "+str(team.name).to_lower()+" ")!=icon: issues.append("Cache key: "+tag)
			var image:=icon.get_image()
			if image.get_used_rect().get_area()<2500: issues.append("Small or empty: "+tag)
			var digest:=hash(image.get_data())
			if seen.has(digest): issues.append("Duplicate: "+tag+" and "+str(seen[digest]))
			seen[digest]=tag
	for nickname in Marks.ALIASES:
		if Marks.resolve(nickname)!=Marks.ALIASES[nickname]: issues.append("Alias: "+nickname)
	if seen.size()!=48 or illustrated!=31: issues.append("Incomplete roster")
	if not Marks.resolve("unregistered mix").is_empty() or Art.logo("unregistered mix")==null:
		issues.append("Unknown teams still need the procedural fallback")
	for error in issues: push_error(error)
	print("Club marks: %d unique, %d illustrated, %d aliases, %d issues"%[seen.size(),illustrated,Marks.ALIASES.size(),issues.size()])
	quit(0 if issues.is_empty() else 1)
