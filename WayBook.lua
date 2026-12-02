-- WayBook - a clickable directory of your saved waypoints.
--
-- Double-click a line to point the arrow at it, click to select it and
-- shift-click to select a range, right-click to edit its label, note, zone
-- and tags all in one window, and the red minus deletes it.
-- Everything configurable lives in the Options window.
--
-- Clients: Retail, WoW Forever and Mists of Pandaria Classic. Forever wears
-- Classic-looking version numbers on a mainline client, so the game reads
-- WayBook_Mainline.toc there and the Retail code path is the one that runs.
-- Every client API this file touches was checked against a dump of Forever
-- 1.60.1 and is present. The five names that are gone on that client are
-- GetFactionInfo, GetNumFactions, GetAddOnMetadata, KeyBindingFrame_LoadUI and
-- InterfaceOptionsFrame_OpenToCategory, and each one sits behind a presence
-- guard whose modern primary Forever does have. Nobody has played a character
-- with this loaded on Forever yet, so treat anything outside those guards as
-- unproven there.

-- Keybinding display names. Set at the top of the file, before anything else
-- runs, because the Key Bindings UI falls back to the raw binding name when
-- BINDING_NAME_<name> is missing at the moment it renders.
BINDING_NAME_WAYBOOK_TOGGLE_LIST    = "Toggle waypoint list"
BINDING_NAME_WAYBOOK_TOGGLE_OPTIONS = "Toggle options"
BINDING_NAME_WAYBOOK_ADD_TARGET     = "Add waypoint"
BINDING_NAME_WAYBOOK_CLEAR_ARROW    = "Clear the arrow"

-- HereBeDragons and its pins library are vendored under Libs\ and loaded by the
-- TOC ahead of this file, so both are available here without any other addon.
local hbd = LibStub and LibStub("HereBeDragons-2.0", true)
local pins = LibStub("HereBeDragons-Pins-2.0")

-- Layout numbers, colours and timings, held as fields on one table rather
-- than as ~40 separate file-scope locals.
--
-- Lua caps a function at 200 locals and the main chunk of this file counts as
-- one. In 1.26.19 a single added helper took it to 201 and the whole file
-- stopped compiling, which in game is the silent "addon does not load"
-- failure. A table costs one slot however many fields it carries.
--
-- Purely a rename: every value, and every place that reads it, is unchanged.
local K = {}

K.FRAME_WIDTH  = 530
-- The group-by row under the search box takes 26px, and the frame grew by
-- exactly that when it arrived in 1.26.8, so the list area below it is
-- unchanged.
K.FRAME_HEIGHT = 352
-- Resize limits. The floor is the starting size: it is what the list, the
-- search row and the button row need, and shrinking further would start
-- cutting them off. Growing is free.
K.MIN_FRAME_WIDTH  = 530
K.MIN_FRAME_HEIGHT = 352
K.MAX_FRAME_WIDTH  = 900
K.MAX_FRAME_HEIGHT = 1000
K.BUTTON_ROW_Y = 16    -- button rows, along the bottom of each window
K.PAGE_BOTTOM  = 46    -- above the button row
K.GROUP_ROW_Y = -68   -- group-by radios and the sort toggle, under the search box
K.ROW_PADDING = 5   -- row height on top of the glyph height
K.CHECK_INTERVAL = 0.5
K.VISIT_DISTANCE = 15   -- yards; counts as "I went there"
K.DISTANCE_INTERVAL = 1   -- how often the list re-reads distances while open
K.ZONE_INDENT = 12
K.BUTTON_WIDTH, K.BUTTON_HEIGHT = 120, 26
K.SEARCH_BOX_HEIGHT = 26
K.BUTTON_FONT_DELTA = -2   -- trims the stock button label a touch
K.UI_FONT_DELTA = 3   -- every chrome label sits 3pt above the stock size
K.MIN_LIST_FONT_SIZE = 7
K.MAX_LIST_FONT_SIZE = 23
K.DEFAULT_LIST_FONT_SIZE = 13   -- GameFontNormalSmall's 10 plus K.UI_FONT_DELTA
-- Tag badges size independently of the list. They were fixed at 7pt because
-- small pills are wanted under a row rather than a second line of full-size
-- text, but 7pt is unreadable on a large monitor, so it became a slider.
-- The default moved to 8 once the slider made it easy to compare them, then to
-- 11 along with every other label when K.UI_FONT_DELTA arrived.
K.MIN_TAG_FONT_SIZE = 5
K.MAX_TAG_FONT_SIZE = 17
K.DEFAULT_TAG_FONT_SIZE = 11
-- Vertical padding baked into a badge on top of its text size, so the pill
-- grows with the font instead of clipping it.
K.BADGE_VPAD = 5

K.DEFAULT_ARRIVE_DISTANCE = 10

-- Map art for WayBook's waypoints, so they read as yours at a glance among
-- whatever else is on the map.
--
-- The minimap one is an arrow rather than the pin on purpose: a waypoint that
-- is out of range floats on the minimap's edge, and an arrow reads as pointing
-- toward something where a pin would just sit there. The world map icon gets
-- the pin. Sizes of 16 or less are too small to pick out on a busy map, so
-- both are set a little larger.
K.MINIMAP_ICON  = "Interface\\AddOns\\WayBook\\WayBook-MinimapArrow.tga"
K.WORLDMAP_ICON = "Interface\\AddOns\\WayBook\\WayBook-MapIcon.tga"
K.MINIMAP_ICON_SIZE  = 24
-- Smaller than the minimap's. The world map draws at a much larger scale, so
-- the same 24 crowded the city maps where quest, vendor and flight icons are
-- already packed together.
K.WORLDMAP_ICON_SIZE = 18

-- Marker in front of each row in the Waypoint Lists window. One constant so
-- it is a one-line swap if a client's font has no glyph for it.
K.LIST_BULLET = "\226\128\162 "   -- UTF-8 bullet, followed by a space

K.BAR_PADDING = 10   -- text inset inside the collapsed bar
K.BAR_GAP = 4        -- gap between the bar and the expanded window

K.COLOR_LABEL    = "|cff40ff40"
K.COLOR_COORDS   = "|cffffffff"
K.COLOR_FACTION  = "|cffff80c0"
K.COLOR_NOTE     = "|cffffd100"
-- Raw hex, not an escape-code string: this tints badge text via SetTextColor
-- (needs 0-1 floats through HexToRGB), and the tooltip's tag line (needs
-- floats too), never a |cff-prefixed string dropped straight into :SetText.
K.COLOR_TAG = "ff9933"
K.ZONE_COLORS  = { "73b3ff", "ffbf59", "d999ff", "73ffd9", "ff8c99", "f2f280" }
-- Okabe & Ito (2008) - the standard reference palette for "distinguishable to
-- both normal and color-blind vision", six of its seven non-black entries.
-- Dropped Vermillion (d55e00): with only six slots, it sits closest to
-- Orange, the one pair least worth keeping if something has to go.
K.ZONE_COLORS_COLORBLIND = { "0072b2", "e69f00", "56b4e9", "cc79a7", "009e73", "f0e442" }
-- Light enough that the header text stays fully legible over it.
K.ZONE_BAND_ALPHA = 0.22

local function HexToRGB(hex)
    return (tonumber(hex:sub(1, 2), 16) or 255) / 255,
           (tonumber(hex:sub(3, 4), 16) or 255) / 255,
           (tonumber(hex:sub(5, 6), 16) or 255) / 255
end

local function Tint(texture, r, g, b, a)
    if texture.SetColorTexture then
        texture:SetColorTexture(r, g, b, a)
    else
        texture:SetTexture(r, g, b, a)
    end
end

-- The stock DialogBox background texture is not fully opaque at every texel,
-- so setting an alpha on the backdrop itself is not enough to stop the 3D
-- world from showing through in places. A plain child frame at a strictly
-- lower frame level draws underneath every one of the parent's own regions -
-- backdrop included, regardless of that region's own layer or sublevel - so
-- a solid ColorTexture on one is a guaranteed opaque fill regardless of what
-- the backdrop's own texture does.
local function AddOpaqueBackground(f)
    local bg = CreateFrame("Frame", nil, f)
    bg:SetAllPoints(f)
    bg:SetFrameLevel(0)
    local tex = bg:CreateTexture(nil, "BACKGROUND")
    tex:SetAllPoints(bg)
    tex:SetColorTexture(0.06, 0.05, 0.05, 1)
    return bg
end

local WayBook = CreateFrame("Frame")
local frame, scrollFrame, content, countText, searchBox
-- Set by ScrollToWaypoint, consumed by the next Refresh, then cleared. A uid
-- rather than an index, since the row a waypoint lands on depends on the
-- current sort, grouping and search, none of which are known at the moment
-- the waypoint is created.
local pendingScrollUid
-- Same handoff, for the new-waypoint flash. Kept separate from the scroll
-- request because the two are consumed differently: the scroll happens once,
-- inside the refresh that finds the row, while the flash outlives that refresh
-- and has to keep finding its row for the next second and a half.
local pendingFlashUid
local optionsFrame
local exportFrame
local shareFrame
local editFrame
local barFrame
local entryRows, headerRows = {}, {}
local entries, display = {}, {}
local zoneCounts = {}
local zoneNearest = {}   -- zone -> distance of its closest waypoint, for nearest-first
local entryTotal = 0   -- how many waypoints exist before the search filter
local refreshPending = false

-- Forward declarations for things defined later that earlier code reaches into.
local Toggle, ToggleOptions, RestyleAll, RefreshOptions, PromptDelete, PromptShare, PromptEdit
-- These are called by code above their definitions: the store refreshes the
-- list and reads notes and tags for pin tooltips, and deleting has to drop the
-- arrow.
local QueueRefresh, GetNote, GetTags, StartWatching, ClearArrow

-- The waypoint the arrow is currently pointing at, set wherever the arrow is
-- set or cleared. Declared up here because renaming needs to read it.
local activeArrow

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff40ff40WayBook:|r " .. msg)
end

--------------------------------------------------------------------------
-- Settings accessors
--------------------------------------------------------------------------

local function Setting(key, default)
    local v = WayBookDB and WayBookDB[key]
    if v == nil then return default end
    return v
end

local function ListFontSize()   return Setting("listFontSize", K.DEFAULT_LIST_FONT_SIZE) end
local function TagFontSize()    return Setting("tagFontSize", K.DEFAULT_TAG_FONT_SIZE) end
local function ArriveDistance() return Setting("arriveDistance", K.DEFAULT_ARRIVE_DISTANCE) end
-- "zone", "tag", "faction" or "none". Replaced the old groupByZone boolean in 1.21.0 so
-- a second grouping axis had somewhere to go; see the PLAYER_LOGIN migration
-- for how an existing profile's boolean, and the 1.21.0 "category" value,
-- both become one of these.
local function GroupMode()      return Setting("groupBy", "zone") end
local function GroupByZone()    return GroupMode() == "zone" end
local function GroupByTag()     return GroupMode() == "tag" end
local function GroupByFaction() return GroupMode() == "faction" end
local function SortDescending() return Setting("sortDescending", false) end
local function SortMode()       return Setting("sortMode", "label") end
local function ShowVisits()     return Setting("showVisits", false) end
local function ClearArrowOnLogin() return Setting("clearArrowOnLogin", true) end
-- Defaults on: deleting takes a note, its tags and its visit history with it,
-- and none of that comes back. Off is for clearing out several at once, where
-- confirming each one is the slow part.
local function ConfirmDeletions()  return Setting("confirmDeletions", true) end
-- Both default on: setting the arrow is a double click on a row, and the row
-- may be one of fifty. The flash says which row took it, the sound says it
-- happened at all. Independent, so someone who finds one noisy keeps the other.
local function ArrowFlash()        return Setting("arrowFlash", true) end
local function ArrowSound()        return Setting("arrowSound", true) end
local function ShowLabel()      return Setting("showLabel", true) end
-- Label is the only column on out of the box. The rest are opt-in, so a fresh
-- character opens to a plain list of names.
local function ShowZone()       return Setting("showZone", false) end
-- Tags are never a text column - they render as badges under the row
-- (see the Tags section) - so this only ever gates whether those badges draw.
local function ShowTags()       return Setting("showTags", false) end
local function ShowCoords()     return Setting("showCoords", false) end
local function ShowDistance()   return Setting("showDistance", false) end
local function ShowFaction()    return Setting("showFaction", false) end
local function ColorblindMode() return Setting("colorblindMode", false) end

-- Auto-tagging a waypoint made from a selected target. All four default on:
-- this was unconditional before 1.26.21, and putting it behind a switch should
-- not quietly take the feature away from anyone already relying on it.
local function AutoTagEnabled()    return Setting("autoTag", true) end
local function AutoTagRank()       return Setting("autoTagRank", true) end
local function AutoTagFaction()    return Setting("autoTagFaction", true) end
-- The NPC's subtitle role: Flight Master, Innkeeper, Quartermaster. Labeled
-- Profession in Options because that is how it reads in game.
local function AutoTagProfession() return Setting("autoTagProfession", true) end

local function ActiveZoneColors()
    return ColorblindMode() and K.ZONE_COLORS_COLORBLIND or K.ZONE_COLORS
end

local function RowHeight()
    return ListFontSize() + K.ROW_PADDING
end

-- Keyed by whichever group label is currently on screen - a zone name or a
-- tag name. The two axes are never both active at once, so there is no
-- collision to guard against beyond the remote coincidence of a zone and a
-- tag sharing a name.
local function Collapsed(groupKey)
    return WayBookDB and WayBookDB.collapsed and WayBookDB.collapsed[groupKey]
end

local function SetCollapsed(groupKey, state)
    WayBookDB.collapsed = WayBookDB.collapsed or {}
    WayBookDB.collapsed[groupKey] = state or nil
end

--------------------------------------------------------------------------
-- Waypoint store
--
-- WayBook owns its waypoints. A record is a plain table that keeps the shape
-- the rest of the file passes around as `uid`:
--
--   [1] = uiMapID, [2] = x, [3] = y   (x and y are 0-1 fractions)
--   .title  = the label
--   .source = "WayBook"
--   .id     = "wb17", stable and unique
--
-- Records are filed two levels deep, WayBookDB.waypoints[uiMapID][id], so the
-- list can walk them zone by zone. The id is minted from WayBookDB.nextID,
-- which only ever counts up, so an id is never handed out twice even after the
-- waypoint that held it is deleted and its note or visit history is still
-- around under that key.
--
-- Every change goes through the functions below so the pins on the minimap and
-- the world map and the list on screen stay in step with the saved table.
--------------------------------------------------------------------------

local PIN_REF = "WayBook"
-- Frames cannot be destroyed in WoW, so a removed waypoint's icons go back
-- here and the next one to need an icon takes one instead of making another.
local pinPool = {}
local pinsById = {}

local function ShowPinTooltip(icon)
    local wp = icon.wp
    if not wp then return end
    GameTooltip:SetOwner(icon, "ANCHOR_RIGHT")
    GameTooltip:AddLine(wp.title or "Waypoint")
    local note = GetNote(wp)
    if note then GameTooltip:AddLine(note, 0.7, 0.7, 0.7, true) end
    local tags = GetTags(wp)
    if #tags > 0 then
        GameTooltip:AddLine(table.concat(tags, ", "), HexToRGB(K.COLOR_TAG))
    end
    GameTooltip:Show()
end

-- Re-shows a pin's tooltip that is already open, so a change to the name, note
-- or tags shows without moving the mouse off and back on.
local function RefreshPinTooltip(wp)
    local set = pinsById[wp.id]
    if not set then return end
    for _, icon in pairs(set) do
        if GameTooltip:IsOwned(icon) then ShowPinTooltip(icon) end
    end
end

local function AcquirePin(texture, size)
    local icon = table.remove(pinPool)
    if not icon then
        icon = CreateFrame("Frame", nil, UIParent)
        icon.tex = icon:CreateTexture(nil, "OVERLAY")
        icon.tex:SetAllPoints(icon)
        icon:EnableMouse(true)
        icon:SetScript("OnEnter", ShowPinTooltip)
        icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    icon.tex:SetTexture(texture)
    icon:SetSize(size, size)
    return icon
end

local function ReleasePin(icon)
    icon:Hide()
    icon:ClearAllPoints()
    icon:SetParent(UIParent)
    icon.wp = nil
    pinPool[#pinPool + 1] = icon
end

-- A waypoint on a map the library cannot place is simply not drawn; it stays
-- in the list and the arrow still works from the stored numbers.
local function PlacePins(wp, set)
    if type(wp[1]) ~= "number" or type(wp[2]) ~= "number" or type(wp[3]) ~= "number" then
        return
    end
    pins:AddMinimapIconMap(PIN_REF, set.mini, wp[1], wp[2], wp[3], true, true)
    -- OpenMap draws its stitched map on the world map, where the library shows
    -- only pins flagged for it. Without OpenMap the pins stay on their own zone.
    local showFlag = OpenMapAPI and HBD_PINS_WORLDMAP_SHOW_WORLD or nil
    pins:AddWorldMapIconMap(PIN_REF, set.world, wp[1], wp[2], wp[3], showFlag)
end

local function UnplacePins(set)
    pins:RemoveMinimapIcon(PIN_REF, set.mini)
    pins:RemoveWorldMapIcon(PIN_REF, set.world)
end

local function CreatePins(wp)
    local set = {
        mini  = AcquirePin(K.MINIMAP_ICON, K.MINIMAP_ICON_SIZE),
        world = AcquirePin(K.WORLDMAP_ICON, K.WORLDMAP_ICON_SIZE),
    }
    set.mini.wp, set.world.wp = wp, wp
    pinsById[wp.id] = set
    PlacePins(wp, set)
end

local function DestroyPins(wp)
    local set = pinsById[wp.id]
    if not set then return end
    pinsById[wp.id] = nil
    UnplacePins(set)
    ReleasePin(set.mini)
    ReleasePin(set.world)
end

local function StoreAll()
    -- Before login has set the profile up there is nothing to read, and a
    -- throwaway table keeps the callers from each having to check.
    if not WayBookDB then return {} end
    WayBookDB.waypoints = WayBookDB.waypoints or {}
    return WayBookDB.waypoints
end

local function StoreIsValid(wp)
    if type(wp) ~= "table" or not wp.id then return false end
    local group = StoreAll()[wp[1]]
    return group ~= nil and group[wp.id] == wp
end

local function StoreAdd(mapID, x, y, title)
    WayBookDB.nextID = (WayBookDB.nextID or 0) + 1
    local wp = {
        mapID, x, y,
        title  = title,
        source = "WayBook",
        id     = ("wb%d"):format(WayBookDB.nextID),
    }
    local all = StoreAll()
    all[mapID] = all[mapID] or {}
    all[mapID][wp.id] = wp
    CreatePins(wp)
    QueueRefresh()
    return wp
end

local function StoreRemove(wp)
    if type(wp) ~= "table" or not wp.id then return end
    local all = StoreAll()
    local group = all[wp[1]]
    if group then
        group[wp.id] = nil
        if next(group) == nil then all[wp[1]] = nil end
    end
    DestroyPins(wp)
    QueueRefresh()
end

local function StoreSetTitle(wp, title)
    wp.title = title
    RefreshPinTooltip(wp)
    QueueRefresh()
    return wp
end

local function StoreSetPosition(wp, mapID, x, y)
    mapID = mapID or wp[1]
    if mapID ~= wp[1] then
        local all = StoreAll()
        local old = all[wp[1]]
        if old then
            old[wp.id] = nil
            if next(old) == nil then all[wp[1]] = nil end
        end
        all[mapID] = all[mapID] or {}
        all[mapID][wp.id] = wp
    end
    wp[1], wp[2], wp[3] = mapID, x, y

    local set = pinsById[wp.id]
    if set then
        UnplacePins(set)
        PlacePins(wp, set)
    end
    QueueRefresh()
    return wp
end

-- Run once at login, after the saved table is in place.
local function StoreBuildPins()
    for _, group in pairs(StoreAll()) do
        for _, wp in pairs(group) do
            if type(wp) == "table" and wp.id and not pinsById[wp.id] then
                CreatePins(wp)
            end
        end
    end
end

-- GetPlayerZonePosition answers x, y, mapID; everything here passes the map
-- first, the way a record is laid out.
local function PlayerPosition()
    local x, y, mapID = hbd:GetPlayerZonePosition()
    if not (mapID and x and y) then return nil end
    return mapID, x, y
end

--------------------------------------------------------------------------
-- Notes
--
-- Kept in WayBook's own SavedVariables, keyed by the waypoint's id. The id
-- never changes, so renaming or moving a waypoint leaves its note, tags and
-- visit history exactly where they are.
--------------------------------------------------------------------------

local function NoteKey(uid)
    return type(uid) == "table" and uid.id or nil
end

function GetNote(uid)
    local key = NoteKey(uid)
    if not key then return nil end
    local notes = WayBookDB and WayBookDB.notes
    return notes and notes[key]
end

local function SetNote(uid, text)
    local key = NoteKey(uid)
    if not key then return end
    WayBookDB.notes = WayBookDB.notes or {}
    text = (text or ""):match("^%s*(.-)%s*$")
    WayBookDB.notes[key] = (text ~= "") and text or nil
    RefreshPinTooltip(uid)
end

--------------------------------------------------------------------------
-- Tags
--
-- Two tables: a persistent, reusable list of tag names you build up once
-- ("Quartermaster", "Quest Giver", "Klaxxi", ...), and the subset of that
-- list assigned to each waypoint. A waypoint can carry several at once.
-- Replaced the single free-text category from 1.21.0, which only allowed one.
--------------------------------------------------------------------------

local function TagDefinitions()
    return (WayBookDB and WayBookDB.tagDefinitions) or {}
end

local function TagSortLess(a, b) return a:lower() < b:lower() end

-- The Edit window's new-tag box allows this many letters. Names from other
-- sources are cut to the same length.
K.TAG_MAX_LETTERS = 40

-- A comma separates tags in a shared list and in the tooltip, so one inside a
-- name becomes a space. Runs of spaces close up to one. The length cut counts
-- letters rather than bytes, so it never splits an accented character.
local function NormalizeTagName(name)
    name = (tostring(name or ""):gsub(",", " "):gsub("%s+", " "))
    name = name:match("^%s*(.-)%s*$")
    if #name > K.TAG_MAX_LETTERS then
        local letters = {}
        for ch in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            if #letters == K.TAG_MAX_LETTERS then break end
            letters[#letters + 1] = ch
        end
        name = table.concat(letters):match("^(.-)%s*$")
    end
    return name
end

-- Case-insensitive de-dup, so typing "klaxxi" after "Klaxxi" already exists
-- reuses it rather than creating a second, differently-cased entry. Whichever
-- casing was defined first is the one that sticks. An older name that still
-- holds a comma matches its comma-free form, so it is reused too.
local function DefineTag(name)
    name = NormalizeTagName(name)
    if name == "" or not WayBookDB then return nil end

    WayBookDB.tagDefinitions = WayBookDB.tagDefinitions or {}
    local defs = WayBookDB.tagDefinitions
    local key = name:lower()
    for _, existing in ipairs(defs) do
        if NormalizeTagName(existing):lower() == key then return existing end
    end

    defs[#defs + 1] = name
    table.sort(defs, TagSortLess)
    return name
end

-- Rebuilds the master list from the tags waypoints actually carry. A name no
-- waypoint carries is dropped. A name a waypoint carries that the list lacks
-- is added, so the picker always offers every tag in use. Where two waypoints
-- carry the same name in different cases, the list keeps the spelling it
-- already had.
local function PruneUnusedTagDefinitions()
    if not WayBookDB then return end

    local used = {}
    for _, tags in pairs(WayBookDB.tags or {}) do
        if type(tags) == "table" then
            for _, t in ipairs(tags) do
                if type(t) == "string" and t ~= "" then used[t] = true end
            end
        end
    end

    local kept, have = {}, {}
    for _, name in ipairs(WayBookDB.tagDefinitions or {}) do
        if used[name] and not have[name:lower()] then
            have[name:lower()] = true
            kept[#kept + 1] = name
        end
    end

    local missing = {}
    for name in pairs(used) do missing[#missing + 1] = name end
    table.sort(missing)
    for _, name in ipairs(missing) do
        if not have[name:lower()] then
            have[name:lower()] = true
            kept[#kept + 1] = name
        end
    end

    table.sort(kept, TagSortLess)
    WayBookDB.tagDefinitions = kept
end

-- Returns a fresh copy every time, so a caller mutating the result (the tag
-- picker's checkboxes do) can never corrupt the saved list by accident.
function GetTags(uid)
    local key = NoteKey(uid)
    if not key then return {} end
    local tags = WayBookDB and WayBookDB.tags and WayBookDB.tags[key]
    if not tags then return {} end
    local copy = {}
    for i, t in ipairs(tags) do copy[i] = t end
    return copy
end

-- Drops empty names and any name already in the list in another case, so a
-- waypoint never carries one tag twice.
local function SetTags(uid, tags)
    local key = NoteKey(uid)
    if not key then return end
    WayBookDB.tags = WayBookDB.tags or {}
    local copy, seen = {}, {}
    for _, t in ipairs(tags or {}) do
        if type(t) == "string" and t ~= "" and not seen[t:lower()] then
            seen[t:lower()] = true
            copy[#copy + 1] = t
        end
    end
    if #copy == 0 then
        WayBookDB.tags[key] = nil
    else
        table.sort(copy, TagSortLess)
        WayBookDB.tags[key] = copy
    end
    RefreshPinTooltip(uid)
end

local function HasTag(uid, tagName)
    for _, t in ipairs(GetTags(uid)) do
        if t == tagName then return true end
    end
    return false
end

-- A waypoint's faction is its own field and stays out of the tag list. A
-- faction name such as "Stormwind" sitting among the tags read as a zone.
local function GetFaction(uid)
    local key = NoteKey(uid)
    if not key then return nil end
    local factions = WayBookDB and WayBookDB.factions
    return factions and factions[key]
end

local function SetFaction(uid, name)
    local key = NoteKey(uid)
    if not key then return end
    WayBookDB.factions = WayBookDB.factions or {}
    name = (name or ""):match("^%s*(.-)%s*$")
    WayBookDB.factions[key] = (name ~= "") and name or nil
end

-- Case-insensitive on purpose: DefineTag folds "quest"/"Quest"/"QUEST" into
-- whichever spelling was typed first (see DefineTag's own lower() compare),
-- so the canonical stored casing isn't something a row-render check should
-- have to guess right.
local function IsQuestTagged(tags)
    if not tags then return false end
    for _, t in ipairs(tags) do
        if t:lower() == "quest" then return true end
    end
    return false
end

local function ToggleTag(uid, tagName, on)
    local tags = GetTags(uid)
    if on then
        if not HasTag(uid, tagName) then
            tags[#tags + 1] = tagName
        end
    else
        for i, t in ipairs(tags) do
            if t == tagName then
                table.remove(tags, i)
                break
            end
        end
    end
    SetTags(uid, tags)
    PruneUnusedTagDefinitions()
end

--------------------------------------------------------------------------
-- Visit tracking
--
-- Same keying as notes. A visit is recorded when you actually reach a
-- waypoint the arrow was pointing at, so the count reflects deliberate trips
-- rather than incidental proximity.
--------------------------------------------------------------------------

local function GetVisits(uid)
    local key = NoteKey(uid)
    if not key then return 0, nil end
    local record = WayBookDB and WayBookDB.visits and WayBookDB.visits[key]
    if not record then return 0, nil end
    return record.count or 0, record.last
end

local function RecordVisit(uid)
    local key = NoteKey(uid)
    if not key then return end
    WayBookDB.visits = WayBookDB.visits or {}
    local record = WayBookDB.visits[key] or {}
    record.count = (record.count or 0) + 1
    record.last  = time()
    WayBookDB.visits[key] = record
    return record.count
end

local function ClearVisits(uid)
    local key = NoteKey(uid)
    if key and WayBookDB.visits then WayBookDB.visits[key] = nil end
end


--------------------------------------------------------------------------
-- One-time import from TomTom
--
-- Older versions kept WayBook's waypoints inside TomTom. WayBook now has its
-- own store, so anyone upgrading would otherwise open the list to find it
-- empty. This section exists only to carry those users across, and it can be
-- deleted whole, along with its one call in the login handler, once everyone
-- has upgraded. Nothing else in the file mentions TomTom.
--
-- TomTom keeps its waypoints in TomTom.waypointprofile[mapID][key] = uid,
-- where uid is { mapID, x, y, title = ..., source = ... } and anything this
-- addon made has source "WayBook". The key is the string the old note, tag
-- and visit tables used, so it is read straight off the table index and no
-- TomTom function is called. TomTom's tables are only read, never written.
--
-- The flag is set only on a run that saw TomTom's table. Someone who upgrades
-- while TomTom is uninstalled or disabled has their waypoints sitting in its
-- saved file, and the first login with TomTom back must still find them.
--------------------------------------------------------------------------

local function ImportFromTomTom()
    local profile = TomTom and TomTom.waypointprofile
    if type(profile) ~= "table" then return end

    local imported, orphans = 0, 0

    -- A ledger of keys already brought across, written as each one lands. It
    -- only matters when a run dies partway: the flag below is still unset, so
    -- the next login tries again, and without this it would import everything
    -- it already had a second time. A completed run deletes the ledger, so it
    -- costs nothing in the saved file for anyone whose import went cleanly.
    local done = WayBookDB.importedKeys or {}
    WayBookDB.importedKeys = done

    -- The ledger alone is not enough. A record reaches the store before the
    -- ledger entry is written, so a failure in that gap would leave the next
    -- run importing it a second time. Writing the ledger first only trades the
    -- duplicate for a lost waypoint, which is the worse of the two. So the
    -- store itself is asked as well: these coordinates are copied across
    -- untouched, which makes an exact match on map, position and title proof
    -- that a previous run already brought this one over.
    local function alreadyHeld(mapID, x, y, title)
        local group = StoreAll()[mapID]
        if not group then return nil end
        for _, wp in pairs(group) do
            if wp[2] == x and wp[3] == y and wp.title == title then return wp end
        end
        return nil
    end

    -- Carries a waypoint's note, tags, faction and visit record from the key TomTom
    -- filed it under onto the record that now holds it. Returns nothing; the
    -- old key is left empty either way, so the orphan sweep has nothing to
    -- find.
    local function moveMetadata(oldKey, wp)
        local old = { id = oldKey }
        local note, tags = GetNote(old), GetTags(old)
        if note then SetNote(wp, note) end
        if tags and #tags > 0 then SetTags(wp, tags) end
        local faction = GetFaction(old)
        if faction then SetFaction(wp, faction) end
        local visits = WayBookDB.visits
        local record = visits and visits[oldKey]
        if record and not (visits and visits[wp.id]) then
            visits[wp.id] = { count = record.count, last = record.last }
        end
        SetNote(old, nil)
        SetTags(old, nil)
        SetFaction(old, nil)
        ClearVisits(old)
        done[oldKey] = true
    end

    local candidates = 0

    local ok = pcall(function()
        -- Collect first, so the store is not changed while TomTom's table is
        -- being walked.
        local found, rescue = {}, {}
        for mapKey, group in pairs(profile) do
            if type(group) == "table" then
                for key, uid in pairs(group) do
                    if type(uid) == "table" and uid.source == "WayBook"
                        and type(uid[2]) == "number" and type(uid[3]) == "number" then
                        local mapID = type(mapKey) == "number" and mapKey or uid[1]
                        if type(mapID) == "number" then
                            candidates = candidates + 1
                            if not done[key] then
                                -- Already in the store but not in the ledger
                                -- means a previous run put the record there
                                -- and died before moving its note and tags.
                                -- Re-adding it would duplicate the waypoint;
                                -- ignoring it would let the orphan sweep below
                                -- throw that metadata away. So reunite them.
                                local held = alreadyHeld(mapID, uid[2], uid[3], uid.title)
                                if held then
                                    rescue[#rescue + 1] = { key = key, wp = held }
                                else
                                    found[#found + 1] = { key = key, mapID = mapID, uid = uid }
                                end
                            end
                        end
                    end
                end
            end
        end

        for _, item in ipairs(rescue) do
            moveMetadata(item.key, item.wp)
        end

        for _, item in ipairs(found) do
            local uid = item.uid
            local wp = StoreAdd(item.mapID, uid[2], uid[3], uid.title or "Unknown waypoint")
            local old = { id = item.key }

            SetNote(wp, GetNote(old))
            SetTags(wp, GetTags(old))
            SetFaction(wp, GetFaction(old))
            -- No setter exists for a visit record, so it is moved by hand.
            local visits = WayBookDB.visits
            local record = visits and visits[item.key]
            if record then
                visits[wp.id] = { count = record.count, last = record.last }
            end

            SetNote(old, nil)
            SetTags(old, nil)
            SetFaction(old, nil)
            ClearVisits(old)
            done[item.key] = true
            imported = imported + 1
        end

        -- Whatever is left under a key no record uses belongs to a waypoint
        -- TomTom no longer holds, usually after its "remove all".
        local live = {}
        for _, group in pairs(StoreAll()) do
            for id in pairs(group) do live[id] = true end
        end
        local stale = {}
        for _, tbl in ipairs({ WayBookDB.notes or {}, WayBookDB.tags or {}, WayBookDB.visits or {},
                               WayBookDB.factions or {} }) do
            for key in pairs(tbl) do
                if not live[key] then stale[key] = true end
            end
        end
        for key in pairs(stale) do
            local old = { id = key }
            SetNote(old, nil)
            SetTags(old, nil)
            SetFaction(old, nil)
            ClearVisits(old)
            orphans = orphans + 1
        end
        PruneUnusedTagDefinitions()
    end)

    if not ok then
        Print("The waypoints saved in TomTom could not be read, so they were not brought across. WayBook will try again at the next login.")
        return
    end

    WayBookDB.tomtomImported = true
    WayBookDB.importedKeys = nil
    if imported == 0 then
        if candidates > 0 then
            -- An earlier run got them all and then fell over before it could
            -- say so. Saying "none found" here would read as data loss.
            Print(("Your %d saved waypoint%s %s already here. Nothing left to bring across.")
                :format(candidates, candidates == 1 and "" or "s", candidates == 1 and "was" or "were"))
        else
            Print("No WayBook waypoints were found in TomTom, so there was nothing to bring across.")
        end
    else
        local msg = ("Brought %d waypoint%s across from TomTom."):format(imported, imported == 1 and "" or "s")
        if orphans > 0 then
            msg = msg .. (" Dropped notes and visits for %d waypoint%s TomTom no longer holds."):format(orphans, orphans == 1 and "" or "s")
        end
        Print(msg)
    end
end

--------------------------------------------------------------------------
-- Distance
--
-- Nil comes back when hbd cannot place the player, when it cannot place the
-- waypoint's map, or when the player and the waypoint sit in different
-- instances, so a nil answer means "another continent, or inside an instance"
-- rather than "very far away". Those entries get a dash and are parked at the
-- end of a nearest-first sort.
--------------------------------------------------------------------------

K.UNKNOWN_DISTANCE = math.huge

local function DistanceTo(uid)
    if type(uid) ~= "table" then return nil end
    local pX, pY, pInstance = hbd:GetPlayerWorldPosition()
    local wX, wY, wInstance = hbd:GetWorldCoordinatesFromZone(uid[2], uid[3], uid[1])
    if not (pX and pY and wX and wY) or pInstance ~= wInstance then return nil end
    return (hbd:GetWorldDistance(wInstance, pX, pY, wX, wY))
end

local function DistanceText(dist)
    if not dist then return "|cff666666-|r" end
    if dist < 1000 then return ("|cffb0b0b0%d yd|r"):format(math.floor(dist + 0.5)) end
    return ("|cffb0b0b0%.1fk yd|r"):format(dist / 1000)
end

local function AgoText(stamp)
    if not stamp then return "never" end
    local delta = time() - stamp
    if delta < 60    then return "just now" end
    if delta < 3600  then return ("%dm ago"):format(delta / 60) end
    if delta < 86400 then return ("%dh ago"):format(delta / 3600) end
    return ("%dd ago"):format(delta / 86400)
end

--------------------------------------------------------------------------
-- Fonts
--
-- Scoped to the list contents only. Buttons, checkboxes and sliders keep a fixed
-- offset from the stock Blizzard sizes (K.UI_FONT_DELTA, applied once by GrowOnce):
-- their layouts are built around fixed heights and fixed vertical spacing, so
-- following the slider would overflow the widgets and push rows into each other.
-- The list is the only part that reflows.
--
-- The size is absolute, never relative. An earlier version read the current
-- size back with GetFont() and added an offset, but SetFontObject does not
-- reliably clear an explicit SetFont, so GetFont returned the size we had
-- already applied. Every slider tick then stacked another offset on top, and
-- a slider drag fires OnValueChanged dozens of times, which is how a one point
-- nudge turned into giant text.
--
-- Each string's font file and flags are captured once, before anything is
-- applied, and only the point size is ever written afterwards.
--------------------------------------------------------------------------

local styled = {}

local function ApplyFont(record)
    if not (record.fs and record.file) then return end
    -- A rejected size would leave the string with no font at all, which reads
    -- as the text vanishing, so fall back to the original font object.
    local ok = pcall(record.fs.SetFont, record.fs, record.file, ListFontSize(), record.flags)
    if not ok then
        record.fs:SetFontObject(record.base)
    end
end

local function StyleFont(fs, baseObject)
    if not fs then return end
    baseObject = baseObject or "GameFontNormalSmall"
    fs:SetFontObject(baseObject)

    local file, _, flags = fs:GetFont()
    local record = { fs = fs, base = baseObject, file = file, flags = flags }
    styled[#styled + 1] = record
    ApplyFont(record)
end

function RestyleAll()
    for _, record in ipairs(styled) do
        ApplyFont(record)
    end
end

-- One-off trim for chrome labels. Deliberately not registered with the styled
-- table: it runs once at build time and is never re-applied, so it cannot
-- compound the way the old relative sizing did.
local function ShrinkOnce(fs, delta)
    if not fs then return end
    local file, size, flags = fs:GetFont()
    if file and size then
        pcall(fs.SetFont, fs, file, size + delta, flags)
    end
end

-- Chrome labels come from Blizzard font objects at fixed sizes. This lifts
-- one by K.UI_FONT_DELTA at build time, the same way ShrinkOnce trims one.
local function GrowOnce(fs)
    ShrinkOnce(fs, K.UI_FONT_DELTA)
end

-- One comparator for both list modes so a reversed sort flips zones and labels
-- together rather than only one of them.
local function Ascending(a, b)
    if SortDescending() then return a > b end
    return a < b
end

-- Visits and recency default to biggest-first, since "most frequented" is the
-- useful direction. Reverse flips them like everything else. Label is both a
-- mode of its own and the tiebreak for the other two.
local function CompareEntries(a, b)
    local mode = SortMode()

    if mode == "visits" and a.visits ~= b.visits then
        if SortDescending() then return a.visits < b.visits end
        return a.visits > b.visits
    end

    if mode == "recent" then
        local av, bv = a.lastVisit or 0, b.lastVisit or 0
        if av ~= bv then
            if SortDescending() then return av < bv end
            return av > bv
        end
    end

    -- A waypoint with no faction sinks whichever way the sort runs. Reverse
    -- flips the order of the named factions only, so the blanks never climb
    -- above them.
    if mode == "faction" then
        if a.faction ~= b.faction then
            if not a.faction then return false end
            if not b.faction then return true end
            return Ascending(a.faction, b.faction)
        end
    end

    -- Nearest first, and unreachable entries sink to the bottom because
    -- K.UNKNOWN_DISTANCE compares larger than any real reading.
    if mode == "distance" then
        local ad, bd = a.distance or K.UNKNOWN_DISTANCE, b.distance or K.UNKNOWN_DISTANCE
        if ad ~= bd then
            if SortDescending() then return ad > bd end
            return ad < bd
        end
    end

    if a.title ~= b.title then return Ascending(a.title, b.title) end
    return Ascending(a.zone, b.zone)
end

local function ZoneName(mapID)
    if hbd then
        local name = hbd:GetLocalizedMap(mapID)
        if name then return name end
    end
    return "Map " .. tostring(mapID)
end

--------------------------------------------------------------------------
-- Search
--
-- Lives only for as long as the window is open. Persisting it would mean
-- logging in to a book that silently hides most of itself.
--------------------------------------------------------------------------

local searchQuery = ""
local searchTerms = {}

local function SetSearchQuery(text)
    searchQuery = (text or ""):match("^%s*(.-)%s*$")
    wipe(searchTerms)
    for word in searchQuery:lower():gmatch("%S+") do
        searchTerms[#searchTerms + 1] = word
    end
end

local function Searching()
    return #searchTerms > 0
end

-- Every term has to turn up somewhere in the label, the zone, the note or one
-- of the tags, so "bank org" finds the Orgrimmar bank whichever order you
-- type the words in. Matched plainly rather than as a pattern: a stray "-"
-- or "(" in a label would otherwise blow up the match.
local function Matches(title, zone, note, tagText)
    if not Searching() then return true end
    local haystack = (title .. " " .. zone .. " " .. (note or "") .. " " .. (tagText or ""))
        :lower()
    for _, term in ipairs(searchTerms) do
        if not haystack:find(term, 1, true) then return false end
    end
    return true
end

--------------------------------------------------------------------------
-- Data
--------------------------------------------------------------------------

-- The "Untagged" bucket exists so an entry with no tags still shows up under
-- a header when grouped that way, instead of vanishing.
K.UNTAGGED = "Untagged"
K.NO_FACTION = "No faction"
-- Headers for the picker: factions the reputation pane does not file under
-- one, and names saved on a waypoint that have since left the pane.
K.LOOSE_FACTIONS = "Other"
K.SAVED_FACTIONS = "Already in your book"

-- Only ever computes zone-based grouping: every waypoint has exactly one
-- zone, so a single groupKey/color per entry is unambiguous there. Tag
-- grouping is many-to-many instead - a waypoint can own several tags at
-- once - and gets its own multi-membership pass in BuildDisplay(), which
-- ignores groupKey/color entirely and does not reuse this.
local function Collect()
    wipe(entries)
    wipe(zoneCounts)
    wipe(zoneNearest)
    entryTotal = 0

    for mapID, group in pairs(StoreAll()) do
        local zone = ZoneName(mapID)
        for _, uid in pairs(group) do
            -- The book holds what WayBook put there, and nothing else. Dave's
            -- ruling on 2026-09-10: "Only waypoints made from within WayBook
            -- should be tracked." The store only receives records WayBook
            -- builds, so this is a guard: a record without the field is not
            -- one WayBook made.
            --
            -- Skipped entirely rather than filtered later: they never reach
            -- entryTotal, the zone counts or the search.
            if uid.source == "WayBook" then
                local title = uid.title or "Unknown waypoint"
                entryTotal = entryTotal + 1
                local note = GetNote(uid)
                local tags = GetTags(uid)
                local tagText = #tags > 0 and table.concat(tags, " ") or nil
                -- Group counts come off the filtered set so a header never
                -- promises rows the search has taken away.
                if Matches(title, zone, note, tagText) then
                    local count, last = GetVisits(uid)
                    -- Read once per rebuild. The sort would otherwise measure
                    -- again on every comparison, and a distance that shifts partway
                    -- through a sort makes the comparator inconsistent.
                    local dist = DistanceTo(uid)
                    entries[#entries + 1] = {
                        uid       = uid,
                        mapID     = mapID,
                        zone      = zone,
                        tags      = tags,
                        groupKey  = zone,
                        x         = (uid[2] or 0) * 100,
                        y         = (uid[3] or 0) * 100,
                        title     = title,
                        visits    = count,
                        lastVisit = last,
                        distance  = dist,
                        faction   = GetFaction(uid),
                    }
                    zoneCounts[zone] = (zoneCounts[zone] or 0) + 1
                    local nearest = zoneNearest[zone]
                    if dist and (not nearest or dist < nearest) then
                        zoneNearest[zone] = dist
                    end
                end
            end
        end
    end

    table.sort(entries, function(a, b)
        if a.zone ~= b.zone then
            -- Zones lead with their closest member, otherwise nearest-first
            -- would still open on whichever zone sorts first alphabetically.
            if SortMode() == "distance" then
                local az = zoneNearest[a.zone] or K.UNKNOWN_DISTANCE
                local bz = zoneNearest[b.zone] or K.UNKNOWN_DISTANCE
                if az ~= bz then
                    if SortDescending() then return az > bz end
                    return az < bz
                end
            end
            return Ascending(a.zone, b.zone)
        end
        return CompareEntries(a, b)
    end)

    -- Assign each distinct zone the next color in the palette.
    local palette = ActiveZoneColors()
    local zoneColor, index, lastZone = {}, 0, nil
    for _, e in ipairs(entries) do
        if e.zone ~= lastZone then
            index = index + 1
            zoneColor[e.zone] = palette[((index - 1) % #palette) + 1]
            lastZone = e.zone
        end
        e.color = zoneColor[e.zone]
    end
end

-- The one canonical /way line for an entry. Shared by the delete undo hint,
-- the export dump and the share popup, so all three stay in the same format
-- the /way command takes.
local function WayCommand(entry)
    return ("/way %s %.1f %.1f %s"):format(entry.zone, entry.x, entry.y, entry.title)
end

--------------------------------------------------------------------------
-- Export
--
-- Honors the search box exactly like the main list does: filter down to a
-- few waypoints and only those export, clear the box and the whole book
-- does. Collapsed zones are ignored either way, since collapsing is a fold
-- of the display, not a narrowing of what is in the book. Each line is a
-- working /way command (zone x y title, same order DeleteWaypoint already
-- prints as its own undo hint), so the text doubles as something you can
-- paste straight back into chat. A note becomes a following comment line:
-- /way itself has nowhere to put one.
--------------------------------------------------------------------------

local function BuildExportText()
    -- Collect() only ever narrows by the search box, never by collapsed
    -- zones, so this already matches the rule above without extra work. It
    -- recomputes entries/zoneCounts/zoneNearest under the same filter that is
    -- already in effect, so nothing here changes what the main list shows.
    Collect()
    local rows = {}
    for _, e in ipairs(entries) do rows[#rows + 1] = e end

    table.sort(rows, function(a, b)
        if a.zone ~= b.zone then return a.zone < b.zone end
        return a.title < b.title
    end)

    local header
    if Searching() then
        header = ("-- WayBook export: %d waypoint%s matching \"%s\", %s")
            :format(#rows, #rows == 1 and "" or "s", searchQuery, date("%Y-%m-%d %H:%M"))
    else
        header = ("-- WayBook export: %d waypoint%s, %s")
            :format(#rows, #rows == 1 and "" or "s", date("%Y-%m-%d %H:%M"))
    end
    local lines = {
        header,
        "-- Paste a line into chat to recreate that waypoint.",
        "",
    }
    local lastZone
    for _, e in ipairs(rows) do
        if e.zone ~= lastZone then
            if lastZone then lines[#lines + 1] = "" end
            lastZone = e.zone
        end
        lines[#lines + 1] = WayCommand(e)
        local note = GetNote(e.uid)
        if note then lines[#lines + 1] = "-- Note: " .. note end
        local tags = GetTags(e.uid)
        if #tags > 0 then lines[#lines + 1] = "-- Tags: " .. table.concat(tags, ", ") end
    end

    if #rows == 0 then
        lines[#lines + 1] = "-- Nothing saved yet."
    end

    return table.concat(lines, "\n")
end

-- Every tag a waypoint owns is a header it belongs under - a many-to-many
-- relationship, unlike zone. So a multi-tagged waypoint appears more than
-- once in the flattened display, once per tag (and "Klaxxi" or "Shieldwall"
-- both get their own header the moment anything owns that tag), rather than
-- picking a single alphabetically-first home the way an earlier cut of this
-- did. Each appearance is the same shared entry table, just referenced from
-- more than one row - clicking any of them acts on the one real waypoint.
--
-- Faction grouping needs the same bucketing, ordering and collapse handling
-- with a different idea of which headers an entry sits under, so the body
-- takes that as a callback instead of existing twice.
local function BuildGroupedDisplay(MemberOf)
    local groups = {}
    for _, e in ipairs(entries) do
        for _, tagName in ipairs(MemberOf(e)) do
            local g = groups[tagName]
            if not g then
                g = { entries = {} }
                groups[tagName] = g
            end
            g.entries[#g.entries + 1] = e
            if e.distance and (not g.nearest or e.distance < g.nearest) then
                g.nearest = e.distance
            end
        end
    end

    local names = {}
    for name in pairs(groups) do names[#names + 1] = name end
    table.sort(names, function(a, b)
        if SortMode() == "distance" then
            local az = groups[a].nearest or K.UNKNOWN_DISTANCE
            local bz = groups[b].nearest or K.UNKNOWN_DISTANCE
            if az ~= bz then
                if SortDescending() then return az > bz end
                return az < bz
            end
        end
        return Ascending(a, b)
    end)

    local palette = ActiveZoneColors()
    for i, name in ipairs(names) do
        local g = groups[name]
        table.sort(g.entries, CompareEntries)
        display[#display + 1] = {
            kind     = "header",
            groupKey = name,
            color    = palette[((i - 1) % #palette) + 1],
            count    = #g.entries,
        }
        if Searching() or not Collapsed(name) then
            for _, e in ipairs(g.entries) do
                display[#display + 1] = { kind = "entry", entry = e }
            end
        end
    end
end

local function BuildTagDisplay()
    BuildGroupedDisplay(function(e)
        return (#e.tags > 0) and e.tags or { K.UNTAGGED }
    end)
end

local function BuildFactionDisplay()
    BuildGroupedDisplay(function(e)
        return { e.faction or K.NO_FACTION }
    end)
end

-- Flatten into the actual list of lines to draw: headers plus entries when
-- grouped by zone (one groupKey per entry, straight off Collect()) or by tag
-- (many-to-many, see BuildTagDisplay), a plain alphabetical run of entries
-- when ungrouped.
local function BuildDisplay()
    wipe(display)
    Collect()

    local mode = GroupMode()

    if mode == "none" then
        local flat = {}
        for _, e in ipairs(entries) do flat[#flat + 1] = e end
        table.sort(flat, CompareEntries)
        for _, e in ipairs(flat) do
            display[#display + 1] = { kind = "entry", entry = e }
        end
        return
    end

    if mode == "tag" then
        BuildTagDisplay()
        return
    end

    if mode == "faction" then
        BuildFactionDisplay()
        return
    end

    local lastGroup
    for _, e in ipairs(entries) do
        if e.groupKey ~= lastGroup then
            lastGroup = e.groupKey
            display[#display + 1] = {
                kind     = "header",
                groupKey = e.groupKey,
                color    = e.color,
                count    = zoneCounts[e.groupKey] or 0,
            }
        end
        -- A search overrides a collapsed group. Otherwise a hit inside a
        -- folded group shows up as a header with a count and no rows under it.
        if Searching() or not Collapsed(e.groupKey) then
            display[#display + 1] = { kind = "entry", entry = e }
        end
    end
end

-- e.color is the palette color the headers carry while zone is the grouping
-- axis. Under any other axis the headers are colored by that axis instead, so
-- a zone name still wearing its own color reads as a header color belonging to
-- something it has nothing to do with. Grey it in those modes.
K.COLOR_ZONE_FALLBACK = "|cff8899aa"

local function RowText(e)
    local parts = {}
    if ShowLabel() then parts[#parts + 1] = K.COLOR_LABEL .. e.title .. "|r" end
    -- Tags never join this line - see the Tags section for why they render
    -- as their own badges under the row instead.
    if ShowZone() then
        local zoneColor = GroupByZone() and ("|cff" .. e.color) or K.COLOR_ZONE_FALLBACK
        parts[#parts + 1] = zoneColor .. e.zone .. "|r"
    end
    if ShowFaction() and e.faction then
        parts[#parts + 1] = K.COLOR_FACTION .. e.faction .. "|r"
    end
    if ShowCoords() then
        parts[#parts + 1] = ("%s(%.1f, %.1f)|r"):format(K.COLOR_COORDS, e.x, e.y)
    end
    -- Distance is deliberately absent: it gets its own font string pinned to the
    -- right edge of the row so the numbers line up down the column.
    if ShowVisits() then
        parts[#parts + 1] = ("|cff999999x%d|r"):format(e.visits or 0)
    end
    local text = table.concat(parts, "  -  ")
    if GetNote(e.uid) then
        text = text .. "  " .. K.COLOR_NOTE .. "*|r"
    end
    return text
end

--------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------

-- Aims the arrow at wp without touching the arrive-and-clear watcher, so it can
-- also refresh an arrow that is already pointing there.
local function SetArrow(wp)
    if not WayBookArrow then return end
    -- The same distance the watcher judges arrival by. These were two
    -- separate numbers while TomTom owned the clearing, and the one this read
    -- lost its writer when that went, so it sat on a hardcoded 10 and ignored
    -- the slider.
    -- Always 0, so the arrow module never clears itself. Arrival belongs to
    -- WatchArrow, which has the guards that matter: it will not fire for an
    -- arrow set while you were already standing there, or while you fly over.
    -- The "Clear arrow within" slider is the one control, and 0 there turns
    -- arrival clearing off entirely.
    local arrival = 0
    WayBookArrow:Set(wp[1], wp[2], wp[3], wp.title, arrival)
end

-- Every path that points the arrow at a waypoint comes through here, because
-- activeArrow is how the watcher knows what to judge.
local function PointArrowAt(wp)
    if not WayBookArrow then return end
    SetArrow(wp)
    activeArrow = wp
    StartWatching()
end

local function ActivateWaypoint(entry)
    if not WayBookArrow then return end
    -- An arrow aimed at a waypoint it cannot measure to has nothing to show and
    -- would sit hidden with no message. DistanceTo comes back nil in that case,
    -- the same nil check the row's own hover tooltip uses for "Not on this
    -- continent", so checking it here reports the failure instead of leaving
    -- the arrow quietly missing.
    if not DistanceTo(entry.uid) then
        Print(("%s (%s) is on another continent - the arrow can't reach it.")
            :format(entry.title, entry.zone))
        return
    end
    PointArrowAt(entry.uid)
    return true
end

local function DeleteWaypoint(entry)
    local undo = WayCommand(entry)
    SetNote(entry.uid, nil)
    SetTags(entry.uid, nil)
    SetFaction(entry.uid, nil)
    ClearVisits(entry.uid)
    if activeArrow == entry.uid then ClearArrow() end
    StoreRemove(entry.uid)
    PruneUnusedTagDefinitions()
    Print(("Removed %s. Re-add with: %s"):format(entry.title, undo))
end

-- Updates the title in place. Notes, tags and visits hang off the waypoint's id,
-- which a rename does not touch, so there is nothing to carry across.
-- Returns the waypoint on every path except "it's gone" (nil), including the
-- no-op ones, so a caller that keeps its own reference to a waypoint (the Edit
-- window does) can tell whether it is still editing a live one.
local function RenameWaypoint(entry, newTitle)
    newTitle = (newTitle or ""):match("^%s*(.-)%s*$")
    if newTitle == "" then
        Print("A label cannot be empty.")
        return entry.uid
    end
    if newTitle == entry.title then return entry.uid end

    local wp = entry.uid
    if not StoreIsValid(wp) then
        Print("That waypoint no longer exists.")
        return nil
    end

    StoreSetTitle(wp, newTitle)
    -- The arrow keeps its own copy of the title.
    if activeArrow == wp then SetArrow(wp) end
    return wp
end

-- Moves a waypoint in place, same returns as RenameWaypoint.
--
-- newX and newY arrive as the 0-100 numbers the user actually typed; the store
-- keeps fractions, hence the /100 at the point of the update. newMapID is
-- optional and defaults to the waypoint's own map.
local function MoveWaypoint(entry, newX, newY, newMapID)
    local wp = entry.uid
    if not StoreIsValid(wp) then
        Print("That waypoint no longer exists.")
        return nil
    end

    local mapID = newMapID or wp[1]
    -- Compare at display precision. Reformatting an unchanged box to one
    -- decimal place otherwise reads as a move and needlessly rebuilds the
    -- pins and restarts the arrow's watcher.
    if mapID == wp[1]
        and ("%.1f"):format(newX) == ("%.1f"):format(wp[2] * 100)
        and ("%.1f"):format(newY) == ("%.1f"):format(wp[3] * 100) then
        return wp
    end

    StoreSetPosition(wp, mapID, newX / 100, newY / 100)
    if activeArrow == wp then PointArrowAt(wp) end
    return wp
end

-- Held in an upvalue rather than passed through StaticPopup's data field,
-- which is plumbed differently across client versions.
local deleteTarget

StaticPopupDialogs["WAYBOOK_DELETE"] = {
    text = "Delete this waypoint?\n\n|cff40ff40%s|r\n\nIts note, tags and visit history go with it.",
    button1 = YES or "Yes",
    button2 = NO or "No",
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    showAlert = true,
    preferredIndex = 3,
    OnAccept = function()
        if deleteTarget then DeleteWaypoint(deleteTarget) end
        deleteTarget = nil
    end,
    OnCancel = function() deleteTarget = nil end,
}

function PromptDelete(entry)
    if not ConfirmDeletions() then
        DeleteWaypoint(entry)
        return
    end
    deleteTarget = entry
    StaticPopup_Show("WAYBOOK_DELETE", entry.title)
end

function PromptShare(entry)
    if not (shareFrame and shareFrame.SetEntry) then return end
    shareFrame:SetEntry(entry)
    shareFrame:Show()
end

function PromptEdit(entry)
    if not (editFrame and editFrame.SetEntry) then return end
    editFrame:SetEntry(entry)
    editFrame:Show()
end

-- Ask the next Refresh to scroll this waypoint into view.
--
-- A brand-new waypoint can easily land inside a group the user has collapsed,
-- in which case no row exists to scroll to at all, so the containing group is
-- forced open first. Which group that is depends on the grouping mode: the
-- zone name when grouped by zone, and K.UNTAGGED when grouped by tag, since
-- nothing freshly created carries a tag yet.
--
-- Does nothing while the list window is closed - there is no scroll position
-- to move, and leaving the request pending would make the list jump the next
-- time the window happened to open.
-- Tags derived from whatever is currently targeted, applied once at the
-- moment a waypoint is created from that target. Deliberately inline in
-- AddTargetWaypoint rather than in StoreAdd: the store is the one path every
-- waypoint is created through, and these are only ever meant to land on one
-- you deliberately added from a target. Nothing on arrival, on clicking a row,
-- or on any other creation path touches tags.
--
-- UnitClassification is reliable on any targetable NPC. Note that it says
-- nothing about what an NPC *does* - vendor, trainer, banker and the rest are
-- not exposed on a target at all, only at interaction time, which is a
-- separate mechanism entirely.
--
-- UnitFactionGroup was tried here in 1.26.14 and removed in 1.26.15. For NPCs
-- it only answers for factions closely allied with Alliance or Horde, and
-- returns nil for everything else (goblins are the documented example), so it
-- tagged some waypoints and silently skipped most. A tag you cannot trust the
-- absence of is worse than no tag.
-- One table instead of nine file-scope locals. Lua caps a function at 200
-- locals and the main chunk had reached exactly that; the next one added
-- stopped the file compiling outright. See the gotcha in HANDOFF.md.
local AutoTag = {}

AutoTag.CLASSIFICATION = {
    rare      = { "Rare" },
    rareelite = { "Rare", "Elite" },
    elite     = { "Elite" },
    worldboss = { "Elite" },
    -- "normal" is absent on purpose: tagging everything ordinary as ordinary
    -- would put a tag on almost every waypoint and say nothing.
}

-- Reputation faction, read off the target's own tooltip.
--
-- No API maps an NPC to its reputation faction. C_Reputation only enumerates
-- the player's own standings, and UnitFactionGroup answers a different
-- question badly (see above). The tooltip does carry it: probing Gina Mudclaw
-- on this client returned name / "Tillers Quartermaster" / "Level 90" /
-- "The Tillers".
--
-- That position is not fixed - an NPC with no subtitle shifts every line up
-- by one, and a hostile one may have no faction line at all - so this matches
-- text against the set of faction names the player actually knows rather than
-- reading a line number. Matching that way is also what stops a subtitle or a
-- creature type from becoming a junk tag: anything that is not an exact
-- faction name is ignored.
--
-- Coverage is bounded by what the reputation list returns, which is factions
-- the player has encountered, and excludes any under a collapsed header in
-- the reputation UI. A miss produces no tag rather than a wrong one, so this
-- is left alone instead of expanding the player's own headers behind them.

-- Only a corroborating signal now, never the thing the match depends on.
--
-- This was the primary mechanism until 1.26.18, and it half worked: the
-- reputation list only enumerates rows that are *visible*, so a faction
-- sitting under a collapsed header in the reputation pane is simply absent.
-- Kik'tik's tooltip read "The Klaxxi" exactly, with no stray whitespace,
-- and still failed to tag while Gina Mudclaw's "The Tillers" succeeded -
-- the difference was which header happened to be expanded.
--
-- Note C_Reputation.GetNumFactions does not exist on this client even though
-- C_Reputation itself does, hence the fallback to the global.
--
-- Retail and Forever both have the namespaced call, and Forever has dropped
-- the two globals this falls back to. So the order matters: the fallback is
-- MoP Classic's alone, and it is never reached on the client where it would
-- fail.
function AutoTag.KnownFactionNames()
    local names = {}
    local getData = (C_Reputation and C_Reputation.GetFactionDataByIndex)
        or function(i)
            local name = GetFactionInfo(i)
            return name and { name = name } or nil
        end
    local getNum = (C_Reputation and C_Reputation.GetNumFactions) or GetNumFactions
    if not getNum then return names end
    for i = 1, (getNum() or 0) do
        local data = getData(i)
        -- Headers are kept too: a few of them carry reputation in their own
        -- right, and an exact-match lookup makes including them costless.
        if data and data.name then names[data.name] = true end
    end
    return names
end

-- The same sweep as KnownFactionNames, but keeping the shape the reputation
-- pane shows: each expansion header and the factions filed under it. The
-- picker needs this because a flat list of every faction runs off the top and
-- the bottom of the screen at once, with nothing to scroll it.
--
-- A header that carries reputation in its own right, Guild being the usual
-- one, is both the group and its own first entry.
--
-- The collapsed-header limitation described above applies here too: a group
-- the player has folded up in their reputation pane contributes nothing,
-- because the game does not enumerate its rows.
function AutoTag.FactionTree()
    local order, groups = {}, {}
    local function group(name)
        if not groups[name] then
            groups[name] = {}
            order[#order + 1] = name
        end
        return groups[name]
    end

    local getData = (C_Reputation and C_Reputation.GetFactionDataByIndex)
        or function(i)
            local name, _, _, _, _, _, _, _, isHeader, _, hasRep, _, isChild = GetFactionInfo(i)
            if not name then return nil end
            return { name = name, isHeader = isHeader, hasRep = hasRep, isChild = isChild }
        end
    local getNum = (C_Reputation and C_Reputation.GetNumFactions) or GetNumFactions
    if not getNum then return order, groups end

    local current
    for i = 1, (getNum() or 0) do
        local data = getData(i)
        if data and data.name then
            local withRep = data.isHeaderWithRep or data.hasRep
            if data.isHeader and not data.isChild then
                current = data.name
                local g = group(current)
                if withRep then g[#g + 1] = data.name end
            else
                local g = group(current or K.LOOSE_FACTIONS)
                g[#g + 1] = data.name
            end
        end
    end
    return order, groups
end

-- The localized word the tooltip's level line starts with, used to tell a
-- level line apart from a subtitle. Derived from the game's own format string
-- rather than hardcoded, the same way Leatrix_Plus does it on this client.
AutoTag.LEVEL_WORD = TOOLTIP_UNIT_LEVEL
    and strtrim((TOOLTIP_UNIT_LEVEL:gsub("%%s", "")))
    or LEVEL or "Level"

-- Some faction names carry an article the game shows but nobody says: "The
-- Tillers", "The Klaxxi". Dropped so the tag reads the way the faction is
-- actually referred to, and so it lines up with tags defined by hand.
function AutoTag.StripArticle(name)
    return (name:gsub("^The%s+", ""))
end

-- An NPC's subtitle is usually its faction plus its role, "Tillers
-- Quartermaster". The faction is already its own tag, so only the role is new
-- information here. Removed with a plain find rather than a pattern, because
-- faction names contain characters Lua patterns treat as magic - "Shado-Pan"
-- would otherwise match far more than intended.
function AutoTag.RoleFromSubtitle(subtitle, faction, factionTag)
    local text = subtitle
    -- Longest form first, so "The Tillers Quartermaster" loses the whole
    -- faction rather than being left holding a stray "The".
    for _, name in ipairs({ faction, factionTag }) do
        if name and name ~= "" then
            local at = text:find(name, 1, true)
            if at then
                text = text:sub(1, at - 1) .. text:sub(at + #name)
            end
        end
    end
    -- Trims whatever the removal left behind at either end, punctuation
    -- included, so a possessive like "Tillers' Quartermaster" does not come
    -- back as "' Quartermaster".
    text = (text:gsub("^[%s%p]+", ""))
    text = (text:gsub("[%s%p]+$", ""))
    if text == "" then return nil end
    return text
end

-- A tooltip line carrying a percentage is a live status readout, not part of
-- the unit's identity. "100% Threat" shows up while you are in combat with
-- the unit and went straight into the tag list as if it were a subtitle.
--
-- There is no localized global for that line on this client - checked, and
-- the only THREAT constants installed here are quest names - so this keys off
-- the percent sign, which survives translation where matching the English
-- word would not.
--
-- Applied to both the subtitle and the faction candidate. Which of the two
-- slots the threat line actually landed in is not distinguishable from the
-- symptom, and rejecting it in both costs nothing.
function AutoTag.IsStatusLine(text)
    return text:find("%%") ~= nil
end

-- A unit tooltip also lists the quests that unit advances, and those lines sit
-- straight after the level - the same slot the faction reads from. Targeting a
-- quest objective therefore tagged the quest name: "Quartermaster Richter"
-- came back tagged "Repair Yourself" on Retail, from a tooltip reading
-- name / Supplies and Repairs / Level 7 / Repair Yourself / 1/1 Speak With...
--
-- Checked against the player's own quest log rather than by shape, because a
-- quest name looks like any other line. Rejecting the candidate rather than
-- shifting position deliberately: the KnownFactionNames sweep below already
-- handles finding a real faction further down, so an NPC with both a quest and
-- a faction still tags the faction.
function AutoTag.IsQuestTitle(text)
    if not (text and C_QuestLog and C_QuestLog.GetNumQuestLogEntries
        and C_QuestLog.GetInfo) then
        return false
    end
    for i = 1, (C_QuestLog.GetNumQuestLogEntries() or 0) do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.title == text then
            return true
        end
    end
    return false
end

-- Reads the target's tooltip once and returns both the faction line and the
-- subtitle, since finding either needs the whole populated tooltip anyway.
function AutoTag.ScanTargetTooltip()
    if not AutoTag.scanTooltip then
        AutoTag.scanTooltip = CreateFrame("GameTooltip", "WayBookScanTooltip", UIParent,
            "GameTooltipTemplate")
    end
    AutoTag.scanTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    AutoTag.scanTooltip:ClearLines()
    AutoTag.scanTooltip:SetUnit("target")

    local lines, levelAt = {}, nil
    -- From line 2: line 1 is always the unit's own name, and skipping it
    -- stops an NPC named after its faction from tagging itself off its title.
    for i = 2, AutoTag.scanTooltip:NumLines() do
        local line = _G["WayBookScanTooltipTextLeft" .. i]
        local text = line and line:GetText()
        lines[i] = (text ~= "" and text) or nil
        if lines[i] and not levelAt and lines[i]:find(AutoTag.LEVEL_WORD, 1, true) then
            levelAt = i
        end
    end

    -- The level line is the spine of an NPC tooltip. Everything before it is
    -- name and optional subtitle; the faction, when there is one, is the line
    -- straight after it. Both probes on this client agree:
    --
    --   Gina Mudclaw / Tillers Quartermaster / Level 90 / The Tillers
    --   Kik'tik      / Flight Master         / Level 90 / The Klaxxi
    --
    -- Reading position rather than matching against the player's reputation
    -- list means a faction still tags when it is collapsed out of that list,
    -- or has never been encountered at all.
    local subtitle = (levelAt ~= 2) and lines[2] or nil
    local faction = levelAt and lines[levelAt + 1] or nil
    if subtitle and AutoTag.IsStatusLine(subtitle) then subtitle = nil end
    if faction and AutoTag.IsStatusLine(faction) then faction = nil end
    if faction and AutoTag.IsQuestTitle(faction) then faction = nil end

    -- Fall back to a reputation-list match anywhere in the tooltip if the
    -- structural read came up empty - a tooltip with no level line at all
    -- would otherwise yield nothing.
    if not faction then
        local known = AutoTag.KnownFactionNames()
        for i = 2, AutoTag.scanTooltip:NumLines() do
            if lines[i] and known[lines[i]] then
                faction = lines[i]
                break
            end
        end
    end

    return faction, subtitle
end

function AutoTag.TargetAutoTags()
    local tags = {}
    if not AutoTagEnabled() then return tags, nil end

    -- The option is called Auto-tag NPCs, and a player tooltip only looks
    -- like an NPC's by accident. Vandal / Teshuva / Level 7 Human (Player) /
    -- Rogue / Alliance puts the guild where the subtitle goes and the class
    -- where the faction goes, so a player target came back tagged with its
    -- guild name and its class. Nothing in a player tooltip describes a place
    -- worth saving, so the whole scan is skipped rather than picked apart.
    if UnitIsPlayer("target") then return tags, nil end

    if AutoTagRank() then
        for _, tagName in ipairs(AutoTag.CLASSIFICATION[UnitClassification("target") or ""] or {}) do
            tags[#tags + 1] = tagName
        end
    end

    -- One tooltip scan feeds both remaining tags, so it is skipped entirely
    -- when neither is wanted. It still runs for Profession alone, because
    -- RoleFromSubtitle needs the faction name to cut "Tillers Quartermaster"
    -- down to "Quartermaster" even when the faction itself is not being tagged.
    local factionResult
    if AutoTagFaction() or AutoTagProfession() then
        local faction, subtitle = AutoTag.ScanTargetTooltip()
        local factionTag = faction and AutoTag.StripArticle(faction)

        -- Returned beside the tags and kept out of them: it fills the
        -- waypoint's Faction field, where "Stormwind" cannot pass for a zone.
        if AutoTagFaction() and factionTag and factionTag ~= "" then
            factionResult = factionTag
        end

        if AutoTagProfession() and subtitle then
            local role = AutoTag.RoleFromSubtitle(subtitle, faction, factionTag)
            if role then tags[#tags + 1] = role end
        end
    end
    return tags, factionResult
end

-- The reputation pane is the starting list, kept in the groups it shows them
-- in. Names already saved on waypoints are added under a group of their own,
-- so a faction that has since dropped off the pane stays pickable and a saved
-- value never shows as missing.
local function FactionGroups()
    local order, groups = AutoTag.FactionTree()
    local seen = {}
    for _, name in ipairs(order) do
        for _, faction in ipairs(groups[name]) do seen[faction] = true end
    end

    local extra = {}
    for _, name in pairs(WayBookDB.factions or {}) do
        if type(name) == "string" and name ~= "" and not seen[name] then
            seen[name] = true
            extra[#extra + 1] = name
        end
    end
    if #extra > 0 then
        order[#order + 1] = K.SAVED_FACTIONS
        groups[K.SAVED_FACTIONS] = extra
    end

    local function byName(a, b)
        local la, lb = a:lower(), b:lower()
        if la ~= lb then return la < lb end
        return a < b
    end
    for _, name in ipairs(order) do table.sort(groups[name], byName) end
    return order, groups
end

local function ScrollToWaypoint(uid)
    if not (uid and frame and frame:IsShown()) then return end
    local mode = GroupMode()
    if mode == "zone" then
        SetCollapsed(ZoneName(uid[1]), nil)
    elseif mode == "tag" then
        -- Read the tags rather than assuming Untagged: a waypoint added from
        -- a target arrives already carrying its auto-tags, so it lands under
        -- those headers and never appears in Untagged at all.
        local tags = GetTags(uid)
        if #tags == 0 then
            SetCollapsed(K.UNTAGGED, nil)
        else
            for _, tagName in ipairs(tags) do SetCollapsed(tagName, nil) end
        end
    elseif mode == "faction" then
        SetCollapsed(GetFaction(uid) or K.NO_FACTION, nil)
    end
    pendingScrollUid = uid
end

-- WoW exposes no API for another unit's world position: UnitPosition only
-- answers for you and your own group, and returns nil for an NPC. So this
-- banks YOUR coordinates under the target's name, which is the same thing
-- when you are standing at the NPC.
--
-- With no target there is nothing to name the waypoint after, so the Edit
-- window opens on a draft at your position and the waypoint is created only
-- if Save is clicked. With a target, the name is already known and the
-- waypoint is saved outright.
local function AddTargetWaypoint()
    local m, x, y = PlayerPosition()
    if not (m and x and y) then
        Print("Could not work out your position here.")
        return
    end

    if not UnitExists("target") then
        -- A draft, not a waypoint: the Edit window opens on the player's
        -- position and the waypoint is only created if Save is clicked, so
        -- backing out leaves nothing in the list. The flash, the scroll and
        -- the switch back to the list happen in the window's Save, since that
        -- is the moment the row comes into being.
        PromptEdit({ title = "", mapID = m, x = x, y = y })
        return
    end

    local name = UnitName("target")
    if not name or name == "" then
        Print("Could not read the target's name.")
        return
    end

    -- Read while the target is definitely still selected, before anything
    -- else happens.
    local autoTags, autoFaction = AutoTag.TargetAutoTags()

    local uid = StoreAdd(m, x, y, name)
    if uid then
        SetFaction(uid, autoFaction)
        -- Through DefineTag so the master list picks them up with its usual
        -- case-insensitive dedup - an existing "rare" is reused rather than
        -- sitting alongside a second "Rare".
        local applied = {}
        for _, tagName in ipairs(autoTags) do
            local canonical = DefineTag(tagName)
            if canonical and not HasTag(uid, canonical) then
                ToggleTag(uid, canonical, true)
                applied[#applied + 1] = canonical
            end
        end
        -- Tagged before scrolling, so the group this lands under is the one
        -- ScrollToWaypoint opens.
        ScrollToWaypoint(uid)
        pendingFlashUid = uid
        -- See the note in the no-target branch: last, so the refresh it runs
        -- is the one that scrolls to the new row and starts its flash.
        WayBook:Refresh()
        if #applied > 0 then
            Print(("Saved %s. Tagged %s."):format(name, table.concat(applied, ", ")))
        else
            Print(("Saved %s."):format(name))
        end
    end
    return uid
end

function ClearArrow()
    if WayBookArrow and not WayBookArrow:IsEmpty() then WayBookArrow:Clear() end
    activeArrow = nil
    StartWatching()
end

local function MinimapShown()
    return not (WayBookDB and WayBookDB.minimap and WayBookDB.minimap.hide)
end

local function SetMinimapShown(show)
    local icon = LibStub and LibStub("LibDBIcon-1.0", true)
    if not (icon and WayBookDB.minimap) then return end
    WayBookDB.minimap.hide = not show
    if show then icon:Show("WayBook") else icon:Hide("WayBook") end
end

local function AutoCollapseEnabled()
    return Setting("autoCollapse", false)
end

-- The bar's own visibility tracks this setting directly, independent of
-- whether the main window happens to be open - see the Collapse bar section
-- below.
local function SetAutoCollapse(show)
    WayBookDB.autoCollapse = show and true or false
    if barFrame then
        if WayBookDB.autoCollapse then barFrame:Show() else barFrame:Hide() end
    end
    -- Turning the bar off with the list already folded away would otherwise
    -- leave nothing on screen and no way back except a slash command.
    if not WayBookDB.autoCollapse and frame and not frame:IsShown() then
        frame:Show()
    end
end

--------------------------------------------------------------------------
-- Arrive-and-clear
--
-- Watches the arrow's own target, records the visit when you reach it, and
-- clears just the arrow at the Arrive distance, leaving the waypoint in place.
-- The arrow can also clear itself on arriving, depending on "Keep waypoints on
-- arrival". Either side leaves activeArrow empty, so whichever comes second
-- finds nothing to do.
--------------------------------------------------------------------------

local leftTheArea, visitRecorded, sinceCheck = false, false, 0

local function StopWatching()
    WayBook:SetScript("OnUpdate", nil)
end

local function WatchArrow(_, elapsed)
    sinceCheck = sinceCheck + elapsed
    if sinceCheck < K.CHECK_INTERVAL then return end
    sinceCheck = 0

    if type(activeArrow) ~= "table" or not StoreIsValid(activeArrow) then
        StopWatching()
        return
    end

    -- nil means another continent or an instance, so there is nothing to judge.
    local dist = DistanceTo(activeArrow)
    if not dist then return end

    local threshold = ArriveDistance()
    if dist > math.max(threshold, K.VISIT_DISTANCE) then
        leftTheArea = true
        return
    end

    -- Two guards: don't fire if the arrow was set while we were already
    -- standing there, and don't fire while flying over.
    if not leftTheArea or UnitOnTaxi("player") then return end

    if not visitRecorded and dist <= K.VISIT_DISTANCE then
        visitRecorded = true
        local count = RecordVisit(activeArrow)
        Print(("Reached %s. Visit %d."):format(activeArrow.title or "waypoint", count or 1))
        WayBook:Refresh()
    end

    if threshold > 0 and dist <= threshold then
        ClearArrow()
        StopWatching()
    end
end

-- Runs whenever the arrow has a target, not only when arrow-clearing is on,
-- because visits are tracked independently of that setting.
function StartWatching()
    leftTheArea = false
    visitRecorded = false
    sinceCheck = 0
    if activeArrow then
        WayBook:SetScript("OnUpdate", WatchArrow)
    else
        StopWatching()
    end
end

--------------------------------------------------------------------------
-- Rows
--------------------------------------------------------------------------

-- Sized by its own slider rather than the list one: badges are meant to stay
-- smaller than the row text they sit under, so they get a separate control.
-- The typeface is captured once from GameFontNormalSmall's own file/flags so
-- badge text still matches the rest of the list.
local BadgeHeight   -- forward declaration; defined with BadgeFont below
K.BADGE_PADDING    = 4    -- horizontal padding inside a badge's background
K.BADGE_GAP        = 4    -- gap between adjacent badges
K.BADGE_ROW_GAP    = 2    -- gap between the label line and the badge line
K.BADGE_EDGE_SIZE  = 4    -- UI-Tooltip-Border's edge thickness, scaled down for a small pill
K.BADGE_INSET      = 1
local badgeFontFile, badgeFontFlags

-- WoW's own Quest Log window icon (the blue book) - confirmed by dumping
-- QuestLogFrame's texture regions in game and visually checking fileID 136797
-- with a temporary preview frame. Blizzard doesn't expose this as a named
-- atlas, only as a bare file ID, so there is no string path to reference
-- instead. Shown next to any row whose waypoint carries the "Quest" tag -
-- see IsQuestTagged. Nothing applies that tag for you; it is a plain rule
-- about one tag name that you set by hand.
K.QUEST_TAG_ICON = 136797
K.QUEST_ICON_GAP = 3   -- matches the gap row.del already keeps before row.text

-- Bullseye on the Edit window's "stamp my position" button. A plain icon path
-- rather than a file ID, so swapping it is a one-line edit if a better one
-- turns up. TEXCOORD trims the border every Interface\Icons file carries,
-- which otherwise reads as a grey frame at this size.
-- Confirmed present on this client: SetTexture resolved it to fileID 236188,
-- and SetTexture leaves a texture unset (GetTexture nil) when a file is
-- missing, so a returned id is proof the art loaded rather than a guess.
K.SETPOS_ICON    = "Interface\\Icons\\Ability_Hunter_MarkedForDeath"
K.SETPOS_TEXCOORD = { 0.08, 0.92, 0.08, 0.92 }

local function BadgeFont()
    if not badgeFontFile then
        local probe = UIParent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        badgeFontFile, _, badgeFontFlags = probe:GetFont()
        probe:Hide()
    end
    return badgeFontFile, TagFontSize(), badgeFontFlags
end

-- Pill height tracks the text, so the badge never clips its own label at the
-- top of the slider's range.
function BadgeHeight()
    return TagFontSize() + K.BADGE_VPAD
end

-- One badge = a small rounded pill sized to fit its own text, plus the text
-- itself on top. UI-Tooltip-Border's corner art is what gives it rounded
-- corners for free - no custom texture asset to ship - scaled down with a
-- thin edge and tight insets so it reads as a pill rather than a dialog.
-- Pooled per row the same way entry/header rows pool against the whole list,
-- since the number of tags per waypoint varies row to row and refresh to
-- refresh.
local function AcquireBadge(row, index)
    local badge = row.badges[index]
    if badge then return badge end

    badge = CreateFrame("Frame", nil, row, BackdropTemplateMixin and "BackdropTemplate" or nil)
    badge:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = false,
        edgeSize = K.BADGE_EDGE_SIZE,
        insets = { left = K.BADGE_INSET, right = K.BADGE_INSET, top = K.BADGE_INSET, bottom = K.BADGE_INSET },
    })
    do
        local r, g, b = HexToRGB(K.COLOR_TAG)
        badge:SetBackdropColor(r, g, b, 0.16)
        badge:SetBackdropBorderColor(r, g, b, 0.8)
    end

    badge.text = badge:CreateFontString(nil, "ARTWORK")
    badge.text:SetPoint("CENTER", badge, "CENTER", 0, 0)
    local file, size, flags = BadgeFont()
    badge.text:SetFont(file, size, flags)
    badge.text:SetTextColor(HexToRGB(K.COLOR_TAG))

    row.badges[index] = badge
    return badge
end

-- Lays out every tag as its own badge along one line under the label line,
-- left to right. Returns the height that line needs, 0 when there is nothing
-- to show, so the caller can grow the row by exactly that much and no more.
local function LayoutBadges(row, tags)
    if not (tags and #tags > 0) then
        for _, badge in ipairs(row.badges) do badge:Hide() end
        return 0
    end

    -- Lines up under the label text rather than the delete button: same
    -- left edge row.text itself uses (row.del's width, plus its own 2px
    -- inset, plus the 3px gap between the button and the text). Whoever
    -- called this must set row.questIcon's shown/hidden state and size
    -- first (see the entry-row refresh loop) - read here, not recomputed,
    -- so badges never drift out from under row.text when the icon shows.
    local x = row.del:GetWidth() + 2 + 3
    if row.questIcon:IsShown() then
        x = x + row.questIcon:GetWidth() + K.QUEST_ICON_GAP
    end
    for i, tagName in ipairs(tags) do
        local badge = AcquireBadge(row, i)
        badge.text:SetFont(BadgeFont())
        badge.text:SetText(tagName)
        local w = badge.text:GetStringWidth() + K.BADGE_PADDING * 2
        badge:SetSize(w, BadgeHeight())
        badge:ClearAllPoints()
        badge:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", x, -K.BADGE_ROW_GAP)
        badge:Show()
        x = x + w + K.BADGE_GAP
    end
    for i = #tags + 1, #row.badges do
        row.badges[i]:Hide()
    end

    return K.BADGE_ROW_GAP + BadgeHeight()
end

-- Row selection. Keyed by the waypoint's id rather than by row: rows are
-- recycled as the list scrolls and re-sorts, so a row is not the same thing
-- from one refresh to the next, while the id is. Nothing clears it when the
-- list rebuilds, so it survives a refresh, a re-sort and a search; a waypoint
-- hidden by a search stays selected and shows that way when it comes back.
--
-- One table instead of several locals, since the chunk is close to Lua's limit
-- of 200. ids is the set, anchor is the id the last plain click landed on and
-- the start of the next shift-click's range.
local selection = { ids = {}, anchor = nil }

-- Repaints every visible row from the set. Cheap enough to call on every click
-- and from the refresh loop, which is where recycled rows pick up the right
-- state for whatever waypoint they now hold.
function selection.Paint()
    for _, row in ipairs(entryRows) do
        local uid = row.entry and row.entry.uid
        if uid and selection.ids[uid.id] then
            row.selected:Show()
        else
            row.selected:Hide()
        end
    end
    -- Whatever depends on there being a selection (the Save List button)
    -- follows along. Every change to the set ends in a Paint, so this one call
    -- covers click, shift-click and clear.
    if selection.OnChange then selection.OnChange() end
end

function selection.Clear()
    selection.ids = {}
    selection.anchor = nil
    selection.Paint()
end

-- A plain click selects just this row. Shift extends from the anchor to this
-- row in the order the list is currently showing, which is the order in
-- display: headers are skipped, and a waypoint listed under several tag
-- headers appears several times, so the anchor copy nearest the clicked line
-- is the one used. An anchor that is not on screen (filtered out by a search,
-- or inside a folded group) leaves nothing to extend from, so that click falls
-- back to a plain one.
function selection.Click(row)
    local uid = row.entry and row.entry.uid
    if not uid then return end

    if IsShiftKeyDown() and selection.anchor and row.displayIndex then
        local from
        for i, line in ipairs(display) do
            if line.kind == "entry" and line.entry.uid.id == selection.anchor
                and (not from or math.abs(i - row.displayIndex) < math.abs(from - row.displayIndex)) then
                from = i
            end
        end
        if from then
            local lo, hi = math.min(from, row.displayIndex), math.max(from, row.displayIndex)
            selection.ids = {}
            for i = lo, hi do
                local line = display[i]
                if line.kind == "entry" then selection.ids[line.entry.uid.id] = true end
            end
            selection.Paint()
            return
        end
    end

    selection.ids = { [uid.id] = true }
    selection.anchor = uid.id
    selection.Paint()
end

-- New-waypoint flash. A waypoint you just saved can land anywhere in the list
-- depending on the sort, the grouping and whatever is in the search box, so
-- the row blinks a few times to say "here".
--
-- A new waypoint gets the gold flash, once per waypoint, ever: pendingFlashUid
-- is set at creation and cleared by the refresh that starts the sequence, and
-- nothing re-arms it. Setting the arrow reuses the same sequence in blue, so
-- the colour is a parameter of each flash rather than fixed on the row. This
-- block sits ahead of the row construction because the row's double-click
-- handler starts it.
K.FLASH_COLOR    = { 1, 0.92, 0.55 }
K.FLASH_ALPHA    = 0.4
K.FLASH_COUNT    = 3
K.FLASH_INTERVAL = 0.25   -- on for one, off for the next: a flash every 0.5s
-- A second flash for setting the arrow. Sky blue sits well away from the pale
-- gold on the dark row background, so the two never read as the same event.
K.FLASH_ARROW_COLOR = { 0.3, 0.62, 1 }

local flashUid, flashTicker

local function HideAllFlashes()
    for _, row in ipairs(entryRows) do
        if row.flash then row.flash:Hide() end
    end
end

local function StopFlash()
    if flashTicker then
        flashTicker:Cancel()
        flashTicker = nil
    end
    flashUid = nil
    HideAllFlashes()
end

local function StartFlash(uid, color)
    StopFlash()
    if not uid then return end
    flashUid = uid
    color = color or K.FLASH_COLOR

    local tick = 0
    flashTicker = C_Timer.NewTicker(K.FLASH_INTERVAL, function()
        tick = tick + 1
        HideAllFlashes()

        if tick % 2 == 1 then
            -- The owning row is looked up fresh on every tick rather than
            -- captured once. Rows are recycled, and a rebuild can land in the
            -- middle of the sequence - the distance ticker alone fires one a
            -- second - which would otherwise leave the flash on some unrelated
            -- waypoint that inherited the frame.
            for _, row in ipairs(entryRows) do
                if row:IsShown() and row.entry and row.entry.uid == flashUid then
                    Tint(row.flash, color[1], color[2], color[3], K.FLASH_ALPHA)
                    row.flash:Show()
                end
            end
        end

        if tick >= K.FLASH_COUNT * 2 then StopFlash() end
    end, K.FLASH_COUNT * 2)
end

local function AcquireEntryRow(index)
    local row = entryRows[index]
    if row then return row end

    row = CreateFrame("Button", nil, content)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    -- A row can be taller than one text line once tag badges are showing
    -- underneath, but the label line itself - the delete button, the text,
    -- the distance reading - should never drift from the top of it. label
    -- is a fixed-height (RowHeight()) slice pinned to the row's own top, so
    -- everything anchored against label instead of row keeps behaving
    -- exactly like a single-height row regardless of how tall row grows.
    row.label = CreateFrame("Frame", nil, row)
    row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.label:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
    row.badges = {}

    -- Delete affordance. A child button, so its clicks never reach the row.
    row.del = CreateFrame("Button", nil, row)
    row.del:SetPoint("LEFT", row.label, "LEFT", 2, 0)
    row.del.text = row.del:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    row.del.text:SetPoint("CENTER", row.del, "CENTER", 0, 0)
    row.del.text:SetText("|cffff5555-|r")
    StyleFont(row.del.text, "GameFontNormalSmall")

    -- Quest-tag icon. Sized and positioned fresh every refresh (see below),
    -- since whether it shows at all varies row to row - starts hidden here
    -- just to have a real object for LayoutBadges to query before the first
    -- refresh ever sets it one way or the other.
    row.questIcon = row:CreateTexture(nil, "ARTWORK")
    row.questIcon:SetTexture(K.QUEST_TAG_ICON)
    row.questIcon:Hide()

    -- Right-justified against the row's own right edge, so every reading in the
    -- column ends on the same pixel however wide the number is. No width is set:
    -- the string sizes to its text, and row.text then anchors to whatever left
    -- edge that leaves, which keeps the two from overlapping at any font size.
    row.dist = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    row.dist:SetPoint("RIGHT", row.label, "RIGHT", -4, 0)
    row.dist:SetJustifyH("RIGHT")
    row.dist:SetWordWrap(false)
    StyleFont(row.dist, "GameFontNormalSmall")

    row.text = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    row.text:SetPoint("RIGHT", row.label, "RIGHT", -4, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    StyleFont(row.text, "GameFontNormalSmall")

    row.highlight = row:CreateTexture(nil, "BACKGROUND")
    row.highlight:SetAllPoints()
    Tint(row.highlight, 1, 1, 1, 0.12)
    row.highlight:Hide()

    -- Selection. BACKGROUND like the hover highlight but a sublevel above it,
    -- so a selected row under the pointer shows both, and still below the
    -- flash on BORDER and the text on ARTWORK. Violet, which neither the white
    -- hover nor the gold and blue flashes use.
    row.selected = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    row.selected:SetAllPoints()
    Tint(row.selected, 0.6, 0.4, 1, 0.3)
    row.selected:Hide()

    -- The flash, gold for a new waypoint or blue for the arrow (StartFlash
    -- tints it per flash; this is only the starting colour). On BORDER rather than BACKGROUND so it reads
    -- over the hover highlight when both happen at once, and still sits under
    -- ARTWORK, where the row's own text lives. Tag badges are child frames, so
    -- they draw above every layer here regardless.
    row.flash = row:CreateTexture(nil, "BORDER")
    row.flash:SetAllPoints()
    Tint(row.flash, K.FLASH_COLOR[1], K.FLASH_COLOR[2], K.FLASH_COLOR[3], K.FLASH_ALPHA)
    row.flash:Hide()

    row:SetScript("OnEnter", function(self)
        self.highlight:Show()
        if not self.entry then return end
        local e = self.entry
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(e.title, 0.25, 1, 0.25)
        if e.tags and #e.tags > 0 then
            GameTooltip:AddLine(table.concat(e.tags, ", "), HexToRGB(K.COLOR_TAG))
        end
        if e.faction then
            GameTooltip:AddLine(e.faction, HexToRGB(K.COLOR_FACTION:sub(5)))
        end
        GameTooltip:AddLine(e.zone, 0.8, 0.8, 0.8)
        GameTooltip:AddLine(("%.1f, %.1f"):format(e.x, e.y), 1, 1, 1)
        -- Read live rather than off the cached entry, so a hover always shows
        -- the current figure even between ticks.
        local dist = DistanceTo(e.uid)
        if dist then
            GameTooltip:AddLine(("%d yards away"):format(math.floor(dist + 0.5)), 0.7, 0.7, 0.7)
        else
            GameTooltip:AddLine("Not on this continent", 0.7, 0.7, 0.7)
        end
        local count, last = GetVisits(e.uid)
        if count > 0 then
            GameTooltip:AddLine(("Visited %d time%s, last %s")
                :format(count, count == 1 and "" or "s", AgoText(last)), 0.6, 0.8, 1)
        end
        local note = GetNote(e.uid)
        if note then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(note, 1, 0.82, 0, true)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Double-click to set the arrow", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("Click to select, Shift-click to select a range", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("Right-click to edit or share it", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("The red minus deletes it", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)

    row:SetScript("OnLeave", function(self)
        self.highlight:Hide()
        GameTooltip:Hide()
    end)

    row:SetScript("OnClick", function(self, button)
        if not self.entry then return end
        if button == "RightButton" then
            PromptEdit(self.entry)
        else
            selection.Click(self)
        end
    end)

    -- Fires alongside OnClick, after the first click of the pair has already
    -- selected the row. That ordering is wanted: the row is selected and the
    -- arrow is set. The client's own double-click detection does the timing.
    -- Feedback only follows a successful set, so a waypoint the arrow cannot
    -- reach stays silent beyond ActivateWaypoint's own message.
    row:SetScript("OnDoubleClick", function(self, button)
        if button ~= "LeftButton" or not self.entry then return end
        if not ActivateWaypoint(self.entry) then return end
        if ArrowFlash() then
            StartFlash(self.entry.uid, K.FLASH_ARROW_COLOR)
        end
        -- A soft chime rather than the UI click every checkbox in the game
        -- already makes, which is too thin to register as "the arrow moved".
        -- Present on all three clients; both the table and the field are
        -- checked anyway, so one that lacks it gets silence, not an error.
        if ArrowSound() and SOUNDKIT and SOUNDKIT.UI_ETHEREAL_WINDOW_OPEN then
            PlaySound(SOUNDKIT.UI_ETHEREAL_WINDOW_OPEN)
        end
    end)

    -- Keep the row highlight up while the pointer is on the child button, so
    -- it stays obvious which line the minus belongs to.
    row.del:SetScript("OnEnter", function(self)
        local parent = self:GetParent()
        parent.highlight:Show()
        if not parent.entry then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Delete waypoint")
        GameTooltip:AddLine(parent.entry.title, 1, 1, 1)
        -- Read live rather than cached, so toggling the option in Options
        -- shows up on the very next hover without a reload.
        if ConfirmDeletions() then
            GameTooltip:AddLine("You will be asked to confirm.", 0.6, 0.6, 0.6)
        else
            GameTooltip:AddLine("Deletes immediately. Confirmations are off.",
                1, 0.5, 0.5)
        end
        GameTooltip:Show()
    end)
    row.del:SetScript("OnLeave", function(self)
        self:GetParent().highlight:Hide()
        GameTooltip:Hide()
    end)
    row.del:SetScript("OnClick", function(self)
        local parent = self:GetParent()
        if parent.entry then PromptDelete(parent.entry) end
    end)

    entryRows[index] = row
    return row
end

local function AcquireHeaderRow(index)
    local row = headerRows[index]
    if row then return row end

    row = CreateFrame("Button", nil, content)
    row:RegisterForClicks("LeftButtonUp")

    -- Banded background, tinted per group to match the header text color.
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()

    row.toggle = CreateFrame("Button", nil, row)
    row.toggle:SetSize(14, 14)
    row.toggle:SetPoint("LEFT", row, "LEFT", 2, 0)
    row.toggle.text = row.toggle:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    row.toggle.text:SetPoint("CENTER", row.toggle, "CENTER", 0, 0)
    StyleFont(row.toggle.text, "GameFontNormalSmall")

    row.text = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    row.text:SetPoint("LEFT", row.toggle, "RIGHT", 4, 0)
    row.text:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    StyleFont(row.text, "GameFontNormalSmall")

    local function Flip(self)
        local owner = self.owner or self
        if not owner.groupKey then return end
        SetCollapsed(owner.groupKey, not Collapsed(owner.groupKey))
        WayBook:Refresh()
    end

    row.toggle.owner = row
    row.toggle:SetScript("OnClick", Flip)
    row:SetScript("OnClick", Flip)

    headerRows[index] = row
    return row
end

-- Distances go stale the moment you move, so the list re-reads them on a timer
-- while it is open. Only while something on screen actually depends on them:
-- with the column off and the sort on anything else, nothing here runs.
local distanceTicker

local function UpdateDistanceTicker()
    local wanted = frame and frame:IsShown()
        and (ShowDistance() or SortMode() == "distance")

    if wanted and not distanceTicker then
        distanceTicker = C_Timer.NewTicker(K.DISTANCE_INTERVAL, function()
            WayBook:Refresh()
        end)
    elseif not wanted and distanceTicker then
        distanceTicker:Cancel()
        distanceTicker = nil
    end
end

function WayBook:Refresh()
    UpdateDistanceTicker()
    if not frame or not frame:IsShown() then return end

    BuildDisplay()

    local rh = RowHeight()
    local grouped = GroupMode() ~= "none"
    local indent = grouped and K.ZONE_INDENT or 0
    local usedEntry, usedHeader = 0, 0
    -- Deliberate: redundant while grouped by tag, since a multi-tagged
    -- waypoint already shows up once under each of its tags' headers (see
    -- BuildTagDisplay) - repeating the same tags as badges under every one
    -- of those occurrences just echoes what the headers already say.
    local showTags = ShowTags() and not GroupByTag()
    -- Header rows are always exactly rh tall; entry rows grow by the badge
    -- line's height when they are showing tags, so positions accumulate
    -- rather than stepping by a single constant.
    local y = 0
    local scrollTargetY

    for displayIndex, line in ipairs(display) do
        if line.kind == "header" then
            usedHeader = usedHeader + 1
            local row = AcquireHeaderRow(usedHeader)
            row.groupKey = line.groupKey
            row:SetHeight(rh)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
            row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
            local r, g, b = HexToRGB(line.color)
            Tint(row.bg, r, g, b, K.ZONE_BAND_ALPHA)
            -- The glyph has to agree with what is actually drawn, and a search
            -- forces every group open regardless of its saved state.
            local folded = Collapsed(line.groupKey) and not Searching()
            row.toggle.text:SetText(folded and "+" or "-")
            row.text:SetText(("|cff%s%s|r |cff999999(%d)|r")
                :format(line.color, line.groupKey, line.count))
            row:Show()
            y = y - rh
        else
            usedEntry = usedEntry + 1
            local row = AcquireEntryRow(usedEntry)
            local entry = line.entry

            -- The minus (and the quest icon, sized to match it) track the row
            -- height so neither overflows a short row.
            local btn = math.min(14, rh - 1)
            row.del:SetSize(btn, btn)

            local isQuest = IsQuestTagged(entry.tags)
            row.questIcon:SetSize(btn, btn)
            row.questIcon:ClearAllPoints()
            row.questIcon:SetPoint("LEFT", row.del, "RIGHT", K.QUEST_ICON_GAP, 0)
            if isQuest then row.questIcon:Show() else row.questIcon:Hide() end

            -- LayoutBadges reads row.questIcon's shown/hidden state and size
            -- to line badges up under row.text, so it has to run after the
            -- icon is set up above, not before.
            local tags = showTags and entry.tags or nil
            local badgeHeight = LayoutBadges(row, tags)

            row.label:SetHeight(rh)
            row:SetHeight(rh + badgeHeight)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", indent, y)
            row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
            -- y is this row's own top edge, so -y is its distance below the
            -- top of the scroll child - which is exactly the scroll offset
            -- that brings it to the top of the visible area. Captured here
            -- rather than computed afterwards because rows vary in height,
            -- so there is no index-times-row-height shortcut to fall back on.
            if pendingScrollUid and entry.uid == pendingScrollUid then
                scrollTargetY = -y
            end
            row.entry = entry
            row.displayIndex = displayIndex
            row.text:ClearAllPoints()
            if isQuest then
                row.text:SetPoint("LEFT", row.questIcon, "RIGHT", K.QUEST_ICON_GAP, 0)
            else
                row.text:SetPoint("LEFT", row.del, "RIGHT", 3, 0)
            end
            if ShowDistance() then
                row.dist:SetText(DistanceText(entry.distance))
                row.dist:Show()
                row.text:SetPoint("RIGHT", row.dist, "LEFT", -6, 0)
            else
                row.dist:Hide()
                row.text:SetPoint("RIGHT", row.label, "RIGHT", -4, 0)
            end
            row.text:SetText(RowText(entry))
            row:Show()
            y = y - (rh + badgeHeight)
        end
    end

    for i = usedEntry + 1, #entryRows do
        entryRows[i].entry = nil
        LayoutBadges(entryRows[i], nil)
        entryRows[i]:Hide()
    end
    for i = usedHeader + 1, #headerRows do
        headerRows[i].groupKey = nil
        headerRows[i]:Hide()
    end

    content:SetHeight(math.max(-y, 1))
    selection.Paint()

    -- Consumed on the next refresh whether or not a row was actually found:
    -- a waypoint the search box currently filters out has no row to scroll
    -- to, and leaving the request pending would fire it at some unrelated
    -- later refresh instead.
    if pendingScrollUid then
        if scrollTargetY then
            -- The scroll range is derived from the child's size, which only
            -- just changed on the line above - without this the clamp below
            -- reads the previous rebuild's maximum.
            scrollFrame:UpdateScrollChildRect()
            local maxScroll = math.max(0, content:GetHeight() - scrollFrame:GetHeight())
            scrollFrame:SetVerticalScroll(math.min(scrollTargetY, maxScroll))
        end
        pendingScrollUid = nil
    end

    -- Started from here rather than from the add itself, so the sequence only
    -- begins once a refresh has actually laid the row out. With the window
    -- closed this waits, and the flash plays when it next opens.
    if pendingFlashUid then
        StartFlash(pendingFlashUid)
        pendingFlashUid = nil
    end

    if entryTotal == 0 then
        countText:SetText("|cff999999No waypoints saved. Press Add Waypoint to save one here.|r")
    elseif Searching() then
        if #entries == 0 then
            countText:SetText(("|cffff8080Nothing matches \"%s\".|r"):format(searchQuery))
        else
            countText:SetText(("|cff999999%d of %d waypoints match \"%s\"|r")
                :format(#entries, entryTotal, searchQuery))
        end
    else
        countText:SetText(("|cff999999%d waypoint%s|r")
            :format(#entries, #entries == 1 and "" or "s"))
    end
end

-- Several store changes can fire in a burst; coalesce them into one refresh.
function QueueRefresh()
    if refreshPending then return end
    refreshPending = true
    C_Timer.After(0, function()
        refreshPending = false
        WayBook:Refresh()
    end)
end

--------------------------------------------------------------------------
-- Options window
--------------------------------------------------------------------------

local function MakeCheck(parent, name, label, x, y, getter, setter)
    local cb = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    local text = cb.Text or cb.text or _G[name .. "Text"]
    if text then
        text:SetText(label)
        GrowOnce(text)
    end
    cb:SetScript("OnClick", function(self)
        setter(self:GetChecked() and true or false)
        -- Group-by lives in two places since 1.26.8 (Options and the main
        -- window's own row), so every click has to re-sync both sets, not
        -- just the panel it was made in.
        RefreshOptions()
        RefreshMainControls()
        WayBook:Refresh()
    end)
    cb.Sync = function() cb:SetChecked(getter() and true or false) end
    return cb
end

local function MakeSlider(parent, name, label, x, y, minV, maxV, step, getter, setter)
    local s = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
    s:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    s:SetWidth(250)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end

    local title = _G[name .. "Text"]
    local low   = _G[name .. "Low"]
    local high  = _G[name .. "High"]
    if low  then low:SetText(tostring(minV)) end
    if high then high:SetText(tostring(maxV)) end
    GrowOnce(title)
    GrowOnce(low)
    GrowOnce(high)

    s.Sync = function()
        local v = getter()
        s.settingValue = true
        s:SetValue(v)
        s.settingValue = false
        if title then title:SetText(("%s: %g"):format(label, v)) end
    end

    s:SetScript("OnValueChanged", function(self, value)
        value = math.floor(value + 0.5)
        if title then title:SetText(("%s: %g"):format(label, value)) end
        if self.settingValue then return end
        setter(value)
    end)

    -- Synced here as well as from RefreshOptions. The title text and the thumb
    -- position are both written by Sync, so a slider that had never been synced
    -- drew as a bare track with no label and no handle until it was clicked.
    s.Sync()

    return s
end

-- A bright, distinctly-colored label, so the four section
-- headings (General / Group by: / Show in the list: / Sort by:) read as
-- structure rather than blending into the checkbox labels below them, which
-- keep the template's own default yellow. No background band - removed on
-- request; color alone carries the distinction now.
K.SECTION_HEADING_COLOR = { 0.65, 0.85, 1 }

local function MakeSectionHeading(parent, x, y, text)
    local heading = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    heading:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    heading:SetText(text)
    GrowOnce(heading)
    heading:SetTextColor(K.SECTION_HEADING_COLOR[1], K.SECTION_HEADING_COLOR[2], K.SECTION_HEADING_COLOR[3])
    return heading
end

-- Grouping already prints the zone on every header, so the Zone column would
-- just repeat it on each row underneath. Turning grouping on stashes the
-- column's current state and switches it off; turning grouping off hands it
-- back exactly as it was.
local function SyncZoneColumn(grouping)
    if grouping then
        if WayBookDB.zoneColumnPreGroup == nil then
            WayBookDB.zoneColumnPreGroup = ShowZone() and true or false
        end
        WayBookDB.showZone = false
    elseif WayBookDB.zoneColumnPreGroup ~= nil then
        WayBookDB.showZone = WayBookDB.zoneColumnPreGroup
        WayBookDB.zoneColumnPreGroup = nil
    end
end

-- Same stash-and-restore for the Tags badges while grouping by tag.
--
-- This used to be deliberately absent, on the reasoning that a multi-tagged
-- waypoint's other tags were still new information when only its first one
-- named the header. That stopped being true in 1.22.1, when grouping by tag
-- became genuinely many-to-many: a waypoint now appears under a header for
-- every tag it owns, so the badges repeat what the headers already say from
-- every angle. Refresh has suppressed them since then; this makes the
-- checkbox itself reflect that instead of sitting there ticked and ignored.
local function SyncTagColumn(grouping)
    if grouping then
        if WayBookDB.tagColumnPreGroup == nil then
            WayBookDB.tagColumnPreGroup = ShowTags() and true or false
        end
        WayBookDB.showTags = false
    elseif WayBookDB.tagColumnPreGroup ~= nil then
        WayBookDB.showTags = WayBookDB.tagColumnPreGroup
        WayBookDB.tagColumnPreGroup = nil
    end
end

-- Every header names the faction, so the Faction column would only repeat it.
local function SyncFactionColumn(grouping)
    if grouping then
        if WayBookDB.factionColumnPreGroup == nil then
            WayBookDB.factionColumnPreGroup = ShowFaction() and true or false
        end
        WayBookDB.showFaction = false
    elseif WayBookDB.factionColumnPreGroup ~= nil then
        WayBookDB.showFaction = WayBookDB.factionColumnPreGroup
        WayBookDB.factionColumnPreGroup = nil
    end
end

local function SetGroupMode(mode)
    WayBookDB.groupBy = mode
    SyncZoneColumn(mode == "zone")
    SyncTagColumn(mode == "tag")
    SyncFactionColumn(mode == "faction")
end

-- At least one column has to stay visible or every row renders blank. Tags
-- are not part of this check: they are a badge toggle, not one of the
-- mutually-exclusive text columns.
local function SetColumn(key, value)
    WayBookDB[key] = value
    if not (ShowLabel() or ShowZone() or ShowCoords() or ShowVisits() or ShowDistance() or ShowFaction()) then
        WayBookDB.showLabel = true
        Print("At least one column has to stay on, so Label was switched back on.")
    end
end

--------------------------------------------------------------------------
-- Export window
--------------------------------------------------------------------------

local function BuildExportUI()
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil

    exportFrame = CreateFrame("Frame", "WayBookExportFrame", UIParent, template)
    exportFrame:SetSize(560, 470)
    exportFrame:SetBackdrop({
        bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    AddOpaqueBackground(exportFrame)
    exportFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    exportFrame:SetMovable(true)
    exportFrame:EnableMouse(true)
    exportFrame:RegisterForDrag("LeftButton")
    exportFrame:SetScript("OnDragStart", exportFrame.StartMoving)
    exportFrame:SetScript("OnDragStop", exportFrame.StopMovingOrSizing)
    exportFrame:SetClampedToScreen(true)
    -- Strictly above the main window's own "DIALOG" strata, not just equal
    -- to it, since the window stays open behind this and same-strata ties do not
    -- reliably favour whichever frame opened last. That was the whole bug: an
    -- opaque backdrop still loses to a same-strata frame that wins the tie.
    exportFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    exportFrame:SetToplevel(true)
    exportFrame:Hide()

    tinsert(UISpecialFrames, "WayBookExportFrame")

    local title = exportFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOP", exportFrame, "TOP", 0, -16)
    title:SetText("WayBook Export")
    GrowOnce(title)

    local close = CreateFrame("Button", nil, exportFrame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", exportFrame, "TOPRIGHT", -6, -6)

    -- The stock multi-line, scrollable text box. Confirmed present on this
    -- client via BagBrother, which uses it the same way: a plain EditBox
    -- inside a ScrollFrame does not wrap or scroll on its own.
    local scroll = CreateFrame("ScrollFrame", "WayBookExportScroll", exportFrame,
        "InputScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", exportFrame, "TOPLEFT", 20, -40)
    scroll:SetPoint("BOTTOMRIGHT", exportFrame, "BOTTOMRIGHT", -32, 20)
    -- No character limit on a read-back-never text dump, so the counter would
    -- have nothing meaningful to show. Set before OnLoad: that is what reads
    -- this flag, same as BagBrother's config editor does with this template.
    scroll.hideCharCount = true
    InputScrollFrame_OnLoad(scroll)

    local box = scroll.EditBox
    box:SetFontObject(ChatFontNormal)
    GrowOnce(box)
    box:SetScript("OnEscapePressed", function() exportFrame:Hide() end)
    -- Editable rather than read-only: a read-only EditBox on this client also
    -- refuses Ctrl+A/Ctrl+C, and nothing here ever reads the text back, so an
    -- accidental keystroke costs nothing.
    box:SetScript("OnEditFocusLost", function(self) self:HighlightText() end)

    exportFrame.scroll = scroll
    exportFrame.box = box

    exportFrame:SetScript("OnShow", function(self)
        self:Raise()
        box:SetText(BuildExportText())
        box:SetCursorPosition(0)
        box:HighlightText()
        box:SetFocus()
    end)
end

local function ToggleExport()
    if not exportFrame then return end
    if exportFrame:IsShown() then exportFrame:Hide() else exportFrame:Show() end
end

--------------------------------------------------------------------------
-- Waypoint lists
--
-- A list is a named bundle of waypoint ids that can be handed to another
-- WayBook user as plain text. Saved in WayBookDB.lists[name] as
-- { name, comment, created, ids, imported }. It holds ids, never copies, so a
-- waypoint deleted from the book just stops appearing in the lists that named
-- it; nothing tries to keep the two in step. An imported list holds the ids
-- the import created and is flagged, which is what lets "delete list and its
-- waypoints" undo an import in one action without ever touching a waypoint
-- the receiver already had.
--
-- The text format is WayBook's own and is meant to be read and hand-edited.
-- Map ids are numeric rather than zone names, so a list survives a different
-- client language:
--
--   WAYBOOK 1
--   list: Klaxxi dailies
--   comment: Everything for the Klaxxi grind
--   --
--   map: 376
--   pos: 52.8 31.6
--   title: Rik'kal the Dissector
--   tags: Rare, Klaxxi
--   note: Spawns near the pools
--   --
--   map: 376
--   pos: 60.1 44.2
--   title: Hisek the Swarmkeeper
--
-- Each field is "key: value" split at the FIRST colon, so a colon inside a
-- title or note is safe. A note's line breaks travel as a literal backslash-n.
-- Lists never go over chat: 255 characters is no use for this and it would
-- flood the channel.
--
-- Everything lives on one table because the chunk is at Lua's 200-local limit.
--------------------------------------------------------------------------

local Lists = {}
Lists.FORMAT = "WAYBOOK 1"

function Lists.Trim(s)
    return (s or ""):match("^%s*(.-)%s*$")
end

-- The saved lists, keyed by name.
function Lists.All()
    if not WayBookDB then return {} end
    WayBookDB.lists = WayBookDB.lists or {}
    return WayBookDB.lists
end

-- Every waypoint in the book by id, so a list's ids resolve in one pass.
function Lists.Index()
    local byId = {}
    for _, group in pairs(StoreAll()) do
        for id, wp in pairs(group) do byId[id] = wp end
    end
    return byId
end

-- The records a list currently resolves to, in the list's own order. Ids that
-- no longer exist in the book are dropped here, which is the whole of how
-- deleting a waypoint is handled. Plain tables rather than store records, so
-- Render and Parse share one shape and need nothing from the store.
function Lists.Records(list)
    local byId, out = Lists.Index(), {}
    for _, id in ipairs(list.ids or {}) do
        local wp = byId[id]
        if wp then
            out[#out + 1] = {
                map = wp[1], x = wp[2], y = wp[3],
                title = wp.title or "Waypoint",
                note = GetNote(wp), tags = GetTags(wp),
            }
        end
    end
    return out
end

-- records: { map, x, y (fractions 0-1), title, note, tags }. The coordinates
-- are written as percentages to one decimal, which is also the precision the
-- importer compares positions at.
function Lists.Render(name, comment, records)
    -- A field is one line, so any line break in a name or title becomes a space.
    local function flat(s) return (tostring(s or ""):gsub("[\r\n]+", " ")) end

    local out = { Lists.FORMAT, "list: " .. flat(name) }
    if comment and comment ~= "" then out[#out + 1] = "comment: " .. flat(comment) end

    for _, r in ipairs(records) do
        out[#out + 1] = "--"
        out[#out + 1] = ("map: %d"):format(r.map)
        out[#out + 1] = ("pos: %.1f %.1f"):format(r.x * 100, r.y * 100)
        out[#out + 1] = "title: " .. flat(r.title)
        if r.tags and #r.tags > 0 then
            -- Tags are comma separated, so a comma inside one cannot survive.
            local names = {}
            for i, t in ipairs(r.tags) do names[i] = (flat(t):gsub(",", " ")) end
            out[#out + 1] = "tags: " .. table.concat(names, ", ")
        end
        if r.note and r.note ~= "" then
            local note = r.note:gsub("\r\n", "\n"):gsub("\r", "\n"):gsub("\n", "\\n")
            out[#out + 1] = "note: " .. note
        end
    end
    return table.concat(out, "\n")
end

-- Returns { name, comment, records, bad } or nil plus a one-sentence reason.
-- Forgiving where people hand-edit: blank lines anywhere, trailing spaces, no
-- comment line, a comma between the two coordinates. A block missing map, pos
-- or title, or with a map or position that makes no sense, is counted in bad
-- and skipped rather than failing the whole list.
function Lists.Parse(text)
    local blocks, cur, seenHeader = {}, {}, false
    for line in ((text or ""):gsub("\r", "") .. "\n"):gmatch("(.-)\n") do
        line = Lists.Trim(line)
        if not seenHeader then
            if line ~= "" then
                if line ~= Lists.FORMAT then return nil, "That text is not a WayBook list." end
                seenHeader = true
            end
        elseif line == "--" then
            blocks[#blocks + 1] = cur
            cur = {}
        elseif line ~= "" then
            local k, v = line:match("^([^:]+):%s*(.*)$")
            if k then cur[Lists.Trim(k):lower()] = v end
        end
    end
    if not seenHeader then return nil, "That text is not a WayBook list." end
    blocks[#blocks + 1] = cur

    -- The first block is the header; the rest are waypoints.
    local head = table.remove(blocks, 1)
    local parsed = {
        name = Lists.Trim(head.list),
        comment = Lists.Trim(head.comment),
        records = {}, bad = 0,
    }
    if parsed.name == "" then parsed.name = "Imported list" end

    for _, f in ipairs(blocks) do
        if next(f) then   -- a block with no fields at all is just stray separators
            local map = tonumber(f.map)
            local a, b = (f.pos or ""):match("^(-?[%d%.]+)%s*[,%s]%s*(-?[%d%.]+)$")
            local x, y = tonumber(a), tonumber(b)
            local title = Lists.Trim(f.title)
            if map and map > 0 and map == math.floor(map) and title ~= ""
                and x and y and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
                local tags = {}
                for t in (f.tags or ""):gmatch("[^,]+") do
                    t = Lists.Trim(t)
                    if t ~= "" then tags[#tags + 1] = t end
                end
                local note = Lists.Trim((f.note or ""):gsub("\\n", "\n"))
                parsed.records[#parsed.records + 1] = {
                    map = map, x = x / 100, y = y / 100, title = title,
                    tags = tags, note = note ~= "" and note or nil,
                }
            else
                parsed.bad = parsed.bad + 1
            end
        end
    end

    if #parsed.records == 0 then
        if parsed.bad > 0 then
            return nil, ("No valid waypoints in that text; %d block%s could not be read.")
                :format(parsed.bad, parsed.bad == 1 and "" or "s")
        end
        return nil, "That list has no waypoints in it."
    end
    return parsed
end

-- Brings a list in from text. A position the book already holds, at the one
-- decimal the format carries, is skipped: the receiver already knows that
-- spot, and overwriting a note they wrote is the outcome to avoid. Only
-- position counts, so the same name at other coordinates is a new waypoint.
-- The list records only the ids created here, so removing it can never take
-- out a waypoint that was already theirs.
function Lists.Import(text)
    local parsed, err = Lists.Parse(text)
    if not parsed then Print(err) return end

    local function key(map, x, y) return ("%d:%.1f:%.1f"):format(map, x * 100, y * 100) end
    local seen = {}
    for _, group in pairs(StoreAll()) do
        for _, wp in pairs(group) do seen[key(wp[1], wp[2], wp[3])] = true end
    end

    local ids, skipped = {}, 0
    for _, r in ipairs(parsed.records) do
        local k = key(r.map, r.x, r.y)
        if seen[k] then
            skipped = skipped + 1
        else
            seen[k] = true   -- two blocks at one spot in the text count once too
            local wp = StoreAdd(r.map, r.x, r.y, r.title)
            if r.note then SetNote(wp, r.note) end
            local tags, have = {}, {}
            for _, t in ipairs(r.tags) do
                local name = DefineTag(t)
                if name and not have[name:lower()] then
                    have[name:lower()] = true
                    tags[#tags + 1] = name
                end
            end
            if #tags > 0 then SetTags(wp, tags) end
            ids[#ids + 1] = wp.id
        end
    end
    PruneUnusedTagDefinitions()

    local all, name, n = Lists.All(), parsed.name, 1
    while all[name] do
        n = n + 1
        name = ("%s %d"):format(parsed.name, n)
    end
    if #ids > 0 then
        all[name] = { name = name, comment = parsed.comment, created = time(), ids = ids, imported = true }
    end

    local msg = ("Imported %d waypoint%s"):format(#ids, #ids == 1 and "" or "s")
    if #ids > 0 then msg = msg .. (" as the list \"%s\""):format(name) end
    if skipped > 0 then msg = msg .. (", skipped %d already in your book"):format(skipped) end
    if parsed.bad > 0 then
        msg = msg .. (", %d block%s could not be read"):format(parsed.bad, parsed.bad == 1 and "" or "s")
    end
    Print(msg .. ".")

    Lists.Refresh()
    if #ids > 0 then Lists.Select(name) end
end

-- Saves the current selection. Ids go in creation order, which for a quest
-- chain entered as it was played is the order it was played in.
function Lists.Save(name, comment)
    local byId, ids = Lists.Index(), {}
    for id in pairs(selection.ids) do
        if byId[id] then ids[#ids + 1] = id end
    end
    if #ids == 0 then
        Print("None of the selected waypoints are in the book any more.")
        return
    end
    table.sort(ids, function(a, b)
        return (tonumber(a:match("%d+")) or 0) < (tonumber(b:match("%d+")) or 0)
    end)
    Lists.All()[name] = { name = name, comment = comment, created = time(), ids = ids }
    Print(("Saved %d waypoint%s as the list \"%s\"."):format(#ids, #ids == 1 and "" or "s", name))
    Lists.Refresh()
end

function Lists.Delete(name, withWaypoints)
    local list = Lists.All()[name]
    if not list then return end
    local removed = 0
    if withWaypoints then
        local byId = Lists.Index()
        for _, id in ipairs(list.ids) do
            local wp = byId[id]
            if wp then
                SetNote(wp, nil)
                SetTags(wp, nil)
                SetFaction(wp, nil)
                ClearVisits(wp)
                if activeArrow == wp then ClearArrow() end
                StoreRemove(wp)
                removed = removed + 1
            end
        end
        PruneUnusedTagDefinitions()
    end
    Lists.All()[name] = nil
    if Lists.selected == name then Lists.selected = nil end
    if withWaypoints then
        Print(("Deleted the list \"%s\" and %d waypoint%s."):format(name, removed, removed == 1 and "" or "s"))
    else
        Print(("Deleted the list \"%s\". Its waypoints are still in your book."):format(name))
    end
    Lists.Refresh()
    if Lists.frame and not Lists.selected then Lists.frame.box:SetText("") end
end

-- The popup's edit box and first button moved around between client versions.
function Lists.PopupEditBox(dialog)
    if dialog.GetEditBox then return dialog:GetEditBox() end
    return dialog.editBox or dialog.EditBox
end

function Lists.PopupButton1(dialog)
    if dialog.GetButton1 then return dialog:GetButton1() end
    return dialog.button1
end

-- Save List asks in three short steps, since a popup carries one edit box:
-- the name (required), a confirmation if that name is taken, then the comment
-- (optional). Held on the table rather than in StaticPopup's data field, which
-- is plumbed differently across client versions.
StaticPopupDialogs["WAYBOOK_LIST_NAME"] = {
    text = "Name this list of %s waypoint(s).",
    button1 = ACCEPT or "OK",
    button2 = CANCEL or "Cancel",
    hasEditBox = true,
    maxLetters = 60,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
    OnShow = function(self)
        local box = Lists.PopupEditBox(self)
        box:SetText("")
        box:SetFocus()
        Lists.PopupButton1(self):Disable()
    end,
    OnAccept = function(self)
        local name = Lists.Trim(Lists.PopupEditBox(self):GetText())
        if name == "" then return end
        Lists.pending = { name = name }
        if Lists.All()[name] then
            StaticPopup_Show("WAYBOOK_LIST_REPLACE", name)
        else
            StaticPopup_Show("WAYBOOK_LIST_COMMENT")
        end
    end,
    EditBoxOnTextChanged = function(self)
        Lists.PopupButton1(self:GetParent()):SetEnabled(Lists.Trim(self:GetText()) ~= "")
    end,
    EditBoxOnEnterPressed = function(self)
        local button = Lists.PopupButton1(self:GetParent())
        if button:IsEnabled() then button:Click() end
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    OnCancel = function() Lists.pending = nil end,
}

StaticPopupDialogs["WAYBOOK_LIST_REPLACE"] = {
    text = "A list called |cff40ff40%s|r already exists. Replace it?",
    button1 = YES or "Yes",
    button2 = NO or "No",
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    showAlert = true,
    preferredIndex = 3,
    OnAccept = function() StaticPopup_Show("WAYBOOK_LIST_COMMENT") end,
    OnCancel = function() Lists.pending = nil end,
}

StaticPopupDialogs["WAYBOOK_LIST_COMMENT"] = {
    text = "Add a comment to this list, or leave it empty.",
    button1 = ACCEPT or "OK",
    button2 = CANCEL or "Cancel",
    hasEditBox = true,
    maxLetters = 200,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
    OnShow = function(self)
        local old = Lists.pending and Lists.All()[Lists.pending.name]
        local box = Lists.PopupEditBox(self)
        box:SetText(old and old.comment or "")
        box:SetFocus()
    end,
    OnAccept = function(self)
        local pending = Lists.pending
        Lists.pending = nil
        if pending then Lists.Save(pending.name, Lists.Trim(Lists.PopupEditBox(self):GetText())) end
    end,
    EditBoxOnEnterPressed = function(self)
        local button = Lists.PopupButton1(self:GetParent())
        if button:IsEnabled() then button:Click() end
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    OnCancel = function() Lists.pending = nil end,
}

StaticPopupDialogs["WAYBOOK_LIST_DELETE"] = {
    text = "Delete the list |cff40ff40%s|r?\n\nIts waypoints stay in your book.",
    button1 = YES or "Yes",
    button2 = NO or "No",
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    showAlert = true,
    preferredIndex = 3,
    OnAccept = function()
        if Lists.target then Lists.Delete(Lists.target, false) end
        Lists.target = nil
    end,
    OnCancel = function() Lists.target = nil end,
}

StaticPopupDialogs["WAYBOOK_LIST_DELETE_ALL"] = {
    text = "Delete the list |cff40ff40%s|r and the %s waypoint(s) it brought in?\n\n" ..
        "Their notes, tags and visit history go with them.",
    button1 = YES or "Yes",
    button2 = NO or "No",
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    showAlert = true,
    preferredIndex = 3,
    OnAccept = function()
        if Lists.target then Lists.Delete(Lists.target, true) end
        Lists.target = nil
    end,
    OnCancel = function() Lists.target = nil end,
}

-- Called from the Save List button, which is only enabled with a selection.
function Lists.PromptSave()
    local byId, n = Lists.Index(), 0
    for id in pairs(selection.ids) do
        if byId[id] then n = n + 1 end
    end
    if n == 0 then
        Print("None of the selected waypoints are in the book any more.")
        return
    end
    Lists.pending = nil
    StaticPopup_Show("WAYBOOK_LIST_NAME", n)
end

-- How many of a list's waypoints are still in the book.
function Lists.LiveCount(list)
    local byId, n = Lists.Index(), 0
    for _, id in ipairs(list.ids or {}) do
        if byId[id] then n = n + 1 end
    end
    return n
end

-- Fills the text box with the chosen list and hands over focus, the way the
-- Export window does.
function Lists.Select(name)
    local f = Lists.frame
    local list = Lists.All()[name]
    Lists.selected = list and name or nil
    if not f then return end
    Lists.Refresh()
    if list then
        f.box:SetText(Lists.Render(list.name or name, list.comment, Lists.Records(list)))
        f.box:SetCursorPosition(0)
        f.box:HighlightText()
        f.box:SetFocus()
    else
        f.box:SetText("")
    end
end

-- Rebuilds the rows and the button states from the saved lists.
function Lists.Refresh()
    local f = Lists.frame
    if not f then return end

    local names = {}
    for name in pairs(Lists.All()) do names[#names + 1] = name end
    table.sort(names, TagSortLess)

    for i, name in ipairs(names) do
        local list = Lists.All()[name]
        local row = f.rows[i]
        if not row then
            row = CreateFrame("Button", nil, f.content)
            row:SetHeight(34)
            row:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -(i - 1) * 34)
            row:SetPoint("TOPRIGHT", f.content, "TOPRIGHT", 0, -(i - 1) * 34)
            row.selected = row:CreateTexture(nil, "BACKGROUND")
            row.selected:SetAllPoints()
            Tint(row.selected, 0.6, 0.4, 1, 0.3)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row.count = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            GrowOnce(row.count)
            row.count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -4, -4)
            row.name = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
            GrowOnce(row.name)
            row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -3)
            row.name:SetPoint("RIGHT", row.count, "LEFT", -6, 0)
            row.name:SetJustifyH("LEFT")
            row.name:SetWordWrap(false)
            row.comment = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
            GrowOnce(row.comment)
            -- Indented past the bullet, so the comment lines up with the list
            -- name above it rather than with the marker.
            row.comment:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 14, -2)
            row.comment:SetPoint("RIGHT", row, "RIGHT", -4, 0)
            row.comment:SetJustifyH("LEFT")
            row.comment:SetWordWrap(false)
            row:SetScript("OnClick", function(self) Lists.Select(self.listName) end)
            f.rows[i] = row
        end
        local live = Lists.LiveCount(list)
        row.listName = name
        row.name:SetText(K.LIST_BULLET .. name)
        row.count:SetText(("%d waypoint%s"):format(live, live == 1 and "" or "s"))
        row.comment:SetText(list.comment or "")
        if name == Lists.selected then row.selected:Show() else row.selected:Hide() end
        row:Show()
    end
    for i = #names + 1, #f.rows do f.rows[i]:Hide() end

    f.content:SetHeight(math.max(#names * 34, 1))
    if #names == 0 then f.empty:Show() else f.empty:Hide() end

    local picked = Lists.selected and Lists.All()[Lists.selected]
    f.deleteBtn:SetEnabled(picked and true or false)
    f.deleteAllBtn:SetEnabled(picked and picked.imported and true or false)
end

-- The window: a scrolling list of rows on top, a copyable text box for the
-- chosen list under it, and a paste box with an Import button at the bottom.
-- Built the same way as the Export window.
function Lists.Build()
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil

    local f = CreateFrame("Frame", "WayBookListsFrame", UIParent, template)
    Lists.frame = f
    f:SetSize(580, 580)
    f:SetBackdrop({
        bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    AddOpaqueBackground(f)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    -- Above the main window and the Options window, same as the Export window.
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:Hide()
    tinsert(UISpecialFrames, "WayBookListsFrame")

    local title = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOP", f, "TOP", 0, -16)
    title:SetText("Waypoint Lists")
    GrowOnce(title)

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)

    -- The saved lists, scrolled like the main list: one clickable row each.
    local listScroll = CreateFrame("ScrollFrame", "WayBookListsScroll", f, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -40)
    listScroll:SetPoint("TOPRIGHT", f, "TOPRIGHT", -36, -40)
    listScroll:SetHeight(130)
    f.content = CreateFrame("Frame", nil, listScroll)
    f.content:SetSize(524, 1)
    listScroll:SetScrollChild(f.content)
    f.rows = {}

    f.empty = f:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    GrowOnce(f.empty)
    f.empty:SetPoint("CENTER", listScroll, "CENTER", 0, 0)
    f.empty:SetText("No saved lists. Select waypoints and use Save List.")

    local function Button(label, w, point, x, y)
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(math.floor(w * 1.2 + 0.5), 26)
        b:SetPoint(point, f, point, x, y)
        b:SetText(label)
        ShrinkOnce(b:GetFontString(), K.BUTTON_FONT_DELTA + K.UI_FONT_DELTA)
        return b
    end

    f.deleteBtn = Button("Delete", 90, "TOPLEFT", 20, -176)
    f.deleteBtn:SetScript("OnClick", function()
        if not Lists.selected then return end
        Lists.target = Lists.selected
        StaticPopup_Show("WAYBOOK_LIST_DELETE", Lists.selected)
    end)

    f.deleteAllBtn = Button("Delete list and its waypoints", 200, "TOPLEFT", 134, -176)
    f.deleteAllBtn:SetScript("OnClick", function()
        local list = Lists.selected and Lists.All()[Lists.selected]
        if not (list and list.imported) then return end
        Lists.target = Lists.selected
        StaticPopup_Show("WAYBOOK_LIST_DELETE_ALL", Lists.selected, tostring(Lists.LiveCount(list)))
    end)
    f.deleteAllBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Delete list and its waypoints")
        GameTooltip:AddLine(
            "Only for a list that came in through an import. Removes the list " ..
            "and the waypoints the import created. Waypoints you already had " ..
            "are never part of it.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f.deleteAllBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Makes one of the stock scrolling text boxes, as the Export window does.
    local function TextBox(name, top, height)
        local scroll = CreateFrame("ScrollFrame", name, f, "InputScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 20, top)
        scroll:SetPoint("TOPRIGHT", f, "TOPRIGHT", -32, top)
        scroll:SetHeight(height)
        scroll.hideCharCount = true
        InputScrollFrame_OnLoad(scroll)
        local box = scroll.EditBox
        box:SetFontObject(ChatFontNormal)
        GrowOnce(box)
        box:SetScript("OnEscapePressed", function() f:Hide() end)
        return scroll, box
    end

    local textLabel = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    GrowOnce(textLabel)
    textLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -206)
    textLabel:SetText("Selected list, ready to copy")

    local textScroll, box = TextBox("WayBookListsTextScroll", -222, 120)
    -- Editable for the same reason as the Export box: a read-only box refuses
    -- Ctrl+A and Ctrl+C on this client.
    box:SetScript("OnEditFocusLost", function(self) self:HighlightText() end)
    f.box = box

    local pasteLabel = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    GrowOnce(pasteLabel)
    pasteLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -352)
    pasteLabel:SetText("Paste a list to import")

    local pasteScroll, pasteBox = TextBox("WayBookListsPasteScroll", -368, 110)
    f.pasteBox = pasteBox

    local importBtn = Button("Import", 100, "TOPRIGHT", -32, -486)
    importBtn:SetScript("OnClick", function()
        Lists.Import(pasteBox:GetText())
        pasteBox:SetText("")
    end)

    f:SetScript("OnShow", function(self)
        self:Raise()
        -- The text boxes size themselves from the frame's width when they are
        -- laid out, which is not settled until the first show.
        box:SetWidth(textScroll:GetWidth() - 18)
        pasteBox:SetWidth(pasteScroll:GetWidth() - 18)
        if not (Lists.selected and Lists.All()[Lists.selected]) then
            Lists.selected = nil
            box:SetText("")
        end
        Lists.Refresh()
    end)
end

function Lists.Toggle()
    local f = Lists.frame
    if not f then return end
    if f:IsShown() then f:Hide() else f:Show() end
end

--------------------------------------------------------------------------
-- Share window
--
-- Reached from the Edit window's Share button, so right-click a row and then
-- Share. Two boxes because WoW has no single action
-- that covers both purposes: the chat edit box treats a leading "/" as a
-- command, never as text to send, so the working /way line can only ever be
-- copied out, not transmitted as chat. Sending something over chat instead
-- means a second, plain-English line with the coordinates spelled out.
--------------------------------------------------------------------------

local function BuildShareUI()
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil

    shareFrame = CreateFrame("Frame", "WayBookShareFrame", UIParent, template)
    shareFrame:SetSize(500, 196)
    shareFrame:SetBackdrop({
        bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    AddOpaqueBackground(shareFrame)
    shareFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    shareFrame:SetMovable(true)
    shareFrame:EnableMouse(true)
    shareFrame:RegisterForDrag("LeftButton")
    shareFrame:SetScript("OnDragStart", shareFrame.StartMoving)
    shareFrame:SetScript("OnDragStop", shareFrame.StopMovingOrSizing)
    shareFrame:SetClampedToScreen(true)
    -- Same reasoning as the Export window: a same-strata tie against whatever
    -- else is open is not something to leave to chance.
    shareFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    shareFrame:SetToplevel(true)
    shareFrame:Hide()

    tinsert(UISpecialFrames, "WayBookShareFrame")

    local title = shareFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    GrowOnce(title)
    title:SetPoint("TOP", shareFrame, "TOP", 0, -16)
    shareFrame.title = title

    local close = CreateFrame("Button", nil, shareFrame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", shareFrame, "TOPRIGHT", -6, -6)

    local copyLabel = shareFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    GrowOnce(copyLabel)
    copyLabel:SetPoint("TOPLEFT", shareFrame, "TOPLEFT", 20, -42)
    copyLabel:SetText("Copy this to keep it, paste it elsewhere, or share it with someone:")
    copyLabel:SetPoint("TOPRIGHT", shareFrame, "TOPRIGHT", -20, -42)
    copyLabel:SetJustifyH("LEFT")

    -- A single-line EditBox, not the multi-line template Export uses: one
    -- /way command never wraps, and InputBoxTemplate is the lighter widget
    -- for that. Highlighted on every show so Ctrl+C works immediately.
    local copyBox = CreateFrame("EditBox", "WayBookShareCopyBox", shareFrame, "InputBoxTemplate")
    copyBox:SetAutoFocus(false)
    copyBox:SetSize(450, 24)
    copyBox:SetPoint("TOP", shareFrame, "TOP", 2, -76)
    copyBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    copyBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    copyBox:SetScript("OnEditFocusLost", function(self) self:HighlightText() end)
    shareFrame.copyBox = copyBox

    local chatBtn = CreateFrame("Button", nil, shareFrame, "UIPanelButtonTemplate")
    chatBtn:SetSize(204, 26)
    chatBtn:SetPoint("BOTTOM", shareFrame, "BOTTOM", 0, 20)
    chatBtn:SetText("Send to Chat")
    GrowOnce(chatBtn:GetFontString())
    chatBtn:SetScript("OnClick", function()
        -- ChatFrameUtil is where these two live on a modern client. The
        -- ChatEdit_ names still answer, but on Forever they are only present
        -- while Blizzard's deprecation fallbacks are loaded, and Blizzard has
        -- said those are going away. Prefer the new names, keep the old ones
        -- for MoP Classic, and leave the copy box as the way out if neither
        -- is there.
        local choose = (ChatFrameUtil and ChatFrameUtil.ChooseBoxForSend)
            or ChatEdit_ChooseBoxForSend
        local activate = (ChatFrameUtil and ChatFrameUtil.ActivateChat)
            or ChatEdit_ActivateChat
        local box = choose and choose()
        if not box then return end
        if activate then activate(box) end
        box:Insert(shareFrame.chatLine or "")
    end)
    chatBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Send to Chat")
        GameTooltip:AddLine(
            "Puts the /way command into your chat box. A leading slash always runs as a " ..
            "command rather than sending, so pressing Enter there recreates the " ..
            "waypoint on your end rather than reaching anyone else's chat.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    chatBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    function shareFrame:SetEntry(entry)
        self.title:SetText(entry.title)
        self.copyBox:SetText(WayCommand(entry))
        self.chatLine = WayCommand(entry)
    end

    shareFrame:SetScript("OnShow", function(self)
        self:Raise()
        self.copyBox:SetCursorPosition(0)
        self.copyBox:SetFocus()
        self.copyBox:HighlightText()
    end)
end

--------------------------------------------------------------------------
-- Edit window
--
-- Right-click a row for this - label, note and tags together, replacing
-- what used to be three separate mechanisms (alt-click rename, plain
-- right-click note, ctrl-click tags). Consolidated down to just
-- double-click (activate) and right-click (edit); Share is a button here.
--
-- Nothing is written until Save is clicked; the window edits a working copy
-- (see BuildEditUI). A continent picker and a zone picker set the waypoint's
-- map, so it can be moved into a zone the player has never visited. Tags get
-- two ways in: a dropdown of everything already defined (add existing) and a
-- text box (define new), with the working copy's tags listed below as
-- removable chips, replacing the former standalone Tags window's full
-- checkbox-per-tag list, which does not scale as the master list grows.
--------------------------------------------------------------------------

-- One chip = a tag name plus a small red "x". No checkbox: membership here
-- is binary and one-directional (this waypoint has it or the x removes it),
-- unlike the old picker where every defined tag needed its own toggle.
-- Same rounded-pill look as a main-list badge (AcquireBadge), but a
-- Button, not a bare Frame, since the whole chip is the removal
-- control here: click it and it's gone, no separate "x". Wraps left to
-- right within the fixed-width chip area (see RefreshChips below); the
-- original one-tag-per-row list this replaced could not grow past about
-- three tags without drawing over "Define a new tag:" underneath it.
local function AcquireEditTagChip(pool, parent, index)
    local chip = pool[index]
    if chip then return chip end

    chip = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    chip:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = false,
        edgeSize = K.BADGE_EDGE_SIZE,
        insets = { left = K.BADGE_INSET, right = K.BADGE_INSET, top = K.BADGE_INSET, bottom = K.BADGE_INSET },
    })
    do
        local r, g, b = HexToRGB(K.COLOR_TAG)
        chip:SetBackdropColor(r, g, b, 0.16)
        chip:SetBackdropBorderColor(r, g, b, 0.8)
    end

    chip.text = chip:CreateFontString(nil, "ARTWORK")
    chip.text:SetPoint("CENTER", chip, "CENTER", 0, 0)
    local file, size, flags = BadgeFont()
    chip.text:SetFont(file, size, flags)
    chip.text:SetTextColor(HexToRGB(K.COLOR_TAG))

    chip:SetScript("OnEnter", function(self)
        local r, g, b = HexToRGB(K.COLOR_TAG)
        self:SetBackdropColor(r, g, b, 0.32)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Click to remove")
        GameTooltip:Show()
    end)
    chip:SetScript("OnLeave", function(self)
        local r, g, b = HexToRGB(K.COLOR_TAG)
        self:SetBackdropColor(r, g, b, 0.16)
        GameTooltip:Hide()
    end)

    pool[index] = chip
    return chip
end

-- Everything the window shows is a copy. SetEntry fills editFrame.work from
-- the waypoint (or from a draft that has no waypoint yet) and every control
-- edits that table; the store, the notes, the tags and the arrow are not
-- touched until Save, which applies the whole copy in one pass. Cancel, the X
-- and Escape all just hide the frame, so abandoning the window leaves nothing
-- behind. That is what lets Add open on a draft: the waypoint does not exist
-- until Save creates it, so backing out no longer leaves a stray one in the
-- list.
--
-- The work table:
--   title   the label box's text
--   note    the note box's text
--   coords  the coordinates box's text, parsed only when Save runs
--   x, y    the 0-100 numbers the window opened with or the position button
--           stamped. Save uses them in place of the parsed text while the text
--           still reads the same, so a draft keeps the full precision of the
--           player's position instead of the one decimal the box shows.
--   mapID   the zone, set by the zone picker or the position button
--   tags    tag names, sorted. A name typed into "Define a new tag" lives only
--           here until Save, which is also when it joins the master list.
--   continent  the continent picker's choice, nil for "All zones". It only
--           filters the zone list and is never saved.
--   faction the faction picker's choice, nil for "None". Saved on its own,
--           apart from the tags.
local function BuildEditUI()
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil

    editFrame = CreateFrame("Frame", "WayBookEditFrame", UIParent, template)
    editFrame:SetSize(450, 450)
    editFrame:SetBackdrop({
        bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    AddOpaqueBackground(editFrame)
    editFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    editFrame:SetMovable(true)
    editFrame:EnableMouse(true)
    editFrame:RegisterForDrag("LeftButton")
    editFrame:SetScript("OnDragStart", editFrame.StartMoving)
    editFrame:SetScript("OnDragStop", editFrame.StopMovingOrSizing)
    editFrame:SetClampedToScreen(true)
    editFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    editFrame:SetToplevel(true)
    editFrame:Hide()

    tinsert(UISpecialFrames, "WayBookEditFrame")

    local title = editFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    GrowOnce(title)
    title:SetPoint("TOP", editFrame, "TOP", 0, -16)
    editFrame.title = title

    local close = CreateFrame("Button", nil, editFrame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", editFrame, "TOPRIGHT", -6, -6)

    local labelHeading = editFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    GrowOnce(labelHeading)
    labelHeading:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 20, -42)
    labelHeading:SetText("Label:")

    local labelBox = CreateFrame("EditBox", "WayBookEditLabelBox", editFrame, "InputBoxTemplate")
    labelBox:SetAutoFocus(false)
    labelBox:SetSize(400, 24)
    labelBox:SetMaxLetters(60)
    labelBox:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 26, -58)

    local noteHeading = editFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    GrowOnce(noteHeading)
    noteHeading:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 20, -86)
    noteHeading:SetText("Note:")

    local noteBox = CreateFrame("EditBox", "WayBookEditNoteBox", editFrame, "InputBoxTemplate")
    noteBox:SetAutoFocus(false)
    noteBox:SetSize(400, 24)
    noteBox:SetMaxLetters(200)
    noteBox:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 26, -102)

    -- Continent and zone pickers, side by side to spare the window a row.
    -- Same native dropdown the tag picker uses. 130 wide each, which with the
    -- template's own chrome fills the window without touching the border.
    local continentHeading = editFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    GrowOnce(continentHeading)
    continentHeading:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 20, -130)
    continentHeading:SetText("Continent:")

    local zoneHeading = editFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    GrowOnce(zoneHeading)
    zoneHeading:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 206, -130)
    zoneHeading:SetText("Zone:")

    local continentDropdown = CreateFrame("Frame", "WayBookEditContinentDropdown", editFrame,
        "UIDropDownMenuTemplate")
    continentDropdown:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 4, -148)
    UIDropDownMenu_SetWidth(continentDropdown, 130)

    local zoneDropdown = CreateFrame("Frame", "WayBookEditZoneDropdown", editFrame,
        "UIDropDownMenuTemplate")
    zoneDropdown:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 190, -148)
    UIDropDownMenu_SetWidth(zoneDropdown, 130)

    local coordHeading = editFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    GrowOnce(coordHeading)
    coordHeading:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 20, -186)
    coordHeading:SetText("Coordinates:")

    -- 28 narrower than the label and note boxes above it, to leave room for
    -- the position button on its right. Ten characters of "45.2, 67.8" never
    -- came close to filling the old width anyway.
    local coordBox = CreateFrame("EditBox", "WayBookEditCoordBox", editFrame, "InputBoxTemplate")
    coordBox:SetAutoFocus(false)
    coordBox:SetSize(372, 24)
    coordBox:SetMaxLetters(20)
    coordBox:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 26, -202)

    -- Stamps your current position into the working copy, zone included. Same
    -- 22x22 as the main window's sort-direction button. Its OnClick is wired
    -- further down, once the pickers it has to refresh exist.
    local setPosBtn = CreateFrame("Button", "WayBookEditSetPos", editFrame)
    setPosBtn:SetSize(22, 22)
    setPosBtn:SetPoint("LEFT", coordBox, "RIGHT", 6, 0)
    setPosBtn:SetHighlightTexture(
        "Interface\\PaperDollInfoFrame\\UI-Character-Tab-Highlight", "ADD")

    local setPosIcon = setPosBtn:CreateTexture(nil, "ARTWORK")
    setPosIcon:SetTexture(K.SETPOS_ICON)
    setPosIcon:SetTexCoord(K.SETPOS_TEXCOORD[1], K.SETPOS_TEXCOORD[2],
                           K.SETPOS_TEXCOORD[3], K.SETPOS_TEXCOORD[4])
    setPosIcon:SetSize(16, 16)
    setPosIcon:SetPoint("CENTER", setPosBtn, "CENTER", 0, 0)

    setPosBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Set zone and coordinates to your current position")
        GameTooltip:Show()
    end)
    setPosBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local tagsHeading = editFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    GrowOnce(tagsHeading)
    tagsHeading:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 20, -230)
    tagsHeading:SetText("Tags:")

    -- Native Blizzard dropdown, no library - confirmed present and used this
    -- way (CreateFrame + UIDropDownMenu_Initialize/_AddButton) by Titan and
    -- others on this client. Lists whatever the working copy does not already
    -- carry; picking one adds it to the copy and closes the menu.
    local addTagDropdown = CreateFrame("Frame", "WayBookEditTagDropdown", editFrame,
        "UIDropDownMenuTemplate")
    addTagDropdown:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 4, -248)
    UIDropDownMenu_SetWidth(addTagDropdown, 150)
    UIDropDownMenu_SetText(addTagDropdown, "Add existing tag")

    local factionHeading = editFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    GrowOnce(factionHeading)
    factionHeading:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 240, -230)
    factionHeading:SetText("Faction:")

    local factionDropdown = CreateFrame("Frame", "WayBookEditFactionDropdown", editFrame,
        "UIDropDownMenuTemplate")
    factionDropdown:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 224, -248)
    UIDropDownMenu_SetWidth(factionDropdown, 150)

    -- Fixed-width, but never fixed-height: chips wrap within CHIP_AREA_WIDTH
    -- and RefreshChips grows the frame to fit however many rows that takes,
    -- rather than letting them run under the controls below.
    -- Declared once and used both to place the chip area and to work out
    -- where everything under it lands. RefreshChips used to repeat this
    -- number as a literal, which silently broke the whole lower half of the
    -- window the moment the Coordinates field pushed the chip area down in
    -- 1.26.8 - the chips ended up below "Define a new tag:" instead of above
    -- it, and the frame fell back to its minimum height with dead space at
    -- the bottom. Anything that needs the chip area's y reads this.
    local CHIP_AREA_Y = -286
    local CHIP_AREA_WIDTH = 330
    local GAP_AFTER_CHIPS = 20
    local GAP_HEADING_TO_BOX = 16
    local GAP_BEFORE_BUTTONS = 16
    local BUTTON_HEIGHT = 26
    local BOTTOM_MARGIN = 20
    local MIN_FRAME_HEIGHT = 450   -- a floor only, not a target - the common
                                   -- zero/one-tag case should compute close to
                                   -- this on its own, not get padded up to it.
                                   -- 260 before 1.26.8, 342 before the pickers;
                                   -- each grew by the height of the row that
                                   -- pushed everything below it down.

    local chipContent = CreateFrame("Frame", nil, editFrame)
    chipContent:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 26, CHIP_AREA_Y)
    chipContent:SetSize(CHIP_AREA_WIDTH, 1)
    editFrame.chipContent = chipContent
    editFrame.chips = {}

    local newLabel = editFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    newLabel:SetText("Define a new tag:")
    GrowOnce(newLabel)

    local newBox = CreateFrame("EditBox", "WayBookEditNewTagBox", editFrame, "InputBoxTemplate")
    newBox:SetAutoFocus(false)
    newBox:SetSize(240, 24)
    newBox:SetMaxLetters(K.TAG_MAX_LETTERS)

    local addBtn = CreateFrame("Button", nil, editFrame, "UIPanelButtonTemplate")
    addBtn:SetSize(84, 26)
    addBtn:SetText("Add")
    GrowOnce(addBtn:GetFontString())

    -- Positioned by RefreshChips rather than here, since everything below the
    -- chip area moves with however many rows the chips wrapped onto. Save is
    -- the one that writes; Cancel only hides, which is also what Escape and
    -- the X do, so the three ways out are the same path.
    local saveBtn = CreateFrame("Button", nil, editFrame, "UIPanelButtonTemplate")
    saveBtn:SetSize(120, 26)
    saveBtn:SetText("Save")
    GrowOnce(saveBtn:GetFontString())

    local cancelBtn = CreateFrame("Button", nil, editFrame, "UIPanelButtonTemplate")
    cancelBtn:SetSize(120, 26)
    cancelBtn:SetText("Cancel")
    GrowOnce(cancelBtn:GetFontString())
    cancelBtn:SetScript("OnClick", function() editFrame:Hide() end)

    -- The only way into the Share window now that Shift-click extends a
    -- selection. Opens it for the saved waypoint, so it is off for a draft
    -- (no uid yet) and shares what is stored rather than unsaved edits.
    local shareBtn = CreateFrame("Button", nil, editFrame, "UIPanelButtonTemplate")
    shareBtn:SetSize(120, 26)
    shareBtn:SetText("Share")
    GrowOnce(shareBtn:GetFontString())
    shareBtn:SetScript("OnClick", function()
        local entry = editFrame.entry
        if not (entry and entry.uid and StoreIsValid(entry.uid)) then return end
        PromptShare(entry)
    end)

    -- Rebuilds the chip list against the working copy's tags, wrapping left
    -- to right, then repositions everything below the chip area (and the
    -- frame's own height) to match however tall that turned out to be.
    -- Called on every show and every add/remove, rather than patching chips
    -- in place - Refresh() on the main list works the same way for the same
    -- reason: recomputing from scratch can't drift out of sync the way
    -- incremental patches can.
    local function RefreshChips()
        local work = editFrame.work
        if not work then return end
        local tags = work.tags

        local CHIP_ROW_STEP = BadgeHeight() + 6
        local x, y = 0, 0
        for i, tagName in ipairs(tags) do
            local chip = AcquireEditTagChip(editFrame.chips, chipContent, i)
            chip.text:SetFont(BadgeFont())
            chip.text:SetText(tagName)
            local w = chip.text:GetStringWidth() + K.BADGE_PADDING * 2
            if x > 0 and x + w > CHIP_AREA_WIDTH then
                x = 0
                y = y + CHIP_ROW_STEP
            end
            chip:SetSize(w, BadgeHeight())
            chip:ClearAllPoints()
            chip:SetPoint("TOPLEFT", chipContent, "TOPLEFT", x, -y)
            chip:Show()
            chip:SetScript("OnClick", function()
                for j, t in ipairs(work.tags) do
                    if t == tagName then
                        table.remove(work.tags, j)
                        break
                    end
                end
                RefreshChips()
            end)
            x = x + w + K.BADGE_GAP
        end
        for i = #tags + 1, #editFrame.chips do
            editFrame.chips[i]:Hide()
        end

        local chipsHeight = (#tags > 0) and (y + BadgeHeight()) or 0
        local newLabelY = CHIP_AREA_Y - chipsHeight - GAP_AFTER_CHIPS
        local newBoxY = newLabelY - GAP_HEADING_TO_BOX

        newLabel:ClearAllPoints()
        newLabel:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 20, newLabelY)
        newBox:ClearAllPoints()
        newBox:SetPoint("TOPLEFT", editFrame, "TOPLEFT", 26, newBoxY)
        addBtn:ClearAllPoints()
        addBtn:SetPoint("TOPRIGHT", editFrame, "TOPRIGHT", -20, newBoxY + 2)

        -- newBox and addBtn share the same bottom edge by construction
        -- (addBtn sits 2px higher but is 2px taller) - newBoxY - 24 is that
        -- edge. Save, Share and Cancel sit in a row centred
        -- on the line below it, and the frame ends below them.
        local buttonsY = newBoxY - 24 - GAP_BEFORE_BUTTONS
        shareBtn:ClearAllPoints()
        shareBtn:SetPoint("TOP", editFrame, "TOP", 0, buttonsY)
        saveBtn:ClearAllPoints()
        saveBtn:SetPoint("TOPRIGHT", editFrame, "TOP", -64, buttonsY)
        cancelBtn:ClearAllPoints()
        cancelBtn:SetPoint("TOPLEFT", editFrame, "TOP", 64, buttonsY)

        local contentBottomY = buttonsY - BUTTON_HEIGHT
        editFrame:SetHeight(math.max(-contentBottomY + BOTTOM_MARGIN, MIN_FRAME_HEIGHT))
    end
    editFrame.RefreshChips = RefreshChips

    -- Zone and continent lists, built from the map table the zone-name lookup
    -- reads (hbd.mapData) on first use and kept for the session. ResolveZoneName's
    -- own lookup is not reused: it sits in a block further down the file, out of
    -- reach of this function, and its shape is a name index over Zone, Continent
    -- and Micro maps with no notion of parent, where these lists need Zone maps
    -- grouped by continent. Both are lazy and cost one pass over the table.
    --
    --   continents  { id, name } for every Continent-typed map that has at least
    --               one Zone under it. The table also holds continent-typed maps
    --               with nothing beneath them, which would open an empty list.
    --   zonesOf     continent id -> its Zone maps
    --   continentOf zone id -> the continent it sits on
    --   zones       every Zone map that reached a continent, for labelling.
    --
    -- A zone reaches its continent by walking up the parent chain, not by one
    -- parent check. Several zones parent to another zone, and those used to be
    -- offered only under an "All zones" entry that also carried every instance
    -- and orphan map in the game. That entry is gone. A zone the walk cannot
    -- place is left out: nothing can display it sensibly, and in practice it
    -- duplicates a map that did place, which is where the picker's second
    -- "Zephras Isle" came from.
    --
    -- Sorted by localized name, ties by id. mapData is a hash and iterates in
    -- whatever order it likes, which would differ between sessions. Zone names
    -- repeat across expansions, so a repeated name gets its parent's name
    -- added to the label, and its map id when even that collides.
    local mapLists
    local function MapLists()
        if mapLists then return mapLists end
        local lists = { continents = {}, zonesOf = {}, continentOf = {} }
        if not (hbd and hbd.mapData) then return lists end

        local function NameOf(id, data)
            return (hbd.GetLocalizedMap and hbd:GetLocalizedMap(id)) or data.name
        end

        -- Memoized, and depth-capped so a parent loop in the map table cannot
        -- hang the walk.
        local resolved = {}
        local function ContinentFor(id, depth)
            if resolved[id] ~= nil then return resolved[id] or nil end
            local found
            local data = hbd.mapData[id]
            if data and data.parent and (depth or 0) < 10 then
                local parent = hbd.mapData[data.parent]
                if parent and parent.mapType == Enum.UIMapType.Continent then
                    found = data.parent
                elseif parent then
                    found = ContinentFor(data.parent, (depth or 0) + 1)
                end
            end
            resolved[id] = found or false
            return found
        end

        for id, data in pairs(hbd.mapData) do
            if type(data) == "table" and data.name and data.name ~= ""
                and data.mapType == Enum.UIMapType.Zone then
                local cid = ContinentFor(id)
                if cid then
                    local e = { id = id, name = NameOf(id, data) }
                    lists.continentOf[id] = cid
                    local group = lists.zonesOf[cid]
                    if not group then
                        group = {}
                        lists.zonesOf[cid] = group
                        local cname = NameOf(cid, hbd.mapData[cid])
                        lists.continents[#lists.continents + 1] = {
                            id = cid, name = cname, label = cname,
                        }
                    end
                    group[#group + 1] = e
                end
            end
        end

        -- Retail files one continent name under several map ids at once:
        -- three Eastern Kingdoms, two Kalimdor, two Dragon Isles and so on,
        -- each carrying a share of the zones. Listing them raw put every one
        -- of those names in the picker twice or three times with no way to
        -- tell which was which. They are merged by name instead, onto the
        -- lowest id, which is the one the game treats as the real map. Their
        -- zones are pooled, so nothing filed under a secondary id goes
        -- missing. MoP Classic has no duplicates and is unaffected.
        do
            local canonical = {}
            for _, c in ipairs(lists.continents) do
                local first = canonical[c.name]
                if not first or c.id < first then canonical[c.name] = c.id end
            end

            -- The zones duplicate the same way. Within one continent, two
            -- maps of the same name are the same place, so the lowest id
            -- wins and the rest are dropped. Keeping them forced the labels
            -- down to "Azsuna (1187)", because both copies shared a parent
            -- and the parent name could not tell them apart either.
            -- Every zone that reached any copy of this continent, gathered
            -- before anything is chosen, so picking the lowest id per name is
            -- a straight comparison rather than a running swap.
            local pooled = {}
            for _, c in ipairs(lists.continents) do
                local target = canonical[c.name]
                local byZoneName = pooled[target]
                if not byZoneName then
                    byZoneName = {}
                    pooled[target] = byZoneName
                end
                for _, e in ipairs(lists.zonesOf[c.id] or {}) do
                    local best = byZoneName[e.name]
                    if not best or e.id < best.id then byZoneName[e.name] = e end
                    -- Every copy points at the merged continent, so a waypoint
                    -- saved against a map that lost the comparison still opens
                    -- the pickers on the right continent.
                    lists.continentOf[e.id] = target
                end
            end

            local merged = {}
            for target, byZoneName in pairs(pooled) do
                local group = {}
                for _, e in pairs(byZoneName) do group[#group + 1] = e end
                merged[target] = group
            end

            local kept = {}
            for _, c in ipairs(lists.continents) do
                if canonical[c.name] == c.id then kept[#kept + 1] = c end
            end
            lists.continents = kept
            lists.zonesOf = merged

        end

        -- The label is just the name. The menu only ever shows one continent
        -- at a time and the merge above left one zone per name inside each,
        -- so there is nothing left to tell apart. A qualifier here read as
        -- noise: picking Eastern Kingdoms and then reading "Eversong Woods
        -- (Eastern Kingdoms)" says nothing the menu has not already said.
        -- Retail does carry a second Eversong Woods, under Quel'Thalas, but
        -- that one sits in the Quel'Thalas menu where it is equally obvious.
        for _, group in pairs(lists.zonesOf) do
            for _, e in ipairs(group) do e.label = e.name end
        end

        local function Less(a, b)
            local an, bn = a.label:lower(), b.label:lower()
            if an ~= bn then return an < bn end
            return a.id < b.id
        end
        table.sort(lists.continents, Less)
        for _, group in pairs(lists.zonesOf) do table.sort(group, Less) end

        mapLists = lists
        return lists
    end

    -- Where the waypoint is, for the pickers to open on. A zone the map table
    -- never placed falls back to the first continent, so the zone menu always
    -- has something to open. The zone picker's own text names the waypoint's
    -- real zone either way.
    local function ContinentOf(mapID)
        local lists = MapLists()
        return lists.continentOf[mapID]
            or (lists.continents[1] and lists.continents[1].id)
    end

    local function ContinentText(id)
        if not id then return "" end
        for _, c in ipairs(MapLists().continents) do
            if c.id == id then return c.label end
        end
        return ""
    end

    -- Both pickers show the working copy's current state. The zone shows the
    -- waypoint's own zone whether or not the continent filter would list it.
    local function SyncPickers()
        local work = editFrame.work
        if not work then return end
        UIDropDownMenu_SetText(continentDropdown, ContinentText(work.continent))
        UIDropDownMenu_SetText(zoneDropdown, work.mapID and ZoneName(work.mapID) or "")
        UIDropDownMenu_SetText(factionDropdown, work.faction or "None")
    end

    UIDropDownMenu_Initialize(continentDropdown, function(self, level)
        local work = editFrame.work
        if not work then return end
        for _, c in ipairs(MapLists().continents) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = c.label
            info.checked = (work.continent == c.id)
            info.func = function()
                work.continent = c.id
                -- The zone the window opened on belongs to the continent it
                -- opened on, so leaving it put after a switch names a zone
                -- the list below no longer offers.
                local group = MapLists().zonesOf[c.id]
                if group and group[1] then work.mapID = group[1].id end
                SyncPickers()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    -- One flat menu. The list is a single continent's zones now that the
    -- "All zones" entry is gone, which is thirty-odd at the most, and the
    -- dropdown scrolls on its own past the height of the screen. This used to
    -- split itself into lettered submenus for the hundreds of maps "All zones"
    -- carried, and those range labels read as broken zone names.
    UIDropDownMenu_Initialize(zoneDropdown, function(self, level)
        local work = editFrame.work
        if not work then return end
        local list = work.continent and MapLists().zonesOf[work.continent] or {}

        for i = 1, #list do
            local e = list[i]
            local info = UIDropDownMenu_CreateInfo()
            info.text = e.label
            info.checked = (work.mapID == e.id)
            info.func = function()
                work.mapID = e.id
                SyncPickers()
                CloseDropDownMenus()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    -- Two levels, because the flat version ran off the top and the bottom of
    -- the screen at once on a character with a full reputation pane. The
    -- groups are the pane's own expansion headers, so the shape matches what
    -- the player already knows rather than inventing lettered ranges.
    UIDropDownMenu_Initialize(factionDropdown, function(self, level, menuList)
        local work = editFrame.work
        if not work then return end

        local function pick(name)
            return function()
                work.faction = name
                SyncPickers()
                CloseDropDownMenus()
            end
        end

        local order, groups = FactionGroups()

        if level == 1 then
            local none = UIDropDownMenu_CreateInfo()
            none.text = "None"
            none.checked = (work.faction == nil)
            none.func = pick(nil)
            UIDropDownMenu_AddButton(none, level)

            for i, name in ipairs(order) do
                local list = groups[name]
                if #list > 0 then
                    local info = UIDropDownMenu_CreateInfo()
                    info.text = name
                    info.hasArrow = true
                    info.notCheckable = true
                    info.keepShownOnClick = true
                    info.menuList = i
                    -- Marks the group holding the current choice, so a
                    -- waypoint that already has a faction says where to look
                    -- instead of making the player open every group.
                    for _, faction in ipairs(list) do
                        if faction == work.faction then
                            info.colorCode = "|cff40ff40"
                            break
                        end
                    end
                    UIDropDownMenu_AddButton(info, level)
                end
            end
            return
        end

        local list = groups[order[tonumber(menuList) or 0] or ""]
        if not list then return end
        for _, name in ipairs(list) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = name
            info.checked = (work.faction == name)
            info.func = pick(name)
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    UIDropDownMenu_Initialize(addTagDropdown, function(self, level)
        local work = editFrame.work
        if not work then return end
        local assigned = {}
        for _, t in ipairs(work.tags) do assigned[t:lower()] = true end
        for _, tagName in ipairs(TagDefinitions()) do
            if not assigned[tagName:lower()] then
                local info = UIDropDownMenu_CreateInfo()
                info.text = tagName
                info.notCheckable = true
                info.func = function()
                    work.tags[#work.tags + 1] = tagName
                    table.sort(work.tags, TagSortLess)
                    RefreshChips()
                    UIDropDownMenu_SetText(addTagDropdown, "Add existing tag")
                end
                UIDropDownMenu_AddButton(info, level)
            end
        end
    end)

    -- Puts the name on the master list straight away, so it is there for other
    -- waypoints even if this one is cancelled. DefineTag reuses the existing
    -- spelling of a name already defined. A name no waypoint ends up carrying
    -- is swept off the list by the next PruneUnusedTagDefinitions.
    local function AddNewTag()
        local work = editFrame.work
        if not work then return end
        local name = DefineTag(newBox:GetText())
        if name then
            local have = false
            for _, t in ipairs(work.tags) do
                if t:lower() == name:lower() then
                    have = true
                    break
                end
            end
            if not have then
                work.tags[#work.tags + 1] = name
                table.sort(work.tags, TagSortLess)
            end
        end
        newBox:SetText("")
        RefreshChips()
    end

    addBtn:SetScript("OnClick", AddNewTag)
    newBox:SetScript("OnEnterPressed", AddNewTag)
    newBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    -- Shows the coordinates the way every other part of the addon does, so
    -- what you read in the row, the tooltip and the Share line is what you
    -- get back in this box. Takes the 0-100 numbers the box deals in.
    local function CoordText(x, y)
        return ("%.1f, %.1f"):format(x or 0, y or 0)
    end

    -- Keystrokes land in the working copy as they are typed and go no further.
    -- SetText from Populate fires these too, which is harmless: it writes back
    -- the value it just read from the same table.
    labelBox:SetScript("OnTextChanged", function(self)
        if editFrame.work then editFrame.work.title = self:GetText() end
    end)
    noteBox:SetScript("OnTextChanged", function(self)
        if editFrame.work then editFrame.work.note = self:GetText() end
    end)
    coordBox:SetScript("OnTextChanged", function(self)
        if editFrame.work then editFrame.work.coords = self:GetText() end
    end)

    labelBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    labelBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    noteBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    noteBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    coordBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    coordBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    -- Moves the working copy to where you are standing, zone and all. Nothing
    -- is checked against the waypoint's old zone: the zone is editable now, so
    -- a position read somewhere else is just a new zone.
    setPosBtn:SetScript("OnClick", function()
        local work = editFrame.work
        if not work then return end
        local m, x, y = PlayerPosition()
        if not (m and x and y) then
            Print("Could not work out your position here.")
            return
        end
        work.mapID = m
        work.x, work.y = x * 100, y * 100
        work.continent = ContinentOf(m)
        coordBox:SetText(CoordText(work.x, work.y))
        SyncPickers()
    end)

    -- EditBoxes do not chain to one another on their own; each one has to be
    -- told what Tab means. HandyNotes and DBM-GUI wire theirs the same way on
    -- this client. The ring wraps, and Shift-Tab walks it backwards.
    --
    -- Moving focus only moves focus: nothing is written until Save.
    -- Deliberately no HighlightText on arrival: tabbing to the Note to add to
    -- it should not leave the whole note selected, one keystroke from being
    -- wiped.
    local tabRing = { labelBox, noteBox, coordBox, newBox }
    for i, box in ipairs(tabRing) do
        local nextBox = tabRing[i % #tabRing + 1]
        local prevBox = tabRing[(i - 2) % #tabRing + 1]
        box:SetScript("OnTabPressed", function()
            if IsShiftKeyDown() then prevBox:SetFocus() else nextBox:SetFocus() end
        end)
    end

    -- Everything Save does, in one place. Both checks run before the first
    -- write, so a refused Save changes nothing and leaves the window open for
    -- the fix. Coordinates outside 0-100 are refused rather than clamped:
    -- silently moving a waypoint somewhere the user did not ask for is worse
    -- than saying no.
    --
    -- Accepts "45.2, 67.8", "45.2 67.8" and "45,2" style separators equally,
    -- since the display format uses a comma and typing one back in is the
    -- obvious thing to do.
    local function Save()
        local work, entry = editFrame.work, editFrame.entry
        if not (work and entry) then return end

        local existing = entry.uid
        if existing and not StoreIsValid(existing) then
            Print("That waypoint no longer exists.")
            editFrame:Hide()
            return
        end

        local label = (work.title or ""):match("^%s*(.-)%s*$")
        if label == "" then
            Print("A label cannot be empty.")
            labelBox:SetFocus()
            return
        end

        local text = work.coords or ""
        local sx, sy = text:match("^%s*(-?[%d%.]+)%s*[,%s]%s*(-?[%d%.]+)%s*$")
        local nx, ny = tonumber(sx), tonumber(sy)
        if not (nx and ny) then
            Print("Coordinates need to look like 45.2, 67.8.")
            coordBox:SetFocus()
            return
        end
        if nx < 0 or nx > 100 or ny < 0 or ny > 100 then
            Print("Coordinates have to be between 0 and 100.")
            coordBox:SetFocus()
            return
        end
        -- Text that still reads as the numbers the window opened with keeps
        -- them at full precision.
        if work.x and work.y and text == CoordText(work.x, work.y) then
            nx, ny = work.x, work.y
        end

        local wp = existing
        if wp then
            RenameWaypoint(entry, label)
            MoveWaypoint(entry, nx, ny, work.mapID)
        else
            wp = StoreAdd(work.mapID, nx / 100, ny / 100, label)
            if not wp then return end
        end

        SetNote(wp, work.note)

        -- DefineTag hands back the master list's own spelling, and puts a name
        -- typed into this window on the list for the first time.
        local tags = {}
        for _, tagName in ipairs(work.tags) do
            local canonical = DefineTag(tagName)
            if canonical then tags[#tags + 1] = canonical end
        end
        SetTags(wp, tags)
        SetFaction(wp, work.faction)
        PruneUnusedTagDefinitions()

        if existing then
            WayBook:Refresh()
        else
            -- Only a waypoint that did not exist a moment ago draws the eye.
            -- Same order as the target branch of AddTargetWaypoint: tags are
            -- in place before the scroll picks a group, and the flash is armed
            -- before the refresh that consumes it.
            ScrollToWaypoint(wp)
            pendingFlashUid = wp
            WayBook:Refresh()
        end
        editFrame:Hide()
    end
    saveBtn:SetScript("OnClick", Save)

    -- Fills every control from the working copy.
    local function Populate()
        local work = editFrame.work
        if not work then return end
        labelBox:SetText(work.title)
        noteBox:SetText(work.note)
        coordBox:SetText(work.coords)
        newBox:SetText("")
        SyncPickers()
        RefreshChips()
    end

    local function FocusLabel()
        labelBox:SetFocus()
        labelBox:HighlightText()
    end

    -- entry is a row from the list, or a draft: no uid, an empty title and the
    -- map and 0-1 coordinates to start from. Opening an entry while the window
    -- is already up replaces its contents, since OnShow does not fire again.
    function editFrame:SetEntry(entry)
        self.entry = entry
        local uid = entry.uid
        local work = { tags = {} }
        if uid then
            work.title = entry.title or ""
            work.note = GetNote(uid) or ""
            work.mapID = uid[1]
            work.x, work.y = (uid[2] or 0) * 100, (uid[3] or 0) * 100
            work.tags = GetTags(uid)
            work.faction = GetFaction(uid)
        else
            work.title = entry.title or ""
            work.note = ""
            work.mapID = entry.mapID
            work.x, work.y = (entry.x or 0) * 100, (entry.y or 0) * 100
        end
        work.coords = CoordText(work.x, work.y)
        work.continent = ContinentOf(work.mapID)
        self.work = work
        self.title:SetText(uid and entry.title or "New waypoint")
        if uid then shareBtn:Enable() else shareBtn:Disable() end
        if self:IsShown() then
            Populate()
            FocusLabel()
        end
    end

    editFrame:SetScript("OnShow", function(self)
        self:Raise()
        Populate()
        FocusLabel()
    end)

    -- Nothing to commit on the way out: the working copy is simply dropped.
    editFrame:SetScript("OnHide", function(self)
        self.work = nil
        self.entry = nil
        CloseDropDownMenus()
    end)

    -- This client's dropdowns do not close when you click away from them.
    -- Blizzard wires that up on retail through UIDropDownMenuDelegate's own
    -- GLOBAL_MOUSE_DOWN handler; the FrameXML here does not, which is exactly
    -- why every dropdown library installed on this system (LibUIDropDownMenu,
    -- Eliote's) reimplements the same handler itself. The event is available
    -- on this client regardless - DBM-GUI registers it straight onto a button,
    -- and three Titan addons register it on UIDropDownMenuDelegate - so
    -- WayBook needs its own listener, not a whole embedded library.
    --
    -- Deliberately NOT done the way those libraries do it, by overwriting
    -- UIDropDownMenuDelegate's OnEvent script: that is a shared global, and
    -- replacing its handler would break every other addon leaning on it.
    --
    -- Scoped to "the Edit window is open", since that is the only place
    -- WayBook opens a dropdown at all. IsMouseOver is a geometric bounds
    -- check rather than a mouse-focus one, for the same reason the collapse
    -- watcher uses it - a click landing on a child button inside the list
    -- must still count as inside. The zone picker's submenus open as
    -- DropDownList2 and 3, so a click in any open list counts as inside.
    local dropdownWatcher = CreateFrame("Frame")
    dropdownWatcher:RegisterEvent("GLOBAL_MOUSE_DOWN")
    dropdownWatcher:SetScript("OnEvent", function(_, _, button)
        if button ~= "LeftButton" and button ~= "RightButton" then return end
        if not editFrame:IsShown() then return end
        local list = _G["DropDownList1"]
        if not (list and list:IsVisible()) then return end
        for i = 1, 3 do
            local l = _G["DropDownList" .. i]
            if l and l:IsVisible() and l:IsMouseOver() then return end
        end
        if addTagDropdown:IsMouseOver() or continentDropdown:IsMouseOver()
            or zoneDropdown:IsMouseOver() or factionDropdown:IsMouseOver() then
            return
        end
        CloseDropDownMenus()
    end)
end

-- Every option lives in one window that opens over the main list. It is sized
-- to hold all of them at once, so nothing scrolls and nothing resizes, and each
-- control sits at a fixed offset from the window's top left corner.
--
-- Every control is registered in optionsFrame.optionControls, a flat list that
-- RefreshOptions walks to re-sync them. Sync wrappers can lean on settings that
-- belong to another control (Zone against Group by Zone, the Auto-Tagging
-- sub-options against their master) because all of them are on screen together.
local function BuildOptionsWindow()
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil

    optionsFrame = CreateFrame("Frame", "WayBookOptionsFrame", UIParent, template)
    optionsFrame:SetSize(580, 724)
    optionsFrame:SetBackdrop({
        bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    AddOpaqueBackground(optionsFrame)
    optionsFrame:SetPoint("CENTER", frame or UIParent, "CENTER", 0, 0)
    optionsFrame:SetMovable(true)
    optionsFrame:EnableMouse(true)
    optionsFrame:RegisterForDrag("LeftButton")
    optionsFrame:SetScript("OnDragStart", optionsFrame.StartMoving)
    optionsFrame:SetScript("OnDragStop", optionsFrame.StopMovingOrSizing)
    optionsFrame:SetClampedToScreen(true)
    -- Strictly above the main window's own strata, so the list cannot win a tie
    -- and draw over it.
    optionsFrame:SetFrameStrata("DIALOG")
    optionsFrame:SetToplevel(true)
    optionsFrame:Hide()

    tinsert(UISpecialFrames, "WayBookOptionsFrame")

    local title = optionsFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOP", optionsFrame, "TOP", 0, -16)
    title:SetText("WayBook Options")
    GrowOnce(title)

    local close = CreateFrame("Button", nil, optionsFrame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", optionsFrame, "TOPRIGHT", -6, -6)

    MakeSectionHeading(optionsFrame, 24, -50, "General")

    local iconCheck = MakeCheck(optionsFrame, "WayBookOptIcon",
        "Show minimap button", 24, -74,
        MinimapShown, SetMinimapShown)

    local reverseCheck = MakeCheck(optionsFrame, "WayBookOptReverse",
        "Reverse sort order", 34, -400,
        SortDescending,
        function(v) WayBookDB.sortDescending = v end)
    reverseCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Reverse sort order")
        GameTooltip:AddLine(
            "Flips the list to Z to A. When grouped, this reverses both the group " ..
            "order and the labels inside each group.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    reverseCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local loginCheck = MakeCheck(optionsFrame, "WayBookOptLogin",
        "Clear arrow on login", 24, -98,
        ClearArrowOnLogin,
        function(v) WayBookDB.clearArrowOnLogin = v end)
    loginCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Clear arrow on login")
        GameTooltip:AddLine(
            "Starts each session with no arrow, whatever it was pointing at when " ..
            "you logged out.",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    loginCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Right column, under "Confirm deletions".
    local flashCheck = MakeCheck(optionsFrame, "WayBookOptArrowFlash",
        "Flash row on activate", 274, -98,
        ArrowFlash,
        function(v) WayBookDB.arrowFlash = v end)
    flashCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Flash row on activate")
        GameTooltip:AddLine(
            "Blinks a row blue when a double click sets the arrow on it.",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    flashCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local soundCheck = MakeCheck(optionsFrame, "WayBookOptArrowSound",
        "Play sound on activate", 274, -122,
        ArrowSound,
        function(v) WayBookDB.arrowSound = v end)
    soundCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Play sound on activate")
        GameTooltip:AddLine(
            "Plays a short click when a double click sets the arrow.",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    soundCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Swaps the zone/tag header and badge palette for Okabe & Ito's
    -- colorblind-safe six, rather than replacing the default outright,
    -- so anyone who prefers the original palette still can.
    local colorblindCheck = MakeCheck(optionsFrame, "WayBookOptColorblind",
        "Use colorblind-friendly colors", 24, -122,
        ColorblindMode,
        function(v)
            WayBookDB.colorblindMode = v
            WayBook:Refresh()
        end)
    colorblindCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Use colorblind-friendly colors")
        GameTooltip:AddLine(
            "Switches the zone/tag header colors to the Okabe-Ito palette, chosen to " ..
            "stay distinguishable under the common forms of color blindness.",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    colorblindCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local barCheck = MakeCheck(optionsFrame, "WayBookOptBar",
        "Collapse to text bar", 24, -146,
        AutoCollapseEnabled, SetAutoCollapse)
    barCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Collapse to text bar")
        GameTooltip:AddLine(
            "Puts a small draggable \"WayBook\" bar on screen that switches the " ..
            "list on and off. Click it to open the window, click it again to put " ..
            "the window away. Options, Export, Share and Edit stay where they are.",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    barCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local confirmCheck = MakeCheck(optionsFrame, "WayBookOptConfirmDelete",
        "Confirm deletions", 274, -74,
        ConfirmDeletions,
        function(v) WayBookDB.confirmDeletions = v end)
    confirmCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Confirm deletions")
        GameTooltip:AddLine(
            "Asks before the red minus removes a waypoint. Turn it off and the " ..
            "first click deletes. Either way the note, tags and visit history " ..
            "go too, and nothing comes back.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    confirmCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Middle column, level with "Sort by:".
    MakeSectionHeading(optionsFrame, 190, -256, "Group by:")

    -- Radios, same pattern as "Sort by:" below: the setter always writes its
    -- own mode regardless of the checkbox's own checked/unchecked state, and
    -- RefreshOptions() re-syncs every checkbox afterward so only the true
    -- match ends up ticked.
    local function GroupRadio(name, label, mode, y)
        return MakeCheck(optionsFrame, name, label, 200, y,
            function() return GroupMode() == mode end,
            function() SetGroupMode(mode) end)
    end

    local groupNoneCheck = GroupRadio("WayBookOptGroupNone", "None", "none", -280)

    local groupZoneCheck = GroupRadio("WayBookOptGroupZone", "By Zone", "zone", -304)

    local groupTagCheck = GroupRadio("WayBookOptGroupTag", "By Tag", "tag", -328)
    groupTagCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("By Tag")
        GameTooltip:AddLine(
            "Groups by every tag a waypoint has (right-click a row to manage its " ..
            "tags), so one with several tags shows under each of their headers. " ..
            "Anything untagged falls into its own Untagged header.",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    groupTagCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local groupFactionCheck = GroupRadio("WayBookOptGroupFaction", "By Faction", "faction", -352)

    MakeSectionHeading(optionsFrame, 335, -256, "Show in the list:")

    local labelCheck = MakeCheck(optionsFrame, "WayBookOptLabel",
        "Label", 345, -280, ShowLabel,
        function(v) SetColumn("showLabel", v) end)

    local zoneCheck = MakeCheck(optionsFrame, "WayBookOptZone",
        "Zone", 345, -304, ShowZone,
        function(v) SetColumn("showZone", v) end)

    -- Redundant while grouping by zone is on, so it goes flat and unclickable
    -- rather than sitting there ticked and doing nothing.
    local zoneCheckSync = zoneCheck.Sync
    local zoneCheckText = zoneCheck.Text or zoneCheck.text or _G["WayBookOptZoneText"]
    zoneCheck.Sync = function()
        zoneCheckSync()
        local grouping = GroupByZone()
        if grouping then zoneCheck:Disable() else zoneCheck:Enable() end
        if zoneCheckText then
            if grouping then
                zoneCheckText:SetTextColor(0.5, 0.5, 0.5)
            else
                zoneCheckText:SetTextColor(1, 0.82, 0)
            end
        end
    end
    zoneCheck:SetScript("OnEnter", function(self)
        if not GroupByZone() then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Zone")
        GameTooltip:AddLine(
            "Off because Group by Zone is on. The zone already appears on every " ..
            "header, so the column would only repeat it.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    zoneCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Not a text column: this gates whether tag badges draw under a row.
    local tagsCheck = MakeCheck(optionsFrame, "WayBookOptTags",
        "Tags", 345, -328, ShowTags,
        function(v) WayBookDB.showTags = v end)

    -- Redundant while grouping by tag is on, exactly like Zone above, so it
    -- gets the same flat-and-unclickable treatment.
    local tagsCheckSync = tagsCheck.Sync
    local tagsCheckText = tagsCheck.Text or tagsCheck.text or _G["WayBookOptTagsText"]
    tagsCheck.Sync = function()
        tagsCheckSync()
        local grouping = GroupByTag()
        if grouping then tagsCheck:Disable() else tagsCheck:Enable() end
        if tagsCheckText then
            if grouping then
                tagsCheckText:SetTextColor(0.5, 0.5, 0.5)
            else
                tagsCheckText:SetTextColor(1, 0.82, 0)
            end
        end
    end
    tagsCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Tags")
        if GroupByTag() then
            GameTooltip:AddLine(
                "Off because Group by Tag is on. A waypoint already appears " ..
                "under a header for every tag it has, so the badges would " ..
                "only repeat them.", 1, 1, 1, true)
        else
            GameTooltip:AddLine(
                "Shows each waypoint's tags as small badges under its row. " ..
                "Right-click a row to manage its tags.", 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    tagsCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local coordCheck = MakeCheck(optionsFrame, "WayBookOptCoords",
        "Coordinates", 432, -280, ShowCoords,
        function(v) SetColumn("showCoords", v) end)

    local visitCheck = MakeCheck(optionsFrame, "WayBookOptVisitCol",
        "Visits", 432, -304, ShowVisits,
        function(v) SetColumn("showVisits", v) end)

    local factionCheck = MakeCheck(optionsFrame, "WayBookOptFaction",
        "Faction", 345, -352, ShowFaction,
        function(v) SetColumn("showFaction", v) end)

    local factionCheckSync = factionCheck.Sync
    local factionCheckText = factionCheck.Text or factionCheck.text or _G["WayBookOptFactionText"]
    factionCheck.Sync = function()
        factionCheckSync()
        local grouping = GroupByFaction()
        if grouping then factionCheck:Disable() else factionCheck:Enable() end
        if factionCheckText then
            if grouping then
                factionCheckText:SetTextColor(0.5, 0.5, 0.5)
            else
                factionCheckText:SetTextColor(1, 0.82, 0)
            end
        end
    end
    factionCheck:SetScript("OnEnter", function(self)
        if not GroupByFaction() then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Faction")
        GameTooltip:AddLine(
            "Off because Group by Faction is on. The faction already appears on " ..
            "every header, so the column would only repeat it.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    factionCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local distCheck = MakeCheck(optionsFrame, "WayBookOptDistCol",
        "Distance", 432, -328, ShowDistance,
        function(v) SetColumn("showDistance", v) end)
    distCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Distance")
        GameTooltip:AddLine(
            "How far away each waypoint is, refreshed once a second while this " ..
            "window is open. A dash means another continent or an instance, where " ..
            "the game will not give out a position.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    distCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    MakeSectionHeading(optionsFrame, 24, -256, "Sort by:")

    -- Mutually exclusive, so each one just writes the mode and the others
    -- untick themselves when RefreshOptions re-syncs.
    local function SortRadio(name, label, mode, y)
        return MakeCheck(optionsFrame, name, label, 34, y,
            function() return SortMode() == mode end,
            function() WayBookDB.sortMode = mode end)
    end

    local sortLabelCheck  = SortRadio("WayBookOptSortLabel",  "Label",        "label",  -280)
    local sortVisitsCheck = SortRadio("WayBookOptSortVisits", "Visits",       "visits", -304)
    local sortRecentCheck = SortRadio("WayBookOptSortRecent", "Last visited", "recent", -328)
    local sortNearCheck   = SortRadio("WayBookOptSortNear",   "Nearest",      "distance", -352)
    local sortFactionCheck = SortRadio("WayBookOptSortFaction", "Faction", "faction", -376)
    sortNearCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Nearest")
        GameTooltip:AddLine(
            "Closest waypoint first, re-sorted once a second as you move. Grouped, " ..
            "whichever group holds your closest waypoint leads. Anything off the " ..
            "continent sits at the bottom.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    sortNearCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Bottom left. The master check sits under the heading and the three
    -- below it are indented, greying out when it is off.
    MakeSectionHeading(optionsFrame, 24, -444, "Auto-Tagging")

    local autoTagCheck = MakeCheck(optionsFrame, "WayBookOptAutoTag",
        "Auto-tag NPCs", 24, -468,
        AutoTagEnabled,
        function(v) WayBookDB.autoTag = v end)
    autoTagCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Auto-tag NPCs")
        GameTooltip:AddLine(
            "Tags a waypoint as you create it from a selected target. Only ever " ..
            "at that moment: nothing already in the book is retagged, and tags " ..
            "added this way can be removed like any other.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    autoTagCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- The same flat-and-unclickable treatment the Zone and Tags columns get,
    -- driven here by the master check rather than by a grouping mode.
    local function AutoTagSub(name, label, key, y, tip)
        local cb = MakeCheck(optionsFrame, name, label, 44, y,
            function() return Setting(key, true) end,
            function(v) WayBookDB[key] = v end)
        local baseSync = cb.Sync
        local cbText = cb.Text or cb.text or _G[name .. "Text"]
        cb.Sync = function()
            baseSync()
            local on = AutoTagEnabled()
            if on then cb:Enable() else cb:Disable() end
            if cbText then
                if on then
                    cbText:SetTextColor(1, 0.82, 0)
                else
                    cbText:SetTextColor(0.5, 0.5, 0.5)
                end
            end
        end
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(label)
            if AutoTagEnabled() then
                GameTooltip:AddLine(tip, 1, 1, 1, true)
            else
                GameTooltip:AddLine("Off because Auto-tag NPCs is off.", 1, 1, 1, true)
            end
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return cb
    end

    local autoRankCheck = AutoTagSub("WayBookOptAutoRank",
        "Rare/Elite", "autoTagRank", -492,
        "Tags Rare, Elite, or both, from the target's own classification.")

    local autoFactionCheck = AutoTagSub("WayBookOptAutoFaction",
        "Rep faction", "autoTagFaction", -516,
        "Tags the reputation the NPC belongs to, read off its tooltip, with any " ..
        "leading \"The\" dropped. Klaxxi, Tillers, Golden Lotus.")

    local autoProfCheck = AutoTagSub("WayBookOptAutoProfession",
        "Profession", "autoTagProfession", -540,
        "Tags what the NPC does, from the title under its name. Flight Master, " ..
        "Innkeeper, Quartermaster. The faction is stripped out first, so " ..
        "\"Tillers Quartermaster\" becomes Quartermaster.")

    local arriveSlider = MakeSlider(optionsFrame, "WayBookOptArrive",
        "Clear arrow within (yards)", 165, -201, 0, 60, 1,
        ArriveDistance,
        function(v)
            WayBookDB.arriveDistance = v
            StartWatching()
        end)
    arriveSlider:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Clear arrow on arrival")
        GameTooltip:AddLine(
            "Drops the arrow once you get this close. The waypoint itself is " ..
            "never removed. Set to 0 to switch this off.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    arriveSlider:SetScript("OnLeave", function() GameTooltip:Hide() end)

    MakeSectionHeading(optionsFrame, 190, -444, "Sizes")

    -- A stand-in list row under both sliders, so each can be judged against
    -- the thing it actually changes without looking over at the list. It is built
    -- from the same pieces a real row uses: the text goes through StyleFont, so
    -- RestyleAll resizes it with everything else, and the badge takes its font
    -- and height from BadgeFont/BadgeHeight exactly as the row badges do.
    -- Created with a font object, not bare. A FontString with no font set
    -- throws "Font not set" on the first SetText, which is why AcquireBadge
    -- applies BadgeFont before it ever assigns text.
    local previewText = optionsFrame:CreateFontString(nil, "ARTWORK",
        "GameFontNormalSmall")
    -- Centred on the window and width-bounded, under both sliders. Anchored
    -- from the left with no bound, it ran off the right edge of the window on
    -- Retail, whose default font is wider than MoP Classic's at the same point
    -- size. A width means a long row wraps inside the window instead.
    previewText:SetPoint("TOP", optionsFrame, "TOP", 0, -578)
    previewText:SetWidth(540)
    previewText:SetJustifyH("CENTER")
    previewText:SetText(K.COLOR_LABEL .. "Auctioneer Stormwind|r  -  " ..
        K.COLOR_COORDS .. "Stormwind City|r  -  " ..
        K.COLOR_COORDS .. "(58.2, 61.4)|r")
    StyleFont(previewText, "GameFontNormalSmall")

    local previewBadge = CreateFrame("Frame", nil, optionsFrame,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    previewBadge:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = K.BADGE_EDGE_SIZE,
        insets = { left = K.BADGE_INSET, right = K.BADGE_INSET,
                   top = K.BADGE_INSET, bottom = K.BADGE_INSET },
    })
    do
        local r, g, b = HexToRGB(K.COLOR_TAG)
        previewBadge:SetBackdropColor(r, g, b, 0.16)
        previewBadge:SetBackdropBorderColor(r, g, b, 0.8)
    end
    previewBadge.text = previewBadge:CreateFontString(nil, "ARTWORK")
    previewBadge.text:SetPoint("CENTER", previewBadge, "CENTER", 0, 0)
    previewBadge.text:SetFont(BadgeFont())
    previewBadge.text:SetTextColor(HexToRGB(K.COLOR_TAG))
    previewBadge.text:SetText("Auctioneer")
    -- Anchored under the text rather than at a fixed offset, so it slides down
    -- on its own as the list font grows, the way a real row's badges do, and
    -- stays centred under it.
    previewBadge:SetPoint("TOP", previewText, "BOTTOM", 0, -K.BADGE_ROW_GAP)

    -- Called by both sliders. The list font moves the text through RestyleAll,
    -- which cannot know about the badge, and the tag font moves nothing at all
    -- in this window unless something asks it to.
    local function RefreshPreview()
        previewBadge.text:SetFont(BadgeFont())
        previewBadge:SetSize(previewBadge.text:GetStringWidth() + K.BADGE_PADDING * 2,
            BadgeHeight())
    end
    RefreshPreview()

    local fontSlider = MakeSlider(optionsFrame, "WayBookOptFont",
        "List font size", 230, -472, K.MIN_LIST_FONT_SIZE, K.MAX_LIST_FONT_SIZE, 1,
        ListFontSize,
        function(v)
            WayBookDB.listFontSize = v
            RestyleAll()
            RefreshPreview()
            WayBook:Refresh()
        end)

    local tagSlider = MakeSlider(optionsFrame, "WayBookOptTagFont",
        "Tag size", 230, -518, K.MIN_TAG_FONT_SIZE, K.MAX_TAG_FONT_SIZE, 1,
        TagFontSize,
        function(v)
            WayBookDB.tagFontSize = v
            RefreshPreview()
            -- Refresh alone is enough for the list itself: badge fonts and pill
            -- heights are re-applied on every layout pass rather than only at
            -- creation, so pooled badges pick the new size up without a reload.
            WayBook:Refresh()
            if editFrame and editFrame:IsShown() and editFrame.RefreshChips then
                editFrame.RefreshChips()
            end
        end)
    tagSlider:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Tag size")
        GameTooltip:AddLine(
            "Point size for the tag badges under each row, and for the same " ..
            "badges in the Edit window. Separate from the list font so badges " ..
            "can stay smaller than the labels they sit under. 11 is the default.",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    tagSlider:SetScript("OnLeave", function() GameTooltip:Hide() end)
    fontSlider:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("List font size")
        GameTooltip:AddLine(
            "Point size for the waypoint list only. 13 is the default.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    fontSlider:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Five buttons along the foot of the window: three on the upper row, two
    -- on the lower one. Anchored to the window's bottom edge, so the lower row
    -- sits at the same height the main window's button row does.
    local function PageButton(label, w, point, x, y, onClick)
        local b = CreateFrame("Button", nil, optionsFrame, "UIPanelButtonTemplate")
        b:SetSize(w, 26)
        b:SetPoint(point, optionsFrame, point, x, y)
        b:SetText(label)
        ShrinkOnce(b:GetFontString(), K.BUTTON_FONT_DELTA + K.UI_FONT_DELTA)
        b:SetScript("OnClick", onClick)
        return b
    end

    -- Export, Waypoint Lists and Open Key Bindings share the upper row, so
    -- they are narrower than the 230 the lower row uses: three of those would
    -- not fit across the window.
    local exportBtn = PageButton("Export Waypoints", 155, "BOTTOMLEFT", 18, K.BUTTON_ROW_Y + 30,
        function() ToggleExport() end)
    exportBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Export Waypoints")
        GameTooltip:AddLine(
            "Every waypoint the search box currently matches, as /way lines ready " ..
            "to copy out. Clear the search first for the whole book. Ignores any " ..
            "collapsed groups either way.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    exportBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local listsBtn = PageButton("Waypoint Lists", 155, "BOTTOM", 0, K.BUTTON_ROW_Y + 30,
        function() Lists.Toggle() end)
    listsBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Waypoint Lists")
        GameTooltip:AddLine(
            "Lists you saved from a selection, as text to copy out, and a box to " ..
            "paste someone else's list into.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    listsBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Retail's Settings frame is tried first, and deliberately so. The legacy
    -- standalone KeyBindingFrame still exists on Retail, but loading it there
    -- throws inside Blizzard's own KeyBindingFrame_LoadCategories
    -- (Blizzard_BindingUI.lua:96 on 12.1.0), so probing for it before Settings
    -- guarantees an error on the client most likely to be running.
    --
    -- Every call is wrapped: a route that is present but broken has to fall
    -- through to the next one rather than surfacing as a WayBook error, which
    -- is exactly what the first version of this did.
    --
    -- Forever answers on that same first branch. It carries the Settings
    -- frame, and both legacy routes below have been removed there, so Settings
    -- is the only path on that client that can open anything.
    local function OpenKeyBindings()
        if Settings and Settings.OpenToCategory then
            local id = Settings.KEYBINDINGS_CATEGORY_ID
            if id and pcall(Settings.OpenToCategory, id) then return true end
            if pcall(Settings.OpenToCategory, "Keybindings") then return true end
        end
        -- Classic: the standalone frame is the only route, and it works there.
        -- Gone on Forever, so this line is dead on that client.
        if KeyBindingFrame_LoadUI and pcall(KeyBindingFrame_LoadUI) then
            if KeyBindingFrame and ShowUIPanel
                and pcall(ShowUIPanel, KeyBindingFrame) then
                return true
            end
        end
        if InterfaceOptionsFrame_OpenToCategory
            and pcall(InterfaceOptionsFrame_OpenToCategory, "Keybindings") then
            return true
        end
        return false
    end

    local keysBtn = PageButton("Open Key Bindings", 155, "BOTTOMRIGHT", -18, K.BUTTON_ROW_Y + 30, function()
        if not OpenKeyBindings() then
            Print("Could not open Key Bindings from here. Press Escape, then " ..
                "Options, then Key Bindings, and scroll to AddOns and WayBook.")
        end
    end)
    keysBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Open Key Bindings")
        GameTooltip:AddLine(
            "Jumps to the game's key bindings panel. WayBook's four bindings are " ..
            "under their own WayBook heading and none are bound out of the box: " ..
            "toggle the list, toggle these options, add a waypoint, clear the arrow.",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    keysBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local resetBtn = PageButton("Restore window", 230, "BOTTOMLEFT", 18, K.BUTTON_ROW_Y, function()
        WayBookDB.point = nil
        WayBookDB.size = nil
        frame:SetSize(K.FRAME_WIDTH, K.FRAME_HEIGHT)
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end)
    resetBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Restore window")
        GameTooltip:AddLine("Puts the main window back in the middle of the screen.",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    resetBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local defaultsBtn = PageButton("Restore defaults", 230, "BOTTOMRIGHT", -18, K.BUTTON_ROW_Y, nil)
    defaultsBtn:SetScript("OnClick", function()
        WayBookDB.arriveDistance = K.DEFAULT_ARRIVE_DISTANCE
        WayBookDB.listFontSize   = K.DEFAULT_LIST_FONT_SIZE
        WayBookDB.tagFontSize    = K.DEFAULT_TAG_FONT_SIZE
        WayBookDB.sortDescending = false
        WayBookDB.clearArrowOnLogin = true
        WayBookDB.confirmDeletions  = true
        WayBookDB.arrowFlash = true
        WayBookDB.arrowSound = true
        WayBookDB.colorblindMode = false
        WayBookDB.showLabel      = true
        WayBookDB.showZone       = false
        WayBookDB.showTags       = false
        WayBookDB.showCoords     = false
        WayBookDB.showVisits     = false
        WayBookDB.showDistance   = false
        WayBookDB.showFaction    = false
        WayBookDB.sortMode       = "label"
        WayBookDB.autoTag           = true
        WayBookDB.autoTagRank       = true
        WayBookDB.autoTagFaction    = true
        WayBookDB.autoTagProfession = true
        WayBookDB.collapsed      = nil
        WayBookDB.zoneColumnPreGroup = nil
        WayBookDB.tagColumnPreGroup  = nil
        SetGroupMode("zone")
        SetMinimapShown(true)
        SetAutoCollapse(false)
        RestyleAll()
        StartWatching()
        RefreshOptions()
        RefreshMainControls()
        WayBook:Refresh()
        Print("Options restored to defaults. Notes, tags and tag definitions were left alone.")
    end)

    -- Version and license, small and greyed, above the button rows.
    -- The version is read back out of the TOC rather than written here, so a
    -- release bump stays a one-file edit and this line can never go stale.
    -- The license is a literal on purpose: GetAddOnMetadata only returns
    -- Blizzard's own standard fields plus anything prefixed "X-", and
    -- "## License" is neither, so asking for it would just come back nil.
    -- Not registered in the styled table below, so the list font-size slider
    -- leaves it alone - it is chrome, not list content.
    local GetMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local version = GetMeta and GetMeta("WayBook", "Version") or "?"
    local footer = optionsFrame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    GrowOnce(footer)
    footer:SetPoint("BOTTOMLEFT", optionsFrame, "BOTTOMLEFT", 18, K.BUTTON_ROW_Y + 60)
    footer:SetText("WayBook v" .. version .. "  |  MIT License")

    -- A flat list. RefreshOptions walks it and calls each control's Sync.
    optionsFrame.optionControls = {
        iconCheck, groupNoneCheck, groupZoneCheck, groupTagCheck, groupFactionCheck,
        reverseCheck, loginCheck, colorblindCheck, barCheck, confirmCheck,
        flashCheck, soundCheck,
        labelCheck, tagsCheck, zoneCheck, coordCheck, visitCheck, distCheck, factionCheck,
        sortLabelCheck, sortVisitsCheck, sortRecentCheck, sortNearCheck, sortFactionCheck,
        autoTagCheck, autoRankCheck, autoFactionCheck, autoProfCheck,
        arriveSlider, fontSlider, tagSlider,
    }
end

-- A numeric loop rather than ipairs. A control that is nil, left behind by a
-- setting that has since been dropped, ends an ipairs walk at that index and
-- silently leaves every control after it unsynced.
function RefreshOptions()
    if not optionsFrame or not optionsFrame.optionControls then return end
    local list = optionsFrame.optionControls
    for i = 1, #list do
        local control = list[i]
        if control and control.Sync then control.Sync() end
    end
end

-- Same job as RefreshOptions, for the main window's own group-by row. Kept
-- separate rather than folded in because the two frames are built at
-- different times and either can exist without the other.
function RefreshMainControls()
    if not frame or not frame.controls then return end
    local list = frame.controls
    for i = 1, #list do
        local control = list[i]
        if control and control.Sync then control.Sync() end
    end
end

-- Shows the Options window over the list, or puts it away if it is already
-- up. /wb options and the "Toggle options" binding both come through here.
function ToggleOptions()
    if not optionsFrame then return end
    if optionsFrame:IsShown() then
        optionsFrame:Hide()
    else
        RefreshOptions()
        optionsFrame:Show()
        optionsFrame:Raise()
    end
end

--------------------------------------------------------------------------
-- Collapse bar
--
-- Optional (Options: "Collapse to text bar"). When on, a small draggable
-- "WayBook" bar sits on screen and clicking it switches the main window on
-- and off. The window reopens anchored at whichever of its corners sits
-- nearest the bar, so it grows toward the middle of the screen rather than
-- off the nearest edge.
--
-- Was hover-driven until 1.27.0: the bar expanded on mouseover and a ticker
-- polling IsMouseOver() on every window decided when the mouse had left the
-- whole interface, because plain OnLeave fires as soon as the cursor moves
-- onto any child widget. A click toggle needs none of that, so the ticker,
-- its delay timer and the borrowed-frame list all went with it.
--------------------------------------------------------------------------

-- Set only for the duration of a collapse, and read by the main frame's own
-- OnHide. Collapsing is not closing: the list folds away to the bar while
-- Options, Export, Share and Edit stay exactly where they are, to be closed
-- by hand when the user is done with them. Closing the main window yourself
-- still takes all four with it, which is what 1.24.1 added the cascade for.
local collapsingToBar = false

local function CollapseToBar()
    if not AutoCollapseEnabled() then return end
    if frame then
        collapsingToBar = true
        frame:Hide()
        collapsingToBar = false
    end
end

-- The window goes back exactly where it was last left. It used to be parked
-- against whichever corner of the bar was nearest, which meant dragging the
-- bar dragged the window's home with it.
local function RestoreFramePosition()
    if not frame then return end
    if WayBookDB.size then
        local w, h = unpack(WayBookDB.size)
        if w and h then
            -- Clamped to today's limits. A size saved by an older build can sit
            -- under the current minimum, and StartSizing enforces the floor the
            -- instant the grip is grabbed, which reads as the window leaping
            -- open rather than following the mouse.
            w = math.max(K.MIN_FRAME_WIDTH,  math.min(K.MAX_FRAME_WIDTH,  w))
            h = math.max(K.MIN_FRAME_HEIGHT, math.min(K.MAX_FRAME_HEIGHT, h))
            frame:SetSize(w, h)
        end
    end
    frame:ClearAllPoints()
    if WayBookDB.point then
        local point, relPoint, x, y = unpack(WayBookDB.point)
        frame:SetPoint(point, UIParent, relPoint, x, y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

local function ExpandFromBar()
    if not AutoCollapseEnabled() then return end
    if frame and not frame:IsShown() then
        RestoreFramePosition()
        frame:Show()
    end
end

-- The bar is a switch: one click opens the list, the next puts it away.
local function ToggleFromBar()
    if not AutoCollapseEnabled() then return end
    if frame and frame:IsShown() then
        CollapseToBar()
    else
        ExpandFromBar()
    end
end

local function BuildBarUI()
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil

    barFrame = CreateFrame("Frame", "WayBookBarFrame", UIParent, template)
    barFrame:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    barFrame:SetBackdropColor(0, 0, 0, 0.6)
    barFrame:SetBackdropBorderColor(1, 1, 1, 0.8)
    barFrame:SetMovable(true)
    barFrame:EnableMouse(true)
    barFrame:RegisterForDrag("LeftButton")
    -- Dragging and clicking share the left button, and a drag still ends with
    -- an OnMouseUp. Without this the bar would toggle every time it was moved.
    local draggedThisClick = false
    barFrame:SetScript("OnDragStart", function(self)
        draggedThisClick = true
        self:StartMoving()
    end)
    barFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        WayBookDB.barPoint = { point, relPoint, x, y }
    end)
    barFrame:SetClampedToScreen(true)
    barFrame:SetFrameStrata("MEDIUM")
    barFrame:Hide()

    local text = barFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    text:SetPoint("CENTER", barFrame, "CENTER", 0, 0)
    text:SetText("WayBook")
    GrowOnce(text)
    barFrame:SetSize(text:GetStringWidth() + K.BAR_PADDING * 2,
        text:GetStringHeight() + K.BAR_PADDING)

    barFrame:SetScript("OnMouseUp", function(_, button)
        if draggedThisClick then
            draggedThisClick = false
            return
        end
        if button == "LeftButton" then ToggleFromBar() end
    end)

    barFrame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("WayBook")
        GameTooltip:AddLine("Click to open the list, click again to put it away.",
            1, 1, 1, true)
        GameTooltip:AddLine("Drag to move the bar.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    barFrame:SetScript("OnLeave", function() GameTooltip:Hide() end)

    if WayBookDB.barPoint then
        local point, relPoint, x, y = unpack(WayBookDB.barPoint)
        barFrame:ClearAllPoints()
        barFrame:SetPoint(point, UIParent, relPoint, x, y)
    else
        barFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -200)
    end

    if AutoCollapseEnabled() then barFrame:Show() end
end

--------------------------------------------------------------------------
-- Main window
--------------------------------------------------------------------------

local function BuildUI()
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil

    frame = CreateFrame("Frame", "WayBookFrame", UIParent, template)
    frame:SetSize(K.FRAME_WIDTH, K.FRAME_HEIGHT)
    frame:SetBackdrop({
        bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    AddOpaqueBackground(frame)
    -- Without this, the main window sits at the default "MEDIUM" strata, where
    -- most other addon windows also sit - a tie resolved by whichever last got
    -- raised, not by which one the player is actually looking at. A distinctly
    -- higher strata wins regardless, same reasoning as Export needing
    -- FULLSCREEN_DIALOG over the main window.
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    -- SetResizeBounds, not the older SetMinResize/SetMaxResize pair, which this
    -- client no longer has. The minimums are what the list, the search row and
    -- the button row need.
    frame:SetResizable(true)
    if frame.SetResizeBounds then
        frame:SetResizeBounds(K.MIN_FRAME_WIDTH, K.MIN_FRAME_HEIGHT,
            K.MAX_FRAME_WIDTH, K.MAX_FRAME_HEIGHT)
    end
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        WayBookDB.point = { point, relPoint, x, y }
    end)
    frame:SetClampedToScreen(true)
    frame:Hide()

    tinsert(UISpecialFrames, "WayBookFrame")

    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    GrowOnce(title)
    title:SetPoint("TOP", frame, "TOP", 0, -16)
    title:SetText("WayBook")

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -6)

    -- Labelled buttons along the bottom: two pinned left, two pinned right.
    local function TextButton(label, anchor, relPoint, x, tipTitle, tipBody, onClick, binding, width)
        local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        b:SetSize(width or K.BUTTON_WIDTH, K.BUTTON_HEIGHT)
        b:SetPoint(anchor, frame, relPoint, x, K.BUTTON_ROW_Y)
        b:SetText(label)
        ShrinkOnce(b:GetFontString(), K.BUTTON_FONT_DELTA + K.UI_FONT_DELTA)
        b:SetScript("OnClick", onClick)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(tipTitle)
            if tipBody then GameTooltip:AddLine(tipBody, 1, 1, 1, true) end
            -- Read live rather than cached, so rebinding shows up immediately.
            local key = binding and GetBindingKey(binding)
            if key then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("Bound to " .. GetBindingText(key), 0.6, 0.8, 1)
            elseif binding then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("Not bound. Key Bindings, AddOns, WayBook.", 0.6, 0.6, 0.6)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return b
    end

    local addBtn = TextButton("Add Waypoint", "BOTTOMLEFT", "BOTTOMLEFT", 18,
        "Add Waypoint",
        "With a target selected, saves your position labeled with its name. With no " ..
        "target, saves your position and asks you to name it.",
        AddTargetWaypoint, "WAYBOOK_ADD_TARGET", 115)

    TextButton("Options", "BOTTOMLEFT", "BOTTOMLEFT", 145,
        "Options",
        "Everything WayBook can be set to. Opens over the list.",
        function() ToggleOptions() end, "WAYBOOK_TOGGLE_OPTIONS", 115)

    local clearBtn = TextButton("Clear Arrow", "BOTTOMRIGHT", "BOTTOMRIGHT", -18,
        "Clear Arrow",
        "Drops the crazy arrow's target. Waypoints are untouched.",
        ClearArrow, "WAYBOOK_CLEAR_ARROW", 115)

    -- Save List sits between the Options button and Clear Arrow. Enabled only
    -- while something is selected, which selection.OnChange keeps true: the
    -- selection never touches this button itself.
    local saveBtn = TextButton("Save List", "BOTTOMRIGHT", "BOTTOMRIGHT", -145,
        "Save List", nil, function() Lists.PromptSave() end, nil, 115)
    saveBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Save List")
        GameTooltip:AddLine(
            "Saves the selected waypoints as a named list you can copy out as " ..
            "text and give to another WayBook user.", 1, 1, 1, true)
        if not self:IsEnabled() then
            GameTooltip:AddLine("Select one or more waypoints first. Click a row, " ..
                "and shift-click to extend the selection.", 1, 0.6, 0.4, true)
        end
        GameTooltip:Show()
    end)
    selection.OnChange = function()
        saveBtn:SetEnabled(next(selection.ids) ~= nil)
    end
    selection.OnChange()

    -- SearchBoxTemplate brings its own magnifier, placeholder string and clear
    -- button. Auctionator, WeakAuras and Journalator all use it on this client,
    -- so it is present in MoP Classic's FrameXML. Deliberately left at the stock
    -- font size: it is a fixed-height widget, and only list contents follow the
    -- font slider.
    searchBox = CreateFrame("EditBox", "WayBookSearchBox", frame, "SearchBoxTemplate")
    searchBox:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -40)
    searchBox:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -22, -40)
    searchBox:SetHeight(K.SEARCH_BOX_HEIGHT)
    searchBox:SetAutoFocus(false)
    searchBox:SetMaxLetters(60)
    if searchBox.Instructions then
        searchBox.Instructions:SetText("Search labels, zones and notes")
    end

    -- Hooked rather than set, so the template's own handler still runs and keeps
    -- the placeholder and the clear button in step. The clear button writes an
    -- empty string, which comes back through here and drops the filter.
    searchBox:HookScript("OnTextChanged", function(self)
        SetSearchQuery(self:GetText())
        WayBook:Refresh()
    end)
    searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    searchBox:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
    end)

    -- Group-by radios and a sort-direction toggle, mirroring the same two
    -- settings in Options rather than replacing them. Both sets stay ticked
    -- in step because MakeCheck's OnClick calls RefreshOptions() and
    -- RefreshMainControls(), so a click in either panel re-syncs the other.
    local function MainGroupRadio(name, label, mode, x)
        return MakeCheck(frame, name, label, x, K.GROUP_ROW_Y,
            function() return GroupMode() == mode end,
            function() SetGroupMode(mode) end)
    end

    local groupNoneCheck = MainGroupRadio("WayBookGroupNone", "None",    "none", 16)
    local groupZoneCheck = MainGroupRadio("WayBookGroupZone", "By Zone", "zone", 78)
    local groupTagCheck  = MainGroupRadio("WayBookGroupTag",  "By Tag",  "tag",  158)
    local groupFactionCheck = MainGroupRadio("WayBookGroupFaction", "By Faction", "faction", 228)

    -- Anchored to the frame's right edge rather than to the last radio, so a
    -- longer label in some future locale pushes nothing off the panel.
    --
    -- UI-SortArrow is one downward arrow; the ascending state flips it by
    -- swapping the texture's top and bottom coords instead of needing a
    -- second asset. The 0.5625 right coord and the highlight texture are both
    -- Altoholic's own numbers for this texture (Templates/SortButton.xml),
    -- which is where it was confirmed present on this client.
    local sortDirBtn = CreateFrame("Button", "WayBookSortDir", frame)
    sortDirBtn:SetSize(22, 22)
    sortDirBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -30, K.GROUP_ROW_Y - 1)
    sortDirBtn:SetHighlightTexture(
        "Interface\\PaperDollInfoFrame\\UI-Character-Tab-Highlight", "ADD")

    local sortArrow = sortDirBtn:CreateTexture(nil, "ARTWORK")
    sortArrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
    sortArrow:SetSize(13, 12)
    sortArrow:SetPoint("CENTER", sortDirBtn, "CENTER", 0, 0)

    sortDirBtn.Sync = function()
        if SortDescending() then
            sortArrow:SetTexCoord(0, 0.5625, 1, 0)
        else
            sortArrow:SetTexCoord(0, 0.5625, 0, 1)
        end
    end

    sortDirBtn:SetScript("OnClick", function()
        WayBookDB.sortDescending = not SortDescending()
        RefreshOptions()
        RefreshMainControls()
        WayBook:Refresh()
    end)
    sortDirBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Reverse sort order")
        GameTooltip:AddLine(
            ("Currently %s. This flips whichever sort is active - set that " ..
             "under Options."):format(SortDescending() and "reversed" or "normal"),
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    sortDirBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Expand-all and collapse-all, sitting left of the sort arrow in that
    -- reading order. The glyphs are the same plain "+" and "-" the group
    -- headers already use, so these read as "do that to every header at once"
    -- rather than as new iconography needing its own explanation.
    --
    -- Disabled rather than hidden when grouping is off: a row of controls that
    -- rearranges itself as settings change is harder to aim at than one that
    -- simply greys out. Enable/Disable rather than SetEnabled, which is not on
    -- every widget on this client.
    local function MakeFoldAll(name, glyph, collapse, tipTitle, tipBody, x)
        local b = CreateFrame("Button", name, frame)
        b:SetSize(22, 22)
        b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", x, K.GROUP_ROW_Y - 1)
        b:SetHighlightTexture(
            "Interface\\PaperDollInfoFrame\\UI-Character-Tab-Highlight", "ADD")

        local label = b:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        label:SetPoint("CENTER", b, "CENTER", 0, 0)
        label:SetText(glyph)
        GrowOnce(label)

        b.Sync = function()
            if GroupMode() == "none" then
                b:Disable()
                label:SetTextColor(0.5, 0.5, 0.5)
            else
                b:Enable()
                label:SetTextColor(1, 0.82, 0)
            end
        end

        b:SetScript("OnClick", function()
            -- `display` carries a header line for every group whether that
            -- group is folded or not, so it is already the authoritative list
            -- of what is on screen and needs no rebuild to walk.
            for _, line in ipairs(display) do
                if line.kind == "header" then
                    SetCollapsed(line.groupKey, collapse)
                end
            end
            WayBook:Refresh()
        end)

        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(tipTitle)
            GameTooltip:AddLine(tipBody, 1, 1, 1, true)
            if GroupMode() == "none" then
                GameTooltip:AddLine("Needs a grouping - set one on the left.", 1, 0.3, 0.3, true)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return b
    end

    local expandAllBtn = MakeFoldAll("WayBookExpandAll", "+", false,
        "Expand all", "Opens every group in the list.", -74)
    local collapseAllBtn = MakeFoldAll("WayBookCollapseAll", "-", true,
        "Collapse all", "Folds every group down to its header.", -52)

    frame.controls = {
        groupNoneCheck, groupZoneCheck, groupTagCheck, groupFactionCheck, sortDirBtn,
        expandAllBtn, collapseAllBtn,
    }

    countText = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    GrowOnce(countText)
    countText:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -96)
    countText:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -34, -96)
    countText:SetJustifyH("LEFT")

    scrollFrame = CreateFrame("ScrollFrame", "WayBookScroll", frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -114)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -34, K.PAGE_BOTTOM)

    content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(K.FRAME_WIDTH - 56, 1)
    scrollFrame:SetScrollChild(content)

    -- Empty space below the last row belongs to the scroll frame, not to
    -- content (which is only as tall as the rows), so a click there lands
    -- here. Rows and headers are children with their own mouse handling, so
    -- this only hears clicks that missed all of them.
    scrollFrame:EnableMouse(true)
    scrollFrame:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" then selection.Clear() end
    end)

    -- Resize grip, tucked into the corner to the right of Clear Arrow so the
    -- two never overlap.
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    -- Re-anchored to its own top-left corner before any resize. A window that
    -- has never been dragged is anchored CENTER to UIParent, and sizing from
    -- the bottom-right against a center anchor sends the corner off by the
    -- distance between the two, which threw the window down the screen on the
    -- first grab. Dragging it used to be what fixed this, because StartMoving
    -- leaves a corner anchor behind.
    local function PinToCorner()
        local left, top = frame:GetLeft(), frame:GetTop()
        if not (left and top) then return end
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end

    local function SaveGeometry()
        WayBookDB.size = { frame:GetWidth(), frame:GetHeight() }
        local point, _, relPoint, x, y = frame:GetPoint()
        if point then WayBookDB.point = { point, relPoint, x, y } end
    end

    local sizing = false
    grip:SetScript("OnMouseDown", function()
        PinToCorner()
        sizing = true
        frame:StartSizing("BOTTOMRIGHT")
    end)
    local function StopSizing()
        if not sizing then return end
        sizing = false
        frame:StopMovingOrSizing()
        SaveGeometry()
    end
    grip:SetScript("OnMouseUp", StopSizing)
    -- Backstop. The cursor leaves the grip as soon as the window stops keeping
    -- up with it, and a release off the button would otherwise never reach the
    -- handler above, leaving the window stuck to the mouse.
    frame:SetScript("OnMouseUp", StopSizing)

    -- The scroll child's width is frozen at whatever it was built with, so it
    -- is recomputed here.
    frame:SetScript("OnSizeChanged", function(self)
        if content then content:SetWidth(self:GetWidth() - 56) end
        if self:IsShown() then WayBook:Refresh() end
    end)

    -- Escape closes the frame through UISpecialFrames without going via Toggle,
    -- so keep the saved state in sync from the frame's own handlers.
    frame:SetScript("OnShow", function(self)
        self:Raise()
        WayBookDB.shown = true
        -- Settings can move while this window is hidden, so re-tick the
        -- option controls and the group-by row rather than trusting their last
        -- state.
        RefreshOptions()
        RefreshMainControls()
        WayBook:Refresh()
    end)
    frame:SetScript("OnHide", function(self)
        -- A window hidden mid-drag would otherwise come back still sizing.
        StopSizing()
        WayBookDB.shown = false
        -- Captured on the way out as well as on drag stop, so a window moved
        -- by anything other than a drag still comes back where it was left.
        local point, _, relPoint, x, y = self:GetPoint()
        if point then WayBookDB.point = { point, relPoint, x, y } end
        -- Drop the filter on the way out. Reopening to a book that is still
        -- hiding most of itself reads as waypoints having gone missing.
        if searchBox then
            searchBox:SetText("")
            searchBox:ClearFocus()
        end
        UpdateDistanceTicker()
        -- Closing the book closes everything it opened - a stray Options,
        -- Export, Share or Edit window left on screen with no main list
        -- behind it doesn't make sense, however it got there.
        --
        -- Skipped while collapsing to the bar. That is the list getting out
        -- of the way, not the user closing anything, and taking a window they
        -- are part way through using with it made the bar unusable for
        -- anything except browsing the list.
        if not collapsingToBar then
            if optionsFrame then optionsFrame:Hide() end
            if exportFrame then exportFrame:Hide() end
            if shareFrame then shareFrame:Hide() end
            if editFrame then editFrame:Hide() end
        end
    end)

    RestoreFramePosition()
end

-- The frame's own OnShow/OnHide handlers record the state.
function Toggle()
    if not frame then return end
    if frame:IsShown() then frame:Hide() else frame:Show() end
end

-- LibDataBroker and LibDBIcon are embedded in Libs\, so the button is always
-- available. They used to arrive courtesy of TomTom, which is why the guards
-- below exist at all; they stay because a LibStub lookup that quietly skips the
-- button beats an error on a client where an embed failed to load.
local function SetupMinimapButton()
    local ldb = LibStub and LibStub("LibDataBroker-1.1", true)
    local icon = LibStub and LibStub("LibDBIcon-1.0", true)
    if not (ldb and icon) then return end

    WayBookDB.minimap = WayBookDB.minimap or {}

    local launcher = ldb:NewDataObject("WayBook", {
        type = "launcher",
        icon = "Interface\\Icons\\INV_Misc_Map_01",
        OnClick = function(_, button)
            if button == "RightButton" then ToggleOptions() else Toggle() end
        end,
        OnTooltipShow = function(tt)
            tt:AddLine("WayBook")
            tt:AddLine("Left-click to open your waypoint list", 1, 1, 1)
            tt:AddLine("Right-click for options", 1, 1, 1)
        end,
    })

    icon:Register("WayBook", launcher, WayBookDB.minimap)
end

--------------------------------------------------------------------------
-- Init
--------------------------------------------------------------------------

WayBook:RegisterEvent("PLAYER_LOGIN")
WayBook:RegisterEvent("PLAYER_LOGOUT")
WayBook:SetScript("OnEvent", function(_, event)
    -- The arrow's position and lock state live in the arrow module's frame, so
    -- they are copied into the saved table on the way out.
    if event == "PLAYER_LOGOUT" then
        if WayBookArrow and WayBookDB then
            WayBookDB.arrowPoint, WayBookDB.arrowX, WayBookDB.arrowY = WayBookArrow:GetPoint()
            WayBookDB.arrowLocked = WayBookArrow:IsLocked()
        end
        return
    end

    WayBookDB = WayBookDB or {}
    WayBookDB.notes = WayBookDB.notes or {}

    -- Every label grew 3pt in this version. Carry a saved size along with it
    -- once, so a list set before the change comes back in proportion.
    if not WayBookDB.fontBumped then
        if WayBookDB.listFontSize then
            WayBookDB.listFontSize = math.min(K.MAX_LIST_FONT_SIZE,
                WayBookDB.listFontSize + K.UI_FONT_DELTA)
        end
        if WayBookDB.tagFontSize then
            WayBookDB.tagFontSize = math.min(K.MAX_TAG_FONT_SIZE,
                WayBookDB.tagFontSize + K.UI_FONT_DELTA)
        end
        WayBookDB.fontBumped = true
    end

    -- The font setting used to be a relative offset. Fold any saved offset into
    -- an absolute point size and drop the old key.
    if WayBookDB.fontAdjust ~= nil then
        if WayBookDB.listFontSize == nil then
            WayBookDB.listFontSize = math.max(K.MIN_LIST_FONT_SIZE,
                math.min(K.MAX_LIST_FONT_SIZE, K.DEFAULT_LIST_FONT_SIZE + WayBookDB.fontAdjust))
        end
        WayBookDB.fontAdjust = nil
    end

    -- Left behind by the checkbox this setting used to have. The "Clear arrow
    -- within" slider does the whole job now, so the key is dropped rather than
    -- migrated.
    WayBookDB.keepOnArrival = nil

    StoreBuildPins()

    if WayBookArrow then
        if WayBookDB.arrowPoint then
            WayBookArrow:RestorePoint(WayBookDB.arrowPoint, WayBookDB.arrowX, WayBookDB.arrowY)
        end
        if WayBookDB.arrowLocked ~= nil then
            WayBookArrow:SetLocked(WayBookDB.arrowLocked)
        end
    end

    -- A second grouping axis (first Category in 1.21.0, then Tag in 1.22.0)
    -- meant the old boolean had to become one of several named states, the
    -- same way the old relative font offset above became an absolute size:
    -- fold it once, then drop the old key.
    if WayBookDB.groupBy == nil then
        WayBookDB.groupBy = (WayBookDB.groupByZone == false) and "none" or "zone"
        WayBookDB.groupByZone = nil
    elseif WayBookDB.groupBy == "category" then
        WayBookDB.groupBy = "tag"
    end

    -- 1.21.0 shipped a single free-text category, superseded by several
    -- reusable tags per waypoint. Each old category becomes
    -- a one-tag array and a tag definition, then the old table is gone.
    if WayBookDB.categories then
        for key, category in pairs(WayBookDB.categories) do
            local canonical = DefineTag(category)
            if canonical then
                WayBookDB.tags = WayBookDB.tags or {}
                WayBookDB.tags[key] = { canonical }
            end
        end
        WayBookDB.categories = nil
    end
    if WayBookDB.showCategory ~= nil then
        WayBookDB.showTags = WayBookDB.showCategory
        WayBookDB.showCategory = nil
    end
    WayBookDB.categoryColumnPreGroup = nil

    -- Runs after the category migration above, which writes tags under the old
    -- key format that the import looks for.
    if not WayBookDB.tomtomImported then
        ImportFromTomTom()
    end

    -- The auto-tagger used to write the detected reputation faction into the tag
    -- list. Move each one into the faction field. A waypoint carrying two faction
    -- names is left alone, since guessing which one is the faction would be worse
    -- than leaving both as tags. Works on the raw tables because they are keyed
    -- by NoteKey strings and there is no uid to rebuild from them.
    -- Held back until the reputation pane has something in it. The set is
    -- empty on a login where the client has not filled it yet, and marking the
    -- migration done against an empty set would retire it without moving
    -- anything. An untouched flag means it runs again next login.
    if not WayBookDB.factionsFromTags and next(AutoTag.KnownFactionNames()) then
        local factionNames = AutoTag.KnownFactionNames()
        local moved = 0
        for key, tags in pairs(WayBookDB.tags or {}) do
            local hasFaction = WayBookDB.factions and WayBookDB.factions[key]
            if not hasFaction then
                local found, foundAt, count = nil, nil, 0
                for i, t in ipairs(tags) do
                    if factionNames[t] then
                        found, foundAt, count = t, i, count + 1
                    end
                end
                if count == 1 then
                    WayBookDB.factions = WayBookDB.factions or {}
                    WayBookDB.factions[key] = found
                    table.remove(tags, foundAt)
                    if #tags == 0 then WayBookDB.tags[key] = nil end
                    moved = moved + 1
                end
            end
        end
        PruneUnusedTagDefinitions()
        WayBookDB.factionsFromTags = true
        if moved > 0 then
            Print(("Moved the faction out of the tags on %d waypoint%s."):format(
                moved, moved == 1 and "" or "s"))
        end
    end

    -- Catches whatever accumulated before 1.25.1 wired PruneUnusedTagDefinitions
    -- into ToggleTag/DeleteWaypoint - existing profiles can carry a long tail of
    -- test tags nothing ever cleaned up. Also just cheap to re-check every login.
    PruneUnusedTagDefinitions()

    -- Existing profiles can have grouping and the Zone column switched on at
    -- once, so reconcile them before the first draw.
    SyncZoneColumn(GroupByZone())

    -- A new build moves the window's controls around and can raise the window's
    -- minimum size, so a geometry saved by the previous one no longer holds the
    -- layout. Size and position go back to the defaults once per version.
    do
        local GetMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
        local version = GetMeta and GetMeta("WayBook", "Version")
        if version and WayBookDB.layoutVersion ~= version then
            WayBookDB.size  = nil
            WayBookDB.point = nil
            WayBookDB.layoutVersion = version
        end
    end

    BuildUI()
    BuildOptionsWindow()
    BuildExportUI()
    Lists.Build()
    BuildShareUI()
    BuildEditUI()
    BuildBarUI()
    SetupMinimapButton()

    -- WayBookDB.tab is left behind by older builds and no longer read. Cleared
    -- rather than migrated, since nothing restores it now.
    WayBookDB.tab = nil

    if WayBookDB.shown then
        frame:Show()
    end

    -- The arrow module starts with no target, so this has nothing to do today.
    -- It stays, and so does the setting behind it, so that an arrow which one
    -- day survives a reload still honors "Clear arrow on login". No delay is
    -- needed any more: nothing else restores a target during login.
    if ClearArrowOnLogin() then
        ClearArrow()
    end
end)

--------------------------------------------------------------------------
-- Typing a waypoint in: /wb <zone> <x> <y> [title]
--
-- Every other way of making a waypoint puts it where the player is standing.
-- This is the one that makes it somewhere else, so the place has to be named,
-- and a name has to be turned into a uiMapID before StoreAdd can take it.
--
-- The name table comes from hbd.mapData, which already carries every map's
-- name, type and parent. It is built the first time a name is resolved and
-- kept after that. A few thousand entries is cheap once and wasteful on every
-- login by someone who never types a zone name.
--
-- Only Zone, Continent and Micro maps go in. The rest are dungeons, orphans
-- and scenery, and each one is another way for a typed name to match
-- something nobody meant.
--
-- Several zone names repeat across expansions, so one name can own more than
-- one map. Those get a second name that tells them apart the way a person
-- would, Name:ParentName, and Name:<mapID> when two share a parent as well.
-- Nothing is ever picked silently from several: the message lists the
-- candidates and the user types one of them.
--
-- The two locals below are the only file-scope names this adds. The table, the
-- parsing helpers and the limits live inside the block.
--------------------------------------------------------------------------

local ResolveZoneName, HandleWaypointCommand

do
    local MAX_LISTED = 7

    local lookup   -- built on first use: { entries = {...}, byFull = {...}, bareDupes = {...} }

    -- Case and spaces carry no meaning when typing a zone, so "dusk wood" and
    -- "Duskwood" are the same key.
    local function Normalize(text)
        return (text:lower():gsub("%s+", ""))
    end

    local function BuildLookup()
        local ok = {
            [Enum.UIMapType.Zone]      = true,
            [Enum.UIMapType.Continent] = true,
            [Enum.UIMapType.Micro]     = true,
        }

        -- Group by name first; a name is a duplicate only once the whole
        -- table has been seen.
        local byName = {}
        for id, data in pairs(hbd.mapData) do
            if type(data) == "table" and data.name and data.name ~= "" and ok[data.mapType] then
                local key = Normalize(data.name)
                byName[key] = byName[key] or {}
                table.insert(byName[key], id)
            end
        end

        local entries, byFull, bareDupes = {}, {}, {}

        local function Add(nameKey, fullKey, display, id)
            local e = { nameKey = nameKey, fullKey = fullKey, display = display, id = id }
            entries[#entries + 1] = e
            byFull[fullKey] = e
        end

        for nameKey, ids in pairs(byName) do
            if #ids == 1 then
                Add(nameKey, nameKey, hbd.mapData[ids[1]].name, ids[1])
            else
                bareDupes[nameKey] = true
                -- Count each Name:Parent first so a pair that still collides
                -- falls back to the map id rather than one hiding the other.
                local qualified, taken = {}, {}
                for _, id in ipairs(ids) do
                    local data = hbd.mapData[id]
                    local parent = data.parent and hbd.mapData[data.parent]
                    local label = data.name .. ":" .. ((parent and parent.name) or tostring(id))
                    qualified[id] = label
                    taken[label] = (taken[label] or 0) + 1
                end
                for _, id in ipairs(ids) do
                    local label = qualified[id]
                    if taken[label] > 1 then
                        label = hbd.mapData[id].name .. ":" .. id
                    end
                    Add(nameKey, Normalize(label), label, id)
                end
            end
        end

        lookup = { entries = entries, byFull = byFull, bareDupes = bareDupes }
    end

    local function SortedDisplays(list)
        local names = {}
        for i, e in ipairs(list) do names[i] = e.display end
        table.sort(names, function(a, b) return a:lower() < b:lower() end)
        return table.concat(names, ", ")
    end

    -- Returns mapID, resolvedName, or nil, nil, message. The message is a
    -- sentence ready for Print.
    function ResolveZoneName(text)
        text = (text or ""):match("^%s*(.-)%s*$")
        if text == "" then
            return nil, nil, "Say which zone the waypoint is in."
        end
        if not (hbd and hbd.mapData) then
            return nil, nil, "Zone names are not available here."
        end

        -- #1234 is a literal map id and skips the name table. Without it any
        -- map that Blizzard has typed oddly could not be reached at all.
        if text:sub(1, 1) == "#" then
            local id = tonumber(text:match("^#%s*(%d+)$"))
            if not id then
                return nil, nil, ("'%s' is not a map id. Write # and the number, like #1234."):format(text)
            end
            local data = hbd.mapData[id]
            if not data then
                return nil, nil, ("There is no map with id %d."):format(id)
            end
            return id, data.name or ("Map " .. id)
        end

        if not lookup then BuildLookup() end
        local key = Normalize(text)

        local exact = lookup.byFull[key]
        if exact then return exact.id, hbd.mapData[exact.id].name end

        if lookup.bareDupes[key] then
            local found = {}
            for _, e in ipairs(lookup.entries) do
                if e.nameKey == key then found[#found + 1] = e end
            end
            return nil, nil, ("More than one zone is called %s. Type one of: %s.")
                :format(text, SortedDisplays(found))
        end

        -- A colon means the user is already qualifying a name, so the match
        -- runs against the whole Name:Parent form. Without one it runs against
        -- the name alone, or typing a continent would match every zone under it.
        local against = key:find(":", 1, true) and "fullKey" or "nameKey"
        local found = {}
        for _, e in ipairs(lookup.entries) do
            if e[against]:find(key, 1, true) then found[#found + 1] = e end
        end

        if #found == 1 then
            return found[1].id, hbd.mapData[found[1].id].name
        elseif #found == 0 then
            return nil, nil, ("No zone matches '%s'."):format(text)
        elseif #found <= MAX_LISTED then
            return nil, nil, ("'%s' matches more than one zone: %s. Type one of those.")
                :format(text, SortedDisplays(found))
        end
        return nil, nil, ("'%s' matches %d zones. Give more of the name."):format(text, #found)
    end

    -- A client that writes decimals with a comma is where "17,0 54,8" comes
    -- from. Comma becomes the point first; if this client's tonumber only
    -- takes the other form, the point is turned back.
    local dotWorks = tonumber("1.1") ~= nil
    local function ToNumber(token)
        local s = token:gsub(",", ".")
        if not dotWorks then s = s:gsub("%.", ",") end
        return tonumber(s)
    end

    -- One coordinate as typed: digits with an optional decimal part, and an
    -- optional trailing comma from "17.0, 54.8". The comma-decimal form
    -- "17,0" has its comma inside the number, so only a final one is dropped.
    local function CoordToken(token)
        local body = token:match("^(%d+[%.,]?%d*),$") or token
        if body:match("^%d+[%.,]?%d*$") then return body end
    end

    -- Returns true when msg was an argument form, whether or not it made a
    -- waypoint, so the caller knows to stop. False means the message has no
    -- coordinate pair and belongs to the existing commands.
    function HandleWaypointCommand(msg)
        msg = msg or ""
        local tokens = {}
        for first, word, after in msg:gmatch("()(%S+)()") do
            tokens[#tokens + 1] = { first = first, last = after - 1, word = word }
        end

        -- The FIRST pair of numbers wins. Both halves of the line can hold
        -- digits, so something has to break the tie, and the asymmetry is
        -- this: no zone in the game is named with two numbers running
        -- together, while titles end that way all the time ("Guard 2 3",
        -- "Camp 1 2"). Taking the last pair would read those as coordinates
        -- and swallow the real ones into the zone name. Zone is everything
        -- before the pair, title is everything after.
        local at
        for i = 1, #tokens - 1 do
            if CoordToken(tokens[i].word) and CoordToken(tokens[i + 1].word) then
                at = i
                break
            end
        end
        if not at then return false end

        local x = ToNumber(CoordToken(tokens[at].word))
        local y = ToNumber(CoordToken(tokens[at + 1].word))
        local zoneText = msg:sub(1, tokens[at].first - 1)
        local title = msg:sub(tokens[at + 1].last + 1):match("^%s*(.-)%s*$")

        -- Refused rather than clamped: a waypoint quietly moved somewhere the
        -- user did not ask for is worse than no waypoint.
        if not (x and y) or x < 0 or x > 100 or y < 0 or y > 100 then
            Print("Coordinates run from 0 to 100.")
            return true
        end

        local mapID, zoneName, problem = ResolveZoneName(zoneText)
        if not mapID then
            Print(problem)
            return true
        end
        if title == "" then title = zoneName end

        local uid = StoreAdd(mapID, x / 100, y / 100, title)
        if uid then
            -- Same order as the target branch of AddTargetWaypoint. The Edit
            -- window stays shut because the title was typed in already.
            ScrollToWaypoint(uid)
            pendingFlashUid = uid
            WayBook:Refresh()
            Print(("Saved %s in %s."):format(title, zoneName))
        end
        return true
    end
end

--------------------------------------------------------------------------
-- Keybindings
--
-- Bindings.xml calls these by name, so they have to be globals. Grouping comes
-- from the category attribute on each Binding, which is the display string
-- itself. The older BINDING_HEADER_* mechanism buckets you into the generic
-- AddOns list instead, which is where Pawn ends up.
--------------------------------------------------------------------------


function WayBook_ToggleList()    Toggle() end
function WayBook_ToggleOptions() ToggleOptions() end
function WayBook_AddTarget()     AddTargetWaypoint() end
function WayBook_ClearArrow()    ClearArrow() end

SLASH_WAYBOOK1 = "/waybook"
SLASH_WAYBOOK2 = "/wb"
SlashCmdList["WAYBOOK"] = function(msg)
    -- Tried on the raw message: the title in a typed-in waypoint is case
    -- sensitive, so only the word being tested below is lowercased.
    if HandleWaypointCommand(msg) then return end
    local word = (msg or ""):lower():match("^%s*(.-)%s*$")
    if word == "options" or word == "config" then
        ToggleOptions()
    else
        Toggle()
    end
end
