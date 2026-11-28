extends Node3D

signal notice(copy: String)
signal traveled(position: Vector3)
signal harvested(kind: String)

const Atlas = preload("res://atlas.gd")
const Economy = preload("res://economy.gd")
const Moonstag = preload("res://moonstag.gd")
const LABEL_FONT = preload("res://assets/Barlow-SemiBold.ttf")
const PALE := Color("f8e7c2")
const GOLD := Color("efb85c")
const TEAL := Color("91d8c3")
const WOOD := Color("684a45")
const DARK_WOOD := Color("463437")
const STONE := Color("6a6d7b")
const FARM_ORIGIN := Vector3(172, 4, 0)
const FORGE_ORIGIN := Vector3(-172, 4, 0)
const ARRIVAL := Vector3(0, 0.04, 11.3)
const EXIT := Vector3(0, 0.04, 14.1)
const INTERACT_RADIUS := 2.55
const CROPS: Array[Vector3] = [
	Vector3(-5, 0, 2), Vector3(-5, 0, -1), Vector3(-5, 0, -4),
	Vector3(-12, 0, -4), Vector3(-12, 0, -10)
]
const ANIMAL_HOME := Vector3(7, 0.06, -7.0)

var area := "field"
var economy := Economy.new()

var _farm_gate := Vector3.INF
var _forge_gate := Vector3.INF
var _spawn := Vector3.ZERO
var _field_title := "Vespervale"
var _signs: Node3D
var _farm: Node3D
var _forge: Node3D
var _animal: Moonstag
var _following := 0.0
var _charts: Dictionary = {}
var _stations: Dictionary = {"farm": [], "forge": []}
var _obstacles: Dictionary = {"farm": [], "forge": []}
var _materials: Dictionary = {}
var _meshes: Dictionary = {}
var _crop_models: Array[Node3D] = []
var _crop_stages: Array[int] = []
var _crop_refresh := 0.0


func setup(world, map_id: String, companion_id: String) -> void:
	set_companion(companion_id)
	area = "field"
	_field_title = Atlas.entry(map_id).name
	_spawn = world.spawn_position()
	_farm_gate = _find_gate(world, -1.0)
	_forge_gate = _find_gate(world, 1.0)
	if is_instance_valid(_signs):
		remove_child(_signs)
		_signs.queue_free()
	_signs = Node3D.new()
	_signs.name = "CampTravelSigns"
	add_child(_signs)
	_field_sign(_farm_gate, "Farm Lane", TEAL, -1.0)
	_field_sign(_forge_gate, "Emberforge", GOLD, 1.0)
	if not is_instance_valid(_farm):
		_farm = _build_farm()
		_forge = _build_forge()
		_charts.farm = _draw_chart("farm")
		_charts.forge = _draw_chart("forge")
	_show_area()
	_update_crops()


func set_companion(companion_id: String) -> void:
	economy.set_companion(companion_id)
	if not is_instance_valid(_farm):
		return
	if is_instance_valid(_animal) and _animal.companion_id == companion_id:
		return
	if is_instance_valid(_animal):
		_animal.hide()
		_animal.queue_free()
	_make_animal(_farm, companion_id)


func farm_gate() -> Vector3:
	return _farm_gate


func forge_gate() -> Vector3:
	return _forge_gate


func return_gate() -> Vector3:
	return _origin_for(area) + EXIT if area != "field" else Vector3.INF


func farm_crop_targets() -> Array[Vector3]:
	if area != "farm":
		return []
	var ready: Array[Vector3] = []
	var beds: Array[Vector3] = []
	for station: Dictionary in _stations.farm:
		if station.id != "crop" or Economy.BED_KINDS[station.bed] != "sunroot":
			continue
		beds.append(station.position)
		if economy.bed_stage(station.bed) == 3:
			ready.append(station.position)
	return ready if not ready.is_empty() else beds


func targets() -> Array[Vector3]:
	var points: Array[Vector3] = []
	if area == "field":
		if _farm_gate.is_finite():
			points.append(_farm_gate)
		if _forge_gate.is_finite():
			points.append(_forge_gate)
		return points
	for station: Dictionary in _stations[area]:
		points.append(station.position)
	return points


func chart_bounds() -> Rect2i:
	if area == "field":
		return Rect2i()
	var center := _origin_for(area)
	return Rect2i(int(center.x) - 17, int(center.z) - 17, 34, 34)


func chart_texture() -> ImageTexture:
	return _charts.get(area)


func mount_spot(pos: Vector3) -> Vector3:
	if area == "field":
		return Vector3.INF
	var origin := _origin_for(area)
	var offset := pos - origin
	if absf(offset.x) >= 15.4 or absf(offset.z) >= 15.1 or absf(offset.y) > 1.05:
		return Vector3.INF
	var clearance := AABB(Vector3(offset.x - 0.50, 0.08, offset.z - 0.50), Vector3(1, 2.48, 1))
	for obstacle: AABB in _obstacles[area]:
		if clearance.intersects(obstacle):
			return Vector3.INF
	return Vector3(pos.x, origin.y + 0.04, pos.z)


func tick(delta: float, pos: Vector3) -> void:
	if area == "field":
		return
	var local := pos - _origin_for(area)
	if local.y < -3.0 or absf(local.x) > 17 or absf(local.z) > 17:
		traveled.emit(_origin_for(area) + ARRIVAL)
		return
	if area != "farm":
		return
	_crop_refresh -= delta
	if _crop_refresh <= 0.0:
		_crop_refresh = 0.33
		_update_crops()
	var destination := ANIMAL_HOME
	_following = maxf(0.0, _following - delta)
	if _following > 0.0:
		destination = Vector3(clampf(local.x, 4.9, 10.4), ANIMAL_HOME.y, clampf(local.z, -10.3, -4.0))
	var offset := destination - _animal.position
	var pace := 0.0
	if offset.length_squared() > 0.04:
		_animal.rotation.y = lerp_angle(_animal.rotation.y, atan2(-offset.x, -offset.z), minf(delta * 7.0, 1.0))
		_animal.position = _animal.position.move_toward(destination, delta * 2.4)
		pace = 0.65
	_animal.animate(delta, pace)


func hint(pos: Vector3) -> String:
	var station := _nearest(pos)
	if station.is_empty():
		return ""
	var action: String = station.id
	match action:
		"farm":
			return GameLocale.text("G  Travel to Farm Lane")
		"forge":
			return GameLocale.text("G  Travel to Emberforge")
		"return":
			return GameLocale.text("G  Return to %s") % GameLocale.text(_field_title)
		"crop":
			return economy.bed_hint(station.bed)
		"sell":
			return GameLocale.text("G  Sell produce and hardwood  ·  %d gold") % economy.sell_value()
		"feed":
			return economy.feed_hint()
		"repair":
			return GameLocale.text("G  Repair weapon  ·  %d gold  ·  %d/%d durability") % [Economy.REPAIR_COST, economy.durability, Economy.DURABILITY_MAX]
		"upgrade":
			if economy.weapon_level == Economy.LEVEL_MAX:
				return GameLocale.text("Weapon fully upgraded  ·  Level %d") % Economy.LEVEL_MAX
			return GameLocale.text("G  Upgrade weapon  ·  %d gold  ·  Level %d → %d") % [economy.upgrade_cost(), economy.weapon_level, economy.weapon_level + 1]
		"trailcraft":
			if economy.trailcraft:
				return GameLocale.text("Trailcraft learned  ·  −15% walking light use")
			return GameLocale.text("G  Learn Trailcraft  ·  %d gold  ·  −15%% walking light use") % Economy.STRIDE_COST
		"harvest_lore":
			if economy.harvest_lore:
				return GameLocale.text("Harvest Lore learned  ·  +1 food from each harvest")
			return GameLocale.text("G  Learn Harvest Lore  ·  %d gold  ·  +1 food per harvest") % Economy.LORE_COST
	return ""


func interact(pos: Vector3) -> bool:
	var station := _nearest(pos)
	if station.is_empty():
		return false
	var action: String = station.id
	match action:
		"farm", "forge":
			area = action
			_show_area()
			traveled.emit(_origin_for(area) + ARRIVAL)
			notice.emit(GameLocale.text("Farm Lane  ·  Follow the path to beds, orchard and stable." if area == "farm"
				else "Emberforge  ·  Follow the paving to the smithy."))
		"return":
			var gate := farm_gate() if area == "farm" else forge_gate()
			area = "field"
			_show_area()
			traveled.emit(gate if gate.is_finite() else _spawn)
			notice.emit(GameLocale.text("Returned to %s.") % GameLocale.text(_field_title))
		"crop":
			var result: Dictionary = economy.tend_bed(station.bed)
			_update_crops()
			notice.emit(result.copy)
			if result.has("harvested"):
				harvested.emit(result.harvested)
		"sell":
			notice.emit(economy.sell_produce())
		"feed":
			_following = 9.0
			notice.emit(economy.feed_companion())
		"repair":
			notice.emit(economy.repair_weapon())
		"upgrade":
			notice.emit(economy.upgrade_weapon())
		"trailcraft":
			notice.emit(economy.buy_trailcraft())
		"harvest_lore":
			notice.emit(economy.buy_harvest_lore())
	return true


func _nearest(pos: Vector3) -> Dictionary:
	var stations: Array = [
		{"id": "farm", "position": _farm_gate},
		{"id": "forge", "position": _forge_gate},
	] if area == "field" else _stations[area]
	var best: Dictionary = {}
	var distance := INTERACT_RADIUS * INTERACT_RADIUS
	for station: Dictionary in stations:
		var position: Vector3 = station.position
		if position.is_finite():
			var candidate := pos.distance_squared_to(position)
			if candidate < distance:
				best = station
				distance = candidate
	return best


func _find_gate(world, side: float) -> Vector3:
	for offset in [Vector2(4.5, 1.5), Vector2(5.0, 3.5), Vector2(3.5, 5.0), Vector2(5.5, -1.5), Vector2(2.6, 0.9)]:
		var candidate := _spawn + Vector3(side * offset.x, 0, offset.y)
		var spot: Vector3 = world.mount_spot(candidate)
		if spot.is_finite() and (spot.x - _spawn.x) * side > 1.4:
			return spot
	return Vector3.INF


func _field_sign(point: Vector3, title: String, color: Color, side: float) -> void:
	if not point.is_finite():
		return
	var base := point - Vector3(0, 0.04, 0)
	var heading := (_spawn - point).slide(Vector3.UP).normalized()
	var post := Node3D.new()
	post.position = base + Vector3(side * 0.41, 0, -0.46)
	post.rotation.y = atan2(heading.x, heading.z)
	_signs.add_child(post)
	_signpost(post, Vector3.ZERO, title, color)
	_box(post, Vector3(0, 1.92, 0), Vector3(0.64, 0.55, 0.14), DARK_WOOD)
	_crest(post, Vector3(0, 1.94, 0.13), "farm" if side < 0.0 else "forge")
	_box(_signs, base + Vector3(0, 0.012, 0.25), Vector3(0.78, 0.04, 0.85), color.darkened(0.18))
	for step in 3:
		var position := base + Vector3.UP * 0.015 + heading * (0.85 + 0.65 * step)
		_box(_signs, position, Vector3(0.31, 0.04, 0.31), color.darkened(0.26 + step * 0.09))


func _show_area() -> void:
	_signs.visible = area == "field"
	_farm.visible = area == "farm"
	_forge.visible = area == "forge"


func _draw_chart(place: String) -> ImageTexture:
	var chart := Image.create_empty(34, 34, false, Image.FORMAT_RGB8)
	chart.fill(Color("272d3a"))
	var farm := place == "farm"
	var ground := Color("687b5e") if farm else Color("6a657a")
	var path := Color("c2a475") if farm else Color("9e93a1")
	var wall := Color("403a49")
	var edge := Color("5c4b59")
	chart.fill_rect(Rect2i(1, 1, 32, 32), edge)
	chart.fill_rect(Rect2i(2, 2, 30, 30), ground)
	chart.fill_rect(Rect2i(15, 5 if farm else 15, 4, 26 if farm else 16), path)
	chart.fill_rect(Rect2i(7, 14, 20, 2) if farm else Rect2i(7, 16, 20, 3), path)
	if farm:
		chart.fill_rect(Rect2i(8, 6, 2, 9), path)
	for obstacle: AABB in _obstacles[place]:
		var start := Vector2i(floori(obstacle.position.x), floori(obstacle.position.z)) + Vector2i(17, 17)
		var finish := Vector2i(ceili(obstacle.end.x), ceili(obstacle.end.z)) + Vector2i(17, 17)
		var mark := Rect2i(start, finish - start).intersection(Rect2i(2, 2, 30, 30))
		if mark.has_area():
			chart.fill_rect(mark, wall)
	for station: Dictionary in _stations[place]:
		var local: Vector3 = station.position - _origin_for(place)
		var point := Vector2i(floori(local.x), floori(local.z)) + Vector2i(17, 17)
		chart.set_pixelv(point, PALE if station.id == "return" else (TEAL if farm else GOLD))
	return ImageTexture.create_from_image(chart)


func _origin_for(place: String) -> Vector3:
	return FARM_ORIGIN if place == "farm" else FORGE_ORIGIN


func _new_area(place: String) -> Node3D:
	var island := Node3D.new()
	island.name = "FarmLane" if place == "farm" else "Emberforge"
	island.position = _origin_for(place)
	add_child(island)
	_station(place, "return", EXIT)
	_portal(island, EXIT - Vector3(0, 0.04, 0), TEAL if place == "farm" else GOLD)
	return island


func _station(place: String, action: String, local: Vector3, bed := -1) -> void:
	_stations[place].append({"id": action, "position": _origin_for(place) + local, "bed": bed})


func _build_farm() -> Node3D:
	var farm := _new_area("farm")
	_island_ground(farm, "farm", Color("59784f"), Color("50684c"), Color("665249"))
	_path(farm, Rect2(-1.65, -12, 3.3, 26), Color("bb9a68"))
	_path(farm, Rect2(-10.2, -3.1, 18.9, 2.0), Color("a5815a"))
	_path(farm, Rect2(-9.2, -11.9, 1.65, 10.0), Color("a5815a"))

	_arrival_arch(farm, "farm", "Farm Lane", TEAL)
	_signpost(farm, Vector3(-2.4, 0, 4.7), "Sunroot Beds", TEAL, 2.15)
	_signpost(farm, Vector3(-9.3, 0, -2.8), "Moonapple Orchard", TEAL, 2.5)
	_market_stall(farm, Vector3(6.3, 0, 4.1))
	_station("farm", "sell", Vector3(5.8, 0.04, 6.0))
	_stable(farm, Vector3(7.8, 0, -8.7))
	_station("farm", "feed", Vector3(7.55, 0.04, -2.8))
	_make_animal(farm, "cloud_hare" if economy.companion_title() == "Cloud Hare" else "moonstag")

	for bed in CROPS.size():
		var base := CROPS[bed]
		var orchard := bed >= 3
		var soil_size := Vector3(2.7, 0.18, 2.2) if orchard else Vector3(3.1, 0.18, 1.7)
		_solid(farm, "farm", base + Vector3.UP * 0.07, soil_size, Color("604438"))
		for edge in [-1, 1]:
			_box(farm, base + Vector3(0, 0.16, soil_size.z * 0.5 * edge), Vector3(soil_size.x, 0.15, 0.10), Color("a27852"))
		var crop := Node3D.new()
		crop.position = base
		farm.add_child(crop)
		_crop_models.append(crop)
		_crop_stages.append(-1)
		_station("farm", "crop", base + Vector3(2.0, 0.04, 0), bed)

	_box(farm, Vector3(11.0, 0.07, 8.0), Vector3(5.8, 0.22, 3.0), Color("6ea39c"))
	_box(farm, Vector3(11.2, 0.09, 8.3), Vector3(5.2, 0.24, 2.62), Color("7cbcaa"))
	for root in [Vector3(-13, 0, 7), Vector3(-12.8, 0, 11.3), Vector3(13, 0, -10.5), Vector3(-5, 0, -12.5)]:
		_tree(farm, root, 0.85, Color("78975d"), false)
	_fence(farm, "farm", Vector3(-13.65, 0, -12.3), Vector3(-9.5, 0, -12.3))
	_fence(farm, "farm", Vector3(-13.65, 0, -12.3), Vector3(-13.65, 0, -3.2))
	for index in 39:
		var x := float(posmod(index * 103, 251)) * 0.112 - 14.0
		var z := float(posmod(index * 67, 267)) * 0.11 - 14
		if (absf(x) > 2.7 and z > 7.3 and x < 7.5) or z < -12.7:
			_flower(farm, Vector3(x, 0, z), index)
	return farm


func _build_forge() -> Node3D:
	var forge := _new_area("forge")
	_island_ground(forge, "forge", Color("666578"), Color("575366"), Color("4b4255"))
	_path(forge, Rect2(-2.4, -1.7, 4.8, 16), Color("878599"))
	_path(forge, Rect2(-9.7, -1.1, 19.4, 3.0), Color("77768b"))
	_arrival_arch(forge, "forge", "Emberforge", GOLD)
	_smithy(forge)
	for x in [-11.5, 11.5]:
		_lamp(forge, Vector3(x, 0, 3.8), GOLD)
		for index in 4:
			var side := signf(x)
			var stone := Vector3(x + side * float(index % 2), 0.34, -1.4 - index * 2.3)
			_box(forge, stone, Vector3(2 - 0.24 * index, 0.95, 1.40), Color("777587"))
			_box(forge, stone + Vector3.UP * 0.52, Vector3(1.2, 0.4, 1.0), Color("93879a"))
	_station("forge", "repair", Vector3(-4.6, 0.04, -2.5))
	_station("forge", "upgrade", Vector3(4.6, 0.04, -2.5))
	_station("forge", "trailcraft", Vector3(-2.0, 0.04, -7.15))
	_station("forge", "harvest_lore", Vector3(2.0, 0.04, -7.15))
	return forge


func _island_ground(root: Node3D, place: String, ground: Color, edge: Color, bank: Color) -> void:
	_box(root, Vector3(0, -1.0, 0), Vector3(32.0, 2.0, 32.0), ground)
	_collision(root, Vector3(0, -1.0, 0), Vector3(32.0, 2.0, 32.0))
	for x in range(-15, 16, 3):
		for z in range(-15, 16, 3):
			var variation := float(posmod(x * 37 + z * 13, 11)) * 0.009
			_box(root, Vector3(x, -0.06, z), Vector3(2.95, 0.13, 2.95), ground.lightened(variation))
	_box(root, Vector3(0, -2.8, 0), Vector3(30, 1.9, 30), bank)
	_box(root, Vector3(0, -4.15, 0), Vector3(25, 1.3, 25), bank.darkened(0.20))
	_box(root, Vector3(0, -5.25, 0), Vector3(18, 1.2, 16), bank.darkened(0.35))
	for side in [-1.0, 1.0]:
		for step in range(-15, 16, 3):
			var heft := 1.25 + float(posmod(step * 7, 5)) * 0.17
			_box(root, Vector3(side * 15.1, -0.85, step), Vector3(2.4, 2.05, 2.84), bank)
			_box(root, Vector3(step, -0.95, side * 15.1), Vector3(2.85, 2.2, 2.2), bank)
			_box(root, Vector3(side * 15.55, 0.48, step), Vector3(1.0, heft, 2.95), edge)
			_box(root, Vector3(step, 0.45, side * 15.55), Vector3(2.95, heft, 1.0), edge)
		_solid(root, place, Vector3(side * 15.88, 1.20, 0), Vector3(0.35, 2.8, 31.9))
		_solid(root, place, Vector3(0, 1.20, side * 15.88), Vector3(31.9, 2.8, 0.35))


func _path(root: Node3D, rect: Rect2, color: Color) -> void:
	var center := rect.get_center()
	_box(root, Vector3(center.x, 0.016, center.y), Vector3(rect.size.x, 0.03, rect.size.y), color)
	for x in range(ceili(rect.size.x)):
		for z in range(ceili(rect.size.y)):
			var footprint := rect.position + Vector2(x + 0.46, z + 0.46)
			if rect.grow(-0.38).has_point(footprint) and posmod(x * 7 + z * 13, 4) != 0:
				var tint := color.lightened(float(posmod(x * 11 + z * 17, 11)) * 0.012)
				_box(root, Vector3(footprint.x, 0.032, footprint.y), Vector3(0.88, 0.02, 0.88), tint)


func _arrival_arch(root: Node3D, place: String, title: String, color: Color) -> void:
	var z := 7.9
	var beam := DARK_WOOD if place == "farm" else Color("503b4b")
	for side in [-1.0, 1.0]:
		var x: float = 2.24 * side
		_solid(root, place, Vector3(x, 1.63, z), Vector3(0.30, 3.25, 0.4), beam)
		_box(root, Vector3(x, 0.23, z), Vector3(0.64, 0.46, 0.64), STONE)
		_box(root, Vector3(x, 2.81, z), Vector3(0.40, 0.14, 0.46), color.darkened(0.18))
	_box(root, Vector3(0, 3.21, z), Vector3(4.9, 0.67, 0.33), beam)
	_box(root, Vector3(0, 3.56, z), Vector3(5.05, 0.10, 0.43), color.darkened(0.22))
	_box(root, Vector3(0, 3.64, z), Vector3(0.85, 0.70, 0.38), beam)
	_crest(root, Vector3(0, 3.73, z + 0.24), place)
	_label(root, Vector3(0, 3.21, z + 0.20), title, color, 64)


func _portal(root: Node3D, base: Vector3, color: Color) -> void:
	for side in [-1.0, 1.0]:
		var x: float = side * 1.3
		_box(root, base + Vector3(x, 0.15, 0), Vector3(0.75, 0.38, 0.72), STONE)
		_box(root, base + Vector3(x, 1.55, 0), Vector3(0.45, 2.8, 0.42), WOOD)
		_box(root, base + Vector3(x, 2.6, -0.05), Vector3(0.56, 0.17, 0.50), color)
		_box(root, base + Vector3(x, 2.96, 0), Vector3(0.65, 0.19, 0.64), DARK_WOOD)
	_box(root, base + Vector3(0, 3.01, 0), Vector3(2.65, 0.27, 0.4), DARK_WOOD)
	_box(root, base + Vector3(0, 3.2, 0), Vector3(1.32, 0.24, 0.40), WOOD)
	_label(root, base + Vector3(0, 2.72, -0.29), "RETURN GATE", color, 44)


func _signpost(root: Node3D, base: Vector3, title: String, color: Color, width := 1.78) -> void:
	_box(root, base + Vector3(0, 0.11, 0), Vector3(0.63, 0.24, 0.5), STONE)
	_box(root, base + Vector3(0, 0.77, 0), Vector3(0.14, 1.43, 0.15), WOOD)
	_box(root, base + Vector3(0, 1.40, 0), Vector3(width, 0.55, 0.14), DARK_WOOD)
	_box(root, base + Vector3(0, 1.68, 0), Vector3(width + 0.13, 0.055, 0.20), color)
	_label(root, base + Vector3(0, 1.40, 0.083), title, color, 35)


func _market_stall(root: Node3D, base: Vector3) -> void:
	_solid(root, "farm", base + Vector3(0, 0.52, 0), Vector3(4.3, 0.98, 1.7), WOOD)
	_box(root, base + Vector3(0, 1.06, 0), Vector3(4.65, 0.19, 2.0), Color("aa785c"))
	for x in [-2.00, 2.00]:
		_solid(root, "farm", base + Vector3(x, 1.45, -0.66), Vector3(0.22, 2.9, 0.21), DARK_WOOD)
	for step in 8:
		var stripe := Color("d9b17f") if step % 2 == 0 else Color("527a69")
		var center := base + Vector3(float(step) * 0.60 - 2.1, 2.74, 0)
		_box(root, center, Vector3(0.62, 0.13, 2.9), stripe)
		_box(root, center + Vector3(0, -0.17, 1.41), Vector3(0.62, 0.24, 0.12), stripe)
	_signpost(root, base + Vector3(2.3, 0, 1.72), "Produce Market", GOLD, 2.40)
	for index in 3:
		var crate := base + Vector3(-1.5 + 1.5 * index, 1.28, 0.05)
		_box(root, crate, Vector3(0.89, 0.32, 0.86), DARK_WOOD)
		for cell in 4:
			_box(root, crate + Vector3(-0.18 + 0.32 * (cell % 2), 0.20, -0.18 + 0.32 * (cell >> 1)), Vector3(0.19, 0.24, 0.19), GOLD if index == 1 else TEAL)


func _stable(root: Node3D, base: Vector3) -> void:
	var red := Color("98665e")
	var trim := Color("d0ac7d")
	_solid(root, "farm", base + Vector3(0, 1.53, -2.5), Vector3(7.0, 3.06, 0.28), red)
	for side in [-1.0, 1.0]:
		_solid(root, "farm", base + Vector3(side * 3.37, 1.53, 0), Vector3(0.27, 3.06, 5.3), red)
		_box(root, base + Vector3(side * 3.36, 1.53, 2.58), Vector3(0.24, 3.1, 0.23), trim)
		_solid(root, "farm", base + Vector3(side * 2.68, 1.53, 2.49), Vector3(1.85, 3.06, 0.26), red)
		_box(root, base + Vector3(side * 2.57, 1.55, 2.66), Vector3(0.70, 0.82, 0.12), Color("513f46"))
		_box(root, base + Vector3(side * 2.57, 1.09, 2.74), Vector3(0.86, 0.12, 0.24), trim)
		_fence(root, "farm", base + Vector3(side * 3.34, 0, 2.6), base + Vector3(side * 3.34, 0, 5.1))
	_box(root, base + Vector3(0, 2.88, 2.6), Vector3(7.22, 0.31, 0.29), trim)
	_roof(root, base, 8.0, 6.05, 3.06, Color("574656"))
	_label(root, base + Vector3(0, 3.14, 2.86), "STABLE", PALE, 44)
	_box(root, base + Vector3(0, 0.045, 1.90), Vector3(3.3, 0.08, 4.3), Color("a7895d"))
	_fence(root, "farm", base + Vector3(-3.35, 0, 5.1), base + Vector3(3.35, 0, 5.1))
	_signpost(root, base + Vector3(0, 0, 5.58), "Hail & Feed", TEAL, 2.1)
	_box(root, base + Vector3(-2.1, 0.26, 1.73), Vector3(1.65, 0.54, 0.89), Color("ac8156"))
	_box(root, base + Vector3(-2.1, 0.56, 1.73), Vector3(1.49, 0.11, 0.76), Color("d2b65e"))


func _fence(root: Node3D, place: String, start: Vector3, finish: Vector3) -> void:
	var difference := finish - start
	var center := (start + finish) * 0.5
	var footprint := difference.abs() + Vector3(0.16, 0, 0.16)
	_solid(root, place, center + Vector3(0, 0.64, 0), footprint + Vector3(0, 1.28, 0))
	for height in [0.40, 0.84]:
		_box(root, center + Vector3.UP * height, footprint + Vector3(0, 0.15, 0), Color("9b7958"))
	var posts := ceili(difference.length() / 1.65)
	for post in posts + 1:
		var position := start.lerp(finish, float(post) / posts)
		_box(root, position + Vector3.UP * 0.53, Vector3(0.17, 1.11, 0.17), WOOD)


func _make_animal(root: Node3D, companion_id: String) -> void:
	_animal = Moonstag.new()
	_animal.companion_id = companion_id
	_animal.position = ANIMAL_HOME
	_animal.rotation.y = PI
	root.add_child(_animal)


func _smithy(root: Node3D) -> void:
	var wall := Color("5c4b62")
	var iron := Color("352934")
	var stone := Color("a18d83")
	var base := Vector3(0, 0, -6.05)
	_box(root, base + Vector3(0, 0.054, 0), Vector3(17.1, 0.11, 10.27), STONE)
	_solid(root, "forge", base + Vector3(0, 2.3, -4.95), Vector3(16.25, 4.60, 0.65), wall)
	for side in [-1.0, 1.0]:
		_solid(root, "forge", base + Vector3(side * 8.06, 2.3, 0), Vector3(0.68, 4.60, 10.45), wall)
		_solid(root, "forge", base + Vector3(side * 6.9, 2.3, 4.83), Vector3(2.75, 4.60, 0.70), wall)
		for height in [0.22, 1.03, 3.98]:
			_box(root, base + Vector3(side * 6.88, height, 5.22), Vector3(2.8, 0.18, 0.30), stone)
		_box(root, base + Vector3(side * 5.65, 2.32, 5.22), Vector3(0.36, 4.67, 0.38), iron)
		for course in 5:
			var height := 0.76 + 0.62 * course
			_box(root, base + Vector3(side * (6.88 + 0.16 * (course % 2)), height, 5.22), Vector3(2.14, 0.038, 0.057), iron.lightened(0.12))
		_box(root, base + Vector3(side * 7.08, 2.59, 5.29), Vector3(1.15, 1.98, 0.09), Color("753d4f"))
		_box(root, base + Vector3(side * 7.08, 3.60, 5.32), Vector3(1.39, 0.14, 0.12), GOLD.darkened(0.28))
		_box(root, base + Vector3(side * 7.08, 2.49, 5.35), Vector3(0.45, 1.02, 0.08), GOLD.darkened(0.12))
		_box(root, base + Vector3(side * 7.08, 2.74, 5.36), Vector3(0.77, 0.33, 0.08), GOLD.darkened(0.12))
		_lamp(root, base + Vector3(side * 5.0, 0.0, 6.35), GOLD)
	_box(root, base + Vector3(0, 4.36, 4.92), Vector3(16.8, 0.53, 0.68), iron)
	_roof(root, base, 17.9, 11.18, 4.5, Color("554352"))
	_label(root, base + Vector3(0, 4.35, 5.38), "EMBERFORGE", GOLD, 60)
	for side in [-1.0, 1.0]:
		_diag_brace(root, base + Vector3(side * 6, 3.12, 5.35), base + Vector3(side * 4.78, 4.19, 5.35), iron)
	for side in [-1.0, 1.0]:
		var bench := base + Vector3(side * 4.6, 0, 1.38)
		_solid(root, "forge", bench + Vector3(0, 0.48, 0), Vector3(3.3, 0.95, 1.6), DARK_WOOD)
		_box(root, bench + Vector3(0, 0.98, 0), Vector3(3.58, 0.17, 1.84), Color("8f6e63"))
		for post in [-1.44, 1.44]:
			_box(root, bench + Vector3(post, 0.51, 0.83), Vector3(0.19, 0.96, 0.15), WOOD.lightened(0.08))
		for band in [0.25, 0.68]:
			_box(root, bench + Vector3(0, band, 0.83), Vector3(3.25, 0.10, 0.11), WOOD)
		if side < 0.0:
			_box(root, bench + Vector3(0, 1.15, 0.04), Vector3(0.77, 0.28, 0.48), iron)
			_box(root, bench + Vector3(0, 1.39, 0.04), Vector3(1.25, 0.25, 0.61), stone)
			_label(root, bench + Vector3(0, 2.12, 0.13), "REPAIR", PALE, 38)
		else:
			_box(root, bench + Vector3(0, 1.11, 0.02), Vector3(1.05, 0.2, 0.21), iron)
			_box(root, bench + Vector3(0.34, 1.21, 0.02), Vector3(0.18, 0.08, 0.55), GOLD)
			_box(root, bench + Vector3(0.75, 1.20, 0.02), Vector3(0.71, 0.09, 0.15), stone)
			_label(root, bench + Vector3(0, 2.12, 0.13), "UPGRADE", GOLD, 38)
	_furnace(root, base + Vector3(-5.5, 0, -2.8))
	_tool_rack(root, base + Vector3(5.6, 0, -4.55))
	_light(root, base + Vector3(4.7, 3.13, -0.50), Color("f6ae7b"), 0.9, 6.5)
	_light(root, base + Vector3(0, 2.7, -3.0), Color("e4c4a9"), 0.65, 6.0)
	var counter := base + Vector3(0, 0, -2.91)
	_solid(root, "forge", counter + Vector3(0, 0.49, 0), Vector3(4.3, 0.98, 1.23), WOOD)
	_box(root, counter + Vector3(0, 1.00, 0), Vector3(4.51, 0.18, 1.55), Color("9f7665"))
	_box(root, counter + Vector3(0, 1.12, 0), Vector3(1.15, 0.09, 0.76), TEAL.darkened(0.30))
	_box(root, counter + Vector3(0, 1.19, 0.05), Vector3(0.99, 0.08, 0.64), PALE)
	_box(root, counter + Vector3(0, 1.235, 0), Vector3(0.05, 0.04, 0.63), WOOD)
	_label(root, counter + Vector3(-1.1, 2.04, 0.16), "TRAILCRAFT", TEAL, 33)
	_label(root, counter + Vector3(1.18, 2.04, 0.16), "HARVEST LORE", TEAL, 33)
	_box(root, counter + Vector3(1.2, 1.12, 0), Vector3(0.98, 0.12, 0.70), GOLD)
	_box(root, counter + Vector3(1.2, 1.20, 0.04), Vector3(0.83, 0.08, 0.56), PALE)


func _tool_rack(root: Node3D, base: Vector3) -> void:
	_box(root, base + Vector3(0, 2.23, 0), Vector3(3.4, 1.95, 0.22), DARK_WOOD)
	for plank in [-0.72, 0.18, 0.68]:
		_box(root, base + Vector3(0, 2.22 + plank, 0.14), Vector3(3.35, 0.09, 0.06), WOOD)
	for tool in 4:
		var x := -1.2 + tool * 0.79
		var handle := _box(root, base + Vector3(x, 2.10, 0.21), Vector3(0.13, 0.97, 0.13), Color("af865d"))
		handle.rotation.z = 0.11 * (tool - 1.5)
		_box(root, base + Vector3(x - 0.08, 2.53, 0.24), Vector3(0.47, 0.24, 0.18), Color("a391a7"))
	_box(root, base + Vector3(0, 0.77, 0.25), Vector3(3.6, 0.19, 0.55), WOOD)
	for ingot in 6:
		_box(root, base + Vector3(-1.28 + 0.50 * ingot, 0.92, 0.30), Vector3(0.33, 0.16, 0.36), Color("b39181"))


func _furnace(root: Node3D, base: Vector3) -> void:
	_solid(root, "forge", base + Vector3(0, 1.15, 0), Vector3(3.6, 2.30, 2.6), STONE)
	_box(root, base + Vector3(0, 2.22, 0), Vector3(3.75, 0.46, 2.72), Color("68606c"))
	_box(root, base + Vector3(0, 3.45, -0.38), Vector3(1.66, 3.2, 1.35), Color("716675"))
	_box(root, base + Vector3(0, 5.03, -0.38), Vector3(1.92, 0.21, 1.67), Color("4d444f"))
	_box(root, base + Vector3(0, 0.93, 1.32), Vector3(2.10, 1.33, 0.16), Color("372a33"))
	for coal in 5:
		var ember := base + Vector3(-0.72 + 0.35 * coal, 0.50 + 0.17 * (coal % 3), 1.46)
		_box(root, ember, Vector3(0.31, 0.24, 0.16), Color("ff7549"), 1.5)
	_light(root, base + Vector3(0, 1.38, 1.84), Color("ff935f"), 2.35, 9.2)


func _roof(root: Node3D, base: Vector3, width: float, depth: float, height: float, color: Color) -> void:
	for course in 7:
		var layer := height + course * 0.21
		var z_span := depth - course * (depth - 0.6) / 7.0
		var tint := color.lightened(0.035 * (course % 3))
		_box(root, base + Vector3(0, layer, 0), Vector3(width, 0.28, z_span), tint)
		for cap in [-1.0, 1.0]:
			_box(root, base + Vector3(cap * width * 0.495, layer, 0), Vector3(0.19, 0.31, z_span + 0.08), WOOD)
	_box(root, base + Vector3(0, height + 1.52, 0), Vector3(width + 0.12, 0.22, 0.74), DARK_WOOD)


func _diag_brace(root: Node3D, start: Vector3, finish: Vector3, color: Color) -> void:
	var brace := _box(root, (start + finish) * 0.5, Vector3(0.25, start.distance_to(finish), 0.21), color)
	brace.rotation.z = atan2(-(finish.x - start.x), finish.y - start.y)


func _update_crops() -> void:
	for bed in _crop_models.size():
		var stage := economy.bed_stage(bed)
		if stage == _crop_stages[bed]:
			continue
		_crop_stages[bed] = stage
		var model := _crop_models[bed]
		for child in model.get_children():
			model.remove_child(child)
			child.queue_free()
		if stage == 0:
			for furrow in [-1, 0, 1]:
				_box(model, Vector3(furrow * 0.62, 0.18, 0), Vector3(0.19, 0.08, 1.05), Color("46352d"))
		elif bed >= 3:
			var heights := [0.0, 0.31, 0.62, 1.0]
			_tree(model, Vector3(0, 0.17, 0), heights[stage], Color("527f60"), stage == 3)
		else:
			_sunroots(model, stage)


func _sunroots(parent: Node3D, stage: int) -> void:
	for offset in [-0.90, 0.0, 0.90]:
		var base := Vector3(offset, 0.18, 0)
		var height := 0.12 + stage * 0.13
		_box(parent, base + Vector3(0, height * 0.50, 0), Vector3(0.10, height, 0.10), Color("719851"))
		for side in [-1.0, 1.0]:
			_box(parent, base + Vector3(side * (0.065 + stage * 0.055), height * 0.81, 0), Vector3(height * 0.62, 0.09, 0.14), Color("86b264"))
			_box(parent, base + Vector3(side * (0.11 + stage * 0.065), height * 0.95, 0.03), Vector3(height * 0.37, 0.09, 0.16), Color("a6c573"))
		if stage == 3:
			_box(parent, base + Vector3(0, 0.11, 0.02), Vector3(0.32, 0.23, 0.31), GOLD, 0.23)


func _tree(root: Node3D, base: Vector3, factor: float, color: Color, fruit: bool) -> void:
	_box(root, base + Vector3(0, 1.1, 0) * factor, Vector3(0.36, 2.2, 0.39) * factor, WOOD)
	_box(root, base + Vector3(0, 2.16, 0) * factor, Vector3(1.96, 0.87, 1.63) * factor, color.darkened(0.06))
	_box(root, base + Vector3(-0.34, 2.82, -0.14) * factor, Vector3(1.48, 0.86, 1.37) * factor, color)
	_box(root, base + Vector3(0.42, 2.66, 0.25) * factor, Vector3(1.36, 0.72, 1.37) * factor, color.lightened(0.08))
	_box(root, base + Vector3(-0.36, 3.34, 0.03) * factor, Vector3(0.69, 0.36, 0.71) * factor, color.lightened(0.14))
	if fruit:
		for offset in [Vector3(-0.67, 2.16, 0.91), Vector3(0.55, 2.28, 0.95), Vector3(0.84, 2.45, -0.76), Vector3(-1.0, 2.12, -0.46)]:
			_box(root, base + offset * factor, Vector3(0.27, 0.30, 0.25) * factor, Color("d7759a"), 0.38)


func _flower(root: Node3D, base: Vector3, index: int) -> void:
	var height := 0.13 + float(index % 5) * 0.055
	_box(root, base + Vector3.UP * height * 0.5, Vector3(0.04, height, 0.04), Color("638544"))
	var petals := Color("d38196") if index % 3 == 0 else Color("e6b366")
	_box(root, base + Vector3.UP * height, Vector3(0.14, 0.10, 0.14), petals)


func _lamp(root: Node3D, base: Vector3, color: Color) -> void:
	_box(root, base + Vector3(0, 0.18, 0), Vector3(0.47, 0.36, 0.48), STONE)
	_box(root, base + Vector3(0, 0.93, 0), Vector3(0.16, 1.52, 0.17), DARK_WOOD)
	_box(root, base + Vector3(0, 1.85, 0), Vector3(0.26, 0.37, 0.27), color, 0.9)
	_box(root, base + Vector3(0, 2.08, 0), Vector3(0.43, 0.12, 0.37), DARK_WOOD)
	_light(root, base + Vector3(0, 1.97, 0), color, 0.65, 4.5)


func _light(root: Node3D, center: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = center
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	root.add_child(light)


func _crest(root: Node3D, center: Vector3, place: String) -> void:
	var path := "res://assets/%s-crest.png" % place
	if not ResourceLoader.exists(path):
		return
	var sprite := Sprite3D.new()
	sprite.texture = load(path)
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.pixel_size = 0.008
	sprite.position = center
	root.add_child(sprite)


func _label(root: Node3D, center: Vector3, title: String, color: Color, size: int) -> void:
	var label := Label3D.new()
	label.text = title
	label.font = LABEL_FONT
	label.font_size = size
	label.outline_size = 8
	label.modulate = color
	label.outline_modulate = Color("292431")
	label.pixel_size = 0.0056
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.position = center
	root.add_child(label)


func _solid(root: Node3D, place: String, center: Vector3, size: Vector3, color := Color.TRANSPARENT) -> void:
	if color.a > 0.0:
		_box(root, center, size, color)
	_collision(root, center, size)
	_obstacles[place].append(AABB(center - size * 0.5, size))


func _collision(root: Node3D, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.position = center
	body.add_child(collider)
	root.add_child(body)


func _box(root: Node3D, center: Vector3, size: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	if not _meshes.has(size):
		var shape := BoxMesh.new()
		shape.size = size
		_meshes[size] = shape
	var key := Vector4(color.r, color.g, color.b, glow)
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.92
		if glow > 0.0:
			material.emission_enabled = true
			material.emission = color
			material.emission_energy_multiplier = glow
		_materials[key] = material
	var block := MeshInstance3D.new()
	block.position = center
	block.mesh = _meshes[size]
	block.material_override = _materials[key]
	root.add_child(block)
	return block
