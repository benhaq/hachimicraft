extends CharacterBody3D

const Moonstag = preload("res://moonstag.gd")
const MOVE_SPEED := 5.25
const JUMP_SPEED := 6.7
const RIDE_SPEED := 8.4
const RIDE_JUMP := 7.85
const HARE_SPEED := 8.0
const HARE_AIR_JUMP := 7.0
const HARE_ID := "cloud_hare"
const CHARM_COLORS := {
	"trailwick": Color("8fe4ab"),
	"bridgeglass": Color("6dddf5"),
	"quarry_satchel": Color("dca968"),
	"lamplighter": Color("ffc36a"),
	"shardcup": Color("b1a2f8"),
	"deepcup": Color("7771e0"),
	"stonepurse": Color("b9c9c2"),
	"saddleleaf": Color("b2d87b"),
	"windrein": Color("85c7ff"),
	"wayfarer": Color("71d2c3"),
	"mothveil": Color("efa8cc"),
	"sunseal": Color("ffdb74"),
	"gloamward": Color("ca89ef"),
}
const GRAVITY := 20.0
const LOOK_SENSITIVITY := 0.0025
const EYE_HEIGHT := 1.58
const SADDLE_EYE_HEIGHT := 2.32
const LANTERN_POSITION := Vector3(0.57, -0.375, -0.76)
const HAIL_RANGE := 2.15
const MOUNT_REACH := 2.9
const CAST_SECONDS := 0.45
const STAG_GROUND_CHECK := 0.25

@onready var camera: Camera3D = $Camera
@onready var target_ray: RayCast3D = $Camera/TargetRay
@onready var carried_light: OmniLight3D = $CarriedLight
@onready var _collision: CollisionShape3D = $CollisionShape3D

var _lantern: Node3D
var _lantern_core: StandardMaterial3D
var _lantern_charm: Node3D
var _charm_face: StandardMaterial3D
var _forge_bands: Array[MeshInstance3D] = []
var _forge_metal: StandardMaterial3D
var _shown_grade := 0
var _shown_worn := false
var _stag: Moonstag
var _companion_id := "moonstag"
var _riding := false
var _jump_held := false
var _air_leap_ready := false
var _standing_capsule: CapsuleShape3D
var _riding_capsule: CapsuleShape3D
var _stride := 0.0
var _cast_time := 0.0
var _stag_ground_wait := STAG_GROUND_CHECK


func _ready() -> void:
	_make_lantern()
	_standing_capsule = _collision.shape as CapsuleShape3D
	_riding_capsule = CapsuleShape3D.new()
	_riding_capsule.radius = 0.47
	_riding_capsule.height = 2.46


func reset_at(spawn: Vector3) -> void:
	_clear_stag()
	global_position = spawn
	rotation.y = 0.0
	camera.rotation.x = deg_to_rad(-4.0)
	camera.position.y = EYE_HEIGHT
	carried_light.position.y = EYE_HEIGHT - 0.24
	velocity = Vector3.ZERO
	_stride = 0.0
	_cast_time = 0.0
	_jump_held = Input.is_physical_key_pressed(KEY_SPACE)
	_air_leap_ready = false


func look(relative_motion: Vector2) -> void:
	rotate_y(-relative_motion.x * LOOK_SENSITIVITY)
	camera.rotation.x = clampf(
		camera.rotation.x - relative_motion.y * LOOK_SENSITIVITY,
		deg_to_rad(-88.0), deg_to_rad(88.0)
	)
	if _riding:
		_stag.rotation.y = rotation.y


func walk(delta: float, speed_factor := 1.0) -> float:
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
		- float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
		- float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	).limit_length()
	var direction := basis * Vector3(input.x, 0.0, input.y)
	var speed := RIDE_SPEED if _riding else MOVE_SPEED
	var hare_riding := _riding and _companion_id == HARE_ID
	if hare_riding:
		speed = HARE_SPEED
	speed *= speed_factor
	var response := 34.0 if is_on_floor() else 21.0
	velocity.x = move_toward(velocity.x, direction.x * speed, response * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, response * delta)
	velocity.y -= GRAVITY * delta
	var jump_held := Input.is_physical_key_pressed(KEY_SPACE)
	if is_on_floor():
		_air_leap_ready = hare_riding
		if jump_held:
			velocity.y = RIDE_JUMP if _riding else JUMP_SPEED
	elif hare_riding and _air_leap_ready and jump_held and not _jump_held:
		_air_leap_ready = false
		velocity.y = HARE_AIR_JUMP
		_stag.air_leap()
	_jump_held = jump_held
	var before := global_position
	move_and_slide()
	var travel := global_position - before
	var distance := Vector2(travel.x, travel.z).length()
	var pace := clampf(distance / (delta * speed), 0.0, 1.0)
	if _stag != null:
		if _riding:
			_stag.global_position = global_position
			var grounded := is_on_floor()
			_stag.animate(delta, pace if grounded else 0.0, true)
			_stag.step_hooves(distance if grounded else 0.0)
		else:
			_update_parked_stag(delta)
	var desired_eye := SADDLE_EYE_HEIGHT if _riding else EYE_HEIGHT
	camera.position.y = lerpf(camera.position.y, desired_eye, minf(delta * 12.0, 1.0))
	carried_light.position.y = camera.position.y - 0.24
	_update_lantern(distance, pace, delta)
	return distance


func set_light(reserve: float) -> void:
	var fraction := clampf(reserve / 100.0, 0.0, 1.0)
	var pulse := sin(PI * _cast_time / CAST_SECONDS)
	carried_light.light_energy = 1.45 * fraction + pulse * 1.3
	carried_light.light_color = Color("ffa852").lerp(Color("a2f7ef"), pulse * 0.9)
	_lantern_core.emission = Color("ffc274").lerp(Color("adfff4"), pulse)
	_lantern_core.emission_energy_multiplier = 0.28 + 1.15 * fraction + pulse * 1.7


func show_lantern(shown: bool) -> void:
	_lantern.visible = shown
	if not shown and _stag != null:
		_stag.stop_hooves()


func set_charm(charm_id: String) -> void:
	_lantern_charm.visible = CHARM_COLORS.has(charm_id)
	if _lantern_charm.visible:
		_charm_face.albedo_color = CHARM_COLORS[charm_id]


func cast_pulse() -> void:
	_cast_time = CAST_SECONDS


func is_riding() -> bool:
	return _riding


func select_companion(companion_id: String) -> void:
	var selected := HARE_ID if companion_id == HARE_ID else "moonstag"
	if _companion_id != selected:
		_clear_stag()
	_companion_id = selected


func companion_name() -> String:
	return "Cloud Hare" if _companion_id == HARE_ID else "Moonstag"


func hail_stag(world) -> String:
	var companion := companion_name()
	if _riding:
		return GameLocale.text("You’re already riding the %s.") % GameLocale.text(companion)
	if not is_on_floor():
		return GameLocale.text("Find solid ground to call the %s.") % GameLocale.text(companion)
	var spot := _find_stag_spot(world, HAIL_RANGE, true)
	if not spot.is_finite():
		return GameLocale.text("There’s no room nearby for the %s.") % GameLocale.text(companion)
	if _stag == null:
		_stag = Moonstag.new()
		_stag.companion_id = _companion_id
		_stag.name = companion.replace(" ", "")
		get_parent().add_child(_stag)
	_stag.global_position = spot
	var face := Vector3(global_position.x, spot.y, global_position.z)
	_stag.look_at(face, Vector3.UP)
	_stag.arrive()
	_stag_ground_wait = STAG_GROUND_CHECK
	return GameLocale.text("%s called. Press E to mount nearby.") % GameLocale.text(companion)


func toggle_ride(world) -> String:
	var companion := companion_name()
	if not is_on_floor():
		return GameLocale.text("Land before changing mounts.")
	if _riding:
		var dismount := _find_stag_spot(world, 1.5, false)
		if not dismount.is_finite():
			return GameLocale.text("There’s no safe ground to dismount here.")
		_set_riding(false)
		_stag_ground_wait = STAG_GROUND_CHECK
		global_position = dismount
		velocity = Vector3.ZERO
		return GameLocale.text("Dismounted the %s.") % GameLocale.text(companion)
	if _stag == null:
		return GameLocale.text("Press F to call the %s.") % GameLocale.text(companion)
	var parked := _stag.global_position
	if global_position.distance_to(parked) > MOUNT_REACH or not _clear_path(parked):
		return GameLocale.text("Move closer to the %s to ride.") % GameLocale.text(companion)
	var confirmed: Vector3 = world.mount_spot(parked)
	if not confirmed.is_finite() or confirmed.distance_to(parked) > 0.12:
		return GameLocale.text("Call the %s again on stable ground.") % GameLocale.text(companion)
	if not _standing_room(confirmed, _riding_capsule):
		return GameLocale.text("There’s not enough room to mount here.")
	global_position = confirmed
	velocity = Vector3.ZERO
	_set_riding(true)
	_stag.rotation.y = rotation.y
	if _companion_id == HARE_ID:
		return GameLocale.text("Riding the Cloud Hare. Tap Space again midair to leap.")
	return GameLocale.text("Riding the Moonstag. Press E to dismount on solid ground.")


func can_place(cell: Vector3i) -> bool:
	var capsule := _riding_capsule if _riding else _standing_capsule
	var radius := capsule.radius + 0.01
	var occupied := AABB(global_position - Vector3(radius, 0, radius), Vector3(radius * 2, capsule.height, radius * 2))
	var block := AABB(Vector3(cell), Vector3.ONE)
	if occupied.intersects(block):
		return false
	if _stag != null:
		var animal := AABB(_stag.global_position - Vector3(0.72, 0, 0.72), Vector3(1.44, 2.46, 1.44))
		return not animal.intersects(block)
	return true


func _set_riding(active: bool) -> void:
	_riding = active
	_air_leap_ready = active and _companion_id == HARE_ID
	if _stag != null:
		_stag.stop_hooves()
	var capsule := _riding_capsule if _riding else _standing_capsule
	_collision.shape = capsule
	_collision.position.y = capsule.height * 0.5


func _clear_stag() -> void:
	_set_riding(false)
	if _stag != null:
		_stag.hide()
		_stag.queue_free()
		_stag = null


func _find_stag_spot(world, distance: float, summoning: bool) -> Vector3:
	var forward := -global_basis.z
	var right := global_basis.x
	var directions := [forward, (forward + right).normalized(), (forward - right).normalized(), right, -right, -forward]
	if not summoning:
		directions = [right, -right, -forward, (right - forward).normalized(), (-right - forward).normalized(), forward]
	var capsule := _riding_capsule if summoning else _standing_capsule
	for direction: Vector3 in directions:
		var spot: Vector3 = world.mount_spot(global_position + direction * distance)
		if not spot.is_finite():
			continue
		var gap := Vector2(spot.x - global_position.x, spot.z - global_position.z).length()
		if gap >= 1.05 and gap <= MOUNT_REACH - 0.2 and _standing_room(spot, capsule) and _clear_path(spot):
			return spot
	return Vector3.INF


func _standing_room(point: Vector3, capsule: CapsuleShape3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * capsule.height * 0.5)
	query.collision_mask = collision_mask
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _clear_path(point: Vector3) -> bool:
	for height: float in [0.75, 1.55]:
		var rise := Vector3.UP * height
		var query := PhysicsRayQueryParameters3D.create(global_position + rise, point + rise, collision_mask)
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return false
	return true


func _update_parked_stag(delta: float) -> void:
	_stag.animate(delta, 0.0)
	_stag_ground_wait -= delta
	if _stag_ground_wait <= 0.0:
		_stag_ground_wait = STAG_GROUND_CHECK
		var feet := _stag.global_position
		var query := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.06, feet + Vector3.DOWN * 0.22, collision_mask)
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			_clear_stag()


func _update_lantern(distance: float, pace: float, delta: float) -> void:
	_cast_time = maxf(_cast_time - delta, 0.0)
	var pulse := sin(PI * _cast_time / CAST_SECONDS)
	_stride += distance * 3.0
	var sway := Vector3(sin(_stride) * 0.018, cos(_stride * 2.0) * 0.013, 0.0) * pace
	sway += Vector3(-0.06, 0.04, -0.035) * pulse
	_lantern.position = _lantern.position.lerp(LANTERN_POSITION + sway, minf(delta * 12.0, 1.0))


func _make_lantern() -> void:
	_lantern = Node3D.new()
	_lantern.name = "HandLantern"
	_lantern.position = LANTERN_POSITION
	_lantern.rotation_degrees = Vector3(6.0, -31.0, 8.0)
	camera.add_child(_lantern)

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("755445")
	metal.roughness = 0.74
	metal.emission_enabled = true
	metal.emission = Color("4b2819")
	var trim := metal.duplicate() as StandardMaterial3D
	trim.albedo_color = Color("b6925f")
	_lantern_core = StandardMaterial3D.new()
	_lantern_core.albedo_color = Color("cf8f48")
	_lantern_core.emission_enabled = true
	_lantern_core.emission = Color("ffc274")

	_lantern_part(Vector3(0.115, 0.16, 0.115), Vector3.ZERO, _lantern_core)
	_lantern_part(Vector3(0.16, 0.037, 0.16), Vector3(0.0, -0.091, 0.0), metal)
	_lantern_part(Vector3(0.175, 0.023, 0.175), Vector3(0.0, -0.069, 0.0), trim)
	_lantern_part(Vector3(0.17, 0.028, 0.17), Vector3(0.0, 0.081, 0.0), trim)
	_lantern_part(Vector3(0.122, 0.035, 0.122), Vector3(0.0, 0.107, 0.0), metal)
	_lantern_part(Vector3(0.065, 0.025, 0.065), Vector3(0.0, 0.135, 0.0), trim)
	for corner in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		_lantern_part(Vector3(0.016, 0.14, 0.016), Vector3(corner.x * 0.061, 0.004, corner.y * 0.061), metal)
	_lantern_part(Vector3(0.062, 0.22, 0.071), Vector3(0.017, -0.2, 0.012), metal)

	_forge_metal = trim.duplicate() as StandardMaterial3D
	for height: float in [-0.035, 0.031]:
		var band := _lantern_part(Vector3(0.14, 0.012, 0.14), Vector3(0, height, 0), _forge_metal)
		band.hide()
		_forge_bands.append(band)

	_lantern_charm = Node3D.new()
	_lantern_charm.name = "EquippedCharm"
	_lantern_charm.position = Vector3(-0.103, 0.012, 0.095)
	_lantern_charm.rotation_degrees = Vector3(0.0, -11.0, -11.0)
	_lantern_charm.hide()
	_lantern.add_child(_lantern_charm)
	var rim := StandardMaterial3D.new()
	rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim.albedo_color = Color("362b3d")
	_charm_face = rim.duplicate() as StandardMaterial3D
	_lantern_part(Vector3(0.012, 0.064, 0.012), Vector3(0.007, 0.038, -0.014), trim, _lantern_charm)
	_lantern_part(Vector3(0.056, 0.067, 0.016), Vector3.ZERO, rim, _lantern_charm)
	_lantern_part(Vector3(0.033, 0.044, 0.006), Vector3(0.0, 0.0, 0.011), _charm_face, _lantern_charm)


func _lantern_part(size: Vector3, position: Vector3, material: StandardMaterial3D, parent: Node3D = null) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	part.mesh = shape
	part.position = position
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else _lantern).add_child(part)
	return part


func show_weapon_grade(level: int, worn: bool) -> void:
	if level == _shown_grade and worn == _shown_worn:
		return
	_shown_grade = level
	_shown_worn = worn
	for grade in _forge_bands.size():
		_forge_bands[grade].visible = level >= grade + 2
	_forge_metal.albedo_color = Color("786459") if worn else Color("b5ffec")
	_forge_metal.emission = Color("341e18") if worn else Color("5af0cf")
