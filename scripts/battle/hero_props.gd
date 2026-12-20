class_name HeroProps
extends RefCounted
## Hats and weapons, modelled in code with MeshKit. (The Paladin's and Wizard's gear comes from Blender.)

# --- Head pieces: arrays of [mesh, material key], placed in rest-pose coordinates -------------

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


## Finish a staff from Blender: make its crystal glow and cast a little light.
static func lit_staff(n: Node3D, crystal: Node3D, color: Color, height: float) -> Node3D:
	n.set_meta("upright", true)
	(crystal.get_child(0) as MeshInstance3D).material_override = HeroKit.glow(color, 1.6)
	n.add_child(crystal)
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 0.3
	l.omni_range = 1.2
	l.position = Vector3(0, height, 0)
	n.add_child(l)
	return n
