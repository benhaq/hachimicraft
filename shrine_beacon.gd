extends Node3D

const BEAM = preload("res://shrine_beacon.gdshader")
const BEAM_HEIGHT := 16.0


func _ready() -> void:
	var rose := _ink(Color("#873d67"))
	var gold := _ink(Color("#ffca72"))
	var ivory := _ink(Color("#fff0bd"))
	_ring(1.12, 1.21, -0.39, rose)
	_ring(0.99, 1.035, -0.385, gold)

	var beam := QuadMesh.new()
	beam.size = Vector2(1.45, BEAM_HEIGHT)
	var glow := ShaderMaterial.new()
	glow.shader = BEAM
	for orientation in [0.0, PI / 2.0]:
		var column := _mesh(beam, glow, Vector3.UP * (BEAM_HEIGHT * 0.5 + 0.62))
		column.rotation.y = orientation

	var crest := _ring(0.42, 0.49, 7.4, rose)
	crest.rotation.x = PI / 2.0
	_diamond(0.28, 0.68, Vector3.UP * 7.4, ivory)
	for index in 4:
		var angle := PI * float(index) * 0.5
		var edge := Vector3(cos(angle), 0.0, sin(angle)) * 1.14
		_diamond(0.14, 0.46, edge - Vector3.UP * 0.16, gold)


func _ring(inner: float, outer: float, height: float, color: Material) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	ring.rings = 24
	ring.ring_segments = 4
	return _mesh(ring, color, Vector3.UP * height)


func _diamond(radius: float, height: float, center: Vector3, color: Material) -> void:
	var stone := SphereMesh.new()
	stone.radius = radius
	stone.height = height
	stone.radial_segments = 4
	stone.rings = 1
	_mesh(stone, color, center).rotation.y = PI / 4.0


func _mesh(shape: Mesh, material: Material, offset: Vector3) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = shape
	visual.material_override = material
	visual.position = offset
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	return visual


func _ink(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.disable_fog = true
	material.albedo_color = color
	return material
