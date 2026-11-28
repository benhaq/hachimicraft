extends Node3D

signal gloamling_lured

const CHUNK_SIZE := 12
const PATH_HEIGHT := 3
const WARDEN_CLEARING_RADIUS := 8.6
const WARDEN_TRAIL_RADIUS := 1.55
const Gloamling = preload("res://gloamling.gd")
const MAPS = preload("res://expedition_maps.gd")
const Atlas = preload("res://atlas.gd")
const ShrineBeacon = preload("res://shrine_beacon.gd")
const MOONBRIDGE_LAYER := 4
const DECK_WIDTH := 2.55
const DECK_DEPTH := 0.27
const BUILD_INTERVAL := 0.085
const LIGHT_STEAL := 5.0
const VALE_COLORS := {
	"grass": Color("#669640"),
	"grass_side": Color("#637347"),
	"grass_bottom": Color("#76583a"),
	"path": Color("#caa261"),
	"soil": Color("#84583f"),
	"rock": Color("#8a776d"),
	"slate": Color("#665b66"),
	"stone": Color("#c5ae8b"),
	"mossy_stone": Color("#8d9a62"),
	"wood": Color("#765039"),
	"cherry": Color("#db759f"),
	"amber": Color("#d69842"),
	"teal": Color("#4a8c6b"),
	"bridge": Color("#a16e55"),
	"lantern": Color("#ffe0ad"),
	"stalk": Color("#88a94b"),
}
const GORGE_COLORS := {
	"grass": Color("#447674"),
	"grass_side": Color("#456360"),
	"grass_bottom": Color("#4d526b"),
	"path": Color("#a99a81"),
	"soil": Color("#625870"),
	"rock": Color("#5f6783"),
	"slate": Color("#414967"),
	"stone": Color("#9a9bac"),
	"mossy_stone": Color("#6a8790"),
	"wood": Color("#605070"),
	"cherry": Color("#aa6daf"),
	"amber": Color("#ca9266"),
	"teal": Color("#5ba6a0"),
	"bridge": Color("#a38183"),
	"lantern": Color("#ffe0b0"),
	"stalk": Color("#76a9a7"),
}
# Ground, trail, rock, canopy, contrast foliage, and fog.
const DISTRICT_COLORS := {
	"ember": ["8c593b", "d5a674", "865047", "ca673b", "eaad56", "d9a894"],
	"glass": ["397a7e", "abc6c6", "3a566e", "67b9c6", "a5c0ce", "587791"],
	"orchard": ["5f8e52", "dbb894", "846779", "dd87a8", "f3bd96", "dcc4ce"],
	"reed": ["738950", "c9b884", "64725a", "b2b969", "8d9874", "cdd2a4"],
	"tide": ["395d79", "97aaca", "475477", "6188a5", "9da7cc", "516686"],
	"frost": ["9bb9c6", "dcdfdf", "698499", "a8c7d2", "d3ece9", "ccdce6"],
	"bell": ["61566f", "b6a89b", "62536e", "bf7baa", "a9aacd", "6c617e"],
	"kiln": ["504f75", "c29181", "514970", "7d89be", "f7b37b", "5b648a"],
	"caravan": ["ab8b55", "ead3a0", "8e674a", "c47b5d", "d1a756", "dec7a1"],
	"star": ["565576", "a798be", "504668", "948ec9", "cc9bc3", "63557c"],
}
const DIRECTIONS := [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
	Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1),
]
const FACE_CORNERS := [
	[Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(1, 0, 1)],
	[Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(0, 1, 0), Vector3(0, 0, 0)],
	[Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 0)],
	[Vector3(0, 0, 1), Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1)],
	[Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1), Vector3(0, 0, 1)],
	[Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0)],
]
const UVS := [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]
const FACE_LIGHT := [0.89, 0.74, 1.08, 0.54, 0.85, 0.72]

@export var atmosphere: WorldEnvironment
@export var key_light: DirectionalLight3D

class MeshBuffer:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	func quad(points: Array, normal: Vector3, color: Color) -> void:
		var first := vertices.size()
		for index in 4:
			vertices.append(points[index])
			normals.append(normal)
			colors.append(color)
			uvs.append(UVS[index])
		indices.append_array([first, first + 2, first + 1, first, first + 3, first + 2])

	func triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
		var first := vertices.size()
		var normal := (b - a).cross(c - a).normalized()
		for point in [a, b, c]:
			vertices.append(point)
			normals.append(normal)
			colors.append(color)
			uvs.append(Vector2.ZERO)
		indices.append_array([first, first + 2, first + 1])

	func add_surface(mesh: ArrayMesh, material: Material) -> void:
		if vertices.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)


class Moonbridge:
	var first: Vector2i
	var last: Vector2i
	var cut: Rect2i
	var active := false
	var from_first := true
	var built := 0
	var progress := 0.0
	var deck: Node3D
	var socket_material: StandardMaterial3D

	func _init(data: Array) -> void:
		first = data[0]
		last = data[1]
		cut = data[2]

	func direction() -> Vector2:
		return Vector2(last - first).normalized()

	func steps() -> int:
		return roundi(Vector2(last - first).length()) - 1

	func bank(plot: Vector2i) -> Vector3:
		return Vector3(plot.x + 0.5, PATH_HEIGHT + 1, plot.y + 0.5)

	func bounds() -> AABB:
		var start := bank(first)
		var end := bank(last)
		var x_span := first.x != last.x
		var width := Vector3(0.5 if x_span else DECK_WIDTH * 0.5, 0.0, DECK_WIDTH * 0.5 if x_span else 0.5)
		var low := start.min(end) + Vector3(0, -DECK_DEPTH, 0)
		var high := start.max(end)
		low += Vector3(width.x if x_span else -width.x, 0, -width.z if x_span else width.z)
		high += Vector3(-width.x if x_span else width.x, 0, width.z if x_span else -width.z)
		return AABB(low, high - low)


var _blocks: Dictionary = {}
var _columns: Dictionary = {}
var _chunk_cells: Dictionary = {}
var _chunk_nodes: Dictionary = {}
var _feature_nodes: Dictionary = {}
var _plant_cells: Dictionary = {}
var _warden_ground: Dictionary[Vector2i, String] = {}
var _nature: MeshInstance3D
var _terrain_material: StandardMaterial3D
var _grass_material: StandardMaterial3D
var _glow_material: StandardMaterial3D
var _bridge_stone: StandardMaterial3D
var _bridge_inlay: StandardMaterial3D
var _noise := FastNoiseLite.new()
var _world_seed := 0
var _map: Dictionary = MAPS.VALE
var _palette: Dictionary = VALE_COLORS
var _map_id := "vale"
var _is_night := false
var _pilgrimage_beacon: Node3D
var _bridges: Array[Moonbridge] = []
var _roosts: Array[Vector2i] = []
var _gloamlings: Array[Gloamling] = []
var _lured_gloamlings: Array[Gloamling] = []
var _encounter_rng := RandomNumberGenerator.new()
var _steal_cooldown := 0.0
var chart_texture: ImageTexture

func generate(world_seed: int, map_id: String = "vale") -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_blocks.clear()
	_columns.clear()
	_chunk_cells.clear()
	_chunk_nodes.clear()
	_feature_nodes.clear()
	_plant_cells.clear()
	_bridges.clear()
	_roosts.clear()
	_gloamlings.clear()
	_lured_gloamlings.clear()
	_pilgrimage_beacon = null
	_steal_cooldown = 0.0
	_map_id = map_id if map_id in Atlas.ids() else "vale"
	_is_night = Atlas.entry(_map_id).night
	_map = MAPS.layout(_map_id)
	_palette = _landscape_palette()
	_chart_warden_ground()
	_setup_atmosphere()
	for crossing in _map.bridges:
		_bridges.append(Moonbridge.new(crossing))
	_world_seed = world_seed
	_noise.seed = world_seed
	_noise.frequency = 0.095
	_setup_materials()
	_build_landmass()
	_build_shrine()
	_build_trees()
	_build_plants()

	for cell in _map.crystals:
		_set_block(cell, "crystal")
		_add_crystal(cell)
	for chunk in _chunk_cells:
		_rebuild_chunk(chunk)
	for bridge in _bridges:
		_build_sockets(bridge)
	_choose_roosts(_map_id)
	_build_chart()

func spawn_position() -> Vector3:
	return _map.spawn


func keeper_position() -> Vector3:
	if _map_id == "gorge":
		return Vector3(-14.5, 4.0, 16.5)
	return _map.get("keeper", Vector3(-0.5, 4.0, 8.5))


func mission_position(plot: Vector2i) -> Vector3:
	var nearest := Vector3.INF
	var distance := INF
	for z in range(plot.y - 2, plot.y + 3):
		for x in range(plot.x - 2, plot.x + 3):
			var cell := Vector2i(x, z)
			var ground := Vector3i(x, PATH_HEIGHT, z)
			var separation := Vector2(plot - cell).length_squared()
			if separation >= distance or int(_columns.get(cell, -100)) != PATH_HEIGHT:
				continue
			if not _standing_clear(ground, 0.49, 2.51):
				continue
			distance = separation
			nearest = Vector3(x + 0.5, PATH_HEIGHT + 1.0, z + 0.5)
	return nearest


func warden_position() -> Vector3:
	return _warden_ground_position(_map.warden)


func warden_checkpoint() -> Vector3:
	return _warden_ground_position(_map.warden_retry)


func warden_reserves(cell: Vector3i) -> bool:
	return _map_id == "vale" and cell.y >= PATH_HEIGHT and _warden_ground.has(Vector2i(cell.x, cell.z))


func _warden_ground_position(tile: Vector2i) -> Vector3:
	return Vector3(tile.x + 0.5, PATH_HEIGHT + 1.04, tile.y + 0.5)


func _chart_warden_ground() -> void:
	_warden_ground.clear()
	var center: Vector2i = _map.warden
	var radius := ceili(WARDEN_CLEARING_RADIUS)
	for z in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			var tile := Vector2i(x, z)
			var distance := Vector2(tile - center).length_squared()
			if distance <= WARDEN_CLEARING_RADIUS * WARDEN_CLEARING_RADIUS:
				var moss := distance >= 37.0 and posmod(x * 7 + z * 3, 9) < 4
				_warden_ground[tile] = "mossy_stone" if moss else "stone"
	for segment: Vector4 in _map.warden_routes:
		var start := Vector2(segment.x, segment.y)
		var finish := Vector2(segment.z, segment.w)
		var low := Vector2i(start.min(finish)) - Vector2i(2, 2)
		var high := Vector2i(start.max(finish)) + Vector2i(2, 2)
		for z in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var tile := Vector2i(x, z)
				var closest := Geometry2D.get_closest_point_to_segment(Vector2(tile), start, finish)
				if not _warden_ground.has(tile) and Vector2(tile).distance_squared_to(closest) <= WARDEN_TRAIL_RADIUS * WARDEN_TRAIL_RADIUS:
					_warden_ground[tile] = "path"

func chart_bounds() -> Rect2i:
	return _map.bounds

func crystal_positions() -> Array[Vector3]:
	var remaining: Array[Vector3] = []
	for cell in _map.crystals:
		if _blocks.get(cell) == "crystal":
			remaining.append(Vector3(cell) + Vector3.ONE * 0.5)
	return remaining


func set_pilgrimage_target(pos: Vector3) -> void:
	if not pos.is_finite():
		if is_instance_valid(_pilgrimage_beacon):
			_pilgrimage_beacon.hide()
		return
	if not is_instance_valid(_pilgrimage_beacon):
		_pilgrimage_beacon = ShrineBeacon.new()
		_pilgrimage_beacon.name = "PilgrimageBeacon"
		add_child(_pilgrimage_beacon)
	_pilgrimage_beacon.position = pos
	_pilgrimage_beacon.show()


func bridge_markers() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	for bridge in _bridges:
		markers.append({
			"start": bridge.bank(bridge.first),
			"end": bridge.bank(bridge.last),
			"active": bridge.active,
		})
	return markers


func bridge_socket(index: int, rider_position: Vector3) -> Vector3:
	if index < 0 or index >= _bridges.size():
		return Vector3.INF
	var bridge := _bridges[index]
	var first := _socket_position(bridge, true)
	var last := _socket_position(bridge, false)
	return first if rider_position.distance_squared_to(first) <= rider_position.distance_squared_to(last) else last


func bridge_target(position: Vector3, forward: Vector3) -> int:
	var nearest := -1
	var best_score := 0.94
	for index in _bridges.size():
		var socket := bridge_socket(index, position)
		var direction := socket - position
		var distance := direction.length()
		if distance < 0.15 or distance > 7.0:
			continue
		var score := direction.dot(forward) / distance
		if score > best_score and _clear_sight(position, socket):
			nearest = index
			best_score = score
	return nearest


func bridge_problem(index: int, rider: Vector3) -> String:
	if index < 0 or index >= _bridges.size():
		return "Aim at a moonbridge socket"
	var bridge := _bridges[index]
	if bridge.active:
		return "Moonbridge awakened"
	if bridge_socket(index, rider).distance_squared_to(rider) > 64.0:
		return "Move closer to the socket"

	var span := bridge.bounds()
	var rider_volume := AABB(rider - Vector3(0.5, 0.05, 0.5), Vector3(1.0, 2.5, 1.0))
	var deck_space := AABB(span.position, span.size + Vector3(0, 2.5, 0))
	if rider_volume.intersects(deck_space) or not _clear_volume(deck_space):
		return "The moonbridge span is blocked"
	var direction := Vector2i(bridge.direction())
	var side := Vector2i(-direction.y, direction.x)
	for bank in [bridge.first, bridge.last]:
		for column in [-1, 0, 1]:
			var tile: Vector2i = bank + side * column
			var ground := Vector3i(tile.x, PATH_HEIGHT, tile.y)
			if not _blocks.has(ground):
				return "The moonbridge bank is damaged"
			for height in range(1, 4):
				if _blocks.has(ground + Vector3i.UP * height):
					return "The moonbridge bank is blocked"
	return ""


func cast_bridge(index: int, rider: Vector3) -> bool:
	if not bridge_problem(index, rider).is_empty():
		return false
	var bridge := _bridges[index]
	bridge.active = true
	bridge.from_first = rider.distance_squared_to(bridge.bank(bridge.first)) <= rider.distance_squared_to(bridge.bank(bridge.last))
	bridge.deck = Node3D.new()
	bridge.deck.name = "AwakenedMoonbridge"
	add_child(bridge.deck)
	bridge.socket_material.albedo_color = Color("#b8ffff")
	_build_deck_step(bridge)
	_wake_roosts(rider, 9.5)
	var bounds := bridge.bounds()
	for gloamling in _gloamlings:
		if gloamling.position.distance_to(bounds.get_center()) <= 9.0:
			gloamling.stagger()
	return true


func mount_spot(pos: Vector3) -> Vector3:
	var plot := Vector2i(floori(pos.x), floori(pos.z))
	var nearest := Vector3.INF
	var best := 2.55 * 2.55
	for z in range(plot.y - 2, plot.y + 3):
		for x in range(plot.x - 2, plot.x + 3):
			for height in range(floori(pos.y) + 1, floori(pos.y) - 3, -1):
				var spot := Vector3(x + 0.5, height + 0.04, z + 0.5)
				var distance := spot.distance_squared_to(pos)
				if distance >= best or absf(spot.y - pos.y) > 1.05:
					continue
				if _standing_clear(Vector3i(x, height - 1, z), 0.49, 2.45):
					nearest = spot
					best = distance
	return nearest


func tick_encounters(delta: float, rider: Vector3, lantern_positions: Array[Vector3]) -> float:
	for bridge in _bridges:
		if not bridge.active or bridge.built >= bridge.steps():
			continue
		bridge.progress += delta
		while bridge.progress >= BUILD_INTERVAL and bridge.built < bridge.steps():
			bridge.progress -= BUILD_INTERVAL
			_build_deck_step(bridge)
	_wake_roosts(rider)
	_steal_cooldown = maxf(_steal_cooldown - delta, 0.0)
	var loss := 0.0
	for gloamling in _gloamlings:
		if gloamling.tick(delta, rider, lantern_positions, _steal_cooldown == 0.0):
			loss = LIGHT_STEAL
			_steal_cooldown = 1.6
		if gloamling.is_lured() and gloamling not in _lured_gloamlings:
			_lured_gloamlings.append(gloamling)
			gloamling_lured.emit()
	return loss


func encounter_warning() -> bool:
	return _gloamlings.any(func(gloamling: Gloamling) -> bool: return gloamling.is_winding_up())


func _socket_position(bridge: Moonbridge, first: bool) -> Vector3:
	var direction := bridge.direction() * (1.0 if first else -1.0)
	var bank := bridge.bank(bridge.first if first else bridge.last)
	return bank + Vector3(direction.x * 0.37, 0.92, direction.y * 0.37)


func _clear_sight(a: Vector3, b: Vector3) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) * 4.0))
	for step in range(1, steps + 1):
		if _blocks.has(Vector3i(a.lerp(b, float(step) / steps).floor())):
			return false
	return true


func _clear_volume(volume: AABB) -> bool:
	var low := Vector3i(volume.position.floor())
	var high := Vector3i((volume.end - Vector3.ONE * 0.001).floor())
	for z in range(low.z, high.z + 1):
		for x in range(low.x, high.x + 1):
			for y in range(low.y, high.y + 1):
				if _blocks.has(Vector3i(x, y, z)):
					return false
	return true


func _standing_clear(ground: Vector3i, radius: float, height: float) -> bool:
	if not _blocks.has(ground) or _blocks[ground] == "crystal":
		return false
	var base := Vector3(ground) + Vector3(0.5 - radius, 1.0, 0.5 - radius)
	return _clear_volume(AABB(base, Vector3(radius * 2.0, height, radius * 2.0)))


func _in_ravine(cell: Vector2i) -> bool:
	for bridge in _bridges:
		if bridge.cut.has_point(cell):
			return true
	return false


func _on_bridge_bank(cell: Vector2i) -> bool:
	for bridge in _bridges:
		if Rect2i(bridge.first - Vector2i.ONE, Vector2i(3, 3)).has_point(cell):
			return true
		if Rect2i(bridge.last - Vector2i.ONE, Vector2i(3, 3)).has_point(cell):
			return true
	return false


func _build_sockets(bridge: Moonbridge) -> void:
	var stone := MeshBuffer.new()
	var runes := MeshBuffer.new()
	var along := bridge.direction()
	var across := Vector3(-along.y, 0, along.x)
	for first in [true, false]:
		var center := _socket_position(bridge, first)
		for side in [-1.0, 1.0]:
			var foot: Vector3 = center + across * side * 1.1 - Vector3.UP * 0.92
			_box(stone, foot - Vector3(0.17, 0, 0.17), Vector3(0.34, 0.26, 0.34), Color("#44405b"))
			_box(stone, foot - Vector3(0.11, -0.26, 0.11), Vector3(0.22, 0.94, 0.22), Color("#72668b"))
			_gem(runes, foot + Vector3.UP * 1.16, 0.18, 0.36, PI / 4.0, Color("#a3eaf4"))
		_gem(runes, center - Vector3.UP * 0.11, 0.19, 0.27, PI / 4.0, Color("#a3eaf4"))
	var mesh := ArrayMesh.new()
	bridge.socket_material = _bridge_inlay.duplicate()
	stone.add_surface(mesh, _terrain_material)
	runes.add_surface(mesh, bridge.socket_material)
	_add_mesh(self, mesh)


func _build_deck_step(bridge: Moonbridge) -> void:
	var start := bridge.first if bridge.from_first else bridge.last
	var direction := Vector2i(bridge.direction()) * (1 if bridge.from_first else -1)
	var tile := start + direction * (bridge.built + 1)
	var center := bridge.bank(tile) - Vector3.UP * DECK_DEPTH * 0.5
	var size := Vector3(1.0, DECK_DEPTH, DECK_WIDTH) if direction.x != 0 else Vector3(DECK_WIDTH, DECK_DEPTH, 1.0)
	var body := StaticBody3D.new()
	body.collision_layer = MOONBRIDGE_LAYER
	body.collision_mask = 0
	bridge.deck.add_child(body)
	body.position = center
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)

	var stone := MeshBuffer.new()
	var inlay := MeshBuffer.new()
	_box(stone, -size * 0.5, size, Color("#667695"))
	var along := Vector3(direction.x, 0, direction.y)
	var across := Vector3(-direction.y, 0, direction.x)
	for side in [-1.0, 1.0]:
		var rail: Vector3 = across * side * (DECK_WIDTH * 0.5 - 0.14)
		var rail_size := Vector3(0.92, 0.025, 0.048) if direction.x != 0 else Vector3(0.048, 0.025, 0.92)
		_box(inlay, rail + Vector3.UP * (DECK_DEPTH * 0.5) - rail_size * 0.5, rail_size, Color("#8ce4f2"))
		for dash in [-1.0, 1.0]:
			var notch: Vector3 = across * side * 0.32 + along * dash * 0.22 + Vector3.UP * (DECK_DEPTH * 0.5)
			_box(inlay, notch - Vector3(0.07, 0.001, 0.07), Vector3(0.14, 0.022, 0.14), Color("#a4eef8"))
	var mesh := ArrayMesh.new()
	stone.add_surface(mesh, _bridge_stone)
	inlay.add_surface(mesh, _bridge_inlay)
	_add_mesh(body, mesh)
	bridge.built += 1


func _add_mesh(parent: Node3D, mesh: ArrayMesh) -> void:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(model)


func _choose_roosts(map_id: String) -> void:
	_encounter_rng.seed = hash(Vector3i(_world_seed, 46781, Atlas.ids().find(map_id)))
	for cluster: Array in _map.roosts:
		var candidates := cluster.duplicate()
		while not candidates.is_empty():
			var index := _encounter_rng.randi_range(0, candidates.size() - 1)
			var roost: Vector2i = candidates.pop_at(index)
			if _roost_position(roost) != Vector3.INF:
				_roosts.append(roost)
				break


func _roost_position(roost: Vector2i) -> Vector3:
	var height: int = _columns.get(roost, -100)
	var ground := Vector3i(roost.x, height, roost.y)
	if not _standing_clear(ground, 0.42, 2.1):
		return Vector3.INF
	return Vector3(ground) + Vector3(0.5, 2.1, 0.5)


func _wake_roosts(rider: Vector3, radius: float = 7.2) -> void:
	for index in range(_roosts.size() - 1, -1, -1):
		if _gloamlings.size() >= 2:
			return
		var plot := _roosts[index]
		if Vector2(rider.x, rider.z).distance_squared_to(Vector2(plot) + Vector2.ONE * 0.5) > radius * radius:
			continue
		var destination := _roost_position(plot)
		if destination != Vector3.INF and absf(rider.y - destination.y) > 3.5:
			continue
		_roosts.remove_at(index)
		if destination == Vector3.INF:
			continue
		var gloamling := Gloamling.new()
		add_child(gloamling)
		gloamling.initialize(destination, _encounter_rng.randf_range(0.0, TAU), _clear_sight)
		_gloamlings.append(gloamling)

func _build_chart() -> void:
	var bounds := chart_bounds()
	var chart := Image.create_empty(bounds.size.x, bounds.size.y, false, Image.FORMAT_RGB8)
	chart.fill(Color("#20243c") if _is_night else Color("#253a43"))
	for spot: Vector2i in _columns:
		var y: int = _columns[spot]
		var ground: String = _blocks[Vector3i(spot.x, y, spot.y)]
		var path := ground == "path" or ground == "bridge"
		var color: Color = _palette.path if path else _palette.grass
		if ground == "stone" or ground == "mossy_stone":
			color = _palette.stone
		var west: int = _columns.get(spot + Vector2i.LEFT, y - 2)
		var north: int = _columns.get(spot + Vector2i.UP, y - 2)
		var shade := clampf(float(2 * y - west - north) * 0.038 + (y - 3) * 0.048, -0.18, 0.24)
		if path:
			shade *= 0.46
		if shade > 0.0:
			color = color.lightened(shade)
		else:
			color = color.darkened(-shade)
		chart.set_pixelv(spot - bounds.position, color)
	chart_texture = ImageTexture.create_from_image(chart)

func block_kind(cell: Vector3i) -> String:
	return _blocks.get(cell, "")


func mine(cell: Vector3i) -> String:
	if not _blocks.has(cell) or warden_reserves(cell):
		return ""
	var block: String = _blocks[cell]
	_blocks.erase(cell)
	_chunk_cells[_chunk_for(cell)].erase(cell)
	if _feature_nodes.has(cell):
		var feature: StaticBody3D = _feature_nodes[cell]
		remove_child(feature)
		feature.queue_free()
		_feature_nodes.erase(cell)
	if _plant_cells.has(cell):
		_build_plants()
	_refresh_around(cell)
	return "crystal" if block == "crystal" else "block"

func place(cell: Vector3i) -> bool:
	if _blocks.has(cell) or absi(cell.x) > 44 or absi(cell.z) > 44 or cell.y < -14 or cell.y > 28:
		return false
	if warden_reserves(cell):
		return false
	for bridge in _bridges:
		if bridge.active and bridge.bounds().intersects(AABB(Vector3(cell), Vector3.ONE)):
			return false
	_set_block(cell, "lantern")
	if _plant_cells.has(cell + Vector3i.DOWN):
		_build_plants()
	_refresh_around(cell)
	return true

func _landscape_palette() -> Dictionary:
	if not DISTRICT_COLORS.has(_map_id):
		return GORGE_COLORS if _is_night else VALE_COLORS

	var colors: Array = DISTRICT_COLORS[_map_id]
	var ground := Color(colors[0])
	var path := Color(colors[1])
	var rock := Color(colors[2])
	var canopy := Color(colors[3])
	var foliage := Color(colors[4])
	var fog := Color(colors[5])
	return {
		"grass": ground, "grass_side": ground.lerp(rock, 0.54), "grass_bottom": rock.darkened(0.12),
		"path": path, "soil": ground.lerp(rock, 0.66).darkened(0.10), "rock": rock, "slate": rock.darkened(0.26),
		"stone": path.lerp(rock, 0.24), "mossy_stone": rock.lerp(ground, 0.58), "wood": rock.darkened(0.26),
		"cherry": canopy, "amber": foliage, "teal": canopy.lerp(ground, 0.46), "bridge": path.lerp(rock, 0.40),
		"lantern": Color("#ffe4b8"), "stalk": ground.lerp(foliage, 0.54), "fog": fog,
	}


func _setup_atmosphere() -> void:
	var day_direction := Vector3(-0.54, 0.60, 0.63).normalized()
	var night_direction := Vector3(0.32, 0.44, -1.0).normalized()
	if key_light:
		key_light.look_at_from_position(key_light.global_position, key_light.global_position - (night_direction if _is_night else day_direction))
		key_light.light_color = Color("#bdccff") if _is_night else Color("#fff0cd")
		key_light.light_energy = 0.92 if _is_night else 0.87
	if not atmosphere or not atmosphere.environment:
		return
	var environment := atmosphere.environment
	var sky_material := environment.sky.sky_material as ShaderMaterial
	sky_material.set_shader_parameter("daylight", not _is_night)
	environment.ambient_light_color = Color("#a6b4eb") if _is_night else Color("#d9ecdf")
	environment.ambient_light_energy = 0.49 if _is_night else 0.55
	environment.fog_light_color = _palette.get("fog", Color("#4d537f") if _is_night else Color("#b7d5ce"))
	environment.fog_light_energy = 0.74 if _is_night else 0.92
	environment.fog_density = 0.016 if _is_night else 0.009


func _setup_materials() -> void:
	_terrain_material = StandardMaterial3D.new()
	_terrain_material.vertex_color_use_as_albedo = true
	_terrain_material.vertex_color_is_srgb = true
	_terrain_material.roughness = 1.0
	_grass_material = _terrain_material.duplicate()
	_grass_material.albedo_texture = _grass_texture()
	_grass_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_glow_material = _terrain_material.duplicate()
	_glow_material.emission_enabled = true
	_glow_material.emission = Color("#f6a66e")
	_glow_material.emission_energy_multiplier = 0.5
	_glow_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_setup_lantern_texture()
	_bridge_stone = _terrain_material.duplicate()
	_bridge_stone.emission_enabled = true
	_bridge_stone.emission = Color("#5c83ac")
	_bridge_stone.emission_energy_multiplier = 0.38
	_bridge_inlay = _terrain_material.duplicate()
	_bridge_inlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _grass_texture() -> ImageTexture:
	var tile := Image.create_empty(16, 16, false, Image.FORMAT_RGB8)
	var base: Color = _palette.grass
	for z in 16:
		for x in 16:
			var cluster := absi(hash(Vector2i(x >> 1, z >> 1))) % 19
			var detail := absi(hash(Vector2i(x + 19, z + 5))) % 23
			var shade := float(cluster - 9) * 0.012
			var color := base.lightened(shade) if shade >= 0.0 else base.darkened(-shade)
			if detail < 2:
				color = color.lightened(0.14)
			elif detail < 5:
				color = color.darkened(0.19)
			tile.set_pixel(x, z, color)
	tile.generate_mipmaps()
	return ImageTexture.create_from_image(tile)

func _setup_lantern_texture() -> void:
	var albedo := Image.create_empty(16, 16, false, Image.FORMAT_RGB8)
	var emission := Image.create_empty(16, 16, false, Image.FORMAT_RGB8)
	for y in 16:
		for x in 16:
			var frame := mini(mini(x, 15 - x), mini(y, 15 - y))
			var inlay := absi(x - 7) + absi(y - 7)
			var color := Color("#ffdd98") if inlay < 5 else Color("#ce8b60")
			var glow := 1.0 if inlay < 6 else 0.48
			if frame < 2 or (frame == 2 and (x < 5 or x > 10)):
				color = Color("#614557")
				glow = 0.0
			elif frame <= 3:
				color = Color("#bc9677")
				glow = 0.16
			albedo.set_pixel(x, y, color)
			emission.set_pixel(x, y, Color(glow, glow, glow))
	_glow_material.albedo_texture = ImageTexture.create_from_image(albedo)
	_glow_material.emission_texture = ImageTexture.create_from_image(emission)
	_glow_material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY

func _build_landmass() -> void:
	var bounds := chart_bounds()
	var plaza_bounds: Rect2i = _map.plaza
	var relief: Vector3 = _map.get("relief", Vector3(1.35, 0.19, 0.10))
	var scenes: Array = _map.get("scenes", [])
	for z in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var cell := Vector2i(x, z)
			if _in_ravine(cell):
				continue
			var distance := 2.0
			for island in _map.islands:
				var relative := Vector2((x - island.x) / island.z, (z - island.y) / island.w)
				distance = minf(distance, relative.length())
			var noise := _noise.get_noise_2d(x, z)
			var edge := distance + noise * 0.17
			var plot := Vector2(x, z)
			var route := _route_distance(plot)
			var plaza := plaza_bounds.has_point(cell)
			var landmark := false
			for scene: Array in scenes:
				if Vector2(cell - scene[0]).length_squared() < 9.0:
					landmark = true
					break
			var bank := _on_bridge_bank(cell)
			var near_landmark_site := _near_landmark_site(plot, 2.2)
			var warden_ground := _warden_ground.get(cell, "") as String
			var crossing := _map_id == "vale" and route <= 1.5 and z < -1 and z > -6 and x >= 17
			if edge > 1.0 and not plaza and not landmark and not bank and not near_landmark_site and warden_ground.is_empty() and route > 2.3:
				continue
			if crossing and edge > 0.93:
				_columns[Vector2i(x, z)] = PATH_HEIGHT
				_set_block(Vector3i(x, PATH_HEIGHT, z), "bridge")
				continue
			var height := roundi(3.3 + noise * 5.4 + sin(float(x) * relief.y + float(z) * relief.z) * relief.x)
			height = clampi(height, 1, 8)
			if route < 4.0:
				height = roundi(lerpf(PATH_HEIGHT, height, smoothstep(1.8, 4.0, route)))
			if plaza or landmark or near_landmark_site or bank or not warden_ground.is_empty():
				height = PATH_HEIGHT
			_columns[Vector2i(x, z)] = height
			var depth := maxi(3, roundi(3.5 + (1.0 - distance) * 7.0 + noise * 2.2))
			for y in range(height - depth, height + 1):
				var type := "rock"
				if y == height:
					type = warden_ground if not warden_ground.is_empty() else ("path" if route < 1.22 or plaza or near_landmark_site or bank else "grass")
				elif y >= height - 2:
					type = "soil"
				elif y < height - 5:
					type = "slate"
				_set_block(Vector3i(x, y, z), type)

func _route_distance(plot: Vector2) -> float:
	var nearest := 100.0
	for route in _map.routes:
		var start := Vector2(route.x, route.y)
		var end := Vector2(route.z, route.w)
		var closest := Geometry2D.get_closest_point_to_segment(plot, start, end)
		nearest = minf(nearest, plot.distance_to(closest))
	return nearest

func _near_landmark_site(plot: Vector2, radius: float) -> bool:
	for cell: Vector3i in _map.get("landmark_sites", _map.crystals):
		if plot.distance_to(Vector2(cell.x, cell.z)) < radius:
			return true
	return false

func _build_shrine() -> void:
	if _map_id == "gorge":
		_build_gorge_landmarks()
		return
	if _map_id != "vale":
		_build_expedition_landmarks()
		return
	for z in range(-12, -5):
		for x in range(-4, 5):
			_set_block(Vector3i(x, PATH_HEIGHT, z), "stone" if (x + z) % 3 != 0 else "mossy_stone")
		for x in [-4, 4]:
			if z == -12 or z == -7:
				for y in range(4, 9):
					_set_block(Vector3i(x, y, z), "stone" if y % 3 != 0 else "mossy_stone")
			_set_block(Vector3i(x, 8, z), "mossy_stone")
	for x in range(-4, 5):
		var roof_height := 8 + (4 - absi(x)) / 2.0
		_set_block(Vector3i(x, floori(roof_height), -12), "stone")
		_set_block(Vector3i(x, floori(roof_height), -7), "stone")
		if absi(x) < 3:
			_set_block(Vector3i(x, floori(roof_height), -10), "stone")
	for x in [-4, 4]:
		_set_block(Vector3i(x, 5, -6), "lantern")
		_set_block(Vector3i(x, 4, -6), "mossy_stone")
	var stones := [
		Vector2i(-9, -12), Vector2i(-11, -15), Vector2i(-7, -16),
		Vector2i(16, -23), Vector2i(14, -25), Vector2i(12, -24),
	]
	for plot in stones:
		if _columns.has(plot):
			var y: int = _columns[plot] + 1
			_set_block(Vector3i(plot.x, y, plot.y), "mossy_stone")
			if (plot.x + plot.y) % 2 == 0:
				_set_block(Vector3i(plot.x, y + 1, plot.y), "stone")
	for z in [9, 2]:
		for x in [-3, 3]:
			var plot := Vector2i(x, z)
			var y: int = _columns[plot] + 1
			_set_block(Vector3i(x, y, z), "mossy_stone")
			_set_block(Vector3i(x, y + 1, z), "lantern")


func _build_gorge_landmarks() -> void:
	for plot in [Vector2i(-17, 16), Vector2i(-11, 16), Vector2i(-17, 12), Vector2i(-11, 12)]:
		for height in range(4, 9):
			_set_block(Vector3i(plot.x, height, plot.y), "stone" if height % 2 == 0 else "mossy_stone")
		_set_block(Vector3i(plot.x, 9, plot.y), "lantern")
	for z in [12, 16]:
		for x in range(-16, -11):
			_set_block(Vector3i(x, 8 + int(x in [-15, -14, -13]), z), "stone")
	for plot in [Vector2i(-5, 8), Vector2i(0, 8), Vector2i(20, -11), Vector2i(22, -17), Vector2i(19, -24)]:
		if not _columns.has(plot):
			continue
		var y: int = _columns[plot] + 1
		_set_block(Vector3i(plot.x, y, plot.y), "mossy_stone")
		_set_block(Vector3i(plot.x, y + 1, plot.y), "lantern")
	for site: Vector3i in _map.landmark_sites:
		for side in [-1, 1]:
			var plot := Vector2i(site.x + side * 2, site.z - 1)
			if _columns.has(plot):
				_set_block(Vector3i(plot.x, int(_columns[plot]) + 1, plot.y), "mossy_stone")


func _build_expedition_landmarks() -> void:
	var solids := MeshBuffer.new()
	var lights := MeshBuffer.new()
	var accent: Color = Atlas.entry(_map_id).color
	var stone: Color = _palette.stone
	var rock: Color = _palette.rock
	for scene: Array in _map.scenes:
		var plot: Vector2i = scene[0]
		var base := Vector3(plot.x + 0.5, 4.0, plot.y + 0.5)
		match scene[1]:
			"stairs":
				for step in 5:
					var offset := Vector3(-2, step * 0.62, step - 2)
					_box(solids, base + offset, Vector3(4.0, 0.62, 5 - step), stone.darkened(step * 0.07))
				_gem(lights, base + Vector3(0, 3.4, 2.2), 0.48, 1.2, 0, accent)
			"mirrors":
				for side in [-1, 1]:
					var foot := base + Vector3(side * 1.4, 0, 0)
					_box(solids, foot - Vector3(0.27, 0, 0.27), Vector3(0.54, 2.9, 0.54), rock)
					_box(lights, foot + Vector3(-0.54, 1, -0.12), Vector3(1.08, 2.9, 0.24), accent.lightened(0.2))
					_box(solids, foot + Vector3(-0.64, 3.9, -0.23), Vector3(1.28, 0.18, 0.46), stone)
			"trellis", "market":
				var posts := 1.65 if scene[1] == "market" else 1.35
				for side in [-1, 1]:
					for end in [-1, 1]:
						_box(solids, base + Vector3(side * posts - 0.11, 0, end * 1.15 - 0.11), Vector3(0.22, 2.9, 0.22), rock)
					_box(solids, base + Vector3(side * posts - 0.11, 2.7, -1.37), Vector3(0.22, 0.22, 2.74), stone)
				for rib in range(-2, 3):
					var timber := base + Vector3(rib * 0.73 - 0.11, 2.99, -1.38)
					var width := 0.74 if scene[1] == "market" else 0.22
					_box(solids, timber - Vector3((width - 0.22) * 0.5, 0, 0), Vector3(width, 0.20, 2.76), accent if rib % 2 == 0 else stone)
					_gem(lights, timber + Vector3(0, -0.44, 1.5), 0.15, 0.35, 0.4, accent)
			"sails":
				for side in [-1, 1]:
					var mast := base + Vector3(side * 1.5, 0, side * 0.5)
					_box(solids, mast - Vector3(0.1, 0, 0.1), Vector3(0.20, 4.8, 0.20), rock)
					var peak := mast + Vector3(0, 4.6, 0)
					var corner := mast + Vector3(-side * 2.05, 2.0, 0.75)
					var heel := mast + Vector3(0, 1.65, 0)
					solids.triangle(peak, corner, heel, accent)
					solids.triangle(heel, corner, peak, accent.darkened(0.24))
					_gem(lights, peak + Vector3.UP * 0.10, 0.16, 0.42, 0, accent)
			"belfry":
				for side in [-1, 1]:
					_box(solids, base + Vector3(-0.22 + side * 1.45, 0, -0.22), Vector3(0.44, 4.6, 0.44), stone)
				_box(solids, base + Vector3(-1.82, 4.2, -0.42), Vector3(3.64, 0.42, 0.84), rock)
				_box(solids, base + Vector3(-0.09, 2.9, -0.09), Vector3(0.18, 1.35, 0.18), stone)
				_gem(lights, base + Vector3(0, 2.35, 0), 0.66, 1.25, PI / 5.0, accent)
			"kilns":
				for side in [-1, 1]:
					var foot := base + Vector3(side * 1.27, 0, 0)
					for layer in 4:
						var radius := 1.05 - layer * 0.15
						_box(solids, foot - Vector3(radius, -layer * 0.41, radius), Vector3(radius * 2.0, 0.45, radius * 2.0), stone.darkened(layer * 0.09))
					_box(solids, foot + Vector3(-0.30, 1.4, -0.25), Vector3(0.60, 2.25, 0.50), rock)
					_box(lights, foot + Vector3(-0.36, 0.28, 1.07), Vector3(0.72, 0.51, 0.04), Color("#ffad74"))
			"spires":
				for index in 5:
					var angle := index * TAU / 5.0
					var foot := base + Vector3(sin(angle), 0, cos(angle)) * (2.1 if index != 0 else 0.5)
					_gem(solids, foot, 0.59, 2.0 + float(index % 3) * 0.84, angle, accent)
					_gem(lights, foot + Vector3(0, 1.40, 0), 0.34, 1.34, angle, accent.lightened(0.32))
			"rings":
				var centerpiece := base + Vector3(0, 2.3, 0)
				var axis := Vector3.RIGHT.rotated(Vector3.UP, 0.42)
				for index in 18:
					var angle := index * TAU / 18.0
					var p := centerpiece + axis * (cos(angle) * 1.9) + Vector3.UP * (sin(angle) * 1.9)
					if index % 3 == 0:
						_gem(lights, p - Vector3.UP * 0.2, 0.22, 0.48, angle, accent)
					else:
						_box(solids, p - Vector3.ONE * 0.17, Vector3.ONE * 0.34, stone)
				_gem(lights, centerpiece - Vector3.UP * 0.80, 0.49, 1.6, 0, accent)
			"beacons":
				for index in range(-1, 2):
					var post := base + Vector3(index * 1.45, 0.0, 0.0)
					var height := 3.6 - absf(index) * 0.9
					_box(solids, post - Vector3(0.39, 0, 0.39), Vector3(0.78, height, 0.78), rock)
					_box(solids, post + Vector3(-0.53, height - 0.1, -0.53), Vector3(1.06, 0.24, 1.06), stone)
					_gem(lights, post + Vector3.UP * height, 0.37, 0.77, 0, accent)
	var mesh := ArrayMesh.new()
	solids.add_surface(mesh, _terrain_material)
	lights.add_surface(mesh, _bridge_inlay)
	_add_mesh(self, mesh)


func _build_trees() -> void:
	for tree in _map.grove:
		var plot := Vector2i(tree.x, tree.z)
		if not _columns.has(plot) or _on_bridge_bank(plot) or _in_ravine(plot) or _warden_ground.has(plot):
			continue
		var type: String = ["cherry", "amber", "teal"][tree.y]
		var base := Vector3i(tree.x, _columns[plot] + 1, tree.z)
		var height := 5 + _variation(base) % 3
		for y in range(height):
			_set_block(base + Vector3i(0, y, 0), "wood")
		var branch := -1 if _variation(base) % 2 == 0 else 1
		_set_block(base + Vector3i(branch, height - 3, 0), "wood")
		_set_block(base + Vector3i(branch * 2, height - 2, 0), "wood")
		_crown(base + Vector3i(0, height, 0), 3, type)
		_crown(base + Vector3i(branch * 2, height - 2, 1), 2, type)
		_crown(base + Vector3i(-branch * 2, height - 1, -1), 2, type)

func _crown(center: Vector3i, width: int, type: String) -> void:
	for y in range(-1, 3):
		for z in range(-width, width + 1):
			for x in range(-width, width + 1):
				var cell := center + Vector3i(x, y, z)
				var distance := Vector3(x, y * 1.45, z).length()
				var boundary := float(width) + 0.1 + float(_variation(cell) % 6) * 0.14
				var plot := Vector2i(cell.x, cell.z)
				if cell.y <= PATH_HEIGHT + 3 and _near_landmark_site(Vector2(plot), 2.2):
					continue
				if distance < boundary and not _blocks.has(cell) and not _on_bridge_bank(plot) and not _in_ravine(plot):
					_set_block(cell, type)

func _build_plants() -> void:
	if is_instance_valid(_nature) and _nature.get_parent() == self:
		remove_child(_nature)
		_nature.queue_free()
	_plant_cells.clear()
	var details := MeshBuffer.new()
	for plot: Vector2i in _columns:
		var top := Vector3i(plot.x, _columns[plot], plot.y)
		if _blocks.get(top) != "grass" or _blocks.has(top + Vector3i.UP):
			continue
		var variation := _variation(top)
		if variation % 13 > 2:
			continue
		_plant_cells[top] = true
		for strand in 2 + variation % 3:
			var x := float((variation + strand * 3) % 9) * 0.09 + 0.10
			var z := float((variation + strand * 5) % 9) * 0.09 + 0.12
			var height := 0.16 + float((variation + strand * 2) % 4) * 0.05
			var center := Vector3(top) + Vector3(x, 1.0, z)
			_box(details, center, Vector3(0.06, height, 0.06), _palette.stalk)
			if variation % 5 == 0:
				var color: Color = [Color("#f0a6b7"), Color("#d5b1e7"), Color("#f3d08a")][variation % 3]
				_box(details, center + Vector3(-0.035, height, -0.035), Vector3(0.13, 0.08, 0.13), color)
	_nature = MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	details.add_surface(mesh, _terrain_material)
	_nature.mesh = mesh
	_nature.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_nature)

func _add_crystal(cell: Vector3i) -> void:
	var center := Vector3(cell) + Vector3(0.5, 0.17, 0.5)
	var crystal := MeshBuffer.new()
	var pedestal := MeshBuffer.new()
	var color: Color = [Color("#ffacd7"), Color("#9feefa"), Color("#ffd793")][_map.crystals.find(cell)]
	_box(pedestal, Vector3(cell), Vector3(1.0, 0.18, 1.0), Color("#99969e"))
	_gem(crystal, center, 0.29, 0.81, 0.08, color)
	_gem(crystal, center + Vector3(-0.27, 0.0, 0.15), 0.13, 0.49, 0.45, color.lightened(0.17))
	_gem(crystal, center + Vector3(0.26, 0.0, -0.16), 0.14, 0.62, 0.76, color.darkened(0.09))
	var material := _terrain_material.duplicate() as StandardMaterial3D
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.77 if _is_night else 0.25
	var mesh := ArrayMesh.new()
	pedestal.add_surface(mesh, _terrain_material)
	crystal.add_surface(mesh, material)
	var body := StaticBody3D.new()
	var marker := MeshInstance3D.new()
	marker.mesh = mesh
	body.add_child(marker)
	var collision := CollisionShape3D.new()
	collision.shape = mesh.create_trimesh_shape()
	body.add_child(collision)
	add_child(body)
	_feature_nodes[cell] = body

func _gem(buffer: MeshBuffer, base: Vector3, radius: float, height: float, angle: float, color: Color) -> void:
	for side in 5:
		var direction := TAU * float(side) / 5.0 + angle
		var next := TAU * float(side + 1) / 5.0 + angle
		var a := Vector3(cos(direction) * radius, 0.0, sin(direction) * radius)
		var b := Vector3(cos(next) * radius, 0.0, sin(next) * radius)
		var collar := Vector3(0, height * 0.68, 0)
		var shade := color.lerp(Color("#9b6faf"), float(side) * 0.10)
		buffer.quad([base + a, base + a + collar, base + b + collar, base + b],
			(a + b).normalized(), shade)
		buffer.triangle(base + a + collar, base + Vector3.UP * height, base + b + collar, shade.lightened(0.12))

func _box(buffer: MeshBuffer, origin: Vector3, size: Vector3, color: Color) -> void:
	for side in DIRECTIONS.size():
		var points := []
		for corner: Vector3 in FACE_CORNERS[side]:
			points.append(origin + corner * size)
		buffer.quad(points, Vector3(DIRECTIONS[side]), color * FACE_LIGHT[side])

func _set_block(cell: Vector3i, type: String) -> void:
	if cell.y > PATH_HEIGHT and warden_reserves(cell):
		return
	_blocks[cell] = type
	var chunk := _chunk_for(cell)
	if not _chunk_cells.has(chunk):
		_chunk_cells[chunk] = {}
	_chunk_cells[chunk][cell] = true

func _chunk_for(cell: Vector3i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / CHUNK_SIZE), floori(float(cell.z) / CHUNK_SIZE))

func _refresh_around(cell: Vector3i) -> void:
	var dirty := {_chunk_for(cell): true}
	for direction: Vector3i in DIRECTIONS:
		dirty[_chunk_for(cell + direction)] = true
	for chunk in dirty:
		if _chunk_cells.has(chunk):
			_rebuild_chunk(chunk)

func _rebuild_chunk(chunk: Vector2i) -> void:
	if _chunk_nodes.has(chunk):
		var previous: StaticBody3D = _chunk_nodes[chunk]
		remove_child(previous)
		previous.queue_free()
		_chunk_nodes.erase(chunk)
	var solid := MeshBuffer.new()
	var grass := MeshBuffer.new()
	var light := MeshBuffer.new()
	for cell: Vector3i in _chunk_cells[chunk]:
		var type: String = _blocks[cell]
		if type == "crystal":
			continue
		for side in DIRECTIONS.size():
			var adjacent: String = _blocks.get(cell + DIRECTIONS[side], "")
			if not adjacent.is_empty() and adjacent != "crystal":
				continue
			var color: Color = _palette[type]
			var buffer := solid
			if type == "grass":
				if side == 2:
					buffer = grass
					color = Color.WHITE
				else:
					color = _palette.grass_bottom if side == 3 else _palette.grass_side
			elif type == "lantern":
				buffer = light
				if side == 2 or side == 3:
					color = Color("#bc775e")
			var value := 0.88 + float(_variation(cell) % 17) * 0.014
			var points := []
			for corner: Vector3 in FACE_CORNERS[side]:
				points.append(Vector3(cell) + corner)
			buffer.quad(points, Vector3(DIRECTIONS[side]), color * FACE_LIGHT[side] * value)
	var mesh := ArrayMesh.new()
	solid.add_surface(mesh, _terrain_material)
	grass.add_surface(mesh, _grass_material)
	light.add_surface(mesh, _glow_material)
	if mesh.get_surface_count() == 0:
		return
	var body := StaticBody3D.new()
	var mesh_node := MeshInstance3D.new()
	mesh_node.mesh = mesh
	body.add_child(mesh_node)
	var collision := CollisionShape3D.new()
	collision.shape = mesh.create_trimesh_shape()
	body.add_child(collision)
	add_child(body)
	_chunk_nodes[chunk] = body

func _variation(cell: Vector3i) -> int:
	return absi(hash(Vector4i(cell.x, cell.y, cell.z, _world_seed)))
