class_name HeroProps
extends RefCounted
## Hats and weapons, modelled in code with MeshKit. (The Paladin's gear comes from Blender.)

# --- Head pieces: arrays of [mesh, material key], placed in rest-pose coordinates -------------

## A tall, crumpled wizard's hat.
static func hat() -> Array:
	var slump := func(p: Vector3, _v: float) -> Vector3:
		var k := pow(maxf(0.0, (p.y - 1.8) / 0.42), 2.0)
		return Vector3(p.x + k * 0.05, p.y - k * 0.07, p.z - k * 0.2 - 0.01)
	var cone := MeshKit.lathe([Vector2(0.122, 1.765), Vector2(0.118, 1.82), Vector2(0.092, 1.92), Vector2(0.066, 2.02), Vector2(0.05, 2.1), Vector2(0.022, 2.18), Vector2(0.0, 2.24)], 24, 1.1,
		func(a: float, v: float) -> float: return 0.006 * sin(v * 26.0 + a) * (1.0 - v) + 0.003 * sin(a * 5.0), slump)
	var brim := MeshKit.sheet(36, 4, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var r := lerpf(0.335, 0.1, v)
		var droop := (1.0 - v) * (0.035 * sin(a * 2.0 + 0.6) - 0.045 + 0.02 * sin(a * 3.0))
		return Vector3(sin(a) * r, 1.79 + droop, cos(a) * r * 1.06 - 0.01))
	var band := MeshKit.lathe([Vector2(0.121, 1.795), Vector2(0.126, 1.8), Vector2(0.122, 1.83), Vector2(0.115, 1.835)], 24, 1.1)
	return [[cone, "felt"], [brim, "felt"], [band, "band"], [box(Vector3(0.035, 0.042, 0.012), Vector3(0, 1.815, 0.137)), "band"]]


## Branching antlers rising from a braided vine circlet.
static func antlers() -> Array:
	var out := []
	for s: float in [-1.0, 1.0]:
		var m := Vector3(s, 1, 1)
		var main := [Vector3(0.05, 1.755, 0.01), Vector3(0.1, 1.83, -0.01), Vector3(0.17, 1.9, -0.04), Vector3(0.2, 2.0, -0.05), Vector3(0.175, 2.1, -0.02)]
		var forks := [[Vector3(0.115, 1.845, -0.015), Vector3(0.12, 1.91, 0.05), Vector3(0.11, 1.965, 0.085)],
			[Vector3(0.175, 1.91, -0.04), Vector3(0.245, 1.96, -0.03), Vector3(0.275, 2.03, 0.0)],
			[Vector3(0.2, 1.99, -0.05), Vector3(0.24, 2.05, -0.1), Vector3(0.25, 2.12, -0.12)]]
		out.append([MeshKit.tube(main.map(func(p: Vector3) -> Vector3: return p * m), [0.016, 0.015, 0.013, 0.01, 0.003]), "bone"])
		for f: Array in forks:
			out.append([MeshKit.tube(f.map(func(p: Vector3) -> Vector3: return p * m), [0.011, 0.008, 0.002], 6), "bone"])
	var ring := []
	for i in 25:
		var a := TAU * i / 24.0
		ring.append(Vector3(sin(a) * 0.102, 1.735 + 0.008 * sin(a * 5.0), cos(a) * 0.118 - 0.01))
	out.append([MeshKit.tube(ring, ring.map(func(_p: Vector3) -> float: return 0.011), 6), "vine"])
	return out


static func box(size: Vector3, at: Vector3, rot := Vector3.ZERO) -> ArrayMesh:
	var st := SurfaceTool.new()
	var b := BoxMesh.new()
	b.size = size
	st.append_from(b, 0, Transform3D(Basis.from_euler(rot), at))
	return st.commit()


# --- Held things: the grip is at the origin and the business end points up +Y -----------------

static func _part(parent: Node3D, mesh: Mesh, mat: Material, at := Vector3.ZERO) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	parent.add_child(m)


static func _tube(key: String, points: Array, radii: Array, segs := 8) -> Mesh:
	return HeroKit.once(key, func() -> Mesh: return MeshKit.tube(points, radii, segs))


## A double-edged blade: diamond cross-section, tapering to a point.
static func _blade(key: String, length: float, width: float, thick: float) -> Mesh:
	return HeroKit.once(key, func() -> Mesh:
		return MeshKit.sheet(4, 10, func(u: float, v: float) -> Vector3:
			var k := (1.0 - 0.25 * v) * (1.0 if v < 0.82 else maxf(0.0, (1.0 - v) / 0.18))
			var a := u * TAU
			return Vector3(cos(a) * width * k, v * length, sin(a) * thick * k)))


static func dagger() -> Node3D:
	var n := Node3D.new()
	_part(n, _blade("dagger_blade", 0.3, 0.022, 0.006), HeroKit.metal(Color(0.8, 0.84, 0.9), 0.18), Vector3(0, 0.06, 0))
	_part(n, _tube("dagger_grip", [Vector3(0, -0.08, 0), Vector3(0, 0, 0), Vector3(0, 0.05, 0)], [0.015, 0.014, 0.012]), HeroKit.matte(Color(0.08, 0.07, 0.08), 0.6, 1.0, 20.0))
	_part(n, _tube("dagger_guard", [Vector3(-0.05, 0.045, 0), Vector3(0, 0.055, 0), Vector3(0.05, 0.075, 0)], [0.007, 0.012, 0.007]), HeroKit.metal(Color(0.5, 0.5, 0.55), 0.4))
	return n


## A staff whose head claws around a glowing crystal.
static func staff(color: Color, gnarled: bool) -> Node3D:
	var n := Node3D.new()
	n.set_meta("upright", true)
	var wood := HeroKit.matte(Color(0.33, 0.21, 0.12) if gnarled else Color(0.24, 0.14, 0.1), 0.75, 1.2, 8.0)
	var pts := []
	var rad := []
	for i in 25:
		var v := i / 24.0
		var k := 0.02 if gnarled else 0.005
		pts.append(Vector3(sin(v * 9.0) * k, lerpf(-0.86, 0.72, v), cos(v * 7.0) * k))
		rad.append((0.016 + 0.008 * v) * (1.0 + (0.25 * sin(v * 31.0) if gnarled else 0.0)))
	_part(n, _tube("staff%s" % gnarled, pts, rad, 9), wood)
	var claws := 4 if gnarled else 3
	for i in claws:
		var a := TAU * i / claws
		var d := Vector3(sin(a), 0, cos(a))
		_part(n, _tube("claw%s%d" % [gnarled, i], [Vector3(0, 0.7, 0), d * 0.055 + Vector3(0, 0.75, 0), d * 0.075 + Vector3(0, 0.83, 0),
			d.rotated(Vector3.UP, 0.6) * 0.045 + Vector3(0, 0.92, 0)], [0.02, 0.016, 0.012, 0.003], 7), wood if gnarled else HeroKit.metal(HeroKit.GOLD))
	var gem := SphereMesh.new()
	gem.radius = 0.046
	gem.height = 0.13
	gem.radial_segments = 6
	gem.rings = 3
	_part(n, gem, HeroKit.glow(color, 1.6), Vector3(0, 0.83, 0))
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 0.3
	l.omni_range = 1.2
	l.position = Vector3(0, 0.83, 0)
	n.add_child(l)
	return n


## Held like a pistol: the grip runs along Y and the bolt flies towards -Z.
static func crossbow() -> Node3D:
	var n := Node3D.new()
	n.set_meta("aim", true)
	var wood := HeroKit.matte(Color(0.36, 0.22, 0.12), 0.6, 0.8, 8.0)
	var steel := HeroKit.metal(Color(0.55, 0.57, 0.62), 0.35)
	_part(n, _tube("xbow_stock", [Vector3(0, 0.02, 0.16), Vector3(0, 0.045, 0.05), Vector3(0, 0.06, -0.1), Vector3(0, 0.065, -0.3), Vector3(0, 0.065, -0.42)], [0.03, 0.022, 0.024, 0.02, 0.016]), wood)
	_part(n, _tube("xbow_grip", [Vector3(0, -0.07, 0.02), Vector3(0, 0.0, 0.005), Vector3(0, 0.05, 0)], [0.017, 0.016, 0.018]), wood)
	var pts := []
	var rad := []
	for i in 13:
		var x := (i / 12.0 - 0.5) * 2.0
		pts.append(Vector3(x * 0.27, 0.07, -0.4 + x * x * 0.14 - pow(absf(x), 6.0) * 0.04))
		rad.append(lerpf(0.016, 0.006, absf(x)))
	_part(n, _tube("xbow_bow", pts, rad, 7), steel)
	_part(n, _tube("xbow_string", [Vector3(-0.265, 0.07, -0.3), Vector3(0, 0.083, -0.13), Vector3(0.265, 0.07, -0.3)], [0.0025, 0.003, 0.0025], 4), HeroKit.matte(Color(0.8, 0.75, 0.6)))
	_part(n, _tube("xbow_bolt", [Vector3(0, 0.088, -0.13), Vector3(0, 0.088, -0.46), Vector3(0, 0.088, -0.465), Vector3(0, 0.088, -0.52)], [0.005, 0.005, 0.012, 0.0], 6), steel)
	return n


static func quiver(team: Color) -> Node3D:
	var n := Node3D.new()
	_part(n, HeroKit.once("quiver", func() -> Mesh: return MeshKit.lathe([Vector2(0.0, -0.24), Vector2(0.045, -0.24), Vector2(0.052, 0.0), Vector2(0.062, 0.2), Vector2(0.05, 0.2)], 14)),
		HeroKit.matte(Color(0.34, 0.19, 0.1), 0.65, 0.9, 9.0))
	for i in 7:
		var a := TAU * i / 7.0
		var off := Vector3(sin(a), 0, cos(a)) * (0.032 if i > 0 else 0.0)
		var top := off * 1.15 + Vector3(0, 0.31 + 0.02 * (i % 3), 0)
		_part(n, _tube("bolt%d" % i, [off, top], [0.005, 0.005], 5), HeroKit.matte(Color(0.6, 0.45, 0.28)))
		for k in 2:
			_part(n, HeroKit.once("fletch%d%d" % [i, k], func() -> Mesh: return box(Vector3(0.028, 0.06, 0.003), top - Vector3(0, 0.02, 0), Vector3(0, a + k * PI / 2.0, 0))), HeroKit.matte(team.lightened(0.2)))
	return n
