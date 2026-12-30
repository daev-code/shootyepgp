# Contributing

**Please contribute to the original.** shootyepgp is other people's work, and an improvement there
reaches everyone who uses it:

- The version we forked, for WoW 1.12: https://github.com/gralle1981/shootyepgp
- The original, for WoW 1.12: https://github.com/Road-block/shootyepgp

Our version is, at least for the time being, a quick fix for our own use. We don't promise to maintain it, and we'd rather
see its changes end up in the original. If you're one of the authors, take whatever is useful.

## How changes are made here

- The tests run with `python -I tests/all.py` and need Python with `lupa`. They only simulate the game, so changes are
  also tried in the game itself.
- Every change gets a line in the changelog.
- Pull requests are squash-merged and the title becomes the commit message.
