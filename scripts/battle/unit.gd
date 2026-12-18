class_name Unit
extends Node3D
## One piece on the battlefield. Holds per-battle state; rules live in battle.gd.

var type_id := ""
var data := {}
var team := 0
var cell := Vector2i.ZERO
var hp := 0
var max_hp := 0
var shield := 0
var move_left := 0
var acted := false
var disengage_ready := true
var cooldowns := {}  # ability id -> own turns remaining
var statuses := {}   # status id -> own turns remaining

var _label: Label3D
var _shield_mesh: MeshInstance3D


func setup(p_type: String, p_team: int, team_color: Color) -> void:
	type_id = p_type
	data = Catalog.UNITS[p_type]
	team = p_team
	max_hp = data["hp"]
	hp = max_hp
	_build(team_color)
	refresh()


func is_commander() -> bool:
	return type_id == "commander"


func is_summon() -> bool:
	return data.get("summon", false)


func has_trait(t: String) -> bool:
	return t in data.get("traits", [])


func refresh() -> void:
	var text := "%s\n%d/%d" % [data["name"], hp, max_hp]
	if shield > 0:
		text += " +%d" % shield
	var tags := PackedStringArray()
	for s: String in statuses:
		tags.append(Catalog.STATUS_NAMES.get(s, s))
	if not tags.is_empty():
		text += "\n" + ", ".join(tags)
	_label.text = text
	_shield_mesh.visible = shield > 0


func set_exhausted(on: bool) -> void:
	_label.modulate = Color(0.55, 0.55, 0.55) if on else Color.WHITE


func _build(team_color: Color) -> void:
	var s := 0.7 if is_summon() else 1.0

	var base := MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = 0.42
	ring.bottom_radius = 0.42
	ring.height = 0.06
	base.mesh = ring
	base.position.y = 0.03
	base.material_override = Mats.color(team_color)
	add_child(base)

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.25 * s
	cap.height = 0.95 * s
	body.mesh = cap
	body.position.y = 0.06 + cap.height / 2.0
	body.material_override = Mats.color(team_color.lerp(Color.WHITE, 0.15))
	add_child(body)

	# Class marker on top: a cone "hat" in the class colour, or a crown for the commander.
	var hat := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	if is_commander():
		cone.top_radius = 0.24
		cone.bottom_radius = 0.2
		cone.height = 0.22
	else:
		cone.top_radius = 0.0
		cone.bottom_radius = 0.2 * s
		cone.height = 0.38 * s
	hat.mesh = cone
	hat.position.y = 0.06 + cap.height + cone.height / 2.0 - 0.06
	hat.material_override = Mats.color(data["color"], is_commander())
	add_child(hat)

	# Click target so units can be picked even when they hide the tile behind them.
	var pick := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.1 * s
	shape.shape = capsule
	shape.position.y = 0.55 * s
	pick.add_child(shape)
	pick.set_meta("unit", self)
	add_child(pick)

	_shield_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.55
	sphere.height = 1.3
	_shield_mesh.mesh = sphere
	_shield_mesh.position.y = 0.6
	_shield_mesh.material_override = Mats.color(Color(0.4, 0.8, 1.0, 0.25), true)
	add_child(_shield_mesh)

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 36
	_label.outline_size = 10
	_label.pixel_size = 0.005
	_label.position.y = 1.55 * s + 0.15
	add_child(_label)
