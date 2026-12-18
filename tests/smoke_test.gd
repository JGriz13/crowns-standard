extends SceneTree
## Headless rules check. Run from the project folder:
##   Godot_console.exe --headless --path . -s tests/smoke_test.gd

var failures := 0
var b: Node


func _initialize() -> void:
	_run.call_deferred()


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


func hold(u: Unit) -> void:
	b._select(u)
	b._end_activation()


func _run() -> void:
	b = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(b)
	await process_frame
	check(b.units.size() == 10 and find(0, "commander") == null, "5 specialists per side, no commander on the board")
	b._on_archetype_chosen("marshal")
	b._on_archetype_chosen("ember")
	check(b.round_num == 1 and b.team == 0, "Round 1: Azure activates first")
	check(b.mp[0] == 12 and b.ap[0] == 9 and b.mp[1] == 10, "Per-round pools: 10+2 MP (Swift Marshal) vs 10 MP, 9 AP")
	check(find(0, "paladin").move_left == 5 and find(1, "paladin").move_left == 4, "Swift Marshal gives +1 speed")

	# Moving commits the activation to that unit.
	var pal := find(0, "paladin")
	b._select(pal)
	await b._move(pal, Vector2i(3, 10))
	check(pal.cell == Vector2i(3, 10) and b.mp[0] == 11 and b.active_unit == pal, "Paladin moves 1 tile for 1 MP and becomes the active unit")
	check(b._can_use(find(0, "wizard"), "magic_missile") != "", "Other units can't act mid-activation")

	var rr := find(1, "ranger")
	b.grid.move_unit(rr, Vector2i(4, 10))
	rr.position = b.grid.cell_to_world(rr.cell)
	await b._use_ability(pal, "strike", rr.cell)
	check(rr.hp == 10 and b.ap[0] == 8, "Strike deals 4 and costs 1 AP")
	check(not pal.cooldowns.has("strike"), "Basic attacks have no cooldown")
	check(b.team == 0 and b.active_unit == pal, "Activation continues while the paladin can still move")
	b._end_activation()
	check(pal.activated and b.team == 1, "End Activation passes play to Crimson")

	hold(find(1, "druid"))
	check(b.team == 0 and find(1, "druid").activated, "Crimson's druid holds; play alternates back to Azure")

	# Ranger disengages when an enemy steps adjacent.
	var cleric := find(0, "cleric")
	var before := rr.cell
	b._select(cleric)
	await b._move(cleric, Vector2i(3, 11))
	check(rr.cell != before and BattleGrid.dist(rr.cell, cleric.cell) >= 2, "Enemy ranger disengages from the cleric")
	check(rr.cooldowns.get("disengage", 0) == Catalog.DISENGAGE_COOLDOWN, "Disengage goes on cooldown")
	b._end_activation()
	hold(find(1, "wizard"))

	# Fireball ignites forest and goes on cooldown.
	var wiz := find(0, "wizard")
	b._select(wiz)
	check(Vector2i(3, 8) in b._valid_targets(wiz, "fireball"), "Fireball can target the forest at range 2")
	await b._use_ability(wiz, "fireball", Vector2i(3, 8))
	check(b.grid.terrain[Vector2i(3, 8)] == BattleGrid.Terrain.BURNING, "Fireball sets the forest ablaze")
	check(b.ap[0] == 5 and wiz.cooldowns.get("fireball", 0) == 2, "Fireball costs 3 AP; 2-round cooldown")
	b._end_activation()

	# Cover halves ranged damage.
	var rw := find(1, "wizard")
	b.grid.move_unit(rw, Vector2i(10, 12))
	b.grid.terrain[Vector2i(10, 12)] = BattleGrid.Terrain.FOREST
	check(b._compute_damage(find(0, "ranger"), rw, Catalog.ABILITIES["shoot"]) == 2, "Shooting into forest cover halves 3 to 2")

	# Hold everything else; the round ends and Crimson goes first in round 2.
	var guard := 0
	while b.round_num == 1 and guard < 20:
		guard += 1
		var ready: Array[Unit] = b._ready_units(b.team)
		hold(ready[0])
	check(b.round_num == 2 and b.team == 1, "Round 2 starts with Crimson moving first")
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

	# Heal charges: three per battle.
	var rcl := find(1, "cleric")
	check(rcl.charges.get("heal", 0) == 3, "Clerics start with 3 heals")
	rcl.charges["heal"] = 0
	b.team = 1
	check(b._can_use(rcl, "heal").contains("no uses left"), "A cleric with no heals left can't heal")
	rcl.charges["heal"] = 3

	# Summons don't keep an army alive.
	var druid := find(1, "druid")
	b._select(druid)
	await b._use_ability(druid, "summon_wolves", druid.cell)
	check(find(1, "wolf") != null, "Druid summons wolves")
	for type_id in ["paladin", "wizard", "cleric", "ranger", "druid"]:
		var u := find(1, type_id)
		if u:
			b._apply_damage(u, 99, Color.WHITE)
	b._check_victory()
	check(b.state == b.State.GAME_OVER, "Crimson loses when all its troops fall, wolves notwithstanding")

	await create_timer(0.5).timeout
	print("\n%s: %d failure(s)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(failures)
