local LDB = LibStub("LibDataBroker-1.1")
local LDBIcon = LibStub("LibDBIcon-1.0")
local OpenRaid = LibStub:GetLibrary("LibOpenRaid-1.0")

-- helper functions and table for the constructTooltip function
InstanceIdToMapNameTable = {
-- The War Within
    [2648] = "The Rookery",
    [2649] = "Priory of the Sacred Flame",
    [2651] = "Darkflame Cleft",
    [2652] = "The Stonevault",
    [2660] = "Ara-Kara, City of Echoes",
    [2661] = "Cinderbrew Meadery",
    [2662] = "The Dawnbreaker",
    [2669] = "City of Threads",
    [2773] = "Operation: Floodgate",
    [2830] = "Eco-Dome Al'dani",
-- Dragonflight
    [2451] = "Uldaman: Legacy of Tyr",
    [2515] = "The Azure Vault",
    [2516] = "The Nokhud Offensive",
    [2519] = "Neltharus",
    [2520] = "Brackenhide Hollow",
    [2521] = "Ruby Life Pools",
    [2526] = "Algeth'ar Academy",
    [2527] = "Halls of Infusion",
    [2579] = "Dawn of the Infinite",
-- Shadowlands
    [2284] = "Sanguine Depths",
    [2285] = "Spires of Ascension",
    [2286] = "The Necrotic Wake",
    [2287] = "Halls of Atonement",
    [2289] = "Plaguefall",
    [2290] = "Mists of Tirna Scithe",
    [2291] = "De Other Side",
    [2293] = "Theater of Pain",
    [2441] = "Tazavesh, the Veiled Market",
-- Battle for Azeroth
    [1763] = "Atal'Dazar",
    [1754] = "Freehold",
    --[1762] = "King's Rest",
    --[1864] = "Shrine of the Storm",
    [1822] = "Siege of Boralus",
    --[1877] = "Temple of Sethraliss",
    [1594] = "The MOTHERLODE!!",
    --[1771] = "Tol Dagor",
    [1841] = "The Underrot",
    [1862] = "Waycrest Manor",
    [2097] = "Operation: Mechagon",
-- Legion
    --[1544] = "Assault on Violet Hold",
    --[1677] = "Cathedral of Eternal Night",
    [1571] = "Court of Stars",
    [1651] = "Return to Karazhan",
    [1501] = "Black Rook Hold",
    --[1516] = "The Arcway",
    [1466] = "Darkheart Thicket",
    [1458] = "Neltharion's Lair",
    --[1456] = "Eye of Azshara",
    --[1492] = "Maw of Souls",
    [1477] = "Halls of Valor",
    --[1493] = "Vault of the Wardens",
    --[1753] = "Seat of the Triumvirate",
-- Warlords of Draenor
    [1209] = "Skyreach",
    [1176] = "Shadowmoon Burial Grounds",
    [1208] = "Grimrail Depot",
    [1279] = "The Everbloom",
    [1195] = "Iron Docks",
    [1182] = "Auchindoun",
    [1175] = "Bloodmaul Slag Mines",
    [1358] = "Upper Blackrock Spire",
-- Mists of Pandaria
    [959] = "Shado-Pan Monastery",
    [960] = "Temple of the Jade Serpent",
    [961] = "Stormstout Brewery",
    [962] = "Gate of the Setting Sun",
    [994] = "Mogu'shan Palace",
    [1001] = "Scarlet Halls",
    [1007] = "Scholomance",
    [1011] = "Siege of Niuzao Temple",
    --[1112] = "Pursuing the Black Harvest",
    [1004] = "Scarlet Monastery",
-- Cataclysm
    --[859] = "Zul'Gurub",
    [643] = "Throne of the Tides",
    --[644] = "Halls of Origination",
    --[645] = "Blackrock Caverns",
    --[755] = "Lost City of the Tol'vir",
    --[725] = "The Stonecore",
    --[938] = "End Time",
    --[939] = "Well of Eternity",
    --[940] = "Hour of Twilight",
    [657] = "The Vortex Pinnacle",
    [670] = "Grim Batol",
}
-- a couple of maps have more than one m+ key associated with it
local lookupTableForMultiIds = {
    --Tazavesh
    [2441] = {[391] = "Streets", [392] = "Gambit"},
}
-- checks if the mapId has multiple ids, if not we just return the regular name 
function GetMapName(mapId, challengeMapID)
    if (lookupTableForMultiIds[mapId]) then
        return lookupTableForMultiIds[mapId][challengeMapID]
    end
    return InstanceIdToMapNameTable[mapId]
end

OpenRaid.RequestKeystoneDataFromParty()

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
function formatKeystone(keystoneName, keystoneLevel)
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
    return color .. "[" .. keystoneName .. " " ..  keystoneLevel .. "]" .. "|r"
end

-- formats the line in the tooltip. Calls classColor and formatKeystone as hook functions to get correct colors and format the data
local formatLine = function(unit, ksl)
    -- if LibOpenRaid is not found (or is loading)
    if not ksl then
        return string.format("%s %s", classColor(unit) .. ":","*missing LibOpenRaid data*")
    -- no keystone found. Either the person has no key, or the lookup for map name failed
    elseif not GetMapName(ksl.mapID, ksl.challengeMapID) then
        return string.format("%s %s", classColor(unit) .. ":","|cFFFFFFFFCould not find keystone|r")
    end
    -- default behanvior when keystone data is found
    return string.format("%s %s", classColor(unit) .. ":",formatKeystone(GetMapName(ksl.mapID, ksl.challengeMapID), ksl.level))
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
                unit = "party"..i
            end
            local ksl = OpenRaid.GetKeystoneInfo(unit)
            -- formatLine function supports ksl being null for users without LibOpenRaid or who are loading in (gives "missing LibOpenRaid" message), but i'm not a fan, so i skip them atm
            if (ksl) then
                tooltip:AddLine(formatLine(unit, ksl))
            end
        end
    else 
        local ksl = OpenRaid.GetKeystoneInfo("player")
        tooltip:AddLine(formatLine("player", ksl))
    end
end

-- dev tool dump
function dump(strName, data) 
    if DevTool then
        DevTool:AddData(data, strName)
    else
        print("devtool not enabled")
    end
end
------------------------------------------------------------------------------------------------------------------------
LDBDisplay = LDBDisplay or LDB:NewDataObject("Keys", {
        type = "launcher",
        text = "Veiw keys",
        icon = 134242,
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