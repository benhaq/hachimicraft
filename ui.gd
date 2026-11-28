extends CanvasLayer

signal start_requested
signal restart_requested
signal resume_requested
signal guide_requested
signal guide_closed
signal map_requested
signal expedition_selected(map_id: String, seed: int)

enum MenuSource { TITLE, PAUSE, RESULT }

const INK := Color("#121221")
const CREAM := Color("#fff0d4")
const MUTED := Color("#ddd4e7")
const GOLD := Color("#f7bf78")
const MOON := Color("#a8e7eb")
const LINE := Color("#8c778e")
const DISPLAY = preload("res://assets/CormorantGaramond.ttf")
const BODY = preload("res://assets/Barlow-SemiBold.ttf")
const TITLE_ART = preload("res://assets/vespervale-title.png")
const LOADING_ART = preload("res://assets/loading-world.png")
const INVENTORY_ART = preload("res://assets/vespervale-inventory.png")
const CONTROL_ART = preload("res://assets/control-guide.png")
const PREVIEW_SHEET := "res://assets/atlas-previews.jpg"
const PREVIEW_COLUMNS := 4
const ExpeditionMenu = preload("res://expedition_menu.gd")
const Atlas = preload("res://atlas.gd")
const Rules = preload("res://region_rules.gd")
const Progression = preload("res://progression.gd")
const ART_CONTRAST := preload("res://art_contrast.gdshader")

var title_screen: Control
var loading_screen: Control
var loading_art: TextureRect
var loading_bar: ProgressBar
var loading_percent: Label
var field_hud: Control
var modal_screen: Control
var guide_screen: Control
var guide_card: Control
var briefing_card: Control
var expedition_menu: ExpeditionMenu
var result_screen: Control
var journal_screen: Control
var journal_back_button: Button
var journal_scroll: ScrollContainer
var journal_entries: VBoxContainer
var journal_count: Label
var companion_picker: OptionButton
var charm_picker: OptionButton
var companion_effect: Label
var charm_effect: Label
var journal_source_button: Button
var title_actions: VBoxContainer
var title_button: Button
var resume_button: Button
var pause_guide_button: Button
var guide_back_button: Button
var launch_button: Button
var guide_effects: CheckButton
var guide_region: Label
var hint_panel: Panel
var hint_label: Label
var result_mark: Label
var result_heading: Label
var result_reason: Label
var result_map: Label
var result_light: Label
var result_crystals: Label
var result_code: LineEdit
var result_chart: ExpeditionMenu.TrailChart
var result_copy: Button
var result_retry: Button
var result_new: Button
var result_checkpoint: Label
var result_feedback: Label
var light_text: Label
var light_status: Label
var light_bar: ProgressBar
var light_fill: StyleBoxFlat
var crystal_text: Label
var resource_panel: Panel
var crystal_group: Control
var resource_divider: Control
var block_text: Label
var crystal_marks: Array[StyleBoxFlat] = []
var mission_map: Label
var mission_label: Label
var mission_toggle_hint: Label
var mission_details: VBoxContainer
var mission_checkpoint: Label
var mission_loadout: Label
var economy_panel: PanelContainer
var economy_label: Label
var briefing_mission: Label
var briefing_region: Label
var briefing_rule: Label
var briefing_art: TextureRect
var briefing_banner: Control
var briefing_glow: ColorRect
var briefing_steps: Array[Control] = []
var mission_thumb: TextureRect
var mission_thumb_region: Label
var reward_panel: Panel
var reward_label: Label
var reward_timer: Timer
var briefing_seen := false
var reduced_effects := false
var _picked_map := "vale"
var _result_map_id := "vale"
var _mission_map_id := "vale"
var _checkpoint := ""
var _reward_names: Array[String] = []
var _language_buttons: Array[Button] = []
var _map_source := MenuSource.TITLE
var _journal_source := MenuSource.TITLE
var _progression: Progression
var _preview_sheet: Texture2D
var _brief_pan: Tween
var _brief_pulse: Tween
var _preview_tween: Tween
var _loading_tween: Tween
var _loading_done := false


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_title()
	_build_hud()
	_build_modal()
	_build_result()
	_build_guide()
	_build_journal()
	expedition_menu = ExpeditionMenu.new()
	add_child(expedition_menu)
	expedition_menu.selected.connect(_select_expedition)
	expedition_menu.dismissed.connect(_close_maps)
	expedition_menu.effects_changed.connect(_set_reduced_effects)
	GameLocale.changed.connect(_refresh_language)
	title()
	_build_loading()


func title() -> void:
	title_screen.show()
	field_hud.hide()
	modal_screen.hide()
	result_screen.hide()
	guide_screen.hide()
	expedition_menu.hide()
	journal_screen.hide()
	title_actions.show()
	title_button.grab_focus()


func _build_loading() -> void:
	loading_screen = _surface(self)
	loading_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	loading_screen.clip_contents = true
	loading_art = TextureRect.new()
	loading_art.texture = LOADING_ART
	loading_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	loading_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	loading_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	loading_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loading_art.material = _contrast(1.16, -0.045)
	loading_screen.add_child(loading_art)
	loading_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading_art.pivot_offset = get_viewport().get_visible_rect().size * 0.5

	_scrim(loading_screen, Vector2.RIGHT, [0.0, 0.52, 1.0], [Color("#0a0916f5"), Color("#0a091600"), Color("#0a091600")])
	_scrim(loading_screen, Vector2.DOWN, [0.0, 0.68, 1.0], [Color("#0a091600"), Color("#0a091600"), Color("#0a0916a8")])

	var story := VBoxContainer.new()
	story.mouse_filter = Control.MOUSE_FILTER_IGNORE
	story.add_theme_constant_override("separation", 0)
	loading_screen.add_child(story)
	_place(story, Vector4(88, 92, 800, 92), Vector4(0, 0, 0, 0))

	_caption(story, GameLocale.text("T H E   L A N T E R N   D E S C E N T"), 18, GOLD)
	var heading := _caption(story, "Vespervale", 118, CREAM, DISPLAY)
	heading.add_theme_color_override("font_shadow_color", Color("#0a0916"))
	heading.add_theme_constant_override("shadow_offset_y", 5)
	_caption(story, GameLocale.text("Twelve regions lie beyond the light of camp."), 24, CREAM)
	_spacer(story, 4)
	_caption(story, GameLocale.text("Meet Iona, cross the wilds, and bring the lantern home."), 20, MUTED)

	var lower := VBoxContainer.new()
	lower.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lower.add_theme_constant_override("separation", 7)
	loading_screen.add_child(lower)
	_place(lower, Vector4(88, -136, 640, -62), Vector4(0, 1, 0, 1))

	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.value = 0
	bar.custom_minimum_size = Vector2(420, 6)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bar.add_theme_stylebox_override("background", _style(Color("#2a243b"), Color.TRANSPARENT, 0))
	bar.add_theme_stylebox_override("fill", _style(GOLD, Color.TRANSPARENT, 0))
	lower.add_child(bar)
	loading_bar = bar
	loading_percent = _caption(lower, GameLocale.text("Loading the valley  %d%%") % 0, 16, MUTED)
	var hint := _caption(lower, GameLocale.text("Click or press any key to enter"), 15, Color("#bfb4ca"))
	hint.modulate.a = 0.85

	loading_screen.modulate.a = 0.0
	var fade_in := create_tween()
	fade_in.tween_property(loading_screen, "modulate:a", 1.0, 0.35)
	var drift := create_tween()
	drift.tween_property(loading_art, "scale", Vector2.ONE, 3.4).from(Vector2(1.045, 1.045))
	_loading_tween = create_tween()
	_loading_tween.tween_interval(0.25)
	_loading_tween.tween_property(loading_bar, "value", 100.0, 2.1)
	_loading_tween.parallel().tween_method(_set_loading_progress, 0.0, 100.0, 2.1)
	_loading_tween.tween_interval(0.55)
	_loading_tween.tween_callback(_finish_loading)


func _scrim(parent: Control, axis: Vector2, offsets: Array, colors: Array) -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(offsets)
	gradient.colors = PackedColorArray(colors)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 512 if axis == Vector2.RIGHT else 2
	texture.height = 2 if axis == Vector2.RIGHT else 512
	texture.fill_to = axis
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	_place(rect, Vector4.ZERO, Vector4(0, 0, 1, 1))


func _set_loading_progress(value: float) -> void:
	if loading_percent == null:
		return
	loading_percent.text = GameLocale.text("Loading the valley  %d%%") % int(value)


func _finish_loading() -> void:
	if _loading_done or loading_screen == null:
		return
	_loading_done = true
	if _loading_tween != null and _loading_tween.is_valid():
		_loading_tween.kill()
	var fade := create_tween()
	fade.tween_property(loading_screen, "modulate:a", 0.0, 0.4)
	fade.tween_callback(func() -> void:
		if loading_screen != null:
			loading_screen.queue_free()
			loading_screen = null
	)


func _input(event: InputEvent) -> void:
	if _loading_done or loading_screen == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_finish_loading()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		_finish_loading()
		get_viewport().set_input_as_handled()


func hud(light: float, crystals: int, blocks: int) -> void:
	title_screen.hide()
	field_hud.show()
	modal_screen.hide()
	result_screen.hide()
	guide_screen.hide()
	expedition_menu.hide()
	light_bar.value = clampf(light, 0.0, 100.0)
	light_fill.bg_color = GOLD.lerp(Color("#f08060"), 1.0 - clampf(light / 40.0, 0.0, 1.0))
	light_text.text = "%d%%" % ceili(light_bar.value)
	crystal_text.text = "%d / 3" % crystals
	block_text.text = "%02d" % blocks
	for index in range(crystal_marks.size()):
		crystal_marks[index].bg_color = MOON if index < crystals else Color.TRANSPARENT
		crystal_marks[index].border_color = MOON if index < crystals else LINE


func set_light_active(active: bool) -> void:
	light_status.text = "Main mission · Light in use" if active else "Lobby · Light preserved"


func paused() -> void:
	title_screen.hide()
	result_screen.hide()
	guide_screen.hide()
	expedition_menu.hide()
	journal_screen.hide()
	modal_screen.show()
	resume_button.grab_focus()


func ended(won: bool, reason: String) -> void:
	title_screen.hide()
	modal_screen.hide()
	guide_screen.hide()
	expedition_menu.hide()
	journal_screen.hide()
	result_mark.text = "EXPEDITION COMPLETE" if won else "EXPEDITION ENDED"
	result_heading.text = Atlas.entry(_result_map_id).ending if won else "The descent ends"
	result_reason.text = reason
	result_checkpoint.visible = not won and not mission_checkpoint.text.is_empty()
	result_checkpoint.text = mission_checkpoint.text
	result_retry.visible = not won
	result_retry.text = "Retry checkpoint" if result_checkpoint.visible else "Retry expedition"
	result_crystals.text = GameLocale.text("%s mooncrystals") % crystal_text.text if _result_map_id == "vale" else Atlas.victory(_result_map_id).title
	result_feedback.text = ""
	result_screen.show()
	_focus_result()


func _focus_result() -> void:
	if result_retry.visible:
		result_retry.grab_focus()
	else:
		result_new.grab_focus()


func expedition_details(map_id: String, code: String, trail: PackedVector2Array, bounds: Rect2i, chart: Texture2D, light: float) -> void:
	_result_map_id = map_id
	result_map.text = ExpeditionMenu.map_name(map_id)
	result_light.text = "%.1f%%" % clampf(light, 0.0, 100.0)
	result_code.text = code
	result_copy.disabled = code.is_empty()
	result_chart.configure(trail, bounds, chart)


func expedition_hint(copy: String) -> void:
	hint_label.text = copy
	hint_panel.visible = not copy.is_empty()


func set_progression(progression: Progression) -> void:
	_progression = progression


func campaign_status(objective: String, checkpoint: String) -> void:
	mission_label.text = objective
	_checkpoint = checkpoint
	mission_checkpoint.text = GameLocale.text("Checkpoint  ·  %s") % GameLocale.text(checkpoint) if not checkpoint.is_empty() else ""
	mission_checkpoint.visible = not checkpoint.is_empty()


func toggle_mission_details() -> void:
	mission_details.visible = not mission_details.visible
	_refresh_mission_toggle_hint()


func _refresh_mission_toggle_hint() -> void:
	mission_toggle_hint.text = GameLocale.text("Tab · Hide" if mission_details.visible else "Tab · Show")


func economy_status(summary: String) -> void:
	if economy_label.text != summary:
		economy_label.text = summary
	economy_panel.visible = not summary.is_empty()


func mission_status(map_id: String, _crystal_count: int) -> void:
	_mission_map_id = map_id
	mission_map.text = ExpeditionMenu.map_name(map_id)
	mission_thumb.texture = _region_texture(map_id)
	mission_thumb_region.text = GameLocale.text(ExpeditionMenu.map_name(map_id)).to_upper()
	crystal_group.visible = map_id == "vale"
	resource_divider.visible = map_id == "vale"
	resource_panel.offset_left = -343 if map_id == "vale" else -177
	if _progression != null:
		var charm := "No charm"
		var companion := "Moonstag"
		for reward in _progression.reward_entries():
			if reward.equipped:
				if reward.kind == "companion":
					companion = reward.title
				else:
					charm = reward.title
		mission_loadout.text = "%s  ·  %s" % [GameLocale.text(companion), GameLocale.text(charm)]


func reward_notice(copy: String) -> void:
	if not reward_panel.visible:
		_reward_names.clear()
	_reward_names.append_array(copy.split("  ·  "))
	_refresh_reward_label()
	reward_panel.show()
	reward_timer.start()


func _refresh_reward_label() -> void:
	var names := PackedStringArray()
	for reward_name in _reward_names:
		names.append(GameLocale.text(reward_name))
	reward_label.text = GameLocale.text("Unlocked") + "  ·  " + "  ·  ".join(names)


func _refresh_language() -> void:
	for button in _language_buttons:
		button.text = _language_button_text()
	mission_status(_mission_map_id, 0)
	_refresh_briefing_copy()
	_refresh_mission_toggle_hint()
	mission_checkpoint.text = GameLocale.text("Checkpoint  ·  %s") % GameLocale.text(_checkpoint) if not _checkpoint.is_empty() else ""
	if reward_panel.visible:
		_refresh_reward_label()


func journal_open() -> bool:
	return journal_screen != null and journal_screen.visible


func maps() -> void:
	if expedition_menu.visible:
		return
	_map_source = _menu_source()
	_open_maps()


func _open_maps(keep_code := false) -> void:
	title_actions.hide()
	modal_screen.hide()
	result_screen.hide()
	guide_screen.hide()
	journal_screen.hide()
	if keep_code:
		expedition_menu.show()
		expedition_menu.confirm_button.grab_focus()
	else:
		expedition_menu.open(_picked_map)


func _close_maps() -> void:
	expedition_menu.hide()
	_return_to_menu(_map_source)


func _menu_source() -> MenuSource:
	if result_screen.visible:
		return MenuSource.RESULT
	if modal_screen.visible:
		return MenuSource.PAUSE
	return MenuSource.TITLE


func _return_to_menu(source: MenuSource) -> void:
	match source:
		MenuSource.RESULT:
			result_screen.show()
			_focus_result()
		MenuSource.PAUSE:
			paused()
		_:
			title()


func _select_expedition(map_id: String, seed: int) -> void:
	_picked_map = map_id
	expedition_menu.hide()
	expedition_selected.emit(map_id, seed)
	_request_start()


func _set_reduced_effects(enabled: bool) -> void:
	reduced_effects = enabled
	guide_effects.set_pressed_no_signal(enabled)
	expedition_menu.reduced_toggle.set_pressed_no_signal(enabled)


func guide(from_title: bool) -> void:
	title_screen.visible = from_title
	title_actions.hide()
	field_hud.visible = not from_title
	modal_screen.hide()
	result_screen.hide()
	expedition_menu.hide()
	guide_region.text = GameLocale.text("Every region is a voxel expedition with one twist; the atlas lists its win condition.") if from_title else ExpeditionMenu.mission_copy(_mission_map_id)
	if not from_title and not Rules.description(_mission_map_id).is_empty():
		guide_region.text += "\n" + GameLocale.text(Rules.description(_mission_map_id))
	guide_card.show()
	briefing_card.hide()
	guide_screen.show()
	guide_back_button.grab_focus()


func _request_start() -> void:
	if briefing_seen:
		start_requested.emit()
		return
	guide_card.hide()
	briefing_card.show()
	title_actions.hide()
	guide_screen.show()
	_refresh_briefing_copy()
	_animate_briefing()
	launch_button.grab_focus()


func _refresh_briefing_copy() -> void:
	if briefing_region == null:
		return
	briefing_region.text = GameLocale.text(ExpeditionMenu.map_name(_picked_map))
	var twist := Atlas.twist(_picked_map)
	briefing_rule.text = "%s  ·  %s  —  %s" % [GameLocale.text("TWIST"), GameLocale.text(twist.name), GameLocale.text(twist.detail)]
	briefing_mission.text = GameLocale.text(Atlas.victory(_picked_map).brief)
	briefing_art.texture = _region_texture(_picked_map)


func _animate_briefing() -> void:
	if _brief_pan != null:
		_brief_pan.kill()
	if _brief_pulse != null:
		_brief_pulse.kill()
	briefing_banner.modulate.a = 0.0
	for step in briefing_steps:
		step.modulate.a = 0.0
	var intro := create_tween()
	intro.set_parallel(true)
	intro.tween_property(briefing_banner, "modulate:a", 1.0, 0.35)
	for index in range(briefing_steps.size()):
		intro.tween_property(briefing_steps[index], "modulate:a", 1.0, 0.28).set_delay(0.10 + index * 0.07)
	_brief_pan = create_tween().set_loops()
	_brief_pan.tween_property(briefing_art, "position:x", 7.0, 7.0).from(-7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_brief_pan.tween_property(briefing_art, "position:x", -7.0, 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_brief_pulse = create_tween().set_loops()
	_brief_pulse.tween_property(briefing_glow, "modulate:a", 0.42, 1.2).set_trans(Tween.TRANS_SINE)
	_brief_pulse.tween_property(briefing_glow, "modulate:a", 0.95, 1.2).set_trans(Tween.TRANS_SINE)


func _launch_expedition() -> void:
	briefing_seen = true
	guide_screen.hide()
	start_requested.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	if journal_open():
		_close_journal()
		get_viewport().set_input_as_handled()
	elif guide_screen.visible and briefing_card.visible:
		_open_maps(true)
		get_viewport().set_input_as_handled()


func _build_title() -> void:
	title_screen = _surface(self)
	_rect(title_screen, Color("#23213b"), Vector4.ZERO, Vector4(0, 0, 1, 1))
	var art := TextureRect.new()
	art.texture = TITLE_ART
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.material = _contrast(1.32)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_screen.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gradient(title_screen, Color("#11101ff5"), Color("#18152100"), false, Vector4(0, 0, 0.89, 1))
	_gradient(title_screen, Color("#11101f00"), Color("#11101ff9"), true, Vector4(0, 0.64, 1, 1))

	var frame := Panel.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", _style(Color.TRANSPARENT, Color("#ecd6b661")))
	title_screen.add_child(frame)
	_place(frame, Vector4(18, 18, -18, -18), Vector4(0, 0, 1, 1))
	for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var x := 17.0 if corner.x == 0 else -22.0
		var y := 17.0 if corner.y == 0 else -22.0
		_rect(title_screen, GOLD, Vector4(x, y, x + 5, y + 5), Vector4(corner.x, corner.y, corner.x, corner.y))

	var story := VBoxContainer.new()
	story.mouse_filter = Control.MOUSE_FILTER_IGNORE
	story.add_theme_constant_override("separation", 0)
	title_screen.add_child(story)
	_place(story, Vector4(70, -166, 594, 116), Vector4(0, 0.5, 0, 0.5))

	_caption(story, "T H E   L A N T E R N   D E S C E N T", 16, GOLD)
	var heading := _caption(story, "Vespervale", 94, CREAM, DISPLAY)
	heading.add_theme_color_override("font_shadow_color", Color("#110f21"))
	heading.add_theme_constant_override("shadow_offset_y", 4)
	_caption(story, "Twelve regions lie beyond the light of camp.", 20, CREAM)
	_caption(story, "Meet Iona, cross the wilds, and bring the lantern home.", 17, MUTED)
	_spacer(story, 26)
	title_actions = VBoxContainer.new()
	title_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_actions.add_theme_constant_override("separation", 8)
	story.add_child(title_actions)
	var actions := HBoxContainer.new()
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_theme_constant_override("separation", 12)
	title_actions.add_child(actions)
	title_button = _button(actions, "Open atlas   ›", true, 204)
	title_button.pressed.connect(maps)
	_button(actions, "Field guide", false, 132).pressed.connect(func() -> void: guide_requested.emit())
	_add_journal_button(actions, 151)
	_language_button(title_actions, 132).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	var controls := HBoxContainer.new()
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.add_theme_constant_override("separation", 10)
	title_screen.add_child(controls)
	_place(controls, Vector4(70, -102, -70, -38), Vector4(0, 1, 1, 1))
	var art_frame := PanelContainer.new()
	art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_frame.custom_minimum_size = Vector2(128, 64)
	art_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var art_style := _style(Color("#151423f6"), Color("#f7bf7866"))
	art_style.set_corner_radius_all(2)
	art_frame.add_theme_stylebox_override("panel", art_style)
	controls.add_child(art_frame)
	var guide_art := TextureRect.new()
	guide_art.texture = CONTROL_ART
	guide_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	guide_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	guide_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	guide_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_frame.add_child(guide_art)
	_control(controls, "WASD", "Move")
	_control(controls, "MOUSE", "Look")
	_control(controls, "SPACE", "Jump")
	_control(controls, "G", "Interact")
	_control(controls, "Q", "Cast")
	_control(controls, "H", "Field guide")
	_control(controls, "ESC", "Pause")
	_rect(title_screen, Color("#ecd6b652"), Vector4(70, -112, -70, -111), Vector4(0, 1, 1, 1))


func _build_hud() -> void:
	field_hud = _surface(self)

	var lantern := _panel(field_hud, Vector4(24, 22, 278, 90))
	var lamp_row := HBoxContainer.new()
	lamp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lantern.add_child(lamp_row)
	_place(lamp_row, Vector4(15, 9, -15, 31), Vector4(0, 0, 1, 0))
	_caption(lamp_row, "L A N T E R N   L I G H T", 14, GOLD)
	light_text = _caption(lamp_row, "100%", 18, CREAM)
	light_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	light_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	light_bar = ProgressBar.new()
	light_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light_bar.show_percentage = false
	light_bar.value = 100
	light_fill = _style(GOLD, Color.TRANSPARENT, 0)
	light_bar.add_theme_stylebox_override("background", _style(Color("#372d42"), Color.TRANSPARENT, 0))
	light_bar.add_theme_stylebox_override("fill", light_fill)
	lantern.add_child(light_bar)
	_place(light_bar, Vector4(15, 36, -15, 43), Vector4(0, 0, 1, 0))
	for quarter in range(1, 4):
		_rect(light_bar, Color("#16132688"), Vector4(0, -1, 1, 1), Vector4(quarter / 4.0, 0, quarter / 4.0, 1))

	light_status = _caption(lantern, "Lobby · Light preserved", 13, MUTED)
	_place(light_status, Vector4(15, 47, -15, 64), Vector4(0, 0, 1, 0))

	resource_panel = _panel(field_hud, Vector4(-343, 22, -24, 90), Vector4(1, 0, 1, 0))
	var resource_row := HBoxContainer.new()
	resource_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resource_row.add_theme_constant_override("separation", 10)
	resource_panel.add_child(resource_row)
	_place(resource_row, Vector4(9, 10, -13, -10), Vector4(0, 0, 1, 1))
	var crystal_column := _resource_column(resource_row, "M O O N C R Y S T A L S", MOON, Rect2(0, 0, 32, 32))
	crystal_group = crystal_column.get_parent()
	var gem_row := HBoxContainer.new()
	gem_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gem_row.add_theme_constant_override("separation", 5)
	crystal_column.add_child(gem_row)
	crystal_text = _caption(gem_row, "0 / 3", 18, CREAM)
	crystal_text.custom_minimum_size.x = 43
	for index in range(3):
		var slot := Control.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.custom_minimum_size.x = 12
		gem_row.add_child(slot)
		var diamond := Panel.new()
		diamond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(diamond)
		_place(diamond, Vector4(2, -4, 10, 4), Vector4(0, 0.5, 0, 0.5))
		diamond.pivot_offset = Vector2(4, 4)
		diamond.rotation = PI / 4
		var marker_style := _style(Color.TRANSPARENT, LINE)
		diamond.add_theme_stylebox_override("panel", marker_style)
		crystal_marks.append(marker_style)
	var divider := ColorRect.new()
	divider.color = LINE
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	divider.custom_minimum_size.x = 1
	resource_row.add_child(divider)
	resource_divider = divider
	var blocks_column := _resource_column(resource_row, "L A N T E R N S", GOLD, Rect2(32, 0, 32, 32))
	block_text = _caption(blocks_column, "08", 18, CREAM)

	var center := Vector4(0.5, 0.5, 0.5, 0.5)
	_rect(field_hud, INK, Vector4(-8, -2, 8, 2), center)
	_rect(field_hud, INK, Vector4(-2, -8, 2, 8), center)
	_rect(field_hud, CREAM, Vector4(-7, -1, 7, 1), center)
	_rect(field_hud, CREAM, Vector4(-1, -7, 1, 7), center)

	var shortcuts := _panel(field_hud, Vector4(-470, -53, 470, -21), Vector4(0.5, 1, 0.5, 1))
	var hint := _caption(shortcuts, "WASD  Move   /   Mouse  Aim   /   Space  Jump   /   G  Interact   /   LMB  Mine   /   RMB  Lantern   /   Q  Cast   /   H  Guide   /   Esc  Pause", 15, MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	hint_panel = _panel(field_hud, Vector4(-225, 22, 225, 74), Vector4(0.5, 0, 0.5, 0))
	hint_label = _caption(hint_panel, "", 18, GOLD)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(hint_label, Vector4(14, 2, -14, -2), Vector4(0, 0, 1, 1))
	hint_panel.hide()

	var field_cards := _guide_column(field_hud, 302)
	field_cards.add_theme_constant_override("separation", 10)
	_place(field_cards, Vector4(24, 100, 326, 100))
	var mission := _hud_card(field_cards)
	var mission_content := _guide_column(mission, 0)
	mission_content.add_theme_constant_override("separation", 2)
	var thumb_frame := Control.new()
	thumb_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_frame.custom_minimum_size.y = 48
	thumb_frame.clip_contents = true
	mission_content.add_child(thumb_frame)
	mission_thumb = TextureRect.new()
	mission_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mission_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mission_thumb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mission_thumb.texture = _region_texture("vale")
	thumb_frame.add_child(mission_thumb)
	_place(mission_thumb, Vector4(-6, 0, 6, 0), Vector4(0, 0, 1, 1))
	_gradient(thumb_frame, Color("#100f1b00"), Color("#151423ee"), true, Vector4(0, 0.25, 1, 1))
	mission_thumb_region = _caption(thumb_frame, "", 11, CREAM)
	_place(mission_thumb_region, Vector4(2, -16, -2, -2), Vector4(0, 1, 1, 1))
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 8)
	mission_content.add_child(header)
	mission_map = _caption(header, "", 20, GOLD)
	mission_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mission_map.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mission_toggle_hint = _caption(header, "", 14, MOON)
	mission_toggle_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mission_label = _caption(mission_content, "", 17, CREAM)
	mission_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission_details = _guide_column(mission_content, 0)
	mission_details.add_theme_constant_override("separation", 0)
	_spacer(mission_details, 2)
	mission_checkpoint = _caption(mission_details, "", 14, MOON)
	mission_checkpoint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mission_checkpoint.hide()
	mission_loadout = _caption(mission_details, "", 14, MUTED)
	mission_loadout.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_refresh_mission_toggle_hint()

	economy_panel = _hud_card(field_cards)
	var ledger := _guide_column(economy_panel, 0)
	ledger.add_theme_constant_override("separation", 2)
	_caption(ledger, "SUPPLIES & GOLD", 13, GOLD)
	economy_label = _caption(ledger, "", 15, CREAM)
	economy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	economy_panel.hide()

	reward_panel = _panel(field_hud, Vector4(-322, -116, 322, -60), Vector4(0.5, 1, 0.5, 1))
	reward_label = _caption(reward_panel, "", 19, GOLD)
	reward_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reward_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(reward_label, Vector4(12, 2, -12, -2), Vector4(0, 0, 1, 1))
	reward_panel.hide()
	reward_timer = Timer.new()
	reward_timer.one_shot = true
	reward_timer.wait_time = 6.0
	reward_timer.timeout.connect(reward_panel.hide)
	add_child(reward_timer)


func _build_modal() -> void:
	modal_screen = _surface(self)
	_rect(modal_screen, Color("#100f1bc9"), Vector4.ZERO, Vector4(0, 0, 1, 1)).mouse_filter = Control.MOUSE_FILTER_STOP
	var card := _panel(modal_screen, Vector4(-268, -230, 268, 230), Vector4(0.5, 0.5, 0.5, 0.5))
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 7)
	card.add_child(content)
	_place(content, Vector4(28, 18, -28, -18), Vector4(0, 0, 1, 1))
	var modal_mark := _caption(content, "LANTERN WATCH", 15, GOLD)
	modal_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var modal_heading := _caption(content, "At rest", 51, CREAM, DISPLAY)
	modal_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var modal_text := _caption(content, "Your descent is paused.", 19, MUTED)
	modal_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_spacer(content, 9)
	resume_button = _button(content, "Resume descent   ›", true, 242)
	resume_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	pause_guide_button = _button(content, "Field guide", false, 242)
	pause_guide_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pause_guide_button.pressed.connect(func() -> void: guide_requested.emit())
	_add_journal_button(content, 242).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var maps_button := _button(content, "New expedition", false, 242)
	maps_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	maps_button.pressed.connect(func() -> void: map_requested.emit())
	_language_button(content, 242).size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _build_result() -> void:
	result_screen = _surface(self)
	_rect(result_screen, Color("#100f1bdc"), Vector4.ZERO, Vector4(0, 0, 1, 1)).mouse_filter = Control.MOUSE_FILTER_STOP
	var card := _panel(result_screen, Vector4(-465, -275, 465, 275), Vector4(0.5, 0.5, 0.5, 0.5))
	var content := _guide_column(card, 0)
	_place(content, Vector4(32, 18, -32, -22), Vector4(0, 0, 1, 1))
	result_mark = _caption(content, "", 15, GOLD)
	result_heading = _caption(content, "", 50, CREAM, DISPLAY)
	result_reason = _caption(content, "", 19, MUTED)
	result_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_checkpoint = _caption(content, "", 16, MOON)
	_guide_divider(content)

	var columns := HBoxContainer.new()
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.add_theme_constant_override("separation", 27)
	content.add_child(columns)
	var route := _guide_column(columns, 473)
	_caption(route, "Your route", 28, CREAM, DISPLAY)
	result_chart = ExpeditionMenu.TrailChart.new()
	result_chart.custom_minimum_size.y = 211
	route.add_child(result_chart)
	_caption(route, "Cyan  Start     /     Gold  Route     /     White  End", 15, MUTED)

	var summary := _guide_column(columns, 290)
	result_map = _caption(summary, "", 31, CREAM, DISPLAY)
	result_crystals = _caption(summary, "", 19, MOON)
	_caption(summary, "Finishing light", 16, MUTED)
	result_light = _caption(summary, "", 36, GOLD, DISPLAY)
	_spacer(summary, 3)
	_caption(summary, "Expedition code", 16, MUTED)
	result_code = LineEdit.new()
	result_code.editable = false
	result_code.custom_minimum_size.y = 35
	result_code.add_theme_font_override("font", BODY)
	result_code.add_theme_font_size_override("font_size", 19)
	result_code.add_theme_color_override("font_uneditable_color", CREAM)
	var code_style := _style(INK, LINE)
	code_style.content_margin_left = 9
	result_code.add_theme_stylebox_override("read_only", code_style)
	summary.add_child(result_code)
	result_feedback = _caption(summary, "", 15, MOON)
	result_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var actions := _guide_footer(content)
	_add_journal_button(actions, 125)
	result_copy = _button(actions, "Copy expedition code", false, 208)
	result_copy.disabled = true
	result_copy.pressed.connect(_copy_expedition_code)
	result_new = _button(actions, "New expedition", false, 168)
	result_new.pressed.connect(func() -> void: map_requested.emit())
	result_retry = _button(actions, "Retry checkpoint", true, 180)
	result_retry.pressed.connect(func() -> void: restart_requested.emit())


func _copy_expedition_code() -> void:
	DisplayServer.clipboard_set(result_code.text)
	result_code.grab_focus()
	result_code.select_all()
	result_feedback.text = "Code selected. Press Ctrl+C or Cmd+C if needed."


func _add_journal_button(parent: Control, width: int) -> Button:
	var button := _button(parent, "Journal", false, width)
	button.pressed.connect(_open_journal.bind(button))
	return button


func _open_journal(source_button: Button) -> void:
	if _progression == null:
		return
	_journal_source = _menu_source()
	journal_source_button = source_button
	title_actions.hide()
	modal_screen.hide()
	result_screen.hide()
	guide_screen.hide()
	expedition_menu.hide()
	_populate_journal()
	journal_screen.show()
	journal_scroll.scroll_vertical = 0
	journal_back_button.grab_focus()


func _close_journal() -> void:
	journal_screen.hide()
	_return_to_menu(_journal_source)
	journal_source_button.grab_focus()


func _build_journal() -> void:
	journal_screen = _surface(self)
	_rect(journal_screen, Color("#100f1bef"), Vector4.ZERO, Vector4(0, 0, 1, 1)).mouse_filter = Control.MOUSE_FILTER_STOP
	var card := _panel(journal_screen, Vector4(-465, -293, 465, 293), Vector4(0.5, 0.5, 0.5, 0.5))
	var content := _build_guide_card(card, "Expedition journal")
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 22)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(columns)

	var challenges := _guide_column(columns, 0)
	var heading := HBoxContainer.new()
	challenges.add_child(heading)
	_caption(heading, "Challenges", 32, CREAM, DISPLAY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	journal_count = _caption(heading, "", 16, GOLD)
	journal_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	journal_scroll = ScrollContainer.new()
	journal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	journal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	journal_scroll.follow_focus = true
	journal_scroll.focus_mode = Control.FOCUS_ALL
	journal_scroll.add_theme_stylebox_override("panel", _style(INK, LINE))
	journal_scroll.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, GOLD, 2))
	journal_scroll.gui_input.connect(_scroll_challenges)
	challenges.add_child(journal_scroll)
	journal_entries = _guide_column(journal_scroll, 0)
	journal_entries.add_theme_constant_override("separation", 0)

	var equipment := _guide_column(columns, 270)
	equipment.size_flags_horizontal = Control.SIZE_FILL
	_caption(equipment, "Next expedition", 32, CREAM, DISPLAY)
	_guide_copy(equipment, "Equipment applies when you start or retry an expedition.")
	companion_picker = _equipment_picker(equipment, "Summon")
	companion_effect = _equipment_effect(equipment)
	charm_picker = _equipment_picker(equipment, "Charm")
	charm_effect = _equipment_effect(equipment)

	_guide_divider(content)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(actions)
	journal_back_button = _button(actions, "Back", false, 132)
	journal_back_button.pressed.connect(_close_journal)


func _scroll_challenges(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed:
		return
	var page_height := int(journal_scroll.size.y)
	match event.keycode:
		KEY_UP: journal_scroll.scroll_vertical -= 32
		KEY_DOWN: journal_scroll.scroll_vertical += 32
		KEY_PAGEUP: journal_scroll.scroll_vertical -= page_height
		KEY_PAGEDOWN: journal_scroll.scroll_vertical += page_height
		KEY_HOME: journal_scroll.scroll_vertical = 0
		KEY_END: journal_scroll.scroll_vertical = int(journal_scroll.get_v_scroll_bar().max_value)
		_: return
	journal_scroll.accept_event()


func _equipment_picker(parent: Control, label: String) -> OptionButton:
	_caption(parent, label, 18, GOLD)
	var picker := OptionButton.new()
	picker.custom_minimum_size = Vector2(246, 42)
	picker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	picker.add_theme_font_override("font", BODY)
	picker.add_theme_font_size_override("font_size", 19)
	picker.add_theme_color_override("font_color", CREAM)
	picker.add_theme_color_override("font_hover_color", CREAM)
	picker.add_theme_stylebox_override("normal", _style(Color("#282236"), LINE))
	picker.add_theme_stylebox_override("hover", _style(Color("#3b2e47"), GOLD))
	picker.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, GOLD, 2))
	picker.item_selected.connect(_equip_reward.bind(picker))
	var popup := picker.get_popup()
	popup.add_theme_font_override("font", BODY)
	popup.add_theme_font_size_override("font_size", 18)
	popup.add_theme_color_override("font_color", CREAM)
	popup.add_theme_color_override("font_hover_color", CREAM)
	popup.add_theme_stylebox_override("panel", _style(INK, LINE))
	popup.add_theme_stylebox_override("hover", _style(Color("#3b2e47"), GOLD))
	parent.add_child(picker)
	return picker


func _equipment_effect(parent: Control) -> Label:
	var label := _caption(parent, "", 17, CREAM)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.y = 48
	return label


func _equip_reward(index: int, picker: OptionButton) -> void:
	_progression.equip(picker.get_item_metadata(index))
	_refresh_equipment_effects(_progression.reward_entries())


func _populate_journal() -> void:
	for child in journal_entries.get_children():
		journal_entries.remove_child(child)
		child.queue_free()
	companion_picker.clear()
	charm_picker.clear()
	charm_picker.add_item(GameLocale.text("No charm"))
	charm_picker.set_item_metadata(0, "")
	charm_picker.select(0)

	var rewards := _progression.reward_entries()
	var reward_details: Dictionary[String, String] = {}
	for reward in rewards:
		reward_details[reward.title] = reward.text
		if reward.unlocked:
			var picker := companion_picker if reward.kind == "companion" else charm_picker
			picker.add_item(GameLocale.text(reward.title))
			picker.set_item_metadata(picker.item_count - 1, reward.id)
			if reward.equipped:
				picker.select(picker.item_count - 1)
	_refresh_equipment_effects(rewards)

	var challenges := _progression.challenge_entries()
	var completed := 0
	for challenge in challenges:
		if challenge.complete:
			completed += 1
		_journal_entry(challenge, reward_details.get(challenge.reward, ""))
	journal_count.text = GameLocale.text("%d / %d complete") % [completed, challenges.size()]


func _refresh_equipment_effects(rewards: Array[Dictionary]) -> void:
	charm_effect.text = "Your lantern uses its standard expedition rules."
	for reward in rewards:
		if reward.equipped:
			var effect := companion_effect if reward.kind == "companion" else charm_effect
			effect.text = reward.text


func _journal_entry(challenge: Dictionary, reward_detail: String) -> void:
	var panel := PanelContainer.new()
	var skin := _style(Color("#211d30") if challenge.complete else Color("#171525"), LINE)
	skin.set_border_width_all(0)
	skin.border_width_bottom = 1
	skin.content_margin_left = 13
	skin.content_margin_right = 13
	skin.content_margin_top = 8
	skin.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", skin)
	journal_entries.add_child(panel)
	var entry := _guide_column(panel, 0)
	entry.add_theme_constant_override("separation", 3)
	var heading := HBoxContainer.new()
	entry.add_child(heading)
	_caption(heading, challenge.title, 22, CREAM, DISPLAY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var status := "Complete" if challenge.complete else "%d / %d" % [floori(challenge.progress), int(challenge.goal)]
	_caption(heading, status, 16, GOLD if challenge.complete else MUTED)
	_guide_copy(entry, challenge.text)

	var progress := ProgressBar.new()
	progress.show_percentage = false
	progress.max_value = challenge.goal
	progress.value = challenge.progress
	progress.custom_minimum_size.y = 4
	progress.add_theme_stylebox_override("background", _style(Color("#494059"), Color.TRANSPARENT, 0))
	progress.add_theme_stylebox_override("fill", _style(GOLD if challenge.complete else MOON, Color.TRANSPARENT, 0))
	entry.add_child(progress)

	var reward_status := "Unlocked" if challenge.complete else "Reward"
	var reward := _caption(entry, "%s  ·  %s" % [GameLocale.text(reward_status), GameLocale.text(challenge.reward)], 17, MOON)
	reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_copy(entry, reward_detail)


func _build_guide() -> void:
	guide_screen = _surface(self)
	var backdrop := _rect(guide_screen, Color("#100f1bdc"), Vector4.ZERO, Vector4(0, 0, 1, 1))
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	var center := Vector4(0.5, 0.5, 0.5, 0.5)
	guide_card = _panel(guide_screen, Vector4(-465, -300, 465, 300), center)
	briefing_card = _panel(guide_screen, Vector4(-434, -270, 434, 270), center)

	var guide_content := _build_guide_card(guide_card, "Field guide")
	var guide_columns := HBoxContainer.new()
	guide_columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guide_columns.add_theme_constant_override("separation", 24)
	guide_content.add_child(guide_columns)
	var controls := _guide_column(guide_columns, 320)
	controls.add_theme_constant_override("separation", 2)
	_guide_banner(controls)
	_guide_control(controls, "WASD", "Move")
	_guide_control(controls, "Mouse", "Look and aim")
	_guide_control(controls, "Space", "Jump")
	_guide_control(controls, "G", "Talk, travel, use stations, tend crops")
	_guide_control(controls, "LMB / RMB", "Mine the outlined block / place a lantern")
	_guide_control(controls, "F / E", "Call companion / ride or dismount")
	_guide_control(controls, "Q", "Aim and cast at a socket or the Warden")
	_guide_control(controls, "Tab / H / Esc", "Mission details / guide / pause")
	_spacer(controls, 1)
	_guide_copy(controls, "Placed lanterns lure Gloamlings. With Cloud Hare equipped, tap Space midair for a second leap while riding.")

	var reference := _guide_column(guide_columns, 418)
	reference.add_theme_constant_override("separation", 5)
	_caption(reference, "The expedition", 31, CREAM, DISPLAY)
	_guide_copy(reference, "Meet Iona at camp. Bring her a sunroot from the Farm and finish three field assignments to open the expedition gate.")
	guide_region = _caption(reference, "", 17, MOON)
	guide_region.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_copy(reference, "Your current objective explains how to win. If you fall or lose your light, retry from a checkpoint.")
	_caption(reference, "Minimap & light", 27, CREAM, DISPLAY)
	_guide_copy(reference, "Circles mark objectives and dashed lines mark dormant crossings. In Shrine Vale, diamonds mark mooncrystals.")
	_guide_copy(reference, "Camp, districts, and side assignments preserve light. Cross the expedition gate to start the region’s challenge.")

	var guide_actions := _guide_footer(guide_content)
	guide_effects = CheckButton.new()
	guide_effects.text = "Reduced effects"
	guide_effects.custom_minimum_size.x = 169
	guide_effects.add_theme_font_override("font", BODY)
	guide_effects.add_theme_font_size_override("font_size", 17)
	guide_effects.add_theme_color_override("font_color", MUTED)
	guide_effects.toggled.connect(_set_reduced_effects)
	guide_actions.add_child(guide_effects)
	var guide_actions_gap := Control.new()
	guide_actions_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guide_actions_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_actions.add_child(guide_actions_gap)
	guide_back_button = _button(guide_actions, "Back", false, 132)
	guide_back_button.pressed.connect(func() -> void: guide_closed.emit())

	var brief_content := _build_guide_card(briefing_card, "Expedition briefing")
	briefing_banner = Control.new()
	briefing_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	briefing_banner.custom_minimum_size.y = 190
	briefing_banner.clip_contents = true
	brief_content.add_child(briefing_banner)
	briefing_art = TextureRect.new()
	briefing_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	briefing_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	briefing_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	briefing_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	briefing_art.texture = _region_texture("vale")
	briefing_banner.add_child(briefing_art)
	_place(briefing_art, Vector4(-7, -4, 7, 4), Vector4(0, 0, 1, 1))
	_gradient(briefing_banner, Color("#100f1bf6"), Color("#100f1b00"), false, Vector4(0, 0, 0.8, 1))
	_gradient(briefing_banner, Color("#100f1b00"), Color("#100f1bee"), true, Vector4(0, 0.5, 1, 1))
	briefing_glow = _rect(briefing_banner, Color(GOLD, 0.7), Vector4(0, 0, 3, 1), Vector4(0, 0, 0, 1))
	var brief_mark := _caption(briefing_banner, GameLocale.text("FIELD GUIDE   ·   EXPEDITION ROUTE"), 12, GOLD)
	_place(brief_mark, Vector4(16, 12, 520, 28), Vector4(0, 0, 0, 0))
	briefing_region = _caption(briefing_banner, "", 36, CREAM, DISPLAY)
	_place(briefing_region, Vector4(14, 24, 500, 68), Vector4(0, 0, 0, 0))
	briefing_rule = _caption(briefing_banner, "", 14, GOLD)
	briefing_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(briefing_rule, Vector4(16, 62, 560, 98), Vector4(0, 0, 0, 0))
	briefing_mission = _caption(briefing_banner, "", 14, CREAM)
	briefing_mission.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(briefing_mission, Vector4(16, 98, 510, 154), Vector4(0, 0, 0, 0))
	_rect(briefing_banner, Color("#100f1bd9"), Vector4(10, -32, 224, -6), Vector4(0, 1, 0, 1))
	var brief_chips := _caption(briefing_banner, GameLocale.text("1  Camp   ·   2  Gate   ·   3  Goal"), 12, GOLD)
	_place(brief_chips, Vector4(16, -27, -16, -7), Vector4(0, 1, 1, 1))
	var brief_steps := HBoxContainer.new()
	brief_steps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brief_steps.add_theme_constant_override("separation", 22)
	brief_content.add_child(brief_steps)
	briefing_steps.clear()
	briefing_steps.append(_brief_step(brief_steps, "01", "Visit the Farm", "Press G at the Farm gate. Grow a sunroot for Iona and use the return gate to reach camp."))
	briefing_steps.append(_brief_step(brief_steps, "02", "Follow your contract", "Finish three regional assignments. Follow the minimap through the expedition gate to start the main challenge."))
	briefing_steps.append(_brief_step(brief_steps, "03", "Complete the challenge", "Use the objective on your HUD. If you fall or run out of light, retry from your latest checkpoint."))
	_spacer(brief_content, 2)
	_caption(brief_content, "Your lantern light is preserved outside the main missions. Press H for the field guide.", 15, MOON)
	var brief_actions := _guide_footer(brief_content)
	_button(brief_actions, "Back", false, 92).pressed.connect(func() -> void: _open_maps(true))
	launch_button = _button(brief_actions, "Begin expedition   ›", true, 204)
	launch_button.pressed.connect(_launch_expedition)


func _build_guide_card(card: Control, heading: String) -> VBoxContainer:
	var content := _guide_column(card, 0)
	_place(content, Vector4(36, 22, -36, -22), Vector4(0, 0, 1, 1))
	_caption(content, heading, 52, CREAM, DISPLAY)
	_guide_divider(content)
	return content


func _guide_column(parent: Control, width: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.custom_minimum_size.x = width
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 7)
	parent.add_child(column)
	return column


func _guide_control(parent: Control, key: String, action: String) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var keycap := _caption(row, key, 14, GOLD)
	keycap.custom_minimum_size.x = 76
	keycap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var key_style := _style(Color("#262238"), LINE)
	key_style.content_margin_top = 2
	key_style.content_margin_bottom = 2
	key_style.set_corner_radius_all(2)
	keycap.add_theme_stylebox_override("normal", key_style)
	var description := _caption(row, action, 15, CREAM)
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _guide_copy(parent: Control, copy: String) -> void:
	var label := _caption(parent, copy, 17, MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _brief_step(parent: Control, number: String, heading: String, copy: String) -> Control:
	var step := _guide_column(parent, 200)
	step.add_theme_constant_override("separation", 2)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 7)
	step.add_child(head)
	var badge := _caption(head, number, 11, INK)
	var badge_style := _style(GOLD, GOLD)
	badge_style.content_margin_left = 5
	badge_style.content_margin_right = 5
	badge_style.set_corner_radius_all(2)
	badge.add_theme_stylebox_override("normal", badge_style)
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption(head, heading, 24, GOLD, DISPLAY)
	_guide_copy(step, copy)
	return step


func _guide_footer(parent: Control) -> HBoxContainer:
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(gap)
	_guide_divider(parent)
	var actions := HBoxContainer.new()
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	parent.add_child(actions)
	return actions


func _guide_divider(parent: Control) -> void:
	var divider := ColorRect.new()
	divider.color = LINE
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	divider.custom_minimum_size.y = 1
	parent.add_child(divider)


func _surface(parent: Node) -> Control:
	var surface := Control.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return surface


func _rect(parent: Control, color: Color, offsets: Vector4, anchors := Vector4.ZERO) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	_place(rect, offsets, anchors)
	return rect


func _gradient(parent: Control, first: Color, last: Color, vertical: bool, anchors: Vector4) -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([first, last])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 2 if vertical else 512
	texture.height = 256 if vertical else 2
	texture.fill_to = Vector2.DOWN if vertical else Vector2.RIGHT
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	_place(rect, Vector4.ZERO, anchors)


func _panel(parent: Control, offsets: Vector4, anchors := Vector4.ZERO) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(Color("#151423f6"), LINE))
	parent.add_child(panel)
	_place(panel, offsets, anchors)
	return panel


func _hud_card(parent: VBoxContainer) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _style(Color("#151423f6"), LINE)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


func _place(control: Control, offsets: Vector4, anchors := Vector4.ZERO) -> void:
	control.anchor_left = anchors.x
	control.anchor_top = anchors.y
	control.anchor_right = anchors.z
	control.anchor_bottom = anchors.w
	control.offset_left = offsets.x
	control.offset_top = offsets.y
	control.offset_right = offsets.z
	control.offset_bottom = offsets.w


func _caption(parent: Control, copy: String, font_size: int, color: Color, font: Font = BODY) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = copy
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _control(parent: Control, keys: String, action: String) -> void:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.custom_minimum_size.x = 88
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 2)
	parent.add_child(column)
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var cap_style := _style(Color("#262238"), Color("#8c778e"))
	cap_style.content_margin_left = 6
	cap_style.content_margin_right = 6
	cap_style.content_margin_top = 1
	cap_style.content_margin_bottom = 1
	cap_style.set_corner_radius_all(2)
	cap.add_theme_stylebox_override("panel", cap_style)
	column.add_child(cap)
	_caption(cap, keys, 12, GOLD)
	_caption(column, action, 13, CREAM)


func _region_texture(map_id: String) -> AtlasTexture:
	if _preview_sheet == null and ResourceLoader.exists(PREVIEW_SHEET):
		_preview_sheet = load(PREVIEW_SHEET)
	if _preview_sheet == null:
		return null
	var ids := Atlas.ids()
	var index := ids.find(map_id)
	if index < 0:
		return null
	@warning_ignore("integer_division")
	var rows := ids.size() / PREVIEW_COLUMNS
	var tile := _preview_sheet.get_size() / Vector2(PREVIEW_COLUMNS, rows)
	@warning_ignore("integer_division")
	var cell := Vector2(index % PREVIEW_COLUMNS, index / PREVIEW_COLUMNS)
	var image := AtlasTexture.new()
	image.atlas = _preview_sheet
	image.region = Rect2(cell * tile, tile)
	image.filter_clip = true
	return image


func _guide_banner(parent: Control) -> void:
	var frame := Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.custom_minimum_size.y = 116
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	parent.add_child(frame)
	var art := TextureRect.new()
	art.texture = CONTROL_ART
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(art)
	_place(art, Vector4(-8, -4, 8, 4), Vector4(0, 0, 1, 1))
	_gradient(frame, Color("#100f1b00"), Color("#100f1bee"), true, Vector4(0, 0, 1, 1))
	var title := _caption(frame, "Controls", 30, CREAM, DISPLAY)
	_place(title, Vector4(13, -37, -12, -4), Vector4(0, 1, 1, 1))
	var edge := _rect(frame, Color("#f7bf7866"), Vector4(0, 0, 2, 1), Vector4(0, 0, 0, 1))
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _resource_column(parent: Control, heading: String, color: Color, icon_region: Rect2) -> VBoxContainer:
	var group := HBoxContainer.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_theme_constant_override("separation", 3)
	parent.add_child(group)
	var atlas := AtlasTexture.new()
	atlas.atlas = INVENTORY_ART
	atlas.region = icon_region
	atlas.filter_clip = true
	var icon := TextureRect.new()
	icon.texture = atlas
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.material = _contrast(1.43, 0.09)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_child(icon)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 1)
	group.add_child(column)
	_caption(column, heading, 13, color)
	return column


func _spacer(parent: Control, height: int) -> void:
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.custom_minimum_size.y = height
	parent.add_child(spacer)


func _language_button(parent: Control, width: int) -> Button:
	var button := _button(parent, _language_button_text(), false, width)
	button.tooltip_text = "Switch language"
	button.pressed.connect(_toggle_language)
	_language_buttons.append(button)
	return button


func _language_button_text() -> String:
	return "English" if GameLocale.language == "vi" else "Tiếng Việt"


func _toggle_language() -> void:
	GameLocale.set_language("en" if GameLocale.language == "vi" else "vi")


func _button(parent: Control, copy: String, primary: bool, width: int) -> Button:
	var button := Button.new()
	button.text = copy
	button.custom_minimum_size = Vector2(width, 45)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", BODY)
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", INK if primary else CREAM)
	button.add_theme_color_override("font_hover_color", INK if primary else CREAM)
	button.add_theme_color_override("font_focus_color", INK if primary else CREAM)
	button.add_theme_color_override("font_pressed_color", INK if primary else GOLD)
	button.add_theme_stylebox_override("normal", _style(GOLD if primary else Color("#282236"), GOLD if primary else LINE))
	button.add_theme_stylebox_override("hover", _style(Color("#ffdb9f") if primary else Color("#3b2e47"), GOLD))
	button.add_theme_stylebox_override("pressed", _style(Color("#df9d62") if primary else Color("#3b2e47"), GOLD))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, Color("#ffedcb")))
	parent.add_child(button)
	return button


func _style(fill: Color, border: Color, width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	return style


func _contrast(amount: float, brightness := 0.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ART_CONTRAST
	material.set_shader_parameter(&"contrast", amount)
	material.set_shader_parameter(&"brightness", brightness)
	return material
