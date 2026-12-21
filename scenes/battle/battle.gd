extends Node3D
## Battle controller: rounds, alternating activations, each unit's points, input,
## ability resolution, victory.
##
## Flow: each round every unit gets its own fresh points (Movement + Action). Sides then alternate
## activations: one unit acts, then one enemy unit acts, and so on. If one side runs out of
## units to activate, the other side activates its remaining units in a row. When every unit
## has activated, the round ends. The side that goes first alternates each round.

enum State { SETUP, IDLE, TARGETING, COMMANDING, BUSY, GAME_OVER }

## Emitted as a round closes, with each side's unspent points (used by tools/simulate.gd).
signal round_ended(round_num: int, mp_left: Array[int], ap_left: Array[int])
## Emitted after an ability resolves; `before` maps each unit to [hp + shield, hp, team] beforehand.
signal ability_used(unit: Unit, id: String, before: Dictionary)
signal power_used(t: int, which: String)

const TEAM_NAMES: Array[String] = ["Azure Host", "Crimson Host"]
const TEAM_COLORS: Array[Color] = [Color(0.25, 0.45, 0.95), Color(0.85, 0.22, 0.2)]
## Every unit gets its own points each round: Movement equal to its speed, plus this much Action.
## The two trade 1:1 automatically within the unit (see points_left).
const UNIT_AP := 2
const BURN_DAMAGE := 3
## Starting army for the left side; the right side is mirrored.
const ARMY := [
	["ranger", Vector2i(2, 5)], ["wizard", Vector2i(1, 7)], ["paladin", Vector2i(2, 9)],
	["rogue", Vector2i(1, 11)],
]  # The Druid (and her wolves) is benched for now; her data and model are kept for a rework.

const MOVE_COLOR := Color(0.3, 0.6, 1.0, 0.4)
const MOVE_FAR_COLOR := Color(1.0, 0.65, 0.2, 0.4)  # reachable, but costs Action Points too
const ENEMY_COLOR := Color(1.0, 0.35, 0.2, 0.45)
const ALLY_COLOR := Color(0.3, 1.0, 0.45, 0.45)
const AREA_COLOR := Color(1.0, 0.25, 0.15, 0.5)
const SCHOOL_COLORS := {
	"physical": Color(0.9, 0.9, 0.85), "fire": Color(1.0, 0.45, 0.1), "arcane": Color(0.6, 0.4, 1.0),
	"radiant": Color(1.0, 0.9, 0.5), "nature": Color(0.4, 0.85, 0.3),
}

var grid: BattleGrid
var hud: Hud
var rig: CameraRig
var units: Array[Unit] = []
var zones: Array[Dictionary] = []  # {type, center, radius, team, turns, node}
var archetypes: Array[String] = ["", ""]  # each side's Commander (a Catalog.COMMANDERS id)
var cmd_cooldown: Array[int] = [0, 0]     # rounds until the Command can be used again
var sig_used: Array[bool] = [false, false]
var power_round: Array[int] = [0, 0]      # the round each Commander last used a power
var team_fx: Array[Dictionary] = [{}, {}]  # Signature effects in force: id -> rounds left
var team := 0                       # side whose activation it is
var round_num := 1
var state := State.SETUP
var selected: Unit = null
var active_unit: Unit = null        # the unit committed to the current activation
var ability_id := ""
var reach := {}
var hover := BattleGrid.NO_CELL

var ai_teams: Array[bool] = [false, false]  # which sides the computer plays
var _ai: BattleAI = null
var _ai_busy := false
var _setup_team := 0
var _last_mouse := Vector2(-1, -1)
var _env: Environment
var _sun: DirectionalLight3D
var _targets: Array[Vector2i] = []
var _range_layer: Node3D
var _aoe_layer: Node3D
var _cursor: MeshInstance3D


func _ready() -> void:
	_build_environment()
	grid = BattleGrid.new()
	add_child(grid)
	grid.load_map(MapGen.classic())
	TerrainView.light(grid.biome, _env, _sun)

	rig = CameraRig.new()
	add_child(rig)
	rig.rim.light_energy = TerrainView.LOOKS[grid.biome]["rim"]
	rig.position = Vector3((BattleGrid.WIDTH - 1) / 2.0, 1.0, (BattleGrid.DEPTH - 1) / 2.0)

	_range_layer = Node3D.new()
	add_child(_range_layer)
	_aoe_layer = Node3D.new()
	add_child(_aoe_layer)
	_cursor = _make_marker(Vector2i.ZERO, Color(1, 1, 0.6, 0.35), self)
	_cursor.visible = false

	hud = Hud.new()
	add_child(hud)
	hud.end_turn_pressed.connect(_on_end_pressed)
	hud.cancel_pressed.connect(func(): if _human_turn(): _cancel())
	hud.power_pressed.connect(_on_power_pressed)
	hud.ability_pressed.connect(_on_ability_button)
	hud.mode_chosen.connect(_on_mode_chosen)
	hud.map_chosen.connect(_on_map_chosen)
	hud.roster_pressed.connect(_on_roster_pressed)
	hud.archetype_chosen.connect(_on_archetype_chosen)
	hud.restart_pressed.connect(func(): get_tree().reload_current_scene())

	for t in 2:
		for entry in ARMY:
			_spawn(entry[0], t, entry[1] if t == 0 else grid.twin(entry[1]))

	hud.add_log("[b]Crown's Standard[/b]")
	hud.show_mode_select()


func _build_environment() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.07, 0.1)
	# The sky isn't shown, but it lights the scene and reflects in metal, water and ice.
	# TerrainView.light() recolours it, the sun and the backdrop for each biome.
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.45, 0.7)
	sky_mat.sky_horizon_color = Color(0.75, 0.72, 0.65)
	sky_mat.ground_bottom_color = Color(0.18, 0.16, 0.13)
	sky_mat.ground_horizon_color = Color(0.5, 0.45, 0.38)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 2.2
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	_sun = sun
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.light_angular_distance = 0.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, -140, 0)
	fill.light_color = Color(0.55, 0.65, 1.0)
	fill.light_energy = 0.28
	fill.light_specular = 0.0  # or whole rivers glitter blue
	add_child(fill)


func _spawn(type_id: String, t: int, c: Vector2i) -> Unit:
	var u := Unit.new()
	add_child(u)
	u.setup(type_id, t, TEAM_COLORS[t])
	grid.place_unit(u, c)
	u.position = grid.cell_to_world(c)
	u.bar = hud.add_unit_bar(u.data["name"], TEAM_COLORS[t])
	u.refresh()
	units.append(u)
	return u


## Keep every unit's health plate pinned above its head.
func _process(_delta: float) -> void:
	if rig == null:
		return
	var cam := rig.camera
	for u in units:
		if u.bar == null:
			continue
		var head := u.global_position + Vector3(0, 1.85 if not u.is_summon() else 1.05, 0)
		u.bar.visible = not cam.is_position_behind(head)
		u.bar.position = cam.unproject_position(head) - Vector2(u.bar.size.x / 2.0, u.bar.size.y)


# --- Setup, rounds and activations ---------------------------------------

## mode: "hotseat", or "ai_tactical" / "ai_greedy" (you play Azure against the computer).
func _on_mode_chosen(mode: String) -> void:
	if state != State.SETUP:
		return
	if mode.begins_with("ai_"):
		ai_teams = [false, true]
		_ai = BattleAI.new(self, mode.trim_prefix("ai_"))
	hud.show_map_select()


## biome: a MapGen.BIOMES key, "classic", "random" for any biome, or "again" for a new map in the
## biome already showing.
func _on_map_chosen(choice: String) -> void:
	if state != State.SETUP:
		return
	var biome := choice
	if choice == "random":
		biome = MapGen.random_biome()
	elif choice == "again":
		biome = grid.biome
	set_map(MapGen.build(biome, randi() % 10000))
	hud.show_setup(TEAM_NAMES[_setup_team], TEAM_COLORS[_setup_team], map_title())


func map_title() -> String:
	var n: String = MapGen.BIOMES[grid.biome]["name"]
	return "The Crossing (classic map)" if grid.map.has("classic") else "%s  #%d" % [n, grid.map["seed"]]


## Swap the battlefield before the battle starts and put both armies back on their muster fields.
func set_map(map: Dictionary) -> void:
	grid.units.clear()
	grid.load_map(map)
	TerrainView.light(grid.biome, _env, _sun)
	rig.rim.light_energy = TerrainView.LOOKS[grid.biome]["rim"]  # strongest where the ground is dark
	for i in units.size():
		var c: Vector2i = ARMY[i % ARMY.size()][1]
		var u := units[i]
		grid.place_unit(u, c if u.team == 0 else grid.twin(c))
		u.position = grid.cell_to_world(u.cell)


func _on_archetype_chosen(id: String) -> void:
	if state != State.SETUP:
		return
	archetypes[_setup_team] = id
	_setup_team += 1
	if _setup_team < 2 and ai_teams[_setup_team]:
		var keys := Catalog.commander_ids()
		archetypes[_setup_team] = keys[randi() % keys.size()]
		_setup_team += 1
	if _setup_team < 2:
		hud.show_setup(TEAM_NAMES[_setup_team], TEAM_COLORS[_setup_team], map_title())
	else:
		start_battle(archetypes[0], archetypes[1])


## Begin the battle with the given Commanders. Also the entry point for tests and the simulator.
## first: the side that opens round 1, or -1 for a coin flip.
func start_battle(arch0: String, arch1: String, first := -1) -> void:
	archetypes = [arch0, arch1]
	_next_first = first if first >= 0 else randi() % 2
	hud.add_log("Battlefield: [b]%s[/b]" % map_title())
	for t in 2:
		hud.add_log("%s%s is led by the [b]%s[/b]." % [TEAM_NAMES[t], " (AI)" if ai_teams[t] else "",
			Catalog.COMMANDERS[archetypes[t]]["name"]])
	hud.hide_overlay()
	_start_round()


func _human_turn() -> bool:
	return not ai_teams[team]


# HUD buttons only act for a human player; the AI calls the underlying methods directly.
func _on_end_pressed() -> void:
	if _human_turn():
		_end_activation()


func _on_ability_button(id: String) -> void:
	if _human_turn():
		_on_ability_pressed(id)


## Let the computer play its activation, with a short pause so the player can follow along.
func _run_ai() -> void:
	if _ai_busy or _ai == null or state == State.GAME_OVER or not ai_teams[team]:
		return
	_ai_busy = true
	await get_tree().create_timer(0.45).timeout
	if state != State.GAME_OVER and ai_teams[team]:
		await _ai.take_activation()
	_ai_busy = false


func _start_round() -> void:
	hud.add_log("[b]Round %d[/b]: %s moves first." % [round_num, TEAM_NAMES[_first_team()]])
	hud.show_banner("Round %d" % round_num, Color(0.95, 0.9, 0.75))
	for t in 2:
		cmd_cooldown[t] = maxi(0, cmd_cooldown[t] - 1)
	for u in units.duplicate():
		u.activated = false
		u.acted = false
		u.move_left = speed_of(u)
		u.ap_left = action_of(u)
		if u.statuses.has("dazed"):
			u.ap_left = maxi(0, u.ap_left - 1)
			u.statuses.erase("dazed")
		u.moved = 0
		for k: String in u.cooldowns.keys():
			u.cooldowns[k] -= 1
			if u.cooldowns[k] <= 0:
				u.cooldowns.erase(k)
		if grid.terrain[u.cell] == BattleGrid.Terrain.BURNING:
			hud.add_log("%s's %s is caught in the flames." % [TEAM_NAMES[u.team], u.data["name"]])
			_apply_damage(u, BURN_DAMAGE, SCHOOL_COLORS["fire"])
	_check_victory()
	_begin_activation(_first_team())


## A unit's movement allowance per round, including Commander powers in force.
func speed_of(u: Unit) -> int:
	return u.data["move"] + (1 if team_fx[u.team].has("song") else 0)


## A unit's Action Points per round, including Commander bonuses.
func action_of(u: Unit) -> int:
	return UNIT_AP + (2 if team_fx[u.team].has("focus") else 0)


## Everything this unit can still spend. Movement and Action trade 1:1, so an ability may borrow
## Movement and a long walk may borrow Action.
func points_left(u: Unit) -> int:
	return u.move_left + u.ap_left


## How far the unit can walk now. A rooted unit must first spend 1 Action Point tearing free.
func walk_budget(u: Unit) -> int:
	if u.statuses.has("rooted"):
		return points_left(u) - 1 if u.ap_left >= 1 else 0
	return points_left(u)


## Cells next to cover a Rogue can slip out of sight behind (or the forest she stands in).
func has_hiding_place(c: Vector2i) -> bool:
	if grid.terrain[c] == BattleGrid.Terrain.FOREST:
		return true
	for n in grid.neighbors(c):
		if grid.terrain[n] in [BattleGrid.Terrain.FOREST, BattleGrid.Terrain.ROCK, BattleGrid.Terrain.WALL]:
			return true
	return false


func wolves_of(t: int) -> int:
	return units.filter(func(o: Unit) -> bool: return o.team == t and o.type_id == "wolf").size()


## Where a unit can walk for `budget` points (default: everything it has left).
func reach_for(u: Unit, budget := -1) -> Dictionary:
	return grid.reachable(u.cell, walk_budget(u) if budget < 0 else budget, u.team,
		u.data.get("stride", 1), u.has_trait("tumble"))


## cost: points spent. effort: terrain effort walked (equals cost unless the unit has a stride).
func _pay_walk(u: Unit, cost: int, effort: int) -> void:
	var own := mini(u.move_left, cost)
	u.move_left -= own
	u.ap_left -= cost - own
	u.moved += effort


func _pay_action(u: Unit, cost: int) -> void:
	var own := mini(u.ap_left, cost)
	u.ap_left -= own
	u.move_left -= cost - own


var _next_first := 0  # the side that opens the next round


## Who opens this round. Round 1 is a coin flip; after that the side that acted last waits, so no
## side ever gets two activations in a row across the change of round.
func _first_team() -> int:
	return _next_first


## Hand the next activation to side t, or to the other side if t has nobody left to activate.
func _begin_activation(t: int) -> void:
	if state == State.GAME_OVER:
		return
	for cand in [t, 1 - t]:
		var ready := _ready_units(cand)
		if ready.is_empty():
			continue
		team = cand
		active_unit = null
		state = State.IDLE
		_deselect()
		_refresh_all()
		if ai_teams[team]:
			hud.show_banner("%s is acting..." % TEAM_NAMES[team], TEAM_COLORS[team])
			_run_ai.call_deferred()
		else:
			var who := "Your move" if ai_teams.has(true) else "%s: your move" % TEAM_NAMES[team]
			hud.show_banner("%s - pick a unit to take its turn" % who, TEAM_COLORS[team])
		return
	_end_round()


func _end_activation() -> void:
	if state != State.IDLE and state != State.TARGETING:
		return
	var u: Unit = active_unit if is_instance_valid(active_unit) else selected
	if u == null or u.team != team or u.activated:
		hud.add_log("Select a unit first. Ending its turn without doing anything makes it skip the round.")
		return
	if active_unit == null:
		hud.add_log("%s's %s holds position." % [TEAM_NAMES[u.team], u.data["name"]])
	u.activated = true
	if u.statuses.has("rooted"):
		u.statuses.erase("rooted")
	u.refresh()
	active_unit = null
	_begin_activation(1 - team)


func _end_round() -> void:
	var mp_left: Array[int] = [0, 0]
	var ap_left: Array[int] = [0, 0]
	for u in units:
		mp_left[u.team] += u.move_left
		ap_left[u.team] += u.ap_left
	round_ended.emit(round_num, mp_left, ap_left)
	for u in units:
		for s: String in u.statuses.keys():
			if s == "rooted" or s == "dazed":
				continue  # rooted: cleared when the unit finishes a turn; dazed: at its next turn
			u.statuses[s] -= 1
			if u.statuses[s] <= 0:
				u.statuses.erase(s)
		u.refresh()
	var kept: Array[Dictionary] = []
	for z in zones:
		z["turns"] -= 1
		if z["turns"] > 0:
			kept.append(z)
		else:
			z["node"].queue_free()
	zones = kept
	for t in 2:
		for k: String in team_fx[t].keys():
			team_fx[t][k] -= 1
			if team_fx[t][k] <= 0:
				team_fx[t].erase(k)
				hud.add_log("%s's %s ends." % [TEAM_NAMES[t], _power_name(t, "signature")])
	grid.tick_burning()
	_next_first = 1 - team
	round_num += 1
	_start_round()


func _ready_units(t: int) -> Array[Unit]:
	var out: Array[Unit] = []
	for u in units:
		if u.team == t and not u.activated:
			out.append(u)
	return out


## The first move or action locks the activation onto that unit.
func _commit(u: Unit) -> void:
	if active_unit == null:
		active_unit = u


# --- Input ----------------------------------------------------------------

# Touch: a short tap with one finger is a click; drags, pinches and twists move the camera.
var _tap_start := {}       # finger index -> where it touched down
var _tap_fingers := 0      # most fingers down at once in this gesture
var _tap_moved := false
var _tap_on_map := false   # the touch reached the map (it wasn't on a button)
const TAP_SLOP := 20.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_touch(event)
		return
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		if event.pressed:
			_tap_on_map = true  # a button would have taken it; the tap itself is handled on release
		return
	if event is InputEventMouseMotion:
		_update_hover(_pick(event.position))
	elif not _human_turn() and state != State.SETUP:
		return  # the computer is playing; only hover and the camera respond
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_on_click(_pick(event.position))
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_cancel()
		elif event.keycode == KEY_SPACE:
			_end_activation()
		elif event.keycode == KEY_TAB:
			_select_next()
		elif event.keycode >= KEY_1 and event.keycode <= KEY_5 and selected:
			var i: int = event.keycode - KEY_1
			var list: Array = selected.data["abilities"]
			if i < list.size():
				_on_ability_pressed(list[i])


func _touch(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		if (_tap_start.get(event.index, event.position) as Vector2).distance_to(event.position) > TAP_SLOP:
			_tap_moved = true
		return
	if event.pressed:
		if _tap_start.is_empty():
			_tap_moved = false
			_tap_fingers = 0
		_tap_start[event.index] = event.position
		_tap_fingers = maxi(_tap_fingers, _tap_start.size())
		return
	var from: Vector2 = _tap_start.get(event.index, event.position)
	_tap_start.erase(event.index)
	if from.distance_to(event.position) > TAP_SLOP:
		_tap_moved = true
	if not _tap_start.is_empty():
		return
	var on_map := _tap_on_map
	_tap_on_map = false  # the mouse press Godot makes from a touch arrives just before the touch
	if _tap_fingers != 1 or _tap_moved or not on_map:
		return
	if not _human_turn() and state != State.SETUP:
		return
	_update_hover(_pick(event.position))
	_on_click(_pick(event.position))


## Work out which cell the player means under the cursor.
## Candidates, front to back: every unit body the ray passes through, then the tile whose top
## surface the ray lands on (side faces of raised tiles are ignored, so a hill in front never
## swallows a click meant for the tile behind it). The first candidate that makes sense for
## what the player is doing wins: a valid target while aiming, a reachable tile or another unit
## when a unit is selected.
func _pick(screen_pos: Vector2) -> Vector2i:
	_last_mouse = screen_pos
	var cands := _pick_candidates(screen_pos)
	if cands.is_empty():
		return BattleGrid.NO_CELL
	if state == State.TARGETING:
		for c in cands:
			if c in _targets:
				return c
	elif state == State.IDLE and selected:
		for c in cands:
			var u: Unit = grid.units.get(c)
			if reach.get("costs", {}).has(c) or (u != null and u != selected):
				return c
	return cands[0]


func _pick_candidates(screen_pos: Vector2) -> Array[Vector2i]:
	var cam := rig.camera
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	var out: Array[Vector2i] = []
	# Unit bodies (collision layer 2), nearest first.
	var exclude: Array[RID] = []
	for i in 4:
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 500.0, Unit.PICK_LAYER, exclude)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			break
		var col: Object = hit["collider"]
		exclude.append(hit["rid"])
		if col.has_meta("unit") and is_instance_valid(col.get_meta("unit")):
			var c: Vector2i = (col.get_meta("unit") as Unit).cell
			if not c in out:
				out.append(c)
	var tile := _pick_tile(screen_pos)
	if tile != BattleGrid.NO_CELL and not tile in out:
		out.append(tile)
	return out


## The nearest tile whose top surface the cursor ray crosses inside that tile's square.
func _pick_tile(screen_pos: Vector2) -> Vector2i:
	var cam := rig.camera
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return BattleGrid.NO_CELL
	var best_t := INF
	var best := BattleGrid.NO_CELL
	for c: Vector2i in grid.terrain:
		var t := (grid.top_y(c) - from.y) / dir.y
		if t <= 0.0 or t >= best_t:
			continue
		var p := from + dir * t
		if absf(p.x - c.x) <= 0.5 and absf(p.z - c.y) <= 0.5:
			best_t = t
			best = c
	return best


## Re-evaluate the hover readout after the board changes under a still mouse.
func _rehover() -> void:
	if rig == null or state == State.SETUP or not is_inside_tree():
		return
	hover = BattleGrid.NO_CELL
	_update_hover(_pick(_last_mouse))


func _on_click(c: Vector2i) -> void:
	if c == BattleGrid.NO_CELL:
		return
	var u: Unit = grid.units.get(c)
	if state == State.COMMANDING:
		if c in _targets:
			use_power(team, "command", c)
		else:
			_cancel()
		return
	if state == State.TARGETING:
		if c in _targets:
			_use_ability(selected, ability_id, c)
		elif u and u.team == team:
			_try_select(u)
		return
	if state != State.IDLE:
		return
	if u and u.team == team:
		_try_select(u)
	elif u and selected and _is_controllable(selected):
		var atk := _default_attack(selected)
		if atk == "":
			return
		var why := _can_use(selected, atk)
		if why != "":
			hud.add_log(why)
		elif c in _valid_targets(selected, atk):
			_use_ability(selected, atk, c)
		else:
			hud.add_log("Out of range for %s." % Catalog.ABILITIES[atk]["name"])
	elif u:
		_inspect(u)
	elif selected and reach.get("costs", {}).has(c):
		_move(selected, c)
	elif selected and _is_controllable(selected):
		hud.warn_movement()
		if selected.statuses.has("rooted"):
			hud.add_log("The %s is rooted: it needs 1 Action Point to tear free before it can walk." % selected.data["name"])
		elif points_left(selected) == 0:
			hud.add_log("The %s has no points left this round." % selected.data["name"])
		else:
			hud.add_log("The %s can't reach that tile." % selected.data["name"])


func _cancel() -> void:
	if state == State.COMMANDING:
		_end_commanding()
	elif state == State.TARGETING:
		_select(selected)
	elif state == State.IDLE and active_unit == null:
		_deselect()


func _select_next() -> void:
	if (state != State.IDLE and state != State.TARGETING) or active_unit != null:
		return
	var ready := _ready_units(team)
	if ready.is_empty():
		return
	_select(ready[(ready.find(selected) + 1) % ready.size()])


func _is_controllable(u: Unit) -> bool:
	return u.team == team and not u.activated and (active_unit == null or active_unit == u)


func _try_select(u: Unit) -> void:
	if active_unit != null and u != active_unit:
		hud.add_log("The %s is in the middle of its turn. Press End Turn first." % active_unit.data["name"])
		return
	if u.activated:
		_inspect(u)
		hud.add_log("The %s has already had its turn this round." % u.data["name"])
		return
	_select(u)


func _select(u: Unit) -> void:
	selected = u
	ability_id = ""
	_targets.clear()
	state = State.IDLE
	reach = reach_for(u)
	# Blue: paid with Movement alone. Amber: the walk would also use up Action Points. Once the
	# unit has used its ability, spare Action has no other use, so everything is blue.
	_clear(_range_layer)
	for c: Vector2i in reach["costs"]:
		var borrows: bool = reach["costs"][c] > u.move_left and not u.acted
		_make_marker(c, MOVE_FAR_COLOR if borrows else MOVE_COLOR, _range_layer)
	_clear(_aoe_layer)
	_refresh_all()


func _deselect() -> void:
	selected = null
	ability_id = ""
	reach = {}
	_targets.clear()
	_clear(_range_layer)
	_clear(_aoe_layer)
	hud.show_unit("", [])


func _inspect(u: Unit) -> void:
	if active_unit != null:
		hud.show_unit(_unit_info(u), _ability_rows(u))
		return
	_deselect()
	hud.show_unit(_unit_info(u), _ability_rows(u))


func _update_hover(c: Vector2i) -> void:
	if c == hover:
		return
	hover = c
	_clear(_aoe_layer)
	if c == BattleGrid.NO_CELL:
		_cursor.visible = false
		hud.set_hover("")
		return
	_cursor.visible = true
	_cursor.position = grid.cell_to_world(c) + Vector3(0, 0.08, 0)
	var text := _describe_cell(c)
	if state == State.TARGETING and c in _targets:
		var ab: Dictionary = Catalog.ABILITIES[ability_id]
		var radius: int = ab.get("radius", 0)
		if radius > 0:
			for a in grid.area(c, radius):
				_make_marker(a, AREA_COLOR, _aoe_layer, true)
		var t: Unit = grid.units.get(c)
		if t and ab.has("damage") and radius == 0:
			text += "\n>> %s would deal %d damage" % [ab["name"], _compute_damage(selected, t, ab)]
			var why := _terrain_armor(selected, t, ab)
			if not why.is_empty() and not ab.get("pierce", false):
				text += "  (+%d Armor: %s)" % [why.size(), ", ".join(why)]
	elif state == State.TARGETING and selected and grid.units.has(c):
		var ab: Dictionary = Catalog.ABILITIES[ability_id]
		var d := BattleGrid.dist(selected.cell, c)
		if d >= ab.get("min_range", 0) and d <= _max_range(selected, ab) and _los_blocked(selected.cell, c, ab):
			text += "\n>> No line of sight (blocked by rock)"
	elif state == State.IDLE and selected and reach.get("costs", {}).has(c):
		var cost: int = reach["costs"][c]
		var borrowed := maxi(0, cost - selected.move_left)
		var tiles: int = grid.path_to(reach, c).size()
		if selected.data.get("stride", 1) > 1:
			text += "\n>> Move here: %d tiles for %d point%s (%d tiles per point)" % [tiles, cost, "" if cost == 1 else "s", selected.data["stride"]]
		else:
			text += "\n>> Move here: costs %d" % cost
		if borrowed > 0:
			text += " (%d from Action)" % borrowed
		text += "\nLeaves Movement %d, Action %d" % [selected.move_left - (cost - borrowed), selected.ap_left - borrowed]
		_show_path(selected, c, cost)
	hud.set_hover(text)


# --- Movement -------------------------------------------------------------

func _move(u: Unit, dest: Vector2i) -> void:
	if not _is_controllable(u):
		return
	_commit(u)
	var cost: int = reach["costs"][dest]
	var path := grid.path_to(reach, dest)
	if u.statuses.has("rooted"):
		_pay_action(u, 1)
		u.statuses.erase("rooted")
		u.refresh()
		hud.add_log("%s's %s tears free of the vines." % [TEAM_NAMES[u.team], u.data["name"]])
	_pay_walk(u, cost, reach["effort"][dest])
	state = State.BUSY
	_clear(_range_layer)
	_clear(_aoe_layer)
	grid.move_unit(u, dest)
	await _walk(u, path)
	await _check_disengage(u)
	_after_action(u)


func _walk(u: Unit, path: Array) -> void:
	if path.is_empty():
		return
	u.model.play_loop("walk")
	var tw := create_tween()
	var prev := u.position
	for c: Vector2i in path:
		var p := grid.cell_to_world(c)
		tw.tween_callback(u.face.bind(p - prev))
		tw.tween_property(u, "position", p, 0.24 / u.data.get("stride", 1) / u.data.get("pace", 1.0))
		prev = p
	await tw.finished
	if is_instance_valid(u):
		u.model.play_loop("idle")


## Rangers react when an enemy steps next to them: they hop one tile away, once per round.
func _check_disengage(mover: Unit) -> void:
	for r in units.duplicate():
		if r.team == mover.team or not r.has_trait("disengage") or r.cooldowns.has("disengage"):
			continue
		if r.statuses.has("rooted") or BattleGrid.dist(r.cell, mover.cell) > 1:
			continue
		var best := BattleGrid.NO_CELL
		var best_score := -999
		for n in grid.neighbors(r.cell):
			if not grid.is_passable(n) or grid.units.has(n) or BattleGrid.dist(n, mover.cell) < 2:
				continue
			var score: int = grid.height[n] * 2 + BattleGrid.dist(n, mover.cell) - BattleGrid.INFO[grid.terrain[n]]["cost"]
			if score > best_score:
				best_score = score
				best = n
		if best != BattleGrid.NO_CELL:
			r.cooldowns["disengage"] = Catalog.DISENGAGE_COOLDOWN
			grid.move_unit(r, best)
			hud.add_log("%s's %s disengages!" % [TEAM_NAMES[r.team], r.data["name"]])
			_float(r, "Disengage!", Color(0.6, 1.0, 0.6))
			await _walk(r, [best])
			r.face(mover.position - r.position)


# --- Abilities ------------------------------------------------------------

func _on_ability_pressed(id: String) -> void:
	if (state != State.IDLE and state != State.TARGETING) or selected == null:
		return
	var why := _can_use(selected, id)
	if why != "":
		hud.add_log(why)
		return
	var ab: Dictionary = Catalog.ABILITIES[id]
	if ab["target"] == "self":
		_use_ability(selected, id, selected.cell)
		return
	state = State.TARGETING
	ability_id = id
	_targets = _valid_targets(selected, id)
	var color := ENEMY_COLOR
	if ab["target"] == "ally":
		color = ALLY_COLOR
	elif ab["target"] == "empty":
		color = Color(0.7, 0.4, 1.0, 0.45)
	elif ab["target"] == "tile":
		color = Color(1.0, 1.0, 1.0, 0.28)  # white: distinct from move blue and amber
	_show_cells(_targets, color)
	if _targets.is_empty():
		hud.add_log("No valid targets for %s." % ab["name"])
	_refresh_all()


func _default_attack(u: Unit) -> String:
	for id: String in u.data["abilities"]:
		if Catalog.ABILITIES[id]["target"] == "enemy":
			return id
	return ""


func _can_use(u: Unit, id: String) -> String:
	var ab: Dictionary = Catalog.ABILITIES[id]
	if u.team != team:
		return "That unit is not yours."
	if u.activated:
		return "The %s has already had its turn this round." % u.data["name"]
	if active_unit != null and active_unit != u:
		return "The %s is in the middle of its turn." % active_unit.data["name"]
	if u.acted and not ab.get("quick", false):
		return "The %s has already used an ability this turn." % u.data["name"]
	if u.cooldowns.has(id):
		return "%s recharges in %d round(s)." % [ab["name"], u.cooldowns[id]]
	if u.charges.has(id) and u.charges[id] <= 0:
		return "%s has no uses left this battle." % ab["name"]
	if ab.get("needs_cover", false) and not has_hiding_place(u.cell):
		return "The %s needs a forest or cover next to her to hide." % u.data["name"]
	if ab.get("effect", "") == "summon" and wolves_of(u.team) >= Catalog.MAX_WOLVES:
		return "You already have %d wolves." % Catalog.MAX_WOLVES
	if points_left(u) < ab["cost"]:
		return "%s needs %d points; the %s has %d left." % [ab["name"], ab["cost"], u.data["name"], points_left(u)]
	return ""


func _max_range(u: Unit, ab: Dictionary) -> int:
	var r: int = ab["range"]
	if ab.get("kind", "") == "ranged" and grid.height[u.cell] >= 1:
		r += 1
	return r


func _valid_targets(u: Unit, id: String) -> Array[Vector2i]:
	var ab: Dictionary = Catalog.ABILITIES[id]
	var out: Array[Vector2i] = []
	var max_r := _max_range(u, ab)
	var min_r: int = ab.get("min_range", 0)
	for c in grid.area(u.cell, max_r):
		if BattleGrid.dist(u.cell, c) < min_r:
			continue
		if _los_blocked(u.cell, c, ab):
			continue
		var other: Unit = grid.units.get(c)
		match ab["target"]:
			"enemy":
				if other and other.team != u.team and not _concealed(u.cell, c, ab):
					out.append(c)
			"ally":
				if other and other.team == u.team:
					out.append(c)
			"tile":
				out.append(c)
			"empty":
				if grid.is_passable(c) and other == null:
					out.append(c)
			"self":
				if c == u.cell:
					out.append(c)
	return out


## Ranged attacks and spells need a clear line: rocks block it. Melee, adjacent targets
## and self-targeted abilities never need line of sight.
func _los_blocked(from: Vector2i, target: Vector2i, ab: Dictionary) -> bool:
	if ab.get("kind", "") == "melee" or ab["target"] == "self" or BattleGrid.dist(from, target) <= 1:
		return false
	return not grid.has_los(from, target)


## Hidden rogues can't be targeted by enemies at all, and units in fog only from 1 tile away.
## Blasts aimed at a tile still catch them.
func _concealed(from: Vector2i, target: Vector2i, ab: Dictionary) -> bool:
	var t: Unit = grid.units.get(target)
	var att: Unit = grid.units.get(from)
	if t != null and t.statuses.has("hidden") and (att == null or att.team != t.team):
		return true
	if ab.get("kind", "") == "melee" or BattleGrid.dist(from, target) <= 1:
		return false
	for z in zones:
		if z["type"] == "fog" and _in_zone(z, target):
			return true
	return false


func _use_ability(u: Unit, id: String, c: Vector2i) -> void:
	_commit(u)
	var ab: Dictionary = Catalog.ABILITIES[id]
	_pay_action(u, ab["cost"])
	if not ab.get("quick", false):
		u.acted = true
		if team_fx[u.team].has("surge") and not u.statuses.has("surged"):
			u.acted = false  # Action Surge: one more ability this turn
			u.statuses["surged"] = 1
	var cd := _cooldown_of(ab)
	if cd > 0:
		u.cooldowns[id] = cd
	if u.charges.has(id):
		u.charges[id] -= 1
	state = State.BUSY
	_clear(_range_layer)
	_clear(_aoe_layer)
	hud.add_log("%s's %s uses [b]%s[/b]." % [TEAM_NAMES[u.team], u.data["name"], ab["name"]])
	if c != u.cell:
		u.face(grid.cell_to_world(c) - u.position)
	var before := {}
	if ability_used.get_connections().size() > 0:
		for o in units:
			before[o] = [o.hp + o.shield, o.hp, o.team]
	await _resolve(u, ab, c, id)
	if is_instance_valid(u) and ab.get("status", "") != "hidden":
		_reveal(u)
	if not before.is_empty():
		ability_used.emit(u, id, before)
	_after_action(u)


func _resolve(u: Unit, ab: Dictionary, c: Vector2i, id := "") -> void:
	var color: Color = SCHOOL_COLORS[ab.get("school", "physical")]
	var impact := u.model.act(id, ab.get("kind", ""))
	match ab.get("fx", "none"):
		"melee":
			await _lunge(u, c, impact)
		"bolt":
			await get_tree().create_timer(impact).timeout
			var fwd := (grid.cell_to_world(c) - u.position) * Vector3(1, 0, 1)
			var from := u.position + Vector3(0, 0.85, 0) + fwd.normalized() * 0.3
			var to := grid.cell_to_world(c) + Vector3(0, 0.5, 0)
			if id == "volley":
				for i in 4:
					var off := Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8))
					_projectile(from, to + off, color, "arrow")
					await get_tree().create_timer(0.05).timeout
			await _projectile(from, to, color, _projectile_style(id))
		_:
			await get_tree().create_timer(impact).timeout
	_ability_vfx(u, id, c)

	var radius: int = ab.get("radius", 0)
	var cells: Array[Vector2i] = [c]
	if radius > 0:
		cells = grid.area(c, radius)
		_flash(cells, color)

	match ab.get("effect", ""):
		"teleport":
			_flash([u.cell], SCHOOL_COLORS["arcane"])
			grid.move_unit(u, c)
			u.position = grid.cell_to_world(c)
			_flash([c], SCHOOL_COLORS["arcane"])
		"summon":
			_summon_wolves(u)
		"zone":
			_add_zone(ab["zone"], c, radius, u.team, ab["duration"])

	var affects: String = ab.get("affects", "allies" if ab["target"] == "ally" else "enemies")
	for cell in cells:
		var t: Unit = grid.units.get(cell)
		if t == null:
			continue
		var hit := affects == "all" \
			or (affects == "enemies" and t.team != u.team) \
			or (affects == "allies" and t.team == u.team)
		if not hit:
			continue
		if ab.has("damage"):
			_apply_damage(t, _compute_damage(u, t, ab), color)
		if not is_instance_valid(t) or t.hp <= 0:
			continue
		if ab.has("heal"):
			_heal(t, ab["heal"])
		if ab.has("shield"):
			t.shield += ab["shield"]
			_float(t, "+%d Shield" % ab["shield"], Color(0.5, 0.85, 1.0))
		if ab.has("status"):
			t.statuses[ab["status"]] = ab["status_turns"]
			_float(t, Catalog.STATUS_NAMES[ab["status"]], Color(0.8, 1.0, 0.6))
		t.refresh()

	if ab.get("terrain", "") == "fire":
		var changed := {"ignited": 0, "melted": 0}
		for cell in cells:
			var what := grid.apply_fire(cell)
			if what != "":
				changed[what] += 1
		if changed["ignited"] > 0:
			hud.add_log("The %s catches fire!" % grid.terrain_name(BattleGrid.Terrain.FOREST))
		if changed["melted"] > 0:
			hud.add_log("The ice melts into water.")


func _reveal(u: Unit) -> void:
	if u.statuses.erase("hidden"):
		u.refresh()
		_float(u, "Revealed!", Color(0.8, 0.75, 0.9))


## Every non-basic ability waits at least MIN_COOLDOWN rounds, so it can't be used two activations running.
func _cooldown_of(ab: Dictionary) -> int:
	if ab.get("basic", false):
		return 0
	return maxi(ab.get("cooldown", 0), Catalog.MIN_COOLDOWN)


func _summon_wolves(u: Unit) -> void:
	var count := 0
	var room := Catalog.MAX_WOLVES - wolves_of(u.team)
	for n in grid.neighbors(u.cell):
		if count >= room:
			break
		if grid.is_passable(n) and not grid.units.has(n):
			var w := _spawn("wolf", u.team, n)
			w.activated = true
			w.scale = Vector3.ONE * 0.01
			create_tween().tween_property(w, "scale", Vector3.ONE, 0.3)
			count += 1
	if count == 0:
		hud.add_log("No room for the wolves to appear.")


func _add_zone(type: String, center: Vector2i, radius: int, t: int, turns: int) -> void:
	var node := Fx.fog(self, grid.cell_to_world(center), radius + 0.5)
	zones.append({"type": type, "center": center, "radius": radius, "team": t, "turns": turns, "node": node})


func _in_zone(z: Dictionary, c: Vector2i) -> bool:
	return BattleGrid.dist(z["center"], c) <= z["radius"]


# --- Damage ---------------------------------------------------------------

func _armor(u: Unit) -> int:
	var a: int = u.data["armor"]
	if u.statuses.has("faith"):
		a += 2
	return a


func _compute_damage(att: Unit, t: Unit, ab: Dictionary) -> int:
	var d: int = ab["damage"]
	var kind: String = ab.get("kind", "melee")
	if kind == "melee" and team_fx[att.team].has("rage"):
		d += 1
	if att.statuses.has("battle_cry"):
		d += 1
	if ab.has("sneak") and (att.statuses.has("hidden") or _flanked(att, t)):
		d += ab["sneak"]
	if kind != "melee":
		d += maxi(0, grid.height[att.cell] - grid.height[t.cell])
	if grid.terrain[t.cell] == BattleGrid.Terrain.ICE:
		d += 2
	if not ab.get("pierce", false):
		d -= _armor(t) + _terrain_armor(att, t, ab).size()
	d -= _defense_bonus(t)
	if t.has_trait("evasion") and ab.get("radius", 0) > 0:
		d = d / 2  # Evasion: half damage from area attacks
	if team_fx[t.team].has("rage") and kind == "melee":
		d += 1  # reckless: raging units drop their guard against blades and claws
	if t.statuses.has("hex"):
		d += 1
	return maxi(d, 1)


## Situational +1 Armor bonuses from terrain, as a list of reasons (empty = none).
## Cover: target in or just behind forest, against ranged attacks and spells. For area blasts
## only standing in forest counts. High ground: the target stands higher than its attacker.
func _terrain_armor(att: Unit, t: Unit, ab: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if ab.get("kind", "melee") != "melee":
		var covered: bool
		if ab.get("radius", 0) > 0:
			covered = grid.terrain[t.cell] == BattleGrid.Terrain.FOREST
		else:
			covered = grid.has_cover(att.cell, t.cell)
		if covered:
			out.append("cover")
	if grid.height[t.cell] > grid.height[att.cell]:
		out.append("high ground")
	return out


## Flat damage reduction from a paladin's aura.
func _defense_bonus(t: Unit) -> int:
	for p in units:
		if p.team == t.team and p.has_trait("aura") and BattleGrid.dist(p.cell, t.cell) <= 1:
			return 1
	return 0


func _flanked(att: Unit, t: Unit, within := 1) -> bool:
	for o in units:
		if o != att and o.team == att.team and BattleGrid.dist(o.cell, t.cell) <= within:
			return true
	return false


## Troops are the army proper; summons don't count.
func _troop_count(t: int) -> int:
	var n := 0
	for u in units:
		if u.team == t and not u.is_summon():
			n += 1
	return n


func _apply_damage(t: Unit, amount: int, color: Color) -> void:
	var absorbed := mini(t.shield, amount)
	t.shield -= absorbed
	amount -= absorbed
	t.hp -= amount
	var text := "-%d" % amount
	if absorbed > 0:
		text += " (%d blocked)" % absorbed
	_reveal(t)
	_float(t, text, color)
	Fx.burst(self, t.position + Vector3(0, 0.7, 0), color if amount > 0 else Color(0.5, 0.85, 1.0), 14, 2.2, 0.07, 0.4)
	if t.hp <= 0:
		_kill(t)
	else:
		t.model.hit(amount == 0)
		t.refresh()


func _heal(t: Unit, amount: int) -> void:
	var before := t.hp
	t.hp = mini(t.max_hp, t.hp + amount)
	_float(t, "+%d" % (t.hp - before), Color(0.4, 1.0, 0.5))
	Fx.burst(self, t.position + Vector3(0, 0.3, 0), Color(0.45, 1.0, 0.55), 20, 1.4, 0.07, 1.0, true)
	t.refresh()


func _kill(t: Unit) -> void:
	hud.add_log("%s's %s has fallen." % [TEAM_NAMES[t.team], t.data["name"]])
	grid.units.erase(t.cell)
	units.erase(t)
	if selected == t:
		selected = null
	if t.bar:
		t.bar.queue_free()
		t.bar = null
	# Play the death fall, linger a moment, then sink into the ground.
	var fall := t.model.die()
	var tw := create_tween()
	tw.tween_interval(fall + 0.6)
	tw.tween_property(t, "position:y", t.position.y - 1.2, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(t.queue_free)


func _check_victory() -> void:
	for t in 2:
		if _troop_count(t) > 0:
			continue
		for u in units.duplicate():
			if u.team == t:
				_kill(u)  # summons vanish with their army
		state = State.GAME_OVER
		_deselect()
		var w := 1 - t
		for u in units:
			if u.team == w:
				u.model.cheer()
		hud.show_game_over("%s is destroyed and its Commander falls.\n%s is victorious!" % [TEAM_NAMES[t], TEAM_NAMES[w]], TEAM_COLORS[w])
		return


func _after_action(u: Unit) -> void:
	_check_victory()
	if state == State.GAME_OVER:
		return
	state = State.IDLE
	if not is_instance_valid(u) or not u in units:
		active_unit = null
		_begin_activation(1 - team)
		return
	_select(u)
	# Nothing left for this unit to do: end its activation automatically.
	if u.acted and reach["costs"].is_empty() and not _has_quick(u):
		_end_activation()


## True if the unit can still use a quick ability, such as Vanish after an attack.
func _has_quick(u: Unit) -> bool:
	for id: String in u.data["abilities"]:
		if Catalog.ABILITIES[id].get("quick", false) and _can_use(u, id) == "":
			return true
	return false


# --- Commander powers -----------------------------------------------------

func _power(t: int, which: String) -> Dictionary:
	return Catalog.COMMANDERS[archetypes[t]][which] if archetypes[t] != "" else {}


func _power_name(t: int, which: String) -> String:
	return _power(t, which).get("name", "")


## Why side t's Commander can't use this power right now ("" = it can).
func power_blocked(t: int, which: String) -> String:
	if archetypes[t] == "" or state == State.SETUP or state == State.GAME_OVER:
		return "No battle in progress."
	if t != team:
		return "Wait for your side's turn."
	if power_round[t] == round_num:
		return "Your Commander has already acted this round."
	if which == "command" and cmd_cooldown[t] > 0:
		return "%s is ready again in %d round%s." % [_power_name(t, which), cmd_cooldown[t], "" if cmd_cooldown[t] == 1 else "s"]
	if which == "signature" and sig_used[t]:
		return "%s has been used this battle." % _power_name(t, which)
	if which == "command" and power_targets(t).is_empty():
		return "No one to use %s on right now." % _power_name(t, which)
	return ""


## Cells the Command can be aimed at.
func power_targets(t: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var how: String = _power(t, "command").get("target", "")
	for u in units:
		var ok := false
		match how:
			"ready":
				ok = u.team == t and not u.activated
			"ally":
				ok = u.team == t
			"enemy":
				ok = u.team != t and not u.statuses.has("hex")  # Hex: one curse per enemy at a time
			"enemy_near":
				if u.team != t:
					for o in units:
						if o.team == t and BattleGrid.dist(o.cell, u.cell) <= 2:
							ok = true
							break
		if ok:
			out.append(u.cell)
	return out


## The power button was pressed: the Signature goes off at once; the Command asks for a target.
func _on_power_pressed(which: String) -> void:
	if not _human_turn() or (state != State.IDLE and state != State.TARGETING):
		return
	var why := power_blocked(team, which)
	if why != "":
		hud.add_log(why)
		return
	if which == "signature":
		use_power(team, "signature")
		return
	state = State.COMMANDING
	ability_id = ""
	_targets = power_targets(team)
	_clear(_range_layer)
	_clear(_aoe_layer)
	var enemy: bool = _power(team, "command")["target"].begins_with("enemy")
	_show_cells(_targets, ENEMY_COLOR if enemy else ALLY_COLOR)
	hud.add_log("%s: choose a unit (right-click to cancel)." % _power_name(team, "command"))
	_refresh_all()


func _end_commanding() -> void:
	_targets.clear()
	_clear(_range_layer)
	if selected and is_instance_valid(selected) and _is_controllable(selected):
		_select(selected)
	else:
		state = State.IDLE
		_deselect()
		_refresh_all()


## Use side t's Command (on the unit at c) or Signature. Callers check power_blocked first.
func use_power(t: int, which: String, c := BattleGrid.NO_CELL) -> void:
	var cm: Dictionary = Catalog.COMMANDERS[archetypes[t]]
	var p: Dictionary = cm[which]
	var color: Color = cm["color"]
	power_round[t] = round_num
	if which == "command":
		cmd_cooldown[t] = p["cooldown"]
	else:
		sig_used[t] = true
		if p.has("rounds"):
			team_fx[t][{"barbarian": "rage", "bard": "song", "fighter": "surge", "monk": "focus"}[archetypes[t]]] = p["rounds"]
	var target: Unit = grid.units.get(c)
	hud.add_log("%s's %s uses [b]%s[/b]%s." % [TEAM_NAMES[t], cm["name"], p["name"],
		(" on the %s" % target.data["name"]) if target else ""])
	hud.show_banner("%s: %s" % [cm["name"], p["name"]], color)
	var own: Array[Unit] = []
	for u in units:
		if u.team == t:
			own.append(u)
	match archetypes[t] + ":" + which:
		"barbarian:command":
			target.move_left += 1
			target.statuses["battle_cry"] = 1
			_float(target, "Battle Cry!", color)
		"bard:command":
			target.move_left += 2
		"warlock:command":
			target.statuses["hex"] = p["rounds"]
			_float(target, "Hexed", color)
		"fighter:command":
			for k: String in target.cooldowns.keys():
				if k != "disengage":
					target.cooldowns.erase(k)
			_float(target, "Rallied", color)
		"monk:command":
			if target.activated:
				target.statuses["dazed"] = 9  # takes effect at the start of its next turn
			else:
				target.ap_left = maxi(0, target.ap_left - 1)
			_float(target, "Stunned", color)
		"barbarian:signature":
			for u in own:
				_float(u, "RAGE", color)
		"bard:signature":
			for u in own:
				_heal(u, 2)
				if not u.activated:
					u.move_left += 1
		"warlock:signature":
			for u in own:
				var loss := mini(2, u.hp - 1)
				if loss > 0:
					u.hp -= loss
					_float(u, "-%d" % loss, color)
				if not u.activated:
					u.ap_left += 2
		"fighter:signature":
			for u in own:
				for k: String in u.cooldowns.keys():
					if k != "disengage":
						u.cooldowns.erase(k)
				if not u.activated:
					u.ap_left += 1
					u.move_left += 1
				_float(u, "Surge!", color)
		"monk:signature":
			for u in own:
				if not u.activated:
					u.ap_left += 2
				_float(u, "Focus", color)
	for u in units:
		u.refresh()
		if u == target or (which == "signature" and u.team == t):
			Fx.burst(self, u.position + Vector3(0, 1.0, 0), color, 16, 1.4, 0.06, 0.8, true)
	power_used.emit(t, which)
	if state == State.COMMANDING:
		_end_commanding()
	elif selected and is_instance_valid(selected) and _is_controllable(selected) and state == State.IDLE:
		_select(selected)
	else:
		_refresh_all()


func _update_commander() -> void:
	var t := team if _human_turn() else ai_teams.find(false)
	if t < 0 or archetypes[t] == "":
		hud.show_commander({})
		hud.show_enemy_commander({})
		return
	var mine := t == team and _human_turn() and (state == State.IDLE or state == State.TARGETING or state == State.COMMANDING)
	hud.show_commander(_commander_info(t, mine))
	hud.show_enemy_commander(_commander_info(1 - t, false) if archetypes[1 - t] != "" else {})


func _commander_info(t: int, usable: bool) -> Dictionary:
	var cm: Dictionary = Catalog.COMMANDERS[archetypes[t]]
	var cmd_state := "Ready"
	if cmd_cooldown[t] > 0:
		cmd_state = "Ready in %d" % cmd_cooldown[t]
	var sig_state := "Used" if sig_used[t] else "Once per battle"
	if not team_fx[t].is_empty():
		sig_state = "Active %d" % team_fx[t].values()[0]
	return {"id": archetypes[t], "name": cm["name"], "title": cm["title"], "color": cm["color"],
		"command": cm["command"], "signature": cm["signature"],
		"command_state": cmd_state, "signature_state": sig_state,
		"command_ok": usable and power_blocked(t, "command") == "", "signature_ok": usable and power_blocked(t, "signature") == "",
		"command_why": power_blocked(t, "command"), "signature_why": power_blocked(t, "signature"),
		"aiming": state == State.COMMANDING, "acted": power_round[t] == round_num}


# --- Presentation ---------------------------------------------------------

func _refresh_all() -> void:
	var commander: String = Catalog.COMMANDERS[archetypes[team]]["name"] if archetypes[team] != "" else ""
	var status := "%s%s to act  -  ready: %d vs %d" % [TEAM_NAMES[team], " (AI)" if ai_teams[team] else "",
		_ready_units(0).size(), _ready_units(1).size()]
	hud.update_turn(round_num, status, TEAM_COLORS[team], commander)
	var shown := active_unit if active_unit != null else selected
	if shown != null and shown.team == team and not shown.activated:
		hud.update_points(shown.data["name"], shown.move_left, speed_of(shown), shown.ap_left, action_of(shown), shown.data.get("stride", 1))
	else:
		hud.clear_points()
	_update_end_button()
	_update_roster()
	_update_commander()
	hud.show_cancel(state == State.TARGETING or state == State.COMMANDING)
	if grid.view:
		grid.view.fade_around(grid.units)
	for u in units:
		u.set_state_look(u.activated, u == active_unit or (u == selected and u.team == team and not u.activated))
		u.refresh()
	if selected:
		hud.show_unit(_unit_info(selected), _ability_rows(selected))
	if _last_mouse.x >= 0.0:
		_rehover()


func _unit_info(u: Unit) -> String:
	var s := "%s  -  %s\nHP %d/%d    Armor %d" % [u.data["name"], TEAM_NAMES[u.team], u.hp, u.max_hp, _armor(u)]
	if u.shield > 0:
		s += "    Shield %d" % u.shield
	if u.activated:
		s += "\nDONE: already had its turn this round"
	elif u.team == team:
		s += "\nMovement %d    Action %d    %s" % [u.move_left, u.ap_left,
			"Ability used" if u.acted else "Ability ready"]
		if u.data.get("stride", 1) > 1:
			s += "\nWalks %d tiles per Movement point (up to %d tiles with %d points)" % [u.data["stride"], u.data["stride"] * walk_budget(u), walk_budget(u)]
		if u.statuses.has("rooted"):
			s += "\nROOTED: spend 1 Action Point to tear free before walking"
	else:
		s += "\nWaiting for its turn"
	for tr: String in u.data.get("traits", []):
		s += "\n" + Catalog.TRAITS[tr]
		if tr == "disengage" and u.cooldowns.has("disengage"):
			s += " (recovering: %d)" % u.cooldowns["disengage"]
	return s


func _update_end_button() -> void:
	var color: Color = TEAM_COLORS[team]
	if state == State.GAME_OVER:
		hud.set_end_button("Battle over", "", false, false, color)
	elif state == State.SETUP:
		hud.set_end_button("End Turn", "", false, false, color)
	elif not _human_turn():
		hud.set_end_button("Enemy turn", "%s is moving..." % TEAM_NAMES[team], false, false, color)
	elif active_unit != null:
		var spent: bool = active_unit.acted and reach.get("costs", {}).is_empty() and not _has_quick(active_unit)
		hud.set_end_button("End Turn", ("The %s is done  -  press Space" if spent else "Finish the %s's turn  -  Space") % active_unit.data["name"], true, spent, color)
	elif selected and selected.team == team and not selected.activated:
		hud.set_end_button("End Turn", "The %s skips this round  -  Space" % selected.data["name"], true, false, color)
	else:
		hud.set_end_button("End Turn", "Pick a unit to take its turn", false, false, color)


func _update_roster() -> void:
	var sides := []
	for t in 2:
		var entries := []
		for u in units:
			if u.team != t:
				continue
			var st := "done" if u.activated else ("active" if u == active_unit else "ready")
			entries.append({"name": u.data["name"], "hp": u.hp, "max_hp": u.max_hp, "state": st,
				"index": units.find(u),
				"clickable": _human_turn() and t == team and not u.activated and state != State.BUSY
					and (active_unit == null or active_unit == u)})
		var fx := ""
		for k: String in team_fx[t]:
			fx += "   %s %d" % [_power_name(t, "signature").to_upper(), team_fx[t][k]]
		sides.append({"title": "%s%s - %d ready%s" % [TEAM_NAMES[t], " (AI)" if ai_teams[t] else "", _ready_units(t).size(), fx],
			"color": TEAM_COLORS[t], "units": entries})
	hud.update_roster(sides)


func _on_roster_pressed(index: int) -> void:
	if _human_turn() and index >= 0 and index < units.size() and (state == State.IDLE or state == State.TARGETING):
		_try_select(units[index])


func _ability_rows(u: Unit) -> Array:
	var rows := []
	for id: String in u.data["abilities"]:
		var ab: Dictionary = Catalog.ABILITIES[id]
		var label := "%s   (%d AP)" % [ab["name"], ab["cost"]]
		if ab.get("quick", false):
			label += "   Quick"
		elif u.team == team and not u.activated and not u.acted and u.ap_left < ab["cost"] and points_left(u) >= ab["cost"]:
			label = "%s   (%d AP, uses %d Movement)" % [ab["name"], ab["cost"], ab["cost"] - u.ap_left]
		if u.charges.has(id):
			label += "   %d/%d left" % [u.charges[id], ab["charges"]]
		if u.cooldowns.has(id):
			label += "   - ready in %d" % u.cooldowns[id]
		var rng := "self" if ab["target"] == "self" else "range %s%d" % [
			"%d-" % ab["min_range"] if ab.has("min_range") else "", ab["range"]]
		rows.append({
			"id": id, "label": label,
			"tooltip": "%s\n(%s%s)" % [ab["desc"], rng,
				", cooldown %d rounds" % _cooldown_of(ab) if _cooldown_of(ab) > 0 else ""],
			"enabled": _can_use(u, id) == "" and state != State.BUSY,
			"active": id == ability_id,
		})
	return rows


func _describe_cell(c: Vector2i) -> String:
	var info: Dictionary = BattleGrid.INFO[grid.terrain[c]]
	var h: int = grid.height[c]
	var s: String = grid.terrain_name(grid.terrain[c])
	if h > 0:
		s += "  (high ground +%d)" % h
	elif h < 0:
		s += "  (low ground)"
	if info["desc"] != "":
		s += "\n" + info["desc"]
	var u: Unit = grid.units.get(c)
	if u:
		s += "\n%s %s  HP %d/%d  Armor %d" % [TEAM_NAMES[u.team], u.data["name"], u.hp, u.max_hp, _armor(u)]
	return s


## Preview the walk: glowing footsteps along the path and the cost floating over the destination.
func _show_path(u: Unit, dest: Vector2i, cost: int) -> void:
	var path := grid.path_to(reach, dest)
	var prev := grid.cell_to_world(u.cell)
	for i in path.size():
		var p := grid.cell_to_world(path[i])
		for k in [0.33, 0.66]:
			var dot := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.06
			s.height = 0.12
			dot.mesh = s
			dot.material_override = Mats.overlay(Color(1.0, 0.95, 0.6, 0.9), true, true)
			_aoe_layer.add_child(dot)
			dot.position = prev.lerp(p, k) + Vector3(0, 0.08, 0)
		prev = p
	_make_marker(dest, Color(1.0, 0.95, 0.6, 0.55), _aoe_layer, true)
	var l := Label3D.new()
	l.text = str(cost) if u.data.get("stride", 1) == 1 else "%d pt\n%d tiles" % [cost, path.size()]
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 10
	l.outline_render_priority = 9
	l.font_size = 40
	l.outline_size = 10
	l.pixel_size = 0.005
	l.modulate = Color(1.0, 0.95, 0.6)
	_aoe_layer.add_child(l)
	l.position = grid.cell_to_world(dest) + Vector3(0, 0.7, 0)


func _make_marker(c: Vector2i, color: Color, parent: Node3D, on_top := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.9, 0.9)
	m.mesh = plane
	m.material_override = Mats.overlay(color, true, on_top)
	parent.add_child(m)
	m.position = grid.cell_to_world(c) + Vector3(0, 0.07, 0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _show_cells(cells: Array, color: Color) -> void:
	_clear(_range_layer)
	for c: Vector2i in cells:
		_make_marker(c, color, _range_layer)


func _clear(layer: Node3D) -> void:
	for ch in layer.get_children():
		ch.queue_free()


func _flash(cells: Array, color: Color) -> void:
	for c: Vector2i in cells:
		var m := _make_marker(c, color, self)
		var mat := Mats.overlay(Color(color, 0.8), false)
		m.material_override = mat
		var tw := create_tween()
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.6)
		tw.tween_callback(m.queue_free)


func _float(u: Node3D, text: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 10
	l.font_size = 48
	l.outline_size = 12
	l.pixel_size = 0.005
	add_child(l)
	l.position = u.position + Vector3(0, 2.3, 0)
	var tw := create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y + 0.8, 1.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


## Step into the swing, land the blow at the animation's impact frame, then step back.
func _lunge(u: Unit, c: Vector2i, impact := 0.1) -> void:
	var start := u.position
	var mid := start.lerp(grid.cell_to_world(c), 0.3)
	var tw := create_tween()
	tw.tween_property(u, "position", mid, maxf(impact, 0.1))
	await tw.finished
	if not is_instance_valid(u):
		return
	var back := create_tween()
	back.tween_property(u, "position", start, 0.25)


func _projectile_style(id: String) -> String:
	match id:
		"shoot", "volley":
			return "arrow"
		"fireball":
			return "fireball"
		"thorn_lash":
			return "thorn"
	return "orb"


## Fly a projectile along an arc. Arrows are shafts that point along their flight; fireballs
## are larger, light the ground and trail embers; orbs are small glowing motes.
func _projectile(from: Vector3, to: Vector3, color: Color, style := "orb") -> void:
	var m := MeshInstance3D.new()
	match style:
		"arrow":
			var shaft := CylinderMesh.new()
			shaft.top_radius = 0.015
			shaft.bottom_radius = 0.015
			shaft.height = 0.55
			m.mesh = shaft
			m.material_override = Mats.color(Color(0.55, 0.4, 0.25))
		"fireball":
			var s := SphereMesh.new()
			s.radius = 0.2
			s.height = 0.4
			m.mesh = s
			m.material_override = Mats.color(Color(1.0, 0.55, 0.15), true)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.5, 0.15)
			l.light_energy = 2.5
			l.omni_range = 3.0
			m.add_child(l)
		_:
			var s := SphereMesh.new()
			s.radius = 0.1
			s.height = 0.2
			m.mesh = s
			m.material_override = Mats.color(color, true)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position = from
	if style != "arrow":
		Fx.trail(m, color if style != "fireball" else Color(1.0, 0.4, 0.1), 0.1 if style == "fireball" else 0.06)
	var dur := clampf(from.distance_to(to) * 0.06, 0.2, 0.5)
	var arc := clampf(from.distance_to(to) * 0.12, 0.2, 1.2) if style in ["arrow", "fireball"] else 0.1
	var step := func(t: float) -> void:
		var p := from.lerp(to, t) + Vector3(0, sin(t * PI) * arc, 0)
		if style == "arrow" and p.distance_to(m.position) > 0.001:
			m.look_at(p, Vector3.UP)
			m.rotate_object_local(Vector3.RIGHT, -PI / 2.0)
		m.position = p
	var tw := create_tween()
	tw.tween_method(step, 0.0, 1.0, dur)
	await tw.finished
	m.queue_free()


## Impact and casting effects per ability.
func _ability_vfx(u: Unit, id: String, c: Vector2i) -> void:
	var at := grid.cell_to_world(c)
	match id:
		"fireball":
			Fx.burst(self, at + Vector3(0, 0.4, 0), Color(1.0, 0.55, 0.15), 60, 4.5, 0.16, 0.7)
			Fx.burst(self, at + Vector3(0, 0.4, 0), Color(1.0, 0.9, 0.4), 30, 3.0, 0.1, 0.5)
			Fx.smoke(self, at + Vector3(0, 0.6, 0), Color(0.3, 0.27, 0.25), 18, 1.0)
			Fx.flash(self, at + Vector3(0, 1.0, 0), Color(1.0, 0.55, 0.2), 8.0, 6.0, 0.6)
		"volley":
			Fx.burst(self, at + Vector3(0, 0.2, 0), Color(0.75, 0.65, 0.5), 30, 2.0, 0.06, 0.4, false, false)
		"smite":
			Fx.burst(self, at + Vector3(0, 0.8, 0), Color(1.0, 0.9, 0.5), 40, 3.0, 0.1, 0.6)
			Fx.flash(self, at + Vector3(0, 1.2, 0), Color(1.0, 0.9, 0.55), 5.0, 4.0)
		"entangle":
			Fx.burst(self, at + Vector3(0, 0.1, 0), Color(0.35, 0.75, 0.25), 50, 1.6, 0.1, 1.0, true, false)
		"summon_wolves":
			Fx.smoke(self, u.position + Vector3(0, 0.4, 0), Color(0.45, 0.6, 0.4), 16, 0.9)
		"teleport":
			Fx.burst(self, u.position + Vector3(0, 0.7, 0), Color(0.65, 0.45, 1.0), 40, 2.5, 0.09, 0.6)
			Fx.flash(self, u.position + Vector3(0, 1.0, 0), Color(0.65, 0.45, 1.0), 3.0, 3.0)
		"fog_cloud":
			Fx.smoke(self, at + Vector3(0, 0.5, 0), Color(0.8, 0.82, 0.85), 30, 1.3)
		"shield_of_faith":
			Fx.burst(self, at + Vector3(0, 0.2, 0), Color(1.0, 0.88, 0.45), 30, 1.3, 0.07, 1.1, true)
		"vanish":
			Fx.smoke(self, u.position + Vector3(0, 0.5, 0), Color(0.2, 0.17, 0.25), 22, 0.5)
		"arcane_shield":
			Fx.burst(self, at + Vector3(0, 0.7, 0), Color(0.45, 0.85, 1.0), 30, 1.8, 0.07, 0.7)
