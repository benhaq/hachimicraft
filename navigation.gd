extends Control

const BODY = preload("res://assets/Barlow-SemiBold.ttf")
const CREAM := Color("#fff0d4")
const MUTED := Color("#ddd4e7")
const GOLD := Color("#f7bf78")
const MOON := Color("#a8e7eb")
const EDGE := Color("#8c778e")
const INK := Color("#121221")
const FARM := Color("#c6e595")
const FORGE := Color("#ffc89a")
const MAP_FRAME := Rect2(12, 31, 181, 141)
const NORTH := Vector2.UP
const ELEVATION_HINT := 1.4
const MINE_HINT_RANGE := 4.5

var _chart: ImageTexture
var _bounds: Rect2i
var _crystals: Array[Vector3] = []
var _bridges: Array = []
var _position: Vector3
var _forward := NORTH
var _pilgrimage := false
var _stage := ""
var _farm := Vector3.INF
var _forge := Vector3.INF


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -229
	offset_right = -24
	offset_top = 100
	offset_bottom = 348
	GameLocale.changed.connect(queue_redraw)


func configure(chart: ImageTexture, bounds: Rect2i, crystals: Array[Vector3]) -> void:
	_chart = chart
	_bounds = bounds
	set_crystals(crystals)


func track(position: Vector3, forward: Vector3) -> void:
	var heading := Vector2(forward.x, forward.z)
	if not heading.is_zero_approx():
		_forward = heading.normalized()
	_position = position
	queue_redraw()


func set_crystals(crystals: Array[Vector3]) -> void:
	if _crystals == crystals:
		return
	_crystals = crystals.duplicate()
	queue_redraw()


func set_pilgrimage(active: bool) -> void:
	_pilgrimage = active
	queue_redraw()


func set_stage(label: String) -> void:
	if _stage == label:
		return
	_stage = label
	queue_redraw()


func set_bridges(markers: Array) -> void:
	_bridges = markers.duplicate(true)
	queue_redraw()


func set_facilities(farm: Vector3, forge: Vector3) -> void:
	_farm = farm
	_forge = forge
	offset_bottom = 371 if _farm.is_finite() and _forge.is_finite() else 348
	queue_redraw()


func _draw() -> void:
	if _chart == null or not _bounds.has_area():
		return

	var nearest := _nearest_crystal()
	var chart_bounds := _chart_bounds()
	draw_rect(Rect2(Vector2.ZERO, size), Color("#151423f6"))
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), EDGE, false)
	var map_title := GameLocale.text("EXPEDITION MAP")
	if _stage in ["Farm", "Forge"]:
		map_title = GameLocale.text("%s MAP") % GameLocale.text(_stage).to_upper()
	draw_string(BODY, Vector2(12, 21), map_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, GOLD)
	_draw_arrow(Vector2(171, 15), NORTH, 4.0, 3.0, MUTED)
	draw_string(BODY, Vector2(179, 20), GameLocale.text("N"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MUTED)

	draw_rect(MAP_FRAME, INK)
	draw_texture_rect(_chart, chart_bounds, false, Color("#b5b5c7"))
	draw_rect(MAP_FRAME, EDGE, false)
	for bridge: Dictionary in _bridges:
		var bank := _map_point(bridge.start, chart_bounds)
		var far_bank := _map_point(bridge.end, chart_bounds)
		var color := MOON if bridge.active else GOLD
		draw_line(bank, far_bank, INK, 5.5)
		if bridge.active:
			draw_line(bank, far_bank, color, 2.0)
		else:
			draw_dashed_line(bank, far_bank, color, 2.0, 2.0)
		draw_circle(bank, 1.6, color)
		draw_circle(far_bank, 1.6, color)
	for index in _crystals.size():
		if index != nearest:
			_draw_marker(_map_point(_crystals[index], chart_bounds), false)
	if nearest >= 0:
		_draw_marker(_map_point(_crystals[nearest], chart_bounds), true)
	if _farm.is_finite() and _forge.is_finite():
		_draw_facilities(chart_bounds)
	var player := _map_point(_position, chart_bounds)
	_draw_arrow(player, _forward, 9.0, 6.0, INK)
	_draw_arrow(player, _forward, 6.0, 4.0, CREAM)

	draw_line(Vector2(12, 181.5), Vector2(193, 181.5), EDGE)
	if nearest >= 0:
		_draw_guidance(_crystals[nearest])
	elif not _stage.is_empty():
		_draw_stage_heading(205)
	else:
		draw_string(BODY, Vector2(12, 205), GameLocale.text("All mooncrystals recovered"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, MOON)
	if _farm.is_finite() and _forge.is_finite():
		draw_line(Vector2(12, 246), Vector2(193, 246), EDGE)
		_draw_gate(Vector2(22, 258), FARM, true)
		draw_string(BODY, Vector2(34, 263), GameLocale.text("Farm"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, FARM)
		_draw_gate(Vector2(109, 258), FORGE, false)
		draw_string(BODY, Vector2(121, 263), GameLocale.text("Forge"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, FORGE)


func _draw_facilities(chart_bounds: Rect2) -> void:
	var farm := _map_point(_farm, chart_bounds)
	var forge := _map_point(_forge, chart_bounds)
	var overlap := 17.0 - farm.distance_to(forge)
	if overlap > 0.0:
		var direction := farm.direction_to(forge)
		if direction.is_zero_approx():
			direction = Vector2.RIGHT
		var spread := direction * (overlap * 0.5 + 2.0)
		var farm_label := farm - spread
		var forge_label := forge + spread
		draw_line(farm, farm_label, FARM, 1.0, true)
		draw_line(forge, forge_label, FORGE, 1.0, true)
		farm = farm_label
		forge = forge_label
	_draw_gate(farm, FARM, true)
	_draw_gate(forge, FORGE, false)


func _draw_gate(center: Vector2, tint: Color, farm: bool) -> void:
	if farm:
		draw_circle(center, 7.0, INK, true, -1.0, true)
		draw_circle(center, 5.8, tint, false, 1.2, true)
		draw_line(center + Vector2(0, 3), center + Vector2(0, -3), tint, 1.2, true)
		draw_polyline(PackedVector2Array([center + Vector2(-3, -1), center, center + Vector2(3, -2)]), tint, 1.2, true)
	else:
		draw_rect(Rect2(center - Vector2(7, 7), Vector2(14, 14)), INK)
		draw_rect(Rect2(center - Vector2(6, 6), Vector2(12, 12)), tint, false, 1.2)
		draw_line(center + Vector2(-3, -2), center + Vector2(3, -2), tint, 2.0, true)
		draw_line(center + Vector2(2, -2), center + Vector2(-1, 3), tint, 1.3, true)


func _nearest_crystal() -> int:
	var nearest := -1
	var distance_squared := INF
	for index in _crystals.size():
		var candidate := _position.distance_squared_to(_crystals[index])
		if candidate < distance_squared:
			distance_squared = candidate
			nearest = index
	return nearest


func _chart_bounds() -> Rect2:
	var terrain_size := Vector2(_bounds.size)
	var scale_factor := minf(MAP_FRAME.size.x / terrain_size.x, MAP_FRAME.size.y / terrain_size.y)
	var chart_size := terrain_size * scale_factor
	return Rect2(MAP_FRAME.get_center() - chart_size * 0.5, chart_size)


func _map_point(world: Vector3, chart_bounds: Rect2) -> Vector2:
	var map_position := Vector2(world.x, world.z) - Vector2(_bounds.position)
	var point := chart_bounds.position + map_position / Vector2(_bounds.size) * chart_bounds.size
	return point.clamp(MAP_FRAME.position + Vector2(8, 8), MAP_FRAME.end - Vector2(8, 8))


func _draw_marker(center: Vector2, tracked: bool) -> void:
	if not _stage.is_empty():
		var radius := 6.0 if tracked else 4.0
		draw_circle(center, radius + 2.0, INK, true, -1, true)
		draw_arc(center, radius, 0.0, TAU, 24, GOLD, 2.0, true)
		if tracked:
			draw_circle(center, 2.0, GOLD, true, -1, true)
		return
	var color := GOLD if _pilgrimage else MOON
	if tracked:
		draw_arc(center, 8.0, 0.0, TAU, 32, INK, 4.0, true)
		draw_arc(center, 8.0, 0.0, TAU, 32, color, 1.6, true)
	_draw_diamond(center, 6.0 if tracked else 5.0, INK)
	_draw_diamond(center, 4.5 if tracked else 3.5, color)


func _draw_diamond(center: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2.UP * radius,
		center + Vector2.RIGHT * radius,
		center + Vector2.DOWN * radius,
		center + Vector2.LEFT * radius,
	]), color)


func _draw_arrow(center: Vector2, heading: Vector2, length: float, width: float, color: Color) -> void:
	var right := Vector2(-heading.y, heading.x)
	var tail := center - heading * length * 0.6
	draw_colored_polygon(PackedVector2Array([
		center + heading * length,
		tail + right * width,
		tail - right * width,
	]), color)


func _draw_guidance(crystal: Vector3) -> void:
	var offset := crystal - _position
	var planar := Vector2(offset.x, offset.z)
	var distance := planar.length()
	var direction := planar.normalized()
	var right := Vector2(-_forward.y, _forward.x)
	var bearing := Vector2(direction.dot(right), -direction.dot(_forward))
	var arrow_origin := Vector2(23, 220)
	var turn := GameLocale.text(_turn_text(bearing, distance, offset.y))
	var color := GOLD if _pilgrimage or not _stage.is_empty() else MOON
	var heading := "ACTIVE SHRINE" if _pilgrimage else "NEAREST MOONCRYSTAL"

	if _stage.is_empty():
		draw_string(BODY, Vector2(12, 198), GameLocale.text(heading), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)
	else:
		_draw_stage_heading(198)
	if distance < 0.5:
		_draw_diamond(arrow_origin, 4.0, color)
	else:
		draw_line(arrow_origin - bearing * 9.0, arrow_origin + bearing * 3.0, color, 2.0, true)
		_draw_arrow(arrow_origin + bearing * 4.0, bearing, 5.0, 4.0, color)
	draw_string(BODY, Vector2(41, 222), turn, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, CREAM)
	var blocks := roundi(distance)
	draw_string(BODY, Vector2(129, 222), GameLocale.text("%d block" if blocks == 1 else "%d blocks") % blocks, HORIZONTAL_ALIGNMENT_RIGHT, 64, 13, MUTED)

	var hint := _terrain_hint(distance, offset.y)
	draw_string(BODY, Vector2(41, 239), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MUTED)


func _draw_stage_heading(baseline: float) -> void:
	var heading := GameLocale.text(_stage).to_upper()
	var font_size := 13
	while font_size > 10 and BODY.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > MAP_FRAME.size.x:
		font_size -= 1
	draw_string(BODY, Vector2(12, baseline), heading, HORIZONTAL_ALIGNMENT_LEFT, MAP_FRAME.size.x, font_size, GOLD)


func _turn_text(bearing: Vector2, distance: float, elevation: float) -> String:
	if distance < 0.5:
		if absf(elevation) >= ELEVATION_HINT:
			return "Above you" if elevation > 0.0 else "Below you"
		if not _stage.is_empty():
			return "At objective"
		return "At shrine" if _pilgrimage else "At crystal"
	if bearing.y < -0.965:
		return "Ahead"
	if bearing.y > 0.93:
		return "Turn around"
	return "Turn right" if bearing.x > 0.0 else "Turn left"


func _terrain_hint(distance: float, elevation: float) -> String:
	if absf(elevation) >= ELEVATION_HINT:
		var height := maxi(roundi(absf(elevation)), 1)
		return GameLocale.text("%d blocks above" if elevation > 0.0 else "%d blocks below") % height
	if distance <= MINE_HINT_RANGE:
		if not _stage.is_empty():
			return ""
		if _pilgrimage:
			return GameLocale.text("Approach golden beacon")
		return GameLocale.text("Aim at crystal · LMB mine")
	return ""
