# Crown's Standard — Rules Reference (as built)

All numbers come from `scripts/data/catalog.gd` and `scenes/battle/battle.gd`.
Ranges are in tiles, counting diagonals as 1 ("r2–6" = 2 to 6 tiles away).

## 1. Rounds, activations and points

**Round structure**
1. Every unit gets **its own points**: Movement equal to its speed, plus **2 Action** (+ Commander
   bonus). Unspent points are lost at round end. Nothing is shared between units.
2. Sides **alternate activations, one unit each**. Azure goes first in odd rounds, Crimson in even rounds.
3. **Each unit activates once per round**, whenever its owner chooses. When a side has no ready
   units left, the other side activates its remaining units back-to-back.
4. The round ends when every unit has activated. Then zones and fires tick down and the next round
   starts: cooldowns tick, burning ground deals damage, and every unit's points refill.

**One activation = one unit:**
- Walk (paying its own points per tile) and use **one ability** (paying its AP cost), in any order.
  Movement can be split around the ability.
- Movement and Action trade 1:1 automatically within the unit. Walking past its Movement uses
  Action (amber tiles); an ability costing more than its Action borrows Movement.
- **Rooted** units must spend 1 Action Point to tear free before they can walk. They can still
  use abilities without tearing free.
- After the unit's first move or ability you're **locked to it** until End Activation. The game
  ends the activation automatically once the unit has acted and can't move anymore.
- **Hold:** select a ready unit and press End Activation without doing anything. It counts as
  that unit's activation.

**Your question: "only one unit per turn, and I can't touch the Paladin again until a different
unit has gone"?**
- The game already plays tighter than that. You act with exactly one unit per turn. Once the
  Paladin has gone, it can't go again **until next round**, so every other unit you have gets its
  turn (or holds) first.
- Your version would let the Paladin go again after any one other unit had gone, so a strong
  unit could act about every other turn. The current rule spreads activations more evenly.
  I'd keep it, as you said.

**Movement costs:** grass, ice and burning ground 1; forest and water 2; +1 per level climbed
(going down is free). Allies can be passed through but not stopped on. Enemies block. Rocks are
impassable.

**Cooldowns:** every ability except basic attacks has a cooldown of at least **2 rounds**, so it
can't be used on the unit's next activation. Cooldowns tick at the start of each round.
Basic attacks (no cooldown): Strike, Mace, Bite, Shoot, Magic Missile, Thorn Lash.
There is no healing: protection comes from Arcane Shield, Shield of Faith, cover and armor.

## 2. Damage, in order
1. Base damage
2. \+ Ember Lord fire bonus (+1, Fireball only)
3. \+ Grand Tactician flank (+2 melee / +1 ranged or spell, if another of your units is within 2 of the target)
4. \+ Swift Marshal Charge (+2 melee, if the attacker spent 3+ movement this activation)
5. \+ height advantage (ranged and spells only: +1 per level the attacker stands above the target)
6. \+ 2 if the target stands on **ice**
7. − **Armor**: base armor, +1 Iron Warden shield wall, +1 cover (ranged and
   spells), +1 if the target stands higher than the attacker. **Magic Missile skips this whole step.**
8. − 1 if a friendly **Paladin** is within 1 tile (its own aura covers itself). Magic Missile does
   **not** skip this.
9. Minimum 1. Arcane Shield absorbs damage before HP.

**Cover:** a target standing in a forest, or directly behind a forest or low wall from the attacker's
point of view. An attacker standing higher than the wall shoots over it and gets no penalty. For area
blasts, only standing in a forest counts.

**Line of sight:** needed by ranged attacks and spells (including heals, shields and blast centres)
when the target is more than 1 tile away. Only **boulders**, **standing stones** and **towers** block it.
A line has to pass within 0.4 tiles of a boulder's centre to be blocked, so shots can graze past the
edge; a tower fills its four tiles completely.

**Fog Cloud:** a unit inside it can't be targeted by non-melee abilities from more than 1 tile away.
This applies to both sides, and area spells aimed at a tile still hit inside it.

## 3. Commanders
| Commander | Effect | Notes from play and simulation |
|---|---|---|
| **Swift Marshal** | +1 Movement for every unit (summons too). **Charge:** melee +2 after spending 3+ movement this activation | Speed adds up over a game. Charge mostly helps the Paladin and wolves |
| **Archmage Regent** | +1 Action for every unit. +1 range on **spells**: Magic Missile, Fireball, Thorn Lash, Entangle | Doesn't extend Arcane Shield, Teleport or Fog (they aren't tagged as spells) |
| **Ember Lord** | Burning blades: fire damage +2 and melee attacks +1 | Melee bonus covers the Paladin, Rogue and wolves |
| **Grand Tactician** | Flanking: another of your units within 2 tiles of the target → melee +2, ranged or spell +1. Works on every target of an area attack | Rarely matters today because there's so little melee. A Rogue would make it shine |
| **Iron Warden** | Shield wall: +1 Armor while next to another of your units (wolves count) | Stacks with cover and high ground: a big part of the slog |

## 4. Units

### Paladin — 22 HP · Armor 2 · Movement 3
| Ability | AP | Range | Effect | Cooldown | Notes |
|---|---|---|---|---|---|
| Strike | 1 | 1 | 4 damage (melee) | — | Gets Flank and Charge bonuses |
| Divine Smite | 3 | 1 | 7 radiant (melee) | 2 | The game's biggest single hit |
| Shield of Faith | 2 | 3 (or self) | **+2 Armor** until the end of next round | 2 | |
| *Aura of Protection* | trait | 1 | Allies within 1, including itself, take −1 damage | | |

### Wizard — 15 HP · Armor 1 · Movement 3
| Ability | AP | Range | Effect | Cooldown | Notes |
|---|---|---|---|---|---|
| Magic Missile | 1 | 6 | 3 arcane, **ignores all armor** | — | Still reduced by Aura, absorbed by shields; blocked by fog; needs line of sight |
| Fireball | 3 | 2–5 | 5 fire to **everyone** in a 3×3, **allies included** | 2 | Ignites forests (burn for 2 rounds, 3 damage at round start) and melts ice into water. Ember Lord +2 |
| Arcane Shield | 2 | 4 (or self) | Absorbs the next 6 damage | 2 | Stacks if recast. Doesn't expire |
| Teleport | 3 | 6 | Move to any empty tile within line of sight | 3 | **Works while rooted**. Uses up the ability for the activation |

### Rogue — 16 HP · Armor 1 · Movement 4 (8 tiles)
| Ability | AP | Range | Effect | Cooldown | Notes |
|---|---|---|---|---|---|
| Stab | 1 | 1 | 4 damage (melee) | — | Gets Flank, Charge and Ember bonuses |
| Sneak Attack | 2 | 1 | 4 damage, **+4** if the Rogue is Hidden or another of your units is next to the target | 2 | |
| Vanish | 1 | self | **Hidden** until the end of next round: enemies can't target the Rogue at all. Only in a forest or next to trees, rocks or a wall | 3 | **Quick:** doesn't use up the Rogue's ability for the turn, so it can come before or after an attack |
| *Fleet-footed* | trait | | Walks 2 tiles per Movement Point (halves round up) | | Rough ground and climbing count double, as usual, before halving |
| *Tumble* | trait | | Moves through enemies | | Can't stop on them |

Attacking or taking damage reveals a Hidden Rogue. Area attacks aimed at a tile still hit it.

### Ranger — 14 HP · Armor 0 · Movement 6
| Ability | AP | Range | Effect | Cooldown | Notes |
|---|---|---|---|---|---|
| Shoot | 1 | 2–6 | 3 (ranged) | — | +1 range from high ground. Cover applies. Can't shoot adjacent targets |
| Volley | 3 | 2–6 | 3 to **enemies only** in a 3×3 | 2 | Best answer to clusters without friendly fire |
| Fog Cloud | 2 | 5 | 3×3 fog for 2 rounds | 3 | Shuts down ranged and spell focus. Melee ignores it |
| *Disengage* | trait | | When an enemy finishes a move next to it, it hops 1 tile away (prefers high ground) | 2 | Not while rooted. Free; costs no points |

### Druid — 16 HP · Armor 1 · Movement 4
| Ability | AP | Range | Effect | Cooldown | Notes |
|---|---|---|---|---|---|
| Thorn Lash | 1 | 5 | 3 nature (spell) | — | |
| Entangle | 2 | 4 | 3×3, enemies only: 2 damage and **Rooted**: during their next activation they must spend 1 Action Point to tear free before walking | 2 | Rooting a unit that has already acted this round carries over to its next activation. Doesn't stop attacks or Teleport |
| Summon Wolves | 3 | self | Wolves on free adjacent tiles until you have 2 | 4 | **Never more than 2 wolves** at once; can't be cast while you have 2 |

### Wolf (summon) — 6 HP · Armor 0 · Movement 5
| Ability | AP | Range | Effect | Notes |
|---|---|---|---|---|
| Bite | 1 | 1 | 3 (melee) | Gets Flank and Charge bonuses |

## 5. How wolves work today, and the proposal
- Each wolf is a **separate unit** with its own activation. Summoned wolves count as already
  activated, so they act from the next round.
- Wolves **don't count as troops**: when all your non-summoned units are gone you lose, whatever
  wolves remain, and the wolves vanish.
- Each wolf has its own Movement and Action, like any other unit.
- **Side effect:** wolves inflate a side's activation count. A Druid side with 2 wolves (the
  most it can have) has 7 activations to the enemy's 5, which gives it extra tempo. It gets to wait and react, and
  finish the round with back-to-back moves. It's also extra clicking.
- **Proposal: one pack activation.** Activating one wolf activates every wolf you own: each can
  move and bite, each paying its own MP and AP. That removes the tempo inflation and the busywork,
  and the pack acts together the way a pack should. I'd do it.
