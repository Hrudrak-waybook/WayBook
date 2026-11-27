# WayBook

An address book for your waypoints.

Save a place, give it a note and as many reusable tags as you want, and find
it again in a browsable, searchable list. Double-click a row and WayBook's
arrow points you at it. It keeps count of how often you go there and when you
were last there.

WayBook stands on its own. It needs no other addon.

Upgrading from a version before 1.29.0? Your waypoints come across by
themselves the first time you log in, so long as TomTom is still installed at
that moment. Nothing is written back to it, and it is never read again
afterwards.

**[Read the user guide](https://hrudrak-waybook.github.io/WayBook/)** for the
full walkthrough.

Runs on Retail, on WoW Forever and on Mists of Pandaria Classic. Forever
shares the Retail build.

1.29.0 and 1.30.0 rebuilt the addon from the inside out, and testing is still
going on. MoP Classic has been through it, Retail is part way, and Forever has
not been loaded at all. The last version tested end to end was 1.28.0, on
2026-08-16, against Retail 12.1.0 and MoP Classic 5.5.4.

## Features

- **Search** across labels, zones and notes. Space-separated words are ANDed,
  so `bank org` and `org bank` both find the Orgrimmar bank.
- **Group** by zone, by tag, by faction, or not at all. Grouping by tag is true
  many-to-many: a waypoint tagged "Auctioneer, Klaxxi, Quartermaster" appears
  under all three headers.
- **Tags** you define once and reuse, shown as small pill badges under each
  row, sized by their own slider. Unused tags prune themselves out of the
  picker automatically.
- **Faction** as a field of its own, picked in the Edit window or filled in
  from your target's reputation. Show it on the row, or sort by it.
- **Notes** per waypoint, free text, searchable.
- **Visit tracking** with a count and a last-visited timestamp.
- **Distance column** and a nearest-first sort, both live-updating as you move.
- **Choose your columns**: label, zone, faction, tags, coordinates, visits, distance.
- **Book icon** on any waypoint tagged "Quest".
- **Its own map art**: waypoints you add through WayBook show the WayBook logo
  on the world map and a gold arrow on the minimap, drawn large enough to
  pick out at a glance.
- **Share** a waypoint as a `/way` line, copyable or inserted into your chat
  box. `/way` is the common currency for coordinates in WoW, so the line works
  for whoever you hand it to.
- **Waypoint lists.** Select a set of rows, save them under a name, and hand
  the lot to another WayBook user as a block of text. Notes and tags travel
  with them. A list that came in through an import can be removed again whole,
  waypoints and all.
- **Type a waypoint in** for somewhere you have never been:
  `/wb Duskwood 17.0 54.8 Night Watch Guard #3`.
- **Continent and zone pickers** in the Edit window, so a waypoint can be moved
  anywhere, not just within the zone it was made in. The Zone list is one flat
  list of the chosen continent's zones.
- **Export** the whole book, or just what your search currently matches.
- **Collapse to a text bar**, opt-in, so WayBook stays available without
  occupying the screen. Click the bar to open the list, click it again to put
  it away.
- **Colorblind-friendly palette** as an option, using the Okabe-Ito color set.
- **A list-only main window.** The **Options** button at the bottom opens one
  window that holds every setting, all visible at once with no scrolling.
- **Resizable window**, dragged from the corner grip. The list widens with it,
  and the size is remembered.
- **Live size preview** under Sizes in the Options window, so the two size
  sliders can be judged as you drag them.
- **Four key bindings**, none set by default.

Everything is saved per character. Different characters want to remember
different places.

## Installation

Install through the CurseForge app, or drop the `WayBook` folder into
`World of Warcraft\_retail_\Interface\AddOns\`,
`World of Warcraft\_forever_\Interface\AddOns\` or
`World of Warcraft\_classic_\Interface\AddOns\`.

## Slash commands

| Command | Result |
|---|---|
| `/waybook` or `/wb` | Open the main window |
| `/waybook options` or `/wb config` | Open or close the Options window |
| `/wb <zone> <x> <y> <title>` | Add a waypoint. The title is optional |

## Key bindings

Set these yourself under **Key Bindings → WayBook**. None are bound by
default.

| Action |
|---|
| Toggle waypoint list |
| Toggle options |
| Add waypoint |
| Clear the arrow |

## Row interactions

| Action | Result |
|---|---|
| Click | Select the row |
| Shift-click | Select every row from the last one you selected down to this one |
| Double-click | Point the arrow at this waypoint. The row flashes blue and a chime plays |
| Right-click | Open the Edit window for label, note, tags and faction, where the Share button lives |
| Red minus | Delete. Asks first, unless you turn "Confirm deletions" off in the Options window |

## License

MIT. See [LICENSE](LICENSE).
