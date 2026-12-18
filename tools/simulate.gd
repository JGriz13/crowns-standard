extends SceneTree
## Headless AI-vs-AI match simulator for balance checks.
##   Godot_console.exe --headless --path . -s tools/simulate.gd -- <out_dir> [match ...]
## Both sides use the same greedy AI: each activation it scores every ready unit's options
## (where to move x which ability on which target) and plays the best one.
## Writes a log and a JSON stats file per match to <out_dir>.

## Every pairing of the five Commanders once (10 matches). Each Commander plays
## two matches as Azure (moves first in odd rounds) and two as Crimson.
const MATCHUPS := [["marshal", "archmage"], ["ember", "marshal"], ["marshal", "tactician"],
	["warden", "marshal"], ["archmage", "ember"], ["tactician", "archmage"], ["archmage", "warden"],
	["ember", "tactician"], ["warden", "ember"], ["tactician", "warden"]]
const MAX_ROUNDS := 30
const MP_WEIGHT := 0.15  # score cost of 1 MP (points are shared, so spending has a price)
const AP_WEIGHT := 0.4   # score cost of 1 AP
const ROLE := {"paladin": "melee", "wolf": "melee", "ranger": "ranged", "wizard": "caster",
	"druid": "caster", "cleric": "support"}
const VALUE := {"wizard": 1.3, "cleric": 1.3, "ranger": 1.1, "druid": 1.1, "paladin": 1.0, "wolf": 0.5}

var b: Node
var out_dir := ""
var stats := {}  # type_id -> {damage, friendly_fire, healing, kills, uses: {}, ap, deaths, activations, holds}
var match_info := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://"
	Engine.time_scale = 60.0
	var which: Array = range(MATCHUPS.size())
	if args.size() > 1:
		which = []
		for a in args.slice(1):
			which.append(int(a))
	for i in which:
		await _play(i, MATCHUPS[i])
	quit()


func _play(index: int, matchup: Array) -> void:
	stats = {}
	match_info = {"match": index + 1, "azure": matchup[0], "crimson": matchup[1], "holds": [0, 0],
		"activations": [0, 0], "leftover_mp": [], "leftover_ap": []}
	b = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(b)
	await process_frame
	b._on_archetype_chosen(matchup[0])
	b._on_archetype_chosen(matchup[1])
	b.round_ended.connect(func(_r: int, mp_left: Array[int], ap_left: Array[int]):
		match_info["leftover_mp"].append(mp_left)
		match_info["leftover_ap"].append(ap_left))
	while b.state != b.State.GAME_OVER and b.round_num <= MAX_ROUNDS:
		await _take_activation()
	var winner := -1
	for t in 2:
		if b._troop_count(t) > 0 and b._troop_count(1 - t) == 0:
			winner = t
	match_info["winner"] = ["Azure (%s)" % matchup[0], "Crimson (%s)" % matchup[1]][winner] if winner >= 0 else "draw"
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
	print("Match %d: %s vs %s -> %s in %d rounds" % [index + 1, matchup[0], matchup[1], match_info["winner"], b.round_num])
	b.queue_free()
	await process_frame


# --- Activation -----------------------------------------------------------

func _take_activation() -> void:
	var t: int = b.team
	var best := {}
	for u: Unit in b._ready_units(t):
		var p := _best_plan(u)
		if best.is_empty() or p["score"] > best["score"]:
			best = p
	var u: Unit = best["unit"]
	_stat(u)["activations"] += 1
	match_info["activations"][t] += 1
	var start_round: int = b.round_num
	b._select(u)
	if best["dest"] != u.cell:
		await b._move(u, best["dest"])
	if b.state == b.State.GAME_OVER:
		return
	var acted := false
	if is_instance_valid(u) and u in b.units and not u.activated and not u.acted:
		# Re-plan the ability from where we actually stand (a ranger may have disengaged).
		var a := _best_ability(u)
		if not a.is_empty() and a["value"] > 0.0:
			var before := _hp_snapshot()
			await b._use_ability(u, a["id"], a["cell"])
			_record(u, a["id"], before, Catalog.ABILITIES[a["id"]]["cost"])
			acted = true
	if not acted and best["dest"] == u.cell:
		_stat(u)["holds"] += 1
		match_info["holds"][t] += 1
	# The game may already have ended this activation (and even the round) on its own.
	if b.state != b.State.GAME_OVER and b.round_num == start_round and is_instance_valid(u) 			and u in b.units and not u.activated and b.team == u.team:
		b._end_activation()


func _best_plan(u: Unit) -> Dictionary:
	var t := u.team
	var origin := u.cell
	var reach: Dictionary = b.grid.reachable(origin, mini(u.move_left, b.mp[t]), t)
	var dests := {origin: 0}
	dests.merge(reach["costs"])
	var base := _pos_score(u)
	var best := {"unit": u, "dest": origin, "score": -INF}
	for d: Vector2i in dests:
		b.grid.move_unit(u, d)
		var score: float = _pos_score(u) - base - dests[d] * MP_WEIGHT
		var a := _best_ability(u)
		if not a.is_empty() and a["value"] > 0.0:
			score += a["value"]
		if score > best["score"]:
			best["score"] = score
			best["dest"] = d
	b.grid.move_unit(u, origin)
	return best


## Best ability usable from the unit's current cell: {id, cell, value} or {}.
func _best_ability(u: Unit) -> Dictionary:
	var best := {}
	for id: String in u.data["abilities"]:
		if id == "teleport" or b._can_use(u, id) != "":
			continue
		var ab: Dictionary = Catalog.ABILITIES[id]
		for c in _candidate_targets(u, ab):
			var v: float = _ability_value(u, ab, c) - ab["cost"] * AP_WEIGHT
			if best.is_empty() or v > best["value"]:
				best = {"id": id, "cell": c, "value": v}
	return best


func _candidate_targets(u: Unit, ab: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var max_r: int = b._max_range(u, ab)
	var min_r: int = ab.get("min_range", 0)
	match ab["target"]:
		"self":
			out.append(u.cell)
		"enemy", "ally":
			for o: Unit in b.units:
				var want_enemy: bool = ab["target"] == "enemy"
				if (o.team != u.team) != want_enemy:
					continue
				var d := BattleGrid.dist(u.cell, o.cell)
				if d < min_r or d > max_r:
					continue
				if want_enemy and b._hidden_by_fog(u.cell, o.cell, ab):
					continue
				out.append(o.cell)
		"tile":
			var r: int = ab.get("radius", 0)
			var seen := {}
			for o: Unit in b.units:
				for c in b.grid.area(o.cell, r):
					var d := BattleGrid.dist(u.cell, c)
					if not seen.has(c) and d >= min_r and d <= max_r:
						seen[c] = true
						out.append(c)
	return out


func _ability_value(u: Unit, ab: Dictionary, c: Vector2i) -> float:
	var v := 0.0
	var radius: int = ab.get("radius", 0)
	var cells: Array[Vector2i] = [c]
	if radius > 0:
		cells = b.grid.area(c, radius)
	var affects: String = ab.get("affects", "allies" if ab["target"] == "ally" else "enemies")
	for cell in cells:
		var t: Unit = b.grid.units.get(cell)
		if t == null:
			continue
		var enemy := t.team != u.team
		var hit := affects == "all" or (affects == "enemies" and enemy) or (affects == "allies" and not enemy)
		if not hit:
			continue
		var w: float = VALUE[t.type_id]
		if ab.has("damage"):
			var pool := t.hp + t.shield
			var d := mini(b._compute_damage(u, t, ab), pool)
			if enemy:
				v += d * w + (6.0 * w if d >= pool else 0.0)
			else:
				v -= d * w * 1.5 + (8.0 * w if d >= pool else 0.0)
		if ab.has("heal") and not enemy:
			var missing := t.max_hp - t.hp
			if missing >= 3:
				v += mini(ab["heal"], missing) * 0.8 * w
		if ab.has("shield") and not enemy and _threatened(t):
			v += 3.5 if t.shield == 0 else 0.5
		if ab.get("status", "") == "faith" and not enemy and not t.statuses.has("faith") and _threatened(t):
			v += 3.0
		if ab.get("status", "") == "rooted" and enemy and not t.statuses.has("rooted"):
			v += 2.5 if not t.activated else 1.5
	match ab.get("zone", ""):
		"sanctuary":
			for cell in cells:
				var t: Unit = b.grid.units.get(cell)
				if t and t.team == u.team:
					v += 1.2 + (1.0 if t.hp < t.max_hp else 0.0)
		"fog":
			for cell in cells:
				var t: Unit = b.grid.units.get(cell)
				if t and t.team == u.team and _threatened_by_ranged(t):
					v += 2.0
	if ab.get("effect", "") == "summon":
		var wolves := 0
		for o: Unit in b.units:
			if o.team == u.team and o.is_summon():
				wolves += 1
		var room := 0
		for n in b.grid.neighbors(u.cell):
			if b.grid.is_passable(n) and not b.grid.units.has(n):
				room += 1
		if wolves < 4 and room > 0:
			v += 7.0
	return v


func _threatened(t: Unit) -> bool:
	for o: Unit in b.units:
		if o.team != t.team and BattleGrid.dist(o.cell, t.cell) <= 6:
			return true
	return false


func _threatened_by_ranged(t: Unit) -> bool:
	for o: Unit in b.units:
		if o.team != t.team and ROLE[o.type_id] in ["ranged", "caster"] and BattleGrid.dist(o.cell, t.cell) <= 7:
			return true
	return false


## How much a unit likes standing where it currently is.
func _pos_score(u: Unit) -> float:
	var dmin := 99
	var melee_near := 0
	for o: Unit in b.units:
		if o.team == u.team:
			continue
		var d := BattleGrid.dist(o.cell, u.cell)
		dmin = mini(dmin, d)
		if ROLE[o.type_id] == "melee" and d <= 2:
			melee_near += 1
	var s := 0.0
	var h: int = b.grid.height[u.cell]
	var terr: int = b.grid.terrain[u.cell]
	match ROLE[u.type_id]:
		"melee":
			s -= dmin * 1.0
		"ranged", "caster":
			var ideal := 5 if ROLE[u.type_id] == "ranged" else 4
			s -= absf(dmin - ideal) * 0.8
			s += h * 0.6
			s -= melee_near * 2.5
			if terr == BattleGrid.Terrain.FOREST:
				s += 0.5
		"support":
			var dally := 99
			for o: Unit in b.units:
				if o != u and o.team == u.team and not o.is_summon():
					dally = mini(dally, BattleGrid.dist(o.cell, u.cell))
			s -= absf(dally - 2) * 0.5
			s -= absf(dmin - 5) * 0.6
			s -= melee_near * 2.5
	if terr == BattleGrid.Terrain.ICE:
		s -= 1.0
	if terr == BattleGrid.Terrain.BURNING:
		s -= 3.0
	return s


# --- Stats ----------------------------------------------------------------

func _stat(u: Unit) -> Dictionary:
	if not stats.has(u.type_id):
		stats[u.type_id] = {"damage": 0, "friendly_fire": 0, "healing": 0, "kills": 0, "uses": {},
			"ap_spent": 0, "activations": 0, "holds": 0}
	return stats[u.type_id]


func _hp_snapshot() -> Dictionary:
	var snap := {}
	for u: Unit in b.units:
		snap[u] = [u.hp + u.shield, u.hp, u.team]
	return snap


func _record(u: Unit, id: String, before: Dictionary, ap_spent: int) -> void:
	var s := _stat(u)
	s["uses"][id] = s["uses"].get(id, 0) + 1
	s["ap_spent"] += ap_spent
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
			s["friendly_fire"] += maxi(0, prev[0] - now_pool) if prev[0] > now_pool and not ab_heals(id) else 0


func ab_heals(id: String) -> bool:
	return Catalog.ABILITIES[id].has("heal")
