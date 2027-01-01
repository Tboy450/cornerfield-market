extends SceneTree
## Review captures of the current store. Not a gameplay check.

func _initialize() -> void:
	call_deferred("_capture")

func _shot(world, path: String) -> void:
	for frame in range(4):
		world._layout_hud()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func _capture() -> void:
	var world = load("res://main.tscn").instantiate()
	world.persistence_enabled = false
	root.add_child(world)
	world.set_process(false)
	world.player.set_physics_process(false)
	for product in world.Catalog.IDS:
		world.state.stocks[product] = 8
	world.state.open_store()
	world.dashboard_panel.set_collapsed(true, false)
	world.guide_panel.set_collapsed(true, false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	world.player.position = Vector3(-1.2, 0.3, 10.4)
	world.player.camera.look_at(Vector3(0, 1.4, 4))
	world._refresh()
	await _shot(world, "/opt/cursor/artifacts/readable_entrance_open.png")
	world.player.position = Vector3(0, 0.3, 2.2)
	world.player.camera.look_at(Vector3(0, 1.3, -4))
	await _shot(world, "/opt/cursor/artifacts/refined_back_aisle.png")
	world.player.position = Vector3(-3.4, 0.3, 6.6)
	world.player.camera.look_at(Vector3(-8, 1.2, 7.2))
	await _shot(world, "/opt/cursor/artifacts/refined_receiving.png")
	world.player.position = Vector3(2.4, 0.3, 8.8)
	world.player.camera.look_at(Vector3(5.2, 1.2, 6.6))
	world.state.receiving = 12
	world.state.receiving_product = "beans"
	world._refresh()
	world.player.position = Vector3(-5.6, 0.3, 8.6)
	world.player.camera.look_at(Vector3(-8, 1.15, 7.45))
	await _shot(world, "/opt/cursor/artifacts/readable_receiving.png")
	world.player.position = Vector3(2.4, 0.3, 8.8)
	world.player.camera.look_at(Vector3(5.2, 1.2, 6.6))
	await _shot(world, "/opt/cursor/artifacts/refined_checkout.png")
	print("REVIEW_CAPTURES_DONE")
	quit()
