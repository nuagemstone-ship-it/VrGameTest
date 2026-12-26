extends SceneTree
## Every part of the music: right length, no clipping, no click where the loop comes round, hits on the beat.
## godot --headless --xr-mode off -s tests/audio_parts_test.gd

var _failed := false


func _init() -> void:
	for part in MusicParts.LOOPS:
		var sound := MusicParts.make(part)
		var most := 0.0
		var steps := 0.0
		for i in range(1, sound.size()):
			most = maxf(most, absf(sound[i]))
			steps = maxf(steps, absf(sound[i] - sound[i - 1]))
		var seam := absf(sound[0] - sound[-1])
		_check("%s: whole loop, peak %.2f, step at the seam %.3f of the largest" % [part, most, seam / steps],
			sound.size() == 211680 and most < 0.95 and most > 0.8 and seam < steps * 0.35)
	for which in [1, 2, 3, 4]:
		var sound := MusicParts.make_build_up(which)
		var end := 0.0
		var most := 0.0
		for i in sound.size():
			most = maxf(most, absf(sound[i]))
			if i > sound.size() - Synth.RATE / 2:
				end = maxf(end, absf(sound[i]))
		_check("build-up %d: %.1f s, peak %.2f, last half second %.4f" % [which, sound.size() / float(Synth.RATE), most, end],
			absf(sound.size() / float(Synth.RATE) - MusicParts.BUILD_LEAD - MusicParts.BUILD_UP[which]) < 0.001 and most < 0.9 and end < 0.02)
	var kick := MusicParts.make(&"kit1")
	var late := 0.0
	for bar in 4:
		for beat: float in [0.0, 2.5]:
			var from := int((bar * 4 + beat) * MusicParts.BEAT)
			var i := from
			while absf(kick[i]) < 0.3:
				i += 1
			late = maxf(late, float(i - from) / Synth.RATE)
	_check("kicks are there %.1f ms after their beat" % (late * 1000.0), late < 0.006)
	quit(1 if _failed else 0)


func _check(what: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", what)
	_failed = _failed or not ok
