# Rule ambiguities & provisional assumptions

`GAME_DESIGN.md` is the source of truth. Where it is silent or unclear, the assumption below is used and
marked in code with `# ASSUMPTION A-xx`. None of these block implementation; each can be revisited by
changing data or one well-marked function.

| ID | Topic | Ambiguity | Provisional assumption |
|---|---|---|---|
| A-01 | Concept vs spec | `Concept.txt` (purchase lineup, draw-card-sets-roll-count, multiplayer) conflicts with `GAME_DESIGN.md`. The task brief also lists purchase/multiplayer tests. | `GAME_DESIGN.md` wins. Purchase Lineup, purchase eligibility and multiplayer turn progression are **out of scope**; their equivalents are the Shop (§6.3) and single-player turn state machine (§3). |
| A-02 | Initial lineup | §3 only refills the lineup at Cleanup. | The lineup is filled from the encounter deck when the encounter starts. |
| A-03 | Early victory | §3 step 6 checks for victory only at end of turn. | Victory is checked immediately after each catch (boss caught, or lineup + deck empty). No enemy response happens after victory. |
| A-04 | Fix with 2 dice / criticals | Cards may change dice into a 6 or into doubles. | Allowed: Criticals are evaluated on the final (modified) dice. This is the "cards are control" pillar. |
| A-05 | Armored + Critical | Does a Critical bypass armor? | No. Any successful catch (exact or critical) only removes armor the first time. |
| A-06 | Regenerate stacking | Several ♥ Monsters in the lineup. | Each ♥ Monster in the lineup triggers once per turn, in lineup order. Nothing happens if no Monster from this encounter is in the Trophy Collection. Bosses are never returned. |
| A-07 | Regenerate & points | Returned Monster's points. | Points and the "caught" stat are removed with it (Trophy Collection is the score). Treasure gold already gained is kept. |
| A-08 | Boss lineup | Size/minions of boss fights. | Boss occupies one lineup slot; remaining slots are filled from a minion encounter deck drawn from the Act's rank pool. Minions do not need to be caught. |
| A-09 | Boss catch health | Damage per catch. | Each successful catch removes 1 catch health. Armor/traits do not apply to bosses unless listed in `data/bosses.json`. |
| A-10 | Witch Queen curse target | Draw pile empty. | Curse a random uncursed card in the draw pile; if none, in the discard pile; if none, nothing. |
| A-11 | Joker "6 twice in a row" | What is "two separate rolls"? | When a one-die attempt is confirmed showing 6, an automatic confirmation die is rolled; the Critical counts only if it is also 6. Exact matches are unaffected. |
| A-12 | Joker suit | Joker has no suit / numeric value. | Joker has no trait, numeric value 0 (exact match impossible), damage from `data/bosses.json`. |
| A-13 | Hand size | Hand is fully discarded each turn. | "Draw up to hand size" = draw hand-size cards each turn; if draw + discard piles run out, draw fewer. |
| A-14 | Iron Hide | +10 max health – heal too? | Max health and current health both increase by 10. |
| A-15 | Ace Fix | Fix to "any face". | Player chooses the face 1–6. |
| A-16 | Upgrade +1 rank on 6 | Upgrading 6→7 loses Fix ability. | Allowed; the UI warns. |
| A-17 | Shop card prices | "20–50 by rank". | 2–5: 20, 6–9: 30, 10/J/Q/K: 40, A: 50 (`data/balance.json`). |
| A-18 | Elite second trait | Which trait. | Random trait from the Act's enabled traits, different from its suit trait. |
| A-19 | Curse duration | "until the encounter ends". | Curses are cleared at encounter end. Cursed cards are still drawn (they take a hand slot) but cannot be played. |
| A-20 | Gift rule & Aces | Off by ±1. | Applies to exact matches only; Aces still need a Critical. |
| A-21 | Treasure node "rare card" | No rare pool definition. | Rare pool = ranks 10–A per `data/balance.json`. |
| A-22 | Defeat timing | Health ≤ 0. | Checked right after Enemy response; the run ends immediately. |
| A-23 | Sharpen nudge with 1 die | ±1 nudge on rank ≥ 7. | The player chooses reroll **or** nudge; nudge is clamped to 1–6. |
| A-24 | King of Beasts minion | "adds a 2-rank minion". | A 2 with a random suit from Act 1 enabled traits, created fresh (not from the encounter deck). |
| A-25 | §3.2 odds table | With 2 dice the table gives 19% (target 3) and 25% (target 5), but §3.1 rules give 8/36 = 22% (1+2, 2+1, six doubles) and 10/36 = 28%. | **Resolved (KAN-027):** owner approved; table corrected to 22% / 28%. Tests check every table entry. |
| A-26 | Act 1 difficulty vs §12.5 targets | With 3 attempts, lineup 3 and deck 5, Act 1 fights last ~2 turns with ~1 damage, far below the targets. | **Resolved (KAN-033):** owner approved Act 1 = 2 catch attempts, lineup 4, deck 7 (spec updated). Acts 2–3 unchanged. See docs/BALANCE.md. |
| A-27 | P-07 open questions (§15) | The owner accepted Essence and Trophy hands but did not settle the six open questions in `docs/DESIGN_LOG.md`. | Provisional defaults written into §15 (KAN-075): Focus trainer active, Suited pair for Act 1, no Essence from an Elite's second trait, boss hits give 1 Essence (Joker: 1 of each suit), 1 gold per leftover Essence, Pounce costs more. Listed under P-07 Decisions. **Moot (2026-12-21):** Essence was dropped and Trophy hands became the Trophy row (KAN-130). |
| A-28 | Sharpen reroll with 2 dice (§2.3) | "Reroll one die" does not say who picks the die. | **KAN-081:** the owner asked for no die click. The UI rerolls the die whose reroll catches the target on the most faces (ties: the first die) and spins it. The rule is unchanged: a ♠ reroll still changes one die. |
