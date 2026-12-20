# Crown's Standard — Game Design Doc

## Pitch
A turn-based tactics game on an isometric 3D battlefield, set in a high-magic, D&D-style world.
You're the Commander. You hand out a limited budget of commands to a small army of
specialists — wizards, rogues, paladins, rangers, druids — whose spells change the
battlefield itself.

Chess is the inspiration for the structure (a leader, a few powerful specialist pieces, maybe some
expendable pieces), **not** something to copy: the board is bigger, the terrain varies, and the pieces have
health, spells and reactions.

## Core loop
1. **Rounds.** At the start of each round, **every unit gets its own points**: Movement equal to its
   speed, plus 2 Action (and any Commander bonus). Nothing is shared, so acting last costs nothing.
2. **Alternating activations.** Sides take turns activating **one unit at a time**: one of yours,
   then one of theirs, and so on. If one side runs out of units, the other side activates its
   remaining units one after another. The side that goes first alternates each round.
3. **Activating a unit.** It can walk (1 point per tile, more for rough terrain) and use **one**
   ability (paying its AP cost), in either order. Movement and Action trade 1:1 automatically within
   the unit: a long walk uses up Action, and a 3-cost ability borrows 1 Movement. So each unit
   chooses between going far and hitting hard.
4. **Cooldowns:** every ability except basic attacks has a cooldown of at least 2 rounds, so it
   **can't be used on that unit's next activation**. There is no healing: units are protected
   instead (Arcane Shield, Shield of Faith, cover, armor).
5. If you select a unit and press End Activation without doing anything, it **holds** for the round.

## Win / lose
- **The Commander never takes the field.** He is the player: his archetype sets army-wide
  bonuses, and he decides which unit acts when.
- **When all of a side's troops are gone, its Commander falls and that side loses.**
- Summoned creatures (wolves, for example) don't count as troops: summons alone can't keep an army in the fight.

## Commanders (pick one per battle)
Each commander gives the whole army one bonus:
| Commander | Bonus |
|---|---|
| Swift Marshal | +1 Movement for every unit; Charge: melee +2 after moving 3+ tiles |
| Archmage Regent | +1 Action for every unit, +1 range on all spells |
| Ember Lord | Burning blades: fire damage +2, melee attacks +1 |
| Grand Tactician | Flanking: when another of your units is within 2 tiles of the target, melee +2 and ranged/spells +1 |
| Iron Warden | Shield wall: +1 Armor while next to another of your units |

## Specialists ("Generals")
| Class | Role | Abilities (first playable) |
|---|---|---|
| Wizard | Artillery / utility | Magic Missile (ignores armor), Fireball (area, friendly fire, burns forests, melts ice), Arcane Shield, Teleport |
| Rogue | Fast melee | Stab, Sneak Attack (+4 when Hidden or flanking), Vanish (quick; needs cover; enemies can't target her while Hidden); walks 2 tiles per Movement and tumbles through enemies |
| Ranger | Ranged control | Shoot, Volley (area), Fog Cloud (blocks ranged targeting from range); **Disengage** reaction: steps away when an enemy moves next to it, then can't do so again next round |
| Paladin | Frontline | Strike, Divine Smite, Shield of Faith (+2 Armor); **Aura of Protection**: nearby allies take −1 damage |
| Druid | Summoner / control | Thorn Lash, Entangle (roots an area: tearing free costs 1 Action), Summon Wolves (up to 2 at a time) |

Ranks were in the original idea: the same class at different power levels. They aren't in the first
playable yet.

## Terrain
| Terrain | Movement | Effect |
|---|---|---|
| Grass | 1 | — |
| Forest | 2 | Cover: units in it or just behind it get +1 Armor against ranged attacks and spells. Fire ignites it. |
| Rock | — | Impassable. Blocks line of sight (a round boulder: shots can graze past its edge) |
| Ice | 1 | Slippery: units standing on it take +2 damage. Fire melts it into water. |
| Shallow Water | 2 | Low ground |
| Rough ground | 2 | Slow going, no cover |
| Deep water / lava | — | Impassable, but you can see and shoot across it |
| Low wall | — | Impassable, but you can see and shoot over it. Units just behind it get cover, unless the attacker stands higher than the wall |
| Bridge | 1 | Ordinary ground over a river |
| Burning | 1 | 3 damage at the start of each round to a unit standing in it; burns out to grass after 2 rounds |

**Elevation:** climbing costs +1 Movement per level. Ranged attacks and spells from higher ground deal
+1 damage per level of height advantage, and rangers on high ground get +1 range. A unit standing
higher than its attacker gets +1 Armor against that attack (melee included).

**Line of sight:** ranged attacks and spells (including heals, shields and area blasts, aimed at
their centre) need a clear line from the caster: boulders, standing stones and towers block it;
forests, walls and hills don't.
Melee and adjacent targets never need it. Magic Missile ignores armor, so it also ignores cover
and high-ground armor.

## Art direction
Real 3D viewed through an orthographic isometric camera. This gives true high and low ground and
lets the camera rotate in 90° steps. Heroes have realistic proportions: CC0 Quaternius bodies and
animations, wearing gear modelled and baked in Blender by the scripts in `tools/blender` (the wolf is
built there whole). Team colour is on the cloth, the shield, the collars and the base ring.
`terrain_view.gd` draws each land as one continuous landscape with photoscanned ground, kept paler and
greyer than the figures so they read against it, and a light that only reaches the figures picks out
their edges (stronger where the ground is dark). Walls, bridges, standing stones and towers also come
from Blender (`tools/blender/landmarks.py`), tinted to suit each land.

## Battlefields
Maps are generated from a bank of small hand-drawn pieces (`scripts/battle/map_gen.gd`). Each land
uses its own pieces, names, plants and light, always has a signature feature in the middle, and gives
both sides identical ground (mirrored or rotated). Some maps are split by a river (frozen in
Frostfell, lava in the Ashlands) with a bridge and two fords, and many have a road between the armies.
Unfair or cramped maps are rejected. The same land
and number always give the same map.

| Land | Character |
|---|---|
| The Greenwood | Wooded hills, ponds and streams; field walls, a watchtower, standing stones |
| Emberleaf Vale | Terraces, walled fields and streams under red trees |
| Frostfell | Snowfields, frozen lakes and rivers, stone circles |
| The Sunscar | Mesas, dunes, fallen pillars and redoubts; little cover, no rivers |
| Gloomfen | Mud, black pools, dead trees and stone circles; timber bridges |
| The Ashlands | Ash and rock split by lava, ruined towers |
| The Crossing | The original hand-made map, the same every time |

## Scope of the first playable
- 24×18 battlefields: six generated lands plus one fixed map.
- **Play vs AI** (Tactical or Easy) or two-player hotseat on one computer. No online multiplayer is planned.
- Each side: Paladin, Wizard, Rogue, Ranger, Druid. **No pawns**: only summoned creatures fill that role.

## Balance
See `docs/balance-review.md` for simulation results and unit-by-unit notes.

## Open questions
- **Commander orders:** should Commanders also have a few army-wide orders to spend points on (for example a rally or a volley signal)?
- **Ranks:** how do ranks work? Unlocked over a campaign, or picked with an army-points budget before battle?
- **Army building:** a draft or points-buy screen for choosing which specialists to bring.
