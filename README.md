# BoardSecrets

A movable, semi-persistent World of Warcraft bulletin board that shows the
unobtained collectibles and points of interest for the zone you're standing in.
Classic wooden-border / parchment styling, square icon buttons, hover tooltips
with a live miniature map-pin preview, and one-click waypoints.

`## Interface: 16001`

## Features

- **Zone bulletin board** — entries for the current `uiMapID` are drawn from
  `Data.lua`; anything flagged as obtained vanishes from the board.
- **Semi-persistent** — anchor, `x`/`y` position, scale, collapsed and hidden
  state are saved to `BoardSecretsDB` (account-wide) and the manual/auto
  obtained marks live in `BoardSecretsCharDB` (per character).
- **Wooden & parchment frame** — `UI-DialogBox-Border` edge on an aged
  `UI-Achievement-Parchment-Horizontal` background, with a title header,
  drag-to-move (`SetMovable` + `RegisterForDrag("LeftButton")` +
  `SetClampedToScreen`), a collapse toggle and a close button.
- **Icon grid** — 38×38 buttons with slot borders and hover highlights,
  a pooled button set, and dynamic board height based on the remaining count.
- **Hover tooltip** — name, category (`Collectible` / `Treasure` / `Lore` /
  `Discovery`), hint, subzone and `(X, Y)` coordinates, plus a miniature
  live map preview (`C_Map.GetMapArtLayers` / `GetMapArtLayerTextures`) with a
  pin at the entry's position. Falls back to a note panel if map art is
  unavailable.
- **Click actions** — Left-click sets a user waypoint (`C_Map.SetUserWaypoint`
  + `C_SuperTrack.SetSuperTrackedUserWaypoint(true)`, TomTom fallback, chat
  print as last resort). Shift-Left-click toggles the entry's manually
  obtained mark in `BoardSecretsCharDB.obtained`.
- **Combat safe** — frame creation and layout resizing are guarded by
  `InCombatLockdown()` and deferred to `PLAYER_REGEN_ENABLED`; the grid
  refreshes on `PLAYER_ENTERING_WORLD`, `ZONE_CHANGED*` and quest updates.
- **Minimap button** — left-click toggles the board, left-drag slides the
  button around the minimap edge (angle saved), and `/bs minimap` hides or
  shows it; both the angle and visibility persist in `BoardSecretsDB`.

## Install

Copy this folder into `World of Warcraft/_retail_/Interface/AddOns/BoardSecrets`
and restart (or `/reload`). The folder name must stay `BoardSecrets` so the
`.toc` resolves and the shipped `Textures\pin.tga` path is found.

## Slash commands

`/boardsecrets` or `/bs` — toggle the board

| Command        | Effect                                              |
| -------------- | --------------------------------------------------- |
| `/bs show`     | Show the board                                       |
| `/bs hide`     | Hide the board                                       |
| `/bs toggle`   | Toggle show/hide                                     |
| `/bs reset`    | Reset position, scale, collapsed and hidden state   |
| `/bs mapid`    | Print the current `uiMapID` and coordinates         |
| `/bs list`     | List entries for this zone and their obtain status  |
| `/bs restore`  | Clear manual obtained marks for this zone           |
| `/bs restore all` | Clear manual obtained marks for every zone       |
| `/bs minimap`  | Show/hide the minimap button                        |
| `/bs help`     | Command list                                        |

## Adding your own zones

Entries live in `Data.lua`, keyed by `uiMapID`. Stand in the zone, run
`/bs mapid`, then copy the annotated template at the top of the file — set
`name`, `category`, `hint`, `subzone`, `x`/`y` (0–100), `icon`, and optionally
`questID`, `itemID` or `achievementID` for automatic obtained detection. A
zone-name fallback lookup keeps custom zones working if map IDs are
renumbered between patches.

Sample zones shipped: **Elwynn Forest (1429)** and **Durotar (1411)** — swap in
your own coordinates/icons or add new `uiMapID` tables; the checks and grid
pick them up automatically.

## Files

| File                | Purpose                                          |
| ------------------- | ------------------------------------------------ |
| `BoardSecrets.toc`  | Addon manifest (Interface 16001, SavedVariables) |
| `Data.lua`          | Zone database + `BoardSecrets.Data` accessors    |
| `TooltipPreview.lua`| Miniature map-art preview + pin for the tooltip  |
| `UI.lua`            | Board frame, icon grid pool, tooltip wiring      |
| `MinimapButton.lua` | Draggable minimap toggle button                   |
| `Core.lua`          | Events, saved variables, waypoints, `/bs` slash  |
| `Textures/pin.tga`  | Waypoint pin rendered by TooltipPreview          |
