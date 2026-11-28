extends Node3D

signal done
signal notice(copy: String)

const Atlas = preload("res://atlas.gd")
const FONT = preload("res://assets/Barlow-SemiBold.ttf")
const REACH := 2.0
const PULSE_INTERVAL := 2.8
const PULSE_WINDOW := 1.25

# An objective's point order describes the sequence for walk, relay, carry, and jump.
const TRIALS := {
	"vale": [
		["collect", "Gather the keeper’s wick bundles", [Vector2i(0, 10), Vector2i(0, 5), Vector2i(3, 0)]],
		["walk", "Walk the pilgrims’ approach in order", [Vector2i(0, 1), Vector2i(0, -3), Vector2i(0, -8)]],
		["hold", "Stand in the shrine’s circle to offer the wicks", [Vector2i(0, -10)]],
	],
	"gorge": [
		["walk", "Follow the bridgewrights’ survey marks", [Vector2i(-14, 13), Vector2i(-14, 8), Vector2i(-11, 3)]],
		["lantern", "Place an RMB lantern beside the watchpost", [Vector2i(-8, -3)]],
		["bridge", "Aim at the first socket and awaken it with Q", [Vector2i(-6, -4)]],
	],
	"ember": [
		["collect", "Recover the firewatch’s scattered flint", [Vector2i(-9, 10), Vector2i(-5, 10), Vector2i(0, 10)]],
		["relay", "Link the stair beacons before the sparks cool", [Vector2i(2, 8), Vector2i(2, 3), Vector2i(8, 3)], 17.0],
		["hold", "Stand at the signal platform to bank the flame", [Vector2i(16, -6)]],
	],
	"glass": [
		["walk", "Trace the reflected footsteps across the west rim", [Vector2i(0, 13), Vector2i(-7, 10), Vector2i(-14, 9), Vector2i(-18, 7)]],
		["pulse", "Turn the mirror with G when it flashes white", [Vector2i(-18, 3)]],
		["lantern", "Place an RMB lantern beside the rim’s reflector", [Vector2i(-18, -4)]],
	],
	"orchard": [
		["collect", "Gather fallen grafts from the tree rows", [Vector2i(-8, 8), Vector2i(-12, 5), Vector2i(-12, 0)]],
		["carry", "Take a graft with G and carry it to the trellis", [Vector2i(-12, 0), Vector2i(-6, -1), Vector2i(0, -1)]],
		["hold", "Stand beside the rootstock to tend the graft", [Vector2i(0, -5)]],
	],
	"reed": [
		["walk", "Follow the reed sails to the signal fork", [Vector2i(-20, 9), Vector2i(-14, 8), Vector2i(-11, 9), Vector2i(-10, 15)]],
		["relay", "Turn all three vanes before the wind shifts", [Vector2i(-9, 16), Vector2i(-10, 11), Vector2i(-5, 7)], 19.0],
		["bridge", "Aim at the causeway socket and awaken it with Q", [Vector2i(0, 7)]],
	],
	"tide": [
		["pulse", "Sound the tide gauge with G on its white flash", [Vector2i(7, 12)]],
		["relay", "Sound the three coast signals before the tide turns", [Vector2i(2, 12), Vector2i(-4, 12), Vector2i(-10, 12)], 18.0],
		["lantern", "Place an RMB lantern beside the pilot station", [Vector2i(-16, 12)]],
	],
	"frost": [
		["walk", "Follow the ice-cutters’ tracks along the shelf", [Vector2i(0, 12), Vector2i(0, 7), Vector2i(5, 3)]],
		["jump", "Jump over the frost markers in order", [Vector2i(5, 0), Vector2i(5, -4), Vector2i(5, -8)]],
		["hold", "Stand by the survey cairn to clear the snow", [Vector2i(5, -12)]],
	],
	"bell": [
		["collect", "Find the bellmaker’s bronze pieces", [Vector2i(-3, 9), Vector2i(-2, 4), Vector2i(0, 0)]],
		["pulse", "Strike the test bell with G on its white flash", [Vector2i(-5, 0)]],
		["relay", "Ring the three echo stations before the sound fades", [Vector2i(-8, 0), Vector2i(-3, 0), Vector2i(3, 0)], 17.0],
	],
	"kiln": [
		["collect", "Gather firing notes along the potters’ road", [Vector2i(16, 9), Vector2i(12, 6), Vector2i(7, 6)]],
		["lantern", "Place an RMB lantern beside the kiln to light it", [Vector2i(4, 6)]],
		["hold", "Stand on the draft plate to warm the flue", [Vector2i(0, 6)]],
	],
	"caravan": [
		["walk", "Follow the courier’s route to the market", [Vector2i(-11, 13), Vector2i(-9, 10), Vector2i(-5, 8), Vector2i(0, 6)]],
		["carry", "Load the crate with G and deliver it at each stall", [Vector2i(0, 6), Vector2i(5, 6), Vector2i(10, 6)]],
		["relay", "Stamp the dispatch seals before the courier leaves", [Vector2i(13, 6), Vector2i(17, 4), Vector2i(22, 1)], 16.0],
	],
	"star": [
		["collect", "Gather lens shards from both observatory walks", [Vector2i(-7, 4), Vector2i(7, 4), Vector2i(0, 0)]],
		["pulse", "Align the lens with G when its light flashes white", [Vector2i(0, -6)]],
		["bridge", "Aim at the Crown’s socket and awaken it with Q", [Vector2i(0, -9)]],
	],
}

var active := false
var completed := false
var _world: Node3D
var _chapter: Array = []
var _index := 0
var _cursor := 0
var _age := 0.0
var _elapsed := 0.0
var _timer := 0.0
var _hold := 0.0
var _last_position := Vector3.INF
var _check_bridge := false
var _visited: Dictionary[int, bool] = {}
var _markers: Array[Node3D] = []
var _points: Array[Vector3] = []
var _landings: Array[Array] = []
var _tint := Color.WHITE
var _pedestal := StandardMaterial3D.new()
var _glow := StandardMaterial3D.new()
var _radiant := StandardMaterial3D.new()


func setup(world: Node3D, map_id: String) -> void:
	_clear_markers()
	_world = world
	active = false
	completed = false
	_index = 0
	_chapter = TRIALS.get(map_id, TRIALS.vale)
	_tint = Atlas.entry(map_id).color
	_landings.clear()
	for step: Array in _chapter:
		var sites: Array[Vector3] = []
		for plot: Vector2i in step[2]:
			var point: Vector3 = world.mission_position(plot)
			assert(point.is_finite(), "Mission tile missing in %s: %s" % [map_id, plot])
			sites.append(point)
		_landings.append(sites)
	_pedestal.albedo_color = Color("#5e506b").lerp(_tint, 0.25)
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = _tint
	_radiant.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_radiant.albedo_color = Color("#fff8df")


func start() -> void:
	if active or completed or _chapter.is_empty():
		return
	active = true
	_load_step()


func complete_count() -> int:
	return _index


func restore_checkpoint() -> void:
	if active:
		_load_step()


func objective() -> String:
	if not active:
		return ""
	var step: Array = _chapter[_index]
	var suffix := ""
	match _mode():
		"collect":
			suffix = " · G · %d/%d" % [_visited.size(), _points.size()]
		"walk", "jump":
			suffix = " · %d/%d" % [_cursor, _points.size()]
		"relay":
			suffix = " · G · %d/%d" % [_cursor, _points.size()]
			if _timer > 0.0:
				suffix += GameLocale.text(" · %ds") % ceili(_timer)
		"hold":
			suffix = " · %d%%" % roundi(_hold * 50.0)
		"carry":
			suffix = " · G · %d/%d" % [_cursor, _points.size()]
	return "%d/%d · %s%s" % [_index + 1, _chapter.size(), GameLocale.text(step[1]), suffix]


func targets() -> Array[Vector3]:
	var result: Array[Vector3] = []
	if not active:
		return result
	if _mode() == "collect":
		for index in _points.size():
			if not _visited.has(index):
				result.append(_points[index] + Vector3.UP * 0.6)
	else:
		result.append(_points[_cursor] + Vector3.UP * 0.6)
	return result


func reserved_cell(cell: Vector3i) -> bool:
	if completed or cell.y < 3 or cell.y > 6:
		return false
	for index in range(_index, _landings.size()):
		for point: Vector3 in _landings[index]:
			if floori(point.x) == cell.x and floori(point.z) == cell.z:
				return true
	return false


func interact(player_pos: Vector3) -> bool:
	if not active:
		return false
	var mode := _mode()
	if mode == "collect":
		var nearest := -1
		var distance := REACH * REACH
		for index in _points.size():
			var separation := player_pos.distance_squared_to(_points[index])
			if not _visited.has(index) and separation <= distance:
				nearest = index
				distance = separation
		if nearest < 0:
			return false
		_visited[nearest] = true
		if _visited.size() == _points.size():
			_advance()
		else:
			_refresh_markers()
		return true
	if mode not in ["carry", "relay", "pulse"] or not _near(player_pos, REACH):
		return false
	if mode == "pulse" and not _flashing():
		notice.emit("Wait for the marker to flash white.")
		return true
	if mode == "relay" and _cursor == 0:
		_timer = _chapter[_index][3]
	_step_forward()
	return true


func tick(delta: float, pos: Vector3) -> void:
	if not active:
		return
	_last_position = pos
	_elapsed += delta
	_age += delta
	var mode := _mode()
	if _timer > 0.0:
		_timer = maxf(0.0, _timer - delta)
		if is_zero_approx(_timer):
			notice.emit("Time expired. Return to the first marker to try again.")
			_load_step()
			return
	if mode == "walk" and _near(pos, 1.22) and absf(pos.y - _points[_cursor].y) < 0.72:
		_step_forward()
	elif mode == "bridge" and _check_bridge:
		_check_bridge = false
		_refresh_bridge_status()
	elif mode == "hold":
		var standing := _near(pos, 1.32) and absf(pos.y - _points[_cursor].y) <= 0.45
		_hold = minf(_hold + delta, 2.0) if standing else 0.0
		if _hold >= 2.0:
			_step_forward()
	elif mode == "jump" and _near(pos, 1.35):
		var lift := pos.y - _points[_cursor].y
		if lift >= 0.48 and lift <= 2.5:
			_step_forward()
	if not active:
		return
	for index in _markers.size():
		var marker := _markers[index]
		var jewel: MeshInstance3D = marker.get_node("Jewel")
		jewel.rotation.y = _age * 0.82
		jewel.position.y = 0.77 + sin(_age * 3.25 + index) * 0.10
		jewel.material_override = _radiant if _flashing() and _mode() == "pulse" else _glow
		if _mode() == "hold":
			jewel.scale = Vector3.ONE * (1.0 + _hold * 0.30)
		elif _mode() == "jump":
			jewel.position.y += 0.48


func event(kind: String, source := Vector3.INF) -> void:
	if not active or kind != _mode():
		return
	if kind == "bridge":
		# The designated span may already be awake when the assignment begins.
		_refresh_bridge_status()
	elif kind == "lantern":
		var position := source if source.is_finite() else _last_position
		if _near(position, 3.5):
			_step_forward()
		else:
			notice.emit("Place the lantern within three blocks of the marked station.")


func _load_step() -> void:
	_clear_markers()
	_cursor = 0
	_visited.clear()
	_elapsed = 0.0
	_timer = 0.0
	_hold = 0.0
	_last_position = Vector3.INF
	_points.assign(_landings[_index])
	_check_bridge = _mode() == "bridge"
	for point in _points:
		_build_marker(point)
	_refresh_markers()


func _refresh_bridge_status() -> void:
	if not is_instance_valid(_world):
		return
	for marker: Dictionary in _world.bridge_markers():
		if not marker.active:
			continue
		var target := _points[_cursor]
		if target.distance_to(marker.start) <= 2.0 or target.distance_to(marker.end) <= 2.0:
			_step_forward()
			return


func _step_forward() -> void:
	_cursor += 1
	if _cursor >= _points.size():
		_advance()
	else:
		_refresh_markers()


func _advance() -> void:
	_index += 1
	if _index >= _chapter.size():
		active = false
		completed = true
		_clear_markers()
		done.emit()
	else:
		_load_step()


func _mode() -> String:
	return _chapter[_index][0]


func _near(player_pos: Vector3, radius: float) -> bool:
	var delta := player_pos - _points[_cursor]
	return absf(delta.y) <= 2.55 and Vector2(delta.x, delta.z).length_squared() <= radius * radius


func _flashing() -> bool:
	return fposmod(_elapsed, PULSE_INTERVAL) >= PULSE_INTERVAL - PULSE_WINDOW


func _build_marker(point: Vector3) -> void:
	var marker := Node3D.new()
	add_child(marker)
	marker.position = point
	var plinth := CylinderMesh.new()
	plinth.top_radius = 0.44
	plinth.bottom_radius = 0.54
	plinth.height = 0.15
	plinth.radial_segments = 8
	var base := MeshInstance3D.new()
	base.mesh = plinth
	base.material_override = _pedestal
	base.position.y = 0.075
	marker.add_child(base)
	var jewel := MeshInstance3D.new()
	jewel.name = "Jewel"
	var gem := BoxMesh.new()
	gem.size = Vector3.ONE * 0.30
	jewel.mesh = gem
	jewel.material_override = _glow
	jewel.position.y = 0.87
	jewel.rotation.z = PI / 4.0
	marker.add_child(jewel)
	var label := Label3D.new()
	label.name = "Label"
	label.font = FONT
	label.font_size = 38
	label.outline_size = 10
	label.pixel_size = 0.0033
	label.modulate = Color("#fff1d2")
	label.outline_modulate = Color("#231923")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.64
	marker.add_child(label)
	_markers.append(marker)


func _refresh_markers() -> void:
	var label_text := ""
	match _mode():
		"collect": label_text = "G · Collect"
		"walk": label_text = "Follow the trail"
		"jump": label_text = "Space · Jump"
		"relay": label_text = "G · Start relay" if _cursor == 0 else "G · Relay"
		"carry": label_text = "G · Pick up" if _cursor == 0 else "G · Deliver"
		"hold": label_text = "Stand here"
		"pulse": label_text = "G · On white flash"
		"lantern": label_text = "RMB · Place lantern"
		"bridge": label_text = "Q · Awaken socket"
	for index in _markers.size():
		var marker := _markers[index]
		marker.visible = not _visited.has(index) if _mode() == "collect" else index == _cursor
		marker.get_node("Label").text = label_text


func _clear_markers() -> void:
	for marker in _markers:
		remove_child(marker)
		marker.queue_free()
	_markers.clear()
