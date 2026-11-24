-- WayBook_Arrow.lua: WayBook's own navigation arrow.
-- Passive module. It does nothing until Arrow:Set is called.
WayBookArrow = WayBookArrow or {}
local Arrow = WayBookArrow

local hbd = LibStub and LibStub("HereBeDragons-2.0", true)
assert(hbd, "WayBook_Arrow: HereBeDragons-2.0 is not loaded; the TOC must load it before this file")

local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
local abs, floor, pi = math.abs, math.floor, math.pi
local TWO_PI = pi * 2

local UPDATE_INTERVAL = 0.05
local FONT_DELTA = 3   -- both labels sit 3pt above the stock size
local TEXTURE_PATH = "Interface/AddOns/WayBook/WayBook-Arrow"

local target          -- { map, x, y, title, arrival, wx, wy, instance }
local arrivalCallback
local locked = false
local elapsed = 0

-- Frame ---------------------------------------------------------------

-- Lifts a Blizzard font object's label once, at build time.
local function GrowOnce(fs)
    local file, size, flags = fs:GetFont()
    if file and size then
        pcall(fs.SetFont, fs, file, size + FONT_DELTA, flags)
    end
end

local frame = CreateFrame("Frame", "WayBookArrowFrame", UIParent)
frame:SetSize(56, 42)
frame:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:Hide()

local texture = frame:CreateTexture(nil, "ARTWORK")
texture:SetSize(42, 42)
texture:SetPoint("CENTER", frame, "CENTER", 0, 0)
texture:SetTexture(TEXTURE_PATH)

local titleText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
GrowOnce(titleText)
titleText:SetPoint("BOTTOM", frame, "TOP", 0, 4)
titleText:SetJustifyH("CENTER")

local distText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
GrowOnce(distText)
distText:SetPoint("TOP", frame, "BOTTOM", 0, -4)
distText:SetJustifyH("CENTER")

frame:SetScript("OnDragStart", function(self)
    if not locked then self:StartMoving() end
end)
-- Dragging leaves behind whatever anchor the game found convenient, which may
-- be a corner anchored to a different corner. GetPoint would then hand back a
-- point and two offsets that RestorePoint, which anchors point to point, puts
-- somewhere else entirely. Collapsing it to one CENTER offset the moment the
-- drag ends means saving and restoring always speak the same language.
frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local scale = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x = (self:GetLeft() + self:GetWidth() / 2) * scale - UIParent:GetWidth() / 2
    local y = (self:GetBottom() + self:GetHeight() / 2) * scale - UIParent:GetHeight() / 2
    self:ClearAllPoints()
    self:SetPoint("CENTER", UIParent, "CENTER", x, y)
end)

-- Helpers -------------------------------------------------------------

local function formatDistance(yards)
    if yards < 1000 then
        return string.format("%d yd", floor(yards + 0.5))
    end
    return string.format("%.1fk yd", yards / 1000)
end

-- Blend green (ahead) -> white (middle band) -> red (behind) over |angle|.
local GREEN = { 0.55, 1.0, 0.55 }
local RED = { 1.0, 0.55, 0.55 }
local AHEAD = 0.4       -- within this: full green
local MID_LO = 1.2      -- green fades to white by here
local MID_HI = 2.0      -- white until here, then fades to red
local function tint(angle)
    local a = abs(angle)
    local r, g, b
    if a <= AHEAD then
        r, g, b = GREEN[1], GREEN[2], GREEN[3]
    elseif a < MID_LO then
        local t = (a - AHEAD) / (MID_LO - AHEAD)
        r = GREEN[1] + (1 - GREEN[1]) * t
        g = GREEN[2] + (1 - GREEN[2]) * t
        b = GREEN[3] + (1 - GREEN[3]) * t
    elseif a <= MID_HI then
        r, g, b = 1, 1, 1
    else
        local t = (a - MID_HI) / (pi - MID_HI)
        if t > 1 then t = 1 end
        r = 1 + (RED[1] - 1) * t
        g = 1 + (RED[2] - 1) * t
        b = 1 + (RED[3] - 1) * t
    end
    texture:SetVertexColor(r, g, b)
end

local function wrapAngle(a)
    a = a % TWO_PI
    if a > pi then a = a - TWO_PI end
    return a
end

local function computeWorld(t)
    local wx, wy, instance = hbd:GetWorldCoordinatesFromZone(t.x, t.y, t.map)
    t.wx, t.wy, t.instance = wx, wy, instance
end

-- Returns distance, deltaX, deltaY, or nil. `offContinent` is true when the
-- target is in a different instance than the player.
local function measure()
    if not target then return nil end
    if not target.instance then return nil, nil, nil, true end
    -- x first, then y, then the instance. Getting that order wrong silently
    -- feeds a coordinate in as an instance id and the arrow spins nonsense,
    -- so it is worth stating: HereBeDragons-2.0.lua:660 returns x, y, instanceID.
    local pX, pY, pInstance = hbd:GetPlayerWorldPosition()
    if not pX then return nil end
    if pInstance ~= target.instance then return nil, nil, nil, true end
    local distance, dx, dy = hbd:GetWorldDistance(pInstance, pX, pY, target.wx, target.wy)
    return distance, dx, dy
end

local function update()
    if not target then return end
    if not hbd:GetPlayerWorldPosition() then return end -- off-map: keep the previous state

    local distance, dx, dy, offContinent = measure()
    if offContinent then
        texture:SetVertexColor(0.5, 0.5, 0.5)
        distText:SetText("")
        return
    end
    if not distance then return end

    local arrival = target.arrival
    if arrival and arrival > 0 and distance <= arrival then
        local map, x, y, title = target.map, target.x, target.y, target.title
        Arrow:Clear()
        if arrivalCallback then arrivalCallback(map, x, y, title) end
        return
    end

    distText:SetText(formatDistance(distance))

    -- Heading to the target in radians, counterclockwise from north, which is
    -- the same convention GetPlayerFacing answers in. Subtracting one from the
    -- other therefore gives the angle counterclockwise from where the player is
    -- already looking, and SetRotation turns a texture counterclockwise, so the
    -- up-pointing chevron lands on the target with no further correction.
    --
    -- The convention is not guesswork. HereBeDragons-Pins turns the minimap for
    -- rotating-minimap users with cos/sin of GetPlayerFacing
    -- (HereBeDragons-Pins-2.0.lua:137-138, 248-249), and that matrix only puts
    -- the player's heading at the top of the minimap if facing runs
    -- counterclockwise from north. The same file's pin placement
    -- (SetPoint at line 174) fixes which world axis is which on screen, and
    -- HBD:GetWorldVector's own normalising (HereBeDragons-2.0.lua:626-647)
    -- reduces to atan2(dx, dy) once the sign flips cancel.
    local heading = atan2(dx, dy)
    local facing = GetPlayerFacing()
    if not facing then return end -- loading state: keep the previous rotation
    local angle = wrapAngle(heading - facing)
    texture:SetRotation(angle)
    tint(angle)
end

frame:SetScript("OnUpdate", function(self, dt)
    elapsed = elapsed + dt
    if elapsed < UPDATE_INTERVAL then return end
    elapsed = 0
    update()
end)

-- API -----------------------------------------------------------------

function Arrow:Set(uiMapID, x, y, title, arrivalDistance)
    target = {
        map = uiMapID, x = x, y = y, title = title,
        arrival = arrivalDistance,
    }
    computeWorld(target)
    titleText:SetText(title or "")
    distText:SetText("")
    texture:SetVertexColor(1, 1, 1)
    texture:SetRotation(0)
    elapsed = UPDATE_INTERVAL
    frame:Show()
end

function Arrow:Clear()
    target = nil
    frame:Hide()
end

function Arrow:IsEmpty()
    return target == nil
end

function Arrow:GetTarget()
    if not target then return nil end
    return target.map, target.x, target.y, target.title
end

function Arrow:GetDistance()
    local distance = measure()
    return distance
end

function Arrow:SetArrivalCallback(fn)
    arrivalCallback = fn
end

function Arrow:IsLocked()
    return locked
end

function Arrow:SetLocked(isLocked)
    locked = isLocked and true or false
end

function Arrow:GetPoint()
    local point, _, _, x, y = frame:GetPoint(1)
    return point, x, y
end

function Arrow:RestorePoint(point, x, y)
    frame:ClearAllPoints()
    if point and x and y then
        frame:SetPoint(point, UIParent, point, x, y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
    end
end
