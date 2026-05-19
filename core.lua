local LDB = LibStub("LibDataBroker-1.1")
local LDBIcon = LibStub("LibDBIcon-1.0")
local OpenRaid = LibStub:GetLibrary("LibOpenRaid-1.0")

OpenRaid.RequestKeystoneDataFromParty()
-- MapChallengeMode DB2 IDs mapped to dungeon names.
-- Keys are the same IDs returned by C_MythicPlus.GetOwnedKeystoneChallengeMapID()
-- and LibOpenRaid's GetKeystoneInfo(unit).challengeMapID.
-- Entries here take priority over the Blizzard API, so this table can be used to
-- override long or inaccurate default names. Unknown dungeons fall back to C_ChallengeMode.GetMapUIInfo().
local InstanceIdToMapNameTable = {
    -- Midnight
    [161] = "Skyreach",
    [556] = "Pit of Saron",
    [557] = "Windrunner Spire",
    [558] = "Magisters' Terrace",
    [559] = "Nexus-Point Xenas",
    [560] = "Maisara Caverns",
    [583] = "Seat of the Triumvirate",
    -- Dragonflight
    [402] = "Algeth'ar Academy",
    -- The War Within
    [499] = "Priory of the Sacred Flame",
    [500] = "The Rookery",
    [501] = "City of Threads",
    [502] = "The Stonevault",
    [503] = "Ara-Kara, City of Echoes",
    [504] = "Darkflame Cleft",
    [505] = "The Dawnbreaker",
    [506] = "Cinderbrew Meadery",
    [525] = "Operation: Floodgate",
    [542] = "Eco-Dome Al'dani",
    -- Shadowlands
    [375] = "Mists of Tirna Scithe",
    [376] = "The Necrotic Wake",
    [377] = "Plaguefall",
    [378] = "Halls of Atonement",
    [379] = "Sanguine Depths",
    [380] = "Spires of Ascension",
    [381] = "De Other Side",
    [382] = "Theater of Pain",
    [391] = "Streets",
    [392] = "Gambit",
    -- Battle for Azeroth
    [247] = "The MOTHERLODE!!",
    [370] = "Workshop",
    -- Legion
    [197] = "Eye of Azshara",
    [198] = "Darkheart Thicket",
    [199] = "Black Rook Hold",
    [200] = "Halls of Valor",
    [206] = "Neltharion's Lair",
    [207] = "Vault of the Wardens",
    [208] = "Maw of Souls",
    [209] = "The Arcway",
    [210] = "Court of Stars",
    [227] = "Karazhan (Lower)",
    [233] = "Cathedral of Eternal Night",
    [234] = "Karazhan (Upper)",
    [239] = "Seat of the Triumvirate",
}

-- Returns the dungeon name for a MapChallengeMode ID (the ID on the keystone item).
-- Checks InstanceIdToMapNameTable first, allowing custom overrides of Blizzard's default names.
-- Falls back to C_ChallengeMode.GetMapUIInfo() for any dungeon not in the table.
local function GetMapName(challengeMapID)
    if not challengeMapID or challengeMapID == 0 then return nil end
    local name = InstanceIdToMapNameTable[challengeMapID]
    if name then return name end
    return C_ChallengeMode.GetMapUIInfo(challengeMapID)
end

-- Persistent keystone cache keyed by player name, populated by LibOpenRaid's
-- KeystoneUpdate callback. Mirrors the BigWigs/Tools/Keystones.lua approach:
-- accumulate data as it arrives instead of scrambling for it at tooltip-show time,
-- so we still have something to display for players whose data was delivered earlier.
local keystoneCache = {}

local function isValidKeystone(info)
    return info
        and info.level and info.level > 0
        and info.challengeMapID and info.challengeMapID > 0
end

local callbackHandler = {}
function callbackHandler:KeystoneUpdate(unitName, keystoneInfo)
    if not unitName or unitName == "" then return end
    if isValidKeystone(keystoneInfo) then
        keystoneCache[unitName] = {
            level = keystoneInfo.level,
            challengeMapID = keystoneInfo.challengeMapID,
        }
    else
        keystoneCache[unitName] = nil
    end
end
function callbackHandler:KeystoneWipe()
    wipe(keystoneCache)
end

OpenRaid.RegisterCallback(callbackHandler, "KeystoneUpdate", "KeystoneUpdate")
OpenRaid.RegisterCallback(callbackHandler, "KeystoneWipe", "KeystoneWipe")

-- Re-request on group changes and login so the cache fills proactively instead
-- of waiting for the user to open the tooltip.
local requestFrame = CreateFrame("Frame")
requestFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
requestFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
requestFrame:SetScript("OnEvent", function()
    OpenRaid.RequestKeystoneDataFromParty()
end)

OpenRaid.RequestKeystoneDataFromParty()

-- Returns (coloredName, plainName) for a unit, or nil if the unit has no resolvable name.
local function classColor(unit)
    local name = UnitName(unit)
    if not name or name == "" or name == UNKNOWNOBJECT then return nil end
    local _, class = UnitClass(unit)
    local color = class and RAID_CLASS_COLORS[class]
    if color then
        return string.format("|cff%02x%02x%02x%s|r", color.r * 255, color.g * 255, color.b * 255, name), name
    end
    return "|cffffffff" .. name .. "|r", name
end

-- takes in name and level of keystone, and returns them as a string in a color that corresponds to its level
local formatKeystone = function(keystoneName, keystoneLevel)
    local color
    if not keystoneLevel or keystoneLevel <= 2 then
        color = "|cffffffff"
    elseif keystoneLevel <= 5 then
        color = "|cff1eff00"
    elseif keystoneLevel <= 9 then
        color = "|cff0070dd"
    elseif keystoneLevel <= 12 then
        color = "|cffa335ee"
    elseif keystoneLevel <= 16 then
        color = "|cffff8000"
    elseif keystoneLevel <= 19 then
        color = "|cffe6cc80"
    else
        color = "|cff00d5ff"
    end
    return color .. "[" .. keystoneName .. " " .. keystoneLevel .. "]" .. "|r"
end

-- Try the live unit-id lookup first (freshest), then our name-keyed cache, then
-- LibOpenRaid's full snapshot. Returns nil if no valid keystone is known.
local function resolveKeystone(unit, name)
    local live = OpenRaid.GetKeystoneInfo(unit)
    if isValidKeystone(live) then return live end

    local cached = keystoneCache[name]
    if isValidKeystone(cached) then return cached end

    local all = OpenRaid.GetAllKeystonesInfo and OpenRaid.GetAllKeystonesInfo()
    if all then
        local info = all[name]
        if isValidKeystone(info) then return info end
    end
    return nil
end

-- Builds a tooltip line for a unit, or nil if either the name or the keystone is missing.
local function buildLine(unit)
    local coloredName, name = classColor(unit)
    if not coloredName then return nil end
    local ksl = resolveKeystone(unit, name)
    if not ksl then return nil end
    local mapName = GetMapName(ksl.challengeMapID)
    if not mapName or mapName == "" then return nil end
    return coloredName .. ": " .. formatKeystone(mapName, ksl.level)
end

-- called when user hovers over the map icon
local function constructTooltip(tooltip)
    OpenRaid.RequestKeystoneDataFromParty()
    tooltip:AddDoubleLine("Keys: ")
    local lines = {}
    if IsInGroup() then
        local isRaid = IsInRaid()
        -- party1..N does not include the player; raid1..N does
        if not isRaid then
            local line = buildLine("player")
            if line then lines[#lines+1] = line end
        end
        for i = 1, GetNumGroupMembers() do
            local unit = isRaid and ("raid" .. i) or ("party" .. i)
            local line = buildLine(unit)
            if line then lines[#lines+1] = line end
        end
    else
        local line = buildLine("player")
        if line then lines[#lines+1] = line end
    end
    if #lines == 0 then
        tooltip:AddLine("|cffaaaaaaNo keystones found|r")
    else
        for i = 1, #lines do
            tooltip:AddLine(lines[i])
        end
    end
end

-- dev tool dump
local dump = function(strName, data)
    if DevTool then
        DevTool:AddData(data, strName)
    else
        print("devtool not enabled")
    end
end
------------------------------------------------------------------------------------------------------------------------
LDBDisplay = LDBDisplay or LDB:NewDataObject("Keys", {
    type = "launcher",
    text = "View keys",
    icon = "134242",
    OnClick = function()
        local frame = KeystoneInfoFrame
        if frame and frame:IsVisible() then
            frame:Hide()
        else
            SlashCmdList.key()
        end
    end,
    OnTooltipShow = function(tooltip)
        constructTooltip(tooltip)
    end,
})

local registered = LDBIcon:IsRegistered("KeysButtonDBI")

if LDBDisplay then
    LDBIcon:Register("KeysButtonDBI", LDBDisplay)
end

LDBIcon:Show("KeysButtonDBI")
