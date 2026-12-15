# Design log

Ideas and proposals for Monster's Gambit that are **not rules yet**. `GAME_DESIGN.md` stays the source of truth: nothing here is implemented or binding until it is accepted, written into the spec with § numbers, and given board tasks.

| ID | Proposal | Status | Logged |
|---|---|---|---|
| P-01 | Caught Monsters join your team (companions) | Accepted 2026-12-15 → `GAME_DESIGN.md` §13 (KAN-057–060) | 2026-12-14 |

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
