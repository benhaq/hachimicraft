extends Node

const WEB_RELOAD_PATH := "user://qa-browser-reload.cfg"
const Atlas = preload("res://atlas.gd")
const Economy = preload("res://economy.gd")
const Progression = preload("res://progression.gd")
const Rules = preload("res://region_rules.gd")
const Maps = preload("res://expedition_maps.gd")
var game
var failures := 0
var map_id := ""
var economy_path := ""
var stamp := ""
var language := "en"
var checks := 0

func _ready() -> void:
	call_deferred("run")

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures += 1
	print(("%s [%s] " % ["PASS" if value else "FAIL", map_id]) + label)
	return value

func press(at: Vector3, action: int) -> void:
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	game._action = action
	game._update_target()

func interact(at: Vector3) -> void:
	press(at, game.Action.INTERACT)

func dismiss(natural := false) -> void:
	if game._state != game.State.CINEMA:
		return
	if natural:
		for i in 400:
			game._physics_process(0.05)
			if game._state != game.State.CINEMA: break
	else:
		game.cinema.skip()
	check(game.player.camera.current, "camera returned to player")
	if game._state == game.State.PAUSED:
		game._resume()

func move_key(pressed: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.pressed = pressed
	Input.parse_input_event(key)
	Input.flush_buffered_events()


func walk_in_lobby() -> void:
	var start: Vector3 = game.player.position
	var original: float = game._light
	game._capture_deadline_ms = Time.get_ticks_msec() + 600000
	move_key(true)
	for frame in 12:
		await get_tree().physics_frame
		game._physics_process(1.0 / 60)
	move_key(false)
	check(game.player.position.distance_to(start) > 0.2, "movement input moves player")
	check(is_equal_approx(game._light, original), "lobby movement leaves light unchanged")


func retry(stage: String) -> void:
	game.player.position.y = -25
	game._capture_deadline_ms = Time.get_ticks_msec() + 600000
	game._physics_process(0.016)
	check(game._state == game.State.ENDED and game.interface.result_retry.visible, stage + " fatal fall exposes retry")
	game.interface.restart_requested.emit()
	check(game.campaign.phase == stage and game._light == 100 and game.player.position.y > 0, stage + " restored at a safe position")
	await get_tree().physics_frame

func open_map() -> void:
	game.interface.maps()
	var menu = game.interface.expedition_menu
	menu.code_entry.text = "VV1-%s-42" % map_id.to_upper()
	menu.code_entry.text_changed.emit(menu.code_entry.text)
	menu.confirm_button.pressed.emit()
	if game.interface.briefing_card.is_visible_in_tree():
		game.interface.launch_button.pressed.emit()
	await get_tree().physics_frame

func station(area: String, id: String, bed := -1) -> Vector3:
	for point: Dictionary in game.districts._stations[area]:
		if point.id == id and (bed < 0 or point.get("bed") == bed):
			return point.position
	push_error("Missing station " + area + "/" + id)
	return Vector3.INF

func farm() -> bool:
	interact(game.campaign.targets()[0])
	dismiss()
	if not check(game.campaign.phase == "farm", "keeper offers farm contract"): return false
	await retry("farm")
	var field_gate: Vector3 = game.districts.farm_gate()
	interact(field_gate)
	if not check(game.districts.area == "farm" and (game.player.position - field_gate).length() > 100, "Farm gate travels to a distinct district"): return false
	check(game._navigation._stage == "Farm" and not game._navigation._farm.is_finite(), "Farm switches to local chart")
	var crop: Vector3 = station("farm", "crop", 0)
	await walk_in_lobby()
	interact(crop)
	if not check(game.campaign.phase == "deliver" and game.districts.economy.bed_stage(0) == 0, "ripe sunroot harvested and packed for Iona"): return false
	interact(crop)
	check(game.districts.economy.bed_stage(0) == 1, "replant starts real crop growth")
	interact(station("farm", "crop", 1))
	interact(station("farm", "feed"))
	check(game.districts.economy.bond_level() == 1, "ripe extra produce feeds companion")
	interact(station("farm", "crop", 3))
	var before: int = game.districts.economy.gold
	interact(station("farm", "sell"))
	check(game.districts.economy.gold == before + 9 and game.districts.economy.sell_value() == 0, "market sells apple and hardwood for 9 gold")
	interact(game.districts.return_gate())
	check(game.districts.area == "field" and game.player.position.is_equal_approx(field_gate), "Farm return gate restores field position")
	await retry("deliver")
	interact(game.campaign.targets()[0])
	dismiss()
	return check(game.campaign.phase == "assignments" and game.trials.active, "delivery starts three regional assignments")

func place_lantern(point: Vector3) -> bool:
	# Test the actual target-ray interaction and placement near the marker.
	for offset: Vector3 in [Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0), Vector3(0, 0, 1.5), Vector3(0, 0, -1.5)]:
		var target: Vector3 = point + offset
		game.player.position = point
		game.player.camera.look_at(target - Vector3.UP * 0.08)
		var old: int = game._blocks
		press(point, game.Action.PLACE)
		if game._blocks < old:
			return true
	return false

func check_lobby_placement() -> void:
	var prior := float(game._light)
	game._light = 1.0
	var placed := false
	for offset in [Vector2i(-3, -1), Vector2i(3, -1), Vector2i(0, -4), Vector2i(-3, -4)]:
		var spawn: Vector3 = game.world.spawn_position()
		var tile := Vector2i(floori(spawn.x), floori(spawn.z)) + Vector2i(offset)
		var point: Vector3 = game.world.mission_position(tile)
		if point.is_finite() and place_lantern(point):
			placed = true
			break
	check(placed and is_equal_approx(game._light, 1.0), "lobby placement spends a block and zero light at one light")
	game._light = prior


func cast_bridge(point: Vector3) -> bool:
	for index in game._bridges.size():
		var bridge: Dictionary = game._bridges[index]
		for bank: Vector3 in [bridge.start, bridge.end]:
			if point.distance_to(bank) > 2.1:
				continue
			var direction: Vector3 = (bridge.start - bridge.end if bank == bridge.start else bridge.end - bridge.start).normalized()
			var side: Vector3 = direction.rotated(Vector3.UP, PI * 0.5)
			for candidate: Vector3 in [bank + direction * 1.25, bank + side * 1.8, bank - side * 1.8, bank]:
				game.player.position = candidate
				game.player.camera.look_at(game.world.bridge_socket(index, candidate))
				game._track_bridge()
				if game._bridge_index == index:
					press(candidate, game.Action.CAST)
					if game.world.bridge_markers()[index].active:
						return true
	return false

func assignments() -> bool:
	var before: int = game.districts.economy.gold
	await walk_in_lobby()
	for step in range(3):
		var label: String = game.trials._mode()
		var points: Array[Vector3] = game.trials._points.duplicate()
		if step == 0 and points.size() > 1 and label in ["collect", "walk"]:
			if label == "collect":
				interact(points[0])
			else:
				game.trials.tick(0.1, points[0])
			await retry("assignments")
			check(game.trials.complete_count() == 0 and game.trials._cursor == 0 and game.trials._visited.is_empty(), "retry restarts in-progress objective")
		if label == "relay":
			interact(points[0])
			game.trials.tick(30, points[0])
			check(game.trials._cursor == 0, "timed relay resets on expiry")
		if label == "pulse":
			interact(points[0])
			check(game.trials.complete_count() == step, "pulse rejects early interaction")
			game.trials.tick(1.8, points[0])
		for point: Vector3 in points:
			match label:
				"collect", "relay", "carry", "pulse":
					interact(point)
				"walk":
					game.trials.tick(0.1, point)
				"jump":
					game.trials.tick(0.1, point)
					check(game.trials._cursor < points.size() and game.trials.complete_count() == step, "grounded arrival does not count as jump")
					game.trials.tick(0.1, point + Vector3.UP)
				"hold":
					game.trials.tick(1.1, point)
					game.trials.tick(1.1, point)
				"lantern":
					game.trials.tick(0.1, point)
					game._light = 1.0
					check(place_lantern(point), "lantern placed with the player target ray")
				"bridge":
					game._light = 1.0
					check(cast_bridge(point), "bridge awakened with bank socket aim")
		game._pay_assignments()
		if not check(game.trials.complete_count() == step + 1 and game.districts.economy.gold == before + (step + 1) * 3,
			"assignment %d %s completes and pays exactly 3 gold (%s)" % [step + 1, label, game._notice]): return false
		if step == 0:
			await retry("assignments")
			check(game.trials.complete_count() == 1 and game.districts.economy.gold == before + 3, "completed objective and gold survive retry")
	return check(game.campaign.phase == "trial" and not game.trials.active, "last assignment opens the mission gate")

func forge(repair := false) -> void:
	var before: int = game.districts.economy.gold
	var gate: Vector3 = game.districts.forge_gate()
	var level: int = game.districts.economy.weapon_level
	var price: int = game.districts.economy.REPAIR_COST if repair else game.districts.economy.upgrade_cost()
	interact(gate)
	check(game.districts.area == "forge" and (game.player.position - gate).length() > 100, "Forge gate travels to a distinct district")
	check(game._navigation._stage == "Forge" and not game._navigation._forge.is_finite(), "Forge switches to local chart")
	interact(station("forge", "repair" if repair else "upgrade"))
	check(game.districts.economy.gold == before - price and game.districts.economy.weapon_level == level + (0 if repair else 1)
		and game.districts.economy.durability == game.districts.economy.DURABILITY_MAX, "forge " + ("repaired weapon" if repair else "upgraded weapon"))
	var saved := Economy.new(economy_path)
	check(saved.gold == game.districts.economy.gold and saved.durability == game.districts.economy.durability
		and saved.weapon_level == game.districts.economy.weapon_level and saved.bond_level() == 1, "district economy survives reload")
	interact(game.districts.return_gate())
	check(game.districts.area == "field" and game.player.position.is_equal_approx(gate), "Forge return gate restores field position")

func cross_mission_gate() -> void:
	var gate: Vector3 = game.campaign.mission_entry()
	game.player.reset_at(gate + Vector3.BACK * 0.35)
	game.player.rotation.y = 0
	game._capture_deadline_ms = Time.get_ticks_msec() + 600000
	move_key(true)
	for frame in 20:
		await get_tree().physics_frame
		game._physics_process(1.0 / 60)
	move_key(false)
	check(game.campaign.mission_active and game.player.position.z < gate.z, "walking through the marked gate activates the crystal mission")


func test_gate() -> void:
	var crystal: Vector3 = game.world.crystal_positions()[0]
	var gate: Vector3 = game.campaign.mission_entry()
	# Approach around one side. Teleporting straight from camp can geometrically cross the arch.
	for offset in [Vector3(5, 0, 1), Vector3(5, 0, -1)]:
		game.campaign.update_mission(gate + offset, true)
	game.player.position = crystal + Vector3.BACK
	game.player.camera.look_at(crystal)
	game.campaign.update_mission(game.player.position, true)
	game._charge_shrine(2)
	game._mine(Vector3i(crystal.floor()))
	check(game._crystals == 0 and not game.campaign.mission_active, "approaching a crystal cannot bypass mission entry")
	game._light = 100
	await cross_mission_gate()
	check(game._light < 100, "walking inside the trail consumes light")
	var before_pause: float = game._light
	game._pause()
	game._physics_process(3.0)
	check(game._light == before_pause and game.interface.modal_screen.visible, "pause freezes an active main mission")
	game._resume()
	game._light = 0.001
	move_key(true)
	for frame in 6:
		await get_tree().physics_frame
		game._physics_process(1.0 / 60)
		if game._state == game.State.ENDED: break
	move_key(false)
	check(game._state == game.State.ENDED, "exhausting the lantern inside the mission ends the expedition")
	game.interface.restart_requested.emit()
	check(game.campaign.phase == "trial" and game._light == 100.0, "empty lantern retry restores the crystal checkpoint")
	await cross_mission_gate()
	interact(game.districts.forge_gate())
	check(not game.campaign.mission_active and game.districts.area == "forge", "district visit pauses the main mission")
	await walk_in_lobby()
	interact(game.districts.return_gate())
	check(not game.campaign.mission_active, "return gate leads to safe lobby")
	await cross_mission_gate()


func crystals() -> bool:
	var locations: Array[Vector3] = game.world.crystal_positions()
	await test_gate()
	var ordered: bool = Atlas.entry(map_id).ordered
	if ordered:
		game._mine(Vector3i(locations[1].floor()))
		check(game._crystals == 0, "ordered shrine rejects out-of-order mining")
	else:
		locations.reverse()
	for i in locations.size():
		var crystal: Vector3 = locations[i]
		game.player.position = crystal + Vector3.BACK * 1.25
		game.campaign.update_mission(game.player.position, true)
		check(game.campaign.mission_active, "crystal is within the main trail")
		game.player.camera.look_at(crystal)
		game._charge_shrine(1.5)
		game._mine(Vector3i(crystal.floor()))
		check(game._crystals == i + 1, "legitimate crystal %d recovered (%s)" % [i + 1, game._notice])
		if i == 0:
			await retry("trial")
			await cross_mission_gate()
			check(game._crystals == 1 and game.world.crystal_positions().size() == 2, "collected crystal stays removed on retry")
	return check(game.campaign.phase == "boss" and game._state == game.State.CINEMA, "third crystal summons Warden")

func boss() -> bool:
	dismiss()
	await retry("boss")
	var center: Vector3 = game.campaign.boss_position()
	var start_durability: int = game.districts.economy.durability
	var start_health: int = game.warden._health
	var took_damage := false
	var step_target := center + Vector3.BACK * 5
	var dodging := false
	game.player.position = step_target
	game.campaign.update_mission(step_target, true)
	check(game.campaign.mission_active, "entering standing stones activates boss combat")
	for t in 2600:
		if game.campaign.phase != "boss": break
		if game.warden._phase != game.warden.Phase.WARNING:
			dodging = false
		elif (took_damage or t >= 180) and game.warden._remaining < 0.83 and not dodging:
			dodging = true
			var side: Vector3 = (game.player.position - center).normalized().rotated(Vector3.UP, PI * 0.43)
			step_target = center + side * 5.8
		game.player.position = game.player.position.move_toward(step_target, 5.25 * 0.05)
		var harm: float = game.warden.tick(0.05, game.player.position)
		took_damage = took_damage or harm > 0
		game.player.camera.look_at(game.warden.target_position())
		if t % 4 == 0: press(game.player.position, game.Action.CAST)
	check(took_damage, "Warden attacks can land")
	check(start_durability - game.districts.economy.durability == ceili(float(start_health) / 2), "weapon level 2 damage and durability applied exactly per hit")
	if not check(game.campaign.phase == "won", "Warden defeated through aimed casts and dodges (%s)" % game._notice): return false
	dismiss(true)
	return check(game._state == game.State.ENDED and game._cleared and game.interface.result_heading.tr(game.interface.result_heading.text) == GameLocale.text(Atlas.entry(map_id).ending),
		"victory resolves to region-specific ending")

func check_saved_journal() -> void:
	var path := "user://qa-journal-%s.cfg" % stamp
	var progress := Progression.new(path)
	progress.record("mine")
	var restored := Progression.new(path)
	check(restored.load_progress() == OK and restored.equip("trailwick"), "earned reward survives reload")
	var saved := ConfigFile.new()
	saved.load(path)
	saved.set_value("format", "version", 999)
	saved.save(path)
	var prior := FileAccess.get_file_as_bytes(path)
	var newer := Progression.new(path)
	check(newer.load_progress() == ERR_UNAVAILABLE, "future journal version reports unavailable")
	newer.record("crystal")
	check(FileAccess.get_file_as_bytes(path) == prior, "future journal survives attempted write")
	if not OS.has_feature("web"):
		DirAccess.remove_absolute(path)


func run() -> void:
	if OS.has_feature("web") and JavaScriptBridge.eval("location.hash") == "#verify-storage":
		var stored := Economy.new(WEB_RELOAD_PATH)
		check(GameLocale.language == "vi", "browser reload restores selected Vietnamese")
		check(stored.weapon_level == 2 and stored.gold == 3 and stored.bond_level() == 1, "browser reload restores gold, forged level and animal bond")
		GameLocale.set_language("en")
		if FileAccess.file_exists(WEB_RELOAD_PATH):
			DirAccess.remove_absolute(WEB_RELOAD_PATH)
		print("STORAGE QA ", "PASSED" if failures == 0 else "FAILED")
		return
	stamp = str(Time.get_ticks_usec())
	check_saved_journal()
	var maps: Array[String] = ["vale"]
	var locale_node = get_node("/root/GameLocale")
	var original_language: String = locale_node.language
	var args := OS.get_cmdline_user_args()
	language = "vi" if "--vi" in args or OS.has_feature("web") else "en"
	locale_node.set_language(language)
	check(locale_node.language == language, "requested locale selected")
	var requested := Array(args)
	requested.erase("--vi")
	if not OS.has_feature("web") and not requested.is_empty() and requested != ["vale"]:
		push_error("Use res://qa/finale_check.tscn for regional finales.")
		locale_node.set_language(original_language)
		get_tree().quit(1)
		return
	for id in maps:
		map_id = id
		economy_path = "user://qa-district-%s-%s.cfg" % [stamp, map_id]
		if OS.has_feature("web") and id == "vale":
			economy_path = WEB_RELOAD_PATH
			if FileAccess.file_exists(economy_path):
				DirAccess.remove_absolute(economy_path)
		game = load("res://main.tscn").instantiate()
		game.progression = Progression.new("user://qa-progression-%s-%s.cfg" % [stamp, map_id])
		game.districts.economy = Economy.new(economy_path)
		add_child(game)
		game.set_physics_process(false)
		await get_tree().physics_frame
		await open_map()
		check(game._map_id == map_id and game._seed == 42 and game._state == game.State.CINEMA, "atlas shared code starts real map and opening cinematic")
		dismiss(map_id == "vale")
		await walk_in_lobby()
		check_lobby_placement()
		var locked: Vector3 = game.world.crystal_positions()[0]
		game._mine(Vector3i(locked.floor()))
		check(game._crystals == 0 and game.world.crystal_positions().size() == 3, "initial crystal locked")
		if await farm() and await assignments():
			forge()
			if await crystals() and await boss():
				game._restart()
				await get_tree().physics_frame
				dismiss()
				check(game.districts.economy.weapon_level == 2, "weapon level persists into next expedition")
				forge(true)
		if not OS.has_feature("web"):
			var audio_deadline := Time.get_ticks_msec() + 800
			while Time.get_ticks_msec() < audio_deadline:
				await get_tree().process_frame
		game.queue_free()
		await get_tree().process_frame
		for file_path in [economy_path, "user://qa-progression-%s-%s.cfg" % [stamp, map_id]]:
			if not OS.has_feature("web") and FileAccess.file_exists(file_path):
				DirAccess.remove_absolute(file_path)
		print("MAP FINISHED ", map_id)
	if not OS.has_feature("web"):
		locale_node.set_language(original_language)
	print(checks, " gameplay checks in ", language)
	print("CAMPAIGN QA ", "PASSED" if failures == 0 else "FAILED %d" % failures)
	if not OS.has_feature("web"):
		get_tree().quit(0 if failures == 0 else 1)
