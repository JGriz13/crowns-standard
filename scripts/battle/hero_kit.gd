class_name HeroKit
extends RefCounted
## Wardrobe department: dresses each class from the CC0 Quaternius outfits and base characters
## (see assets/CREDITS.md) plus armour, cloth, hats and weapons built here with MeshKit.
## Built pieces are cached, so only the first unit of each class costs anything.

const DIR := "res://assets/models/heroes/"
const PROPS := "res://assets/models/props/"
const GOLD := Color(0.95, 0.72, 0.3)
const TRIM := Color(0.92, 0.74, 0.35)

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

static func metal(color: Color, rough := 0.35) -> StandardMaterial3D:
	return once("metal%s%.2f" % [color.to_html(), rough], func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = 0.85
		m.roughness = rough
		m.roughness_texture = grain(0.02, 31, Color(0.55, 0.55, 0.55), Color.WHITE)
		m.normal_enabled = true
		m.normal_texture = grain_normal(0.03, 32)
		m.normal_scale = 0.25
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 3.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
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


static func cloth(color: Color, trim_color := TRIM, trim := 0.05, emblem := false, sway := 0.03, closed := false) -> ShaderMaterial:
	return once("cloth%s%s%.3f%s%.3f%s" % [color.to_html(), trim_color.to_html(), trim, emblem, sway, closed], func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/cloth.gdshader")
		m.set_shader_parameter("color", color)
		m.set_shader_parameter("trim_color", trim_color)
		m.set_shader_parameter("trim", trim)
		m.set_shader_parameter("emblem", 1.0 if emblem else 0.0)
		m.set_shader_parameter("sway", sway)
		m.set_shader_parameter("sides", 0.0 if closed else 1.0)
		m.set_shader_parameter("weave", grain_normal(0.09, 35))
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
	var steel := metal(Color(0.78, 0.8, 0.84), 0.38)
	var gold := metal(GOLD, 0.32)
	h.base("Male_Ranger", "T_Ranger_2_BaseColor", ["Legs", "Arms", "Boots"])
	h.head("Light", [])
	# Plate cut from the muscled base body and pushed outward, so it fits and flexes with it.
	h.plate("cuirass", steel, gold, 0.022, [Plane(Vector3.UP, 1.03), Plane(Vector3.DOWN, -1.5),
		Plane(Vector3.LEFT, -0.185), Plane(Vector3.RIGHT, -0.185)])
	for s: float in [1.0, -1.0]:
		var out := Vector3(s, 0, 0)
		var tag := "l" if s > 0 else "r"
		h.plate("upperarm_" + tag, steel, gold, 0.02, [Plane(out, 0.27), Plane(-out, -0.40)])
		h.plate("vambrace_" + tag, steel, gold, 0.024, [Plane(out, 0.47), Plane(-out, -0.655)])
		h.plate("cuisse_" + tag, steel, gold, 0.026, [Plane(Vector3.UP, 0.6), Plane(Vector3.DOWN, -0.83), Plane(out, 0.012)])
		h.plate("greave_" + tag, steel, gold, 0.034, [Plane(Vector3.UP, 0.15), Plane(Vector3.DOWN, -0.45), Plane(out, 0.012)])
		h.dome("pauldron_" + tag, Vector3(s * 0.205, 1.455, -0.02), Vector3(0.125, 0.105, 0.125), Vector3(0, 0, -s * 0.45), "upperarm_" + tag, steel, gold)
		h.dome("knee_" + tag, Vector3(s * 0.095, 0.5, 0.045), Vector3(0.062, 0.07, 0.05), Vector3(PI / 2.0, 0, 0), "calf_" + tag, gold, steel)
	h.skirt("fauld", steel, 1.06, 0.84, 0.17, 0.235, 0.0, 18)
	h.panel("tabard_f", h.team, Vector3(0, 1.36, 0.165), Vector3(0, 0.46, 0.2), 0.13, 0.17, true)
	h.ring("belt", Vector3(0, 1.05, -0.01), 0.182, 0.02, gold, "spine_01", 0.82)
	h.cape(h.team, 0.3, 0.2)
	h.head_piece(once("helm", HeroProps.helm), {"steel": steel, "gold": gold,
		"dark": matte(Color(0.02, 0.02, 0.03)), "plume": cloth(h.team, h.team.lightened(0.25), 0.0, false, 0.02)})
	h.hold(HeroProps.sword(), "r")
	h.shield(HeroProps.shield(h.team))


static func _wizard(h: HeroFigure) -> void:
	var robe := Color(0.24, 0.17, 0.42)
	var gold := metal(GOLD)
	h.base("Male_Peasant", "T_Peasant_BaseColor", ["Feet", "Legs"])
	h.head("Light", ["Hair_Beard"], Color(0.88, 0.88, 0.92))
	h.hands("Light")
	h.plate("robe_top", cloth(robe, TRIM, 0.0, false, 0.0), gold, 0.03, [Plane(Vector3.UP, 1.0), Plane(Vector3.DOWN, -1.5),
		Plane(Vector3.LEFT, -0.42), Plane(Vector3.RIGHT, -0.42)], 0.012)
	h.skirt("robe", cloth(robe, TRIM, 0.035, false, 0.015, true), 1.08, 0.05, 0.175, 0.34, 0.02, 9)
	h.sleeves(cloth(robe, TRIM, 0.07, false, 0.02, true))
	h.panel("stole", h.team, Vector3(0, 1.4, 0.175), Vector3(0, 0.34, 0.325), 0.09, 0.12, true)
	h.ring("sash", Vector3(0, 1.07, -0.005), 0.19, 0.028, matte(Color(0.45, 0.28, 0.14), 0.6), "spine_01", 0.8)
	h.cape(h.team, 0.12, 0.24)
	h.mantle(h.team)
	h.beard(Color(0.86, 0.86, 0.9))
	h.head_piece(once("hat", HeroProps.hat), {"felt": cloth(robe, TRIM, 0.05, false, 0.0, true), "band": gold})
	h.hold(HeroProps.staff(Color(0.65, 0.4, 1.0), false), "r")
	h.hip(PROPS + "Book_7.gltf", Vector3(0.2, 0.98, 0.04), Vector3(0.1, 0.3, 1.5), 0.75)


static func _rogue(h: HeroFigure) -> void:
	h.base("Female_Ranger", "T_Ranger_2_BaseColor", [])
	h.head("Light", [], Color.WHITE, true)
	h.mask(h.team.darkened(0.25))
	h.cape(h.team, 0.62, 0.16)
	h.ring("sash", Vector3(0, 1.0, -0.03), 0.165, 0.022, cloth(h.team, h.team, 0.0, false, 0.0), "pelvis", 0.85)
	h.hold(HeroProps.dagger(), "r")
	h.hold(HeroProps.dagger(), "l", true)
	h.hip(PROPS + "Pouch_Large.gltf", Vector3(-0.17, 0.93, 0.02), Vector3(0, 1.4, 0), 0.62)


static func _ranger(h: HeroFigure) -> void:
	h.base("Male_Ranger", "T_Ranger_BaseColor", [])
	h.head("Dark", ["Hair_Beard"], Color(0.3, 0.18, 0.1), true)
	h.cape(h.team, 0.36, 0.2)
	h.hold(HeroProps.crossbow(), "r")
	h.back(HeroProps.quiver(h.team))


static func _druid(h: HeroFigure) -> void:
	h.base("Female_Ranger", "T_Ranger_3_BaseColor", ["Arms", "Arms_Bracer", "Body", "Body_Belts", "Boots", "Legs"])
	h.head("Dark", ["Hair_Long"], Color(0.45, 0.2, 0.1))
	h.cape(h.team, 0.2, 0.2)
	h.skirt("leafskirt", cloth(Color(0.26, 0.36, 0.16), Color(0.5, 0.42, 0.2), 0.05, false, 0.02, true), 1.02, 0.5, 0.17, 0.25, 0.015, 7)
	h.leaves()
	h.head_piece(once("antlers", HeroProps.antlers), {"bone": matte(Color(0.85, 0.78, 0.62), 0.6, 0.8, 10.0), "vine": matte(Color(0.22, 0.36, 0.14))})
	h.hold(HeroProps.staff(Color(0.45, 1.0, 0.4), true), "r")
	h.hip(PROPS + "Pouch_Large.gltf", Vector3(0.17, 0.92, 0.0), Vector3(0, -1.4, 0), 0.62)
