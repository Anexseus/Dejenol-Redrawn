# Dejenol Redrawn

A fan remake of **Mordor: The Depths of Dejenol** (1995) made in Godot 4.8.

The game follows the original rules closely (races, guilds, spells, quests, the Seer,
the dungeon levels) and adds a modern look with new art, animated 3D monster figures,
movable windows, controller support and a Danish translation. The classic look can be
switched on at any time with **F8**.

No content from the original game is included in this repository. The game reads the
data from your own copy of Mordor 1.1 instead.

## Getting the original data

Open **Options** on the title screen and use the **Mordor Data** section:

- **Browse…**: point to an installed Mordor 1.1 folder (for example `C:\MORDOR`), or
- **From Installer…**: pick the installer itself (`MordorSetup2026.exe` or
  `MordorDemoSetup.exe`). The files are unpacked directly from it, nothing is installed.

The item icons and portraits from **Mordor II** are optional and only used in the classic
look. Get them the same way under **Mordor II Pictures** (folder or `MordorIISetup.exe`).
Without them the game uses its own pictures.

## Running from source

1. Download Godot 4.8 (standard version) from godotengine.org.
2. Import `project.godot` and press **F5**.

## Music

The original soundtrack is not included. Music files placed in `music/` are played the
way the original did.

## Tests

The scripts in `tests/` are headless checks, run with for example
`godot --path . -s res://tests/townf8.gd`. Some of them expect the original data in fixed
paths and are mainly kept as documentation.
