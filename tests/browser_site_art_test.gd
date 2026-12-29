extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var Art: Variant=load("res://scripts/browser_site_art.gd")
	assert(Art!=null and Art.can_instantiate())
	var keys := ["delivery","achievements","home","faceit","aim","cybershoke","cs-updates","messages","mail","team","market","skins","darknet","scene","settings"]
	var expected := ["ffab61","c1a8ff","56f5c5","ff792f","d390ff","39e3c2","ffc05b","b897ff","ff926d","ffd073","51d9a5","bbeb56","ff82a4","74a8ff","a5b8ce"]
	var hashes: Dictionary={}
	var bar := HBoxContainer.new()
	root.add_child(bar)
	for i in range(keys.size()):
		var key: String=keys[i]
		var texture: Texture2D=Art.icon(key)
		assert(texture!=null and texture.get_size()==Vector2(24,24))
		assert(Art.icon(key)==texture)
		assert(Art.accent(key).to_html(false)==expected[i])
		var image := texture.get_image()
		var hash := image.get_data().hex_encode().sha256_text()
		assert(not hashes.has(hash),"Duplicate site badge: "+key)
		hashes[hash]=key
		# Downscaled icon retains foreground detail and transparent corners.
		assert(image.get_pixel(0,0).a<0.7)
		image.resize(18,18,Image.INTERPOLATE_LANCZOS)
		var bright := 0
		for y in range(3,15):
			for x in range(3,15):
				if image.get_pixel(x,y).get_luminance()>0.38: bright+=1
		assert(bright>=8,"Unreadable small icon: "+key)
		var tab := Button.new()
		tab.text=key
		tab.icon=texture
		tab.custom_minimum_size=Vector2(74,30)
		tab.add_theme_constant_override("icon_max_width",18)
		bar.add_child(tab)
		assert(tab.get_combined_minimum_size().y<=34)
	assert(Art.icon("not-a-site")==Art.icon("home"))
	assert(hashes.size()==15)
	bar.queue_free()
	print("PASS: 15 distinct site badges, exact palette, cached fallback, 24px textures and 18px tab readability")
	quit()
