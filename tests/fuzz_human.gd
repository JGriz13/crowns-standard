extends SceneTree
## Monkey test of the human input path: a fake player clicks units, tiles, ability hotkeys,
## the roster and End Turn at random against the Tactical AI. Any script error shows up
## in the output. Run:
##   Godot_console.exe --headless --path . -s tests/fuzz_human.gd -- [seed] [actions]

var b: Node
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_run.call_deferred()


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	b._unhandled_input(e)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	rng.seed = int(args[0]) if args.size() > 0 else 1
	var actions := int(args[1]) if args.size() > 1 else 400
	Engine.time_scale = 20.0
	b = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(b)
	await process_frame
	seed(rng.seed)
	b._on_mode_chosen("ai_tactical")
	b._on_map_chosen("random")
	b._on_archetype_chosen(Catalog.commander_ids()[rng.randi() % Catalog.commander_ids().size()])
	var done := 0
	var stuck := 0
	while done < actions and b.state != b.State.GAME_OVER:
		if not b._human_turn() or b.state == b.State.BUSY:
			await create_timer(0.2).timeout
			stuck += 1
			if stuck > 400:
				print("FUZZ STUCK: state=%d team=%d busy=%s" % [b.state, b.team, b._ai_busy])
				break
			continue
		stuck = 0
		done += 1
		var mine: Array = b._ready_units(b.team)
		match rng.randi() % 8:
			0, 1:  # click one of my ready units
				if not mine.is_empty():
					b._on_click(mine[rng.randi() % mine.size()].cell)
			2:  # click a random tile (moves if reachable)
				b._on_click(Vector2i(rng.randi() % BattleGrid.WIDTH, rng.randi() % BattleGrid.DEPTH))
			3:  # ability hotkey, then a valid target if there is one
				_key([KEY_1, KEY_2, KEY_3, KEY_4][rng.randi() % 4])
				if b.state == b.State.TARGETING and not b._targets.is_empty():
					b._on_click(b._targets[rng.randi() % b._targets.size()])
			4:  # hover somewhere (exercises picking and path preview)
				b._update_hover(Vector2i(rng.randi() % BattleGrid.WIDTH, rng.randi() % BattleGrid.DEPTH))
				b._rehover()
			5:  # roster click, or cancel
				match rng.randi() % 2:
					0: b._on_roster_pressed(rng.randi() % maxi(1, b.units.size()))
					1: _key(KEY_ESCAPE)
			7:  # a Commander power, then a target if it asks for one
				b._on_power_pressed(["command", "signature"][rng.randi() % 2])
				if b.state == b.State.COMMANDING and not b._targets.is_empty() and rng.randf() < 0.8:
					b._on_click(b._targets[rng.randi() % b._targets.size()])
			6:  # end turn (button or Space)
				if rng.randf() < 0.5:
					b._on_end_pressed()
				else:
					_key(KEY_SPACE)
		await create_timer(0.05).timeout
	print("FUZZ DONE actions=%d round=%d state=%d" % [done, b.round_num, b.state])
	quit()
