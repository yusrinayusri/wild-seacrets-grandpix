class_name Sounds
extends RefCounted
## Tiny placeholder sounds made in code, so no sound files are needed yet.

const RATE := 22050


## A short beep that fades out. bend is the pitch at the end, as a share of
## the pitch at the start.
static func tone(pitch: float, seconds: float, loudness: float, bend: float = 1.0) -> AudioStreamWAV:
	var count := int(RATE * seconds)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var turn := 0.0
	for i in count:
		var t := float(i) / count
		turn += TAU * pitch * lerpf(1.0, bend, t) / RATE
		bytes.encode_s16(i * 2, int(sin(turn) * loudness * pow(1.0 - t, 2.0) * 32000.0))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	sound.data = bytes
	return sound
