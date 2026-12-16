extends SceneTree

# Native picker controls, no main menu, career, saved profiles or game world.
const Portraits = preload("res://scripts/player_portraits.gd")
const OMITTED := 18
const FIRST := 2
const CHOICE := 27
var _confirmed := -1

func _initialize() -> void:
	call_deferred("_run")

func _image_signature(texture: Texture2D) -> Dictionary:
	var image := texture.get_image()
	assert(image!=null and not image.is_empty() and image.get_size()==Vector2i(512,512))
	var hash := HashingContext.new()
	assert(hash.start(HashingContext.HASH_SHA256)==OK)
	assert(hash.update(image.get_data())==OK)
	return {"width":texture.get_width(),"height":texture.get_height(),"format":int(image.get_format()),
		"mipmaps":image.has_mipmaps(),"alpha":int(image.detect_alpha()),"pixels_sha256":hash.finish().hex_encode()}

func _memory() -> Dictionary:
	var result := Portraits.cache_metrics().duplicate()
	result["static_bytes"] = int(OS.get_static_memory_usage())
	var status := FileAccess.open("/proc/self/status",FileAccess.READ)
	if status!=null:
		for _line in range(128):
			var content := status.get_line()
			if content.begins_with("VmRSS:") or content.begins_with("VmHWM:"):
				result[content.get_slice(":",0)] = int(content.get_slice(":",1).strip_edges().get_slice(" ",0))*1024
			if status.eof_reached(): break
	return result

func _retained(references: Array[WeakRef]) -> int:
	var count := 0
	for ref in references:
		if ref!=null and ref.get_ref()!=null: count+=1
	return count

func _verify_cap() -> void:
	var metrics := Portraits.cache_metrics()
	assert(int(metrics["entries"])<=12 and int(metrics["limit_entries"])==12)
	assert(int(metrics["estimated_bytes"])<=16*1024*1024 and int(metrics["limit_bytes"])==16*1024*1024)

func _open(owner: Control,previous: Array[WeakRef],missing: bool,confirm: bool,stage: int) -> Dictionary:
	var before := _memory()
	var live_before := _retained(previous)
	var started := Time.get_ticks_usec()
	Portraits.open_picker(owner,FIRST,true,func(index: int): _confirmed=index)
	var open_us := Time.get_ticks_usec()-started
	var after := _memory()
	var dialog := owner.find_child("PlayerPortraitDialog",false,false) as ConfirmationDialog
	assert(dialog!=null and dialog.visible)
	var grid := dialog.find_child("PlayerPortraitGrid",true,false) as GridContainer
	var preview := dialog.find_child("PlayerPortraitPreview",true,false) as TextureRect
	assert(grid!=null and grid.get_child_count()==Portraits.COUNT and preview!=null)
	assert(dialog.get_ok_button().disabled==missing)
	assert(preview.texture==(grid.get_child(FIRST) as Button).icon)
	var refs: Array[WeakRef] = []
	var signatures := []
	var distinct := {}
	var reused := 0
	for index in range(Portraits.COUNT):
		var card := grid.get_child(index) as Button
		assert(card!=null and str(card.name)=="PlayerPortrait%d"%index)
		assert(card.disabled==(missing and index==OMITTED))
		assert(card.button_pressed==(index==FIRST))
		var texture := card.icon
		if missing and index==OMITTED:
			assert(texture==null)
			signatures.append(null)
			refs.append(null)
		else:
			assert(texture!=null)
			var ref := weakref(texture) as WeakRef
			if index<previous.size() and previous[index]!=null and previous[index].get_ref()==texture:
				reused+=1
			distinct[texture.get_instance_id()]=true
			refs.append(ref)
			signatures.append(_image_signature(texture))
	assert(distinct.size()==Portraits.COUNT-int(missing))
	var chosen := grid.get_child(CHOICE) as Button
	chosen.set_pressed_no_signal(true)
	chosen.pressed.emit()
	assert(preview.texture==chosen.icon and chosen.text.begins_with("✓"))
	assert(not (grid.get_child(FIRST) as Button).text.begins_with("✓"))
	_verify_cap()
	if confirm:
		assert(not missing and not dialog.get_ok_button().disabled)
		dialog.confirmed.emit()
	else:
		dialog.get_cancel_button().pressed.emit()
	print("PORTRAIT_GALLERY_PHASE ",JSON.stringify({
		"stage":stage,"opening_us":open_us,"live_before":live_before,"reused":reused,
		"before":before,"after":after,"distinct_tiles":distinct.size(),"signatures":signatures,
	}))
	return {"refs":refs,"reused":reused,"live_before":live_before}

func _run() -> void:
	var flags := OS.get_cmdline_user_args()
	var missing := "--omit-one" in flags
	var measure := "--measure" in flags
	Portraits.clear_cache()
	var owner := Control.new()
	root.add_child(owner)
	await process_frame
	var refs: Array[WeakRef] = []
	for stage in range(1,2 if missing else 4):
		var entry := _open(owner,refs,missing,not missing and stage==3,stage)
		if not measure and stage>1:
			assert(int(entry["live_before"])>0 and int(entry["reused"])==int(entry["live_before"]))
		refs=entry["refs"]
		await process_frame
		await process_frame
		assert(owner.find_child("PlayerPortraitDialog",false,false)==null)
		assert(_confirmed==(CHOICE if stage==3 else -1))
		_verify_cap()
		assert(_retained(refs)==int(Portraits.cache_metrics()["entries"]))
		print("PORTRAIT_GALLERY_CLOSED ",JSON.stringify({"stage":stage,"live":_retained(refs),"memory":_memory()}))
	Portraits.clear_cache()
	assert(_retained(refs)==0 and int(Portraits.cache_metrics()["estimated_bytes"])==0)
	owner.free()
	print("PASS: native gallery selection, confirmation and close; only bounded cached textures survive until clear")
	quit(0)
