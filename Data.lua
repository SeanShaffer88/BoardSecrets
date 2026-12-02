--============================================================================--
-- BoardSecrets :: Data.lua
--============================================================================--
-- Zone database for the bulletin board.
--
-- Entries are keyed by uiMapID (the same ID C_Map.GetBestMapForUnit() returns,
-- and the number printed by "/bs mapid"). If a map ID is not present in the
-- table, a zone *name* fallback lookup is attempted, so zones whose map ID
-- changed between patches still resolve as long as their name is listed.
--
-- Entry fields:
--   id           (optional) string. Stable key used for the obtained list.
--                Defaults to "<uiMapID>:<name>" if omitted. Prefer setting this
--                when you rename an entry later to avoid losing its state.
--   name         (required) Display name shown in the tooltip.
--   category     (required) One of: "Collectible", "Treasure", "Lore", "Discovery".
--   hint         (required) Flavor / hint text shown in the tooltip.
--   subzone      (required) Subzone name shown in the tooltip.
--   x, y         (required) Coordinates as 0-100 percentages (e.g. 47.5 = 47.5%).
--   icon         (required) Full texture path for the grid icon.
--   questID      (optional) If C_QuestLog reports the quest as completed,
--                the entry is automatically treated as obtained.
--   itemID       (optional) If the player is carrying the item
--                (GetItemCount(itemID) > 0), the entry counts as obtained.
--   achievementID (optional) If C_AchievementInfo reports the achievement as
--                complete, the entry counts as obtained.
--
-- Adding your own zone: copy the template below into ZoneData, pick the
-- uiMapID printed by "/bs mapid", and fill in real coordinates in-game.
--
--   [1234] = {
--       name = "My Zone",                 -- fallback lookup + header label
--       entries = {
--           {
--               -- id = "my_zone_001",
--               name = "A Shiny Thing",
--               category = "Treasure",     -- Collectible | Treasure | Lore | Discovery
--               hint = "Behind the waterfall.",
--               subzone = "Eastvale Logging Camp",
--               x = 65.2, y = 61.7,        -- 0-100 percentage across the map art
--               icon = "Interface\\Icons\\INV_Misc_Map_01",
--               -- questID = 12345,        -- auto-detected via C_QuestLog
--               -- itemID = 67890,         -- auto-detected via GetItemCount
--               -- achievementID = 4321,   -- auto-detected via C_AchievementInfo
--           },
--       },
--   },
--
-- To add questID / itemID checks to an existing sample entry, simply add the
-- field to that entry table -- the checks run automatically (nil-safe).
--============================================================================--

BoardSecrets = BoardSecrets or {}

local function Icon(name)
    return "Interface\\Icons\\" .. name
end

-- Map uiMapID -> zone definition. Keep map IDs numeric and comments alongside.
BoardSecrets.ZoneData = {
    --============================================================ Elwynn Forest
    [1429] = {
        name = "Elwynn Forest",
        entries = {
            {
                id       = "elwynn_chapel_key",
                name     = "The Chapel Key",
                category = "Lore",
                hint     = "A polished brass key tucked beneath the chapel bench inside the abbey.",
                subzone  = "Northshire Abbey",
                x        = 47.4,
                y        = 87.6,
                icon     = Icon("INV_Misc_Key_11"),
                -- questID = 12,   -- example: tie this entry to a quest
                -- itemID  = 1509, -- example: tie this entry to an item
            },
            {
                id       = "elwynn_hogger_cache",
                name     = "Hogger's Stashed Cache",
                category = "Treasure",
                hint     = "Freshly turned soil beside a fallen log, south of the bandit road.",
                subzone  = "Northshire Valley",
                x        = 45.9,
                y        = 74.2,
                icon     = Icon("INV_Misc_Map_01"),
            },
            {
                id       = "elwynn_eastvale_talisman",
                name     = "Eastvale Timber Talisman",
                category = "Discovery",
                hint     = "A strange knot of woven reed hung on the camp's drying rack.",
                subzone  = "Eastvale Logging Camp",
                x        = 65.2,
                y        = 61.4,
                icon     = Icon("INV_Misc_QuestionMark"),
            },
            {
                id       = "elwynn_goldshire_crate",
                name     = "Goldshire Vintage Crate",
                category = "Collectible",
                hint     = "The crate behind the Goldshire inn is heavier than it should be.",
                subzone  = "Goldshire",
                x        = 70.6,
                y        = 56.1,
                icon     = Icon("INV_Misc_Coin_02"),
            },
            {
                id       = "elwynn_stonefielde_note",
                name     = "The Stonemason's Note",
                category = "Lore",
                hint     = "A folded letter nailed to the Stonefielde farmhouse door.",
                subzone  = "Stonefielde Farm",
                x        = 52.1,
                y        = 42.8,
                icon     = Icon("INV_Misc_Book_09"),
            },
            {
                id       = "elwynn_jasperlode_survey",
                name     = "Jasperlode Survey Map",
                category = "Treasure",
                hint     = "An abandoned surveyor's map, rolled into a tin box near the mine mouth.",
                subzone  = "Jasperlode Mine",
                x        = 68.4,
                y        = 63.3,
                icon     = Icon("INV_Misc_Map_01"),
                -- achievementID = 1234, -- example: tie this entry to an achievement
            },
        },
    },

    --================================================================= Durotar
    [1411] = {
        name = "Durotar",
        entries = {
            {
                id       = "durotar_voodoo_idol",
                name     = "Sen'jin Voodoo Idol",
                category = "Collectible",
                hint     = "A carved idol glinting inside a broken crate at the village docks.",
                subzone  = "Sen'jin Village",
                x        = 56.4,
                y        = 79.5,
                icon     = Icon("INV_Misc_Gem_01"),
            },
            {
                id       = "durotar_lost_shipment",
                name     = "Razor Hill Lost Shipment",
                category = "Treasure",
                hint     = "A spilled crate half-buried in the ravine east of the hill.",
                subzone  = "Razor Hill",
                x        = 71.9,
                y        = 51.4,
                icon     = Icon("INV_Misc_Crate_01"),
            },
            {
                id       = "durotar_the_drag_charter",
                name     = "The Drag Charter",
                category = "Lore",
                hint     = "A weathered charter nailed to a post along the caravan trail.",
                subzone  = "The Drag",
                x        = 63.7,
                y        = 35.6,
                icon     = Icon("INV_Misc_Book_09"),
            },
            {
                id       = "durotar_kolkar_cairn",
                name     = "Kolkar Burial Cairn",
                category = "Discovery",
                hint     = "Piled stones and old troll beads -- a cairn nobody tends anymore.",
                subzone  = "Kolkar Village",
                x        = 61.8,
                y        = 17.9,
                icon     = Icon("INV_Misc_QuestionMark"),
            },
            {
                id       = "durotar_wailing_rune",
                name     = "Wailing-Edge Rune",
                category = "Discovery",
                hint     = "A single glowing rune scratched into bedrock on the cavern approach.",
                subzone  = "The Wailing Caverns Trail",
                x        = 44.6,
                y        = 12.4,
                icon     = Icon("INV_Misc_Rune_01"),
            },
            {
                id       = "durotar_razormane_totem",
                name     = "Razormane Totem Fragment",
                category = "Collectible",
                hint     = "A splintered totem shard near the south camp's watchfire.",
                subzone  = "Razor Hill",
                x        = 70.3,
                y        = 54.6,
                icon     = Icon("INV_Misc_Trophy_08"),
                -- itemID = 12345, -- example: counts the fragment item if held
            },
        },
    },
}

-- Zone-name fallback lookup (lower-cased zone name -> uiMapID).
-- Extend this table when you add custom zones so the name lookup keeps working.
BoardSecrets.ZoneNameLookup = {
    ["elwynn forest"] = 1429,
    ["durotar"]       = 1411,
}

BoardSecrets.Data = BoardSecrets.Data or {}

-- Resolve a uiMapID from a map name, or nil if unknown.
function BoardSecrets.Data:FindMapIDByName(zoneName)
    if type(zoneName) ~= "string" then
        return nil
    end
    zoneName = zoneName:lower()
    local lookup = BoardSecrets.ZoneNameLookup
    if lookup and lookup[zoneName] then
        return lookup[zoneName]
    end
    for mapID, zone in pairs(BoardSecrets.ZoneData or {}) do
        if zone.name and zone.name:lower() == zoneName then
            return mapID
        end
    end
    return nil
end

-- Return the zone definition for mapID, trying the zone-name fallback when the
-- numeric ID is missing (some patches re-number map IDs). Second return value
-- is the resolved mapID actually used (or nil).
function BoardSecrets.Data:GetZone(mapID)
    local zone = mapID and BoardSecrets.ZoneData and BoardSecrets.ZoneData[mapID]
    if zone then
        return zone, mapID
    end
    local name
    if C_Map and C_Map.GetMapInfo and mapID then
        local ok, info = pcall(C_Map.GetMapInfo, mapID)
        if ok and info and info.name then
            name = info.name
        end
    end
    if not name and type(GetZoneText) == "function" then
        local ok, text = pcall(GetZoneText)
        if ok then name = text end
    end
    if name then
        local fallbackID = self:FindMapIDByName(name)
        local zoneData = BoardSecrets.ZoneData or {}
        if fallbackID and zoneData[fallbackID] then
            return zoneData[fallbackID], fallbackID
        end
    end
    return nil, mapID
end

-- Return the entry array for mapID (empty table when the zone is unknown).
function BoardSecrets.Data:GetEntriesForMap(mapID)
    local zone = self:GetZone(mapID)
    return (zone and zone.entries) or {}
end

-- Return the display name for mapID (zone table name, C_Map name, or "Unknown Zone").
function BoardSecrets.Data:GetZoneName(mapID)
    local zone = self:GetZone(mapID)
    if zone and zone.name then
        return zone.name
    end
    if C_Map and C_Map.GetMapInfo and mapID then
        local ok, info = pcall(C_Map.GetMapInfo, mapID)
        if ok and info and info.name then
            return info.name
        end
    end
    return "Unknown Zone"
end
