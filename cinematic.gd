extends CanvasLayer

signal finished

const FADE_IN := 0.48
const FADE_OUT := 0.32

var _overlay: TitleCard
var _elapsed := 0.0
var _duration := 0.0
var _playing := false


func _ready() -> void:
	layer = 20
	_overlay = TitleCard.new()
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.hide()


func play(title: String, copy: String, reduced: bool) -> void:
	_elapsed = 0.0
	_duration = clampf(2.5 + GameLocale.text(copy).length() / 23.0, 4.3, 8.5)
	_playing = true
	_overlay.present(title, copy, reduced)
	_overlay.show()
	advance(0.0)


func advance(delta: float) -> void:
	if not _playing:
		return
	_elapsed += delta
	if _elapsed >= _duration:
		skip()
		return
	var entrance := smoothstep(0.0, FADE_IN, _elapsed)
	var exit := smoothstep(0.0, FADE_OUT, _duration - _elapsed)
	_overlay.frame(_elapsed, entrance, minf(entrance, exit))


func skip() -> void:
	if not _playing:
		return
	_playing = false
	_overlay.hide()
	finished.emit()


class TitleCard extends Control:
	const DISPLAY = preload("res://assets/CormorantGaramond.ttf")
	const BODY = preload("res://assets/Barlow-SemiBold.ttf")
	const CREAM := Color("#fff0d4")
	const GOLD := Color("#f7bf78")
	const MOON := Color("#a8e7eb")
	const SHADOW := Color("#0e0e1c")
	const CONTRACT_ART := preload("res://assets/field-contract.png")

	var _title: Label
	var _copy: Label
	var _cue: Label
	var _body: VBoxContainer
	var _show_contract := false
	var _time := 0.0
	var _entrance := 0.0
	var _opacity := 0.0
	var _reduced := false


	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_body = VBoxContainer.new()
		_body.mouse_filter = MOUSE_FILTER_IGNORE
		_body.add_theme_constant_override("separation", 5)
		add_child(_body)
		_title = _label(_body, 49, DISPLAY, CREAM)
		_copy = _label(_body, 20, BODY, CREAM)
		_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_cue = _label(self, 15, BODY, GOLD)
		_cue.text = "Space / Enter  Skip"
		_cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		resized.connect(_layout)
		_body.minimum_size_changed.connect(_layout)
		_layout()


	func present(heading: String, copy: String, reduced: bool) -> void:
		_title.text = heading
		_copy.text = copy
		_copy.visible = not copy.is_empty()
		_show_contract = heading in ["Provisions for the trail", "The keeper’s commission"]
		_reduced = reduced
		_layout()


	func frame(elapsed: float, entrance: float, opacity: float) -> void:
		_time = 0.0 if _reduced else elapsed
		_entrance = 1.0 if _reduced else entrance
		_opacity = 1.0 if _reduced else opacity
		_layout()


	func _layout() -> void:
		var margin := clampf(size.x * 0.065, 24.0, 82.0)
		var width := minf(size.x - margin * 2.0, 760.0)
		var lift := 14.0 * (1.0 - _entrance)
		_body.size = Vector2(maxf(1.0, width), 0.0)
		_body.position = Vector2(margin, size.y - _body.size.y - 38.0 + lift)
		_cue.size = Vector2(maxf(1.0, size.x - margin * 2.0), 22.0)
		_cue.position = Vector2(margin, size.y - 30.0)
		_body.modulate.a = _opacity
		_cue.modulate.a = _opacity
		queue_redraw()


	func _draw() -> void:
		if _body == null:
			return
		var top_bar := 43.0 * _entrance
		var lower_edge := _body.position.y - 28.0
		var fade_start := lower_edge - 34.0
		draw_rect(Rect2(0.0, 0.0, size.x, size.y), Color(SHADOW, 0.12 * _opacity))
		draw_rect(Rect2(0.0, 0.0, size.x, top_bar), Color(SHADOW, _opacity))
		draw_rect(Rect2(0.0, lower_edge, size.x, size.y - lower_edge), Color(SHADOW, 0.96 * _opacity))
		draw_polygon(PackedVector2Array([
			Vector2(0.0, fade_start), Vector2(size.x, fade_start),
			Vector2(size.x, lower_edge), Vector2(0.0, lower_edge),
		]), PackedColorArray([
			Color(SHADOW, 0.0), Color(SHADOW, 0.0),
			Color(SHADOW, 0.96 * _opacity), Color(SHADOW, 0.96 * _opacity),
		]))
		var flourish := Vector2(_body.position.x, _body.position.y - 8.0)
		_diamond(flourish, 4.0, Color(GOLD, _opacity))
		draw_line(flourish + Vector2(9.0, 0.0), flourish + Vector2(70.0 * _entrance, 0.0), Color(GOLD, 0.7 * _opacity), 1.0)
		_draw_emblem(Vector2(size.x - _body.position.x - 32.0, top_bar + 43.0))


	func _draw_emblem(center: Vector2) -> void:
		center.y += sin(_time * 2.0) * 4.0
		var ink := Color(SHADOW, 0.66 * _opacity)
		var gilded := Color(GOLD, 0.82 * _opacity)
		draw_circle(center, 31.0, ink, true, -1, true)
		draw_arc(center, 31.0, 0.0, TAU, 48, gilded, 1.0, true)
		if _show_contract:
			var art_size := CONTRACT_ART.get_size()
			art_size *= 44.0 / maxf(art_size.x, art_size.y)
			draw_texture_rect(CONTRACT_ART, Rect2(center - art_size * 0.5, art_size), false, Color(Color.WHITE, _opacity))
		else:
			_draw_lantern(center, ink, gilded)
		for mote in 5:
			var phase := fposmod(_time * 0.29 + mote * 0.2, 1.0)
			var origin := center + Vector2(20.0 * sin(mote * 3.6 + phase), -14.0 - phase * 22.0)
			draw_circle(origin, 1.4, Color(GOLD, sin(PI * phase) * _opacity), true, -1, true)


	func _draw_lantern(center: Vector2, ink: Color, gilded: Color) -> void:
		draw_arc(center - Vector2(0, 12), 4.0, PI, TAU, 12, gilded, 1.4, true)
		var cage := PackedVector2Array([
			center + Vector2(-7, -10), center + Vector2(7, -10), center + Vector2(10, -5),
			center + Vector2(8, 12), center + Vector2(-8, 12), center + Vector2(-10, -5),
		])
		draw_colored_polygon(cage, ink)
		cage.append(cage[0])
		draw_polyline(cage, gilded, 1.5, true)
		_diamond(center + Vector2(0, 2), 5.0, Color(MOON, _opacity))


	func _diamond(point: Vector2, radius: float, color: Color) -> void:
		draw_colored_polygon(PackedVector2Array([
			point + Vector2.UP * radius, point + Vector2.RIGHT * radius,
			point + Vector2.DOWN * radius, point + Vector2.LEFT * radius,
		]), color)


	func _label(parent: Control, font_size: int, font: Font, color: Color) -> Label:
		var label := Label.new()
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", font_size)
		label.add_theme_color_override("font_color", color)
		parent.add_child(label)
		return label
