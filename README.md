# ZoneQuests

A lightweight addon for **World of Warcraft: Forever** that filters your quest tracker to the quests for the zone you're in.

When you're questing in a zone, you only care about what you can do there. ZoneQuests adds a single **"Current zone only"** checkbox above the quest tracker. Turn it on, and the tracker shows just the quests that belong to your current zone, updating by itself as you travel. Turn it off, and your normal tracked quests come back exactly as they were.

## Features

- **One checkbox, no clutter.** Sits above the quest tracker. No extra panels or windows.
- **Follows you.** The tracker updates when you change zones, after loading screens, and when you get off a boat.
- **Catches quests from other zones.** A quest counts for the current zone if it's filed under that zone in your quest log, _or_ if it has an objective or turn-in on the zone's map. Quests like _The Missing Diplomat_, which start in one zone and send you to another, show up where you need them.
- **Live updates.** Accept, complete or abandon a quest and the tracker re-filters within a moment.
- **Gives you your setup back.** Your own tracked quests are saved when the filter turns on and restored when it turns off.
- **Remembers your choice** between sessions.
- **Combat-safe.** Tracker changes wait until you're out of combat.
- Your choices win. Untrack a quest and it stays hidden; track one from another zone and it stays pinned until you untrack it.

## Installation

The addon folder **must be named `ZoneQuests`** (matching `ZoneQuests.toc`), or WoW won't load it.

Your Forever addons folder is:

- **Windows:** `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`
- **macOS:** `/Applications/World of Warcraft/_forever_/Interface/AddOns/`

Not sure where your game is installed? In the Battle.net launcher, click the gear icon next to **Play** and choose **Show in Explorer** (or **Show in Finder**).

**With git:** from inside the `AddOns` folder, run

```
git clone https://github.com/zarkasias/zonequest.git ZoneQuests
```

**Without git:** download the ZIP from GitHub, extract it, and rename the extracted folder (for example `zonequest-main`) to `ZoneQuests`. Then move it into `AddOns`.

Check that you end up with `AddOns/ZoneQuests/ZoneQuests.toc`, not a folder nested inside another folder. Then fully restart WoW and make sure **ZoneQuests** is enabled under **AddOns** on the character select screen.

## Usage

| Action                      | What it does                                                          |
| --------------------------- | --------------------------------------------------------------------- |
| Click **Current zone only** | Turns the zone filter on or off                                       |
| `/zq`                       | Same as clicking the checkbox                                         |
| `/zq debug`                 | Prints your zone, map ID, filter state and the matched quests to chat |
| `/zq reset`                 | Forgets hidden and pinned quests                                      |

## How it works

- **Zone matching:** ZoneQuests walks the quest log, where each quest sits under a zone header. Quests under a header matching your current zone (`GetRealZoneText()`) are included. It also asks the map which quests have something on it (`C_QuestLog.GetQuestsOnMap`) and includes those, so turn-ins in other zones aren't missed.
- **Tracker updates:** the addon compares what's tracked with what should be tracked and only adds or removes the difference. That keeps it from triggering its own updates in a loop.
- **Debouncing:** bursts of game events (zone changes, quest log updates, loading screens) are collapsed into a single refresh.
- **Safety:** ZoneQuests only uses Blizzard's public quest API and never modifies Blizzard's own frames. The checkbox is a separate frame anchored to the tracker.

## Known limitations

- The quest tracker has a maximum number of quests it can show. In a zone with more quests than that, some won't appear.
- When the filter is turned off, the tracker returns to the quests you were tracking when it was turned on. Quests you picked up while it was on won't stay tracked unless you track them again.
- Quests under non-zone headers (class quests, professions, dungeons, holiday events) only show if they also have something on the current map.

## Compatibility

Built for **World of Warcraft: Forever**, which uses the modern (Mainline) WoW interface and API. It won't work on Classic Era as written.

If the addon shows as **out of date** after a patch, find the current interface number in game with:

```
/dump (select(4, GetBuildInfo()))
```

and update the `## Interface:` line in `ZoneQuests.toc`.

## Project structure

```
ZoneQuests.toc   -- addon manifest
Core.lua         -- everything else
README.md
```

## Feedback

Found a bug or have an idea? Open an issue on [GitHub](https://github.com/zarkasias/zonequest/issues).

## Author

Written by [zarkasias](https://github.com/zarkasias).
