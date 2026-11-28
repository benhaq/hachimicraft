extends RefCounted

const SAVE_PATH := "user://district_economy.cfg"
const SAVE_VERSION := 1
const CROPS := {
	"sunroot": {"title": "Sunroot", "seconds": 16, "price": 4},
	"moonapple": {"title": "Moonapple", "seconds": 34, "price": 7},
}
const BED_KINDS := ["sunroot", "sunroot", "sunroot", "moonapple", "moonapple"]
const DURABILITY_MAX := 18
const LEVEL_MAX := 3
const BOND_MAX := 3
const REPAIR_COST := 4
const STRIDE_COST := 12
const LORE_COST := 14
const HARDWOOD_PRICE := 2
const INITIAL_GOLD := 5

var gold := INITIAL_GOLD
var durability := DURABILITY_MAX
var weapon_level := 1
var trailcraft := false
var harvest_lore := false
var _hardwood := 0
var _bond := {"moonstag": 0, "cloud_hare": 0}
var _companion := "moonstag"
var _stock := {"sunroot": 0, "moonapple": 0}
var _ripe_at: Array[int] = [1, 1, 0, 1, 0]
var _path: String
var _allow_write := true
var _save_failed := false


func _init(path: String = SAVE_PATH) -> void:
	_path = path
	var save := ConfigFile.new()
	var result := save.load(_path)
	if result == ERR_FILE_NOT_FOUND:
		return
	if result != OK or save.get_value("format", "version", 0) != SAVE_VERSION:
		_allow_write = false
		return
	gold = _saved_int(save, "wallet", "gold", INITIAL_GOLD)
	durability = _saved_int(save, "weapon", "durability", DURABILITY_MAX, DURABILITY_MAX)
	weapon_level = maxi(1, _saved_int(save, "weapon", "level", 1, LEVEL_MAX))
	trailcraft = save.get_value("skills", "trailcraft", false) == true
	harvest_lore = save.get_value("skills", "harvest_lore", false) == true
	_hardwood = _saved_int(save, "produce", "hardwood", 0)
	for companion in _bond:
		_bond[companion] = _saved_int(save, "animals", companion, 0, BOND_MAX)
	for crop in _stock:
		_stock[crop] = _saved_int(save, "produce", crop, 0)
	for bed in _ripe_at.size():
		_ripe_at[bed] = _saved_int(save, "beds", str(bed), _ripe_at[bed])


func set_companion(companion_id: String) -> void:
	_companion = companion_id if _bond.has(companion_id) else "moonstag"


func companion_title() -> String:
	return "Cloud Hare" if _companion == "cloud_hare" else "Moonstag"


func bed_stage(bed: int) -> int:
	var ready_at := _ripe_at[bed]
	if ready_at == 0:
		return 0
	var now := _now()
	if now >= ready_at:
		return 3
	var grow_seconds: int = CROPS[BED_KINDS[bed]].seconds
	return 2 if ready_at - now <= grow_seconds / 2.0 else 1


func bed_hint(bed: int) -> String:
	var crop: Dictionary = CROPS[BED_KINDS[bed]]
	if bed_stage(bed) == 0:
		return GameLocale.text("G  Plant %s  ·  Free seed  ·  %ds") % [GameLocale.text(crop.title), crop.seconds]
	if bed_stage(bed) == 3:
		var market := GameLocale.text("%d gold each") % crop.price
		if BED_KINDS[bed] == "moonapple":
			market += GameLocale.text("  ·  +1 hardwood")
		return GameLocale.text("G  Harvest %s  ·  %s") % [GameLocale.text(crop.title), market]
	return GameLocale.text("%s growing  ·  %ds to harvest") % [GameLocale.text(crop.title), maxi(1, _ripe_at[bed] - _now())]


func tend_bed(bed: int) -> Dictionary:
	var kind: String = BED_KINDS[bed]
	var crop: Dictionary = CROPS[kind]
	match bed_stage(bed):
		0:
			_ripe_at[bed] = _now() + int(crop.seconds)
			_save()
			return {"copy": GameLocale.text("%s planted. Ready in %ds.") % [GameLocale.text(crop.title), crop.seconds]}
		3:
			var count := 2 if harvest_lore else 1
			_stock[kind] += count
			var reward := "%s ×%d" % [GameLocale.text(crop.title), count]
			if kind == "moonapple":
				_hardwood += 1
				reward += GameLocale.text(" and hardwood ×1")
			_ripe_at[bed] = 0
			_save()
			return {"copy": GameLocale.text("Harvested %s. Press G to replant.") % reward, "harvested": kind}
		_:
			return {"copy": bed_hint(bed)}


func has_sunroot() -> bool:
	return _stock.sunroot > 0


func take_sunroot() -> bool:
	if not has_sunroot():
		return false
	_stock.sunroot -= 1
	_save()
	return true


func sell_value() -> int:
	var total := _hardwood * HARDWOOD_PRICE
	for crop in _stock:
		total += int(_stock[crop]) * int(CROPS[crop].price)
	return total


func sell_produce() -> String:
	var value := sell_value()
	if value == 0:
		return GameLocale.text("Your produce basket is empty. Harvest a bed or orchard tree.")
	for crop in _stock:
		_stock[crop] = 0
	_hardwood = 0
	credit_gold(value)
	return GameLocale.text("Market sale earned %d gold. Balance %d gold.") % [value, gold]


func credit_gold(amount: int) -> void:
	if amount > 0:
		gold += amount
		_save()


func bond_level() -> int:
	return _bond[_companion]


func feed_hint() -> String:
	if bond_level() == BOND_MAX:
		return GameLocale.text("G  Greet %s  ·  Bond %d/%d") % [GameLocale.text(companion_title()), BOND_MAX, BOND_MAX]
	return GameLocale.text("G  Feed %s  ·  1 produce  ·  −8%% riding light use per bond") % GameLocale.text(companion_title())


func feed_companion() -> String:
	if bond_level() == BOND_MAX:
		return GameLocale.text("%s comes over to greet you. The bond is fully grown.") % GameLocale.text(companion_title())
	for crop in ["sunroot", "moonapple"]:
		if int(_stock[crop]) > 0:
			_stock[crop] -= 1
			_bond[_companion] += 1
			_save()
			return GameLocale.text("%s ate a %s. Bond %d/%d with %d%% less riding light use.") % [
				GameLocale.text(companion_title()), GameLocale.text(CROPS[crop].title), bond_level(), BOND_MAX, bond_level() * 8
			]
	return GameLocale.text("%s trots over. Harvest a Sunroot or Moonapple to feed it.") % GameLocale.text(companion_title())


func repair_weapon() -> String:
	if durability == DURABILITY_MAX:
		return GameLocale.text("Your weapon is already at full durability.")
	if gold < REPAIR_COST:
		return GameLocale.text("Repair costs %d gold. You have %d.") % [REPAIR_COST, gold]
	gold -= REPAIR_COST
	durability = DURABILITY_MAX
	_save()
	return GameLocale.text("Repaired weapon to %d/%d durability for %d gold.") % [durability, DURABILITY_MAX, REPAIR_COST]


func upgrade_cost() -> int:
	return 12 + 4 * weapon_level


func upgrade_weapon() -> String:
	if weapon_level == LEVEL_MAX:
		return GameLocale.text("Your weapon has reached level %d.") % LEVEL_MAX
	var cost := upgrade_cost()
	if gold < cost:
		return GameLocale.text("The next weapon level costs %d gold. You have %d.") % [cost, gold]
	gold -= cost
	weapon_level += 1
	durability = DURABILITY_MAX
	_save()
	return GameLocale.text("Weapon upgraded to level %d. Hits deal %d damage and durability is full.") % [weapon_level, weapon_damage()]


func buy_trailcraft() -> String:
	if trailcraft:
		return GameLocale.text("Trailcraft is already learned. Walking consumes 15% less light.")
	if gold < STRIDE_COST:
		return GameLocale.text("Trailcraft costs %d gold. You have %d.") % [STRIDE_COST, gold]
	gold -= STRIDE_COST
	trailcraft = true
	_save()
	return GameLocale.text("Learned Trailcraft. Walking consumes 15% less light.")


func buy_harvest_lore() -> String:
	if harvest_lore:
		return GameLocale.text("Harvest Lore is already learned. Each harvest yields one extra food.")
	if gold < LORE_COST:
		return GameLocale.text("Harvest Lore costs %d gold. You have %d.") % [LORE_COST, gold]
	gold -= LORE_COST
	harvest_lore = true
	_save()
	return GameLocale.text("Learned Harvest Lore. Each harvest yields one extra food.")


func weapon_damage() -> int:
	return weapon_level if durability > 0 else 1


func wear_weapon() -> void:
	if durability > 0:
		durability -= 1
		_save()


func movement_factor() -> float:
	return 0.85 if trailcraft else 1.0


func riding_factor() -> float:
	return 1.0 - 0.08 * bond_level()


func summary() -> String:
	var status := GameLocale.text("%d gold  ·  %d roots  ·  %d apples  ·  %d hardwood  ·  Weapon L%d %d/%d") % [
		gold, _stock.sunroot, _stock.moonapple, _hardwood, weapon_level, durability, DURABILITY_MAX
	]
	if not _allow_write or _save_failed:
		return GameLocale.text("Economy save unavailable  ·  %d gold  ·  Weapon L%d") % [gold, weapon_level]
	return status


func _save() -> void:
	if not _allow_write:
		return
	var data := ConfigFile.new()
	data.set_value("format", "version", SAVE_VERSION)
	data.set_value("wallet", "gold", gold)
	data.set_value("weapon", "durability", durability)
	data.set_value("weapon", "level", weapon_level)
	data.set_value("skills", "trailcraft", trailcraft)
	data.set_value("skills", "harvest_lore", harvest_lore)
	data.set_value("produce", "hardwood", _hardwood)
	for companion in _bond:
		data.set_value("animals", companion, _bond[companion])
	for crop in _stock:
		data.set_value("produce", crop, _stock[crop])
	for bed in _ripe_at.size():
		data.set_value("beds", str(bed), _ripe_at[bed])
	var temporary := _path + ".tmp"
	var result := data.save(temporary)
	if result == OK:
		result = DirAccess.rename_absolute(temporary, _path)
	_save_failed = result != OK


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _saved_int(data: ConfigFile, section: String, key: String, fallback: int, limit := 2147483647) -> int:
	var value = data.get_value(section, key, fallback)
	return clampi(value, 0, limit) if value is int else fallback
