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
   - Companion actives and Focus (§15.2) may be used at any time during the Action step, like suit powers.
   - When the Action step ends, the turn's Trophy hand pays out (§15.3).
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
- The **only** run currency. Comes from ♦ Loot, Treasure Monsters, point conversion, leftover Essence (§15.1), Elite and boss rewards, and Treasure nodes. Carries over within a run and resets on a new run.
- Essence (§15) is not a currency: it exists only inside one encounter.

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
- Each family also has an **active** paid with Essence (§15.2).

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

## §15 Essence and Trophy hands (from P-07)

Catches earn **Essence**, which pays for companion **actives** during the fight. The Monsters caught in one turn also score as a **Trophy hand**. Numbers marked [T] are in `data/essence.json` and in each family's `active` in `data/companions.json`.

### §15.1 Essence
- There are four Essence pools, one per suit (♠ ♣ ♥ ♦). All are 0 when an encounter starts and are shown next to the companions.
- **Catching:** when a Monster is caught (the §13.3 meaning), gain Essence of its **card suit** equal to its Monster points (§2.2): 2–10 give 1, J/Q/K give 2, A gives 3 [T `per_point`]. Traits do not change this: an Elite's second trait, or the Joker's trait swap, gives nothing extra.
- **Bosses:** each successful catch on a boss gives **1** Essence [T `boss_hit`] of the boss's suit. The Joker has no suit (A-12), so it gives 1 of **each** suit. Removing armor (§4.4) gives nothing.
- **Regenerate (§4.4):** if a caught Monster leaves the Trophy Collection, the Essence it gave is kept (like Treasure gold, A-07).
- **End of fight:** after a won encounter, each Essence left over becomes **1 gold** [T `gold_per_essence`]. The reward screen shows this.

### §15.2 Companion actives
Each companion has one **active**, paid with its own suit's Essence. It is used during the Action step (§3) at any time, like a suit power. Each companion can use its active **once per turn** [T `uses_per_turn`]. Two companions from the same family each have their own active. The cost and effect follow the companion's rank band (§13.3). Mastery stars (§13.7) do not change actives.

| Family | Active | Cost (2–6 / 7–10 / J–A) [T] | Effect [T] |
|---|---|---|---|
| ♠ Prowler | **Pounce** | 3 / 3 / 2 ♠ | Set one rolled die to any face 1–6 (the die must change). |
| ♣ Shellback | **Brace** | 2 / 2 / 2 ♣ | Gain 4 / 5 / 6 Block. |
| ♥ Bloomslime | **Second Wind** | 3 / 3 / 2 ♥ | Gain 1 catch attempt this turn. Only after an attempt this turn has missed. |
| ♦ Gemling | **Appraise** | 3 / 2 / 2 ♦ | The next Monster caught in this encounter gives double Monster points (score and §4.5 gold, not Essence). Only one Appraise can wait at a time. |

- Pounce, like Fix, needs a rolled attempt that is not yet confirmed.
- **Trainer active – Focus** (with or without companions): spend **3** Essence [T `trainer.cost`] to reroll one rolled die, once per turn. The Essence comes from the largest pools first; ties go in the order ♠ ♣ ♥ ♦. The reroll uses the run's RNG (§12.2), like Sharpen.
- Using an active is a logged action (§13.4), so Save and Continue replay it.

### §15.3 Trophy hands
When the Action step ends, the Monsters caught **this turn** are read as a poker hand. The best hand pays once [T `trophy_hands`]. If the encounter is won during the turn (A-03), the hand is read before the rewards.
- Bosses never count. Every rank is its own rank (J, Q and K are different). A straight is three ranks in a row. The Ace is high (Q-K-A) or low (A-2-3).
- With more than three catches, the best hand that can be made from them is used. Between equal hands, higher ranks win, then suits in the order ♠ ♣ ♥ ♦.

| Hand (best first) | Needs | Pays [T] |
|---|---|---|
| Straight flush | a straight all of one suit | both the Straight and the Flush payouts |
| Three of a kind | 3 of one rank | the points caught this turn count twice for §4.5 gold (not for score) |
| Straight | 3 ranks in a row | +1 catch attempt next turn (lost if the encounter ends) |
| Flush | 3 of one suit | +3 Block and heal 3, before the Enemy response |
| Pair | 2 of one rank | +1 Essence of each paired Monster's suit |
| Suited pair | 2 of one suit | +1 Essence of that suit |

- In Act 1 there are only 2 catch attempts (KAN-033), so only Pair and Suited pair are possible without extra attempts (Steady Hand, Second Wind).

---

*Not part of the rules:* ideas and proposals that are not yet rules are kept in `docs/DESIGN_LOG.md`. They take effect only once written into this spec.
