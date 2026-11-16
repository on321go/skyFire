class_name SfxBuilder
## Placeholder sounds synthesised in code (no imported audio): 16-bit mono PCM.

const RATE := 22050


## Short filtered-noise tick. Pitched per tile type at playback.
static func click() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := int(RATE * 0.05)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / n
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.45)          # one-pole low-pass
		samples[i] = (low * 0.8 + sin(TAU * 900.0 * i / RATE) * 0.35) * pow(1.0 - t, 3.0)
	return _wav(samples)


## Bright two-partial bell for ore; played lower when a piece of the ship is first found.
static func chime() -> AudioStreamWAV:
	var n := int(RATE * 0.4)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * 9.0) * minf(1.0, i / 40.0)
		samples[i] = (sin(TAU * 1318.5 * t) * 0.5 + sin(TAU * 1975.5 * t) * 0.3 + sin(TAU * 2637.0 * t) * 0.15) * env
	return _wav(samples)


## Three rising notes: a piece of the ship dug out.
static func fanfare() -> AudioStreamWAV:
	var notes: PackedFloat32Array = [659.3, 830.6, 987.8]        # E5, G#5, B5
	var step := 0.11
	var n := int(RATE * (step * notes.size() + 0.5))
	var samples := PackedFloat32Array()
	samples.resize(n)
	for k in notes.size():
		var start := int(RATE * step * k)
		for i in range(start, n):
			var t := float(i - start) / RATE
			var env := exp(-t * 6.0) * minf(1.0, (i - start) / 40.0)
			samples[i] += (sin(TAU * notes[k] * t) * 0.3 + sin(TAU * notes[k] * 2.0 * t) * 0.1) * env
	return _wav(samples)


## Low thud for a tile the laser cannot cut.
static func dull() -> AudioStreamWAV:
	var n := int(RATE * 0.14)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / RATE
		var phase := fmod(t * 98.0, 1.0)
		var tri := 4.0 * absf(phase - 0.5) - 1.0
		samples[i] = tri * exp(-t * 22.0) * minf(1.0, i / 30.0) * 0.9
	return _wav(samples)


## A rocket engine: a low, rough roar that loops without a seam. Played louder and higher
## as the engines build (the launch toy sets volume and pitch from engine power).
static func rumble() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var n := int(RATE * 2.0)
	var fade := int(RATE * 0.25)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var low := 0.0
	var lower := 0.0
	for i in n + fade:
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.08)                         # roar
		lower = lerpf(lower, white, 0.012)                    # the weight under it
		var throb := 0.75 + 0.25 * sin(TAU * 11.0 * i / RATE)
		raw[i] = (low * 1.6 + lower * 5.0) * throb + sin(TAU * 46.0 * i / RATE) * 0.22
	# Blend the tail into the head, so the end of the loop runs straight into its start.
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		samples[i] = raw[i]
		if i < fade:
			var k := float(i) / fade
			samples[i] = raw[i] * k + raw[n + i] * (1.0 - k)
	var wav := _wav(samples)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav
