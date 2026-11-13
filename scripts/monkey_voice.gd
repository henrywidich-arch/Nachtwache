class_name MonkeyVoice
extends RefCounted
## The calls of the jungle's monkeys (Monkey): hoo (the rising hoots), chatter, screech,
## death, and the ape's grunt and roar. Until there are recordings they are made here when
## first wanted - tones that glide, with their overtones and some breath, a few versions of
## each. Recordings replace them by themselves: assets/sounds/monkeys/<call>_1.ogg (or .wav),
## _2, _3 ... are taken instead when they are there.

const RATE := 22050
const FOLDER := "res://assets/sounds/monkeys/"
const VERSIONS := 3

static var made: Dictionary = {}

static func pick(call_name: String) -> AudioStream:
	if not made.has(call_name):
		made[call_name] = _recorded(call_name)
		if (made[call_name] as Array).is_empty():
			var dice := RandomNumberGenerator.new()
			dice.seed = hash("monkey-" + call_name)
			var list: Array = []
			for i in range(VERSIONS):
				list.append(_make(call_name, dice))
			made[call_name] = list
	var list: Array = made[call_name]
	return null if list.is_empty() else list.pick_random()

static func _recorded(call_name: String) -> Array:
	var out: Array = []
	for i in range(1, 9):
		for ending in ["ogg", "wav", "mp3"]:
			var file := "%s%s_%d.%s" % [FOLDER, call_name, i, ending]
			if ResourceLoader.exists(file):
				out.append(load(file))
	return out

static func _make(call_name: String, dice: RandomNumberGenerator) -> AudioStreamWAV:
	var wave := PackedFloat32Array()
	match call_name:
		"hoo":
			var notes := dice.randi_range(3, 5)
			var f := dice.randf_range(300.0, 360.0)
			var at := 0.0
			wave.resize(int(RATE * (notes * 0.24 + 0.1)))
			for n in range(notes):
				var long := dice.randf_range(0.13, 0.18)
				_tone(wave, at, long, f, f * 1.35, [1.0, 0.45, 0.2, 0.08], 0.04, 0.0, dice)
				at += long + dice.randf_range(0.04, 0.07)
				f *= dice.randf_range(1.08, 1.16)
		"chatter":
			var bursts := dice.randi_range(6, 10)
			wave.resize(int(RATE * (bursts * 0.1 + 0.1)))
			var at := 0.0
			for n in range(bursts):
				var f := dice.randf_range(850.0, 1250.0)
				_tone(wave, at, 0.05, f, f * 0.8, [1.0, 0.6, 0.3, 0.2], 0.35, 0.0, dice)
				at += dice.randf_range(0.075, 0.1)
		"screech":
			wave.resize(int(RATE * 0.6))
			var f := dice.randf_range(1050.0, 1300.0)
			_tone(wave, 0.0, 0.52, f, f * 1.25, [1.0, 0.75, 0.55, 0.4, 0.28, 0.18], 0.3, 70.0, dice)
		"death":
			wave.resize(int(RATE * 0.75))
			var f := dice.randf_range(950.0, 1150.0)
			_tone(wave, 0.0, 0.68, f, f * 0.38, [1.0, 0.6, 0.4, 0.25], 0.25, 40.0, dice)
		"grunt":
			wave.resize(int(RATE * 0.45))
			var f := dice.randf_range(95.0, 130.0)
			_tone(wave, 0.0, 0.36, f, f * 0.75, [1.0, 0.9, 0.7, 0.5, 0.4, 0.3, 0.2], 0.45, 8.0, dice)
		"roar":
			wave.resize(int(RATE * 1.15))
			var f := dice.randf_range(85.0, 105.0)
			_tone(wave, 0.0, 0.5, f, f * 1.45, [1.0, 0.9, 0.8, 0.6, 0.5, 0.4, 0.3, 0.2], 0.6, 14.0, dice)
			_tone(wave, 0.45, 0.6, f * 1.45, f * 0.8, [1.0, 0.9, 0.8, 0.6, 0.5, 0.4, 0.3, 0.2], 0.6, 14.0, dice)
		_:
			wave.resize(int(RATE * 0.3))
			_tone(wave, 0.0, 0.25, 500.0, 700.0, [1.0, 0.4], 0.1, 0.0, dice)
	return _pack(wave)

## Adds a gliding tone to `wave`: from `f0` to `f1` Hz over `long` seconds, with its
## overtones (their strengths), breath (`noise`, 0..1) and a quiver of `wobble` Hz.
static func _tone(wave: PackedFloat32Array, start: float, long: float, f0: float, f1: float, overtones: Array, noise: float, wobble: float, dice: RandomNumberGenerator) -> void:
	var first := int(start * RATE)
	var count := int(long * RATE)
	var angle := 0.0
	var grit := 0.0
	for i in range(count):
		var index := first + i
		if index >= wave.size():
			break
		var t := float(i) / float(count)
		var f := lerpf(f0, f1, t * t * (3.0 - 2.0 * t)) + sin(float(i) / RATE * TAU * 23.0) * wobble
		angle += TAU * f / RATE
		var value := 0.0
		for k in range(overtones.size()):
			value += sin(angle * (k + 1)) * float(overtones[k])
		value /= maxf(1.0, overtones.size() * 0.5)
		# Breath: noise, a little smoothed.
		grit = lerpf(grit, dice.randf_range(-1.0, 1.0), 0.6)
		value = value * (1.0 - noise) + grit * noise
		var envelope := minf(1.0, t / 0.08) * minf(1.0, (1.0 - t) / 0.25)
		wave[index] += value * envelope
	return

static func _pack(wave: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 0.001
	for v in wave:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(wave.size() * 2)
	for i in range(wave.size()):
		bytes.encode_s16(i * 2, int(clampf(wave[i] / peak * 0.85, -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	return stream
