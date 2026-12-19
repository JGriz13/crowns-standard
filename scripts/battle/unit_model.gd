class_name UnitModel
extends Node3D
## Animated character figure built from the CC0 KayKit Adventurers and Quaternius packs
## (see assets/CREDITS.md). Picks the model and accessories for each class, recolours the cape
## in the team colour, outlines the silhouette for readability, and plays animations for
## idle / walk / abilities / hits / death. Faces -Z like the rest of the game.

const KAY := "res://assets/models/kaykit/"
const KAY_SCALE := 0.5          # KayKit figures are ~2.5 units tall; tiles are 1 unit
const WOLF_LENGTH := 0.95       # target nose-to-tail length of a wolf, in tiles
const OUTLINE := preload("res://assets/shaders/outline.gdshader")

## Per class: model, which accessory meshes to show (all others on hand/head/chest slots are
## hidden), which parts wear the team colour, extra props, tints, and ability -> animation.
const CLASSES := {
	"paladin": {"scene": KAY + "Knight.glb",
		"show": ["1H_Sword", "Badge_Shield", "Knight_Helmet", "Knight_Cape"], "team_parts": ["Knight_Cape"],
		"anims": {"strike": "1H_Melee_Attack_Chop", "smite": "1H_Melee_Attack_Slice_Diagonal",
			"lay_on_hands": "Spellcast_Raise"}},
	"wizard": {"scene": KAY + "Mage.glb",
		"show": ["2H_Staff", "Mage_Hat", "Mage_Cape"], "team_parts": ["Mage_Cape"], "staff_glow": Color(0.7, 0.45, 1.0),
		"anims": {"magic_missile": "Spellcast_Shoot", "fireball": "Spellcast_Long",
			"arcane_shield": "Spellcast_Raise", "teleport": "Spellcasting"}},
	"cleric": {"scene": KAY + "Mage.glb",
		"show": ["1H_Wand", "Spellbook_open", "Mage_Cape"], "team_parts": ["Mage_Cape"], "halo": true,
		"tint": Color(1.0, 0.93, 0.8),
		"anims": {"mace": "1H_Melee_Attack_Chop", "heal": "Spellcast_Raise", "sanctuary": "Spellcasting",
			"shield_of_faith": "Spellcast_Raise"}},
	"ranger": {"scene": KAY + "Rogue_Hooded.glb",
		"show": ["2H_Crossbow", "Rogue_Cape"], "team_parts": ["Rogue_Cape"],
		"anims": {"shoot": "2H_Ranged_Shoot", "volley": "2H_Ranged_Shooting", "fog_cloud": "Throw"}},
	"druid": {"scene": KAY + "Barbarian.glb",
		"show": ["Barbarian_Cape"], "team_parts": ["Barbarian_Cape"], "tint": Color(0.78, 0.95, 0.7),
		"props": [["handslot_r", "res://assets/models/kaykit/props/staff.gltf"]], "antlers": true,
		"staff_glow": Color(0.5, 1.0, 0.4),
		"anims": {"thorn_lash": "Spellcast_Shoot", "entangle": "Spellcast_Long", "summon_wolves": "Spellcasting"}},
	"rogue": {"scene": KAY + "Rogue.glb",
		"show": ["Knife", "Knife_Offhand", "Rogue_Cape"], "team_parts": ["Rogue_Cape"],
		"anims": {}},
	"wolf": {"scene": "res://assets/models/wolf/Wolf.fbx", "wolf": true},
}
const COMMON_ANIMS := {"idle": "Idle", "walk": "Walking_A", "hit": "Hit_A", "block": "Block_Hit",
	"death": "Death_A", "cheer": "Cheer", "melee": "1H_Melee_Attack_Chop", "cast": "Spellcast_Shoot"}
const LOOPING := ["Idle", "Walking_A", "Running_A", "WolfArmature|Idle", "WolfArmature|Walking"]

var type_id := ""
var team_color := Color.WHITE
var is_wolf := false
var dead := false
var _cfg := {}
var _inst: Node3D
var _anim: AnimationPlayer
var _outline_mats: Array[ShaderMaterial] = []


static func create(p_type: String, p_team_color: Color) -> UnitModel:
	var m := UnitModel.new()
	m.type_id = p_type
	m.team_color = p_team_color
	m._cfg = CLASSES.get(p_type, CLASSES["paladin"])
	m.is_wolf = m._cfg.get("wolf", false)
	m._build()
	return m


# --- Construction ---------------------------------------------------------

func _build() -> void:
	_inst = (load(_cfg["scene"]) as PackedScene).instantiate()
	add_child(_inst)
	_anim = _find_anim(_inst)
	if is_wolf:
		_inst.rotation_degrees = Vector3(-90, 180, 0)
	else:
		_inst.scale = Vector3.ONE * KAY_SCALE
		_inst.rotation_degrees.y = 180.0  # glTF characters face +Z; the game's forward is -Z
		_configure_parts()
	_apply_materials()
	if _anim:
		for n in LOOPING:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_anim.animation_finished.connect(_on_anim_finished)
		play_loop("idle")
		# Desynchronise idles so a row of units doesn't breathe in lockstep.
		_anim.seek(randf() * 1.5, true)


func _ready() -> void:
	_fit_to_ground()


func _configure_parts() -> void:
	var shown: Array = _cfg.get("show", [])
	for slot in _inst.find_children("*", "BoneAttachment3D", true, false):
		for part in slot.get_children():
			if part is MeshInstance3D:
				part.visible = part.name in shown
	var skel: Skeleton3D = _inst.find_children("*", "Skeleton3D", true, false)[0]
	for prop: Array in _cfg.get("props", []):
		var slot := skel.get_node_or_null(String(prop[0]))
		if slot:
			slot.add_child((load(prop[1]) as PackedScene).instantiate())
	var head := skel.get_node_or_null("head")
	if head and _cfg.get("antlers", false):
		head.add_child(_antlers())
	if head and _cfg.get("halo", false):
		var halo := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.42
		torus.outer_radius = 0.5
		halo.mesh = torus
		halo.position = Vector3(0, 1.45, 0)
		halo.material_override = Mats.color(Color(1.0, 0.85, 0.35), true)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(halo)
	if _cfg.has("staff_glow"):
		var hand := skel.get_node_or_null("handslot_r")
		if hand:
			var light := OmniLight3D.new()
			light.light_color = _cfg["staff_glow"]
			light.light_energy = 0.8
			light.omni_range = 1.6
			light.position = Vector3(0, 1.9, 0)
			light.shadow_enabled = false
			hand.add_child(light)


## Branching antlers for the Druid, built from tapered cylinders in the head's space.
func _antlers() -> Node3D:
	var root := Node3D.new()
	var bone_col := Color(0.86, 0.8, 0.66)
	for side in [-1.0, 1.0]:
		var base := Vector3(0.32 * side, 1.0, 0.0)
		var tip := base + Vector3(0.45 * side, 0.75, -0.1)
		_segment(root, base, tip, 0.06, bone_col)
		var mid := base.lerp(tip, 0.45)
		_segment(root, mid, mid + Vector3(0.05 * side, 0.4, -0.25), 0.045, bone_col)
		var high := base.lerp(tip, 0.8)
		_segment(root, high, high + Vector3(0.25 * side, 0.25, 0.1), 0.04, bone_col)
	for i in 6:
		var a := i * TAU / 6.0
		var leaf := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.09
		s.height = 0.12
		leaf.mesh = s
		leaf.position = Vector3(cos(a) * 0.4, 1.18, sin(a) * 0.4)
		leaf.material_override = Mats.color(Color(0.3, 0.62, 0.25))
		root.add_child(leaf)
	return root


func _segment(parent: Node3D, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r * 0.55
	cyl.bottom_radius = r
	cyl.height = a.distance_to(b)
	mi.mesh = cyl
	mi.position = (a + b) / 2.0
	mi.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	mi.material_override = Mats.color(col)
	parent.add_child(mi)


## Team-coloured cape, class tint, a richer wolf coat, and the team outline on every visible mesh.
func _apply_materials() -> void:
	var team_parts: Array = _cfg.get("team_parts", [])
	var tint: Color = _cfg.get("tint", Color.WHITE)
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE
	outline.set_shader_parameter("outline_color", team_color.lightened(0.15))
	outline.set_shader_parameter("width", 0.035 if not is_wolf else 0.0035)
	_outline_mats.append(outline)
	for mi in _inst.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible:
			continue
		for s in mi.mesh.get_surface_count():
			var src: Material = mi.get_active_material(s)
			var mat: StandardMaterial3D
			if mi.name in team_parts:
				mat = StandardMaterial3D.new()
				mat.albedo_color = team_color
				mat.roughness = 0.75
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif is_wolf:
				mat = StandardMaterial3D.new()
				mat.albedo_color = Color(0.46, 0.44, 0.42)
				mat.roughness = 0.9
				mat.albedo_texture = _fur_texture()
				mat.uv1_triplanar = true
				mat.uv1_scale = Vector3.ONE * 40.0
			elif src is StandardMaterial3D:
				mat = (src as StandardMaterial3D).duplicate()
				if tint != Color.WHITE and not mi.get_parent() is BoneAttachment3D and not "Head" in String(mi.name):
					mat.albedo_color = mat.albedo_color * tint
				mat.roughness = 0.7
			else:
				continue
			mat.next_pass = outline
			mi.set_surface_override_material(s, mat)


static var _fur: NoiseTexture2D


static func _fur_texture() -> NoiseTexture2D:
	if _fur == null:
		_fur = NoiseTexture2D.new()
		var n := FastNoiseLite.new()
		n.frequency = 0.08
		_fur.noise = n
		_fur.seamless = true
		var g := Gradient.new()
		g.set_color(0, Color(0.55, 0.53, 0.5))
		g.set_color(1, Color(0.85, 0.83, 0.8))
		_fur.color_ramp = g
	return _fur


## Stand the model on the tile and, for the wolf, scale it to size from its real bounds.
func _fit_to_ground() -> void:
	var box := _visible_bounds()
	if box.size == Vector3.ZERO:
		return
	if is_wolf:
		var length := maxf(box.size.x, box.size.z)
		var k := WOLF_LENGTH / length
		_inst.scale = Vector3.ONE * k
		box = _visible_bounds()
		_inst.position.x -= box.get_center().x
		_inst.position.z -= box.get_center().z
	_inst.position.y -= box.position.y


func _visible_bounds() -> AABB:
	var inv := global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in _inst.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible:
			continue
		var b: AABB = inv * mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _find_anim(n: Node) -> AnimationPlayer:
	var found := n.find_children("*", "AnimationPlayer", true, false)
	return found[0] if not found.is_empty() else null


# --- Animation API --------------------------------------------------------

func _anim_name(key: String) -> String:
	if is_wolf:
		return "WolfArmature|Walking" if key == "walk" else "WolfArmature|Idle"
	var anims: Dictionary = _cfg.get("anims", {})
	if anims.has(key):
		return anims[key]
	return COMMON_ANIMS.get(key, "Idle")


func play_loop(key: String) -> void:
	if dead or _anim == null:
		return
	var n := _anim_name(key)
	if _anim.has_animation(n) and _anim.current_animation != n:
		_anim.play(n, 0.15)


## Play the animation for an ability (or "melee"/"cast"/"cheer"). Returns seconds until the
## moment of impact, so the caller can time projectiles and damage to the swing.
func act(key: String, kind := "") -> float:
	if dead:
		return 0.0
	if is_wolf:
		var tw := create_tween()
		tw.tween_property(self, "position:z", position.z - 0.35, 0.1)
		tw.tween_property(self, "position:z", position.z, 0.15)
		return 0.1
	var n := _anim_name(key)
	if not _anim.has_animation(n):
		n = _anim_name("melee" if kind == "melee" else "cast")
	_anim.play(n, 0.1)
	_anim.speed_scale = 1.4
	return _anim.get_animation(n).length / _anim.speed_scale * 0.45


func hit(blocked := false) -> void:
	if dead:
		return
	if is_wolf:
		var tw := create_tween()
		tw.tween_property(self, "rotation:z", 0.25, 0.06)
		tw.tween_property(self, "rotation:z", 0.0, 0.12)
		return
	_anim.speed_scale = 1.3
	_anim.play(_anim_name("block" if blocked else "hit"), 0.05)


## Fall down. Returns how long the fall takes before the body can be cleared.
func die() -> float:
	dead = true
	if is_wolf or _anim == null:
		var tw := create_tween()
		tw.tween_property(self, "rotation:z", PI / 2.0, 0.35).set_trans(Tween.TRANS_QUAD)
		return 0.5
	_anim.speed_scale = 1.0
	_anim.play(_anim_name("death"), 0.1)
	return _anim.get_animation(_anim_name("death")).length


func cheer() -> void:
	if not dead and not is_wolf and _anim:
		_anim.speed_scale = 1.0
		_anim.play(_anim_name("cheer"), 0.2)
		_anim.get_animation(_anim_name("cheer")).loop_mode = Animation.LOOP_LINEAR


func _on_anim_finished(_name: StringName) -> void:
	if not dead:
		_anim.speed_scale = 1.0
		play_loop("idle")
