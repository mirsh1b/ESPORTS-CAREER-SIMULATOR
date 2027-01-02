extends RefCounted

const Staff = preload("res://scripts/club_staff_catalog.gd")
const StaffPhotos = preload("res://scripts/club_staff_photos.gd")
const ClubMarks = preload("res://scripts/club_marks.gd")
const Portraits = preload("res://scripts/player_portraits.gd")
const CharacterArt = preload("res://scripts/npc_character_art.gd")
const PortraitPack = preload("res://scripts/npc_portrait_pack.gd")
const Special = preload("res://scripts/special_npc.gd")
const AthleteLife = preload("res://scripts/athlete_life.gd")
const ARTHAS_AVATAR := "res://assets/characters/evil_arthas.webp"

# Original vector art; deterministic across saves and page rebuilds.
const MAPS := ["MIRAGE", "INFERNO", "ANCIENT", "NUKE", "ANUBIS"]
# Bundled Counter-Strike 2 captures, no network fetch at runtime.
const MAP_PHOTOS := {
	"MIRAGE":"res://assets/maps/mirage.webp",
	"INFERNO":"res://assets/maps/inferno.png",
	"ANCIENT":"res://assets/maps/ancient.webp",
	"NUKE":"res://assets/maps/nuke.jpg",
	"ANUBIS":"res://assets/maps/anubis.jpg"
}
const SKINS := ["#f0c4a0", "#d9a77f", "#ba825b", "#9a6447", "#754b39", "#e7b99b"]
const HAIR := ["#25252b", "#55392a", "#8d603b", "#171b23", "#b58b55", "#50383b"]
const COLORS := ["#4cc5dd", "#bde94b", "#f09354", "#a68df7", "#e86c88", "#70b4f1", "#66d0a6"]
const TEAM_COLORS := {"POL":"#79d9ee","LBC":"#f2bb57","NTH":"#b3c9ff","VNT":"#a68cff","CDF":"#80dbe3","ZHR":"#fc7859","NVP":"#c4f447","AUR":"#f595db","VRX":"#e4b66e","MIX":"#a3b4ce"}
const TextureCache = preload("res://scripts/texture_cache.gd")
static var _texture_cache := TextureCache.new()

static func cache_metrics() -> Dictionary:
	return _texture_cache.metrics()

static func clear_cache() -> void:
	_texture_cache.clear()
	PortraitPack.clear_cache()

static func _rng(key: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	return rng

static func _texture(key: String, source: String) -> Texture2D:
	var cached := _texture_cache.lookup(key)
	if cached != null:
		return cached
	var image := Image.new()
	if image.load_svg_from_string(source) != OK:
		return null
	var texture := ImageTexture.create_from_image(image)
	return _texture_cache.store(key,texture)

# Only speculate on bundled roster photos. A local override or a special
# portrait must keep its normal priority and may never use a save path.
static func bundled_face_path(id: String) -> String:
	if not id.begins_with("npc_") or not id.trim_prefix("npc_").is_valid_int(): return ""
	if _texture_cache.lookup("facepack:"+id)!=null or FileAccess.file_exists("user://facepack/"+id+".webp"): return ""
	if Special.is_identity(id) or AthleteLife.DATA.has(id) or PortraitPack.replaces_illustration(id): return ""
	return "res://assets/facepack/"+id+".webp"

# Optional offline facepack; never fetch images while drawing the interface.
# Public NPC IDs are stable and alt accounts deliberately have no facepack lookup.
static func facepack_texture(id: String) -> Texture2D:
	if not Staff.PEOPLE.has(id) and (not id.begins_with("npc_") or not id.trim_prefix("npc_").is_valid_int()):
		return null
	var key := "facepack:" + id
	var cached := _texture_cache.lookup(key)
	if cached != null:
		return cached
	for base in ["user://facepack/","res://assets/facepack/"]:
		var path: String = base + id + ".webp"
		var texture: Texture2D = null
		# A private local override always wins. Only replace known ink art;
		# don't load the superseded WebP, or fall back to it if import failed.
		if base.begins_with("res://"):
			if Staff.PEOPLE.has(id):
				texture = StaffPhotos.texture(id)
				if texture != null:
					return _texture_cache.store(key, texture)
			if Special.is_identity(id) or AthleteLife.DATA.has(id):
				return null
			if PortraitPack.replaces_illustration(id):
				texture = _named_character(id)
				if texture == null:
					texture = PortraitPack.replacement(id)
				return _texture_cache.store(key, texture)
		if base.begins_with("res://") and ResourceLoader.exists(path,"Texture2D"):
			texture = ResourceLoader.load(path,"Texture2D") as Texture2D
		elif FileAccess.file_exists(path):
			var file := FileAccess.open(path,FileAccess.READ)
			if file == null or file.get_length() > 4194304:
				continue
			var image := Image.new()
			if image.load_webp_from_buffer(file.get_buffer(file.get_length())) == OK and not image.is_empty() and image.get_width() <= 2048 and image.get_height() <= 2048:
				texture = ImageTexture.create_from_image(image)
		if texture != null:
			return _texture_cache.store(key,texture)
	return null

static func _named_character(id: String) -> Texture2D:
	if Special.is_identity(id) and ResourceLoader.exists(ARTHAS_AVATAR,"Texture2D"):
		return ResourceLoader.load(ARTHAS_AVATAR,"Texture2D") as Texture2D
	var photo_path := "res://assets/characters/" + id + ".webp"
	if ResourceLoader.exists(photo_path,"Texture2D"):
		return ResourceLoader.load(photo_path,"Texture2D") as Texture2D
	return null

static func character_texture(id: String) -> Texture2D:
	var key := "character_art:" + id
	var cached := _texture_cache.lookup(key)
	if cached != null: return cached
	var custom := _named_character(id)
	if custom != null: return _texture_cache.store(key, custom)
	if AthleteLife.DATA.has(id):
		var athlete_path := "res://assets/characters/"+id+".svg"
		if ResourceLoader.exists(athlete_path,"Texture2D"):
			var crest := ResourceLoader.load(athlete_path,"Texture2D") as Texture2D
			if crest!=null: return _texture_cache.store(key,crest)
	# Preserve the original vector fallback if an asset import is unavailable.
	var source := CharacterArt.svg_for(id)
	return null if source.is_empty() else _texture(key,source)

static func portrait(id: String) -> Texture2D:
	# The supplied key is public identity *or* a public account seed. Never
	# resolve an alias, purchased account or new registration back to its owner.
	if id.begins_with("npc_scout_"):
		var tag := id.trim_prefix("npc_scout_")
		if Staff.SCOUT_IDS.has(tag):
			return portrait(Staff.SCOUT_IDS[tag])
		return logo(tag)
	var fallback_key := "portrait_fallback:" + id
	var cached := _texture_cache.lookup(fallback_key)
	if cached != null:
		return cached
	var photo := facepack_texture(id)
	if photo != null:
		return photo
	# Never use an unrelated generated face for a staff member.
	if id.begins_with("npc_staff_"):
		var member:Dictionary=Staff.PEOPLE.get(id,{})
		if not member.is_empty(): return logo(str(member.tag))
	# Custom characters and scouts can supply their own named WebP. The
	# legacy vector API is retained for explicit callers only, not automatic UI.
	if id.begins_with("npc_") and id.trim_prefix("npc_").is_valid_int():
		photo = _named_character(id)
	if photo == null:
		photo = PortraitPack.fallback(id)
	return _texture_cache.store(fallback_key, photo)

# Preserve all 30 explicitly chosen account icons and their original seeds.
# Automatic profiles and compact avatars share the same portrait.
static func avatar(id: String, choice: int = -1) -> Texture2D:
	if choice < 0:
		return portrait(id)
	var selected := posmod(choice,30)
	var key := "avatar_v3:" + id + ":" + str(selected)
	var cached := _texture_cache.lookup(key)
	if cached != null:
		return cached
	var rng := _rng(id + "/" + str(selected))
	var family := selected % 5
	var ink: String = COLORS[rng.randi_range(0,COLORS.size()-1)]
	var hair: String = HAIR[rng.randi_range(0,HAIR.size()-1)]
	var skin: String = SKINS[rng.randi_range(0,SKINS.size()-1)]
	var bg: String = ["#161e32","#27182c","#192a26","#30241d","#1c2035"][rng.randi_range(0,4)]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">'
	svg += '<rect width="128" height="128" rx="8" fill="%s"/><path d="M0 94L94 0H128V35L35 128H0Z" fill="%s" opacity=".22"/><circle cx="64" cy="58" r="44" fill="none" stroke="%s" stroke-width="2" opacity=".65"/>' % [bg,ink,ink]
	if family == 0:
		# Anime-inspired male portrait: angular fringe, eyes, jacket and high contrast.
		svg += '<path d="M12 128V111L45 88H83L116 111V128Z" fill="#222632"/><path d="M42 89L64 106L86 89L77 77H51Z" fill="%s"/><path d="M32 43Q32 17 64 17Q96 17 96 43L89 75L64 93L39 75Z" fill="%s"/><path d="M25 51L30 21L53 8L78 15L99 32L102 52L84 35L72 50L66 32L48 46L41 34Z" fill="%s"/><path d="M39 54L55 52L57 62L41 64ZM71 52L89 54L87 64L71 62Z" fill="#f3f5f8"/><path d="M47 54V63M79 54V63" stroke="%s" stroke-width="7"/><path d="M40 49L56 52M71 52L89 49" stroke="%s" stroke-width="3"/><path d="M59 77L69 77M64 62L61 70L66 70" fill="none" stroke="#6b4140" stroke-width="2"/><path d="M29 128L45 95L64 109L83 95L99 128" fill="none" stroke="%s" stroke-width="4"/>' % [skin,skin,hair,ink,hair,ink]
	elif family == 1:
		# Animal mascot: fox/cat with a colored sports crest.
		var fur: String = ["#ed9357","#e4d7b9","#7fa3c9","#b899df","#a4d5bb"][rng.randi_range(0,4)]
		svg += '<path d="M21 20L47 36L64 30L81 36L107 20L99 73L64 106L29 73Z" fill="%s" stroke="#151820" stroke-width="5"/><path d="M29 33L43 44L33 58ZM99 33L85 44L95 58Z" fill="%s"/><path d="M34 59L57 53L64 68L71 53L94 59L82 81L64 93L46 81Z" fill="#f4eee1"/><path d="M38 61L54 64M74 64L90 61" stroke="#1b2029" stroke-width="5" stroke-linecap="round"/><path d="M57 78L71 78L64 85Z" fill="#1b2029"/>' % [fur,ink]
	elif family == 2:
		# Geometric esports emblem, individual palette and angular silhouette.
		var tilt := rng.randi_range(-12,12)
		svg += '<g transform="rotate(%d 64 64)"><path d="M64 12L109 35L109 82L64 109L19 82L19 35Z" fill="#11151d" stroke="%s" stroke-width="5"/><path d="M64 26L94 47L80 50L89 78L64 99L39 78L48 50L34 47Z" fill="%s"/><path d="M39 44L64 59L89 44L64 81Z" fill="#f4f6fc"/></g>' % [tilt,ink,ink]
	elif family == 3:
		# Pixel-art avatar (integer rectangles, no image files).
		for y in range(10):
			for x in range(10):
				var color_value := bg
				if y in [1,2,3] and x>=2 and x<=7:
					color_value = hair
				elif y>=3 and y<=6 and x>=2 and x<=7:
					color_value = skin
				elif y>=7 and x>=1 and x<=8:
					color_value = ink
				if y==4 and x in [3,6]:
					color_value = "#121621"
				if y==6 and x in [4,5]:
					color_value = "#744744"
				svg += '<rect x="%d" y="%d" width="10" height="10" fill="%s"/>' % [14+x*10,8+y*10,color_value]
	else:
		# Sci-fi helmet / cyberpunk avatar.
		svg += '<path d="M25 45L40 19H88L103 45V82L82 108H46L25 82Z" fill="#293340" stroke="%s" stroke-width="4"/><path d="M31 49L44 36H84L97 49L91 70H37Z" fill="#101620"/><path d="M39 53L58 58L70 58L89 53L87 64H41Z" fill="%s"/><path d="M44 76L64 85L84 76L79 95H49Z" fill="#141b25"/><path d="M51 88H77" stroke="%s" stroke-width="3"/>' % [ink,ink,ink]
	# Decorative pixels must not encode a physical person number or a
	# reversible primary/alternate slot relationship.
	var fingerprint := posmod(("avatar-art-v3/"+id+"/"+str(selected)).hash(),1048576)
	svg += '<rect x="4" y="115" width="120" height="9" rx="2" fill="#10141c" opacity=".94"/>'
	for bit in range(20):
		if (fingerprint & (1 << bit)) != 0:
			svg += '<rect x="%d" y="117" width="4" height="5" fill="%s"/>' % [6+bit*6,ink]
	for bit in range(5):
		if (selected & (1 << bit)) != 0:
			svg += '<rect x="%d" y="5" width="4" height="4" fill="%s"/>' % [5+bit*6,ink]
	svg += '</svg>'
	return _texture(key,svg)

static func account_avatar(c: Dictionary, id: String, account_id: String = "") -> Texture2D:
	if id!="you":
		var accounts=load("res://scripts/faceit_accounts.gd")
		var is_alias := id.begins_with("npc_alt_")
		var row: Dictionary=accounts.alias_record(c,id) if is_alias else accounts.owner(c,id)
		var selection:=int(row.get("avatar_choice",row.get("faceit_avatar_choice",-1)))
		if selection<0:
			var portrait:=Portraits.texture(int(row.get("avatar_portrait",row.get("faceit_avatar_portrait",-1))))
			if portrait!=null: return portrait
		var public_seed := str(row.get("avatar_seed",row.get("faceit_avatar_seed",id)))
		# Even legacy aliases with an owner ID copied into their seed stay private.
		if is_alias and (public_seed == str(row.get("owner","")) or public_seed == accounts.owner_id(id)):
			public_seed = id
		return avatar(public_seed,selection)
	var state_value: Variant = c.get("faceit_accounts",{})
	var state: Dictionary = state_value if state_value is Dictionary else {}
	var key := str(state.get("active","main")) if account_id.is_empty() else account_id
	var own: Dictionary = state.get("own",{})
	var record: Dictionary = own.get(key,{})
	var choice := clampi(int(record.get("avatar_choice",-1)),-1,29)
	if record.has("avatar_seed"):
		if choice<0:
			var portrait:=Portraits.texture(int(record.get("avatar_portrait",-1)))
			if portrait!=null: return portrait
		return avatar(str(record["avatar_seed"]),choice)
	if choice < 0:
		var photo := Portraits.texture(Portraits.choice(c))
		if photo != null: return photo
	return avatar("you:"+str(c.get("player_name","ROOKIE"))+":"+key,choice)

static func faceit_banner() -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="144" viewBox="0 0 320 144"><rect width="320" height="144" fill="#151416"/><path d="M0 144L126 0H160L30 144ZM182 144L306 0H320V34L225 144Z" fill="#fc5a19" opacity=".12"/><path d="M65 0L12 61L45 144M275 0L310 83L266 144" stroke="#7b351c" fill="none" stroke-width="2"/><path d="M160 9L219 40L219 104L160 135L101 104L101 40Z" fill="#0c0c0e" stroke="#a43c12" stroke-width="5"/><path d="M160 24L204 48V96L160 120L116 96V48Z" fill="#1f1b1b" stroke="#ff641d" stroke-width="2"/><path d="M131 55L187 39L174 104L161 76Z" fill="#ff641d"/></svg>'
	return _texture("faceit_banner_v2",svg)

# Keep the team's label, index, keyboard navigation and All option intact.
static func club_option(choice: OptionButton, index: int, tag: String) -> void:
	if ClubMarks.resolve(tag).is_empty(): return
	choice.add_theme_constant_override("icon_max_width",20)
	choice.set_item_icon(index,logo(tag))
	choice.get_popup().set_item_icon_max_width(index,20)

static func club_button(button: Button, tag: String, extent: int = 22) -> void:
	if button.icon != null or ClubMarks.resolve(tag).is_empty(): return
	button.icon = logo(tag)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width",extent)
	button.add_theme_constant_override("h_separation",6)

static func has_club_mark(tag: String) -> bool:
	return _texture_cache.lookup("logo:"+tag)!=null

static func warm_club_mark(tag: String,image: Image) -> void:
	if image!=null and not has_club_mark(tag):
		_texture_cache.store("logo:"+tag,ImageTexture.create_from_image(image),true,true)

static func logo(tag: String) -> Texture2D:
	var canonical := ClubMarks.resolve(tag)
	if not canonical.is_empty(): tag = canonical
	var key := "logo:" + tag
	var cached := _texture_cache.lookup(key)
	if cached != null:
		return cached
	var supplied := ClubMarks.texture(tag)
	if supplied != null:
		return _texture_cache.store(key,supplied,true,true)
	# Keep authored shields and deterministic fallback for all other clubs.
	var rng := _rng(tag)
	var color: String = TEAM_COLORS.get(tag, COLORS[rng.randi_range(0, COLORS.size() - 1)])
	var shapes := {
		"POL":"M18 45L40 17L62 45L49 42L40 58L31 42Z",
		"LBC":"M16 27H30V53H60V65H16Z M37 20H61V44H37Z",
		"NTH":"M40 11L48 31L69 40L48 49L40 70L32 49L11 40L32 31Z",
		"VNT":"M13 21H29L40 48L51 21H67L40 67Z",
		"CDF":"M40 13L47 31L65 24L55 40L65 56L47 49L40 67L33 49L15 56L25 40L15 24L33 31Z",
		"ZHR":"M17 20H65L36 48H62L62 60H14L44 32H17Z",
		"NVP":"M14 64V16H27L53 45V16H66V64H53L27 35V64Z",
		"AUR":"M12 61L40 13L68 61H54L40 36L26 61Z M33 54H47L40 66Z",
		"VRX":"M13 17L40 43L67 17V34L49 52L67 69H49L40 60L31 69H13L31 52L13 34Z"
	}
	var shape: String = shapes.get(tag, "M15 22H30L40 39L50 22H65L48 52V67H32V52Z" if rng.randf() < 0.5 else "M13 39L40 13L67 39L40 67Z M28 39L40 51L52 39L40 27Z")
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 80 80"><path d="M40 3L73 15V49Q73 64 40 77Q7 64 7 49V15Z" fill="#111a28" stroke="%s" stroke-width="2"/><path d="%s" fill="%s" fill-rule="evenodd"/><path d="M15 17L40 8L65 17" stroke="#edf4ff" opacity=".38" fill="none"/></svg>' % [color,shape,color]
	return _texture(key, svg)

# Supports imported PCK textures and an unimported source checkout.
# Only raw bytes and private CPU pixels cross the worker boundary.
static func decode_map_photo(path: String) -> Image:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() > 0 and bytes.size() <= 4194304:
		var image := Image.new()
		var status := ERR_FILE_UNRECOGNIZED
		match path.get_extension().to_lower():
			"webp": status = image.load_webp_from_buffer(bytes)
			"png": status = image.load_png_from_buffer(bytes)
			"jpg", "jpeg": status = image.load_jpg_from_buffer(bytes)
		if status == OK and not image.is_empty() and image.get_width() <= 4096 and image.get_height() <= 4096:
			return image
	return null

static func map_photo(path: String) -> Texture2D:
	if FileAccess.file_exists(path):
		var image:=decode_map_photo(path)
		return ImageTexture.create_from_image(image) if image!=null else null
	if ResourceLoader.exists(path,"Texture2D"):
		return ResourceLoader.load(path,"Texture2D") as Texture2D
	return null

static func has_map_photo(path: String) -> bool:
	return _texture_cache.lookup("map-photo:"+path)!=null

# A foreground click can win the race. Keep the texture already on screen.
static func warm_map_photo(path: String, image: Image) -> void:
	if image==null or has_map_photo(path) or not path in MAP_PHOTOS.values(): return
	_texture_cache.store("map-photo:"+path,ImageTexture.create_from_image(image),false)

static func warm_imported_map(path: String, photo: Texture2D) -> void:
	if photo==null or has_map_photo(path) or not path in MAP_PHOTOS.values(): return
	_texture_cache.store("map-photo:"+path,photo,not photo is ImageTexture)

# MAP_PHOTOS is an immutable catalog, not a save-provided path. The same
# capture appears in the map list and decorative cards. Keep a single slot
# for the actual pixels; a generated fallback belongs to its own caller.
static func _bundled_map_photo(path: String) -> Texture2D:
	var key := "map-photo:" + path
	var cached := _texture_cache.lookup(key)
	if cached != null: return cached
	# map_photo creates single-level ImageTextures from JPEG, PNG and
	# WebP. Counting a nonexistent mip chain for all five 1080p photos
	# repeatedly evicted the ladder portraits. Imported textures keep the
	# conservative estimate, without a GPU readback to query their pixels.
	var photo:=map_photo(path)
	return _texture_cache.store(key,photo,not photo is ImageTexture)

static func _is_bundled_map_webp(path: String) -> bool:
	if not path.ends_with(".webp"): return false
	for map_name in MAP_PHOTOS:
		if MAP_PHOTOS[map_name]==path: return true
	return false

static func map_art(map_name: String) -> Texture2D:
	map_name = map_name.strip_edges().to_upper()
	var key := "map:" + map_name
	var cached := _texture_cache.lookup(key)
	if cached != null:
		return cached
	if MAP_PHOTOS.has(map_name):
		var photo := _bundled_map_photo(str(MAP_PHOTOS[map_name]))
		if photo != null:
			return photo
	# Keep deterministic original art only as an offline missing-file fallback.
	var colors := {"DUST II":["#dfba87","#487790","#f7dfb4"],"MIRAGE":["#be986c","#6d4c37","#e8c69a"],"INFERNO":["#bc7051","#633e39","#f3bb7e"],"ANCIENT":["#6d9d77","#2d554a","#b9bf95"],"NUKE":["#7796ac","#334d64","#c4d6db"],"ANUBIS":["#c8a05d","#7c593d","#f0ce84"]}
	var c: Array = colors.get(map_name, colors["MIRAGE"])
	var scene := ""
	match map_name:
		"DUST II":
			scene = '<path fill="%s" d="M0 42H9V22H36V42H72V30H141V50H165V22H188V37H215V118H0Z"/><path fill="%s" d="M4 20H39V25H4ZM161 18H193V24H161ZM64 26H146V33H64ZM0 90H215V118H0Z"/><path fill="#35525b" d="M15 28H20V36H15ZM25 28H30V36H25ZM170 29H178V37H170ZM79 93V71Q106 16 132 71V93Z"/><path fill="#8f5841" d="M72 96V66L89 73V98ZM140 96V66L123 73V98Z"/><path fill="#c15f38" d="M34 67H66V71H34ZM29 68L40 61V76Z"/><path fill="#775840" d="M167 72H194V100H167ZM146 89H169V110H146Z"/>' % [c[0],c[2]]
		"MIRAGE":
			scene = '<path d="M0 118V65H35V40H75V62H125V27H183V63H215V118Z" fill="%s"/><path d="M124 118V80Q154 39 184 80V118" fill="#28303b"/><path d="M29 65H81M117 64H192" stroke="%s" stroke-width="5"/><path d="M25 118V86H54V118M74 118V79H96V118" fill="#36303a"/>' % [c[0],c[2]]
		"INFERNO":
			scene = '<path d="M0 118V41L52 17L102 41V118Z M126 118V52L171 29L215 52V118Z" fill="%s"/><path d="M0 44L52 17L102 44M126 54L171 29L215 54" stroke="%s" stroke-width="8" fill="none"/><path d="M42 118V83Q54 66 66 83V118M150 118V77H174V118" fill="#3b2e31"/>' % [c[0],c[2]]
		"ANCIENT":
			scene = '<path d="M0 118V82L33 51H81L98 32H159L188 74L215 84V118Z" fill="%s"/><path d="M94 118V75H149V118M103 75V55H140V75M115 55V40H128V55" fill="%s"/><path d="M18 82H86M157 85H199M101 76H147" stroke="#263c36" stroke-width="5"/><path d="M0 65L21 23L32 66M183 70L204 19L215 68" fill="#35694f"/>' % [c[0],c[2]]
		"NUKE":
			scene = '<path d="M0 118V59H55V42H151V73H215V118Z" fill="%s"/><path d="M76 118V62H130V118M15 83H42V101H15Z" fill="#293d4d"/><path d="M146 118V28H161V118M172 118V16H187V118" fill="%s"/><path d="M55 42H151M0 60H55" stroke="#d7a454" stroke-width="4"/>' % [c[0],c[2]]
		"ANUBIS":
			scene = '<path d="M0 118V57H45V27H78V118M125 118V27H158V57H215V118" fill="%s"/><path d="M72 48H132L142 58H62Z" fill="%s"/><path d="M85 118V69H97V118M109 118V69H121V118" fill="%s"/><path d="M0 110L215 110V118H0Z" fill="#348c9a"/>' % [c[0],c[2],c[2]]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="240" height="132" viewBox="0 0 215 118"><rect width="215" height="118" fill="%s"/><circle cx="164" cy="25" r="18" fill="%s" opacity=".6"/>%s<path d="M0 107H215V118H0Z" fill="#101821" opacity=".35"/><path d="M6 6H209V112H6Z" fill="none" stroke="#ffffff" opacity=".19"/></svg>' % [c[1],c[2],scene]
	return _texture(key, svg)

# Decorative textures must never be compile-time dependencies. A source
# checkout can read WebP directly, even before the editor imports it.
static func optional_webp(path: String, fallback_map: String) -> Texture2D:
	var key := "optional:" + path
	var cached := _texture_cache.lookup(key)
	if cached != null:
		return cached
	if _is_bundled_map_webp(path):
		var photo := _bundled_map_photo(path)
		if photo != null: return photo
	# Non-catalog assets and a broken development checkout still use
	# the original validation and per-caller fallback below.
	var texture: Texture2D = null
	if FileAccess.file_exists(path):
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.size()>=12 and bytes.slice(0,4).get_string_from_ascii()=="RIFF" and bytes.slice(8,12).get_string_from_ascii()=="WEBP":
			var image := Image.new()
			if image.load_webp_from_buffer(bytes)==OK and not image.is_empty():
				texture = ImageTexture.create_from_image(image)
	elif ResourceLoader.exists(path,"Texture2D"):
		texture = ResourceLoader.load(path,"Texture2D") as Texture2D
	if texture==null:
		texture = map_art(fallback_map)
	if texture==null:
		var placeholder := Image.create_empty(240,136,false,Image.FORMAT_RGBA8)
		placeholder.fill(Color("#202a36"))
		placeholder.fill_rect(Rect2i(12,104,216,8),Color("#e97832"))
		texture = ImageTexture.create_from_image(placeholder)
	return _texture_cache.store(key,texture)

static func aim_art(mode: String) -> Texture2D:
	var files := {"RIFLE":"rifle","PISTOL":"pistol","AWP":"awp"}
	var maps := {"RIFLE":"MIRAGE","PISTOL":"INFERNO","AWP":"NUKE"}
	return optional_webp("res://assets/aim/"+str(files.get(mode,"rifle"))+".webp",str(maps.get(mode,"MIRAGE")))

# Decorative arena previews are optional, including in an unimported checkout.
static func aim_arena_art(mode: String, source_path: String = "") -> Texture2D:
	var files := {"RIFLE":"rifle","PISTOL":"pistol","AWP":"awp"}
	var path := source_path if not source_path.is_empty() else "res://assets/aim/arena_"+str(files.get(mode,"rifle"))+".svg"
	var key := "arena:"+path
	var cached := _texture_cache.lookup(key)
	if cached != null: return cached
	var texture: Texture2D = null
	if ResourceLoader.exists(path,"Texture2D"):
		texture = ResourceLoader.load(path,"Texture2D") as Texture2D
	if texture==null and FileAccess.file_exists(path):
		var source := FileAccess.get_file_as_string(path)
		if source.strip_edges().begins_with("<svg"):
			var image := Image.new()
			if image.load_svg_from_string(source)==OK and not image.is_empty():
				texture=ImageTexture.create_from_image(image)
	if texture!=null: return _texture_cache.store(key,texture)
	return aim_art(mode)

static func view(texture: Texture2D, dimensions: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	if texture != null and texture.has_meta(&"portrait_mips"):
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.custom_minimum_size = dimensions
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


const NAV_GLYPHS := {
	"OVERVIEW": '<path d="M3 11 12 3 21 11V21H15V14H9V21H3Z"/>',
	"FACEIT": '<circle cx="12" cy="12" r="7"/><path d="M12 2V7M12 17V22M2 12H7M17 12H22"/>',
	"AIM": '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="3"/><path d="M12 1V5M12 19V23M1 12H5M19 12H23"/>',
	"ROSTER": '<circle cx="12" cy="7" r="3"/><path d="M6 21V17Q6 13 12 13T18 17V21M3 14Q1 15 1 19M21 14Q23 15 23 19"/><circle cx="4" cy="9" r="2"/><circle cx="20" cy="9" r="2"/>',
	"SCENE": '<path d="M7 3H17V11Q17 16 12 16T7 11ZM7 5H3V8Q3 12 7 12M17 5H21V8Q21 12 17 12M12 16V21M7 21H17"/>',
	"TRAINING": '<path d="M8 12H16M5 6H8V18H5ZM16 6H19V18H16ZM2 9H5V15H2ZM19 9H22V15H19Z"/>',
	"LADDER": '<path d="M3 15H7V21H3ZM10 10H14V21H10ZM17 3H21V21H17Z"/>',
	"STATS": '<path d="M11 3A9 9 0 1 0 21 13H11ZM14 2V10H22A8 8 0 0 0 14 2Z"/>',
	"CAREER": '<path d="M3 7H21M17 3 21 7 17 11M21 17H3M7 13 3 17 7 21"/>',
	"TOURNAMENTS": '<path d="M7 3H17V11Q17 16 12 16T7 11ZM7 5H3V9Q3 12 7 12M17 5H21V9Q21 12 17 12M12 16V21M7 21H17"/><path d="M10 8H14"/>',
	"SOCIAL": '<circle cx="9" cy="7" r="4"/><path d="M2 21V17Q2 12 9 12T16 17V21M16 3Q22 4 20 10M18 13Q23 14 23 21"/>',
	"LIVE": '<path d="M8 5 19 12 8 19Z"/><circle cx="12" cy="12" r="10"/>',
	"NEWS": '<path d="M4 4H20V20H4Z M7 8H17 M7 12H17 M7 16H13"/>',
	"INBOX": '<path d="M4 17H20L18 14V9A6 6 0 0 0 6 9V14ZM9 20Q12 23 15 20"/>',
	"MENU": '<circle cx="12" cy="12" r="4"/><path d="M9 2H15L16 5 19 6 22 10 20 12 22 14 19 18 16 19 15 22H9L8 19 5 18 2 14 4 12 2 10 5 6 8 5Z"/>',
	"CALENDAR": '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10H21M7 2V7M17 2V7M8 14H11M14 14H17M8 17H11"/>',
	"AWARDS": '<circle cx="12" cy="9" r="6"/><path d="M8 14 5 22 12 19 19 22 16 14"/>',
	"FACEIT_SEASON": '<path d="M4 3Q0 14 9 19L12 21 15 19Q24 14 20 3M5 8 8 10M5 13 9 14M19 8 16 10M19 13 15 14M12 3 13 6 16 6 14 8 15 11 12 9 9 11 10 8 8 6 11 6Z"/>',
}

static func nav_icon(id: String, active: bool = false) -> Texture2D:
	var key := "nav:" + id + (":on" if active else ":off")
	var cached := _texture_cache.lookup(key)
	if cached != null:
		return cached
	var ink := "#c4f447" if active else "#bbd0e4"
	var body: String = NAV_GLYPHS.get("MARKET" if id in ["SKIN_MARKET","DARKNET"] else id, NAV_GLYPHS["OVERVIEW"])
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 24 24"><g fill="none" stroke="%s" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % [ink, body]
	return _texture(key,svg)

# Generated mipmaps belong to the immutable bundled texture, not the page.
static func cached_skin_preview(path: String) -> Texture2D:
	return _texture_cache.lookup("skin-preview:"+path)

static func skin_preview(path: String,source: Texture2D=null) -> Texture2D:
	var key:="skin-preview:"+path
	var cached:=cached_skin_preview(path)
	if cached!=null: return cached
	var texture:=source if source!=null else load(path) as Texture2D
	if texture and not texture.has_mipmaps():
		var img:=texture.get_image()
		if img and not img.is_compressed() and img.generate_mipmaps()==OK:
			texture=ImageTexture.create_from_image(img)
	return _texture_cache.store(key,texture) if texture!=null else null
