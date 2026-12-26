# Lens Plates

A focused nameplate addon for World of Warcraft (Retail, Midnight). Built from scratch; not a fork of any other addon.

Version 1 scope: plate customisation, class/spec/role icons (allies and enemies), friendly healer icons, arena numbers, Blitz flag and orb indicators, totem indicators. Every feature can be switched off and customised, and nothing ships until it has worked in a real match.

## Lens Plates (version 1)

`LensPlates/` is the addon. Type `/lensplates` for settings, `/lensplates test` to show sample icons on every visible nameplate.

| Feature | How it works in Midnight |
|---|---|
| Class, spec, role icons | Allies: read from the unit. Enemies in battlegrounds: scoreboard class by player name. Arena enemies: spec drawn by Blizzard's arena spec helper. |
| Healer icons | Allies: group role. Enemies: scoreboard role when readable. When the game hides the role, the game draws the cross itself: Blizzard's arena spec helper in arena, a sprite sheet picked by the hidden role in battlegrounds. |
| Arena numbers | Plate name matched to arena1..3 by name (UnitIsUnit doesn't match in Midnight). |
| Flag and orb carriers | Battlegrounds expose carriers as arena1..5 units (BG Lens method); matched to plates by name. Own team's carriers are read from their plate. |
| Totems | Enemy minion that isn't a pet. Casting = Capacitor, channelling = Psyfiend. Buffs (Grounding, Healing Stream) drawn by Blizzard's aura container. Plates for all totems, important ones only, or none. In PvP, other minions are hidden; settings come back when you leave. |
| CC and defensives | Left to the MiniAuras addon. Lens Plates can line its icons up with our health bars, opens its settings, and in test mode sketches its icons on a friendly target. |
| Diminishing returns | Arena: Blizzard's own DR icons on its arena frames (everyone's crowd control) are mirrored onto the plate with hooks; their contents can be secret, so icon and immune flag are passed on unread. Elsewhere the game shares nothing, so your own targeted casts are counted as in BG Lens, with DRList-1.0 (`LensPlates/Libs`, MIT) for the kinds. Reset is 20 s since 12.1. |
| Target count | BG Lens's method: teammates' targets (`raidNtarget`, `partyNtarget`) are matched to enemy plates by name, counted when a target changes and twice a second. Pips take the class colour of the teammate targeting. |
| Targeted by | A movable row on screen, not on plates; off by default. Whether an enemy targets you is secret, so `UnitIsUnit(enemytarget, "player")` goes unread through `C_CurveUtil.EvaluateColorValueFromBoolean` to `SetAlpha`. Arena: arena1-5. Elsewhere: nameplates, target, focus, mouseover and teammates' targets. |
| Out of range | `C_Spell.IsSpellInRange` with one of your own spells, ten times a second (BG Lens method and spell list), or with your kick. The whole UnitFrame fades; the cast bar can ignore that. Unknown range stays bright. |
| Who interrupted a cast | The interrupt event carries the kicker's GUID. In PvP it is secret, so it is passed unread from GUID to name and class to text, colour and icon (`Cast.ShowKick`). The icon is the class's usual kick, a cell of `Media/KickIcons.tga` (`tools/kick_icon_art.py`). |
| Style | Health bar texture (LibSharedMedia supported), name size and outline, class-coloured ally names. |

One icon slot per plate, priority carrier > healer > class/spec/role. Every feature has an on/off switch and a "Show in" setting (default: arena, battlegrounds and Blitz).

Build: `./build.sh`. Smoke tests on a fake game API: `pip install lupa && python3 tests/run.py`.

Translations: `LensPlates/Locales/`, the same way BG Lens does them. `L["English text"]` gives the text in the game's language and falls back to the English, so English clients are unchanged. Settings-page labels, tooltips and choices are translated where they are drawn. `Locales/enUS.lua` lists every text (rewrite it with `python3 tools/locale_template.py`; add a language tag to also update that language's file); `zhCN.lua` is Simplified Chinese. On Chinese and Korean clients (by `GetLocale()` only) the bundled fonts, which have no CJK letters, draw in the game's font instead (the saved choice is kept) and the game's own fonts for that language are offered. `tests/translations.py` checks all of it.
