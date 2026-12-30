# shootyepgp for WoW Forever

Shows the EPGP points a guild keeps in its officer notes, with prices, bids and standings. For the WoW Forever client (Interface 16001). Not tested on Blizzard's servers.

The guild has to keep its points in officer notes, in shootyepgp's format.

## Where it comes from

| | |
|---|---|
| Fork of | https://github.com/gralle1981/shootyepgp |
| Started from | commit [`c7f6fc75c1`](https://github.com/gralle1981/shootyepgp/commit/c7f6fc75c14ddd64d1d84a3b4ca803a2b70c0ba9), version 3.60 |
| Authors | Roadblock, with the prices of gralle1981's version. The original is https://github.com/Road-block/shootyepgp |
| Licence | none stated in the source repo; the original is MIT |

This isn't the authors' version but, at least for now, a quick fix of it. If you want to contribute, please consider
the original first: see [CONTRIBUTING.md](CONTRIBUTING.md). Problems with our changes belong here, not with the authors.

## What we changed

- Port to the Forever client that only reads points and never writes guild notes. Awards, decay and imports are done with the 1.12 version.
- Same note format, messages, prices and rank order as 3.60.
- Standings, bids, loot, reserves, alts, logs, options and help are in one window.
- Item prices in tooltips, clickable bids and loot announcements.
- Minimap button.

### Missing compared with the 1.12 version

- Everything that changes points: awarding EP and GP to a member, the raid or the reserves, decay, reset and import. That also goes for the reminder to award a boss and the question to charge GP for an item.
- Changing a member's rank override. Existing ones are still read.
- The slash commands for clearing loot and logs, printing the progress and offspec price, and restarting. The window has buttons for clearing and shows the settings.
- FuBar support. There's a minimap button instead.
- The new window is in English only. The messages still have their Chinese translation.

More in [CHANGELOG.md](CHANGELOG.md). [Every changed line](https://github.com/daev-code/shootyepgp/compare/c7f6fc75c1...main).

## Install

`git clone https://github.com/daev-code/shootyepgp.git` in `Interface\AddOns`, or give that link to a tool that installs addons
from git. If you download the zip instead, rename the folder in it to `shootyepgp`: the game needs that exact name.

It replaces the original version: both use the same folder and settings.

## Tests

Offline, against a simulated game. They need Python with `lupa` and nothing else.

    python -I tests/all.py

`tests/client_names.txt` lists the client's functions and events. Add a name there if a test says it's unknown but the
client has it.

---

The original readme:

# shootyepgp
Guild Helper addon for EPGP loot system in WoW (1.12)

## setup
shootyepgp requires some modifications to guild permissions for officer notes by the guild leader.  

### Version 3.x (current)
- officer notes must be set to visible by all and editable **only** by the EPGP admins (eg. officer rank+)
- public notes are not in use by the addon

#### _Version 2.x (deprecated)_ 
- _public and officer notes must be set to visible by all._
- _both public and officer notes **must** be editable **only** by the EPGP admins (eg. officer rank+)_

## tips
Create a new chatframe (right-click > create new window on chat tab) and name it `debug` (capitalization doesn't matter)  
Most of the information messages will now print on that frame and not clutter your default chatframe.

## usage
Right-click on minimap or FuBar shootyepgp icon will show all available settings.  
Left-click shows the standings window with everyone's EP, GP and PR values. 
The standings window can also be toggled with **/shooty show** chat command. 

## features
- EPGP standings list (all)
- Simple chatlink click to bid on items (all)
- Item Bids list (admin/ML)
- Item GP prices on item tooltips (all)
- Export standings to csv (all)
- Configurable EPGP Decay (admin)
- Configurable Offspec discount (admin)
- Guild Progression multiplier (admin)
- Reserves - *standby list EP* - with alts support (admin and all)

Addon has been designed so that basic member functionality is usable even without the addon. 
- `/w <masterlooter name> +` (for main spec) or `/w <masterlooter name> -` (for off spec) after the loot officer links a piece of loot and asks for bids in raid chat.  
- Type `/x +` (where x is the number of the custom channel) or `/x +MainName` if on an alt to respond to a standby list afk check.  
Having the addon makes everything more convenient, but is not mandatory.

## features by DRepetsky
- allows rank priority, defined in ranks.lua
- allows rank overriding in case some officer alt needs admin rights and alt priority
- simplifies ML by allowing to ctrl-click bid to give item, or shift-click to process tmog traded items

## epgp basics and help
[shootyepgp wiki](https://github.com/Road-block/shootyepgp/wiki)

## download
- Release version: Download shootyepgp-x.y-11200.zip file from [latest](https://github.com/Road-block/shootyepgp/releases/latest) and extract to AddOns folder.
- *Alpha version: Download shootyepgp-master.zip from [here](https://github.com/Road-block/shootyepgp/archive/master.zip) extract to AddOns folder and **remove** the -master suffix from the folder so it's just `shootyepgp`.*
