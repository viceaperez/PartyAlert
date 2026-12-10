-- SpellSounds: spell sounds the picker offers, grouped by class.
-- Keys are "kit:<SoundKitID>". Traced in the Forever client's own tables (build 1.60.1.71346, 2026-12-10):
-- Spell -> SpellXSpellVisual -> SpellVisualEvent -> SpellVisualKitEffect (EffectType 5 = sound kit);
-- each one is the sound only that spell (or a few) plays, mostly its impact, checked against the
-- file names in the community listfile (polymorphtarget.ogg, frostnova.ogg, ...).

local _, ns = ...

ns.SPELL_SOUNDS = {
	{ name = "Druid", sounds = {
		{ key = "kit:363903", label = "Bear Form" },
		{ key = "kit:363982", label = "Cat Form" },
		{ key = "kit:1482", label = "Healing Touch" },
		{ key = "kit:3229", label = "Rejuvenation" },
		{ key = "kit:5734", label = "Moonfire" },
		{ key = "kit:5895", label = "Starfire" },
		{ key = "kit:2579", label = "Entangling Roots" },
		{ key = "kit:5737", label = "Tranquility" },
		{ key = "kit:37", label = "Rebirth" },
	} },
	{ name = "Mage", sounds = {
		{ key = "kit:1372", label = "Polymorph" },
		{ key = "kit:3076", label = "Frost Nova" },
		{ key = "kit:7", label = "Frostbolt" },
		{ key = "kit:1507", label = "Fireball" },
		{ key = "kit:6539", label = "Arcane Explosion" },
		{ key = "kit:3227", label = "Counterspell" },
		{ key = "kit:3226", label = "Blink" },
	} },
	{ name = "Paladin", sounds = {
		{ key = "kit:1430", label = "Holy Light" },
		{ key = "kit:1431", label = "Lay on Hands" },
		{ key = "kit:39", label = "Divine Shield" },
		{ key = "kit:3329", label = "Hammer of Justice" },
		{ key = "kit:1270", label = "Judgement" },
	} },
	{ name = "Priest", sounds = {
		{ key = "kit:1434", label = "Flash Heal" },
		{ key = "kit:1272", label = "Holy Nova" },
		{ key = "kit:3086", label = "Mind Blast" },
	} },
	{ name = "Rogue", sounds = {
		{ key = "kit:3324", label = "Vanish" },
		{ key = "kit:3325", label = "Stealth" },
		{ key = "kit:3339", label = "Sprint" },
		{ key = "kit:7674", label = "Kick" },
	} },
	{ name = "Shaman", sounds = {
		{ key = "kit:305443", label = "Chain Lightning" },
		{ key = "kit:3316", label = "Purge" },
	} },
	{ name = "Warlock", sounds = {
		{ key = "kit:743", label = "Death Coil" },
		{ key = "kit:3231", label = "Fear" },
	} },
	{ name = "Warrior", sounds = {
		{ key = "kit:3113", label = "Battle Shout" },
		{ key = "kit:3330", label = "Charge" },
		{ key = "kit:3660", label = "Shield Wall" },
		{ key = "kit:5674", label = "Whirlwind" },
		{ key = "kit:3218", label = "Heroic Strike" },
		{ key = "kit:3071", label = "Recklessness" },
	} },
	{ name = "General", sounds = {
		{ key = "kit:3315", label = "Hearthstone" },
		{ key = "kit:1148", label = "Gun Shot" },
	} },
}
