extends SceneTree
## The finished sounds in assets/audio, as the game decodes them: up to date with their recipe, right
## length, no clipping, no click where the loop comes round, hits on the beat.
## godot --headless --xr-mode off -s tests/audio_parts_test.gd

## Samples by which Godot's resampler delays every stream, compressed or not.
const DELAY := 2

var _failed := false
var _kick: PackedFloat32Array


func _init() -> void:
	for part in MusicParts.LOOPS:
		var sound := _finished(part, MusicParts.make(part), true)
		if part == &"kit1":
			_kick = sound
		var most := 0.0
		var steps := 0.0
		for i in range(1, sound.size()):
			most = maxf(most, absf(sound[i]))
			steps = maxf(steps, absf(sound[i] - sound[i - 1]))
		var seam := absf(sound[0] - sound[-1])
		_check("%s: whole loop, peak %.2f, step at the seam %.3f of the largest" % [part, most, seam / steps],
			sound.size() == 211680 and most < 0.95 and most > 0.8 and seam < steps * 0.35)
	for which in [1, 2, 3, 4]:
		var sound := _finished(MusicParts.build_up_name(which), MusicParts.make_build_up(which), false)
		var end := 0.0
		var most := 0.0
		for i in sound.size():
			most = maxf(most, absf(sound[i]))
			if i > sound.size() - Synth.RATE / 2:
				end = maxf(end, absf(sound[i]))
		_check("build-up %d: %.1f s, peak %.2f, last half second %.4f" % [which, sound.size() / float(Synth.RATE), most, end],
			absf(sound.size() / float(Synth.RATE) - MusicParts.BUILD_LEAD - MusicParts.BUILD_UP[which]) < 0.001 and most < 0.9 and end < 0.02)
	for sound in SfxParts.NAMES:
		_finished(sound, SfxParts.make(sound), false)
	_finished(&"wind", SfxParts.make_wind(), true)
	var late := 0.0
	for bar in 4:
		for beat: float in [0.0, 2.5]:
			var from := int((bar * 4 + beat) * MusicParts.BEAT)
			var i := from
			while absf(_kick[i]) < 0.3:
				i += 1
			late = maxf(late, float(i - from) / Synth.RATE)
	_check("kicks are there %.1f ms after their beat" % (late * 1000.0), late < 0.006)
	quit(1 if _failed else 0)


## The file, decoded by the engine sample for sample.
func _finished(sound: StringName, recipe: PackedFloat32Array, is_loop: bool) -> PackedFloat32Array:
	var file: AudioStreamWAV = load(AudioFiles.path_of(sound))
	var player := file.instantiate_playback()
	player.start(0.0)
	var heard := player.mix_audio(AudioServer.get_mix_rate() / Synth.RATE, recipe.size() * (2 if is_loop else 1) + DELAY)
	var out := PackedFloat32Array()
	out.resize(recipe.size())
	var wrong := 0.0
	var all := 0.0
	var is_same := true
	# A sound that does not loop ends without its last few samples.
	for i in mini(recipe.size(), heard.size() - DELAY):
		out[i] = heard[i + DELAY].x
		wrong += (out[i] - recipe[i]) ** 2
		all += recipe[i] ** 2
		# Not the very first one: before it the resampler has silence, not the end of the loop.
		if is_loop and i > 0:
			is_same = is_same and heard[i + DELAY] == heard[i + DELAY + recipe.size()]
	var clean := 10.0 * log(all / maxf(wrong, 1e-9)) / log(10.0)
	_check("%s: the file is the recipe, noise %.0f dB below it%s" % [sound, clean, ", and comes round exactly" if is_loop else ""],
		clean > 10.0 and is_same and file.format == AudioStreamWAV.FORMAT_QOA)
	return out


func _check(what: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", what)
	_failed = _failed or not ok
