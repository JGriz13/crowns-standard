# Crown's Standard — Game Design Doc

## Pitch
A turn-based tactics game on an isometric 3D battlefield, set in a high-magic, D&D-style world.
You're the Commander. You hand out a limited budget of commands to a small army of
specialists — wizards, clerics, paladins, rangers, druids — whose spells change the
battlefield itself.

Chess is the inspiration for the structure (a leader, a few powerful specialist pieces, maybe some
expendable pieces), **not** something to copy: the board is bigger, the terrain varies, and the pieces have
health, spells and reactions.

## Core loop
1. **Rounds.** At the start of each round, each Commander gets a fresh pool of **Command Points**:
   11 **Movement Points (MP)** and 8 **Action Points (AP)**, plus any Commander bonus.
   Unspent points can be converted 1:1 between MP and AP at any time.
2. **Alternating activations.** Sides take turns activating **one unit at a time**: one of yours,
   then one of theirs, and so on. If one side runs out of units, the other side activates its
   remaining units one after another. The side that goes first alternates each round.
3. **Activating a unit.** It can move up to its own speed (paying MP per tile, by terrain) and use
   **one** ability (paying AP), in either order. The pool is shared by the whole army for the round,
   so spending big on one unit leaves less for the rest.
4. **Cooldowns:** every ability except basic attacks has a cooldown of at least 2 rounds, so it
   **can't be used on that unit's next activation**. Healing is also limited per battle: Heal ×3,
   Lay on Hands ×2, Sanctuary ×2.
5. If you select a unit and press End Activation without doing anything, it **holds** for the round.
   When a side has no points left, its remaining units hold automatically.

## Win / lose
- **The Commander never takes the field.** He is the player: his archetype sets army-wide
  bonuses, and his Command Points are the orders he gives.
- **When all of a side's troops are gone, its Commander falls and that side loses.**
- Summoned creatures (wolves, for example) don't count as troops: summons alone can't keep an army in the fight.

## Commanders (pick one per battle)
Each commander gives the whole army one bonus:
| Commander | Bonus |
|---|---|
| Swift Marshal | +1 speed for every unit, +2 MP per round; Charge: melee +2 after moving 3+ tiles |
| Archmage Regent | +2 AP per round, +1 range on all spells |
| Ember Lord | Fire damage +1 |
| Grand Tactician | Flanking: when another of your units is within 2 tiles of the target, melee +2 and ranged/spells +1 |
| Iron Warden | Shield wall: +1 Armor while next to another of your units |

## Specialists ("Generals")
| Class | Role | Abilities (first playable) |
|---|---|---|
| Wizard | Artillery / utility | Magic Missile (ignores armor), Fireball (area, friendly fire, burns forests, melts ice), Arcane Shield, Teleport |
| Cleric | Support | Mace, Heal, Sanctuary (healing zone that also reduces damage), Shield of Faith (+2 Armor) |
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
| Burning | 1 | 3 damage at the start of each round to a unit standing in it; burns out to grass after 2 rounds |

**Elevation:** climbing costs +1 MP per level. Ranged attacks and spells from higher ground deal
+1 damage per level of height advantage, and rangers on high ground get +1 range. A unit standing
higher than its attacker gets +1 Armor against that attack (melee included).

**Line of sight:** ranged attacks and spells (including heals, shields and area blasts, aimed at
their centre) need a clear line from the caster: boulders block it, forests and hills don't.
Melee and adjacent targets never need it. Magic Missile ignores armor, so it also ignores cover
and high-ground armor.

## Art direction
Real 3D viewed through an orthographic isometric camera. This gives true high and low ground and
lets the camera rotate in 90° steps. Each class has its own figure built from simple shapes
(`scripts/battle/unit_model.gd`): the wizard's pointed hat and orb staff, the cleric's mitre and mace,
the paladin's plate armour with kite shield and sword, the ranger's hood, cloak, longbow and quiver,
the druid's antler crown and leafy staff, and a wolf. Team colour is on the cloth (robes, tabards,
cloaks) and the base ring. These are placeholders: later they can be swapped for real `.glb` models.

## Scope of the first playable
- One 24×18 battlefield, mirrored so both sides are fair: two hills, a central ridge, forests, rocks,
  a frozen pond and a marshy inlet.
- **Play vs AI** (Tactical or Easy) or two-player hotseat on one computer. No online multiplayer is planned.
- Each side: Paladin, Wizard, Cleric, Ranger, Druid. **No pawns**: only summoned creatures fill that role.

## Balance
See `docs/balance-review.md` for simulation results and unit-by-unit notes.

## Open questions
- **Commander orders:** should Commanders also have a few army-wide orders to spend points on (for example a rally or a volley signal)?
- **Ranks:** how do ranks work? Unlocked over a campaign, or picked with an army-points budget before battle?
- **Army building:** a draft or points-buy screen for choosing which specialists to bring.
