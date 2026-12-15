# Monster's Gambit – Game Design Spec

> Source of truth for game rules. Every requirement in `docs/backlog.json` points back to a section here (`§` numbers).
> All numbers marked **[T]** are tunable and must live in data/config files (see §12), never hard-coded.

---

## §1 Overview

Single-player roguelike deck-builder played with a standard 52-card deck (+ Jokers for the final boss) and six-sided dice.

- **Dice are luck, cards are control, Monsters are the puzzle.** The player rolls, then plays cards to bend the result.
- The player fights through **3 Acts**, each a branching map of encounters ending in a boss.
- Win: defeat the Act 3 boss (the Joker). Lose: health reaches 0.
- Each run is seeded and reproducible (§12.2).

---

## §2 Cards

### §2.1 Card model
- `rank`: 2–10, J, Q, K, A. `suit`: ♠ ♣ ♥ ♦. Optional `upgraded` flag / `rankBonus`.
- Jokers exist only as the final boss (§9.4), never in the player deck.

### §2.2 Card values

| Rank | Numeric value | Monster points | Monster damage [T] |
|---|---:|---:|---:|
| 2–5 | face value | 1 | 1 |
| 6–9 | face value | 1 | 2 |
| 10 | 10 | 1 | 3 |
| J, Q, K | 10 | 2 | 3 |
| A | 11 | 3 | 4 |

### §2.3 Playing a card (player deck)
Each card in hand is played **once**, in **one** of two modes:

1. **Fix** – set one rolled die to the card's rank.
   - Allowed only for ranks 2–6 (valid die faces).
   - **Ace = wild:** set one die to any face 1–6.
   - Ranks 7+ cannot Fix.
2. **Suit power** (any rank):

| Suit | Power | Effect [T] |
|---|---|---|
| ♠ Spades | Sharpen | Reroll one die. If rank ≥ 7: may instead nudge one die ±1 (clamped 1–6). |
| ♣ Clubs | Guard | Gain Block = floor(rank value / 2). |
| ♥ Hearts | Mend | Heal 1 + floor(rank value / 4). |
| ♦ Diamonds | Loot | Gain Gold = rank value. |

- Face cards and Aces use their numeric value (10 / 11) for suit-power formulas.
- Suit powers may be used at any time during the Action step (§3), including between catch attempts.

### §2.4 Starting deck
`2♠ 3♥ 4♣ 5♦ 6♠` [T]

---

## §3 Combat turn structure

A combat turn runs these steps in order (implement as an explicit state machine):

1. **Intents** – each Monster in the lineup shows how much damage it will deal this turn (§4.3).
2. **Draw** – draw up to hand size **3** [T]. If the draw pile is empty, shuffle the discard pile into it.
3. **Action** – the player has **3 catch attempts** [T] (**2 in Act 1**, KAN-033). For each attempt:
   1. Select a target Monster in the lineup.
   2. Choose **1 die or 2 dice**.
   3. Roll.
   4. Optionally play any number of cards from hand to modify the dice (Fix, ♠ Sharpen). The UI must preview the resulting total and whether it will succeed.
   5. Confirm → resolve (§3.1).
   - Unused attempts are lost at end of turn. The player may end the Action step early.
4. **Enemy response** – every Monster still in the lineup deals its intent damage. Block absorbs damage first. Then trait effects at end of turn resolve (§4.4).
5. **Cleanup** – discard the hand (played and unplayed). Block resets to 0. Refill the lineup from the encounter deck up to the lineup size.
6. **Encounter check** – if the lineup and encounter deck are both empty, the encounter is won (§5.2). If health ≤ 0, the run ends in defeat (§11).

### §3.1 Catch resolution
A catch succeeds if **any** of these is true:
- **Exact match:** the dice total equals the Monster's numeric value (J/Q/K = 10). With one die, the total is that die.
- **Critical (1 die):** the die shows 6 [T].
- **Critical (2 dice):** the dice show doubles.

**Ace rule:** Aces can only be caught with a Critical. An exact total of 11 does not count.

On success: the Monster is moved to the Trophy Collection (unless a trait says otherwise, e.g. Armored §4.4). On failure: nothing happens.

### §3.2 Reference odds (single attempt, no cards)

| Target | 1 die | 2 dice |
|---|---|---|
| 2 | 33% | 17% |
| 3 | 33% | 22% |
| 5 | 33% | 28% |
| 6 | 17% | 28% |
| 7 | 17% | 33% |
| 8 | 17% | 28% |
| 10 / face card | 17% | 22% |
| Ace | 17% | 17% |

The automated test suite must verify these odds by exhaustive enumeration.

---

## §4 Monsters

### §4.1 Lineup
- Lineup size by Act: **4 / 4 / 5** [T] (Act 1 raised from 3 by KAN-033; the fixed first fight keeps a lineup of 3).
- Each encounter has its own **encounter deck** of Monster cards (§5.1). Caught Monsters never return to the deck (except through Regenerate, §4.4).

### §4.2 Health and catching
- A normal Monster takes 1 successful catch. Bosses and Armored Monsters take more (§4.4, §9).

### §4.3 Intents and damage
- Damage comes from the §2.2 table, plus trait modifiers.
- Intents are shown before the player acts and must match the damage dealt in step 4.

### §4.4 Traits (from the Monster card's suit)

| Suit | Trait | Rule |
|---|---|---|
| ♠ | Fierce | +1 damage. |
| ♣ | Armored | Needs 2 successful catches. The first one removes the armor (show this visually). |
| ♥ | Regenerate | At the end of the Enemy response, if it is still in the lineup, the most recently caught Monster from **this encounter** leaves the Trophy Collection and goes to the bottom of the encounter deck. |
| ♦ | Treasure | When caught: +Gold equal to its numeric value [T]. |

- Traits may be disabled per Act through config (e.g. Act 1 has only Fierce and Treasure) [T].

### §4.5 Monster points and gold
- Each caught Monster gives points from §2.2 (Trophy Collection = run score).
- At the end of each won encounter: **gold += points earned in that encounter × 2** [T].

---

## §5 Encounters

### §5.1 Encounter definitions
Encounters are data-driven: `{ id, act, type, monsters: [cards], lineupSize?, rules? }`.

| Act | Normal deck size [T] | Elite deck size [T] | Monster rank pool [T] |
|---|---|---|---|
| 1 – The Wilderness | 7 (was 5, KAN-033) | 6 | 2–8 |
| 2 – The Cursed Forest | 6 | 7 | 4–10, J |
| 3 – The Monster Realm | 7 | 8 | 6–10, J, Q, K, A |

### §5.2 Victory and rewards
| Type | Rewards [T] |
|---|---|
| Normal | Point gold (§4.5) + choose 1 of 3 cards (§6.1) |
| Elite | Point gold + 15 gold + choose 1 of 3 cards + 1 Relic |
| Boss | Point gold + 30 gold + choose 1 of 3 cards (rare pool) + 1 Relic + heal to full when moving to the next Act |

### §5.3 Elite encounters
- An Elite deck contains one **Elite Monster**: a face card with **two** traits (its own suit plus one more from config), and normal Monsters as escorts.

---

## §6 Run economy

### §6.1 Card reward (draft)
- After a won encounter, offer 3 random cards from the Act's reward pool. The player takes 1 or skips.
- Reward pool rank weights per Act [T].

### §6.2 Gold
- The **only** currency. Comes from ♦ Loot, Treasure Monsters, point conversion, Elite and boss rewards, and Treasure nodes. Carries over within a run and resets on a new run.

### §6.3 Shop node [T prices]
| Item | Base price |
|---|---:|
| Card (3 shown) | 20–50 by rank |
| Relic (2 shown) | 75–150 |
| Heal 10 | 25 |
| Remove a card from your deck | 50, +25 each time it is used in the run |
| Upgrade a card | 40 |

### §6.4 Rest node
Choose one: **heal 30% of max health** [T], **upgrade a card**, or **train a companion** (§13.5).

### §6.5 Treasure node
Gives one random reward: a Relic, 30–60 gold, or a rare card [T weights].

### §6.6 Card upgrades
Choose one when upgrading:
- **+1 rank** (10 → J → Q → K → A is allowed; an Ace cannot go higher).
- **Change suit**.

An upgraded card keeps its identity (it is the same card object) and is marked as upgraded.

---

## §7 Health and block
- Max health **30** [T]. Healing cannot exceed max health unless a Relic says otherwise.
- Block absorbs damage and resets at Cleanup.

---

## §8 Map
- Each Act is a branching map of **7 rows** [T] plus a final boss node.
- Each row has 2–4 nodes. Each node connects to 1–2 nodes in the next row. There are no dead ends.
- Node type weights per Act [T]. Act 1 has no Elites. Each Act has at least one Rest and one Shop.
- Row 1 is always a Normal encounter. The row before the boss is always a Rest.
- The map is generated from the run seed.

---

## §9 Bosses

Bosses are data-driven Monsters with **catch health** (number of successful catches needed) and **rule hooks**.

### §9.1 Shared rules
- A boss sits in the lineup with minions. The boss's damage is shown as an intent like any other Monster.
- The encounter is won when the boss is caught. Remaining minions are discarded.

### §9.2 Act 1 – The King of Beasts (K♠)
- Catch health 3. Caught only by an exact total of 10 or a Critical.
- At the start of each turn, adds a 2-rank minion to the lineup if there is room.

### §9.3 Act 2 – The Witch Queen (Q♥)
- Catch health 3.
- At the start of each turn, curses one random card in the player's draw pile. A cursed card cannot be played until the encounter ends.

### §9.4 Act 3 – The Joker
- Catch health 4. Caught only with a Critical.
- At the start of each turn, a random **Rule break** from a configurable list is active and shown to the player:
  - Doubles do not count as a Critical this turn.
  - One-die Criticals need a 6 rolled twice in a row (two separate rolls).
  - Monster traits are swapped (♠↔♣, ♥↔♦).
  - Hand size −1.
  - All Monster damage +1.
  - **Gift:** exact matches may be off by ±1.

---

## §10 Relics
- Relics are passive effects that hook into game events (onRoll, onCatch, onDamage, onEncounterEnd, …).
- Duplicates are not allowed by default [T `relics.allowDuplicates`].

| Relic | Effect |
|---|---|
| Loaded Die | Once per encounter, set one die to 6. |
| Lucky Coin | With one die, a 5 also counts as a Critical. |
| Whetstone | ♠ nudges can move a die ±2. |
| Trophy Case | +1 gold per Monster point at the end of each encounter. |
| Iron Hide | +10 max health. |
| Deep Pockets | Hand size +1. |
| Steady Hand | +1 catch attempt per turn. |
| Thick Shell | Start each turn with 2 Block. |

---

## §11 Run lifecycle

### §11.1 New run
Health = max (30). Gold = 0. Starting deck (§2.4). No Relics. Empty Trophy Collection. Act 1. New map from a new seed.

### §11.2 Victory summary
Total Monster points, Monsters caught, total gold earned, cards acquired, Relics collected, bosses defeated, encounters completed, seed.

### §11.3 Defeat summary
Total Monster points, Monsters caught, highest Act reached, encounters completed, cards acquired, Relics collected, seed.

---

## §12 Technical requirements

### §12.1 Architecture
- **Game rules live in a pure core module** with no UI, rendering, or engine imports. The UI only reads state and sends actions to the core.
- The core is deterministic: `(state, action, rng) → new state + events`.

### §12.2 Randomness
- All randomness (dice, shuffles, map, rewards) goes through one seeded RNG. The same seed and the same actions must give the same run.

### §12.3 Config
- Every number marked [T] lives in data files (e.g. `data/balance.json`, `data/encounters.json`, `data/relics.json`, `data/bosses.json`, `data/companions.json`).
- Changing balance must not require changing code.

### §12.4 Testing
- Unit tests for every rule in §2–§10.
- A headless simulator that plays N seeded runs with a simple bot and reports win rate, average damage per fight, and turns per fight.

### §12.5 Balance targets (for tuning, not hard rules)
- Act 1 normal fight: about 4–5 turns, about 5–8 damage taken.
- Act 1 boss: about 10–15 damage taken.
- Simple bot win rate: 10–20%. Strong bot: about 50%.

## §13 Companions (from P-01)

Caught Monsters can join the player as **companions**. Each one gives a passive ability set by its suit, with a strength set by its rank band. Companions carry their Monster family name (♠ Prowler, ♣ Shellback, ♥ Bloomslime, ♦ Gemling).

### §13.1 Team
- Up to **2** companions [T `companions.slots`]. They last for the whole run.
- When the team is full, keeping a new one means choosing a companion to **release** (it leaves for good).
- The same suit, or even the same card, may appear twice; their abilities stack.

### §13.2 The keep offer
- After every won encounter except the final boss, the reward screen also offers to keep **one** of the Monsters caught in that fight. Keeping is optional.
- Up to **3** are offered [T `companions.offer_count`]. Bosses are never offered. Elite Monsters and boss minions are.
- Which ones: the highest-ranked caught Monster of each suit, then highest rank first, ties in catch order. No randomness, so offers never change the run's dice (§12.2).
- Only the card counts: traits (Armored, Fierce, the Elite's second trait…) do not carry over.

### §13.3 Abilities [T]

| Suit | Companion | Ability | 2–6 | 7–10 | J–A |
|---|---|---|---|---|---|
| ♠ | Prowler | Nudge one rolled die ±1 for free (no card). | once per encounter | twice per encounter | 3 times per encounter |
| ♣ | Shellback | Gain Block whenever you catch a ♣ Monster. | +1 | +2 | +3 |
| ♥ | Bloomslime | Heal 1 when a catch attempt misses. | twice per encounter | once per turn | twice per turn |
| ♦ | Gemling | Gain gold for every exact-match catch (§3.1). | +2 | +3 | +4 |

- "Catch" means the Monster is caught (moved to the Trophy Collection), not a hit on armor or boss health.
- The Prowler nudge follows the dice rules of a ♠ nudge (clamped 1–6, the die must change) but always moves ±1: Whetstone does not affect it.
- Companions stack with relics; neither changes the other.

### §13.4 Saves and summaries
- Keeping, releasing, the Prowler nudge and Rest training are logged actions (KAN-034), so Save and Continue replay them.
- The victory and defeat summaries list the companions at the end of the run, with the rank each was caught at.

### §13.5 Bonds: companions level up (from P-02)
A companion levels up by going **up one rank**, the same step as a card upgrade (§6.6). Its ability follows its new rank (§13.3), so crossing 6→7 or 10→J makes it **evolve** into the next band.
- **XP:** after every won encounter, each companion already on the team gains XP: **1** for a normal fight, **2** for an Elite or boss [T]. A Monster kept from that same fight starts at 0.
- **Level up:** at **3 XP** [T] the companion gains +1 rank and its XP goes back to 0. Ace is the top rank; an Ace companion stops gaining XP.
- **Train at a Rest (§6.4):** a third choice next to Heal and Upgrade: +1 rank to one companion that isn't an Ace yet. XP is kept.
- **Releasing** a companion loses all its progress.
- Leveling uses no randomness.

---

*Not part of the rules:* ideas and proposals that are not yet rules are kept in `docs/DESIGN_LOG.md`. They take effect only once written into this spec.
