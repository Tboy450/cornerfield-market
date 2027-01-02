extends RefCounted
const State = preload("res://scripts/retail_state.gd")
const Pos = preload("res://scripts/pos_session.gd")
const Catalog = preload("res://scripts/catalog.gd")

static func finish_sale(world) -> bool:
	if not world.state.till_open and not world.pos_open:
		if not world.begin_register_sale():
			return false
	if not world.pos_open and not world.begin_register_sale():
		return false
	var guard := 0
	while world.pos.unscanned() > 0 and guard < 24:
		if not world.pos_scan():
			return false
		guard += 1
	if world.pos.coupon_offered and not world.pos.coupon_applied:
		world.pos_coupon()
	if not world.pos_cash() or not world.pos_exact_change():
		return false
	return world.pos_finish()

static func run(check: Callable, directory: String) -> void:
	var pos = Pos.new()
	pos.start("Mara", [{"order_id": 1, "product": "beans", "quantity": 1, "unit_price": 149}], false, false, false)
	check.call(pos.total() == 149 and pos.unscanned() == 1 and not pos.choose_cash(), "A sale cannot be paid before the item is scanned")
	check.call(pos.scan_next() and pos.void_last() and pos.unscanned() == 1, "Void puts the last scanned unit back")
	check.call(pos.scan_next() and pos.choose_cash() and pos.tender == 500 and pos.change_due() == 351, "Cash tender uses the smallest bill that covers $1.49")
	check.call(not pos.add_change(500) and pos.add_change(100) and pos.add_change(100) and pos.add_change(100), "Change cannot exceed the amount due")
	check.call(pos.add_change(25) and pos.add_change(25) and pos.add_change(1) and pos.ready_to_finish(), "Counted change unlocks the cash sale")
	var quick = Pos.new()
	quick.start("Mara", [{"order_id": 3, "product": "beans", "quantity": 1, "unit_price": 149}], false, false, false)
	check.call(quick.scan_next() and quick.choose_cash() and quick.give_exact_change() and quick.ready_to_finish() and quick.change_given == 351, "Exact change fills the amount due in one action")
	var coupon = Pos.new()
	coupon.start("Priya", [{"order_id": 2, "product": "soap", "quantity": 1, "unit_price": 299}], true, true, true)
	check.call(coupon.scan_next() and coupon.apply_coupon() and coupon.total() == 269, "CORNER10 takes ten percent off after scanning")
	check.call(coupon.choose_card() and coupon.ready_to_finish() and coupon.matched_request(), "A card request can be paid by card")
	var state = State.new()
	state.open_store()
	state.stocks.beans = 2
	var order = state.reserve(1, "beans")
	check.call(state.settle_orders([order], 134, "card") and state.revenue == 134 and state.card_sales == 134 and state.cash_sales == 0, "A discounted card sale records the charged total")
	check.call(state.refund_last([{"product": "beans", "quantity": 1}], 134, "card") and state.stocks.beans == 2 and state.revenue == 0 and state.cash == 50000, "A return restores stock and reverses the charged sale")
	state.stocks.soap = 1
	state.open_store()
	var soap = state.reserve(1, "soap")
	check.call(state.open_till() and state.till_cash == state.TILL_FLOAT, "Opening the till places the starting float")
	check.call(state.settle_orders([soap], 299, "cash") and state.till_cash == state.TILL_FLOAT + 299 and state.cash_sales == 299, "A cash sale increases the drawer by the charged total")
	var saved = State.new()
	check.call(saved.apply_save(state.save_data()).is_empty() and saved.cash_sales == 299 and saved.till_cash == state.till_cash and not saved.till_open, "Till totals survive a save and the drawer resumes closed")
	var legacy = state.save_data()
	legacy.version = 4
	legacy.erase("till_open")
	legacy.erase("till_cash")
	legacy.erase("cash_sales")
	legacy.erase("card_sales")
	legacy.erase("cash_refunds")
	legacy.erase("satisfaction")
	var upgraded = State.new()
	check.call(upgraded.apply_save(legacy).is_empty() and upgraded.cash_sales == upgraded.revenue and upgraded.save_data().version == State.SAVE_VERSION, "Version-4 saves count earlier revenue as cash sales")

static func scene_checks(world, check: Callable, directory: String) -> void:
	world.persistence_enabled = false
	world.close_pos()
	world.state = State.new()
	world.state.changed.connect(world._on_state_changed)
	world.state.stocks.beans = 4
	world.state.open_store()
	world.state.open_till()
	var order = world.state.reserve(1, "beans")
	world.shopper_order = order
	world.shopper_phase = "waiting_at_checkout"
	world.player.position = Vector3(3.7, 0.3, 6.2)
	check.call(world.begin_register_sale() and world.pos_open and world.state.revenue == 0, "Starting checkout opens the register without completing the sale")
	check.call(not world.pos_finish() and world.state.orders.has(order), "An unscanned basket cannot be finished")
	check.call(world.pos_scan() and world.pos_cash() and world.pos.change_due() == 351, "Scanning reveals the cash change due")
	check.call(world.pos_change(100) and world.pos_change(100) and world.pos_change(100) and world.pos_change(25) and world.pos_change(25) and world.pos_change(1) and world.pos_finish() and world.state.revenue == 149 and "Beans" in world.last_receipt and not world.pos_open, "Exact change completes the scanned sale and prints a receipt")
	check.call(world.pos_return() and world.state.stocks.beans == 4 and world.state.revenue == 0, "The last sale can be returned when no customer is waiting")
