extends SceneTree
## Cover art: both armies crash together mid-field. Run from the project folder:
##   godot --path . -s tools/marketing/cover.gd -- <out.png> greenwood 40
var b: Node
func _initialize() -> void: _run.call_deferred()
func find(t: int, ty: String) -> Unit:
	for u: Unit in b.units:
		if u.team == t and u.type_id == ty: return u
	return null
func put(u: Unit, at: Vector3, clip: String, t: float, toward: Vector3) -> void:
	var c := Vector2i(roundi(at.x), roundi(at.z))
	u.position = Vector3(at.x, b.grid.top_y(c), at.z)
	u.face(toward)
	u._ring.visible = false
	var m: UnitModel = u.model
	m._anim.play(clip)
	m._anim.seek(t, true)
	m._anim.pause()
func orb(at: Vector3, col: Color, r: float) -> void:
	var mi := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = r; s.height = r * 2; mi.mesh = s
	var mat := StandardMaterial3D.new(); mat.emission_enabled = true; mat.emission = col; mat.emission_energy_multiplier = 6.0; mat.albedo_color = col
	mi.material_override = mat; b.add_child(mi); mi.position = at
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 3.0; l.omni_range = 2.5; b.add_child(l); l.position = at
	var tail := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = r * 0.8; cy.bottom_radius = 0.0; cy.height = r * 7
	tail.mesh = cy; var tm := mat.duplicate(); tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; tm.albedo_color = Color(col, 0.45); tail.material_override = tm
	b.add_child(tail); tail.position = at; tail.rotation_degrees = Vector3(0, 0, 90 if col.r < col.b else -90)
	tail.position.x += (-1 if col.r < col.b else 1) * r * 3.2
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(1260, 1000)
	b = load("res://scenes/battle/battle.tscn").instantiate(); root.add_child(b); await process_frame
	b.set_map(MapGen.build(a[1], int(a[2]))); b.start_battle("barbarian", "warlock", 0)
	await create_timer(0.8).timeout
	b.hud.visible = false
	# The most open flat stretch near the middle: 9 x 5 tiles of grass or rough ground at one height.
	var g: BattleGrid = b.grid
	var best := Vector2i(12, 9); var best_d := 999.0
	for cx in range(5, 19):
		for cz in range(3, 15):
			var h0 = g.height.get(Vector2i(cx, cz), 99); var ok := true
			for dx in range(-3, 4):
				for dz in range(-2, 2):
					var c := Vector2i(cx + dx, cz + dz)
					if not g.in_bounds(c) or g.height[c] != h0 or not (g.terrain[c] in [BattleGrid.Terrain.GRASS, BattleGrid.Terrain.ROUGH]):
						ok = false
			for dx in range(-6, 7):  # nothing tall between the camera and the clash
				for dz in range(2, 9):
					var c := Vector2i(cx + dx, cz + dz)
					if g.in_bounds(c) and g.terrain[c] in [BattleGrid.Terrain.FOREST, BattleGrid.Terrain.ROCK, BattleGrid.Terrain.WALL]:
						ok = false
			var d := Vector2(cx - 12, cz - 9).length()
			if ok and d < best_d: best_d = d; best = Vector2i(cx, cz)
	print("CLASH AT ", best, " ", best_d)
	var C := Vector3(best.x, 0, best.y)
	var R := Vector3(1, 0, 0.25); var L := Vector3(-1, 0, 0.25)
	put(find(0, "paladin"), C + Vector3(-0.62, 0, 0.35), find(0, "paladin").model._clip("strike"), 0.42, R)
	put(find(1, "paladin"), C + Vector3(0.62, 0, 0.05), find(1, "paladin").model._clip("block"), 0.25, L)
	put(find(0, "rogue"), C + Vector3(-1.45, 0, 1.55), "Sprint", 0.32, R + Vector3(0, 0, -0.1))
	put(find(1, "rogue"), C + Vector3(1.55, 0, 1.0), find(1, "rogue").model._clip("stab"), 0.35, L + Vector3(0, 0, -0.2))
	put(find(0, "wizard"), C + Vector3(-2.2, 0, -1.3), "Spell_Simple_Shoot", 0.32, R)
	put(find(1, "wizard"), C + Vector3(2.5, 0, -0.3), "Spell_Simple_Shoot", 0.32, L)
	put(find(0, "ranger"), C + Vector3(-2.45, 0, 0.3), "Pistol_Shoot", 0.12, R + Vector3(0, 0, -0.35))
	put(find(1, "ranger"), C + Vector3(2.1, 0, -1.4), "Jog_Fwd", 0.3, L + Vector3(0, 0, 0.4))
	var gy: float = b.grid.top_y(best)
	var env: Environment = b._env
	var sky := Sky.new(); var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.22, 0.32, 0.55); sm.sky_horizon_color = Color(0.95, 0.62, 0.38)
	sm.ground_horizon_color = Color(0.5, 0.42, 0.36); sm.ground_bottom_color = Color(0.12, 0.11, 0.1)
	sm.sun_angle_max = 30.0; sky.sky_material = sm
	env.sky = sky; env.background_mode = Environment.BG_SKY
	orb(C + Vector3(-0.55, gy + 1.8, 0.1), Color(0.55, 0.3, 1.0), 0.12)
	orb(C + Vector3(0.55, gy + 2.0, 0.0), Color(1.0, 0.42, 0.08), 0.15)
	var cam := Camera3D.new(); b.add_child(cam)
	cam.fov = 35
	cam.position = C + Vector3(0.1, gy + 1.0, 8.4)
	cam.look_at(C + Vector3(0, gy + 1.3, 0.2))
	var attr := CameraAttributesPractical.new(); attr.dof_blur_far_enabled = true; attr.dof_blur_far_distance = 11.0; attr.dof_blur_amount = 0.08
	cam.attributes = attr
	cam.current = true
	var ui := CanvasLayer.new(); b.add_child(ui)
	var title := Label.new(); title.text = "CROWN'S STANDARD"
	title.add_theme_font_size_override("font_size", 104)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02))
	title.add_theme_constant_override("outline_size", 26)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6)); title.add_theme_constant_override("shadow_offset_y", 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 30; title.offset_bottom = 170
	await create_timer(0.6).timeout
	var img := root.get_texture().get_image()
	img.resize(630, 500, Image.INTERPOLATE_LANCZOS)
	img.save_png(a[0]); quit()
