extends SceneTree
## Headless rules check. Run:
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


func _run() -> void:
	b = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(b)
	await process_frame
	b._on_archetype_chosen("marshal")
	b._on_archetype_chosen("ember")
	check(b.team == 0 and b.mp == 9 and b.ap == 6, "Turn 1: Azure gets 6+3 MP (Swift Marshal) and 6 AP")

	# Movement spends MP and the unit's own move allowance.
	var pal := find(0, "paladin")
	b._select(pal)
	await b._move(pal, Vector2i(2, 8))
	check(pal.cell == Vector2i(2, 8) and b.mp == 8 and pal.move_left == 3, "Paladin walks one tile for 1 MP")

	# Melee damage: 4 strike - 0 armor.
	var rr := find(1, "ranger")
	b.grid.move_unit(rr, Vector2i(3, 8))
	rr.position = b.grid.cell_to_world(rr.cell)
	await b._use_ability(pal, "strike", rr.cell)
	check(rr.hp == 10 and b.ap == 5 and pal.acted, "Strike deals 4 to the ranger and costs 1 AP")
	check(b._can_use(pal, "smite") != "", "A unit can only act once per turn")

	# Ranger disengages when an enemy steps adjacent.
	var cleric := find(0, "cleric")
	var before := rr.cell
	b._select(cleric)
	await b._move(cleric, Vector2i(2, 9))
	check(rr.cell != before and not rr.disengage_ready, "Ranger disengages when the cleric moves next to it")
	check(BattleGrid.dist(rr.cell, cleric.cell) >= 2, "Disengage puts distance between them")

	# Fireball ignites forest.
	var wiz := find(0, "wizard")
	check(Vector2i(2, 6) in b._valid_targets(wiz, "fireball"), "Fireball can target the forest at range 2")
	await b._use_ability(wiz, "fireball", Vector2i(2, 6))
	check(b.grid.terrain[Vector2i(2, 6)] == BattleGrid.Terrain.BURNING, "Fireball sets the forest ablaze")
	check(b.ap == 1 and wiz.cooldowns.get("fireball", 0) == 2, "Fireball costs 4 AP and goes on cooldown")
	check(b.grid.apply_fire(Vector2i(7, 5)) == "melted" and b.grid.terrain[Vector2i(7, 5)] == BattleGrid.Terrain.WATER, "Fire melts ice into water")

	# Cover halves ranged damage; high ground adds damage.
	var shoot: Dictionary = Catalog.ABILITIES["shoot"]
	var rw := find(1, "wizard")
	var target_forest := Vector2i(8, 10)
	b.grid.move_unit(rw, target_forest)
	var rng := find(0, "ranger")
	check(b._compute_damage(rng, rw, shoot) == 2, "Shooting into forest cover halves 4 to 2")

	# Turn passes to the other side.
	b._end_turn()
	check(b.team == 1 and b.mp == 6 and b.ap == 6, "Turn passes to Crimson with base points")

	# The commander is protected while troops remain.
	var rc := find(1, "commander")
	b._apply_damage(rc, 50, Color.WHITE)
	check(rc.hp == rc.max_hp, "Commander can't be harmed while troops stand")

	# Summons don't keep a commander alive; losing all troops ends the game.
	b._select(find(1, "druid"))
	await b._use_ability(find(1, "druid"), "summon_wolves", find(1, "druid").cell)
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
