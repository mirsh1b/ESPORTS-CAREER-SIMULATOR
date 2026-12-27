extends SceneTree
## Layout regression for the embedded season page. No career or simulation.
const Board = preload("res://mockups/faceit_season/season_board.gd")
const ROLES := ["ЭНТРИ","СНАЙПЕР","РИФЛЕР","КАПИТАН","САППОРТ","—"]

func _initialize() -> void:
	_run.call_deferred()

func _settle() -> void:
	for i in 5: await process_frame

func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var board := Board.new()
	root.add_child(board)
	# Available logical space after the career shell, site navigation and title.
	board.size = Vector2(1845,915)
	var data := []
	for i in 21:
		data.append({"rank":i+1, "id":str(i), "name":"Игрок с длинным ником %d"%i,
			"role":ROLES[i%ROLES.size()], "elo":3400-i, "gain":20-i,
			"played":20, "sample":20, "own":false, "wins":12, "losses":8})
	board.configure(data,{"embedded":true,"days_left":141,"days_total":182})
	await _settle()
	assert(board.body.get_child_count()==20)
	assert(board.body.size.y<=board.table_scroll.size.y,"Twenty rows must fit above the pager")
	for i in ROLES.size():
		var row := board.body.get_child(i).get_child(0)
		var role := row.get_child(2).get_child(-1) as Label
		assert(role.text==ROLES[i].capitalize())
		var text_width := role.get_theme_font("font").get_string_size(role.text, HORIZONTAL_ALIGNMENT_LEFT, -1, role.get_theme_font_size("font_size")).x
		assert(role.size.x>=text_width,"Role caption clipped beside icon: "+role.text)
		assert(row.get_child(1).size.x<row.size.x/4,"Long name displaced the numeric columns")
	board.set_page(1)
	await _settle()
	assert(board.body.get_child_count()==1)
	board.select_preview(board.rows.back())
	await _settle()
	assert(board.selected_id=="20" and board.player_banner.get_child_count()==1)
	board.size=Vector2(1200,915)
	await _settle()
	board.select_preview(board.rows[0])
	await _settle()
	assert(board.close_inspector.is_visible_in_tree() and not board.table_frame.is_visible_in_tree())
	board.close_inspector.pressed.emit()
	await _settle()
	assert(board.table_frame.is_visible_in_tree())
	print("PASS: season layout, role captions, pagination, player banner and compact navigation")
	quit()
