extends RefCounted
## One register transaction. The store settles money only after this session is paid.
const Catalog = preload("res://scripts/catalog.gd")
const DENOMS := [2000, 1000, 500, 100, 25, 10, 5, 1]
const COUPON := "CORNER10"
var customer := ""
var lines: Array[Dictionary] = []
var phase := "scanning"
var coupon_offered := false
var coupon_applied := false
var asks_card := false
var preferred_card := false
var tender := 0
var change_given := 0
var pay_method := ""

func start(customer_name: String, basket: Array, card_preferred: bool, wants_coupon: bool, card_question: bool) -> void:
	customer = customer_name
	lines.clear()
	for entry in basket:
		lines.append({
			"order_id": int(entry.order_id),
			"product": str(entry.product),
			"quantity": int(entry.quantity),
			"unit_price": int(entry.unit_price),
			"scanned": 0,
		})
	phase = "scanning"
	coupon_offered = wants_coupon
	coupon_applied = false
	asks_card = card_question
	preferred_card = card_preferred
	tender = 0
	change_given = 0
	pay_method = ""

func subtotal() -> int:
	var total := 0
	for line in lines:
		total += int(line.quantity) * int(line.unit_price)
	return total

func discount() -> int:
	if not coupon_applied:
		return 0
	return int(round(float(subtotal()) * 0.10))

func total() -> int:
	return subtotal() - discount()

func unscanned() -> int:
	var left := 0
	for line in lines:
		left += int(line.quantity) - int(line.scanned)
	return left

func scan_next() -> bool:
	if phase != "scanning":
		return false
	for line in lines:
		if int(line.scanned) < int(line.quantity):
			line.scanned += 1
			return true
	return false

func void_last() -> bool:
	if phase != "scanning":
		return false
	for index in range(lines.size() - 1, -1, -1):
		if int(lines[index].scanned) > 0:
			lines[index].scanned -= 1
			return true
	return false

func apply_coupon() -> bool:
	if phase != "scanning" or not coupon_offered or coupon_applied or unscanned() > 0:
		return false
	coupon_applied = true
	return true

static func tender_for(amount: int) -> int:
	for bill in [100, 500, 1000, 2000, 5000, 10000]:
		if bill >= amount:
			return bill
	return amount

func choose_cash() -> bool:
	if phase != "scanning" or unscanned() > 0 or total() <= 0:
		return false
	phase = "change"
	pay_method = "cash"
	tender = tender_for(total())
	change_given = 0
	return true

func change_due() -> int:
	return maxi(tender - total(), 0)

func add_change(denom: int) -> bool:
	if phase != "change" or denom not in DENOMS:
		return false
	if change_given + denom > change_due():
		return false
	change_given += denom
	return true

func choose_card() -> bool:
	if phase != "scanning" or unscanned() > 0 or total() <= 0:
		return false
	phase = "paid"
	pay_method = "card"
	tender = total()
	change_given = 0
	return true

func give_exact_change() -> bool:
	if phase != "change":
		return false
	change_given = change_due()
	return true

func ready_to_finish() -> bool:
	if pay_method == "card":
		return phase == "paid"
	return phase == "change" and change_given == change_due()

func matched_request() -> bool:
	if not asks_card:
		return true
	return (pay_method == "card") == preferred_card

func order_ids() -> Array:
	var ids: Array = []
	for line in lines:
		ids.append(int(line.order_id))
	return ids
