extends RefCounted

# Routes are X/Z segment endpoints. Each crossing defines bank cells and its ravine footprint.
const VALE := {
	"spawn": Vector3(0.5, 4.04, 12.5),
	"bounds": Rect2i(-38, -39, 75, 68),
	"plaza": Rect2i(-5, -12, 11, 9),
	"warden": Vector2i(-11, 6),
	"warden_retry": Vector2i(-11, 11),
	"warden_routes": [Vector4(0, 12, -6, 11), Vector4(-6, 11, -11, 11), Vector4(-11, 11, -11, 6)],
	"crystals": [Vector3i(6, 4, -4), Vector3i(-9, 4, -15), Vector3i(14, 4, -23)],
	"routes": [
		Vector4(0, 21, 0, -12), Vector4(0, 5, 6, -4), Vector4(0, -8, -9, -15),
		Vector4(0, -10, 11, -17), Vector4(11, -22, 14, -23), Vector4(9, -3, 23, -3),
		Vector4(5, -13, 5, -23), Vector4(5, -23, 14, -23),
	],
	"islands": [
		Vector4(0, -2, 21, 24), Vector4(18, -26, 12, 9), Vector4(-27, -13, 8, 10),
		Vector4(27, -3, 8, 8), Vector4(-23, 18, 8, 7), Vector4(22, 20, 6, 5),
		Vector4(-13, -33, 6, 5),
	],
	"bridges": [[Vector2i(11, -17), Vector2i(11, -22), Rect2i(8, -21, 6, 4)]],
	"roosts": [[Vector2i(10, -24), Vector2i(11, -23), Vector2i(14, -22), Vector2i(15, -24)]],
	"grove": [
		Vector3i(-7, 0, 11), Vector3i(9, 1, 9), Vector3i(-10, 0, 3),
		Vector3i(8, 0, -10), Vector3i(-9, 2, -7), Vector3i(13, 2, -8),
		Vector3i(-16, 0, -9), Vector3i(-15, 2, -20), Vector3i(-4, 2, -18),
		Vector3i(3, 1, -20), Vector3i(17, 0, -29), Vector3i(22, 2, -25),
		Vector3i(28, 1, -5), Vector3i(-27, 2, -11), Vector3i(-29, 0, -16),
		Vector3i(-21, 1, 14), Vector3i(-24, 0, 20), Vector3i(21, 1, 19),
		Vector3i(-13, 2, -33), Vector3i(-13, 1, 17), Vector3i(14, 0, 9),
	],
}

const GORGE := {
	"spawn": Vector3(-13.5, 4.04, 17.5),
	"bounds": Rect2i(-38, -40, 78, 70),
	"plaza": Rect2i(-16, 11, 6, 8),
	"warden": Vector2i(-23, 5),
	"warden_retry": Vector2i(-23, 10),
	"warden_routes": [Vector4(-14, 10, -23, 10), Vector4(-23, 10, -23, 5)],
	"crystals": [],
	"landmark_sites": [Vector3i(-11, 4, 2), Vector3i(3, 4, -7), Vector3i(12, 4, -26)],
	"routes": [
		Vector4(-14, 20, -14, 5), Vector4(-14, 5, -11, 2), Vector4(-11, 2, -8, -4),
		Vector4(-8, -4, -6, -4), Vector4(-1, -4, 3, -7), Vector4(3, -7, 10, -15),
		Vector4(10, -21, 12, -26), Vector4(-11, 2, -7, 6), Vector4(-7, 6, 2, 6),
		Vector4(2, 6, 3, -7), Vector4(3, -7, 18, -10), Vector4(18, -10, 20, -15),
		Vector4(20, -15, 20, -24), Vector4(20, -24, 12, -26), Vector4(12, -26, 8, -31),
	],
	"islands": [
		Vector4(-17, 10, 13, 18), Vector4(4, -6, 12, 16), Vector4(20, -26, 14, 10),
		Vector4(20, -11, 6, 11), Vector4(-29, -16, 7, 8), Vector4(6, 16, 6, 7),
		Vector4(-6, -27, 6, 5),
	],
	"bridges": [
		[Vector2i(-6, -4), Vector2i(-1, -4), Rect2i(-5, -10, 4, 12)],
		[Vector2i(10, -15), Vector2i(10, -21), Rect2i(6, -20, 12, 5)],
	],
	"roosts": [
		[Vector2i(0, -4), Vector2i(2, -5), Vector2i(4, -6)],
		[Vector2i(9, -22), Vector2i(11, -23), Vector2i(12, -24)],
	],
	"grove": [
		Vector3i(-20, 2, 16), Vector3i(-8, 1, 15), Vector3i(-20, 1, 6), Vector3i(-16, 2, -3),
		Vector3i(-11, 0, -8), Vector3i(-13, 1, 9), Vector3i(-8, 2, 8), Vector3i(-2, 0, 8),
		Vector3i(5, 2, 4), Vector3i(7, 1, -2), Vector3i(6, 2, -11), Vector3i(15, 0, -13),
		Vector3i(23, 1, -14), Vector3i(22, 0, -20), Vector3i(15, 2, -28), Vector3i(25, 1, -26),
		Vector3i(33, 0, -30), Vector3i(7, 2, -28), Vector3i(-27, 2, -14), Vector3i(7, 0, 17),
	],
}


static func layout(id: String) -> Dictionary:
	match id:
		"gorge":
			return GORGE
		"ember":
			return _district(Vector2i(-10, 18), Vector2i(-24, 13), {
				"islands": [Vector4(-13, 15, 19, 12), Vector4(5, 5, 13, 9), Vector4(16, -4, 10, 11), Vector4(7, -25, 11, 9)],
				"paths": [[-10, 18, -10, 10, 2, 10, 2, 3, 16, 3, 16, -6, 6, -6, 6, -14], [6, -20, 7, -25]],
				"landmark_sites": [Vector3i(12, 4, 3), Vector3i(16, 4, -6), Vector3i(7, 4, -25)],
				"bridges": [[Vector2i(6, -14), Vector2i(6, -20), Rect2i(-3, -19, 18, 5)]],
				"roosts": [[Vector2i(11, 3), Vector2i(12, 4), Vector2i(13, 2)]],
				"scenes": [[Vector2i(8, 7), "stairs"], [Vector2i(11, -11), "beacons"]],
				"relief": Vector3(1.8, 0.17, 0.24),
			})
		"glass":
			return _district(Vector2i(0, 22), Vector2i(14, 21), {
				"islands": [Vector4(0, 17, 17, 9), Vector4(-19, -3, 7, 23), Vector4(19, -3, 7, 23), Vector4(0, -21, 25, 7), Vector4(1, -6, 8, 9)],
				"paths": [[0, 22, 0, 12, -18, 8, -18, -19, 0, -22, 18, -19, 18, 8, 0, 12], [-18, -6, -16, -6], [-8, -6, 0, -6]],
				"landmark_sites": [Vector3i(-18, 4, -15), Vector3i(18, 4, -15), Vector3i(0, 4, -6)],
				"bridges": [[Vector2i(-16, -6), Vector2i(-8, -6), Rect2i(-15, -11, 7, 11)]],
				"roosts": [[Vector2i(18, -10), Vector2i(18, -11), Vector2i(17, -11)]],
				"scenes": [[Vector2i(-14, 3), "mirrors"], [Vector2i(14, -13), "mirrors"], [Vector2i(1, -11), "rings"]],
				"relief": Vector3(0.5, 0.26, 0.15),
			})
		"orchard":
			return _district(Vector2i(0, 18), Vector2i(15, 18), {
				"islands": [Vector4(0, 14, 15, 12), Vector4(-13, -1, 12, 19), Vector4(13, -2, 12, 20), Vector4(0, -17, 10, 12)],
				"paths": [[0, 18, 0, -20], [0, 8, -12, 8, -12, -13, 0, -20, 12, -13, 12, 8, 0, 8], [-12, -1, 12, -1]],
				"landmark_sites": [Vector3i(-12, 4, -10), Vector3i(12, 4, -10), Vector3i(0, 4, -20)],
				"roosts": [[Vector2i(-12, -6), Vector2i(-13, -7), Vector2i(-11, -5)], [Vector2i(10, -13), Vector2i(11, -13)]],
				"scenes": [[Vector2i(-6, 3), "trellis"], [Vector2i(6, -7), "trellis"]],
				"grove": [
					Vector3i(-17, 0, 9), Vector3i(-16, 0, 4), Vector3i(-17, 1, -4), Vector3i(-17, 0, -10), Vector3i(-16, 1, -16),
					Vector3i(-6, 1, -6), Vector3i(-7, 0, -14), Vector3i(7, 0, 10), Vector3i(6, 1, 3), Vector3i(8, 0, -11),
					Vector3i(17, 0, -6), Vector3i(17, 1, -13), Vector3i(17, 0, -18), Vector3i(4, 0, -21), Vector3i(-5, 0, -23),
				],
				"relief": Vector3(0.7, 0.15, 0.17),
			})
		"reed":
			return _district(Vector2i(-20, 18), Vector2i(-33, 14), {
				"islands": [Vector4(-19, 15, 15, 9), Vector4(-7, 7, 8, 5), Vector4(12, 5, 8, 8), Vector4(19, -14, 10, 9), Vector4(29, -23, 8, 5)],
				"paths": [[-20, 18, -20, 8, -11, 7, 0, 7], [-11, 7, -10, 16, -4, 16], [6, 7, 15, 7, 15, -2], [15, -9, 15, -14, 22, -18, 28, -23]],
				"landmark_sites": [Vector3i(-14, 4, 7), Vector3i(15, 4, 4), Vector3i(22, 4, -18)],
				"bridges": [[Vector2i(0, 7), Vector2i(6, 7), Rect2i(1, 1, 5, 13)], [Vector2i(15, -2), Vector2i(15, -9), Rect2i(6, -8, 20, 6)]],
				"roosts": [[Vector2i(12, 7), Vector2i(13, 7), Vector2i(14, 7)]],
				"scenes": [[Vector2i(-7, 11), "sails"], [Vector2i(10, 4), "sails"], [Vector2i(19, -14), "trellis"]],
				"relief": Vector3(0.48, 0.19, 0.18),
			})
		"tide":
			return _district(Vector2i(12, 18), Vector2i(26, 15), {
				"islands": [Vector4(12, 16, 14, 10), Vector4(-10, 10, 17, 10), Vector4(-20, -2, 8, 16), Vector4(-11, -17, 13, 8), Vector4(15, -21, 9, 8)],
				"paths": [[12, 18, 12, 12, -20, 12, -20, -9, -10, -17, 2, -20], [9, -20, 16, -20, 18, -25], [-20, 3, -12, 3, -8, -1]],
				"landmark_sites": [Vector3i(-20, 4, 0), Vector3i(-10, 4, -17), Vector3i(18, 4, -25)],
				"bridges": [[Vector2i(2, -20), Vector2i(9, -20), Rect2i(3, -27, 6, 15)]],
				"roosts": [[Vector2i(-20, -5), Vector2i(-20, -6), Vector2i(-19, -7)]],
				"scenes": [[Vector2i(-13, 7), "beacons"], [Vector2i(-16, -4), "sails"], [Vector2i(19, -17), "rings"]],
				"relief": Vector3(1.0, 0.13, 0.32),
			})
		"frost":
			return _district(Vector2i(0, 20), Vector2i(-15, 17), {
				"islands": [Vector4(0, 15, 11, 12), Vector4(3, -7, 8, 20), Vector4(4, -29, 10, 8), Vector4(-16, -8, 10, 7), Vector4(18, -5, 7, 7)],
				"paths": [[0, 20, 0, 7, 5, 3, 5, -13, 0, -18, 0, -31], [5, -4, -15, -4, -20, -9], [5, -8, 18, -8]],
				"landmark_sites": [Vector3i(-20, 4, -9), Vector3i(18, 4, -8), Vector3i(0, 4, -31)],
				"roosts": [[Vector2i(5, -13), Vector2i(4, -14), Vector2i(3, -15)], [Vector2i(13, -8), Vector2i(14, -8)]],
				"scenes": [[Vector2i(9, 0), "spires"], [Vector2i(-4, -13), "spires"], [Vector2i(4, -28), "mirrors"]],
				"relief": Vector3(2.8, 0.22, 0.23),
			})
		"bell":
			return _district(Vector2i(-3, 18), Vector2i(12, 17), {
				"islands": [Vector4(-3, 14, 14, 12), Vector4(0, 0, 19, 15), Vector4(-21, -13, 9, 10), Vector4(0, -20, 10, 8), Vector4(23, -14, 9, 10)],
				"paths": [[-3, 18, -3, 6, 0, 0, 0, -22], [0, 0, -12, 0, -20, -13], [0, 0, 12, 0, 22, -14], [-10, -7, 12, -7]],
				"landmark_sites": [Vector3i(-20, 4, -13), Vector3i(0, 4, -22), Vector3i(22, 4, -14)],
				"roosts": [[Vector2i(-12, -1), Vector2i(-12, 0), Vector2i(-13, -2)], [Vector2i(10, 0), Vector2i(11, 0), Vector2i(12, -1)]],
				"scenes": [[Vector2i(-8, 5), "belfry"], [Vector2i(7, -4), "belfry"]],
				"relief": Vector3(2.2, 0.20, 0.18),
			})
		"kiln":
			return _district(Vector2i(16, 16), Vector2i(30, 14), {
				"islands": [Vector4(17, 12, 13, 13), Vector4(-1, 3, 11, 12), Vector4(4, -16, 10, 11), Vector4(-19, -21, 11, 8), Vector4(20, -26, 8, 7)],
				"paths": [[16, 16, 16, 6, -4, 6, -4, -6, 6, -6, 6, -23, 20, -26], [6, -17, 0, -17], [-7, -17, -19, -21]],
				"landmark_sites": [Vector3i(-4, 4, -6), Vector3i(-19, 4, -21), Vector3i(20, 4, -26)],
				"bridges": [[Vector2i(0, -17), Vector2i(-7, -17), Rect2i(-6, -24, 6, 12)]],
				"roosts": [[Vector2i(6, -10), Vector2i(6, -11), Vector2i(6, -12)]],
				"scenes": [[Vector2i(6, 2), "kilns"], [Vector2i(1, -11), "kilns"], [Vector2i(15, -23), "beacons"]],
				"relief": Vector3(1.65, 0.19, 0.24),
			})
		"caravan":
			return _district(Vector2i(-11, 21), Vector2i(-26, 18), {
				"islands": [Vector4(-11, 16, 15, 12), Vector4(4, 6, 14, 12), Vector4(21, 4, 13, 9), Vector4(22, -16, 11, 13), Vector4(-8, -16, 12, 9)],
				"paths": [[-11, 21, -11, 11, 0, 6, 13, 6, 24, 0, 24, -19], [0, 6, 0, -14, -10, -19], [24, -13, 14, -13, 6, -8, 0, -8]],
				"landmark_sites": [Vector3i(24, 4, 0), Vector3i(24, 4, -19), Vector3i(-10, 4, -19)],
				"roosts": [[Vector2i(24, -7), Vector2i(24, -8), Vector2i(23, -9)], [Vector2i(0, -10), Vector2i(0, -11)]],
				"scenes": [[Vector2i(-4, 12), "market"], [Vector2i(9, 1), "market"], [Vector2i(19, -8), "sails"]],
				"relief": Vector3(0.9, 0.19, 0.16),
			})
		"star":
			return _district(Vector2i(0, 22), Vector2i(15, 20), {
				"islands": [Vector4(0, 17, 15, 12), Vector4(0, 1, 11, 11), Vector4(-22, -4, 11, 9), Vector4(21, -4, 11, 9), Vector4(0, -24, 10, 10)],
				"paths": [[0, 22, 0, -9], [0, 1, -16, 1, -22, -4], [0, 1, 16, 1, 22, -4], [0, -16, 0, -29], [-4, 7, -7, 4, -7, -2], [4, 7, 7, 4, 7, -2]],
				"landmark_sites": [Vector3i(-22, 4, -4), Vector3i(22, 4, -4), Vector3i(0, 4, -29)],
				"bridges": [[Vector2i(0, -9), Vector2i(0, -16), Rect2i(-8, -15, 17, 6)]],
				"roosts": [[Vector2i(12, 1), Vector2i(13, 1), Vector2i(14, 1)]],
				"scenes": [[Vector2i(0, -4), "rings"], [Vector2i(-18, -4), "spires"], [Vector2i(18, -4), "spires"], [Vector2i(4, -24), "rings"]],
				"relief": Vector3(3.1, 0.18, 0.25),
			})
	return VALE


static func _district(spawn: Vector2i, warden: Vector2i, layout_data: Dictionary) -> Dictionary:
	var routes: Array[Vector4] = []
	for path: Array in layout_data.paths:
		for i in range(0, path.size() - 2, 2):
			routes.append(Vector4(path[i], path[i + 1], path[i + 2], path[i + 3]))
	var side := signi(spawn.x - warden.x)
	var retry := warden + Vector2i(side * 5, 0)
	var approach := Vector2i(spawn.x, spawn.y - 2)
	var bridge_data: Array = layout_data.get("bridges", [])
	var roosts: Array = layout_data.get("roosts", []).duplicate()
	for crossing: Array in bridge_data:
		var far: Vector2i = crossing[1]
		var step := Vector2i(Vector2(far - crossing[0]).normalized())
		roosts.append([far + step * 4, far + step * 3, far + step * 5])
	return {
		"spawn": Vector3(spawn.x + 0.5, 4.04, spawn.y + 0.5),
		"keeper": Vector3(spawn.x - 0.5, 4.0, spawn.y - 2.5),
		"bounds": Rect2i(-43, -39, 87, 71),
		"plaza": Rect2i(spawn.x - 5, spawn.y - 8, 11, 15),
		"warden": warden,
		"warden_retry": retry,
		"warden_routes": [Vector4(approach.x, approach.y, retry.x, retry.y), Vector4(retry.x, retry.y, warden.x, warden.y)],
		"crystals": [],
		"landmark_sites": layout_data.landmark_sites,
		"routes": routes,
		"islands": layout_data.islands,
		"bridges": bridge_data,
		"roosts": roosts,
		"grove": layout_data.get("grove", []),
		"scenes": layout_data.scenes,
		"relief": layout_data.relief,
	}
