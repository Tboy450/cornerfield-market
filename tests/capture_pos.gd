extends SceneTree
## Scripted register render for review.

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
	world.state.stocks.beans = 6
	world.state.open_store()
	world.state.open_till()
	var order = world.state.reserve(1, "beans")
	world.shopper_order = order
	world.shopper_phase = "waiting_at_checkout"
	world.player.position = Vector3(3.7, 0.3, 6.2)
	world.player.camera.look_at(Vector3(4.8, 1.3, 6.2))
	world.begin_register_sale()
	world.pos_scan()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for frame in range(6):
		world._layout_hud()
		await process_frame
	var scan_result = await _shot("/opt/cursor/artifacts/pos_register_scanned.png")
	print("POS_SCAN_PREVIEW ", scan_result, " total=", world.pos.total())
	world.pos_cash()
	world.pos_change(100)
	world.pos_change(100)
	for frame in range(4):
		world._layout_hud()
		await process_frame
	var change_result = await _shot("/opt/cursor/artifacts/pos_register_change_fitted.png")
	print("POS_CHANGE_PREVIEW ", change_result, " given=", world.pos.change_given, " due=", world.pos.change_due())
	quit(0 if scan_result == OK and change_result == OK else 1)
