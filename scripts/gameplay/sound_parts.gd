class_name SoundParts
## Makes the sounds of Sounds. Only tools/render_audio.gd uses this; the game plays the finished files.

const NAMES: Array[StringName] = [&"slice", &"pop", &"scoop", &"thud", &"grow", &"ting", &"pluck", &"knock", &"tap", &"stone", &"boing", &"puff", &"bell", &"creak"]


## The name of the file. The music and the place have a `pluck` and a `stone` of their own.
static func file_name(sound: StringName) -> StringName:
	return StringName("play_" + sound)


## Works out one sound, sample by sample.
static func make(sound: StringName) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = sound.hash()
	var seconds: float = {&"slice": 0.22, &"pop": 0.14, &"scoop": 0.2, &"thud": 0.2, &"grow": 0.6, &"ting": 0.5, &"pluck": 0.6, &"knock": 0.18, &"tap": 0.35, &"stone": 2.6, &"boing": 0.45, &"puff": 0.45, &"bell": 1.6, &"creak": 0.5}[sound]
	var count := int(seconds * Synth.RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	var smooth := 0.0
	var smoother := 0.0
	for i in count:
		var t := float(i) / Synth.RATE
		var u := t / seconds
		var noise := rng.randf_range(-1.0, 1.0)
		var out := 0.0
		match sound:
			&"slice":
				# A bright swish that darkens, with a wet crunch under it.
				smooth += (noise - smooth) * lerpf(0.9, 0.15, sqrt(u))
				smoother += (smooth - smoother) * 0.12
				phase += TAU * lerpf(420.0, 130.0, sqrt(u)) / Synth.RATE
				var crunch := noise * (1.0 if fmod(t * 95.0, 1.0) < 0.25 else 0.0) * exp(-t * 26.0)
				out = (smooth - smoother) * exp(-t * 17.0) * 0.8 + crunch * 0.3 + sin(phase) * exp(-t * 30.0) * 0.35
			&"pop":
				phase += TAU * (280.0 + 900.0 * u) / Synth.RATE
				out = sin(phase) * exp(-t * 34.0)
			&"scoop":
				# A soft breath in, ending in a small pluck.
				smooth += (noise - smooth) * lerpf(0.05, 0.4, u)
				phase += TAU * lerpf(200.0, 620.0, u * u) / Synth.RATE
				out = smooth * sin(PI * u) * 1.1 + sin(phase) * u * u * (1.0 - u) * 3.2
			&"thud":
				phase += TAU * lerpf(150.0, 62.0, sqrt(u)) / Synth.RATE
				smooth += (noise - smooth) * 0.12
				out = sin(phase) * exp(-t * 24.0) + smooth * exp(-t * 45.0) * 1.2
			&"grow":
				# A stretchy rise with a little shimmer on top.
				phase += TAU * (170.0 + 330.0 * u * u + 14.0 * sin(TAU * 11.0 * t)) / Synth.RATE
				out = (sin(phase) + 0.3 * sin(phase * 2.01) + 0.18 * sin(phase * 3.0)) * sin(PI * pow(u, 0.6)) * 0.55
			&"ting":
				# A bright bell: three tones that do not quite agree.
				out = (sin(TAU * 1175.0 * t) + 0.6 * sin(TAU * 3243.0 * t) * exp(-t * 9.0) + 0.4 * sin(TAU * 6345.0 * t) * exp(-t * 20.0)) * exp(-t * 11.0) * 0.6
			&"pluck":
				# A thumb piano on D: a tone with a short metal edge.
				out = (sin(TAU * 293.7 * t) + 0.35 * sin(TAU * 293.7 * 5.4 * t) * exp(-t * 30.0)) * exp(-t * 7.0) * 0.75
			&"knock":
				# Dry wood, no ring.
				phase += TAU * lerpf(210.0, 120.0, sqrt(u)) / Synth.RATE
				out = sin(phase) * exp(-t * 45.0) * 0.8 + noise * exp(-t * 160.0) * 0.3
			&"tap":
				# The pulse of light: a soft low note.
				out = (sin(TAU * 146.8 * t) + 0.3 * sin(TAU * 293.7 * t)) * exp(-t * 14.0) * 0.8
			&"stone":
				# Heavy petals moving: one long dark breath with some grind in it.
				smooth += (noise - smooth) * 0.035
				smoother += (smooth - smoother) * 0.2
				out = smoother * (4.2 + 1.6 * sin(TAU * 13.0 * t)) * sin(PI * pow(u, 0.7))
			&"boing":
				# A big rubbery skin let go: it dips, jumps up and wobbles out.
				phase += TAU * (95.0 + 150.0 * minf(t * 9.0, 1.0) + 26.0 * sin(TAU * 13.0 * t) * exp(-t * 5.0)) / Synth.RATE
				out = (sin(phase) + 0.35 * sin(phase * 2.0)) * exp(-t * 8.0) * 0.8
			&"puff":
				# A pillow bursting: a soft thump and a long breath.
				smooth += (noise - smooth) * lerpf(0.35, 0.05, sqrt(u))
				phase += TAU * lerpf(170.0, 50.0, sqrt(u)) / Synth.RATE
				out = smooth * exp(-t * 7.0) * 1.1 + sin(phase) * exp(-t * 22.0) * 0.5
			&"bell":
				# Glass on D, long and soft.
				out = (sin(TAU * 587.3 * t) + 0.45 * sin(TAU * 587.3 * 2.76 * t) * exp(-t * 5.0) + 0.25 * sin(TAU * 587.3 * 5.4 * t) * exp(-t * 11.0)) * exp(-t * 3.2) * 0.5
			&"creak":
				# Dry wood turning on wood: a row of small ticks that slows down.
				phase += lerpf(75.0, 38.0, u) / Synth.RATE
				out = exp(-fmod(phase, 1.0) * 9.0) * sin(TAU * 410.0 * t) * sin(PI * u) * 0.5
		out *= minf(1.0, minf(i / 40.0, (count - i) / 200.0))
		samples[i] = clampf(out * 0.8, -1.0, 1.0)
	return samples
