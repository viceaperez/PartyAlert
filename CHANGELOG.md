# PartyPing

## v0.2.0
- New settings window: each party change has an on/off box, a sound drop-down and a speaker button
  to hear its sound. In the drop-down, click a name to choose it (it plays), or its speaker to only listen.
- "Test all sounds" and "Reset to defaults" buttons; the debug messages switch is in the window too.
- A sound drop-down is greyed out while its change is turned off.
- Starting a test again stops the one still playing.
- Minimap button: left-click opens the settings, right-click mutes or unmutes every party sound
  (the icon turns grey while muted), drag to move it. Hide it in the settings or with `/pping minimap`.
- "Mute all party sounds" switch in the settings and `/pping mute`. Muting keeps your choices, and
  "Test all sounds" still plays.
- Spell sounds: the sound chooser has tabs (Interface, then Druid, Mage, Paladin, Priest, Rogue, Shaman,
  Warlock, Warrior, General) with 40 spell sounds, from Polymorph, Kick and a gun shot to Forever's new Bear
  Form and Cat Form sounds.
- Custom sounds: type any sound kit ID or sound file ID, listen to it, and use it. An ID the game
  doesn't have is refused with a message.
- Loot raid warning: when the loot method or threshold changes, the new one shows in the middle of
  your screen like a raid warning ("Loot: Group Loot (Uncommon)"). Only you see it; switch it off in
  the settings. It shows even while party sounds are muted.
  Idea by Yiyo.
- Hover hints use PartyPing's own tooltip instead of the game tooltip, which addon code must not take
  over (it could leave the next unit tooltip blank in instances).

## v0.1.0
- First release of the addon concept proposed by Darnaris.
- Plays a sound when your party changes: someone joins or leaves (you joining or the party ending
  counts too), the leader changes, a member goes offline or comes back online, or the loot method or
  threshold changes.
- A different built-in sound for each change, picked in the settings window (`/pping`).
- Party only: raids stay silent.
- `/pping test` plays every enabled sound; `/pping debug` prints each detected change.
