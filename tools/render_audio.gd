extends SceneTree
## Makes all music and sounds and writes them to assets/audio, compressed (QOA).
## Run it after every change in music_parts.gd, sfx_parts.gd, sound_parts.gd or synth.gd, and commit the files:
## godot --headless --xr-mode off -s tools/render_audio.gd

var _bytes := 0


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(AudioFiles.FOLDER)
	for part in MusicParts.LOOPS:
		_save(part, MusicParts.make(part), true)
	for which in range(1, MusicParts.BUILD_UP.size()):
		_save(MusicParts.build_up_name(which), MusicParts.make_build_up(which), false)
	for sound in SfxParts.NAMES:
		_save(sound, SfxParts.make(sound), false)
	_save(&"wind", SfxParts.make_wind(), true)
	for sound in SoundParts.NAMES:
		_save(SoundParts.file_name(sound), SoundParts.make(sound), false)
	print("all sounds: %.2f MB" % (_bytes / 1e6))
	quit()


func _save(sound: StringName, samples: PackedFloat32Array, is_loop: bool) -> void:
	# Godot only compresses while it reads a wav file, so it goes through one.
	var raw := "user://render_audio.wav"
	Synth.to_wav(samples).save_to_wav(raw)
	var packed := AudioStreamWAV.load_from_file(raw, {"compress/mode": 2, "edit/trim": false, "edit/normalize": false})
	DirAccess.remove_absolute(raw)
	assert(packed.format == AudioStreamWAV.FORMAT_QOA)
	if is_loop:
		packed.loop_mode = AudioStreamWAV.LOOP_FORWARD
		packed.loop_begin = 0
		packed.loop_end = samples.size()
	var path := AudioFiles.path_of(sound)
	var failed := ResourceSaver.save(packed, path)
	assert(failed == OK)
	var size := FileAccess.get_file_as_bytes(path).size()
	_bytes += size
	print("%s: %.1f s, %d KB" % [sound, samples.size() / float(Synth.RATE), size / 1024])
