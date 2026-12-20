class_name Unit
extends Node3D
## One piece on the battlefield. Holds per-battle state; rules live in battle.gd.

## Physics layer of unit click bodies (tiles stay on layer 1).
const PICK_LAYER := 2

var type_id := ""
var data := {}
var team := 0
var cell := Vector2i.ZERO
var hp := 0
var max_hp := 0
var shield := 0
var move_left := 0   # this unit's own Movement Points left this round
var ap_left := 0     # this unit's own Action Points left this round
var moved := 0       # points spent walking this round (for Charge)
var acted := false
var activated := false  # has taken its activation this round
var cooldowns := {}  # ability id (or "disengage") -> rounds remaining
var charges := {}    # ability id -> uses left this battle, for limited abilities
var statuses := {}   # status id -> rounds remaining

var model: UnitModel
var bar: UnitBar     # screen-space health plate, owned by the HUD
var team_color := Color.WHITE
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _shield_mesh: MeshInstance3D
var _active := false
var _t := 0.0


func setup(p_type: String, p_team: int, p_team_color: Color) -> void:
	type_id = p_type
	data = Catalog.UNITS[p_type]
	team = p_team
	team_color = p_team_color
	max_hp = data["hp"]
	hp = max_hp
	for id: String in data["abilities"]:
		if Catalog.ABILITIES[id].has("charges"):
			charges[id] = Catalog.ABILITIES[id]["charges"]
	_build()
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
	_shield_mesh.visible = shield > 0
	model.set_hidden(statuses.has("hidden"))
	if bar:
		var tags := PackedStringArray()
		for s: String in statuses:
			tags.append(Catalog.STATUS_NAMES.get(s, s))
		bar.set_values(hp, max_hp, shield, tags)


## Dim units that are finished for the round; highlight the one currently activating.
func set_state_look(done: bool, active: bool) -> void:
	_active = active
	if bar:
		bar.set_look(done, active)
	_ring_mat.emission_energy_multiplier = 0.3 if done else (1.6 if active else 0.8)


func _process(delta: float) -> void:
	_t += delta
	# The activating unit's ring gently pulses so it's obvious whose turn it is.
	var s := 1.0 + (sin(_t * 5.0) * 0.06 + 0.08 if _active else 0.0)
	_ring.scale = Vector3(s, 1, s)


func _build() -> void:
	# Team ring: a glowing band on the tile so sides read instantly, even mid-melee.
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.36
	torus.outer_radius = 0.45
	_ring.mesh = torus
	_ring.scale = Vector3.ONE
	_ring.position.y = 0.02
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = team_color
	_ring_mat.emission_enabled = true
	_ring_mat.emission = team_color
	_ring_mat.emission_energy_multiplier = 0.8
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.4
	cyl.bottom_radius = 0.4
	cyl.height = 0.01
	disc.mesh = cyl
	disc.position.y = 0.006
	disc.material_override = Mats.color(Color(team_color.r, team_color.g, team_color.b, 0.28))
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)

	model = UnitModel.create(type_id, team_color)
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
	sphere.radius = 0.58
	sphere.height = 1.45
	_shield_mesh.mesh = sphere
	_shield_mesh.position.y = 0.68
	_shield_mesh.material_override = HeroKit.once("ward", func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/ward.gdshader")
		return m)
	_shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shield_mesh)
