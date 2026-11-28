extends RefCounted

const SAVE_VERSION := 1
const SAVE_PATH := "user://expedition_progress.cfg"
const DISTANCE_SAVE_INTERVAL := 20.0
const DEFAULT_COMPANION := "moonstag"

const CHALLENGES := [
	{"id": "first_mine", "title": "First Hew", "text": "Mine one ordinary block.", "event": "mine", "goal": 1, "reward": "trailwick"},
	{"id": "quarry", "title": "Quarry Hand", "text": "Mine 30 ordinary blocks.", "event": "mine", "goal": 30, "reward": "quarry_satchel"},
	{"id": "waylights", "title": "Waylight Keeper", "text": "Place eight lantern blocks.", "event": "place", "goal": 8, "reward": "lamplighter"},
	{"id": "first_crystal", "title": "Moon Shard", "text": "Recover your first mooncrystal.", "event": "crystal", "goal": 1, "reward": "shardcup"},
	{"id": "hare", "title": "Three for the Sky", "text": "Recover three mooncrystals across expeditions.", "event": "crystal", "goal": 3, "reward": "cloud_hare"},
	{"id": "crystal_keeper", "title": "Moonstone Collector", "text": "Recover 15 mooncrystals across expeditions.", "event": "crystal", "goal": 15, "reward": "deepcup"},
	{"id": "first_crossing", "title": "Across the Dark", "text": "Awaken a moonbridge with your spell.", "event": "cast", "goal": 1, "reward": "bridgeglass"},
	{"id": "bridgewright", "title": "Bridgewright", "text": "Awaken six moonbridges across expeditions.", "event": "cast", "goal": 6, "reward": "stonepurse"},
	{"id": "first_ride", "title": "Saddle Up", "text": "Mount a summoned companion.", "event": "mount", "goal": 1, "reward": "saddleleaf"},
	{"id": "saddle_distance", "title": "Long Reins", "text": "Travel 75 blocks on a companion.", "event": "riding_distance", "goal": 75, "reward": "windrein"},
	{"id": "expedition_distance", "title": "Valley Rambler", "text": "Travel 250 blocks across expeditions.", "event": "distance", "goal": 250, "reward": "wayfarer"},
	{"id": "lure", "title": "Mothlight", "text": "Draw a gloamling to a placed lantern.", "event": "lure", "goal": 1, "reward": "mothveil"},
	{"id": "vale_complete", "title": "Keeper of the Shrine", "text": "Complete an expedition in Shrine Vale.", "event": "win.vale", "goal": 1, "reward": "sunseal"},
	{"id": "gorge_complete", "title": "Across Stagfall", "text": "Complete an expedition in Stagfall Gorge.", "event": "win.gorge", "goal": 1, "reward": "gloamward"},
]

const REWARDS := [
	{"id": "moonstag", "title": "Moonstag", "text": "Faster riding and a higher jump. Press F to call and E to ride.", "kind": "companion"},
	{"id": "cloud_hare", "title": "Cloud Hare", "text": "While riding, tap Space again midair for a second leap.", "kind": "companion"},
	{"id": "trailwick", "title": "Trailwick", "text": "Movement uses 25% less lantern light.", "kind": "charm"},
	{"id": "bridgeglass", "title": "Bridgeglass", "text": "Casting a moonbridge costs 5 light instead of 8.", "kind": "charm"},
	{"id": "quarry_satchel", "title": "Quarry Satchel", "text": "Start each expedition with 6 more lantern blocks.", "kind": "charm"},
	{"id": "lamplighter", "title": "Lamplighter", "text": "Placing a lantern costs 5 light instead of 8.", "kind": "charm"},
	{"id": "shardcup", "title": "Shardcup", "text": "Each mooncrystal restores 8 more light.", "kind": "charm"},
	{"id": "deepcup", "title": "Deepcup", "text": "Each mooncrystal restores 16 more light.", "kind": "charm"},
	{"id": "stonepurse", "title": "Stonepurse", "text": "Gain 3 lantern blocks when you awaken a moonbridge.", "kind": "charm"},
	{"id": "saddleleaf", "title": "Saddleleaf", "text": "Riding uses 25% less lantern light.", "kind": "charm"},
	{"id": "windrein", "title": "Windrein", "text": "Riding uses 45% less lantern light.", "kind": "charm"},
	{"id": "wayfarer", "title": "Wayfarer", "text": "Movement uses 35% less lantern light.", "kind": "charm"},
	{"id": "mothveil", "title": "Mothveil", "text": "Gloamlings steal half as much light.", "kind": "charm"},
	{"id": "sunseal", "title": "Sunseal", "text": "Shrines charge twice as fast.", "kind": "charm"},
	{"id": "gloamward", "title": "Gloamward", "text": "Negate the first gloamling attack each expedition.", "kind": "charm"},
]

var _path: String
var _counters: Dictionary[String, float] = {}
var _unlocked: Dictionary[String, bool] = {DEFAULT_COMPANION: true}
var _companion := DEFAULT_COMPANION
var _charm := ""
var _dirty := false
var _allow_write := true
var _unsaved_distance := 0.0


func _init(path: String = SAVE_PATH) -> void:
	_path = path


func load_progress() -> Error:
	var save := ConfigFile.new()
	var result := save.load(_path)
	if result == ERR_FILE_NOT_FOUND:
		return OK
	if result != OK:
		_allow_write = false
		return result
	var version = save.get_value("format", "version", 0)
	if version != SAVE_VERSION:
		_allow_write = false
		return ERR_UNAVAILABLE
	_counters.clear()
	for challenge in CHALLENGES:
		var event: String = challenge.event
		var value = save.get_value("counters", event, 0.0)
		if (value is float or value is int) and is_finite(float(value)):
			_counters[event] = maxf(0.0, float(value))
	_unlocked = {DEFAULT_COMPANION: true}
	for reward in REWARDS:
		if save.get_value("unlocked", reward.id, false) == true:
			_unlocked[reward.id] = true
	_unlock_earned_rewards()
	var saved_companion = save.get_value("equipment", "companion", DEFAULT_COMPANION)
	var saved_charm = save.get_value("equipment", "charm", "")
	_companion = saved_companion if saved_companion is String and _can_equip(saved_companion, "companion") else DEFAULT_COMPANION
	_charm = saved_charm if saved_charm is String and _can_equip(saved_charm, "charm") else ""
	_dirty = false
	_unsaved_distance = 0.0
	return OK


func record(event: String, amount := 1.0, map_id := "") -> Array[String]:
	var key := "win." + map_id if event == "win" else event
	if not is_finite(amount) or amount <= 0.0:
		return []
	var max_goal := 0.0
	var before: float = _counters.get(key, 0.0)
	var milestone := false
	for challenge in CHALLENGES:
		if challenge.event == key:
			max_goal = maxf(max_goal, challenge.goal)
			milestone = milestone or (before < challenge.goal and before + amount >= challenge.goal)
	if before >= max_goal:
		return []
	_counters[key] = minf(max_goal, before + amount)
	_dirty = true
	var rewards := _unlock_earned_rewards()
	var travel := event == "distance" or event == "riding_distance"
	if event == "distance":
		_unsaved_distance += amount
	if not travel or milestone or _unsaved_distance >= DISTANCE_SAVE_INTERVAL:
		flush()
	return rewards


func challenge_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for challenge in CHALLENGES:
		var progress := minf(_counters.get(challenge.event, 0.0), challenge.goal)
		var reward := _reward(challenge.get("reward", ""))
		entries.append({
			"id": challenge.id, "title": challenge.title, "text": challenge.text,
			"progress": progress, "goal": challenge.goal, "complete": progress >= challenge.goal,
			"reward": reward.get("title", ""),
		})
	return entries


func reward_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for reward in REWARDS:
		var entry: Dictionary = reward.duplicate()
		entry.unlocked = _unlocked.has(reward.id)
		entry.equipped = reward.id == _companion or reward.id == _charm
		entries.append(entry)
	return entries


func equip(reward_id: String) -> bool:
	var reward := _reward(reward_id)
	if reward_id == "":
		_charm = ""
	elif not _unlocked.has(reward_id) or reward.is_empty():
		return false
	elif reward.kind == "companion":
		_companion = reward_id
	else:
		_charm = reward_id
	_dirty = true
	flush()
	return true


func active_charm() -> String:
	return _charm


func companion() -> String:
	return _companion


func flush() -> Error:
	if not _dirty:
		return OK
	if not _allow_write:
		return ERR_UNAVAILABLE
	var save := ConfigFile.new()
	save.set_value("format", "version", SAVE_VERSION)
	for event in _counters:
		save.set_value("counters", event, _counters[event])
	for reward in _unlocked:
		save.set_value("unlocked", reward, true)
	save.set_value("equipment", "companion", _companion)
	save.set_value("equipment", "charm", _charm)
	var temporary := _path + ".tmp"
	var result := save.save(temporary)
	if result == OK:
		result = DirAccess.rename_absolute(temporary, _path)
	if result == OK:
		_dirty = false
		_unsaved_distance = 0.0
	return result


func _reward(reward_id: String) -> Dictionary:
	for reward in REWARDS:
		if reward.id == reward_id:
			return reward
	return {}


func _can_equip(reward_id: String, kind: String) -> bool:
	return _unlocked.has(reward_id) and _reward(reward_id).get("kind") == kind


func _unlock_earned_rewards() -> Array[String]:
	var unlocked: Array[String] = []
	for challenge in CHALLENGES:
		var id: String = challenge.get("reward", "")
		if id != "" and not _unlocked.has(id) and _counters.get(challenge.event, 0.0) >= challenge.goal:
			_unlocked[id] = true
			unlocked.append(_reward(id).title)
	return unlocked
