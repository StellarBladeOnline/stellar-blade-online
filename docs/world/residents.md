# Xion's residents

SBO Xion is empty of the game's own people. This module puts the ones back that a player needs there, each at the place
the game's Xion has for them or beside one of SBO's own spots.

## Who stands where

| Who | Place | Save | What the talk prompt opens |
|---|---|---|---|
| Kaya | Behind the counter of her shop, where she stands in the game | Any | The Beta Seeds shop: Survival Protocol's menu on REWARDS |
| Kasim | In front of his hair salon, where he stands in the game | Online | The game's own Hair Salon page |
| Nova | By the raid post, between Lieutenant Aria and Adam near the Tetrapod | Online | Her talk, see [Raid bosses](raids.md) |
| The raid post | A command desk and a terminal beside Nova, with a cool light | Any | The raid page, off the Online save |

Kaya's body and her face are two meshes of the game. The face follows the body's pose, so the [arrival
movie](../online/arrival.md) can move it.

Kaya's shop and the raid page need Survival Protocol. Without it Kaya stands there with no prompt.

Each one greets EVE once when she comes within 4 m. The greeting plays again after she was 12 m away. Nova moves her
hands while her talk box is open. They have no voice.

Nova uses the game's masked scavenger. Her look has not been decided for good. `world/residents/cast.lua` holds the one
line that names it.

The raid post is the raid captain's command post: a console in two parts, a table with a hologram of the Behemoth, old
monitors, radio sets, cases and posters. A yellow steel frame spans it and
[Lieutenant Aria's training ground](../fight/classes.md#lieutenant-arias-training-ground) beside it. The console, the table, the
terminal, one crate and the frame's legs block EVE. She walks through the small parts.

The hair salon needs EVE in the world with no menu open. When the game refuses, a notice says so. The changes made there
are the game's own.

## How it works

`world/residents/cast.lua` lists each one with its mesh, its clips, its place and its light. The meshes and clips are the
game's own files on the player's PC. The mod ships none of them. `world/residents/post.lua` lists
the parts of the raid post. They go on the console's actor, one every 250 ms once it stands.

`world/residents/stand.lua` makes a body once EVE is within 150 m of it in SBO Xion, one every 250 ms at most. The body
goes when she is 160 m away, leaves the map or turns SBO off. It is a plain actor with no character, no AI and no
table row. The bodies have no collision. So it cannot fight, die or reach a save. The paths of the actors are kept in `sbo-residents.txt`. The
next Lua load removes what the one before left.

A mesh or clip loads off the game thread (`load.lua`). One that is missing on the PC gives one log line. The others
stand without it. The mod asks for it again after 2 s, then every 30 s.

The Hair Salon page opens through the native export `sbo_salon_open` (`native/src/world/residents/salon.h`). It makes the
call the game's own UI manager makes for the page type 220. It does nothing while the game is not playing, while the
pause menu is open or while another request of the manager waits. A fault turns this part off for the run.

The log lines start with `[SBO][XION] residents:`.
