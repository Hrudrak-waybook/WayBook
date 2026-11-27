# WayBook changelog

## 1.30.0

Waypoints know which faction they belong to, the settings have a window of their own again, and every piece of text is bigger.

### New

- A waypoint carries a **Faction** of its own, picked from a dropdown beside Tags in the Edit window. The menu opens on **None**, then one entry for each expansion header in your reputation pane, and each of those opens a submenu holding that expansion's factions. The group carrying the waypoint's current faction is tinted green, so a waypoint that already has one says where to look instead of making you open every group. **Other** collects the factions your reputation pane files under no header. **Already in your book** holds a faction saved on a waypoint that has since left the pane, so it stays pickable.
- Saving a waypoint while an NPC is targeted fills that field from the NPC's tooltip. The reputation used to arrive as a tag, where "Stormwind" sat in the list looking like a zone.
- **Faction** joins Show in the list as a column, Sort by as an order, and Group by as an axis. A waypoint with no faction sits at the bottom of that sort whichever way it runs, and collects under a "No faction" header when grouped.
- The faction shows on the hover tooltip, under the tags.

### Changed

- The tab strip is gone. The main window shows the list and nothing else.
- An **Options** button sits along the bottom of the list, between Add Waypoint and Save List. It opens a settings window over the top of the list, sized to show everything at once. Escape or its X closes it, and so does closing the list.
- Everything that was spread across the Options, Sort/Auto-Tag and Display tabs now lives on that one window: General settings and the arrival slider at the top, then Sort by, Group by and Show in the list side by side, then Auto-Tagging next to Sizes.
- Every label, button and slider title is 3 points larger. A list font size you had already set is carried up by the same 3 points on your first login, so the list keeps its proportions.
- "Flash row" and "Play sound" are now "Flash row on activate" and "Play sound on activate".
- Saved waypoint lists show a bullet before each name.
- The main window shrinks smaller than it used to, down to 530 by 352. The settings no longer have to fit inside it.
- The Continent picker lists continents. "All zones" is gone, and with it the hundreds of instance and scenery maps it carried, so the Zone picker is one flat list with no submenus to open. A zone that hangs off another zone rather than straight off its continent is placed by walking up the chain, so it still appears.
- Picking a different continent sets the Zone to the first one on it.
- The preview row in Sizes sits below the List font size and Tag size sliders rather than above them, centred on the window.
- The Open Key Bindings tooltip says the four bindings sit under their own WayBook heading, which is where the game lists them. It used to say AddOns.

### Fixed

- Clicking the resize corner no longer throws the window to the bottom of the screen. It happened on a window that had not been dragged anywhere since login.
- Slider titles show from the moment the settings open. They used to stay blank, with no handle on the track, until the slider was clicked.
- Every checkbox and slider in the settings follows its saved value again. One dead entry in the refresh list was stopping the sweep at the first control and leaving the rest showing whatever they were built with.
- The Continent picker lists each continent once on Retail. Retail files one continent name under several map ids at a time, which put Eastern Kingdoms in the menu three times and Kalimdor twice, with no way to tell which was which. Those entries are merged onto one and their zones pooled, so nothing filed under a secondary id goes missing. MoP Classic never had the duplicates.
- Zone names read plainly again on Retail. Two maps of the same name under one continent are the same place, and keeping both forced labels down to "Azsuna (1187)", since a parent name could not separate them either. The duplicate is dropped now and the qualifier is gone.
- The preview row stays inside the settings window on Retail, whose default font is wider than MoP Classic's at the same point size. It used to run off the right edge. A long row wraps inside the window instead.

### Note for anyone upgrading

- The window size and position reset once on this upgrade, so the new minimum size can take effect. Put it back where you like it.
- A tag that names one of your reputations moves into the waypoint's Faction field on your first login, and WayBook says how many it moved. A waypoint carrying two such tags is left alone, since picking one of them would be a guess.

## 1.29.0

WayBook stands on its own. TomTom is no longer needed for anything.

### New

- WayBook keeps its own waypoints, draws its own map and minimap pins, and points its own arrow. Nothing is shared with another addon any more.
- The arrow is new: a broad gold chevron that turns as you do, with the name of where you are going above it and the distance below. Drag it anywhere you like.
- Your existing waypoints come across by themselves the first time you log in after upgrading, along with every note, tag and visit count. WayBook says in chat how many it brought over.
- Type a waypoint in from the chat box: `/wb Duskwood 17.0 54.8 Night Watch Guard #3`. Partial zone names work, so does `dusk`. Leave the title off and it takes the zone name.
- The Edit window has a continent picker and a zone picker, so a waypoint can be moved to a zone you have never set foot in. Typing coordinates used to be limited to the zone the waypoint was made in.
- Save a set of waypoints as a named list and hand it to another WayBook user as a block of text. Notes and tags travel with it. Good for a quest chain or a run of rare spawns.
- Clicking a row selects it, and Shift-clicking selects a range. Selecting anything enables the Save List button.
- Setting the arrow flashes the row blue and plays a chime. Either can be turned off on the Options tab.

### Improved

- Double-click a row to set the arrow. A single click used to do it, which made selecting a row impossible.
- Nothing in the Edit window is saved until you click Save. Cancel, Escape and the X all discard. Add no longer creates a waypoint up front, so backing out leaves no stray "New waypoint" in the list.
- Renaming a waypoint, or correcting its coordinates, now changes the waypoint instead of deleting it and building a replacement. That was never visible, but it was how notes and visit counts used to go missing.
- Removing a waypoint in another addon can no longer empty your book.
- Sharing a single waypoint moved onto the Edit window, since Shift-click now selects. Right-click a row, then Share.
- The "Keep waypoints on arrival" checkbox is gone. Nothing removes a waypoint when you reach it any more, so the only question left is whether the arrow switches itself off, and the "Clear arrow within (yards)" slider already answered that. Set the slider to 0 to keep the arrow pointing.
- The position button in the Edit window moves a waypoint to where you are standing, zone included. It used to refuse unless you were already in the waypoint's own zone.

### Note for anyone upgrading

- Keep TomTom installed until you have logged in once on each character. The import reads TomTom's saved waypoints, and it cannot read them if TomTom has already been removed. Uninstall it afterwards at your leisure.
- Notes and tags belonging to waypoints TomTom no longer holds are dropped during the import. WayBook says how many.
- `/way` belongs to TomTom. Once TomTom is gone, a `/way` line pasted into your own chat does nothing. WayBook still hands them out, because they work for whoever you send them to.

## 1.28.0

The list holds the waypoints you saved in WayBook and nothing else, and WayBook runs on WoW Forever.

### New

- WoW Forever is supported. Drop the `WayBook` folder into `World of Warcraft\_forever_\Interface\AddOns\`. Forever shares the Retail build. Nobody has loaded it on a live Forever client yet.
- Expand-all and collapse-all buttons sit beside the sort arrow. One opens every group, the other folds every group down to its header. They grey out while grouping is off.

### Fixed

- Only waypoints saved through WayBook appear in the list. Questie sends its quest objectives to TomTom as ordinary saved waypoints, and those were filling the book alongside the places you chose to keep. A `/way` typed at the chat box stays out of the list too.
- Retail no longer shows WayBook as out of date on patch 12.1.5.

## 1.27.0

WayBook runs on Retail now, and the options have moved onto the main window.

### New

- WayBook works on Retail as well as Mists of Pandaria Classic. Both were tested before this release.
- The separate options window is gone. Its contents are now four tabs below the main window: List, Options, Sort/Auto-Tag and Display.
- The window can be resized by dragging its bottom-right corner, and it remembers the size along with the position.
- The Display tab shows a sample waypoint row that changes as you drag the size sliders, so you can judge them without switching away.
- Tag badges have a size slider of their own.
- Waypoints you add through WayBook carry their own map art: the WayBook logo on the world map, a gold arrow on the minimap. Waypoints made any other way keep your TomTom theme.
- WayBook has its own icon in the addon list.
- "Confirm deletions" can be turned off if you would rather the red minus just delete.
- An "Open Key Bindings" button on the Options tab takes you straight to WayBook's bindings.

### Improved

- Adding a waypoint switches back to the List tab, so you always see the row you just created.
- "Keep waypoints on arrival" is on by default.
- The collapse bar is a click switch now. It used to expand when the mouse passed over it.
- "Restore window" puts the window back at its original size as well as its original place.

### Fixed

- Throwaway waypoints, the kind another addon creates for a tracked objective and then removes, no longer appear in the list.
- A quest name in an NPC's tooltip is no longer mistaken for that NPC's reputation faction.
- Targeting another player and saving a waypoint no longer tags it with their guild or class.

### Removed

- The automatic "Quest" tag. WayBook holds the places you chose to keep, and live quest tracking belongs to the game's own quest log. Tagging a waypoint "Quest" by hand still shows the book icon.

## 1.26.27

- The download is back to its normal size. Releases from 1.26.20 onward accidentally bundled 2.5MB of screenshots meant for the project page.

## 1.26.26

- There is now a user guide: https://hrudrak-waybook.github.io/WayBook/
- Auto-tagging is a setting. "Auto-tag NPCs" in Options turns it off entirely, and three checkboxes under it pick which tags you want: Rare/Elite, Rep faction, and Profession.
- A newly added waypoint flashes its row three times, so you can see where in the list it landed.
- A button beside the Edit window's Coordinates field stamps in your current position, which fixes any waypoint you saved while standing a long way from what you had targeted.
- The Options window is three columns wide, so nothing sits far below the fold.

## 1.26.20

Everything since 1.26.5.

### New

- Group and sort controls now sit on the main window, under the search box, with an arrow button to flip the sort direction.
- Coordinates can be edited in the Edit window, and the waypoint moves to match.
- Waypoints created from a selected target are tagged automatically with Rare, Elite, the NPC's reputation faction, and its role such as Flight Master or Quartermaster.
- The Edit window has a Close button.
- Tab moves between the Edit window's fields, and Shift-Tab moves back.

### Improved

- Adding a waypoint from a target confirms it in chat and scrolls the list to the new row.
- WayBook is much quieter, with seven routine chat messages removed.
- The Tags column greys out while grouping by tag, the way the Zone column already did.

### Fixed

- The tag dropdown closes when you click away from it.
- Hovering the tag picker or a confirmation box no longer collapses the window to the text bar mid-click.
- Collapsing to the text bar leaves the Options, Export, Share and Edit windows open, since only closing the main window should close them.
- The Edit window's layout no longer overlaps itself when a waypoint has several tags.

## 1.26.5

- American spellings throughout.

## 1.26.4

- The version number and license now show at the bottom of the Options window.

## 1.26.3

- Questie's tracker no longer shows through the WayBook window.

## 1.26.2

- Every WayBook window is now fully opaque, so the game world no longer shows through.

## 1.26.1

- Fixed the new collapse bar shrinking the window while the mouse was still inside it.

## 1.26.0

- New optional "Auto-collapse to text bar", which shrinks WayBook to a small draggable bar shortly after your mouse leaves it, and restores the window when you hover the bar. Off by default.

## 1.25.1

- Waypoints that Questie creates for a tracked objective now get the "Quest" tag automatically.
- The tag picker no longer accumulates tags you have stopped using.
- Clicking a waypoint on another continent now says so instead of claiming the arrow was set.

## 1.25.0

- Any waypoint tagged "Quest" shows a book icon at the start of its row.

## 1.24.6

- The arrow no longer jumps to the next-nearest waypoint when the current one clears.

## 1.24.4

- Added a setting to stop the arrow being reassigned when a waypoint clears.

## 1.24.3

- Fixed "Keep waypoints on arrival" also keeping Questie's quest waypoints alive.

## 1.24.2

- Tightened the Edit window's spacing so a waypoint with no tags no longer leaves a large gap.

## 1.24.1

- Tags in the Edit window now wrap as pill chips and the window grows to fit however many there are.
- Closing the main window closes the Options, Export, Share and Edit windows with it.

## 1.24.0

- Right-click now opens a single Edit window covering the label, note and tags together, replacing the old alt-click and ctrl-click.
- Tags are picked from a dropdown and removed by clicking their chip.

## 1.23.0

- "Add Target" became "Add Waypoint" and now works with nothing selected, saving your position and opening it for renaming.

## 1.22.5

- "Keep waypoints on arrival" now applies to waypoints you already had, not just new ones.

## 1.22.4

- Added an optional colorblind-friendly color scheme using the Okabe-Ito palette.
- Swapped the Zone and Tags entries in "Show in the list", and simplified the Options headings.

## 1.22.3

- Options is now split into labeled sections rather than one long list.

## 1.22.2

- Tag badges gained rounded corners and tighter padding.

## 1.22.1

- Grouping by tag now lists a waypoint under a header for every tag it has, not just the first one alphabetically.
- Tag badges are hidden while grouping by tag, where they only repeated the header.
- Fixed the Options window's right-hand column overlapping the left.

## 1.22.0

- Tags replaced the single category: define a tag once, reuse it anywhere, and give a waypoint as many as you want.
- Tags show as small badges under each row instead of taking up a text column.

## 1.21.0

- First version of per-waypoint categories, with a three-way "Group by" replacing the old group-by-zone checkbox.

## 1.20.1

- "Send to Chat" now inserts the /way command itself rather than a sentence describing it.

## 1.20.0

- Shift-click a waypoint to open a Share window with a copyable /way line and a Send to Chat button.

## 1.19.2

- Removed a misleading hint from the Export window. Export honoring your search is intended.

## 1.19.1

- Fixed the Export window drawing behind the Options window that opens it.

## 1.19.0

- New "Export Waypoints" button in Options, producing a selectable text dump of every waypoint as /way lines with notes as comments.

## 1.18.0

- Label is now the only column shown by default.
- Distance moved into its own right-aligned column so the readings line up.

## 1.17.0

- New Distance column and a nearest-first sort, both updating live as you move.

## 1.16.0

- New search box, filtering as you type across labels, zones and notes.

## 1.15.0

- Grouping by zone now unticks and greys out the Zone column, restoring it when you turn grouping off.

## 1.14.2

- Fixed an error that stopped the addon loading.

## 1.14.1

- Key bindings moved out of Bindings.xml and into the addon itself.

## 1.14.0

- Delete a waypoint with the red minus button, with a confirmation first.
- Right-click opens notes, and the button tooltips show your current key bindings.
