extends SceneTree
## Headless play-through of day 1 register and day 2 neighborhood shift.

const PosTests = preload("res://tests/pos_tests.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error(message)
	print("PLAYTEST_FAIL ", message)
	quit(1)

func _run() -> void:
	var world = load("res://main.tscn").instantiate()
	world.persistence_enabled = false
	root.add_child(world)
	world.set_process(false)
	world.player.set_physics_process(false)
	await process_frame
	if not world.state.order_case("beans"):
		_fail("could not order beans")
		return
	world.simulate(4.0)
	world.player.position = Vector3(-8, 0.3, 8.5)
	if not world.perform_action("receiving"):
		_fail("could not collect delivery")
		return
	world.player.position = Vector3(-9.2, 0.3, 3.8)
	if not world.perform_action("backroom") or world.state.backroom.beans != 12:
		_fail("could not store the case in the backroom")
		return
	world.selected_product = "beans"
	if not world.perform_action("backroom"):
		_fail("could not take the case back from the backroom")
		return
	world.player.position = Vector3(-7, 0.3, 5.7)
	if not world.perform_action("shelf"):
		_fail("could not stock beans")
		return
	world.state.open_store()
	for step in range(800):
		world.simulate(0.1)
		if world.shopper_phase == "waiting_at_checkout":
			break
	if world.shopper_phase != "waiting_at_checkout":
		_fail("day 1 shopper never reached checkout")
		return
	world.player.position = Vector3(3.7, 0.3, 6.2)
	if not world.begin_register_sale() or world.state.till_open == false:
		_fail("register did not open the till")
		return
	if not world.begin_register_sale() or not world.pos_open:
		_fail("register sale did not start")
		return
	if world.pos_finish():
		_fail("unscanned sale finished")
		return
	if not PosTests.finish_sale(world) or world.state.revenue != 149:
		_fail("scanned cash sale did not settle")
		return
	world.state.close_store()
	if not world.state.next_day() or world.state.day != 2:
		_fail("could not start day 2")
		return
	for product in world.Catalog.IDS:
		world.state.stocks[product] = 8
	world.state.open_store()
	world.visit_timer = 0.0
	world.shopper_choice = 0
	for step in range(900):
		world.simulate(0.1)
		var front = world._front_visitor()
		if not front.is_empty() and front.phase == "waiting_at_checkout":
			break
	var front = world._front_visitor()
	if front.is_empty() or front.phase != "waiting_at_checkout":
		_fail("day 2 neighbor never reached the register")
		return
	var revenue_before = world.state.revenue
	if not PosTests.finish_sale(world) or world.state.revenue <= revenue_before:
		_fail("day 2 register sale did not settle")
		return
	print("PLAYTEST_OK day=", world.state.day, " revenue=", world.state.revenue, " cash=", world.state.cash, " visitors=", world.visitors.size())
	quit(0)
