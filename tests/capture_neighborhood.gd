extends SceneTree
## Scripted day-2 render for review. Not part of the headless check count.

func _initialize() -> void:
	call_deferred("_capture")

func _shot(path: String) -> int:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(path)

func _capture() -> void:
	var world = load("res://main.tscn").instantiate()
	world.persistence_enabled = false
	root.add_child(world)
	world.set_process(false)
	world.player.set_physics_process(false)
	for product in world.Catalog.IDS:
		world.state.stocks[product] = 12
	world.state.close_store()
	world.state.next_day()
	world.player.position = Vector3(-9.5, 0.3, 6.6)
	world.perform_action("staff")
	world.state.open_store()
	world.visit_timer = 0.0
	world.shopper_choice = 0
	for step in range(900):
		world.simulate(0.1)
		if world._queue_length() >= 2 and not world._front_visitor().is_empty() and world._front_visitor().phase == "waiting_at_checkout":
			break
	world.dashboard_panel.set_collapsed(false, false)
	world._refresh()
	world.player.position = Vector3(1.8, 0.3, 8.6)
	world.player.camera.look_at(Vector3(4.4, 1.2, 7.2))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for frame in range(6):
		world._layout_hud()
		await process_frame
	var queue_result = await _shot("/opt/cursor/artifacts/day2_checkout_queue.png")
	print("QUEUE_PREVIEW ", queue_result, " visitors=", world.visitors.size(), " queue=", world._queue_length())
	world.player.position = Vector3(-7.8, 0.3, 6.3)
	world.player.camera.look_at(Vector3(-9.6, 1.2, 6.2))
	for frame in range(4):
		world._layout_hud()
		await process_frame
	var clerk_result = await _shot("/opt/cursor/artifacts/day2_clerk_and_staff_board.png")
	print("CLERK_PREVIEW ", clerk_result, " hired=", world.state.clerk_hired)
	world.state.set_price("soap", 399)
	world.shopper_choice = 1
	world.visit_timer = 0.0
	for step in range(500):
		world.simulate(0.1)
		if world.state.missed_price > 0:
			break
	world._refresh()
	world.player.position = Vector3(5.4, 0.3, 6.0)
	world.player.camera.look_at(Vector3(7.0, 1.05, 4.4))
	for frame in range(4):
		world._layout_hud()
		await process_frame
	var price_result = await _shot("/opt/cursor/artifacts/day2_price_tag_markup.png")
	print("PRICE_PREVIEW ", price_result)
	world.state.close_store()
	world._dismiss_visitors()
	for step in range(400):
		if world.visitors.is_empty():
			break
		world.simulate(0.1)
	world._refresh()
	world._layout_hud()
	for frame in range(6):
		world._layout_hud()
		await process_frame
	var report_result = await _shot("/opt/cursor/artifacts/day2_report.png")
	print("REPORT_PREVIEW ", report_result, " wages=", world.state.last_report.get("wages", -1), " stocks=", world.state.stocks, " orders=", world.state.orders.size(), " sign=", world.staff_sign.text)
	quit(0 if queue_result == OK and clerk_result == OK and price_result == OK and report_result == OK else 1)
