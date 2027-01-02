extends RefCounted
const Catalog = preload("res://scripts/catalog.gd")

static func scene_checks(world, check: Callable, _directory: String) -> void:
	check.call(world.hours_sign.billboard == BaseMaterial3D.BILLBOARD_ENABLED and world.receiving_sign.billboard == BaseMaterial3D.BILLBOARD_ENABLED and world.status_sign.billboard == BaseMaterial3D.BILLBOARD_ENABLED, "Entrance and receiving signs stay readable from the aisle")
	check.call(world.fixture_signs.size() == 5 and world.fixture_signs[0].text == "OPEN FIXTURE", "Unused gondolas are marked as open fixtures")
	world.state.receiving = 12
	world.state.receiving_product = "beans"
	world._refresh()
	check.call(world.delivery_crate.visible, "A waiting delivery shows a crate on the receiving table")
	world.state.receiving = 0
	world.state.receiving_product = ""
	world.state.is_open = false
	world._refresh()
	check.call(world.status_sign.text == "CLOSED" and not world.delivery_crate.visible, "The door sign follows the closed store and the crate leaves with the delivery")
	var before = world.stock_root.get_child_count()
	world._refresh()
	check.call(world.stock_root.get_child_count() == before, "Refreshing the HUD does not rebuild unchanged shelf stock")
	var first = world._make_shopper("Neighbor", Color("b85c38"), "Mara")
	var second = world._make_shopper("Neighbor", Color("3d6b4f"), "Ellis")
	first.position = Vector3(0, 0.28, 6)
	second.position = Vector3(0.2, 0.28, 6)
	world.visitors.append({"node": first})
	world.visitors.append({"node": second})
	check.call(world._occupied_by_other(first, Vector3(0.15, 0.28, 6)) and not world._occupied_by_other(first, Vector3(-1, 0.28, 6)), "A shopper waits when the next step would overlap another shopper")
	first.free()
	second.free()
	world._clear_visitors()
