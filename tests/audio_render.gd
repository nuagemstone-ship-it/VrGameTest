extends SceneTree
## Records what the game really plays, in real time, to a wav file.
## godot --headless --xr-mode off -s tests/audio_render.gd -- <folder> <farm|layer1|full|drop1|drop2|drop3|drop4>

var _music: Node


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var what := args[1]
	await process_frame
	_music = root.get_node("Music")
	while not _music.is_ready:
		await process_frame
	var tape := AudioEffectRecord.new()
	tape.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), tape)
	match what:
		"farm":
			# The start of the game, then the farm as it sounds after the first wave.
			tape.set_recording_active(true)
			await create_timer(9.6).timeout
			_music.set_parts_for(1)
			await create_timer(28.8).timeout
		"layer1":
			_music.set_area(&"layer1")
			_music.set_parts_for(1)
			_music.set_part(&"echo", 1.0, 0.1)
			tape.set_recording_active(true)
			await create_timer(28.8).timeout
		"full":
			_music.set_parts_for(4)
			tape.set_recording_active(true)
			for area: StringName in [&"farm", &"layer1", &"layer2", &"layer3", &"root"]:
				_music.set_area(area)
				await create_timer(12.0).timeout
		_:
			var which := int(what.right(1))
			_music.set_parts_for(which - 1)
			_music.set_area([&"farm", &"layer1", &"layer2", &"layer3", &"root"][which])
			_music.set_held_back()
			await create_timer(2.0).timeout
			tape.set_recording_active(true)
			await create_timer(3.0).timeout
			_music.drop(which)
			while _music.beat_time() < 28.8:
				await process_frame
	tape.set_recording_active(false)
	var path := "%s/%s-music-%s.wav" % [args[0], Time.get_datetime_string_from_system().replace("-", "").replace("T", "-").replace(":", "").left(13), what]
	tape.get_recording().save_to_wav(path)
	print("saved ", path)
	quit()
