class_name Unit
extends Node3D

## Physics layer of unit click bodies (tiles stay on layer 1).
const PICK_LAYER := 2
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
var activated := false  # has taken its activation this round
var cooldowns := {}  # ability id (or "disengage") -> rounds remaining
var charges := {}    # ability id -> uses left this battle, for limited abilities
var statuses := {}   # status id -> rounds remaining

var model: UnitModel
var _ring: MeshInstance3D
var _label: Label3D
var _shield_mesh: MeshInstance3D


func setup(p_type: String, p_team: int, team_color: Color) -> void:
	type_id = p_type
	data = Catalog.UNITS[p_type]
	team = p_team
	max_hp = data["hp"]
	hp = max_hp
	for id: String in data["abilities"]:
		if Catalog.ABILITIES[id].has("charges"):
			charges[id] = Catalog.ABILITIES[id]["charges"]
	_build(team_color)
	face(Vector3(1 if team == 0 else -1, 0, 0))
	refresh()


func is_summon() -> bool:
	return data.get("summon", false)


func has_trait(t: String) -> bool:
	return t in data.get("traits", [])


## Turn the figure to look along a world-space direction.
func face(dir: Vector3) -> void:
	if Vector2(dir.x, dir.z).length() > 0.01:
		model.rotation.y = atan2(-dir.x, -dir.z)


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


## Dim units that are finished for the round; highlight the one currently activating.
func set_state_look(done: bool, active: bool) -> void:
	_label.modulate = Color(0.5, 0.5, 0.5) if done else (Color(1.0, 0.9, 0.45) if active else Color.WHITE)
	_ring.scale = Vector3(1.15, 1, 1.15) if active else Vector3.ONE


func _build(team_color: Color) -> void:
	_ring = MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = 0.42
	ring.bottom_radius = 0.44
	ring.height = 0.05
	_ring.mesh = ring
	_ring.position.y = 0.025
	_ring.material_override = Mats.color(team_color)
	add_child(_ring)

	model = UnitModel.create(type_id, team_color)
	model.position.y = 0.05
	add_child(model)

	# Click target so units can be picked even when they hide the tile behind them.
	var pick := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.2
	shape.shape = capsule
	shape.position.y = 0.6
	pick.add_child(shape)
	pick.set_meta("unit", self)
	pick.collision_layer = PICK_LAYER
	pick.collision_mask = 0
	add_child(pick)

	_shield_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.55
	sphere.height = 1.4
	_shield_mesh.mesh = sphere
	_shield_mesh.position.y = 0.65
	_shield_mesh.material_override = Mats.color(Color(0.4, 0.8, 1.0, 0.25), true)
	add_child(_shield_mesh)

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 36
	_label.outline_size = 10
	_label.pixel_size = 0.005
	_label.position.y = 1.65
	add_child(_label)
