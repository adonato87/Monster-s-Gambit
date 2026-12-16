# Design log

Ideas and proposals for Monster's Gambit that are **not rules yet**. `GAME_DESIGN.md` stays the source of truth: nothing here is implemented or binding until it is accepted, written into the spec with § numbers, and given board tasks.

| ID | Proposal | Status | Logged |
|---|---|---|---|
| P-01 | Caught Monsters join your team (companions) | Accepted 2026-12-15 → `GAME_DESIGN.md` §13 (KAN-057–060) | 2026-12-14 |
| P-02 | Companion Bonds: companions level up by rank | Accepted 2026-12-15 → `GAME_DESIGN.md` §13.5 (KAN-061–064) | 2026-12-15 |
| P-03 | Bestiary: progress that carries between runs | Accepted 2026-12-15 → `GAME_DESIGN.md` §14.3 (KAN-067–072) | 2026-12-15 |
| P-04 | Growth you can see: XP fill on every win, evolution forms, Mastery stars after Ace | Accepted 2026-12-15 → §13.6–§13.8 (KAN-067–069) | 2026-12-15 |
| P-05 | Trainer Level: XP between runs unlocks starting perks | Accepted 2026-12-15 → §14.1, §14.2, §14.5 (KAN-067, 070–072) | 2026-12-15 |
| P-06 | Challenge levels unlocked by winning | Accepted 2026-12-15 → §14.4 (KAN-067, 070, 072, 073) | 2026-12-15 |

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
