class_name Fx
extends RefCounted
## One-shot visual effects: particle bursts, light flashes and projectile trails.
## Uses CPUParticles3D so effects also run in headless tests and simulations.

static var _quad: QuadMesh


static func _mesh() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE * 1.7  # the soft texture fades out, so the visible core is ~1
	return _quad


static func _particles(color: Color, glow: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _mesh()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = TerrainView._soft_dot()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	if glow:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 2.0
	p.material_override = mat
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color.lightened(0.3), 0.0))
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## A burst of sparks. rise=true makes them float upward (heals, blessings) instead of exploding.
static func burst(parent: Node3D, pos: Vector3, color: Color, amount := 24, speed := 2.5,
		size := 0.09, lifetime := 0.6, rise := false, glow := true) -> void:
	var p := _particles(color, glow)
	p.one_shot = true
	p.amount = amount
	p.lifetime = lifetime
	p.explosiveness = 0.85
	p.direction = Vector3.UP
	p.spread = 25.0 if rise else 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, 1.2, 0) if rise else Vector3(0, -5, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35 if rise else 0.1
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	parent.get_tree().create_timer(lifetime + 0.6, false).timeout.connect(p.queue_free)


## Billowing smoke (fireball aftermath, fog clouds, teleport puffs).
static func smoke(parent: Node3D, pos: Vector3, color := Color(0.35, 0.33, 0.32), amount := 14, radius := 0.6) -> void:
	var p := _particles(Color(color, 0.24), false)
	p.one_shot = true
	p.amount = amount
	p.lifetime = 1.4
	p.explosiveness = 0.7
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0, 0.4, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.5
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	parent.get_tree().create_timer(2.2, false).timeout.connect(p.queue_free)


## A brief point light, e.g. an explosion lighting up the terrain.
static func flash(parent: Node3D, pos: Vector3, color: Color, energy := 4.0, light_range := 4.0, duration := 0.45) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.shadow_enabled = false
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, duration)
	tw.tween_callback(l.queue_free)


## A continuous particle trail that follows a moving node (projectiles).
static func trail(node: Node3D, color: Color, size := 0.07) -> void:
	var p := _particles(color, true)
	p.amount = 24
	p.lifetime = 0.35
	p.local_coords = false
	p.direction = Vector3.ZERO
	p.spread = 180.0
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.3
	p.gravity = Vector3.ZERO
	p.scale_amount_min = size * 0.4
	p.scale_amount_max = size
	node.add_child(p)
	p.emitting = true


## Steady flames for burning ground.
static func fire(parent: Node3D, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = pos
	var p := _particles(Color(1.0, 0.5, 0.1), true)
	p.amount = 18
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.2
	p.gravity = Vector3(0, 0.6, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.35, 0.05, 0.35)
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.16
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.3, 1.0))
	ramp.set_color(1, Color(0.8, 0.15, 0.05, 0.0))
	p.color_ramp = ramp
	root.add_child(p)
	p.emitting = true
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.2)
	l.light_energy = 1.2
	l.omni_range = 2.2
	l.position.y = 0.5
	root.add_child(l)
	return root


## A standing bank of fog filling a square of the given half-width.
static func fog(parent: Node3D, pos: Vector3, half: float) -> Node3D:
	var p := _particles(Color(0.86, 0.89, 0.92), false)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	var c := Color(0.86, 0.89, 0.92)
	ramp.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.12), Color(c, 0.12), Color(c, 0.0)])
	p.color_ramp = ramp
	p.amount = 46
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.direction = Vector3(1, 0, 0.3)
	p.spread = 180.0
	p.initial_velocity_min = 0.04
	p.initial_velocity_max = 0.14
	p.gravity = Vector3.ZERO
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(half - 0.25, 0.45, half - 0.25)
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.3
	parent.add_child(p)
	p.position = pos + Vector3(0, 0.6, 0)
	return p
