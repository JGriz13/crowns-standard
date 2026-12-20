# Balance & Strategy Review

_Last updated 17 Dec 2026 · third balance pass + new Tactical AI_

## How this is tested
`tools/simulate.gd` plays matches headlessly using the game's own AI (`scripts/ai/battle_ai.gd`):
```
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tools/simulate.gd -- <out folder> [balance|ai|ai20]
```
- **balance:** Tactical AI on both sides, one match per pairing of the five Commanders (10 matches;
  each Commander plays twice per side).
- **ai20:** Tactical vs Greedy AI over every pairing, with the Tactical AI on each side once (20 matches).
- `AI_DISABLE=threat,focus,...` switches individual AI behaviours off, for experiments.

## Latest: Rogue, new movement, generated maps (20 Dec 2026)
109 Tactical-vs-Tactical matches across all six lands, in two runs (60 before the last map tweak, 49 after):

| | |
|---|---|
| Azure / Crimson wins | 53 / 56: moving first is not an advantage |
| Average length | 14.5 rounds (was 17) |
| Commanders (W-L) | Archmage 29-19, Marshal 29-19, Ember 20-23, Warden 17-21, Tactician 14-27 |
| Tactical vs Easy AI | 29-6 (was 13-7): units now reposition after attacking |

- **Wizard at 3 Movement:** still the top damage dealer (about 69 per match, against 70 at 4 Movement),
  so slowing it was safe.
- **Rogue:** high damage per activation (2.8, second to the Wizard) but it dies most often (about 20%
  survive). The AI still takes risks with it that a careful player wouldn't.
- **Ember Lord:** fixed by Burning blades. It went 4-20 with only +1 fire damage.
- **Watch:** Grand Tactician is now the weakest Commander.

Everything below is from earlier passes and includes the Cleric, who has since been replaced.

## History
| Pass | Key changes | Draws | Avg rounds | Survivors | Commander spread |
|---|---|---|---|---|---|
| 1 | Original numbers | 2 / 10 | 23 | Ranger + Paladin + Cleric, every game | 3-0-1 to 1-3-0 |
| 2 | Cooldown rule, heal limits, disengage recovery, Ranger down, Wizard/Druid up | 0 | 18 | Usually a lone Paladin | Warden 4-0, three Commanders 1-3 |
| **3** | **Paladin/Warden down, Wizard/Druid armor, Commander reworks, Tactical AI** | **0** | **19.5** | **Every class survives in some games** | **3-1 to 1-3** |

Pass 3 was simulated with the new Tactical AI, while passes 1–2 used the Greedy AI. So part of the
pass-3 shift comes from smarter play, not only from the number changes.

## Pass 3 changes
| Area | Change |
|---|---|
| Command Points | 10 MP / 9 AP → **11 MP / 8 AP** |
| Paladin | Divine Smite 8 → **7** |
| Wizard, Druid | Armor 0 → **1** |
| Iron Warden | +1 Armor to all → **+1 Armor while next to another of your units** (shield wall) |
| Archmage Regent | +3 AP → **+2 AP and +1 range on all spells** |
| Swift Marshal | +1 speed, +2 MP, **plus Charge: melee +2 after moving 3+ tiles that activation** |
| Grand Tactician | Flanking now counts allies **within 2 tiles** of the target |

## The Tactical AI
**Behaviours** (each one tested by switching it off: every remaining behaviour costs wins when removed):
- **Threat map:** works out where every enemy can move and hit next round, and keeps fragile units
  out of reach unless the attack is worth the risk. It also never parks a unit in fire. This is
  the single biggest improvement: without it, the AI drops from 15–5 to 4–16.
- **Focus fire:** prefers wounded targets, and values a kill more if the victim hasn't activated
  yet, which denies the enemy that unit's turn.
- **Saves heals:** heals are limited to 3, so it spends them on allies who could die next round,
  not on scratches.
- **Teleport escapes:** the Wizard blinks out of danger when cornered.
- **Point conversion:** shifts Action Points into Movement (or back) when one pool runs dry.

**Tried and switched off:**
- **Hit-and-run** (act first, then retreat): burned the shared Movement pool on retreats.
- **AP budgeting** (holding Action Points back for units still to act): left points unspent.

Both lowered the win rate, so they're kept as switches with the results noted in the code.

**Strength:** the Tactical AI beats the old Greedy AI **15–5** over 20 matches covering every
Commander pairing on both sides.

## Pass 3 results (Tactical vs Tactical, 10 matches)
| | |
|---|---|
| Wins by side (Azure / Crimson) | 4 / 6 |
| Draws | 0 |
| Game length | 15–28 rounds, average 19.5 |
| Unspent per side per round | MP 2.4, AP 2.3 (both pools now get used) |

### Commanders
| Commander | W-L | Read |
|---|---|---|
| Grand Tactician | 3-1 | The 2-tile flanking range made it work |
| Iron Warden | 3-1 | Still good, but the shield wall now has to be earned |
| Swift Marshal | 2-2 | Charge made it viable |
| Archmage Regent | 1-3 | Slightly weak; +range is less than it looks |
| Ember Lord | 1-3 | Slightly weak at +1 fire |

No Commander is above 3-1 or below 1-3. With 10 games, that's within noise of even.

### Units
| Rank | Unit | Damage | Kills | Output per AP | Median death round | Read |
|---|---|---|---|---|---|---|
| 1 | **Wizard** | **1135** | **70** | 2.4 | 13 | **Now the strongest.** Watch it |
| 2 | Ranger | 664 | 44 | 1.7 | 11 | Solid |
| 3 | Paladin | 609 (+250 healed) | 44 | 2.3 | 15 | Tough, no longer dominant |
| 4 | Druid | 392 | 29 | 0.9 | 11 | Healthy: Entangle and wolves both matter |
| 5 | Cleric | 320 healed | – | 0.7 | 16 | Support; Shield of Faith is its workhorse (129 casts) |
| – | Wolves | 148 | 12 | 2.1 | 8 | Fodder, as intended |

Every class appeared among the survivors in at least one match. The old "same three units every
game" problem is gone.

### Strategy notes
- **Wizard:** with 1 armor, 15 HP and a smart controller, it lives long enough to matter. Magic
  Missile (1 AP, ignores armor) was cast 104 times and is the backbone of its damage. Fireball
  clusters, and Teleport out when an enemy melee unit closes in.
- **Ranger:** take high ground, Shoot, and let Disengage buy one escape every other round. Fog Cloud
  is a real tool against enemy Wizards and Rangers.
- **Paladin:** still the anchor. Smite casters, keep Lay on Hands for the end.
- **Druid:** Entangle the enemy Paladin before it activates, and keep summoning wolves as a screen.
- **Cleric:** Shield of Faith on whoever the enemy is about to focus, and save the 3 Heals for emergencies.

## Suggested next tweaks
1. **Wizard:** Magic Missile 3 → **2** damage, or cost 1 → **2** AP. It's the most efficient attack in the game.
2. **Ember Lord / Archmage Regent:** small buffs, e.g. Ember +1 fire and burning ground lasts 1 round
   longer; Archmage +2 AP and **+1 Arcane Shield strength**.
3. **Cleric:** a basic ranged attack (e.g. Sacred Flame, 2 damage at range 4), so it has something to
   do once its heals are spent.
