extends Node3D

enum Motion { ORBIT, APPROACH, WINDUP, LUNGE, RECOVER, LURED, STAGGER }

const WINDUP_TIME := 0.62
const LUNGE_TIME := 0.22
const LEASH := 8.5
const IDLE_GLOW := Color("#f4e8ff")
const WARNING_GLOW := Color("#ffb728")
const LURE_GLOW := Color("#fff394")
const STAGGER_GLOW := Color("#64fff6")

var _home: Vector3
var _center: Vector3
var _clear_sight: Callable
var _motion := Motion.ORBIT
var _phase := 0.0
var _remaining := 0.0
var _strike: Vector3
var _wings: Array[Node3D] = []
var _body: Node3D
var _glow: StandardMaterial3D
var _flare: MeshInstance3D


func initialize(home: Vector3, phase: float, clear_sight: Callable) -> void:
	_home = home
	_center = home
	_phase = phase
	_clear_sight = clear_sight
	position = home
	_build_model()


func stagger() -> void:
	_motion = Motion.STAGGER
	_remaining = 1.8


func is_lured() -> bool:
	return _motion == Motion.LURED


func is_winding_up() -> bool:
	return _motion == Motion.WINDUP


func tick(delta: float, rider: Vector3, lanterns: Array[Vector3], can_steal: bool) -> bool:
	_phase += delta
	_remaining = maxf(_remaining - delta, 0.0)
	var rider_target := rider + Vector3.UP * 1.12
	var lure := _nearby_lantern(lanterns)
	var stolen := false
	if _motion == Motion.STAGGER and _remaining > 0.0:
		_fly(_home + Vector3.UP * 0.8, 5.0 * delta)
	elif lure != Vector3.INF:
		_motion = Motion.LURED
		var orbit := Vector3(cos(_phase * 2.6), 0.14, sin(_phase * 2.6)) * 0.85
		_fly(lure + orbit, 3.3 * delta)
	elif _motion == Motion.WINDUP:
		if _remaining == 0.0:
			_motion = Motion.LUNGE
			_remaining = LUNGE_TIME
			_strike = rider_target
	elif _motion == Motion.LUNGE:
		_fly(_strike, 12.4 * delta)
		if _center.distance_to(rider_target) < 0.78 and _clear_sight.call(_center, rider_target):
			stolen = can_steal
			_remaining = 0.0
		if _remaining == 0.0:
			_motion = Motion.RECOVER
			_remaining = 2.25
	elif _motion == Motion.RECOVER and _remaining > 0.0:
		_fly(_home, 3.2 * delta)
	else:
		_patrol(rider_target, delta, can_steal)
	_animate(rider_target)
	return stolen


func _patrol(rider_target: Vector3, delta: float, can_steal: bool) -> void:
	var from_home := rider_target - _home
	var to_rider := rider_target - _center
	var within_leash := Vector2(from_home.x, from_home.z).length_squared() <= LEASH * LEASH
	if within_leash and absf(from_home.y) <= 2.5 and _clear_sight.call(_center, rider_target):
		if to_rider.length_squared() < 3.25 and can_steal:
			_motion = Motion.WINDUP
			_remaining = WINDUP_TIME
		else:
			_motion = Motion.APPROACH
			var drift := Vector3(cos(_phase * 2.9), 0.12, sin(_phase * 2.9)) * 0.55
			_fly(rider_target + drift, 2.8 * delta)
	else:
		_motion = Motion.ORBIT
		var orbit := Vector3(cos(_phase * 1.4), 0.16, sin(_phase * 1.4)) * 1.2
		_fly(_home + orbit, 2.9 * delta)


func _fly(target: Vector3, distance: float) -> void:
	var next := _center.move_toward(target, distance)
	if _clear_sight.call(_center, next) and _clear_sight.call(next, next + Vector3.UP * 0.25):
		_center = next


func _nearby_lantern(lanterns: Array[Vector3]) -> Vector3:
	var closest := Vector3.INF
	var best := 38.0
	for lantern in lanterns:
		var distance := _center.distance_squared_to(lantern)
		if distance < best and lantern.distance_squared_to(_home) < 112.0 and _clear_sight.call(_center, lantern):
			closest = lantern
			best = distance
	return closest


func _animate(rider: Vector3) -> void:
	var bob := 0.13 if _motion != Motion.WINDUP else 0.045
	position = _center + Vector3.UP * sin(_phase * 9.0) * bob
	var direction := rider - position
	if _motion == Motion.ORBIT or _motion == Motion.STAGGER or _motion == Motion.RECOVER:
		direction = Vector3(cos(_phase), 0, sin(_phase))
	_body.rotation.y = atan2(direction.x, direction.z)
	var flap := 24.0 if _motion != Motion.STAGGER else 14.0
	var angle := 0.26 + sin(_phase * flap) * 0.53
	_wings[0].rotation.z = angle
	_wings[1].rotation.z = -angle
	_flare.visible = _motion == Motion.WINDUP
	_flare.scale = Vector3.ONE * (0.85 + 0.25 * (1.0 - _remaining / WINDUP_TIME))
	match _motion:
		Motion.WINDUP, Motion.LUNGE:
			_glow.albedo_color = WARNING_GLOW
		Motion.LURED:
			_glow.albedo_color = LURE_GLOW
		Motion.STAGGER:
			_glow.albedo_color = STAGGER_GLOW
		_:
			_glow.albedo_color = IDLE_GLOW


func _build_model() -> void:
	_body = Node3D.new()
	add_child(_body)
	var fur := _material(Color("#2a173f"))
	var wing := _material(Color("#c9a3f8"))
	var edge := _material(Color("#34144d"))
	_glow = _material(IDLE_GLOW)
	var amber := _material(WARNING_GLOW)
	_block(_body, Vector3(0.25, 0.27, 0.49), Vector3(0, 0, -0.08), fur)
	_block(_body, Vector3(0.29, 0.26, 0.25), Vector3(0, 0.045, 0.21), wing)
	for side in [-1.0, 1.0]:
		_block(_body, Vector3(0.062, 0.067, 0.039), Vector3(side * 0.085, 0.07, 0.348), _glow)
		var antenna := _block(_body, Vector3(0.043, 0.24, 0.043), Vector3(side * 0.13, 0.24, 0.25), fur)
		antenna.rotation.z = side * -0.42
		_block(_body, Vector3(0.072, 0.072, 0.071), Vector3(side * 0.175, 0.35, 0.25), _glow)
		var pivot := Node3D.new()
		pivot.position.x = side * 0.11
		_body.add_child(pivot)
		_wings.append(pivot)
		_block(pivot, Vector3(0.56, 0.055, 0.29), Vector3(side * 0.26, 0, 0), wing)
		_block(pivot, Vector3(0.36, 0.055, 0.24), Vector3(side * 0.45, 0, -0.15), edge)
		_block(pivot, Vector3(0.20, 0.06, 0.105), Vector3(side * 0.44, 0.015, 0.04), _glow)
		_block(pivot, Vector3(0.2, 0.055, 0.20), Vector3(side * 0.24, 0, -0.27), edge)

	var ring := TorusMesh.new()
	ring.inner_radius = 0.59
	ring.outer_radius = 0.63
	ring.rings = 16
	ring.ring_segments = 4
	_flare = MeshInstance3D.new()
	_flare.mesh = ring
	_flare.material_override = amber
	_flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flare.rotation.x = PI / 2.0
	_flare.visible = false
	_body.add_child(_flare)


func _block(parent: Node3D, size: Vector3, offset: Vector3, material: Material) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	model.mesh = box
	model.material_override = material
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.position = offset
	parent.add_child(model)
	return model


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material
