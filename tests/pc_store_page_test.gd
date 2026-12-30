extends SceneTree

const Page:=preload("res://scripts/pc_store_page.gd")
const Store:=preload("res://scripts/pc_store.gd")

class ShopHost extends Control:
	var career:={"day":12,"pro_career":{"balance":8700},"pc_setup_version":Store.SETUP_VERSION}
	var page_container:=VBoxContainer.new()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	create_timer(25.).timeout.connect(func():quit(1))
	var host:=ShopHost.new()
	root.add_child(host)
	host.add_child(host.page_container)
	Page.build(host)
	var page:=host.page_container.get_child(0) as Page
	var before:=host.career.duplicate(true)
	for width in [2105,1560]:
		host.page_container.size=Vector2(width,0)
		var frame:=Rect2()
		for parts in [false,true]:
			page.categories.get_child(int(parts)).pressed.emit()
			for tier in range(1,Store.MAX_TIER+1):
				page.preview_tabs.get_child(tier-1).pressed.emit()
				for i in 4:await process_frame
				assert(page.content.vertical==(width<1830))
				assert(page.size.x<=width)
				assert(page.preview==tier and page.picture.texture.get_size()==Vector2(2400,1680))
				assert(page.picture.texture.resource_path.ends_with("rig-%d.webp"%tier))
				if tier==1:frame=page.picture.get_rect()
				assert(frame==page.picture.get_rect())
				assert(page.package_cost==Store.price({},Store.PACKAGES[tier],tier))
				assert(not page.package_button.disabled and not page.secondary_button.visible)
				for id in (Store.PARTS if parts else Store.DEVICES):
					var baseline:=-1.
					for t in range(1,Store.MAX_TIER+1):
						var offer:=page.rows.find_child("Offer_%s_%d"%[id,t],true,false) as Button
						assert(offer and not offer.disabled)
						assert(offer.get_theme_stylebox("normal").bg_color==(Page.SELECTED if t==tier else Page.TILE))
						var price:=offer.get_child(0).get_child(1) as Label
						if t==1:baseline=price.global_position.y
						assert(absf(price.global_position.y-baseline)<=1.)
						assert(offer.get_global_rect().encloses(price.get_global_rect()))
		print("PASS: both PC Store categories at width ",width)
	assert(host.career==before)
	host.career.pc_setup={"desk":3,"secondary":2}
	host.career.pro_career.balance=300
	page._category(false)
	assert(page.secondary_button.visible and page.package_button.disabled)
	assert(page.rows.find_child("Offer_desk_3",true,false).disabled)
	assert(not page.rows.find_child("Offer_desk_4",true,false).disabled)
	for part in Store.PRO_ITEMS:host.career.pc_setup[part]=4
	page._refresh()
	assert(page.package_cost==0 and not page.package_button.visible and page.secondary_button.visible)
	assert(page.total.text=="Собрано")
	host.free()
	print("PASS: installed, insufficient balance, full kit and second display")
	quit()
