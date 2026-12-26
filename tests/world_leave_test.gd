extends SceneTree
## Leaving the world while it is still being built must never lock up, and the next one must stand.
## godot --headless --xr-mode off -s tests/world_leave_test.gd

func _init() -> void:
	var scene: PackedScene = load("res://scenes/world/world.tscn")
	var early := 0
	for frames: int in [0, 1, 2, 3, 5, 7, 8, 9, 10, 11, 12, 13, 15, 18, 22]:
		var world: World = scene.instantiate()
		root.add_child(world)
		for i in frames:
			await process_frame
		early += int(not world.is_built)
		if frames % 2 == 0:
			root.remove_child(world)
		world.queue_free()
	print("PASS left 15 worlds, %d of them unfinished" % early if early > 9 else "FAIL the worlds were finished too soon to test anything")
	var last: World = scene.instantiate()
	root.add_child(last)
	await last.built
	print("PASS and the next one stands")
	# And quits in the middle of one more.
	root.add_child(scene.instantiate())
	for i in 12:
		await process_frame
	quit(0 if early > 9 else 1)
