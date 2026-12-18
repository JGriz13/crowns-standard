# Crown's Standard

Built with Godot 4.7.2 (standard build, GDScript).

## Layout
- `scenes/` — `.tscn` scenes, each with its script beside it (`main/`, `ui/`, …)
- `scripts/` — shared scripts; `autoload/` holds global singletons (`Game`)
- `assets/` — art, audio (music/sfx), fonts
- `resources/` — `.tres` data resources (units, items, stats, …)
- `docs/` — design doc and notes

## Run
Open `project.godot` in the Godot editor and press F5.

## Test
Headless rules check (run from the project folder):
```
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/smoke_test.gd
```

## Where things live
- `scripts/data/catalog.gd` — all balance numbers: commanders, unit classes, abilities
- `scripts/battle/battle_grid.gd` — map layout, terrain rules, pathfinding
- `scenes/battle/battle.gd` — turn flow, command points, ability resolution, victory, AI turns
- `scripts/ai/battle_ai.gd` — computer opponent (Tactical and Easy/greedy levels)
- `tools/simulate.gd` — headless AI-vs-AI matches for balance testing (see `docs/balance-review.md`)
- `scenes/ui/hud.gd` — on-screen interface
- `docs/design.md` — design doc and open questions
