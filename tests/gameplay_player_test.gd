extends SceneTree
## The real player takes the knife from the holster, swings it through a plant,
## gets the seeds and lets the knife fly back. Hands are scripted, nothing else is.

const RIG := preload("res://tests/player_rig.gd")
const Cuts := preload("res://tests/gameplay_cuts.gd")

var failed := false


func _init() -> void:
	_run.call_deferred()


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	failed = failed or not ok


func _run() -> void:
	var rig: Node3D = RIG.new()
	root.add_child(rig)
	rig.box(Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	rig.start(Vector3.ZERO, 72.0)
	var player: Player = rig.player
	var hand := player.right_hand
	var knife: Knife = load("res://scenes/gameplay/knife.tscn").instantiate()
	rig.add_child(knife)
	var harvest: Harvest = load("res://scenes/gameplay/harvest.tscn").instantiate()
	player.add_child(harvest)
	var plant := Plant.new()
	plant.kind = PlantKinds.named(&"mushroom_cap")
	plant.position = Vector3(0, 0, -0.65)
	rig.add_child(plant)
	await _ticks(rig, 20)

	_check("the knife waits in its holster", knife.hand == null and knife.global_position.distance_to(rig.eyes()) < 0.8)
	rig.right = knife.global_position - rig.eyes()
	await _ticks(rig, 20)
	hand.grip = 1.0
	await _ticks(rig, 4)
	_check("squeezing at the holster takes it", hand.held == knife)

	rig.right = Vector3(0.6, -0.3, -0.35)
	await _ticks(rig, 30)
	_check("it stays in the hand", hand.held == knife and knife.global_position.distance_to(hand.global_position) < 0.05)
	# The palm turns so the edge leads, then the hand crosses at about 3 m/s.
	hand.controller.rotation = Vector3.ZERO
	# The blade points ahead whatever the grip angle is, so it always crosses the plant.
	var edge := (knife.global_basis * knife.edge_facing).normalized()
	var blade := (knife.global_basis * Vector3.FORWARD).normalized()
	var now := Basis(edge, blade, edge.cross(blade))
	var wanted := Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.LEFT.cross(Vector3.FORWARD))
	hand.controller.global_basis = wanted * now.inverse() * hand.controller.global_basis
	await _ticks(rig, 10)
	var cuts := [0]
	knife.cut_made.connect(func(_width: float) -> void: cuts[0] += 1)
	for i in 28:
		rig.right.x -= 0.042
		await _ticks(rig, 1)
	await Cuts.finish(self)
	await _ticks(rig, 30)
	print("     cuts %d, plant growing back %s, edge faced %s" % [cuts[0], plant.is_growing(), knife.global_basis * knife.edge_facing])
	_check("a swing through the plant cuts it", cuts[0] > 0 and plant.is_growing())
	await _ticks(rig, 72 * 4)
	_check("its seeds arrive at the wrist", harvest.counts.get(&"mushroom_cap", 0) > 0)

	hand.grip = 0.0
	await _ticks(rig, 30)
	_check("letting go sends the knife back", hand.held == null and knife.global_position.distance_to(rig.eyes()) < 0.8)
	quit(1 if failed else 0)


func _ticks(rig: Node3D, count: int) -> void:
	for i in count:
		await physics_frame
		rig.tick()
