# Kanban board

> Generated from `docs/backlog.json` by `tools/update_board.py`. Do not edit by hand.

## BACKLOG (19)

**KAN-146 – Outside playtest: 5–10 new players, 20-run content check (is there still new stuff?), findings → tasks**  
Status: BACKLOG · Spec: §12.5  
Depends on: KAN-145, KAN-073  

**KAN-148 – Release: replace any asset without a clear license**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-147  

**KAN-149 – Release: credits screen + third-party licenses file shipped in every build**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-147  

**KAN-151 – Release: logo, key art and store capsule images (all Steam/itch sizes)**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-150  

**KAN-155 – Release: store screenshots and GIFs from scripted scenes**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-140, KAN-151  

**KAN-156 – Release: store page copy – short/long description, tags, feature list**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-150  

**KAN-157 – Release: Steam page + itch page setup (coming soon)**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-151, KAN-155, KAN-156  

**KAN-158 – Release: press kit (fact sheet, logos, screenshots, trailer link)**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-154, KAN-155  

**KAN-167 – Release: demo build (Act 1 only) for Next Fest / itch**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-157  

**KAN-168 – Release: price, release date and launch discount plan**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-146  

**KAN-169 – Release: release candidate QA – full QA bot + manual run on every platform**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-146, KAN-148, KAN-149, KAN-164, KAN-165  

**KAN-170 – Release: launch checklist and day-one patch plan**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-169, KAN-168  

**KAN-176 – Release: Trailer end screen script: in-engine end card scene (logo, tagline, Wishlist on Steam, platform marks, release date slot) recorded to the trailer spec; final title from name vetting**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-153, KAN-150  

**KAN-178 – Release: Steamworks setup (owner) – app fee, tax/bank forms, app + demo app IDs, store page lead time, SteamPipe depot upload in export.sh**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-150  

**KAN-179 – Release: Steam demo – separate demo app with its own page, Act 1 build uploaded via SteamPipe, Valve build review, wishlist button in the demo's end screen**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-167, KAN-178, KAN-177, KAN-166  

**KAN-180 – Release: Steam Next Fest – pick the festival, register before its deadline, demo live in time, livestream/broadcast plan, demo update during the fest**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-179  

**KAN-181 – Release: creator outreach with the demo – list of YouTube/Twitch creators who cover Balatro-likes and dice/deckbuilders, email template, Steam Curator Connect + Keymailer/Lurkit listing**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-179, KAN-158  

**KAN-182 – Release: launch key campaign – Steam keys to creators near release ('you liked X, my game is Y'), reseller vetting, key tracking sheet**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-181, KAN-168  

**KAN-183 – Release (optional): private itch.io test build for a few friends before the public Steam demo**  
Status: BACKLOG · Spec: §18  
Depends on: KAN-177, KAN-166  

## TO DO (14)

**KAN-074 – Playtest round 5: progression systems (bugs → own tasks)**  
Status: TO DO · Spec: §13 §14  
Depends on: KAN-069, KAN-072, KAN-073  

**KAN-145 – Playtest round 7: Vault prices and achievements (bugs → own tasks)**  
Status: TO DO · Spec: §16 §17  
Depends on: KAN-138, KAN-140, KAN-143, KAN-144  

**KAN-147 – Release: asset license audit – fonts (Jersey10 OFL), every music track incl. build/music_preview, SFX, art, shaders**  
Status: TO DO · Spec: §18  

**KAN-150 – Release: name vetting for 'Cavaldo' (stores, trademarks, domains, sound-alikes) → final title**  
Status: TO DO · Spec: §18  

**KAN-159 – Release: gamepad support and Steam Deck verification pass**  
Status: TO DO · Spec: §18  

**KAN-160 – Release: Steam achievements hookup (mirror §17)**  
Status: TO DO · Spec: §18 §17  
Depends on: KAN-142  

**KAN-161 – Release: cloud saves (profile, Vault, run save) + save-version migration tests**  
Status: TO DO · Spec: §18  
Depends on: KAN-137  

**KAN-162 – Release: accessibility pass – colorblind suit marks, text size, reduced motion, rebindable keys**  
Status: TO DO · Spec: §18  

**KAN-163 – Release: localization decision (English only vs. strings table)**  
Status: TO DO · Spec: §18  

**KAN-164 – Release: performance and compatibility – min-spec PC, web, Mac, Linux, high-DPI/ultrawide**  
Status: TO DO · Spec: §18  

**KAN-165 – Release: Windows code signing + macOS notarization in export.sh**  
Status: TO DO · Spec: §18  

**KAN-166 – Release: crash/error log capture and a 'report a bug' path**  
Status: TO DO · Spec: §18  

**KAN-172 – Clean up stray playtest output (qa_out: full, verify_base, pilot, kan130b/c, trophy_playtest) and keep it tidy**  
Status: TO DO · Spec: -  

**KAN-177 – Release: Display options: window size presets up to 4K (fit to monitor, remembered), Windowed/Borderless/Fullscreen + VSync, optional pixel-perfect scaling, CRT scanlines tied to the game canvas (not screen pixels); verify at 720p/1080p/1440p/4K (Xvfb captures + NVIDIA DSR)**  
Status: TO DO · Spec: §12  

## IN PROGRESS (0)

_empty_

## TESTING (0)

_empty_

## PR OPEN (3)

**KAN-152 – Release: trailer – script and storyboard (hook, Trophy row, bosses, Vault)**  
Status: PR OPEN · Spec: §18  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/165  

**KAN-153 – Release: trailer capture tooling – scripted seeds/replays recorded at 1080p/4K**  
Status: PR OPEN · Spec: §18  
Depends on: KAN-152  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/166  

**KAN-154 – Release: trailer edit, music, end card**  
Status: PR OPEN · Spec: §18  
Depends on: KAN-153  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/167  

## COMPLETE (142)

**KAN-001 – Project structure, docs, Kanban, headless test runner**  
Status: COMPLETE · Spec: §12  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/1  

**KAN-002 – Seeded RNG**  
Status: COMPLETE · Spec: §12.2  
Depends on: KAN-001  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/4  

**KAN-003 – Config loader + data/balance.json**  
Status: COMPLETE · Spec: §12.3  
Depends on: KAN-001  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/3 (merged into KAN-002 branch; reaches main via #5)  

**KAN-004 – Card model & value tables**  
Status: COMPLETE · Spec: §2.1 §2.2  
Depends on: KAN-003  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/5  

**KAN-005 – Dice & catch resolution + odds enumeration tests**  
Status: COMPLETE · Spec: §3.1 §3.2  
Depends on: KAN-004  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/6  

**KAN-006 – Player deck piles (draw/discard/reshuffle)**  
Status: COMPLETE · Spec: §3 §2.4  
Depends on: KAN-002, KAN-004  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/7  

**KAN-007 – Card play: Fix & suit powers**  
Status: COMPLETE · Spec: §2.3  
Depends on: KAN-005, KAN-006  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/11  

**KAN-008 – Monster model, traits & intents**  
Status: COMPLETE · Spec: §4  
Depends on: KAN-004  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/17  

**KAN-009 – Combat state machine**  
Status: COMPLETE · Spec: §3 §7  
Depends on: KAN-007, KAN-008  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/18  

**KAN-010 – Encounter generation (normal/elite)**  
Status: COMPLETE · Spec: §5.1 §5.3  
Depends on: KAN-008, KAN-002  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/19  

**KAN-011 – Relic system & 8 relics**  
Status: COMPLETE · Spec: §10  
Depends on: KAN-009  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/23  

**KAN-012 – Bosses (King of Beasts, Witch Queen, Joker)**  
Status: COMPLETE · Spec: §9  
Depends on: KAN-009, KAN-010  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/25  

**KAN-013 – Rewards & card draft**  
Status: COMPLETE · Spec: §5.2 §6.1 §6.2  
Depends on: KAN-009  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/26  

**KAN-014 – Map generation**  
Status: COMPLETE · Spec: §8  
Depends on: KAN-002, KAN-003  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/27  

**KAN-015 – Shop, Rest, Treasure nodes & card upgrades**  
Status: COMPLETE · Spec: §6.3-§6.6  
Depends on: KAN-011, KAN-013  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/28  

**KAN-016 – Run lifecycle, act progression, summaries**  
Status: COMPLETE · Spec: §11  
Depends on: KAN-012, KAN-014, KAN-015  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/29  

**KAN-017 – Headless simulator + simple & strong bots**  
Status: COMPLETE · Spec: §12.4 §12.5  
Depends on: KAN-016  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/30  

**KAN-018 – UI foundation: theme, font, asset registry, scene flow**  
Status: COMPLETE · Spec: §12.1  
Depends on: KAN-016  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/31  

**KAN-019 – Combat screen**  
Status: COMPLETE · Spec: §3  
Depends on: KAN-018  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/35  

**KAN-020 – Map screen**  
Status: COMPLETE · Spec: §8  
Depends on: KAN-018  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/32  

**KAN-021 – Reward / Shop / Rest / Treasure screens**  
Status: COMPLETE · Spec: §5.2 §6  
Depends on: KAN-018  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/33  

**KAN-022 – Title, victory & defeat screens**  
Status: COMPLETE · Spec: §11  
Depends on: KAN-018  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/34  

**KAN-023 – Balance tuning against §12.5 targets**  
Status: COMPLETE · Spec: §12.5  
Depends on: KAN-017  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/37  

**KAN-024 – Juice: dice roll animation, feedback, tooltips**  
Status: COMPLETE · Spec: -  
Depends on: KAN-019  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/38  

**KAN-025 – Audio hooks & settings**  
Status: COMPLETE · Spec: -  
Depends on: KAN-018  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/39  

**KAN-026 – Export presets (Windows/Linux/Web)**  
Status: COMPLETE · Spec: -  
Depends on: KAN-022  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/40  

**KAN-027 – Correct §3.2 odds table in GAME_DESIGN.md (A-25)**  
Status: COMPLETE · Spec: §3.2  
Depends on: KAN-005  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/10  

**KAN-028 – Art: monster art spec + pixel-art generator, 3 boss cards, 4 trait icons, 3 overlays**  
Status: COMPLETE · Spec: §4.4 §5.3 §9  
Depends on: KAN-001  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/13  

**KAN-029 – Art: 52 monster cards (one per playing card)**  
Status: COMPLETE · Spec: §4 §5.1  
Depends on: KAN-028  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/15  

**KAN-030 – First playable: Act 1 combat screen (vertical slice)**  
Status: COMPLETE · Spec: §3 §12.1  
Depends on: KAN-009, KAN-010  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/21  

**KAN-031 – Polish: animated shader background + game feel (card wobble/tilt, hover lift, juicy score pops, screen shake, CRT/pixel post-fx) - original look**  
Status: COMPLETE · Spec: -  
Depends on: KAN-030, KAN-024  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/41  

**KAN-032 – Ruleset card: in-game How to Play reference drawn as pixel-art cards in the deck style (turn steps, catching, Criticals, card powers, traits), opened from a ? button**  
Status: COMPLETE · Spec: §2 §3 §4  
Depends on: KAN-030  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/42  

**KAN-033 – Decision: Act 1 difficulty (2 catch attempts, deck 7, lineup 4) – see docs/BALANCE.md**  
Status: COMPLETE · Spec: §3 §12.5  
Depends on: KAN-023  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/43  

**KAN-034 – Save & continue a run (seed + action log replay)**  
Status: COMPLETE · Spec: §11 §12.2  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/44  

**KAN-035 – First-run hints in combat**  
Status: COMPLETE · Spec: -  
Depends on: KAN-034  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/45  

**KAN-036 – Run history & best results on the title screen**  
Status: COMPLETE · Spec: §11.2 §11.3  
Depends on: KAN-035  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/46  

**KAN-037 – UI-driven full-run playthrough test**  
Status: COMPLETE · Spec: §12.4  
Depends on: KAN-036  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/47  

**KAN-038 – Bug (high): clicked buttons keep keyboard focus – Space ends the turn instead of catching**  
Status: COMPLETE · Spec: §3  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/48  

**KAN-039 – Bug (high): shortcuts act on the fight behind open overlays; overlays ignore Esc**  
Status: COMPLETE · Spec: -  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/49  

**KAN-040 – Bug (high): Settings panel Close button is pushed off-screen**  
Status: COMPLETE · Spec: -  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/50  

**KAN-041 – Bug (medium): Joker 'two 6s' rule – preview, odds and tip claim a catch that still needs a second 6**  
Status: COMPLETE · Spec: §9.4 §3  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/51  

**KAN-042 – Bug (medium): combat tip box covers the Loaded Die button**  
Status: COMPLETE · Spec: §10  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/52  

**KAN-043 – Bug (medium): 5-Monster lineup sits under the ? / Settings buttons**  
Status: COMPLETE · Spec: §4.1  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/53  

**KAN-044 – Bug (medium): non-16:9 windows and fullscreen show grey bars**  
Status: COMPLETE · Spec: -  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/54  

**KAN-045 – Bug (medium): New Run / Play seed silently overwrite a saved run**  
Status: COMPLETE · Spec: §11.1  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/55  

**KAN-046 – Bug (medium): no in-run menu – can't return to the title without closing the window**  
Status: COMPLETE · Spec: §11  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/56  

**KAN-047 – Bug (low): health shows negative after a lethal hit**  
Status: COMPLETE · Spec: §7  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/57  

**KAN-048 – Bug (low): text & small UX fixes (dice tip, LOOT/TREASURE naming, seed field Enter, Mend at full health)**  
Status: COMPLETE · Spec: -  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/58  

**KAN-049 – Bug (medium): double-clicking End Turn (or E twice) ends two turns – Monsters attack twice**  
Status: COMPLETE · Spec: §3  
Depends on: KAN-048  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/59  

**KAN-050 – Bug (medium): a fight that ends behind the pause menu switches screens under it (pause menu over the defeat screen)**  
Status: COMPLETE · Spec: §3, §11  
Depends on: KAN-048  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/61  

**KAN-051 – Bug (low): turning Combat tips on/off mid-fight has no effect until the next action**  
Status: COMPLETE · Spec: –  
Depends on: KAN-048  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/62  

**KAN-052 – Bug (low): small polish & hygiene (Past runs 'Keep my run' closes the panel, duplicate signal error, stray files, dead code)**  
Status: COMPLETE · Spec: –  
Depends on: KAN-048  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/63  

**KAN-053 – Docs: design log + P-01 proposal (caught Monsters as companions) – not implemented**  
Status: COMPLETE · Spec: –  
Depends on: KAN-052  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/64  

**KAN-054 – Bug (medium): seeds over 2^53 don't survive the JSON save – Continue silently resumes a different run, Past runs replays the wrong seed**  
Status: COMPLETE · Spec: §12.2  
Depends on: KAN-053  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/65  

**KAN-055 – Bug (low): combat tip says 'That roll catches it!' when the hit only breaks armor / takes one boss catch, and 'bend the dice' when no card can**  
Status: COMPLETE · Spec: –  
Depends on: KAN-053  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/66  

**KAN-056 – Bug (low): Monster tooltip's catch rule ignores Lucky Coin and Joker rule breaks (no doubles, Gift ±1, double six)**  
Status: COMPLETE · Spec: §10 §9.4  
Depends on: KAN-053  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/67  

**KAN-057 – Companions spec (P-01 → §13) + data/companions.json**  
Status: COMPLETE · Spec: §13  
Depends on: KAN-053  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/68  

**KAN-058 – Companions core: keep a caught Monster after a fight; suit/rank passives in combat; saves**  
Status: COMPLETE · Spec: §13 §12.2  
Depends on: KAN-057  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/69  

**KAN-059 – Companions: bot picking/using policy + simulator balance pass**  
Status: COMPLETE · Spec: §13 §12.5  
Depends on: KAN-058  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/70  

**KAN-060 – Companions UI: keep choice on the reward screen, combat panel, ♠ nudge button, tooltips, rules book**  
Status: COMPLETE · Spec: §13  
Depends on: KAN-058  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/71  

**KAN-061 – Companion Bonds spec (P-02 → §13.5) + data; log P-03 Bestiary proposal**  
Status: COMPLETE · Spec: §13.5  
Depends on: KAN-060  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/72  

**KAN-062 – Companion Bonds core: XP from wins, rank-up levels, Rest 'Train', saves, summary**  
Status: COMPLETE · Spec: §13.5 §6.4 §12.2  
Depends on: KAN-061  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/73  

**KAN-063 – Companion Bonds: bot training policy + simulator balance pass**  
Status: COMPLETE · Spec: §13.5 §12.5  
Depends on: KAN-062  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/74  

**KAN-064 – Companion Bonds UI: XP pips, level-up/evolve banners, Rest Train choice, summary growth**  
Status: COMPLETE · Spec: §13.5  
Depends on: KAN-062  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/75  

**KAN-065 – Fix: Rest 'Upgrade' leaves a blank screen (run moves to map, UI never switches)**  
Status: COMPLETE · Spec: §6.4  
Depends on: KAN-064  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/76  

**KAN-066 – Fix: keeping a companion wipes the level-up/evolve banner instantly**  
Status: COMPLETE · Spec: §13.5  
Depends on: KAN-064  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/77  

**KAN-067 – Progression spec (P-03..P-07 → §13.6–13.8, §14) + data: evolution forms, Mastery, Trainer Level, Bestiary, Challenge levels**  
Status: COMPLETE · Spec: §13.6 §13.7 §13.8 §14  
Depends on: KAN-066  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/78  

**KAN-068 – Core: evolution forms + Mastery stars after Ace + per-win XP detail on the reward**  
Status: COMPLETE · Spec: §13.6 §13.7 §13.8  
Depends on: KAN-067  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/79  

**KAN-069 – UI: reward 'team grows' XP fill, form names, stars, Ace training**  
Status: COMPLETE · Spec: §13.6 §13.7 §13.8  
Depends on: KAN-068  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/81  

**KAN-070 – Core meta: Trainer XP/levels/perks, Bestiary + milestones, Challenge levels, run setup in saves**  
Status: COMPLETE · Spec: §14  
Depends on: KAN-068  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/83  

**KAN-071 – Profile persistence + end-of-run progress report (Trainer XP, unlocks, Bestiary news)**  
Status: COMPLETE · Spec: §14.1 §14.2 §14.3  
Depends on: KAN-070  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/84  

**KAN-072 – Title: Trainer level, New Run setup (starter companion, Challenge), Bestiary page, rules page**  
Status: COMPLETE · Spec: §14.4 §14.5  
Depends on: KAN-071  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/85  

**KAN-073 – Bots/simulator + balance pass: Mastery, Trainer perks, Challenge tiers**  
Status: COMPLETE · Spec: §14.4 §12.5  
Depends on: KAN-070  

**KAN-075 – P-07 spec + data: Essence, companion actives, Trophy hands (settle open questions)**  
Status: COMPLETE · Spec: P-07 §6.2 §13.3  
Depends on: KAN-072  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/86  

**KAN-081 – Sharpen reroll: auto-pick the die and spin it (no die click)**  
Status: COMPLETE · Spec: §2.3 §3  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/87  

**KAN-082 – Stage ladder: guaranteed 7s early in each fight deck, tapering to hard (spec, data, generator, per-row sim report)**  
Status: COMPLETE · Spec: §5.1 §12.5  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/88  

**KAN-083 – Stage ladder for Acts 2-3: later rows harder (rank weights), bring simple bot back to 10-20%**  
Status: COMPLETE · Spec: §5.4 §12.5  
Depends on: KAN-082  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/89  

**KAN-084 – Early fights: more 7s and 6/8s (owner playtest), clearer odds text for 1 vs 2 dice**  
Status: COMPLETE · Spec: §5.4 §3.2  
Depends on: KAN-083  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/91  

**KAN-085 – Fix both ways: 2-6 cards may shift a die ±rank; highlight cards that make a sure catch; rebalance**  
Status: COMPLETE · Spec: §2.3 §5.4 §12.5  
Depends on: KAN-084  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/93  

**KAN-086 – Map: no Rest→Rest or Shop→Shop on any path (incl. the row before the pre-boss Rest row)**  
Status: COMPLETE · Spec: §8  
Depends on: KAN-085  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/94  

**KAN-087 – Companion offer ratings (Common / Good Value / Rare) + bosses strike on every catch attempt**  
Status: COMPLETE · Spec: §9 §13.2  
Depends on: KAN-086  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/95  

**KAN-088 – Playtest fixes: options overflow, shop message, boss strike label**  
Status: COMPLETE · Spec: §11  
Depends on: KAN-087  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/96  

**KAN-089 – Rules book shows the run's Challenge numbers**  
Status: COMPLETE · Spec: §14.5  
Depends on: KAN-088  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/97  

**KAN-090 – Challenge 5 seven chance, gold target outline**  
Status: COMPLETE · Spec: §14.5  
Depends on: KAN-089  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/98  

**KAN-091 – Act 3 landing zone: 4 catches, 5-wide lineup in the first 4 fights**  
Status: COMPLETE · Spec: §5.4  
Depends on: KAN-090  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/99  

**KAN-092 – Card options no longer cover nudge and Loaded Die buttons**  
Status: COMPLETE · Spec: §11  
Depends on: KAN-091  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/100  

**KAN-093 – Original lounge-synth soundtrack: one theme, synced variants per screen**  
Status: COMPLETE · Spec: §11  
Depends on: KAN-092  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/101  

**KAN-094 – Three more soundtrack sets + per-screen music picks (data/music.json)**  
Status: COMPLETE · Spec: §11  
Depends on: KAN-093  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/102  

**KAN-095 – Starter companion buttons explain what the companion does**  
Status: COMPLETE · Spec: §14.2  
Depends on: KAN-094  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/103  

**KAN-096 – Reward screen team rows show the companion's ability on hover**  
Status: COMPLETE · Spec: §13.8  
Depends on: KAN-095  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/104  

**KAN-097 – Companion nudge button glows gold when the nudge catches**  
Status: COMPLETE · Spec: §13  
Depends on: KAN-096  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/105  

**KAN-098 – Companion hover explains what levelling up unlocks**  
Status: COMPLETE · Spec: §13.5  
Depends on: KAN-097  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/106  

**KAN-100 – Rest Train shows what the rank-up changes**  
Status: COMPLETE · Spec: §13.5  
Depends on: KAN-098  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/108  

**KAN-101 – Run end: skip the final card pick, show run highlights and what to do next**  
Status: COMPLETE · Spec: §11.2  
Depends on: KAN-100  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/109  

**KAN-099 – Boss seal: each boss fight seals your best relic, companion, suit or card (red X)**  
Status: COMPLETE · Spec: §9  
Depends on: KAN-101  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/110  

**KAN-102 – Lucky Coin: a one-die 5 flips a coin (animated); heads = Critical**  
Status: COMPLETE · Spec: §10  
Depends on: KAN-099  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/111  

**KAN-103 – Relic odds: rarity decides how often a relic drops, by Act (rares from Act 2)**  
Status: COMPLETE · Spec: §10  
Depends on: KAN-102  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/113  

**KAN-104 – Boss reward: pick 1 of 3 relics**  
Status: COMPLETE · Spec: §10  
Depends on: KAN-103  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/114  

**KAN-105 – More relics: new trade-off relics so each run sees a different set**  
Status: COMPLETE · Spec: §10  
Depends on: KAN-104  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/115  

**KAN-106 – Relic balance pass: game-breaking combos in 20% of runs or fewer**  
Status: COMPLETE · Spec: §10  
Depends on: KAN-105  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/116  

**KAN-107 – Relic balance: 90%+ clear pairs held by ~20% of runs entering Act 3**  
Status: COMPLETE · Spec: §10  
Depends on: KAN-106  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/117  

**KAN-108 – macOS export build (universal, ad-hoc signed)**  
Status: COMPLETE · Spec: §-  
Depends on: KAN-026  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/120  

**KAN-109 – Cursed and sealed hand cards: explaining tooltip and a CURSED / SEALED tag**  
Status: COMPLETE · Spec: §9.3  
Depends on: KAN-099  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/121  

**KAN-110 – Whetstone text: only ♠ card nudges move ±2 (companion nudges stay ±1)**  
Status: COMPLETE · Spec: §10  
Depends on: KAN-105  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/122  

**KAN-111 – Card options always fit right of the hand, below the dice and End Turn**  
Status: COMPLETE · Spec: §-  
Depends on: KAN-092  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/124  

**KAN-112 – Reward screen: companion swap animation; Your team shows the kept companion**  
Status: COMPLETE · Spec: §13.8  
Depends on: KAN-096  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/125  

**KAN-113 – Board cleared with Monsters waiting: banner, empty-board note, End Turn glows**  
Status: COMPLETE · Spec: §4  
Depends on: KAN-090  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/126  

**KAN-114 – Boss caption fits above the dice tray (wider for a lone boss)**  
Status: COMPLETE · Spec: §9  
Depends on: KAN-087  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/128  

**KAN-115 – Milestone: rename the game to Cavaldo (logo, title, side panels, exports, icon, save migration)**  
Status: COMPLETE · Spec: §1  
Depends on: KAN-114  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/129  

**KAN-116 – VFX: setup (autoload, toggles, own RNG) + button press squash**  
Status: COMPLETE · Spec: docs/vfx-plan.md  
Depends on: KAN-115  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/130  

**KAN-117 – VFX: counter pop when Health/Gold/Points change**  
Status: COMPLETE · Spec: docs/vfx-plan.md  
Depends on: KAN-116  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/132  

**KAN-118 – VFX: damage splatter particles at Health**  
Status: COMPLETE · Spec: docs/vfx-plan.md  
Depends on: KAN-117  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/133  

**KAN-119 – VFX: foil shimmer on Boss cards**  
Status: COMPLETE · Spec: docs/vfx-plan.md  
Depends on: KAN-118  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/134  

**KAN-120 – VFX: title logo letters bob**  
Status: COMPLETE · Spec: docs/vfx-plan.md  
Depends on: KAN-119  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/135  

**KAN-121 – VFX: treasure open burst**  
Status: COMPLETE · Spec: docs/vfx-plan.md  
Depends on: KAN-120  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/136  

**KAN-122 – VFX: reward card flip-in**  
Status: COMPLETE · Spec: docs/vfx-plan.md  
Depends on: KAN-121  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/137  

**KAN-123 – VFX: Monster fly-in when entering the board**  
Status: COMPLETE · Spec: docs/vfx-plan.md  
Depends on: KAN-122  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/138  

**KAN-124 – VFX: Boss intro focus (dim + zoom)**  
Status: COMPLETE · Spec: docs/vfx-plan.md  
Depends on: KAN-123  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/139  

**KAN-125 – Visual QA harness + report (1,000 seeded runs)**  
Status: COMPLETE · Spec: docs/qa/report.md  
Depends on: KAN-124  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/142  

**KAN-126 – QA-001: node-screen message under the ? / Menu buttons**  
Status: COMPLETE · Spec: docs/qa/report.md  
Depends on: KAN-125  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/140  

**KAN-127 – QA-002: reward team LEVEL UP note runs off screen**  
Status: COMPLETE · Spec: docs/qa/report.md  
Depends on: KAN-125  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/141  

**KAN-128 – QA-003: crowded Elite/Boss reward taller than the screen (needs design decision)**  
Status: COMPLETE · Spec: docs/qa/report.md  
Depends on: KAN-125  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/143  

**KAN-129 – QA-004: rules book preview line spacing overflows (needs decision)**  
Status: COMPLETE · Spec: docs/qa/report.md  
Depends on: KAN-125  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/144  

**KAN-130 – Trophy row: three-card hands (spec, core, sim, row UI, rules drawer, combo VFX)**  
Status: COMPLETE · Spec: §15  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/145  

**KAN-131 – Trophy combo test fights: ./play.sh combo <hand> [auto]**  
Status: COMPLETE · Spec: §15  
Depends on: KAN-130  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/146  

**KAN-132 – Spec: Card Vault (§16) – 3 cosmetic decks, leftover gold → Vault, per-card prices, equip rules**  
Status: COMPLETE · Spec: §14 P-08  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/149  

**KAN-133 – Tool: deck variant generator (palette swap, border, overlay, shader) from the base card + Monster art**  
Status: COMPLETE · Spec: §16  
Depends on: KAN-132  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/149  

**KAN-134 – Art: Frostbite deck – 52 cards + card back (starter tier)**  
Status: COMPLETE · Spec: §16  
Depends on: KAN-133  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/151  

**KAN-135 – Art: Ember deck – 52 cards + card back (middle tier)**  
Status: COMPLETE · Spec: §16  
Depends on: KAN-133  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/152  

**KAN-136 – Art: Spectral deck – 52 cards + card back (prestige tier)**  
Status: COMPLETE · Spec: §16  
Depends on: KAN-133  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/153  

**KAN-137 – Core: Vault in profile – bank leftover gold, buy/own/equip per card, save migration, tests**  
Status: COMPLETE · Spec: §16 §14.1  
Depends on: KAN-132  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/150  

**KAN-138 – Sim: leftover-gold distribution per bot/Challenge level → price table (no deck in one run; runs-to-complete per deck)**  
Status: COMPLETE · Spec: §16 §12.5  
Depends on: KAN-137  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/154  

**KAN-139 – UI: Collection screen – browse decks, preview, buy, equip per card or whole deck; end-of-run 'banked' line**  
Status: COMPLETE · Spec: §16  
Depends on: KAN-137, KAN-134  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/155  

**KAN-140 – UI: render equipped variants everywhere a card shows (lineup, row, Bestiary, rules book)**  
Status: COMPLETE · Spec: §16  
Depends on: KAN-139  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/156  

**KAN-141 – Spec: Achievements (§17) – full list generated from combo scripts (relics, Trophy hands, bosses, Challenge, Bestiary) with Vault rewards**  
Status: COMPLETE · Spec: §17  
Depends on: KAN-132  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/157  

**KAN-142 – Core: achievement tracking from run log + rewards into the Vault (earn-only cosmetics), tests**  
Status: COMPLETE · Spec: §17  
Depends on: KAN-141, KAN-137  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/158  

**KAN-143 – Sim: achievement reachability and rarity – every one reachable, none trivial; tune list**  
Status: COMPLETE · Spec: §17 §12.5  
Depends on: KAN-142  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/159  

**KAN-144 – UI: Achievements page + unlock toast + reward preview**  
Status: COMPLETE · Spec: §17  
Depends on: KAN-142, KAN-139  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/160  

**KAN-171 – Playtest 7 fixes: Trophy row stuck after a hand; Vault confirm says 'Keep my run'**  
Status: COMPLETE · Spec: §15 §16  
Depends on: KAN-144  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/161  

**KAN-173 – Stress playtest: 10 windows x loops of 3 runs (Vault looks, purchases, achievements, layout, Trophy row); fix what it finds**  
Status: COMPLETE · Spec: §15 §16 §17  
Depends on: KAN-171  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/162  

**KAN-174 – Stress fixes: title stale after the Vault (gold, Monster fan); summary Trainer column fit by real layout**  
Status: COMPLETE · Spec: §16 §17  
Depends on: KAN-173  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/163  

**KAN-175 – Stress playtest round 2 (overnight to 06:00): save/continue, overlays, shop/rest choices, weak + strong bots; fix what it finds**  
Status: COMPLETE · Spec: §15 §16 §17  
Depends on: KAN-174  
PR: https://github.com/adonato87/Monster-s-Gambit/pull/164  

## BLOCKED (5)

**KAN-076 – Core: Essence pool, earn on catch, companion actives, end-of-fight gold conversion, logged actions**  
Status: BLOCKED · Spec: P-07 §3 §13.4  
Depends on: KAN-075  
⚠ Blocker: Dropped (owner, 2026-12-21): Essence will not be built  

**KAN-077 – Core: Trophy hand detection + payouts (exhaustive tests)**  
Status: BLOCKED · Spec: P-07  
Depends on: KAN-075  
⚠ Blocker: Dropped (owner, 2026-12-21): replaced by the Trophy row (KAN-130)  

**KAN-078 – Bots/simulator: Essence spending + hand-aware targeting; balance pass**  
Status: BLOCKED · Spec: P-07 §12.5  
Depends on: KAN-073, KAN-076, KAN-077  
⚠ Blocker: Dropped (owner, 2026-12-21): Essence will not be built  

**KAN-079 – UI: Essence counters, active buttons with preview, Trophy hand banner, rules book**  
Status: BLOCKED · Spec: P-07  
Depends on: KAN-076, KAN-077  
⚠ Blocker: Dropped (owner, 2026-12-21): Essence will not be built  

**KAN-080 – Playtest round 6: Essence and Trophy hands (bugs → own tasks)**  
Status: BLOCKED · Spec: P-07  
Depends on: KAN-078, KAN-079  
⚠ Blocker: Dropped (owner, 2026-12-21): Essence will not be built
