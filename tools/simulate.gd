extends SceneTree
## Headless AI-vs-AI match simulator, using the game's own BattleAI.
##   Godot_console.exe --headless --path . -s tools/simulate.gd -- <out_dir> [balance|ai|ai20] [map seed]
## Each match gets its own generated map, cycling through the biomes; map seed 0 = classic map.
##
## balance (default): tactical AI on both sides, one match per pairing of the five Commanders
##                    (10 matches; each Commander plays twice as Azure and twice as Crimson).
## ai:                tactical AI vs greedy AI with the same Commander on both sides, so the AI is
##                    the only difference. 10 matches: each Commander twice, tactical on each side once.
## ai20:              tactical vs greedy over every Commander pairing, tactical on each side (20 matches).
## Writes match<N>.json (stats) and match<N>_log.txt (battle log) per match to <out_dir>.

## Every pairing of the four Commanders on offer, each side once (12 matches per run).
const PAIRINGS := [["barbarian", "bard"], ["bard", "barbarian"], ["warlock", "barbarian"], ["barbarian", "warlock"],
	["monk", "barbarian"], ["barbarian", "monk"], ["bard", "warlock"], ["warlock", "bard"],
	["bard", "monk"], ["monk", "bard"], ["monk", "warlock"], ["warlock", "monk"]]
const COMMANDERS := ["barbarian", "bard", "warlock", "monk"]
const MAX_ROUNDS := 30

var b: Node
var out_dir := ""
var map_seed := 1
var stats := {}
var match_info := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://"
	var mode: String = args[1] if args.size() > 1 else "balance"
	map_seed = int(args[2]) if args.size() > 2 else 1
	Engine.time_scale = 60.0
	BattleGrid.visuals = false
	var matches := []
	if mode == "ai":
		for i in 8:
			var a: String = COMMANDERS[i % 4]
			matches.append({"azure": a, "crimson": a,
				"levels": ["tactical", "greedy"] if i < 4 else ["greedy", "tactical"]})
	elif mode == "ai20":
		# Every Commander pairing, with the tactical AI on each side once.
		for p in PAIRINGS:
			matches.append({"azure": p[0], "crimson": p[1], "levels": ["tactical", "greedy"]})
			matches.append({"azure": p[0], "crimson": p[1], "levels": ["greedy", "tactical"]})
	else:
		for p in PAIRINGS:
			matches.append({"azure": p[0], "crimson": p[1], "levels": ["tactical", "tactical"]})
	for i in matches.size():
		await _play(i, matches[i])
	quit()


func _play(index: int, m: Dictionary) -> void:
	stats = {}
	match_info = {"match": index + 1, "azure": m["azure"], "crimson": m["crimson"], "levels": m["levels"],
		"holds": [0, 0], "activations": [0, 0], "leftover_mp": [], "leftover_ap": []}
	b = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(b)
	await process_frame
	b.round_ended.connect(func(_r: int, mp_left: Array[int], ap_left: Array[int]):
		match_info["leftover_mp"].append(mp_left)
		match_info["leftover_ap"].append(ap_left))
	b.ability_used.connect(_record)
	var ais := [BattleAI.new(b, m["levels"][0]), BattleAI.new(b, m["levels"][1])]
	# Ablation testing: AI_DISABLE=threat,act_first turns those tactical behaviours off.
	for f in OS.get_environment("AI_DISABLE").split(",", false):
		for ai: BattleAI in ais:
			ai.features[f] = false
	if map_seed > 0:
		var biomes := MapGen.BIOMES.keys()
		var biome: String = biomes[(index + map_seed) % biomes.size()]
		b.set_map(MapGen.build(biome, map_seed * 100 + index))
	match_info["map"] = b.map_title()
	b.start_battle(m["azure"], m["crimson"])
	while b.state != b.State.GAME_OVER and b.round_num <= MAX_ROUNDS:
		var t: int = b.team
		var res: Dictionary = await ais[t].take_activation()
		_stat(res["unit"])["activations"] += 1
		match_info["activations"][t] += 1
		if res["held"]:
			_stat(res["unit"])["holds"] += 1
			match_info["holds"][t] += 1

	var winner := -1
	for t in 2:
		if b._troop_count(t) > 0 and b._troop_count(1 - t) == 0:
			winner = t
	var labels := ["Azure (%s, %s)" % [m["azure"], m["levels"][0]], "Crimson (%s, %s)" % [m["crimson"], m["levels"][1]]]
	match_info["winner"] = labels[winner] if winner >= 0 else "draw"
	match_info["winner_side"] = winner
	match_info["rounds"] = b.round_num
	var survivors := []
	for u: Unit in b.units:
		survivors.append("%s %s %d/%d" % ["Azure" if u.team == 0 else "Crimson", u.type_id, u.hp, u.max_hp])
	match_info["survivors"] = survivors
	match_info["units"] = stats
	var f := FileAccess.open(out_dir + "/match%d.json" % (index + 1), FileAccess.WRITE)
	f.store_string(JSON.stringify(match_info, "  "))
	f.close()
	var lf := FileAccess.open(out_dir + "/match%d_log.txt" % (index + 1), FileAccess.WRITE)
	lf.store_string(b.hud._log.get_parsed_text())
	lf.close()
	print("Match %d: %s vs %s -> %s in %d rounds" % [index + 1, labels[0], labels[1], match_info["winner"], b.round_num])
	b.queue_free()
	await process_frame


func _stat(type_id: String) -> Dictionary:
	if not stats.has(type_id):
		stats[type_id] = {"damage": 0, "friendly_fire": 0, "healing": 0, "kills": 0, "uses": {},
			"ap_spent": 0, "activations": 0, "holds": 0}
	return stats[type_id]


func _record(u: Unit, id: String, before: Dictionary) -> void:
	var s := _stat(u.type_id)
	s["uses"][id] = s["uses"].get(id, 0) + 1
	s["ap_spent"] += Catalog.ABILITIES[id]["cost"]
	for o in before:
		var prev: Array = before[o]
		var alive: bool = is_instance_valid(o) and o in b.units
		var now_pool: int = (o.hp + o.shield) if alive else 0
		var now_hp: int = o.hp if alive else 0
		if prev[2] != u.team:
			s["damage"] += maxi(0, prev[0] - now_pool)
			if not alive:
				s["kills"] += 1
		else:
			if alive and now_hp > prev[1]:
				s["healing"] += now_hp - prev[1]
			if not Catalog.ABILITIES[id].has("heal"):
				s["friendly_fire"] += maxi(0, prev[0] - now_pool)
