# Monster's Gambit

A single-player roguelike deck-builder built in Godot 4: roll dice, bend them with playing cards, and catch Monsters across three Acts.

- Rules: [`GAME_DESIGN.md`](GAME_DESIGN.md)
- Roadmap: [`docs/DEVELOPMENT_ROADMAP.md`](docs/DEVELOPMENT_ROADMAP.md) · Board: [`docs/KANBAN.md`](docs/KANBAN.md) · Status: [`docs/PROGRESS.md`](docs/PROGRESS.md)

## Running
- `./play.sh` opens the title screen; `./play.sh 1234` jumps straight into a run with seed 1234. A run is three Acts: map, fights, rewards, shops, rests, treasure and bosses.
- `./simulate.sh [runs] [simple|strong]` runs headless bot runs and prints balance stats (see `docs/BALANCE.md`).
- Open the folder in Godot 4.8+ and press Play.
- Tests: `./run_tests.sh` (needs `godot4` on PATH, or set `GODOT=/path/to/godot`).

Font: Jersey 10 (SIL OFL, see `Assets/fonts/Jersey10-OFL.txt`).

## How to play
1. Click a Monster to target it. Its card shows the number you need; hover for odds and traits.
2. Roll 1 or 2 dice. A total equal to the Monster's number catches it; so does a **Critical**
   (a 6 on one die, or doubles). Aces can only be caught with a Critical.
3. Click hand cards to bend the roll: **Fix** a die to the card's rank (2–6, Aces any face), or use the
   suit power: ♠ reroll/nudge, ♣ Block, ♥ heal, ♦ gold. Each card is used once.
4. **CATCH!** resolves the roll. You get 3 catches per turn; then **End Turn** and every Monster still in
   the lineup hits you for its ⚔ number (Block absorbs first).
5. Clear the lineup and the encounter deck to win the fight. Health carries over between fights.

![Title](docs/images/title_screen.png)
![Combat](docs/images/first_playable.png)
