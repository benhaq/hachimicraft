extends RefCounted

const LOCATIONS := {
	"vale": {
		"name": "Shrine Vale",
		"story": "The shrine lamps have gone dark, and Iona’s garden is the last patch of life. Restore the old pilgrimage with the keeper before the Hollow Warden claims the vale.",
		"ending": "The Vale Rekindled",
		"ordered": true, "night": false, "color": Color("#c6d991"),
	},
	"gorge": {
		"name": "Stagfall Gorge",
		"story": "The bridgewrights left a wind lift above the ravine. Survey the crossing, take the lift through the wind gates, and reopen the air route.",
		"ending": "The Gorge Rekindled",
		"ordered": false, "night": true, "color": Color("#accae8"),
	},
	"ember": {
		"name": "Ember Stair",
		"story": "A landslide buried the firewatch stair. The watch’s surviving blazestones can still guide the highland caravans if someone climbs the switchbacks to relight them.",
		"ending": "The Firewatch Returns",
		"ordered": true, "night": false, "color": Color("#ef9b6c"),
	},
	"glass": {
		"name": "Glasswater Basin",
		"story": "The basin’s mirrors once cast a path across the clouds. When a reflection vanished, both the lake and its keepers went quiet. Follow the mirrored rim to recover the reflection.",
		"ending": "The Basin Reflects Again",
		"ordered": false, "night": true, "color": Color("#88d9dc"),
	},
	"orchard": {
		"name": "Lantern Orchard",
		"story": "The orchard’s lamps grew on living branches. The last rootstock is wilting. Help the keeper prepare a graft and bring the dark orchard back into bloom.",
		"ending": "The Orchard Takes Root",
		"ordered": false, "night": false, "color": Color("#e4a5bc"),
	},
	"reed": {
		"name": "Reedwind Causeway",
		"story": "Bridgewrights used wind vanes to mark safe crossings along the narrow causeway. Their messages broke apart in a gale. Follow the reed sails and restore the signal.",
		"ending": "The Wind Signal Restored",
		"ordered": true, "night": false, "color": Color("#bdd89a"),
	},
	"tide": {
		"name": "Tidemark Reach",
		"story": "The cloud tide rolls over a chain of abandoned pilot stations. Without a warning light, the mail crews cannot round the headland. Sound the coast again.",
		"ending": "A Light for the Mail Crews",
		"ordered": false, "night": true, "color": Color("#83b2e4"),
	},
	"frost": {
		"name": "Frostglass Shelf",
		"story": "A whiteout stranded the ice cutters on a shelf above the clouds. Their chiseled markers can still lead them home. Reopen the trail before the next storm.",
		"ending": "The Whiteout Breaks",
		"ordered": true, "night": false, "color": Color("#cbebfa"),
	},
	"bell": {
		"name": "Bellmaker’s Hollow",
		"story": "The bellmaker struck a warning so powerful it shattered the warning bells. Three pieces of the old bronze still answer one another across the hollow.",
		"ending": "The Hollow Rings",
		"ordered": false, "night": true, "color": Color("#dcb0e6"),
	},
	"kiln": {
		"name": "Cobalt Kilns",
		"story": "The potters are down to one workable kiln. Recover the firing notes and rebuild the broken flue before the last fire goes cold.",
		"ending": "The Last Kiln Burns Blue",
		"ordered": true, "night": true, "color": Color("#9b9cf7"),
	},
	"caravan": {
		"name": "Cloudcaravan Steps",
		"story": "A stranded courier is waiting for the market road to reopen. Give the wagon an escort and bring its load safely to the trading post.",
		"ending": "The Market Reopens",
		"ordered": false, "night": false, "color": Color("#e8c788"),
	},
	"star": {
		"name": "Starfall Crown",
		"story": "The Crown’s observatory lost its star chart. Reopen the approach and use the scope to plot a constellation above the ruins.",
		"ending": "The Star in the Crown",
		"ordered": true, "night": true, "color": Color("#e1afe4"),
	},
}

const VICTORIES := {
	"vale": {
		"title": "Crystal pilgrimage",
		"brief": "Awaken three golden shrines, mine their mooncrystals, then defeat the Warden.",
		"ending": "You defeated the Warden and fulfilled the keeper’s contract.",
	},
	"gorge": {
		"title": "Windgate flight",
		"brief": "Ride the wind lift and steer through the aerial gates above the ravine.",
		"ending": "You cleared the wind gates and reopened the air route.",
	},
	"ember": {
		"title": "Firewatch forge",
		"brief": "Mine fuel and balance the forge’s heat until the firewatch beacon is forged.",
		"ending": "Your forge brought the firewatch beacon back to life.",
	},
	"glass": {
		"title": "Mirror circuit",
		"brief": "Rotate the mirrors to carry a beam from the source into the final receiver.",
		"ending": "You joined the mirror circuit and returned light to the basin.",
	},
	"orchard": {
		"title": "Living graft",
		"brief": "Plant the keeper’s graft and tend it until the orchard bears light again.",
		"ending": "Your graft took root and the orchard lit up again.",
	},
	"reed": {
		"title": "Tailwind dispatch",
		"brief": "Carry a dispatch through a marked lane and reach the receiver before time runs out.",
		"ending": "You reached the receiver and restored the wind signal.",
	},
	"tide": {
		"title": "Ebb passage",
		"brief": "Read the tide, cross each floodway during the ebb, and reach the pilot beacon.",
		"ending": "You crossed the floodways and reached the pilot beacon.",
	},
	"frost": {
		"title": "Whiteout crossing",
		"brief": "Manage exposure between shelters and reach the rescue beacon through the whiteout.",
		"ending": "Your lantern guided the ice cutters home through the whiteout.",
	},
	"bell": {
		"title": "Bell memory",
		"brief": "Listen and watch, then repeat the bells’ sequence in the right order.",
		"ending": "You remembered the bellmaker’s signal and rang it across the hollow.",
	},
	"kiln": {
		"title": "Voxel flue",
		"brief": "Place voxel blocks on the blueprint to rebuild and validate the kiln flue.",
		"ending": "You rebuilt the flue and fired the last kiln.",
	},
	"caravan": {
		"title": "Wagon escort",
		"brief": "Stay with the wagon, light its stalled crossing, and escort it to the market.",
		"ending": "You escorted the wagon and the trading post reopened.",
	},
	"star": {
		"title": "Star chart",
		"brief": "Aim the observatory scope at its stars and hold alignment to draw the constellation.",
		"ending": "You charted the constellation and restored the observatory.",
	},
}

const TWISTS := {
	"vale": {"name": "Shrine tithe", "detail": "Awaken a shrine to restore 20 light."},
	"gorge": {"name": "Updraft", "detail": "Travel while airborne spends no light."},
	"ember": {"name": "Forge hunger", "detail": "Every 4th mined block rekindles 12 light."},
	"glass": {"name": "Mirror pool", "detail": "Near a lantern, light recharges to 65."},
	"orchard": {"name": "Living wood", "detail": "Wood and leaves return 6 light each."},
	"reed": {"name": "Tailwind", "detail": "A cast grants six seconds of 1.35× speed."},
	"tide": {"name": "Ebb crossing", "detail": "Floodways are safe only during the ebb."},
	"frost": {"name": "Shelter light", "detail": "Travel near a lantern is free."},
	"bell": {"name": "Bell ward", "detail": "A lantern repels siphons for 12 seconds."},
	"kiln": {"name": "Free fire", "detail": "Every 3rd mined block grants a free lantern."},
	"caravan": {"name": "Light load", "detail": "Lantern placement costs half."},
	"star": {"name": "Still scope", "detail": "Aiming the scope replaces walking."},
}

static func ids() -> Array[String]:
	var result: Array[String] = []
	result.assign(LOCATIONS.keys())
	return result


static func entry(id: String) -> Dictionary:
	return LOCATIONS.get(id, LOCATIONS.vale)


static func victory(id: String) -> Dictionary:
	return VICTORIES.get(id, VICTORIES.vale)


static func twist(id: String) -> Dictionary:
	return TWISTS.get(id, TWISTS.vale)
