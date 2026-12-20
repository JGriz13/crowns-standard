class_name TerrainView
extends Node3D
## Draws the battlefield for a BattleGrid: one sculpted landscape per biome, with blended ground,
## cliffs, water, ice, lava, plants, rocks and ruins, plus scenery beyond the edge of the board.
## Purely visual: rules and picking only ever look at BattleGrid's data.

const TEX := "res://assets/textures/ground/"
const NATURE := "res://assets/models/nature/"
const PROPS := "res://assets/models/props/"
const BORDER := 8          # cells of scenery around the board
const SUB := 4             # ground mesh subdivisions per cell
const T := BattleGrid.Terrain

## Look of each biome. Ground entries are [texture, tint]. trees / plants / clutter are
## [model, height or size in tiles, weight]. leaf recolours foliage: [tint, grey-out amount].
const LOOKS := {
	"greenwood": {
		"base": ["leafy_grass", Color(0.92, 1.10, 0.66)], "rough": ["forest_leaves_02", Color(0.62, 0.62, 0.40)], "wash": 0.12,
		"forest": ["brown_mud_leaves_01", Color(0.6, 0.6, 0.45)], "rock": ["rocks_ground_05", Color(0.85, 0.85, 0.8)],
		"cliff": ["cliff_side", Color(0.9, 0.86, 0.78)],
		"trees": [["CommonTree_1", 1.7, 3], ["CommonTree_2", 1.75, 3], ["CommonTree_3", 1.9, 2], ["CommonTree_5", 1.7, 2], ["Pine_1", 1.8, 2], ["Pine_4", 2.0, 1]],
		"leaf": [Color(0.62, 0.82, 0.5), 0.35], "grass_tint": Color(0.46, 0.54, 0.24), "grass": 6,
		"plants": [["Fern_1", 0.2, 1], ["Bush_Common_Flowers", 0.36, 1], ["Flower_3_Group", 0.3, 2], ["Flower_4_Group", 0.32, 1], ["Clover_1", 0.22, 2], ["Mushroom_Common", 0.13, 1]],
		"rough_plants": [["Bush_Common_Flowers", 0.45, 2], ["Fern_1", 0.26, 3], ["Plant_1_Big", 0.35, 1]],
		"ruins": 0.15, "sun": Color(1.0, 0.92, 0.78), "sun_energy": 1.45, "sky": Color(0.42, 0.56, 0.78), "horizon": Color(0.75, 0.75, 0.68), "ambient": 0.75,
		"rim": 1.8, "stone": Color(0.60, 0.60, 0.52), "runes": Color(0.35, 0.95, 0.55), "road": ["dry_ground_rocks", Color(0.80, 0.86, 0.80)], "haze": Color(0.1, 0.14, 0.14), "motes": Color(1.0, 0.95, 0.6, 0.6),
		"shallow": Color(0.22, 0.45, 0.45, 0.45), "deep": Color(0.03, 0.15, 0.19, 0.97)},
	"autumn": {
		"base": ["leafy_grass", Color(1.22, 0.98, 0.54)], "rough": ["forest_leaves_02", Color(1.0, 0.62, 0.36)], "wash": 0.15,
		"forest": ["forest_leaves_02", Color(0.7, 0.36, 0.2)], "rock": ["rocks_ground_05", Color(0.9, 0.85, 0.75)],
		"cliff": ["rock_wall_10", Color(0.9, 0.82, 0.7)],
		"trees": [["TwistedTree_1", 1.8, 2], ["TwistedTree_2", 1.95, 2], ["TwistedTree_4", 1.95, 2], ["TwistedTree_5", 1.8, 2], ["CommonTree_3", 1.9, 2]],
		"leaf": [Color(0.62, 0.23, 0.07), 0.6], "grass_tint": Color(0.60, 0.46, 0.25), "grass": 6,
		"plants": [["Fern_1", 0.18, 1], ["Mushroom_Common", 0.15, 3], ["Mushroom_Laetiporus", 0.14, 1], ["Clover_2", 0.2, 1], ["Flower_4_Group", 0.3, 1]],
		"rough_plants": [["Bush_Common", 0.42, 2], ["Fern_1", 0.22, 2]],
		"ruins": 0.5, "sun": Color(1.0, 0.88, 0.70), "sun_energy": 1.6, "sky": Color(0.5, 0.5, 0.62), "horizon": Color(0.9, 0.7, 0.5), "ambient": 0.7,
		"rim": 1.6, "stone": Color(0.62, 0.55, 0.44), "runes": Color(1.0, 0.62, 0.2), "road": ["dry_ground_rocks", Color(0.72, 0.68, 0.60)], "haze": Color(0.16, 0.11, 0.085), "motes": Color(1.0, 0.55, 0.2, 0.9),
		"shallow": Color(0.3, 0.4, 0.36, 0.45), "deep": Color(0.07, 0.13, 0.14, 0.97)},
	"frost": {
		"base": ["snow_02", Color(1.12, 1.10, 1.08)], "rough": ["snow_field_aerial", Color(0.86, 0.90, 0.98)], "wash": 0.4,
		"forest": ["snow_02", Color(0.5, 0.56, 0.66)], "rock": ["rocks_ground_05", Color(0.75, 0.8, 0.88)],
		"cliff": ["marble_cliff_01", Color(0.62, 0.68, 0.78)],
		"trees": [["Pine_1", 1.8, 2], ["Pine_2", 1.8, 2], ["Pine_3", 1.8, 2], ["Pine_4", 2.1, 2], ["Pine_5", 1.9, 1]],
		"leaf": [Color(0.38, 0.52, 0.5), 0.3], "grass_tint": Color(0.75, 0.78, 0.72), "grass": 1, "snow": 0.75,
		"plants": [["Grass_Wispy_Short", 0.2, 2]], "rough_plants": [],
		"ruins": 0.2, "sun": Color(1.0, 0.98, 0.94), "sun_energy": 1.45, "sky": Color(0.6, 0.68, 0.8), "horizon": Color(0.78, 0.84, 0.92), "ambient": 0.6,
		"rim": 0.7, "stone": Color(0.50, 0.55, 0.63), "runes": Color(0.4, 0.8, 1.0), "road": ["brown_mud_02", Color(1.15, 1.15, 1.2)], "haze": Color(0.24, 0.3, 0.38), "motes": Color(1.0, 1.0, 1.0, 0.95), "snowfall": true, "glint": 1.0, "rock_tint": Color(0.74, 0.82, 0.95),
		"shallow": Color(0.2, 0.42, 0.52, 0.5), "deep": Color(0.02, 0.1, 0.18, 0.98)},
	"desert": {
		"base": ["aerial_sand", Color(1.16, 1.04, 0.76)], "rough": ["sand_03", Color(1.12, 0.94, 0.70)], "wash": 0.2,
		"forest": ["dry_ground_rocks", Color(0.75, 0.6, 0.42)], "rock": ["sandstone_cracks", Color(0.86, 0.80, 0.68)],
		"cliff": ["rock_face_03", Color(1.2, 0.82, 0.55)],
		"trees": [["DeadTree_1", 1.4, 2], ["DeadTree_2", 1.5, 2], ["DeadTree_4", 1.5, 1]], "bush_trees": true,
		"leaf": [Color(0.85, 0.75, 0.4), 0.6], "grass_tint": Color(0.5, 0.42, 0.2), "grass": 1,
		"plants": [["Plant_1", 0.3, 2], ["Grass_Wispy_Short", 0.25, 2]], "rough_plants": [["Grass_Wispy_Tall", 0.35, 1]],
		"rocks": "Rocks_Desert_Diffuse", "rock_tint": Color(0.82, 0.72, 0.60),
		"ruins": 0.6, "sun": Color(1.0, 0.9, 0.72), "sun_energy": 1.55, "sky": Color(0.5, 0.62, 0.8), "horizon": Color(0.95, 0.82, 0.62), "ambient": 0.65,
		"rim": 0.6, "stone": Color(0.86, 0.66, 0.46), "runes": Color(0.2, 0.9, 0.85), "road": ["dry_ground_rocks", Color(0.92, 0.90, 0.80)], "haze": Color(0.3, 0.23, 0.155), "motes": Color(1.0, 0.9, 0.7, 0.35),
		"shallow": Color(0.25, 0.6, 0.58, 0.4), "deep": Color(0.03, 0.28, 0.32, 0.96)},
	"fen": {
		"base": ["brown_mud_02", Color(2.0, 1.86, 1.60)], "rough": ["brown_mud_leaves_01", Color(0.62, 0.58, 0.46)], "wash": 0.45,
		"forest": ["forest_leaves_02", Color(0.5, 0.58, 0.4)], "rock": ["rocks_ground_05", Color(0.6, 0.68, 0.55)],
		"cliff": ["cliff_side", Color(0.55, 0.6, 0.45)],
		"trees": [["DeadTree_1", 1.8, 2], ["DeadTree_2", 1.9, 2], ["DeadTree_3", 2.0, 2], ["DeadTree_5", 2.1, 1], ["CommonTree_4", 1.8, 1]],
		"leaf": [Color(0.42, 0.5, 0.25), 0.5], "grass_tint": Color(0.46, 0.43, 0.27), "grass": 4,
		"plants": [["Fern_1", 0.2, 2], ["Mushroom_Common", 0.16, 3], ["Plant_7_Big", 0.35, 2], ["Grass_Wispy_Tall", 0.5, 4]],
		"rough_plants": [["Grass_Wispy_Tall", 0.5, 3], ["Plant_1_Big", 0.4, 1]],
		"rock_tint": Color(0.62, 0.7, 0.55), "ruins": 0.7, "sun": Color(0.96, 0.95, 0.86), "sun_energy": 1.4, "sky": Color(0.45, 0.5, 0.5), "horizon": Color(0.66, 0.68, 0.62), "ambient": 0.95,
		"rim": 0.9, "stone": Color(0.46, 0.50, 0.40), "runes": Color(0.55, 1.0, 0.35), "timber": true, "road": ["dry_ground_rocks", Color(0.55, 0.60, 0.56)], "haze": Color(0.15, 0.16, 0.14), "motes": Color(0.6, 1.0, 0.45, 1.0), "mist": Color(0.78, 0.8, 0.74, 0.2),
		"shallow": Color(0.16, 0.2, 0.09, 0.72), "deep": Color(0.02, 0.04, 0.025, 0.99)},
	"ash": {
		"base": ["dark_rock_02", Color(2.2, 2.12, 2.15)], "rough": ["burned_ground_01", Color(0.85, 0.8, 0.8)], "wash": 0.75,
		"forest": ["burned_ground_01", Color(0.5, 0.47, 0.49)], "rock": ["dark_rock_02", Color(1.1, 1.0, 1.0)],
		"cliff": ["dark_rock_02", Color(1.25, 1.1, 1.08)],
		"trees": [["DeadTree_1", 1.6, 2], ["DeadTree_3", 1.8, 2], ["DeadTree_4", 1.7, 2]], "bark": Color(0.2, 0.18, 0.18),
		"leaf": [Color(0.5, 0.35, 0.25), 0.9], "grass_tint": Color(0.3, 0.25, 0.22), "grass": 1,
		"plants": [], "rough_plants": [], "rocks": "Rocks_Desert_Diffuse", "rock_tint": Color(0.3, 0.32, 0.4),
		"ruins": 0.1, "sun": Color(1.0, 0.88, 0.80), "sun_energy": 1.6, "sky": Color(0.32, 0.26, 0.3), "horizon": Color(0.55, 0.42, 0.4), "ambient": 1.15,
		"rim": 2.6, "stone": Color(0.36, 0.33, 0.35), "runes": Color(1.0, 0.36, 0.12), "road": ["burned_ground_01", Color(0.95, 0.88, 0.86)], "haze": Color(0.075, 0.05, 0.05), "motes": Color(1.0, 0.45, 0.1, 1.0), "embers": true, "lava": true,
		"shallow": Color(0.2, 0.2, 0.2, 0.6), "deep": Color(0.05, 0.05, 0.05, 1.0)},
}

const WET := [T.WATER, T.ICE, T.DEEP, T.BRIDGE]
const LANDMARKS := "res://assets/models/landmarks/landmarks"

var grid: BattleGrid
var _look := {}
var _splat: Image
var _splat_tex: ImageTexture
var _road_tex: ImageTexture
var _towers := {}       # centre of each tower -> its mesh
var _props := {}        # cell -> Node3D holding its trees, rocks, ice or fire
var _faded := {}        # cells whose trees are faded because a unit stands there
var _scatter := {}      # model -> {mm: MultiMesh, cells: {cell: [instance indices]}}


func rebuild(p_grid: BattleGrid) -> void:
	grid = p_grid
	_look = LOOKS[grid.biome]
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_props.clear()
	_towers.clear()
	_faded.clear()
	_scatter.clear()
	_build_splat()
	_build_ground()
	_build_liquids()
	_scatter_plants()
	for c: Vector2i in grid.terrain:
		_dress(c)
	_build_border_props()
	_build_air()


## A cell's terrain changed (caught fire, burned out, melted).
func update_cell(c: Vector2i) -> void:
	_paint(c)
	_splat_tex.update(_splat)
	_dress(c)
	if grid.terrain[c] == T.BURNING:
		for k in _scatter:
			for i: int in _scatter[k]["cells"].get(c, []):
				_scatter[k]["mm"].set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(c.x, -5, c.y)))


## Fade trees on cells where units stand, so nobody disappears into the woods.
func fade_around(occupied: Dictionary) -> void:
	for c: Vector2i in _faded.keys():
		if not occupied.has(c):
			_set_fade(c, 0.0)
			_faded.erase(c)
	for c: Vector2i in occupied:
		if not _faded.has(c) and grid.terrain[c] in [T.FOREST, T.BURNING]:
			_set_fade(c, 0.6)
			_faded[c] = true


## Towers turn see-through while a unit stands behind them, whichever way the camera faces.
func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _towers.is_empty():
		return
	var away := -cam.global_basis.z
	var f := Vector2(away.x, away.z).normalized()
	for at: Vector2 in _towers:
		var hiding := false
		for c: Vector2i in grid.units:
			var d := Vector2(c) - at
			hiding = hiding or (d.dot(f) > 0.5 and d.dot(f) < 3.8 and absf(d.cross(f)) < 1.35)
		# Just over the shader's threshold: half its pixels go, with little of the ghostly tint.
		(_towers[at] as MeshInstance3D).set_instance_shader_parameter("ghost", 0.51 if hiding else 0.0)


func _set_fade(c: Vector2i, amount: float) -> void:
	if _props.has(c):
		for g: GeometryInstance3D in _props[c].find_children("*", "GeometryInstance3D", true, false):
			g.transparency = amount


# --- Materials ------------------------------------------------------------

static func _noise() -> NoiseTexture2D:
	return HeroKit.once("warp", func() -> NoiseTexture2D:
		var t := NoiseTexture2D.new()
		var n := FastNoiseLite.new()
		n.frequency = 0.02
		n.fractal_octaves = 4
		n.seed = 5
		t.noise = n
		t.seamless = true
		t.width = 512
		t.height = 512
		t.generate_mipmaps = true
		return t)


func _tex(key: String, kind: String) -> Texture2D:
	return load("%s%s_%s.jpg" % [TEX, _look[key][0], kind])


func _shader(name_: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/%s.gdshader" % name_)
	m.set_shader_parameter("warp", _noise())
	return m


## A nature model's meshes with this biome's materials applied. Returns [Mesh, native height].
func _model(name_: String) -> Array:
	return HeroKit.once("nature_%s_%s" % [grid.biome, name_], func() -> Array:
		var inst: Node3D = (load(NATURE + name_ + ".gltf") as PackedScene).instantiate()
		var mi: MeshInstance3D = inst.find_children("*", "MeshInstance3D", true, false)[0]
		var mesh: Mesh = mi.mesh.duplicate()
		var box := mesh.get_aabb()
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, _nature_material(mi.mesh.surface_get_material(s), box.size.y, name_))
		inst.free()
		return [mesh, box.size.y, maxf(box.size.x, box.size.z), box.position.y])


func _nature_material(src: StandardMaterial3D, h: float, model: String) -> Material:
	var n := src.resource_name
	var leafy := n.begins_with("Lea") or n == "Grass" or n == "Flowers"
	if not leafy:
		var m: StandardMaterial3D = src.duplicate()
		m.roughness = 0.9
		if n == "Rocks" or n == "PathRocks":
			m.albedo_color = _look.get("rock_tint", Color.WHITE)
			if _look.has("rocks") and n == "Rocks":
				m.albedo_texture = load(NATURE + _look["rocks"] + ".png")
		elif n.begins_with("Bark"):
			m.albedo_color = _look.get("bark", Color(0.6, 0.52, 0.45))
		return m
	var m := _shader("foliage")
	m.set_shader_parameter("tex", src.albedo_texture)
	m.set_shader_parameter("snow", _look.get("snow", 0.0))
	m.set_shader_parameter("stiff", h)
	var tree := "Tree" in model or "Pine" in model
	m.set_shader_parameter("wind", 0.035 if tree else 0.06)
	if n == "Flowers":
		m.set_shader_parameter("tint", Color.WHITE)
	elif n == "Grass":
		m.set_shader_parameter("tint", _look["grass_tint"] * 2.6)
		m.set_shader_parameter("gray", 1.0)
	else:
		m.set_shader_parameter("tint", _look["leaf"][0] * 1.35)
		m.set_shader_parameter("gray", _look["leaf"][1])
	return m


# --- Ground ---------------------------------------------------------------

func _build_splat() -> void:
	_splat = Image.create(BattleGrid.WIDTH + BORDER * 2, BattleGrid.DEPTH + BORDER * 2, false, Image.FORMAT_RGBA8)
	_splat.fill(Color(0, 0, 0, 0))
	for c: Vector2i in grid.terrain:
		_paint(c)
	_splat_tex = ImageTexture.create_from_image(_splat)
	var road := Image.create(_splat.get_width(), _splat.get_height(), false, Image.FORMAT_L8)
	for c: Vector2i in grid.map["road"]:
		road.set_pixel(c.x + BORDER, c.y + BORDER, Color.WHITE)
		if c.x in [0, BattleGrid.WIDTH - 1]:  # carry on into the distance
			for i in BORDER:
				road.set_pixel(i if c.x == 0 else road.get_width() - 1 - i, c.y + BORDER, Color.WHITE)
	_road_tex = ImageTexture.create_from_image(road)


func _paint(c: Vector2i) -> void:
	var w: Color = {T.ROUGH: Color(1, 0, 0, 0), T.FOREST: Color(0, 1, 0, 0), T.ROCK: Color(0, 0, 1, 0), T.BURNING: Color(0, 0, 0, 1),
		T.WATER: Color(0, 0, 0.8, 0), T.ICE: Color(0, 0, 0.8, 0), T.DEEP: Color(0, 0, 1, 0), T.BRIDGE: Color(0, 0, 1, 0), T.WALL: Color(0, 0, 0.35, 0)}.get(grid.terrain[c], Color(0, 0, 0, 0))
	if grid.terrain[c] == T.GRASS and grid.burnt.has(c):
		w = Color(0, 0, 0, 0.75)
	_splat.set_pixel(c.x + BORDER, c.y + BORDER, w)


## Height of the land itself: lake beds sit below their water line, scenery rolls gently.
func _land(c: Vector2i) -> float:
	if grid.terrain.has(c):
		if grid.terrain[c] == T.BRIDGE:  # the river bed runs on underneath
			return BattleGrid.STEP - 0.7
		var sunk: float = {T.WATER: 0.24, T.ICE: 0.24, T.DEEP: 0.7}.get(grid.terrain[c], 0.0)
		return grid.top_y(c) - sunk
	var edge := Vector2i(clampi(c.x, 0, BattleGrid.WIDTH - 1), clampi(c.y, 0, BattleGrid.DEPTH - 1))
	var away := maxi(absi(c.x - edge.x), absi(c.y - edge.y))
	if away <= 2 or grid.map.has("river"):
		if grid.height[edge] < 0:  # water at the edge of the board flows on out of sight
			return _land(edge)
	if away <= 2:
		return 2 * BattleGrid.STEP
	var h := hash(Vector2i(floori(c.x / 3.0), floori(c.y / 3.0)) + Vector2i(grid.map.get("seed", 0), 0)) % 5
	return (2 + (1 if h == 0 else 0) - (1 if h == 1 else 0)) * BattleGrid.STEP


func _build_ground() -> void:
	var top := SurfaceTool.new()
	var side := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	side.begin(Mesh.PRIMITIVE_TRIANGLES)
	var land := {}
	for x in range(-BORDER, BattleGrid.WIDTH + BORDER):
		for z in range(-BORDER, BattleGrid.DEPTH + BORDER):
			land[Vector2i(x, z)] = _land(Vector2i(x, z))
	var step := 1.0 / SUB
	for c: Vector2i in land:
		var y: float = land[c]
		top.set_normal(Vector3.UP)
		top.set_tangent(Plane(1, 0, 0, 1))
		for i in SUB:
			for j in SUB:
				var x0 := c.x - 0.5 + i * step
				var z0 := c.y - 0.5 + j * step
				for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					var gx := i + int(q.x)
					var gz := j + int(q.y)
					var lip: bool = (gx == 0 and land.get(c + Vector2i(-1, 0), y) < y - 0.3) or (gx == SUB and land.get(c + Vector2i(1, 0), y) < y - 0.3) \
						or (gz == 0 and land.get(c + Vector2i(0, -1), y) < y - 0.3) or (gz == SUB and land.get(c + Vector2i(0, 1), y) < y - 0.3)
					top.set_color(Color(1.0 if lip else 0.0, 0, 0))
					top.add_vertex(Vector3(x0 + q.x * step, y, z0 + q.y * step))
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var low: float = land.get(c + d, y - 2.0)
			if low >= y - 0.001:
				continue
			var out := Vector3(d.x, 0, d.y)
			var along := Vector3(-d.y, 0, d.x)  # so faces wind outward
			var mid := Vector3(c.x, 0, c.y) + out * 0.5
			var rows := maxi(1, roundi((y - low) * SUB))
			side.set_normal(out)
			side.set_tangent(Plane(along, 1))
			for i in SUB:
				for r in rows:
					for q: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
						var drop := (r + q.y) / rows * (y - low)
						side.set_uv(Vector2((i + q.x) * step, drop))
						side.add_vertex(mid + along * ((i + q.x) * step - 0.5) + Vector3(0, y - drop, 0))
	var ground := _shader("ground")
	for k in ["base", "rough", "forest", "rock"]:
		ground.set_shader_parameter("tex_" + k, _tex(k, "albedo"))
		ground.set_shader_parameter("nrm_" + k, _tex(k, "normal"))
		ground.set_shader_parameter("tint_" + k, _look[k][1])
	ground.set_shader_parameter("tex_char", load(TEX + "burned_ground_01_albedo.jpg"))
	ground.set_shader_parameter("nrm_char", load(TEX + "burned_ground_01_normal.jpg"))
	ground.set_shader_parameter("splat", _splat_tex)
	ground.set_shader_parameter("road", _road_tex)
	ground.set_shader_parameter("tex_road", _tex("road", "albedo"))
	ground.set_shader_parameter("nrm_road", _tex("road", "normal"))
	ground.set_shader_parameter("tint_road", _look["road"][1])
	ground.set_shader_parameter("wash", _look.get("wash", 0.0))
	ground.set_shader_parameter("glint", _look.get("glint", 0.0))
	var cliff := _shader("cliff")
	cliff.set_shader_parameter("tex_cliff", _tex("cliff", "albedo"))
	cliff.set_shader_parameter("nrm_cliff", _tex("cliff", "normal"))
	cliff.set_shader_parameter("tint_cliff", _look["cliff"][1])
	cliff.set_shader_parameter("tex_base", _tex("base", "albedo"))
	cliff.set_shader_parameter("tint_base", _look["base"][1])
	for m: ShaderMaterial in [ground, cliff]:
		m.set_shader_parameter("haze", _look["haze"])
		m.set_shader_parameter("border", float(BORDER))
		m.set_shader_parameter("board", Vector2(BattleGrid.WIDTH, BattleGrid.DEPTH))
	_mesh(self, top.commit(), ground)
	_mesh(self, side.commit(), cliff)


func _mesh(parent: Node3D, mesh: Mesh, mat: Material = null, shadows := true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	if mat:
		m.material_override = mat
	if not shadows:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


## Water (or lava) lies under every wet or frozen cell, spilling a little under the banks so the
## wobbly shoreline never shows a gap.
func _build_liquids() -> void:
	var water := SurfaceTool.new()
	var lava := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	lava.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := [false, false]
	var far := BORDER if grid.map.has("river") else 2
	for x in range(-far, BattleGrid.WIDTH + far):
		for z in range(-far, BattleGrid.DEPTH + far):
			var c := Vector2i(x, z)
			var e := Vector2i(clampi(x, 0, BattleGrid.WIDTH - 1), clampi(z, 0, BattleGrid.DEPTH - 1))
			var t: int = grid.terrain[e]
			if not t in WET:
				continue
			var molten: bool = t in [T.DEEP, T.BRIDGE] and _look.get("lava", false)
			any[1 if molten else 0] = true
			var st := lava if molten else water
			var y := (BattleGrid.STEP if t == T.BRIDGE else grid.top_y(e)) - (0.16 if molten else 0.07)
			st.set_normal(Vector3.UP)
			st.set_tangent(Plane(1, 0, 0, 1))
			var grow := {}
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				grow[d] = 0.5 if grid.terrain.get(c + d, t) in WET else 0.68
			var x0: float = x - grow[Vector2i(-1, 0)]
			var x1: float = x + grow[Vector2i(1, 0)]
			var z0: float = z - grow[Vector2i(0, -1)]
			var z1: float = z + grow[Vector2i(0, 1)]
			for p: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]:
				st.add_vertex(Vector3(p.x, y, p.y))
			if molten and (x + z) % 2 == 0 and grid.terrain.has(c):
				var l := OmniLight3D.new()
				l.light_color = Color(1.0, 0.42, 0.12)
				l.light_energy = 1.1
				l.omni_range = 2.8
				l.position = Vector3(x, y + 0.5, z)
				add_child(l)
	if any[0]:
		var m := _shader("water")
		m.set_shader_parameter("normal_a", HeroKit.grain_normal(0.03, 9))
		m.set_shader_parameter("normal_b", HeroKit.grain_normal(0.05, 10))
		m.set_shader_parameter("shallow", _look["shallow"])
		m.set_shader_parameter("deep", _look["deep"])
		m.set_shader_parameter("foam", 0.15 if grid.biome == "fen" else 0.6)
		_mesh(self, water.commit(), m, false)
	if any[1]:
		_mesh(self, lava.commit(), _shader("lava"), false)


# --- Things standing on cells ---------------------------------------------

func _rng(c: Vector2i) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([c, grid.map.get("seed", 0), grid.biome])
	return r


func _pick(list: Array, rng: RandomNumberGenerator) -> Array:
	var total := 0
	for e: Array in list:
		total += e[2]
	var roll := rng.randi() % maxi(1, total)
	for e: Array in list:
		roll -= e[2]
		if roll < 0:
			return e
	return list[0]


func _dress(c: Vector2i) -> void:
	if _props.has(c):
		_props[c].queue_free()
		_props.erase(c)
		_faded.erase(c)
	var t: int = grid.terrain[c]
	var prop: String = grid.map["props"].get(c, "")
	if not t in [T.FOREST, T.ROCK, T.ICE, T.BURNING, T.WALL, T.BRIDGE] and prop == "":
		return
	var root := Node3D.new()
	root.position = grid.cell_to_world(c)
	add_child(root)
	_props[c] = root
	var rng := _rng(c)
	match prop:
		"tower":
			_tower(root, c, rng)
			return
		"menhir":
			var k := rng.randi() % 3
			var turn := rng.randf() * TAU
			for part_: String in ["menhir%d" % k, "runes%d" % k]:
				_landmark(root, part_).rotation.y = turn
			return
		"altar":
			_landmark(root, "altar")
			_landmark(root, "altar_runes")
			var l := OmniLight3D.new()
			l.light_color = _look["runes"]
			l.light_energy = 0.5
			l.omni_range = 2.2
			l.position.y = 0.5
			root.add_child(l)
			return
	match t:
		T.WALL:
			_wall(root, c, rng)
		T.BRIDGE:
			var kind := "plank" if _look.get("timber", false) else "bridge"
			_landmark(root, kind + "_deck")
			for d: int in [1, -1]:
				if grid.terrain.get(c + Vector2i(0, d), -1) != T.BRIDGE:
					_landmark(root, kind + "_rail").rotation.y = 0.0 if d > 0 else PI
		T.FOREST:
			_trees(root, rng)
		T.ROCK:
			if rng.randf() < _look["ruins"]:
				_ruin(root, rng)
			else:
				_boulder(root, rng)
		T.ICE:
			var pm := BoxMesh.new()
			pm.size = Vector3(1.0, 0.07, 1.0)
			var m: ShaderMaterial = HeroKit.once("ice", func() -> ShaderMaterial:
				var s := _shader("ice")
				s.set_shader_parameter("normal_a", HeroKit.grain_normal(0.03, 9))
				return s)
			# Reach under the banks like the water does.
			var lo := Vector3(-0.5, 0, -0.5)
			var hi := Vector3(0.5, 0, 0.5)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not grid.terrain.get(c + d, T.ICE) in WET:
					lo += Vector3(minf(d.x, 0), 0, minf(d.y, 0)) * 0.18
					hi += Vector3(maxf(d.x, 0), 0, maxf(d.y, 0)) * 0.18
			pm.size = hi - lo + Vector3(0, 0.07, 0)
			_mesh(root, pm, m).position = (lo + hi) / 2.0 + Vector3(0, -0.04, 0)
		T.BURNING:
			for i in 2:
				var e: Array = _model(["DeadTree_1", "DeadTree_3"][i])
				var b := _mesh(root, e[0], HeroKit.matte(Color(0.06, 0.05, 0.05), 0.95, 1.0, 3.0))
				var k: float = rng.randf_range(0.9, 1.3) / e[1]
				b.scale = Vector3.ONE * k
				b.position = Vector3(rng.randf_range(-0.28, 0.28), -0.03, rng.randf_range(-0.28, 0.28))
				b.rotation.y = rng.randf() * TAU
			Fx.fire(root, Vector3.ZERO)


## A piece from tools/blender/landmarks.py, in this land's stone. Runes glow.
func _landmark(root: Node3D, name_: String) -> MeshInstance3D:
	var meshes: Dictionary = HeroKit.once("landmarks", func() -> Dictionary:
		var inst: Node = (load(LANDMARKS + ".glb") as PackedScene).instantiate()
		var out := {}
		for m: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			out[String(m.name)] = m.mesh
		inst.free()
		return out)
	var mat: Material = HeroKit.glow(_look["runes"], 1.6) if "runes" in name_ else HeroKit.baked(LANDMARKS, _look["stone"])
	if _look.has("snow") and not "runes" in name_:
		mat = HeroKit.once("snowy landmarks", func() -> Material:
			var m: ShaderMaterial = mat.duplicate()
			m.set_shader_parameter("snow", 1.0)
			return m)
	return _mesh(root, meshes[name_], mat)


## A pier in the middle of the tile, with an arm towards each neighbouring stretch of wall.
func _wall(root: Node3D, c: Vector2i, rng: RandomNumberGenerator) -> void:
	_landmark(root, "wall_pier")
	var arms: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
		if grid.terrain.get(c + d, -1) == T.WALL and grid.height[c + d] == grid.height[c]:
			arms.append(d)
	if arms.size() < 2:  # an end or a lone stretch: carry on in line, crumbling
		var d: Vector2i = -arms[0] if arms.size() == 1 else [Vector2i(1, 0), Vector2i(0, 1)][rng.randi() % 2]
		_arm(root, d, 2)
		if arms.is_empty():
			_arm(root, -d, 2)
	for d in arms:
		_arm(root, d, rng.randi() % 2)


func _arm(root: Node3D, d: Vector2i, version: int) -> void:
	_landmark(root, "wall_arm%d" % version).rotation.y = atan2(-d.y, d.x)


## Towers fill four tiles; the one with the other three to its right and below draws it.
func _tower(root: Node3D, c: Vector2i, rng: RandomNumberGenerator) -> void:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		if grid.map["props"].get(c + d, "") != "tower":
			return
	var m := _landmark(root, "tower")
	m.position = Vector3(0.5, -0.03, 0.5)
	m.rotation.y = rng.randi() % 4 * PI / 2.0 + rng.randf_range(-0.2, 0.2)
	_towers[Vector2(c) + Vector2(0.5, 0.5)] = m


## Two or three trees pushed towards the edges of the cell, leaving room for someone to stand.
func _trees(root: Node3D, rng: RandomNumberGenerator) -> void:
	var n := rng.randi_range(2, 3)
	var turn := rng.randf() * TAU
	for i in n:
		var e := _pick(_look["trees"], rng)
		var mdl := _model(e[0])
		var m := _mesh(root, mdl[0])
		var h: float = e[1] * rng.randf_range(0.75, 1.1) * (1.0 if i == 0 else 0.78)
		m.scale = Vector3.ONE * h / mdl[1]
		var a := turn + TAU * i / n + rng.randf_range(-0.3, 0.3)
		m.position = Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.27, 0.36) + Vector3(0, -0.04, 0)
		m.rotation = Vector3(rng.randf_range(-0.06, 0.06), rng.randf() * TAU, rng.randf_range(-0.06, 0.06))
	if _look.get("bush_trees", false):
		for i in 3:
			_place(root, "Bush_Common", rng.randf_range(0.32, 0.5), rng)


func _place(root: Node3D, name_: String, height: float, rng: RandomNumberGenerator, spread := 0.36) -> MeshInstance3D:
	var mdl := _model(name_)
	var m := _mesh(root, mdl[0])
	m.scale = Vector3.ONE * height / mdl[1]
	m.position = Vector3(rng.randf_range(-spread, spread), -0.02, rng.randf_range(-spread, spread))
	m.rotation.y = rng.randf() * TAU
	return m


func _boulder(root: Node3D, rng: RandomNumberGenerator) -> void:
	var mdl := _model("Rock_Medium_%d" % rng.randi_range(1, 3))
	var m := _mesh(root, mdl[0])
	var k := rng.randf_range(0.98, 1.12) / float(mdl[2])
	m.scale = Vector3(k, rng.randf_range(0.85, 1.1) / float(mdl[1]), k)
	m.rotation.y = rng.randf() * TAU
	m.position.y = -0.06
	for i in 3:
		var a := rng.randf() * TAU
		var r := _place(root, "Rock_Medium_%d" % rng.randi_range(1, 3), rng.randf_range(0.12, 0.24), rng)
		r.position = Vector3(cos(a), 0, sin(a)) * 0.42 + Vector3(0, -0.03, 0)


## A broken column on a worn plinth, with rubble.
func _ruin(root: Node3D, rng: RandomNumberGenerator) -> void:
	var stone: StandardMaterial3D = HeroKit.once("ruin" + grid.biome, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(TEX + "rock_wall_10_albedo.jpg" if grid.biome != "desert" else TEX + "sandstone_cracks_albedo.jpg")
		m.normal_enabled = true
		m.normal_texture = load(TEX + "sandstone_cracks_normal.jpg")
		m.albedo_color = _look.get("rock_tint", Color.WHITE) * 1.15
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.9
		m.roughness = 0.95
		return m)
	var kind := rng.randi() % 4
	var tall: float = [1.35, 1.1, 0.85, 1.5][kind]
	var shaft: Mesh = HeroKit.once("column%d" % kind, func() -> Mesh:
		return MeshKit.lathe([Vector2(0.34, 0.0), Vector2(0.34, 0.1), Vector2(0.29, 0.14), Vector2(0.25, 0.2), Vector2(0.235, tall * 0.6), Vector2(0.225, tall), Vector2(0.0, tall - 0.06)], 40, 1.0,
			func(a: float, v: float) -> float: return (0.014 * cos(a * 14.0) if v > 0.42 and v < 0.95 else 0.0),
			func(p: Vector3, v: float) -> Vector3: return p + Vector3(0, (0.13 * sin(atan2(p.x, p.z) * 2.0 + kind) + 0.05 * sin(atan2(p.x, p.z) * 5.0)) * smoothstep(0.66, 0.84, v), 0)))
	var m := _mesh(root, shaft, stone)
	m.rotation = Vector3(rng.randf_range(-0.05, 0.05), rng.randf() * TAU, rng.randf_range(-0.05, 0.05))
	m.position.y = -0.05
	var plinth := BoxMesh.new()
	plinth.size = Vector3(0.82, 0.12, 0.82)
	_mesh(root, plinth, stone).rotation.y = rng.randf_range(-0.12, 0.12)
	for i in 3:
		var a := rng.randf() * TAU
		_place(root, "Rock_Medium_%d" % rng.randi_range(1, 3), rng.randf_range(0.1, 0.18), rng).position = Vector3(cos(a) * 0.43, 0, sin(a) * 0.43)


# --- Scatter --------------------------------------------------------------

## Grass, flowers and stones as instanced meshes: thousands of them for a handful of draw calls.
func _scatter_plants() -> void:
	var bag := {}  # model -> [[cell, Transform3D, shade]]
	var add := func(name_: String, c: Vector2i, at: Vector3, height: float, rng: RandomNumberGenerator) -> void:
		var mdl := _model(name_)
		var k: float = height / maxf(mdl[1], 0.01) if not name_.begins_with("Plant_7") else height / mdl[2]
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12))).scaled(Vector3.ONE * k * rng.randf_range(0.75, 1.2))
		if not bag.has(name_):
			bag[name_] = []
		bag[name_].append([c, Transform3D(b, at), rng.randf_range(0.8, 1.12)])
	for x in range(-BORDER + 1, BattleGrid.WIDTH + BORDER - 1):
		for z in range(-BORDER + 1, BattleGrid.DEPTH + BORDER - 1):
			var c := Vector2i(x, z)
			var rng := _rng(c + Vector2i(500, 0))
			var on := grid.terrain.has(c)
			var t: int = grid.terrain[c] if on else T.GRASS
			if not on and _land(c) < BattleGrid.STEP * 1.5:
				continue
			var y := _land(c) - 0.02
			var spot := func(spread: float) -> Vector3: return Vector3(x + rng.randf_range(-spread, spread), y, z + rng.randf_range(-spread, spread))
			if on and (grid.map["road"].has(c) or grid.map["props"].has(c)):
				continue
			if t in [T.GRASS, T.FOREST, T.ROUGH, T.WALL]:
				# Patchy cover: lush in places, bare in others.
				var lush := 0.5 + 0.5 * sin(x * 0.9 + sin(z * 0.7) * 2.0) * cos(z * 0.8)
				var blades := int(_look["grass"] * (0.35 + lush) * (1.6 if t == T.ROUGH else 1.0))
				for i in blades:
					add.call(["Grass_Common_Short", "Grass_Common_Short", "Grass_Wispy_Short", "Grass_Common_Tall"][rng.randi() % 4], c, spot.call(0.5), rng.randf_range(0.12, 0.22) * (1.5 if t == T.ROUGH else 1.0), rng)
				if not _look["plants"].is_empty() and rng.randf() < (0.22 if t == T.GRASS else 0.5):
					var e := _pick(_look["plants"], rng)
					add.call(e[0], c, spot.call(0.42), e[1], rng)
			if t == T.ROUGH:
				for i in 2:
					if not _look["rough_plants"].is_empty():
						var e := _pick(_look["rough_plants"], rng)
						add.call(e[0], c, spot.call(0.4), e[1], rng)
				for i in 3 if _look["rough_plants"].is_empty() else 1:
					add.call("Rock_Medium_%d" % rng.randi_range(1, 3), c, spot.call(0.42), rng.randf_range(0.06, 0.13), rng)
			if rng.randf() < 0.3 and not t in [T.DEEP, T.BRIDGE]:
				add.call("Pebble_Round_%d" % rng.randi_range(1, 5), c, spot.call(0.45) + Vector3(0, 0.02, 0), rng.randf_range(0.025, 0.05), rng)
			# Fallen stones break up the line at the foot of each cliff.
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if grid.terrain.has(c + d) and on and grid.height[c + d] > grid.height[c] and not t in [T.DEEP, T.BRIDGE] and grid.terrain[c + d] != T.BRIDGE and rng.randf() < 0.75:
					var side := Vector3(d.x, 0, d.y)
					var along := Vector3(d.y, 0, d.x)
					add.call("Rock_Medium_%d" % rng.randi_range(1, 3), c, Vector3(x, y, z) + side * 0.47 + along * rng.randf_range(-0.42, 0.42), rng.randf_range(0.12, 0.3), rng)
	for name_: String in bag:
		var list: Array = bag[name_]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _model(name_)[0]
		mm.instance_count = list.size()
		var cells := {}
		for i in list.size():
			mm.set_instance_transform(i, list[i][1])
			mm.set_instance_color(i, Color.WHITE * float(list[i][2]))
			var c: Vector2i = list[i][0]
			if not cells.has(c):
				cells[c] = []
			cells[c].append(i)
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		if name_.begins_with("Grass") or name_.begins_with("Pebble"):
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_scatter[name_] = {"mm": mm, "cells": cells}


## Trees and rocks beyond the board. The first two rings stay low so they never hide a unit.
func _build_border_props() -> void:
	for x in range(-BORDER + 1, BattleGrid.WIDTH + BORDER - 1):
		for z in range(-BORDER + 1, BattleGrid.DEPTH + BORDER - 1):
			var c := Vector2i(x, z)
			if grid.terrain.has(c):
				continue
			var away := maxi(maxi(-x, x - BattleGrid.WIDTH + 1), maxi(-z, z - BattleGrid.DEPTH + 1))
			if away > 5 or _land(c) < BattleGrid.STEP * 1.5:
				continue
			var rng := _rng(c)
			var root := Node3D.new()
			root.position = Vector3(x, _land(c), z)
			if away >= 3 and rng.randf() < 0.3:
				_trees(root, rng)
			elif rng.randf() < 0.07:
				_place(root, "Rock_Medium_%d" % rng.randi_range(1, 3), rng.randf_range(0.3, 0.6 if away < 3 else 1.1), rng)
			if root.get_child_count() > 0:
				add_child(root)


# --- Air ------------------------------------------------------------------

## Drifting motes to suit the place: pollen, leaves, snow, fireflies or embers. And mist.
func _build_air() -> void:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.05
	p.mesh = quad
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_dot()
	p.material_override = m
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(BattleGrid.WIDTH / 2.0 + 4, 1.5, BattleGrid.DEPTH / 2.0 + 4)
	p.position = Vector3(BattleGrid.WIDTH / 2.0, 2.2, BattleGrid.DEPTH / 2.0)
	p.amount = 90
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.gravity = Vector3(0.02, 0.01, 0.02)
	p.direction = Vector3(1, 0.1, 0.4)
	p.spread = 60.0
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.25
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var ramp := Gradient.new()
	var col: Color = _look["motes"]
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	ramp.colors = PackedColorArray([Color(col, 0.0), col, col, Color(col, 0.0)])
	p.color_ramp = ramp
	if _look.get("snowfall", false):
		p.amount = 700
		p.position.y = 7.0
		p.emission_box_extents.y = 0.5
		p.gravity = Vector3(0.05, -0.12, 0.05)
		p.direction = Vector3(0.3, -1, 0.2)
		p.spread = 15.0
		p.initial_velocity_min = 0.4
		p.initial_velocity_max = 0.8
	elif _look.get("embers", false):
		p.amount = 220
		p.position.y = 0.8
		p.gravity = Vector3(0.04, 0.12, 0.02)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	if _look.has("mist"):
		for i in 5:
			var sheet := QuadMesh.new()
			sheet.size = Vector2(16, 11)
			sheet.orientation = PlaneMesh.FACE_Y
			var fog := StandardMaterial3D.new()
			fog.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			fog.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fog.albedo_color = _look["mist"]
			fog.albedo_texture = _soft_dot()
			fog.proximity_fade_enabled = true
			fog.proximity_fade_distance = 0.6
			var q := _mesh(self, sheet, fog, false)
			q.position = Vector3([4, 18, 11, 6, 20][i], 1.15 + i * 0.07, [4, 5, 10, 15, 14][i])
			var tw := q.create_tween().set_loops()
			tw.tween_property(q, "position:x", q.position.x + 2.5, 14.0 + i * 2.0).set_trans(Tween.TRANS_SINE)
			tw.tween_property(q, "position:x", q.position.x, 14.0 + i * 2.0).set_trans(Tween.TRANS_SINE)


static func _soft_dot() -> GradientTexture2D:
	return HeroKit.once("dot", func() -> GradientTexture2D:
		var t := GradientTexture2D.new()
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		t.gradient = g
		return t)


## Point a scene's environment and sun at this biome's light.
static func light(biome: String, env: Environment, sun: DirectionalLight3D) -> void:
	var k: Dictionary = LOOKS[biome]
	env.background_color = k["haze"]
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	sky.sky_top_color = k["sky"]
	sky.sky_horizon_color = k["horizon"]
	sky.ground_horizon_color = k["horizon"] * 0.6
	sky.ground_bottom_color = k["haze"]
	env.ambient_light_energy = k["ambient"]
	sun.light_color = k["sun"]
	sun.light_energy = k["sun_energy"]
