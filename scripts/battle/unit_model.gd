class_name UnitModel
extends Node3D
## The animated figure for one unit. HeroKit dresses the five classes; the wolf is a smoothed,
## furred Quaternius model. Faces -Z like the rest of the game. Art credits: assets/CREDITS.md.

const HERO_SCALE := 0.9         # heroes are modelled about 1.8 tall; tiles are 1 unit
const WOLF := "res://assets/models/wolf/Wolf.fbx"
const WOLF_SCALE := 0.125       # about 1.2 tiles nose to tail
const WOLF_FUR := 0.0016        # fur length in the wolf file's own tiny units

## Clips for each moment, from the Universal Animation Library. An ability is looked up by id.
const CLIPS := {
	"paladin": {"idle": "Idle_Shield", "walk": "Jog_Fwd", "strike": "Sword_Regular_A", "smite": "Sword_Regular_C",
		"lay_on_hands": "Interact", "block": "Sword_Block"},
	"wizard": {"idle": "Idle", "walk": "Walk", "magic_missile": "Spell_Simple_Shoot", "fireball": "Spell_Simple_Shoot",
		"arcane_shield": "Spell_Simple_Enter", "teleport": "Spell_Simple_Enter"},
	"rogue": {"idle": "Sword_Idle", "walk": "Sprint", "stab": "Sword_Regular_B", "sneak_attack": "Sword_Regular_A",
		"vanish": "Roll", "sneak": "Crouch_Idle"},
	"ranger": {"idle": "Pistol_Idle", "walk": "Jog_Fwd", "shoot": "Pistol_Shoot", "volley": "Pistol_Shoot", "fog_cloud": "OverhandThrow"},
	"druid": {"idle": "Idle", "walk": "Jog_Fwd", "thorn_lash": "Spell_Simple_Shoot", "entangle": "Spell_Simple_Enter",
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
	_inst = (load(WOLF) as PackedScene).instantiate()
	# Imports upright with its feet on the origin, facing +X; turn it to the game's -Z.
	_inst.rotation_degrees.y = 90.0
	_inst.scale = Vector3.ONE * WOLF_SCALE
	add_child(_inst)
	_anim = _inst.find_children("*", "AnimationPlayer", true, false)[0]
	for n in ["WolfArmature|Idle", "WolfArmature|Walking"]:
		_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var mi: MeshInstance3D = _inst.find_children("*", "MeshInstance3D", true, false)[0]
	var src := mi.mesh
	mi.mesh = HeroKit.once("wolf", func() -> Mesh: return MeshKit.smoothed(src, 2))
	mi.material_override = HeroKit.once("fur" + team_color.to_html(), func() -> Material:
		# Shell fur: the same skin drawn in growing layers, each keeping fewer strands.
		var layers := 14
		var top: ShaderMaterial = null
		for i in range(layers, -1, -1):
			var m := ShaderMaterial.new()
			m.shader = load("res://assets/shaders/fur.gdshader")
			m.set_shader_parameter("shell", float(i) / layers)
			m.set_shader_parameter("fur_length", WOLF_FUR)
			m.set_shader_parameter("collar", team_color)
			m.set_shader_parameter("strands", HeroKit.grain(0.35, 41, Color.BLACK, Color.WHITE))
			m.next_pass = top
			top = m
		return top)


## Keep a wizard's or druid's staff standing upright in the hand, whatever the arm is doing.
func _process(_delta: float) -> void:
	if _staff != null and not dead:
		var lean := global_basis.orthonormalized() * Basis.from_euler(Vector3(-0.12, 0, 0.06))
		_staff.global_basis = lean * Basis.from_scale(Vector3.ONE * HERO_SCALE)


# --- Animation API --------------------------------------------------------

func _clip(key: String) -> String:
	if _wolf:
		return "WolfArmature|Walking" if key == "walk" else "WolfArmature|Idle"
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
	if _wolf:
		var tw := create_tween()
		# Pounce forward and up. Moves the inner model so it follows the way the wolf is facing.
		tw.tween_property(_inst, "position", Vector3(0, 0.18, -0.35), 0.1)
		tw.tween_property(_inst, "position", Vector3.ZERO, 0.15)
		return 0.1
	var n := _clip(key)
	if n == "":
		n = COMMON["melee" if kind == "melee" else "cast"]
	_anim.stop(true)
	_anim.play(n, 0.12)
	_anim.speed_scale = 1.25
	# Shots and spells let fly early in the clip; blows land nearer the middle.
	var at := 0.4 if kind == "melee" else (0.15 if n == "Pistol_Shoot" else 0.3)
	return minf(_anim.get_animation(n).length, 1.6) / _anim.speed_scale * at


func hit(blocked := false) -> void:
	if dead:
		return
	if _wolf:
		var tw := create_tween()
		tw.tween_property(self, "rotation:z", 0.25, 0.06)
		tw.tween_property(self, "rotation:z", 0.0, 0.12)
		return
	_anim.stop(true)
	_anim.play(_clip("block" if blocked else "hit"), 0.08)
	_anim.speed_scale = 1.3


## Fall down. Returns how long the fall takes before the body can be cleared.
func die() -> float:
	set_hidden(false)
	dead = true
	if _wolf:
		create_tween().tween_property(self, "rotation:z", PI / 2.0, 0.35).set_trans(Tween.TRANS_QUAD)
		return 0.5
	_anim.speed_scale = 1.2
	_anim.play(_clip("death"), 0.1)
	return _anim.get_animation(_clip("death")).length / 1.2


func cheer() -> void:
	if not dead and not _wolf:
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
