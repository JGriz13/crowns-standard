extends SceneTree
## Headless rules check. Run from the project folder:
##   Godot_console.exe --headless --path . -s tests/smoke_test.gd

var failures := 0
var b: Node

func _initialize() -> void:
	_run.call_deferred()
	# Watchdog: a script error aborts _run without quitting, so bail out instead of hanging.
	create_timer(180.0, true, false, true).timeout.connect(func():
		print("FAIL  Test run timed out (a script error above probably aborted it)")
		quit(1))

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS  ", msg)
	else:
		failures += 1
		print("FAIL  ", msg)

func find(t: int, type_id: String) -> Unit:
	for u: Unit in b.units:
		if u.team == t and u.type_id == type_id:
			return u
	return null

func find_in(battle: Node, t: int, type_id: String) -> Unit:
	for u: Unit in battle.units:
		if u.team == t and u.type_id == type_id:
			return u
	return null

func hold(u: Unit) -> void:
	b._select(u)
	b._end_activation()

func _run() -> void:
	b = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(b)
	await process_frame
	check(b.units.size() == 8 and find(0, "commander") == null and find(0, "druid") == null, "4 specialists per side (Druid benched), no commander on the board")
	b.start_battle("barbarian", "warlock", 0)
	check(b.round_num == 1 and b.team == 0, "Round 1: Azure activates first")
	check(find(0, "paladin").ap_left == 2 and find(0, "wizard").ap_left == 2, "Every unit has its own 2 Action Points")
	check(find(0, "paladin").move_left == 3 and find(1, "paladin").move_left == 3, "Every unit starts the round with its own Movement")

	# Moving commits the activation to that unit.
	var pal := find(0, "paladin")
	b._select(pal)
	await b._move(pal, Vector2i(3, 10))
	check(pal.cell == Vector2i(3, 10) and pal.move_left == 2 and find(0, "wizard").move_left == 3 and b.active_unit == pal, "Walking spends only the paladin's own Movement; it becomes the active unit")
	check(b._can_use(find(0, "wizard"), "magic_missile") != "", "Other units can't act mid-activation")

	var rr := find(1, "ranger")
	b.grid.move_unit(rr, Vector2i(4, 10))
	rr.position = b.grid.cell_to_world(rr.cell)
	await b._use_ability(pal, "strike", rr.cell)
	check(rr.hp == 10 and pal.ap_left == 1, "Strike deals 4 and costs the paladin 1 AP")
	check(not pal.cooldowns.has("strike"), "Basic attacks have no cooldown")
	check(b.team == 0 and b.active_unit == pal, "Activation continues while the paladin can still move")
	b._end_activation()
	check(pal.activated and b.team == 1, "End Activation passes play to Crimson")

	hold(find(1, "paladin"))
	check(b.team == 0 and find(1, "paladin").activated, "Crimson's paladin holds; play alternates back to Azure")

	# Ranger disengages when an enemy steps adjacent.
	var rogue := find(0, "rogue")
	var before := rr.cell
	b._select(rogue)
	await b._move(rogue, Vector2i(3, 11))
	check(rr.cell != before and BattleGrid.dist(rr.cell, rogue.cell) >= 2, "Enemy ranger disengages from the rogue")
	check(rr.cooldowns.get("disengage", 0) == Catalog.DISENGAGE_COOLDOWN, "Disengage goes on cooldown")
	b._end_activation()
	hold(find(1, "wizard"))

	# Fireball ignites forest and goes on cooldown.
	var wiz := find(0, "wizard")
	b._select(wiz)
	check(Vector2i(3, 8) in b._valid_targets(wiz, "fireball"), "Fireball can target the forest at range 2")
	await b._use_ability(wiz, "fireball", Vector2i(3, 8))
	check(b.grid.terrain[Vector2i(3, 8)] == BattleGrid.Terrain.BURNING, "Fireball sets the forest ablaze")
	check(wiz.ap_left == 0 and wiz.move_left == 2 and wiz.cooldowns.get("fireball", 0) == 2, "Fireball costs 3: both Action Points plus 1 borrowed Movement; 2-round cooldown")
	b._end_activation()

	# Cover halves ranged damage.
	var rw := find(1, "wizard")
	b.grid.move_unit(rw, Vector2i(10, 12))
	b.grid.terrain[Vector2i(10, 12)] = BattleGrid.Terrain.FOREST
	check(b._compute_damage(find(0, "ranger"), rw, Catalog.ABILITIES["shoot"]) == 1, "Shooting a wizard in forest: 3 damage - 1 armor - 1 cover")

	# Line of sight and terrain armor.
	var g: BattleGrid = b.grid
	check(not g.has_los(Vector2i(2, 4), Vector2i(6, 4)), "A boulder blocks line of sight straight through it")
	check(g.has_los(Vector2i(2, 5), Vector2i(6, 5)), "Clear line of sight beside the boulder")
	check(g.has_los(Vector2i(8, 4), Vector2i(15, 4)), "High ground sees over boulders that aren't next to the target")
	check(not g.has_los(Vector2i(8, 4), Vector2i(13, 4)), "...but not over a boulder the target is tucked behind")
	check(g.has_cover(Vector2i(10, 5), Vector2i(10, 0)), "A unit just behind a forest has cover")
	check(not g.has_cover(Vector2i(2, 5), Vector2i(6, 5)), "No cover in the open")
	var was: int = g.terrain[Vector2i(4, 5)]
	g.terrain[Vector2i(5, 5)] = BattleGrid.Terrain.WALL
	g._cover_cache.clear()
	check(not g.is_passable(Vector2i(5, 5)) and g.has_los(Vector2i(2, 5), Vector2i(6, 5)), "A low wall stops walking but not shooting")
	check(g.has_cover(Vector2i(2, 5), Vector2i(6, 5)) and not g.has_cover(Vector2i(2, 5), Vector2i(8, 5)), "A low wall covers only whoever is right behind it")
	g.height[Vector2i(2, 5)] = 1
	g._cover_cache.clear()
	check(not g.has_cover(Vector2i(2, 5), Vector2i(6, 5)), "High ground shoots over a low wall")
	g.height[Vector2i(2, 5)] = 0
	g.terrain[Vector2i(5, 5)] = was
	g._cover_cache.clear()
	var br := find(0, "ranger")
	var tgt := find(1, "rogue")
	var saved := [br.cell, tgt.cell]
	g.move_unit(br, Vector2i(2, 4))
	g.move_unit(tgt, Vector2i(6, 4))
	check(not (Vector2i(6, 4) in b._valid_targets(br, "shoot")), "Can't shoot through a boulder")
	g.move_unit(tgt, Vector2i(6, 5))
	check(Vector2i(6, 5) in b._valid_targets(br, "shoot"), "A shot can graze past a boulder's edge")
	g.move_unit(br, Vector2i(3, 3))
	g.move_unit(tgt, Vector2i(6, 2))
	check("high ground" in b._terrain_armor(br, tgt, Catalog.ABILITIES["shoot"]), "A target on higher ground gets +1 Armor")
	check(b._compute_damage(br, tgt, Catalog.ABILITIES["magic_missile"]) == 3, "Magic Missile ignores cover and high-ground armor")
	g.move_unit(br, saved[0])
	g.move_unit(tgt, saved[1])

	# Hold everything else; the round ends, and whoever acted last waits in round 2.
	var guard := 0
	var last := -1
	while b.round_num == 1 and guard < 20:
		guard += 1
		last = b.team
		var ready: Array[Unit] = b._ready_units(b.team)
		hold(ready[0])
	check(b.round_num == 2 and b.team == 1 - last, "No back-to-back turns: the side that acted last in round 1 doesn't open round 2")
	check(wiz.cooldowns.get("fireball", 0) == 1 and not pal.activated, "New round: cooldowns tick and units are ready again")
	var saved_team: int = b.team
	b.team = 0
	check(b._can_use(wiz, "fireball").contains("recharges"), "Fireball can't be cast on the wizard's next activation")
	b.team = saved_team
	check(rr.cooldowns.get("disengage", 0) == 1, "Ranger can't disengage again next round")
	for id: String in Catalog.ABILITIES:
		var ab: Dictionary = Catalog.ABILITIES[id]
		if not ab.get("basic", false) and b._cooldown_of(ab) < Catalog.MIN_COOLDOWN:
			check(false, "%s should have a cooldown" % id)

	# Shield of Faith: +2 Armor.
	var rp := find(1, "paladin")
	var before_armor: int = b._armor(rp)
	rp.statuses["faith"] = 2
	check(b._armor(rp) == before_armor + 2, "Shield of Faith gives +2 Armor")
	rp.statuses.erase("faith")
	# Commander powers.
	var foe := find(0, "paladin")
	var strike: Dictionary = Catalog.ABILITIES["smite"]
	var plain: int = b._compute_damage(foe, rp, strike)
	b.team_fx[0]["rage"] = 2
	check(b._compute_damage(foe, rp, strike) == plain + 1, "Rage: your units deal +1 melee damage")
	b.team_fx[0].erase("rage")
	b.team_fx[1]["rage"] = 2
	check(b._compute_damage(foe, rp, strike) == plain + 1, "Rage is reckless: your units take +1 damage")
	b.team_fx[1].erase("rage")
	rp.statuses["hex"] = 2
	check(b._compute_damage(foe, rp, strike) == plain + 1, "Hex: the cursed unit takes +1 from every hit")
	b.archetypes[0] = "warlock"
	check(not (rp.cell in b.power_targets(0)), "...and can't be Hexed again while the curse lasts")
	b.archetypes[0] = "barbarian"
	rp.statuses.erase("hex")
	var keep_team: int = b.team
	var keep_state = b.state
	b.team = 0
	b.state = b.State.IDLE
	b.power_round[0] = 0
	b.power_round[1] = 0
	check(b.power_blocked(0, "signature") == "", "The Barbarian can call Rage")
	b.use_power(0, "signature")
	check(b.team_fx[0].has("rage") and b.sig_used[0], "Rage is in force and spent")
	check(b.power_blocked(0, "command").contains("already acted"), "A Commander uses one power a round")
	b.power_round[0] = 0
	check(b.power_blocked(0, "signature").contains("used"), "A Signature works once per battle")
	var mover := find(0, "ranger")
	var mp: int = mover.move_left
	b.use_power(0, "command", mover.cell)
	check(mover.move_left == mp + 1 and mover.statuses.has("battle_cry") and b.cmd_cooldown[0] == 2, "Battle Cry: +1 Movement, +1 damage, then a 2-round wait")
	check(b.power_blocked(0, "command") != "", "...and the Command waits for its cooldown")
	mover.statuses.erase("battle_cry")
	mover.move_left = mp
	b.team_fx[0].clear()
	b.sig_used[0] = false
	b.cmd_cooldown[0] = 0
	b.power_round[0] = 0
	b.team = keep_team
	b.state = keep_state
	b.team = 1

	# The rogue: stride, tumble, Sneak Attack and Vanish.
	var rog := find(1, "rogue")
	var vic := find(0, "wizard")
	g.move_unit(rog, Vector2i(18, 0))
	g.move_unit(vic, Vector2i(17, 0))
	var run: Dictionary = b.reach_for(rog, 1)["costs"]
	check(rog.data["move"] == 8 and run.has(Vector2i(19, 0)) and not run.has(Vector2i(20, 0)), "The rogue has 8 Movement, 1 tile per point")
	check(b.reach_for(rog, 2)["costs"].has(Vector2i(16, 0)), "The rogue tumbles through an enemy")
	var fb: Dictionary = Catalog.ABILITIES["fireball"]
	var vol: Dictionary = Catalog.ABILITIES["volley"]
	var wz := find(0, "wizard")
	check(b._compute_damage(wz, rog, fb) <= maxi(1, (fb["damage"] - 1) / 2) and b._compute_damage(wz, rog, Catalog.ABILITIES["magic_missile"]) > 1, "Evasion: the rogue takes half damage from area attacks only")
	var sneak: Dictionary = Catalog.ABILITIES["sneak_attack"]
	check(b._compute_damage(rog, vic, sneak) == 3, "Sneak Attack head-on: 4 damage - 1 armor")
	var ground: int = g.terrain[rog.cell]
	b._select(rog)
	check(b._can_use(rog, "vanish").contains("cover"), "The rogue can't vanish out in the open")
	g.terrain[rog.cell] = BattleGrid.Terrain.FOREST
	await b._use_ability(rog, "vanish", rog.cell)
	g.terrain[rog.cell] = ground
	check(rog.statuses.has("hidden") and b._compute_damage(rog, vic, sneak) == 7 and not rog.acted, "Vanish hides the rogue without using its ability, and adds 4 to Sneak Attack")
	check(b._concealed(Vector2i(14, 0), rog.cell, Catalog.ABILITIES["shoot"]) and b._concealed(vic.cell, rog.cell, Catalog.ABILITIES["strike"]), "Enemies can't target a hidden rogue at all, even from next to her")
	b._apply_damage(rog, 1, Color.WHITE)
	check(not rog.statuses.has("hidden"), "Damage reveals a hidden rogue")
	b.active_unit = null

	# Summons don't keep an army alive.
	var spot: Vector2i = b.reach_for(find(1, "ranger"))["costs"].keys()[0]
	var druid: Unit = b._spawn("druid", 1, spot)
	druid.activated = false
	b.team = 1
	b.active_unit = null
	b._select(druid)
	await b._use_ability(druid, "summon_wolves", druid.cell)
	check(find(1, "wolf") != null, "Druid summons wolves")
	druid.cooldowns.clear()
	druid.acted = false
	druid.ap_left = 3
	druid.activated = false
	b.team = 1
	b.active_unit = null

	check(b._can_use(druid, "summon_wolves").contains("already have"), "...but never more than 2 at a time")
	for type_id in ["paladin", "wizard", "rogue", "ranger", "druid"]:
		var u := find(1, type_id)
		if u:
			b._apply_damage(u, 99, Color.WHITE)
	b._check_victory()
	check(b.state == b.State.GAME_OVER, "Crimson loses when all its troops fall, wolves notwithstanding")

	# Generated maps: fair, playable, repeatable, and every biome works.
	var bad := []
	var seen := {}
	for biome: String in MapGen.BIOMES:
		for sd in 25:
			var m := MapGen.build(biome, sd)
			if m.has("classic") or MapGen.problem(m) != "":
				bad.append("%s %d" % [biome, sd])
			for k: String in m["props"].values():
				seen[k] = true
			if m.has("river"):
				seen["river"] = true
			if not m["road"].is_empty():
				seen["road"] = true
			for c: Vector2i in m["terrain"]:
				var o := MapGen.twin(c, m["turned"])
				if m["terrain"][c] != m["terrain"][o] or m["height"][c] != m["height"][o] or m["props"].get(c, "") != m["props"].get(o, "") or m["road"].has(c) != m["road"].has(o):
					bad.append("%s %d uneven" % [biome, sd])
					break
	check(bad.is_empty(), "150 generated maps are symmetrical and playable %s" % str(bad.slice(0, 5)))
	check(seen.has_all(["river", "road", "tower", "menhir", "altar"]), "Rivers, roads, towers and stone circles all turn up %s" % str(seen.keys()))
	check(MapGen.build("frost", 7)["terrain"] == MapGen.build("frost", 7)["terrain"], "The same biome and seed give the same map")

	# Picking: every tile has a visible spot that picks it, from all four camera angles.
	var pb: Node = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(pb)
	await process_frame
	pb.start_battle("monk", "warlock", 0)
	var worst := 1.0
	for turn in 4:
		pb.rig.rotation_degrees.y = 45.0 + 90.0 * turn
		await process_frame
		var ok := 0
		for cell: Vector2i in pb.grid.terrain:
			var found := false
			for ox in [-0.35, 0.0, 0.35]:
				for oz in [-0.35, 0.0, 0.35]:
					var sp: Vector2 = pb.rig.camera.unproject_position(pb.grid.cell_to_world(cell) + Vector3(ox, 0, oz))
					if pb._pick_tile(sp) == cell:
						found = true
			if found:
				ok += 1
		worst = minf(worst, float(ok) / pb.grid.terrain.size())
	check(worst >= 0.99, "Every tile has a clickable visible spot from every camera angle (worst %.1f%%)" % (worst * 100.0))
	var some: Unit = pb.units[0]
	var usp: Vector2 = pb.rig.camera.unproject_position(some.position + Vector3(0, 0.7, 0))
	check(pb._pick_candidates(usp)[0] == some.cell, "Clicking a unit's body picks the unit")
	pb.queue_free()

	# Personal budgets: whoever activates last can still move, and points trade within the unit.
	var eb: Node = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(eb)
	await process_frame
	eb.start_battle("monk", "bard", 0)
	var er := find_in(eb, 0, "ranger")
	for u: Unit in eb.units:
		if u.team == 0 and u != er:
			u.activated = true
			u.move_left = 0
			u.ap_left = 0
	eb._select(er)
	check(er.move_left == 6 and er.ap_left == 2 and not eb.reach["costs"].is_empty(), "The last unit to activate still has all of its own points")
	check(eb.reach["costs"].values().max() == 8, "A unit can walk its 6 Movement plus 2 borrowed Action")
	check(find_in(eb, 1, "ranger").ap_left == 2, "Every unit has 2 Action unless a power adds more")
	var ep := find_in(eb, 0, "paladin")
	ep.activated = false
	ep.move_left = 1
	ep.ap_left = 2
	check(eb._can_use(ep, "smite") == "", "A 3-cost ability can borrow 1 Movement")
	ep.move_left = 0
	check(eb._can_use(ep, "smite").contains("needs 3"), "...but not when the unit has walked too far")
	ep.move_left = 4
	ep.statuses["rooted"] = 1
	eb._select(ep)
	check(not eb.reach["costs"].is_empty() and eb.walk_budget(ep) == 5 and eb._can_use(ep, "smite") == "", "A rooted unit spends 1 Action to tear free, then walks; it can still use abilities")
	ep.ap_left = 0
	check(eb.walk_budget(ep) == 0, "...but with no Action left it stays stuck")
	eb.queue_free()

	# The AI can play a stretch of a real battle without errors.
	var b2: Node = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(b2)
	await process_frame
	b2.start_battle("monk", "bard", 0)
	var ais := [BattleAI.new(b2, "tactical"), BattleAI.new(b2, "greedy")]
	var start_positions := {}
	for u: Unit in b2.units:
		start_positions[u] = u.cell
	Engine.time_scale = 30.0
	for i in 24:
		if b2.state == b2.State.GAME_OVER:
			break
		await ais[b2.team].take_activation()
	Engine.time_scale = 1.0
	var moved := 0
	for u in start_positions:  # untyped: fallen units are freed
		if is_instance_valid(u) and u.cell != start_positions[u]:
			moved += 1
	check(b2.round_num >= 2 and moved >= 4, "AI plays 24 activations: rounds advance and units move (%d moved)" % moved)

	# Play vs AI: after the human's activation, the computer takes its own turn automatically.
	var b3: Node = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(b3)
	await process_frame
	b3._on_mode_chosen("ai_tactical")
	b3._on_map_chosen("random")
	b3._on_archetype_chosen("monk")
	check(b3.state != b3.State.SETUP and b3.archetypes[1] != "", "Choosing a Commander vs AI starts the battle; AI picks its own Commander")
	var first: Unit = b3._ready_units(0)[0]
	b3._select(first)
	b3._on_end_pressed()
	check(b3.team == 1, "Human holds a unit; the AI's activation begins")
	b3._on_end_pressed()
	check(b3.team == 1, "End Activation does nothing for the human during the AI's turn")
	await create_timer(3.0).timeout
	var ai_acted := 0
	for u: Unit in b3.units:
		if u.team == 1 and u.activated and not u.is_summon():  # fresh summons also count as activated
			ai_acted += 1
	check(ai_acted == 1 and b3.team == 0, "The AI plays one activation by itself and hands back to the human")

	await create_timer(0.5).timeout
	print("\n%s: %d failure(s)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(failures)
