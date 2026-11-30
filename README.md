# Lens Plates

A focused nameplate addon for World of Warcraft (Retail, Midnight). Built from scratch; not a fork of any other addon.

Version 1 scope: plate customisation, class/spec/role icons (allies and enemies), friendly healer icons, arena numbers, Blitz flag and orb indicators, totem indicators. Every feature can be switched off and customised, and nothing ships until it has worked in a real match.

## Lens Plates (version 1)

`LensPlates/` is the addon. Type `/lens` for settings, `/lens test` to show sample icons on every visible nameplate.

| Feature | How it works in Midnight |
|---|---|
| Class, spec, role icons | Allies: read from the unit. Enemies in battlegrounds: scoreboard class by player name. Arena enemies: spec drawn by Blizzard's arena spec helper. |
| Healer icons | Allies: group role. Enemies: scoreboard role (BGs) or readable spec (arena). |
| Arena numbers | Plate name matched to arena1..3 by name (UnitIsUnit doesn't match in Midnight). |
| Flag and orb carriers | Battlegrounds expose carriers as arena1..5 units (BG Lens method); matched to plates by name. Own team's carriers are read from their plate. |
| Totems | Enemy minion that isn't a pet. Casting = Capacitor, channelling = Psyfiend. Buffs (Grounding, Healing Stream) drawn by Blizzard's aura container. In PvP, enemy totems are shown and other minions hidden; settings come back when you leave. |
| Style | Health bar texture (LibSharedMedia supported), name size and outline, class-coloured ally names. |

One icon slot per plate, priority carrier > healer > class/spec/role. Every feature has an on/off switch and a "Show in" setting (default: arena, battlegrounds and Blitz).

Build: `./build.sh`. Smoke tests on a fake game API: `pip install lupa && python3 tests/run.py`.

## Phase 0: Lens Plates Probe

`LensPlatesProbe/` is a small test addon. It records, for each context (arena, Solo Shuffle, Blitz, battleground, world, city; in and out of combat), whether each game API Lens Plates would rely on returns a usable value, a secret value, or nothing.

1. Copy `LensPlatesProbe` into `World of Warcraft/_retail_/Interface/AddOns/`.
2. Play a few arena games, a Blitz match and a battleground. Shaman opponents help (totems).
3. Type `/lpp` for the current context, or `/lpp all`. `/reload` or log out to save.
4. The log is in `WTF/Account/<account>/SavedVariables/LensPlatesProbe.lua`.

The probe never stores names or GUIDs, and never compares a value before checking it isn't secret.

## Lens Targeted By (test addon)

`LensTargetedBy/` is a separate test addon: a class-coloured pip for each enemy player it can ask about, lit while that enemy targets you. `/ltb test` to place it (drag to move, mouse wheel to scale, Shift + wheel for pip size, Ctrl + wheel for gap), `/ltb` for commands.

Midnight makes "is this enemy targeting me?" a secret for enemy players (checked in a battleground, 30 Nov 2026: `UnitIsUnit("nameplateNtarget", "player")` secret). It can't be counted, so there's no number: each pip's opacity comes from `C_CurveUtil.EvaluateColorValueFromBoolean`. Coverage: every enemy in arena (arena1-5); elsewhere only enemies with a nameplate, your target/focus/mouseover, and your teammates' targets.
