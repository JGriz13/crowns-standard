extends SceneTree
## Drive the real game window with synthetic mouse/keyboard input, for remote play-testing.
##   Godot.exe --path . --resolution 1920x1080 -s tools/remote_play.gd -- <control_dir>
## Write commands to <control_dir>/cmd.txt (one per line); the script runs them, deletes the
## file, and writes <control_dir>/done.txt with any output. Events go through
## Input.parse_input_event, i.e. the same path as a physical mouse (GUI first, then the game).
##
## Commands:
##   click X Y | rclick X Y | move X Y    mouse at window pixel X,Y
##   clickcell X Z                        left-click a visible part of grid cell (X, Z)
##   movecell X Z                         hover a visible part of grid cell (X, Z)
##   key NAME                             e.g. key 1, key ESCAPE, key TAB
##   wait SECONDS
##   shot NAME                            save a screenshot to <control_dir>/NAME.png
##   info                                 write the game state (units, cells, screen spots) to done.txt
##   quit

var dir := ""
var b: Node
var out := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	dir = OS.get_cmdline_user_args()[0]
	b = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(b)
	while true:
		await create_timer(0.15).timeout
		var path := dir + "/cmd.txt"
		if not FileAccess.file_exists(path):
			continue
		var text := FileAccess.get_file_as_string(path)
		DirAccess.remove_absolute(path)
		out.clear()
		for line in text.split("\n", false):
			var p := line.strip_edges().split(" ", false)
			if p.is_empty():
				continue
			match p[0]:
				"click", "rclick":
					await _click(Vector2(float(p[1]), float(p[2])), MOUSE_BUTTON_LEFT if p[0] == "click" else MOUSE_BUTTON_RIGHT)
				"move":
					_move(Vector2(float(p[1]), float(p[2])))
				"movecell":
					_move(_aim_cell(Vector2i(int(p[1]), int(p[2]))))
				"clickcell":
					await _click(_aim_cell(Vector2i(int(p[1]), int(p[2]))), MOUSE_BUTTON_LEFT)
				"key":
					await _key(p[1])
				"wait":
					await create_timer(float(p[1])).timeout
				"shot":
					await process_frame
					root.get_texture().get_image().save_png(dir + "/" + p[1] + ".png")
					out.append("saved " + p[1])
				"info":
					out.append(_info())
				"quit":
					quit()
					return
		var f := FileAccess.open(dir + "/done.txt", FileAccess.WRITE)
		f.store_string("\n".join(out) + "\nOK\n")
		f.close()


func _cell_screen(c: Vector2i) -> Vector2:
	return b.rig.camera.unproject_position(b.grid.cell_to_world(c))


## Like a player, aim at a part of the tile that is actually visible and picks it.
func _aim_cell(c: Vector2i) -> Vector2:
	for off in [Vector3.ZERO, Vector3(0.3, 0, 0.3), Vector3(-0.3, 0, 0.3), Vector3(0.3, 0, -0.3),
			Vector3(-0.3, 0, -0.3), Vector3(0, 0, 0.35), Vector3(0.35, 0, 0), Vector3(0, 0, -0.35), Vector3(-0.35, 0, 0)]:
		var sp: Vector2 = b.rig.camera.unproject_position(b.grid.cell_to_world(c) + off)
		if b._pick(sp) == c:
			return sp
	return _cell_screen(c)


func _move(pos: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = pos
	m.global_position = pos
	Input.parse_input_event(m)


func _click(pos: Vector2, button: MouseButton) -> void:
	_move(pos)
	await process_frame
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = pos
		e.global_position = pos
		e.button_index = button
		e.pressed = pressed
		Input.parse_input_event(e)
		await process_frame
	await create_timer(0.1).timeout


func _key(name: String) -> void:
	var code := OS.find_keycode_from_string(name)
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await process_frame


func _info() -> String:
	var lines := PackedStringArray()
	lines.append("round %d  team %d (%s)  state %d  MP %s AP %s  active %s" % [b.round_num, b.team,
		"AI" if b.ai_teams[b.team] else "human", b.state, b.mp, b.ap,
		b.active_unit.type_id if b.active_unit else "-"])
	for u: Unit in b.units:
		var s := _cell_screen(u.cell)
		var cds := []
		for k in u.cooldowns:
			cds.append("%s:%d" % [k, u.cooldowns[k]])
		lines.append("%s %-8s cell=(%d,%d) h=%d hp=%d/%d sh=%d act=%s acted=%s move=%d screen=(%d,%d) cd=%s ch=%s st=%s" % [
			"AZ" if u.team == 0 else "CR", u.type_id, u.cell.x, u.cell.y, b.grid.height[u.cell], u.hp, u.max_hp,
			u.shield, u.activated, u.acted, u.move_left, s.x, s.y, cds, u.charges, u.statuses.keys()])
	return "\n".join(lines)
