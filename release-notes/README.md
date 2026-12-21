# Release notes

One file for each version, named after the tag, for example `v0.4.0.md`. The text is shown on
GitHub and in the game's update window, where it is plain text.

To publish a version:

1. Set `VERSION` in `scripts/updater.gd` and add `release-notes/v<version>.md`, and merge to main.
2. On GitHub, open Actions, choose "Publish new version" and press "Run workflow".
