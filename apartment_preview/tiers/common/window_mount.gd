extends Node3D
const Batch:=preload("res://apartment_preview/shell/batch.gd")
const Palette:=preload("res://apartment_preview/shell/palette.gd")
const Windows:=preload("res://apartment_preview/shell/windows.gd")
var rules:Dictionary

func _ready() -> void:
	var shell:=get_parent().get_node("Shell") as Node3D
	if shell.has_method("owns_exterior_windows") and bool(shell.call("owns_exterior_windows")):return
	var batch:=Batch.new(shell,Palette.make())
	var fitter:=Windows.new()
	fitter.g=batch
	fitter.host=shell
	for zone:String in ["room","kitchen"]:
		var a:Dictionary=rules.windows[zone]
		batch.begin("Integrated%sWindow"%zone.capitalize())
		var left:float=a.from
		var right:float=a.to
		fitter._window(left,right,.52 if zone=="room" else .565,.018 if zone=="room" else .0,zone)
		var center:float=(left+right)*.5
		var width:float=minf(right-left-.22,1.08)
		if rules.id!=&"middle":fitter._heating(center,width,10,right+.051,zone=="room")
		batch.flush()
