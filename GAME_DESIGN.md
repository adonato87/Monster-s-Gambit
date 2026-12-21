# Cavaldo – Game Design Spec

> Formerly *Monster's Gambit* (renamed in KAN-115). *Cavaldo* blends Italian *cavallo* (the Knight of an Italian deck) and *dado* (die): the Knight's Die.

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
   - **Shift** (KAN-085) [T `card_play.shift_enabled`]: instead of Fix, a 2–6 card may move one die **up or down by its rank** (a 3 turns a 2 into a 5, or a 5 into a 2). The die must stay 1–6 (no clamping). Aces cannot shift.
   - **Sure-catch help:** when a single card play would turn the current roll into a catch, that card glows and offers it as a one-click "CATCH" option.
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
   1. Select a target Monster in the lineup (it gets a gold outline, KAN-090).
   2. Choose **1 die or 2 dice**.
   3. Roll.
   4. Optionally play any number of cards from hand to modify the dice (Fix, ♠ Sharpen). The UI must preview the resulting total and whether it will succeed.
   5. Confirm → resolve (§3.1).
   - Unused attempts are lost at end of turn. The player may end the Action step early.
   - Every Monster caught goes into the Trophy row; a full row pays its hand at once (§15).
4. **Enemy response** – every Monster still in the lineup deals its intent damage. Block absorbs damage first. Then trait effects at end of turn resolve (§4.4).
5. **Cleanup** – discard the hand (played and unplayed). Block resets to 0. Refill the lineup from the encounter deck up to the lineup size. (If the player catches the whole lineup while Monsters still wait, the board says how many arrive next turn and End Turn glows, KAN-113.)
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
- Lineup size by Act: **4 / 5 / 6** [T] (Act 1 raised from 3 by KAN-033; Acts 2 and 3 raised by one each by KAN-083 so each Act is a clear step up; the fixed first fight keeps a lineup of 3). Lineups of 6 or more show smaller cards.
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
| ♥ | Regenerate | At the end of the Enemy response, if it is still in the lineup, the most recently caught Monster from **this encounter** leaves the Trophy Collection and goes to the bottom of the encounter deck. At most [T `traits.regenerate_per_turn`] (1) Monster returns per turn, however many ♥ are in the lineup (KAN-107 playtest: three ♥ in an Act 2 Elite undid every catch). |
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
| 2 – The Cursed Forest | 6 | 7 | 4–10, J (10 and J at quarter weight, KAN-087) |
| 3 – The Monster Realm | 8 (was 7, KAN-085) | 8 | 6–10, J, Q, K, A |

- Within an Act, the stage ladder (§5.4) changes which ranks a deck gets, row by row.

### §5.4 Stage ladder (KAN-082) [T `acts[i].stages`]
The run climbs in five steps. With two dice, a **7** is the easiest catch (33%, §3.2), so early fights hand you 7s to hunt, and they get scarcer as the run goes on. Map rows are counted from 1; the boss's minions use row 8.

| Step | Where | Every fight deck gets | The rest of the deck |
|---|---|---|---|
| 1. Warm-up | Act 1, rows 1–3 | two 7s and two 6/8s, and **3 catch attempts** | from 6–8 only |
| 2. Step up | Act 1, rows 4–7 and the King's minions | one 7 and one 6 or 8 | the Act 1 pool (2–8) |
| 3. Step up | Act 2, rows 1–3 / rows 4–7 and minions | one 7 / nothing extra | the Act 2 pool |
| 4. Landing | Act 3, rows 1–4 | **4 catch attempts** and a lineup one smaller (5) | the Act 3 pool, 7s at half weight |
| 5. Hard | Act 3, rows 5–7 and the Joker | nothing extra | the Act 3 pool, 7s at half weight |

- Guaranteed Monsters are shuffled into the deck with the others. Elites (§5.3) add their Elite card on top of this. Cards stay unique within a deck.
- The hand-made first fight (row 1) follows the warm-up: 7♣ 6♥ 3♦ 8♠ 7♥ with 3 catch attempts (KAN-084, owner playtest: early fights full of low cards were too hard for a 2-dice player).
- The Act 3 landing zone (KAN-091, owner request: "make me finish runs") gives a breather on entering the hardest Act; about 1 run in 3 wins (simple bot), up from 1 in 10.
- A stage may also set `catch_attempts` for its fights and `lineup_delta` (added to the Act's lineup, so Challenge levels still apply).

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
- The **only** run currency. Comes from ♦ Loot, Treasure Monsters, point conversion, Trophy hands (§15), Elite and boss rewards, and Treasure nodes. Carries over within a run and resets on a new run.

### §6.3 Shop node [T prices]
| Item | Base price |
|---|---:|
| Card (3 shown) | 20–50 by rank |
| Relic (2 shown) | 75–150 |
| Heal 10 | 25 |
| Remove a card from your deck | 50, +25 each time it is used in the run |
| Upgrade a card | 40 |

### §6.4 Rest node
Choose one: **heal 30% of max health** [T], **upgrade a card**, or **train a companion** (§13.5; an Ace gains a star instead, §13.7).

### §6.5 Treasure node
Gives one random reward: a Relic, 30–60 gold, or a rare card [T weights].

### §6.6 Card upgrades
Choose one when upgrading:
- **+1 rank** (10 → J → Q → K → A is allowed; an Ace cannot go higher).
- **Change suit**.

An upgraded card keeps its identity (it is the same card object) and is marked as upgraded.

---

## §7 Health and block
- Max health **44** [T] (30 until KAN-106: weaker relics were offset with health so the strong bot stays at 75–85% wins). Healing cannot exceed max health unless a Relic says otherwise.
- Block absorbs damage and resets at Cleanup.

---

## §8 Map
- Each Act is a branching map of **7 rows** [T] plus a final boss node.
- Each row has 2–4 nodes. Each node connects to 1–2 nodes in the next row. There are no dead ends.
- Node type weights per Act [T]. Act 1 has no Elites. Each Act has at least one Rest and one Shop.
- Row 1 is always a Normal encounter. The row before the boss is always a Rest.
- No path has two Rests in a row, or two Shops in a row (KAN-086) [T `map.no_repeat_types`]. So the row before the Rest row never holds a Rest.
- The map is generated from the run seed.

---

## §9 Bosses

Bosses are data-driven Monsters with **catch health** (number of successful catches needed) and **rule hooks**.

### §9.1 Shared rules
- **One on one (KAN-087):** a boss fights alone: no minions, and the King no longer summons [T `minions`, `rules`].
- **Strikes back (KAN-087):** every catch attempt at the boss, miss or hit, costs health [T `strike`]: King 4, Witch Queen 5, Joker 4 **+2 every turn after the first** (4, 6, 8 …) [T `strike_growth`, KAN-107]; Block absorbs it. The attempt that catches the boss for good is not punished. A strike can end the run.
- A boss sits in the lineup with minions. The boss's damage is shown as an intent like any other Monster.
- The encounter is won when the boss is caught. Remaining minions are discarded.

### §9.2 Act 1 – The King of Beasts (K♠)
- Catch health 3. Caught only by an exact total of 10 or a Critical.
- (Summoning 2-rank minions is off since KAN-087; the rule stays available in data.)

### §9.3 Act 2 – The Witch Queen (Q♥)
- Catch health 5 (KAN-107; was 3), strike 5.
- At the start of each turn, curses one random card in the player's draw pile. A cursed card cannot be played until the encounter ends. In the hand it shows a skull overlay, a purple **CURSED** tag and a tooltip saying why (KAN-109); a card of a sealed suit shows a red X and a **SEALED** tag.

### §9.4 Act 3 – The Joker
- Catch health 5 (KAN-107; was 4). Caught only with a Critical. Escalating strike: 4, then +2 each turn.
- Seals **two** things (§9.5): the best card and a relic, or the two best cards when the player has no in-fight relic [T `seal_set`, `seal_fallback`].
- At the start of each turn, a random **Rule break** from a configurable list is active and shown to the player:
  - Doubles do not count as a Critical this turn.
  - One-die Criticals need a 6 rolled twice in a row (two separate rolls).
  - Monster traits are swapped (♠↔♣, ♥↔♦).
  - Hand size −1.
  - All Monster damage +1.
  - **Gift:** exact matches may be off by ±1.

### §9.5 Boss seal (KAN-099)
At the start of every boss fight the boss **seals** one of the player's features for that fight. It picks a kind at random among those the player has, then the best item of that kind [T `bosses.seal`]:
- **Relic**: the first owned relic in `relic_priority` (only relics that act in a fight). It does nothing this fight.
- **Companion**: the highest rank (then most stars). It sits the fight out.
- **Suit**: the suit with the most cards in the deck. Its cards can't be played this fight.
- **Card**: the highest-rank card. It is left out of this fight, but stays in the deck.

A boss with a `seal_set` (the Joker, KAN-107) seals each kind listed instead of one random kind, falling back to `seal_fallback` when a kind is missing. The panel shows one column per seal.

The sealed feature is shown crossed out with a red X: in a panel beside the boss, and on the Loaded Die button, the nudge buttons and sealed hand cards.

---

## §10 Relics
- Relics are passive effects that hook into game events (onRoll, onCatch, onDamage, onEncounterEnd, …).
- Duplicates are not allowed by default [T `relics.allowDuplicates`].
- **Drop odds (KAN-103):** rarity decides how often a relic turns up, at every source (Elite, Boss, Treasure, Shop). Each Act has its own weights [T `relics.rarity_weights_by_act`]: Act 1 common only; Act 2 common 6 : uncommon 3 : rare 1; Act 3 3 : 3 : 2. A relic's chance is its rarity's weight over the total weight of all relics the player could still gain. Rares never appear in Act 1, so the big finds come later in a run.
- **Boss treasure (KAN-104):** a Boss (Acts 1 and 2) offers [T `rewards.boss_relic_choices` = 3] relics drawn with the Act's odds; the player takes one, then picks the card. Elites still give one random relic.

| Relic | Effect |
|---|---|
| Loaded Die (uncommon) | Once per encounter, set one die to 6. |
| Lucky Coin (common) | With one die, a 5 flips the coin: on heads it counts as a Critical (chance [T] `catch.coin_flip_heads_chance`, 50%). No flip when the 5 already catches (an exact 5). Owner decision, KAN-102: a plain "5 is a Critical" doubled one-die odds on every target. |
| Whetstone (common) | Nudges from ♠ cards move a die ±2 (companion nudges stay ±1, KAN-110). |
| Trophy Case (common) | +1 gold per Monster point at the end of each encounter. |
| Iron Hide (uncommon) | +6 max health. |
| Deep Pockets (rare) | Hand size +1, but −10 max health. |
| Steady Hand (rare) | +1 catch attempt per turn, from the second turn of each encounter. |
| Thick Shell (uncommon) | Start each turn with 1 Block. |
| Glass Charm (common) | +1 catch attempt per turn, but −12 max health. |
| Heavy Satchel (common) | Hand size +1, but −12 max health. |
| Bandage Roll (uncommon) | Heal 2 health after each encounter you win. |
| Copper Tooth (common) | +8 gold after each encounter you win. |
| Tortoise Charm (common) | +4 max health. |
| Merchant's Token (common) | Cards and relics in shops cost 20% less. |
| Spiked Collar (uncommon) | Start each turn with 3 Block, but hand size −1. |
| Leech Fang (uncommon) | Heal 1 health for every 2 Monsters caught in an encounter you win. |
| Hourglass (uncommon) | +1 catch attempt on the first turn of each encounter. |
| Near Miss (rare) | Exact catches also work 1 above or below, but −1 catch attempt on the first turn of each encounter. |

**Rarity colours (KAN-107):** relic panels, names and seal tiles are coloured by rarity – common green, uncommon blue, rare purple.

**Same-kind rule (KAN-105/106):** relics carry tags for the resource they boost (attempts, hand, block, health, heal, exact). While you hold one, no other relic sharing a tag is offered, so one resource can't be stacked into a game-breaking combo. Steady Hand also carries hand and block: its pairs with Deep Pockets, Heavy Satchel and Thick Shell won 95–97% (KAN-106). The pool is 18 relics, so a run (about 7 found) sees a different set each time.

**Balance (KAN-106):** relic numbers are tuned so no pair of relics, held from the start, wins 95% or more for the strong bot (highest 93.5%), and every single relic adds at most about +9 points. Per-relic and per-pair results, with how often runs hold each: `docs/RELIC_COMBOS.md`. Elites give a relic with chance [T `rewards.elite_relic_chance`] (1.0).

---

## §11 Run lifecycle

### §11.1 New run
Health = max (44). Gold = 0. Starting deck (§2.4). No Relics. Empty Trophy Collection. Act 1. New map from a new seed. Trainer perks and the Challenge level (§14) may change these at the start.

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
- Every number marked [T] lives in data files (e.g. `data/balance.json`, `data/encounters.json`, `data/relics.json`, `data/bosses.json`, `data/companions.json`, `data/meta.json`).
- Changing balance must not require changing code.

### §12.4 Testing
- Unit tests for every rule in §2–§10.
- A headless simulator that plays N seeded runs with a simple bot and reports win rate, average damage per fight, and turns per fight.

### §12.5 Balance targets (for tuning, not hard rules)
- **Run funnel (simple bot):** about 95% clear Act 1, about 55% clear Act 2, about **10% win** (KAN-083). Most runs should feel they got far, and fewer get through each later Act.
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

- **Offer ratings (KAN-087):** each offered companion shows **Common**, **Good Value** or **Rare** by family and rank band [T `companions.json` `rating`], set from measured win-rate gains (see `docs/BALANCE.md`).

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

### §13.6 Evolution forms (from P-04)
Each band of a family has its own **form name** [T `companions.suits.*.forms`]. Evolving (§13.5) changes the name as well as the strength:

| Family | 2–6 | 7–10 | J–A |
|---|---|---|---|
| ♠ Prowler | Prowler | Stalker | Nightfang |
| ♣ Shellback | Shellback | Bulwark | Citadel |
| ♥ Bloomslime | Bloomslime | Petalslime | Heartbloom |
| ♦ Gemling | Gemling | Jewelhound | Crownjewel |

Screens show the form name ("9♠ Stalker"). The family name still identifies the suit's ability, e.g. in the rules book.

### §13.7 Mastery: growth after Ace (from P-04)
- An **Ace** companion keeps gaining XP after a win (§13.5). Every **3 XP** [T `companions.mastery.xp_per_star`] gives it a **star**, up to **3** [T `max_stars`]. A companion with 3 stars stops gaining XP ("MAX").
- Each star adds the suit's star bonus [T `star`] to the Ace's numbers: ♠ +1 nudge per encounter, ♣ +1 Block, ♥ +1 heal per turn, ♦ +1 gold.
- **Training an Ace at a Rest** (§6.4) gives +1 star instead of a rank. XP is kept.
- Stars belong to the companion: releasing it loses them.

### §13.8 Seeing growth on every win (from P-04)
After every won encounter, the reward screen shows **each companion's XP filling up**: the XP gained, the pips before and after, and any level-up, evolution (with the new form name) or new star. The LEVEL UP / EVOLVED banner (§13.5) still plays for level-ups. This is display only; the rules are §13.5–§13.7.

Keeping a Monster on that screen updates the team list at once (KAN-112): when the team is full, the one released slides out ("left the team") and the new one grows into its row marked **Joined!**; with room, the new one grows in at the end.

---

## §14 Progression between runs (from P-03, P-05, P-06)

Runs leave something behind. Three systems share one **profile** on the player's computer: **Trainer Level**, the **Bestiary** and **Challenge levels**.

### §14.1 Profile
- One profile per installation, stored next to the run history. It holds Trainer XP, the Bestiary (catches, keeps, best companion per family, milestones) and the highest Challenge level unlocked.
- Every finished run counts, win or lose. Debug starts and tests never write the profile.
- Settings has **Reset progress** (with a confirmation). It clears the profile but not the run history.

### §14.2 Trainer Level [T `data/meta.json` → `trainer`]
- At the end of a run the player earns **Trainer XP**: 2 per encounter won, +3 per Elite, +10 per boss, +3 per companion evolution, +15 for a victory, plus any Bestiary milestones reached in that run (§14.3). At Challenge level N the run's XP (milestones excluded) is ×(1 + 0.25·N), rounded down.
- Trainer XP never goes down. Levels are reached at fixed totals (0, 15, 40, 75, 120, 180, 250, 330, 420, 520). Each level unlocks a **perk** that applies at the start of later runs:

| Level | Perk |
|---|---|
| 2 | **Starter companion:** begin a run with a rank-2 companion of a family you have kept before (§14.3). |
| 3 | Start with 15 gold. |
| 4 | The starter companion begins at rank 4. |
| 5 | +3 max health. |
| 6 | The starter companion begins at rank 6. |
| 7 | Start with a random common Relic. |
| 8 | Start with 30 gold in total. |
| 9 | +6 max health in total. |
| 10 | Title: Monster Master. |

- The starter companion is optional: the New Run panel (§14.5) offers "none" and each family the player has kept at least once.

### §14.3 Bestiary [T `bestiary.milestones`]
- Records every Monster card ever **caught** (52 cards; Jokers and bosses are recorded separately as boss wins), every card **kept** as a companion, and the **best companion** each family reached (rank and stars).
- A title-screen page shows a 4×13 grid: caught cards with their art and catch count, uncaught ones as dark silhouettes. It also shows each family's best companion, the bosses beaten and the milestones.
- **Milestones** give one-time Trainer XP: evolving each family (7+), raising each family to Ace, mastering a companion (3 stars), catching every rank of a suit, beating each boss, and catching all 52.

### §14.4 Challenge levels [T `challenge.levels`]
- Winning a run at Challenge N unlocks N+1, up to **5**. At New Run the player picks any unlocked level (0 = normal).
- Each level adds a change on top of the ones below it:

| Level | Name | Change |
|---|---|---|
| 1 | Sharp Claws | Monsters of rank 6 and up deal +1 damage. |
| 2 | Lean Rations | −5 max health. |
| 3 | Short Rests | Resting heals 20% instead of 30%. |
| 4 | Price Hike | Shop prices +25% (rounded down). |
| 5 | Crowded Wilds | One more Monster in every lineup, but each starting lineup without a 7 gets one with a 50% chance [T `acts[i].lineup_seven_chance`] (KAN-090). |

- Higher levels give more Trainer XP (§14.2).

### §14.5 Run setup, seeds and saves
- **New Run** and **Seeded Run** open a setup panel when anything is unlocked: starter companion family (or none) and Challenge level. The last choice is remembered.
- A run's **setup** (Challenge level, starter family and the perks in effect) is fixed at the start and stored in the save and the run summary. The same seed with the same setup always plays the same run (§12.2); a different setup may change it.
- Past runs → Play seed starts that seed with the setup it was played with, limited to what is unlocked now.
- Perks and Challenge changes are applied before the first map is made. The random common Relic (perk 7) is drawn from the run's own RNG.

---

## §15 Trophy row (KAN-130)

Every Monster you catch goes into a **row of 3 slots**. When the row is full, the three cards are read as a poker hand: the best hand pays at once, then the row empties. The order of catches doesn't matter within a row, but which Monster you catch next does: you can see the lineup and plan the card that finishes a hand. Numbers marked [T] are in `data/trophies.json`. (This replaces P-07's Trophy hands; Essence was dropped, see `docs/DESIGN_LOG.md`.)

### §15.1 The row
- A Monster joins the row when it is **caught** (the §13.3 meaning: moved to the Trophy Collection, so an Armored Monster joins on its second hit). **Bosses never join.**
- The row has **3** slots [T `row_size`]. When the third fills, the hand pays straight away (during the Action step), then the row empties. A row with no hand pays nothing.
- If that catch also wins the encounter, the hand pays first (before the rewards).
- The row **starts empty every encounter**; 1–2 cards left at the end of a fight are lost.
- **Regenerate (§4.4):** if the Monster sent back is in the unfinished row, it leaves the row too.
- **No row in Act 1's warm-up** (rows 1–3, including the first fight) [T stage `trophy_row: false`, first fight `trophyRow: false`]: those decks hold only 6s, 7s and 8s, so every row would make a hand.

### §15.2 Hands
- Every rank is its own rank: J, Q and K are different (although each counts as 10 to catch).
- A **straight** is three ranks in a row. The Ace is high (Q-K-A) or low (A-2-3); K-A-2 is not a straight.
- Only the best hand pays (order below, best first).

| Hand | Needs | Pays [T] | How often (random catch order) | Planned (strong bot) |
|---|---|---|---|---|
| Straight Flush | a straight, all one suit | a **random relic** (the Act's rarity weights; it works at once, though start-of-fight effects wait for the next fight; +25 gold if none is left) and **heal to full**, plus the Straight and Flush payouts | under 1% of rows | 1 in 50 |
| Three of a Kind | 3 of one rank | **+3 max Health** for the run, and heal 3 | 1–2% | 1 in 50 |
| Flush | 3 of one suit | **+3 Block** | 3–4% | 1 in 10 |
| Straight | 3 ranks in a row | **+1 catch attempt** this turn | 5–11% | 1 in 6 |
| Pair | 2 of one rank | **+2 gold** | 30–37% | 1 in 4 |

- **Why this order:** it follows how rare each hand is in this game's fight decks, not in a 52-card deck. Each Act uses only 7–9 neighbouring ranks with all four suits, so straights come 2–3× as often as flushes (in a full deck it is the other way round), and pairs and three of a kind are much more common than in poker.
- **Payouts scale with rarity:** the rare hands add the most to winning, the common ones barely move it (measured in `docs/BALANCE.md`, KAN-130).
- The relic draw uses the run's RNG (§12.2) and only happens on a Straight Flush. Everything else in the row is decided by the catches, so Save and Continue replay it exactly.

### §15.3 Showing it
- The row sits right of the lineup with a hint naming the catch that would finish a hand ("7♥ → Straight Flush").
- A pinned **HANDS** note opens the hand chart (an overlay: Esc, Close, a click outside or the note again shut it).
- A scored hand celebrates on screen (VFX toggle `trophy_combo`); with the toggle off, its name and payout show as plain text. The fight log records every hand.

---

## §16 Card Vault (KAN-132, from P-08)

Gold left at the end of a run goes into the **Vault**, where it buys new looks for the 52 cards. Looks are cosmetic only: rank, suit and every rule stay the same. Numbers marked [T] are in `data/vault.json`.

### §16.1 Banking
- When a run ends, won or lost, its leftover gold is added to the Vault **1:1** [T `bank_rate`], **+15% per Challenge level** of that run [T `challenge_bonus`], rounded down. At Challenge 5 that's +75%. It makes up for the gold that harder runs and Price Hike cost (KAN-138). The run summary shows a "+N banked" line.
- Gold spent during a run is gone as before, so every shop asks the player to choose between spending now and banking for later.
- Debug starts, test fights (`./play.sh combo`, `act2`, `act3`) and tests never bank. The Vault lives in the profile (§14.1), and **Reset progress** clears it.

### §16.2 Decks
There are three decks. Each one is a full set of the 52 cards (the card face and the Monster card) plus its own card back:

| Deck | Look | Difficulty |
|---|---|---|
| **Frostbite** | Ice-pale paper, frosted Monsters, crimson and navy suits, blue rim with icicles; snowflake-lattice back. | Starter |
| **Ember** | Charcoal cards, Monsters glowing orange, orange and ash-white suits, amber edge with lava cracks; molten-crack back. | Middle |
| **Spectral** | Midnight cards, pale ghost Monsters with a teal glow, lilac and teal suits, teal edge with wisps; spiral back. | Prestige |

- Every deck keeps red suits and dark suits clearly different.
- The art is generated from the base cards by `tools/deck_variants.py`. The owner approved all three decks on 2026-12-21.

### §16.3 Buying
- Cards are bought **one at a time**, so the price depends on the card [T `prices`]:

| Deck | 2–10 | J, Q, K | Whole deck (48 buyable) | Runs to finish it (Challenge 0 and climbing, with the §16.1 bonus) |
|---|---|---|---|---|
| Frostbite | 80 | 160 | 4,800 | 9 |
| Ember | 160 | 320 | 9,600 | 13–16 more |
| Spectral | 260 | 520 | 15,600 | 23–26 more |

- **Aces and the card back of each deck can't be bought.** They are achievement rewards (§17).
- **Deck gates** [T `gates`]: Ember opens once the player owns 12 Frostbite cards, and Spectral once they own 12 Ember cards. Until then the deck shows as locked, with the requirement on it.
- **Price check (KAN-138):** `tools/vault_sim.gd` plays whole careers, buying one deck at a time. At Challenge 0 a run banks about 600–700 gold (median), and the best run in about 2,800 was 1,167. The whole collection takes about 45–50 runs at Challenge 0. Players who climb Challenge levels bank less per run (median ~370–500), but the §16.1 bonus brings them level (46–49 runs). No run bought more than 15 cards, so no deck can be finished in one run.
- The Vault total can't go below 0, and there are no refunds.

### §16.4 Showing a look
- The Collection screen (title → Collection) shows each deck as a 4×13 grid. Owned cards are shown in full; unowned ones are dimmed and show their price, or "Achievement" for the earn-only cards.
- The player chooses the look **per card**, or uses "Use whole deck" to pick that deck for every card they own in it. Card backs are chosen separately. A card the player doesn't own in the chosen deck uses the base art.
- The chosen look shows wherever that card appears: the lineup, Trophy row, rewards, Bestiary and rules-book pictures. It never changes during a run. Bosses and Jokers keep their art unless an achievement gives them a look (§17).
- Seeds and replays don't depend on looks, so the same seed plays the same either way (§12.2).

---

## §17 Achievements (KAN-141, from P-08)

Achievements reward feats across runs. Each unlocks **once per profile**, and a few rewards can only be earned this way. The conditions and rewards are in `data/achievements.json` [T].

### §17.1 Unlocking
- Achievements are checked when a finished run is recorded (§14.1), using that run's facts and the updated profile. So profile-wide goals (Trainer Level, Bestiary) unlock at the end of the run that reaches them, and they unlock for older profiles too.
- Debug starts, test fights and tests never unlock achievements. Their summary shows "test run".
- **Rewards:** a Vault item (each deck's four Aces and card back can only be earned, §16.3) is added to the Vault and put in use at once. Gold is added to the Vault but doesn't count as banked. Nothing is lost if a reward is already owned.
- The run summary lists new achievements with their reward. A title-screen page lists them all: name, condition, reward, and unlocked or not. Locked ones show their condition, so players know what to aim for.

### §17.2 The list
Tiers are the target rarity, checked by simulation in KAN-143 (`tools/achievement_sim.gd`, `docs/BALANCE.md`): **starter** = most new players within ~10 runs, **middle** = most skilled players within ~40 runs (but not most new players within 10), **prestige** = few new players within 40, though skilled players can reach it. The cosmetic rewards follow the decks: Frostbite pieces from starter feats, Ember from middle, Spectral from prestige.

| Achievement | Condition | Reward | Tier |
|---|---|---|---|
| First Victory | Win a run. | Frostbite card back | starter |
| Suited Up | Score a Flush in the Trophy row. | Frostbite A♥ | starter |
| In a Row | Score a Straight in the Trophy row. | Frostbite A♦ | starter |
| Dead Eye | Make 50 exact catches in one run. | Frostbite A♠ | starter |
| Top of the Class | Finish a run with an Ace companion. | Frostbite A♣ | starter |
| Hard Times | Win a run at Challenge 3 or higher. | Ember card back | middle |
| Unflinching | Win a run taking 16 damage or less in the final boss fight. | Ember A♥ | middle |
| Dragon's Hoard | Win a run with 700 gold or more left over. | Ember A♦ | middle |
| Triplets | Score Three of a Kind in the Trophy row. | Ember A♣ | middle |
| Relic Hunter | Hold 9 Relics at the end of a run. | Ember A♠ | middle |
| Into the Wilds | Win a run at Challenge 5. | Spectral card back | prestige |
| Royal Flush | Score 2 Straight Flushes in one run. | Spectral A♥ | prestige |
| Clean Sweep | Win a run taking 110 damage or less in total. | Spectral A♦ | prestige |
| Ace Trainer | Raise a companion to Ace with 3 stars. | Spectral A♣ | prestige |
| Glass Cannon | Win holding both Glass Charm and Heavy Satchel. | Spectral A♠ | prestige |
| Gold Rush | Win holding Trophy Case, Copper Tooth and Merchant's Token. | 300 Vault gold | middle |
| Dice Whisperer | Win holding Loaded Die, Lucky Coin and Whetstone. | 300 Vault gold | middle |
| Fortress | Win holding both Thick Shell and Iron Hide. | 400 Vault gold | prestige |
| Close Call | Win a run after dropping to 2 health or less. | 200 Vault gold | middle |
| Window Shopper | Win a run without buying anything in a shop. | 250 Vault gold | middle |
| Lucky Streak | Make 80 Critical catches in one run. | 150 Vault gold | starter |
| Trophy Hunter | Score 15 Trophy hands in one run. | 150 Vault gold | middle |
| Monster Master | Reach Trainer Level 10. | 150 Vault gold | starter |
| Gotta Log 'Em All | Catch every Monster at least 3 times (Bestiary). | 250 Vault gold | middle |
| Four Families | Keep a companion of every suit (across runs). | 200 Vault gold | middle |
| Veteran | Finish 25 runs. | 250 Vault gold | middle |

- Relic combos use only relics that can be held together (no shared tag, §10).
- The numbers in the conditions are [T]. KAN-143 tuned them against the simulator's per-run distributions: bosses always deal at least 8 damage, and a win takes at least ~100 damage in total.

---

*Not part of the rules:* ideas and proposals that are not yet rules are kept in `docs/DESIGN_LOG.md`. They take effect only once written into this spec.
