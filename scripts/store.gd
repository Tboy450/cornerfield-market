extends Node3D
## First standalone slice. Build the scene and UI from source; no editor clicks.
const State = preload("res://scripts/retail_state.gd")
const Player = preload("res://scripts/player.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Saves = preload("res://scripts/save_store.gd")
const Preferences = preload("res://scripts/player_settings.gd")
const PauseMenu = preload("res://scripts/pause_menu.gd")
const Guide = preload("res://scripts/first_day_guide.gd")
const Foldable = preload("res://scripts/foldable_panel.gd")
const Routes = preload("res://scripts/store_routes.gd")
const Neighborhood = preload("res://scripts/neighborhood.gd")
const Pos = preload("res://scripts/pos_session.gd")
const PosPanel = preload("res://scripts/pos_panel.gd")
const UNIT := 0.28
const PRICE_TAG_WIDTH := 0.26
## Gondola centres (x, z) in metres; every catalog home shelf must be one of them.
const GONDOLAS := [Vector2(-7, -4), Vector2(0, -4), Vector2(7, -4), Vector2(-7, 0), Vector2(0, 0),
	Vector2(7, 0), Vector2(-7, 4), Vector2(0, 4), Vector2(7, 4)]
const SHOP_DOOR := Vector3(-1, 0.28, 10.8)
const CHECKOUT_QUEUE := Vector3(5, 0.28, 8.15)
const STAFF_BOARD := Vector3(-9.7, 1.15, 6.3)
const BACKROOM := Vector3(-9.4, 1.1, 3.6)
const WASTE_BIN := Vector3(-9.3, 0.9, 2.2)
const CLERK_HOME := Vector3(-9.5, 0.28, 5.6)
const QUEUE_STEP := 0.75
var state = State.new()
var player: CharacterBody3D
var hud: Label
var prompt: Label
var notice: Label
var report: Label
var stock_root: Node3D
var shopper: Node3D
var shopper_path: Array[Vector3] = []
var shopper_phase := "absent"
var shopper_order := -1
var shopper_patience := 0.0
var arrival_timer := 2.0
var targets: Array[Dictionary] = []
var notice_timer := 0.0
var selected_product := "beans"
var shelf_signs: Dictionary = {}
var price_tags: Dictionary = {}
var merchandise: Dictionary = {}
var routes = Routes.new()
var supplier_hint: Label
var save_hint: Label
var save_note := ""
var controls_list: Label
var receiving_sign: Label3D
var hours_sign: Label3D
var status_sign: Label3D
var delivery_crate: Node3D
var stock_signature := ""
var shopper_browse := 0.0
var fixture_signs: Array[Label3D] = []
var key_names: Dictionary = {}
var register_display: Label3D
var receipt_display: Label3D
var last_receipt := ""
var shopper_product := "beans"
var shopper_choice := 0
var visitors: Array[Dictionary] = []
var visit_timer := 1.5
var open_seconds := 0.0
var clerk: Node3D
var clerk_path: Array[Vector3] = []
var clerk_goal := ""
var clerk_case: Node3D
var staff_sign: Label3D
var pos = Pos.new()
var pos_panel: CanvasLayer
var pos_open := false
var last_sale: Dictionary = {}
var persistence_enabled := true
var save_path := Saves.DEFAULT_PATH
var save_countdown := -1.0
var save_blocked := false
var preferences = Preferences.new()
var settings_path := Preferences.DEFAULT_PATH
var pause_menu: CanvasLayer
var game_paused := false
var hud_layer: CanvasLayer
var crosshair: Label
var controls_hint: Label
var shopper_slot := "beans"
var guide_panel: PanelContainer
var guide_title: Label
var guide_detail: Label
var guide_marker: Label3D
var dashboard_panel: PanelContainer
var report_panel: PanelContainer
var panel_cursor := false

func _ready() -> void:
	name = "CornerfieldMarket"
	_build_environment()
	_build_fixtures()
	_build_hud()
	guide_marker = _sign("NEXT\n↓", Vector3.ZERO, 36, 0.004)
	guide_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	guide_marker.modulate = Color("ffdc88")
	player = Player.new()
	player.name = "Player"
	player.position = Vector3(-2.8, 0.4, 7.7)
	add_child(player)
	state.changed.connect(_on_state_changed)
	persistence_enabled = persistence_enabled and not "--no-save" in OS.get_cmdline_user_args() and not "--verify-prototype" in OS.get_cmdline_user_args()
	if persistence_enabled:
		preferences.load_file(settings_path)
	pause_menu = PauseMenu.new()
	pause_menu.preferences = preferences
	add_child(pause_menu)
	pause_menu.resume_requested.connect(set_paused.bind(false))
	pause_menu.save_requested.connect(_menu_save)
	pause_menu.load_requested.connect(_menu_load)
	pause_menu.quit_requested.connect(_quit_game)
	pause_menu.settings_changed.connect(_settings_changed)
	pos_panel = PosPanel.new()
	pos_panel.setup(self)
	add_child(pos_panel)
	_apply_settings()
	if persistence_enabled:
		get_tree().auto_accept_quit = false
		if FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path + ".bak"):
			_load_game(false)
	_refresh()
	if notice.text.is_empty():
		_message("Choose goods with %s, then %s to order. %s collects or stocks a case." % [_select_keys(), _key("buy_case"), _key("interact")])
	if "--verify-prototype" in OS.get_cmdline_user_args():
		print("CORNERFIELD_SCENE_READY")
		get_tree().quit(0)

func _material(color: Color, metallic: float = 0.0) -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.65
	return material

func _box(parent: Node3D, title: String, at: Vector3, size: Vector3, color: Color, solid: bool = true) -> Node3D:
	var root: Node3D = StaticBody3D.new() if solid else Node3D.new()
	root.name = title
	root.position = at
	parent.add_child(root, true)
	var visual = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = _material(color)
	root.add_child(visual)
	if solid:
		var collision = CollisionShape3D.new()
		var shape = BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		root.add_child(collision)
	return root

func _collider(title: String, at: Vector3, size: Vector3) -> void:
	var body = StaticBody3D.new()
	body.name = title
	body.position = at
	var collision = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body, true)

func _asset(path: String, title: String, at: Vector3) -> Node3D:
	var packed = load(path) as PackedScene
	assert(packed != null, "Missing authored asset: run scripts/prepare-game-assets.ps1")
	var model = packed.instantiate() as Node3D
	model.name = title
	model.position = at
	model.scale = Vector3.ONE * UNIT
	add_child(model, true)
	return model

func _sign(text: String, at: Vector3, font_size: int = 48, pixel: float = 0.006) -> Label3D:
	var label = Label3D.new()
	label.text = text
	label.position = at
	label.font_size = font_size
	label.pixel_size = pixel
	label.modulate = Color("f2edd9")
	label.outline_modulate = Color("163b30")
	label.outline_size = 8
	add_child(label)
	return label

func _tag_text(parent: Node3D, at: Vector3, font_size: int) -> Label3D:
	var label = Label3D.new()
	label.position = at
	label.font_size = font_size
	label.pixel_size = 0.0004
	label.modulate = Color("1b2621")
	label.outline_size = 0
	parent.add_child(label)
	return label

func _price_tag(at: Vector3) -> Dictionary:
	var card = _box(self, "PriceTag", at, Vector3(PRICE_TAG_WIDTH, 0.13, 0.006), Color("f6f2e4"), false)
	var accent = _box(card, "Accent", Vector3(0, 0.057, 0.0035), Vector3(PRICE_TAG_WIDTH, 0.016, 0.002), Color.WHITE, false)
	return {"card": card, "accent": accent.get_child(0).material_override,
		"title": _tag_text(card, Vector3(0, 0.029, 0.0045), 56), "price": _tag_text(card, Vector3(0, -0.022, 0.0045), 124)}

func _build_environment() -> void:
	var environment = WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("91adb7")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("e4e3d9")
	environment.environment.ambient_light_energy = 0.65
	add_child(environment)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_color = Color("fff1da")
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	_box(self, "ExteriorGround", Vector3(0, -0.15, 0), Vector3(50, 0.3, 50), Color("616b63"))
	_asset("res://assets/generated/store-shell.glb", "HoudiniStoreShell", Vector3.ZERO)
	_collider("StoreFloor", Vector3(0, 0.14, 0), Vector3(22.4, 0.28, 17.92))
	_collider("BackWall", Vector3(0, 2.2, -8.96), Vector3(22.4, 4, 0.2))
	for x in [-11.2, 11.2]:
		_collider("SideWall", Vector3(x, 2.2, 0), Vector3(0.2, 4, 17.92))
	for x in [-6.6, 6.6]:
		_collider("FrontWindowWall", Vector3(x, 2.1, 8.96), Vector3(9.2, 3.6, 0.2))
	# Ceiling and practical fixtures remain distinct from the Houdini shell.
	_box(self, "Ceiling", Vector3(0, 4.42, 0), Vector3(22.3, 0.12, 17.8), Color("dbd9cd"), false)
	for x in [-7.0, 0.0, 7.0]:
		for z in [-4.0, 2.0, 7.0]:
			_box(self, "FluorescentHousing", Vector3(x, 4.25, z), Vector3(1.9, 0.08, 0.3), Color("f2efdb"), false)
			var light = OmniLight3D.new()
			light.position = Vector3(x, 3.9, z)
			light.light_color = Color("fff0ce")
			light.light_energy = 0.65
			light.omni_range = 7.0
			add_child(light)
	_sign("CORNERFIELD MARKET", Vector3(0, 4.2, 9.2), 64, 0.009)
	_sign("EVERYDAY GOODS  /  NEIGHBORHOOD PRICES", Vector3(0, 3.45, -8.8), 48, 0.007)

func _build_fixtures() -> void:
	for gondola in GONDOLAS:
		_asset("res://assets/generated/shelf.glb", "HoudiniShelf", Vector3(gondola.x, 0.28, gondola.y))
		_collider("ShelfCollision", Vector3(gondola.x, 1.47, gondola.y), Vector3(3.4, 2.38, 1.12))
	stock_root = Node3D.new()
	stock_root.name = "DynamicStock"
	add_child(stock_root)
	for product in Catalog.IDS:
		var info: Dictionary = Catalog.PRODUCTS[product]
		merchandise[product] = load("res://assets/generated/" + info.model) as PackedScene
		assert(merchandise[product] != null, "Missing packaging: run scripts/prepare-game-assets.ps1")
		shelf_signs[product] = _sign("", Vector3(info.shelf_x, 2.9, info.shelf_z + 0.45), 32, 0.005)
		# One tag per tier, hung from the Houdini price rail under the middle facing.
		price_tags[product] = []
		for tier in range(4):
			price_tags[product].append(_price_tag(Vector3(info.shelf_x, 0.28 + (0.85 + tier * 2.45) * UNIT - 0.065, info.shelf_z + 0.556)))
		targets.append({"id": "shelf" if product == "beans" else "shelf_" + product,
			"slot": product, "product": product, "at": Vector3(info.shelf_x, 1.1, info.shelf_z + 0.65), "label": "Stock " + info.name})
	_asset("res://assets/generated/checkout.glb", "BlenderCheckout", Vector3(5, 0.28, 6.5))
	_collider("CheckoutCabinet", Vector3(5, 0.77, 6.5), Vector3(1.176, 0.98, 2.408))
	_collider("BaggingReturn", Vector3(6.106, 1.184, 5.884), Vector3(0.896, 0.0784, 1.176))
	targets.append({"id": "checkout", "at": Vector3(4.55, 1.4, 6.0), "label": "Use Checkout 01"})
	_sign("CHECKOUT 01", Vector3(5, 2.5, 6.3), 44, 0.005)
	register_display = _sign("READY", Vector3(4.776, 1.753, 5.754), 28, 0.0009)
	register_display.outline_size = 0
	receipt_display = _sign("", Vector3(5.308, 1.438, 5.682), 24, 0.00035)
	receipt_display.rotation.x = -PI / 2
	receipt_display.modulate = Color("182c24")
	receipt_display.outline_size = 0
	_box(self, "ReceivingTable", Vector3(-8, 0.73, 7.45), Vector3(2.2, 0.9, 0.9), Color("725f48"))
	receiving_sign = _sign("", Vector3(-8, 1.7, 7.45), 36, 0.005)
	receiving_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	targets.append({"id": "receiving", "at": Vector3(-8, 1.2, 7.9), "label": "Collect delivered case"})
	delivery_crate = _box(self, "DeliveryCrate", Vector3(-8, 1.32, 7.45), Vector3(0.7, 0.28, 0.5), Color("c4a15a"), false)
	delivery_crate.visible = false
	staff_sign = _sign("", Vector3(-9.7, 1.7, 6.3), 26, 0.004)
	staff_sign.rotation.y = PI / 2
	targets.append({"id": "staff", "at": STAFF_BOARD, "label": "Hire stock clerk"})
	_box(self, "BackroomRack", Vector3(-9.6, 0.9, 3.6), Vector3(0.7, 1.6, 1.4), Color("6d5a45"))
	_sign("BACKROOM", Vector3(-9.2, 1.9, 3.6), 28, 0.004).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	targets.append({"id": "backroom", "at": BACKROOM, "label": "Use the backroom"})
	_box(self, "WasteBin", Vector3(-9.5, 0.45, 2.2), Vector3(0.55, 0.7, 0.55), Color("3d4a44"))
	targets.append({"id": "waste", "at": WASTE_BIN, "label": "Discard damaged goods"})
	hours_sign = _sign("", Vector3(0.9, 1.8, 8.7), 32, 0.005)
	hours_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	status_sign = _sign("OPEN", Vector3(-1.6, 2.35, 8.7), 42, 0.006)
	status_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var claimed := {}
	for product in Catalog.IDS:
		claimed[Vector2(Catalog.PRODUCTS[product].shelf_x, Catalog.PRODUCTS[product].shelf_z)] = true
	for gondola in GONDOLAS:
		if claimed.has(gondola):
			continue
		var fixture = _sign("OPEN FIXTURE", Vector3(gondola.x, 2.9, gondola.y + 0.45), 28, 0.005)
		fixture.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		fixture_signs.append(fixture)
	_build_routes()

## Every box collider that blocks a walker's body becomes a route obstacle.
func _build_routes() -> void:
	for body in get_children():
		if not body is StaticBody3D:
			continue
		for shape in body.get_children():
			if shape is CollisionShape3D and shape.shape is BoxShape3D:
				var centre: Vector3 = body.position + shape.position
				var size: Vector3 = shape.shape.size
				if centre.y - size.y / 2 < 1.9 and centre.y + size.y / 2 > 0.35:
					routes.add_obstacle(centre, size)
	routes.build(Rect2(-11.1, -8.86, 22.2, 20.6))

func stand_point(slot: String) -> Vector3:
	var info: Dictionary = Catalog.PRODUCTS[slot]
	return Vector3(float(info.shelf_x), 0.28, float(info.shelf_z) + 1.4)

func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _build_hud() -> void:
	var layer = CanvasLayer.new()
	hud_layer = layer
	layer.name = "RetailHUD"
	add_child(layer)
	dashboard_panel = Foldable.new("CORNERFIELD / MARKET", true)
	var panel = dashboard_panel
	panel.custom_minimum_size.x = 400
	panel.position = Vector2(24, 24)
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.09, 0.075, 0.94)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	style.corner_radius_top_left = 10
	style.corner_radius_bottom_right = 10
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	var column = panel.body
	hud = _label(column, "", 17, Color("e3e8dc"))
	supplier_hint = _label(column, "", 15, Color("dfd0a4"))
	controls_list = _label(column, "", 15, Color("aebeb2"))
	save_hint = _label(column, "", 14, Color("aebeb2"))
	prompt = _label(layer, "", 22, Color("fff0c4"))
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.position = Vector2(450, 585)
	notice = _label(layer, "", 17, Color("fff6df"))
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.position = Vector2(24, 660)
	controls_hint = _label(layer, "", 15, Color("d4ddd7"))
	crosshair = _label(layer, "+", 24, Color("f2edd9"))
	crosshair.position = Vector2(632, 344)
	report_panel = Foldable.new("DAY REPORT")
	report_panel.custom_minimum_size.x = 320
	report_panel.add_theme_stylebox_override("panel", style.duplicate())
	layer.add_child(report_panel)
	report = _label(report_panel.body, "", 18, Color("f6e9be"))
	guide_panel = Foldable.new("FIRST DAY")
	guide_panel.custom_minimum_size.x = 320
	var guide_style = StyleBoxFlat.new()
	guide_style.bg_color = Color(0.06, 0.15, 0.12, 0.94)
	guide_style.set_content_margin_all(14)
	guide_style.set_corner_radius_all(8)
	guide_panel.add_theme_stylebox_override("panel", guide_style)
	layer.add_child(guide_panel)
	var guide_column = guide_panel.body
	guide_column.add_theme_constant_override("separation", 8)
	guide_title = _label(guide_column, "", 17, Color("f2dfae"))
	guide_detail = _label(guide_column, "", 16, Color("e1e9df"))
	guide_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dashboard_panel.collapsed_changed.connect(_panel_changed.bind("dashboard_collapsed"))
	guide_panel.collapsed_changed.connect(_panel_changed.bind("guide_collapsed"))
	report_panel.collapsed_changed.connect(_panel_changed.bind("report_collapsed"))

func _money(cents: int) -> String:
	return "$%.2f" % (float(cents) / 100.0)

func _refresh() -> void:
	if not is_instance_valid(hud):
		return
	var stock_lines := ""
	for product in Catalog.IDS:
		stock_lines += "\n%s %d / 12  @ %s" % [Catalog.PRODUCTS[product].short, state.stocks[product], _money(state.prices[product])]
	for slot in Catalog.IDS:
		var product: String = state.shelf_assignments[slot]
		shelf_signs[slot].text = "%s\n%s  %s" % [Catalog.PRODUCTS[product].department, Catalog.PRODUCTS[product].name, _money(state.prices[product])]
		for tag in price_tags[slot]:
			tag.title.text = Catalog.PRODUCTS[product].name.to_upper()
			tag.price.text = _money(state.prices[product])
			tag.accent.albedo_color = Color(Catalog.PRODUCTS[product].color)
	for target in targets:
		if target.has("slot"):
			target.product = state.shelf_assignments[target.slot]
			target.label = "Stock " + Catalog.PRODUCTS[target.product].name
		elif target.id == "staff":
			target.label = "Clerk already on shift" if state.clerk_hired else "Hire stock clerk for " + _money(state.CLERK_WAGE)
		elif target.id == "checkout":
			if not state.till_open:
				target.label = "Open the register till"
			elif pos_open:
				target.label = "Scan the next item"
			else:
				target.label = "Start the customer's sale"
	var carried_name = Catalog.PRODUCTS[state.carried_product].short if state.carried > 0 else "—"
	if state.clerk_hired and state.carried > 0 and clerk_goal.begins_with("shelf:"):
		carried_name = "Clerk / " + carried_name
	var floor_line := "Customer: %s" % shopper_phase.replace("_", " ")
	if state.day > 1:
		floor_line = "%s · %d shoppers · queue %d\nClerk: %s" % [
			Neighborhood.daypart(open_seconds) if state.is_open else "Closed",
			_active_visitors(), _queue_length() if state.is_open else 0, "On shift" if state.clerk_hired else "Not hired"]
	hud.text = "DAY %d  /  %s\nCash %s    Sales %s%s\nCarrying %d %s\nReceiving %d    On order %d\n%s" % [
		state.day, "OPEN" if state.is_open else "CLOSED", _money(state.cash), _money(state.revenue), stock_lines,
		state.carried, carried_name, state.receiving, state.incoming, floor_line]
	supplier_hint.text = "BUY: %s · 12 units / %s" % [Catalog.PRODUCTS[selected_product].name, _money(12 * int(Catalog.PRODUCTS[selected_product].cost))]
	dashboard_panel.set_title("MARKET / DAY %d %s\n%s · Buy %s" % [state.day, "OPEN" if state.is_open else "CLOSED", _money(state.cash), Catalog.PRODUCTS[selected_product].short])
	if is_instance_valid(delivery_crate):
		delivery_crate.visible = state.receiving > 0
	if is_instance_valid(status_sign):
		status_sign.text = "OPEN" if state.is_open else "CLOSED"
		status_sign.modulate = Color("d7f0c8") if state.is_open else Color("f0c2b0")
	var signature := JSON.stringify([state.stocks, state.shelf_assignments])
	if signature != stock_signature:
		stock_signature = signature
		_rebuild_stock()
	_refresh_register_and_report()

func _rebuild_stock() -> void:
	for child in stock_root.get_children():
		stock_root.remove_child(child)
		child.queue_free()
	for product in Catalog.IDS:
		var slot_id = state.slot_for_product(product)
		for index in range(int(state.stocks[product])):
			var tier = index / 3
			var slot = index % 3
			var at = Vector3(float(Catalog.PRODUCTS[slot_id].shelf_x) - 0.92 + slot * 0.92, 0.28 + 0.71 * UNIT + tier * 2.45 * UNIT, float(Catalog.PRODUCTS[slot_id].shelf_z) + 0.12)
			_product_visual(product, at)

func _refresh_register_and_report() -> void:
	register_display.text = "READY"
	if pos_open:
		register_display.text = "DUE\n" + _money(pos.total())
	elif state.orders.has(shopper_order):
		var basket: Dictionary = state.orders[shopper_order]
		register_display.text = "TOTAL\n" + _money(int(basket.quantity) * int(basket.unit_price))
	elif state.day > 1:
		var front = _front_visitor()
		if not front.is_empty() and front.phase == "waiting_at_checkout":
			register_display.text = "TOTAL\n" + _money(_basket_total(front))
	elif not state.till_open:
		register_display.text = "TILL\nCLOSED"
	receipt_display.text = last_receipt
	if is_instance_valid(staff_sign):
		staff_sign.text = "CLERK ON SHIFT" if state.clerk_hired else "HIRE CLERK\n%s" % _money(state.CLERK_WAGE)
	if state.last_report.is_empty():
		report.text = ""
	else:
		var summary: Dictionary = state.last_report
		report_panel.set_title("DAY %d / CLOSED\nSales %s" % [summary.day, _money(summary.revenue)])
		report.text = "Revenue      %s\nGoods sold   %s\nGross profit %s\nPurchases    %s\nCash change  %s\n\n%d sold · %d walkouts\n%s  Begin next day" % [
			_money(summary.revenue), _money(summary.cost_of_goods), _money(summary.gross_profit),
			_money(summary.purchases), _money(summary.cash_change), summary.sold, summary.walkouts, _key("next_day")]
		if int(summary.get("wages", 0)) > 0 or int(summary.day) > 1:
			report.text = "Revenue      %s\nGoods sold   %s\nGross profit %s\nPurchases    %s\nWages        %s\nCash change  %s\n\n%d sold · %d walkouts\nStock %d · price %d · wait %d\n%s  Begin next day" % [
				_money(summary.revenue), _money(summary.cost_of_goods), _money(summary.gross_profit),
				_money(summary.purchases), _money(int(summary.get("wages", 0))), _money(summary.cash_change),
				summary.sold, summary.walkouts, int(summary.get("missed_stock", 0)), int(summary.get("missed_price", 0)),
				int(summary.get("missed_wait", 0)), _key("next_day")]
			report.text += "\nCash %s · card %s\nTill %s · help %d" % [
				_money(int(summary.get("cash_sales", 0))), _money(int(summary.get("card_sales", 0))),
				_money(int(summary.get("expected_till", 0))), int(summary.get("satisfaction", 0))]
	report_panel.visible = not report.text.is_empty()
	if is_instance_valid(pos_panel) and pos_open:
		pos_panel.refresh()
	_update_guide()

func _update_guide() -> void:
	if not is_instance_valid(guide_panel) or not is_instance_valid(guide_marker):
		return
	var step = Guide.current(state, shopper_phase, key_names)
	var enabled = bool(preferences.values.guide_enabled) and not step.is_empty() and not pos_open
	guide_panel.visible = enabled and not game_paused
	guide_marker.visible = false
	if not enabled:
		return
	guide_panel.set_title("FIRST DAY / %d OF %d" % [step.step, step.total])
	guide_title.text = step.title
	guide_detail.text = step.detail
	if game_paused or guide_panel.collapsed or step.target.is_empty():
		return
	for target in targets:
		if target.id == step.target:
			guide_marker.position = target.at + Vector3(0, 2.3, 0)
			guide_marker.visible = true

func _message(text: String) -> void:
	notice.text = text
	notice_timer = 7.0

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if game_paused and not pause_menu.capture_action.is_empty():
			# A key-binding capture owns the next key, including Esc to cancel it.
			pause_menu.capture_key(event)
			get_viewport().set_input_as_handled()
		elif pos_open and event.keycode == KEY_ESCAPE:
			close_pos()
			get_viewport().set_input_as_handled()
		elif pos_open and event.keycode in [KEY_E, KEY_SPACE]:
			pos_scan()
			get_viewport().set_input_as_handled()
		elif pos_open and event.keycode == KEY_BACKSPACE:
			pos_void()
			get_viewport().set_input_as_handled()
		elif pos_open and event.keycode == KEY_C:
			pos_cash()
			get_viewport().set_input_as_handled()
		elif pos_open and event.keycode == KEY_K:
			pos_card()
			get_viewport().set_input_as_handled()
		elif pos_open and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			pos_finish()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			set_paused(not game_paused)
			get_viewport().set_input_as_handled()
		elif not game_paused and event.keycode == KEY_TAB:
			panel_cursor = not panel_cursor
			player.controls_enabled = not panel_cursor
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if panel_cursor else Input.MOUSE_MODE_CAPTURED
			if panel_cursor:
				dashboard_panel.toggle_button.grab_focus()
			else:
				get_viewport().gui_release_focus()
			_message("Panels: arrows select, Enter toggles, Tab returns. Store time continues; Esc pauses." if panel_cursor else "Movement restored.")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F2:
			compact_panels()
			get_viewport().set_input_as_handled()
		elif panel_cursor and event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			_focus_panel(-1 if event.keycode in [KEY_LEFT, KEY_UP] else 1)
			get_viewport().set_input_as_handled()
		elif panel_cursor and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			var focused = get_viewport().gui_get_focus_owner()
			for panel in [dashboard_panel, report_panel, guide_panel]:
				if panel.is_visible_in_tree() and focused == panel.toggle_button:
					panel.set_collapsed(not panel.collapsed)
					break
			get_viewport().set_input_as_handled()

func _focus_panel(direction: int) -> void:
	var buttons: Array[Button] = []
	for panel in [dashboard_panel, report_panel, guide_panel]:
		if panel.is_visible_in_tree():
			buttons.append(panel.toggle_button)
	if buttons.is_empty():
		return
	var index = buttons.find(get_viewport().gui_get_focus_owner())
	buttons[posmod(index + direction, buttons.size()) if index >= 0 else 0].grab_focus()

func compact_panels() -> void:
	var compact = not (dashboard_panel.collapsed and guide_panel.collapsed and report_panel.collapsed)
	dashboard_panel.set_collapsed(compact)
	guide_panel.set_collapsed(compact)
	report_panel.set_collapsed(compact)

func _panel_changed(collapsed: bool, key: String) -> void:
	preferences.set_value(key, collapsed)
	_update_guide()
	_layout_hud()
	if persistence_enabled:
		preferences.save_file(settings_path)

func set_paused(paused: bool) -> void:
	pause_menu.show_controls(false)
	game_paused = paused
	panel_cursor = false
	player.controls_enabled = not paused
	pause_menu.visible = paused
	pause_menu.panel.visible = paused
	pause_menu.veil.visible = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	if paused:
		pause_menu.buttons.Resume.grab_focus()
	else:
		get_viewport().gui_release_focus()
	_update_guide()
	_layout_hud()

func _apply_settings() -> void:
	player.sensitivity = float(preferences.values.sensitivity)
	player.move_speed = float(preferences.values.move_speed)
	player.move_keys = ["move_forward", "move_back", "move_left", "move_right"].map(func(action): return preferences.bindings[action])
	if preferences.labels() != key_names:
		key_names = preferences.labels()
		_update_key_text()
	hud_layer.scale = Vector2.ONE * float(preferences.values.ui_scale)
	dashboard_panel.set_collapsed(preferences.values.dashboard_collapsed, false)
	guide_panel.set_collapsed(preferences.values.guide_collapsed, false)
	report_panel.set_collapsed(preferences.values.report_collapsed, false)
	_update_guide()
	_layout_hud()

func _key(action: String) -> String:
	return key_names.get(action, "?")

func _update_key_text() -> void:
	var move := PackedStringArray()
	var single := true
	for action in ["move_forward", "move_left", "move_back", "move_right"]:
		move.append(_key(action))
		single = single and _key(action).length() == 1
	controls_hint.text = "%s Move   %s Interact   Esc Pause   Tab Panel cursor   F2 Compact/restore   %s Guide" % ["".join(move) if single else " / ".join(move), _key("interact"), _key("toggle_guide")]
	controls_list.text = "%s  Select goods    %s / %s  Price ±10¢\n%s  Order case    %s  Open / close    %s  Next day\n%s  Swap empty shelf with selected goods (closed)" % [
		_select_keys(), _key("price_down"), _key("price_up"),
		_key("buy_case"), _key("open_close"), _key("next_day"), _key("reassign_shelf")]
	receiving_sign.text = "RECEIVING\n%s TO ORDER" % _key("buy_case")
	hours_sign.text = "%s  OPEN / CLOSE\n%s  NEXT DAY" % [_key("open_close"), _key("next_day")]
	_save_note(save_note)
	_refresh()

func _select_keys() -> String:
	var keys := PackedStringArray()
	for index in range(Catalog.IDS.size()):
		keys.append(_key("select_%d" % (index + 1)))
	return " / ".join(keys)

func _save_note(note: String) -> void:
	save_note = note
	save_hint.text = "%s  Save    %s  Load" % [_key("save_game"), _key("load_game")] + ("" if note.is_empty() else "  /  " + note)

func _settings_changed() -> void:
	_apply_settings()
	if persistence_enabled:
		pause_menu.status.text = "Settings saved." if preferences.save_file(settings_path) else "Settings apply now; file could not be saved."

func _layout_hud() -> void:
	if not is_instance_valid(pause_menu):
		return
	var ui_scale = float(preferences.values.ui_scale)
	var screen = get_viewport().get_visible_rect().size
	var logical = screen / ui_scale
	crosshair.position = logical / 2 - crosshair.get_combined_minimum_size() / 2
	prompt.position = Vector2((logical.x - prompt.get_combined_minimum_size().x) / 2, logical.y - 120)
	notice.position = Vector2(24, logical.y - 68)
	notice.size.x = logical.x - 48
	controls_hint.position = Vector2(24, logical.y - 28)
	report_panel.position = Vector2(maxf(24, logical.x - 344), 24)
	# Lower right, above the prompt row, keeps the guide off overhead shelf signs;
	# a day report pushes it further down if needed.
	var below_report := 24.0 if report.text.is_empty() else 40 + report_panel.get_combined_minimum_size().y
	var above_prompt: float = logical.y - 132 - guide_panel.get_combined_minimum_size().y
	guide_panel.position = Vector2(maxf(24, logical.x - 344), maxf(below_report, above_prompt))
	pause_menu.layout(screen, ui_scale)
	if is_instance_valid(pos_panel) and pos_open:
		pos_panel.layout(screen, ui_scale)

func _menu_save() -> void:
	pause_menu.status.text = "Progress saved." if _save_game() else "Could not save. Current progress remains in memory."

func _menu_load() -> void:
	pause_menu.status.text = "Loaded; store is closed." if _load_game() else "Could not load; current progress is unchanged."

func _quit_game() -> void:
	if persistence_enabled and not _save_game(false):
		pause_menu.status.text = "Could not save. Stay here and retry before quitting."
		return
	get_tree().quit()

func reassign_nearby_shelf() -> bool:
	if game_paused or panel_cursor:
		return false
	var target = nearest_target()
	if target.is_empty() or not target.has("slot"):
		_message("Look at an empty shelf nearby to reassign it.")
		return false
	var assigned = state.assign_shelf(target.slot, selected_product)
	_message("Shelf assigned to " + Catalog.PRODUCTS[selected_product].name + "." if assigned else "Close the store first; both affected shelves must be empty, including unpaid goods.")
	return assigned

func _product_visual(product: String, at: Vector3) -> void:
	var root = merchandise[product].instantiate() as Node3D
	root.name = product
	root.position = at
	root.set_meta("product_id", product)
	stock_root.add_child(root, true)

func _on_state_changed() -> void:
	_refresh()
	if persistence_enabled and not save_blocked:
		save_countdown = 0.75

func _save_game(manual: bool = true) -> bool:
	if not persistence_enabled:
		return false
	var result = Saves.save(state, save_path)
	save_countdown = -1.0
	save_blocked = not result.ok
	_save_note("Saved" if result.ok else "Save paused")
	if manual or not result.ok:
		_message("Progress saved. Unpaid baskets return to shelves on resume." if result.ok else result.error)
	return result.ok

func _load_game(manual: bool = true) -> bool:
	if not persistence_enabled:
		return false
	var result = Saves.load_into(state, save_path)
	if not result.ok:
		save_blocked = true
		save_countdown = -1.0
		_save_note("Save paused")
		_message("Load failed; current progress unchanged. " + result.error)
		return false
	if is_instance_valid(shopper):
		shopper.queue_free()
	shopper = null
	shopper_order = -1
	shopper_phase = "absent"
	shopper_path.clear()
	arrival_timer = 2.0
	_clear_visitors()
	close_pos()
	last_sale = {}
	open_seconds = 0.0
	visit_timer = 1.5
	_sync_clerk()
	last_receipt = ""
	save_countdown = -1.0
	save_blocked = false
	player.position = Vector3(-2.8, 0.4, 7.7)
	player.velocity = Vector3.ZERO
	_refresh()
	_save_note("Backup recovered" if result.recovered else "Loaded")
	if manual or result.recovered:
		_message("Recovered the previous valid save. Store resumed closed." if result.recovered else "Loaded. Store resumed closed; unpaid goods returned to shelves.")
	return true

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and persistence_enabled:
		if not save_blocked:
			_save_game(false)
		get_tree().quit()

func nearest_target() -> Dictionary:
	var nearest: Dictionary = {}
	var best := 2.4
	for target in targets:
		var offset: Vector3 = target.at - player.camera.global_position
		var distance = offset.length()
		if distance < best and offset.normalized().dot(-player.camera.global_basis.z) > 0.25:
			best = distance
			nearest = target
	return nearest

func perform_action(id: String) -> bool:
	# All physical actions validate distance here, including programmatic callers.
	if game_paused or panel_cursor:
		return false
	var target: Dictionary = {}
	for item in targets:
		if item.id == id:
			target = item
	if target.is_empty() or player.camera.global_position.distance_to(target.at) > 2.4:
		return false
	if target.has("product"):
		if state.carried == 0:
			var counted: Dictionary = state.count_shelf(target.product)
			if counted.is_empty():
				return false
			var note := "Counted %s: shelf %d, backroom %d, age %d day(s)." % [
				Catalog.PRODUCTS[target.product].short, counted.shelf, counted.backroom, counted.age]
			if counted.damaged:
				note += " One damaged unit was pulled. Discard it at the waste bin."
			_message(note)
			return true
		var added = state.restock(target.product)
		_message("Stocked %d %s." % [added, Catalog.PRODUCTS[target.product].short] if added > 0 else "Carry the matching case, and leave room on this shelf.")
		return added > 0
	match id:
		"receiving":
			var success = state.collect_case()
			_message("Carrying a case. Stock the marked pantry shelf." if success else "No case ready. %s orders one; delivery takes four seconds." % _key("buy_case"))
			return success
		"checkout":
			return begin_register_sale()
		"backroom":
			if state.carried > 0:
				var stored = state.store_case()
				_message("Stored the case in the backroom." if stored else "The backroom needs a full case and free space.")
				return stored
			var taken = state.take_backroom(selected_product)
			_message("Took a case of %s from the backroom." % Catalog.PRODUCTS[selected_product].short if taken else "Select goods with a full case in the backroom, and empty your hands.")
			return taken
		"waste":
			var discarded = state.discard_damaged()
			_message("Discarded the damaged goods." if discarded else "No damaged goods to discard.")
			return discarded
		"staff":
			if state.hire_clerk():
				_sync_clerk()
				_message("Stock clerk hired for %s. They collect and shelve cases while you run the floor." % _money(state.CLERK_WAGE))
				return true
			_message("Clerk already hired today." if state.clerk_hired else "Hiring the clerk costs %s." % _money(state.CLERK_WAGE))
	return false

func _interact() -> void:
	if game_paused or panel_cursor:
		return
	var target = nearest_target()
	if not target.is_empty():
		perform_action(target.id)

func _unhandled_input(event: InputEvent) -> void:
	if game_paused or panel_cursor:
		return
	var action: String = preferences.action_for(event)
	match action:
		"interact":
			_interact()
		"toggle_guide":
			pause_menu.guide_toggle.button_pressed = not pause_menu.guide_toggle.button_pressed
		"reassign_shelf":
			reassign_nearby_shelf()
		_ when action.begins_with("select_") and int(action.trim_prefix("select_")) <= Catalog.IDS.size():
			selected_product = Catalog.IDS[int(action.trim_prefix("select_")) - 1]
			_refresh()
		"price_down", "price_up":
			var change = -10 if action == "price_down" else 10
			state.set_price(selected_product, clampi(int(state.prices[selected_product]) + change, 1, 9999))
		"buy_case":
			_message("Ordered " + Catalog.PRODUCTS[selected_product].name + ". Delivery in four seconds." if state.order_case(selected_product) else "Collect the waiting case first, or check your cash.")
		"save_game":
			_save_game()
		"load_game":
			_load_game()
		"open_close":
			if state.is_open:
				state.close_store()
				close_pos()
				if state.day > 1:
					_dismiss_visitors()
				elif is_instance_valid(shopper):
					shopper_order = -1
					_leave_shop()
				_message("Closed. Unpaid stock returned; the daily report is ready.")
			else:
				state.open_store()
				open_seconds = 0.0
				visit_timer = 1.5
				if state.day > 1:
					_message("Store open. Neighbors compare prices, and a long queue walks away.")
				else:
					_message("Store open. Shoppers will visit the pantry shelf.")
		"next_day":
			if state.next_day():
				_clear_visitors()
				if state.waste > 0:
					_message("Overnight waste: %d unit(s), %s at cost." % [state.waste, _money(state.waste_cost)])
				open_seconds = 0.0
				_sync_clerk()
				if state.day > 1:
					_message("Day %d. Neighborhood traffic starts today. Watch prices, shelves, and the queue." % state.day)
				else:
					_message("New day. Stock and cash carried forward.")

func _spawn_shopper() -> void:
	for offset in range(Catalog.IDS.size()):
		var candidate: String = Catalog.IDS[(shopper_choice + offset) % Catalog.IDS.size()]
		if int(state.stocks[candidate]) > 0:
			shopper_product = candidate
			break
	shopper_choice += 1
	shopper_slot = state.slot_for_product(shopper_product)
	shopper = Node3D.new()
	shopper.name = "ShopperPrototype"
	shopper.position = SHOP_DOOR
	add_child(shopper)
	var torso = MeshInstance3D.new()
	var capsule = CapsuleMesh.new()
	capsule.radius = 0.22
	capsule.height = 1.25
	torso.mesh = capsule
	torso.material_override = _material(Color("5e8195"))
	torso.position.y = 0.8
	shopper.add_child(torso)
	var head = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.18
	sphere.height = 0.36
	head.mesh = sphere
	head.material_override = _material(Color("bd9475"))
	head.position.y = 1.56
	shopper.add_child(head)
	_box(shopper, "Basket", Vector3(0.32, 0.65, 0), Vector3(0.4, 0.3, 0.3), Color("315d48"), false)
	_box(shopper, "Face", Vector3(0, 1.56, -0.16), Vector3(0.12, 0.08, 0.05), Color("3a2a22"), false)
	shopper_phase = "browsing"
	shopper_order = -1
	shopper_browse = 0.0
	_walk_to(stand_point(shopper_slot))
	_refresh()

func _walk_to(target: Vector3) -> void:
	shopper_path = routes.route(shopper.position, target)
	if shopper_path.is_empty():
		push_warning("No walkable route to %s; walking directly." % target)
		shopper_path = [target]

func _leave_shop() -> void:
	shopper_phase = "leaving"
	if is_instance_valid(shopper):
		_walk_to(SHOP_DOOR)
	_refresh()

func simulate(delta: float) -> void:
	if game_paused:
		return
	state.tick(delta)
	if state.is_open:
		open_seconds += maxf(delta, 0.0)
	_step_clerk(delta)
	if state.day > 1:
		_simulate_neighborhood(delta)
		return
	if not is_instance_valid(shopper):
		if state.is_open:
			arrival_timer -= delta
			if arrival_timer <= 0:
				_spawn_shopper()
		return
	if not state.is_open and shopper_phase != "leaving":
		state.cancel(shopper_order)
		shopper_order = -1
		_leave_shop()
	if not shopper_path.is_empty():
		var waypoint = shopper_path[0]
		_face_toward(shopper, waypoint)
		var next := shopper.position.move_toward(waypoint, delta * 1.8)
		if _occupied_by_other(shopper, next):
			var waited := float(shopper.get_meta("yield_time", 0.0)) + delta
			shopper.set_meta("yield_time", waited)
			if waited >= 0.8:
				shopper.position = next
		else:
			shopper.set_meta("yield_time", 0.0)
			shopper.position = next
		if shopper.position.distance_to(waypoint) < 0.03:
			shopper_path.pop_front()
		return
	match shopper_phase:
		"browsing":
			if shopper_browse <= 0.0:
				shopper_browse = 1.1
				return
			shopper_browse -= delta
			if shopper_browse > 0.0:
				return
			shopper_order = state.reserve(1, shopper_product)
			if shopper_order < 0:
				state.walkouts += 1
				_leave_shop()
			else:
				shopper_phase = "walking_to_checkout"
				_walk_to(CHECKOUT_QUEUE)
				_refresh()
		"walking_to_checkout":
			shopper_phase = "waiting_at_checkout"
			shopper_patience = 45.0
			_message("Customer ready at Checkout 01. %s to serve." % _key("interact"))
			_refresh()
		"waiting_at_checkout":
			if not pos_open:
				shopper_patience -= delta
			if shopper_patience <= 0 and not pos_open:
				state.cancel(shopper_order)
				shopper_order = -1
				_leave_shop()
		"leaving":
			shopper.queue_free()
			shopper = null
			shopper_phase = "absent"
			arrival_timer = 4.0
			_refresh()

func _process(delta: float) -> void:
	_layout_hud()
	if game_paused:
		prompt.text = ""
		return
	simulate(delta)
	_update_guide()
	if save_countdown >= 0 and not save_blocked:
		save_countdown -= delta
		if save_countdown <= 0:
			_save_game(false)
	var target = {} if panel_cursor else nearest_target()
	prompt.text = "" if target.is_empty() else "%s  %s" % [_key("interact"), target.label]
	if target.has("slot"):
		prompt.text += "  /  %s swap when empty" % _key("reassign_shelf")
	notice_timer -= delta
	if notice_timer <= 0:
		notice.text = ""

func queue_slot(index: int) -> Vector3:
	return CHECKOUT_QUEUE + Vector3(-QUEUE_STEP * float(index), 0, 0)

func _active_visitors() -> int:
	var count := 0
	for visitor in visitors:
		if visitor.phase != "leaving":
			count += 1
	return count

func _queue_length() -> int:
	var count := 0
	for visitor in visitors:
		if visitor.phase in ["queued", "waiting_at_checkout", "walking_to_checkout"]:
			count += 1
	return count

func _front_visitor() -> Dictionary:
	for visitor in visitors:
		if int(visitor.queue_index) == 0 and visitor.phase in ["queued", "waiting_at_checkout", "walking_to_checkout"]:
			return visitor
	return {}

func _basket_total(visitor: Dictionary) -> int:
	var total := 0
	for order_id in visitor.orders:
		if state.orders.has(order_id):
			var basket: Dictionary = state.orders[order_id]
			total += int(basket.quantity) * int(basket.unit_price)
	return total

func _make_shopper(title: String, shirt: Color, label: String) -> Node3D:
	var body = Node3D.new()
	body.name = title
	body.position = SHOP_DOOR
	add_child(body)
	var torso = MeshInstance3D.new()
	var capsule = CapsuleMesh.new()
	capsule.radius = 0.22
	capsule.height = 1.25
	torso.mesh = capsule
	torso.material_override = _material(shirt)
	torso.position.y = 0.8
	body.add_child(torso)
	var head = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.18
	sphere.height = 0.36
	head.mesh = sphere
	head.material_override = _material(Color("bd9475"))
	head.position.y = 1.56
	body.add_child(head)
	_box(body, "Basket", Vector3(0.32, 0.65, 0), Vector3(0.4, 0.3, 0.3), Color("315d48"), false)
	_box(body, "Face", Vector3(0, 1.56, -0.16), Vector3(0.12, 0.08, 0.05), Color("3a2a22"), false)
	if not label.is_empty():
		var tag = Label3D.new()
		tag.text = label
		tag.position = Vector3(0, 1.95, 0)
		tag.font_size = 28
		tag.pixel_size = 0.004
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.modulate = Color("f2edd9")
		tag.outline_modulate = Color("163b30")
		tag.outline_size = 6
		body.add_child(tag)
	return body

func _route_from(origin: Vector3, target: Vector3) -> Array[Vector3]:
	var path: Array[Vector3] = routes.route(origin, target)
	if path.is_empty():
		push_warning("No walkable route to %s; walking directly." % target)
		path = [target]
	return path

func _face_toward(node: Node3D, waypoint: Vector3) -> void:
	var flat := Vector3(waypoint.x, node.position.y, waypoint.z)
	if node.position.distance_to(flat) > 0.02:
		node.look_at(flat, Vector3.UP)

func _occupied_by_other(node: Node3D, at: Vector3) -> bool:
	var bodies: Array[Node3D] = []
	if is_instance_valid(shopper):
		bodies.append(shopper)
	if is_instance_valid(clerk):
		bodies.append(clerk)
	for visitor in visitors:
		if is_instance_valid(visitor.node):
			bodies.append(visitor.node)
	for other in bodies:
		if other == node:
			continue
		var gap := Vector2(at.x - other.position.x, at.z - other.position.z).length()
		var now := Vector2(node.position.x - other.position.x, node.position.z - other.position.z).length()
		# Already overlapping walkers may step apart; a clear step may not enter someone else's space.
		if gap < 0.48 and gap < now:
			return true
	return false

func _step_path(node: Node3D, path: Array, delta: float, speed: float) -> bool:
	if path.is_empty():
		return true
	var waypoint: Vector3 = path[0]
	_face_toward(node, waypoint)
	var next := node.position.move_toward(waypoint, delta * speed)
	if _occupied_by_other(node, next):
		var waited := float(node.get_meta("yield_time", 0.0)) + delta
		node.set_meta("yield_time", waited)
		if waited < 0.8:
			return false
	else:
		node.set_meta("yield_time", 0.0)
	node.position = next
	if node.position.distance_to(waypoint) < 0.03:
		path.pop_front()
	return path.is_empty()

func _clear_visitors() -> void:
	for visitor in visitors:
		if is_instance_valid(visitor.node):
			visitor.node.queue_free()
	visitors.clear()
	if state.day > 1 or (is_instance_valid(shopper) and shopper.name == "Neighbor"):
		shopper = null
		shopper_phase = "absent"
		shopper_order = -1
		shopper_path.clear()

func _dismiss_visitors() -> void:
	for visitor in visitors:
		for order_id in visitor.orders:
			state.return_unpaid(order_id)
		visitor.orders.clear()
		visitor.phase = "leaving"
		visitor.path = _route_from(visitor.node.position, SHOP_DOOR)
		visitor.queue_index = -1
	_refresh_queue()
	_sync_focus_shopper()

func _spawn_visitor() -> void:
	var info: Dictionary = Neighborhood.profile(shopper_choice)
	shopper_choice += 1
	var node = _make_shopper("Neighbor", Color(info.shirt), info.name)
	var visitor = {
		"node": node, "name": info.name, "wants": info.wants.duplicate(), "markup": float(info.markup),
		"patience": float(info.patience), "want_index": 0, "orders": [], "skips": [],
		"phase": "browsing", "path": [], "queue_index": -1, "product": "", "slot": "",
	}
	visitors.append(visitor)
	_send_visitor_to_next_shelf(visitor)
	_sync_focus_shopper()
	_refresh()

func _send_visitor_to_next_shelf(visitor: Dictionary) -> void:
	while int(visitor.want_index) < visitor.wants.size():
		var product: String = visitor.wants[visitor.want_index]
		visitor.want_index += 1
		var slot: String = state.slot_for_product(product)
		if slot.is_empty():
			visitor.skips.append("stock")
			continue
		visitor.product = product
		visitor.slot = slot
		visitor.phase = "browsing"
		visitor.browse = 0.0
		visitor.path = _route_from(visitor.node.position, stand_point(slot))
		return
	_finish_visit(visitor)

func _finish_visit(visitor: Dictionary) -> void:
	if visitor.orders.is_empty():
		var reason := "stock"
		if "price" in visitor.skips:
			reason = "price"
		state.note_miss(reason)
		_message("%s left without buying (%s)." % [visitor.name, "price" if reason == "price" else "empty shelf"])
		visitor.phase = "leaving"
		visitor.path = _route_from(visitor.node.position, SHOP_DOOR)
		return
	visitor.phase = "walking_to_checkout"
	visitor.queue_index = _next_queue_index()
	visitor.path = _route_from(visitor.node.position, queue_slot(visitor.queue_index))

func _next_queue_index() -> int:
	var used := {}
	for visitor in visitors:
		if int(visitor.queue_index) >= 0 and visitor.phase != "leaving":
			used[int(visitor.queue_index)] = true
	var index := 0
	while used.has(index):
		index += 1
	return index

func _refresh_queue() -> void:
	var waiting: Array[Dictionary] = []
	for visitor in visitors:
		if visitor.phase in ["queued", "waiting_at_checkout", "walking_to_checkout"]:
			waiting.append(visitor)
	waiting.sort_custom(func(a, b): return int(a.queue_index) < int(b.queue_index))
	for index in range(waiting.size()):
		var visitor: Dictionary = waiting[index]
		if int(visitor.queue_index) == index and visitor.phase != "walking_to_checkout":
			continue
		visitor.queue_index = index
		visitor.phase = "walking_to_checkout"
		visitor.path = _route_from(visitor.node.position, queue_slot(index))

func _decide_at_shelf(visitor: Dictionary) -> void:
	var product: String = visitor.product
	var price := int(state.prices[product])
	if int(state.stocks[product]) <= 0:
		visitor.skips.append("stock")
	elif not Neighborhood.accepts(product, price, float(visitor.markup)):
		visitor.skips.append("price")
		_message("%s skipped %s at %s." % [visitor.name, Catalog.PRODUCTS[product].short, _money(price)])
	else:
		var order_id = state.reserve(1, product)
		if order_id < 0:
			visitor.skips.append("stock")
		else:
			visitor.orders.append(order_id)
	_send_visitor_to_next_shelf(visitor)

func _serve_front_visitor() -> bool:
	var front = _front_visitor()
	if front.is_empty() or front.phase != "waiting_at_checkout":
		_message("No customer ready at checkout.")
		return false
	var lines := PackedStringArray()
	var total := 0
	for order_id in front.orders:
		if not state.orders.has(order_id):
			continue
		var basket: Dictionary = state.orders[order_id]
		total += int(basket.quantity) * int(basket.unit_price)
		lines.append("%s  %s" % [Catalog.PRODUCTS[basket.product].short, _money(int(basket.quantity) * int(basket.unit_price))])
		state.checkout(order_id)
	front.orders.clear()
	last_receipt = str(front.name) + "\n" + "\n".join(lines)
	front.phase = "leaving"
	front.queue_index = -1
	front.path = _route_from(front.node.position, SHOP_DOOR)
	_refresh_queue()
	_sync_focus_shopper()
	_message("Sale complete: %s %s. Thank you!" % [front.name, _money(total)])
	_refresh()
	return true

func _sync_focus_shopper() -> void:
	if state.day <= 1:
		return
	var front = _front_visitor()
	if front.is_empty():
		for visitor in visitors:
			if visitor.phase != "leaving":
				front = visitor
				break
	if front.is_empty():
		shopper = null
		shopper_phase = "absent" if visitors.is_empty() else "leaving"
		shopper_order = -1
		shopper_product = "beans"
		return
	shopper = front.node
	shopper_phase = front.phase
	shopper_order = front.orders[0] if not front.orders.is_empty() else -1
	shopper_product = front.product if not str(front.product).is_empty() else "beans"
	shopper_slot = front.slot if not str(front.slot).is_empty() else shopper_product

func _simulate_neighborhood(delta: float) -> void:
	if state.is_open and _active_visitors() < Neighborhood.floor_limit(open_seconds):
		visit_timer -= delta
		if visit_timer <= 0.0:
			_spawn_visitor()
			visit_timer = Neighborhood.arrival_gap(open_seconds)
	elif not state.is_open:
		for visitor in visitors:
			if visitor.phase != "leaving":
				for order_id in visitor.orders:
					state.return_unpaid(order_id)
				visitor.orders.clear()
				visitor.phase = "leaving"
				visitor.queue_index = -1
				visitor.path = _route_from(visitor.node.position, SHOP_DOOR)
	var finished: Array[Dictionary] = []
	for visitor in visitors:
		if not is_instance_valid(visitor.node):
			finished.append(visitor)
			continue
		if not visitor.path.is_empty():
			_step_path(visitor.node, visitor.path, delta, 1.8)
			continue
		match visitor.phase:
			"browsing":
				if float(visitor.get("browse", 0.0)) <= 0.0:
					visitor.browse = 1.1
				else:
					visitor.browse = float(visitor.browse) - delta
					if float(visitor.browse) <= 0.0:
						_decide_at_shelf(visitor)
			"walking_to_checkout":
				if int(visitor.queue_index) == 0:
					visitor.phase = "waiting_at_checkout"
					visitor.patience = float(visitor.patience)
					_message("%s is ready at Checkout 01. %s to serve." % [visitor.name, _key("interact")])
					_refresh()
				else:
					visitor.phase = "queued"
					_refresh()
			"queued", "waiting_at_checkout":
				if not pos_open:
					visitor.patience -= delta
				if visitor.patience <= 0.0 and not pos_open:
					for order_id in visitor.orders:
						state.cancel(order_id)
					visitor.orders.clear()
					state.missed_wait += 1
					state.changed.emit()
					visitor.phase = "leaving"
					visitor.queue_index = -1
					visitor.path = _route_from(visitor.node.position, SHOP_DOOR)
					_message("%s left the queue." % visitor.name)
					_refresh_queue()
			"leaving":
				visitor.node.queue_free()
				finished.append(visitor)
	for visitor in finished:
		visitors.erase(visitor)
	if not state.is_open:
		_refresh_queue()
	_sync_focus_shopper()

func _sync_clerk() -> void:
	if not state.clerk_hired:
		if is_instance_valid(clerk):
			clerk.queue_free()
		clerk = null
		clerk_path.clear()
		clerk_goal = ""
		clerk_case = null
		return
	if not is_instance_valid(clerk):
		clerk = _make_shopper("StockClerk", Color("c4a15a"), "Clerk")
		clerk.position = CLERK_HOME
		clerk_case = clerk.get_node_or_null("Basket")

func _clerk_target() -> Vector3:
	if clerk_goal == "receiving":
		return Vector3(-8, 0.28, 7.9)
	if clerk_goal.begins_with("shelf:"):
		return stand_point(clerk_goal.trim_prefix("shelf:"))
	return CLERK_HOME

func _step_clerk(delta: float) -> void:
	_sync_clerk()
	if not is_instance_valid(clerk):
		return
	if is_instance_valid(clerk_case):
		clerk_case.visible = state.carried > 0 and state.receiving == 0 and clerk_goal.begins_with("shelf:")
	# The clerk waits while you are at Receiving so the player can still collect a case.
	var player_at_receiving = is_instance_valid(player) and player.position.distance_to(Vector3(-8, player.position.y, 7.9)) < 2.2
	if player_at_receiving and state.carried == 0 and clerk_goal == "receiving":
		clerk_goal = "home"
		clerk_path.clear()
	if clerk_path.is_empty():
		if state.carried > 0 and clerk_goal.begins_with("shelf:"):
			pass
		elif state.receiving > 0 and state.carried == 0 and not player_at_receiving:
			clerk_goal = "receiving"
		elif state.carried > 0:
			var slot: String = state.slot_for_product(state.carried_product)
			clerk_goal = "shelf:" + slot
		else:
			clerk_goal = "home"
		var goal = _clerk_target()
		if clerk.position.distance_to(goal) > 0.08:
			clerk_path = _route_from(clerk.position, goal)
	if not clerk_path.is_empty():
		_step_path(clerk, clerk_path, delta, 2.2)
		return
	if clerk_goal == "receiving" and state.receiving > 0 and state.carried == 0 and not player_at_receiving:
		state.collect_case()
		clerk_goal = ""
	elif clerk_goal.begins_with("shelf:") and state.carried > 0:
		state.restock(state.carried_product)
		clerk_goal = ""
	elif clerk_goal == "home":
		clerk_goal = ""

func _basket_lines() -> Array:
	var lines: Array = []
	var ids: Array = []
	if state.day > 1:
		var front = _front_visitor()
		if front.is_empty() or front.phase != "waiting_at_checkout":
			return lines
		ids = front.orders
	elif shopper_phase == "waiting_at_checkout" and state.orders.has(shopper_order):
		ids = [shopper_order]
	for order_id in ids:
		if state.orders.has(order_id):
			var order: Dictionary = state.orders[order_id]
			lines.append({"order_id": order_id, "product": order.product, "quantity": order.quantity, "unit_price": order.unit_price})
	return lines

func begin_register_sale() -> bool:
	if pos_open:
		return pos_scan()
	if not state.till_open:
		state.open_till()
		_message("Till open with a %s float. %s again to start the sale." % [_money(state.TILL_FLOAT), _key("interact")])
		_refresh()
		return true
	var lines = _basket_lines()
	if lines.is_empty():
		_message("No customer ready at checkout.")
		return false
	var customer := "Shopper"
	var card := false
	var coupon := false
	var asks := false
	if state.day > 1:
		var front = _front_visitor()
		customer = str(front.name)
		var info: Dictionary = Neighborhood.profile(maxi(shopper_choice - 1, 0))
		for profile in Neighborhood.PROFILES:
			if profile.name == customer:
				info = profile
		card = bool(info.card)
		coupon = bool(info.coupon)
		asks = bool(info.asks_card)
	pos.start(customer, lines, card, coupon, asks)
	pos_open = true
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pos_panel.show_session()
	_refresh()
	_message("Scan each item, then take cash or card.")
	return true

func pos_scan() -> bool:
	if not pos_open or not pos.scan_next():
		return false
	pos_panel.refresh()
	_refresh()
	return true

func pos_void() -> bool:
	if not pos_open or not pos.void_last():
		_message("Nothing to void.")
		return false
	pos_panel.refresh()
	return true

func pos_coupon() -> bool:
	if not pos_open or not pos.apply_coupon():
		_message("Scan every item before applying a coupon.")
		return false
	pos_panel.refresh()
	_refresh()
	_message("Coupon %s applied." % pos.COUPON)
	return true

func pos_cash() -> bool:
	if not pos_open or not pos.choose_cash():
		_message("Scan every item before taking payment.")
		return false
	pos_panel.refresh()
	_message("Cash tender %s. Give %s change." % [_money(pos.tender), _money(pos.change_due())])
	return true

func pos_card() -> bool:
	if not pos_open or not pos.choose_card():
		_message("Scan every item before taking payment.")
		return false
	pos_panel.refresh()
	_message("Card approved. Finish the sale.")
	return true

func pos_exact_change() -> bool:
	if not pos_open or not pos.give_exact_change():
		_message("Take cash before giving exact change.")
		return false
	pos_panel.refresh()
	_message("Exact change given.")
	return true

func pos_change(denom: int) -> bool:
	if not pos_open or not pos.add_change(denom):
		_message("That coin or bill would overpay the change.")
		return false
	pos_panel.refresh()
	return true

func pos_finish() -> bool:
	if not pos_open or not pos.ready_to_finish():
		_message("Finish needs every item scanned and exact change, or an approved card.")
		return false
	var charged = pos.total()
	var method = pos.pay_method
	if not state.settle_orders(pos.order_ids(), charged, method):
		_message("The register could not settle this basket.")
		return false
	if pos.asks_card:
		state.satisfaction += 1 if pos.matched_request() else -1
	var receipt := PackedStringArray([pos.customer])
	for line in pos.lines:
		receipt.append("%s  %s" % [Catalog.PRODUCTS[line.product].short, _money(int(line.quantity) * int(line.unit_price))])
	if pos.coupon_applied:
		receipt.append("Coupon -%s" % _money(pos.discount()))
	receipt.append("%s  %s" % [method.capitalize(), _money(charged)])
	last_receipt = "\n".join(receipt)
	last_sale = {"lines": pos.lines.duplicate(true), "charged": charged, "method": method}
	if state.day > 1:
		var front = _front_visitor()
		if not front.is_empty():
			front.orders.clear()
			front.phase = "leaving"
			front.queue_index = -1
			front.path = _route_from(front.node.position, SHOP_DOOR)
			_refresh_queue()
	else:
		shopper_order = -1
		_leave_shop()
	close_pos()
	_message("Sale complete: %s. Thank you!" % _money(charged))
	_refresh()
	return true

func pos_return() -> bool:
	if pos_open or last_sale.is_empty():
		_message("No completed sale to return.")
		return false
	if state.day > 1 and not _front_visitor().is_empty():
		_message("Finish the waiting customer before a return.")
		return false
	if state.day <= 1 and shopper_phase == "waiting_at_checkout":
		_message("Finish the waiting customer before a return.")
		return false
	if not state.refund_last(last_sale.lines, int(last_sale.charged), str(last_sale.method)):
		_message("The shelf cannot take that return.")
		return false
	last_receipt = "RETURN\n" + _money(int(last_sale.charged))
	last_sale = {}
	_message("Return refunded.")
	_refresh()
	return true

func close_pos() -> void:
	if not pos_open and (not is_instance_valid(pos_panel) or not pos_panel.visible):
		return
	pos_open = false
	if is_instance_valid(pos_panel):
		pos_panel.hide_session()
	if is_instance_valid(player) and not game_paused and not panel_cursor:
		player.controls_enabled = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh()


