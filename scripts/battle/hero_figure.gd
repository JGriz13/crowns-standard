class_name HeroFigure
extends RefCounted
## One character being dressed by HeroKit. Every piece shares the outfit's skeleton, so armour,
## cloth and weapons all follow the same animations. Positions are in the rest pose (see MeshKit).

var id: String
var team: Color
var root: Node3D
var sk: Skeleton3D
var sex := "Male"
var upright: Node3D       # a staff that UnitModel keeps vertical, if this hero carries one
var _skin: Skin


func _init(p_id: String, p_team: Color) -> void:
	id = p_id
	team = p_team


# --- Flesh and outfit -----------------------------------------------------

## Start from a Quaternius outfit, keeping only the parts named (all of them if empty).
func base(outfit: String, texture: String, parts: Array) -> void:
	sex = outfit.get_slice("_", 0)
	root = (load(HeroKit.DIR + outfit + ".gltf") as PackedScene).instantiate()
	sk = root.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		_skin = m.skin
		var part := String(m.name).trim_prefix(outfit + "_")
		var keep := parts.is_empty()
		for p: String in parts:
			keep = keep or part == p or part.ends_with("_" + p)
		if not keep:
			sk.remove_child(m)
			m.free()
			continue
		m.set_surface_override_material(0, HeroKit.once("mat_" + texture, func() -> Material:
			var mat: StandardMaterial3D = (m.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
			mat.albedo_texture = load(HeroKit.DIR + texture + ".png")
			return mat))


## The bare base character: source for heads, hands and fitted plate.
func _body() -> Dictionary:
	return HeroKit.once("body" + sex, func() -> Dictionary:
		var inst: Node = (load(HeroKit.DIR + "Superhero_%s_FullBody.gltf" % sex) as PackedScene).instantiate()
		var out := {"face": []}
		for m: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			if String(m.name).to_lower().begins_with("superhero"):
				out["mesh"] = m.mesh
				out["skin"] = m.skin
				out["mat"] = m.mesh.surface_get_material(0)
			else:
				out["face"].append([m.mesh, m.skin, m.mesh.surface_get_material(0)])
		inst.free()
		return out)


func _skin_material(tone: String) -> Material:
	return HeroKit.once("skin%s%s" % [sex, tone], func() -> Material:
		var mat: StandardMaterial3D = (_body()["mat"] as StandardMaterial3D).duplicate()
		if tone == "Light":
			mat.albedo_texture = load(HeroKit.DIR + "T_Superhero_%s_Light.png" % sex)
		mat.subsurf_scatter_enabled = true
		mat.subsurf_scatter_strength = 0.15
		return mat)


func _add(mesh: Mesh, mats: Array, skin: Skin = null) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.skin = skin if skin else _skin
	sk.add_child(m)
	m.skeleton = NodePath("..")
	for i in mini(mats.size(), mesh.get_surface_count()):
		m.set_surface_override_material(i, mats[i])


func _piece(key: String, make: Callable) -> Mesh:
	return HeroKit.once("%s_%s" % [id, key], make)


## hooded trims the crown and back of the skull so it can't poke through a hood.
func head(tone: String, hair: Array, hair_color := Color.WHITE, hooded := false) -> void:
	var b := _body()
	_add(HeroKit.once("head%s%s" % [sex, hooded], func() -> Mesh:
		var planes: Array[Plane] = [Plane(Vector3.UP, 1.49 if sex == "Male" else 1.42), Plane(Vector3.LEFT, -0.11), Plane(Vector3.RIGHT, -0.11)]
		if hooded:
			var eyes := 1.69 if sex == "Male" else 1.63
			planes.append(Plane(Vector3(0, -1, 0.55).normalized(), Vector3(0, eyes + 0.085, 0.06)))
		return MeshKit.cut(b["mesh"], planes)),
		[_skin_material(tone)], b["skin"])
	for f: Array in b["face"]:
		_add(f[0], [f[2]], f[1])
	for h: String in hair:
		var src: Array = HeroKit.once("hair" + h, func() -> Array:
			var inst: Node = (load(HeroKit.DIR + h + ".gltf") as PackedScene).instantiate()
			var m: MeshInstance3D = inst.find_children("*", "MeshInstance3D", true, false)[0]
			var r := [m.mesh, m.skin, m.mesh.surface_get_material(0)]
			inst.free()
			return r)
		var mat: StandardMaterial3D = (src[2] as StandardMaterial3D).duplicate()
		mat.albedo_color = hair_color
		_add(src[0], [mat], src[1])


## Bare hands, for outfits whose sleeves end at the wrist.
func hands(tone: String) -> void:
	var b := _body()
	for s: float in [1.0, -1.0]:
		_add(HeroKit.once("hand%s%d" % [sex, int(s)], func() -> Mesh: return MeshKit.cut(b["mesh"], [Plane(Vector3(s, 0, 0), 0.6)])), [_skin_material(tone)], b["skin"])


# --- Gear forged in Blender (tools/blender) --------------------------------

## Put on everything worn in assets/models/<name>/<name>.glb. Returns the loose items, by name.
func forged(name: String) -> Dictionary:
	var dir := "res://assets/models/%s/%s" % [name, name]
	var mat: ShaderMaterial = HeroKit.once("forged%s%s" % [name, team.to_html()], func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/armor.gdshader")
		m.set_shader_parameter("team", team)
		for map in ["color", "orm", "mask", "normal"]:
			m.set_shader_parameter(map + "_map", load("%s_%s.png" % [dir, map]))
		return m)
	var parts: Dictionary = HeroKit.once("forged" + name, func() -> Dictionary:
		var inst: Node = (load(dir + ".glb") as PackedScene).instantiate()
		var out := {}
		for m: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			out[String(m.name)] = [m.mesh, m.skin]
		inst.free()
		# Blender turns bones its own way, so bind the gear to this skeleton's rest pose by name.
		var skin := Skin.new()
		for i in (out["body"][1] as Skin).get_bind_count():
			var bone: StringName = (out["body"][1] as Skin).get_bind_name(i)
			skin.add_named_bind(bone, sk.get_bone_global_rest(sk.find_bone(bone)).affine_inverse())
		out["body"][1] = skin
		return out)
	_add(parts["body"][0], [mat], parts["body"][1])
	var loose := {}
	for k: String in parts:
		if k != "body":
			var n := Node3D.new()
			var m := MeshInstance3D.new()
			m.mesh = parts[k][0]
			m.material_override = mat
			n.add_child(m)
			loose[k] = n
	return loose


# --- Armour ---------------------------------------------------------------

## A piece of the body's own surface, pushed outward and given a raised edge.
func plate(key: String, face: Material, edge: Material, inflate: float, planes: Array, rim := 0.011) -> void:
	var b := _body()
	var typed: Array[Plane] = []
	typed.assign(planes)
	_add(_piece(key, func() -> Mesh: return MeshKit.cut(b["mesh"], typed, inflate, rim)), [face, edge], b["skin"])


func _all_on(bone: String) -> Callable:
	return func(_p: Vector3, _u: float, _v: float) -> Dictionary: return {bone: 1.0}


func ring(key: String, at: Vector3, radius: float, thick: float, mat: Material, bone: String, squash: float) -> void:
	_add(_piece(key, func() -> Mesh:
		return MeshKit.lathe([Vector2(radius, -thick), Vector2(radius + 0.012, -thick * 0.6), Vector2(radius + 0.012, thick * 0.6), Vector2(radius, thick)], 26, squash, Callable(),
			func(p: Vector3, _v: float) -> Vector3: return p + at, _skin, _all_on(bone))), [mat])


# --- Cloth ----------------------------------------------------------------

## Legs carry the hem of skirts and robes: pelvis at the waist, thighs then calves below.
func _leg_weights(p: Vector3, _u: float, _v: float) -> Dictionary:
	var l := clampf(0.5 + p.x / 0.26, 0.0, 1.0)
	if p.y > 0.6:
		var leg := smoothstep(0.98, 0.6, p.y)
		return {"pelvis": 1.0 - leg, "thigh_l": leg * l, "thigh_r": leg * (1.0 - l)}
	var calf := smoothstep(0.6, 0.35, p.y) * 0.75
	return {"thigh_l": l * (1.0 - calf), "thigh_r": (1.0 - l) * (1.0 - calf), "calf_l": l * calf, "calf_r": (1.0 - l) * calf}


func skirt(key: String, mat: Material, top: float, bottom: float, r_top: float, r_bottom: float, fold: float, folds: int) -> void:
	_add(_piece(key, func() -> Mesh:
		return MeshKit.sheet(72, 14, func(u: float, v: float) -> Vector3:
			var a := u * TAU + PI  # seam at the back
			var r := lerpf(r_top, r_bottom, pow(v, 0.6)) + fold * v * sin(a * folds) + (0.006 * absf(sin(a * folds * 0.5)) if fold == 0.0 else 0.0)
			return Vector3(sin(a) * r, lerpf(top, bottom, v), cos(a) * r * lerpf(0.82, 0.95, v) - 0.015), _skin, _leg_weights)), [mat])


## A hanging strip of cloth, such as a tabard, from top to bottom (front if z > 0).
func panel(key: String, color: Color, top: Vector3, bottom: Vector3, w_top: float, w_bottom: float, emblem: bool) -> void:
	var front := signf(top.z)
	_add(_piece(key, func() -> Mesh:
		return MeshKit.sheet(8, 20, func(u: float, v: float) -> Vector3:
			var x := (u - 0.5) * 2.0 * lerpf(w_top, w_bottom, v)
			var p := top.lerp(bottom, v)
			return Vector3(x, p.y, p.z + front * (0.02 * sin(v * PI * 1.1) - x * x * 1.6) + 0.006 * sin(u * 14.0) * v), _skin,
			func(p: Vector3, _u: float, _v: float) -> Dictionary:
				if p.y > 1.02:
					var k := clampf((p.y - 1.02) / 0.25, 0, 1)
					return {"spine_03": k, "spine_01": 1.0 - k}
				return _leg_weights(p, 0.0, 0.0))), [HeroKit.cloth(color, HeroKit.TRIM, 0.06, emblem, 0.02)])


## A cape from the shoulders down to height `hem`.
func cape(color: Color, hem: float, half_width: float) -> void:
	var top := 1.47 if sex == "Male" else 1.4
	_add(_piece("cape", func() -> Mesh:
		return MeshKit.sheet(30, 24, func(u: float, v: float) -> Vector3:
			var s := (u - 0.5) * 2.0
			var w := lerpf(half_width, half_width * 1.75, pow(v, 0.8))
			var z := lerpf(-0.135, -0.36, pow(v, 0.6)) + s * s * lerpf(0.13, 0.12, v)
			z += sin(s * 8.0) * 0.028 * smoothstep(0.05, 0.6, v) + sin(s * 15.0 + 1.0) * 0.01 * v
			return Vector3(s * w, lerpf(top + 0.035 * (1.0 - s * s), hem + 0.02 * sin(s * 8.0), v), z), _skin,
			func(p: Vector3, _u: float, v: float) -> Dictionary:
				var k := smoothstep(0.0, 0.55, v)
				var leg := smoothstep(0.5, 1.0, v) * 0.35
				var side := clampf(0.5 + p.x / 0.4, 0, 1)
				return {"spine_03": 1.0 - k, "pelvis": k * (1.0 - leg), "thigh_l": k * leg * side, "thigh_r": k * leg * (1.0 - side)})),
		[HeroKit.cloth(color, color.lightened(0.45), 0.035, false, 0.07)])


## A short shoulder cape that hides the join between robe and cloak.
func mantle(color: Color) -> void:
	_add(_piece("mantle", func() -> Mesh:
		return MeshKit.sheet(48, 8, func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var r := lerpf(0.085, 0.255, pow(v, 0.75)) + 0.006 * sin(a * 12.0) * v
			return Vector3(sin(a) * r * 1.02, lerpf(1.545, 1.37, v * v), cos(a) * r * 0.82 - 0.02), _skin,
			func(p: Vector3, _u: float, v: float) -> Dictionary:
				var arm := clampf((absf(p.x) - 0.12) / 0.2, 0, 1) * 0.55 * v
				return {"spine_03": 1.0 - arm, "upperarm_l" if p.x > 0 else "upperarm_r": arm})), [HeroKit.cloth(color, HeroKit.TRIM, 0.09, false, 0.0, true)])


## Wide bell sleeves on the forearms.
func sleeves(mat: Material) -> void:
	for s: float in [1.0, -1.0]:
		var tag := "l" if s > 0 else "r"
		_add(_piece("sleeve_" + tag, func() -> Mesh:
			return MeshKit.sheet(20, 10, func(u: float, v: float) -> Vector3:
				var a := u * TAU
				var r := lerpf(0.058, 0.1, v * v)
				return Vector3(s * lerpf(0.36, 0.72, v), 1.425 + cos(a) * r - v * v * 0.03, -0.035 + sin(a) * r * (1.0 + 0.7 * v * v) - v * v * 0.04), _skin,
				func(_p: Vector3, _u: float, v: float) -> Dictionary:
					var k := smoothstep(0.05, 0.3, v)
					return {"upperarm_" + tag: 1.0 - k, "lowerarm_" + tag: k})), [mat])


func beard(color: Color) -> void:
	_add(_piece("longbeard", func() -> Mesh:
		return MeshKit.sheet(14, 12, func(u: float, v: float) -> Vector3:
			var s := (u - 0.5) * 2.0
			var w := 0.062 * (1.0 - pow(v, 2.2)) + 0.004
			return Vector3(s * w + 0.006 * sin(v * 12.0), 1.64 - v * 0.27, 0.085 + 0.05 * (1.0 - s * s) * (1.0 - v * 0.4) + 0.035 * v + 0.004 * sin(s * 22.0)), _skin,
			func(_p: Vector3, _u: float, v: float) -> Dictionary: return {"Head": 1.0 - v * 0.6, "spine_03": v * 0.6})), [HeroKit.matte(color, 0.9, 1.6, 14.0)])


## A scarf over the nose and mouth.
func mask(color: Color) -> void:
	_add(_piece("mask", func() -> Mesh:
		return MeshKit.lathe([Vector2(0.098, 1.46), Vector2(0.09, 1.52), Vector2(0.086, 1.56), Vector2(0.082, 1.588)], 24, 1.22,
			func(a: float, v: float) -> float: return 0.012 * pow(maxf(0.0, cos(a)), 6.0) * v + 0.003 * sin(v * 20.0 + a * 2.0),
			func(p: Vector3, _v: float) -> Vector3: return p + Vector3(0, 0, -0.012), _skin, _all_on("Head"))), [HeroKit.cloth(color, color, 0.0, false, 0.0)])


# --- Things that hang from a bone ------------------------------------------

## Attach a node to a bone, placed in rest-pose coordinates.
func _attach(n: Node3D, bone: String, at: Transform3D) -> void:
	var key := "at_" + bone
	var ba: BoneAttachment3D = sk.get_node_or_null(key)
	if ba == null:
		ba = BoneAttachment3D.new()
		ba.name = key
		sk.add_child(ba)
		ba.bone_name = bone
	ba.add_child(n)
	n.transform = sk.get_bone_global_rest(sk.find_bone(bone)).affine_inverse() * at


## parts: [mesh, material key] pairs from HeroProps, modelled on the male head.
func head_piece(parts: Array, mats: Dictionary) -> void:
	var shift := Vector3.ZERO if sex == "Male" else Vector3(0, -0.062, -0.045)
	for p: Array in parts:
		var m := MeshInstance3D.new()
		m.mesh = p[0]
		m.material_override = mats[p[1]]
		_attach(m, "Head", Transform3D(Basis(), shift))


## Put a weapon in a fist. In the T-pose the fist's axis runs front to back, thumb forward.
func hold(n: Node3D, side: String, reverse := false) -> void:
	var palm := Vector3.ZERO
	for b in ["index_01_", "middle_01_", "ring_01_", "pinky_01_"]:
		palm += sk.get_bone_global_rest(sk.find_bone(b + side)).origin / 4.0
	palm.y -= 0.032
	var up := Vector3(0, 0, -1.0 if reverse else 1.0)          # where the blade points
	var out := Vector3(1.0 if side == "l" else -1.0, 0, 0)     # along the arm
	var b := Basis(out, up, out.cross(up))
	if n.has_meta("aim"):  # barrel (-Z) along the arm, top of the weapon towards the thumb
		b = Basis(up.cross(-out), up, -out)
	_attach(n, "hand_" + side, Transform3D(b, palm))
	if n.has_meta("upright"):
		upright = n


## Strap a shield to the left forearm, facing away from the back of it, top towards the thumb.
func shield(n: Node3D) -> void:
	var e := sk.get_bone_global_rest(sk.find_bone("lowerarm_l")).origin
	var w := sk.get_bone_global_rest(sk.find_bone("hand_l")).origin
	_attach(n, "lowerarm_l", Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), e.lerp(w, 0.6) + Vector3(0, 0.06, 0.02)))


func back(n: Node3D) -> void:
	_attach(n, "spine_03", Transform3D(Basis.from_euler(Vector3(0.12, 0, 0.5)), Vector3(-0.07, 1.33, -0.2)))


func hip(scene: String, at: Vector3, rot: Vector3, k: float) -> void:
	_attach((load(scene) as PackedScene).instantiate(), "pelvis", Transform3D(Basis.from_euler(rot).scaled(Vector3.ONE * k), at))


## Fern fronds and flowers sprouting from the shoulders.
func leaves() -> void:
	for s: float in [1.0, -1.0]:
		var n := Node3D.new()
		for i in 3:
			var f: Node3D = (load("res://assets/models/nature/%s.gltf" % ("Plant_1" if i < 2 else "Flower_3_Single")) as PackedScene).instantiate()
			f.scale = Vector3.ONE * (0.15 if i < 2 else 0.075)
			f.rotation = Vector3(-0.3 + i * 0.35, i * 2.0, -s * 0.5)
			n.add_child(f)
		_attach(n, "clavicle_l" if s > 0 else "clavicle_r", Transform3D(Basis(), Vector3(s * 0.15, 1.39, -0.04)))
