extends RefCounted
const State = preload("res://scripts/retail_state.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Neighborhood = preload("res://scripts/neighborhood.gd")
const Saves = preload("res://scripts/save_store.gd")
const PosTests = preload("res://tests/pos_tests.gd")

static func _stock_all(state) -> void:
	for product in Catalog.IDS:
		state.stocks[product] = 12

static func _advance_to_day_two(world) -> void:
	world._clear_visitors()
	if is_instance_valid(world.shopper):
		world.shopper.free()
	world.shopper = null
	world.shopper_phase = "absent"
	world.shopper_order = -1
	world.shopper_path.clear()
	world.state.close_store()
	world.state.next_day()
	world.shopper_choice = 0
	world.visit_timer = 0.0
	world.open_seconds = 0.0

static func run(check: Callable, directory: String) -> void:
	check.call(Neighborhood.accepts("beans", 149, 0.0) and not Neighborhood.accepts("beans", 150, 0.0), "Budget shoppers accept the default price and refuse a markup")
	check.call(Neighborhood.accepts("soap", 299, 0.0) and Neighborhood.ceiling("beans", 0.05) == 156, "Price ceilings follow each product's default shelf price")
	check.call(Neighborhood.daypart(0.0) == "Morning" and Neighborhood.daypart(45.0) == "Midday rush" and Neighborhood.arrival_gap(50.0) < Neighborhood.arrival_gap(10.0), "Midday rush brings shoppers in faster than the morning")
	var state = State.new()
	check.call(state.hire_clerk() and state.cash == 48200 and state.wages == 1800 and state.clerk_hired, "Hiring the clerk charges the day's wage once")
	check.call(not state.hire_clerk() and state.cash == 48200, "A second hire on the same day cannot charge again")
	state.note_miss("price")
	check.call(state.walkouts == 1 and state.missed_price == 1, "A price walkout is counted with its reason")
	var snapshot = state.save_data()
	var loaded = State.new()
	check.call(loaded.apply_save(JSON.parse_string(JSON.stringify(snapshot))).is_empty() and loaded.clerk_hired and loaded.wages == 1800 and loaded.missed_price == 1, "Clerk hire, wages and miss reasons survive a save round-trip")
	var legacy = snapshot.duplicate(true)
	legacy.version = 3
	legacy.erase("wages")
	legacy.erase("clerk_hired")
	legacy.erase("missed_stock")
	legacy.erase("missed_price")
	legacy.erase("missed_wait")
	# Version-3 cash did not subtract wages, so restore the pre-hire ledger.
	legacy.cash = 50000
	legacy.wages = 0
	var upgraded = State.new()
	check.call(upgraded.apply_save(legacy).is_empty() and upgraded.save_data().version == State.SAVE_VERSION and upgraded.wages == 0 and not upgraded.clerk_hired and upgraded.cash == 50000, "Version-3 saves gain empty clerk and miss fields")
	check.call(state.next_day() == false, "Next day still requires a closed report")
	state.close_store()
	check.call(state.last_report.wages == 1800 and state.last_report.missed_price == 1, "Closed report includes wages and walkout reasons")
	check.call(state.next_day() and not state.clerk_hired and state.wages == 0 and state.cash == 48200, "A new day keeps the paid wage in cash and releases the clerk")
	var path = directory.path_join("traffic-save.json")
	check.call(Saves.save(loaded, path).ok and Saves.load_into(State.new(), path).ok, "Version-4 progress saves through the durable store")

static func scene_checks(world, check: Callable, directory: String) -> void:
	world.persistence_enabled = false
	world.set_paused(false)
	if is_instance_valid(world.shopper):
		world.shopper.free()
	world.shopper = null
	for child in world.get_children():
		if child.name == "ShopperPrototype" or child.name == "Neighbor" or child.name == "StockClerk":
			child.free()
	world.shopper_phase = "absent"
	world.shopper_order = -1
	world.shopper_path.clear()
	world.state = State.new()
	world.state.changed.connect(world._on_state_changed)
	world._clear_visitors()
	world._sync_clerk()
	_stock_all(world.state)
	world.state.open_store()
	world.arrival_timer = 0.0
	world.simulate(0.1)
	check.call(world.visitors.is_empty() and is_instance_valid(world.shopper) and world.shopper_phase == "browsing" and world.state.day == 1, "Day 1 still uses the single tutorial shopper")
	world.state.close_store()
	for step in range(400):
		if not is_instance_valid(world.shopper):
			break
		world.simulate(0.1)
	_advance_to_day_two(world)
	var routed := true
	for index in range(4):
		var slot: Vector3 = world.queue_slot(index)
		routed = routed and not world.routes.route(world.SHOP_DOOR, slot).is_empty()
	check.call(routed, "Every checkout queue slot is reachable from the shop door")
	_stock_all(world.state)
	world.state.open_store()
	world.visit_timer = 0.0
	for step in range(800):
		world.simulate(0.1)
		if world._queue_length() >= 2 and not world._front_visitor().is_empty() and world._front_visitor().phase == "waiting_at_checkout":
			break
	check.call(world.visitors.size() >= 2 and world._front_visitor().phase == "waiting_at_checkout", "Day 2 puts more than one neighbor on the floor and forms a queue")
	var front_name: String = world._front_visitor().name
	var revenue_before: int = world.state.revenue
	world.player.position = Vector3(3.7, 0.3, 6.2)
	check.call(PosTests.finish_sale(world) and world.state.revenue > revenue_before and front_name in world.last_receipt, "Checkout serves the front neighbor's basket")
	check.call(world._queue_length() >= 1, "The next neighbor stays in line after the front sale")
	world.state.close_store()
	world._dismiss_visitors()
	for step in range(500):
		if world.visitors.is_empty():
			break
		world.simulate(0.1)
	check.call(world.visitors.is_empty() and world.state.orders.is_empty(), "Closing day 2 sends the remaining neighbors out and clears unpaid baskets")

	world.state = State.new()
	world.state.changed.connect(world._on_state_changed)
	_advance_to_day_two(world)
	world.shopper_choice = 1
	world.state.stocks.soap = 12
	world.state.set_price("soap", 399)
	world.state.open_store()
	world.visit_timer = 0.0
	var saw_ellis := false
	for step in range(600):
		world.simulate(0.1)
		for visitor in world.visitors:
			if visitor.name == "Ellis":
				saw_ellis = true
		if saw_ellis and world.visitors.is_empty():
			break
		if world.state.sold > 0:
			break
	check.call(saw_ellis and world.state.sold == 0 and world.state.missed_price >= 1 and world.state.stocks.soap == 12, "Ellis refuses soap priced above the neighborhood default")

	world.state = State.new()
	world.state.changed.connect(world._on_state_changed)
	_advance_to_day_two(world)
	world.player.position = Vector3(-9.5, 0.3, 6.6)
	check.call(world.perform_action("staff") and world.state.clerk_hired and is_instance_valid(world.clerk), "The staff board hires the stock clerk")
	check.call(world.state.order_case("beans"), "A clerk shift can still order a case")
	world.state.tick(4.0)
	world.player.position = Vector3(0, 0.3, 2)
	for step in range(800):
		world.simulate(0.1)
		if world.state.stocks.beans == 12 and world.state.carried == 0 and world.state.receiving == 0:
			break
	check.call(world.state.stocks.beans == 12 and world.state.carried == 0, "The hired clerk collects the delivery and stocks the matching shelf")
	world.state.close_store()
	check.call(world.state.last_report.wages == 1800 and "Wages" in world.report.text, "Day report shows the clerk wage")
	world.state = State.new()
	world.state.changed.connect(world._on_state_changed)
	world._clear_visitors()
	world._sync_clerk()
	world.shopper_choice = 0
