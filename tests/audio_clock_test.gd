extends SceneTree
## The clock of the music, its beats and the order of a drop.
## godot --headless --xr-mode off -s tests/audio_clock_test.gd

var _failed := false
var _beats: Array = []
var _music: Node


func _init() -> void:
	await process_frame
	_music = root.get_node("Music")
	for i in 100:
		await process_frame
	if not _music.follows_audio:
		# This one is about real time, so it starts itself again without that.
		var said := []
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--xr-mode", "off", "-s", "tests/audio_clock_test.gd"], said, true)
		print(said[0])
		quit(code)
		return
	var frames := 0
	while not _music.is_ready:
		await process_frame
		frames += 1
	print("loaded in %d frames" % frames)
	_music.beat.connect(func(n: int) -> void: _beats.append([n, _music.beat_time(), _heard()]))

	await _run(1.5)
	_check("before the first drop it just runs", _music.beat_time() > 1.0)
	_music.hold_back()
	_beats.clear()
	await _run(8.5)
	var gaps := _gaps()
	_check("held back: heartbeats 1.2 s apart, counted from 0", _beats.size() >= 3 and _beats[0][0] == 0 and gaps.x > 1.1 and gaps.y < 1.3, "%d beats, %.3f to %.3f s" % [_beats.size(), gaps.x, gaps.y])
	_check("only air and the heartbeat play on the farm", _playing() == ([&"air", &"heart"] as Array), str(_playing()))

	for which: int in [1, 2, 3, 4]:
		await _one_drop(which)
	_music.set_parts_for(2)
	_check("a loaded save plays at once", _playing().has(&"bass") and _playing().has(&"kit2"), str(_playing()))
	_music.set_held_back()
	_check("and so does a held back one", _playing() == ([&"air", &"heart", &"pluck", &"echo", &"bass", &"kit1", &"kit2", &"hat", &"pan"] as Array), str(_playing()))
	quit(1 if _failed else 0)


func _one_drop(which: int) -> void:
	var length: float = MusicParts.BUILD_UP[which]
	_beats.clear()
	_music.drop(which)
	var from: float = _music.beat_time()
	_check("drop %d: starts at -%.1f minus the wait for a heartbeat" % [which, length], from <= -length and from > -length - 1.35, "%.2f" % from)
	var last := from
	var back := 0.0
	var step := 0.0
	var loud := 0.0
	var landed := [INF]
	var on_drop := func(_n: int) -> void: landed[0] = _music.beat_time()
	_music.dropped.connect(on_drop)
	var real := Time.get_ticks_usec()
	var drift := 0.0
	while last < 1.9:
		await process_frame
		var now: float = _music.beat_time()
		back = minf(back, now - last)
		step = maxf(step, now - last)
		if now > -0.3 and now < -0.05 and _music._groove.playing and _music.state == _music.BUILDING:
			loud = 1.0
		drift = maxf(drift, absf((Time.get_ticks_usec() - real) / 1e6 - (now - from)))
		last = now
	_music.dropped.disconnect(on_drop)
	_check("  never goes back, never jumps", back >= 0.0 and step < 0.12, "largest step %.3f s, at most %.3f s off the wall clock" % [step, drift])
	_check("  lands at 0", absf(landed[0]) < 0.03, "%.3f s" % landed[0])
	_check("  nothing of the old loop is left before it", loud == 0.0)
	_check("  beats count from 0 at the drop", _beats.size() == 4 and _beats[0][0] == 0 and _beats[3][0] == 3, str(_beats.map(func(b: Array) -> String: return "%d at %.3f" % [b[0], b[1]])))
	var off := 0.0
	for b: Array in _beats:
		# The loop starts a moment early, at its own end.
		off = maxf(off, absf(wrapf(b[1] - b[2], -4.8, 4.8)))
	_check("  and fit what is heard within 30 ms", off < 0.03, "%.3f s" % off)
	var goal: Array = MusicParts.LOOPS.filter(func(p: StringName) -> bool: return p == &"boom" or _music.JOINS[which].get(p, 99) == 0)
	_check("  the right parts play", _playing() == goal, str(_playing()))


## Where the groove really is, without the smooth clock.
func _heard() -> float:
	return _music._groove.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()


func _playing() -> Array:
	return MusicParts.LOOPS.filter(func(p: StringName) -> bool: return _music._stream.get_sync_stream_volume(MusicParts.LOOPS.find(p)) > -60.0)


func _gaps() -> Vector2:
	var out := Vector2(INF, 0)
	for i in range(1, _beats.size()):
		var gap: float = _beats[i][1] - _beats[i - 1][1]
		out = Vector2(minf(out.x, gap), maxf(out.y, gap))
	return out


func _run(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(what: String, ok: bool, detail := "") -> void:
	print("PASS " if ok else "FAIL ", what, "  [%s]" % detail if detail != "" else "")
	_failed = _failed or not ok
