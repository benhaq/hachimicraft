extends Node3D

signal won(focus: Vector3)
signal notice(message: String)

const MINT := Color("7cfbe2")
const GOLD := Color("ffd076")
const CORAL := Color("ff826c")
const ICE := Color("a6d9ff")
const NIGHT := Color("323245")
const WOOD := Color("784c3d")
const CLOTH := Color("efe1b8")

const FLIGHT_STEPS := [6.0, 11.5, 17.0, 23.0]
const FLIGHT_LANES := [-1.7, 1.65, -1.6, 0.8]
const FLIGHT_SPEED := 5.2
const FLIGHT_WIDTH := 1.15
const TAILWIND_SECONDS := 4.5
const TIDE_LOW_SECONDS := 8.0
const TIDE_PERIOD := 15.0
const TIDE_WIDTH := 2.65
const COLD_LIMIT := 3.9
const SHELTER_RADIUS := 2.35
const WAGON_REACH := 4.6
const WAGON_SPEED := 3.0
const WAGON_SIGNAL_STAGE := 4

var supply_credit := 0

var _region := ""
var _world: Node3D
var _start := Vector3.ZERO
var _finish := Vector3.ZERO
var _finished := false
var _running := false
var _stage := 0
var _clock := 0.0
var _reset_flight := false
var _points: Array[Vector3] = []
var _markers: Array[Node3D] = []
var _grounds: Dictionary[Vector2i, bool] = {}
var _lanterns: Dictionary[Vector3i, Vector3] = {}
var _materials: Dictionary[Color, StandardMaterial3D] = {}

var _flight_forward := Vector3.FORWARD
var _flight_right := Vector3.RIGHT
var _flight_lane := 0.0
var _frost_checkpoint := 0
var _tide_entered := false
var _tide_midway := false
var _tide_water: Array[MeshInstance3D] = []
var _tide_material: StandardMaterial3D
var _tide_color := Color.TRANSPARENT

var _wagon: Node3D
var _wagon_wheels: Array[Node3D] = []
var _wagon_gate: Node3D
var _wagon_signal := Vector3.ZERO
var _wagon_signaled := false


func setup(region_id: String, world: Node3D) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_region = region_id
	_world = world
	_start = Vector3.ZERO
	_finish = Vector3.ZERO
	_finished = false
	_running = false
	_stage = 0
	_clock = 0.0
	supply_credit = 0
	_reset_flight = false
	_points.clear()
	_markers.clear()
	_grounds.clear()
	_lanterns.clear()
	_flight_lane = 0.0
	_frost_checkpoint = 0
	_tide_entered = false
	_tide_midway = false
	_tide_water.clear()
	_tide_color = Color.TRANSPARENT
	_wagon = null
	_wagon_wheels.clear()
	_wagon_gate = null
	_wagon_signaled = false

	match _region:
		"gorge": _setup_gorge()
		"reed": _setup_reed()
		"tide": _setup_tide()
		"frost": _setup_frost()
		"caravan": _setup_caravan()


func tick(delta: float, player) -> void:
	if _finished:
		return
	match _region:
		"gorge": _fly(delta, player)
		"reed": _run_reeds(delta, player.global_position)
		"tide": _cross_tide(delta, player)
		"frost": _weather_snow(delta, player)
		"caravan": _escort(delta, player.global_position)


func interact(player) -> bool:
	if _finished or _running or _region not in ["gorge", "reed", "caravan"]:
		return false
	if not _near(player.global_position, _start, 2.6):
		return false
	_running = true
	match _region:
		"gorge":
			player.rotation.y = atan2(-_flight_forward.x, -_flight_forward.z)
			player.camera.rotation.x = 0.0
			_move_player(player, _start)
			_say("Lift rising. Steer through the bright rings.")
		"reed":
			_clock = TAILWIND_SECONDS
			_say("Tailwind caught. Take either marked lane.")
		"caravan":
			_stage = 1
			_say("The wagon follows the road while you stay close.")
	return true


func block_mined(cell: Vector3i, _kind: String) -> void:
	_lanterns.erase(cell)


func block_placed(cell: Vector3i) -> void:
	var center := Vector3(cell) + Vector3(0.5, 0.5, 0.5)
	match _region:
		"reed":
			_refresh_tailwind()
		"frost":
			_lanterns[cell] = center
		"caravan":
			if _stage == WAGON_SIGNAL_STAGE and not _wagon_signaled and _near(center, _wagon_signal, 2.5):
				_wagon_signaled = true
				_wagon_gate.hide()
				_say("The watch saw your lantern. The road is open.")


func bridge_cast() -> void:
	if _region == "reed":
		_refresh_tailwind()


func speed() -> float:
	return 1.25 if _region == "reed" and _running else 1.0


func key(event: InputEventKey) -> bool:
	if _region != "gorge" or not _running or not event.pressed or event.echo:
		return false
	if event.physical_keycode == KEY_R or event.keycode == KEY_R:
		_reset_flight = true
		return true
	return false


func objective() -> String:
	if _finished:
		return ""
	match _region:
		"gorge":
			if _running:
				return GameLocale.text("Steer through lift ring %d/%d · A/D or arrows · R to restart") % [_stage + 1, FLIGHT_STEPS.size()]
			return GameLocale.text("Windlift · Press G at the launch platform")
		"reed":
			if not _running:
				return GameLocale.text("Tailwind run · Press G at the sail to start")
			var seconds := "%.1f" % _clock
			if _stage == 0:
				return GameLocale.text("Tailwind %ss · Pass through either marked lane") % seconds
			return GameLocale.text("Tailwind %ss · Reach the receiving sail · RMB or Q refreshes") % seconds
		"tide":
			if not _running:
				return GameLocale.text("Tide crossing · Approach the first buoy")
			if _clock < TIDE_LOW_SECONDS:
				return GameLocale.text("Low tide · Cross strip %d/2 · %ds before flood") % [_stage + 1, ceili(TIDE_LOW_SECONDS - _clock)]
			return GameLocale.text("High tide · Wait on the bank · %ds to cross") % ceili(TIDE_PERIOD - _clock)
		"frost":
			if not _running:
				return GameLocale.text("Frost traverse · Begin under the first shelter")
			return GameLocale.text("Warmth %d%% · Use shelters or placed lanterns · Reach the summit") % roundi(100.0 * (1.0 - _clock / COLD_LIMIT))
		"caravan":
			if not _running:
				return GameLocale.text("Wagon escort · Press G beside the wagon")
			if _stage == WAGON_SIGNAL_STAGE and not _wagon_signaled:
				return GameLocale.text("Wagon halted · Place an RMB lantern beside the orange signal")
			return GameLocale.text("Wagon escort · Stay beside the wagon until it reaches the depot")
	return ""


func targets() -> Array[Vector3]:
	var sites: Array[Vector3] = []
	if _finished:
		return sites
	match _region:
		"gorge":
			sites.append(_points[_stage] if _running else _start)
		"reed":
			if not _running:
				sites.append(_start)
			elif _stage == 0:
				sites.append_array(_points)
			else:
				sites.append(_finish)
		"tide":
			sites.append(_points[_stage + 1] if _running else _start)
		"frost":
			if not _running:
				sites.append(_start)
			elif _frost_checkpoint < _points.size() - 1:
				sites.append(_points[_frost_checkpoint + 1])
			else:
				sites.append(_finish)
		"caravan":
			sites.append(_wagon_signal if _stage == WAGON_SIGNAL_STAGE and not _wagon_signaled else _wagon.position)
	return sites


func reserves(cell: Vector3i) -> bool:
	return cell.y == 3 and _grounds.has(Vector2i(cell.x, cell.z))


func _setup_gorge() -> void:
	_start = _ground(Vector2i(-14, 9), 1)
	_finish = _ground(Vector2i(3, -7), 1)
	_flight_forward = (_finish - _start).normalized()
	_flight_right = _flight_forward.cross(Vector3.UP)
	_flag(_start, MINT)
	var deck := _at(_start)
	_box(deck, Vector3(2.9, 0.10, 2.6), Vector3(0, 0.03, 0), NIGHT)
	for side: float in [-1.0, 1.0]:
		_box(deck, Vector3(0.12, 0.06, 2.6), Vector3(side * 1.1, 0.12, 0), MINT)
	for i in FLIGHT_STEPS.size():
		var height := 4.2 + sin(float(i) * 0.65) * 0.35
		var center := _start + _flight_forward * float(FLIGHT_STEPS[i]) + _flight_right * float(FLIGHT_LANES[i])
		center.y += height + 1.1
		_points.append(center)
		var hoop := _at(center)
		hoop.rotation.y = atan2(-_flight_forward.x, -_flight_forward.z)
		var rim := _ring(hoop, 1.50, 0.19, Vector3.ZERO, MINT if i == 0 else GOLD)
		_markers.append(rim)
		_ring(hoop, 1.77, 0.09, Vector3.ZERO, NIGHT)
		for side: float in [-1.0, 1.0]:
			_box(hoop, Vector3(0.25, 0.88, 0.16), Vector3(side * 1.91, 0, 0), CORAL)
			_box(hoop, Vector3(0.74, 0.08, 0.15), Vector3(side * 2.18, -0.46, 0), CORAL)


func _fly(delta: float, player) -> void:
	if not _running:
		return
	if _reset_flight:
		_retry_lift(player, "Lift reset. Press G to launch again.")
		return

	var before := _clock
	_clock += FLIGHT_SPEED * delta
	var steer := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
	steer -= float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var before_lane := _flight_lane
	_flight_lane = clampf(_flight_lane + steer * 4.15 * delta, -3.8, 3.8)
	while _stage < FLIGHT_STEPS.size() and _clock >= float(FLIGHT_STEPS[_stage]):
		var crossing := inverse_lerp(before, _clock, float(FLIGHT_STEPS[_stage]))
		if absf(lerpf(before_lane, _flight_lane, crossing) - float(FLIGHT_LANES[_stage])) > FLIGHT_WIDTH:
			_retry_lift(player, "Ring missed. Press G to try the lift again.")
			return
		_markers[_stage].hide()
		_stage += 1
		if _stage == FLIGHT_STEPS.size():
			_move_player(player, _finish)
			_win(_points.back())
			return
		_markers[_stage].material_override = _paint(MINT)

	var rise := 4.2 * smoothstep(0.0, 4.5, _clock)
	var point := _start + _flight_forward * _clock + _flight_right * _flight_lane
	point.y += rise + sin(_clock * 0.09) * 0.3
	_move_player(player, point)


func _retry_lift(player, message: String) -> void:
	_reset_flight = false
	_running = false
	_stage = 0
	_clock = 0.0
	_flight_lane = 0.0
	for i in _markers.size():
		_markers[i].show()
		_markers[i].material_override = _paint(MINT if i == 0 else GOLD)
	_move_player(player, _start)
	player.rotation.y = atan2(-_flight_forward.x, -_flight_forward.z)
	player.camera.rotation.x = 0.0
	_say(message)


func _setup_reed() -> void:
	_start = _ground(Vector2i(-20, 9), 1)
	_finish = _ground(Vector2i(-2, 7), 1)
	_points = [_ground(Vector2i(-13, 7), 1), _ground(Vector2i(-13, 10), 1)]
	_sail(_start, MINT)
	_sail(_finish, CLOTH)
	_markers.append(_lane(_points[0], MINT))
	_markers.append(_lane(_points[1], GOLD))
	for plot: Vector2i in [Vector2i(-17, 8), Vector2i(-16, 10), Vector2i(-10, 8), Vector2i(-7, 7)]:
		var point := _ground(plot)
		var post := _at(point)
		_box(post, Vector3(0.22, 0.36, 0.22), Vector3(0, 0.16, 0), CLOTH)


func _run_reeds(delta: float, position: Vector3) -> void:
	if not _running:
		return
	_clock = maxf(0.0, _clock - delta)
	if _clock == 0.0:
		_running = false
		_stage = 0
		_markers[0].show()
		_markers[1].show()
		_say("The wind dropped. Return to the first sail to retry.")
		return
	if _stage == 0:
		for point in _points:
			if _near(position, point, 1.55):
				_stage = 1
				_markers[0].hide()
				_markers[1].hide()
				_say("Lane marked. Carry the wind to the receiving sail.")
				break
	elif _near(position, _finish, 1.85):
		_win(_finish)


func _refresh_tailwind() -> void:
	if _running:
		_clock = TAILWIND_SECONDS
		_say("Tailwind refreshed.")


func _setup_tide() -> void:
	_points = [
		_ground(Vector2i(9, 11), 1), _ground(Vector2i(3, 11), 1), _ground(Vector2i(-3, 11), 1),
	]
	_start = _points[0]
	_finish = _points.back()

	_tide_material = StandardMaterial3D.new()
	_tide_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tide_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 2:
		var a := _points[i]
		var b := _points[i + 1]
		var distance := a.distance_to(b)
		var middle := _at(a.lerp(b, 0.5))
		middle.rotation.y = atan2(-(b.z - a.z), b.x - a.x)
		for strip in 4:
			var offset := (float(strip) - 1.5) * (distance - 1.1) / 4.0
			_box(middle, Vector3((distance - 1.55) / 4.0, 0.04, TIDE_WIDTH), Vector3(offset, 0.025, 0), NIGHT)
			var water := _box(middle, Vector3((distance - 1.15) / 4.0, 0.05, TIDE_WIDTH), Vector3(offset, 0.06, 0), MINT)
			water.material_override = _tide_material
			_tide_water.append(water)
		for edge: float in [-1.0, 1.0]:
			_box(middle, Vector3(distance - 1.2, 0.09, 0.08), Vector3(0, 0.12, edge * TIDE_WIDTH * 0.5), GOLD)
		_reserve_line(a, b, 1.2)
	for point in _points:
		var buoy := _at(point + Vector3(0.0, 0.0, -0.9))
		_box(buoy, Vector3(0.31, 1.65, 0.31), Vector3(0, 0.79, 0), NIGHT)
		_box(buoy, Vector3(0.61, 0.34, 0.61), Vector3(0, 1.63, 0), GOLD)
		var lamp := _box(buoy, Vector3(0.38, 0.34, 0.38), Vector3(0, 1.95, 0), MINT)
		lamp.material_override = _tide_material
	_update_flood()


func _cross_tide(delta: float, player) -> void:
	var position: Vector3 = player.global_position
	if not _running:
		_running = _near(position, _start, 1.3)
		if _running:
			_say("Cross the glowing strips at low tide. Rest beside each buoy.")
		return
	_clock = fposmod(_clock + delta, TIDE_PERIOD)
	_update_flood()

	var bank := _points[_stage]
	var next := _points[_stage + 1]
	var direction := next - bank
	var progress := (position - bank).dot(direction) / direction.length_squared()
	var projection := bank + progress * direction
	var on_strip := _flat_gap(position, projection) < TIDE_WIDTH * 0.5 and absf(position.y - bank.y) < 2.0
	if _near(position, bank, 1.25):
		_tide_entered = true
	if not _tide_entered:
		return
	if on_strip and progress > 0.16 and progress < 0.84:
		if _clock >= TIDE_LOW_SECONDS:
			_move_player(player, bank)
			_tide_midway = false
			_say("High water washed you back to the last buoy.")
			return
		if progress > 0.45:
			_tide_midway = true
	if not on_strip and not _near(position, next, 1.25):
		_tide_midway = false
	if _tide_midway and _near(position, next, 1.25):
		_stage += 1
		_tide_midway = false
		if _stage == _points.size() - 1:
			_win(_finish)


func _update_flood() -> void:
	var high := _clock >= TIDE_LOW_SECONDS
	var warning := _clock >= TIDE_LOW_SECONDS - 1.7 and not high
	var tint := Color(0.24, 0.57, 0.96, 0.82) if high else (Color(1.0, 0.48, 0.22, 0.74) if warning else Color(0.31, 1.0, 0.88, 0.58))
	if tint != _tide_color:
		_tide_color = tint
		_tide_material.albedo_color = tint
		for water in _tide_water:
			var shape := water.mesh as BoxMesh
			shape.size.y = 1.1 if high else 0.05
	for water in _tide_water:
		var swell := 0.61 + 0.07 * sin(_clock * 5.5 + water.position.x)
		water.position.y = swell if high else 0.06


func _setup_frost() -> void:
	_points = [
		_ground(Vector2i(0, 12), 1), _ground(Vector2i(5, 2), 1),
		_ground(Vector2i(5, -8), 1), _ground(Vector2i(0, -19), 1),
	]
	_start = _points[0]
	_finish = _ground(Vector2i(0, -27), 1)
	for point in _points:
		_shelter(point)
	_flag(_finish, MINT)
	var crown := _at(_finish)
	_ring(crown, 1.6, 0.16, Vector3(0, 1.9, 0), ICE)
	for plot: Vector2i in [Vector2i(1, 7), Vector2i(5, -3), Vector2i(4, -13), Vector2i(0, -23)]:
		_flag(_ground(plot), ICE, 0.58)


func _weather_snow(delta: float, player) -> void:
	var position: Vector3 = player.global_position
	if not _running:
		_running = _near(position, _start, SHELTER_RADIUS)
		if _running:
			_say("Warm up under roofs or place a lantern on the way.")
		return
	var warm := false
	for i in _points.size():
		var shelter := _points[i]
		if _near(position, shelter, SHELTER_RADIUS):
			if i > _frost_checkpoint:
				_frost_checkpoint = i
				_say("Shelter reached. Your warmth is returning.")
			warm = true
			break
	if not warm:
		for lamp in _lanterns.values():
			if _near(position, lamp, 3.6):
				warm = true
				break
	var cold_rate := 1.15 if position.z < -13.5 else 1.0
	_clock = clampf(_clock + delta * (-3.0 if warm else cold_rate), 0.0, COLD_LIMIT)
	if _clock >= COLD_LIMIT:
		_move_player(player, _points[_frost_checkpoint])
		_clock = 0.0
		_say("You fell back to the last shelter to warm up.")
	elif _near(position, _finish, 1.8):
		_win(_finish)


func _setup_caravan() -> void:
	_points = [
		_ground(Vector2i(-11, 12), 1), _ground(Vector2i(-11, 11), 1), _ground(Vector2i(0, 6), 1),
		_ground(Vector2i(10, 6), 1), _ground(Vector2i(13, 6), 1), _ground(Vector2i(18, 3), 1),
		_ground(Vector2i(24, 0), 1),
	]
	_start = _points[0]
	_finish = _points.back()
	_wagon_signal = _ground(Vector2i(10, 5), 1)
	for i in range(_points.size() - 1):
		_reserve_line(_points[i], _points[i + 1], 1.3)

	_wagon = _at(_start)
	_box(_wagon, Vector3(1.68, 0.34, 2.28), Vector3(0, 0.62, 0), WOOD)
	_box(_wagon, Vector3(1.81, 0.18, 2.36), Vector3(0, 0.81, 0), GOLD)
	_box(_wagon, Vector3(1.42, 0.63, 1.96), Vector3(0, 1.08, 0), CLOTH)
	_box(_wagon, Vector3(1.11, 0.37, 1.96), Vector3(0, 1.57, 0), CLOTH)
	_box(_wagon, Vector3(0.69, 0.18, 2.04), Vector3(0, 1.85, 0), GOLD)
	for side: float in [-1.0, 1.0]:
		_box(_wagon, Vector3(0.08, 0.69, 0.12), Vector3(side * 0.71, 1.12, 0), WOOD)
		_box(_wagon, Vector3(0.09, 0.18, 1.0), Vector3(side * 0.55, 0.67, -1.59), WOOD)
		_box(_wagon, Vector3(0.22, 0.32, 0.23), Vector3(side * 0.60, 1.17, 1.10), GOLD)
		for z: float in [-0.76, 0.76]:
			var wheel := Node3D.new()
			wheel.position = Vector3(side * 0.92, 0.43, z)
			_wagon.add_child(wheel)
			_wagon_wheels.append(wheel)
			var tire := _ring(wheel, 0.46, 0.115, Vector3.ZERO, NIGHT)
			tire.rotation = Vector3(0, 0, PI * 0.5)
			_box(wheel, Vector3(0.17, 0.75, 0.075), Vector3.ZERO, WOOD)
			_box(wheel, Vector3(0.17, 0.075, 0.75), Vector3.ZERO, WOOD)
	_wagon_gate = _flag(_wagon_signal, CORAL)
	_box(_wagon_gate, Vector3(1.0, 0.05, 1.0), Vector3(0, 0.025, 0), GOLD)
	var barrier := _at(_points[WAGON_SIGNAL_STAGE - 1] + Vector3.RIGHT * 2.0)
	barrier.reparent(_wagon_gate)
	for side: float in [-1.0, 1.0]:
		_box(barrier, Vector3(0.25, 1.55, 0.27), Vector3(0, 0.76, side * 1.22), WOOD)
	_box(barrier, Vector3(0.26, 0.22, 2.67), Vector3(0, 1.13, 0), WOOD)
	for offset: float in [-0.86, 0.0, 0.86]:
		_box(barrier, Vector3(0.295, 0.25, 0.225), Vector3(0, 1.13, offset), CORAL)
	_sail(_finish, MINT)


func _escort(delta: float, player_position: Vector3) -> void:
	if not _running or (_stage == WAGON_SIGNAL_STAGE and not _wagon_signaled) or not _near(player_position, _wagon.position, WAGON_REACH):
		return
	if _stage >= _points.size():
		return
	var target := _points[_stage]
	var forward := (target - _wagon.position).normalized()
	var yaw := atan2(-forward.x, -forward.z)
	_wagon.rotation.y = lerp_angle(_wagon.rotation.y, yaw, minf(delta * 8.0, 1.0))
	var step := minf(WAGON_SPEED * delta, _wagon.position.distance_to(target))
	_wagon.position += forward * step
	for wheel in _wagon_wheels:
		wheel.rotate_x(-step / 0.43)
	if _wagon.position.distance_squared_to(target) > 0.0001:
		return
	_stage += 1
	if _stage == _points.size():
		_win(_finish)
	elif _stage == WAGON_SIGNAL_STAGE and not _wagon_signaled:
		_say("The wagon needs a light signal. Place a lantern beside the orange marker.")


func _ground(plot: Vector2i, radius := 0) -> Vector3:
	var point: Vector3 = _world.mission_position(plot)
	if not point.is_finite():
		push_error("No traversal ground in %s at %s" % [_region, plot])
		return Vector3(plot.x + 0.5, 4.0, plot.y + 0.5)
	var tile := Vector2i(floori(point.x), floori(point.z))
	for x in range(-radius, radius + 1):
		for z in range(-radius, radius + 1):
			_grounds[tile + Vector2i(x, z)] = true
	return point


func _reserve_line(start: Vector3, finish: Vector3, radius: float) -> void:
	var low := Vector2(start.x, start.z)
	var high := Vector2(finish.x, finish.z)
	for x in range(floori(minf(low.x, high.x) - radius), ceili(maxf(low.x, high.x) + radius)):
		for z in range(floori(minf(low.y, high.y) - radius), ceili(maxf(low.y, high.y) + radius)):
			var center := Vector2(x + 0.5, z + 0.5)
			var closest := Geometry2D.get_closest_point_to_segment(center, low, high)
			if center.distance_to(closest) <= radius:
				_grounds[Vector2i(x, z)] = true


func _near(position: Vector3, target: Vector3, radius: float) -> bool:
	return absf(position.y - target.y) < 1.9 and _flat_gap(position, target) < radius


func _flat_gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _move_player(player, point: Vector3) -> void:
	player.global_position = point + Vector3.UP * 0.04
	player.velocity = Vector3.ZERO


func _say(message: String) -> void:
	notice.emit(GameLocale.text(message))


func _win(focus: Vector3) -> void:
	_finished = true
	_running = false
	won.emit(focus)


func _at(point: Vector3) -> Node3D:
	var marker := Node3D.new()
	add_child(marker)
	marker.position = point
	return marker


func _paint(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color
		_materials[color] = material
	return _materials[color]


func _mesh(parent: Node3D, mesh: PrimitiveMesh, offset: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = offset
	instance.material_override = _paint(color)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _box(parent: Node3D, size: Vector3, offset: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent, mesh, offset, color)


func _ring(parent: Node3D, radius: float, thickness: float, offset: Vector3, color: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius
	mesh.rings = 20
	mesh.ring_segments = 8
	var band := _mesh(parent, mesh, offset, color)
	band.rotation.x = PI * 0.5
	return band


func _flag(point: Vector3, color: Color, scale_factor := 1.0) -> Node3D:
	var marker := _at(point)
	marker.scale = Vector3.ONE * scale_factor
	_box(marker, Vector3(0.19, 2.05, 0.19), Vector3(0, 1.02, 0), NIGHT)
	var pennant := _box(marker, Vector3(0.60, 0.60, 0.16), Vector3(0, 1.9, 0), color)
	pennant.rotation.z = PI * 0.25
	return marker


func _sail(point: Vector3, color: Color) -> void:
	var marker := _at(point + Vector3(0, 0, -0.65))
	_box(marker, Vector3(0.21, 3.2, 0.21), Vector3(0, 1.59, 0), NIGHT)
	var sail := _box(marker, Vector3(1.48, 1.27, 0.12), Vector3(0.67, 2.33, 0), color)
	sail.rotation.z = -0.18
	_box(sail, Vector3(1.03, 0.10, 0.04), Vector3(0, 0.32, 0.07), NIGHT)
	_box(sail, Vector3(0.76, 0.10, 0.04), Vector3(-0.13, 0.09, 0.07), NIGHT)


func _lane(point: Vector3, color: Color) -> Node3D:
	var lane := _at(point)
	_ring(lane, 1.53, 0.13, Vector3(0, 1.5, 0), color).rotate_y(PI * 0.5)
	for side: float in [-1.0, 1.0]:
		_box(lane, Vector3(0.16, 0.92, 0.16), Vector3(0, 0.46, side * 1.43), NIGHT)
	return lane


func _shelter(point: Vector3) -> void:
	var hut := _at(point)
	for x: float in [-1.22, 1.22]:
		for z: float in [-0.83, 0.83]:
			_box(hut, Vector3(0.20, 2.26, 0.20), Vector3(x, 1.13, z), WOOD)
		var roof := _box(hut, Vector3(1.61, 0.20, 2.08), Vector3(x * 0.55, 2.55, 0), ICE)
		roof.rotation.z = -signf(x) * 0.36
	_box(hut, Vector3(2.54, 0.12, 2.0), Vector3(0, 0.05, 0), NIGHT)
	_box(hut, Vector3(1.6, 0.23, 0.15), Vector3(0, 2.21, 0.96), GOLD)
	_box(hut, Vector3(0.25, 0.34, 0.24), Vector3(0, 1.94, 0.94), GOLD)
