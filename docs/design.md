# Fantastrat — Game Design Doc

## Pitch
A turn-based tactics game on an isometric 3D battlefield, set in a high-magic, D&D-style world.
You're the Commander. You hand out a limited budget of commands to a small army of
specialists — wizards, clerics, paladins, rangers, druids — whose spells change the
battlefield itself.

Chess is the inspiration for the structure (a leader, a few powerful specialist pieces, maybe some
expendable pieces), **not** something to copy: the board is bigger, the terrain varies, and the pieces have
health, spells and reactions.

## Core loop
1. At the start of your turn the Commander gives you **Command Points**, split into
   **Movement Points (MP)** and **Action Points (AP)**.
2. You decide how to balance the two. Any unspent point can be converted 1:1 between MP and AP during the turn.
3. You spend them on any of your units: moving costs MP (per tile, by terrain), and abilities cost AP.
4. Each unit can move up to its own speed and use **one** ability per turn, so you can't put everything into one unit.
5. End your turn. Then the opponent takes theirs.

## Win / lose
- The Commander is on the board. **He can't be harmed while any of his troops are still alive.**
- **When all of a side's troops are gone, its Commander falls and that side loses.**
- Summoned creatures (wolves, for example) don't count as troops: summons alone can't keep a Commander alive.

## Commanders (pick one per battle)
Each commander gives the whole army one bonus:
| Commander | Bonus |
|---|---|
| Swift Marshal | +3 MP per turn |
| Archmage Regent | +2 AP per turn |
| Ember Lord | Fire damage +2 |
| Grand Tactician | Flanking: melee +2 damage when another of your units is next to the target |
| Iron Warden | +1 Armor for all units |

## Specialists ("Generals")
| Class | Role | Abilities (first playable) |
|---|---|---|
| Wizard | Artillery / utility | Magic Missile (ignores armor), Fireball (area, friendly fire, burns forests, melts ice), Arcane Shield, Teleport |
| Cleric | Support | Mace, Heal, Sanctuary (healing zone that also reduces damage), Shield of Faith (+2 Armor) |
| Ranger | Ranged control | Shoot, Volley (area), Fog Cloud (blocks ranged targeting from range); **Disengage** reaction: steps away when an enemy moves next to it |
| Paladin | Frontline | Strike, Divine Smite, Lay on Hands; **Aura of Protection**: nearby allies take −1 damage |
| Druid | Summoner / control | Thorn Lash, Entangle (roots an area), Summon Wolves (2 "pawn" units) |

Ranks were in the original idea: the same class at different power levels. They aren't in the first
playable yet.

## Terrain
| Terrain | Movement | Effect |
|---|---|---|
| Grass | 1 | — |
| Forest | 2 | Cover: halves ranged damage. Fire ignites it. |
| Rock | — | Impassable |
| Ice | 1 | Slippery: units standing on it take +2 damage. Fire melts it into water. |
| Shallow Water | 2 | Low ground |
| Burning | 1 | 3 damage to a unit that starts its turn there; burns out to grass after a round |

**Elevation:** climbing costs +1 MP per level. Ranged attacks and spells from higher ground deal
+1 damage per level of height advantage, and rangers on high ground get +1 range.

## Art direction
Real 3D viewed through an orthographic isometric camera. This gives true high and low ground and
lets the camera rotate in 90° steps. Placeholder primitives for now; later, stylized low-poly models
or pre-rendered sprites.

## Scope of the first playable
- One 18×14 battlefield, mirrored so both sides are fair: hills, forests, rocks, a frozen pond.
- Two-player hotseat (both players on one computer).
- Each side: Commander, Paladin, Wizard, Cleric, Ranger, Druid.

## Open questions
- **Pawns:** right now wolf summons fill the "pawn" role. Should there also be basic troops in the starting army?
- **Commander's actions:** should the Commander only give orders (off-board), or fight on the board as now?
- **Ranks:** how do ranks work? Unlocked over a campaign, or picked with an army-points budget before battle?
- **Opponent:** an AI opponent, online play, or both?
- **Line of sight:** should rocks and forests block targeting?
- **Army building:** a draft or points-buy screen for choosing which specialists to bring.
