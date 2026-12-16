extends SceneTree

# Independent image/cache fixture; no profile, save, game screen or match.
const Pack = preload("res://scripts/npc_portrait_pack.gd")
const RAW := "res://assets/characters/raw_atlas_fixture.webp"
const WRONG_SIZE := "res://assets/characters/small_atlas_fixture.webp"
const MISSING := "res://assets/characters/missing_atlas_fixture.webp"
const EXPECTED := {
	Pack.STAGE: ["stage_identity.webp-70151fdad7c89cafdea48dba937aff64","b1398e4f7161d13fa8d8905c15287cd36810e47800c4d7928b7ecd660538acc5",48,160,"3619a76665528859f75eef362940049cd42ca62b1399f72ea8ea3168b40dcfb4"],
	Pack.ARENA: ["arena_identity.webp-8dbaef712b05bee548ba65326af21def","1893b0b109c19c9d3b3123ee0e77a9c875cf9e7c473acf6b6b09b314e8d839f2",35,160,"33a8ee8e3fd675a0a866c9bbfed53ce7628679615288cf065d9e93909f056b06"],
	Pack.STUDIO: ["roster_studio.webp-647b5e2d768195c8436ec0b0d4f0d5a8","10b33d2842564ad352c33261a1dbecd2ee9a7a6ee8457e18b37ce012170e3440",1,176,"e5bc44a076a4ffafff80e6cdde873af36386c355707da311f2ed63803200895d"],
}

func _hash(image: Image) -> String:
	var digest := HashingContext.new()
	assert(digest.start(HashingContext.HASH_SHA256)==OK)
	assert(digest.update(image.get_data())==OK)
	return digest.finish().hex_encode()

func _imported(legacy: bool,pack_only: bool) -> void:
	for path: String in EXPECTED:
		var row: Array = EXPECTED[path]
		if pack_only:
			var artifact: String = "res://.godot/imported/"+str(row[0])
			assert(not FileAccess.file_exists(path))
			assert(FileAccess.file_exists(artifact+(".ctex" if legacy else ".image")))
			assert(not FileAccess.file_exists(artifact+(".image" if legacy else ".ctex")))
		var imported := ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
		assert((legacy and imported is Texture2D) or (not legacy and imported is Image))
		imported=null
		var sheet := Pack._sheet(path)
		assert(sheet!=null and sheet.get_size()==Vector2i(1254,1254))
		assert(sheet.get_format()==Image.FORMAT_RGB8 and not sheet.has_mipmaps())
		assert(_hash(sheet)==str(row[1]))
		var texture := Pack._tile(path,int(row[2]),int(row[3]))
		assert(texture!=null and texture.has_meta(&"portrait_mips"))
		var tile := texture.get_image()
		assert(tile!=null and tile.has_mipmaps() and _hash(tile)==str(row[4]))
	print("PASS: three NPC atlas sheets and representative mipmapped tiles, mode ", "legacy Texture2D" if legacy else "CPU Image")

func _negative() -> void:
	assert(not FileAccess.file_exists(WRONG_SIZE) and ResourceLoader.exists(WRONG_SIZE))
	assert(not FileAccess.file_exists(MISSING) and not ResourceLoader.exists(MISSING))
	assert(FileAccess.file_exists(RAW) and not ResourceLoader.exists(RAW))
	assert(Pack._sheet(WRONG_SIZE)==null and Pack._sheet(MISSING)==null)
	assert(Pack._tile(WRONG_SIZE,0,160)==null and Pack._tile(MISSING,0,160)==null)
	var raw := Pack._sheet(RAW)
	assert(raw!=null and _hash(raw)==str(EXPECTED[Pack.STAGE][1]))
	# Force only the same null cache entry an absent first sheet produces.
	Pack._sheets[Pack.STAGE]=null
	var stage_seed := ""
	for index in range(120):
		var key := "atlas-fallback-test-%d"%index
		if posmod(key.hash(),85)<49:
			stage_seed=key
			break
	assert(not stage_seed.is_empty())
	var fallback := Pack.fallback(stage_seed)
	assert(fallback!=null and fallback==Pack._tile(Pack.ARENA,posmod(stage_seed.hash(),85)%36,160))
	print("PASS: wrong-size and missing atlases rejected, raw and alternate sheet fallback intact")

func _initialize() -> void:
	var flags := OS.get_cmdline_user_args()
	if "--negative-atlas" in flags:
		_negative()
	else:
		_imported("--legacy-atlas" in flags,"--pck-atlas" in flags)
	Pack.clear_cache()
	assert(Pack._sheets.is_empty() and Pack._live_tiles.is_empty())
	quit(0)
