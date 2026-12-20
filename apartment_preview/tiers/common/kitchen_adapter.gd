extends "res://apartment_preview/kitchen/kitchen.gd"
## Keep every calibrated Kitchen pose in appliance coordinates. Food,
## collision test and moving hands continue to sample global camera space.
const Spec := preload("res://apartment_preview/tiers/spec.gd")
var tier_id := Spec.MIDDLE

func _ready() -> void:
	transform=Spec.frame(tier_id,"fridge")
	super._ready()

func get_apt_station() -> Dictionary:
	var s:=super.get_apt_station()
	s["fixture_frame"]=global_transform
	s["lean"]=global_basis*s.lean
	return s

func _furnish(c:Craft) -> void:
	if tier_id==Spec.MIDDLE:
		# A separate fitted kitchen: cooler veneer, grey-blue linen and a
		# less yellow worktop within the same mechanically calibrated banks.
		_tint(c,"oak",Color("aebfc2"),.55)
		_tint(c,"birch",Color("b8c5c6"),.44)
		_tint(c,"paint",Color("c4d2d3"),.60)
		_tint(c,"cotton",Color("bac6c7"),.53)
		_tint(c,"enamel_mint",Color("c3cbca"),.44)
		const GALLEY:="res://apartment_preview/tiers/middle/galley_style.gd"
		const DINING:="res://apartment_preview/tiers/middle/dining_style.gd"
		# Both authored pieces ship together. Never remove the existing
		# furniture unless both new builders are present and loadable.
		if ResourceLoader.exists(GALLEY,"Script") and ResourceLoader.exists(DINING,"Script"):
			var cabinets:=load(GALLEY) as Script
			var table:=load(DINING) as Script
			if cabinets and table and cabinets.can_instantiate() and table.can_instantiate():
				Wares.set_palette(c)
				cabinets.new().build(self,c)
				table.new().build(self,c)
				return
	super._furnish(c)

func _tint(c:Craft,key:String,tint:Color,weight:float) -> void:
	var source:=c.materials.get(key) as StandardMaterial3D
	if source==null:return
	var material:=source.duplicate() as StandardMaterial3D
	material.albedo_color=source.albedo_color.lerp(source.albedo_color*tint,weight)
	c.materials[key]=material
