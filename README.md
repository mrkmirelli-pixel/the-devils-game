# The Devil's Game

The Devil's Game is a Godot 4 strategy game anthology inspired by the Netflix show *The Devil's Plan*. You play one of the contestants in a house over a season of main matches, private conversations, alliances, votes, exile and a final. The matches are 40 logic, bidding, hidden-information and social deduction games, each with its own rules and bots.

The project is in active development. Expect rough edges, unfinished polish and changes between versions.

The game is inspired by the show. All names, art, music, voices and the host are original, and the rules are written in our own words.

## Features

- 40 table games, listed with rule summaries in [GAMES_LIST.md](GAMES_LIST.md).
- A 3D house and studio for the halls, the host and the results, with flat 2D boards while a game is being played.
- Bot opponents with several difficulty levels, plus private talk, pacts and voting between matches.
- Nine interface languages: English, Japanese, Korean, Spanish, French, German, Russian, Georgian and Simplified Chinese.
- Desktop builds and a browser build (WebAssembly).
- Optional offline push-to-talk speech recognition on desktop (see below).

## Requirements

- Godot 4.7 or later (the project was built with Godot 4.7.2).
- For the browser build, the matching Godot 4.7 web export templates.

## Running the game

1. Clone this repository.
2. Open Godot, choose Import, and select `project.godot`.
3. The first import rebuilds the `.godot/` cache and can take a few minutes because of the voice clips.
4. Press Play (F5). The main scene is `main.tscn`.

From the command line:

```
godot --path .
```

## Exporting

`export_presets.cfg` has two presets, `macOS` and `Web`. Their output paths point to `../exports/` next to the project folder. Create that folder first, or change the paths in the export dialog.

```
mkdir -p ../exports/mac ../exports/web
godot --headless --path . --export-release "macOS"
godot --headless --path . --export-release "Web" ../exports/web/index.html
```

The web build needs a server that sends the cross-origin isolation headers (`Cross-Origin-Opener-Policy: same-origin` and `Cross-Origin-Embedder-Policy: require-corp`).

## Tests

The tests in `tests/` run headless from the project folder. Examples:

```
# Load the main scene and report script errors
./check.sh

# Bot-only matches of one game (replace lowest with any game kind)
godot --headless --path . -s tests/v8_test.gd -- --n=2 --g=lowest

# Seat fairness audit for one game
godot --headless --path . -s tests/v8_test.gd -- --n=2 --g=lowest --seat

# Whole seasons with invariant checks
godot --headless --path . -- --logic-test --n=20

# Sweep every game across table sizes
godot --headless --path . -s tests/sweep_test.gd
```

Game kinds are the file names in `scripts/v8/`, for example `lowest`, `gem` or `scode`. Other scripts in `tests/` cover seasons, languages, the home screen, characters, networking and voice. Screenshot scripts such as `tests/shoot.sh` need a display or Xvfb and write into `shots*/` folders, which are ignored by git.

## Speech recognition

Push-to-talk speech recognition uses the Vosk offline recogniser through a small helper program. The compiled helpers (`asr/vhelper_mac`, `asr/linux/`, `asr/libvosk.dylib`) and the Vosk model (`asr/model/`) are not included in this repository because they are large binaries. The helper source is included as `asr/vhelper.c`.

Without these files the game still runs, and speech recognition simply stays off. Typing and clicking work as usual. The browser build does not use them.

To restore desktop speech recognition, put these files back in place:

- `asr/vhelper_mac` and `asr/libvosk.dylib` for macOS, or `asr/linux/vhelper` and `asr/linux/libvosk.so` for Linux.
- The Vosk small English model (vosk-model-small-en-us-0.15, from https://alphacephei.com/vosk/models) unpacked so that its folders sit directly under `asr/model/`, for example `asr/model/am/final.mdl`.

The helper can be built from `asr/vhelper.c` with a C compiler. It loads the Vosk library at runtime.

## Project layout

| Path | Contents |
|---|---|
| `project.godot`, `main.tscn` | Project settings and the entry scene |
| `scripts/` | Game flow, interface, world, characters, sound and voice |
| `scripts/v8/` | One engine per table game, plus the registry `tg.gd` |
| `scripts/board2d.gd` | The shared 2D play board |
| `shaders/` | Character and face shaders |
| `assets/` | Models, textures, sound, music and pre-rendered voice clips |
| `fonts/`, `data/` | Fonts, translations and data tables |
| `tests/` | Headless tests and screenshot tools |
| `BRIEF.md` | Design and engine notes |
| `GAMES_LIST.md` | The games and their rule summaries |
| `SHOW_LOOK.md` | Visual reference notes |
| `ANALYSIS.md` | Bot and balance analysis |
| `CREDITS.md` | Asset sources and licences |

## Credits and licences

Third-party assets are listed with their sources and licences in [CREDITS.md](CREDITS.md). They include CC0 models, textures, sounds and music, and fonts under the SIL Open Font License. Some voice clips were generated with Piper voice models trained on LibriTTS-R, which is licensed under CC BY 4.0.

No licence has been chosen for this project's own code yet.
