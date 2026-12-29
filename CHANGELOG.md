# Changelog

Our changes only.

## [3.60-forever.1] - 2026-12-30

Changes from shootyepgp 3.60:

### Changed

- Port to the Forever client that only reads points and never writes guild notes. Awards, decay and imports are done with the 1.12 version.
- Same note format, messages, prices and rank order as 3.60.
- Standings, bids, loot, reserves, alts, logs, options and help are in one window.
- Item prices in tooltips, clickable bids and loot announcements.
- Minimap button.

### Removed

- Everything that changes points: awarding EP and GP to a member, the raid or the reserves, decay, reset and import. That also goes for the reminder to award a boss and the question to charge GP for an item.
- Changing a member's rank override. Existing ones are still read.
- The slash commands for clearing loot and logs, printing the progress and offspec price, and restarting. The window has buttons for clearing and shows the settings.
- FuBar support. There's a minimap button instead.
- The new window is in English only. The messages still have their Chinese translation.
