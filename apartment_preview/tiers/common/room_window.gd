extends "res://apartment_preview/room/textiles.gd"
## Only the aperture dressing lives in this scaled fixture. The original
## carpet from the first apartment is not copied into a different footprint.
const Narrow := preload("res://apartment_preview/tiers/common/slim_blackout.gd")
var narrow_right:=false

func populate() -> void:
	level=1 if ProjectSettings.get_setting("apartment/curtain_level",2)==1 else 2
	_cornice()
	if level==1:
		Ordinary.new().assemble(root,mats,"OriginalCurtains",101)
	else:
		for side in 2:
			var panel_art: Blackout=Narrow.new() if narrow_right and side==1 else Blackout.new()
			panel_art.set_side(bool(side))
			panel_art.assemble(root,mats,"DrapeEast" if side else "DrapeWest",101+side)
			_panels.append(panel_art)
	for side in 2:
		_tulle(bool(side))
	_plant()

func restore_stop(value:bool) -> void:
	if level!=2:return
	closed=value
	moving=true
	_time=TOUCH
	advance(DURATION)
