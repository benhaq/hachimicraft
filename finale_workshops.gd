extends Node3D

signal won(focus: Vector3)
signal notice(message: String)

const Chimes := preload("res://chimes.gd")
const INK := Color("#222038")
const MINT := Color("#8af7d7")
const GOLD := Color("#ffc177")
const CYAN := Color("#8ae9ff")
const RED := Color("#ff745e")
const FRUIT_COLORS := [Color("#ffc374"), Color("#ff91c1"), Color("#97eaff")]
const FRUIT := ["Amber", "Rose", "Sky"]
const GLASS_SOLUTION := [2, 1, 2]
const BELL_PHRASES := [[0, 2, 1], [1, 0, 0, 2], [2, 1, 2, 0, 1]]
const BELL_FLASH := 0.27
const BELL_BEAT := 0.59
const HEAT_MIN := 50.0
const HEAT_MAX := 74.0
const STAR_HOLD := 1.6
const HAND_REACH := 2.6
const ORCHARD_GROW := 2.6

var supply_credit := 0

var _id := ""
var _world: Node3D
var _finished := false
var _stations: Array[Node3D] = []
var _labels: Array[Label3D] = []
var _fixed_text: Dictionary = {}
var _marks: Array[Vector3] = []
var _active_player: Node3D
var _fx: Node3D
var _tones: Array[AudioStreamWAV] = []
var _voice: AudioStreamPlayer

var _stock := Vector2i.ZERO
var _deposits: Dictionary[Vector3i, int] = {}
var _forge_products := 0
var _heat := 0.0
var _heat_hold := 0.0
var _charge := false
var _vent := false
var _heat_meter: Array[MeshInstance3D] = []
var _forge_core: MeshInstance3D
var _vent_handle: MeshInstance3D

var _glass_turn: Array[int] = []
var _glass_pivots: Array[Node3D] = []
var _glass_powered := 0

var _cultivar := 0
var _plants: Array[Node3D] = []
var _plant_lamps: Array[MeshInstance3D] = []
var _growth: Array[float] = []
var _beds: Array[int] = []
var _tray_rings: Array[MeshInstance3D] = []

var _bell_round := 0
var _bell_reply := 0
var _bell_cursor := 0
var _bell_clock := -1.0
var _bell_flash := 0.0
var _bell_note := -1
var _bell_mesh: Array[MeshInstance3D] = []
var _bell_halos: Array[MeshInstance3D] = []

var _blueprint: Dictionary[Vector3i, Node3D] = {}
var _blueprint_open := Vector3i.ZERO
var _kiln_credited := false
var _kiln_cells := 0

var _star_positions: Array[Vector3] = []
var _stars: Array[MeshInstance3D] = []
var _star_rings: Array[Node3D] = []
var _star_locked: Array[bool] = []
var _star_active := -1
var _star_hold := 0.0


func _ready() -> void:
	GameLocale.changed.connect(_refresh_labels)


func setup(region_id: String, world: Node3D) -> void:
	if is_instance_valid(_voice):
		_voice.stop()
		_voice = null
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_id = region_id
	_world = world
	_finished = false
	supply_credit = 0
	_active_player = null
	_stations.clear()
	_marks.clear()
	_labels.clear()
	_fixed_text.clear()
	_fx = Node3D.new()
	add_child(_fx)
	match _id:
		"ember":
			_build_ember()
		"glass":
			_build_glass()
		"orchard":
			_build_orchard()
		"bell":
			_build_bell()
		"kiln":
			_build_kiln()
		"star":
			_build_star()
	_refresh_labels()


func tick(delta: float, player) -> void:
	_active_player = player
	if _finished:
		return
	match _id:
		"ember":
			_tick_forge(delta)
		"orchard":
			_tick_orchard(delta)
		"bell":
			_tick_bell(delta)
		"star":
			_tick_star(delta, player)


func interact(player) -> bool:
	_active_player = player
	if _finished:
		return false
	var index := _near_station(player)
	if index < 0:
		return false
	match _id:
		"ember":
			if index == 0:
				_load_forge()
			else:
				_vent = not _vent
				_vent_handle.rotation.z = -0.68 if _vent else 0.68
				_refresh_labels()
		"glass":
			if index < 1 or index > 3:
				_say("Turn the numbered mirrors to carry the beam to the receiver.")
			else:
				_glass_turn[index - 1] = (_glass_turn[index - 1] + 1) % 3
				_aim_mirrors()
		"orchard":
			if index < 3:
				_select_cultivar(index)
			else:
				_tend(index - 3)
		"bell":
			if index == 0:
				_start_phrase()
			elif _bell_clock < 0.0:
				_play_reply(index - 1)
		"kiln":
			_inspect_kiln()
		"star":
			if not _star_locked[index]:
				if _star_active >= 0:
					_star_rings[_star_active].hide()
				_star_active = index
				_star_hold = 0.0
				notice.emit(_tr("Aim at star %d and keep it centered.") % (index + 1))
				_refresh_labels()
	return true


func block_mined(cell: Vector3i, kind: String) -> void:
	if _finished:
		return
	if _id == "ember" and _deposits.has(cell) and kind in ["path", "grass", "soil"]:
		var deposit: int = _deposits[cell]
		if deposit == 0:
			_stock.x += 1
			_say("Bog iron collected.")
		else:
			_stock.y += 1
			_say("Peat collected.")
		_refresh_labels()
	if _id == "kiln":
		_check_blueprint()


func block_placed(_cell: Vector3i) -> void:
	if _id == "kiln":
		_check_blueprint()


func bridge_cast() -> void:
	pass


func objective() -> String:
	match _id:
		"ember":
			if _charge:
				return _tr("Firewatch · Hold heat at 50–74 · Heat %d · Castings %d/3") % [roundi(_heat), _forge_products]
			return _tr("Firewatch · Mine the marked deposits · Iron %d · Peat %d · Castings %d/3") % [_stock.x, _stock.y, _forge_products]
		"glass":
			return _tr("Reflection chain · Turn mirrors with G · Linked %d/3") % _glass_powered
		"orchard":
			return _tr("Lantern grafts · Select with 1–3, tend with G · %s · Blooming %d/3") % [_tr(FRUIT[_cultivar]), _beds.count(4)]
		"bell":
			if _bell_clock >= 0.0 and _bell_flash > 0.0:
				return _tr("Note %d · Phrase %d/3") % [_bell_note + 1, mini(_bell_round + 1, 3)]
			return _tr("Warning peal · Listen with G, reply with 1–3 · Phrase %d/3") % mini(_bell_round + 1, 3)
		"kiln":
			return _tr("Kiln arch · Fill the outlines with blocks, inspect with G · %d/5") % _kiln_cells
		"star":
			return _tr("Observatory · Arm each scope with G and aim · Stars %d/3") % _star_locked.count(true)
	return ""


func targets() -> Array[Vector3]:
	return _marks


func reserves(cell: Vector3i) -> bool:
	if _id == "ember" and _deposits.has(cell):
		return not visible
	if _id == "kiln" and cell.y == 3:
		for slot: Vector3i in _blueprint:
			if cell.x == slot.x and cell.z == slot.z:
				return true
	if cell.y < 3 or cell.y > 4:
		return false
	for station: Node3D in _stations:
		var plot := Vector3i(station.global_position.floor())
		if cell.x == plot.x and cell.z == plot.z:
			return true
	return false


func key(event: InputEventKey) -> bool:
	if _finished or not event.pressed or event.echo:
		return false
	var keycode := event.physical_keycode if event.physical_keycode != 0 else event.keycode
	var index := int(keycode) - int(KEY_1)
	if index < 0 or index > 2:
		return false
	if _id == "orchard":
		_select_cultivar(index)
		return true
	if _id == "bell" and is_instance_valid(_active_player):
		if _active_player.global_position.distance_to(_stations[0].global_position) > 12.0:
			return false
		if _bell_clock < 0.0:
			_play_reply(index)
		return true
	return false


func _build_ember() -> void:
	_stock = Vector2i.ZERO
	_deposits.clear()
	_forge_products = 0
	_heat = 0.0
	_heat_hold = 0.0
	_charge = false
	_vent = false
	_heat_meter.clear()

	var forge := _station(Vector2i(-10, 7), GOLD, 1.0)
	_box(forge, Vector3(0.0, 0.64, -0.18), Vector3(1.48, 1.15, 1.14), INK)
	_box(forge, Vector3(0.0, 1.27, -0.18), Vector3(1.7, 0.18, 1.3), Color("#b26a54"))
	_forge_core = _box(forge, Vector3(0.0, 0.64, 0.41), Vector3(0.96, 0.48, 0.08), Color("#572c38"), true)
	for index in 10:
		var bar := _box(forge, Vector3(-0.72 + index * 0.16, 1.49, 0.27), Vector3(0.12, 0.29, 0.10), INK, true)
		_heat_meter.append(bar)
	_box(forge, Vector3(0.25, 1.69, 0.27), Vector3(0.44, 0.06, 0.12), MINT, true)
	_sign(forge, 2.04)

	var vent := _station(Vector2i(-7, 10), CYAN)
	_box(vent, Vector3(0.0, 0.52, 0), Vector3(0.38, 0.54, 0.38), INK)
	_vent_handle = _box(vent, Vector3(0, 0.94, 0.0), Vector3(0.12, 0.58, 0.12), CYAN, true)
	_vent_handle.rotation.z = 0.68
	_sign(vent, 1.51)

	for deposit in 2:
		var tint := GOLD if deposit == 0 else MINT
		var deposit_center := -13 if deposit == 0 else -5
		var deposit_z := 11 if deposit == 0 else 10
		var patch := Node3D.new()
		add_child(patch)
		patch.global_position = Vector3(deposit_center + 0.5, 4.0, deposit_z + 0.5)
		_marks.append(patch.global_position)
		_fixed_text[_sign(patch, 1.14)] = "Mine bog iron · LMB" if deposit == 0 else "Mine peat · LMB"
		for x in range(deposit_center - 1, deposit_center + 2):
			for y in [2, 3]:
				_deposits[Vector3i(x, y, deposit_z)] = deposit
			var offset := float(x - deposit_center)
			_box(patch, Vector3(offset, 0.025, -0.47), Vector3(0.92, 0.05, 0.04), tint, true)
			_box(patch, Vector3(offset, 0.025, 0.47), Vector3(0.92, 0.05, 0.04), tint, true)
			_box(patch, Vector3(offset - 0.46, 0.025, 0.0), Vector3(0.04, 0.05, 0.92), tint, true)


func _load_forge() -> void:
	if _charge:
		_say("The charge is firing. Use the vent to regulate heat.")
		return
	if _heat > 30.0:
		_say("Let the forge cool to 30 before reloading.")
		return
	if _stock.x < 1 or _stock.y < 1:
		_say("Mine one bog iron and one peat for each casting.")
		return
	_stock -= Vector2i.ONE
	_charge = true
	_vent = false
	_heat_hold = 0.0
	_vent_handle.rotation.z = 0.68
	_say("Charge lit. Open the vent as heat approaches 74.")
	_refresh_labels()


func _tick_forge(delta: float) -> void:
	var before := roundi(_heat)
	if _charge:
		_heat += delta * (-13.0 if _vent else 22.0)
		if _heat > 84.0:
			_heat = 84.0
			_charge = false
			_stock += Vector2i.ONE
			_heat_hold = 0.0
			_say("Overheated. The charge was recovered. Cool to 30 and try again.")
		elif _heat >= HEAT_MIN and _heat <= HEAT_MAX:
			_heat_hold += delta
			if _heat_hold >= 1.8:
				_forge_products += 1
				_charge = false
				_heat_hold = 0.0
				if _forge_products == 3:
					_win(_stations[0].global_position)
				else:
					_say("Casting ready. Let the forge cool to 30 for the next charge.")
		else:
			_heat_hold = 0.0
	else:
		_heat -= delta * (24.0 if _vent else 12.0)
	_heat = maxf(_heat, 0.0)
	if roundi(_heat) != before:
		_refresh_labels()


func _build_glass() -> void:
	_glass_turn.assign([0, 0, 0])
	_glass_pivots.clear()
	_glass_powered = 0
	for plot: Vector2i in [Vector2i(0, 14), Vector2i(-4, 14), Vector2i(-15, 9), Vector2i(-18, 1), Vector2i(-18, -8)]:
		var stand := _station(plot, CYAN)
		var index := _stations.size() - 1
		_cylinder(stand, Vector3(0, 0.61, 0), 0.24, 0.80, INK)
		if index == 0 or index == 4:
			_ring(stand, Vector3.UP * 1.21, 0.51, 0.085, MINT, true).rotation.x = PI * 0.5
			_orb(stand, Vector3.UP * 1.21, 0.22, GOLD if index == 0 else CYAN, true)
			_fixed_text[_sign(stand, 2.15)] = "Daylight source" if index == 0 else "Basin receiver"
		else:
			var pivot := Node3D.new()
			stand.add_child(pivot)
			pivot.position.y = 1.21
			_glass_pivots.append(pivot)
			_box(pivot, Vector3.ZERO, Vector3(0.84, 0.81, 0.19), INK)
			_box(pivot, Vector3(0.0, 0.0, 0.10), Vector3(0.70, 0.67, 0.055), CYAN, true)
			_box(pivot, Vector3(0.0, 0.0, -0.10), Vector3(0.70, 0.67, 0.055), CYAN, true)
			_box(pivot, Vector3(0.0, -0.22, -0.55), Vector3(0.09, 0.09, 1.02), GOLD, true)
			var arrow := _cylinder(pivot, Vector3(0, -0.22, -1.13), 0.15, 0.30, GOLD, true, 0.0)
			arrow.rotation.x = -PI * 0.5
			_sign(stand, 2.15)
	_aim_mirrors()


func _aim_mirrors() -> void:
	_clear_fx()
	var height := Vector3.UP * 1.21
	_beam(_fx, _stations[0].global_position + height, _stations[1].global_position + height, CYAN)
	_glass_powered = 0
	for index in 3:
		var from := _stations[index + 1].global_position + height
		var endpoint := _stations[index + 2].global_position + height
		var straight := (endpoint - from).normalized()
		var aligned: bool = _glass_turn[index] == GLASS_SOLUTION[index]
		var direction := straight
		if not aligned:
			var reverse := posmod(_glass_turn[index] - GLASS_SOLUTION[index], 3) == 2
			direction = straight.rotated(Vector3.UP, -1.20 if reverse else 1.20)
		_glass_pivots[index].look_at(from + direction)
		if _glass_powered == index:
			if aligned:
				_beam(_fx, from, endpoint, CYAN)
				_glass_powered += 1
			else:
				_beam(_fx, from, from + direction * 5.0, GOLD)
				_orb(_fx, from + direction * 5.0, 0.13, RED, true)
	_refresh_labels()
	if _glass_powered == 3:
		_ring(_fx, _stations[4].global_position + height, 0.78, 0.085, GOLD, true).rotation.x = PI * 0.5
		_win(_stations[4].global_position)


func _build_orchard() -> void:
	_cultivar = 0
	_plants.clear()
	_plant_lamps.clear()
	_tray_rings.clear()
	_beds.assign([0, 0, 0])
	_growth.assign([0.0, 0.0, 0.0])
	for index in 3:
		var tint: Color = FRUIT_COLORS[index]
		var tray := _station(Vector2i(-2 + index * 2, 11), tint, 0.44)
		_cylinder(tray, Vector3.UP * 0.38, 0.24, 0.52, INK)
		_orb(tray, Vector3.UP * 0.75, 0.16, tint, true)
		_tray_rings.append(_ring(tray, Vector3.UP * 0.65, 0.34, 0.045, MINT, true))
		_sign(tray, 1.3)
	var plots := [Vector2i(-4, 10), Vector2i(0, 8), Vector2i(4, 10)]
	for index in 3:
		var tint: Color = FRUIT_COLORS[index]
		var bed := _station(plots[index], tint, 0.84)
		_box(bed, Vector3.UP * 0.23, Vector3(1.07, 0.22, 1.07), Color("#513840"))
		for side in [-1.0, 1.0]:
			_box(bed, Vector3(side * 0.54, 0.52, -0.40), Vector3(0.12, 0.93, 0.14), INK)
		_box(bed, Vector3(0.0, 0.95, -0.40), Vector3(1.23, 0.16, 0.13), tint)
		var sprout := Node3D.new()
		bed.add_child(sprout)
		sprout.position.y = 0.36
		_cylinder(sprout, Vector3.UP * 0.52, 0.09, 1.08, Color("#426750"))
		_orb(sprout, Vector3(0.21, 0.68, 0), 0.25, Color("#65996f"), false)
		_orb(sprout, Vector3(-0.22, 0.88, 0), 0.24, Color("#85c28a"), false)
		_plant_lamps.append(_orb(sprout, Vector3.UP * 1.15, 0.25, tint, true))
		_plants.append(sprout)
		_sign(bed, 2.05)
	_update_plants()


func _select_cultivar(index: int) -> void:
	_cultivar = index
	notice.emit(_tr("%s cultivar selected.") % _tr(FRUIT[index]))
	_refresh_labels()


func _tend(index: int) -> void:
	var required := index
	match _beds[index]:
		0:
			if _cultivar != required:
				notice.emit(_tr("This bed needs a seed from the %s tray.") % _tr(FRUIT[required]))
				return
			_beds[index] = 1
		1:
			_beds[index] = 2
			_growth[index] = 0.0
		2:
			_say("This watered rootstock is still growing.")
		3:
			required = (index + 1) % 3
			if _cultivar != required:
				notice.emit(_tr("Graft this rootstock with %s.") % _tr(FRUIT[required]))
				return
			_beds[index] = 4
			_say("A living lantern is blooming.")
			if _beds.count(4) == 3:
				_win(_stations[index + 3].global_position)
	_update_plants()
	_refresh_labels()


func _tick_orchard(delta: float) -> void:
	var detail_changed := false
	for index in 3:
		if _beds[index] != 2:
			continue
		_growth[index] += delta
		if _growth[index] >= ORCHARD_GROW:
			_beds[index] = 3
			detail_changed = true
	_update_plants()
	if detail_changed:
		_refresh_labels()


func _update_plants() -> void:
	for index in 3:
		var phase: int = _beds[index]
		_plants[index].visible = phase > 0
		var height := 0.37 + 0.59 * clampf(_growth[index] / ORCHARD_GROW, 0.0, 1.0)
		_plants[index].scale = Vector3.ONE * (1.16 if phase == 4 else height)
		_plant_lamps[index].visible = phase == 4


func _build_bell() -> void:
	_bell_round = 0
	_bell_reply = 0
	_bell_cursor = 0
	_bell_clock = -1.0
	_bell_flash = 0.0
	_bell_note = -1
	_bell_mesh.clear()
	_bell_halos.clear()
	_tones.clear()
	var notes := Chimes.new()
	for pitch: float in [261.63, 392.0, 587.33]:
		_tones.append(notes.make_chime([pitch]))
	notes.free()
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	_voice.volume_db = -9.0

	var console := _station(Vector2i(-3, 11), GOLD, 0.7)
	_box(console, Vector3.UP * 0.56, Vector3(0.82, 0.84, 0.68), INK)
	_orb(console, Vector3.UP * 1.14, 0.26, GOLD, true)
	_sign(console, 2.02)
	for index in 3:
		var bell := _station(Vector2i(-7 + 4 * index, 9 if index == 1 else 10), FRUIT_COLORS[index])
		_box(bell, Vector3(0.0, 1.12, -0.46), Vector3(0.14, 1.98, 0.17), INK)
		_box(bell, Vector3(0.0, 2.05, -0.12), Vector3(0.85, 0.18, 0.84), INK)
		_bell_mesh.append(_cylinder(bell, Vector3.UP * 1.27, 0.49, 0.80, FRUIT_COLORS[index], false, 0.24))
		_orb(bell, Vector3.UP * 0.85, 0.14, INK, false)
		var halo := _ring(bell, Vector3.UP * 1.27, 0.69, 0.1, FRUIT_COLORS[index], true)
		halo.rotation.x = PI * 0.5
		halo.hide()
		_bell_halos.append(halo)
		var numeral := _sign(bell, 2.40)
		numeral.font_size = 144
		_fixed_text[numeral] = str(index + 1)


func _start_phrase() -> void:
	_bell_reply = 0
	_bell_cursor = 0
	_bell_clock = 0.22
	_say("Listen and watch the bells.")
	_refresh_labels()


func _tick_bell(delta: float) -> void:
	if _bell_flash > 0.0:
		_bell_flash -= delta
		if _bell_flash <= 0.0:
			_bell_halos[_bell_note].hide()
			_bell_mesh[_bell_note].rotation.z = 0.0
			_refresh_labels()
	if _bell_clock < 0.0:
		return
	_bell_clock -= delta
	if _bell_clock > 0.0:
		return
	var phrase: Array = BELL_PHRASES[_bell_round]
	if _bell_cursor == phrase.size():
		_bell_clock = -1.0
		_say("Your turn. Repeat the phrase with 1–3 or ring the bells with G.")
		_refresh_labels()
		return
	_strike(phrase[_bell_cursor])
	_bell_cursor += 1
	_bell_clock = BELL_BEAT
	_refresh_labels()


func _play_reply(index: int) -> void:
	if _bell_cursor == 0:
		_say("Listen at the bell console first.")
		return
	_strike(index)
	var phrase: Array = BELL_PHRASES[_bell_round]
	if index != phrase[_bell_reply]:
		_say("The phrase broke. Watch it again.")
		_bell_reply = 0
		_bell_cursor = 0
		_bell_clock = 0.85
		_refresh_labels()
		return
	_bell_reply += 1
	if _bell_reply == phrase.size():
		_bell_round += 1
		if _bell_round == BELL_PHRASES.size():
			_win(_stations[0].global_position)
			return
		_bell_reply = 0
		_bell_cursor = 0
		_bell_clock = 0.95
		_say("Phrase matched. Listen for the next one.")
	_refresh_labels()


func _strike(index: int) -> void:
	if _bell_note >= 0:
		_bell_halos[_bell_note].hide()
		_bell_mesh[_bell_note].rotation.z = 0.0
	_bell_note = index
	_bell_flash = BELL_FLASH
	_bell_halos[index].show()
	_bell_mesh[index].rotation.z = 0.14
	_voice.stream = _tones[index]
	_voice.play()


func _build_kiln() -> void:
	_blueprint.clear()
	_kiln_credited = false
	_kiln_cells = 0
	_blueprint_open = Vector3i(10, 4, 6)
	var kiln := _station(Vector2i(13, 6), CYAN, 0.78)
	_cylinder(kiln, Vector3.UP * 0.69, 0.58, 1.04, INK)
	_cylinder(kiln, Vector3.UP * 1.28, 0.61, 0.16, Color("#c87d68"))
	_box(kiln, Vector3(0, 0.68, 0.53), Vector3(0.45, 0.50, 0.13), CYAN, true)
	_sign(kiln, 1.90)
	var blueprint := Node3D.new()
	add_child(blueprint)
	for cell: Vector3i in [Vector3i(9, 4, 6), Vector3i(11, 4, 6), Vector3i(9, 5, 6), Vector3i(11, 5, 6), Vector3i(10, 5, 6)]:
		var outline := Node3D.new()
		blueprint.add_child(outline)
		outline.global_position = Vector3(cell) + Vector3.ONE * 0.5
		_wire_cube(outline)
		_blueprint[cell] = outline
	_marks.append(Vector3(_blueprint_open) + Vector3(0.5, 0.0, 0.5))
	_fixed_text[_sign(blueprint, 6.8, Vector3(10.5, 0.0, 6.5))] = "Arch blueprint · RMB to place"


func _wire_cube(outline: Node3D) -> void:
	for a in [-0.47, 0.47]:
		for b in [-0.47, 0.47]:
			_box(outline, Vector3(0, a, b), Vector3(0.95, 0.044, 0.044), CYAN, true)
			_box(outline, Vector3(a, 0, b), Vector3(0.044, 0.95, 0.044), CYAN, true)
			_box(outline, Vector3(a, b, 0), Vector3(0.044, 0.044, 0.95), CYAN, true)


func _check_blueprint() -> void:
	_kiln_cells = 0
	for cell: Vector3i in _blueprint:
		var filled: bool = _world.block_kind(cell) == "lantern"
		_blueprint[cell].visible = not filled
		_kiln_cells += int(filled)
	_refresh_labels()


func _inspect_kiln() -> void:
	_check_blueprint()
	if not _kiln_credited:
		_kiln_credited = true
		supply_credit += _blueprint.size()
		_say("Five building blocks packed. Keep the archway open.")
		return
	if _kiln_cells < _blueprint.size():
		_say("Fill each glowing outline with a block before firing.")
	elif _world.block_kind(_blueprint_open) != "":
		_say("Clear the block beneath the middle span to open the draft.")
	else:
		var inside := Vector3(_blueprint_open) + Vector3(0.5, 0.6, 0.5)
		_ring(_fx, inside, 0.34, 0.085, GOLD, true).rotation.x = PI * 0.5
		_win(inside)


func _build_star() -> void:
	_star_positions.assign([Vector3(-11, 13, -19), Vector3(0, 17, -26), Vector3(13, 12, -19)])
	_stars.clear()
	_star_rings.clear()
	_star_locked.assign([false, false, false])
	_star_active = -1
	_star_hold = 0.0
	var plots := [Vector2i(-7, 4), Vector2i(0, 9), Vector2i(7, 4)]
	for index in 3:
		var tint: Color = FRUIT_COLORS[index]
		var scope := _station(plots[index], tint)
		var origin := scope.global_position + Vector3.UP * 1.05
		_cylinder(scope, Vector3.UP * 0.56, 0.23, 0.79, INK)
		_beam(_fx, origin, origin.lerp(_star_positions[index], 0.058), tint, 0.19)
		_orb(scope, Vector3.UP * 1.06, 0.24, INK, false)
		var progress := Node3D.new()
		scope.add_child(progress)
		progress.position.y = 0.31
		_ring(progress, Vector3.ZERO, 0.74, 0.11, tint, true)
		progress.hide()
		_star_rings.append(progress)
		_sign(scope, 1.92)
		var star := _orb(self, _star_positions[index], 0.44, tint, true)
		_stars.append(star)
		var star_name := _sign(star, 0.89)
		star_name.font_size = 185
		_fixed_text[star_name] = str(index + 1)


func _tick_star(delta: float, player) -> void:
	if _star_active < 0:
		return
	var scope := _stations[_star_active]
	var progress := _star_rings[_star_active]
	if player.global_position.distance_to(scope.global_position) > 3.0:
		progress.hide()
		_star_hold = 0.0
		_star_active = -1
		_refresh_labels()
		return
	var camera: Camera3D = player.camera
	var toward := (_star_positions[_star_active] - camera.global_position).normalized()
	var aimed := -camera.global_basis.z.dot(toward) >= 0.994
	if not aimed:
		_star_hold = 0.0
		progress.hide()
		return
	_star_hold += delta
	progress.show()
	progress.scale = Vector3.ONE * (0.44 + clampf(_star_hold / STAR_HOLD, 0.0, 1.0) * 0.56)
	if _star_hold < STAR_HOLD:
		return
	_star_locked[_star_active] = true
	_stars[_star_active].scale = Vector3.ONE * 1.30
	_say("Star fixed. Use the next scope.")
	_star_active = -1
	_star_hold = 0.0
	_refresh_labels()
	if _star_locked.count(true) == 3:
		_reveal_constellation()
		_win(_star_positions[1])


func _reveal_constellation() -> void:
	var crown := [
		_star_positions[0], Vector3(-5.5, 10.5, -23.0), _star_positions[1],
		Vector3(6.5, 10.5, -23.0), _star_positions[2], Vector3(8.0, 7.5, -23.0),
		Vector3(-7.0, 7.5, -23.0),
	]
	for index in crown.size():
		_beam(_fx, crown[index], crown[(index + 1) % crown.size()], MINT)
	for index in [1, 3, 5, 6]:
		_orb(_fx, crown[index], 0.22, MINT, true)


func _near_station(player) -> int:
	var closest := HAND_REACH * HAND_REACH
	var result := -1
	for index in _stations.size():
		var at := _stations[index].global_position
		var distance: float = player.global_position.distance_squared_to(at)
		if distance < closest:
			closest = distance
			result = index
	return result


func _refresh_labels() -> void:
	for label: Label3D in _fixed_text:
		label.text = _tr(_fixed_text[label])
	match _id:
		"ember":
			_labels[0].text = _tr("Charge the forge · G\nHeat %d · %d/3 castings") % [roundi(_heat), _forge_products]
			_labels[1].text = _tr("Vent open · G to close") if _vent else _tr("Vent closed · G to open")
			for index in _heat_meter.size():
				var level := (index + 1) * 10
				var tint := INK
				if _heat >= level:
					tint = MINT if level in [50, 60, 70] else (GOLD if level < 80 else RED)
				var bar := _heat_meter[index].material_override as StandardMaterial3D
				bar.albedo_color = tint
				bar.emission = tint
			var core := _forge_core.material_override as StandardMaterial3D
			core.albedo_color = Color("#572c38").lerp(RED, _heat / 85.0)
			core.emission = core.albedo_color
		"glass":
			for index in 3:
				_labels[index + 1].text = _tr("Mirror %d · Turn with G") % (index + 1)
				_labels[index + 1].modulate = MINT if index < _glass_powered else Color.WHITE
			_labels[4].modulate = MINT if _glass_powered == 3 else Color.WHITE
		"orchard":
			for index in 3:
				var fruit := _tr(FRUIT[index])
				var graft := _tr(FRUIT[(index + 1) % 3])
				_tray_rings[index].visible = index == _cultivar
				_labels[index].text = _tr("%d · %s\nSelect with G") % [index + 1, fruit]
				var label := _labels[index + 3]
				match _beds[index]:
					0: label.text = _tr("%s bed · Plant with G") % fruit
					1: label.text = _tr("%s bed · Water with G") % fruit
					2: label.text = _tr("%s bed · Growing") % fruit
					3: label.text = _tr("%s bed · Apply %s graft with G") % [fruit, graft]
					4: label.text = _tr("%s bed · Blooming") % fruit
		"bell":
			if _bell_round >= BELL_PHRASES.size():
				_labels[0].text = _tr("Warning peal restored")
			elif _bell_clock >= 0.0 and _bell_flash > 0.0:
				_labels[0].text = str(_bell_note + 1)
			elif _bell_clock >= 0.0:
				_labels[0].text = _tr("Watch and listen")
			elif _bell_cursor == 0:
				_labels[0].text = _tr("Listen to the bells · G")
			else:
				_labels[0].text = _tr("Reply with 1–3 · %d/%d") % [_bell_reply, BELL_PHRASES[_bell_round].size()]
		"kiln":
			_labels[0].text = _tr("Inspect the arch · G · %d/5") % _kiln_cells
		"star":
			for index in 3:
				if _star_locked[index]:
					_labels[index].text = _tr("Scope %d · Star fixed") % (index + 1)
				elif _star_active == index:
					_labels[index].text = _tr("Scope %d · Center matching star") % (index + 1)
				else:
					_labels[index].text = _tr("Scope %d · Arm with G") % (index + 1)


func _station(plot: Vector2i, tint: Color, radius := 0.67) -> Node3D:
	var station := Node3D.new()
	add_child(station)
	var position: Vector3 = _world.mission_position(plot)
	if not position.is_finite():
		position = Vector3(plot.x + 0.5, 4.0, plot.y + 0.5)
	station.global_position = position
	_stations.append(station)
	_marks.append(position)
	_cylinder(station, Vector3.UP * 0.085, radius, 0.17, INK)
	_ring(station, Vector3.UP * 0.175, radius * 0.87, 0.055, tint, true)
	return station


func _sign(parent: Node3D, height: float, offset := Vector3.ZERO) -> Label3D:
	var sign_label := Label3D.new()
	sign_label.position = offset + Vector3.UP * height
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.font_size = 64
	sign_label.outline_size = 20
	sign_label.pixel_size = 0.0024
	sign_label.outline_modulate = Color("#181629")
	parent.add_child(sign_label)
	_labels.append(sign_label)
	return sign_label


func _beam(parent: Node3D, start: Vector3, end: Vector3, tint: Color, width := 0.075) -> void:
	var span := start.distance_to(end)
	var shaft := _box(parent, (start + end) * 0.5, Vector3(width, width, span), tint, true)
	shaft.look_at(end)


func _box(parent: Node3D, offset: Vector3, size: Vector3, tint: Color, lit := false) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _mesh(parent, offset, box, tint, lit)


func _cylinder(parent: Node3D, offset: Vector3, radius: float, height: float, tint: Color, lit := false, top := -1.0) -> MeshInstance3D:
	var column := CylinderMesh.new()
	column.top_radius = radius if top < 0.0 else top
	column.bottom_radius = radius
	column.height = height
	column.radial_segments = 12
	return _mesh(parent, offset, column, tint, lit)


func _ring(parent: Node3D, offset: Vector3, radius: float, width: float, tint: Color, lit: bool) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = radius - width
	ring.outer_radius = radius
	ring.rings = 24
	ring.ring_segments = 6
	return _mesh(parent, offset, ring, tint, lit)


func _orb(parent: Node3D, offset: Vector3, radius: float, tint: Color, lit: bool) -> MeshInstance3D:
	var orb := SphereMesh.new()
	orb.radius = radius
	orb.height = radius * 2.0
	orb.radial_segments = 12
	orb.rings = 6
	return _mesh(parent, offset, orb, tint, lit)


func _mesh(parent: Node3D, offset: Vector3, shape: Mesh, tint: Color, lit: bool) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.77
	material.emission_enabled = lit
	material.emission = tint
	material.emission_energy_multiplier = 0.48
	instance.mesh = shape
	instance.material_override = material
	instance.position = offset
	parent.add_child(instance)
	return instance


func _clear_fx() -> void:
	for child in _fx.get_children():
		_fx.remove_child(child)
		child.queue_free()


func _tr(message: String) -> String:
	return GameLocale.text(message)


func _say(message: String) -> void:
	notice.emit(_tr(message))


func _win(focus: Vector3) -> void:
	_finished = true
	won.emit(focus)
