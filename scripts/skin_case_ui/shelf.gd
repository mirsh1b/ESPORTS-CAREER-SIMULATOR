extends RefCounted

const Cases = preload("res://scripts/skin_cases.gd")
const Catalog = preload("res://scripts/skin_catalog.gd")
const Market = preload("res://scripts/skin_market.gd")
const Storefront = preload("res://scripts/skin_market_ui/storefront.gd")
var panel
var store: Storefront
var shelf: HFlowContainer
var title: Label
var remaining: Label
var cards: Array[Dictionary]=[]

func _init(parent,top: Container) -> void:
	panel=parent
	store=panel.page_ui.store
	var header:=store.row(panel)
	header.custom_minimum_size.y=50
	title=store.text(header,"Кейсы",26,Storefront.INK,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	remaining=store.text(header,"",16,Storefront.LIME,true)
	var rush := store.button(header,"Все кейсы  ·  CASE RUSH  ↗",func(): panel.host.browser_shell.open_site("case-rush"))
	rush.name="OpenCaseRush"
	store.style(rush,store.box(Color("#302423"),Color("#e27947"),7,10),Color("#ffac6a"),Color.WHITE)
	panel.move_child(header,0)
	shelf=HFlowContainer.new()
	shelf.add_theme_constant_override("h_separation",18)
	shelf.add_theme_constant_override("v_separation",15)
	panel.add_child(shelf)
	panel.move_child(shelf,1)
	top.get_child(3).hide()
	var art:=load(panel.ART_PATH) as Texture2D
	var case_material:=ShaderMaterial.new()
	case_material.shader=preload("res://scripts/skin_case_ui/case_light.gdshader")
	for i in Cases.CLASSIC_COUNT:
		var tint:=Color(Cases.COLORS[i])
		var card:=PanelContainer.new()
		card.name="SkinCaseCard_%d"%i
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.x=420
		var bg:=store.box(Storefront.PANEL,Storefront.EDGE,16)
		card.add_theme_stylebox_override("panel",bg)
		shelf.add_child(card)
		var stage:=Control.new()
		stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
		card.add_child(stage)
		store.stage_light(stage,tint,344)
		var body:=MarginContainer.new()
		for side in ["top","left","right","bottom"]: body.add_theme_constant_override("margin_"+side,24)
		card.add_child(body)
		var stack:=store.column(body,12)
		var head:=store.row(stack)
		store.text(head,Cases.LABELS[i],27,tint,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var price:=store.text(head,"",27,Storefront.INK,true)
		var image:=TextureRect.new()
		image.custom_minimum_size=Vector2(226,226)
		image.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if art:
			var atlas:=AtlasTexture.new()
			atlas.atlas=art
			atlas.region=Rect2(art.get_width()*i/3.0,0,art.get_width()/3.0,art.get_height())
			atlas.filter_clip=true
			image.texture=atlas
			image.material=case_material
		stack.add_child(image)
		var count:=0
		for n in range(5):
			var line:=store.row(stack)
			store.text(line,"●",14,Color(Catalog.RARITY_COLORS[n]))
			store.text(line,Catalog.RARITIES[n]).size_flags_horizontal=Control.SIZE_EXPAND_FILL
			store.text(line,("%.2f"%(Cases.ODDS[i][n]/100.0)).replace(".",",")+"%",15,Storefront.INK,true)
			count+=Cases.pool(i,n).size()
		store.line(stack)
		var avg:=metric(stack,"Средняя оценка дропа",Storefront.INK)
		var loss:=metric(stack,"Шанс получить дешевле кейса",Color("#ff8c90"))
		var details:=store.button(stack,"Содержимое · %d"%count,_contents.bind(i))
		store.style(details,store.box(Storefront.PANEL,Storefront.EDGE,12,12))
		var actions:=store.row(stack)
		var entry:={"price":price,"avg":avg,"loss":loss,"contents":details}
		for n in [1,3]:
			var b:=store.button(actions,"",_buy.bind(i,n))
			b.name="Open%d_%d"%[i,n]
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.y=46
			store.style(b,store.box(Storefront.LIME if n==1 else Storefront.PANEL,Storefront.EDGE,12,11),Color("#16210d") if n==1 else Storefront.INK)
			entry[n]=b
		cards.append(entry)

func metric(stack: Control,caption: String,tint: Color) -> Label:
	var row:=store.row(stack)
	store.text(row,caption,14,Storefront.MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return store.text(row,"",16,tint,true)

func _contents(index: int) -> void:
	panel._select(index)
	panel._set_section(1)

func _buy(index: int,count: int) -> void:
	if panel.busy: return
	panel._select(index)
	panel._confirm(count)

func update() -> void:
	var c: Dictionary=panel.host.career
	var s: Dictionary=c.get("skin_market",{})
	var left:=Cases.remaining(c)
	var size:=Cases.account_inventory(c).size()
	var browsing: bool=panel.catalog_panel.visible
	shelf.visible=not browsing
	panel.opening_tab.get_parent().visible=browsing
	title.text="Кейсы" if not browsing else "Каталог предметов"
	remaining.text="Доступно сегодня    %d из %d"%[left,Cases.MAX_DAILY]
	for i in cards.size():
		var card:=cards[i]
		var cost:=Cases.price(s,i)
		card.price.text=panel.page_ui._cash(cost)
		card.avg.text=panel.page_ui._cash(roundi(Cases.expected_value(s,i)))
		card.loss.text=("%.2f%%"%(Cases.loss_probability(s,i)*100)).replace(".",",")
		card.contents.disabled=panel.busy
		for n in [1,3]:
			card[n].text="Открыть ×%d · %s"%[n,panel.page_ui._cash(n*cost)]
			card[n].disabled=panel.busy or cost<=0 or not panel.page_ui._cases_allowed() or left<n or Market.wallet(c)<cost*n or size+n>Cases.MAX_ITEMS
			card[n].tooltip_text="Проверь баланс, дневной лимит и место в инвентаре." if card[n].disabled else card[n].text
	panel.reels_box.visible=panel.busy or not panel.last.is_empty()
	panel.result_title.get_parent().get_parent().visible=panel.reels_box.visible or panel.result_title.text=="Открытие отменено"
