extends "res://qa/campaign_check.gd"


func run() -> void:
	stamp = "%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var original_language: String = GameLocale.language
	var arguments := Array(OS.get_cmdline_user_args())
	language = "vi" if arguments.has("--vi") else "en"
	arguments.erase("--vi")
	var maps := Atlas.ids()
	if not arguments.is_empty():
		maps.assign(arguments)
	set_test_language(language)
	check(TranslationServer.get_locale() == language, "requested locale selected")
	for id: String in maps:
		map_id = id
		if not check(Atlas.LOCATIONS.has(id), "atlas contains the requested region"):
			continue
		await play_map()
	set_test_language(original_language)
	print(checks, " gameplay checks in ", language)
	print("FINALE QA ", "PASSED" if failures == 0 else "FAILED %d" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func set_test_language(next_language: String) -> void:
	# Exercise the live translation listeners without saving a player preference.
	GameLocale.language = next_language
	TranslationServer.set_locale(next_language)
	GameLocale.changed.emit()


func play_map() -> void:
	economy_path = "user://qa-finale-district-%s-%s.cfg" % [stamp, map_id]
	var journal_path := "user://qa-finale-journal-%s-%s.cfg" % [stamp, map_id]
	game = preload("res://main.tscn").instantiate()
	game.progression = Progression.new(journal_path)
	game.districts.economy = Economy.new(economy_path)
	add_child(game)
	game.set_physics_process(false)
	await get_tree().physics_frame
	await open_map()
	if check(game._map_id == map_id and game._seed == 42 and game._state == game.State.CINEMA,
			"atlas shared code opens the regional campaign"):
		dismiss()
		if map_id == "vale":
			check(game.interface.crystal_group.visible, "Shrine Vale displays the crystal counter")
			if await farm() and await assignments():
				forge()
				if await crystals():
					await boss()
		else:
			check(game.world.crystal_positions().is_empty(), "regional map has no mooncrystal voxels")
			check(not game.interface.crystal_group.visible, "regional HUD hides the crystal icon and counter")
			check(not game._finale_active(), "regional finale is locked during the keeper’s contract")
			if await farm() and await assignments():
				await play_finale()
	if map_id in ["vale", "gorge"] and game._cleared:
		var saved := Progression.new(journal_path)
		var reward := "sunseal" if map_id == "vale" else "gloamward"
		check(saved.load_progress() == OK and saved.equip(reward), "victory unlocks and persists " + reward)
	if not OS.has_feature("web"):
		var audio_deadline := Time.get_ticks_msec() + 800
		while Time.get_ticks_msec() < audio_deadline:
			await get_tree().process_frame
	game.queue_free()
	await get_tree().process_frame
	if not OS.has_feature("web"):
		for path: String in [economy_path, journal_path, economy_path + ".tmp", journal_path + ".tmp"]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	print("MAP FINISHED ", map_id)


func enter_finale() -> bool:
	var gate: Vector3 = game.campaign.mission_entry()
	game.player.reset_at(gate + Vector3.BACK * 0.35)
	game.player.rotation.y = 0.0
	game._capture_deadline_ms = Time.get_ticks_msec() + 600000
	move_key(true)
	for frame in 20:
		await get_tree().physics_frame
		game._physics_process(1.0 / 60.0)
	move_key(false)
	return check(game.campaign.mission_active and game.player.position.z < gate.z,
		"walking through the region gate activates the finale")


func play_finale() -> void:
	if not check(is_instance_valid(game.finale), "regional finale is ready after field assignments"):
		return
	approach_around_gate()
	check(not game._mission_active(), "stepping around the regional gate leaves the finale locked")
	var opening_objective: String = game.finale.objective()
	if not await enter_finale():
		return
	var objective: String = game.finale.objective()
	check(not objective.is_empty() and not game.finale.targets().is_empty(), "finale has an objective and a marked destination")
	check(game.interface.mission_label.text == objective and game._navigation._stage == "Regional objective"
		and game._navigation._crystals == game.finale.targets(), "HUD and minimap show the active finale objective")
	var localized := GameLocale.text(objective)
	set_test_language("vi" if language == "en" else "en")
	check(localized != GameLocale.text(game.finale.objective()), "opening objective changes between English and Vietnamese")
	set_test_language(language)
	await retry("trial")
	check(not game._mission_active() and game.finale.objective() == opening_objective, "retry restores the opening finale objective at the gate")
	approach_around_gate()
	check(not game._mission_active(), "retry requires walking through the gate again")
	if not await enter_finale():
		return
	solve_finale()
	if not check(game.campaign.phase == "won" and game._state == game.State.CINEMA, "regional mechanic triggers the victory cinematic"):
		return
	dismiss(true)
	var expected: String = GameLocale.text(Atlas.entry(map_id).ending)
	check(game._state == game.State.ENDED and game._cleared and game.interface.result_screen.visible
		and game.interface.result_heading.tr(game.interface.result_heading.text) == expected
		and GameLocale.text(game.interface.result_reason.text) == GameLocale.text(Atlas.victory(map_id).ending),
		"victory resolves to the localized region ending")
	check(game._crystals == 0 and game.warden._phase == game.warden.Phase.DORMANT,
		"regional victory leaves the mooncrystal count at zero and the Warden dormant")


func approach_around_gate() -> void:
	var gate: Vector3 = game.campaign.mission_entry()
	for z: float in [2.0, -2.0]:
		game.player.position = gate + Vector3(4.0, 0.0, z)
		game._update_mission(false)


func point(x: int, z: int) -> Vector3:
	return game.world.mission_position(Vector2i(x, z))


func advance(seconds: float) -> void:
	game._capture_deadline_ms = Time.get_ticks_msec() + 600000
	for frame in ceili(seconds * 60.0):
		if game._state != game.State.PLAYING:
			return
		game._physics_process(1.0 / 60.0)


func visit(position: Vector3, seconds := 0.017) -> void:
	game.player.position = position
	game.player.velocity = Vector3.ZERO
	advance(seconds)


func finale_key(code: Key) -> bool:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	event.physical_keycode = code
	# The headless display driver cannot capture the mouse. Dispatch the same
	# keyboard event to the finale handler the game uses after input capture.
	return game._finale_active() and game.finale.key(event)


func active_finale() -> bool:
	return game._state == game.State.PLAYING and game._finale_active()


func solve_finale() -> void:
	match map_id:
		"gorge": solve_gorge()
		"ember": solve_ember()
		"glass": solve_glass()
		"orchard": solve_orchard()
		"reed": solve_reed()
		"tide": solve_tide()
		"frost": solve_frost()
		"bell": solve_bell()
		"kiln": solve_kiln()
		"caravan": solve_caravan()
		"star": solve_star()
		_: check(false, "no finale route for " + map_id)


func movement_key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func solve_gorge() -> void:
	var launch: Vector3 = game.finale._start
	interact(launch)
	if not check(game.finale._running, "windlift launches with the platform interaction"):
		return
	advance(1.3)
	check(active_finale() and not game.finale._running and game.player.position.distance_to(launch) < 0.3,
		"missing the first ring returns the lift to launch")
	interact(launch)
	finale_key(KEY_R)
	advance(0.017)
	check(not game.finale._running, "R resets a running lift")
	interact(launch)
	var lateral_goals := [-1.7, 1.65, -1.6, 0.8]
	for index in lateral_goals.size():
		var shift: float = lateral_goals[index] - game.finale._flight_lane
		var direction := KEY_D if shift > 0.0 else KEY_A
		movement_key(direction, true)
		advance(absf(shift) / 4.15)
		movement_key(direction, false)
		for frame in 90:
			if not game.finale._running or game.finale._stage > index:
				break
			advance(1.0 / 60.0)
		if not check(game.finale._stage == index + 1, "steering reaches windlift ring %d" % (index + 1)):
			return


func solve_reed() -> void:
	var launch: Vector3 = game.finale._start
	var lane: Vector3 = game.finale._points[1]
	var finish: Vector3 = game.finale._finish
	interact(launch)
	visit(finish)
	check(active_finale() and game.finale._stage == 0, "receiving sail requires a marked lane")
	visit(launch, 4.6)
	check(not game.finale._running, "tailwind expires without reaching the receiver")
	interact(launch)
	visit(lane, 1.0)
	check(game.finale._stage == 1, "second lane receives the tailwind")
	var remaining: float = game.finale._clock
	var cell := Vector3i((lane + Vector3.RIGHT * 2.0).floor())
	game._place(cell)
	check(game.world.block_kind(cell) == "lantern" and game.finale._clock > remaining, "placing a lantern refreshes the tailwind")
	visit(finish)


func solve_tide() -> void:
	var banks: Array[Vector3] = game.finale._points.duplicate()
	visit(banks[0])
	visit(banks[0].lerp(banks[1], 0.5), 8.1)
	check(active_finale() and game.finale._stage == 0 and game.player.position.distance_to(banks[0]) < 0.25,
		"high tide washes the player back to the previous buoy")
	advance(7.0)
	for index in range(2):
		visit(banks[index])
		visit(banks[index].lerp(banks[index + 1], 0.5))
		visit(banks[index + 1])
		check(game.finale._stage == index + 1, "low tide permits strip %d" % (index + 1))


func solve_frost() -> void:
	var shelters: Array[Vector3] = game.finale._points.duplicate()
	visit(shelters[0])
	visit(shelters[1])
	var exposed := point(5, -3)
	visit(exposed, 5.8)
	check(active_finale() and game.player.position.distance_to(shelters[1]) < 0.3,
		"whiteout returns the player to the last reached shelter")
	visit(exposed, 1.0)
	var cold: float = game.finale._clock
	var cell := Vector3i((exposed + Vector3.RIGHT).floor())
	game._place(cell)
	advance(0.5)
	check(game.world.block_kind(cell) == "lantern" and game.finale._clock < cold,
		"placed lantern restores warmth outside a shelter")
	for index in range(2, shelters.size()):
		visit(shelters[index])
		check(game.finale._frost_checkpoint == index, "shelter %d becomes the warmth checkpoint" % (index + 1))
	visit(game.finale._finish)


func solve_caravan() -> void:
	var wagon: Node3D = game.finale._wagon
	var launch := wagon.position
	interact(launch)
	if not check(game.finale._running, "wagon starts when the nearby player interacts"):
		return
	visit(point(0, 6), 0.5)
	check(wagon.position.is_equal_approx(launch), "wagon waits when its escort leaves")
	for step in 75:
		if game.finale._stage == 4:
			break
		visit(wagon.position, 0.2)
	if not check(game.finale._stage == 4, "staying by the wagon brings it to the signal"):
		return
	var halted := wagon.position
	visit(halted, 0.5)
	check(wagon.position.is_equal_approx(halted), "wagon stops until the signal is lit")
	var signal_position: Vector3 = game.finale._wagon_signal
	game._place(Vector3i(signal_position.floor()))
	if not check(game.finale._wagon_signaled, "placing a lantern opens the wagon route"):
		return
	for step in 55:
		if not active_finale():
			break
		visit(wagon.position, 0.2)
	check(wagon.position.distance_to(game.finale._finish) < 0.1, "escorted wagon reaches its depot")


func workshop_station(index: int) -> Vector3:
	return game.finale._stations[index].global_position


func solve_ember() -> void:
	var forge_position := workshop_station(0)
	var vent_position := workshop_station(1)
	interact(forge_position)
	check(not game.finale._charge, "empty forge cannot start a charge")
	for cell: Vector3i in game.finale._deposits:
		if cell.y == 3:
			game.player.position = Vector3(cell) + Vector3(0.5, 1.0, -1.5)
			game._mine(cell)
	if not check(game.finale._stock.x >= 3 and game.finale._stock.y >= 3,
			"mining both marked deposits gathers enough fuel and ore"):
		return
	var original_stock: Vector2i = game.finale._stock
	interact(forge_position)
	advance(4.1)
	check(active_finale() and not game.finale._charge and game.finale._forge_products == 0
		and game.finale._stock == original_stock, "overheating refunds the charge for another attempt")
	interact(vent_position)
	for casting in 3:
		advance(maxf(0.1, (game.finale._heat - 29.0) / 24.0))
		interact(forge_position)
		if not check(game.finale._charge, "cooled forge accepts charge %d" % (casting + 1)):
			return
		advance((72.0 - game.finale._heat) / 22.0)
		interact(vent_position)
		advance(2.0)
		if not check(game.finale._forge_products == casting + 1, "venting produces casting %d" % (casting + 1)):
			return


func solve_glass() -> void:
	interact(workshop_station(1))
	check(active_finale() and game.finale._glass_powered == 0, "misaligned mirror interrupts the beam")
	interact(workshop_station(1))
	check(game.finale._glass_powered == 1, "first mirror relays the beam when aligned")
	interact(workshop_station(2))
	check(game.finale._glass_powered == 2, "second mirror carries the beam further")
	interact(workshop_station(3))
	check(active_finale(), "receiver stays dark while the last mirror is misaligned")
	interact(workshop_station(3))


func solve_orchard() -> void:
	var keys: Array[Key] = [KEY_1, KEY_2, KEY_3]
	finale_key(KEY_2)
	interact(workshop_station(3))
	check(game.finale._beds[0] == 0, "bed rejects the wrong seed variety")
	for bed in 3:
		var position := workshop_station(3 + bed)
		finale_key(keys[bed])
		interact(position)
		interact(position)
		finale_key(keys[(bed + 1) % 3])
		interact(position)
		check(game.finale._beds[bed] != 4, "bed %d cannot be grafted before growing" % (bed + 1))
		advance(2.8)
		interact(position)
		check(game.finale._beds[bed] == 4, "bed %d blooms after watering and grafting" % (bed + 1))


func solve_bell() -> void:
	var console := workshop_station(0)
	var phrases := [[KEY_1, KEY_3, KEY_2], [KEY_2, KEY_1, KEY_1, KEY_3], [KEY_3, KEY_2, KEY_3, KEY_1, KEY_2]]
	for index in phrases.size():
		interact(console)
		finale_key(KEY_3)
		check(game.finale._bell_reply == 0, "input during playback does not enter a reply")
		advance(phrases[index].size() * 0.6 + 0.5)
		if index == 1:
			finale_key(KEY_1)
			check(active_finale() and game.finale._bell_round == 1 and game.finale._bell_reply == 0,
				"wrong note restarts the current phrase and preserves the prior round")
			advance(phrases[index].size() * 0.6 + 1.0)
		for note: Key in phrases[index]:
			check(finale_key(note), "bell accepts a nearby number key")
		check(game.finale._bell_round == index + 1, "bell accepts phrase %d" % (index + 1))


func solve_kiln() -> void:
	var inspector := workshop_station(0)
	var before: int = game._blocks
	interact(inspector)
	advance(0.017)
	check(game._blocks == before + 5 and active_finale(), "empty arch inspection supplies blocks and refuses completion")
	interact(inspector)
	advance(0.017)
	check(game._blocks == before + 5, "repeated inspections do not replenish the supply")
	var slots: Array = game.finale._blueprint.keys()
	var opening: Vector3i = game.finale._blueprint_open
	for slot: Vector3i in slots:
		game._place(slot)
	check(game.finale._kiln_cells == 5 and active_finale(), "five placed voxels satisfy the outlined arch cells")
	game._place(opening)
	interact(inspector)
	if not check(active_finale() and game.world.block_kind(opening) == "lantern", "inspector rejects a blocked opening"):
		return
	game._mine(opening)
	interact(inspector)


func solve_star() -> void:
	for index in 3:
		var position := workshop_station(index)
		interact(position)
		var star: Vector3 = game.finale._star_positions[index]
		if index == 0:
			game.player.camera.look_at(game.player.camera.global_position + Vector3.BACK)
			advance(1.8)
			check(active_finale() and not game.finale._star_locked[0], "scope rejects a held view of the wrong sky")
		game.player.camera.look_at(star)
		advance(1.8)
		check(game.finale._star_locked[index], "centered aim locks star %d" % (index + 1))
