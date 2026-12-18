class_name BattleGrid
extends Node3D
## The battlefield: terrain, elevation, who stands where, pathfinding, and tile visuals.
## Cells are Vector2i(x, z). Distances are Chebyshev (diagonals count as 1).

enum Terrain { GRASS, FOREST, ROCK, ICE, WATER, BURNING }

const WIDTH := 24
const DEPTH := 18
const STEP := 0.5  # world height per elevation level
const NO_CELL := Vector2i(-1, -1)
const BURN_DURATION := 2  # rounds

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
}

const DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

var terrain := {}     # Vector2i -> Terrain
var height := {}      # Vector2i -> int (-1 low ground .. 2 high ground)
var burn_turns := {}  # Vector2i -> int
var units := {}       # Vector2i -> Unit
var _tiles := {}      # Vector2i -> Node3D
var _los_cache := {}   # Vector4i(a, b) -> bool. Rocks never change, so this never goes stale.
var _cover_cache := {} # Vector4i(a, b) -> bool. Cleared whenever terrain changes (fire).


func generate() -> void:
	for x in WIDTH:
		for z in DEPTH:
			terrain[Vector2i(x, z)] = Terrain.GRASS
			height[Vector2i(x, z)] = 0
	# The left half (x 0-11) is authored by hand and mirrored onto the right, so both sides are fair.
	# Northern hill with a high crown.
	for x in range(6, 10):
		for z in range(2, 6):
			_set_mirrored(Vector2i(x, z), Terrain.GRASS, 1)
	for c: Vector2i in [Vector2i(7, 3), Vector2i(8, 3), Vector2i(7, 4), Vector2i(8, 4)]:
		_set_mirrored(c, Terrain.GRASS, 2)
	# Wooded southern hill.
	for x in range(5, 9):
		for z in range(12, 15):
			_set_mirrored(Vector2i(x, z), Terrain.FOREST if (x + z) % 3 == 0 else Terrain.GRASS, 1)
	# Central ridge: contested high ground on the far side of the pond.
	for x in range(10, 12):
		for z in range(13, 16):
			_set_mirrored(Vector2i(x, z), Terrain.GRASS, 1)
	_set_mirrored(Vector2i(11, 14), Terrain.GRASS, 2)
	# Forest belts.
	for c: Vector2i in [Vector2i(3, 7), Vector2i(3, 8), Vector2i(4, 8), Vector2i(3, 9),
			Vector2i(10, 1), Vector2i(10, 2), Vector2i(11, 1), Vector2i(4, 15), Vector2i(4, 16),
			Vector2i(3, 16), Vector2i(9, 9), Vector2i(9, 10), Vector2i(1, 2), Vector2i(2, 2)]:
		_set_mirrored(c, Terrain.FOREST, height[c])
	# Rocks.
	for c: Vector2i in [Vector2i(5, 9), Vector2i(4, 4), Vector2i(9, 7), Vector2i(2, 13), Vector2i(11, 4)]:
		_set_mirrored(c, Terrain.ROCK, 0)
	# Frozen pond in the middle: a ring of ice around open water.
	for x in range(10, 12):
		for z in range(7, 11):
			_set_mirrored(Vector2i(x, z), Terrain.ICE, -1)
	_set_mirrored(Vector2i(11, 8), Terrain.WATER, -1)
	_set_mirrored(Vector2i(11, 9), Terrain.WATER, -1)
	# A marshy inlet of shallow water on the south edge.
	for c: Vector2i in [Vector2i(8, 17), Vector2i(9, 17), Vector2i(9, 16), Vector2i(10, 17)]:
		_set_mirrored(c, Terrain.WATER, -1)
	for c: Vector2i in terrain:
		_build_tile(c)


func _set_mirrored(c: Vector2i, t: Terrain, h: int) -> void:
	for cell in [c, Vector2i(WIDTH - 1 - c.x, c.y)]:
		terrain[cell] = t
		height[cell] = h


# --- Geometry -------------------------------------------------------------

func top_y(c: Vector2i) -> float:
	return (height[c] + 2) * STEP


func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3(c.x, top_y(c), c.y)


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < WIDTH and c.y < DEPTH


func is_passable(c: Vector2i) -> bool:
	return in_bounds(c) and terrain[c] != Terrain.ROCK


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


## True unless a boulder stands between a and b.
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
			if Geometry2D.get_closest_point_to_segment(Vector2(c), pa, pb).distance_to(Vector2(c)) < BOULDER_RADIUS:
				clear = false
				break
		if not clear:
			break
	_los_cache[key] = clear
	return clear


## True when the target at b stands in a forest or directly behind one, as seen from a.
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
			if terrain[c] == Terrain.FOREST and dist(c, b) <= 1:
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

## Dijkstra from start within budget. Allies can be passed through but not stopped on;
## enemies block. Returns {"costs": {cell: cost} for valid destinations, "prev": {cell: cell}}.
func reachable(start: Vector2i, budget: int, team: int) -> Dictionary:
	var best := {start: 0}
	var prev := {}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var bi := 0
		for i in frontier.size():
			if best[frontier[i]] < best[frontier[bi]]:
				bi = i
		var cur: Vector2i = frontier[bi]
		frontier.remove_at(bi)
		for n in neighbors(cur):
			if not is_passable(n):
				continue
			var occ: Unit = units.get(n)
			if occ != null and occ.team != team:
				continue
			var cost: int = best[cur] + step_cost(cur, n)
			if cost > budget:
				continue
			if not best.has(n) or cost < best[n]:
				best[n] = cost
				prev[n] = cur
				if not frontier.has(n):
					frontier.append(n)
	var costs := {}
	for c: Vector2i in best:
		if c != start and not units.has(c):
			costs[c] = best[c]
	return {"costs": costs, "prev": prev}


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
			_build_tile(c)
			return "ignited"
		Terrain.ICE:
			terrain[c] = Terrain.WATER
			_build_tile(c)
			return "melted"
	return ""


## Called once per round: fires burn down to grass.
func tick_burning() -> void:
	for c: Vector2i in burn_turns.keys():
		burn_turns[c] -= 1
		if burn_turns[c] <= 0:
			burn_turns.erase(c)
			terrain[c] = Terrain.GRASS
			_build_tile(c)


# --- Visuals --------------------------------------------------------------

func _build_tile(c: Vector2i) -> void:
	_cover_cache.clear()
	if _tiles.has(c):
		_tiles[c].queue_free()
	var root := Node3D.new()
	root.position = Vector3(c.x, 0, c.y)
	add_child(root)
	_tiles[c] = root

	var t: Terrain = terrain[c]
	var top := top_y(c)
	var base_color: Color = INFO[t]["color"]
	if (c.x + c.y) % 2 == 0:
		base_color = base_color.lightened(0.06)
	var block := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.98, top, 0.98)
	block.mesh = box
	block.position.y = top / 2.0
	block.material_override = Mats.color(base_color, t == Terrain.BURNING)
	root.add_child(block)

	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1, top, 1)
	shape.shape = bs
	shape.position.y = top / 2.0
	body.add_child(shape)
	body.set_meta("cell", c)
	root.add_child(body)

	match t:
		Terrain.FOREST:
			for offset in [Vector3(-0.22, 0, -0.18), Vector3(0.2, 0, 0.2)]:
				_add_cone(root, offset + Vector3(0, top, 0), 0.28, 0.75, Color(0.14, 0.3, 0.14))
		Terrain.ROCK:
			var boulder := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.45
			sphere.height = 0.7
			boulder.mesh = sphere
			boulder.position.y = top + 0.25
			boulder.material_override = Mats.color(Color(0.5, 0.48, 0.46))
			root.add_child(boulder)
		Terrain.BURNING:
			for offset in [Vector3(-0.2, 0, -0.1), Vector3(0.15, 0, 0.2), Vector3(0.2, 0, -0.25)]:
				_add_cone(root, offset + Vector3(0, top, 0), 0.12, 0.45, Color(1.0, 0.55, 0.1), true)


func _add_cone(parent: Node3D, pos: Vector3, radius: float, h: float, col: Color, glow := false) -> void:
	var m := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = radius
	cone.height = h
	m.mesh = cone
	m.position = pos + Vector3(0, h / 2.0, 0)
	m.material_override = Mats.color(col, glow)
	parent.add_child(m)
