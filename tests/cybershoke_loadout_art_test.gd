extends SceneTree
const DM = preload("res://scripts/cybershoke.gd")
const Art = preload("res://scripts/dm_loadout_art.gd")

func _initialize() -> void:
	var seen := {}
	for weapon in DM.WEAPONS:
		var path := str(Art.FILES.get(weapon,""))
		assert(not path.is_empty() and ResourceLoader.exists(path,"Texture2D"))
		var original := load(path) as Texture2D
		assert(original!=null and original.get_width()>=256 and original.get_height()>=128)
		var rendered := Art.texture(weapon)
		assert(rendered!=null and rendered==Art.texture(weapon))
		assert(rendered.get_width()<=original.get_width() and rendered.get_height()<=original.get_height())
		assert(rendered.get_width()>0 and rendered.get_height()>0)
		var icon := Art.icon(weapon)
		assert(icon!=null and icon.get_size()==Vector2(56,28) and icon==Art.icon(weapon))
		assert(icon.get_image().get_used_rect().has_area())
		var match_icon := Art.scoreboard_icon(weapon)
		assert(match_icon!=null and match_icon==Art.scoreboard_icon(weapon))
		assert(match_icon.get_size()==Vector2(Art.MATCH_ICON_SIZE))
		var used := match_icon.get_image().get_used_rect()
		assert(used.has_area() and used.size.x>20 and used.size.y>8)
		if weapon=="Desert Eagle": assert(used.size.y>=20,"Deagle should occupy the full pistol height")
		# An icon-first visit can resize the CPU crop without changing either texture.
		Art.clear_cache()
		var first:=Art.icon(weapon)
		assert(first.get_image().get_data()==icon.get_image().get_data())
		assert(Art.texture(weapon).get_image().get_data()==rendered.get_image().get_data())
		assert(not seen.has(path))
		seen[path]=true
	assert(seen.size()==DM.WEAPONS.size())
	assert(Art.texture("unknown")!=null)
	print("PASS: seven original inventory textures and offline fallback")
	quit()
