class_name BattleGrid
extends Node3D
## The battlefield: terrain, elevation, who stands where, pathfinding and line of sight.
## TerrainView draws it.
## Cells are Vector2i(x, z). Distances are Chebyshev (diagonals count as 1).

enum Terrain { GRASS, FOREST, ROCK, ICE, WATER, BURNING, ROUGH, DEEP, WALL, BRIDGE }

const WIDTH := 24
const DEPTH := 18
const STEP := 0.5  # world height per elevation level
const NO_CELL := Vector2i(-1, -1)
const BURN_DURATION := 2  # rounds

## Turn off to run battles without drawing the landscape (tools/simulate.gd).
static var visuals := true

const INFO := {
	Terrain.GRASS: {"name": "Grass", "cost": 1, "color": Color(0.38, 0.56, 0.29), "desc": ""},
	Terrain.FOREST: {"name": "Forest", "cost": 2, "color": Color(0.24, 0.42, 0.2),
		"desc": "Cover: +1 Armor against ranged attacks and spells for units in it or just behind it. Fire ignites it."},
	Terrain.ROCK: {"name": "Rock", "cost": -1, "color": Color(0.46, 0.44, 0.42),
		"desc": "Impassable. Blocks line of sight."},
	Terrain.ICE: {"name": "Ice", "cost": 1, "color": Color(0.78, 0.9, 0.97),
		"desc": "Slippery: units here take +2 damage. Fire melts it."},
	Terrain.WATER: {"name": "Shallow Water", "cost": 2, "color": Color(0.22, 0.42, 0.72),
		"desc": "Low ground. Slow to wade through."},
	Terrain.BURNING: {"name": "Burning", "cost": 1, "color": Color(0.9, 0.4, 0.12),
		"desc": "Units here at the start of a round take 3 fire damage."},
	Terrain.ROUGH: {"name": "Rough Ground", "cost": 2, "color": Color(0.4, 0.42, 0.25), "desc": "Slow going. No cover."},
	Terrain.DEEP: {"name": "Deep Water", "cost": -1, "color": Color(0.1, 0.2, 0.4),
		"desc": "Impassable, but you can see and shoot across it."},
	Terrain.WALL: {"name": "Low Wall", "cost": -1, "color": Color(0.5, 0.48, 0.45),
		"desc": "Impassable, but you can see and shoot over it. Units just behind it have cover: +1 Armor against ranged attacks and spells, unless the attacker stands higher than the wall."},
	Terrain.BRIDGE: {"name": "Bridge", "cost": 1, "color": Color(0.55, 0.5, 0.42), "desc": ""},
}

const DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

var terrain := {}     # Vector2i -> Terrain
var height := {}      # Vector2i -> int (-1 low ground .. 2 high ground)
var biome := "greenwood"
var map := {}         # the MapGen map this grid was loaded from
var view: TerrainView = null
var burnt := {}       # cells that have burned out: scorched ground, plain otherwise
var burn_turns := {}  # Vector2i -> int
var units := {}       # Vector2i -> Unit
var _los_cache := {}   # Vector4i(a, b) -> bool. Rocks never change, so this never goes stale.
var _cover_cache := {} # Vector4i(a, b) -> bool. Cleared whenever terrain changes (fire).


## Build the board from a MapGen map, replacing whatever was there.
func load_map(p_map: Dictionary) -> void:
	map = p_map
	biome = map["biome"]
	terrain = map["terrain"].duplicate()
	height = map["height"].duplicate()
	burn_turns.clear()
	burnt.clear()
	_los_cache.clear()
	_cover_cache.clear()
	if visuals:
		if view == null:
			view = TerrainView.new()
			add_child(view)
		view.rebuild(self)


func _changed(c: Vector2i) -> void:
	_cover_cache.clear()
	if view:
		view.update_cell(c)


## The matching cell on the other army's side.
func twin(c: Vector2i) -> Vector2i:
	return MapGen.twin(c, map["turned"])


## What this biome calls a kind of terrain.
func terrain_name(t: Terrain) -> String:
	return MapGen.BIOMES[biome]["terrain"].get(Terrain.find_key(t), INFO[t]["name"])


# --- Geometry -------------------------------------------------------------

func top_y(c: Vector2i) -> float:
	return (height[c] + 2) * STEP


func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3(c.x, top_y(c), c.y)


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < WIDTH and c.y < DEPTH


func is_passable(c: Vector2i) -> bool:
	return in_bounds(c) and INFO[terrain[c]]["cost"] > 0


static func dist(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func neighbors(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in DIRS:
		if in_bounds(c + d):
			out.append(c + d)
	return out


func area(center: Vector2i, radius: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(center.x - radius, center.x + radius + 1):
		for z in range(center.y - radius, center.y + radius + 1):
			if in_bounds(Vector2i(x, z)):
				out.append(Vector2i(x, z))
	return out


## Movement cost to step from a to b: terrain cost plus +1 per level climbed.
func step_cost(a: Vector2i, b: Vector2i) -> int:
	return INFO[terrain[b]]["cost"] + maxi(0, height[b] - height[a])


# --- Line of sight --------------------------------------------------------

## The cells a straight line between the centres of a and b passes through, excluding both ends.
## Each entry is an Array of candidate cells: usually one, two when the line runs exactly along
## a cell edge or corner (then it is only blocked if every candidate blocks).
func line_between(a: Vector2i, b: Vector2i) -> Array:
	var out := []
	var steps := dist(a, b) * 4
	var last: Array[Vector2i] = []
	for i in range(1, steps):
		var p := Vector2(a).lerp(Vector2(b), float(i) / steps)
		var cands: Array[Vector2i] = []
		for x in _axis_candidates(p.x):
			for y in _axis_candidates(p.y):
				var c := Vector2i(x, y)
				if c != a and c != b:
					cands.append(c)
		if not cands.is_empty() and cands != last:
			out.append(cands)
			last = cands
	return out


static func _axis_candidates(v: float) -> Array[int]:
	var f := v - floorf(v)
	if absf(f - 0.5) < 0.001:
		return [floori(v), ceili(v)]
	return [roundi(v)]


## Boulders are round (radius ~0.45 as drawn); a line clips one only if it passes this close
## to its centre. Matches what the player sees, so shots can graze past a boulder's edge.
const BOULDER_RADIUS := 0.4
const TOWER_RADIUS := 0.51  # a tower fills its tiles, so no shot slips between them


## True unless a boulder stands between a and b.
## High ground sees over boulders: an attacker standing higher than a boulder's ground ignores
## it, unless the boulder is right next to the target (then the target is tucked in behind it).
func has_los(a: Vector2i, b: Vector2i) -> bool:
	var key := Vector4i(a.x, a.y, b.x, b.y)
	if _los_cache.has(key):
		return _los_cache[key]
	var clear := true
	var pa := Vector2(a)
	var pb := Vector2(b)
	for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		for z in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			var c := Vector2i(x, z)
			if c == a or c == b or terrain[c] != Terrain.ROCK:
				continue
			if height[a] > height[c] and dist(c, b) > 1:
				continue  # seen over from high ground
			if Geometry2D.get_closest_point_to_segment(Vector2(c), pa, pb).distance_to(Vector2(c)) < (TOWER_RADIUS if map["props"].get(c, "") == "tower" else BOULDER_RADIUS):
				clear = false
				break
		if not clear:
			break
	_los_cache[key] = clear
	return clear


## True when the target at b stands in a forest, or directly behind a forest or low wall, as seen
## from a. Someone standing higher than a wall shoots over it.
func has_cover(a: Vector2i, b: Vector2i) -> bool:
	if terrain[b] == Terrain.FOREST:
		return true
	var key := Vector4i(a.x, a.y, b.x, b.y)
	if _cover_cache.has(key):
		return _cover_cache[key]
	var covered := false
	var line := line_between(a, b)
	if not line.is_empty():
		for c: Vector2i in line[line.size() - 1]:
			if dist(c, b) <= 1 and (terrain[c] == Terrain.FOREST or (terrain[c] == Terrain.WALL and height[a] <= height[c])):
				covered = true
	_cover_cache[key] = covered
	return covered


# --- Occupancy ------------------------------------------------------------

func place_unit(u: Unit, c: Vector2i) -> void:
	units[c] = u
	u.cell = c


func move_unit(u: Unit, c: Vector2i) -> void:
	units.erase(u.cell)
	place_unit(u, c)


# --- Pathfinding ----------------------------------------------------------

## Dijkstra from start within budget points. stride = tiles' worth of effort walked per point, so
## a unit with stride 2 pays half, rounded up over the whole walk. Allies can be passed through
## but not stopped on; enemies block, unless the unit can tumble through them.
## Returns {"costs": {cell: points}, "effort": {cell: effort}, "prev": {cell: cell}}.
func reachable(start: Vector2i, budget: int, team: int, stride := 1, tumble := false) -> Dictionary:
	var limit := budget * stride
	var best := {start: 0}
	var prev := {}
	# Costs are small integers, so a bucket per effort level is a fast priority queue.
	var buckets: Array = []
	for i in limit + 1:
		buckets.append([])
	if limit >= 0:
		buckets[0].append(start)
	for e in limit + 1:
		for cur: Vector2i in buckets[e]:
			if best[cur] != e:
				continue
			for d in DIRS:
				var n := cur + d
				if not is_passable(n):
					continue
				var occ: Unit = units.get(n)
				if occ != null and occ.team != team and not tumble:
					continue
				var cost: int = e + step_cost(cur, n)
				if cost <= limit and (not best.has(n) or cost < best[n]):
					best[n] = cost
					prev[n] = cur
					buckets[cost].append(n)
	var costs := {}
	for c: Vector2i in best:
		if c != start and not units.has(c):
			costs[c] = ceili(float(best[c]) / stride)
	return {"costs": costs, "effort": best, "prev": prev}


func path_to(reach: Dictionary, dest: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var cur := dest
	while reach["prev"].has(cur):
		path.push_front(cur)
		cur = reach["prev"][cur]
	return path


# --- Terrain changes ------------------------------------------------------

## Apply fire to a cell: forests ignite, ice melts.
func apply_fire(c: Vector2i) -> String:
	match terrain[c]:
		Terrain.FOREST:
			terrain[c] = Terrain.BURNING
			burn_turns[c] = BURN_DURATION
			_changed(c)
			return "ignited"
		Terrain.ICE:
			terrain[c] = Terrain.WATER
			_changed(c)
			return "melted"
	return ""


## Called once per round: fires burn down to grass.
func tick_burning() -> void:
	for c: Vector2i in burn_turns.keys():
		burn_turns[c] -= 1
		if burn_turns[c] <= 0:
			burn_turns.erase(c)
			terrain[c] = Terrain.GRASS
			burnt[c] = true
			_changed(c)
