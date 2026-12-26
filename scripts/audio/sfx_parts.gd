class_name SfxParts
## Makes the sounds of Sfx. Only tools/render_audio.gd uses this; the game plays the finished files.

const NAMES: Array[StringName] = [&"stone", &"wood", &"plant", &"string"]


static func make(sound: StringName) -> PackedFloat32Array:
	var out: PackedFloat32Array
	match sound:
		&"stone":
			# A dry pat: skin on rock.
			out = Synth.noise(int(0.09 * Synth.RATE), 71)
			out = Synth.band(out, 1150.0, 1.4)
			_die_away(out, 0.012)
			Synth.add(out, Synth.struck(55, [Vector3(1, 0.5, 0.02), Vector3(2.3, 0.25, 0.012)], 0.09), 0)
		&"wood":
			out = Synth.struck(62, [Vector3(1, 1.0, 0.035), Vector3(2.71, 0.5, 0.018), Vector3(5.1, 0.2, 0.008)], 0.16, 0.001)
		&"plant":
			out = Synth.noise(int(0.12 * Synth.RATE), 72)
			Synth.low_pass(out, 700.0)
			_die_away(out, 0.022)
			Synth.add(out, Synth.struck(45, [Vector3(1, 0.4, 0.03)], 0.12, 0.004), 0)
		&"string":
			# Long and deep, with a soft start and tones that fade one after the other.
			out = Synth.struck(50, [Vector3(1, 1.0, 0.7), Vector3(2.003, 0.55, 0.45), Vector3(3.01, 0.4, 0.28), Vector3(4.02, 0.22, 0.16), Vector3(6.05, 0.1, 0.07)], 2.2, 0.006)
			Synth.room(out, 0.4, 0.8, false)
	Synth.soften(out, 0.0005, 0.02)
	Synth.level(out, 0.8)
	return out


static func _die_away(out: PackedFloat32Array, ring: float) -> void:
	for i in out.size():
		out[i] *= exp(-i / (ring * Synth.RATE))


## Soft air with slow gusts, four seconds round.
static func make_wind() -> PackedFloat32Array:
	var size := 4 * Synth.RATE
	var out := Synth.noise(size, 73)
	Synth.low_pass(out, 650.0, true)
	Synth.high_pass(out, 130.0)
	for i in size:
		var u := TAU * i / size
		out[i] *= 0.75 + 0.18 * sin(u * 3.0) + 0.1 * sin(u * 7.0 + 1.0)
	Synth.level(out, 0.8)
	return out
