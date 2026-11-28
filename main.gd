extends Node3D

enum State { TITLE, PLAYING, PAUSED, GUIDE, CINEMA, ENDED }
enum Action { NONE, MINE, PLACE, HAIL, RIDE, CAST, INTERACT }

const Atlas = preload("res://atlas.gd")
const FinaleTraversal = preload("res://finale_traversal.gd")
const FinaleWorkshops = preload("res://finale_workshops.gd")
const Navigation = preload("res://navigation.gd")
const Progression = preload("res://progression.gd")
const SHRINE_CHARGE_TIME := 1.2
const CRYSTAL_GOAL := 3
const STARTING_BLOCKS := 8
const WALK_COST := 0.76
const PLACE_COST := 8.0
const CRYSTAL_LIGHT := 38.0
const VOID_DEPTH := -20.0

@onready var world = $World
@onready var player = $Player
@onready var interface = $Interface
@onready var chimes = $Chimes
@onready var lanterns: Node3D = $Lanterns
@onready var target: MeshInstance3D = $Target

var districts := preload("res://districts.gd").new()
var rules := preload("res://region_rules.gd").new()
var trials := preload("res://map_trials.gd").new()
var finale
var _chapter: Dictionary
var _paid_assignments := 0
var campaign := preload("res://campaign.gd").new()
var warden := preload("res://warden.gd").new()
var cinema := preload("res://cinematic.gd").new()
var _lens := Camera3D.new()
var _shot_focus := Vector3.ZERO
var _shot_age := 0.0
var _collected_cells: Array[Vector3i] = []
var _cleared := false
var progression := Progression.new()
var _charm := ""
var _ward_ready := false
var _targets: Array[Vector3] = []
var _shrine_charge := 0.0
var _near_shrine := false
var _travel_unrecorded := 0.0
var _riding_unrecorded := 0.0
var _state := State.TITLE
var _guide_from_title := false
var _action := Action.NONE
var _seed := randi_range(0, 2147483647)
var _map_id := "vale"
var _trail := PackedVector2Array()
var _notice := ""
var _notice_time := 0.0
var _bridge_index := -1
var _bridges: Array = []
var _preview := MeshInstance3D.new()
var _lantern_positions: Array[Vector3] = []
var _spell := preload("res://cast_ribbon.gd").new()
var _light := 100.0
var _crystals := 0
var _blocks := STARTING_BLOCKS
var _capture_deadline_ms := 0
var _placed_lights: Dictionary[Vector3i, OmniLight3D] = {}
var _navigation := Navigation.new()


func _ready() -> void:
	progression.load_progress()
	interface.set_progression(progression)
	world.gloamling_lured.connect(func() -> void: _record("lure"))
	interface.start_requested.connect(_restart)
	interface.expedition_selected.connect(_select_expedition)
	interface.map_requested.connect(interface.maps)
	add_child(_spell)
	add_child(campaign)
	add_child(districts)
	add_child(trials)
	districts.traveled.connect(_travel)
	districts.notice.connect(_notify)
	districts.harvested.connect(_harvested)
	trials.done.connect(_assignments_complete)
	trials.notice.connect(_notify)
	warden.weapon_landed.connect(func() -> void: districts.economy.wear_weapon())
	add_child(warden)
	add_child(cinema)
	add_child(_lens)
	player.camera.make_current()
	campaign.notice.connect(_notify)
	campaign.scene_requested.connect(_show_scene)
	warden.defeated.connect(_boss_defeated)
	cinema.finished.connect(_close_scene)
	_make_cast_preview()
	interface.restart_requested.connect(_retry)
	interface.resume_requested.connect(_resume)
	interface.guide_requested.connect(_open_guide)
	interface.guide_closed.connect(_close_guide)
	GameLocale.changed.connect(_refresh_language)
	get_window().focus_exited.connect(_pause)
	_make_selection_outline()
	interface.field_hud.add_child(_navigation)
	player.show_lantern(false)
	interface.title()


func _input(event: InputEvent) -> void:
	if _state == State.CINEMA:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
			cinema.skip()
			get_viewport().set_input_as_handled()
		return
	if interface.expedition_menu.visible or interface.journal_open():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_H:
		if _state == State.PLAYING or _state == State.PAUSED:
			_open_guide()
			get_viewport().set_input_as_handled()
			return
	if _state == State.GUIDE and event.is_action_pressed(&"ui_cancel"):
		_close_guide()
		get_viewport().set_input_as_handled()
		return
	if _state != State.PLAYING:
		return
	if event.is_action_pressed(&"ui_cancel"):
		_pause()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_TAB:
		interface.toggle_mission_details()
		get_viewport().set_input_as_handled()
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if _finale_active() and finale.key(event):
			get_viewport().set_input_as_handled()
			return
		match event.physical_keycode:
			KEY_F: _action = Action.HAIL
			KEY_E: _action = Action.RIDE
			KEY_Q: _action = Action.CAST
			KEY_G: _action = Action.INTERACT
	if event is InputEventMouseMotion:
		player.look(event.screen_relative)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_action = Action.MINE
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_action = Action.PLACE


func _physics_process(delta: float) -> void:
	if _state == State.CINEMA:
		_shot_age += delta
		campaign.animate_scene(delta)
		if campaign.phase == "won" and _map_id == "vale":
			warden.tick(delta, player.global_position)
		_frame_shot()
		cinema.advance(delta)
		return
	if _state != State.PLAYING:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and Time.get_ticks_msec() >= _capture_deadline_ms:
		_pause()
		return
	var in_field: bool = districts.area == "field"
	if in_field:
		rules.advance(delta, player.position, _lantern_positions, player.is_on_floor())
	var speed: float = rules.speed() if in_field else 1.0
	if _map_id == "reed" and _finale_active():
		speed = maxf(speed, finale.speed())
	var distance: float = player.walk(delta, speed)
	_travel_unrecorded += distance
	if player.is_riding():
		_riding_unrecorded += distance
	if _travel_unrecorded >= 1.0:
		_record_distance()
	districts.tick(delta, player.global_position)
	if districts.area != "field":
		_notice_time = maxf(0.0, _notice_time - delta)
		_update_target()
		_refresh_hud()
		return
	if player.global_position.y < VOID_DEPTH:
		_end(false, "You fell into the void.")
		return
	if trials.active:
		trials.tick(delta, player.global_position)
		_pay_assignments()
	campaign.tick(delta, player.global_position)
	_update_mission()
	if _mission_active():
		var travel_factor: float = districts.economy.riding_factor() if player.is_riding() else districts.economy.movement_factor()
		_spend_light(distance * _movement_cost() * travel_factor * rules.travel_cost())
		_light = rules.recharge(delta, _light)
	if _finale_active():
		finale.tick(delta, player)
		_blocks += finale.supply_credit
		finale.supply_credit = 0
		if _state != State.PLAYING:
			return
	if campaign.phase == "boss":
		var damage: float = warden.tick(delta, player.global_position, _mission_active())
		if _mission_active() and damage > 0.0:
			_spend_light(damage)
			chimes.play("moth")
			_notify("Warden hit! Move away from its warning marks.")
	_charge_shrine(delta)
	_append_trail()
	_notice_time = maxf(_notice_time - delta, 0.0)
	_spell.advance(delta)
	var siphon: float = world.tick_encounters(delta, player.global_position, _lantern_positions)
	if _mission_active() and siphon > 0.0 and not rules.prevents_siphon():
		var loss := _siphon_cost(siphon)
		_spend_light(loss)
		if loss == 0.0:
			_notify("Gloamward shielded your lantern.")
		else:
			_notify(GameLocale.text("Gloamling stole %s light! Place a lantern to lure it away.") % str(loss))
		chimes.play("moth")
	if _mission_active() and _light <= 0.0:
		_end(false, "Your lantern went out.")
		return
	_track_bridge()
	_update_target()
	if _state == State.PLAYING:
		_refresh_hud()
		if _mission_active() and _light <= 0.0:
			_end(false, "Your lantern went out.")


func _select_expedition(map_id: String, expedition_seed: int) -> void:
	_map_id = map_id
	_seed = expedition_seed
	_state = State.TITLE


func _start() -> void:
	player.reset_at(world.spawn_position())
	player.select_companion(progression.companion())
	player.set_charm(_charm)
	_append_trail()
	_resume()


func _restart() -> void:
	_save_progress()
	_charm = progression.active_charm()
	_cleared = false
	_paid_assignments = 0
	_chapter = Atlas.entry(_map_id)
	_collected_cells.clear()
	warden.stop()
	_reset_supplies()
	_generate_landscape()
	campaign.setup(world, _map_id)
	trials.setup(world, _map_id)
	_setup_finale()
	_update_objective()
	_start()
	_show_scene(_chapter.name, _chapter.story, campaign.npc_focus())


func _reset_supplies() -> void:
	rules.reset(_map_id)
	for lantern in _placed_lights.values():
		lantern.visible = false
		lantern.queue_free()
	_placed_lights.clear()
	_lantern_positions.clear()
	_spell.clear()
	_trail.clear()
	_notice = ""
	_notice_time = 0.0
	_bridge_index = -1
	_light = 100.0
	_crystals = 0
	_blocks = STARTING_BLOCKS + (6 if _charm == "quarry_satchel" else 0)
	_ward_ready = _charm == "gloamward"


func _retry() -> void:
	if _cleared or _state != State.ENDED:
		_restart()
		return
	_save_progress()
	_charm = progression.active_charm()
	_reset_supplies()
	_generate_landscape()
	for cell in _collected_cells:
		world.mine(cell)
	_crystals = _collected_cells.size()
	var safe: Vector3 = campaign.restore_checkpoint()
	trials.restore_checkpoint()
	_setup_finale()
	if campaign.phase == "boss":
		warden.begin(campaign.boss_position(), _map_id)
	player.reset_at(safe)
	_update_mission(false)
	player.select_companion(progression.companion())
	player.set_charm(_charm)
	_append_trail()
	_update_objective()
	_resume()
	_notify("Checkpoint restored  ·  Lantern refilled")


func _generate_landscape() -> void:
	world.generate(_seed, _map_id)
	_navigation.configure(world.chart_texture, world.chart_bounds(), [])
	_bridges = world.bridge_markers()
	_navigation.set_bridges(_bridges)
	districts.setup(world, _map_id, progression.companion())
	_navigation.set_facilities(districts.farm_gate(), districts.forge_gate())


func _setup_finale() -> void:
	if is_instance_valid(finale):
		remove_child(finale)
		finale.queue_free()
		finale = null
	if _map_id == "vale":
		return
	finale = FinaleTraversal.new() if _map_id in ["gorge", "reed", "tide", "frost", "caravan"] else FinaleWorkshops.new()
	finale.name = "RegionalFinale"
	add_child(finale)
	finale.setup(_map_id, world)
	finale.won.connect(_regional_victory)
	finale.notice.connect(_notify)
	finale.hide()


func _travel(destination: Vector3) -> void:
	player.reset_at(destination)
	_update_mission(false)
	_action = Action.NONE
	_bridge_index = -1
	_near_shrine = false
	_preview.hide()
	target.hide()
	_spell.clear()
	if districts.area == "field":
		_navigation.configure(world.chart_texture, world.chart_bounds(), [])
		_navigation.set_bridges(_bridges)
		_navigation.set_facilities(districts.farm_gate(), districts.forge_gate())
		_refresh_objective_markers()
		_append_trail()
	else:
		_navigation.configure(districts.chart_texture(), districts.chart_bounds(), [])
		_navigation.set_bridges([])
		_navigation.set_facilities(Vector3.INF, Vector3.INF)
		_navigation.set_pilgrimage(false)
	_refresh_hud()


func _harvested(kind: String) -> void:
	if kind == "sunroot":
		_pack_provision()


func _pack_provision() -> void:
	if campaign.phase == "farm" and districts.economy.take_sunroot():
		campaign.provision_ready()
		_light = 100.0


func _pay_assignments() -> void:
	var count: int = trials.complete_count()
	if count > _paid_assignments:
		districts.economy.credit_gold((count - _paid_assignments) * 3)
		_paid_assignments = count
		_light = 100.0
		chimes.play("chapter")


func _assignments_complete() -> void:
	_pay_assignments()
	campaign.assignments_complete()
	_update_objective()


func _mission_active() -> bool:
	return districts.area == "field" and campaign.mission_active


func _finale_active() -> bool:
	return finale != null and campaign.phase == "trial" and _mission_active()


func _update_mission(announce := true) -> void:
	var mission_changed := campaign.update_mission(player.global_position, districts.area == "field")
	if finale != null:
		finale.visible = _finale_active()
	if mission_changed:
		_near_shrine = false
		_refresh_objective_markers()
		if announce:
			_notify("Mission area · Your lantern now uses light." if _mission_active() else "Safe area · Your lantern is protected.")


func _spend_light(amount: float) -> void:
	if _mission_active():
		_light = maxf(_light - amount, 0.0)


func _resume() -> void:
	_state = State.PLAYING
	_capture_deadline_ms = Time.get_ticks_msec() + 2000
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.show_lantern(true)
	_refresh_hud()


func _pause() -> void:
	if _state == State.PLAYING:
		_state = State.PAUSED
		_release_controls()
		interface.paused()


func _open_guide() -> void:
	if _state != State.TITLE and _state != State.PLAYING and _state != State.PAUSED:
		return
	_guide_from_title = _state == State.TITLE
	_state = State.GUIDE
	_release_controls()
	interface.guide(_guide_from_title)


func _close_guide() -> void:
	if _state != State.GUIDE:
		return
	if _guide_from_title:
		_state = State.TITLE
		interface.title()
	else:
		_state = State.PAUSED
		interface.paused()


func _end(won: bool, reason: String) -> void:
	if _state == State.ENDED:
		return
	_record("win" if won else "loss")
	_state = State.ENDED
	_release_controls()
	_refresh_hud()
	chimes.play("win" if won else "loss")
	_append_trail(true)
	var code := "VV1-%s-%d" % [_map_id.to_upper(), _seed]
	interface.expedition_details(_map_id, code, _trail, world.chart_bounds(), world.chart_texture, _light)
	interface.ended(won, reason)


func _release_controls() -> void:
	_save_progress()
	_action = Action.NONE
	_preview.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	target.visible = false
	player.show_lantern(false)


func _show_scene(title: String, copy: String, focus: Vector3) -> void:
	_state = State.CINEMA
	_action = Action.NONE
	player.show_lantern(false)
	interface.field_hud.hide()
	target.hide()
	_preview.hide()
	_shot_focus = focus
	_shot_age = 0.0
	_frame_shot()
	_lens.make_current()
	chimes.play("omen" if campaign.phase == "boss" else "chapter")
	cinema.play(title, copy, interface.reduced_effects)


func _frame_shot() -> void:
	var angle := 0.45 + (0.0 if interface.reduced_effects else 0.13 * minf(_shot_age, 4.0))
	var subject := _shot_focus
	var offset := Vector3(sin(angle) * 4.8, 2.15, cos(angle) * 4.8)
	var ray := PhysicsRayQueryParameters3D.create(subject, subject + offset)
	ray.exclude = [player.get_rid()]
	var obstruction := get_world_3d().direct_space_state.intersect_ray(ray)
	if not obstruction.is_empty() and subject.distance_to(obstruction.position) > 1.2:
		offset = obstruction.position - subject - offset.normalized() * 0.22
	_lens.global_position = subject + offset
	_lens.look_at(subject)


func _close_scene() -> void:
	if _state != State.CINEMA:
		return
	player.camera.make_current()
	if campaign.phase == "won":
		_end(true, Atlas.victory(_map_id).ending)
	else:
		_resume()
		if DisplayServer.get_name() != "headless" and not get_window().has_focus():
			_pause()


func _boss_defeated() -> void:
	_cleared = true
	campaign.finish()


func _regional_victory(focus: Vector3) -> void:
	if not _finale_active():
		return
	_cleared = true
	campaign.finish_region(focus)


func _refresh_language() -> void:
	if _chapter.is_empty() or _state in [State.TITLE, State.CINEMA, State.ENDED] or (_state == State.GUIDE and _guide_from_title):
		return
	_notice = ""
	_notice_time = 0.0
	_refresh_hud(false)


func _refresh_hud(update_screen := true) -> void:
	player.set_light(_light)
	player.show_weapon_grade(districts.economy.weapon_level, districts.economy.durability == 0)
	if update_screen:
		interface.hud(_light, _crystals, _blocks)
	interface.set_light_active(_mission_active())
	interface.economy_status(districts.economy.summary())
	_navigation.visible = true
	if districts.area != "field":
		var local_goal := "Grow food, tend your animal or sell at the stall." if districts.area == "farm" else "Repair your weapon or buy an upgrade."
		if campaign.phase == "farm" and districts.area == "farm":
			local_goal = "Harvest a sunroot for Iona."
		elif campaign.phase == "deliver":
			local_goal = "Return through the gate and bring Iona her sunroot."
		var locations: Array[Vector3] = districts.targets()
		if campaign.phase == "farm" and districts.area == "farm":
			locations = districts.farm_crop_targets()
		elif campaign.phase == "deliver":
			locations = [districts.return_gate()]
		_navigation.set_stage(districts.area.capitalize())
		_navigation.set_crystals(locations)
		_navigation.track(player.global_position, -player.global_basis.z)
		interface.campaign_status(GameLocale.text(districts.area.capitalize()) + " · " + GameLocale.text(local_goal), campaign.checkpoint_name())
		var station_hint: String = districts.hint(player.position)
		interface.expedition_hint(_notice if _notice_time > 0.0 else station_hint)
		return
	var heading: String = campaign.objective()
	var marker := ""
	match campaign.phase:
		"offer", "deliver": marker = "Keeper"
		"farm": marker = "Farm gate"
		"assignments":
			marker = "Assignment"
			heading = trials.objective()
		"trial":
			if _finale_active():
				marker = "Regional objective"
				heading = finale.objective()
			elif _mission_active():
				heading = GameLocale.text("Awaken shrine %d of 3 at the gold beacon") % (_crystals + 1)
			else:
				marker = campaign.gate_name()
				heading = "Walk through the Mooncrystal Gate" if finale == null else "Walk through the expedition gate"
		"boss":
			marker = "Warden" if _mission_active() else "Warden Arena"
			heading = warden.status_text() if _mission_active() else "Enter the Warden Arena"
	interface.campaign_status(heading, campaign.checkpoint_name())
	if not marker.is_empty():
		var stage_targets: Array[Vector3] = campaign.targets()
		if campaign.phase == "farm":
			stage_targets = [districts.farm_gate()]
		elif trials.active:
			stage_targets = trials.targets()
		elif _finale_active():
			stage_targets.assign(finale.targets())
		elif campaign.phase in ["trial", "boss"] and not _mission_active():
			stage_targets = [campaign.mission_entry()]
		elif marker == "Warden":
			stage_targets = [warden.target_position()]
		_navigation.set_crystals(stage_targets)
	_navigation.set_stage(marker)
	var hint := "Mounted  ·  E  Dismount" if player.is_riding() else GameLocale.text("F  Call %s   ·   E  Ride") % GameLocale.text(player.companion_name())
	if _bridge_index >= 0:
		if _bridges[_bridge_index].active:
			hint = "Moonbridge is lit"
		elif _mission_active():
			hint = GameLocale.text("Q  Awaken moonbridge  ·  %d light") % _bridge_cost()
		else:
			hint = "Q  Awaken moonbridge  ·  No light cost"
	match campaign.phase:
		"offer": hint = "G  Speak to Iona near camp"
		"farm": hint = "Walk to the green farm gate and press G"
		"assignments": hint = "Follow the assignment marker on your minimap"
		"deliver": hint = "G  Give the harvest to Iona"
	if _finale_active():
		hint = ""
	if campaign.phase == "boss" and _mission_active() and _bridge_index < 0:
		hint = "Q  Aim a spell at the exposed core"
	if _near_shrine:
		if _shrine_charge < SHRINE_CHARGE_TIME:
			hint = GameLocale.text("%s   %d%%") % [GameLocale.text("Awakening shrine"), floori(_shrine_charge / SHRINE_CHARGE_TIME * 100.0)]
		else:
			hint = "Shrine awake   ·   Aim at the crystal and left-click"
	var regional_hint := rules.travel_hint()
	if not regional_hint.is_empty() and campaign.phase == "trial" and _mission_active() and not _near_shrine and _bridge_index < 0:
		hint = regional_hint
	var gate_hint: String = districts.hint(player.position)
	if not gate_hint.is_empty():
		hint = gate_hint
	if _notice_time > 0.0:
		hint = _notice
	interface.expedition_hint(hint)
	_navigation.track(player.global_position, -player.global_basis.z)


func _update_target() -> void:
	var ray: RayCast3D = player.target_ray
	ray.force_raycast_update()
	var action := _action
	_action = Action.NONE
	var riding_world: Node3D = world if districts.area == "field" else districts
	match action:
		Action.HAIL: _notify(player.hail_stag(riding_world))
		Action.RIDE:
			var was_riding: bool = player.is_riding()
			_notify(player.toggle_ride(riding_world))
			if not was_riding and player.is_riding():
				_record("mount")
		Action.INTERACT:
			if districts.interact(player.position):
				return
			if districts.area != "field":
				return
			if trials.active and trials.interact(player.position):
				_pay_assignments()
				return
			if _finale_active() and finale.interact(player):
				return
			var previous: String = campaign.phase
			if campaign.interact(player.global_position, districts.economy.has_sunroot()):
				if _state == State.PLAYING:
					chimes.play("field")
			else:
				_notify("Move closer to the marked objective.")
			if previous != campaign.phase:
				if campaign.phase == "farm":
					_pack_provision()
				elif campaign.phase == "assignments":
					trials.start()
				_light = 100.0
				_update_objective()
		Action.CAST:
			if districts.area == "field":
				_cast()
	if _state != State.PLAYING or districts.area != "field":
		return
	target.visible = ray.is_colliding()
	if not target.visible:
		return
	var hit := ray.get_collision_point()
	var axis := ray.get_collision_normal() * 0.035
	var cell := Vector3i((hit - axis).floor())
	target.position = Vector3(cell)
	if action == Action.MINE:
		_mine(cell)
	elif action == Action.PLACE:
		_place(Vector3i((hit + axis).floor()))


func _make_cast_preview() -> void:
	var outline := BoxMesh.new()
	outline.size = Vector3(0.8, 0.02, 1.0)
	var ghost := StandardMaterial3D.new()
	ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.albedo_color = Color(0.56, 0.94, 1.0, 0.35)
	_preview.mesh = outline
	_preview.material_override = ghost
	_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_preview)
	_preview.hide()


func _track_bridge() -> void:
	_bridge_index = world.bridge_target(player.camera.global_position, -player.camera.global_basis.z)
	_preview.visible = _bridge_index >= 0 and not _bridges[_bridge_index].active
	if _preview.visible:
		var bridge: Dictionary = _bridges[_bridge_index]
		var start: Vector3 = bridge.start
		var end: Vector3 = bridge.end
		_preview.global_position = (start + end) * 0.5 + Vector3.UP * 0.08
		_preview.look_at(end + Vector3.UP * 0.08)
		_preview.scale = Vector3(1, 1, start.distance_to(end))


func _append_trail(force := false) -> void:
	var point := Vector2(player.position.x, player.position.z)
	if _trail.is_empty() or force or _trail[-1].distance_squared_to(point) >= 1.0:
		_trail.append(point)


func _notify(message: String) -> void:
	_notice = message
	_notice_time = 2.5


func _cast() -> void:
	if campaign.phase == "boss" and _mission_active():
		var aim: Vector3 = -player.camera.global_basis.z
		var sight := PhysicsRayQueryParameters3D.create(player.camera.global_position, warden.target_position(), 5)
		if not get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
			_notify("Find a clear view of the Warden’s core.")
			return
		var message: String = warden.strike(player.global_position, aim, districts.economy.weapon_damage())
		_notify(message)
		if not interface.reduced_effects and _state == State.PLAYING:
			player.cast_pulse()
			_spell.cast(player.camera.to_global(Vector3(0.45, -0.3, -0.72)), player.camera.global_position + aim * 10.0)
		return
	if _bridge_index < 0:
		_notify("Enter the Warden Arena" if campaign.phase == "boss" else "Aim at a moonbridge socket on the bank.")
		return
	var cost := _bridge_cost() if _mission_active() else 0.0
	if cost > 0.0 and _light <= cost:
		_notify(GameLocale.text("Keep more than %d light to awaken a crossing.") % cost)
		return
	if not world.cast_bridge(_bridge_index, player.global_position):
		_notify(world.bridge_problem(_bridge_index, player.global_position))
		return
	_spend_light(cost)
	if _charm == "stonepurse":
		_blocks += 3
	rules.cast(true)
	_record("cast")
	_bridges = world.bridge_markers()
	_navigation.set_bridges(_bridges)
	_preview.hide()
	chimes.play("bridge")
	if not interface.reduced_effects:
		player.cast_pulse()
		var start: Vector3 = player.camera.to_global(Vector3(0.45, -0.3, -0.72))
		_spell.cast(start, world.bridge_socket(_bridge_index, player.global_position))
	_notify("Moonbridge awakened  ·  Cross on foot or by stag")
	trials.event("bridge")
	if _finale_active():
		finale.bridge_cast()


func _protected_cell(cell: Vector3i) -> bool:
	var center := Vector3(cell) + Vector3.ONE * 0.5
	for gate: Vector3 in [districts.farm_gate(), districts.forge_gate()]:
		if absf(center.x - gate.x) < 1.6 and absf(center.z - gate.z) < 1.6 and absf(center.y - gate.y) < 3.0:
			return true
	return campaign.reserved_cell(cell) or trials.reserved_cell(cell) or (finale != null and finale.reserves(cell))


func _mine(cell: Vector3i) -> void:
	if _protected_cell(cell):
		_notify("The keeper protects the camp grounds.")
		return
	var kind: String = world.block_kind(cell)
	if kind == "crystal" and _map_id != "vale":
		return
	if campaign.phase != "trial" and _targets.has(Vector3(cell) + Vector3.ONE * 0.5):
		_notify("Accept the keeper’s crystal trial first.")
		return
	if kind == "crystal" and not _mission_active():
		_notify("Enter the Mooncrystal Gate before mining its crystals.")
		return
	if bool(_chapter.ordered):
		var center := Vector3(cell) + Vector3.ONE * 0.5
		var index := _targets.find(center)
		if index > 0:
			_notify("This shrine is dormant. Follow the golden beacon.")
			return
		if index == 0 and _shrine_charge < SHRINE_CHARGE_TIME:
			if _near_shrine:
				_notice_time = 0
				return
			_notify("Stand within 3 blocks of the beacon to awaken it.")
			return
	var reward: String = world.mine(cell)
	if reward == "":
		return
	if _finale_active():
		finale.block_mined(cell, kind)
	target.visible = false
	var removed_lantern: OmniLight3D = _placed_lights.get(cell)
	if removed_lantern != null:
		removed_lantern.visible = false
		removed_lantern.queue_free()
		_placed_lights.erase(cell)
		_lantern_positions.erase(removed_lantern.position)
	if reward == "crystal":
		_collected_cells.append(cell)
		_crystals += 1
		_light = minf(100.0, _light + _crystal_yield())
		_record("crystal")
		_update_objective()
		if _crystals >= CRYSTAL_GOAL:
			_light = 100.0
			warden.begin(campaign.boss_position(), _map_id)
			campaign.on_trial_clear()
			_update_objective()
		else:
			chimes.play("crystal")
	else:
		_blocks += 1
		if removed_lantern == null:
			_light = minf(100.0, _light + rules.mine_natural(kind))
			_record("mine")
		chimes.play("mine")


func _place(cell: Vector3i) -> void:
	if _protected_cell(cell):
		_notify("Leave the keeper’s grounds clear.")
		return
	if _blocks <= 0 or not player.can_place(cell) or not world.place(cell):
		return
	_blocks -= 1
	if _mission_active():
		_spend_light(rules.placement_cost(5.0 if _charm == "lamplighter" else PLACE_COST))
	var glow := OmniLight3D.new()
	glow.position = Vector3(cell) + Vector3(0.5, 1.15, 0.5)
	glow.light_color = Color("ffb46e")
	glow.light_energy = 1.85
	glow.omni_range = 5.1
	glow.omni_attenuation = 1.75
	lanterns.add_child(glow)
	_placed_lights[cell] = glow
	_lantern_positions.append(glow.position)
	rules.cast(false)
	trials.event("lantern", glow.position)
	if _finale_active():
		finale.block_placed(cell)
	_record("place")
	chimes.play("place")


func _movement_cost() -> float:
	if campaign.phase == "boss":
		return 0.0
	match _charm:
		"trailwick": return WALK_COST * 0.75
		"wayfarer": return WALK_COST * 0.65
		"saddleleaf": return WALK_COST * 0.75 if player.is_riding() else WALK_COST
		"windrein": return WALK_COST * 0.55 if player.is_riding() else WALK_COST
	return WALK_COST


func _siphon_cost(amount: float) -> float:
	if _ward_ready:
		_ward_ready = false
		return 0.0
	return amount * 0.5 if _charm == "mothveil" else amount


func _crystal_yield() -> float:
	match _charm:
		"shardcup": return CRYSTAL_LIGHT + 8.0
		"deepcup": return CRYSTAL_LIGHT + 16.0
	return CRYSTAL_LIGHT


func _bridge_cost() -> float:
	return 5.0 if _charm == "bridgeglass" else PLACE_COST


func _update_objective() -> void:
	_targets = world.crystal_positions()
	_shrine_charge = 0.0
	_near_shrine = false
	_refresh_objective_markers()


func _refresh_objective_markers() -> void:
	var crystal_hunt := finale == null and campaign.phase == "trial" and _mission_active()
	var ordered := crystal_hunt and bool(_chapter.ordered) and not _targets.is_empty()
	var marked: Array[Vector3] = []
	if crystal_hunt:
		marked = _targets.slice(0, 1) if ordered else _targets
	_navigation.set_pilgrimage(ordered)
	_navigation.set_stage("")
	_navigation.set_crystals(marked)
	world.set_pilgrimage_target(_targets[0] if ordered else Vector3.INF)
	interface.mission_status(_map_id, _crystals)


func _charge_shrine(delta: float) -> void:
	if not _mission_active() or campaign.phase != "trial" or not bool(_chapter.ordered) or _targets.is_empty():
		return
	_near_shrine = player.global_position.distance_squared_to(_targets[0]) <= 9.0
	if _near_shrine and _shrine_charge < SHRINE_CHARGE_TIME:
		_shrine_charge = minf(SHRINE_CHARGE_TIME, _shrine_charge + delta * (2.0 if _charm == "sunseal" else 1.0))
		if _shrine_charge >= SHRINE_CHARGE_TIME:
			chimes.play("crystal")
			var tithe := rules.shrine_reward()
			if tithe > 0.0:
				_light = minf(100.0, _light + tithe)
				_notify(GameLocale.text("Shrine tithe  ·  +%d light") % int(tithe))


func _record(event: String, amount := 1.0) -> void:
	var awards := progression.record(event, amount, _map_id)
	if not awards.is_empty():
		interface.reward_notice("  ·  ".join(awards))


func _record_distance() -> void:
	if _travel_unrecorded > 0.0:
		_record("distance", _travel_unrecorded)
		_travel_unrecorded = 0.0
	if _riding_unrecorded > 0.0:
		_record("riding_distance", _riding_unrecorded)
		_riding_unrecorded = 0.0


func _save_progress() -> void:
	_record_distance()
	progression.flush()


func _make_selection_outline() -> void:
	var box := target.mesh as ImmediateMesh
	var low := -0.004
	var high := 1.004
	var corners := [
		Vector3(low, low, low), Vector3(high, low, low),
		Vector3(high, low, high), Vector3(low, low, high),
		Vector3(low, high, low), Vector3(high, high, low),
		Vector3(high, high, high), Vector3(low, high, high),
	]
	var edges := [0, 1, 1, 2, 2, 3, 3, 0, 4, 5, 5, 6, 6, 7, 7, 4, 0, 4, 1, 5, 2, 6, 3, 7]
	box.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in edges:
		box.surface_add_vertex(corners[i])
	box.surface_end()
