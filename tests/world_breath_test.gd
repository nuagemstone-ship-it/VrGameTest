extends SceneTree
## The rising air, with the real player in the real world.
## godot --headless --xr-mode off -s tests/world_breath_test.gd

const Rig := preload("res://tests/player_rig.gd")
const HZ := 72.0

var rig: Rig
var world: World
var breath := Breath.new()
## Fastest way down in the last 3 m above ground.
var hardest := 0.0


func _init() -> void:
	rig = Rig.new()
	root.add_child(rig)
	world = load("res://scenes/world/world.tscn").instantiate()
	world.place_player = false
	root.add_child(world)
	root.add_child(breath)
	breath.set_physics_process(false)
	await world.built
	for gate in world.gates:
		gate.open(0.0)
	for i in 3:
		await physics_frame

	breath.strength = 1.0
	breath.set_reach(-62.0)
	_on_the_ground()
	_ride_up()
	_wide_hall()
	await _dive()
	_steer()
	_hands_first()
	_top()
	_edge()
	_asleep()
	_speeds()
	quit(1 if rig.failed else 0)


## 0 tucked, 1 as wide as counts. Optionally held to one side.
func _arms(spread: float, to := Vector3.ZERO) -> void:
	var half := (breath.tucked + breath.span * spread) * 0.5
	rig.left = Vector3(-half, -0.25, 0.0) + to
	rig.right = Vector3(half, -0.25, 0.0) + to


func _start(at: Vector3) -> void:
	hardest = 0.0
	rig.start(at, HZ)


func _tick() -> void:
	breath.step(rig.player, 1.0 / HZ)
	rig.tick()
	var player := rig.player
	if breath._height_above_ground(player.global_position) < 2.9 and not player.is_supported():
		hardest = maxf(hardest, -player.velocity.y)


func _run(seconds: float) -> void:
	for i in roundi(seconds * HZ):
		_tick()


func _on_the_ground() -> void:
	# START is far from the column, so stand on the grass right under the wide top of it.
	_arms(0.0)
	_start(Vector3(0, 1.2, 6.0))
	_run(1.5)
	var at := rig.player.global_position
	_run(1.0)
	rig.check("standing with tucked arms, nothing pulls", rig.player.global_position.distance_to(at) < 0.02, "%.3f m" % rig.player.global_position.distance_to(at))
	rig.finish()


func _ride_up() -> void:
	_arms(1.0)
	_start(Vector3(0.5, -61.9, 0.3))
	var time := 0.0
	while rig.player.global_position.y < 0.0 and time < 30.0:
		_tick()
		time += 1.0 / HZ
	rig.check("arms wide from -62 to 0 in 11 to 14 s", time > 11.0 and time < 14.0, "%.1f s" % time)
	rig.finish()


func _wide_hall() -> void:
	_arms(1.0)
	_start(Vector3(4.2, -34, 0))
	_run(4.5)
	rig.check("from the side of the wide hall up through its ceiling", rig.player.global_position.y > -15.0, "y %.1f" % rig.player.global_position.y)
	rig.finish()


func _dive() -> void:
	for lowest: float in [-20.0, -62.0]:
		var gate := world.gates[1 if lowest == -20.0 else 3]
		gate.close()
		for i in 3:
			await physics_frame
		breath.set_reach(lowest)
		_arms(0.0)
		_start(Vector3(0.4, 1.5, 0.2))
		rig.player.velocity = Vector3.DOWN * 12.0
		var fastest := 0.0
		var time := 0.0
		while breath._height_above_ground(rig.player.global_position) > 0.02 and time < 20.0:
			_tick()
			if rig.player.global_position.y < lowest + 12.0 and rig.player.global_position.y > lowest + 8.0:
				fastest = maxf(fastest, -rig.player.velocity.y)
			time += 1.0 / HZ
		rig.check("dives at 9 m/s to %d" % lowest, absf(fastest - 9.0) < 0.3, "%.1f m/s, %.1f s" % [fastest, time])
		rig.check("and lands no faster than 3 m/s", hardest <= 3.05 and hardest > 1.0, "%.2f m/s" % hardest)
		rig.finish()
		gate.open(0.0)
		for i in 3:
			await physics_frame
	breath.set_reach(-62.0)


func _steer() -> void:
	_arms(0.75, Vector3(0.5, 0, 0))
	_start(Vector3(0, -50, 0))
	_run(1.5)
	rig.check("drifts at most 1.5 m/s towards the hands", rig.player.velocity.x > 1.2 and rig.player.velocity.x < 1.55 and absf(rig.player.velocity.z) < 0.1, str(rig.player.velocity))
	rig.finish()


func _hands_first() -> void:
	_arms(1.0)
	_start(Vector3(0.5, -30, 0.3))
	_run(0.1)
	rig.player.left_hand.state = PlayerHand.PLANTED
	rig.player.velocity = Vector3(0.1, 0.2, 0.3)
	breath.step(rig.player, 1.0 / HZ)
	rig.check("off while a hand is planted", rig.player.velocity == Vector3(0.1, 0.2, 0.3) and not breath.is_carrying)
	rig.player.left_hand.state = PlayerHand.FREE
	rig.finish()


func _top() -> void:
	# Out of the flower, looking along -Z, hands evenly spread.
	_arms(1.0)
	_start(Vector3(0.3, -12, 0.5))
	var time := 0.0
	while time < 15.0 and not (time > 3.0 and breath._height_above_ground(rig.player.global_position) < 0.03 and rig.player.global_position.y > -1.5):
		_tick()
		time += 1.0 / HZ
	var at := rig.player.global_position
	rig.check("set down on the grass where you look", Vector2(at.x, at.z).length() > 6.0 and at.z < -5.5 and at.y > -1.2 and at.y < 1.0, "%s after %.1f s" % [at, time])
	rig.check("softly", hardest <= 3.05, "%.2f m/s" % hardest)
	_run(0.5)
	rig.check("and stays there", rig.player.global_position.distance_to(at) < 0.25, "%.2f m" % rig.player.global_position.distance_to(at))
	rig.finish()


func _edge() -> void:
	breath.strength = 0.0
	_arms(0.3)
	var bad := []
	var slow := 0.0
	var worst := 0.0
	for i in 36:
		var angle := TAU * i / 36.0
		var out := Vector3(cos(angle), 0, sin(angle))
		_start(out * 21.6 + Vector3.UP * 1.5)
		rig.player.velocity = out * 2.0
		var time := 0.0
		while time < 15.0 and not (time > 2.0 and rig.player.ground() != null):
			_tick()
			time += 1.0 / HZ
		_run(0.5)
		var at := rig.player.global_position
		var on := rig.player.ground()
		if on == null or on.name != &"F1" or rig.player.velocity.length() > 0.05:
			bad.append("%d degrees: %s on %s, goal %s, height %.2f, speed %s" % [i * 10, at, on, breath._goal, breath._height_above_ground(at), rig.player.velocity])
		slow = maxf(slow, time)
		worst = maxf(worst, hardest)
		rig.finish()
	rig.check("off the edge anywhere, back standing on clear grass", bad.is_empty(), "36 falls, longest %.1f s, hardest landing %.2f m/s %s" % [slow, worst, bad])
	breath.strength = 1.0


func _asleep() -> void:
	breath.strength = 0.0
	_arms(1.0)
	_start(Vector3(0.3, -5, 0.3))
	_run(1.0)
	rig.check("no air while the cave sleeps", rig.player.velocity.y < -8.0)
	rig.check("falls no faster than 12 m/s", rig.player.velocity.y >= -12.0)
	rig.finish()


func _speeds() -> void:
	breath.strength = 1.0
	_arms(1.0)
	_start(Vector3(0.3, -50, 0.3))
	_run(2.0)
	var low := 9.0
	var high := 0.0
	for i in 72:
		_tick()
		low = minf(low, rig.player.velocity.y)
		high = maxf(high, rig.player.velocity.y)
	rig.check("rises at a steady 5 m/s", low > 4.98 and high < 5.02, "%.3f to %.3f" % [low, high])
	rig.finish()
