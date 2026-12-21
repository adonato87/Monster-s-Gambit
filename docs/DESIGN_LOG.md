# Design log

Ideas and proposals for Cavaldo that are **not rules yet**. `GAME_DESIGN.md` stays the source of truth: nothing here is implemented or binding until it is accepted, written into the spec with § numbers, and given board tasks.

| ID | Proposal | Status | Logged |
|---|---|---|---|
| P-01 | Caught Monsters join your team (companions) | Accepted 2026-12-15 → `GAME_DESIGN.md` §13 (KAN-057–060) | 2026-12-14 |
| P-02 | Companion Bonds: companions level up by rank | Accepted 2026-12-15 → `GAME_DESIGN.md` §13.5 (KAN-061–064) | 2026-12-15 |
| P-03 | Bestiary: progress that carries between runs | Accepted 2026-12-15 → `GAME_DESIGN.md` §14.3 (KAN-067–072) | 2026-12-15 |
| P-04 | Growth you can see: XP fill on every win, evolution forms, Mastery stars after Ace | Accepted 2026-12-15 → §13.6–§13.8 (KAN-067–069) | 2026-12-15 |
| P-05 | Trainer Level: XP between runs unlocks starting perks | Accepted 2026-12-15 → §14.1, §14.2, §14.5 (KAN-067, 070–072) | 2026-12-15 |
| P-06 | Challenge levels unlocked by winning | Accepted 2026-12-15 → §14.4 (KAN-067, 070, 072, 073) | 2026-12-15 |
| P-07 | Essence and Trophy hands: catches pay for companion actives; each turn's catches score as a poker hand | Accepted 2026-12-16 → `GAME_DESIGN.md` §15 (KAN-075–080); open questions settled provisionally (A-27) | 2026-12-16 |

---

## P-01 – Caught Monsters join your team

**Status:** Accepted by the owner on 2026-12-15 and written into `GAME_DESIGN.md` §13. Built in KAN-057 (spec, data), KAN-058 (core), KAN-059 (bots, balance) and KAN-060 (UI). The text below is the original proposal; §13 is binding.

### Pitch
The game is about catching Monsters, but you don't keep them. After each fight, the Monsters you caught offer **one to keep as a companion**. Each companion has a passive ability tied to its suit and rank.

### Example companions (from the owner)
- **♠ 9 Predator:** once per turn, nudge a die ±1 for free.
- **♣ Shellback:** +2 Block whenever you catch a ♣.
- **♦ Gem:** +1 gold for every exact catch.
- **♥ Sprout:** heal 1 when you miss.

### Fit with the current rules
- **Rewards (§6.1).** The "keep one" choice would sit beside the card draft on the reward screen, offered from this fight's catches (`Combat.caught`).
- **Familiar mechanics.** The examples reuse the suit identities from §4 / §5: ♠ bends dice, ♣ Block, ♦ gold, ♥ healing. That means each suit's power gains a second source alongside the cards.
- **Implementation.** Passives would plug into the hooks that relics (§10) already use: turn start, catch context and catch result. The core stays pure and seeded.

### Open questions to settle before it goes into the spec
1. **Team size.** How many companions at once? Can you swap one out, or release it?
2. **Which catches.** Is every caught Monster eligible? What about elites and bosses (the King, Witch Queen, Joker)? Are traits (Armored, Regenerate…) kept?
3. **Rank.** Does rank change a companion's strength (e.g. "9 Predator" vs a 3♠), or only its suit?
4. **Every suit and rank.** Each suit/rank combination needs a defined ability, or rank bands per suit.
5. **Relics (§10).** Do companions stack with relics that do similar things (Whetstone and nudges, for example)?
6. **Display.** Where companions show in combat (side panel?), and their tooltips.
7. **Balance (§12.5).** Re-tune with the simulator. Both bots need a companion-picking policy, and the strong bot is already above its ~50% reference.
8. **Saves (KAN-034).** Save and Continue need the new "keep" choice as a logged action.

### Decisions (2026-12-15, written into §13)
1. **Team size:** 2 slots [T]. A full team releases one companion to keep a new one.
2. **Which catches:** this fight's caught Monsters, never a boss. Elites and boss minions count. Traits are not kept. No offer after the final boss (the run is over).
3. **Rank:** three strength bands, 2–6 / 7–10 / J–A.
4. **Every suit and rank:** one ability per suit, with amounts per band (`data/companions.json`).
5. **Relics:** stack independently. The Predator nudge is always ±1 (Whetstone does not raise it).
6. **Display:** combat side panel with tooltips; the ♠ nudge is a button like Loaded Die (KAN-060).
7. **Balance:** both bots get a keep policy (KAN-059).
8. **Saves:** keep/release and the Predator nudge are logged actions.
9. **Changed from the pitch:** the ♠ Predator nudge is limited per encounter (1/2/3 by band), not once per turn, and ♥ Sprout has a cap, since misses are the most common outcome. ♣ Shellback keeps the pitch's ♣-only trigger: a first draft that triggered on any catch more than doubled the simple bot's win rate (KAN-059, `docs/BALANCE.md`). Offers are picked without the RNG so seeds keep playing the same.
10. **Names (KAN-060):** companions use the Monster family names the art already has (`docs/ART_ASSETS.md`): ♠ Prowler, ♣ Shellback, ♥ Bloomslime, ♦ Gemling. That way a caught "5♠ Prowler" joins as a Prowler. The pitch's Predator, Sprout and Gem are the same companions.

---

## P-02 – Companion Bonds

**Status:** Accepted by the owner on 2026-12-15 and written into `GAME_DESIGN.md` §13.5. Built in KAN-061 (spec, data), KAN-062 (core), KAN-063 (bots, balance) and KAN-064 (UI).

### Pitch
The owner asked for "something to make it feel like progression, something like leveling up". Companions grow during a run by **going up in rank**. That reuses what already exists:
- strength already comes from rank bands (§13.3);
- the Monster art already changes with rank;
- cards already upgrade by +1 rank (§6.6).

### Design
- **XP:** 1 per won fight, 2 for Elites and bosses. Every 3 XP gives +1 rank.
- **Evolving:** crossing 6→7 or 10→J moves the companion into a stronger band. This is the big moment, with a banner on the reward screen.
- **Rest choice:** "Train a companion" (+1 rank) sits next to Heal and Upgrade a card.
- **Releasing** a companion loses its progress, so swapping is a real decision.
- **What the player sees:** XP pips on the team line, "+1 rank" and "evolved" banners, and "caught as 3♥ → finished as Q♥" in the summary.

### Balance note
Companions get stronger over a run, so the band numbers may need a small cut (KAN-063). The aim: a low card you raised should end up about as strong as a high card caught late.

---

## P-03 – Bestiary (between runs)

**Status:** Accepted by the owner on 2026-12-15 ("perform all these changes") and written into `GAME_DESIGN.md` §14.3, together with P-05 and P-06. The text below is the original proposal; §14 is binding.

### Pitch
A record across runs of every Monster you have caught, kept and raised. Milestones unlock small starting options, for example:
- "raise a Prowler to J" unlocks starting a run with a 2♠ Prowler;
- "catch every ♥" unlocks a ♥ starting option.

### Open questions
1. How many milestones there are, and what each unlocks. Unlocks should add choices, not raw power.
2. Where it lives: a title-screen page next to Past runs.
3. Seeded runs: does a seed with unlocks play the same as one without? Unlocks probably need to be part of the save.
4. Whether it can be reset, and whether debug or seeded runs count.

### Decisions (2026-12-15, written into §14)
1. **Milestones:** evolve each family, raise each family to Ace, master a companion, complete each suit, beat each boss, catch all 52 (`data/meta.json`). They give one-time Trainer XP (P-05) instead of power of their own.
2. **Where:** a Bestiary page on the title screen.
3. **Seeds:** a run's setup (Challenge, starter, perks) is stored in the save and the summary. Same seed + same setup = same run.
4. **Reset:** Settings → Reset progress. Debug starts and tests never count.
5. **Starter options:** the starter companion (P-05) can be any family the player has kept at least once.

---

## P-04 – Growth you can see

**Status:** Accepted 2026-12-15 → §13.6–§13.8.

The owner asked for wins to feel like progress. Playtest round 4 measured that a growth moment comes at least every other fight, but a win without a level-up showed nothing except small pips. Strong play keeps J–A Monsters, which evolve only about 0.5 times per run and stop at Ace by Act 2.
- **XP fill on every win:** the reward screen shows each companion's XP gained, its pips filling, and any level-up.
- **Evolution forms:** each band gets its own name (Prowler → Stalker → Nightfang …), so evolving reads as becoming something new.
- **Mastery:** an Ace keeps earning XP as up to 3 stars, each adding a small bonus. This removes the ceiling.

## P-05 – Trainer Level

**Status:** Accepted 2026-12-15 → §14.1, §14.2, §14.5.

Every run, won or lost, earns Trainer XP. Levels unlock starting perks: a starter companion that grows stronger at later levels, some gold, max health and a common Relic. Perks are modest. Challenge levels (P-06) give experienced players the difficulty back.

## P-06 – Challenge levels

**Status:** Accepted 2026-12-15 → §14.4.

The strong bot wins about 94%, so a good player runs out of challenge. Winning unlocks the next of 5 levels. Each one stacks a data-driven change (more damage, less health, shorter rests, higher prices, bigger lineups) and pays more Trainer XP. KAN-073 tunes them with the simulator.

---

## P-07 – Essence and Trophy hands

**Status:** Accepted by the owner on 2026-12-16 ("ok start now") and written into `GAME_DESIGN.md` §15 in KAN-075. The owner said the mechanics feel too plain, "almost like when you catch a monster you need to collect gold, to be able to spend on abilities". The text below is the original proposal; §15 is binding. The open questions were settled by Claude as provisional defaults (see Decisions, A-27); the owner can change any of them.

### Problem
A catch removes a threat and adds points, and those points become gold only after the fight. Every companion ability is passive (§13.3). So inside a fight, the only question is "which target has the best odds?" The suit of the Monster you catch hardly matters unless it has a trait.

### Part A – Essence: catches pay for companion actives
- **Earning.** Each catch (§13.3 meaning: the Monster goes to the Trophy Collection) gives **Essence of that Monster's suit** equal to its Monster points (§2.2): 2–10 → 1, J/Q/K → 2, A → 3 [T].
- **Pool.** Essence is tracked per suit and lasts for one encounter. It is shown next to the companions.
- **Spending.** Each companion family gains one **active ability**, paid with its own suit's Essence and usable during the Action step (§3), like a suit power. Its passive (§13.3) stays.

| Family | Active (draft) | Cost [T] | Effect |
|---|---|---|---|
| ♠ Prowler | Pounce | 2♠ | Set one rolled die to any face 1–6. |
| ♣ Shellback | Brace | 2♣ | Gain 4 Block. (Alternative: cancel one Monster's damage this turn.) |
| ♥ Bloomslime | Second Wind | 2♥ | Get back one catch attempt this turn that missed. |
| ♦ Gemling | Appraise | 2♦ | Your next catch this encounter gives double Monster points. |

- **Band scaling.** Rank band (2–6 / 7–10 / J–A) and Mastery stars lower the cost or raise the effect, e.g. Brace 4 / 5 / 6 Block [T].
- **Leftovers.** Essence left at the end of a won encounter becomes gold at **1 gold per Essence** [T], so saving it is never wasted.
- **Why.** The lineup becomes a menu. Taking the riskier 9♠ over a safe 3♦ can pay for a Pounce on the Ace. Monster suits now matter for what you earn, not only for their traits.

### Part B – Trophy hands
At the end of the Action step, the Monsters caught **this turn** are read as a poker hand, and the best hand that matches pays out once [T `trophy_hands`]:

| Hand | Needs | Bonus (draft) |
|---|---|---|
| Pair | 2 of one rank | +2 Essence of either suit in the pair |
| Flush | 3 of one suit | +3 Block and heal 3 |
| Straight | 3 ranks in a row (A low or high) | +1 catch attempt next turn |
| Three of a kind | 3 of one rank | Points from this turn give double gold |

- **Why.** A turn's catches add up to a combo: "I caught a 7♥ and a 7♣. Do I risk the 7♦ for three of a kind, or take the safe 4?" It reuses the 52-card deck and needs very little UI: a hand name and a payout banner.

### Fit with the current rules
- **§6.2 Gold is the only currency.** Essence lives only inside a fight and becomes gold at the end, so gold stays the only run currency. §6.2 needs a one-line amendment.
- **§12.2 Randomness.** Neither part rolls anything. Pounce sets a die and Second Wind gives back an attempt, so the dice stream does not change.
- **§13.4 Saves.** Using an active is a logged action, like the Prowler nudge (KAN-034), so Save and Continue replay it.
- **Armor and bosses.** Hitting armor or boss health is not a catch, so it gives no Essence and does not count toward hands. Defeating the boss could pay a fixed amount; see open question 4.
- **Regenerate (§4.4).** A Monster that leaves the Trophy Collection keeps the Essence it already gave and still counts toward the hand for that turn.
- **Relics and Challenge levels.** These are new hooks for relics (e.g. "+1 ♠ Essence per ♠ catch", "Trophy hands also count Jokers"). Challenge levels (§14.4) could raise costs.

### Open questions (settle in KAN-075)
1. **No companion.** Essence is useless with no companion until it turns into gold. Should there be a basic **Trainer** active (e.g. any 3 Essence: reroll one die) so Essence always matters?
2. **Act 1 has 2 attempts** (KAN-033), so a flush, straight or three of a kind needs 3 catches in a turn and is only possible with Steady Hand or Second Wind. Should Act 1 hands count across the whole encounter instead, or add a 2-card "Suited pair" (2 of one suit, small bonus)?
3. **Which suit pays.** Should an Elite Monster's second trait (§5.3) also give that suit's Essence?
4. **Bosses.** Should landing a hit on a boss give a little Essence, so boss fights are not dry?
5. **Gold balance.** Essence-to-gold plus Appraise plus three-of-a-kind adds gold. The shop prices (§6.3) and §4.5 point gold may need a cut. KAN-078 measures it.
6. **Prowler overlap.** Pounce and the free Prowler nudge both fix dice. Is Prowler too strong, or should Pounce be "reroll both dice, keep either"?

### Planned tasks
- **KAN-075** Spec and data: settle the open questions, write §15 (Essence, actives, Trophy hands), amend §6.2, add `data/essence.json` [T].
- **KAN-076** Core: Essence pool, earning on catch, companion actives, end-of-fight conversion, logged actions.
- **KAN-077** Core: Trophy hand detection (exhaustive tests) and payouts.
- **KAN-078** Bots and simulator: a policy for spending Essence and choosing targets for hands; balance pass (§12.5).
- **KAN-079** UI: Essence counters, active buttons with a preview, the hand banner, and the rules book.
- **KAN-080** Playtest round 6: does catching feel like a choice now?

### Decisions (2026-12-16, provisional defaults, written into §15)
1. **No companion:** yes, there is a Trainer active, **Focus**: spend 3 Essence (largest pools first) to reroll one die, once per turn.
2. **Act 1:** hands stay per turn. A 2-card **Suited pair** (+1 Essence of that suit) is added, so Act 1 can make Pair and Suited pair. 3-card hands need extra attempts.
3. **Elite second trait:** gives no extra Essence. Only the card's suit counts.
4. **Bosses:** each successful catch on a boss gives 1 Essence of its suit. The Joker gives 1 of each suit.
5. **Gold balance:** starts at 1 gold per leftover Essence. KAN-078 measures it against §12.5 and cuts it if needed.
6. **Prowler overlap:** Pounce stays "set a die to any face" but costs 3♠ (2♠ at J–A), more than the other actives. KAN-078 checks it.
7. **Extras:** each active can be used once per turn. Mastery stars do not change actives. Appraise doubles points but not Essence, so there is no loop. Straight flush pays both Straight and Flush.

### Update (2026-12-21, owner): Essence on hold; Trophy hands became the Trophy row (KAN-130)
- **Essence (Part A) is paused.** It is no longer in the spec, and KAN-076/078/079/080 are BLOCKED. `data/essence.json` keeps the numbers for reference. Why: it added a lot to track (four small pools, five actives with rank-based costs) on top of a game that already has many systems; most catches give 1 Essence against costs of 2–3, so pools would often sit unspendable; Pounce, Focus and Brace repeat what Prowler nudges, Fix, Sharpen and Shellback already do; and it adds power and gold to a game whose difficulty needs care.
- **Trophy hands (Part B) were redesigned.** Per-turn hands were mostly luck: catching 3 in one turn is rare at 17–33% a roll, and since every Monster is caught eventually, the only real choice is the *order*. The owner chose a **row of 3** across turns: every catch fills the next slot, and a full row scores and empties. Order now matters, and you can plan from the lineup.
- **Hand order follows this game's decks:** each Act uses 7–9 neighbouring ranks with all four suits, so straights are 2–3× as common as flushes (the reverse of a 52-card deck). Order, best first: Straight Flush, Three of a Kind, Flush, Straight, Pair. Suited pair was dropped (over half of all rows; it would be noise).
- **No Essence payouts.** Pair: +2 gold; Straight: +1 catch attempt this turn; Flush: +5 Block; Three of a Kind: +3 max Health and heal 3; Straight Flush: a random relic and heal to full, plus the Straight and Flush payouts. Owner's goal: the hardest combos add the most to the win rate without breaking it, and the common ones barely move it. Measured in `docs/BALANCE.md` (KAN-130).
- **No row in Act 1's warm-up**, where the decks hold only 6–8 and every row would make a hand.
- **Tuning (owner, 2026-12-21):** Flush cut from +5 to +3 Block (it added the most for how often it comes), and the Straight Flush relic now works in the fight that won it, so the rarest hand pays off at once. The drawer's "how often" labels show planned play (the player sees the lineup). Win rate with the row: ~47.5% for the strong bot against 40% without; the owner playtested it and kept it (`docs/BALANCE.md`).
- **Playtesting later Acts:** `./play.sh act2` / `act3` starts a fresh, unsaved run at that Act.

### Update (2026-12-21, owner): Essence dropped
The owner decided to skip Essence for good. KAN-076/078/079/080 are dropped (KAN-077 was replaced by the Trophy row, KAN-130). `data/essence.json` and the companion `active` entries in `data/companions.json` (Pounce, Brace and the others) were removed; the game never read them. The reasons above still stand; P-07 Part A is history.

## P-08 – Card Vault: unlockable cosmetic decks (owner request, 2026-12-21)
Goal: give players new things to find after 20 runs without changing the rules.

- **What unlocks:** cosmetic versions of the existing 52 cards (face plus Monster art). Each version is the same card with simple visual changes (palette, border, overlay, foil shader). Rank, suit and rules never change. The player chooses which version each card shows, or a whole deck at once.
- **Three decks, three themes** (working names):
  1. **Frostbite:** icy blues and white, a frost-rimmed border, breath-fog overlay on the Monster art. *Easiest*, the starter deck.
  2. **Ember:** charcoal and orange, cracked-lava border, a slow glowing shader on the suit pips. *Middle.*
  3. **Spectral:** a pale negative palette, ghostly translucent Monsters, a faint shimmer. *Hardest*, the prestige deck.
  - Each deck also has its own card back.
- **Currency:** gold left over at the end of a run (won or lost) goes into the **Vault** between runs. Spending in a run stays as it is now, so the trade-off is "spend now or bank it".
- **Prices:** per card, tiered by rank (2–10, face cards, Aces), with higher prices for harder decks. They must be set from simulation (leftover gold per run for weak and strong bots at each Challenge level), so that no deck can be finished in one run. Target, to be confirmed by sim: Frostbite in roughly 8–12 runs, Ember 15–20, Spectral 25+.
- **Achievements** add to the Vault. Some cosmetics can only be earned (each deck's Aces and card back, plus Joker and boss variants), never bought. The full list will be generated from the combo scripts (relic combos, Trophy hands, bosses, Challenge levels, Bestiary) and checked by simulation, so every achievement is reachable and none comes for free.
- Tasks: KAN-132–KAN-146 (Vault and achievements), KAN-147–KAN-170 (release).
- **Update (2026-12-21, owner):** the owner approved all three decks after seeing them on every Act background. Spectral and Ember were revised so the Monsters read solid instead of see-through, and both got bright card edges. Written into the spec as §16 (KAN-132). Starting prices come from the simulator's leftover gold: about 400–700 a run, under ~860 even in a great run.
- **Achievements (KAN-141, 2026-12-21):** the owner left the list to Claude ("since you have the full suite of combinations available via script"). There are 26 in §17. The 15 earn-only cosmetics are tiered to match the decks, and 11 relic-combo and play-style feats pay Vault gold. The four relic combos were checked against the shared-tag rule. KAN-143 tunes the thresholds by simulation.
