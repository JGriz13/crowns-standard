# Balance & Strategy Review — simulation round 1

_17 Dec 2026 · build `aa33f09` + simulator · rules as in `scripts/data/catalog.gd`_

## How this was tested
`tools/simulate.gd` plays AI-vs-AI matches headlessly. Both sides use the same greedy AI: each
activation it scores every ready unit's options (where to move × which ability × which target) and
plays the best one. It values damage, kills, heals, shields, roots and summons, and keeps fragile
units at range.

**Caveats:** this AI is short-sighted. It only looks one activation ahead. It never uses Teleport,
doesn't deliberately protect its Wizard, and likes picking off wolves because they're cheap kills.
Treat these results as strong hints, not verdicts.

Matches 1–3 are the three you asked for. I also replayed each with sides swapped (4–6), because the
map is a mirror and the AI is identical, so the only differences are the Commanders and who moves first.

## Results
| # | Azure | Crimson | Winner | Rounds | Survivors |
|---|---|---|---|---|---|
| 1 | Swift Marshal | Ember Lord | **Crimson (Ember)** | 15 | Ranger, Paladin, Cleric (all full HP) |
| 2 | Grand Tactician | Iron Warden | **Draw** (30-round cap) | 30 | Both: Paladin + Cleric (+ Azure Ranger) |
| 3 | Archmage Regent | Swift Marshal | **Crimson (Marshal)** | 22 | Ranger, Paladin, Cleric, Wolf |
| 4 | Ember Lord | Swift Marshal | **Azure (Ember)** | 12 | Ranger, Wizard (3 HP), Paladin, Cleric |
| 5 | Iron Warden | Grand Tactician | **Azure (Warden)** | 30 | Ranger, Paladin, Cleric |
| 6 | Swift Marshal | Archmage Regent | **Crimson (Archmage)** | 22 | Ranger, Paladin, Cleric |

## How it feels: the five big findings

1. **The same three units win every game.** Every match ended with some mix of **Ranger, Paladin and
   Cleric** alive. Wizards died in 11 of 12 deployments, usually in rounds 4–6. Druids died in all
   12, by round 11. Right now the army is really a 3-unit army plus two liabilities.
2. **Healing creates stalemates.** Match 2 drew at the round cap and match 5 was decided in round 30.
   When two Paladin + Cleric cores face each other, healing and armor outpace damage. The Clerics
   healed 543 HP across six games, roughly 70% of all the damage the Paladins dealt.
3. **Action Points are the real constraint; Movement Points are not.** On average a side ended
   each round with **3–10 MP unspent** but only **1–4 AP unspent**. That's why the **Swift Marshal**
   (+4 MP) lost 3 of its 4 games: it adds more of something armies already have spare.
4. **The Ember Lord is strong.** It won both its games, including the fastest game (12 rounds).
   +2 fire damage turns Fireball from 5 to 7 damage in a 3×3 area. That's the biggest swing any
   Commander bonus gives.
5. **Games are long.** 12–30 rounds, and on a 24×18 map the first real casualties arrive around
   round 4. Wolves are often the only thing dying in rounds 2–4.

There's **no clear first-mover advantage** yet: Crimson, which moves second in round 1, won 3 of
the 5 decisive games. Too few games to tell.

## Unit by unit

Totals across all six matches, both sides combined (12 deployments of each class).

| Unit | Damage | Healing | Kills | AP spent | Output per AP | Deaths (of 12) | Verdict |
|---|---|---|---|---|---|---|---|
| Ranger | **765** | – | **32** | 302 | **2.5** | 6, late (rounds 8–30) | **Overtuned** |
| Paladin | 674 | 253 | 29 | 396 | 2.3 | 5, very late (rounds 12–22) | Strong |
| Cleric | – | **543** | 1 | 427 | 1.3 | 5, late | Strong (too much sustain) |
| Wizard | 259 | – | 9 | 132 | 2.0 | **11**, early (rounds 4–9) | **Too fragile** |
| Wolves | 122 | – | 13 | 73 | 1.8 | 49 summoned, nearly all died | Good fodder |
| Druid | 21 | – | 4 | 146 | **0.1** | **12**, rounds 4–11 | **Underpowered** |

### Ranger: the best unit in the game
- **Shoot** does 4 damage for **1 AP** at range 2–6 (7 from high ground). That's the best damage per
  point in the game by a wide margin. Magic Missile, by comparison, does 3 for 2 AP.
- **Disengage** lets it escape anything that walks up to it, so it almost never gets caught.
- *Strategy:* put it on high ground behind forest, Shoot every activation, and save Volley for
  clustered enemies. Fog Cloud is rarely worth its points.
- *Suggested fix:* Shoot **4 → 3 damage**, or keep 4 damage and raise the cost to **2 AP**.

### Paladin: the anchor
- High HP (22), Armor 2, and its aura protects neighbours. **Divine Smite** (8 damage) won most
  melee trades. Lay on Hands makes it hard to kill.
- *Strategy:* walk it straight at their backline. It's the unit that actually finishes enemies off.
- *Suggested fix:* fine for now. If games stay long, give Smite a **3-round cooldown** instead of 2.

### Cleric: the stalemate engine
- **Heal** (6 HP for 2 AP), **Shield of Faith** (+2 Armor) and **Sanctuary** keep the frontline
  standing almost indefinitely. Its Mace was used once in six games.
- *Strategy:* keep it 2 tiles behind the Paladin and heal whoever is under focus.
- *Suggested fix:* Heal **6 → 4**, or give it a **2-round cooldown**. Consider a rule that units
  can't be healed more than once per round.

### Wizard: big potential, can't survive to use it
- When it got to act, it did the most damage per activation of any unit (3.9). Fireball against a
  cluster is the strongest single play in the game, and it scales with the Ember Lord. But at 12 HP
  and Armor 0, a Ranger plus a Thorn Lash kills it in one round.
- **Magic Missile is weak.** 3 damage for 2 AP; its armor-piercing rarely matters against Armor 0–2.
- *Strategy:* keep it behind the Paladin and out of Ranger range until there's a Fireball target,
  and Arcane Shield yourself if threatened. Teleport is the escape tool (the AI doesn't use it).
- *Suggested fix:* HP **12 → 15**, Magic Missile cost **2 → 1**, Fireball cost **4 → 3**.

### Druid: underpowered, except for its wolves
- Its own damage is negligible: 21 total in six games. **Thorn Lash** has short range (3) and
  **Entangle** deals no damage, so the Druid has to walk into danger to contribute.
- **Summon Wolves is its whole value.** The wolves did 122 damage and 13 kills, and soaked hits
  meant for real troops.
- *Strategy:* summon wolves turn 1, send them forward as a screen, then Entangle enemy melee units
  before they activate.
- *Suggested fix:* HP **14 → 16**, Thorn Lash range **3 → 5**, Entangle also deals **2 damage**,
  Summon Wolves cost **4 → 3**.

### Wolves (summons): working as intended
- Cheap, fast, fragile. They take the early hits and sometimes snipe kills. Good as is. If they feel
  too disposable, try **6 → 8 HP**.

## Commanders
| Commander | Record | Read |
|---|---|---|
| Ember Lord | 2–0 | **Strongest.** +2 to Fireball's whole blast is a huge swing |
| Iron Warden | 1–0–1 | Solid; +1 Armor everywhere stacks with healing into long games |
| Archmage Regent | 1–1 | +3 AP is valuable because AP is the scarce resource |
| Grand Tactician | 0–1–1 | Flanking rarely triggers: only melee units benefit |
| Swift Marshal | 1–3 | **Weakest.** Extra MP mostly goes unspent |

*Suggested fixes:*
- Swift Marshal → **+1 speed to every unit** and +2 MP.
- Grand Tactician → flanking also applies to **ranged attacks** (+1).
- Ember Lord → **+1** fire damage instead of +2.

## Pacing suggestions
- **Shorten the approach:** deploy 2 columns further forward, or give every unit +1 speed.
- **Break stalemates:** add objectives (control points or a banner to hold), or a "sudden death"
  rule after round 20 where healing is halved.
- **Point pools:** MP 12 → 10 and AP 8 → 9 matches what armies actually use.

## Recommended next step
Make the class fixes above: Ranger down; Wizard and Druid up; Cleric healing down. Then re-run
`tools/simulate.gd` and look for **five different survivor mixes** instead of one.
