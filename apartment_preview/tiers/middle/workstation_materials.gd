extends "res://apartment_preview/tiers/high/pc/finish.gd"
## Only the Middle room uses these materials. Raw sources survive a clean
## project followed by the same import/export fallback as the starter room.
const Middle:=preload("res://apartment_preview/tiers/middle/middle_palette.gd")
const OWN:={"display":"desk_screen","post":"desk_post","start":"desk_start","keytops":"keytops_dark"}
const FIXTURE_TEXTURE_ROOT := "res://apartment_preview/tiers/middle/finish/"
var own_palette:Middle=Middle.new()
var own_maps:Dictionary={}

func _image(id:String) -> Texture2D:
	if id not in OWN:
		return super._image(id)
	if own_maps.has(id):
		return own_maps[id]
	var path := FIXTURE_TEXTURE_ROOT+String(OWN[id])+".webp"
	var image := Image.new()
	if FileAccess.file_exists(path) and image.load_webp_from_buffer(FileAccess.get_file_as_bytes(path))==OK:
		image.generate_mipmaps()
		var value := ImageTexture.create_from_image(image)
		value.resource_name="MiddleFixture "+id
		own_maps[id]=value
		return value
	if ResourceLoader.exists(path):
		var value := load(path) as Texture2D
		own_maps[id]=value
		return value
	return super._image(id)

func get_surface(id:String) -> StandardMaterial3D:
	match id:
		"middle_shaft": return own_palette.get_surface("steel")
		"middle_cloth": return own_palette.get_surface("cloth")
		"middle_wood": return own_palette.get_surface("oak")
		"middle_stone": return own_palette.get_surface("stone")
		"laminate": return own_palette.get_surface("laminate")
		"middle_abs": return own_palette.get_surface("abs")
		"middle_ink": return own_palette.get_surface("void")
	return super.get_surface(id)
