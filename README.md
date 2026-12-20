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
- `scripts/battle/battle_grid.gd` — terrain rules, pathfinding, line of sight
- `scripts/battle/map_gen.gd` — map pieces, lands and the map generator
- `scripts/battle/terrain_view.gd` — how each land looks
- `scripts/battle/hero_kit.gd` — how each class is dressed
- `scenes/battle/battle.gd` — turn flow, command points, ability resolution, victory, AI turns
- `scripts/ai/battle_ai.gd` — computer opponent (Tactical and Easy/greedy levels)
- `tools/blender/` — scripts that build character gear in Blender; `paladin.py` makes `assets/models/paladin`, and `wizard.py`, `rogue.py`, `ranger.py`, `druid.py` and `wolf.py` do the same for theirs, and `landmarks.py` builds the walls, bridges, standing stones and towers. Full-quality runs also save a complete, reusable character in `D:\Claude Projects\Model Library` (set `MODEL_LIBRARY` to change it)
- `tools/simulate.gd` — headless AI-vs-AI matches for balance testing (see `docs/balance-review.md`)
- `scenes/ui/hud.gd` — on-screen interface
- `docs/design.md` — design doc and open questions
