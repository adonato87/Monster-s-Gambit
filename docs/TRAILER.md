# Cavaldo – trailer plan (KAN-152)

Three trailers for the Steam page, the spec they are exported to, and the gameplay clips each one needs.
Clips come from `tools/trailer_capture.gd` (KAN-153), which tags every clip it keeps; the **Clip** column
below names those tags. The edit itself is KAN-154 and the end card is KAN-176.

## 1. What similar games do

Measured from the trailer files Steam serves for five games in the genre (December 2026):

| Trailer | Length | Average shot | Opens on | Ends on |
|---|---|---|---|---|
| Balatro – store trailer | 38.7 s | ~1.3 s | Awards wall, gameplay from 2 s | Logo + "OUT NOW" |
| Monster Train – Verticality | 61.4 s | ~1.3 s | Gameplay; studio logo only at 7 s | "Wishlist us now on Steam" |
| Inscryption – Trailer | 84 s | – | – | – |
| Slay the Spire – Launch Trailer | 96 s | ~4 s | Key art, then gameplay; press quotes on black | Key art + "Available now" |
| Luck be a Landlord – 1.0 date | 100 s | ~16 s | In-game emails as the story ("Your rent is due") | Logo + release date |

Shot lengths come from ffmpeg scene detection, so they are rough.

What they share:
- No title logo first. The game is on screen within the first seconds, with its interface visible.
- Numbers climbing and big payouts are the money shots.
- Captions are short and on top of gameplay, so the trailer works on mute.
- There is one end card and one call to action.

Steam's own rules ([Steamworks: Trailers](https://partner.steamgames.com/doc/store/trailer)):
- The first trailer should be mostly gameplay, with the interface visible.
- The first two trailers play before the screenshots.
- A viewer in the Discovery Queue may give it under 10 seconds.
- Steam cuts a 6-second microtrailer (six 1-second clips) from the first trailer. It can't be chosen, so every second of trailer A must read on its own.

## 2. Export spec

| | |
|---|---|
| Resolution | 1920 × 1080 (16:9) |
| Frame rate | 60 fps |
| Video | H.264 High profile, yuv420p, 20 Mbps (Steam's preset; the minimum is 5 Mbps) |
| Audio | AAC stereo, 192 kbps, 48 kHz |
| Container | .mp4 (`+faststart`) |
| Poster frame | a 1920×1080 frame from the video, no text |

Encode from the capture's PNG frames and WAV:

```
ffmpeg -framerate 60 -i frames/f_%06d.png -i music.wav \
  -c:v libx264 -profile:v high -pix_fmt yuv420p -b:v 20M -maxrate 24M -bufsize 40M \
  -c:a aac -b:a 192k -ar 48000 -movflags +faststart -shortest cavaldo_trailer.mp4
```

The game draws at 1280×720 and stretches its canvas to the window, so a 1920×1080 window renders
text and shapes sharp. Card textures scale 1.5×: check a captured frame before the edit.

## 3. Music

All music is ours: `tools/audio/generate_music.py` writes every note and sound (no samples). Each theme
has four mixes on one timeline (`calm`, `main`, `combat`, `boss`), so a trailer can rise from calm to
boss inside one song. `--trailer` renders a cut with a cold-open hit, a build, a peak and a clean tail
under the end card (KAN-153).

| Trailer | Theme | Shape |
|---|---|---|
| A | drift (the game's own song) | calm → combat at the first payout → boss for the bosses → tail |
| B | jackpot | combat from the first frame → boss at 24 s → hit on the logo |
| C | lounge | calm under each boss line, a hit as each boss falls |

## 4. Trailer A – "Roll. Bend. Catch." (~75 s, Steam slot 1)

Gameplay first, longer readable clips, for the viewer clicking through to see how it plays.

| Time | Shot | Caption | Clip |
|---|---|---|---|
| 0–4 | A roll at a lineup of card Monsters, a near miss | – | `miss` |
| 4–9 | A card fixes a die, the total matches, CATCH | **Roll. Bend. Catch.** | `fix_catch` |
| 9–16 | Three catches fill the Trophy row; Three of a Kind pays | **Every catch builds a poker hand.** | `trophy_three_of_a_kind` |
| 16–24 | Suit powers: Guard blocks, Mend heals, Loot pays; Monsters hit the block | **Every card has two uses.** | `suit_power`, `enemy_hit` |
| 24–32 | Armored loses its armor; Regenerate pulls a catch back | **Monsters fight back.** | `armor_break`, `regenerate` |
| 32–42 | Map step, a shop buy, a rest Train, a companion nudge in a fight | – | `map`, `shop_buy`, `rest_train`, `companion` |
| 42–55 | King of Beasts, Witch Queen's curse, the Joker's rule break and seal | **Three bosses who change the rules.** | `boss_intro`, `curse`, `rule_break`, `seal` |
| 55–66 | A Straight Flush pays; a near miss saved by a Shift | – | `trophy_straight_flush`, `shift_catch` |
| 66–75 | End card | **Wishlist on Steam** | KAN-176 |

## 5. Trailer B – "Numbers go up" (~40 s, Steam slot 2)

Fast cuts (~1.3 s), almost no explaining: the feeling of the payouts.

| Time | Shot | Clip |
|---|---|---|
| 0–2 | Doubles land, a critical catch, a hard hit on the music | `critical` |
| 2–10 | Catches on the beat; the row pays three times (Pair, Straight, Three of a Kind) | `trophy_*` |
| 10–14 | Caption on gameplay: **A deck of cards. A pair of dice. A row of Monsters.** | `catch` |
| 14–24 | One-second hits: a relic fires, the Lucky Coin flip, a companion levels up, a shop buy, a rule-break banner | `relic`, `coin`, `companion`, `shop_buy`, `rule_break` |
| 24–30 | The same hand in Ember, Frostbite and Spectral; an achievement toast | `vault_look`, `achievement` |
| 30–35 | The biggest payout of the run | `trophy_straight_flush` |
| 35–40 | End card: **Wishlist on Steam** | KAN-176 |

## 6. Trailer C – "The Knight's Die" (~60 s, announcement, Next Fest, social)

A light story told by the bosses, like Luck be a Landlord's emails.

| Time | Shot | Caption | Clip |
|---|---|---|---|
| 0–5 | One die rolls in on black and lands on 6 | **The King of Beasts wants a fair fight.** | `critical` |
| 5–20 | Act 1 into the King; he strikes back each try, falls on a third critical | – | `boss_intro`, `boss_caught` |
| 20–35 | The Witch Queen curses cards; won with suit powers | **The Witch Queen doesn't.** | `curse`, `suit_power` |
| 35–50 | The Joker seals a card and a relic, rule breaks flash, his strike climbs 4, 6, 8; the last critical lands | **The Joker breaks every rule.** | `seal`, `rule_break`, `boss_caught` |
| 50–55 | A new run: deck, a Vault card back, Challenge up | **Then you play again.** | `vault_look`, `title` |
| 55–60 | End card: logo, "the Knight's Die", **Wishlist on Steam** | – | KAN-176 |

## 7. Capturing the clips (KAN-153)

```
# Scan 5 seeds and record up to 3 clips of every tag (1080p60, H.264 High, no sound).
# xvfb-run gives an invisible 1920x1080 screen (still GPU-rendered), so no window pops up and
# Windows can't shrink it; without it, the tool makes its window borderless at 1920x1080.
xvfb-run -a -s "-screen 0 1920x1080x24" godot4 --resolution 1920x1080 --fixed-fps 60 --path . --script tools/trailer_capture.gd -- seed=7 seeds=5

# The same beats again in the Ember deck (runs replay exactly):
godot4 --resolution 1920x1080 --fixed-fps 60 --path . --script tools/trailer_capture.gd -- mode=record look=ember out=$PWD/qa_out/trailer_ember

# Only some tags:   ... -- mode=record tags=trophy_straight_flush,rule_break per_tag=5
# The title screen into a new run (trailer C): add title=1
```

- **Scan:** plays each seed fast through the real screens, paced like a person, using the strong bot's choices. It writes `beats.json`, one entry per beat with its tags and a save from just before it.
- **Record:** reloads each wanted beat (title → Continue), plays it again at normal speed and encodes `clips/NNN_<tag>.mp4`. `clips.csv` lists each clip's tags, length, seed, Act and node.
- **Clips are silent:** frames render at a fixed rate, not real time. The edit lays the trailer music and the SFX from `Assets/Audio/sfx` under them.
- **Speed:** about 10 minutes to scan a seed, and about a minute to record each clip.
- **Music:** `python3 tools/audio/generate_music.py --trailer A B C` writes `build/trailer_music/trailer_X.wav` (48 kHz) and a cue sheet of the bar-snapped cut times.

## 8. The edit (KAN-154)

```
python3 tools/trailer_edit.py A B C --sheet   # -> build/trailers/cavaldo_trailer_X.mp4 (+ sheet_X.png)
```

- **Edit lists:** `tools/trailer_edit.py` holds one edit list per trailer: shot start (in bars of its music cut), clip, in-point, and the captions. Cuts land on bar lines, so they hit the beat and the music's section changes. A shot shorter than its slot holds on its last frame.
- **Captions:** Jersey10, cream with an ink outline, on a soft dark band in the lower third. That keeps them clear of the game's own payout banners in the middle of the screen.
- **End card:** a stand-in until KAN-176. The wordmark is rendered alone by `tools/trailer_logo.gd`, then the game's tagline and "WISHLIST ON STEAM" on the title's dark purple.
- **Output:** each file is checked against the spec (H.264 High, 1920×1080, 60 fps, ~17 Mbps, AAC-LC 48 kHz stereo 192 kbps, faststart). Lengths are exactly 75, 40 and 60 s.

## 9. Open points

- **Title:** the end card waits on name vetting (KAN-150). That's why KAN-176 depends on it and the scripts don't.
- **Art at 1.5×:** check card textures in a 1080p frame before the edit.
- **Press quotes or awards:** none yet. Slay the Spire and Balatro open on them; add them after launch.
- **Demo:** Balatro's marketing says the demo did more than any trailer. Pair trailer C with the Act 1 demo (KAN-167).
