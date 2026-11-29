# Lens Plates

A focused nameplate addon for World of Warcraft (Retail, Midnight). Built from scratch; not a fork of any other addon.

Version 1 scope: plate customisation, class/spec/role icons (allies and enemies), friendly healer icons, arena numbers, Blitz flag and orb indicators, totem indicators. Every feature can be switched off and customised, and nothing ships until it has worked in a real match.

## Phase 0: Lens Plates Probe

`LensPlatesProbe/` is a small test addon. It records, for each context (arena, Solo Shuffle, Blitz, battleground, world, city; in and out of combat), whether each game API Lens Plates would rely on returns a usable value, a secret value, or nothing.

1. Copy `LensPlatesProbe` into `World of Warcraft/_retail_/Interface/AddOns/`.
2. Play a few arena games, a Blitz match and a battleground. Shaman opponents help (totems).
3. Type `/lpp` for the current context, or `/lpp all`. `/reload` or log out to save.
4. The log is in `WTF/Account/<account>/SavedVariables/LensPlatesProbe.lua`.

The probe never stores names or GUIDs, and never compares a value before checking it isn't secret.
