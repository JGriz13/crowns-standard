# Balance & Strategy Review

_Last updated 17 Dec 2026 · 10-match simulation, before and after the cooldown / healing-limit pass._

## How this is tested
`tools/simulate.gd` plays AI-vs-AI matches headlessly. There is one match for every pairing of the
five Commanders (10 matches), and each Commander plays twice on each side. Both sides use the same
greedy AI: each activation it scores every ready unit's options (where to move × which ability ×
which target) and plays the best one.

**Caveats:** the AI only looks one activation ahead and never uses Teleport. It also focuses fire
on high-value casters (Wizard, Cleric) and cheap kills (wolves), so fragile units probably die a
bit sooner here than against a careful human. Treat the numbers as strong hints, not verdicts.

Re-run it with:
```
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tools/simulate.gd -- <output folder>
```

## What changed in this pass
| Area | Before | After |
|---|---|---|
| **Cooldown rule** | Only some abilities had cooldowns | Every non-basic ability has a cooldown of at least 2 rounds: it **can't be used on the unit's next activation**. Basic attacks (Strike, Mace, Bite, Shoot, Magic Missile, Thorn Lash) are exempt |
| **Healing limits** | Unlimited | Heal **3 per battle**, Lay on Hands **2**, Sanctuary **2** (plus the cooldown rule) |
| **Disengage** | Once every round | After disengaging, the Ranger **can't disengage next round** |
| Command Points | 12 MP / 8 AP | 10 MP / 9 AP |
| Ranger | Shoot 4 damage | Shoot **3** damage |
| Wizard | 12 HP; Missile 2 AP; Fireball 4 AP | **15 HP**; Missile **1 AP**; Fireball **3 AP** |
| Druid | 14 HP; Lash range 3; Entangle no damage; Summon 4 AP | **16 HP**; Lash range **5**; Entangle **2 damage**; Summon **3 AP** |
| Swift Marshal | +4 MP | **+1 speed for every unit**, +2 MP |
| Ember Lord | Fire +2 | Fire **+1** |
| Grand Tactician | Flanking melee +2 | Flanking melee +2, **ranged attacks and spells +1** |

## Results: before vs after (10 matches each)
| | Before | After |
|---|---|---|
| Draws (hit the 30-round cap) | 2 | **0** |
| Average game length | 23 rounds (12–31) | **18 rounds (13–23)** |
| Wins by side (Azure / Crimson) | 5 / 3 | **5 / 5** |
| Typical survivors | Ranger + Paladin + Cleric, almost every game | More varied: Wizards and wolves survive some games; often a lone wounded Paladin |
| Avg unspent per side per round | MP 5.1, AP 2.8 | MP 3.4, **AP 4.3** |

The cooldown rule and healing limits did what you wanted. Stalemates are gone, games are about
20% shorter, and fights end with wounded survivors instead of full-health ones.

Note the last row: **Action Points are now the resource going unspent.** With more abilities on
cooldown, armies often have points but nothing worth spending them on.

## Unit power ranking (after)
| Rank | Unit | Damage (before → after) | Kills | Output per AP | Deaths (of 20) | Median death round | Verdict |
|---|---|---|---|---|---|---|---|
| 1 | **Paladin** | 1237 → 806 | 44 | 2.1 | 10 | 17 | **Strongest.** The last unit standing in most games |
| 2 | **Wizard** | 382 → **620** | 27 | **2.4** | 18 | 8 | Now a real threat; still fragile |
| 3 | **Ranger** | 1318 → 762 | 47 | 2.0 | 14 | 10 | Brought in line; still great |
| 4 | **Cleric** | heals 966 → 308 | – | 0.8 | 15 | 12 | Support, no longer a stalemate engine |
| 5 | **Druid** | 43 → **241** | 17 | 1.0 | 20 | 7 | Contributes now; still dies early |
| – | Wolves | 240 → 131 | 10 | 2.0 | 69 summoned | 5 | Fodder, as intended |

### Paladin: now the unit to beat
22 HP, Armor 2, an aura, Divine Smite (8 damage) and two Lay on Hands. With healing capped,
whoever has the most raw durability wins the end-game, and that's the Paladin. The winning side
kept its Paladin in **all 10 matches**.
*Strategy:* lead with it, Smite casters, and save Lay on Hands for the end-game.
*Possible next fix:* Divine Smite 8 → 7, or Paladin HP 22 → 20.

### Wizard: fixed in damage, still glass
Its damage rose 60% and it got the most output per point of any unit. Cheap Magic Missile gives
it something useful to do every round, and Fireball is cast about twice as often as before. But it
still died in 18 of 20 games, usually by round 8.
*Strategy:* Magic Missile every round, Fireball when 2+ enemies cluster, and Arcane Shield yourself
once enemy Rangers are in range. A human using Teleport to escape will keep it alive much longer.
*Possible next fix:* Armor 0 → 1, or let Arcane Shield self-cast for 1 AP.

### Ranger: balanced
Shoot at 3 damage still makes it the second-most lethal unit, but no longer by a mile. With
disengage on cooldown it gets caught: it now dies in 14 of 20 games, up from 11.
*Strategy:* bait an enemy into triggering Disengage, then press while it recovers. Volley (3 AP)
became its main AP sink.

### Cleric: healthy support
It heals 3 times, then leans on Shield of Faith (its most-used ability) and Sanctuary.
*Strategy:* save heals for units about to die, not for topping off. Its Mace is still almost
never worth it.
*Possible next fix:* give it a reason to attack, e.g. Mace 3 → 4 damage or a Sacred Flame ranged cantrip.

### Druid: much better, still the weakest troop
Its damage is up five-fold, and Entangle now does damage (it's the Druid's most-used ability).
It still dies first, at a median of round 7: 16 HP, no armor, and a Thorn Lash range that keeps it
near the front.
*Possible next fix:* Armor 0 → 1, or Barkskin (a self +2 armor buff) in place of one ability.

## Commanders (after)
| Commander | Before (W-L-D) | After (W-L-D) | Read |
|---|---|---|---|
| **Iron Warden** | 2-0-2 | **4-0-0** | **Now too strong.** Damage numbers came down, so +1 Armor on everything matters more |
| Ember Lord | 1-3-0 | 3-1-0 | Strong: Fireball is cast more now and benefits every time |
| Swift Marshal | 1-3-0 | 1-3-0 | Still weak; speed rarely decides fights |
| Archmage Regent | 3-0-1 | 1-3-0 | Fell off: AP is no longer the scarce resource |
| Grand Tactician | 1-2-1 | 1-3-0 | Weak; flanking still rarely triggers |

*Suggested next fixes:*
- Iron Warden → +1 Armor **only while next to an ally**, or +3 max HP instead.
- Archmage Regent → **−1 to all cooldowns** (fits the new rule better than +AP).
- Swift Marshal → also lets each unit **move after using its ability**, even if it moved before.
- Grand Tactician → flanking only needs the target to be **within 2** of another ally.

## Pacing
Games now run 13–23 rounds. To tighten further:
- Rebalance points to what armies use: **MP 10 → 11, AP 9 → 8**.
- Deploy 1–2 columns closer to the centre.

## Recommended next step
1. Tone down the **Paladin** and the **Iron Warden**.
2. Give the **Wizard** and **Druid** 1 armor.
3. Re-run the 10 matches and look for a Commander table where nobody goes 4-0 or 0-4.
