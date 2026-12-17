# Relic combinations: success rates (KAN-107)

Strong bot. "Win" = share of runs won when the relic(s) are held **from the start of the run** (the worst case: in real runs they arrive later). "Held" = share of ordinary runs (relics found during play, 600 runs) that hold the relic or pair entering Act 3 and when the final boss fight starts.

- Ordinary runs: **78.0% wins**. Each table below has its own no-relic baseline on its own seeds; compare within a table.
- Simple bot (a new player): 25.5% wins (200 runs).
- Highest pair: **93.5%** when held from the start.
- Noise: run counts are in brackets; 60 runs is about ±6 points, 100 runs ±5, 200 runs ±3.

### Why max health is 44 (KAN-107)
KAN-107 tried lowering max health to 36 so a strong pair would stand out against a 50/50 base. The strong bot dropped to 52% wins, and at that setting a pair winning 80%+ turned up in 18% of runs entering Act 3. But the simple bot fell to 11%, with 25% of its runs dying in Act 2, and the owner lost three playtest runs in a row in Act 2. The 50/50 target is for a person, not for the near-perfect strong bot, so max health went back to 44.

| Max health | Strong bot wins | Strong bot dies in Act 2 | Simple bot wins | Simple bot dies in Act 2 |
|---|---|---|---|---|
| 36 | 52% | 6% | 11% | 25% |
| 40 | 65–75% | 3% | 18.5% | 19% |
| 42 | 77.5% | 2% | 22% | 18% |
| **44** | **78%** | **1%** | **25.5%** | **11.5%** |

At 44, the strong bot's base is high, so almost every run holds some pair that wins 90%+ *for the strong bot* (table below). A pair's lift over the no-relic baseline is the fairer measure: the highest is about +16 points over the no-relic baseline, and no pair reaches 95%. The KAN-107 health-36 tables are kept in `docs/BALANCE.md`.

- Pairs that share a kind tag are never offered together, so they are not listed (see the end).

## Single relics

| Relic | Rarity | Win | vs no relic | Held entering Act 3 | Held at final boss |
|---|---|---|---|---|---|
| Steady Hand | rare | 86% (100) | +9 | 5% | 6% |
| Thick Shell | uncommon | 85% (100) | +8 | 18% | 25% |
| Spiked Collar | uncommon | 85% (100) | +8 | 22% | 29% |
| Hourglass | uncommon | 85% (100) | +8 | 14% | 20% |
| Leech Fang | uncommon | 84% (100) | +7 | 25% | 34% |
| Iron Hide | uncommon | 83% (100) | +6 | 10% | 13% |
| Glass Charm | common | 83% (100) | +6 | 40% | 46% |
| Loaded Die | uncommon | 79% (100) | +2 | 20% | 37% |
| Whetstone | common | 79% (100) | +2 | 34% | 47% |
| Copper Tooth | common | 79% (100) | +2 | 53% | 58% |
| Tortoise Charm | common | 79% (100) | +2 | 61% | 61% |
| Merchant's Token | common | 79% (100) | +2 | 43% | 50% |
| Lucky Coin | common | 78% (100) | +1 | 20% | 30% |
| Deep Pockets | rare | 78% (100) | +1 | 6% | 16% |
| Bandage Roll | uncommon | 77% (100) | +0 | 21% | 27% |
| Heavy Satchel | common | 77% (100) | +0 | 15% | 23% |
| Trophy Case | common | 75% (100) | -2 | 33% | 44% |
| Near Miss | rare | 73% (100) | -4 | 1% | 14% |

## Every pair

No relic on the same seeds as this table: 85.0% (60 runs).

How often runs find a strong pair by luck (any pair at or above the line, held from the start):

| Pair wins at least | Pairs | Runs holding one entering Act 3 | …at the final boss |
|---|---|---|---|
| 90% | 74 | 96.0% | 87.0% |
| 85% | 109 | 98.7% | 87.2% |
| 80% | 129 | 98.8% | 87.2% |
| 75% | 140 | 98.8% | 87.2% |
| 70% | 140 | 98.8% | 87.2% |

"Won when found" = win rate of the ordinary runs that found the pair before Act 3 (shown when at least 15 runs did; it is lower than "win" because the pair arrives mid-run).

| # | Pair | Win if held from start (runs) | vs no relic | Found by Act 3 | Found by final boss | Won when found |
|---|---|---|---|---|---|---|
| 1 | Steady Hand + Bandage Roll | 93.5% (200) | +8.5 | 1.0% | 2.2% | – |
| 2 | Trophy Case + Merchant's Token | 93.3% (60) | +8.3 | 14.8% | 24.0% | 78% (89) |
| 3 | Tortoise Charm + Spiked Collar | 93.3% (60) | +8.3 | 13.2% | 20.7% | 81% (79) |
| 4 | Tortoise Charm + Leech Fang | 93.3% (60) | +8.3 | 15.0% | 23.5% | 79% (90) |
| 5 | Thick Shell + Tortoise Charm | 93.3% (60) | +8.3 | 10.7% | 17.0% | 89% (64) |
| 6 | Thick Shell + Merchant's Token | 93.3% (60) | +8.3 | 6.5% | 14.7% | 92% (39) |
| 7 | Steady Hand + Tortoise Charm | 93.3% (60) | +8.3 | 3.7% | 5.2% | 86% (22) |
| 8 | Lucky Coin + Steady Hand | 93.3% (60) | +8.3 | 1.2% | 3.3% | – |
| 9 | Loaded Die + Whetstone | 93.3% (60) | +8.3 | 6.7% | 19.7% | 88% (40) |
| 10 | Loaded Die + Steady Hand | 93.3% (60) | +8.3 | 0.3% | 2.3% | – |
| 11 | Loaded Die + Spiked Collar | 93.3% (60) | +8.3 | 3.5% | 11.7% | 86% (21) |
| 12 | Loaded Die + Hourglass | 93.3% (60) | +8.3 | 2.7% | 8.0% | 94% (16) |
| 13 | Loaded Die + Glass Charm | 93.3% (60) | +8.3 | 9.3% | 19.2% | 84% (56) |
| 14 | Loaded Die + Copper Tooth | 93.3% (60) | +8.3 | 10.0% | 24.8% | 83% (60) |
| 15 | Iron Hide + Steady Hand | 93.3% (60) | +8.3 | 0.3% | 1.2% | – |
| 16 | Iron Hide + Glass Charm | 93.3% (60) | +8.3 | 5.7% | 7.8% | 82% (34) |
| 17 | Iron Hide + Copper Tooth | 93.3% (60) | +8.3 | 5.5% | 9.2% | 73% (33) |
| 18 | Glass Charm + Bandage Roll | 93.3% (60) | +8.3 | 8.7% | 14.2% | 77% (52) |
| 19 | Trophy Case + Steady Hand | 93.0% (200) | +8.0 | 2.7% | 4.3% | 88% (16) |
| 20 | Leech Fang + Hourglass | 93.0% (200) | +8.0 | 3.0% | 7.3% | 83% (18) |
| 21 | Iron Hide + Leech Fang | 93.0% (200) | +8.0 | 2.5% | 5.7% | 93% (15) |
| 22 | Glass Charm + Leech Fang | 93.0% (200) | +8.0 | 10.7% | 18.3% | 83% (64) |
| 23 | Thick Shell + Leech Fang | 92.5% (200) | +7.5 | 2.7% | 8.8% | 100% (16) |
| 24 | Steady Hand + Copper Tooth | 92.5% (200) | +7.5 | 2.3% | 5.0% | – |
| 25 | Bandage Roll + Hourglass | 92.0% (200) | +7.0 | 2.7% | 6.5% | 75% (16) |
| 26 | Whetstone + Steady Hand | 91.7% (60) | +6.7 | 2.3% | 5.2% | – |
| 27 | Whetstone + Bandage Roll | 91.7% (60) | +6.7 | 6.5% | 13.7% | 74% (39) |
| 28 | Trophy Case + Spiked Collar | 91.7% (60) | +6.7 | 6.8% | 12.8% | 83% (41) |
| 29 | Thick Shell + Copper Tooth | 91.7% (60) | +6.7 | 7.3% | 15.5% | 89% (44) |
| 30 | Steady Hand + Merchant's Token | 91.7% (60) | +6.7 | 1.7% | 3.8% | – |
| 31 | Merchant's Token + Spiked Collar | 91.7% (60) | +6.7 | 10.2% | 15.7% | 82% (61) |
| 32 | Merchant's Token + Leech Fang | 91.7% (60) | +6.7 | 9.5% | 19.3% | 82% (57) |
| 33 | Loaded Die + Tortoise Charm | 91.7% (60) | +6.7 | 12.0% | 25.3% | 82% (72) |
| 34 | Loaded Die + Lucky Coin | 91.7% (60) | +6.7 | 5.2% | 13.2% | 81% (31) |
| 35 | Loaded Die + Leech Fang | 91.7% (60) | +6.7 | 5.0% | 15.2% | 83% (30) |
| 36 | Loaded Die + Iron Hide | 91.7% (60) | +6.7 | 2.7% | 6.3% | 75% (16) |
| 37 | Iron Hide + Merchant's Token | 91.7% (60) | +6.7 | 5.8% | 7.8% | 71% (35) |
| 38 | Iron Hide + Deep Pockets | 91.7% (60) | +6.7 | 0.8% | 3.0% | – |
| 39 | Iron Hide + Bandage Roll | 91.7% (60) | +6.7 | 1.3% | 3.8% | – |
| 40 | Heavy Satchel + Leech Fang | 91.7% (60) | +6.7 | 4.5% | 10.0% | 74% (27) |
| 41 | Deep Pockets + Leech Fang | 91.7% (60) | +6.7 | 2.0% | 6.7% | – |
| 42 | Deep Pockets + Hourglass | 91.7% (60) | +6.7 | 0.7% | 3.0% | – |
| 43 | Copper Tooth + Spiked Collar | 91.7% (60) | +6.7 | 12.8% | 19.8% | 82% (77) |
| 44 | Bandage Roll + Copper Tooth | 91.7% (60) | +6.7 | 12.5% | 19.5% | 73% (75) |
| 45 | Loaded Die + Merchant's Token | 91.5% (200) | +6.5 | 9.0% | 21.8% | 78% (54) |
| 46 | Deep Pockets + Spiked Collar | 91.5% (200) | +6.5 | 0.5% | 5.2% | – |
| 47 | Whetstone + Thick Shell | 91.0% (200) | +6.0 | 6.2% | 13.2% | 84% (37) |
| 48 | Trophy Case + Thick Shell | 91.0% (200) | +6.0 | 6.8% | 13.5% | 93% (41) |
| 49 | Thick Shell + Bandage Roll | 91.0% (200) | +6.0 | 3.2% | 8.2% | 84% (19) |
| 50 | Copper Tooth + Leech Fang | 91.0% (200) | +6.0 | 12.5% | 22.8% | 83% (75) |
| 51 | Iron Hide + Thick Shell | 90.5% (200) | +5.5 | 0.8% | 3.5% | – |
| 52 | Heavy Satchel + Spiked Collar | 90.5% (200) | +5.5 | 3.3% | 8.3% | 90% (20) |
| 53 | Whetstone + Spiked Collar | 90.0% (60) | +5.0 | 8.2% | 16.3% | 84% (49) |
| 54 | Whetstone + Merchant's Token | 90.0% (60) | +5.0 | 15.0% | 27.3% | 87% (90) |
| 55 | Whetstone + Leech Fang | 90.0% (60) | +5.0 | 9.5% | 19.3% | 82% (57) |
| 56 | Whetstone + Hourglass | 90.0% (60) | +5.0 | 5.0% | 10.8% | 90% (30) |
| 57 | Whetstone + Copper Tooth | 90.0% (60) | +5.0 | 16.5% | 30.5% | 81% (99) |
| 58 | Trophy Case + Copper Tooth | 90.0% (60) | +5.0 | 16.2% | 28.3% | 80% (97) |
| 59 | Tortoise Charm + Merchant's Token | 90.0% (200) | +5.0 | 25.7% | 34.7% | 80% (154) |
| 60 | Thick Shell + Hourglass | 90.0% (60) | +5.0 | 3.0% | 7.2% | 100% (18) |
| 61 | Thick Shell + Glass Charm | 90.0% (60) | +5.0 | 8.8% | 15.0% | 89% (53) |
| 62 | Steady Hand + Leech Fang | 90.0% (60) | +5.0 | 1.2% | 3.0% | – |
| 63 | Spiked Collar + Leech Fang | 90.0% (60) | +5.0 | 2.8% | 10.0% | 94% (17) |
| 64 | Spiked Collar + Hourglass | 90.0% (60) | +5.0 | 2.5% | 6.5% | 87% (15) |
| 65 | Merchant's Token + Hourglass | 90.0% (60) | +5.0 | 6.0% | 11.0% | 86% (36) |
| 66 | Lucky Coin + Leech Fang | 90.0% (60) | +5.0 | 5.3% | 14.2% | 84% (32) |
| 67 | Loaded Die + Trophy Case | 90.0% (60) | +5.0 | 6.2% | 18.2% | 81% (37) |
| 68 | Loaded Die + Thick Shell | 90.0% (60) | +5.0 | 2.8% | 11.3% | 100% (17) |
| 69 | Loaded Die + Deep Pockets | 90.0% (60) | +5.0 | 0.7% | 6.3% | – |
| 70 | Loaded Die + Bandage Roll | 90.0% (60) | +5.0 | 2.3% | 9.8% | – |
| 71 | Heavy Satchel + Hourglass | 90.0% (60) | +5.0 | 3.2% | 6.5% | 95% (19) |
| 72 | Glass Charm + Merchant's Token | 90.0% (60) | +5.0 | 16.8% | 27.0% | 81% (101) |
| 73 | Glass Charm + Copper Tooth | 90.0% (60) | +5.0 | 19.2% | 29.3% | 76% (115) |
| 74 | Copper Tooth + Hourglass | 90.0% (60) | +5.0 | 7.0% | 13.7% | 81% (42) |
| 75 | Copper Tooth + Tortoise Charm | 89.5% (200) | +4.5 | 29.0% | 39.2% | 72% (174) |
| 76 | Trophy Case + Iron Hide | 89.0% (200) | +4.0 | 3.8% | 6.2% | 70% (23) |
| 77 | Copper Tooth + Merchant's Token | 89.0% (200) | +4.0 | 21.7% | 32.3% | 74% (130) |
| 78 | Trophy Case + Leech Fang | 88.3% (60) | +3.3 | 9.3% | 18.5% | 82% (56) |
| 79 | Trophy Case + Bandage Roll | 88.3% (60) | +3.3 | 6.3% | 13.2% | 76% (38) |
| 80 | Thick Shell + Near Miss | 88.3% (60) | +3.3 | 0.0% | 4.2% | – |
| 81 | Steady Hand + Near Miss | 88.3% (60) | +3.3 | 0.0% | 1.5% | – |
| 82 | Lucky Coin + Thick Shell | 88.3% (60) | +3.3 | 3.8% | 8.7% | 96% (23) |
| 83 | Lucky Coin + Hourglass | 88.3% (60) | +3.3 | 2.5% | 5.7% | 80% (15) |
| 84 | Leech Fang + Near Miss | 88.3% (60) | +3.3 | 0.5% | 5.5% | – |
| 85 | Iron Hide + Heavy Satchel | 88.3% (60) | +3.3 | 1.2% | 2.7% | – |
| 86 | Glass Charm + Tortoise Charm | 88.3% (60) | +3.3 | 24.3% | 32.3% | 76% (146) |
| 87 | Deep Pockets + Tortoise Charm | 88.3% (60) | +3.3 | 2.3% | 9.0% | – |
| 88 | Deep Pockets + Thick Shell | 88.3% (60) | +3.3 | 0.8% | 5.0% | – |
| 89 | Bandage Roll + Tortoise Charm | 88.3% (60) | +3.3 | 12.7% | 18.8% | 75% (76) |
| 90 | Bandage Roll + Spiked Collar | 88.3% (60) | +3.3 | 5.3% | 10.2% | 81% (32) |
| 91 | Bandage Roll + Merchant's Token | 88.3% (60) | +3.3 | 9.0% | 16.2% | 74% (54) |
| 92 | Whetstone + Iron Hide | 87.5% (200) | +2.5 | 3.5% | 7.2% | 71% (21) |
| 93 | Iron Hide + Spiked Collar | 87.0% (200) | +2.0 | 1.5% | 3.7% | – |
| 94 | Whetstone + Trophy Case | 86.7% (60) | +1.7 | 10.5% | 25.0% | 89% (63) |
| 95 | Lucky Coin + Spiked Collar | 86.7% (60) | +1.7 | 4.7% | 10.0% | 86% (28) |
| 96 | Lucky Coin + Deep Pockets | 86.7% (60) | +1.7 | 1.0% | 5.8% | – |
| 97 | Lucky Coin + Bandage Roll | 86.7% (60) | +1.7 | 3.7% | 9.0% | 77% (22) |
| 98 | Iron Hide + Hourglass | 86.7% (60) | +1.7 | 0.5% | 1.5% | – |
| 99 | Deep Pockets + Copper Tooth | 86.7% (60) | +1.7 | 3.5% | 10.8% | 81% (21) |
| 100 | Trophy Case + Tortoise Charm | 85.5% (200) | +0.5 | 19.8% | 31.2% | 86% (119) |
| 101 | Whetstone + Tortoise Charm | 85.0% (200) | +0.0 | 19.8% | 32.5% | 82% (119) |
| 102 | Trophy Case + Heavy Satchel | 85.0% (60) | +0.0 | 4.8% | 11.7% | 86% (29) |
| 103 | Trophy Case + Glass Charm | 85.0% (60) | +0.0 | 13.8% | 22.3% | 84% (83) |
| 104 | Trophy Case + Deep Pockets | 85.0% (60) | +0.0 | 1.7% | 8.7% | – |
| 105 | Tortoise Charm + Hourglass | 85.0% (60) | +0.0 | 10.0% | 14.5% | 90% (60) |
| 106 | Spiked Collar + Near Miss | 85.0% (60) | +0.0 | 0.7% | 4.3% | – |
| 107 | Lucky Coin + Heavy Satchel | 85.0% (60) | +0.0 | 2.7% | 8.0% | 88% (16) |
| 108 | Lucky Coin + Copper Tooth | 85.0% (60) | +0.0 | 11.5% | 20.2% | 68% (69) |
| 109 | Loaded Die + Heavy Satchel | 85.0% (60) | +0.0 | 4.0% | 10.5% | 75% (24) |
| 110 | Trophy Case + Hourglass | 83.3% (60) | -1.7 | 4.7% | 10.5% | 86% (28) |
| 111 | Lucky Coin + Merchant's Token | 83.3% (60) | -1.7 | 8.0% | 17.5% | 75% (48) |
| 112 | Hourglass + Near Miss | 83.3% (60) | -1.7 | 0.2% | 3.2% | – |
| 113 | Heavy Satchel + Copper Tooth | 83.3% (60) | -1.7 | 9.3% | 16.5% | 82% (56) |
| 114 | Glass Charm + Spiked Collar | 83.3% (60) | -1.7 | 8.0% | 15.2% | 83% (48) |
| 115 | Glass Charm + Near Miss | 83.3% (60) | -1.7 | 0.7% | 8.2% | – |
| 116 | Deep Pockets + Near Miss | 83.3% (60) | -1.7 | 0.0% | 2.5% | – |
| 117 | Deep Pockets + Merchant's Token | 83.3% (60) | -1.7 | 2.3% | 8.8% | – |
| 118 | Deep Pockets + Bandage Roll | 83.3% (60) | -1.7 | 1.0% | 4.8% | – |
| 119 | Whetstone + Heavy Satchel | 81.7% (60) | -3.3 | 5.5% | 12.3% | 82% (33) |
| 120 | Whetstone + Glass Charm | 81.7% (60) | -3.3 | 12.2% | 22.2% | 78% (73) |
| 121 | Lucky Coin + Whetstone | 81.7% (60) | -3.3 | 6.2% | 16.0% | 92% (37) |
| 122 | Lucky Coin + Iron Hide | 81.7% (60) | -3.3 | 1.7% | 4.5% | – |
| 123 | Iron Hide + Near Miss | 81.7% (60) | -3.3 | 0.2% | 1.3% | – |
| 124 | Heavy Satchel + Tortoise Charm | 81.7% (60) | -3.3 | 10.7% | 17.3% | 81% (64) |
| 125 | Heavy Satchel + Near Miss | 81.7% (60) | -3.3 | 0.2% | 3.8% | – |
| 126 | Heavy Satchel + Merchant's Token | 81.7% (60) | -3.3 | 6.7% | 11.8% | 78% (40) |
| 127 | Whetstone + Deep Pockets | 80.0% (60) | -5.0 | 1.7% | 7.7% | – |
| 128 | Lucky Coin + Tortoise Charm | 80.0% (60) | -5.0 | 12.2% | 21.2% | 81% (73) |
| 129 | Loaded Die + Near Miss | 80.0% (60) | -5.0 | 0.2% | 6.8% | – |
| 130 | Thick Shell + Heavy Satchel | 78.3% (60) | -6.7 | 3.2% | 7.8% | 89% (19) |
| 131 | Lucky Coin + Trophy Case | 78.3% (60) | -6.7 | 6.3% | 15.0% | 76% (38) |
| 132 | Lucky Coin + Near Miss | 78.3% (60) | -6.7 | 0.0% | 5.3% | – |
| 133 | Tortoise Charm + Near Miss | 76.7% (60) | -8.3 | 0.8% | 10.7% | – |
| 134 | Lucky Coin + Glass Charm | 76.7% (60) | -8.3 | 7.7% | 16.2% | 85% (46) |
| 135 | Deep Pockets + Glass Charm | 76.7% (60) | -8.3 | 2.2% | 10.2% | – |
| 136 | Copper Tooth + Near Miss | 76.7% (60) | -8.3 | 0.7% | 9.7% | – |
| 137 | Bandage Roll + Near Miss | 76.7% (60) | -8.3 | 0.3% | 5.3% | – |
| 138 | Merchant's Token + Near Miss | 75.0% (60) | -10.0 | 0.3% | 8.8% | – |
| 139 | Heavy Satchel + Bandage Roll | 75.0% (60) | -10.0 | 3.2% | 7.2% | 84% (19) |
| 140 | Glass Charm + Heavy Satchel | 75.0% (60) | -10.0 | 5.7% | 11.8% | 62% (34) |
| 141 | Whetstone + Near Miss | 68.3% (60) | -16.7 | 0.2% | 7.3% | – |
| 142 | Trophy Case + Near Miss | 68.3% (60) | -16.7 | 0.0% | 7.2% | – |

## Never together (same kind)

Iron Hide + Tortoise Charm, Deep Pockets + Steady Hand, Deep Pockets + Heavy Satchel, Steady Hand + Thick Shell, Steady Hand + Glass Charm, Steady Hand + Heavy Satchel, Steady Hand + Spiked Collar, Steady Hand + Hourglass, Thick Shell + Spiked Collar, Glass Charm + Hourglass, Bandage Roll + Leech Fang.
