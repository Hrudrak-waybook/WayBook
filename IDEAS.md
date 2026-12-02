# WayBook — feature ideas

> Ideas 1 to 8 were built on 2026-11-23 and ship in 1.29.0. Idea 9 was built on
> 2026-12-01 and ships in 1.30.2. Built ideas are kept as the record of what was
> decided and why, since the reasoning behind the TomTom divorce and the list
> format is not recoverable from the code.

Line references in the Built section are to the code as it stood when each idea
was specced, so they no longer match the current file. They are to `WayBook.lua`
unless they name another file. TomTom references are to `..\AddOns\TomTom\`,
where the installed copies differ by client: `_retail_` runs v4.3.8 and
`_classic_` and `_forever_` run v4.4.1 with a different file layout. `TomTom.lua`
and `TomTom_*.lua` references below are to the 4.3.8 copy; `modules/poi.lua` is
4.4.1.

## Built

### Walls the game puts up

An addon cannot write a file. Anything that leaves WayBook leaves through an
EditBox the user selects and copies with Ctrl+C, which is exactly what the
existing Export and Share windows do. "Save as a text file" means "here is the
text, save it yourself." There is no clipboard read either, so import is a paste
box, not a file picker.

A chat message caps at 255 characters. Confirm the exact figure in game, but the
order of magnitude is certain: two or three waypoints per message, not twenty.

---

### 1. Stand on its own, with no TomTom dependency

Yes, this is doable, and the dependency is thinner than it looks. TomTom's entire
geographic layer is a wrapper over HereBeDragons, and WayBook already uses
HereBeDragons directly for zone names (lines 28 and 618), borrowed from TomTom's
embedded copy. One piece has to be genuinely built: the arrow.

#### What WayBook asks TomTom for today

| Concern | TomTom API in use | Standalone replacement |
|---|---|---|
| Waypoint storage | `TomTom.waypoints`, `AddWaypoint`, `RemoveWaypoint`, `IsValidWaypoint`, `ReloadWaypoints` | Its own table in `WayBookDB` |
| Waypoint identity | `TomTom:GetKey` (line 293) | Its own stable id |
| Player position | `GetCurrentPlayerPosition` (1520, 2973) | `hbd:GetPlayerZonePosition` |
| Distance | `GetDistanceToWaypoint` (499, 1668) | `hbd:GetWorldVector`, the way TomTom_Waypoints.lua:404 does it, about twelve lines |
| Zone names | already `hbd:GetLocalizedMap` | unchanged |
| Minimap pin | `minimap_icon` option on add | `pins:AddMinimapIconMap` |
| World map pin | `worldmap_icon` option on add | `pins:AddWorldMapIconMap` |
| Pin tooltip and click | `TomTom:DefaultCallbacks` | Its own handlers, which can finally show the note and tags |
| Edge indicator | TomTom's own | `pins:IsMinimapIconOnEdge` |
| The arrow | `SetCrazyArrow`, `IsCrazyArrowEmpty` | New code |
| Arrival and clear behaviour | `TomTom.profile.arrow.arrival`, `profile.persistence.cleardistance` | Its own settings |

Most rows on that table are a handful of lines, and several of them delete more
code than they add.

#### Libraries to embed

LibStub, CallbackHandler-1.0, HereBeDragons-2.0, HereBeDragons-Pins-2.0 and
HereBeDragons-Migrate. Roughly 1,700 lines, all of it library code that nobody
maintains by hand. LibDBIcon-1.0 and LibDataBroker-1.1 come along too, since
WayBook already pulls both out of TomTom's copy for the minimap button (lines
1617, 4388).

One HereBeDragons build covers every client WayBook targets. The copy shipping
with TomTom 4.4.1 declares interface versions 11509 through 120105, which takes
in MoP Classic 50504, retail 120105 and Forever 16001.

HereBeDragons is listed as BSD on its WowAce project page, which permits
embedding inside an MIT addon provided its copyright notice, conditions and
disclaimer travel with the copied source. The GitHub repository states no license
at all, so if that gap matters, ask the author before shipping.

TomTom itself is off limits for copying. Its TOC says All Rights Reserved, so
none of its code or art can come across.

#### The arrow

This is the only part that has to be built rather than wired up. TomTom's arrow
runs 644 lines with another 529 in themes, and most of that is theme switching,
its config panel, corpse support, and the cycle-to-nearest-waypoint behaviour
WayBook already forces off (lines 3647 and 4468). A single-theme arrow is a
frame, a rotating texture, an OnUpdate comparing the player's facing against
`hbd:GetWorldVector`, and a colour change inside the arrival radius.

**Art decided on 2026-11-21: the Broad chevron, candidate 01 from the gallery at
https://claude.ai/artifact/Cre8JFN1SJeeyQQRqgQiDw.** Wide wings, deep notch, two
shaded faces meeting at a centre ridge, which is TomTom's classic silhouette
drawn fresh. Original work, so it ships MIT alongside the rest of WayBook and
carries nobody else's terms. Needs drawing at 1024 and 512 for the arrow itself,
and checking at 24 px, which is where `K.MINIMAP_ICON_SIZE` already puts the
minimap icon. A solid silhouette was the point: the outlined and stacked
candidates both lost their strokes at that size.

Reusing TomTom's art stays available as a fallback, and its licensing is more
generous than the addon's own terms suggest. The classic arrow ships with
`Images\ArrowLicense.txt`, which grants anyone full permission to use the model
for any non-commercial purpose, with credit to "Guillotine" called nice but not
necessary. The Modern theme art under `Images\Modern\` is CC BY-NC 4.0, © 2025
Carl Thomas and Chris Braithwaite, attribution required. Both are non-commercial
terms, so WayBook's code could stay MIT with the art folder carrying its own
licence file. Drawing it fresh avoids that split.

Two MIT-licensed addons are worth reading before writing the arrow code:
`sanjaygbhat/wowforever-waypoint-tracker`, which has a working 3D waypoint arrow,
and `APGM82/CoordsForever`, which is small enough to read end to end. Azeroth
Pilot Reloaded has a mature arrow but is GPL-3.0, so read it without copying.

Blizzard's own navigation is not the shortcut it looks like.
`C_Map.SetUserWaypoint` with `C_SuperTrack` would give a pin and a tracked
distance for no art at all, but `C_SuperTrack` is absent on MoP Classic: TomTom's
own capability check treats it as Retail and Forever only (modules/poi.lua:24).
An arrow has to exist for MoP regardless, so the native path would be a second
code path rather than a saving.

#### What going standalone buys

No hard dependency. Install WayBook and it works.

Idea 5 below stops being a problem. TomTom's "Remove all waypoints" cannot reach
waypoints TomTom does not hold.

A stable waypoint id. TomTom keys a waypoint on map, x, y and title, which is why
renaming and moving are both implemented as remove-then-add with notes, tags and
visit records carried across by hand (lines 1062-1200). That entire mechanism
disappears.

Coordinates at whatever precision WayBook chooses, which removes most of what
made the export format awkward.

Arrival and clear distance become ordinary WayBook settings, instead of values
frozen onto individual TomTom waypoints to avoid disturbing a profile other
addons share (see the `ApplyKeepOnArrivalToOwnWaypoints` comment at line 998).

#### What it costs

Existing waypoints live in TomTom's SavedVariables. A one-time import reads
`TomTom.waypointprofile` on the first load after the upgrade and takes everything
with `source == "WayBook"`. Anyone who uninstalls TomTom before that first login
has nothing left to import, which is the one gap nothing can close from inside
WayBook.

The arrow has to be at least as good as the one people already like. That is the
real risk in the whole plan.

Anyone running both addons ends up with two separate books. A WayBook waypoint
would no longer appear in TomTom's list or drive TomTom's arrow.

Three clients to test rather than one code path to trust.

#### Decided shape

Settled on 2026-11-21. The two addons part company completely.

**WayBook owns the data.** Its own store, its own ids, its own SavedVariables.
Nothing is ever written back to TomTom. After the import, TomTom's store is never
read again. No interface option, no mirror, no send-to-TomTom, no bridge of any
kind. This also matches the ruling from 2026-09-10 that only waypoints made from
within WayBook belong in the book, and it takes idea 5 off the table.

**One import, automatic, on the first load after the upgrade.** It reads
`TomTom.waypointprofile`, takes everything with `source == "WayBook"`, reports
what it found, and never runs again for that character. Orphaned notes and tags
whose waypoints TomTom no longer holds get dropped as it goes, with
`PruneUnusedTagDefinitions` (line 369) tidying the master tag list afterward.

Anyone who uninstalls TomTom before that first login has nothing to import.
Nothing inside WayBook can prevent that, so it belongs in the release notes.

**The arrow is the Broad chevron**, candidate 01, on every client.

**The minimap pin and world map icon keep their current art.**
`WayBook-MinimapArrow.tga` and `WayBook-MapIcon.tga` carry over unchanged, so the
arrow is the only thing that looks different.

**The `/way` copy and Send to Chat stay as they are.** Confirmed: both already
hand out a TomTom-format line. `WayCommand` (line 781) formats
`/way <zone> <x> <y> <title>`, the Share window puts that string in its copy box
and inserts the same string into the chat box (lines 2558-2560), and the Export
window writes one per waypoint. `/way` is the common currency for coordinates in
WoW, so it keeps earning its place as an outbound courtesy for whoever receives
it.

It becomes outbound only. With TomTom gone, a `/way` line pasted into your own
chat does nothing, because nothing owns that slash command any more.

**List import and export speak WayBook's own format only.** Idea 2 below moves
WayBook waypoints between WayBook users. It is not a TomTom import tool and does
not try to parse `/way` lines.

#### Still open

Nothing. Settled on 2026-11-22: `/way` is TomTom's command and WayBook does not
register it. WayBook takes the same arguments on its own `/wb` instead, which is
idea 6.

---

### 2. Export and import sets of waypoints

Share a set of locations with another player. Quest chain routes, farming
circuits, a rare spawn loop. The whole content of each waypoint travels: label,
note, tags, coordinates.

Standalone changes this feature a lot, so the awkward parts are split out below.

#### Selecting

Unaffected by the standalone question.

Shift-click a row toggles its selection. That collides with what shift-click
already does: it is the only way to reach the Share window (line 1950), so Share
needs a new home or needs folding into the new flow.

Hold the selection as a set of waypoint ids, not row indices. Under tag grouping
one waypoint appears on a row under every tag it owns (`BuildTagDisplay`, line
852), so an index-keyed selection would double-count, and a rebuild would move it
to the wrong waypoint.

Selected rows need a visible state. `row.highlight` is the hover tint and
`row.flash` is the blink, so this is a third texture, or the highlight held on at
a different alpha.

The **Save List** button goes at the bottom centre of the List tab. `TextButton`
(line 3957) already places Add Waypoint bottom-left and Clear Arrow bottom-right,
and the centre slot is free at the same `K.BUTTON_ROW_Y`. Disabled with nothing
selected, or shown only when something is.

Selection has to survive a refresh, because the distance ticker fires one every
second (line 2033). It should probably clear when the window closes.

#### The format

Carry the map ID as a number, in TomTom's `#1234` style, rather than a zone name.
TomTom's own exporter does this (TomTom_Paste.lua:169) and the reason is
`ResolveZone` (TomTom.lua:1467): it fuzzy-matches names, refuses with "found
multiple matches" on anything ambiguous, and holds whatever the client's locale
calls each zone. A numeric ID crosses locales intact, and HereBeDragons turns it
back into a name on the other end.

Per waypoint: map ID, x, y, title, note, tags. Per list: name, comment, the
author's name, and a version marker so a later format change can be detected.

Shape worth starting from, readable and line-oriented like the existing export:

```
-- WayBook list: Klaxxi Dailies
-- From: Hrudrak  2026-11-21  v1
WB1 #379 46.2100 73.4500 Kil'ruk the Wind-Reaver
WB1N A lift up from the lower terrace
WB1T Quest Giver, Klaxxi
```

#### Saving it

"Save List" can mean two different things, and both are worth having.

A named list kept in `WayBookDB`, recallable in game, deletable, re-importable
onto another character. TomTom already does this for raw `/way` text through its
`pastePages` table (TomTom_Paste.lua:210-300), so there is a working precedent to
copy the shape of.

A text block in a scrollable EditBox, highlighted on show, for copying out to a
file or a forum post. `BuildExportUI` (line 2389) is this window already, built
on `InputScrollFrameTemplate`, and extending it to take a selection beats
building a second one.

#### Sending it over chat

A list of any size will not fit in one message. Either drop chat sending for
lists and keep it per waypoint, where it already works, or chunk across several
messages with a part marker the importer reassembles. Chunking also means
handling a recipient who pastes the parts out of order or misses one.

Compression is the usual addon answer: serialize, deflate, encode to printable
characters, ship a short string. That means bundling LibDeflate and a base64 or
base91 encoder, and it makes the string unreadable so nobody can eyeball or
hand-edit a list. Plain text is longer and friendlier.

#### Importing

Straightforward, now that WayBook owns its own store. Parse the lines, create
waypoints in WayBook's own table with fresh ids, attach notes and tags, place the
pins. Duplicate detection is WayBook's own decision rather than something
inherited. Tag names still go through `DefineTag` (line 329) for the
case-insensitive dedup, so an incoming "klaxxi" reuses an existing "Klaxxi".

Show a preview with a count before anything is created. An import is cheap to
start and tedious to undo.

Going standalone deletes four traps this feature would otherwise have hit, kept
here because they explain why the format looks the way it does. Routing adds
through TomTom's `/way` would have set `from = "TomTom/way"` and no `source`
(TomTom.lua:1641), producing waypoints `Collect` filters straight back out (line
710). `AddWaypoint` returns an existing uid unchanged on a key collision
(TomTom.lua:989), so an import could silently fail to take ownership of a row.
Every add without `silent = true` prints a chat line (TomTom.lua:1018). And
TomTom keys a waypoint at full float precision (`GetKeyArgs`, TomTom.lua:267),
which the `%.1f` export (line 781) could never round-trip. None of them apply to
WayBook's own store.

#### Open questions

Settled on 2026-11-22:

1. **The Share window moves into the Edit window.** Right-click already opens
   Edit, which gains a Share button. One window holds everything about a single
   waypoint, and shift-click is free for multi-select.
2. **Lists never go over chat.** Far too long for 255 characters, and chunking
   would spam the channel. The copy box is the only route out: paste it into
   Discord, a whisper or a forum by hand. Single waypoints keep Send to Chat
   exactly as it works today.
3. **No compression library.** With chat out of the picture there is no length
   pressure, so the format stays plain readable text.
4. **Both named lists and a copyable text block**, as originally asked: saved
   lists live in SavedVariables, and any list can be rendered to text to hand
   over.
5. The list format is WayBook's own and does not double as a `/way` paste. The
   existing per-waypoint `/way` copy and Send to Chat cover that separately.

Settled on 2026-11-23:

6. **An imported list stays known as a list**, so a set that turns out to be
   junk can be removed in one action rather than twenty.
7. **Incoming notes and tags apply.** The sender wrote them to be useful, and
   the receiver can edit or clear any of them afterwards.
8. **A collision is skipped, and the import says so.** Same coordinates under a
   different name means the receiver already knows that spot, and silently
   overwriting a note they wrote themselves is the one outcome nobody wants.

---

### 3. Double-click to set the arrow

Today the row's `OnClick` sets the arrow on a plain left click (line 1944). The
change adds an `OnDoubleClick` handler and takes `ActivateWaypoint` out of
`OnClick`. Unaffected by the standalone question, beyond `ActivateWaypoint`
becoming WayBook's own code.

Both scripts fire on a double click, the first click included. AceGUI's tree
widget does exactly this pairing on a plain `Button`, and that library ships
inside TomTom, so the pattern is present on these clients
(AceGUIContainer-TreeGroup.lua:328). Because the first click still runs
`OnClick`, the single-click path has to become inert, otherwise the arrow sets
before the second click arrives and the change achieves nothing.

Not yet verified: whether `OnDoubleClick` fires on a Button that has called
`RegisterForClicks("LeftButtonUp", "RightButtonUp")`, which the row does (line
1840). The AceGUI button leaves registration at its default. Test that in game
before building on it. The fallback is timing two `OnClick` calls by hand against
a stored timestamp.

The hover tooltip spells out the click rules in four lines (1932-1936) and needs
rewording. Right-click to Edit and the red minus are untouched.

#### Decided shape

Settled on 2026-11-22. A plain left click selects the row. Shift-click extends
the selection, double-click sets the arrow, right-click opens Edit. Selection is
what enables the Save List button in idea 2, so the two features share one
gesture set rather than inventing separate ones.

---

### 4. Feedback when a waypoint is set

The mechanism already exists and is wired to only one caller. `StartFlash(uid)`
(line 2075) blinks a row light gold three times at 0.25s intervals, and only
`AddTargetWaypoint` arms it, through `pendingFlashUid`.

Call it from wherever the arrow gets set, after the reachability check passes.
`ActivateWaypoint` returns early and prints a message when the distance comes
back nil (line 1027), and a flash on that path would signal success for something
that failed. Standalone, that check becomes WayBook's own and the failure case
can say something better than a chat line.

Colour needs work. `row.flash` is tinted once when the row is created (line 1900)
from `K.FLASH_COLOR`, so a blue "arrow set" flash next to the gold "new waypoint"
flash means either re-tinting the texture at flash time or adding a second one.
Re-tinting is the smaller change: `StartFlash` takes a colour and applies it as
it shows each row.

Three blinks over a second and a half suits a waypoint appearing somewhere you
were not looking. For a click you just made, one short flash is enough. Suggest a
single 0.25s blue flash and leave the gold sequence alone.

Sound is `PlaySound` with a SOUNDKIT id. Nothing in WayBook plays sound today.
This one fires on every click, so it needs an off switch in Options, and it
should probably ship off.

Owning the arrow opens a second option: the arrow itself could acknowledge the
new target, a brief pulse as it swings onto the new heading. The row flash is
still the cheaper answer and the one the user is looking at when they click.

#### Decided shape

Settled on 2026-11-22. Both a flash and a sound, both on by default, each with
its own checkbox in Options so either can be turned off. The flash is blue, to
read differently from the light gold one a newly created waypoint already gets.

Still open:

1. Should clearing the arrow get its own signal?

---

### 5. TomTom's removal options and WayBook waypoints

Answered, and standalone makes it moot. Recorded because it stays true for as
long as TomTom owns the store, and because the orphaned data it describes is
already sitting in people's SavedVariables.

TomTom's removal options do delete WayBook waypoints. Every removal path operates
on the whole waypoint store with no filter on `source`:

- "Remove waypoint" on TomTom's dropdown calls `RemoveWaypoint` on that uid (TomTom.lua:696).
- "Remove all waypoints from this zone" loops every waypoint under that map ID (TomTom.lua:701).
- "Remove all waypoints" resets the entire waypoint profile and reloads (TomTom.lua:658).
- `/way reset <zone>`, `reset all`, `reset away` and `reset not <zone>` each loop `RemoveWaypoint` (TomTom.lua:1560-1593).

The list itself keeps up. WayBook hooks `AddWaypoint`, `RemoveWaypoint`,
`ReloadWaypoints` and `ClearAllWaypoints` to queue a refresh (4516-4519), and the
reset-everything path goes through `ReloadWaypoints`, so the window redraws
correctly. The waypoints are genuinely gone and the display is accurate.

What survives is the metadata. Notes, tags and visit records live in `WayBookDB`,
keyed by TomTom's waypoint key (line 291). WayBook's own `DeleteWaypoint` clears
all three before removing the waypoint (line 1044). A removal from TomTom's side
skips that, so those entries orphan and stay in SavedVariables for good. Recreate
the same waypoint later at the same coordinates with the same title and the old
note and tags come back with it.

The one-time import has to deal with that debris: an orphaned key has no waypoint
to import, so it gets dropped as the import runs. Beyond that, nothing in this
section survives the divorce, because TomTom will no longer hold anything WayBook
cares about.

### 6. Add a waypoint from the command line

`/wb Duskwood 17.0 54.8 Night Watch Guard #3` creates the waypoint and files it
in the book like any other. Feasible on all three clients with no TomTom code.

#### Resolving the zone name

`hbd.mapData` carries `name`, `mapType` and `parent` for every map HereBeDragons
knows (HereBeDragons-2.0.lua:192). TomTom builds its whole `NameToMapId` table
out of that and nothing else (TomTom.lua:1398-1452): loop the table, keep maps
typed `Enum.UIMapType.Zone`, `Continent` or `Micro`, index by name. WayBook
already loads HBD, so it can build the same table itself.

Four behaviours worth copying from `ResolveZone` (TomTom.lua:1469):

- **Fuzzy match on lowercase-no-spaces.** "duskwood", "Duskwood" and "dusk" all
  land. With 2 to 7 candidates it refuses and lists them; above 7 it asks for
  something more specific. Silently picking one would be worse.
- **Duplicate names disambiguated** as `Name:ParentName`, falling back to
  `Name:mapID`. Several zone names repeat across expansions.
- **`#1234` as a literal map ID**, bypassing the name table entirely. Without it,
  any map Blizzard has mistyped is unreachable.
- **Decimal separator normalising** (TomTom.lua:1454-1455). A line pasted from a
  comma-locale client otherwise fails outright.

#### Parsing the line

The handler lowercases the entire message today (line 4568), which would flatten
the title. That has to stop.

The split has to anchor on the coordinate pair, not on token positions. Zone names
hold spaces and digits, and so do titles, so the only reliable rule is: find the
two numbers, zone is everything before them, title is everything after.

`/wb options` and `/wb config` keep working. The argument form only engages when
the message holds two numbers.

This is the first waypoint WayBook creates somewhere you are not standing.
`ActivateWaypoint` (line 1027) already refuses gracefully when the arrow cannot
reach a target on another continent, so nothing downstream needs changing.

#### Open

1. Should WayBook also register `/way`, yielding when TomTom is installed? With
   TomTom gone a pasted `/way` line is an unknown command, so without this there
   is no paste path at all, only retyping the line as `/wb`.

### 7. Zone and continent pickers in the Edit window

The same `hbd.mapData` table gives the tree. Maps typed
`Enum.UIMapType.Continent` fill the top picker; every map whose `parent` is the
chosen continent and whose `mapType` is `Zone` fills the second. No extra data.

#### What has to change

`MoveWaypoint` (line 1126) reuses `m` from the existing waypoint, so a typed
coordinate can only move a point inside the zone it was made in. The set-position
button enforces the same limit out loud ("You are not in that waypoint's zone.",
line 2980). Both have to start taking a map ID.

Once the zone is editable, that check stops earning its place. Stamping your
current position should move the waypoint to where you are, zone included.

`hbd.mapData` is a hash, so both lists need sorting by localised name, and the
continent list needs filtering down to the ones that actually hold zones.

Continents do not partition the world cleanly. Some zones parent to another zone
rather than to a continent, and instance maps sit outside the tree altogether. An
"All zones" entry in the continent picker keeps those reachable.

### 8. Add waypoint should not create one until it is saved

Clicking Add and then backing out should leave nothing behind.

#### Decided shape

Settled on 2026-11-22. Add reads your position, hands the numbers to the window,
and nothing is written anywhere until Save is clicked. Cancel discards. The
window gets Save and Cancel buttons and stops committing as you type.

The same applies to editing an existing waypoint. Open it, change what you like,
Save writes it and Cancel leaves it alone. One behaviour, not two.

#### Why it commits live today

Only because TomTom's waypoint key is built from the title and coordinates, so a
rename or a move has to remove the waypoint and add it back
(`RenameWaypoint` and `MoveWaypoint`, lines 1062-1200). The window commits on
focus loss so it can repoint itself at the new key and carry on editing the same
waypoint. `CommitLabel`, `CommitNote` and `CommitCoords` fire on focus loss and
on Tab (line 2965), tags apply the instant a chip is clicked, and `OnHide`
commits all three again so Escape and the X never lose typing (line 3023).

The divorce removes the reason. Once WayBook owns its own ids, a title or
coordinate change is an in-place field update, so there is no key to chase and
nothing has to be written early.

#### What the change touches

The window holds a working copy: title, note, coordinates, map ID and the tag
list. Save applies the lot in one pass, the way the target path already applies
its auto-tags (lines 1581-1588). For a new waypoint, Save also creates it.

Every commit path is keyed by `entry.uid` today, so each one moves to reading
the working copy instead.

Creation-time side effects move to the Save path: `pendingFlashUid`,
`ScrollToWaypoint` and `SelectTab("list")`.

Scope: only the no-target branch opens the window. `AddTargetWaypoint` prompts
when there is no target (line 1549); with a target it saves, tags, prints and
closes without opening anything (lines 1580-1600). That path stays as it is,
since the target supplies the title and there is nothing to fill in.

---

### 9. Pin tooltips show the note and the tags

Added 2026-11-30. Hovering a pin on the world map or the minimap should show the
waypoint's note and its tags under the name, not the name alone.

Half of it is already there. `ShowPinTooltip` (line 296) prints the title and
then the note in grey wrapped text (lines 300-303), so the note is covered and
only the tags are missing.

#### What has to change

`GetTags` is defined at line 566, well below `ShowPinTooltip` at 296, so it
needs adding to the forward-declaration line at 183 alongside `GetNote`.

One line per pin, tags joined with ", " after the note. The list tab renders tags
as coloured badges; a tooltip line cannot, so plain text it is.

`StoreSetTitle` (line 406) already re-shows an open tooltip so a rename lands
live. Editing a note or toggling a tag should do the same, or the open tooltip
keeps the old text until the mouse leaves and comes back.

Order the tags the way the stored list holds them, which is the order the Edit
window's picker wrote them.

Nothing to show means no line, not an empty one.

---

## Not Built

None.
