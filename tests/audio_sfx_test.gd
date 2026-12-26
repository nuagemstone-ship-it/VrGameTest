extends SceneTree
## Wind and hand taps, with the real player.
## godot --headless --xr-mode off -s tests/audio_sfx_test.gd

const Rig := preload("res://tests/player_rig.gd")

var rig: Rig


func _init() -> void:
	rig = Rig.new()
	root.add_child(rig)
	for sound in SfxParts.NAMES:
		var made := SfxParts.make(sound)
		rig.check("%s: starts and ends quietly" % sound, absf(made[0]) < 0.02 and absf(made[-1]) < 0.02)
	var wind := SfxParts.make_wind()
	var step := 0.0
	for i in range(1, wind.size()):
		step = maxf(step, absf(wind[i] - wind[i - 1]))
	rig.check("the wind comes round without a click", absf(wind[0] - wind[-1]) < step, "%.4f, largest step %.4f" % [absf(wind[0] - wind[-1]), step])

	await process_frame
	var sfx: Sfx = get_first_node_in_group(Sfx.GROUP)
	rig.check("it is in the game", sfx != null)
	while sfx._sounds.is_empty():
		await process_frame

	for sort: StringName in [&"stone", &"wood", &"plant"]:
		var floor_ := StaticBody3D.new()
		floor_.collision_layer = 1
		floor_.set_meta(&"surface", sort)
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = Vector3(4, 1, 4)
		floor_.add_child(shape)
		root.add_child(floor_)
		floor_.position = Vector3(0, -0.5, 0)
		for i in 3:
			await physics_frame
		rig.left = Vector3(-0.2, -0.3, -0.3)
		rig.right = Vector3(0.3, 0.0, 0.0)
		rig.start(Vector3(0, 0.02, 0), 72.0)
		sfx._player = null
		await process_frame
		await process_frame
		var before := sfx._next
		for i in 20:
			rig.left.y -= 0.025
			rig.tick()
		rig.check("a hand on %s sounds like %s, once" % [sort, sort], sfx._next == (before + 1) % Sfx.VOICES and sfx._voices[before].stream == sfx._sounds[sort])
		rig.finish()
		floor_.free()

	rig.start(Vector3(0, 100, 0), 72.0)
	sfx._player = null
	rig.left = Vector3(-0.3, -0.3, 0)
	var loudest := 0.0
	for i in 120:
		await process_frame
		rig.tick()
		loudest = maxf(loudest, sfx._gust)
	rig.check("wind while falling", loudest > 0.5 and sfx._wind.playing, "%.2f" % loudest)
	rig.player.velocity = Vector3.ZERO
	for i in 2000:
		await process_frame
		rig.player.velocity = Vector3.ZERO
		if not sfx._wind.playing:
			break
	rig.check("and none when it is over", not sfx._wind.playing)
	rig.finish()
	quit(1 if rig.failed else 0)
