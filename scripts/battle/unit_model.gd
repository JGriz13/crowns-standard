class_name UnitModel
extends Node3D
## Procedural low-poly figure for each class, assembled from primitives.
## Faces -Z, feet at y = 0, about 1.2 units tall. Team colour goes on cloth
## (robes, tabards, cloaks) so sides read at a glance; class identity comes from silhouette.
## Placeholder until real models exist: swap create() for loading a .glb per class.

const SKIN := Color(0.93, 0.76, 0.62)
const STEEL := Color(0.74, 0.76, 0.8)
const DARK := Color(0.2, 0.2, 0.22)
const WOOD := Color(0.42, 0.28, 0.15)
const LEATHER := Color(0.38, 0.25, 0.14)
const GOLD := Color(0.95, 0.78, 0.3)
const WHITE := Color(0.93, 0.92, 0.88)

var team_color := Color.WHITE
var _phase := 0.0
var _time := 0.0


static func create(type_id: String, p_team_color: Color) -> UnitModel:
	var m := UnitModel.new()
	m.team_color = p_team_color
	m._phase = randf() * TAU
	match type_id:
		"wizard": m._wizard()
		"cleric": m._cleric()
		"paladin": m._paladin()
		"ranger": m._ranger()
		"druid": m._druid()
		"wolf": m._wolf()
	return m


## Gentle idle "breathing" so the board feels alive.
func _process(delta: float) -> void:
	_time += delta
	scale.y = 1.0 + sin(_time * 2.2 + _phase) * 0.012


# --- Classes --------------------------------------------------------------

func _wizard() -> void:
	var robe := team_color.darkened(0.15)
	_part(_cyl(0.13, 0.3, 0.7), robe, Vector3(0, 0.35, 0))                      # robe
	_part(_cyl(0.135, 0.135, 0.05), GOLD, Vector3(0, 0.5, 0))                    # belt
	_arms(robe)
	_part(_sphere(0.12), SKIN, Vector3(0, 0.82, 0))                              # head
	_part(_cyl(0.1, 0.0, 0.3), WHITE, Vector3(0, 0.66, -0.08), Vector3(12, 0, 0))  # beard
	_part(_cyl(0.27, 0.27, 0.03), Color(0.3, 0.22, 0.55), Vector3(0, 0.93, 0))   # hat brim
	_part(_cyl(0.0, 0.15, 0.45), Color(0.3, 0.22, 0.55), Vector3(0, 1.15, 0.03), Vector3(-14, 0, 0))
	_part(_cyl(0.155, 0.155, 0.04), GOLD, Vector3(0, 0.96, 0))                   # hat band
	_part(_cyl(0.022, 0.028, 1.25), WOOD, Vector3(0.27, 0.62, -0.04))            # staff
	_part(_sphere(0.08), Color(0.65, 0.45, 1.0), Vector3(0.27, 1.3, -0.04), Vector3.ZERO, true)  # orb


func _cleric() -> void:
	_part(_cyl(0.14, 0.29, 0.7), WHITE, Vector3(0, 0.35, 0))                     # vestments
	_part(_box(Vector3(0.17, 0.52, 0.03)), team_color, Vector3(0, 0.42, -0.2), Vector3(-12, 0, 0))  # stole
	_part(_cyl(0.145, 0.145, 0.05), GOLD, Vector3(0, 0.55, 0))
	_arms(WHITE)
	_part(_sphere(0.12), SKIN, Vector3(0, 0.82, 0))
	_part(_cyl(0.07, 0.11, 0.24), WHITE, Vector3(0, 1.02, 0))                    # mitre
	_part(_box(Vector3(0.03, 0.22, 0.2)), GOLD, Vector3(0, 1.02, 0))
	_part(_sphere(0.05), GOLD, Vector3(0, 0.66, -0.15), Vector3.ZERO, true)       # holy symbol
	_part(_cyl(0.018, 0.018, 0.4), WOOD, Vector3(0.25, 0.42, -0.1), Vector3(-35, 0, 0))  # mace
	_part(_sphere(0.07), STEEL, Vector3(0.25, 0.58, -0.22))
	for a in 4:
		var dir := Vector3(cos(a * PI / 2.0), 0, sin(a * PI / 2.0)) * 0.065
		_part(_cyl(0.0, 0.025, 0.06), STEEL, Vector3(0.25, 0.58, -0.22) + dir, Vector3(0, 0, 90).rotated(Vector3.UP, a * PI / 2.0))


func _paladin() -> void:
	_legs(STEEL)
	_part(_box(Vector3(0.36, 0.38, 0.22)), STEEL, Vector3(0, 0.56, 0))           # breastplate
	_part(_box(Vector3(0.26, 0.46, 0.03)), team_color, Vector3(0, 0.5, -0.12))   # tabard
	_part(_box(Vector3(0.07, 0.24, 0.035)), GOLD, Vector3(0, 0.56, -0.135))      # tabard cross
	_part(_box(Vector3(0.18, 0.06, 0.035)), GOLD, Vector3(0, 0.6, -0.135))
	_part(_box(Vector3(0.36, 0.62, 0.03)), team_color.darkened(0.3), Vector3(0, 0.45, 0.14), Vector3(8, 0, 0))  # cape
	_arms(STEEL, 0.23)
	for side in [-1.0, 1.0]:
		_part(_sphere(0.1), STEEL, Vector3(0.21 * side, 0.74, 0))                 # pauldrons
	_part(_cyl(0.13, 0.14, 0.24), STEEL, Vector3(0, 0.88, 0))                    # helm
	_part(_box(Vector3(0.2, 0.03, 0.02)), DARK, Vector3(0, 0.88, -0.135))        # visor slit
	_part(_box(Vector3(0.05, 0.14, 0.24)), team_color, Vector3(0, 1.05, 0.02))   # plume
	# Kite shield on the left arm.
	_part(_box(Vector3(0.3, 0.38, 0.04)), team_color, Vector3(-0.3, 0.5, -0.08))
	_part(_box(Vector3(0.32, 0.4, 0.03)), GOLD, Vector3(-0.3, 0.5, -0.065))
	_part(_box(Vector3(0.05, 0.24, 0.02)), GOLD, Vector3(-0.3, 0.52, -0.105))
	_part(_box(Vector3(0.16, 0.05, 0.02)), GOLD, Vector3(-0.3, 0.56, -0.105))
	# Sword held point-up.
	_part(_box(Vector3(0.045, 0.55, 0.015)), Color(0.9, 0.92, 0.95), Vector3(0.27, 0.72, -0.1), Vector3.ZERO, true)
	_part(_box(Vector3(0.16, 0.035, 0.04)), GOLD, Vector3(0.27, 0.44, -0.1))
	_part(_cyl(0.02, 0.02, 0.12), LEATHER, Vector3(0.27, 0.37, -0.1))


func _ranger() -> void:
	var tunic := Color(0.24, 0.42, 0.2)
	_legs(LEATHER)
	_part(_box(Vector3(0.32, 0.36, 0.2)), tunic, Vector3(0, 0.54, 0))            # tunic
	_part(_cyl(0.165, 0.165, 0.05), LEATHER, Vector3(0, 0.4, 0))                 # belt
	_part(_box(Vector3(0.38, 0.62, 0.03)), team_color.darkened(0.2), Vector3(0, 0.45, 0.13), Vector3(6, 0, 0))  # cloak
	_arms(tunic)
	_part(_sphere(0.12), SKIN, Vector3(0, 0.82, 0))
	_part(_sphere(0.145), team_color.darkened(0.2), Vector3(0, 0.85, 0.04))      # hood
	_part(_cyl(0.0, 0.08, 0.18), team_color.darkened(0.2), Vector3(0, 0.88, 0.16), Vector3(70, 0, 0))  # hood point
	# Quiver on the back.
	_part(_cyl(0.05, 0.045, 0.36), LEATHER, Vector3(0.1, 0.68, 0.17), Vector3(0, 0, -20))
	for i in 3:
		_part(_box(Vector3(0.02, 0.07, 0.02)), WHITE, Vector3(0.15 + i * 0.022, 0.9 - i * 0.008, 0.17 + (i - 1) * 0.02))
	# Longbow in the left hand: an arc of short staves plus a string.
	var pts: Array[Vector3] = []
	for i in 7:
		var a := deg_to_rad(-75.0 + i * 25.0)
		pts.append(Vector3(-0.27, 0.56 + 0.4 * sin(a), -0.02 - 0.14 * cos(a)))
	for i in pts.size() - 1:
		_segment(pts[i], pts[i + 1], 0.016, WOOD)
	_segment(pts[0], pts[pts.size() - 1], 0.004, WHITE)


func _druid() -> void:
	var robe := Color(0.42, 0.3, 0.17)
	_part(_cyl(0.14, 0.3, 0.7), robe, Vector3(0, 0.35, 0))
	_part(_box(Vector3(0.07, 0.62, 0.03)), team_color, Vector3(0, 0.45, -0.18), Vector3(-10, 0, 30))  # sash
	_part(_sphere(0.24, 0.16), Color(0.3, 0.5, 0.22), Vector3(0, 0.7, 0))        # mossy mantle
	_arms(robe)
	_part(_sphere(0.12), SKIN, Vector3(0, 0.84, 0))
	_part(_cyl(0.1, 0.0, 0.2), Color(0.55, 0.5, 0.45), Vector3(0, 0.71, -0.07), Vector3(10, 0, 0))  # beard
	# Antler crown.
	for side in [-1.0, 1.0]:
		var base := Vector3(0.08 * side, 0.92, 0)
		var tip := base + Vector3(0.14 * side, 0.2, 0.02)
		_segment(base, tip, 0.015, Color(0.85, 0.8, 0.68))
		_segment(base.lerp(tip, 0.5), base.lerp(tip, 0.5) + Vector3(0.02 * side, 0.1, -0.04), 0.012, Color(0.85, 0.8, 0.68))
	for i in 5:
		var a := i * TAU / 5.0
		_part(_sphere(0.035), Color(0.35, 0.7, 0.3), Vector3(cos(a) * 0.1, 0.93, sin(a) * 0.1))  # leaf wreath
	# Gnarled staff topped with leaves and a glowing seed.
	_segment(Vector3(0.27, 0.0, -0.02), Vector3(0.25, 0.7, -0.04), 0.03, WOOD)
	_segment(Vector3(0.25, 0.7, -0.04), Vector3(0.3, 1.22, -0.02), 0.026, WOOD)
	for off in [Vector3(-0.06, 0, 0), Vector3(0.06, 0.02, 0), Vector3(0, 0.05, 0.05)]:
		_part(_sphere(0.06), Color(0.3, 0.6, 0.25), Vector3(0.3, 1.24, -0.02) + off)
	_part(_sphere(0.04), Color(0.6, 1.0, 0.4), Vector3(0.3, 1.3, -0.05), Vector3.ZERO, true)


func _wolf() -> void:
	var fur := Color(0.5, 0.5, 0.52)
	var belly := Color(0.7, 0.7, 0.7)
	_part(_capsule(0.13, 0.6), fur, Vector3(0, 0.32, 0.02), Vector3(90, 0, 0))   # body
	_part(_capsule(0.1, 0.4), belly, Vector3(0, 0.27, 0.02), Vector3(90, 0, 0))
	_part(_sphere(0.12), fur, Vector3(0, 0.44, -0.3))                            # head
	_part(_box(Vector3(0.09, 0.08, 0.14)), fur, Vector3(0, 0.41, -0.42))         # snout
	_part(_sphere(0.025), DARK, Vector3(0, 0.43, -0.49))                         # nose
	for side in [-1.0, 1.0]:
		_part(_cyl(0.0, 0.04, 0.1), fur, Vector3(0.06 * side, 0.57, -0.28))       # ears
		_part(_sphere(0.02), Color(1.0, 0.85, 0.3), Vector3(0.05 * side, 0.47, -0.4), Vector3.ZERO, true)  # eyes
		for fz in [-0.18, 0.2]:
			_part(_cyl(0.03, 0.025, 0.24), fur, Vector3(0.08 * side, 0.12, fz))   # legs
	_part(_cyl(0.11, 0.11, 0.05), team_color, Vector3(0, 0.4, -0.2), Vector3(70, 0, 0))  # collar
	_part(_cyl(0.0, 0.05, 0.3), fur, Vector3(0, 0.36, 0.38), Vector3(-115, 0, 0))  # tail


# --- Shared body parts ----------------------------------------------------

func _legs(color: Color) -> void:
	for side in [-1.0, 1.0]:
		_part(_capsule(0.065, 0.42), color, Vector3(0.08 * side, 0.21, 0))
		_part(_box(Vector3(0.1, 0.06, 0.16)), LEATHER, Vector3(0.08 * side, 0.03, -0.03))  # boots


func _arms(color: Color, spread := 0.2) -> void:
	for side in [-1.0, 1.0]:
		_part(_capsule(0.055, 0.38), color, Vector3(spread * side, 0.56, 0), Vector3(0, 0, 10 * side))
		_part(_sphere(0.05), SKIN, Vector3((spread + 0.03) * side, 0.38, 0))       # hands


# --- Primitive helpers ----------------------------------------------------

func _part(mesh: Mesh, color: Color, pos: Vector3, rot_deg := Vector3.ZERO, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Mats.color(color, glow)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	add_child(mi)
	return mi


## A thin cylinder spanning from a to b (bows, antlers, gnarled staves).
func _segment(a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var mi := _part(_cyl(radius, radius, a.distance_to(b)), color, (a + b) / 2.0)
	mi.quaternion = Quaternion(Vector3.UP, (b - a).normalized())


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _sphere(r: float, h := -1.0) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = h if h > 0 else r * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m


func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 14
	m.rings = 1
	return m


func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 14
	m.rings = 4
	return m
