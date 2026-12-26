extends SceneTree
const Layout = preload("res://scripts/faceit_monthly_layout.gd")
func _initialize()->void:
	for w in [320.0,400.0,559.0,560.0,579.0,580.0,649.0,650.0,849.0,850.0,879.0,880.0,949.0,950.0,1149.0,1150.0,1239.0,1240.0,1370.0,1389.0,1390.0,1449.0,1450.0,1920.0,2560.0]:
		var main:=Layout.board_width(w);var side:=Layout.side_width(w)
		if Layout.two_columns(w):
			assert(main+side+Layout.GAP==w and main-28>=905 and side>=384)
		else:assert(main==w and side==w)
		var cols:=Layout.card_columns(w)
		assert((w-11*(cols-1))/cols>=280)
	for point in [580,858,880,900,1390,1450]:
		assert(Layout.band(point-1+Layout.GUTTER)!=Layout.band(point+Layout.GUTTER))
	print("PASS monthly leaderboard: 25 board, rail and card widths; breakpoint reflow")
	quit()
