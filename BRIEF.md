# The Devil's Game: handoff brief

## 1. Goal
A single-player, first-person 3D social strategy game *inspired by* the Netflix show The Devil's Plan.
You are Mark, one of 8 players living in a house for a "season": main matches for Pieces, private talk,
alliances, voting, exile, a cage, and a jury finale. v8 replaces every match with a faithful mechanical
recreation of every game played across all seasons of the show (GAMES_LIST.md, most iconic first).
**All names, art, music, voices and the host are our own.** No show names, logos, footage or assets.
The rules are summarised in our own words from public recaps and wikis.

## 2. Tech stack
- Godot 4.7.2, GDScript only. Renderer: Forward+ (Vulkan; lavapipe for headless shots).
- Everything is procedural or CC0: Quaternius bodies plus the Universal Animation Library (CC0), Poly Haven
  models and textures, Kenney sounds, OpenGameArt music, and Piper TTS voices pre-rendered to mp3. CREDITS.md lists them all.
- Offline speech-to-text: Vosk via a small C helper (asr/vhelper.c, mac and linux builds, plus a small model).
- Determinism: XRng (seeded xorshift32). Seeds come from `hash([...])`, never from linear formulas,
  because linear seeds caused seat bias.

## 3. File map
| Path | What it does |
|---|---|
| project.godot / main.tscn | Project and entry scene. Autoloads: G (game.gd) and others. Old match autoloads were removed in v8 |
| scripts/main.gd | Boot: builds the world, the overlay and the sound. Parses the test flags (`--logic-test`, `--audit`, `--director`, `--harvest=`) |
| scripts/game.gd | Season state machine. All state is in `S` (plain data, so `store_var` can save it): days, Pieces, the schedule, votes, exile, the cage, the jury. The v8 glue: v8_new/v8_start/_v8_run/v8_pick (click-tree)/v8_act/v8_results/sim_v8/v8_decision (90 s timer, then the bot move)/auto_step/spect_next |
| scripts/v8/tg.gd | **v8 game registry** (`ENG`) and shared helpers: seat-neutral `rot`, `rank_rows`, `tables`, `payout_rows` (+3/+2/+1, bottom quarter -1) |
| scripts/v8/*.gd | One engine per game, all static functions (see §4) |
| scripts/mind.gd | Bots' long memory and politics: trust, pacts, grudges, votes. Deterministic |
| scripts/talk.gd, intent.gd, lines.gd | Private talk wheel; spoken or typed intent → move; dialogue banks (no exclamation marks) |
| scripts/asr.gd, voice.gd | Push-to-talk offline speech recognition; pre-rendered voices with lip-sync envelopes |
| scripts/world.gd | The 3D house, the halls, the Choice Room, the Exile Area, the Cage and the Vault. Camera, walking (with collision), `_v8_props` (the table cells as boxes; lit cells are clickable), and the screens. Still contains hidden start-up builders for the old match props, which should be removed |
| scripts/ui.gd | Overlay: top bar, phase steps, player list, rules paper, Your move panel (`_a_v8`), banners, the spectator view |
| scripts/guide.gd | Picture guides for the TVs and the Rules panel (`_v8` page) |
| scripts/host_rig.gd | The masked host, filmed in a SubViewport studio and shown on screens |
| scripts/person.gd, avatar.gd, posefx.gd, shaders/ | Characters: rigged CC0 bodies, procedural fallback, body-language layer, and the face and skin shaders |
| scripts/tactile.gd, props.gd, gfx.gd, build.gd | Card/chip/lid physics feel; CC0 models; procedural PBR materials; builders |
| scripts/sfx.gd, tags.gd, xrng.gd | Sound and music; name tags; RNG |
| tests/v8_test.gd | Bot-only v8 matches: timing plus the seat-fairness audit |
| tests/logic_test.gd | Whole seasons headless with invariant checks, the spectator, the exclamation-mark scan, Mark's win rate |
| tests/director.gd | Plays a season with full presentation and saves screenshots (scenario 8 → shots_v8/) |
| tests/asr_test.gd, host_test, person_test | Voice path, host rig and character checks |
| data/cage_eq.json | Precomputed equilibrium table used by the cage |
| GAMES_LIST.md | All 51 show games: our name, season, our rules summary, confidence A/B/C, player count |
| V8_NOTES.md (V2-V7_NOTES.md) | Checkpoint logs. **Read V8_NOTES.md last entries first** |
| ANALYSIS.md, CREDITS.md | Bot and balance analysis; asset licences |
| shots_v8/, shots_v71/ | Current screenshots (one per v8 game: 7_<kind>.png) |
| export_presets.cfg | macOS universal preset → ../devils-plan-godot-exports/v5/TheDevilsGame_v7_macOS_universal.zip |

## 4. v8 engine contract (scripts/v8/<kind>.gd)
Every engine is a script of static functions, so it can plug into the same hall, panel, props and spectator:
- `create(names, seed) -> st` (st.n, st.over, st.players[i].name, st.rot)
- `turn(st) -> [seats]`: the seats to act now. Several seats means sealed, simultaneous choices
- `moves(st, i) -> [{id, parts[]}]`: parts form a click-tree (for example piece, then square)
- `apply(st, {seat: id}) -> [narration]`
- `bot(st, i) -> id`: the Genius bot, deterministic, using only the information that seat has
- `ranking(st)`, `seat_info(st, i)`, `board(st, me, sel) -> {cells:[{x,z,w,d,h,col,txt,act,sel}], info:[]}`
- Constants TITLE, INTRO, RULES (our words, no exclamation marks)
- Ties are broken with `TG.rot` (seat-neutral), never by raw seat index. The house plays an odd seat in pair games.
- To add a game: write the engine, register it in `TG.ENG`, add a `MATCHES` entry in game.gd, and add it to the
  director FORCE_SCHED if it needs a shot.

## 5. Running things (from the project folder)
- Parse check: `timeout 60 godot --headless --path . --quit-after 5 2>&1 | grep -A1 'Parse Error'`.
  If game.gd reports "Could not resolve ... ENG", one v8 engine fails to parse. Load it alone with a 3-line
  SceneTree script to see the real error.
- One game: `godot --headless --path . -s tests/v8_test.gd -- --n=2 --g=<kind>`
- Seat audit: add `--seat` (rotates the seeds; prints avg_rank per seat, target 0.50 ± 0.05). Slow for
  hidden5 (about 8 min for 200 seeds) and morris.
- Seasons: `timeout 700 godot --headless --path . -- --logic-test --n=20` (also `--audit`)
- Screenshots: `DTIME=900 ./run_director.sh --scen-8` → shots_v8/ (xvfb plus lavapipe; aborts on the first script error)
- Export (macOS): `godot --headless --path . --export-release macOS` (overwrites the v5 zip). Do not upload anywhere without the owner's approval.

## 6. Features (working)
- A season of 8 players: day and night cycle, main matches, Pieces economy, the house, private talk
  (wheel plus push-to-talk voice), pacts and betrayals, voting, exile, the cage, the vault, the jury finale, spectator mode
  after elimination, and a bias audit.
- The masked host on screens; distinct voices; CC0 music per room; tactile cards and chips; name tags.
- v8 table framework: first-person table with clickable lit cells, a click-tree move picker, a 90 s decision timer,
  staged reveal snapshots, and the spectator replay.

## 7. Games status (GAMES_LIST.md has 51)
Built and rule-verified against recaps and wikis (17):
| kind | Our name | Show game | Notes |
|---|---|---|---|
| lowest | Lowest Alone | S2 Lowest Unique Number | 18 rounds, hand resets, locked shown card, survival every 3 |
| breath | Held Breath | Time auction | tenths, 600.0 s bank, ties give no token |
| fence | Fence Line | Wall Go (Quoridor-like) | 7x7, once-per-game knock-down. The bot ignores the knock-down (gap) |
| morris | Morris Duel | S1 final g1 Nine Men's Morris | best of 3, mill counters never removed, 10-turn rule. Knockout for a table. Seat audit not rerun |
| tigers | Tigers and Goats | Bagh-chal double board | two boards at once, 200-ply cap |
| hidden5 | Hidden Five | S1 secret room Blind Gomoku | 15x15 free gomoku, 7 face colours, White copies the colour, the bot remembers 24 stones, two games with colours swapped |
| target20 | Target Twenty | S1 Equation High-Low | 52-card deck, roots and times, 2 bet rounds, High/Low/Swing. Bot about 50 ms per step |
| squares | Three Squares | S2 Set-style 3x3 | 10 boards |
| colours | Colour Count | S2 colour bluff with wilds | doubt duels, tax, order flips |
| snipe | Snipe Poker | S2 Sniper hold'em | 40 suitless cards, sealed snipe, safe at 75 |
| hunt | The Number Hunt | S1 Secret Number | 1-100 unseen, 2 rooms, Plus/Times/Divide/Zero tickets, answer sheet |
| knight | Knight Run | S2 Knight's Tour | 6x6 then 7x7 then 8x8, shared 60-minute bank |
| dice | Three Dice Call | S2 prison | four rounds, hidden red and blue, Zero/Min/More/Max |
| lowcol | Low Colour Counts | S2 main | 14 dishes, sow, lowest minus the colour gap |
| outbreak | The Outbreak | S1 Virus Game | roles, wave, officer, researchers, cure. Citizens ~40-60% at 8 and 12 |
| patrol | Masked Patrol | S2 Corrupt Police | compact 15-station map, thieves, corrupt officers, vote |
| paths | Blind Paths | S2 Unknown | compact 11x11, hidden rules, cube rolls to the centre |
| monster | Monster Night | S2 Halloween Monster | 13-monster queue, alliances of 3, hidden player fields |
| arrow | Arrow Island | S2 Treasure Island | 9x9, official lots, documented paths including hidden placements |
| garden | The Garden Grid | S1 Zoo | 5x5 drop tiles, quieter-group auction, secret three-animal line |
| turf | Turf Tiles | S1 Laying Grass | 30x30, 96-tile queue, largest square, special cells (catalog stand-in) |
| hrace | House Rules Race | S1 Rules Race | 20-space circuit, official dice and offices, menu of official-block personal rules |
| line4 | Line of Four | S1 4 Player 3 in a Row | 4x4 stacks of three, hidden house, four rounds, 3 Pieces for a unique line |
| hexagon | Hexagon | S1 final g2 | 19-cell memory/target, official 10 broadcast boards, 27 lines |
| bigsmall | Big or Small | S2 final g1 Big Small | duel a dealer card, opponent bets Big or Small, 18 rounds or bust |
| qtruth | Question and Truth | S2 final g3 질문과 진실 | choose and lay 8 cards, token bids, 11 official questions, declare ranks |
| gem | Gem Black Market | S3 day 3 보석 암시장 | 13 cards, two swap laps, buyer slots, manitto product |
| either | Either Or | S3 day 1 양자택일 | ten official choices and four mini-games, cubes through Memory Poker |
| market | Mystery Stock Market | S3 day 2 미스터리 거래소 | seven hidden-rule stocks, 24 rounds, Secret and Piece peek |
| bid | Bid Bingo | S3 day 4 옥션 빙고 | seven rounds, open shape choice, sealed coin bids, hidden winners, best-placement bingo card |
| hword | Hidden Word | S3 day 5 | clue nouns scored by a fixed 60-noun meaning table, three stages, guesses, doubled round two (built 28 Nov 2026) |
| hitstay | Hit or Stay | S3 day 6 | 35-card deck, die limit 5-12, two betting rounds, hit or stay, last with chips wins (built 28 Nov 2026) |
| roulette | Russian Roulette | S3 prison day 2 | 16 hidden credits, checks, turns, tamper, trigger when half are out (built 28 Nov 2026) |
| scode | Secret Code | S3 exile 3 | 26 lettered cards, find four letters in order meeting 5 to 6 conditions, buzz line, wrong answer locks out, three rounds (built 28 Nov 2026) |
| pgomoku | Point Gomoku | S3 final exile | 15x15, selector marks 3 points, sealed bids from 10 plus half leftover, ties to non-selector, first five wins; seat 0.44-0.54 (built 28 Nov 2026) |
| wallgo | Wall Go II | S3 prison day 4 | three players, square and round counters, walls, largest territory survives, rematch of two with four counters (built 28 Nov 2026) |
| piggy | Piggy Bank | S3 prison day 3 | black and white coin banks passed, receiver states a count, doubt, reset and challenge; tables of four (built 28 Nov 2026) |
| heavy13 | Heavy 13 | S3 prison day 1 | seven rock cards and chips, secret submit, three stands capped at 13, rainbow then highest card first, one pass, tipping rock stays as base (built 28 Nov 2026) |
Not built yet (11; next Card Janggi): every other row of GAMES_LIST.md. Next, in order: Memory Poker, then the remaining S3 and C rows. Research notes: V8_NOTES [6]-[6g]; the Dexerto S2 recap
is in the bot store (path in V8_NOTES). GAMES_LIST confidence still needs updating for the verified games
(they are effectively A now).

Known gaps: the shots_v8/7_target20 camera is unverified (V8_NOTES [52]); the Fence bot does not use the knock-down; there is no
confrontation shot; the old prop builders remain in world.gd; the morris and hidden5 audits are slow.

## 8. Work order (do not reorder)
1. **All games**, each with exact, flaw-free rules, verified against recaps and wikis *while it is built*, and fully
   implemented (board sizes, betting rounds, timers). Build in batches of 3-4; checkpoint after each game; run a
   headless test after each batch. Record confidence and sources in GAMES_LIST.md.
2. **Polish pass**, most iconic first:
   - bot rule analysis and the strongest feasible bots (exact solvers or compact self-play tables), with difficulty levels;
   - balance over hundreds of seeded matches so no seat or first-mover edge exceeds ±5%;
   - show-style tension: staged reveals, countdowns, slow final flips;
   - a 30-second tutorial and a clear on-screen state for each game.
3. **Character upgrade:** more realistic faces, expressions, blinking, eye contact, subtle reactive body
   language. CC0 only, kept small. Bots make no unnecessary movements.
4. **Home screen:** local and online play, a waiting room with Ready buttons, mute, and a pre-game intro per game.

## 9. Style rules
- Transitions are subtle, short, purposeful and unforced: no gratuitous zooms, shakes or effects.
- Nothing should look AI-made: no generic gradients, glow overload, stock aesthetics or over-polished sameness.
- Restrained, hand-crafted and pleasing: one consistent palette (warm wood, felt, brass, off-white paper),
  good typography (Cormorant for titles, Inter for UI), generous spacing, calm lighting.
- No exclamation marks and no emojis in any game text (logic_test scans for them).
- Bots are deterministic. Nothing random decides an outcome: only seeded XRng with hash seeds, shuffles fixed by seed.
- No walking through objects. No idle fidgeting or unnecessary movement.

## 10. Constraints
- Minimal storage: overwrite exports, delete temp files and logs, keep one current screenshot folder.
  Current sizes: project about 543 MB (mostly assets/voice and asr/model).
  The old exports v2, v3, v4, DevilsGame_GodotProject.zip, TheDevilsGame_Web.zip and screenshots are pending deletion at the end (owner-approved cleanup);
  keep v5 (the current Mac zip).
- Efficient usage: short headless tests, and full seat audits only when balance changes.
- Checkpoint every step or game in V8_NOTES.md (numbered entries).
- Assets: CC0 only, recorded in CREDITS.md. No show material.
- No uploads, posts or sends without the owner's explicit approval.

## 11. Acceptance criteria
- All 51 GAMES_LIST games are playable in v8 with rules matching the show (sources noted, confidence A, or
  B where the show never published details, with the filled-in details stated).
- Each game: the parse check is clean; `v8_test --g=<kind>` finishes; the seat audit gives avg_rank within 0.45-0.55 per seat and
  first-mover win rate within ±5%; a bot move takes under about 100 ms; there is a 30 s tutorial, a clear on-screen state and a screenshot in shots_v8.
- Season: `--logic-test --n=20` gives Errors 0, the spectator OK, 0 exclamation marks, and the jury finale works.
- Voice chat, private talk, the jury finale, spectator mode and the bias audit still work.
- The visual style follows §9. The characters meet stage 3. The home screen meets stage 4.
- The Mac export builds and runs; storage is cleaned and reported.

Update 28 Nov: game list final at 40 built games; rows 41-51 not planned. Seat audits need 240+ seeds (V8_NOTES [38]).
Update 30 Nov: all 40 engines pass the scripted-human sweep (V8_NOTES [57], tests/sweep_test.gd); qtruth softlock and turf coupon bugs fixed.
Update 30 Nov: tr() slice 4 (jury, twist, spectator) done, 150 strings; see V8_NOTES [75].
Update 30 Nov: tr() slice 7 (titles and intro blurbs, data/eng_tr.json) done; see V8_NOTES [78].
