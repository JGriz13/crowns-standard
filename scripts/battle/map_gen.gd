class_name MapGen
extends RefCounted
## Builds battlefields from a bank of small hand-authored pieces.
##
## How it works: pick a biome, fill the left half of the board with pieces drawn from that biome's
## list (randomly turned and flipped), then copy the half onto the right so both armies get the
## same ground. Maps that are unfair to play (blocked lanes, sealed pockets, too open or too
## cluttered) are thrown away and rebuilt. The same biome + seed always gives the same map.
##
## To add variety: draw a new piece in PIECES and add its name to a biome in BIOMES.

const W := BattleGrid.WIDTH
const D := BattleGrid.DEPTH
const HALF := W / 2

## Piece legend (terrain + height):
##   .  open ground   1 2  open high ground      t T  forest (low / on a hill)   r R  rock (low / hill)
##   ,  rough ground   ;   rough on a hill       w    shallow water   i  ice    d  deep water or lava
##   W V  low wall (low / on a hill)   s  standing stone   o  altar, open ground   A  tower (use 2 x 2)
##   (space) leave whatever is already there
## The optional third entry names a landmark for TerrainView to draw there.
const LEGEND := {
	".": [BattleGrid.Terrain.GRASS, 0], "1": [BattleGrid.Terrain.GRASS, 1], "2": [BattleGrid.Terrain.GRASS, 2],
	"t": [BattleGrid.Terrain.FOREST, 0], "T": [BattleGrid.Terrain.FOREST, 1],
	"r": [BattleGrid.Terrain.ROCK, 0], "R": [BattleGrid.Terrain.ROCK, 1],
	",": [BattleGrid.Terrain.ROUGH, 0], ";": [BattleGrid.Terrain.ROUGH, 1],
	"w": [BattleGrid.Terrain.WATER, -1], "i": [BattleGrid.Terrain.ICE, -1], "d": [BattleGrid.Terrain.DEEP, -1],
	"W": [BattleGrid.Terrain.WALL, 0], "V": [BattleGrid.Terrain.WALL, 1],
	"s": [BattleGrid.Terrain.ROCK, 0, "menhir"], "o": [BattleGrid.Terrain.GRASS, 0, "altar"], "A": [BattleGrid.Terrain.ROCK, 0, "tower"],
}

const PIECES := {
	# High ground
	"hill": [" 111 ", "11211", "12221", "11211", " 111 "],
	"crag": ["R11 ", "1221", "1221", " 11R"],
	"knoll": ["111", "121", "111"],
	"wooded_hill": ["1T11", "T121", "11T1"],
	"ridge": ["11 ", "121", "121", "121", " 11"],
	"mesa": ["1111", "1221", "1221", "1R11"],
	"terrace": ["11111", "12211", "1R1 T"],
	# Woods and cover
	"grove": ["tt ", "ttt", " t,"],
	"copse": ["t.", "tt"],
	"thicket": ["t,t", ",t,", "tt "],
	"tree_line": ["t t tt"],
	"clearing": [" tt ", "t..t", "t..r", " t  "],
	# Rock
	"boulders": ["r  ", " ,r"],
	"outcrop": ["rr,", ",r "],
	"pillars": ["r r", "   ", "r r"],
	"ruin": ["rr r", "r..,", "  .r"],
	"broken_wall": ["rr rr"],
	# Things people built
	"field_wall": ["WW WW"],
	"corner_wall": ["WWW", "W  ", "W  "],
	"sheepfold": ["WW W", "W..W", "W..,", "W WW"],
	"farmstead": ["WWW W", "W....", "W.AA ", "  AA "],
	"redoubt": ["V11V", "1221", "V11V"],
	"watchtower": ["AA1 ", "AA1V", " 11 ", " V  "],
	"stone_circle": [" s s ", "s   s", "  o  ", "s   s", " s s "],
	"lone_stones": ["s  ", "  s", "s  "],
	# Water and ice
	"pond": [" ww ", "wddw", " ww "],
	"pool": ["ww", "ww"],
	"stream": ["ww  ", " ww ", "  ww", "  ww"],
	"marsh": ["w,w ", ",ww,", " w,t"],
	"bog": [",w,,", "wddw", ",ww,"],
	"oasis": ["t w,", " www", ",wwt"],
	"frozen_pond": [" iii ", "iiiii", "iiwwi", " iii "],
	"ice_sheet": ["iii ", "iiii", " iii"],
	"frozen_stream": ["ii  ", " iii", "   i"],
	# Rough going
	"drift": [",,, ", " ,,,"],
	"scree": [",r,", ",,,"],
	"dunes": [" 111", "1;1 ", ",,  "],
	# Lava
	"lava_pool": [" d ", "ddd", " d,"],
	"fissure": ["dd   ", " dd, ", "   dd"],
	"caldera": ["1111", "1dd1", "1dd1", "11 1"],
}

## terrain: what each terrain is called here. heart: pieces for the middle of the map, so every
## map shows off its land. pieces: name -> weight for everywhere else. scatter: chance per open cell
## of a lone tree, rock or rough patch. amount: how many pieces to try per half. river: chance that a river
## (frozen or molten, to suit the land) splits the map, with a bridge and two fords. road: chance of a road
## between the two armies.
const BIOMES := {
	"greenwood": {"name": "The Greenwood", "desc": "Wooded hills, ponds and streams.",
		"terrain": {"GRASS": "Grass", "FOREST": "Forest", "ROCK": "Boulder", "ROUGH": "Undergrowth", "DEEP": "Deep Water"},
		"heart": {"pond": 3, "stream": 2, "hill": 1},
		"pieces": {"hill": 3, "knoll": 2, "wooded_hill": 3, "ridge": 1, "grove": 4, "copse": 2, "clearing": 2,
			"tree_line": 2, "boulders": 2, "pond": 2, "stream": 2, "ruin": 1,
			"field_wall": 3, "corner_wall": 1, "sheepfold": 1, "farmstead": 1, "watchtower": 1, "stone_circle": 1},
		"river": 0.4, "road": 0.6, "amount": 9, "scatter": {"FOREST": 0.03, "ROCK": 0.01, "ROUGH": 0.02}},
	"autumn": {"name": "Emberleaf Vale", "desc": "Rolling terraces under old red trees.",
		"terrain": {"GRASS": "Fallen Leaves", "FOREST": "Emberleaf Trees", "ROCK": "Mossy Boulder", "ROUGH": "Deep Leaf Litter", "DEEP": "Deep Water"},
		"heart": {"stream": 2, "pool": 2, "terrace": 1, "ruin": 1},
		"pieces": {"terrace": 3, "hill": 2, "ridge": 3, "copse": 4, "tree_line": 3, "broken_wall": 2, "ruin": 2,
			"stream": 3, "pool": 1, "drift": 2, "field_wall": 4, "corner_wall": 2, "sheepfold": 2, "farmstead": 1, "watchtower": 2},
		"river": 0.45, "road": 0.7, "amount": 9, "scatter": {"FOREST": 0.02, "ROCK": 0.01, "ROUGH": 0.04}},
	"frost": {"name": "Frostfell", "desc": "Snowfields and slick frozen lakes.",
		"terrain": {"GRASS": "Snow", "FOREST": "Snowy Pines", "ROCK": "Icy Boulder", "ROUGH": "Deep Snow", "DEEP": "Freezing Water"},
		"heart": {"frozen_pond": 3, "ice_sheet": 1},
		"pieces": {"frozen_pond": 4, "ice_sheet": 3, "frozen_stream": 2, "hill": 2, "crag": 3, "grove": 3, "copse": 2,
			"drift": 4, "boulders": 2, "stone_circle": 2, "lone_stones": 1, "watchtower": 2, "field_wall": 1},
		"river": 0.35, "road": 0.3, "amount": 9, "scatter": {"FOREST": 0.03, "ROCK": 0.01, "ROUGH": 0.03}},
	"desert": {"name": "The Sunscar", "desc": "Mesas, dunes and fallen pillars. Little cover.",
		"terrain": {"GRASS": "Sand", "FOREST": "Dry Thicket", "ROCK": "Sandstone", "ROUGH": "Soft Dune", "DEEP": "Deep Water"},
		"heart": {"oasis": 2, "mesa": 2, "pillars": 1},
		"pieces": {"mesa": 4, "terrace": 2, "dunes": 4, "pillars": 3, "broken_wall": 2, "ruin": 2, "outcrop": 3,
			"oasis": 2, "drift": 2, "copse": 1, "field_wall": 3, "corner_wall": 2, "watchtower": 2, "redoubt": 2, "stone_circle": 1},
		"river": 0.0, "road": 0.6, "amount": 9, "scatter": {"FOREST": 0.015, "ROCK": 0.015, "ROUGH": 0.03}},
	"fen": {"name": "Gloomfen", "desc": "Sucking mud, black pools and dead trees.",
		"terrain": {"GRASS": "Peat", "FOREST": "Dead Trees", "ROCK": "Standing Stone", "ROUGH": "Mud", "DEEP": "Black Pool"},
		"heart": {"bog": 3, "marsh": 1},
		"pieces": {"marsh": 5, "bog": 3, "pool": 2, "stream": 2, "knoll": 4, "thicket": 4, "copse": 2, "pillars": 1,
			"drift": 3, "stone_circle": 3, "lone_stones": 2, "field_wall": 1, "farmstead": 1},
		"river": 0.4, "road": 0.4, "amount": 10, "scatter": {"FOREST": 0.03, "ROCK": 0.01, "ROUGH": 0.04}},
	"ash": {"name": "The Ashlands", "desc": "Black rock split by rivers of lava.",
		"terrain": {"GRASS": "Ash", "FOREST": "Charred Snags", "ROCK": "Basalt", "ROUGH": "Cinder Scree", "DEEP": "Lava"},
		"heart": {"fissure": 2, "lava_pool": 2, "caldera": 2},
		"pieces": {"lava_pool": 3, "fissure": 4, "caldera": 2, "crag": 4, "ridge": 2, "outcrop": 3, "scree": 3,
			"copse": 2, "thicket": 1, "boulders": 2, "watchtower": 2, "redoubt": 2, "lone_stones": 1, "corner_wall": 1},
		"river": 0.4, "road": 0.2, "amount": 9, "scatter": {"FOREST": 0.02, "ROCK": 0.015, "ROUGH": 0.03}},
}

## Cells each army deploys on and steps out through; kept clear on every map.
const MUSTER := Rect2i(0, 4, 4, 10)


## A finished map: {terrain, height, biome, seed, turned}. turned = the right half is the left
## rotated 180 degrees instead of mirrored.
static func build(biome: String, seed_: int) -> Dictionary:
	if biome == "classic":
		return classic()
	var rng := RandomNumberGenerator.new()
	var map := {}
	for attempt in 80:
		rng.seed = hash([biome, seed_, attempt])
		map = _attempt(biome, rng)
		map["seed"] = seed_
		if problem(map) == "":
			return map
	push_warning("MapGen: no clean %s map for seed %d; using the classic map" % [biome, seed_])
	return classic()


static func random_biome() -> String:
	return BIOMES.keys().pick_random()


static func twin(c: Vector2i, turned: bool) -> Vector2i:
	return Vector2i(W - 1 - c.x, D - 1 - c.y if turned else c.y)


static func _attempt(biome: String, rng: RandomNumberGenerator) -> Dictionary:
	var cfg: Dictionary = BIOMES[biome]
	var map := {"terrain": {}, "height": {}, "props": {}, "road": {}, "biome": biome, "turned": rng.randf() < 0.5}
	for x in W:
		for z in D:
			map["terrain"][Vector2i(x, z)] = BattleGrid.Terrain.GRASS
			map["height"][Vector2i(x, z)] = 0
	var taken: Array[Rect2i] = [MUSTER]
	if rng.randf() < cfg["river"]:
		_river(map, rng)
		taken.append(Rect2i(HALF - 4 if map["turned"] else HALF - 3, 0, 4, D))
	# The heart piece always touches the centre line, so the middle of the map is worth fighting over.
	for i in int(cfg["amount"]):
		var rows := _turn(PIECES[_draw(cfg["heart"] if i == 0 else cfg["pieces"], rng)], rng)
		var size := Vector2i(_width(rows), rows.size())
		for t in 12:
			var at := Vector2i(rng.randi_range(1, HALF - size.x), rng.randi_range(0, D - size.y))
			if i == 0 and not map.has("river"):
				at = Vector2i(HALF - size.x, rng.randi_range(5, 12 - size.y / 2))
			var box := Rect2i(at, size)
			if taken.any(func(r: Rect2i) -> bool: return r.grow(1 if i > 1 else 0).intersects(box)):
				continue
			taken.append(box)
			_stamp(map, rows, at)
			break
	if rng.randf() < cfg["road"]:
		_road(map, rng)
	for x in HALF:
		for z in D:
			var c := Vector2i(x, z)
			if map["terrain"][c] != BattleGrid.Terrain.GRASS or MUSTER.has_point(c) or map["road"].has(c) or map["props"].has(c):
				continue
			var roll := rng.randf()
			for k: String in cfg["scatter"]:
				roll -= cfg["scatter"][k]
				if roll < 0.0:
					_put(map, c, BattleGrid.Terrain[k], map["height"][c])
					break
	return map


## A river down the middle, crossed by a bridge two tiles wide and two fords of three. It winds on
## maps that are turned, and varies in width on maps that are mirrored, so both halves still match.
static func _river(map: Dictionary, rng: RandomNumberGenerator) -> void:
	const T := BattleGrid.Terrain
	var frozen: bool = map["biome"] == "frost"
	var bend := rng.randf_range(0.8, 2.2) * (1 if rng.randf() < 0.5 else -1)
	var wave := rng.randf_range(0.28, 0.5)
	var bridge := D / 2 - 1
	var fords := [rng.randi_range(1, 4)]
	if not map["turned"]:
		bridge = rng.randi_range(6, 10)
		fords = [rng.randi_range(0, bridge - 5), rng.randi_range(bridge + 4, D - 3)]
	map["river"] = bridge
	for z in D:
		var cells := []
		if map["turned"]:
			var off := z - (D - 1) / 2.0
			var shift := roundi(bend * sin(off * wave)) if absf(off) > 1.6 else 0
			cells = [Vector2i(HALF - 1 + shift, z), Vector2i(HALF + shift, z)]
		else:
			cells = [Vector2i(HALF - 1, z)]
			if rng.randf() < 0.45 and absi(z - bridge) > 2:
				cells.append(Vector2i(HALF - 2, z))
		var ford := fords.any(func(f: int) -> bool: return (z >= f and z < f + 3) or (map["turned"] and D - 1 - z >= f and D - 1 - z < f + 3))
		for c: Vector2i in cells:
			if z == bridge or z == bridge + 1:
				_put(map, c, T.BRIDGE, 0)
			elif frozen:
				_put(map, c, T.DEEP if not ford and rng.randf() < 0.4 else T.ICE, -1)
			elif ford:
				# Lava has no shallows: its fords are causeways of cooled rock.
				_put(map, c, T.ROUGH if map["biome"] == "ash" else T.WATER, 0 if map["biome"] == "ash" else -1)
			else:
				_put(map, c, T.DEEP, -1)


## A dirt road from each army's field to the middle, taking the easy ground. Only for looks, but no
## trees or stones are scattered on it.
static func _road(map: Dictionary, rng: RandomNumberGenerator) -> void:
	var row: int = D / 2 - 1 if map["turned"] else map.get("river", rng.randi_range(6, 10))
	var goal := Vector2i(HALF - 1, row)
	var start := Vector2i(0, rng.randi_range(8, 9))
	var toll := {}
	for x in HALF:
		for z in D:
			var c := Vector2i(x, z)
			var plain: bool = map["terrain"][c] in [BattleGrid.Terrain.GRASS, BattleGrid.Terrain.BRIDGE] and map["height"][c] == 0
			toll[c] = 1.0 + rng.randf() * 1.6 if plain else (7.0 if _walkable(map, c) else 40.0)
	var best := {start: 0.0}
	var prev := {}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var at := 0
		for i in open.size():
			if best[open[i]] < best[open[at]]:
				at = i
		var cur: Vector2i = open.pop_at(at)
		if cur == goal:
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, 0)]:
			var n := cur + d
			if toll.has(n) and (not best.has(n) or best[cur] + toll[n] < best[n]):
				best[n] = best[cur] + toll[n]
				prev[n] = cur
				if not open.has(n):
					open.append(n)
	var cells := [goal]
	while prev.has(cells[-1]):
		cells.append(prev[cells[-1]])
	if map["turned"]:
		cells.append(goal + Vector2i(0, 1))  # join the two halves where they meet
	for c: Vector2i in cells:
		if toll[c] < 3.0:
			map["road"][c] = true
			map["road"][twin(c, map["turned"])] = true


static func _draw(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0
	for k in weights:
		total += weights[k]
	var roll := rng.randi() % total
	for k: String in weights:
		roll -= weights[k]
		if roll < 0:
			return k
	return weights.keys()[0]


static func _width(rows: Array) -> int:
	var w := 0
	for r: String in rows:
		w = maxi(w, r.length())
	return w


## Turn and flip a piece at random, so one drawing gives up to eight variations.
static func _turn(piece: Array, rng: RandomNumberGenerator) -> Array:
	var rows := []
	var w := _width(piece)
	for r: String in piece:
		rows.append(r.rpad(w))
	if rng.randf() < 0.5:
		var out := []
		for x in w:
			var line := ""
			for r: String in rows:
				line += r[x]
			out.append(line)
		rows = out
	if rng.randf() < 0.5:
		rows.reverse()
	if rng.randf() < 0.5:
		rows = rows.map(func(r: String) -> String: return r.reverse())
	return rows


static func _stamp(map: Dictionary, rows: Array, at: Vector2i) -> void:
	for z in rows.size():
		for x in (rows[z] as String).length():
			var key: String = rows[z][x]
			if key != " ":
				_put(map, at + Vector2i(x, z), LEGEND[key][0], LEGEND[key][1], LEGEND[key][2] if LEGEND[key].size() > 2 else "")


static func _put(map: Dictionary, c: Vector2i, t: int, h: int, prop := "") -> void:
	for cell: Vector2i in [c, twin(c, map["turned"])]:
		map["terrain"][cell] = t
		map["height"][cell] = h
		if prop != "":
			map["props"][cell] = prop
		else:
			map["props"].erase(cell)


static func _walkable(map: Dictionary, c: Vector2i) -> bool:
	return map["terrain"].has(c) and BattleGrid.INFO[map["terrain"][c]]["cost"] > 0


## Why a map isn't fit to play on, or "" if it is.
static func problem(map: Dictionary) -> String:
	var start := Vector2i(2, 9)
	# Cheapest walk from one muster field to everywhere.
	var cost := {start: 0}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for d in BattleGrid.DIRS:
			var n := cur + d
			if not _walkable(map, n):
				continue
			var e: int = cost[cur] + BattleGrid.INFO[map["terrain"][n]]["cost"] + maxi(0, map["height"][n] - map["height"][cur])
			if not cost.has(n) or e < cost[n]:
				cost[n] = e
				queue.append(n)
	var open := 0
	var cover := 0
	var high := 0
	for c: Vector2i in map["terrain"]:
		if _walkable(map, c):
			open += 1
			if not cost.has(c):
				return "sealed pocket at %s" % c
		if map["terrain"][c] in [BattleGrid.Terrain.FOREST, BattleGrid.Terrain.ROCK, BattleGrid.Terrain.WALL]:
			cover += 1
		if map["height"][c] > 0:
			high += 1
	var goal := twin(start, map["turned"])
	if cost.get(goal, 999) > 28:
		return "armies too far apart (%d)" % cost.get(goal, 999)
	for x in range(3, W - 3):
		var lanes := 0
		for z in D:
			lanes += 1 if _walkable(map, Vector2i(x, z)) else 0
		if lanes < (7 if map.has("river") else 9):
			return "column %d is a choke point" % x
	if cover < 20 or cover > 90:
		return "cover out of range (%d)" % cover
	if high < 12:
		return "too flat (%d)" % high
	return ""


## The original hand-made battlefield, kept as a fixed map for learning, tests and comparisons.
static func classic() -> Dictionary:
	const T := BattleGrid.Terrain
	var map := {"terrain": {}, "height": {}, "props": {}, "road": {}, "biome": "greenwood", "turned": false, "seed": 0, "classic": true}
	for x in W:
		for z in D:
			map["terrain"][Vector2i(x, z)] = T.GRASS
			map["height"][Vector2i(x, z)] = 0
	# Northern hill with a high crown.
	for x in range(6, 10):
		for z in range(2, 6):
			_put(map, Vector2i(x, z), T.GRASS, 1)
	for c: Vector2i in [Vector2i(7, 3), Vector2i(8, 3), Vector2i(7, 4), Vector2i(8, 4)]:
		_put(map, c, T.GRASS, 2)
	# Wooded southern hill.
	for x in range(5, 9):
		for z in range(12, 15):
			_put(map, Vector2i(x, z), T.FOREST if (x + z) % 3 == 0 else T.GRASS, 1)
	# Central ridge: contested high ground on the far side of the pond.
	for x in range(10, 12):
		for z in range(13, 16):
			_put(map, Vector2i(x, z), T.GRASS, 1)
	_put(map, Vector2i(11, 14), T.GRASS, 2)
	# Forest belts.
	for c: Vector2i in [Vector2i(3, 7), Vector2i(3, 8), Vector2i(4, 8), Vector2i(3, 9),
			Vector2i(10, 1), Vector2i(10, 2), Vector2i(11, 1), Vector2i(4, 15), Vector2i(4, 16),
			Vector2i(3, 16), Vector2i(9, 9), Vector2i(9, 10), Vector2i(1, 2), Vector2i(2, 2)]:
		_put(map, c, T.FOREST, map["height"][c])
	for c: Vector2i in [Vector2i(5, 9), Vector2i(4, 4), Vector2i(9, 7), Vector2i(2, 13), Vector2i(11, 4)]:
		_put(map, c, T.ROCK, 0)
	# Frozen pond in the middle: a ring of ice around open water.
	for x in range(10, 12):
		for z in range(7, 11):
			_put(map, Vector2i(x, z), T.ICE, -1)
	_put(map, Vector2i(11, 8), T.WATER, -1)
	_put(map, Vector2i(11, 9), T.WATER, -1)
	# A marshy inlet of shallow water on the south edge.
	for c: Vector2i in [Vector2i(8, 17), Vector2i(9, 17), Vector2i(9, 16), Vector2i(10, 17)]:
		_put(map, c, T.WATER, -1)
	return map
