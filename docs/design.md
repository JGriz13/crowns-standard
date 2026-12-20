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
   **can't be used on that unit's next activation**. Healing is also limited per battle:
   Lay on Hands ×2 is the only heal.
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
| Rogue | Fast melee | Stab, Sneak Attack (+4 when Hidden or flanking), Vanish (quick); walks 2 tiles per Movement and tumbles through enemies |
| Ranger | Ranged control | Shoot, Volley (area), Fog Cloud (blocks ranged targeting from range); **Disengage** reaction: steps away when an enemy moves next to it, then can't do so again next round |
| Paladin | Frontline | Strike, Divine Smite, Lay on Hands; **Aura of Protection**: nearby allies take −1 damage |
| Druid | Summoner / control | Thorn Lash, Entangle (roots an area), Summon Wolves (2 "pawn" units) |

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
| Burning | 1 | 3 damage at the start of each round to a unit standing in it; burns out to grass after 2 rounds |

**Elevation:** climbing costs +1 Movement per level. Ranged attacks and spells from higher ground deal
+1 damage per level of height advantage, and rangers on high ground get +1 range. A unit standing
higher than its attacker gets +1 Armor against that attack (melee included).

**Line of sight:** ranged attacks and spells (including heals, shields and area blasts, aimed at
their centre) need a clear line from the caster: boulders block it, forests and hills don't.
Melee and adjacent targets never need it. Magic Missile ignores armor, so it also ignores cover
and high-ground armor.

## Art direction
Real 3D viewed through an orthographic isometric camera. This gives true high and low ground and
lets the camera rotate in 90° steps. Heroes have realistic proportions: CC0 Quaternius outfits
and animations, dressed with plate, robes, capes, hats and weapons made in code (`hero_kit.gd`,
`hero_figure.gd`, `hero_props.gd`, `mesh_kit.gd`). Team colour is on the cloth, the shield and the base
ring. `terrain_view.gd` draws each land as one continuous landscape with photoscanned ground.

## Battlefields
Maps are generated from a bank of small hand-drawn pieces (`scripts/battle/map_gen.gd`). Each land
uses its own pieces, names, plants and light, always has a signature feature in the middle, and gives
both sides identical ground (mirrored or rotated). Unfair or cramped maps are rejected. The same land
and number always give the same map.

| Land | Character |
|---|---|
| The Greenwood | Wooded hills, ponds and streams |
| Emberleaf Vale | Terraces, ruins and streams under red trees |
| Frostfell | Snowfields and slick frozen lakes |
| The Sunscar | Mesas, dunes and fallen pillars; little cover |
| Gloomfen | Mud, black pools and dead trees |
| The Ashlands | Black rock split by lava |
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
