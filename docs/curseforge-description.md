# PartyAlert

**Summary (short description, max ~150 chars):**
Hear your party change: a sound when someone joins, leaves, goes offline, comes back or becomes leader, and when loot changes.

**Categories:** Audio & Video (main), Miscellaneous

**Logo:** `docs/logo.png` (400×400, made from `docs/logo.svg`)

---

## PartyAlert

A small addon for **WoW: Forever** that plays a sound whenever your party changes, so you notice without watching the party frames.

### What it plays a sound for
| Change | Default sound |
| --- | --- |
| Someone joins (or you join a party) | Party invite |
| Someone leaves (or your party ends) | Invite declined |
| A member goes offline | Raid warning |
| A member comes back online | Map ping |
| The party leader changes | Tutorial popup |
| Loot method or threshold changes | Rewards |

Each change can be switched on or off and given its own sound.

### Loot raid warning
When the loot method or threshold changes, the new one also shows in the middle of your screen, just below the game's raid warnings, e.g. **"Loot: Group Loot (Uncommon)"**, with the threshold in its item-quality color. Only you see it; nothing is sent to chat.

### Choosing sounds
Every row of the settings window has a sound drop-down and a speaker button to hear it. The drop-down has tabs:
- **Interface**: invites, ready check, raid warning, map ping and other game sounds.
- **Spell sounds by class** (Druid, Mage, Paladin, Priest, Rogue, Shaman, Warlock, Warrior, General): 40 sounds such as Polymorph, Frost Nova, Bear Form, Vanish, Kick, Battle Shout, Gun Shot and Hearthstone.
- **Any sound you like**: type a sound kit ID or sound file ID (find them on wago.tools), listen to it and use it.

Click a name to choose it, or its speaker to only listen.

### Settings
Open with `/palert`, the minimap button, or **Options → AddOns → PartyAlert**. Besides the sounds:
- **Mute all party sounds** (keeps your choices).
- **Loot raid warning** on or off.
- **Master channel**: hear the sounds even with sound effects turned off.
- Show or hide the **minimap button**, print each change in chat, **Test all sounds**, **Reset to defaults**.

### Minimap button
Left-click: settings. Right-click: mute or unmute every party sound (the icon turns grey while muted). Drag: move it around the minimap.

### Commands
- `/palert` (or `/partyalert`): open or close the settings
- `/palert test`: play every enabled sound, one after another
- `/palert mute`: mute or unmute every party sound
- `/palert minimap`: show or hide the minimap button
- `/palert debug`: print each detected change in chat

### Notes
- Built for the Forever client (interface 16001).
- Parties only: raids stay silent.
- Changes that arrive together play once, and nothing plays after a login, reload or loading screen.
- Very light: it only reacts to party events, never every frame.

### Credits
- **Darnaris** proposed the whole PartyAlert concept.
- **Yiyo** had the idea for the loot raid warning.

Feedback and bug reports are welcome in the comments.
