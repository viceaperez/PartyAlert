# PartyAlert

## v1.1
- Fixed: after the loot raid warning had shown, real raid warnings could fail to appear or play their
  sound until a `/reload`. The loot warning now has its own text, just below the game's raid warnings.

## v1.0
First release, of the addon concept proposed by Darnaris.
- Plays a sound when your party changes: someone joins or leaves (you joining or the party ending
  counts too), the leader changes, a member goes offline or comes back online, or the loot method or
  threshold changes. Party only: raids stay silent.
- Loot raid warning: when the loot method or threshold changes, the new one also shows in the middle
  of your screen like a raid warning ("Loot: Group Loot (Uncommon)"). Only you see it; switch it off
  in the settings. It shows even while party sounds are muted. Idea by Yiyo.
- Settings window (`/palert`, the minimap button, or Options > AddOns): each party change has an
  on/off box, a sound drop-down and a speaker button to hear its sound.
- Sound chooser with tabs: Interface sounds, then 40 spell sounds by class (Druid, Mage, Paladin,
  Priest, Rogue, Shaman, Warlock, Warrior, General), from Polymorph, Kick and a gun shot to Forever's
  new Bear Form and Cat Form sounds. Or type any sound kit ID or sound file ID, listen to it and use
  it. Click a name to choose it, or its speaker to only listen.
- Mute all party sounds (keeps your choices), play on the Master channel so sounds are heard even with
  sound effects off, "Test all sounds" and "Reset to defaults".
- Minimap button: left-click opens the settings, right-click mutes or unmutes every party sound (the
  icon turns grey while muted), drag to move it.
- Commands: `/palert` (or `/partyalert`), `/palert test`, `/palert mute`, `/palert minimap`,
  `/palert debug`.
