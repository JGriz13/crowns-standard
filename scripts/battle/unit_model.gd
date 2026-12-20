class_name UnitModel
extends Node3D
## The animated figure for one unit. HeroKit dresses the five classes; the wolf is a model of its own
## from tools/blender. Faces -Z like the rest of the game. Art credits: assets/CREDITS.md.

const RIM_LAYER := 1 << 1       # figures also sit on this layer, which the edge light shines on
const HERO_SCALE := 0.9         # heroes are modelled about 1.8 tall; tiles are 1 unit
const WOLF := "res://assets/models/wolf/wolf"
const WOLF_SCALE := 0.78        # modelled 1.65 from nose to tail

## Clips for each moment, from the Universal Animation Library. An ability is looked up by id.
const CLIPS := {
	"paladin": {"idle": "Idle_Shield", "walk": "Jog_Fwd", "strike": "Sword_Regular_A", "smite": "Sword_Regular_C",
		"shield_of_faith": "Interact", "block": "Sword_Block"},
	"wizard": {"idle": "Idle", "walk": "Walk", "magic_missile": "Spell_Simple_Shoot", "fireball": "Spell_Simple_Shoot",
		"arcane_shield": "Spell_Simple_Enter", "teleport": "Spell_Simple_Enter"},
	"rogue": {"idle": "Sword_Idle", "walk": "Sprint", "stab": "Sword_Regular_B", "sneak_attack": "Sword_Regular_A",
		"vanish": "Roll", "sneak": "Crouch_Idle"},
	"ranger": {"idle": "Pistol_Idle", "walk": "Jog_Fwd", "shoot": "Pistol_Shoot", "volley": "Pistol_Shoot", "fog_cloud": "OverhandThrow"},
	"wolf": {"idle": "Idle", "walk": "Walking", "bite": "Bite", "hit": "Hurt", "block": "Hurt", "death": "Death", "cheer": "Howl"},
	"druid": {"idle": "Idle", "walk": "Walk", "thorn_lash": "Spell_Simple_Shoot", "entangle": "Spell_Simple_Enter",
		"summon_wolves": "Spell_Simple_Enter"},
}
const COMMON := {"hit": "Hit_Chest", "block": "Hit_Head", "death": "Death01", "cheer": "Dance", "melee": "Sword_Attack", "cast": "Spell_Simple_Shoot"}

var type_id := ""
var dead := false
var _wolf := false
var _hidden := false
var _inst: Node3D
var _anim: AnimationPlayer
var _staff: Node3D


static func create(p_type: String, team_color: Color) -> UnitModel:
	var m := UnitModel.new()
	m.type_id = p_type
	m._wolf = p_type == "wolf"
	if m._wolf:
		m._build_wolf(team_color)
	else:
		m._build_hero(team_color)
	for g: GeometryInstance3D in m._inst.find_children("*", "GeometryInstance3D", true, false):
		g.layers = 1 | RIM_LAYER
	m.play_loop("idle")
	return m


func _ready() -> void:
	# Desynchronise idles so a row of units doesn't breathe in lockstep.
	_anim.seek(randf() * 1.5, true)


# --- Construction ---------------------------------------------------------

func _build_hero(team_color: Color) -> void:
	var h := HeroKit.build(type_id, team_color)
	_inst = h.root
	_inst.scale = Vector3.ONE * HERO_SCALE
	_inst.rotation_degrees.y = 180.0  # modelled facing +Z
	add_child(_inst)
	_anim = AnimationPlayer.new()
	_anim.add_animation_library("", HeroKit.animations())
	_inst.add_child(_anim)
	_anim.root_node = NodePath("..")
	_anim.animation_finished.connect(_on_anim_finished)
	_staff = h.upright


func _build_wolf(team_color: Color) -> void:
	_inst = (load(WOLF + ".glb") as PackedScene).instantiate()
	_inst.scale = Vector3.ONE * WOLF_SCALE
	_inst.rotation_degrees.y = 180.0  # modelled facing +Z
	add_child(_inst)
	_anim = _inst.find_children("*", "AnimationPlayer", true, false)[0]
	for n in ["Idle", "Walking"]:
		_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_anim.animation_finished.connect(_on_anim_finished)
	for m: MeshInstance3D in _inst.find_children("*", "MeshInstance3D", true, false):
		if m.name == "coat":
			m.material_override = HeroKit.once("pelt", func() -> Material:
				var fur := ShaderMaterial.new()
				fur.shader = load("res://assets/shaders/pelt.gdshader")
				fur.set_shader_parameter("strands", load(WOLF + "_strands.png"))
				return fur)
		else:
			m.material_override = HeroKit.baked(WOLF, team_color)


## Keep a wizard's or druid's staff standing upright in the hand, whatever the arm is doing.
func _process(_delta: float) -> void:
	if _staff != null and not dead:
		var lean := global_basis.orthonormalized() * Basis.from_euler(Vector3(-0.12, 0, 0.06))
		_staff.global_basis = lean * Basis.from_scale(Vector3.ONE * HERO_SCALE)


# --- Animation API --------------------------------------------------------

func _clip(key: String) -> String:
	if key == "idle" and _hidden:
		key = "sneak"
	return CLIPS[type_id].get(key, COMMON.get(key, ""))


func play_loop(key: String) -> void:
	if dead:
		return
	var n := _clip(key)
	if _anim.current_animation != n:
		_anim.speed_scale = 1.0
		_anim.play(n, 0.2)


## Play the animation for an ability (or "melee"/"cast"/"cheer"). Returns seconds until the
## moment of impact, so the caller can time projectiles and damage to the swing.
func act(key: String, kind := "") -> float:
	if dead:
		return 0.0
	var n := _clip(key)
	if n == "":
		n = COMMON["melee" if kind == "melee" else "cast"]
	_anim.stop(true)
	_anim.play(n, 0.12)
	_anim.speed_scale = 1.25
	if _wolf:  # the jaws close halfway through the pounce
		var tw := create_tween()
		tw.tween_interval(0.12)
		tw.tween_property(_inst, "position", Vector3(0, 0.05, -0.28), 0.14)
		tw.tween_interval(0.12)
		tw.tween_property(_inst, "position", Vector3.ZERO, 0.3)
		return 0.34
	# Shots and spells let fly early in the clip; blows land nearer the middle.
	var at := 0.4 if kind == "melee" else (0.15 if n == "Pistol_Shoot" else 0.3)
	return minf(_anim.get_animation(n).length, 1.6) / _anim.speed_scale * at


func hit(blocked := false) -> void:
	if dead:
		return
	_anim.stop(true)
	_anim.play(_clip("block" if blocked else "hit"), 0.08)
	_anim.speed_scale = 1.3


## Fall down. Returns how long the fall takes before the body can be cleared.
func die() -> float:
	set_hidden(false)
	dead = true
	_anim.speed_scale = 1.2
	_anim.play(_clip("death"), 0.1)
	return _anim.get_animation(_clip("death")).length / 1.2


func cheer() -> void:
	if not dead:
		_anim.speed_scale = 1.0
		_anim.play(_clip("cheer"), 0.3)


## Fade to a shadow and crouch while a rogue is hidden.
func set_hidden(on: bool) -> void:
	if on == _hidden:
		return
	_hidden = on
	for g: GeometryInstance3D in _inst.find_children("*", "GeometryInstance3D", true, false):
		if g.has_meta("forged"):  # drawn by armor.gdshader, which has its own ghost look
			g.set_instance_shader_parameter("ghost", 1.0 if on else 0.0)
		else:
			g.transparency = 0.6 if on else 0.0
	if _anim.current_animation in [CLIPS[type_id].get("idle", ""), CLIPS[type_id].get("sneak", "")]:
		play_loop("idle")


func _on_anim_finished(_name: StringName) -> void:
	if not dead:
		play_loop("idle")
