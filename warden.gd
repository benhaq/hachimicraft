extends Node3D

signal weapon_landed
signal defeated

enum Phase { DORMANT, READY, WARNING, RELEASE, RECOVERY, EXPOSED, FALLEN }
enum Attack { TALON, SWEEP, SHOCKWAVE }

const MARKER_SHADER := preload("res://warden_warning.gdshader")
const ENGAGE_RANGE := 9.5
const CAST_RANGE := 8.3
const RETREAT_RANGE := 12.5
const RING_RADIUS := 7.0
const CORE_REST := Color("dfa564")
const CORE_OPEN := Color("8fffee")
const AMBER := Color("ffc45f")
const CORAL := Color("ff6b4d")
const TALON_RADIUS := 2.35
const SWEEP_HALF_WIDTH := 1.2
const SWEEP_HALF_LENGTH := 7.25
const SHOCKWAVE_RADIUS := 3.75
const RELEASE_SECONDS := 0.36

var _phase := Phase.DORMANT
var _attack := Attack.TALON
var _gorge := false
var _health := 0
var _max_health := 0
var _round := 0
var _remaining := 0.0
var _warning_seconds := 1.45
var _dodged := false
var _clock := 0.0
var _orbit := 0.0
var _hit_flash := 0.0
var _facing := 0.0
var _marked := Vector3.ZERO
var _lane := Vector3.FORWARD
var _body: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _shutters: Array[Node3D] = []
var _satellites: Array[MeshInstance3D] = []
var _core: Node3D
var _ring: Node3D
var _marker: MeshInstance3D
var _marker_material: ShaderMaterial
var _warning_posts: Array[MeshInstance3D] = []
var _post_material: StandardMaterial3D
var _core_material: StandardMaterial3D
var _rune_material: StandardMaterial3D
var _tower_material: StandardMaterial3D


func _ready() -> void:
	_build_warden()
	_build_arena()
	hide()


func begin(center: Vector3, map_id: String) -> void:
	global_position = center
	_gorge = preload("res://atlas.gd").entry(map_id).night
	_max_health = 5 if _gorge else 4
	_health = _max_health
	_round = 0
	_clock = 0.0
	_orbit = 0.0
	_facing = 0.0
	_hit_flash = 0.0
	_phase = Phase.DORMANT
	_body.show()
	_body.scale = Vector3.ONE
	_body.position.y = 0.21
	_core.rotation.y = 0.0
	_shutters[0].position.x = -0.23
	_shutters[1].position.x = 0.23
	_set_marker_visible(false)
	show()
	_animate(0.0)


func stop() -> void:
	_phase = Phase.DORMANT
	_health = 0
	if _marker != null:
		_set_marker_visible(false)
	hide()


func target_position() -> Vector3:
	return _core.global_position


func status_text() -> String:
	var count := GameLocale.text("Hollow Warden  ·  %d/%d seals") % [_health, _max_health]
	match _phase:
		Phase.DORMANT: return GameLocale.text("Approach the Warden’s standing stones")
		Phase.READY: return count + GameLocale.text("  ·  Watch the ground")
		Phase.WARNING:
			if _attack == Attack.SHOCKWAVE:
				return GameLocale.text("Shockwave  ·  Back away from the Warden")
			if _attack == Attack.SWEEP:
				return GameLocale.text("Rift sweep  ·  Step out of the lit lane")
			return GameLocale.text("Talon strike  ·  Move out of the circle")
		Phase.RELEASE: return GameLocale.text("Stand clear of the strike")
		Phase.RECOVERY: return count + GameLocale.text("  ·  Dodge the next strike to open the core")
		Phase.EXPOSED: return count + GameLocale.text("  ·  Aim at the glowing core and press Q")
		Phase.FALLEN: return GameLocale.text("Hollow Warden defeated")
	return count


func tick(delta: float, player_pos: Vector3, in_arena := true) -> float:
	if not visible:
		return 0.0
	_clock += delta
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_animate(delta)
	if _phase == Phase.FALLEN:
		return 0.0
	var offset := _flat(player_pos - global_position)
	var distance := offset.length()
	if not in_arena or distance > RETREAT_RANGE or player_pos.y < global_position.y - 2.0:
		_phase = Phase.DORMANT
		_set_marker_visible(false)
		return 0.0
	if _phase != Phase.RELEASE and offset.length_squared() > 0.04:
		var angle := atan2(-offset.x, -offset.z)
		_facing = lerp_angle(_facing, angle, minf(delta * 5.0, 1.0))
	if _phase == Phase.DORMANT:
		if distance <= ENGAGE_RANGE:
			_phase = Phase.READY
			_remaining = 1.72
		return 0.0
	_remaining -= delta
	match _phase:
		Phase.READY:
			if _remaining <= 0.0:
				_start_warning(player_pos)
		Phase.WARNING:
			var charge := clampf(1.0 - _remaining / _warning_seconds, 0.0, 1.0)
			if charge <= 0.35 and _attack != Attack.SHOCKWAVE:
				_place_marker(player_pos)
			_marker_material.set_shader_parameter("charge", charge)
			_glow_marker(charge)
			if _remaining <= 0.0:
				_phase = Phase.RELEASE
				_remaining = RELEASE_SECONDS
				var damage := _attack_damage(player_pos)
				_dodged = damage == 0.0
				return damage
		Phase.RELEASE:
			_marker_material.set_shader_parameter("release", 1.0 - _remaining / RELEASE_SECONDS)
			if _remaining <= 0.0:
				_set_marker_visible(false)
				if _dodged:
					_phase = Phase.EXPOSED
					_remaining = 2.95 if _gorge else 3.25
				else:
					_phase = Phase.RECOVERY
					_remaining = 1.15
		Phase.RECOVERY:
			if _remaining <= 0.0:
				_start_warning(player_pos)
		Phase.EXPOSED:
			if _remaining <= 0.0:
				_ready_next(0.45)
	return 0.0


func strike(player_pos: Vector3, aim: Vector3, damage := 1) -> String:
	if _phase == Phase.FALLEN or _health <= 0:
		return ""
	var offset := target_position() - (player_pos + Vector3.UP * 1.9)
	if _flat(offset).length() > CAST_RANGE:
		return GameLocale.text("Move closer to bring the Warden within reach.")
	if offset.length_squared() > 1.05 and aim.normalized().dot(offset.normalized()) < 0.94:
		return GameLocale.text("Aim at the Warden’s chest crystal.")
	if _phase != Phase.EXPOSED:
		return GameLocale.text("The wards are shut. Dodge the strike to open the core.")
	_health = maxi(0, _health - maxi(1, damage))
	weapon_landed.emit()
	_hit_flash = 0.48
	if _health == 0:
		_phase = Phase.FALLEN
		_set_marker_visible(false)
		defeated.emit()
		return GameLocale.text("The last seal breaks.")
	_ready_next(1.06)
	return GameLocale.text("Seal broken  ·  %d remain") % _health


func _ready_next(seconds: float) -> void:
	_phase = Phase.READY
	_remaining = seconds
	_round += 1


func _start_warning(player_pos: Vector3) -> void:
	_phase = Phase.WARNING
	if _gorge:
		var pattern := [Attack.SWEEP, Attack.TALON, Attack.SHOCKWAVE]
		_attack = pattern[_round % pattern.size()]
	else:
		_attack = Attack.SHOCKWAVE if _round % 3 == 2 else Attack.TALON
	_warning_seconds = 1.42 if _gorge else 1.68
	_remaining = _warning_seconds
	_marker_material.set_shader_parameter("charge", 0.0)
	_marker_material.set_shader_parameter("release", 0.0)
	_marker_material.set_shader_parameter("sweep", _attack == Attack.SWEEP)
	_place_marker(player_pos)
	_glow_marker(0.0)
	_set_marker_visible(true)


func _place_marker(player_pos: Vector3) -> void:
	var floor_height := global_position.y + 0.07
	match _attack:
		Attack.TALON:
			_marked = Vector3(player_pos.x, floor_height, player_pos.z)
			_marker.rotation.y = 0.0
			_marker.scale = Vector3(TALON_RADIUS * 2.0, 1.0, TALON_RADIUS * 2.0)
		Attack.SWEEP:
			_marked = Vector3(global_position.x, floor_height, global_position.z)
			_lane = _flat(player_pos - _marked).normalized()
			if _lane.is_zero_approx():
				_lane = Vector3.FORWARD
			_marker.rotation.y = atan2(_lane.x, _lane.z)
			_marker.scale = Vector3(SWEEP_HALF_WIDTH * 2.0, 1.0, SWEEP_HALF_LENGTH * 2.0)
		Attack.SHOCKWAVE:
			_marked = Vector3(global_position.x, floor_height, global_position.z)
			_marker.rotation.y = 0.0
			_marker.scale = Vector3(SHOCKWAVE_RADIUS * 2.0, 1.0, SHOCKWAVE_RADIUS * 2.0)
	_marker.global_position = _marked
	for index in _warning_posts.size():
		var angle := TAU * index / _warning_posts.size()
		var edge := Vector3(cos(angle), 0.0, sin(angle)) * 0.475
		if _attack == Attack.SWEEP:
			edge = Vector3(0.475 if index % 2 == 0 else -0.475, 0.0, floorf(index * 0.5) * 0.18 - 0.45)
		_warning_posts[index].global_position = _marker.to_global(edge)


func _set_marker_visible(shown: bool) -> void:
	_marker.visible = shown
	for post in _warning_posts:
		post.visible = shown


func _glow_marker(charge: float) -> void:
	var tint := AMBER.lerp(CORAL, charge)
	_marker_material.set_shader_parameter("warning_color", tint)
	_post_material.albedo_color = tint
	_post_material.emission = tint
	for index in _warning_posts.size():
		var post := _warning_posts[index]
		post.global_position.y = _marked.y + 0.31 + charge * 0.32 + sin(_clock * 6.0 + index) * 0.085
		post.rotation = Vector3(0.20 + charge * 0.44, _clock + index * 0.7, 0.35)


func _attack_damage(player_pos: Vector3) -> float:
	if player_pos.y > _marked.y + 0.72:
		return 0.0
	var offset := _flat(player_pos - _marked)
	match _attack:
		Attack.TALON:
			return 13.0 if offset.length() < TALON_RADIUS else 0.0
		Attack.SWEEP:
			var across := Vector3(_lane.z, 0.0, -_lane.x)
			if absf(offset.dot(across)) < SWEEP_HALF_WIDTH and absf(offset.dot(_lane)) < SWEEP_HALF_LENGTH:
				return 17.0
		Attack.SHOCKWAVE:
			return 17.0 if offset.length() < SHOCKWAVE_RADIUS else 0.0
	return 0.0


func _animate(delta: float) -> void:
	var warning := 0.0
	if _phase == Phase.WARNING:
		warning = clampf(1.0 - _remaining / _warning_seconds, 0.0, 1.0)
	var released := clampf(_remaining / RELEASE_SECONDS, 0.0, 1.0) if _phase == Phase.RELEASE else 0.0
	var opened := _phase == Phase.EXPOSED or _phase == Phase.FALLEN
	var brightness := 1.18 + warning * 0.4 + _hit_flash * 5.0
	var core_tint := CORE_OPEN if opened else CORE_REST.lerp(CORAL, warning)
	_core_material.albedo_color = core_tint
	_core_material.emission = core_tint
	_core_material.emission_energy_multiplier = brightness + (0.8 if opened else 0.0)
	_rune_material.albedo_color = core_tint
	_rune_material.emission = core_tint
	var pose := warning * 0.65 - released * 1.05
	var fallen := _phase == Phase.FALLEN
	var hover := 0.21 + sin(_clock * 2.15) * 0.17 + warning * 0.54 - released * 0.27
	_body.position.y = lerpf(_body.position.y, -0.28 if fallen else hover, minf(delta * 10.0, 1.0))
	_body.rotation.y = _facing
	_body.rotation.x = pose * -0.23 + _hit_flash * 0.34
	_head.rotation.z = sin(_clock * 1.4) * 0.05
	_core.rotation.y += delta * (2.45 if opened else 0.77)
	_orbit = fposmod(_orbit + delta * (0.66 if opened else 0.27), TAU)
	for index in _arms.size():
		var side := -1.0 if index == 0 else 1.0
		var arm := _arms[index]
		arm.rotation.z = side * (-0.17 - pose - (0.22 if opened else 0.0))
		arm.rotation.x = pose * -0.54 + sin(_clock * 2.0 + index * PI) * 0.04
		var shutter := _shutters[index]
		var target_x := side * (1.02 if opened else 0.23)
		shutter.position.x = move_toward(shutter.position.x, target_x, delta * 5.0)
		shutter.rotation.y = side * shutter.position.x * 0.43
	for index in _satellites.size():
		var angle := float(index) / _satellites.size() * TAU + _orbit
		var spark := _satellites[index]
		spark.position = Vector3(cos(angle) * 1.35, 0.68 + sin(angle * 2.0 + _clock) * 0.30, sin(angle) * 1.35)
		spark.position.y += released * 0.35
		spark.rotation = Vector3(angle, angle * 1.7, angle * 0.5)
	if fallen:
		_body.scale = _body.scale.move_toward(Vector3.ONE * 0.10, delta * 1.9)
		_body.visible = _body.scale.x > 0.11
	_tower_material.emission_energy_multiplier = 0.60 + 0.18 * sin(_clock * 2.0) + warning * 0.44


func _build_warden() -> void:
	var stone := _material(Color("42506c"), Color("546d8d"), 0.28)
	var slabs := _material(Color("7e8c9f"), Color("7d90a2"), 0.24)
	var deep := _material(Color("22253a"), Color("47405e"), 0.20)
	var bronze := _material(Color("b08b67"), Color("a16f4b"), 0.27)
	_rune_material = _material(CORE_REST, CORE_REST, 1.05)
	_core_material = _material(CORE_REST, CORE_REST, 1.18)
	_body = _pivot(self, Vector3.UP * 0.2)
	_box(_body, Vector3(0.0, 1.51, 0.08), Vector3(1.56, 1.53, 0.67), deep)
	_box(_body, Vector3(0.0, 1.72, 0.19), Vector3(1.78, 1.20, 0.54), stone)
	_box(_body, Vector3(0.0, 2.29, 0.02), Vector3(1.48, 0.24, 0.77), slabs)
	_box(_body, Vector3(0.0, 0.88, 0.04), Vector3(1.20, 0.32, 0.62), stone)
	_box(_body, Vector3(0.0, 0.63, 0.10), Vector3(0.79, 0.22, 0.43), slabs)
	_box(_body, Vector3(0.0, 0.42, 0.11), Vector3(0.42, 0.18, 0.35), bronze)
	_box(_body, Vector3(0.0, 0.24, 0.11), Vector3(0.17, 0.14, 0.17), _rune_material).rotation.z = PI / 4.0
	_core = _pivot(_body, Vector3(0.0, 1.69, -0.47))
	var jewel := _box(_core, Vector3.ZERO, Vector3(0.64, 0.64, 0.38), _core_material)
	jewel.rotation.z = PI / 4.0
	_box(_core, Vector3.ZERO, Vector3(0.31, 0.31, 0.51), slabs).rotation.z = PI / 4.0
	for side in [-1.0, 1.0]:
		_box(_body, Vector3(side * 0.73, 1.63, -0.22), Vector3(0.16, 1.10, 0.24), bronze)
		var shutter := _pivot(_body, Vector3(side * 0.23, 1.69, -0.67))
		_shutters.append(shutter)
		_box(shutter, Vector3.ZERO, Vector3(0.44, 0.87, 0.19), stone)
		_box(shutter, Vector3(side * 0.095, 0.0, -0.10), Vector3(0.075, 0.66, 0.036), slabs)
		_box(shutter, Vector3(side * -0.12, -0.04, -0.105), Vector3(0.072, 0.28, 0.035), _rune_material)
		var arm := _pivot(_body, Vector3(side * 1.06, 2.13, 0.0))
		_arms.append(arm)
		_box(arm, Vector3(side * 0.20, 0.02, 0.0), Vector3(0.63, 0.51, 0.72), stone)
		_box(arm, Vector3(side * 0.24, 0.23, -0.03), Vector3(0.68, 0.16, 0.77), slabs)
		_box(arm, Vector3(side * 0.39, -0.42, 0.02), Vector3(0.47, 0.38, 0.51), deep)
		_box(arm, Vector3(side * 0.43, -0.80, -0.12), Vector3(0.56, 0.47, 0.66), stone)
		_box(arm, Vector3(side * 0.44, -0.81, -0.45), Vector3(0.28, 0.26, 0.038), bronze)
		_box(arm, Vector3(side * 0.44, -0.81, -0.47), Vector3(0.11, 0.17, 0.035), _rune_material)
		for claw in [-0.16, 0.0, 0.16]:
			_box(arm, Vector3(side * 0.43 + claw, -1.08, -0.16), Vector3(0.088, 0.19, 0.24), slabs)
	_head = _pivot(_body, Vector3(0.0, 2.70, -0.07))
	_box(_head, Vector3.ZERO, Vector3(0.99, 0.63, 0.69), stone)
	_box(_head, Vector3(0.0, -0.025, -0.34), Vector3(0.78, 0.44, 0.12), deep)
	_box(_head, Vector3(0.0, 0.21, -0.37), Vector3(0.98, 0.14, 0.19), slabs)
	_box(_head, Vector3(0.0, -0.27, -0.25), Vector3(0.49, 0.15, 0.27), slabs)
	_box(_head, Vector3(0.0, 0.36, -0.01), Vector3(0.47, 0.20, 0.48), bronze)
	_box(_head, Vector3(0.0, 0.48, -0.02), Vector3(0.15, 0.15, 0.15), _rune_material).rotation.z = PI / 4.0
	for side in [-1.0, 1.0]:
		_box(_head, Vector3(side * 0.23, 0.025, -0.41), Vector3(0.23, 0.095, 0.041), _rune_material)
		_box(_head, Vector3(side * 0.55, 0.21, 0.04), Vector3(0.21, 0.39, 0.37), bronze)
		_box(_head, Vector3(side * 0.65, 0.43, 0.055), Vector3(0.14, 0.40, 0.23), slabs).rotation.z = side * -0.21
		_box(_head, Vector3(side * 0.72, 0.64, 0.064), Vector3(0.093, 0.22, 0.14), _rune_material).rotation.z = side * -0.21
	for index in 7:
		var size := 0.065 + (index % 3) * 0.033
		_satellites.append(_box(_body, Vector3.ZERO, Vector3.ONE * size, _rune_material))


func _build_arena() -> void:
	var foot := _material(Color("3c465b"), Color("4d556e"), 0.16)
	var face := _material(Color("666f82"), Color("656781"), 0.22)
	_tower_material = _material(Color("d2a67e"), Color("e2b894"), 0.75)
	_ring = _pivot(self, Vector3.ZERO)
	for index in 12:
		var angle := TAU * index / 12.0
		var tall := index % 3 == 0
		var monolith := _pivot(_ring, Vector3(cos(angle), 0.0, sin(angle)) * RING_RADIUS)
		monolith.rotation.y = -angle - PI / 2.0
		var height := 0.88 if tall else 0.20
		_box(monolith, Vector3.UP * 0.06, Vector3(0.57, 0.17, 0.50), foot)
		_box(monolith, Vector3.UP * (0.15 + height * 0.5), Vector3(0.32, height, 0.27), face)
		_box(monolith, Vector3(0.0, 0.25 + height * 0.5, 0.149), Vector3(0.12, height * 0.45, 0.042), _tower_material)
		if tall:
			_box(monolith, Vector3.UP * 1.12, Vector3(0.18, 0.18, 0.18), _tower_material).rotation.z = PI / 4.0
	_marker_material = ShaderMaterial.new()
	_marker_material.shader = MARKER_SHADER
	_marker = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_marker.mesh = plane
	_marker.material_override = _marker_material
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marker)
	_post_material = _material(AMBER, AMBER, 0.71)
	for _index in 12:
		_warning_posts.append(_box(self, Vector3.ZERO, Vector3(0.095, 0.24, 0.095), _post_material))
	_set_marker_visible(false)


func _material(base: Color, glow: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = base
	material.roughness = 0.88
	material.emission_enabled = true
	material.emission = glow
	material.emission_energy_multiplier = energy
	return material


func _pivot(parent: Node3D, center: Vector3) -> Node3D:
	var part := Node3D.new()
	part.position = center
	parent.add_child(part)
	return part


func _box(parent: Node3D, center: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.position = center
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
