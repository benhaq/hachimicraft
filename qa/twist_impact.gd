extends Node

var checks := 0
var failures := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
	print(("PASS " if value else "FAIL ") + label)


func _ready() -> void:
	var rules = load("res://region_rules.gd").new()
	var atlas = load("res://atlas.gd")
	var lamps: Array[Vector3] = [Vector3(1, 0, 0)]
	var clear: Array[Vector3] = []

	rules.reset("vale")
	check(rules.shrine_reward() == 20.0, "vale: awakening a shrine restores 20 light (baseline 0)")
	check(atlas.twist("vale").name == "Shrine tithe", "vale: twist is named in the atlas")

	rules.reset("gorge")
	rules.advance(0.016, Vector3.ZERO, clear, false)
	check(rules.travel_cost() == 0.0, "gorge: airborne travel costs 0 light (baseline 1.0)")
	rules.advance(0.016, Vector3.ZERO, clear, true)
	check(rules.travel_cost() == 1.0, "gorge: grounded travel returns to full cost")

	rules.reset("ember")
	var ember_yield := 0.0
	for index in 4:
		ember_yield = rules.mine_natural("stone")
		if index < 3:
			check(ember_yield == 0.0, "ember: mine %d pays no bonus" % (index + 1))
	check(ember_yield == 12.0, "ember: 4th mined block rekindles 12 light")

	rules.reset("glass")
	rules.advance(0.016, Vector3.ZERO, lamps, true)
	check(rules.recharge(1.0, 40.0) == 43.0, "glass: one second near a lantern restores 3 light (baseline 0)")
	check(rules.recharge(30.0, 40.0) == 65.0, "glass: the mirror pool caps at 65 light")
	rules.advance(0.016, Vector3(9, 0, 0), lamps, true)
	check(rules.recharge(1.0, 40.0) == 40.0, "glass: away from a lantern there is no recharge")

	rules.reset("orchard")
	check(rules.mine_natural("wood") == 6.0, "orchard: chopping wood returns 6 light (baseline 0)")
	check(rules.mine_natural("stone") == 0.0, "orchard: stone does not feed the orchard")

	rules.reset("reed")
	rules.cast(true)
	check(rules.speed() == 1.35, "reed: a cast sets 1.35x tailwind (baseline 1.0)")
	rules.advance(6.1, Vector3.ZERO, clear, true)
	check(rules.speed() == 1.0, "reed: tailwind expires after six seconds")

	rules.reset("frost")
	rules.advance(0.016, Vector3.ZERO, lamps, true)
	check(rules.travel_cost() == 0.0, "frost: travel near a lantern costs 0 (baseline 1.0)")
	rules.advance(0.016, Vector3(9, 0, 0), lamps, true)
	check(rules.travel_cost() == 1.0, "frost: travel away from shelter returns to full cost")

	rules.reset("bell")
	rules.cast(false)
	check(rules.prevents_siphon(), "bell: a placed lantern wards siphons (baseline false)")
	rules.advance(12.1, Vector3.ZERO, clear, true)
	check(not rules.prevents_siphon(), "bell: the ward expires after twelve seconds")

	rules.reset("kiln")
	for index in 3:
		rules.mine_natural("stone")
	check(rules.placement_cost(8.0) == 0.0, "kiln: three mined blocks fund one free lantern (baseline 8)")
	check(rules.placement_cost(8.0) == 8.0, "kiln: the free placement is consumed once")

	rules.reset("caravan")
	check(rules.placement_cost(8.0) == 4.0, "caravan: lantern placement costs half (baseline 8)")

	check(not str(atlas.twist("tide").detail).is_empty() and not str(atlas.twist("star").detail).is_empty(),
		"tide and star: objective twists are declared in the atlas")
	check(atlas.twist("tide").name == "Ebb crossing", "tide: twist is named Ebb crossing")
	check(atlas.twist("star").name == "Still scope", "star: twist is named Still scope")

	TranslationServer.set_locale("vi")
	check(GameLocale.text("TWIST") == "NÉT RIÊNG", "vi: twist label is localized")
	check(GameLocale.text("MISSION GUIDE") == "HƯỚNG DẪN NHIỆM VỤ", "vi: mission-guide label is localized")
	check(GameLocale.text("GUIDE") == "CHÚ DẪN" and GameLocale.text("Camp") == "Trại"
		and GameLocale.text("Objective") == "Mục tiêu" and GameLocale.text("Crossing") == "Lối qua",
		"vi: mission-guide legend is localized")
	check(GameLocale.text("Loading the valley  %d%%") == "Đang tải thung lũng  %d%%"
		and GameLocale.text("Click or press any key to enter") == "Nhấp hoặc nhấn phím để vào",
		"vi: loading screen is localized")
	for map_id in atlas.ids():
		var twist: Dictionary = atlas.twist(map_id)
		check(GameLocale.text(twist.name) != twist.name, "vi: twist name for %s is localized" % map_id)
		check(GameLocale.text(twist.detail) != twist.detail, "vi: twist detail for %s is localized" % map_id)
	TranslationServer.set_locale("en")

	print("%d twist impact checks" % checks)
	print("TWIST IMPACT " + ("PASSED" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(0 if failures == 0 else 1)
