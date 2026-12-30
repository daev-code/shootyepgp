# Contributing

**If you can, please contribute to the original instead.** shootyepgp is other people's work, and an improvement there
reaches everyone who uses it:

- The version we forked, for WoW 1.12: https://github.com/gralle1981/shootyepgp
- The original, for WoW 1.12: https://github.com/Road-block/shootyepgp

Our version is, at least for the time being, a quick fix for our own use. We don't promise to maintain it, and we'd rather
see its changes end up in the original. If you're one of the authors, take whatever is useful.

## What belongs where

| | |
|---|---|
| New features, or problems the original has too | The original |
| Problems with something [we changed](README.md#what-we-changed) | An issue or pull request here |
| Problems that only happen on the WoW Forever client | Here, because the original is for WoW 1.12 |

If you're not sure, open an issue here.

## Pull requests here

Keep them small, and add a line to the changelog. Run the tests, which need Python with `lupa`:

    python -I tests/all.py

They only simulate the game, so please also try your change in the game and say what you tested.

Pull requests are squash-merged and the title becomes the commit message.
