# Design log

Ideas and proposals for Monster's Gambit that are **not rules yet**. `GAME_DESIGN.md` stays the source of truth: nothing here is implemented or binding until it is accepted, written into the spec with § numbers, and given board tasks.

| ID | Proposal | Status | Logged |
|---|---|---|---|
| P-01 | Caught Monsters join your team (companions) | Proposed – not implemented | 2026-12-14 |

---

## P-01 – Caught Monsters join your team

**Status:** Proposed by the owner; not implemented. Do not build it until it is moved into `GAME_DESIGN.md`.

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
