extends RefCounted
const State = preload("res://scripts/retail_state.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Saves = preload("res://scripts/save_store.gd")

static func run(check: Callable, directory: String) -> void:
	var state = State.new()
	check.call(state.order_case("honey"), "A honey case can be ordered for the backroom")
	state.tick(4)
	check.call(state.collect_case() and state.store_case() and state.backroom.honey == 12 and state.carried == 0, "A collected case can be stored in the backroom")
	check.call(state.take_backroom("honey") and state.carried == 12 and state.backroom.honey == 0, "A stored case can be taken back out")
	check.call(state.restock("honey") == 12 and state.shelf_age.honey == 1, "Stocking starts the shelf age")
	var counted = state.count_shelf("honey")
	check.call(counted.shelf == 12 and not counted.damaged, "A fresh honey shelf counts clean")
	state.close_store()
	check.call(state.next_day() and state.stocks.honey == 12 and state.shelf_age.honey == 2, "Honey stays sellable through its second day")
	state.close_store()
	check.call(state.next_day() and state.stocks.honey == 0 and state.waste == 12 and state.waste_cost == 2160, "Honey left past its shelf life becomes waste")
	var aged = State.new()
	aged.stocks.oats = 4
	aged.shelf_age.oats = 3
	var pulled = aged.count_shelf("oats")
	check.call(pulled.damaged and aged.stocks.oats == 3 and aged.damaged == 1, "Counting a near-expiry shelf pulls one damaged unit")
	check.call(aged.discard_damaged() and aged.waste == 1 and aged.damaged == 0, "Damaged goods can be discarded")
	var saved = State.new()
	check.call(saved.apply_save(state.save_data()).is_empty() and saved.waste == 12 and saved.backroom.honey == 0, "Backroom and waste survive a save")
	var old = state.save_data()
	old.version = 5
	old.erase("backroom")
	old.erase("shelf_age")
	old.erase("damaged")
	old.erase("damaged_product")
	old.erase("waste")
	old.erase("waste_cost")
	var migrated = State.new()
	check.call(migrated.apply_save(old).is_empty() and migrated.save_data().version == 6 and migrated.backroom.beans == 0, "A version-5 save gains an empty backroom")
	var path = directory.path_join("freight-save.json")
	check.call(Saves.save(saved, path).ok, "Version-6 progress saves")

static func scene_checks(world, check: Callable, _directory: String) -> void:
	world.persistence_enabled = false
	world.state = State.new()
	world.state.changed.connect(world._on_state_changed)
	world.state.order_case("beans")
	world.state.tick(4)
	world.player.position = Vector3(-8, 0.3, 8.5)
	check.call(world.perform_action("receiving"), "Receiving still hands over the case")
	world.player.position = Vector3(-9.2, 0.3, 3.8)
	check.call(world.perform_action("backroom") and world.state.backroom.beans == 12, "The backroom stores a carried case")
	world.selected_product = "beans"
	check.call(world.perform_action("backroom") and world.state.carried == 12, "The backroom returns the selected case")
	world.player.position = Vector3(-7, 0.3, 5.7)
	check.call(world.perform_action("shelf") and world.state.stocks.beans == 12, "A backroom case still stocks the shelf")
	check.call(world.perform_action("shelf") and "Counted Beans" in world.notice.text, "An empty-handed shelf interaction counts stock")
