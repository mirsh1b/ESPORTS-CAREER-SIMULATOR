extends "res://apartment_preview/room/blackout.gd"
## Only move the gathered, exterior selvedge. The moving grasp and full
## centre overlap retain the stock pattern and pressure/pose contract.
func _outer(v:float) -> float:
	var original:=super._outer(v)
	return original-.091 if _sign>0. else original
