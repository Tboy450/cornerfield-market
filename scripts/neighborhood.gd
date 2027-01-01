extends RefCounted
## Deterministic neighborhood demand used from day 2 onward.
## Day 1 keeps the tutorial shopper loop in the store scene.
const Catalog = preload("res://scripts/catalog.gd")
const PROFILES := [
	{"name": "Mara", "shirt": "b85c38", "wants": ["beans", "oats"], "markup": 0.25, "patience": 42.0, "card": false, "coupon": false, "asks_card": false},
	{"name": "Ellis", "shirt": "3d6b4f", "wants": ["soap"], "markup": 0.0, "patience": 36.0, "card": true, "coupon": false, "asks_card": true},
	{"name": "Jun", "shirt": "3f5f8a", "wants": ["honey", "beans"], "markup": 0.45, "patience": 48.0, "card": false, "coupon": false, "asks_card": false},
	{"name": "Priya", "shirt": "8a4f72", "wants": ["oats", "soap"], "markup": 0.15, "patience": 40.0, "card": true, "coupon": true, "asks_card": true},
	{"name": "Tomas", "shirt": "6a6238", "wants": ["beans"], "markup": 0.05, "patience": 34.0, "card": false, "coupon": false, "asks_card": true},
]

static func profile(choice: int) -> Dictionary:
	return PROFILES[posmod(choice, PROFILES.size())]

## Highest shelf price this shopper will pay, in cents. Default prices always clear.
static func ceiling(product: String, markup: float) -> int:
	var base := int(Catalog.PRODUCTS[product].price)
	return int(round(float(base) * (1.0 + markup)))

static func accepts(product: String, price: int, markup: float) -> bool:
	return Catalog.PRODUCTS.has(product) and price <= ceiling(product, markup)

static func daypart(open_seconds: float) -> String:
	if open_seconds < 45.0:
		return "Morning"
	if open_seconds < 110.0:
		return "Midday rush"
	return "Afternoon"

static func arrival_gap(open_seconds: float) -> float:
	match daypart(open_seconds):
		"Midday rush":
			return 2.4
		"Afternoon":
			return 3.6
		_:
			return 4.2

static func floor_limit(open_seconds: float) -> int:
	return 4 if daypart(open_seconds) == "Midday rush" else 3
