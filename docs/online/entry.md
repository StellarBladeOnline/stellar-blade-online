# Online entry

The module `online.entry` puts an Online entry on SB's title menu. In this build it is a probe for one game test: the
entry shows and logs what reaches it. Choosing it starts nothing. A notice says that Online opens in a later build.

It needs the Steam link and the native part. `coop off` collapses the entry again.

## What it does on the title menu

SB's title menu (`WB_Lobby_Menu_Set`) has 14 fixed buttons. One of them, `WB_Lobby_Menu_Btn_ShortCut`, is collapsed
and SB binds no action to it: the game's code has no handler for it and does nothing when it is accepted. The module
shows that slot with the text Online in the menu's language. SB's `RefreshMenuItem` sets the buttons' visibility again
each time it runs, so a post-hook on it shows the slot again. The module never uses the `TestMap` or `PSN` slots: both
start SB actions.

Two more post-hooks log what reaches the menu's slots: `EventNotification` (`PressAccept` and the other events) and
`EventWidgetFocusActive` (the slot that takes the focus). Each line says whether SB's last input was a gamepad
(`SBBlueprintLibrary::IsLastInputDeviceGamepad`, which reads no when the title has no SB player controller).

Once a title visit it also logs the classes of the player controller, the pawn and the game mode. The same line says
whether the controller is an `SBPlayerController`.

## The newest save in SBO Xion

In a zone of type 5 SB builds EVE again from the save it takes as the newest of its slot list (`0x141cf3750`), not
from the slot it loaded. The native part makes the same pick from the same list and writes it to `coop-status.txt`:

```
newestsave=<slot> count=<entries> entered=<slot> list=<slot>@<time>,...
```

`entered` is the slot the game loaded. `newestsave=off` means another build or `coop off`; `newestsave=? <why>` means a
read failed. Once a stay in SBO Xion the module copies that line to the log.

## Log lines

Every line is in `UE4SS.log` under `[StellarCoop][EN]` and starts with `entry:`.

| Line | When |
| --- | --- |
| `entry: title visit <n>` | The title screen shows |
| `entry: title classes: controller <class> (SBPlayerController: yes\|no), pawn <class>, game mode <class>` | Once a visit |
| `entry: hooks on: RefreshMenuItem, EventNotification, EventWidgetFocusActive` | Once a Lua load |
| `entry: title menu found: ShortCut shown as "<text>" (its visibility was <n>)` | Once a visit |
| `entry: RefreshMenuItem: ShortCut shown as "<text>" (its visibility was <n>)` | Each time SB refreshes the menu |
| `entry: event <event> on <slot> [(the Online entry)] (last input gamepad: yes\|no\|?)` | Each event on a slot |
| `entry: focus on <slot> [(the Online entry)] (last input gamepad: yes\|no\|?)` | Each slot that takes the focus |
| `entry: Online accepted; it opens in a later build (no action)` | `PressAccept` on the Online entry |
| `entry: title visit <n> left: ...` | The counts of the visit |
| `entry: SBO Xion: newestsave=...` | Once a stay in SBO Xion |

`coop entry` prints the module's state: its hooks, the visit and the counts.
