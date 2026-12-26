class_name Synth
## Small tools to make sounds in code. Everything that is added to a loop runs on over its end into its
## start, so loops have no seam. Safe on threads.

const RATE := 22050


static func pitch(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


static func silence(samples: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(samples)
	return out


static func noise(samples: int, rng_seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var out := silence(samples)
	for i in samples:
		out[i] = rng.randf_range(-1.0, 1.0)
	return out


## Adds `what` to `loop`, starting at a sample.
static func add(loop: PackedFloat32Array, what: PackedFloat32Array, at: int, loud := 1.0) -> void:
	var size := loop.size()
	var j := posmod(at, size)
	for i in what.size():
		loop[j] += what[i] * loud
		j += 1
		if j == size:
			j = 0


## Sine tones that ring out like a plucked or struck thing.
## `tones`: x = how many times the pitch, y = loudness, z = seconds until it is down to a third.
static func struck(midi: float, tones: Array[Vector3], seconds: float, attack := 0.002) -> PackedFloat32Array:
	var out := silence(int(seconds * RATE))
	var size := out.size()
	for tone in tones:
		var turn := TAU * pitch(midi) * tone.x / RATE
		if turn > 2.8:
			continue
		var loud := tone.y
		var fade := exp(-1.0 / (tone.z * RATE))
		for i in size:
			out[i] += sin(turn * i) * loud
			loud *= fade
	soften(out, attack, minf(0.1, seconds * 0.3))
	return out


## Fades the start and the end, in seconds.
static func soften(what: PackedFloat32Array, start: float, end: float) -> void:
	var size := what.size()
	var first := mini(int(start * RATE), size)
	for i in first:
		what[i] *= float(i) / first
	var last := mini(int(end * RATE), size)
	for i in last:
		what[size - 1 - i] *= float(i) / last


## Keeps what is below `hz`. On a loop it runs round twice, so its end fits its start.
static func low_pass(what: PackedFloat32Array, hz: float, is_loop := false) -> void:
	var k := 1.0 - exp(-TAU * hz / RATE)
	var a := 0.0
	var b := 0.0
	var size := what.size()
	if is_loop:
		for i in range(size - mini(size, RATE), size):
			a += (what[i] - a) * k
			b += (a - b) * k
	for i in size:
		a += (what[i] - a) * k
		b += (a - b) * k
		what[i] = b


static func high_pass(what: PackedFloat32Array, hz: float) -> void:
	var low := what.duplicate()
	low_pass(low, hz, true)
	for i in what.size():
		what[i] -= low[i]


## Keeps what is around `hz`. A higher `narrow` rings more.
static func band(what: PackedFloat32Array, hz: float, narrow: float, is_loop := false) -> PackedFloat32Array:
	var w := TAU * hz / RATE
	var alpha := sin(w) / (2.0 * narrow)
	var b0 := alpha / (1.0 + alpha)
	var a1 := -2.0 * cos(w) / (1.0 + alpha)
	var a2 := (1.0 - alpha) / (1.0 + alpha)
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var size := what.size()
	var out := silence(size)
	for i in range(-mini(size, RATE / 2) if is_loop else 0, size):
		var x := what[i] if i >= 0 else what[size + i]
		var y := b0 * (x - x2) - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		if i >= 0:
			out[i] = y
	return out


## Echoes only, without the sound itself. Each one is `keep` as loud as the last.
static func echoes(loop: PackedFloat32Array, seconds: float, keep: float) -> PackedFloat32Array:
	var size := loop.size()
	var gap := int(seconds * RATE)
	var out := silence(size)
	var loud := keep
	var turn := 1
	while loud > 0.01:
		var j := (gap * turn) % size
		for i in size:
			out[j] += loop[i] * loud
			j += 1
			if j == size:
				j = 0
		loud *= keep
		turn += 1
	return out


## The sound of a big soft room, mixed in at `wet`.
static func room(loop: PackedFloat32Array, wet: float, keep := 0.8, is_loop := true) -> void:
	var size := loop.size()
	var sum := silence(size)
	for length: int in [1237, 1381, 1523, 1657]:
		var line := silence(length)
		var at := 0
		var dull := 0.0
		# On a loop: once round to fill the room, once to keep.
		for pass_ in range(0 if is_loop else 1, 2):
			for i in size:
				var heard := line[at]
				dull += (heard - dull) * 0.45
				line[at] = loop[i] + dull * keep
				at += 1
				if at == length:
					at = 0
				if pass_ == 1:
					sum[i] += heard
	for length: int in [223, 79]:
		var line := silence(length)
		var at := 0
		for pass_ in range(0 if is_loop else 1, 2):
			var dry := sum.duplicate() if pass_ == 0 else sum
			for i in size:
				var old := line[at]
				var fresh := dry[i] + old * 0.5
				line[at] = fresh
				at += 1
				if at == length:
					at = 0
				if pass_ == 1:
					sum[i] = old - fresh * 0.5
	for i in size:
		loop[i] += sum[i] * wet * 0.25


## Makes the loudest sample `peak`. A silent sound stays silent.
static func level(what: PackedFloat32Array, peak := 0.9) -> void:
	var most := 0.0
	for x in what:
		most = maxf(most, absf(x))
	if most > 0.0:
		var by := peak / most
		for i in what.size():
			what[i] *= by


static func to_wav(what: PackedFloat32Array, is_loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(what.size() * 2)
	for i in what.size():
		bytes.encode_s16(i * 2, roundi(clampf(what[i], -1.0, 1.0) * 32767.0))
	return wav(bytes, is_loop)


static func wav(bytes: PackedByteArray, is_loop := false) -> AudioStreamWAV:
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = RATE
	out.data = bytes
	if is_loop:
		out.loop_mode = AudioStreamWAV.LOOP_FORWARD
		out.loop_end = bytes.size() / 2
	return out
