extends SceneTree
## Offline art tool only. Renders transparent collection thumbnails from the same
## real mesh/materials/camera as the inspector. No career or catalogue is opened.
const Viewer=preload("res://scripts/hltv_teams/heritage/trophy_view.gd")
const Design=preload("res://scripts/hltv_teams/heritage/award_design.gd")
const EXAMPLES:=["IEM Cologne","BLAST Rivals","ESL Pro League","CCT Global Finals","RES Regional Champions","United21","Premier Cup","Архив"]
func _initialize()->void:_bake.call_deferred()
func _bake()->void:
	var out:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--award-output="):out=arg.trim_prefix("--award-output=")
	if DisplayServer.get_name()=="headless" or not out.is_absolute_path():push_error("Нужны графический Godot и отдельная --award-output=/папка");quit(1);return
	DirAccess.make_dir_recursive_absolute(out)
	var view:=Viewer.new();root.add_child(view);view.size=Vector2(256,224)
	for title in EXAMPLES:
		var example:={"key":"art:"+title,"name":title,"edition":1}
		if view.stage==null:view.setup(example)
		else:view.show_edition(example)
		view.engraving.hide() # Edition identity is drawn from the real record by the UI.
		view._redraw();await RenderingServer.frame_post_draw
		await process_frame
		view.stage.size=Vector2i(672,588);view.stage.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var frame:=view.stage.get_texture().get_image()
		if frame==null or frame.is_empty():push_error("Нет кадра модели");quit(1);return
		frame.resize(224,196,Image.INTERPOLATE_LANCZOS)
		var path:=out.path_join(Design.family(title)+".webp")
		if frame.save_webp(path,false,.94)!=OK:push_error("Не удалось сохранить "+path);quit(1);return
	view.queue_free();await process_frame;quit()
