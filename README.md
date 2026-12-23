# PartyAlert

A small World of Warcraft addon for WoW Forever: it plays a sound whenever your party changes, so you
notice without watching the party frames.

| Change | Default sound |
| --- | --- |
| Someone joins (or you join a party) | Party invite |
| Someone leaves (or your party ends) | Invite declined |
| A member goes offline | Raid warning |
| A member comes back online | Map ping |
| The party leader changes | Tutorial popup |
| Loot method or threshold changes | Rewards |

The settings window (`/palert`, or Options > AddOns) has one row per change: an on/off box, a sound
drop-down and a speaker button to hear it. The drop-down has tabs: Interface sounds, then 40 spell
sounds grouped by class (Polymorph, Frost Nova, Bear Form, Vanish, Kick, Battle Shout, Gun Shot, Hearthstone, ...).
Click a name to choose that sound or its speaker to only listen. At the bottom you can type any sound
kit ID or sound file ID (find them on [wago.tools](https://wago.tools)), listen to it and use it. Below: mute all, the loot raid warning (the new loot method and threshold in the middle of your
screen, only for you), the Master channel switch (heard even with sound effects
muted), the minimap button, debug messages, **Test all sounds** and **Reset to defaults**. Raids stay
silent. Changes that arrive together are read once on the next frame, so a single change plays once,
and nothing plays after a login, reload or loading screen.

## Minimap button
Left-click: settings. Right-click: mute or unmute every party sound (the icon turns grey while muted).
Drag: move it around the minimap.

## Commands
- `/palert` (or `/partyalert`): open or close the settings window (also under Options > AddOns)
- `/palert test`: play every enabled sound, one after another
- `/palert mute`: mute or unmute every party sound
- `/palert minimap`: show or hide the minimap button
- `/palert debug`: print each detected change to chat

## Development
Headless tests (lint + WoW API stubs, run with [Elune](https://github.com/meorawr/elune), downloaded on the first run):

```
cd tests
npm install
npm test
```

## Releasing
Releases are built by [BigWigsMods/packager](https://github.com/BigWigsMods/packager): add the notes to
`CHANGELOG.md`, then push a tag `vX.Y` (or `vX.Y-betaN`; X = version, Y = revision). The workflow runs the tests,
fills the `.toc` version and uploads the zip to GitHub Releases and to CurseForge (project 1865300,
with the repo's `CF_API_TOKEN` secret).

## Credits
- **Darnaris**: proposed the whole PartyAlert concept, a sound for every change in your party.
- **Yiyo**: the idea for the raid warning when the loot method changes.

## License
MIT
