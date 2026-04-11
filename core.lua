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


-- takes in unitId and returns the unit's name as a string in its class color
local classColor = function(unit)
    local name = UnitName(unit) or ""
    local class = select(2, UnitClass(unit))
    local color = RAID_CLASS_COLORS[class]
    if color then
        return string.format("|cff%02x%02x%02x", color.r * 255, color.g * 255, color.b * 255) .. name .. "|r"
    else
        return "|cffffffff" .. name .. "|r" -- default to white if class is unknown
    end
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
        color = "|c00d5ff"
    end
    return color .. "[" .. keystoneName .. " " .. keystoneLevel .. "]" .. "|r"
end

-- formats the line in the tooltip. Calls classColor and formatKeystone as hook functions to get correct colors and format the data
local formatLine = function(unit, ksl)
    -- if LibOpenRaid is not found (or is loading)
    if not ksl then
        return string.format("%s %s", classColor(unit) .. ":", "*missing LibOpenRaid data*")
        -- no keystone: challengeMapID of 0 means the player has no key equipped
    elseif not ksl.challengeMapID or ksl.challengeMapID == 0 then
        return string.format("%s %s", classColor(unit) .. ":", "|cFFFFFFFFNo keystone|r")
    end
    local name = GetMapName(ksl.challengeMapID)
    if not name then
        return string.format("%s %s", classColor(unit) .. ":",
            "|cFFFFFFFFUnknown dungeon (" .. ksl.challengeMapID .. ")|r")
    end
    return string.format("%s %s", classColor(unit) .. ":", formatKeystone(name, ksl.level))
end

-- called when user hovers over the map icon
local function constructTooltip(tooltip)
    OpenRaid.RequestKeystoneDataFromParty()
    tooltip:AddDoubleLine("Keys: ")
    if IsInGroup() then
        local isRaid = IsInRaid()
        -- if in a party we have to add the "player" unit manually, if we're in a raid then the player has a raid unitId
        if not isRaid then
            local ksl = OpenRaid.GetKeystoneInfo("player")
            tooltip:AddLine(formatLine("player", ksl))
        end
        for i = 1, GetNumGroupMembers() do
            local unit
            if isRaid then
                unit = "raid" .. i
            else
                unit = "party" .. i
            end
            local ksl = OpenRaid.GetKeystoneInfo(unit)
            tooltip:AddLine(formatLine(unit, ksl))
        end
    else
        local ksl = OpenRaid.GetKeystoneInfo("player")
        tooltip:AddLine(formatLine("player", ksl))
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
