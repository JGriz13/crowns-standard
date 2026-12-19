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
   starts: cooldowns tick, Sanctuary heals, burning ground deals damage, and every unit's points refill.

**One activation = one unit:**
- Walk (paying its own points per tile) and use **one ability** (paying its AP cost), in any order.
  Movement can be split around the ability.
- Movement and Action trade 1:1 automatically within the unit. Walking past its Movement uses
  Action (amber tiles); an ability costing more than its Action borrows Movement.
- **Rooted** units can't walk, but keep their points for abilities.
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
**Charges** (uses per battle): Heal ×3, Lay on Hands ×2, Sanctuary ×2.

## 2. Damage, in order
1. Base damage
2. \+ Ember Lord fire bonus (+1, Fireball only)
3. \+ Grand Tactician flank (+2 melee / +1 ranged or spell, if another of your units is within 2 of the target)
4. \+ Swift Marshal Charge (+2 melee, if the attacker spent 3+ movement this activation)
5. \+ height advantage (ranged and spells only: +1 per level the attacker stands above the target)
6. \+ 2 if the target stands on **ice**
7. − **Armor**: base armor, +2 Shield of Faith, +1 Iron Warden shield wall, +1 cover (ranged and
   spells), +1 if the target stands higher than the attacker. **Magic Missile skips this whole step.**
8. − 1 if the target is in its own side's **Sanctuary**; − 1 if a friendly **Paladin** is within 1
   tile (the Paladin's own aura covers itself). Magic Missile does **not** skip these.
9. Minimum 1. Arcane Shield absorbs damage before HP.

**Cover:** a target standing in a forest, or directly behind a forest tile from the attacker's
point of view. For area blasts, only standing in a forest counts.

**Line of sight:** needed by ranged attacks and spells (including heals, shields and blast centres)
when the target is more than 1 tile away. Only **boulders** block it. A line has to pass within 0.4
tiles of a boulder's centre to be blocked, so shots can graze past the edge.

**Fog Cloud:** a unit inside it can't be targeted by non-melee abilities from more than 1 tile away.
This applies to both sides, and area spells aimed at a tile still hit inside it.

## 3. Commanders
| Commander | Effect | Notes from play and simulation |
|---|---|---|
| **Swift Marshal** | +1 Movement for every unit (summons too). **Charge:** melee +2 after spending 3+ movement this activation | Speed adds up over a game. Charge mostly helps the Paladin and wolves |
| **Archmage Regent** | +1 Action for every unit. +1 range on **spells**: Magic Missile, Fireball, Thorn Lash, Entangle | Doesn't extend Heal, Arcane Shield, Teleport, Sanctuary or Fog (they aren't tagged as spells) |
| **Ember Lord** | Fireball +1 damage | Burning ground stays a flat 3, unboosted. Narrow; went 1–3 in the last simulation |
| **Grand Tactician** | Flanking: another of your units within 2 tiles of the target → melee +2, ranged or spell +1. Works on every target of an area attack | Rarely matters today because there's so little melee. A Rogue would make it shine |
| **Iron Warden** | Shield wall: +1 Armor while next to another of your units (wolves count) | Stacks with Shield of Faith, cover and high ground: a big part of the slog |

## 4. Units

### Paladin — 22 HP · Armor 2 · Speed 4
| Ability | AP | Range | Effect | Cooldown | Notes |
|---|---|---|---|---|---|
| Strike | 1 | 1 | 4 damage (melee) | — | Gets Flank and Charge bonuses |
| Divine Smite | 3 | 1 | 7 radiant (melee) | 2 | The game's biggest single hit |
| Lay on Hands | 2 | 1 (or self) | Heal 8 | 3 | **2 per battle** |
| *Aura of Protection* | trait | 1 | Allies within 1, including itself, take −1 damage | | Stacks with Sanctuary |

### Wizard — 15 HP · Armor 1 · Speed 4
| Ability | AP | Range | Effect | Cooldown | Notes |
|---|---|---|---|---|---|
| Magic Missile | 1 | 6 | 3 arcane, **ignores all armor** | — | Still reduced by Sanctuary and Aura, absorbed by shields; blocked by fog; needs line of sight |
| Fireball | 3 | 2–5 | 5 fire to **everyone** in a 3×3, **allies included** | 2 | Ignites forests (burn for 2 rounds, 3 damage at round start) and melts ice into water. Ember Lord +1 |
| Arcane Shield | 2 | 4 (or self) | Absorbs the next 6 damage | 2 | Stacks if recast. Doesn't expire |
| Teleport | 3 | 6 | Move to any empty tile within line of sight | 3 | **Works while rooted**. Uses up the ability for the activation |

### Cleric — 16 HP · Armor 1 · Speed 4 *(candidate for replacement)*
| Ability | AP | Range | Effect | Cooldown | Notes |
|---|---|---|---|---|---|
| Mace | 1 | 1 | 3 (melee) | — | Almost never used |
| Heal | 2 | 3 | Heal 6 | 2 | **3 per battle** |
| Sanctuary | 3 | 3 | 3×3 zone for 2 rounds: your units inside heal 2 each round and take −1 damage | 3 | **2 per battle** |
| Shield of Faith | 2 | 3 | +2 Armor for 2 rounds | 2 | **No limit**. Most-cast ability in every simulation, and the biggest cause of 1-damage hits |

### Ranger — 14 HP · Armor 0 · Speed 5
| Ability | AP | Range | Effect | Cooldown | Notes |
|---|---|---|---|---|---|
| Shoot | 1 | 2–6 | 3 (ranged) | — | +1 range from high ground. Cover applies. Can't shoot adjacent targets |
| Volley | 3 | 2–6 | 3 to **enemies only** in a 3×3 | 2 | Best answer to clusters without friendly fire |
| Fog Cloud | 2 | 5 | 3×3 fog for 2 rounds | 3 | Shuts down ranged and spell focus. Melee ignores it |
| *Disengage* | trait | | When an enemy finishes a move next to it, it hops 1 tile away (prefers high ground) | 2 | Not while rooted. Free; costs no points |

### Druid — 16 HP · Armor 1 · Speed 4
| Ability | AP | Range | Effect | Cooldown | Notes |
|---|---|---|---|---|---|
| Thorn Lash | 1 | 5 | 3 nature (spell) | — | |
| Entangle | 2 | 4 | 3×3, enemies only: 2 damage and **Rooted**: no movement during their next activation | 2 | Rooting a unit that has already acted this round carries over to its next activation. Doesn't stop attacks or Teleport |
| Summon Wolves | 3 | self | 2 wolves on free adjacent tiles | 4 | No cap on how many wolves exist |

### Wolf (summon) — 6 HP · Armor 0 · Speed 5
| Ability | AP | Range | Effect | Notes |
|---|---|---|---|---|
| Bite | 1 | 1 | 3 (melee) | Gets Flank and Charge bonuses |

## 5. How wolves work today, and the proposal
- Each wolf is a **separate unit** with its own activation. Summoned wolves count as already
  activated, so they act from the next round.
- Wolves **don't count as troops**: when all your non-summoned units are gone you lose, whatever
  wolves remain, and the wolves vanish.
- Each wolf has its own Movement and Action, like any other unit.
- **Side effect:** wolves inflate a side's activation count. A Druid side with 2 wolves has
  7 activations to the enemy's 5, which gives it extra tempo. It gets to wait and react, and
  finish the round with back-to-back moves. It's also extra clicking.
- **Proposal: one pack activation.** Activating one wolf activates every wolf you own: each can
  move and bite, each paying its own MP and AP. That removes the tempo inflation and the busywork,
  and the pack acts together the way a pack should. I'd do it.

## 6. Why it feels slow, and where the Rogue fits
- **The slog comes from damage reduction, not healing.** Shield of Faith (+2, uncapped), shield
  wall, cover, high ground, Sanctuary and Aura all stack against base damage of 3–5. The heal caps
  already work.
- **Flanking is starved.** The Paladin and wolves are the only real melee, so Grand Tactician has
  little to work with.
- **A rough Rogue to start from:** about 14 HP, Armor 1, Speed 5.
  - Sneak Attack: +3 damage when flanking or attacking from Hidden.
  - Vanish: Hidden (can't be targeted from more than 1 tile away) until it attacks.
  - Tumble: move through enemy-occupied tiles.

  "Hidden" works in two-player mode and against the AI without hiding anything on screen.
- **Cheap fixes that work either way:** Shield of Faith → +1 (or remove it with the Cleric),
  and cap total bonus Armor at +2.
