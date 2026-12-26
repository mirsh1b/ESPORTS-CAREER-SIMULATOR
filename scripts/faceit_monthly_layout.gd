extends RefCounted
## Inputs are allocated logical widths (including the shared FACEIT gutter).
const GUTTER := 26.0
const GAP := 12.0
const BOARD_SHARE := 0.715

static func content_width(ui)->float:return preload("res://scripts/interface_ui.gd").workspace_size(ui).x
static func two_columns(width:float)->bool:return width>=1390.0
static func board_width(width:float)->float:return floorf((width-GAP)*BOARD_SHARE) if two_columns(width) else width
static func side_width(width:float)->float:return width-board_width(width)-GAP if two_columns(width) else width
static func card_columns(width:float)->int:return 4 if width>=1450 else 2 if width>=580 else 1
static func band(allocated:float)->int:
	var w:=maxf(1,allocated-GUTTER);var main:=board_width(w);var side:=side_width(w)
	var code:=card_columns(w)
	for flag in [two_columns(w),w>=880,main-28>=830,main>=900,side>=580,side>=730]:
		code=2*code+int(flag)
	return code
