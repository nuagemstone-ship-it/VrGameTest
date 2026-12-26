class_name MusicParts
## Makes every part of the music (GAME_PLAN section 9): D major pentatonic, 100 beats a minute, 4 bars.
## All loops have the same length and start together, so any mix of them fits.
## Only tools/render_audio.gd makes them; the game plays the finished files. Run it after every change here.

const BEAT := 13230
const LOOP := BEAT * 16
const ROOTS: Array[int] = [38, 31, 35, 33]

const LOOPS: Array[StringName] = [
	&"air", &"heart", &"drips", &"pluck", &"echo", &"bass", &"deep", &"kit1", &"kit2", &"hat", &"kit3",
	&"pan", &"glass", &"voice", &"lead", &"boom",
]
## Seconds of build-up before each drop.
const BUILD_UP: Array[float] = [0.0, 4.8, 9.6, 6.0, 4.8]

## Silence before each build-up, so that it can be started a little early.
const BUILD_LEAD := 0.1

static func build_up_name(which: int) -> StringName:
	return "build_up_%d" % which


const PLUCK: Array[int] = [
	62, 0, 69, 0, 71, 69, 0, 66,
	62, 0, 71, 0, 69, 66, 0, 64,
	66, 0, 71, 0, 74, 71, 0, 69,
	64, 0, 69, 0, 71, 69, 0, 64,
]
const LEAD: Array[int] = [74, 74, 74, 78, 76, 76, 74, 74, 71, 71, 71, 74, 76, 0, 0, 0]
const THUMB: Array[Vector3] = [Vector3(1, 1.0, 0.26), Vector3(2, 0.14, 0.12), Vector3(5.4, 0.22, 0.045)]
const STEEL: Array[Vector3] = [Vector3(1, 1.0, 0.2), Vector3(2, 0.55, 0.14), Vector3(3, 0.28, 0.07), Vector3(4.1, 0.08, 0.03)]
const BELL: Array[Vector3] = [Vector3(1, 1.0, 1.0), Vector3(1.004, 0.4, 1.3), Vector3(2.76, 0.3, 0.45), Vector3(5.4, 0.12, 0.14)]


static func make(part: StringName) -> PackedFloat32Array:
	var out := Synth.silence(LOOP)
	match part:
		&"air": out = _air()
		&"heart": _heart(out)
		&"drips": _drips(out)
		&"pluck":
			_pluck(out)
			Synth.room(out, 0.35)
		&"echo":
			_pluck(out)
			Synth.low_pass(out, 2600.0, true)
			out = Synth.echoes(out, 0.45, 0.5)
			Synth.room(out, 0.5)
		&"bass": _bass(out)
		&"deep": _deep(out)
		&"kit1": _kit1(out)
		&"kit2": _kit2(out)
		&"hat": _hat(out)
		&"kit3": _kit3(out)
		&"pan": _pan(out)
		&"glass": _glass(out)
		&"voice": out = _voice()
		&"lead": _lead(out)
		&"boom": _boom(out)
	Synth.level(out)
	return out


# --- Quiet things ---

static func _air() -> PackedFloat32Array:
	var wind := Synth.noise(LOOP, 11)
	Synth.low_pass(wind, 420.0, true)
	Synth.high_pass(wind, 90.0)
	# Whole turns in one loop, so nothing jumps at the end.
	var low := TAU * 1410.0 / LOOP
	var high := TAU * 2112.0 / LOOP
	for i in LOOP:
		var u := TAU * i / LOOP
		var swell := 0.65 - 0.35 * cos(u * 2.0)
		var tone := _triangle(low * i) * (0.6 + 0.4 * sin(u)) + _triangle(high * i) * (0.45 + 0.35 * sin(u + 2.0))
		wind[i] = wind[i] * swell * 1.1 + tone * 0.16
	Synth.room(wind, 0.5)
	return wind


static func _triangle(turn: float) -> float:
	return sin(turn) - sin(turn * 3.0) / 9.0 + sin(turn * 5.0) / 25.0


## Two soft thumps, for a small speaker too: some of it lies an octave higher.
static func thump(loud: float) -> PackedFloat32Array:
	var out := Synth.silence(int(0.55 * Synth.RATE))
	for beat: Vector2 in [Vector2(0.0, 1.0), Vector2(0.2, 0.62)]:
		var start := int(beat.x * Synth.RATE)
		var turn := 0.0
		for i in int(0.34 * Synth.RATE):
			var t := float(i) / Synth.RATE
			turn += TAU * (50.0 + 22.0 * exp(-t * 40.0)) / Synth.RATE
			var shape := minf(t / 0.008, 1.0) * exp(-t * 13.0)
			out[start + i] += (sin(turn) + 0.6 * sin(turn * 2.0) + 0.3 * sin(turn * 3.0) + 0.1 * sin(turn * 4.0)) * shape * beat.y * loud
	Synth.soften(out, 0.0, 0.05)
	return out


static func _heart(out: PackedFloat32Array) -> void:
	var beat := thump(1.0)
	for i in 8:
		Synth.add(out, beat, i * BEAT * 2)


static func drip(midi: float) -> PackedFloat32Array:
	var out := Synth.silence(int(0.16 * Synth.RATE))
	var turn := 0.0
	for i in out.size():
		var t := float(i) / Synth.RATE
		turn += TAU * Synth.pitch(midi) * (1.0 + 1.2 * t / 0.16) / Synth.RATE
		out[i] = sin(turn) * minf(t / 0.003, 1.0) * exp(-t * 32.0)
	Synth.soften(out, 0.0, 0.04)
	return out


static func _drips(out: PackedFloat32Array) -> void:
	for d: Vector3 in [Vector3(1.37, 86, 0.8), Vector3(5.81, 81, 1.0), Vector3(6.24, 90, 0.4), Vector3(10.9, 83, 0.7), Vector3(13.45, 78, 0.9)]:
		Synth.add(out, drip(d.y), int(d.x * BEAT), d.z)
	Synth.room(out, 1.4, 0.88)


# --- The groove ---

static func _pluck(out: PackedFloat32Array) -> void:
	var made := {}
	for i in PLUCK.size():
		var midi := PLUCK[i]
		if midi > 0:
			if not made.has(midi):
				made[midi] = Synth.struck(midi, THUMB, 1.1)
			var loud: float = 1.0 if i % 8 == 0 else (0.82 if i % 2 == 0 else 0.68)
			Synth.add(out, made[midi], i * BEAT / 2, loud)


## A round low note: a sine that drops into its pitch, driven a little so small speakers carry it too.
static func _low_note(midi: float, seconds: float, from: float, slide: float, rich: float) -> PackedFloat32Array:
	var out := Synth.silence(int(seconds * Synth.RATE))
	var hz := Synth.pitch(midi)
	var turn := 0.0
	for i in out.size():
		var t := float(i) / Synth.RATE
		turn += TAU * hz * lerpf(1.0, from, exp(-t / slide)) / Synth.RATE
		var x := sin(turn) + rich * (0.5 * sin(turn * 2.0) + 0.28 * sin(turn * 3.0) + 0.12 * sin(turn * 4.0))
		out[i] = tanh(x * 1.5) * (0.45 + 0.55 * exp(-t * 2.2))
	Synth.soften(out, 0.004, 0.07)
	return out


static func _bass(out: PackedFloat32Array) -> void:
	for bar in 4:
		var at := bar * BEAT * 4
		Synth.add(out, _low_note(ROOTS[bar], 0.78, 1.7, 0.02, 0.95), at)
		Synth.add(out, _low_note(ROOTS[bar], 0.24, 1.5, 0.015, 0.95), at + BEAT * 3 / 2, 0.75)
		Synth.add(out, _low_note(ROOTS[bar], 0.34, 1.5, 0.015, 0.95), at + BEAT * 3, 0.85)


## Drop 3: an octave lower, and every bar slides up out of the deep.
static func _deep(out: PackedFloat32Array) -> void:
	for bar in 4:
		var at := bar * BEAT * 4
		Synth.add(out, _low_note(ROOTS[bar], 0.86, 0.5, 0.16, 1.0), at)
		Synth.add(out, _low_note(ROOTS[bar] - 12, 0.27, 1.5, 0.015, 1.3), at + BEAT * 3 / 2, 0.8)
		Synth.add(out, _low_note(ROOTS[bar] - 12, 0.5, 1.5, 0.015, 1.3), at + BEAT * 3, 0.9)


static func _falling(from: float, to: float, drop: float, ring: float, seconds: float) -> PackedFloat32Array:
	var out := Synth.silence(int(seconds * Synth.RATE))
	var turn := 0.0
	for i in out.size():
		var t := float(i) / Synth.RATE
		turn += TAU * lerpf(to, from, exp(-t / drop)) / Synth.RATE
		out[i] = sin(turn) * exp(-t / ring)
	Synth.soften(out, 0.001, seconds * 0.3)
	return out


## Noise that dies away, only the part above `hz`.
static func _hiss(hz: float, ring: float, seconds: float, rng_seed: int, attack := 0.001) -> PackedFloat32Array:
	var out := Synth.noise(int(seconds * Synth.RATE), rng_seed)
	Synth.high_pass(out, hz)
	var loud := 1.0
	var fade := exp(-1.0 / (ring * Synth.RATE))
	for i in out.size():
		out[i] *= loud
		loud *= fade
	Synth.soften(out, attack, seconds * 0.3)
	return out


static func _kit1(out: PackedFloat32Array) -> void:
	var kick := _falling(120.0, 47.0, 0.035, 0.15, 0.5)
	var click := _hiss(1200.0, 0.003, 0.02, 5)
	Synth.add(kick, click, 0, 0.25)
	var shake: Array[PackedFloat32Array] = [_hiss(4200.0, 0.022, 0.09, 7, 0.006), _hiss(4200.0, 0.022, 0.09, 8, 0.006)]
	for bar in 4:
		var at := bar * BEAT * 4
		Synth.add(out, kick, at)
		Synth.add(out, kick, at + BEAT * 5 / 2, 0.8)
		for i in 8:
			Synth.add(out, shake[i % 2], at + i * BEAT / 2, 0.13 if i % 2 == 0 else 0.2)


static func _kit2(out: PackedFloat32Array) -> void:
	var brush := _hiss(900.0, 0.075, 0.32, 21, 0.003)
	Synth.low_pass(brush, 5200.0)
	Synth.add(brush, _falling(235.0, 180.0, 0.03, 0.06, 0.2), 0, 0.5)
	for bar in 4:
		Synth.add(out, brush, bar * BEAT * 4 + BEAT * 2)
	# A light drag into the last one.
	Synth.add(out, brush, BEAT * 15 + BEAT * 3 / 4, 0.25)
	Synth.room(out, 0.45, 0.7)


static func _hat(out: PackedFloat32Array) -> void:
	var open := _hiss(5200.0, 0.06, 0.24, 31)
	for i in 16:
		Synth.add(out, open, i * BEAT + BEAT / 2, 0.8 if i % 2 == 0 else 1.0)


static func _kit3(out: PackedFloat32Array) -> void:
	var shake := _hiss(5200.0, 0.014, 0.06, 41, 0.004)
	for i in 64:
		Synth.add(out, shake, i * BEAT / 4, [0.24, 0.1, 0.34, 0.14][i % 4])
	var high := _falling(190.0, 130.0, 0.05, 0.16, 0.5)
	var low := _falling(140.0, 88.0, 0.06, 0.2, 0.6)
	for hit: Vector2 in [Vector2(14.0, 0.7), Vector2(14.5, 0.55), Vector2(14.75, 0.75)]:
		Synth.add(out, high, int(hit.x * BEAT), hit.y)
	for hit: Vector2 in [Vector2(15.0, 0.95), Vector2(15.5, 1.0)]:
		Synth.add(out, low, int(hit.x * BEAT), hit.y)


static func _pan(out: PackedFloat32Array) -> void:
	for bar in 4:
		var at := bar * BEAT * 4
		var low := Synth.struck(ROOTS[bar] + 24, STEEL, 0.8, 0.004)
		var high := Synth.struck(ROOTS[bar] + 31, STEEL, 0.8, 0.004)
		for hit: Vector3 in [Vector3(0.5, 0.45, 0.75), Vector3(1.5, 0.9, 0.9), Vector3(2.5, 0.35, 0.6), Vector3(3.5, 0.9, 0.95)]:
			Synth.add(out, low, at + int(hit.x * BEAT), hit.y)
			Synth.add(out, high, at + int(hit.x * BEAT), hit.z)
	Synth.room(out, 0.4)


static func _glass(out: PackedFloat32Array) -> void:
	var calls: Array[int] = [78, 76, 74, 71]
	var answers: Array[int] = [86, 83, 81, 83]
	for bar in 4:
		var at := bar * BEAT * 4
		Synth.add(out, Synth.struck(calls[bar], BELL, 3.4, 0.004), at)
		Synth.add(out, Synth.struck(answers[bar], BELL, 2.4, 0.004), at + BEAT * 5 / 2, 0.42)
	Synth.add(out, Synth.echoes(out, 0.45, 0.42), 0, 0.8)
	Synth.room(out, 0.5, 0.86)


## Four slightly different saws for each note, through the two hollows of an open mouth.
static func _choir(chords: Array, each: int, size: int, is_loop: bool) -> PackedFloat32Array:
	var out := Synth.silence(size)
	var detune: Array[float] = [-0.11, -0.04, 0.05, 0.12]
	for c in chords.size():
		for midi: int in chords[c]:
			var note := Synth.silence(mini(each + int(0.5 * Synth.RATE), size))
			for d in detune:
				var step := Synth.pitch(midi + d) / Synth.RATE
				var turn := absf(d) * 7.0
				for i in note.size():
					turn += step
					if turn >= 1.0:
						turn -= 1.0
					note[i] += turn * 2.0 - 1.0
			Synth.soften(note, 0.55, 0.6)
			Synth.add(out, note, c * each)
	Synth.low_pass(out, 2400.0, is_loop)
	var first := Synth.band(out, 700.0, 2.2, is_loop)
	var second := Synth.band(out, 1100.0, 3.5, is_loop)
	Synth.low_pass(out, 260.0, is_loop)
	for i in size:
		out[i] = first[i] + second[i] * 0.6 + out[i] * 0.5
	return out


static func _voice() -> PackedFloat32Array:
	var out := _choir([[50, 57, 66], [43, 50, 59], [47, 54, 62], [45, 52, 61]], BEAT * 4, LOOP, true)
	Synth.room(out, 0.7, 0.86)
	_duck(out, 0.3)
	return out


static func _lead(out: PackedFloat32Array) -> void:
	var hz := Synth.pitch(76)
	var turn := 0.0
	var tune := Synth.silence(LOOP)
	for beat in 16:
		if LEAD[beat] == 0:
			continue
		var length := BEAT if beat < 12 else BEAT * 3
		var to := Synth.pitch(LEAD[beat])
		for i in length:
			var t := float(i) / Synth.RATE
			hz += (to - hz) * 0.0016
			var wobble := 1.0 + 0.004 * sin(TAU * 5.2 * t) * clampf((t - 0.35) * 2.0, 0.0, 1.0)
			turn += TAU * hz * wobble / Synth.RATE
			var shape := minf(t / 0.025, 1.0) * minf(float(length - i) / 1600.0, 1.0) * (0.72 + 0.28 * exp(-t * 4.0))
			tune[beat * BEAT + i] = (sin(turn) + 0.26 * sin(turn * 3.0) + 0.09 * sin(turn * 5.0)) * shape
	Synth.add(out, tune, 0)
	Synth.add(out, Synth.echoes(tune, 0.45, 0.3), 0, 0.7)
	Synth.room(out, 0.45, 0.84)


## The landing of a drop: a deep hit, a wide wash, and a warm chord that opens like light and closes again.
## Only heard for the first round, and all gone before the second.
static func _boom(out: PackedFloat32Array) -> void:
	_bloom(out)
	Synth.level(out, 0.62)
	_duck(out, 0.35)
	var hit := _falling(110.0, 36.7, 0.09, 0.7, 3.0)
	for i in hit.size():
		hit[i] = tanh(hit[i] * 2.6)
	var wash := Synth.noise(int(4.0 * Synth.RATE), 51)
	Synth.low_pass(wash, 3600.0)
	var loud := 1.0
	for i in wash.size():
		wash[i] *= loud
		loud *= 0.99995
	Synth.soften(wash, 0.004, 2.0)
	Synth.add(out, hit, 0, 0.75)
	Synth.add(out, wash, 0, 0.45)
	Synth.room(out, 0.35, 0.88)
	var ending := int(9.2 * Synth.RATE)
	for i in range(ending - 3 * Synth.RATE, LOOP):
		out[i] *= maxf(float(ending - i) / (3.0 * Synth.RATE), 0.0)


## D, A, F#, A, E and a high A: open, and it fits all four roots.
static func _bloom(out: PackedFloat32Array) -> void:
	var size := int(9.2 * Synth.RATE)
	var chord: Array[Vector2] = [Vector2(38, 0.8), Vector2(50, 1.0), Vector2(57, 1.0), Vector2(66, 0.8), Vector2(69, 0.55), Vector2(76, 0.45), Vector2(81, 0.25)]
	for note in chord:
		for d: float in [-0.09, 0.02, 0.1]:
			var step := Synth.pitch(note.x + d) / Synth.RATE
			var turn := absf(d) * 5.0
			for i in size:
				turn += step
				if turn >= 1.0:
					turn -= 1.0
				out[i] += (turn * 2.0 - 1.0) * note.y
	# Opens within a second, then closes slowly.
	var a := 0.0
	var b := 0.0
	for i in size:
		var t := float(i) / Synth.RATE
		var hz := 260.0 + 3200.0 * (1.0 - exp(-t * 3.0)) * exp(-t * 0.42)
		var k := 1.0 - exp(-TAU * hz / Synth.RATE)
		a += (out[i] - a) * k
		b += (a - b) * k
		out[i] = b * minf(t / 0.012, 1.0) * exp(-t * 0.22)


## Steps back for a moment at every kick, so the low end stays clean and the groove breathes.
static func _duck(out: PackedFloat32Array, by: float) -> void:
	for bar in 4:
		for beat: float in [0.0, 2.5]:
			var start := int((bar * 4 + beat) * BEAT)
			for i in int(0.3 * Synth.RATE):
				var t := float(i) / Synth.RATE
				out[start + i] *= 1.0 - by * minf(t / 0.01, 1.0) * maxf(1.0 - t / 0.3, 0.0)


# --- Build-ups: BUILD_LEAD of silence, then exactly as long as BUILD_UP says, ending in silence ---

static func make_build_up(which: int) -> PackedFloat32Array:
	var size := int(BUILD_UP[which] * Synth.RATE)
	var out := Synth.silence(size)
	match which:
		1:
			Synth.add(out, thump(0.8), 0)
			Synth.add(out, thump(0.45), BEAT * 2)
			_put(out, breath_in(1.2, 1.1), 2.4)
		2:
			_put(out, _leaning(7.2), 0.0)
			var time := 0.0
			var i := 0
			while time < 7.15:
				_put(out, thump(lerpf(0.55, 0.95, time / 7.2)), time)
				time += lerpf(1.2, 0.6, minf(time / 5.4, 1.0))
				i += 1
			_put(out, thump(0.35), 7.8)
		3:
			var thin := Synth.silence(int(2.6 * Synth.RATE))
			for i in thin.size():
				var t := float(i) / Synth.RATE
				thin[i] = (sin(TAU * 2349.3 * t) + 0.6 * sin(TAU * 2352.1 * t)) * 0.05
			Synth.soften(thin, 1.2, 0.4)
			_put(out, thin, 0.0)
			var falling: Array[int] = [93, 90, 88, 86, 83, 81, 78, 74]
			var bells := Synth.silence(size)
			for i in falling.size():
				_put(bells, Synth.struck(falling[i], BELL, 1.6, 0.003), 2.4 + i * 0.3, 0.30 + 0.03 * i)
			Synth.room(bells, 0.6, 0.86, false)
			# True silence for the last 0.6 s.
			var quiet_from := int(5.4 * Synth.RATE)
			var ring_out := int(0.6 * Synth.RATE)
			for i in size:
				out[i] += bells[i] * clampf(float(quiet_from - i) / ring_out, 0.0, 1.0)
		4:
			var low := _choir([[26 + 12, 45, 50], [45, 50, 57], [50, 57, 62]], int(1.2 * Synth.RATE), int(4.3 * Synth.RATE), false)
			var rise := int(3.6 * Synth.RATE)
			for i in low.size():
				low[i] *= pow(minf(float(i) / rise, 1.0), 1.5) * clampf(float(rise + 2200 - i) / 2200.0, 0.0, 1.0)
			Synth.level(low, 0.62)
			_put(out, low, 0.0)
			_put(out, breath_in(0.65, 0.2), 3.6)
	Synth.soften(out, 0.0, 0.02)
	Synth.level(out, [0.0, 0.7, 0.8, 0.55, 0.6][which])
	var whole := Synth.silence(int((BUILD_UP[which] + BUILD_LEAD) * Synth.RATE))
	_put(whole, out, BUILD_LEAD)
	return whole


static func _put(out: PackedFloat32Array, what: PackedFloat32Array, at: float, loud := 1.0) -> void:
	var start := int(at * Synth.RATE)
	for i in mini(what.size(), out.size() - start):
		out[start + i] += what[i] * loud


## Air drawn in: grows brighter and louder, then stops.
static func breath_in(seconds: float, loud: float) -> PackedFloat32Array:
	var out := Synth.noise(int(seconds * Synth.RATE), 61)
	var a := 0.0
	var b := 0.0
	for i in out.size():
		var u := float(i) / out.size()
		var k := 0.03 + 0.3 * u * u
		a += (out[i] - a) * k
		b += (a - b) * k
		out[i] = b * u * u * loud * 1.6
	Synth.soften(out, 0.01, 0.07)
	return out


## Two low notes that lean on each other.
static func _leaning(seconds: float) -> PackedFloat32Array:
	var out := Synth.silence(int(seconds * Synth.RATE))
	for i in out.size():
		var t := float(i) / Synth.RATE
		var u := t / seconds
		var x := sin(TAU * 73.42 * t) + u * sin(TAU * 77.78 * t) + 0.4 * sin(TAU * 146.8 * t) + 0.4 * u * sin(TAU * 155.6 * t)
		out[i] = tanh(x * (0.5 + u)) * u * u * 0.42
	Synth.soften(out, 0.2, 0.12)
	return out
