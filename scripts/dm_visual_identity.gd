extends RefCounted
# Hand-authored vector art. Decorative, not a tactical map.
static var textures: Dictionary = {}

static func plate(parent: Control, map_name: String, selected: bool, resolved: Texture2D = null) -> TextureRect:
	var key := map_name.to_upper()
	if resolved==null and not textures.has(key):
		var palette: Array = {"MIRAGE":["#34263b","#b7818b","#efbd91"],"INFERNO":["#30242b","#a6645c","#e1a56e"],"ANCIENT":["#193033","#5f8e7f","#a9c49b"]}.get(key,["#222b3a","#697e9d","#b4c6de"])
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="180" height="144" viewBox="0 0 180 144"><rect width="180" height="144" rx="8" fill="%s"/><g stroke="%s" stroke-width="1" opacity=".15">' % [palette[0],palette[2]]
		for x in range(0,181,18): svg += '<path d="M%d 0V144"/>'%x
		for y in range(0,145,18): svg += '<path d="M0 %dH180"/>'%y
		svg += '</g><circle cx="141" cy="24" r="17" fill="%s" opacity=".55"/>'%palette[2]
		if key=="MIRAGE":
			svg += '<g fill="%s" stroke="%s" stroke-width="1.5"><path d="M5 110V43H26V25H47V42H72V110Z"/><path d="M112 110V22H135V11H153V22H175V110Z"/><path d="M73 109V61H110V109Z"/></g><path d="M27 109V68Q38 50 49 68V109M130 109V46Q142 30 154 46V109" fill="%s"/>'%[palette[1],palette[2],palette[0]]
		elif key=="INFERNO":
			svg += '<g fill="%s" stroke="%s" stroke-width="1.5"><path d="M5 111V49L37 25L68 49V111Z"/><path d="M104 111V58L143 36L175 58V111Z"/><path d="M71 110V22H98V110Z"/><path d="M74 22L84 5L95 22Z"/></g><path d="M20 111V74H39V111M119 111V78H138V111M81 40H89V54H81Z" fill="%s"/>'%[palette[1],palette[2],palette[0]]
		else:
			svg += '<g fill="%s" stroke="%s" stroke-width="1.5"><path d="M8 112V88H27V68H49V47H73V27H111V47H134V68H154V88H174V112Z"/><path d="M70 112V71H112V112Z"/></g><path d="M81 111V82H101V111M9 112L24 75L39 112M143 112L160 65L177 112" fill="%s"/>'%[palette[1],palette[2],palette[0]]
		svg += '<path d="M0 113H180V144H0Z" fill="%s"/><path d="M11 132H49M131 132H169" stroke="%s" stroke-width="2"/><path d="M90 119V139M80 129H100" stroke="%s" stroke-width="2"/><circle cx="90" cy="129" r="6" fill="none" stroke="%s"/></svg>'%[palette[0],palette[1],palette[2],palette[2]]
		var image := Image.new()
		if image.load_svg_from_string(svg)==OK: textures[key]=ImageTexture.create_from_image(image)
	var art := TextureRect.new()
	art.name="DMMapPlate_"+key
	art.texture=resolved if resolved!=null else textures.get(key)
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if resolved!=null else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size=Vector2(76,62)
	art.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	art.modulate=Color.WHITE if selected else Color(0.82,0.87,0.93)
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	return art

static func mark(parent: Control) -> TextureRect:
	if not textures.has("mark"):
		var image := Image.new()
		if image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 72 72"><rect x="1" y="1" width="70" height="70" rx="12" fill="#1c2432" stroke="#344256"/><path d="M16 19H38L49 30H35L31 26H24L19 36L24 46H31L35 42H49L38 53H16L7 36Z" fill="#76e8d1"/><path d="M44 19H57L65 36L57 53H44L52 36Z" fill="#a594ff"/></svg>')==OK: textures["mark"]=ImageTexture.create_from_image(image)
	var art := TextureRect.new()
	art.texture=textures.get("mark")
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size=Vector2(36,36)
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	return art
