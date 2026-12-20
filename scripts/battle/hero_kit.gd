class_name HeroKit
extends RefCounted
## Wardrobe department: dresses each class in gear made by tools/blender, worn over parts of the CC0
## Quaternius outfits and base characters (see assets/CREDITS.md). Pieces are cached, so only the
## first unit of each class costs anything.

const DIR := "res://assets/models/heroes/"

static var _cache := {}
static var _anims: AnimationLibrary


## All animation clips from both libraries, shared by every hero. (Godot drops the "_Loop" suffix
## from clip names on import and sets them to loop.)
static func animations() -> AnimationLibrary:
	if _anims == null:
		_anims = AnimationLibrary.new()
		for f in ["UAL1_Standard.glb", "UAL2_Standard.glb"]:
			var inst: Node = (load(DIR + f) as PackedScene).instantiate()
			var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
			for n in ap.get_animation_list():
				if not _anims.has_animation(n):
					_anims.add_animation(n, ap.get_animation(n))
			inst.free()
	return _anims


static func once(key: String, make: Callable) -> Variant:
	if not _cache.has(key):
		_cache[key] = make.call()
	return _cache[key]


# --- Materials ------------------------------------------------------------

## The look of something baked by tools/blender: <base>_color.png and its companions, in team colour.
static func baked(base: String, team: Color) -> ShaderMaterial:
	return once("baked%s%s" % [base, team.to_html()], func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/armor.gdshader")
		m.set_shader_parameter("team", team)
		for map in ["color", "orm", "mask", "normal"]:
			m.set_shader_parameter(map + "_map", load("%s_%s.png" % [base, map]))
		return m)


static func matte(color: Color, rough := 0.8, bump := 0.5, scale := 6.0) -> StandardMaterial3D:
	return once("matte%s%.2f%.2f%.1f" % [color.to_html(), rough, bump, scale], func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.albedo_texture = grain(0.03, 33, Color(0.7, 0.7, 0.7), Color.WHITE)
		m.roughness = rough
		m.normal_enabled = true
		m.normal_texture = grain_normal(0.05, 34)
		m.normal_scale = bump
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)


static func glow(color: Color, energy := 3.0) -> StandardMaterial3D:
	return once("glow" + color.to_html(), func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
		m.roughness = 0.1
		return m)


static func grain(freq: float, seed_: int, a: Color, b: Color) -> NoiseTexture2D:
	return once("grain%.3f%d%s" % [freq, seed_, a.to_html()], func() -> NoiseTexture2D: return _noise(freq, seed_, a, b, false))


static func grain_normal(freq: float, seed_: int) -> NoiseTexture2D:
	return once("gnorm%.3f%d" % [freq, seed_], func() -> NoiseTexture2D: return _noise(freq, seed_, Color.BLACK, Color.WHITE, true))


static func _noise(freq: float, seed_: int, a: Color, b: Color, normal: bool) -> NoiseTexture2D:
	var t := NoiseTexture2D.new()
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.seed = seed_
	t.noise = n
	t.seamless = true
	t.width = 256
	t.height = 256
	if normal:
		t.as_normal_map = true
		t.bump_strength = 4.0
	else:
		var g := Gradient.new()
		g.set_color(0, a)
		g.set_color(1, b)
		t.color_ramp = g
	return t


# --- The five classes -----------------------------------------------------

## Dress a class in the team colour. The returned figure faces +Z, feet at the origin.
static func build(type_id: String, team: Color) -> HeroFigure:
	var h := HeroFigure.new(type_id, team)
	match type_id:
		"paladin": _paladin(h)
		"wizard": _wizard(h)
		"rogue": _rogue(h)
		"ranger": _ranger(h)
		"druid": _druid(h)
	return h


static func _paladin(h: HeroFigure) -> void:
	h.base("Male_Ranger", "T_Ranger_2_BaseColor", ["Arms", "Boots"])
	var gear := h.forged("paladin")
	h.hold(gear["sword"], "r")
	h.shield(gear["shield"])


static func _wizard(h: HeroFigure) -> void:
	h.base("Male_Peasant", "T_Peasant_BaseColor", ["Feet"])
	h.head("Light", Color.WHITE)
	h.hands("Light")
	var gear := h.forged("wizard")
	h.hold(HeroProps.lit_staff(gear["staff"], gear["crystal"], Color(0.65, 0.4, 1.0), 0.75), "r")


static func _rogue(h: HeroFigure) -> void:
	h.base("Female_Ranger", "T_Ranger_2_BaseColor", ["Legs", "Arms", "Boots"])
	h.head("Light", Color(0.34, 0.16, 0.1), true)
	var gear := h.forged("rogue")
	h.hold(gear["dagger"], "r")
	h.hold(gear["dirk"], "l", true)


static func _ranger(h: HeroFigure) -> void:
	h.base("Male_Ranger", "T_Ranger_BaseColor", ["Legs", "Arms", "Boots"])
	h.head("Dark", Color(0.24, 0.15, 0.1), true)
	var gear := h.forged("ranger")
	gear["crossbow"].set_meta("aim", true)
	h.hold(gear["crossbow"], "r")


static func _druid(h: HeroFigure) -> void:
	h.base("Female_Ranger", "T_Ranger_3_BaseColor", ["Boots"])
	h.head("Dark", Color(0.45, 0.2, 0.1), true)
	h.hands("Dark", 0.13)
	var gear := h.forged("druid")
	h.hold(HeroProps.lit_staff(gear["staff"], gear["crystal"], Color(0.45, 1.0, 0.4), 0.745), "r")
