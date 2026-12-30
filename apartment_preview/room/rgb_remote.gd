extends Node3D
## A latching desk switch. It remembers the selection even while the PC is off.
signal changed
var enabled:=true
var powered:=false
var button:Node3D
var _press:Tween

func _ready() -> void:
	add_to_group("apt_station")

func get_apt_station() -> Dictionary:
	return {"id":"rgb_desk","target":global_position,"radius":1.42,"enabled":enabled,
		"label":"Выключить RGB" if enabled else "Включить RGB"}

func restore_stop(value:bool) -> void:
	if _press:_press.kill()
	enabled=value
	button.position.y=0. if enabled else -.0018
	changed.emit()

func apt_interact(player:Node) -> bool:
	enabled=not enabled
	if _press:_press.kill()
	_press=create_tween()
	_press.tween_property(button,"position:y",-.0036,.055)
	_press.tween_property(button,"position:y",0. if enabled else -.0018,.105).set_trans(Tween.TRANS_SINE)
	changed.emit()
	if is_instance_valid(player):
		if player.has_method("sound_effect"):player.call("sound_effect","power",global_position,-12.,1.24)
		if player.has_method("notice"):
			var text:="Подсветка включена" if enabled else "Подсветка выключена"
			if enabled and not powered:text="Подсветка включится при запуске ПК"
			player.call("notice",text,1.35)
	return true
