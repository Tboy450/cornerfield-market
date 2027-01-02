extends RefCounted
## Simulation owns stock and integer-cent accounting; visuals only observe it.
signal changed
const Catalog = preload("res://scripts/catalog.gd")
const CASE_SIZE := 12
const CAPACITY := 12
const SAVE_VERSION := 6
const BACKROOM_CAP := 36
const CLERK_WAGE := 1800
const TILL_FLOAT := 20000
# Legacy first-product constants/accessor retain the original regression contract.
const UNIT_COST := 70
const PRICE := 149
var cash := 50000
var day := 1
var is_open := false
var stocks: Dictionary = {}
var prices: Dictionary = {}
var shelf_assignments: Dictionary = {}
var shelf: int:
	get: return int(stocks["beans"])
	set(value): stocks["beans"] = value
var carried := 0
var carried_product := ""
var receiving := 0
var receiving_product := ""
var incoming := 0
var incoming_product := ""
var delivery_seconds := 0.0
var orders: Dictionary = {}
var next_order_id := 1
var revenue := 0
var cost_of_goods := 0
var purchases := 0
var sold := 0
var walkouts := 0
var opening_cash := 50000
var last_report: Dictionary = {}
var wages := 0
var clerk_hired := false
var missed_stock := 0
var missed_price := 0
var missed_wait := 0
var till_open := false
var till_cash := 0
var cash_sales := 0
var card_sales := 0
var cash_refunds := 0
var satisfaction := 0
var backroom: Dictionary = {}
var shelf_age: Dictionary = {}
var damaged := 0
var damaged_product := ""
var waste := 0
var waste_cost := 0

func _init() -> void:
	for product in Catalog.IDS:
		stocks[product] = 0
		prices[product] = int(Catalog.PRODUCTS[product].price)
		shelf_assignments[product] = product
		backroom[product] = 0
		shelf_age[product] = 0

## Older saves gain products introduced after them: empty, at the default price,
## on their own home shelf. An older save that already lists such a product is rejected.
static func _migrate(data: Dictionary) -> Dictionary:
	var version := int(data.version)
	if version == 1:
		data.shelf_assignments = {}
		for product in Catalog.IDS:
			if int(Catalog.PRODUCTS[product].since) <= 1:
				data.shelf_assignments[product] = product
	for product in Catalog.IDS:
		if int(Catalog.PRODUCTS[product].since) <= version:
			continue
		for field in ["stocks", "prices", "shelf_assignments"]:
			if not data.get(field) is Dictionary:
				return data
		if data.stocks.has(product) or data.prices.has(product) or data.shelf_assignments.has(product) or product in data.shelf_assignments.values():
			return {}
		data.stocks[product] = 0
		data.prices[product] = int(Catalog.PRODUCTS[product].price)
		data.shelf_assignments[product] = product
	if version < 4:
		data.wages = 0
		data.clerk_hired = false
		data.missed_stock = 0
		data.missed_price = 0
		data.missed_wait = 0
	if version < 5:
		data.till_open = false
		data.till_cash = 0
		# Older sales predate the drawer split, so they count as cash.
		data.cash_sales = int(data.get("revenue", 0))
		data.card_sales = 0
		data.cash_refunds = 0
		data.satisfaction = 0
	if version < 6:
		data.backroom = {}
		data.shelf_age = {}
		for product in Catalog.IDS:
			data.backroom[product] = 0
			data.shelf_age[product] = 0
		data.damaged = 0
		data.damaged_product = ""
		data.waste = 0
		data.waste_cost = 0
	data.version = SAVE_VERSION
	return data

func order_case(product: String = "beans") -> bool:
	if not Catalog.PRODUCTS.has(product):
		return false
	var cost := CASE_SIZE * int(Catalog.PRODUCTS[product].cost)
	if incoming > 0 or receiving > 0 or cash < cost:
		return false
	cash -= cost
	purchases += cost
	incoming = CASE_SIZE
	incoming_product = product
	delivery_seconds = 4.0
	changed.emit()
	return true

func tick(delta: float) -> void:
	if incoming == 0:
		return
	delivery_seconds = maxf(0.0, delivery_seconds - maxf(delta, 0.0))
	if delivery_seconds == 0.0:
		receiving = incoming
		receiving_product = incoming_product
		incoming = 0
		incoming_product = ""
		changed.emit()

func collect_case() -> bool:
	if receiving == 0 or carried > 0:
		return false
	carried = receiving
	carried_product = receiving_product
	receiving = 0
	receiving_product = ""
	changed.emit()
	return true

func restock(product: String = "beans") -> int:
	if not stocks.has(product) or carried_product != product:
		return 0
	# Unpaid reservations still occupy capacity so cancellation cannot overfill.
	var count := mini(carried, CAPACITY - int(stocks[product]) - reserved_units(product))
	if count <= 0:
		return 0
	stocks[product] += count
	if int(shelf_age.get(product, 0)) == 0:
		shelf_age[product] = 1
	carried -= count
	if carried == 0:
		carried_product = ""
	changed.emit()
	return count

func store_case() -> bool:
	if carried != CASE_SIZE or not backroom.has(carried_product):
		return false
	if int(backroom[carried_product]) + carried > BACKROOM_CAP:
		return false
	backroom[carried_product] += carried
	carried = 0
	carried_product = ""
	changed.emit()
	return true

func take_backroom(product: String) -> bool:
	if carried > 0 or not backroom.has(product) or int(backroom[product]) < CASE_SIZE:
		return false
	backroom[product] -= CASE_SIZE
	carried = CASE_SIZE
	carried_product = product
	changed.emit()
	return true

func count_shelf(product: String) -> Dictionary:
	if not stocks.has(product):
		return {}
	var found_damage := false
	var life := int(Catalog.PRODUCTS[product].shelf_life)
	if life > 0 and int(stocks[product]) > 0 and int(shelf_age.get(product, 0)) >= life and damaged == 0:
		stocks[product] -= 1
		damaged = 1
		damaged_product = product
		found_damage = true
	changed.emit()
	return {"product": product, "shelf": int(stocks[product]), "backroom": int(backroom.get(product, 0)), "age": int(shelf_age.get(product, 0)), "damaged": found_damage}

func discard_damaged() -> bool:
	if damaged <= 0 or not Catalog.PRODUCTS.has(damaged_product):
		return false
	waste += damaged
	waste_cost += damaged * int(Catalog.PRODUCTS[damaged_product].cost)
	damaged = 0
	damaged_product = ""
	changed.emit()
	return true

func _expire_stock() -> void:
	for product in Catalog.IDS:
		var life := int(Catalog.PRODUCTS[product].shelf_life)
		if life <= 0 or int(stocks[product]) <= 0:
			shelf_age[product] = 0
			continue
		shelf_age[product] = int(shelf_age.get(product, 0)) + 1
		if int(shelf_age[product]) > life:
			var lost := int(stocks[product])
			waste += lost
			waste_cost += lost * int(Catalog.PRODUCTS[product].cost)
			stocks[product] = 0
			shelf_age[product] = 0

func reserved_units(product: String = "") -> int:
	var total := 0
	for order in orders.values():
		if product.is_empty() or order.product == product:
			total += int(order.quantity)
	return total

func set_price(product: String, cents: int) -> bool:
	if not prices.has(product) or cents < 1 or cents > 9999:
		return false
	prices[product] = cents
	changed.emit()
	return true

func slot_for_product(product: String) -> String:
	for slot in shelf_assignments:
		if shelf_assignments[slot] == product:
			return slot
	return ""

func assign_shelf(slot: String, product: String) -> bool:
	if is_open or not shelf_assignments.has(slot) or not Catalog.PRODUCTS.has(product):
		return false
	var current: String = shelf_assignments[slot]
	if current == product:
		return true
	if int(stocks[current]) > 0 or int(stocks[product]) > 0 or reserved_units(current) > 0 or reserved_units(product) > 0:
		return false
	# One shelf per product. Swap both empty labels rather than orphaning a product.
	var previous_slot = slot_for_product(product)
	shelf_assignments[previous_slot] = current
	shelf_assignments[slot] = product
	changed.emit()
	return true

func reserve(quantity: int = 1, product: String = "beans") -> int:
	if not stocks.has(product) or not is_open or quantity <= 0 or int(stocks[product]) < quantity:
		return -1
	var id := next_order_id
	next_order_id += 1
	stocks[product] -= quantity
	# Snapshot price at pickup; later shelf-price edits do not reprice this basket.
	orders[id] = {"product": product, "quantity": quantity, "unit_price": int(prices[product]), "unit_cost": int(Catalog.PRODUCTS[product].cost)}
	changed.emit()
	return id

func checkout(id: int) -> bool:
	if not orders.has(id):
		return false
	var order: Dictionary = orders[id]
	return settle_orders([id], int(order.quantity) * int(order.unit_price), "cash")

## Charge `charged` cents for these orders. A coupon may lower the shelf total, never raise it.
func settle_orders(ids: Array, charged: int, method: String) -> bool:
	if method != "cash" and method != "card":
		return false
	var shelf := 0
	var cost := 0
	var quantity := 0
	for id in ids:
		if not orders.has(id):
			return false
		var order: Dictionary = orders[id]
		shelf += int(order.quantity) * int(order.unit_price)
		cost += int(order.quantity) * int(order.unit_cost)
		quantity += int(order.quantity)
	if charged < 0 or charged > shelf or ids.is_empty():
		return false
	for id in ids:
		orders.erase(id)
	cash += charged
	revenue += charged
	cost_of_goods += cost
	sold += quantity
	if method == "cash":
		cash_sales += charged
		if till_open:
			till_cash += charged
	else:
		card_sales += charged
	changed.emit()
	return true

func open_till() -> bool:
	if till_open:
		return false
	till_open = true
	if till_cash == 0 and cash_sales == 0 and cash_refunds == 0:
		till_cash = TILL_FLOAT
	changed.emit()
	return true

func close_till() -> bool:
	if not till_open:
		return false
	till_open = false
	changed.emit()
	return true

func expected_till() -> int:
	if till_cash == 0 and cash_sales == 0 and cash_refunds == 0 and not till_open:
		return 0
	return TILL_FLOAT + cash_sales - cash_refunds

func refund_last(lines: Array, charged: int, method: String) -> bool:
	if charged <= 0 or lines.is_empty():
		return false
	var quantity := 0
	var cost := 0
	for line in lines:
		var product := str(line.product)
		if not stocks.has(product) or int(stocks[product]) + int(line.quantity) > CAPACITY:
			return false
		quantity += int(line.quantity)
		cost += int(line.quantity) * int(Catalog.PRODUCTS[product].cost)
	if cash < charged or revenue < charged or sold < quantity or cost_of_goods < cost:
		return false
	for line in lines:
		stocks[str(line.product)] += int(line.quantity)
	cash -= charged
	revenue -= charged
	cost_of_goods -= cost
	sold -= quantity
	if method == "cash":
		cash_sales -= charged
		cash_refunds += charged
		if till_open:
			till_cash -= charged
	else:
		card_sales -= charged
	changed.emit()
	return true

func cancel(id: int) -> bool:
	if not orders.has(id):
		return false
	var order: Dictionary = orders[id]
	stocks[order.product] += int(order.quantity)
	orders.erase(id)
	walkouts += 1
	changed.emit()
	return true

## Closing returns unpaid goods. That is a restock, not a customer walkout.
func return_unpaid(id: int) -> bool:
	if not orders.has(id):
		return false
	var order: Dictionary = orders[id]
	stocks[order.product] += int(order.quantity)
	orders.erase(id)
	changed.emit()
	return true

## Empty-handed visits still count as walkouts. Reason counters explain the day.
func note_miss(reason: String) -> void:
	walkouts += 1
	match reason:
		"price":
			missed_price += 1
		"wait":
			missed_wait += 1
		_:
			missed_stock += 1
	changed.emit()

func hire_clerk() -> bool:
	if clerk_hired or cash < CLERK_WAGE:
		return false
	cash -= CLERK_WAGE
	wages += CLERK_WAGE
	clerk_hired = true
	changed.emit()
	return true

func open_store() -> void:
	is_open = true
	last_report = {}
	changed.emit()

func daily_report() -> Dictionary:
	return {"day": day, "revenue": revenue, "cost_of_goods": cost_of_goods,
		"gross_profit": revenue - cost_of_goods, "purchases": purchases,
		"cash": cash, "cash_change": cash - opening_cash, "sold": sold, "walkouts": walkouts,
		"wages": wages, "missed_stock": missed_stock, "missed_price": missed_price, "missed_wait": missed_wait,
		"clerk_hired": clerk_hired, "till_open": till_open, "till_cash": till_cash,
		"cash_sales": cash_sales, "card_sales": card_sales, "cash_refunds": cash_refunds,
		"expected_till": expected_till(), "satisfaction": satisfaction,
		"waste": waste, "waste_cost": waste_cost, "backroom": backroom.duplicate()}

func close_store() -> Dictionary:
	is_open = false
	till_open = false
	for id in orders.keys():
		return_unpaid(id)
	last_report = daily_report()
	changed.emit()
	return last_report.duplicate()

func next_day() -> bool:
	if is_open or last_report.is_empty():
		return false
	day += 1
	opening_cash = cash
	revenue = 0
	cost_of_goods = 0
	purchases = 0
	sold = 0
	walkouts = 0
	wages = 0
	clerk_hired = false
	missed_stock = 0
	missed_price = 0
	missed_wait = 0
	till_open = false
	till_cash = 0
	cash_sales = 0
	card_sales = 0
	cash_refunds = 0
	satisfaction = 0
	waste = 0
	waste_cost = 0
	_expire_stock()
	last_report = {}
	changed.emit()
	return true

func save_data() -> Dictionary:
	# Transient shoppers are not saved. Return their units in the saved snapshot
	# without changing the running game or counting a restart as a walkout.
	var saved_stocks = stocks.duplicate()
	for order in orders.values():
		saved_stocks[order.product] += int(order.quantity)
	return {"version": SAVE_VERSION, "shelf_assignments": shelf_assignments.duplicate(), "cash": cash, "day": day, "opening_cash": opening_cash,
		"revenue": revenue, "cost_of_goods": cost_of_goods, "purchases": purchases,
		"sold": sold, "walkouts": walkouts, "next_order_id": next_order_id,
		"stocks": saved_stocks, "prices": prices.duplicate(),
		"carried": carried, "carried_product": carried_product,
		"receiving": receiving, "receiving_product": receiving_product,
		"incoming": incoming, "incoming_product": incoming_product,
		"delivery_seconds": delivery_seconds, "day_closed": not last_report.is_empty(),
		"wages": wages, "clerk_hired": clerk_hired, "missed_stock": missed_stock,
		"missed_price": missed_price, "missed_wait": missed_wait,
		"till_open": till_open, "till_cash": till_cash, "cash_sales": cash_sales,
		"card_sales": card_sales, "cash_refunds": cash_refunds, "satisfaction": satisfaction,
		"backroom": backroom.duplicate(), "shelf_age": shelf_age.duplicate(),
		"damaged": damaged, "damaged_product": damaged_product, "waste": waste, "waste_cost": waste_cost}

static func _whole(value: Variant, minimum: int, maximum: int) -> bool:
	return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and is_finite(float(value)) and float(value) == floorf(float(value)) and value >= minimum and value <= maximum

func apply_save(data: Variant) -> String:
	# Validate everything before touching live state. JSON numbers may be floats.
	if not data is Dictionary or not _whole(data.get("version"), 1, SAVE_VERSION):
		return "Unsupported save version or malformed save."
	data = _migrate(data.duplicate(true))
	if data.is_empty():
		return "Save lists goods its version did not have."
	if not data.get("shelf_assignments") is Dictionary or data.shelf_assignments.size() != Catalog.IDS.size():
		return "Invalid shelf assignments."
	var assigned: Array = []
	for slot in Catalog.IDS:
		var product = data.shelf_assignments.get(slot)
		if not product is String or not Catalog.PRODUCTS.has(product) or product in assigned:
			return "Invalid or duplicate shelf product."
		assigned.append(product)
	for field in ["cash", "opening_cash", "revenue", "cost_of_goods", "purchases"]:
		if not _whole(data.get(field), 0, 9000000000000):
			return "Invalid money field: " + field
	for field in ["day", "next_order_id"]:
		if not _whole(data.get(field), 1, 1000000000):
			return "Invalid counter: " + field
	for field in ["sold", "walkouts"]:
		if not _whole(data.get(field), 0, 1000000000):
			return "Invalid counter: " + field
	for field in ["wages", "missed_stock", "missed_price", "missed_wait"]:
		if not _whole(data.get(field), 0, 1000000000):
			return "Invalid counter: " + field
	if not data.get("clerk_hired") is bool:
		return "Invalid clerk state."
	if bool(data.clerk_hired) and int(data.wages) < CLERK_WAGE:
		return "Hired clerk is missing the day's wage."
	if int(data.cash) != int(data.opening_cash) + int(data.revenue) - int(data.purchases) - int(data.wages):
		return "Save cash does not reconcile."
	for field in ["till_cash", "cash_sales", "card_sales", "cash_refunds"]:
		if not _whole(data.get(field), 0, 9000000000000):
			return "Invalid till field: " + field
	if not data.get("till_open") is bool or not _whole(data.get("satisfaction"), -1000000, 1000000):
		return "Invalid register state."
	if int(data.cash_sales) + int(data.card_sales) != int(data.revenue):
		return "Register sales do not match revenue."
	if not data.get("stocks") is Dictionary or not data.get("prices") is Dictionary or data.stocks.size() != Catalog.IDS.size() or data.prices.size() != Catalog.IDS.size():
		return "Invalid product inventory."
	var saved_stocks: Dictionary = {}
	var saved_prices: Dictionary = {}
	for product in Catalog.IDS:
		if not _whole(data.stocks.get(product), 0, CAPACITY) or not _whole(data.prices.get(product), 1, 9999):
			return "Invalid stock or price for " + product
		saved_stocks[product] = int(data.stocks[product])
		saved_prices[product] = int(data.prices[product])
	for field in ["carried", "receiving", "incoming"]:
		if not _whole(data.get(field), 0, CASE_SIZE):
			return "Invalid case quantity."
		var product = data.get(field + "_product")
		if not product is String or (int(data[field]) == 0 and product != "") or (int(data[field]) > 0 and not Catalog.PRODUCTS.has(product)):
			return "Invalid case product."
	if not _whole(data.receiving, 0, 0) and int(data.receiving) != CASE_SIZE:
		return "Incomplete receiving case."
	if not _whole(data.incoming, 0, 0) and int(data.incoming) != CASE_SIZE:
		return "Incomplete incoming case."
	if int(data.receiving) > 0 and int(data.incoming) > 0:
		return "Receiving slot is overbooked."
	var seconds = data.get("delivery_seconds")
	if not (typeof(seconds) == TYPE_FLOAT or typeof(seconds) == TYPE_INT) or not is_finite(float(seconds)) or seconds < 0 or seconds > 4:
		return "Invalid delivery timer."
	if (int(data.incoming) == 0) != (float(seconds) == 0.0):
		return "Delivery timer does not match the incoming case."
	if not data.get("day_closed") is bool:
		return "Invalid day state."
	if not data.get("backroom") is Dictionary or not data.get("shelf_age") is Dictionary:
		return "Invalid backroom inventory."
	for product in Catalog.IDS:
		if not _whole(data.backroom.get(product), 0, BACKROOM_CAP) or not _whole(data.shelf_age.get(product), 0, 1000):
			return "Invalid backroom or shelf age for " + product
	if not _whole(data.get("damaged"), 0, 1) or not _whole(data.get("waste"), 0, 1000000000) or not _whole(data.get("waste_cost"), 0, 9000000000000):
		return "Invalid waste count."
	var damaged_id = data.get("damaged_product")
	if not damaged_id is String or (int(data.damaged) == 0 and damaged_id != "") or (int(data.damaged) > 0 and not Catalog.PRODUCTS.has(damaged_id)):
		return "Invalid damaged product."
	for field in ["cash", "day", "opening_cash", "revenue", "cost_of_goods", "purchases", "sold", "walkouts", "next_order_id", "carried", "receiving", "incoming"]:
		set(field, int(data[field]))
	stocks = saved_stocks
	prices = saved_prices
	shelf_assignments = data.shelf_assignments.duplicate()
	carried_product = data.carried_product
	receiving_product = data.receiving_product
	incoming_product = data.incoming_product
	delivery_seconds = float(seconds)
	wages = int(data.wages)
	clerk_hired = bool(data.clerk_hired)
	missed_stock = int(data.missed_stock)
	missed_price = int(data.missed_price)
	missed_wait = int(data.missed_wait)
	till_open = false
	till_cash = int(data.till_cash)
	cash_sales = int(data.cash_sales)
	card_sales = int(data.card_sales)
	cash_refunds = int(data.cash_refunds)
	satisfaction = int(data.satisfaction)
	backroom = {}
	shelf_age = {}
	for product in Catalog.IDS:
		backroom[product] = int(data.backroom[product])
		shelf_age[product] = int(data.shelf_age[product])
	damaged = int(data.damaged)
	damaged_product = str(data.damaged_product)
	waste = int(data.waste)
	waste_cost = int(data.waste_cost)
	orders.clear()
	is_open = false
	last_report = daily_report() if data.day_closed else {}
	changed.emit()
	return ""
