extends SceneTree
## Starts the real game and checks that the player stands on the farm with everything in place.

var failed := false


func _init() -> void:
	_run.call_deferred()


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	failed = failed or not ok


func _run() -> void:
	var main: Node3D = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(main)
	var world: World = main.get_node("World")
	var player: Player = main.get_node("Player")
	if not world.is_built:
		await world.built
	for i in 72 * 2:
		await physics_frame
	var start: Vector3 = world.item(&"START").global_position
	_check("the whole world is built", world.is_built and world.gates.size() > 0)
	_check("the player is where the game starts, not falling  %s, start %s" % [player.global_position, start],
		player.global_position.distance_to(start) < 0.5 and player.velocity.length() < 0.1)
	_check("the player stands on the ground", player.ground() != null)
	var knife: Knife = main.get_node("Knife")
	var story: Story = get_first_node_in_group(&"story")
	for i in 72 * 5:
		if story != null and story.is_ready:
			break
		await process_frame
	_check("the story has started", story != null and story.is_ready)
	_check("the knife stands in the first mushroom", knife.global_position.distance_to(world.item(&"C1").global_position) < 1.5)
	_check("there are plants to cut", get_nodes_in_group(&"plant").size() > 0 or not main.find_children("*", "Plant", true, false).is_empty())
	_check("seeds have somewhere to go", get_first_node_in_group(Harvest.GROUP) != null)
	_check("the rising air is there", get_first_node_in_group(&"breath") != null)
	quit(1 if failed else 0)
