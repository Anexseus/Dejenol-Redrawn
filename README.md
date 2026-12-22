# Dejenol Redrawn

[![Latest release](https://img.shields.io/github/v/release/Anexseus/Dejenol-Redrawn)](https://github.com/Anexseus/Dejenol-Redrawn/releases/latest)
[![Tests](https://github.com/Anexseus/Dejenol-Redrawn/actions/workflows/tests.yml/badge.svg)](https://github.com/Anexseus/Dejenol-Redrawn/actions/workflows/tests.yml)

A fan remake of **Mordor: The Depths of Dejenol** (1995), made in Godot 4.8.

The game follows the original rules closely: races, guilds, spells, quests, the Seer,
companions and the 15 dungeon levels. On top of that it adds a modern look with new art,
animated monster figures in the 3D view, movable windows, a full controller layout, an in-game
manual and an optional Danish translation. The classic look is always one key away (**F8**).

![Title screen](docs/screenshots/title.jpg)

| Town | Combat |
| --- | --- |
| ![Town](docs/screenshots/town.jpg) | ![Combat](docs/screenshots/combat.jpg) |
| **General Store** | **Dungeon** |
| ![General Store](docs/screenshots/store.jpg) | ![Dungeon](docs/screenshots/dungeon.jpg) |

No content from the original game is included. The game reads the data from your own copy
of Mordor 1.1 (or from its installer).

**In short:** download `Mordor.zip` from the [latest release](https://github.com/Anexseus/Dejenol-Redrawn/releases/latest),
unzip it, run `Mordor.exe` and point it to your own Mordor 1.1 files under **Options**.

## Language

The game, this page and the release notes are in English. The game can also be switched to
Danish under Options. The code comments are in English too. The developer is Danish, so some
older commit messages are in Danish, and the game's built-in texts are written in Danish in the
code and translated to English at runtime (`scripts/lang.gd`).

## Download and install (Windows)

1. Go to [Releases](https://github.com/Anexseus/Dejenol-Redrawn/releases) and download
   `Mordor.zip` (`Mordor-linux.zip` on Linux) from the newest version.
2. Unzip it anywhere, for example `C:\Games\Dejenol Redrawn`, and run `Mordor.exe`.
   Keep the `mordor-media-….pck` file next to it: it holds the pictures.
   Windows may warn that the program is unknown. Choose *More info* and *Run anyway*.
3. The first time, Options opens on the title screen: point the game to your Mordor 1.1
   files (see below). The game cannot be played without them.

There is no installer and nothing is written outside the game folder, except settings and
saved characters in `%APPDATA%\Mordor`. When a new version is out, **Update Now** in the game
downloads and installs it for you.

**Linux:** download `Mordor-linux.zip` from the same release, unzip it and run `Mordor.x86_64`.
The Linux build is made automatically and is less tested than the Windows build.

## Getting the original data

If you do not have Mordor 1.1, get it from the
[publisher's page](https://www.decklinsdemise.com/mordor.htm): buy the full game, or
[download the free demo](https://www.decklinsdomain.info/DsD/mordor1/MordorDemoSetup.exe).
The demo works with this game, but has only the first 3 of the 15 dungeon levels. The
same links are in the game.

Open **Options** on the title screen and use the **Mordor Data** section:

- **Browse…**: point to an installed Mordor 1.1 folder (for example `C:\MORDOR`), or
- **From Installer…**: pick the installer itself (`MordorSetup2026.exe` or
  `MordorDemoSetup.exe`). The files are unpacked directly from it, and nothing is installed.

The game uses `MDATA1`, `MDATA2`, `MDATA3`, `MDATA5` and `MDATA11.MDR`, plus `MORDOR.EXE`
and `MG11.DLL`. The data is read into the settings folder, together with a copy of the
five data files, so your characters keep working if the original folder is moved or the
game is updated. Sounds and help texts are still read from the Mordor folder itself.
The Mordor 1.1 data is required: until it is loaded, *Create*, *Load* and *Run* are
greyed out, and there is no built-in game to play instead. If the data later goes missing,
your characters are kept, untouched, until it is loaded again.

### Mordor II pictures (optional)

The item icons and character portraits from **Mordor II** can be used in the classic look.
Get them under **Mordor II Pictures**, from an installed Mordor II folder or from
`MordorIISetup.exe`. Without them the game uses its own pictures. The modern look always
uses its own pictures.

## Playing

- **F8** switches between the modern and the classic look, also in the main menu and with a
  building open in town. Each look remembers its own window positions.
- **F1** in town opens help. The **Manual** button (in town and in the dungeon) has a full
  manual with the rules, all keys and the differences from the original.
- Dungeon: arrows or W/A/S/D to move, Q/E to step sideways, F to fight, Space for stairs,
  O to open a chest.
- Character tabs: F2, F3, F4, F6, F7 and F9.

### Controller

Pick up a gamepad and the whole game switches to a layout made for it; touch the mouse and
it switches back. Town, the buildings, the character sheet, Cast/Use, the dungeon, combat and
the automap all have their own controller screens, and button prompts show what each button
does. Text fields open an on-screen keyboard. In the dungeon the D-pad walks, LB/RB step
sideways, A acts (stairs, chests, fight), X opens Cast/Use and View opens the big map.

### Differences from the original

The rules are kept as close to the original as possible, with a few deliberate changes:

- A pause button in combat, and sidestep keys.
- The tavern with bounties from Mordor II (can be turned off).
- An optional final boss, the Lord of the Deep, on level 15 (can be turned off).
- *Original Bugs* in Options: fixes for bugs in the original itself, each one a setting and
  all off by default, so the game plays as the original. They cover a monster's defense
  (the original ignores it), chest trap resistance, monster spell damage, the thief's
  reach, companion spells and stoning, monster class odds and the hit points taken back
  when a quest is given up. Each setting explains itself when you point at it.
- Chests disappear after a while.
- No F10 control panel. Windows can be moved and resized directly, and *Reset Windows*
  puts them back.

## Music

The music is the original MIDI soundtrack, read from your own Mordor installation and
played through the free [GeneralUser GS](https://www.schristiancollins.com/generaluser.php)
SoundFont by S. Christian Collins (included in `soundfont/` with its license). Each track is
turned into audio once, in the background, and kept in the game's user folder, so the first
time a track plays it can take a few seconds to start.

If you have your own recordings of the tracks (for example `midi_town.ogg`), put them in a
`music` folder next to `Mordor.exe` or in the game's user folder (`%APPDATA%\Mordor\music` on
Windows), and they are played instead. These are not included.

## Running from source

1. Download Godot 4.8 (standard version) from [godotengine.org](https://godotengine.org).
2. Clone this repository, import `project.godot` and press **F5**.
3. Export for Windows with the *Windows Desktop* preset. This gives one big exe with everything in it.

`scripts/` holds the game code, `scenes/` the scenes and `own_art/`
all the new pictures.

## Tests

The scripts in `tests/` are headless checks, run with for example
`godot --path . -s res://tests/townf8.gd`. Some of them expect the original data in fixed
paths and are mainly kept as documentation.

GitHub Actions runs `tools/ci_tests.sh` on every push: a parse check of all scripts and the
tests that do not need the original data.

## Making a release

Publish a release on GitHub with a tag like `v0.3.0`. The *Release* workflow then stamps
that version into the game, runs the tests, builds the files below and, if the signing key is
set up, `Mordor-android.apk`, and attaches them to the release.

| File | Contents |
|---|---|
| `Mordor.zip`, `Mordor-linux.zip` | The game and the media pack, for new players |
| `Mordor-update.zip`, `Mordor-linux-update.zip` | Only the game; the in-game updater uses these |

The media pack (`mordor-media-<n>.pck`: pictures and soundfont) lies next to the exe and in its
own prerelease, `media-<n>`. It is made once and used by many versions: pictures that are new or
changed since then travel inside the exe. When that part has grown too big, or pictures have been
deleted, raise the number in `tools/media_base.txt`, and the next release makes a new media pack.
If the pack is missing, the game downloads it at the start. See `tools/build_packs.sh`.

For the Android build, add the repository secrets `ANDROID_KEYSTORE_BASE64`,
`ANDROID_KEYSTORE_USER` and `ANDROID_KEYSTORE_PASSWORD`. Without them the APK is skipped.

## Made with AI

This remake was made by one person with a lot of help from AI, and it should be said
plainly:

- **Code:** written with Claude (Anthropic), working from the original game's data files,
  behaviour and manual, and checked by playing.
- **Art:** the pictures in `own_art/` (buildings, dungeon textures, monsters, portraits,
  item icons, effects) were generated with ChatGPT's image generation and then cleaned up,
  cut and adjusted.
- The design, the rules and the world all belong to the original game. This project only
  redraws it.

## Credits and legal

Mordor: The Depths of Dejenol belongs to its original creators. This is an unofficial,
non-commercial fan project and is not affiliated with them. No original data, pictures or
music are distributed here. You need your own copy of the game.

Thanks to [OpenDejenol](https://github.com/uncanardnoir/open-dejenol), which was used as a
reference for how the original plays its music, and to S. Christian Collins for the
GeneralUser GS SoundFont.
