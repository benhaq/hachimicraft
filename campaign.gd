extends Node3D

signal scene_requested(title: String, copy: String, focus: Vector3)
signal notice(copy: String)

const Atlas = preload("res://atlas.gd")
const Maps = preload("res://expedition_maps.gd")
const ARENA_RADIUS := 8.25
const GATE_HALF_WIDTH := 1.4

var phase := "offer"
var _checkpoint := "offer"
var _world: Node3D
var _chapter: Dictionary
var _region_id := "vale"
var _spawn := Vector3.ZERO
var _boss := Vector3.ZERO
var _arena_checkpoint := Vector3.ZERO
var _trial_entry := Vector3.ZERO
var _arena_entry := Vector3.ZERO
var _entered_trial := false
var _last_trial_position := Vector3.INF
var mission_active := false
var _npc: Node3D
var _body: Node3D
var _head: Node3D
var _hand: Node3D
var _marker: Label3D
var _arena: Node3D
var _trial_gate: Node3D
var _trial_label: Label3D
var _arena_label: Label3D
var _time := 0.0
var _greeting := 0.0
var _materials: Dictionary = {}
var _boxes: Dictionary[Vector3, BoxMesh] = {}


func _ready() -> void:
	GameLocale.changed.connect(_refresh_labels)


func setup(world: Node3D, map_id: String) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_time = 0.0
	_greeting = 0.0
	phase = "offer"
	_checkpoint = "offer"
	_entered_trial = false
	_last_trial_position = Vector3.INF
	mission_active = false
	_world = world
	_region_id = map_id
	_spawn = _world.call("spawn_position")
	_chapter = Atlas.entry(map_id)
	_trial_entry = _world.call("mission_position", Vector2i(floori(_spawn.x), floori(_spawn.z) - 6))
	_build_npc(_world.call("keeper_position"))
	_build_trial_gate()
	_arena = null
	_arena_label = null
	if _is_pilgrimage():
		_boss = _world.call("warden_position")
		_arena_checkpoint = _world.call("warden_checkpoint")
		_arena_entry = _find_arena_entry(Maps.layout(map_id).warden_routes)
		_build_arena()
	_refresh_stage()


func interact(player_pos: Vector3, carrying_sunroot := false) -> bool:
	if phase not in ["offer", "deliver"] or not _in_reach(player_pos, _npc.global_position, 2.3):
		return false
	_greeting = 0.8
	_npc.rotation.y = 0.45
	if phase == "offer":
		_set_stage("farm")
		var request := "Bring me one sunroot. Take the green farm gate at camp, harvest a bed, then come back to me."
		if carrying_sunroot:
			request = "That sunroot in your pack will feed the trail crew. Speak to me again to hand it over."
		scene_requested.emit("Provisions for the trail", request, npc_focus())
	else:
		_set_stage("assignments")
		scene_requested.emit("The keeper’s commission", "This will feed the crew. I have three jobs for you along the trail. Follow the first mark on your map.", npc_focus())
	return true


func provision_ready() -> void:
	if phase == "farm":
		_set_stage("deliver")
		notice.emit("One sunroot packed for Iona. Return to her at camp.")


func assignments_complete() -> void:
	if phase == "assignments":
		_set_stage("trial")
		notice.emit("All field assignments complete. Walk through the Mooncrystal Gate to begin." if _is_pilgrimage() else "Field assignments complete. Walk through the expedition gate to begin the main challenge.")


func gate_name() -> String:
	return "Mooncrystal Gate" if _is_pilgrimage() else "Expedition gate"


func _is_pilgrimage() -> bool:
	return _region_id == "vale"


func mission_entry() -> Vector3:
	return _arena_entry if phase == "boss" else _trial_entry


func update_mission(player_pos: Vector3, in_field: bool) -> bool:
	var was_active := mission_active
	mission_active = false
	if in_field and phase == "trial":
		var offset := player_pos - _trial_entry
		if offset.z > 0.0:
			_entered_trial = false
		if not _entered_trial and _last_trial_position.is_finite() and _last_trial_position.z > _trial_entry.z and offset.z <= 0.0:
			var previous_offset := _last_trial_position - _trial_entry
			var crossing := previous_offset.lerp(offset, previous_offset.z / (previous_offset.z - offset.z))
			_entered_trial = absf(crossing.x) <= GATE_HALF_WIDTH and absf(crossing.y) <= 2.5
		mission_active = _entered_trial and offset.z <= 0.0
		_last_trial_position = player_pos
	elif in_field and phase == "boss":
		var offset := player_pos - _boss
		mission_active = offset.y > -2.0 and Vector2(offset.x, offset.z).length_squared() <= ARENA_RADIUS * ARENA_RADIUS
	else:
		_entered_trial = false
		_last_trial_position = Vector3.INF
	return mission_active != was_active


func tick(delta: float, player_pos: Vector3) -> void:
	var direction := player_pos - _npc.global_position
	if Vector2(direction.x, direction.z).length_squared() < 100.0:
		_npc.rotation.y = lerp_angle(_npc.rotation.y, atan2(direction.x, direction.z), minf(delta * 5.0, 1.0))
	animate_scene(delta)
	_marker.visible = phase in ["offer", "deliver"] and direction.length_squared() < 196.0


func animate_scene(delta: float) -> void:
	_time += delta
	_greeting = maxf(_greeting - delta, 0.0)
	_body.position.y = 0.025 * sin(_time * 2.4)
	_head.rotation.z = 0.033 * sin(_time * 1.5)
	_hand.rotation.x = -0.08 + 0.07 * sin(_time * 1.9) - 1.05 * sin(_greeting / 0.8 * PI)
	_marker.position.y = 2.51 + sin(_time * 3.1) * 0.065


func objective() -> String:
	match phase:
		"offer": return "Talk to Iona near the trail · G"
		"farm": return "Take the farm gate and harvest a sunroot"
		"deliver": return "Deliver the packed sunroot to Iona · G"
		"assignments": return "Complete the three field assignments"
		"trial": return "Recover the three mooncrystals" if _is_pilgrimage() else "Walk through the expedition gate"
		"boss": return "Defeat the Hollow Warden"
		"won": return _ending_title()
	return ""


func targets() -> Array[Vector3]:
	var points: Array[Vector3] = []
	match phase:
		"offer", "deliver":
			points.append(_npc.global_position + Vector3.UP)
		"boss":
			points.append(_boss + Vector3.UP * 1.2)
	return points


func npc_focus() -> Vector3:
	return _npc.global_position + Vector3.UP * 1.42


func boss_position() -> Vector3:
	return _boss


func on_trial_clear() -> void:
	if phase != "trial" or not _is_pilgrimage():
		return
	_set_stage("boss")
	scene_requested.emit("The Hollow Warden",
		"The mooncrystals are gathered. The Hollow Warden has risen at the standing stones. Follow the Warden marker to face it and bring the light home.", _boss + Vector3.UP * 1.4)


func finish() -> void:
	if phase != "boss":
		return
	_set_stage("won")
	scene_requested.emit(_ending_title(),
		"The Hollow Warden falls. Light returns to the standing stones, and Iona’s garden will see another dawn.", _boss + Vector3.UP * 1.5)


func finish_region(focus: Vector3) -> void:
	if phase != "trial" or _is_pilgrimage() or not mission_active:
		return
	_set_stage("won")
	scene_requested.emit(_ending_title(), Atlas.victory(_region_id).ending, focus + Vector3.UP * 1.4)


func _ending_title() -> String:
	return _chapter.ending


func restore_checkpoint() -> Vector3:
	phase = _checkpoint
	mission_active = false
	_entered_trial = false
	_last_trial_position = Vector3.INF
	_refresh_stage()
	return _arena_checkpoint if phase in ["boss", "won"] else _spawn


func checkpoint_name() -> String:
	match _checkpoint:
		"farm": return "Farm gate"
		"assignments": return "Field assignments"
		"deliver": return "Harvest Basket"
		"trial": return "Mooncrystal Trial" if _is_pilgrimage() else "Expedition gate"
		"boss": return "Warden’s Approach"
		"won": return _ending_title()
	return "Trailhead"


func reserved_cell(cell: Vector3i) -> bool:
	if _is_pilgrimage() and _world.call("warden_reserves", cell):
		return true
	var center := Vector3(cell) + Vector3.ONE * 0.5
	if cell.y == 3 and absf(center.x - _spawn.x) <= 1.0 and absf(center.z - _spawn.z) <= 1.0:
		return true
	if cell.y >= 3 and cell.y <= 6:
		if absf(center.x - _trial_entry.x) <= GATE_HALF_WIDTH + 0.4 and absf(center.z - _trial_entry.z) <= 1.0:
			return true
		if absf(center.x - _npc.position.x) <= 0.8 and absf(center.z - _npc.position.z) <= 0.6:
			return true
	return false


func _set_stage(next: String) -> void:
	phase = next
	_checkpoint = next
	mission_active = false
	_refresh_stage()


func _refresh_stage() -> void:
	_marker.visible = phase in ["offer", "deliver"]
	_trial_gate.visible = phase == "trial"
	if is_instance_valid(_arena):
		_arena.visible = phase in ["boss", "won"]
		_arena_label.visible = phase == "boss"


func _find_arena_entry(route: Array) -> Vector3:
	var center := Vector2(_boss.x, _boss.z)
	for segment: Vector4 in route:
		var start := Vector2(segment.x, segment.y) + Vector2.ONE * 0.5
		var finish := Vector2(segment.z, segment.w) + Vector2.ONE * 0.5
		var crossing := Geometry2D.segment_intersects_circle(start, finish, center, ARENA_RADIUS)
		if crossing >= 0.0:
			var entry := start.lerp(finish, crossing)
			return Vector3(entry.x, _boss.y, entry.y)
	return _boss + _boss.direction_to(_arena_checkpoint) * ARENA_RADIUS


func _refresh_labels() -> void:
	if not is_instance_valid(_marker):
		return
	_marker.text = GameLocale.text("IONA  ·  G")
	_trial_label.text = GameLocale.text(gate_name())
	if is_instance_valid(_arena_label):
		_arena_label.text = GameLocale.text("Warden Arena")


func _in_reach(player: Vector3, point: Vector3, radius: float) -> bool:
	var offset := player - point
	return absf(offset.y) <= 1.6 and Vector2(offset.x, offset.z).length_squared() <= radius * radius


func _build_npc(point: Vector3) -> void:
	_npc = Node3D.new()
	_npc.name = "Iona"
	add_child(_npc)
	_npc.position = point
	_npc.rotation.y = 0.2

	var cape := _paint("#396659")
	var sleeves := _paint("#71936b")
	var apron := _paint("#cfab7c")
	var leather := _paint("#5e413b")
	var buckle := _paint("#f1c077")
	var hair := _paint("#553739")
	var skin := _paint("#e1a478")
	var shade := _paint("#b97461")
	var eye := _paint("#2c2c34")
	var scarf := _paint("#e4a052")
	var accent := _paint("#aeead2", 0.34)
	var sole := _paint("#3c3637")

	_body = Node3D.new()
	_npc.add_child(_body)
	for side in [-1.0, 1.0]:
		_box(_npc, Vector3(side * 0.17, 0.12, 0.052), Vector3(0.26, 0.24, 0.37), leather)
		_box(_npc, Vector3(side * 0.17, 0.035, 0.052), Vector3(0.27, 0.07, 0.39), sole)
		_box(_npc, Vector3(side * 0.17, 0.36, 0), Vector3(0.24, 0.35, 0.23), cape)
	_box(_body, Vector3(0, 0.79, 0), Vector3(0.70, 0.58, 0.42), cape)
	_box(_body, Vector3(0, 0.57, 0.02), Vector3(0.76, 0.26, 0.47), cape)
	_box(_body, Vector3(0.02, 0.65, 0.257), Vector3(0.51, 0.34, 0.055), apron)
	_box(_body, Vector3(0, 0.78, 0.218), Vector3(0.71, 0.086, 0.075), leather)
	_box(_body, Vector3(0.055, 0.78, 0.264), Vector3(0.113, 0.106, 0.04), buckle)
	_box(_body, Vector3(-0.19, 0.59, 0.291), Vector3(0.17, 0.15, 0.035), leather)
	_box(_body, Vector3(0, 1.10, 0.022), Vector3(0.59, 0.17, 0.44), scarf)
	_box(_body, Vector3(0.18, 0.97, 0.236), Vector3(0.15, 0.27, 0.055), scarf).rotation.z = -0.16
	_box(_body, Vector3(0.18, 1.064, 0.274), Vector3(0.075, 0.075, 0.035), accent).rotation.z = PI / 4.0
	_box(_body, Vector3(-0.38, 0.83, 0.01), Vector3(0.20, 0.46, 0.27), sleeves).rotation.z = -0.2
	_box(_body, Vector3(-0.43, 0.61, 0.04), Vector3(0.15, 0.15, 0.16), skin)
	_box(_body, Vector3(-0.49, 0.48, -0.02), Vector3(0.22, 0.27, 0.24), leather)
	_box(_body, Vector3(-0.49, 0.57, 0.101), Vector3(0.17, 0.08, 0.025), apron)
	_box(_body, Vector3(-0.49, 0.97, 0.04), Vector3(0.09, 1.64, 0.09), leather)
	_box(_body, Vector3(-0.49, 1.81, 0.04), Vector3(0.17, 0.17, 0.17), accent).rotation.y = PI / 4.0
	_box(_body, Vector3(-0.49, 1.68, 0.04), Vector3(0.14, 0.08, 0.14), buckle)

	_hand = Node3D.new()
	_body.add_child(_hand)
	_hand.position = Vector3(0.37, 0.99, 0.02)
	_hand.rotation.z = 0.18
	_box(_hand, Vector3(0.08, -0.15, 0), Vector3(0.21, 0.37, 0.27), sleeves)
	_box(_hand, Vector3(0.08, -0.35, 0.01), Vector3(0.17, 0.09, 0.21), apron)
	_box(_hand, Vector3(0.08, -0.43, 0.018), Vector3(0.15, 0.13, 0.17), skin)

	_head = Node3D.new()
	_body.add_child(_head)
	_head.position = Vector3(0, 1.17, 0)
	_box(_head, Vector3(0, 0.28, 0.044), Vector3(0.52, 0.51, 0.44), skin)
	_box(_head, Vector3(0, 0.31, -0.16), Vector3(0.58, 0.60, 0.21), hair)
	_box(_head, Vector3(0, 0.53, 0.014), Vector3(0.59, 0.19, 0.50), hair)
	_box(_head, Vector3(-0.194, 0.457, 0.254), Vector3(0.17, 0.095, 0.038), hair)
	_box(_head, Vector3(0.212, 0.428, 0.248), Vector3(0.115, 0.13, 0.055), hair)
	_box(_head, Vector3(-0.28, 0.252, 0.073), Vector3(0.082, 0.14, 0.132), skin)
	_box(_head, Vector3(0.28, 0.252, 0.073), Vector3(0.082, 0.14, 0.132), skin)
	for side in [-1.0, 1.0]:
		_box(_head, Vector3(side * 0.123, 0.316, 0.274), Vector3(0.080, 0.059, 0.018), eye)
		_box(_head, Vector3(side * 0.154, 0.233, 0.268), Vector3(0.080, 0.036, 0.011), shade)
	_box(_head, Vector3(0, 0.252, 0.278), Vector3(0.065, 0.078, 0.049), skin)
	_box(_head, Vector3(0, 0.172, 0.274), Vector3(0.080, 0.021, 0.018), shade)
	_box(_head, Vector3(0, 0.63, 0.025), Vector3(0.85, 0.088, 0.71), apron)
	_box(_head, Vector3(0, 0.747, -0.015), Vector3(0.55, 0.22, 0.49), apron)
	_box(_head, Vector3(0, 0.688, -0.004), Vector3(0.561, 0.06, 0.505), cape)
	_box(_head, Vector3(0.233, 0.715, 0.232), Vector3(0.15, 0.064, 0.058), accent).rotation.z = 0.65
	_marker = _label(_npc, "IONA  ·  G", 2.51, Color("#fff0bf"))


func _build_trial_gate() -> void:
	_trial_gate = Node3D.new()
	_trial_gate.name = "MissionGate"
	add_child(_trial_gate)
	_trial_gate.position = _trial_entry
	var stone := _paint("#52687d")
	var light := _paint("#9ee9f0", 0.9)
	_trial_label = _build_gate(_trial_gate, gate_name(), stone, light, Color("#c8fbff"))
	var boundary := _world.call("chart_bounds") as Rect2i
	for x in range(floori(_trial_entry.x) % 4 + boundary.position.x, boundary.end.x, 4):
		if absf(x - _trial_entry.x) <= 2.5:
			continue
		var point: Vector3 = _world.call("mission_position", Vector2i(x, floori(_trial_entry.z)))
		if point.is_finite() and is_equal_approx(point.z, _trial_entry.z):
			var offset := point - _trial_entry
			_box(_trial_gate, offset + Vector3.UP * 0.28, Vector3(0.30, 0.56, 0.30), stone)
			_box(_trial_gate, offset + Vector3.UP * 0.60, Vector3(0.20, 0.14, 0.20), light)


func _build_gate(root: Node3D, copy: String, stone: Material, light: Material, tint: Color) -> Label3D:
	for side in [-1.0, 1.0]:
		var pillar := Vector3(side * (GATE_HALF_WIDTH + 0.20), 0, 0)
		_box(root, pillar + Vector3.UP * 0.13, Vector3(0.66, 0.26, 0.62), stone)
		_box(root, pillar + Vector3.UP * 1.43, Vector3(0.37, 2.62, 0.40), stone)
		_box(root, pillar + Vector3.UP * 1.45, Vector3(0.10, 1.88, 0.44), light)
		_box(root, pillar + Vector3.UP * 2.69, Vector3(0.56, 0.32, 0.55), stone)
		_box(root, pillar + Vector3.UP * 2.92, Vector3(0.25, 0.23, 0.25), light).rotation.y = PI / 4.0
	_box(root, Vector3.UP * 2.84, Vector3(3.38, 0.22, 0.31), stone)
	_box(root, Vector3.UP * 2.70, Vector3(2.75, 0.07, 0.32), light)
	_box(root, Vector3.UP * 0.035, Vector3(3.55, 0.07, 0.25), light)
	var label := _label(root, copy, 3.22, tint)
	label.pixel_size = 0.006
	return label


func _build_arena() -> void:
	_arena = Node3D.new()
	_arena.name = "WardenArena"
	add_child(_arena)
	_arena.position = _boss - Vector3.UP * 0.024
	var rune := _paint("#c6a0e9", 0.27)
	var stone := _paint("#625569")
	var boundary := _paint("#d4aaf3", 0.75)
	for index in 32:
		var angle := TAU * index / 32.0
		var center := Vector3(sin(angle), 0.035, cos(angle)) * Vector3(ARENA_RADIUS, 1.0, ARENA_RADIUS)
		_box(_arena, center, Vector3(1.22, 0.045, 0.15), boundary).rotation.y = angle
	var entry := Node3D.new()
	_arena.add_child(entry)
	entry.position = _arena_entry - _arena.position
	var direction := _boss.direction_to(_arena_entry)
	entry.rotation.y = atan2(direction.x, direction.z)
	_arena_label = _build_gate(entry, "Warden Arena", stone, boundary, Color("#ebcbff"))
	for index in 8:
		var angle := TAU * index / 8.0
		var center := Vector3(sin(angle), 0, cos(angle)) * 2.70
		_box(_arena, center, Vector3(0.26, 0.045, 0.42), stone).rotation.y = angle
		_box(_arena, center + Vector3.UP * 0.029, Vector3(0.11, 0.035, 0.27), rune).rotation.y = angle


func _paint(color: String, glow: float = 0.0) -> StandardMaterial3D:
	if _materials.has(color):
		return _materials[color]
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.roughness = 0.96
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = Color(color)
		material.emission_energy_multiplier = glow
	_materials[color] = material
	return material


func _box(parent: Node3D, center: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	if not _boxes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		_boxes[size] = mesh
	var part := MeshInstance3D.new()
	part.mesh = _boxes[size]
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	part.position = center
	return part


func _label(parent: Node3D, copy: String, height: float, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = GameLocale.text(copy)
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.0028
	label.modulate = tint
	label.outline_modulate = Color("#302739")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)
	label.position.y = height
	return label
