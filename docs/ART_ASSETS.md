# Art assets – Monsters, bosses, traits

Every Monster is a standard playing card (§4): its **rank** sets its catch number, points and damage, and its
**suit** sets its trait (§4.4). The existing `Assets/Playing Cards/card-*.png` therefore already cover all
Monsters functionally. The art below gives Monsters a creature identity in the same pixel-art style.

All of it is **generated** by `tools/art/generate_art.py` (Python + Pillow), so it can be regenerated,
tweaked, or replaced file-by-file with hand-drawn art using the same names and sizes.

## Style rules (matched to the existing deck)
- Card size **96×144**, 1 px = 1 art pixel, no anti-aliasing, transparent rounded corners like `card-blank.png`.
- Palette = the deck's own colours only:
  - Card/sepia ramp: `#f6dcaf` `#e4c19c` `#c08b4c` `#95714b` `#724930` `#5a2314`
  - Black suits (♠ ♣): `#3f3b93` `#190657` · Red suits (♥ ♦): `#e43b00` `#bf1929`
- Layout: rank/suit indices top-left and bottom-right (copied from the matching card), a framed portrait
  in the centre at the same position as the J/Q/K portraits (x 19–79, y 19–124).
- Creatures are drawn in the sepia ramp with suit-colour accents, lit from the top-left, 1 px dark outline.

## Creature families (suit = trait)
| Suit | Trait | Family | Look |
|---|---|---|---|
| ♠ | Fierce | Prowlers | Fanged four-legged predators; spikes along the back grow with rank |
| ♣ | Armored | Shellbacks | Domed, plated beetle/tortoise creatures |
| ♥ | Regenerate | Bloomslimes | Slimes sprouting leaves, a heart core |
| ♦ | Treasure | Gemlings | Faceted crystal creatures carrying gems |

Every number card's creature carries **as many suit-coloured marks as its rank** (a 7♦ Gemling has 7 gems),
so the rank reads from the art as well as the index. J / Q / K wear a cap / tiara / crown; Aces are the
largest "legendary" form of their family.

## File list

### 1. Boss cards (KAN-028) – `Assets/Monsters/bosses/`
| File | Boss | Spec |
|---|---|---|
| `boss-king-of-beasts.png` | Act 1 boss, K♠ | §9.2 |
| `boss-witch-queen.png` | Act 2 boss, Q♥ | §9.3 |
| `boss-joker.png` | Act 3 final boss | §9.4 |

### 2. Trait icons (KAN-028) – `Assets/Monsters/traits/`, 16×16
| File | Trait |
|---|---|
| `trait-fierce.png` | ♠ +1 damage |
| `trait-armored.png` | ♣ needs 2 catches |
| `trait-regenerate.png` | ♥ returns a caught Monster |
| `trait-treasure.png` | ♦ gold when caught |

### 3. Overlays (KAN-028) – `Assets/Monsters/overlays/`, 96×144, transparent
| File | Used for |
|---|---|
| `overlay-armor-broken.png` | Armored Monster after its first catch (§4.4) |
| `overlay-cursed.png` | Player card cursed by the Witch Queen (§9.3) |
| `overlay-elite.png` | Elite Monster frame (face card with two traits, §5.3) |

### 4. Monster cards (KAN-029) – `Assets/Monsters/cards/`, 52 files
`monster-{suit}-{rank}.png` with suit ∈ `spades clubs hearts diamonds` and rank `1` (Ace), `2`–`10`,
`11` (J), `12` (Q), `13` (K) – the same numbering as `Assets/Playing Cards/`.

Which cards can appear as Monsters (from `data/balance.json` rank pools):

| Act | Ranks | Cards |
|---|---|---|
| 1 – The Wilderness | 2–8 | 28 |
| 2 – The Cursed Forest | 4–10, J | 32 |
| 3 – The Monster Realm | 6–10, J, Q, K, A | 36 |
| All Acts | 2–A | 52 |

Elites (J/Q/K) reuse their monster card plus `overlay-elite.png`.

## Previews
![Boss cards](images/art_bosses.png)

![Trait icons](images/art_traits.png)

![Monster cards](images/art_monster_cards.png)

## Fallback
The UI uses `Assets/Monsters/cards/monster-*.png` when present and the plain playing card otherwise, so
any file can be removed or replaced independently.

## Regenerating
```
python3 tools/art/generate_art.py            # writes Assets/Monsters/**
python3 tools/art/generate_art.py --preview  # also writes build/art_preview.png contact sheet
```

## Audio (KAN-025)

All audio is original and generated procedurally by `tools/audio/generate_audio.py` (numpy only; the output is deterministic). Regenerate with `python3 tools/audio/generate_audio.py`.

| File | Used for |
|---|---|
| `Assets/Audio/sfx/roll.wav` | dice roll |
| `sfx/card.wav` | card played |
| `sfx/click.wav` | map node / menu confirm |
| `sfx/catch.wav`, `sfx/critical.wav` | Exact catch / Critical catch |
| `sfx/miss.wav` | missed catch, failed purchase |
| `sfx/hit.wav`, `sfx/block.wav`, `sfx/heal.wav`, `sfx/coin.wav` | damage, Guard, Mend, gold |
| `sfx/curse.wav` | Witch Queen curse |
| `sfx/coin_flip.wav` | KAN-102 Lucky Coin: thumb flick, then 0.95 s of air as the coin spins (the toss animation matches it) |
| `sfx/coin_heads.wav`, `sfx/coin_tails.wav` | the coin lands: pass jingle (heads, Critical) / fail droop (tails); they replace the critical / miss sound for that catch |
| `sfx/victory.wav`, `sfx/defeat.wav` | encounter won / run lost |
| `Assets/Audio/music/<set>/{main,combat,boss,calm}.ogg` | KAN-093/094 soundtrack: four original sets (lounge, velvet, drift, jackpot), each one theme in four equal-length mixes. `data/music.json` chooses the file per screen. Ratings and details: `docs/MUSIC.md`. Made by `tools/audio/generate_music.py`. |

Volumes (Master / Music / SFX) and fullscreen live in `user://settings.cfg`, edited from the **Settings** button in the top-right corner.

## Lucky Coin (KAN-102)

`Assets/coin/coin_{heads,tails,edge}.png` (128 px) are drawn at 16 px in the dice's style and palette (near-black outline, light rim top-left, dark rim bottom-right, the yellow die's colours) and scaled 8× like `Assets/dice/faces_128px`. Heads carries a crown, tails a crescent moon; `edge` is the coin seen side-on, shown mid-flip. Made by `python3 tools/art/generate_coins.py`.

## Rule cards (KAN-032)

`Assets/Rules/rule-card-{spades,clubs,hearts,diamonds}.png` are 144×216 frames: 1.5× a playing card, 9-sliced from `card-blank.png` so the edges and stripes match the deck. Each has a suit-coloured title banner and corner pips cut from that suit's Ace. The rules text is not baked into the images. The game draws it with the Jersey 10 pixel font from live config values (`scripts/ui/rules_book.gd`), so the rules shown always match the rules played. Regenerate with `python3 tools/art/generate_art.py --only rules`.
