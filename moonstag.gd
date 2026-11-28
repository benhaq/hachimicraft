extends Node3D

const ARRIVAL_SECONDS := 0.55
const LEGS := [Vector2(-0.24, -0.41), Vector2(0.24, -0.41), Vector2(-0.24, 0.44), Vector2(0.24, 0.44)]
const MOUNTED_SCALE := 0.67
const MOUNTED_OFFSET := Vector3(0, 0.13, -0.58)
const AUDIO_RATE := 22050
const HOOF_SPACING := 1.35
const CLOUD_HARE := "cloud_hare"
const LEAP_SECONDS := 0.34

var companion_id := "moonstag"
var _figure: Node3D
var _head: Node3D
var _legs: Array[Node3D] = []
var _whistle: AudioStreamPlayer
var _hoofbeat: AudioStreamPlayer
var _hoof_distance := 0.0
var _right_hoof := false
var _time := 0.0
var _stride := 0.0
var _arrival := ARRIVAL_SECONDS
var _leap_time := 0.0
var _hare_ears: Array[Node3D] = []


func _ready() -> void:
	_build_figure()
	_whistle = AudioStreamPlayer.new()
	_whistle.stream = _make_whistle()
	_whistle.volume_db = -12.0
	add_child(_whistle)
	_hoofbeat = AudioStreamPlayer.new()
	_hoofbeat.stream = _make_hoofbeat()
	_hoofbeat.volume_db = -24.0 if companion_id == CLOUD_HARE else -21.0
	add_child(_hoofbeat)


func arrive() -> void:
	_arrival = 0.0
	_figure.scale = Vector3.ONE * 0.1
	_figure.position.y = -0.18
	_whistle.play()


func step_hooves(distance: float) -> void:
	if distance < 0.002:
		stop_hooves()
		return
	_hoof_distance += distance
	if _hoof_distance >= HOOF_SPACING:
		_hoof_distance = fposmod(_hoof_distance, HOOF_SPACING)
		_right_hoof = not _right_hoof
		_hoofbeat.pitch_scale = 1.06 if _right_hoof else 0.94
		_hoofbeat.play()


func stop_hooves() -> void:
	_hoof_distance = HOOF_SPACING * 0.47
	if _hoofbeat.playing:
		_hoofbeat.stop()


func air_leap() -> void:
	_leap_time = LEAP_SECONDS


func animate(delta: float, pace: float, mounted := false) -> void:
	_time += delta
	_stride += delta * (3.0 + pace * 12.0)
	_arrival = minf(_arrival + delta, ARRIVAL_SECONDS)
	var arrival_progress := smoothstep(0.0, ARRIVAL_SECONDS, _arrival)
	var bounce := sin(_stride * 2.0) * 0.045 * pace
	var scale_factor := MOUNTED_SCALE if mounted else 1.0
	var offset := MOUNTED_OFFSET if mounted else Vector3.ZERO
	if mounted and companion_id == CLOUD_HARE:
		scale_factor = 0.67
		offset = Vector3(0.0, 0.28, -0.67)
	_leap_time = maxf(0.0, _leap_time - delta)
	var leap := sin(PI * _leap_time / LEAP_SECONDS)
	_figure.scale = Vector3.ONE * scale_factor * lerpf(0.1, 1.0, arrival_progress)
	_figure.position = offset + Vector3.UP * (lerpf(-0.18, 0.0, arrival_progress) + bounce)
	_head.rotation.x = sin(_time * 2.3) * 0.034 + sin(_stride) * pace * 0.06
	for index in _legs.size():
		var phase := 0.0 if index == 0 or index == 3 else PI
		_legs[index].rotation.x = sin(_stride + phase) * pace * 0.49
	for index in _hare_ears.size():
		_hare_ears[index].rotation.x = -0.45 + sin(_time * 3.0 + index * 1.4) * 0.08 - leap * 0.50


func _build_figure() -> void:
	_figure = Node3D.new()
	add_child(_figure)
	if companion_id == CLOUD_HARE:
		_build_hare()
		return
	var hide := _material(Color("#777f98"), Color("#7994b4"), 0.18)
	var mane := _material(Color("#434665"), Color("#514978"), 0.14)
	var pale := _material(Color("#acbdc0"), Color("#739fa8"), 0.25)
	var horn := _material(Color("#b9e5d7"), Color("#70d1c6"), 0.42)
	var hoof := _material(Color("#344057"), Color("#56637a"), 0.09)
	var leather := _material(Color("#70505e"), Color("#76505d"), 0.12)
	var cloth := _material(Color("#734a79"), Color("#89559a"), 0.16)
	var brass := _material(Color("#d8a76c"), Color("#ae6c32"), 0.17)
	var eye := _material(Color("#fff5b0"), Color("#ffd478"), 1.0)

	_box(_figure, Vector3(0, 0.99, 0.12), Vector3(0.74, 0.65, 1.32), hide)
	_box(_figure, Vector3(0, 0.76, 0.03), Vector3(0.66, 0.24, 1.13), pale)
	_box(_figure, Vector3(0, 1.02, -0.44), Vector3(0.69, 0.70, 0.38), mane)
	_box(_figure, Vector3(0, 1.05, 0.69), Vector3(0.66, 0.49, 0.28), hide)
	_beam(_figure, Vector3(0, 1.18, 0.80), Vector3(0, 1.05, 1.12), 0.16, mane)
	_box(_figure, Vector3(0, 1.32, 0.10), Vector3(0.78, 0.075, 0.59), cloth)
	_box(_figure, Vector3(0, 1.39, 0.11), Vector3(0.53, 0.11, 0.42), leather)
	_box(_figure, Vector3(0, 1.45, -0.08), Vector3(0.56, 0.10, 0.12), leather)
	for flank in [-1.0, 1.0]:
		_box(_figure, Vector3(flank * 0.37, 1.13, 0.12), Vector3(0.035, 0.38, 0.12), leather)
		_box(_figure, Vector3(flank * 0.39, 1.04, 0.12), Vector3(0.046, 0.10, 0.11), brass)
		for freckle in [Vector2(0.42, 1.11), Vector2(0.57, 1.13), Vector2(0.48, 0.99)]:
			_box(_figure, Vector3(flank * 0.374, freckle.y, freckle.x), Vector3(0.025, 0.06, 0.07), pale)

	_beam(_figure, Vector3(0, 1.08, -0.38), Vector3(0, 1.73, -0.76), 0.42, hide)
	_beam(_figure, Vector3(0, 1.04, -0.62), Vector3(0, 1.57, -0.90), 0.29, pale)
	_head = Node3D.new()
	_head.position = Vector3(0, 1.65, -0.78)
	_figure.add_child(_head)
	_box(_head, Vector3(0, 0.09, -0.035), Vector3(0.43, 0.34, 0.43), mane)
	_box(_head, Vector3(0, 0.025, -0.32), Vector3(0.31, 0.22, 0.34), hide)
	_box(_head, Vector3(0, -0.015, -0.48), Vector3(0.27, 0.16, 0.11), hoof)
	for side in [-1.0, 1.0]:
		_box(_head, Vector3(side * 0.217, 0.090, -0.15), Vector3(0.025, 0.075, 0.10), eye)
		_beam(_head, Vector3(side * 0.14, 0.18, 0.05), Vector3(side * 0.34, 0.39, 0.14), 0.12, hide)
		_antler(side, horn)

	for foot in LEGS:
		var leg := Node3D.new()
		leg.position = Vector3(foot.x, 0.83, foot.y)
		_figure.add_child(leg)
		_legs.append(leg)
		_box(leg, Vector3(0, -0.18, 0), Vector3(0.18, 0.42, 0.19), hide)
		_box(leg, Vector3(0, -0.51, 0.026), Vector3(0.105, 0.37, 0.11), pale)
		_box(leg, Vector3(0, -0.76, 0.004), Vector3(0.145, 0.135, 0.22), hoof)


func _build_hare() -> void:
	var wool := _material(Color("#eddfde"), Color("#e5c3d7"), 0.22)
	var frost := _material(Color("#a5caca"), Color("#7ebaba"), 0.18)
	var dark := _material(Color("#64536c"), Color("#7b5488"), 0.10)
	var ears := _material(Color("#e7a9be"), Color("#c674a7"), 0.21)
	var blanket := _material(Color("#4c797b"), Color("#4ea5a1"), 0.18)
	var saddle := _material(Color("#7a4d6f"), Color("#8d5d82"), 0.20)
	var clasp := _material(Color("#f6d48e"), Color("#fbc570"), 0.42)

	_box(_figure, Vector3(0.0, 0.75, 0.10), Vector3(0.80, 0.72, 1.36), wool)
	_box(_figure, Vector3(0.0, 0.78, -0.49), Vector3(0.65, 0.58, 0.36), frost)
	_box(_figure, Vector3(0.0, 0.78, 0.85), Vector3(0.42, 0.43, 0.39), wool)
	_box(_figure, Vector3(0.0, 1.12, 0.13), Vector3(0.85, 0.13, 0.62), blanket)
	_box(_figure, Vector3(0.0, 1.24, 0.13), Vector3(0.55, 0.13, 0.46), saddle)
	_head = Node3D.new()
	_head.position = Vector3(0, 1.11, -0.64)
	_figure.add_child(_head)
	_box(_head, Vector3(0, 0.04, -0.08), Vector3(0.62, 0.49, 0.58), wool)
	_box(_head, Vector3(0, -0.09, -0.39), Vector3(0.36, 0.23, 0.27), frost)
	_box(_head, Vector3(0, -0.045, -0.54), Vector3(0.15, 0.10, 0.08), ears)

	for flank in [-1.0, 1.0]:
		_box(_head, Vector3(flank * 0.317, 0.075, -0.24), Vector3(0.035, 0.11, 0.10), dark)
		_box(_head, Vector3(flank * 0.335, 0.105, -0.267), Vector3(0.017, 0.041, 0.037), clasp)
		_box(_head, Vector3(flank * 0.289, -0.096, -0.26), Vector3(0.18, 0.18, 0.22), wool)
		_box(_figure, Vector3(flank * 0.414, 0.96, 0.14), Vector3(0.04, 0.37, 0.14), saddle)
		_box(_figure, Vector3(flank * 0.438, 0.97, 0.14), Vector3(0.04, 0.11, 0.11), clasp)
		var ear := Node3D.new()
		ear.position = Vector3(flank * 0.22, 0.23, -0.02)
		ear.rotation.z = flank * -0.20
		_head.add_child(ear)
		_hare_ears.append(ear)
		_box(ear, Vector3(0.0, 0.44, 0.0), Vector3(0.21, 0.88, 0.17), wool)
		_box(ear, Vector3(0.0, 0.89, 0.015), Vector3(0.16, 0.15, 0.15), wool)
		_box(ear, Vector3(0.0, 0.50, -0.092), Vector3(0.13, 0.64, 0.029), ears)

	for foot in LEGS:
		var leg := Node3D.new()
		var hind: bool = foot.y > 0.0
		leg.position = Vector3(foot.x * 1.18, 0.55, foot.y)
		_figure.add_child(leg)
		_legs.append(leg)
		if hind:
			_box(leg, Vector3(0, 0.04, 0.04), Vector3(0.41, 0.51, 0.63), frost)
		_box(leg, Vector3(0, -0.23, 0), Vector3(0.20, 0.45, 0.22), wool)
		_box(leg, Vector3(0, -0.49, -0.085), Vector3(0.23, 0.13, 0.39), dark)


func _antler(side: float, material: StandardMaterial3D) -> void:
	var root := Vector3(side * 0.14, 0.20, -0.045)
	var elbow := Vector3(side * 0.28, 0.47, 0.06)
	var fork := Vector3(side * 0.46, 0.67, 0.14)
	_beam(_head, root, elbow, 0.086, material)
	_beam(_head, elbow, fork, 0.075, material)
	_beam(_head, fork, Vector3(side * 0.58, 0.87, 0.15), 0.055, material)
	_beam(_head, elbow, Vector3(side * 0.21, 0.69, -0.15), 0.060, material)
	_beam(_head, fork, Vector3(side * 0.39, 0.86, -0.055), 0.051, material)
	_beam(_head, fork, Vector3(side * 0.67, 0.75, 0.10), 0.050, material)


func _material(color: Color, tint: Color, brightness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = brightness
	return material


func _beam(parent: Node3D, first: Vector3, last: Vector3, width: float, material: Material) -> void:
	var axis := last - first
	var part := _box(parent, (first + last) * 0.5, Vector3(width, axis.length(), width), material)
	part.quaternion = Quaternion(Vector3.UP, axis.normalized())


func _box(parent: Node3D, center: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.material_override = material
	part.position = center
	parent.add_child(part)
	return part


func _make_whistle() -> AudioStreamWAV:
	const LENGTH := 0.43
	var samples := PackedByteArray()
	samples.resize(roundi(AUDIO_RATE * LENGTH) * 2)
	var phase := 0.0
	for index in samples.size() / 2:
		var time := float(index) / AUDIO_RATE
		var second_note := smoothstep(0.16, 0.28, time)
		phase += TAU * lerpf(1080.0, 1510.0, second_note) / AUDIO_RATE
		var attack := smoothstep(0.0, 0.025, time)
		var decay := 1.0 - smoothstep(0.26, LENGTH, time)
		var pulse := 1.0 - exp(-pow((time - 0.19) / 0.036, 2.0)) * 0.56
		var wave := sin(phase) * 0.82 + sin(phase * 2.0 + 0.4) * 0.11
		samples.encode_s16(index * 2, roundi(wave * attack * decay * pulse * 13500.0))
	return _mono_wav(samples)


func _make_hoofbeat() -> AudioStreamWAV:
	const LENGTH := 0.105
	var samples := PackedByteArray()
	samples.resize(roundi(AUDIO_RATE * LENGTH) * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 1783
	var grain := 0.0
	for index in samples.size() / 2:
		var time := float(index) / AUDIO_RATE
		grain = lerpf(grain, random.randf_range(-1.0, 1.0), 0.24)
		var clack := (sin(TAU * 825.0 * time) * 0.28 + grain * 0.46) * exp(-time * 82.0)
		var thud := sin(TAU * (145.0 - 460.0 * time) * time) * 0.68 * exp(-time * 43.0)
		var envelope := smoothstep(0.0, 0.003, time) * (1.0 - smoothstep(0.07, LENGTH, time))
		samples.encode_s16(index * 2, roundi((clack + thud) * envelope * 21500.0))
	return _mono_wav(samples)


func _mono_wav(samples: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = AUDIO_RATE
	stream.data = samples
	return stream
