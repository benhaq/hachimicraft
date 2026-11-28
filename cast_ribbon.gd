extends MeshInstance3D

const LIFETIME := 0.65
const SEGMENTS := 20

var _age := LIFETIME
var _from: Vector3
var _to: Vector3
var _surface := ImmediateMesh.new()

func _ready() -> void:
	mesh = _surface
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = ink
	hide()

func cast(origin: Vector3, socket: Vector3) -> void:
	_from = origin
	_to = socket
	_age = 0.0
	show()
	advance(0.0)

func clear() -> void:
	hide()
	_age = LIFETIME
	_surface.clear_surfaces()

func advance(delta: float) -> void:
	if not visible:
		return
	_age += delta
	if _age >= LIFETIME:
		clear()
		return
	var phase := _age / LIFETIME
	var head := minf(1.0, phase * 2.0 + 0.05)
	var tail := maxf(0.0, phase * 1.9 - 0.9)
	var side := (_to - _from).normalized().cross(Vector3.UP).normalized()
	_surface.clear_surfaces()
	for border in [true, false]:
		_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in SEGMENTS + 1:
			var t := lerpf(tail, head, float(i) / SEGMENTS)
			var curve := sin(t * PI)
			var point := _from.lerp(_to, t) + Vector3.UP * curve * 0.5
			point += side * curve * sin(t * TAU * 1.5 - phase * TAU) * 0.13
			var width := 0.026 + curve * 0.032
			var color := Color("#ffb735").lerp(Color("#caffff"), t)
			if border:
				width *= 1.75
				color = Color("#35315e")
			else:
				point += (_from - point).normalized() * 0.003
			_surface.surface_set_color(color)
			_surface.surface_add_vertex(point - Vector3.UP * width)
			_surface.surface_add_vertex(point + Vector3.UP * width)
		_surface.surface_end()
