class_name BattleAI
extends RefCounted
## Computer opponent. Plays one activation at a time through the battle's own methods, so it
## obeys exactly the same rules as a human.
##
## Levels:
##   "greedy"   - scores only the immediate value of each option (move + ability). Easy mode,
##                and the baseline the simulator measures against.
##   "tactical" - adds: a threat map of where enemies can hit next round (stays out of reach
##                when fragile), hit-and-run (act first, then retreat), focus fire on wounded
##                targets and on enemies that haven't acted yet, and Teleport escapes.

const ROLE := {"paladin": "melee", "wolf": "melee", "ranger": "ranged", "wizard": "caster",
	"druid": "caster", "rogue": "melee"}
const VALUE := {"wizard": 1.3, "rogue": 1.2, "ranger": 1.1, "druid": 1.1, "paladin": 1.0, "wolf": 0.5}
const EASY_NOISE := 3.0  # Easy mode: random slack added to each plan, so it often picks a worse one
const MP_WEIGHT := 0.05  # tie-breaker: prefer shorter walks (points are per unit and refill each round)
const AP_WEIGHT := 0.1   # tie-breaker: prefer cheaper abilities
## How much each role cares about standing where enemies can hit it.
const FRAGILITY := {"paladin": 0.35, "wolf": 0.14, "rogue": 0.7, "ranger": 1.0, "wizard": 1.0, "druid": 1.0}

var b: Node  # the battle
var level := "tactical"
## Individual tactical behaviours, switchable for testing (tools/simulate.gd reads AI_DISABLE).
## act_first (hit-and-run) is off: it lowered the win rate in 20-game tests, though those were
## run when the army shared one Movement pool. "reposition" replaces it: after acting, a unit
## spends whatever points it has left to walk somewhere better.
var features := {"threat": true, "act_first": false, "focus": true, "save_heals": true,
	"teleport": true, "reposition": true}
var _exposure := 1.0    # scales threat while planning: below 1 for a unit that can still slip away
var _threat := {}       # cell -> damage enemies could deal there next round


func _init(battle: Node, p_level := "tactical") -> void:
	b = battle
	level = p_level


func tactical() -> bool:
	return level == "tactical"


func _on(feature: String) -> bool:
	return tactical() and features.get(feature, false)


## Play one activation for the side whose turn it is. Returns {"unit": type_id, "held": bool}.
func take_activation() -> Dictionary:
	var t: int = b.team
	var start_round: int = b.round_num
	_use_power(t)
	if b.state == b.State.GAME_OVER:
		return {"unit": "", "held": false}
	var ready: Array = b._ready_units(t)
	_threat = {}
	if _on("threat") or _on("save_heals"):
		_threat = _threat_map(t)

	var best := {}
	for u: Unit in ready:
		var p := _best_plan(u)
		if best.is_empty() or p["score"] > best["score"]:
			best = p
	var u: Unit = best["unit"]
	var did := false
	b._select(u)

	if best["order"] == "act_first":
		var a: Dictionary = best["ability"]
		await b._use_ability(u, a["id"], a["cell"])
		did = true
		if _still_mine(u, t, start_round) and best["dest"] != u.cell:
			b._select(u)
			if b.reach["costs"].has(best["dest"]):
				await b._move(u, best["dest"])
	else:
		if best["dest"] != u.cell:
			await b._move(u, best["dest"])
			did = true
		if _still_mine(u, t, start_round) and not u.acted:
			# Re-plan from where we actually ended up (a ranger may have disengaged).
			var a := _best_ability(u, _on("teleport"))
			if not a.is_empty() and a["value"] > 0.0:
				await b._use_ability(u, a["id"], a["cell"])
				did = true

	# A quick ability (Vanish) comes on top of everything else, before slipping away.
	if _still_mine(u, t, start_round):
		for id: String in u.data["abilities"]:
			if Catalog.ABILITIES[id].get("quick", false) and b._can_use(u, id) == "" and _threatened(u):
				await b._use_ability(u, id, u.cell)
				did = true
				break
	if _on("reposition") and _still_mine(u, t, start_round) and u.acted:
		var spot := _better_spot(u)
		if spot != u.cell:
			b._select(u)
			await b._move(u, spot)
	if _still_mine(u, t, start_round):
		b._end_activation()
	return {"unit": u.type_id, "held": not did}


## True while this unit's activation is still open (the game may have ended it on its own).
## The Commander: once a round, before a unit acts, use the Signature when the fight is on and it
## will pay off most, otherwise the Command where it helps.
func _use_power(t: int) -> void:
	if b.power_round[t] == b.round_num or b.archetypes[t] == "":
		return
	if not tactical() and randf() < 0.5:
		return  # Easy mode forgets its Commander half the time
	var mine: Array[Unit] = []
	var foes: Array[Unit] = []
	for u: Unit in b.units:
		(mine if u.team == t else foes).append(u)
	if mine.is_empty() or foes.is_empty():
		return
	var ready: Array = b._ready_units(t)
	var gap := 99
	var engaged := 0  # my units within 4 tiles of an enemy
	for u in mine:
		var d := 99
		for o in foes:
			d = mini(d, BattleGrid.dist(u.cell, o.cell))
		gap = mini(gap, d)
		if d <= 4:
			engaged += 1
	var hurt := 0
	for u in mine:
		hurt += u.max_hp - u.hp
	var id: String = b.archetypes[t]
	if b.power_blocked(t, "signature") == "" and (tactical() or b.round_num >= 5):
		var go := false
		match id:
			"barbarian":
				go = engaged >= 3
			"bard":
				go = hurt >= 14 or (engaged >= 2 and ready.size() >= 4 and b.round_num >= 2)
			"warlock":
				var sturdy := mine.filter(func(u: Unit) -> bool: return u.hp >= 8).size()
				go = engaged >= 3 and ready.size() >= 4 and sturdy >= 4
			"fighter":
				go = engaged >= 3 and ready.size() >= 4
			"monk":
				go = gap <= 6 and ready.size() >= 4
		if go:
			b.use_power(t, "signature")
			return
	if b.power_blocked(t, "command") != "":
		return
	var cells: Array[Vector2i] = b.power_targets(t)
	var pick := BattleGrid.NO_CELL
	var best := 0.0
	for c in cells:
		var u: Unit = b.grid.units.get(c)
		var near := 99
		for o in (foes if u.team == t else mine):
			near = mini(near, BattleGrid.dist(u.cell, o.cell))
		var v := 0.0
		match id:
			"barbarian":  # a ready unit about to fight, melee first
				if near <= b.speed_of(u) + 2:
					v = 1.0 + (1.0 if ROLE[u.type_id] == "melee" else 0.3) - near * 0.05
			"bard":
				v = 1.0 + (0.5 if ROLE[u.type_id] == "melee" else 0.0) if near <= b.speed_of(u) + 3 and near > 1 else 0.0
			"warlock":  # the enemy we're most likely to bring down
				if near <= 6:
					v = VALUE.get(u.type_id, 1.0) * (2.0 - float(u.hp) / u.max_hp) + (0.5 if _threatened(u) else 0.0)
			"fighter":
				for k: String in u.cooldowns:
					if k != "disengage":
						v += u.cooldowns[k]
				v *= 0.6 if u.activated else 1.0
			"monk":
				v = VALUE.get(u.type_id, 1.0) * (1.5 if not u.activated else 1.0)
		if v > best:
			best = v
			pick = c
	if pick != BattleGrid.NO_CELL and best >= 1.0:
		b.use_power(t, "command", pick)


func _still_mine(u: Unit, t: int, start_round: int) -> bool:
	return b.state != b.State.GAME_OVER and b.round_num == start_round and is_instance_valid(u) \
		and u in b.units and not u.activated and b.team == t


## The best place to stand within the points a unit still has after acting.
func _better_spot(u: Unit) -> Vector2i:
	var origin := u.cell
	var best := origin
	var best_s := _pos_score(u, true) + 0.5
	for d: Vector2i in b.reach_for(u)["costs"]:
		b.grid.move_unit(u, d)
		var s := _pos_score(u, true)
		if s > best_s:
			best_s = s
			best = d
	b.grid.move_unit(u, origin)
	return best


# --- Planning -------------------------------------------------------------

func _best_plan(u: Unit) -> Dictionary:
	var origin := u.cell
	var reach: Dictionary = b.reach_for(u)
	var dests := {origin: 0}
	dests.merge(reach["costs"])
	var base := _pos_score(u)
	var pos := {}
	var best := {"unit": u, "dest": origin, "ability": {}, "order": "move_first", "score": -INF}
	var points := [u.move_left, u.ap_left, u.moved]
	for d: Vector2i in dests:
		b.grid.move_unit(u, d)
		# Pay for the walk while planning, so only abilities still affordable afterwards count.
		if d != origin and u.statuses.has("rooted"):
			b._pay_action(u, 1)  # tearing free of Entangle
		b._pay_walk(u, dests[d], reach["effort"].get(d, 0))
		var move_score: float = _pos_score(u) - base - dests[d] * MP_WEIGHT
		pos[d] = move_score
		var score := move_score
		var a := _best_ability(u, _on("teleport") and d == origin)
		if not a.is_empty() and a["value"] > 0.0:
			score += a["value"]
			if u.type_id == "rogue" and _on("reposition"):
				# Points left after the stab let it vanish or run, so standing there is less risky.
				var spare: int = b.points_left(u) - Catalog.ABILITIES[a["id"]]["cost"]
				_exposure = 0.3 if spare >= 2 else (0.6 if spare == 1 else 1.0)
				score += _pos_score(u) - base - dests[d] * MP_WEIGHT - move_score
				_exposure = 1.0
		if not tactical():
			score += randf() * EASY_NOISE
		if score > best["score"]:
			best = {"unit": u, "dest": d, "ability": a, "order": "move_first", "score": score}
		u.move_left = points[0]
		u.ap_left = points[1]
		u.moved = points[2]
	b.grid.move_unit(u, origin)

	if _on("act_first") and float(_threat.get(origin, 0)) * 0.35 >= 2.0 and ROLE[u.type_id] != "melee":
		# Hit-and-run: a fragile unit standing in danger acts from here, then pulls back.
		var a0 := _best_ability(u, false)
		if not a0.is_empty() and a0["value"] > 0.0:
			var bd := origin
			var bs := -INF
			for d: Vector2i in pos:
				if pos[d] > bs:
					bs = pos[d]
					bd = d
			var score: float = a0["value"] + bs
			if score > best["score"] + 0.01:
				best = {"unit": u, "dest": bd, "ability": a0, "order": "act_first", "score": score}
	return best


## Best ability from the unit's current cell: {id, cell, value} or {}.
func _best_ability(u: Unit, allow_teleport: bool) -> Dictionary:
	var best := {}
	for id: String in u.data["abilities"]:
		if b._can_use(u, id) != "" or Catalog.ABILITIES[id].get("quick", false):
			continue
		var ab: Dictionary = Catalog.ABILITIES[id]
		if id == "teleport":
			if allow_teleport:
				var tp := _best_teleport(u, ab)
				if not tp.is_empty() and (best.is_empty() or tp["value"] > best["value"]):
					best = tp
			continue
		for c in _candidate_targets(u, ab):
			var v: float = _ability_value(u, ab, c) - ab["cost"] * AP_WEIGHT
			if best.is_empty() or v > best["value"]:
				best = {"id": id, "cell": c, "value": v}
	return best


func _best_teleport(u: Unit, ab: Dictionary) -> Dictionary:
	var origin := u.cell
	var here := _pos_score(u)
	var best := {}
	for c in b.grid.area(origin, ab["range"]):
		if c == origin or not b.grid.is_passable(c) or b.grid.units.has(c) or b._los_blocked(origin, c, ab):
			continue
		b.grid.move_unit(u, c)
		var gain := _pos_score(u) - here
		b.grid.move_unit(u, origin)
		var v: float = gain - ab["cost"] * AP_WEIGHT - 2.0  # only worth it for a real escape
		if best.is_empty() or v > best["value"]:
			best = {"id": "teleport", "cell": c, "value": v}
	b.grid.move_unit(u, origin)
	return best


func _candidate_targets(u: Unit, ab: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var max_r: int = b._max_range(u, ab)
	var min_r: int = ab.get("min_range", 0)
	match ab["target"]:
		"self":
			out.append(u.cell)
		"enemy", "ally":
			var want_enemy: bool = ab["target"] == "enemy"
			for o: Unit in b.units:
				if (o.team != u.team) != want_enemy:
					continue
				var d := BattleGrid.dist(u.cell, o.cell)
				if d < min_r or d > max_r:
					continue
				if want_enemy and b._concealed(u.cell, o.cell, ab):
					continue
				if b._los_blocked(u.cell, o.cell, ab):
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
						if not b._los_blocked(u.cell, c, ab):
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
		# Never spend limited heals, shields or blessings on summoned creatures.
		if t.is_summon() and not enemy and not ab.has("damage"):
			continue
		if ab.has("damage"):
			var pool := t.hp + t.shield
			var d := mini(b._compute_damage(u, t, ab), pool)
			var kill := d >= pool
			if enemy:
				var focus := 1.0
				var kill_bonus := 6.0
				if _on("focus"):
					focus += 0.6 * (1.0 - float(t.hp) / t.max_hp)   # finish wounded targets
					kill_bonus = 8.0 + (2.0 if not t.activated else 0.0)  # deny its activation
				v += d * w * focus + (kill_bonus * w if kill else 0.0)
			else:
				v -= d * w * 1.5 + (8.0 * w if kill else 0.0)
		if ab.has("heal") and not enemy:
			var missing := t.max_hp - t.hp
			if missing >= 3:
				var heal_v: float = mini(ab["heal"], missing) * 0.8 * w
				if _on("save_heals"):
					# Heals are limited: save them for allies who are actually in danger.
					var danger := float(_threat.get(t.cell, 0)) >= t.hp
					heal_v *= 1.4 if danger else (0.7 if missing < 6 else 1.0)
				v += heal_v
		if ab.has("shield") and not enemy and _threatened(t):
			v += 3.5 if t.shield == 0 else 0.5
		if ab.get("status", "") == "faith" and not enemy and not t.statuses.has("faith") and _threatened(t):
			v += 3.0 * w
		if ab.get("status", "") == "rooted" and enemy and not t.statuses.has("rooted"):
			var root_v := 2.5 if not t.activated else 1.5
			if _on("focus") and ROLE[t.type_id] == "melee" and not t.activated:
				root_v = 3.5
			v += root_v
	match ab.get("zone", ""):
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
		if wolves < Catalog.MAX_WOLVES and room > 0:
			v += 3.5 * mini(Catalog.MAX_WOLVES - wolves, room)
	return v


func _threatened(t: Unit) -> bool:
	if _on("threat"):
		return _threat.get(t.cell, 0) > 0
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
## after_acting: judging where to end up once the ability is spent, so closing in for its own
## sake is worth less and a fragile fighter backs off.
func _pos_score(u: Unit, after_acting := false) -> float:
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
	var role: String = ROLE[u.type_id]
	var h: int = b.grid.height[u.cell]
	var terr: int = b.grid.terrain[u.cell]
	match role:
		"melee":
			if u.type_id == "rogue":
				# Lurks near cover she can vanish behind, within a dash of the enemy.
				if b.has_hiding_place(u.cell) and not u.cooldowns.has("vanish"):
					s += 0.8
				s -= absf(dmin - (6 if after_acting else 5)) * 0.8
			else:
				s -= dmin * 1.0
		"ranged", "caster":
			var ideal := 5 if role == "ranged" else 4
			s -= absf(dmin - ideal) * 0.8
			s += h * 0.6
			s -= melee_near * 2.5
			if terr == BattleGrid.Terrain.FOREST:
				s += 0.5
			elif b.grid.neighbors(u.cell).any(func(c: Vector2i) -> bool: return b.grid.terrain[c] == BattleGrid.Terrain.WALL):
				s += 0.3
	if terr == BattleGrid.Terrain.ICE:
		s -= 1.0
	if terr == BattleGrid.Terrain.BURNING:
		s -= 3.0
	if _on("threat"):
		# Stay out of reach when fragile; never stand where you'd die next round.
		# Penalty is in the same units as damage dealt: expected damage taken x own value.
		# Enemies rarely all pile onto one target, so only part of the summed threat counts.
		var thr := float(_threat.get(u.cell, 0))
		if terr == BattleGrid.Terrain.BURNING:
			thr += BattleGrid.INFO[terr].get("damage", 3)
		if thr > 0.0:
			var pool := float(u.hp + u.shield)
			var frag: float = FRAGILITY[u.type_id] * _exposure * (0.5 if u.statuses.has("hidden") else 1.0)
			s -= minf(thr * 0.35, pool) * VALUE[u.type_id] * frag
			if thr * 0.6 >= pool:
				s -= 3.0 * VALUE[u.type_id] * frag  # likely to die here
	return s


# --- Tactical helpers -----------------------------------------------------

## Damage the enemies of side t could deal to each cell next round: each enemy's best available
## single hit, spread over everywhere it can move and then reach.
func _threat_map(t: int) -> Dictionary:
	var th := {}
	for e: Unit in b.units:
		if e.team == t:
			continue
		var dmg := 0
		var rng := 1
		for id: String in e.data["abilities"]:
			var ab: Dictionary = Catalog.ABILITIES[id]
			if not ab.has("damage") or e.cooldowns.get(id, 0) > 1 or e.charges.get(id, 1) <= 0:
				continue
			dmg = maxi(dmg, ab["damage"])
			rng = maxi(rng, b._max_range(e, ab))
		if dmg == 0:
			continue
		var cells := {}
		var reach: Dictionary = b.reach_for(e, b.speed_of(e) + b.action_of(e) - 1)  # longest walk that still leaves 1 point to attack
		var spots: Array = reach["costs"].keys()
		spots.append(e.cell)
		for s: Vector2i in spots:
			for c in b.grid.area(s, rng):
				cells[c] = true
		for c: Vector2i in cells:
			th[c] = th.get(c, 0) + dmg
	return th
