extends Control

signal selected(map_id: String, seed: int)
signal dismissed
signal effects_changed(enabled: bool)

const Atlas = preload("res://atlas.gd")
const Maps = preload("res://expedition_maps.gd")
const DISPLAY = preload("res://assets/CormorantGaramond.ttf")
const BODY = preload("res://assets/Barlow-SemiBold.ttf")
const CREAM := Color("#fff0d4")
const GOLD := Color("#f7bf78")
const MOON := Color("#a8e7eb")
const MUTED := Color("#ddd4e7")
const LINE := Color("#8c778e")
const INK := Color("#121221")
const PREVIEW_SHEET := "res://assets/atlas-previews.jpg"
const MAX_SEED := 2147483647
const COLUMNS := 4

var reduced_toggle: CheckButton
var confirm_button: Button
var code_entry: LineEdit
var feedback: Label
var _choice := "vale"
var _cards: Dictionary[String, Button] = {}
var _code_seed := -1
var _preview: AtlasChart
var _preview_image: TextureRect
var _preview_atlas: Texture2D
var _map_title: Label
var _map_mode: Label
var _map_story: Label
var _map_rule: Label
var _preview_tween: Tween


static func map_name(map_id: String) -> String:
	return Atlas.entry(map_id).name


static func mission_copy(map_id: String) -> String:
	return GameLocale.text(Atlas.victory(map_id).brief)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color("#100f1bee")
	add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _style(Color("#181626"), LINE))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	panel.offset_left = -530
	panel.offset_right = 530
	panel.offset_top = -296
	panel.offset_bottom = 296

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	panel.add_child(body)
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	body.offset_left = 26
	body.offset_right = -26
	body.offset_top = 17
	body.offset_bottom = -20
	_label(body, "Expedition atlas", 53, CREAM, DISPLAY)
	_label(body, "Choose a region for a fresh expedition, or enter a shared code.", 18, MUTED)

	var atlas_row := HBoxContainer.new()
	atlas_row.add_theme_constant_override("separation", 18)
	atlas_row.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(atlas_row)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.custom_minimum_size.x = 580
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 9)
	grid.add_theme_constant_override("v_separation", 9)
	atlas_row.add_child(grid)
	var ids: Array[String] = Atlas.ids()
	for map_id in ids:
		_map_card(grid, map_id)

	var dossier := PanelContainer.new()
	dossier.size_flags_horizontal = SIZE_EXPAND_FILL
	var dossier_style := _style(INK, LINE)
	dossier_style.content_margin_left = 14
	dossier_style.content_margin_right = 14
	dossier_style.content_margin_top = 13
	dossier_style.content_margin_bottom = 13
	dossier.add_theme_stylebox_override("panel", dossier_style)
	atlas_row.add_child(dossier)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 4)
	dossier.add_child(details)
	_build_preview(details)
	_map_title = _label(details, "", 34, CREAM, DISPLAY)
	_map_story = _label(details, "", 15, MUTED)
	_map_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_rule = _label(details, "", 15, MOON)
	_map_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var guide := HBoxContainer.new()
	guide.mouse_filter = MOUSE_FILTER_IGNORE
	guide.add_theme_constant_override("separation", 6)
	details.add_child(guide)
	_label(guide, GameLocale.text("GUIDE"), 10, GOLD)
	_legend_mark(guide, GOLD, 0)
	_label(guide, GameLocale.text("Camp"), 12, MUTED)
	_legend_mark(guide, MOON, 1)
	_label(guide, GameLocale.text("Objective"), 12, MUTED)
	_legend_mark(guide, GOLD, 2)
	_label(guide, GameLocale.text("Crossing"), 12, MUTED)

	_divider(body)
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 12)
	body.add_child(code_row)
	var code_label := _label(code_row, "Expedition code", 18, CREAM)
	code_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	code_entry = LineEdit.new()
	code_entry.custom_minimum_size = Vector2(225, 35)
	code_entry.add_theme_font_override("font", BODY)
	code_entry.add_theme_font_size_override("font_size", 17)
	code_entry.add_theme_color_override("font_color", CREAM)
	code_entry.add_theme_color_override("font_placeholder_color", MUTED)
	code_entry.add_theme_stylebox_override("normal", _style(INK, LINE))
	code_entry.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, GOLD))
	code_entry.text_changed.connect(_update_code)
	code_entry.text_submitted.connect(func(_text: String) -> void: _confirm())
	code_row.add_child(code_entry)
	feedback = _label(code_row, "", 16, MUTED)
	feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	feedback.size_flags_horizontal = SIZE_EXPAND_FILL
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	body.add_child(actions)
	reduced_toggle = CheckButton.new()
	reduced_toggle.text = "Reduced effects"
	reduced_toggle.custom_minimum_size.x = 169
	reduced_toggle.add_theme_font_override("font", BODY)
	reduced_toggle.add_theme_font_size_override("font_size", 17)
	reduced_toggle.add_theme_color_override("font_color", MUTED)
	reduced_toggle.toggled.connect(func(enabled: bool) -> void: effects_changed.emit(enabled))
	actions.add_child(reduced_toggle)
	var action_gap := Control.new()
	action_gap.mouse_filter = MOUSE_FILTER_IGNORE
	action_gap.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(action_gap)
	_action_button(actions, "Back", 93, false).pressed.connect(func() -> void: dismissed.emit())
	confirm_button = _action_button(actions, "Continue", 159, true)
	confirm_button.pressed.connect(_confirm)
	_connect_directions(ids)
	_update_code("")
	GameLocale.changed.connect(_refresh_language)


func _refresh_language() -> void:
	_update_code(code_entry.text)


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		dismissed.emit()


func _build_preview(parent: VBoxContainer) -> void:
	var preview_frame := Control.new()
	preview_frame.mouse_filter = MOUSE_FILTER_IGNORE
	preview_frame.custom_minimum_size.y = 124
	preview_frame.size_flags_vertical = SIZE_EXPAND_FILL
	preview_frame.clip_contents = true
	parent.add_child(preview_frame)
	if ResourceLoader.exists(PREVIEW_SHEET, "Texture2D"):
		_preview_atlas = load(PREVIEW_SHEET)
	if _preview_atlas:
		_preview_image = TextureRect.new()
		_preview_image.mouse_filter = MOUSE_FILTER_IGNORE
		_preview_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_preview_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview_frame.add_child(_preview_image)
		_preview_image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var shade := Gradient.new()
		shade.colors = PackedColorArray([Color("#100f1b00"), Color("#100f1bee")])
		var shade_texture := GradientTexture2D.new()
		shade_texture.gradient = shade
		shade_texture.width = 2
		shade_texture.height = 64
		shade_texture.fill_to = Vector2.DOWN
		var shade_rect := TextureRect.new()
		shade_rect.texture = shade_texture
		shade_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade_rect.mouse_filter = MOUSE_FILTER_IGNORE
		preview_frame.add_child(shade_rect)
		shade_rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var tag := _label(preview_frame, GameLocale.text("MISSION GUIDE"), 10, GOLD)
		tag.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
		tag.offset_left = 9
		tag.offset_top = -23
		tag.offset_right = 150
		tag.offset_bottom = -7
		_map_mode = _label(preview_frame, "", 13, CREAM)
		_map_mode.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
		_map_mode.offset_left = 9
		_map_mode.offset_top = -45
		_map_mode.offset_right = 330
		_map_mode.offset_bottom = -25
	_preview = AtlasChart.new()
	preview_frame.add_child(_preview)
	if _preview_image:
		_preview.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
		_preview.offset_left = -154
		_preview.offset_top = -98
		_preview.offset_right = -7
		_preview.offset_bottom = -7
	else:
		_preview.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func open(current_map: String) -> void:
	_choice = current_map if _cards.has(current_map) else "vale"
	code_entry.clear()
	_update_code("")
	show()
	_cards[_choice].grab_focus()


func _map_card(parent: GridContainer, map_id: String) -> void:
	var detail: Dictionary = Atlas.entry(map_id)
	var accent: Color = detail.color
	var card := Button.new()
	card.tooltip_text = detail.name
	card.custom_minimum_size.y = 73
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.size_flags_vertical = SIZE_EXPAND_FILL
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	card.add_theme_stylebox_override("normal", _card_style(Color("#221e32"), Color("#5c4b66"), accent))
	card.add_theme_stylebox_override("hover", _card_style(Color("#2b243a"), GOLD, accent))
	card.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, CREAM))
	card.add_theme_stylebox_override("pressed", _card_style(Color("#392c40"), GOLD, accent))
	card.add_theme_stylebox_override("hover_pressed", _card_style(Color("#392c40"), GOLD, accent))
	card.toggle_mode = true
	parent.add_child(card)
	_cards[map_id] = card
	card.pressed.connect(func() -> void:
		_choice = map_id
		code_entry.clear()
		_update_code("")
	)

	var content := VBoxContainer.new()
	content.mouse_filter = MOUSE_FILTER_IGNORE
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 3)
	card.add_child(content)
	content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	content.offset_left = 13
	content.offset_right = -11
	content.offset_top = 6
	content.offset_bottom = -6
	var heading := _label(content, detail.name, 19, CREAM, DISPLAY)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(content, "Night" if detail.night else "Daylight", 14, MOON if detail.night else GOLD)


func _connect_directions(ids: Array[String]) -> void:
	for index in ids.size():
		var card := _cards[ids[index]]
		if index % COLUMNS > 0:
			card.focus_neighbor_left = card.get_path_to(_cards[ids[index - 1]])
		if index % COLUMNS < COLUMNS - 1 and index + 1 < ids.size():
			card.focus_neighbor_right = card.get_path_to(_cards[ids[index + 1]])
		if index >= COLUMNS:
			card.focus_neighbor_top = card.get_path_to(_cards[ids[index - COLUMNS]])
		card.focus_neighbor_bottom = card.get_path_to(_cards[ids[index + COLUMNS]] if index + COLUMNS < ids.size() else code_entry)
	code_entry.focus_neighbor_top = code_entry.get_path_to(_cards[ids[ids.size() - COLUMNS]])


func _update_code(raw: String) -> void:
	_code_seed = -1
	var clean := raw.strip_edges().to_upper()
	var error := ""
	if not clean.is_empty():
		var parts := clean.split("-")
		if parts.size() != 3 or parts[0] != "VV1" or not _cards.has(parts[1].to_lower()):
			error = "Use the format VV1-REGION-SEED, such as VV1-VALE-123."
		else:
			var digits := parts[2].lstrip("0")
			if not parts[2].is_valid_int() or parts[2].begins_with("+") or parts[2].begins_with("-") or digits.length() > 10 or digits.to_int() > MAX_SEED:
				error = GameLocale.text("Use a whole seed number from 0 to %d.") % MAX_SEED
			else:
				_code_seed = digits.to_int()
				_choice = parts[1].to_lower()
	for map_id in _cards:
		_cards[map_id].set_pressed_no_signal(map_id == _choice)
	_update_details()
	code_entry.placeholder_text = "VV1-%s-123" % _choice.to_upper()
	feedback.add_theme_color_override("font_color", Color("#ffb19b") if not error.is_empty() else MOON)
	if error.is_empty():
		var region := GameLocale.text(map_name(_choice))
		feedback.text = GameLocale.text("Replay seed %d in %s.") % [_code_seed, region] if _code_seed >= 0 else GameLocale.text("A fresh seed will be chosen for %s.") % region
	else:
		feedback.text = error
	confirm_button.disabled = not error.is_empty()


func _update_details() -> void:
	var detail: Dictionary = Atlas.entry(_choice)
	_map_title.text = detail.name
	var twist := Atlas.twist(_choice)
	if _map_mode != null:
		_map_mode.text = "%s  ·  %s" % [GameLocale.text("TWIST"), GameLocale.text(twist.name)]
	_map_story.text = detail.story
	_map_rule.text = "%s   ·   %s: %s" % [GameLocale.text(twist.detail), GameLocale.text("Win"), GameLocale.text(Atlas.victory(_choice).brief)]
	_preview.configure(Maps.layout(_choice), detail.color)
	if _preview_image:
		if _preview_tween != null:
			_preview_tween.kill()
		_preview_image.modulate.a = 0.0
		_preview_tween = create_tween()
		_preview_tween.tween_property(_preview_image, "modulate:a", 1.0, 0.25)
		var ids := Atlas.ids()
		var index := ids.find(_choice)
		@warning_ignore("integer_division")
		var rows := ids.size() / COLUMNS
		var tile := _preview_atlas.get_size() / Vector2(COLUMNS, rows)
		@warning_ignore("integer_division")
		var cell := Vector2(index % COLUMNS, index / COLUMNS)
		var image := AtlasTexture.new()
		image.atlas = _preview_atlas
		image.region = Rect2(cell * tile, tile)
		image.filter_clip = true
		_preview_image.texture = image


static func _card_style(fill: Color, border: Color, accent: Color) -> StyleBoxFlat:
	var style := _style(fill, border)
	style.border_width_left = 3
	style.border_blend = true
	style.set_corner_radius_all(2)
	style.shadow_color = Color("#0c0b16")
	style.shadow_size = 2
	style.bg_color = fill.lerp(accent, 0.11)
	return style


static func _legend_mark(parent: Control, color: Color, shape: int) -> void:
	var mark := Control.new()
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.custom_minimum_size = Vector2(9, 9)
	mark.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(mark)
	if shape == 2:
		var line := ColorRect.new()
		line.color = color
		line.mouse_filter = MOUSE_FILTER_IGNORE
		mark.add_child(line)
		line.set_anchors_and_offsets_preset(PRESET_CENTER)
		line.offset_left = -6
		line.offset_right = 6
		line.offset_top = -1
		line.offset_bottom = 1
		return
	var dot := Panel.new()
	dot.mouse_filter = MOUSE_FILTER_IGNORE
	var dot_style := _style(color, color)
	dot.add_theme_stylebox_override("panel", dot_style)
	mark.add_child(dot)
	dot.set_anchors_and_offsets_preset(PRESET_CENTER)
	dot.offset_left = -3
	dot.offset_right = 3
	dot.offset_top = -3
	dot.offset_bottom = 3
	if shape == 1:
		dot.pivot_offset = Vector2(3, 3)
		dot.rotation = PI / 4
	else:
		dot_style.set_corner_radius_all(3)


static func _divider(parent: Control) -> void:
	var divider := ColorRect.new()
	divider.color = Color("#625264")
	divider.custom_minimum_size.y = 1
	divider.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(divider)


func _confirm() -> void:
	if confirm_button.disabled:
		return
	var seed := _code_seed if _code_seed >= 0 else randi_range(0, MAX_SEED)
	selected.emit(_choice, seed)


static func _label(parent: Control, copy: String, font_size: int, color: Color, font: Font = BODY) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.text = copy
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


static func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.content_margin_left = 10
	style.content_margin_right = 10
	return style


func _action_button(parent: HBoxContainer, copy: String, width: int, primary: bool) -> Button:
	var button := Button.new()
	button.text = copy
	button.custom_minimum_size = Vector2(width, 45)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", BODY)
	button.add_theme_font_size_override("font_size", 20)
	var text_color := INK if primary else CREAM
	for state in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_color"]:
		button.add_theme_color_override(state, text_color)
	button.add_theme_stylebox_override("normal", _style(GOLD if primary else Color("#282236"), LINE))
	button.add_theme_stylebox_override("hover", _style(Color("#ffdb9f") if primary else Color("#3b2e47"), GOLD))
	button.add_theme_stylebox_override("pressed", _style(Color("#df9d62") if primary else Color("#382b41"), GOLD))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, CREAM))
	parent.add_child(button)
	return button


class TrailChart extends Control:
	var _trail := PackedVector2Array()
	var _bounds := Rect2i()
	var _chart: Texture2D

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		resized.connect(queue_redraw)

	func configure(trail: PackedVector2Array, bounds: Rect2i, chart: Texture2D) -> void:
		_trail = trail
		_bounds = bounds
		_chart = chart
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#101320"))
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), Color("#65556a"), false)
		if not _bounds.has_area():
			return
		var world_size := Vector2(_bounds.size)
		var zoom := minf((size.x - 24) / world_size.x, (size.y - 24) / world_size.y)
		var chart_size := world_size * zoom
		var frame := Rect2((size - chart_size) * 0.5, chart_size)
		if _chart:
			draw_texture_rect(_chart, frame, false)
		var projected := PackedVector2Array()
		for point in _trail:
			var uv := ((point - Vector2(_bounds.position)) / world_size).clamp(Vector2.ZERO, Vector2.ONE)
			projected.append(frame.position + uv * frame.size)
		if projected.size() > 1:
			draw_polyline(projected, Color("#191324"), 5.0, true)
			draw_polyline(projected, Color("#f7bf78"), 2.5, true)
		if projected.size() > 0:
			draw_circle(projected[0], 5.0, Color("#a8e7eb"), true, -1, true)
			draw_circle(projected[-1], 3.5, Color("#fff0d4"), true, -1, true)


class AtlasChart extends Control:
	var _layout: Dictionary
	var _accent: Color
	var _origin: Vector2
	var _zoom: float
	var _pulse := 0.0

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		set_process(true)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_pulse += delta
		queue_redraw()

	func configure(layout: Dictionary, accent: Color) -> void:
		_layout = layout
		_accent = accent
		queue_redraw()

	func _draw() -> void:
		var frame := Rect2(Vector2.ZERO, size)
		draw_rect(frame, Color("#19182b"))
		if _layout.is_empty():
			return
		var bounds: Rect2i = _layout.bounds
		var terrain_size := Vector2(bounds.size)
		_zoom = minf((size.x - 26.0) / terrain_size.x, (size.y - 18.0) / terrain_size.y)
		_origin = frame.get_center() - (Vector2(bounds.position) + terrain_size * 0.5) * _zoom

		for x in range(13, int(size.x), 14):
			draw_line(Vector2(x, 1), Vector2(x, size.y - 1), Color("#343047"), 1.0)
		for y in range(13, int(size.y), 14):
			draw_line(Vector2(1, y), Vector2(size.x - 1, y), Color("#343047"), 1.0)
		for island: Vector4 in _layout.islands:
			_draw_island(island)
		for route: Vector4 in _layout.routes:
			draw_line(_project(Vector2(route.x, route.y)), _project(Vector2(route.z, route.w)), _accent.lightened(0.22), 1.3, true)
		for bridge: Array in _layout.bridges:
			draw_dashed_line(_project(Vector2(bridge[0])), _project(Vector2(bridge[1])), GOLD, 2.0, 3.0, true, true)
		for crystal: Vector3i in _layout.crystals:
			var point := _project(Vector2(crystal.x, crystal.z))
			draw_circle(point, 5.0 + sin(_pulse * 2.0) * 1.2, Color(MOON, 0.16), true, -1.0, true)
			draw_colored_polygon(PackedVector2Array([
				point + Vector2(0, -4), point + Vector2(3, 0), point + Vector2(0, 4), point + Vector2(-3, 0),
			]), MOON)
		var spawn: Vector3 = _layout.spawn
		var spawn_point := _project(Vector2(spawn.x, spawn.z))
		draw_circle(spawn_point, 3.0, GOLD, true, -1.0, true)
		draw_circle(spawn_point, 5.5 + sin(_pulse * 2.4) * 1.6, Color(GOLD, 0.4), false, 1.0, true)
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), Color("#5b4d68"), false)

	func _draw_island(island: Vector4) -> void:
		var center := _project(Vector2(island.x, island.y))
		var extent := Vector2(island.z, island.w) * _zoom
		var points := PackedVector2Array()
		for index in range(32):
			var angle := TAU * index / 32.0
			var ripples := 1.0 + 0.075 * sin(angle * 3.0 + island.x) + 0.05 * cos(angle * 7.0)
			points.append(center + Vector2.from_angle(angle) * extent * ripples)
		draw_colored_polygon(points, Color("#262339").lerp(_accent, 0.19))
		points.append(points[0])
		draw_polyline(points, Color("#423951").lerp(_accent, 0.68), 1.3, true)
		for contour in [0.72, 0.44]:
			var inset := PackedVector2Array()
			for point in points:
				inset.append(center.lerp(point, contour))
			draw_polyline(inset, Color("#453b50").lerp(_accent, 0.38), 1.0, true)

	func _project(point: Vector2) -> Vector2:
		return _origin + point * _zoom
