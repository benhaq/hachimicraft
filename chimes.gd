extends Node

# Short, original bell tones. Cache the samples so mining never regenerates audio.
const RATE := 22050
const NOTES := {
	"mine": [174.61],
	"field": [392.0, 523.25],
	"chapter": [329.63, 392.0, 587.33],
	"omen": [196.0, 207.65, 146.83],
	"bridge": [392.0, 493.88, 587.33, 783.99],
	"moth": [349.23, 277.18],
	"place": [293.66, 440.00],
	"crystal": [523.25, 659.25, 783.99],
	"win": [523.25, 659.25, 783.99, 1046.50],
	"loss": [329.63, 246.94, 196.00],
}

var sounds: Dictionary = {}

func _ready() -> void:
	for cue: String in NOTES:
		sounds[cue] = make_chime(NOTES[cue])

func play(cue: String) -> void:
	if not sounds.has(cue):
		return
	var voice := AudioStreamPlayer.new()
	add_child(voice)
	voice.stream = sounds[cue]
	voice.volume_db = -13.0
	voice.finished.connect(voice.queue_free)
	voice.play()

func make_chime(notes: Array) -> AudioStreamWAV:
	var samples := PackedByteArray()
	var length := int((0.35 + (notes.size() - 1) * 0.10) * RATE)
	samples.resize(length * 2)
	for i in length:
		var t := float(i) / RATE
		var value := 0.0
		for n in notes.size():
			var age := t - n * 0.10
			if age < 0.0:
				break
			var phase := TAU * float(notes[n]) * age
			var envelope := minf(age * 180.0, 1.0) * exp(-age * 15.0)
			value += (sin(phase) + 0.18 * sin(phase * 2.01)) * envelope
		samples.encode_s16(i * 2, int(clampf(value * 0.55, -1.0, 1.0) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = samples
	return stream
