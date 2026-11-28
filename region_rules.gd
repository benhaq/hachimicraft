extends RefCounted

const NOTES := {
	"vale": "Awakening a shrine restores 20 light.",
	"gorge": "Travel while airborne spends no light.",
	"ember": "Mine four natural blocks to rekindle 12 light.",
	"glass": "Stand near a placed lantern to recharge up to 65 light.",
	"orchard": "Cut wood or leaves to recover 6 light per block.",
	"reed": "Cast a bridge or place a lantern for six seconds of tailwind.",
	"tide": "Wait beside a buoy when the floodwaters cover the crossing.",
	"frost": "Travel near a placed lantern to cross the frost without burning light.",
	"bell": "Placing a lantern rings a ward that repels moth siphons for 12 seconds.",
	"kiln": "Mining three natural blocks fires a free lantern placement.",
	"caravan": "Lantern placement costs half.",
	"star": "Hold a star in the scope to chart the constellation.",
}

var id := "vale"
var _buff_left := 0.0
var _mined := 0
var _kiln_charges := 0
var _near_lamp := false
var _airborne := false

static func description(map_id: String) -> String:
	return NOTES.get(map_id, "")

func reset(map_id: String) -> void:
	id = map_id
	_buff_left = 0
	_mined = 0
	_kiln_charges = 0
	_near_lamp = false
	_airborne = false

func advance(delta: float, position: Vector3, lamps: Array[Vector3], grounded := true) -> void:
	_buff_left = maxf(0, _buff_left - delta)
	_airborne = not grounded
	_near_lamp = false
	if id in ["glass", "frost"]:
		for lamp in lamps:
			if lamp.distance_squared_to(position) <= 16:
				_near_lamp = true
				break

func travel_cost() -> float:
	if id == "gorge" and _airborne:
		return 0.0
	if id == "frost" and _near_lamp:
		return 0.0
	return 1.0


func shrine_reward() -> float:
	return 20.0 if id == "vale" else 0.0

func speed() -> float:
	return 1.35 if id == "reed" and _buff_left > 0 else 1.0

func recharge(delta: float, light: float) -> float:
	return minf(65.0, light + delta * 3.0) if id == "glass" and _near_lamp and light < 65.0 else light

func prevents_siphon() -> bool:
	return id == "bell" and _buff_left > 0

func mine_natural(kind: String) -> float:
	_mined += 1
	if id == "kiln" and _mined % 3 == 0:
		_kiln_charges += 1
	if id == "ember" and _mined % 4 == 0:
		return 12.0
	if id == "orchard" and kind in ["wood", "cherry", "amber", "teal"]:
		return 6.0
	return 0.0

func placement_cost(base: float) -> float:
	if id == "kiln" and _kiln_charges > 0:
		_kiln_charges -= 1
		return 0
	return base * 0.5 if id == "caravan" else base

func cast(bridge: bool) -> void:
	if id == "reed":
		_buff_left = 6
	elif id == "bell" and not bridge:
		_buff_left = 12

func travel_hint() -> String:
	if id == "gorge" and _airborne:
		return GameLocale.text("Updraft · airborne travel is free")
	if id == "reed" and _buff_left > 0:
		return GameLocale.text("Tailwind · %ds") % ceili(_buff_left)
	if id == "bell" and _buff_left > 0:
		return GameLocale.text("Bell ward · %ds") % ceili(_buff_left)
	if id == "kiln" and _kiln_charges > 0:
		return GameLocale.text("Fired lanterns · %d free placements") % _kiln_charges
	if id == "glass" and _near_lamp:
		return GameLocale.text("Mirror light · recharge to 65%")
	return ""
