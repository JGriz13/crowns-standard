class_name HeroFigure
extends RefCounted
## One character being dressed by HeroKit. Everything worn shares the outfit's skeleton, so it all
## follows the same animations. Positions are in the rest pose (see MeshKit).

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
				out["face"].append([m.mesh, m.skin, m.mesh.surface_get_material(0), "brow" in String(m.name).to_lower()])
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


func _add(mesh: Mesh, mats: Array, skin: Skin = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.skin = skin if skin else _skin
	sk.add_child(m)
	m.skeleton = NodePath("..")
	for i in mini(mats.size(), mesh.get_surface_count()):
		m.set_surface_override_material(i, mats[i])
	return m


## hooded trims the crown and back of the skull so it can't poke through a hood.
func head(tone: String, hair_color: Color, hooded := false) -> void:
	var b := _body()
	_add(HeroKit.once("head%s%s" % [sex, hooded], func() -> Mesh:
		var planes: Array[Plane] = [Plane(Vector3.UP, 1.49 if sex == "Male" else 1.42), Plane(Vector3.LEFT, -0.11), Plane(Vector3.RIGHT, -0.11)]
		if hooded:
			var eyes := 1.69 if sex == "Male" else 1.63
			planes.append(Plane(Vector3(0, -1, 0.55).normalized(), Vector3(0, eyes + 0.085, 0.06)))
		return MeshKit.cut(b["mesh"], planes)),
		[_skin_material(tone)], b["skin"])
	for f: Array in b["face"]:
		var fm: Material = f[2]
		if f[3]:  # eyebrows match the hair
			fm = fm.duplicate()
			(fm as StandardMaterial3D).albedo_color = hair_color
		_add(f[0], [fm], f[1])


## Bare hands, for outfits whose sleeves end at the wrist, or bare arms from a smaller `reach` out.
func hands(tone: String, reach := 0.6) -> void:
	var b := _body()
	for s: float in [1.0, -1.0]:
		_add(HeroKit.once("hand%s%d%.2f" % [sex, int(s), reach], func() -> Mesh: return MeshKit.cut(b["mesh"], [Plane(Vector3(s, 0, 0), reach), Plane(Vector3.UP, 1.2)])), [_skin_material(tone)], b["skin"])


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
	_add(parts["body"][0], [mat], parts["body"][1]).set_meta("forged", true)
	var loose := {}
	for k: String in parts:
		if k != "body":
			var n := Node3D.new()
			var m := MeshInstance3D.new()
			m.mesh = parts[k][0]
			m.material_override = mat
			m.set_meta("forged", true)
			n.add_child(m)
			loose[k] = n
	return loose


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
