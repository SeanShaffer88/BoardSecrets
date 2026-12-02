--============================================================================--
-- BoardSecrets :: Core.lua
--============================================================================--
-- Addon lifecycle: saved variables, events (zone changes, login, combat end),
-- obtained-state logic, waypoint setting, and slash commands.
--
-- Slash commands:
--   /boardsecrets            Toggle the board
--   /bs toggle|show|hide     Show / hide the board
--   /bs reset                Reset position, scale, collapsed & hidden state
--   /bs mapid                Print current uiMapID and player coordinates
--   /bs list                 List entries for the current zone + status
--   /bs restore [all]        Clear manual obtained marks (current zone, or all)
--   /bs minimap              Show/hide the minimap button
--   /bs help                 Show this list
--============================================================================--

BoardSecrets = BoardSecrets or {}

local SIREN = "|cffffd100BoardSecrets:|r "

local function Print(msg)
    print(SIREN .. tostring(msg))
end
BoardSecrets.Print = Print

local function PlaySoundKey(key, fallbackID)
    if SOUNDKIT and key and SOUNDKIT[key] then
        PlaySound(SOUNDKIT[key])
    elseif fallbackID then
        pcall(PlaySound, fallbackID)
    end
end

--============================================================================--
-- Map helpers
--============================================================================--

function BoardSecrets:GetBestMapID()
    if C_Map and C_Map.GetBestMapForUnit then
        local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
        if ok and mapID then
            return mapID
        end
    end
    if type(GetCurrentMapAreaID) == "function" then
        local ok, mapID = pcall(GetCurrentMapAreaID)
        if ok and mapID then
            return mapID
        end
    end
    return nil
end

function BoardSecrets:GetPlayerPosition()
    local mapID = self:GetBestMapID()
    if not mapID then
        return nil, nil, nil
    end
    if C_Map and C_Map.GetPlayerMapPosition then
        local ok, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
        if ok and pos and pos.x and pos.y then
            return mapID, tonumber(pos.x), tonumber(pos.y)
        end
    end
    return mapID, nil, nil
end

--============================================================================--
-- Obtained state
--============================================================================--

function BoardSecrets:GetEntryID(mapID, entry)
    return tostring(mapID or 0) .. ":" .. tostring((entry and (entry.id or entry.name)) or "entry")
end

local function SafeQuestCompleted(questID)
    if not questID then return false end
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        local ok, res = pcall(C_QuestLog.IsQuestFlaggedCompleted, questID)
        return ok and res and true or false
    end
    return false
end

local function SafeItemCount(itemID)
    if not itemID then return 0 end
    local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
    if type(fn) ~= "function" then return 0 end
    local ok, n = pcall(fn, itemID)
    return (ok and tonumber(n)) or 0
end

local function SafeAchievementComplete(achievementID)
    if not achievementID then return false end
    if C_AchievementInfo and C_AchievementInfo.IsAchievementComplete then
        local ok, res = pcall(C_AchievementInfo.IsAchievementComplete, achievementID)
        return ok and res and true or false
    end
    return false
end

-- Returns true, reason when the entry counts as obtained.
function BoardSecrets:IsEntryObtained(mapID, entry)
    if not entry then return false end
    local id = self:GetEntryID(mapID, entry)
    local obtained = BoardSecretsCharDB and BoardSecretsCharDB.obtained
    if obtained and obtained[id] then
        return true, "manual"
    end
    if entry.questID and SafeQuestCompleted(entry.questID) then
        return true, "quest"
    end
    if entry.itemID and SafeItemCount(entry.itemID) > 0 then
        return true, "item"
    end
    if entry.achievementID and SafeAchievementComplete(entry.achievementID) then
        return true, "achievement"
    end
    return false
end

function BoardSecrets:ToggleObtained(mapID, entry)
    if not entry then return end
    BoardSecretsCharDB = BoardSecretsCharDB or {}
    BoardSecretsCharDB.obtained = BoardSecretsCharDB.obtained or {}
    local id   = self:GetEntryID(mapID, entry)
    local name = entry.name or id
    if BoardSecretsCharDB.obtained[id] then
        BoardSecretsCharDB.obtained[id] = nil
        Print(string.format("|cffffa040%s|r marked as not obtained.", name))
    else
        BoardSecretsCharDB.obtained[id] = true
        Print(string.format("|cff80ff80%s|r marked as obtained.", name))
    end
    PlaySoundKey("IG_ABILITY_PAGE_TURN", 450)
    self:RequestApplyState()
end

--============================================================================--
-- Waypoint setting
--============================================================================--

function BoardSecrets:SetWaypointForEntry(mapID, entry)
    if not entry then return end
    if not mapID then
        Print("Cannot determine the current map.")
        return
    end
    local x     = (tonumber(entry.x) or 0) / 100
    local y     = (tonumber(entry.y) or 0) / 100
    local label = entry.name or "BoardSecrets"
    local done  = false

    -- Preferred path: the retail user-waypoint API + super tracking
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        local okPoint, point = pcall(UiMapPoint.CreateFromCoordinates, mapID, x, y)
        if okPoint and point then
            local okSet = pcall(C_Map.SetUserWaypoint, point)
            if okSet then
                done = true
                if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                    pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
                end
            end
        end
    end

    -- Fallback: TomTom, if installed
    if not done and TomTom and type(TomTom.AddWaypoint) == "function" then
        local okTom = pcall(TomTom.AddWaypoint, TomTom, mapID, x, y, {
            title      = label,
            source     = "BoardSecrets",
            minimap    = true,
            world      = true,
        })
        done = okTom and true or false
    end

    if done then
        Print(string.format("Waypoint set for |cffffd100%s|r at (%.1f, %.1f).", label, entry.x or 0, entry.y or 0))
        PlaySoundKey("MAP_FLAG_WAVE", 6198)
    else
        -- No waypoint API available: print the coordinates so the player can set it
        Print(string.format("No waypoint API available. |cffffd100%s|r: map %d at (%.1f, %.1f).",
            label, mapID, entry.x or 0, entry.y or 0))
        PlaySoundKey("IG_MAINMENU_OPEN", 850)
    end
end

--============================================================================--
-- Apply / refresh plumbing (combat-safe)
--============================================================================--

function BoardSecrets:RequestApplyState()
    if InCombatLockdown() then
        self._pendingApply = true
        return
    end
    if self.ApplyBoardState then
        self:ApplyBoardState()
    end
end

function BoardSecrets:SaveFramePositionSafe()
    if self.SaveFramePosition then
        self:SaveFramePosition()
    end
end

--============================================================================--
-- Saved variables
--============================================================================--

local function InitializeDatabases()
    BoardSecretsDB = BoardSecretsDB or {}
    local db = BoardSecretsDB
    if db.anchor == nil then db.anchor = "CENTER" end
    if db.x == nil then db.x = 0 end
    if db.y == nil then db.y = 0 end
    if db.scale == nil then db.scale = 1 end
    if db.collapsed == nil then db.collapsed = false end
    if db.hidden == nil then db.hidden = false end
    if db.minimapAngle == nil then db.minimapAngle = 225 end
    if db.minimapHidden == nil then db.minimapHidden = false end

    BoardSecretsCharDB = BoardSecretsCharDB or {}
    BoardSecretsCharDB.obtained = BoardSecretsCharDB.obtained or {}
end

--============================================================================--
-- Event handling
--============================================================================--

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
loader:RegisterEvent("ZONE_CHANGED_NEW_AREA")
loader:RegisterEvent("ZONE_CHANGED")
loader:RegisterEvent("ZONE_CHANGED_INDOORS")
loader:RegisterEvent("PLAYER_REGEN_ENABLED")
loader:RegisterEvent("QUEST_LOG_UPDATE")
loader:RegisterEvent("UNIT_QUEST_LOG_CHANGED")

loader:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == "BoardSecrets" then
            InitializeDatabases()
        end
        return
    end

    if event == "PLAYER_LOGIN" then
        InitializeDatabases()
        if BoardSecrets.MapPreview and BoardSecrets.MapPreview.CreateAtLogin then
            BoardSecrets.MapPreview:CreateAtLogin()
        end
        BoardSecrets:RequestApplyState()
        return
    end

    if event == "PLAYER_REGEN_ENABLED" then
        -- Combat ended: flush anything deferred while locked down
        if BoardSecrets._pendingApply then
            BoardSecrets._pendingApply = nil
            BoardSecrets:RequestApplyState()
        end
        return
    end

    -- QUEST_LOG_UPDATE / UNIT_QUEST_LOG_CHANGED / zone events: entries may have
    -- changed state (e.g. a quest was completed), so refresh the grid.
    BoardSecrets:RequestApplyState()
end)

--============================================================================--
-- Slash commands
--============================================================================--

local function PrintHelp()
    Print("Commands:")
    print("  |cffffd100/bs|r or |cffffd100/boardsecrets|r - toggle the board")
    print("  |cffffd100/bs show|r - show the board")
    print("  |cffffd100/bs hide|r - hide the board")
    print("  |cffffd100/bs reset|r - reset position, scale, collapsed and hidden state")
    print("  |cffffd100/bs mapid|r - print current uiMapID and coordinates")
    print("  |cffffd100/bs list|r - list entries for this zone and their status")
    print("  |cffffd100/bs restore|r - clear manual obtained marks for this zone")
    print("  |cffffd100/bs restore all|r - clear ALL manual obtained marks")
    print("  |cffffd100/bs minimap|r - show/hide the minimap button")
    print("  |cffffd100/bs help|r - show this list")
end

local function PrintMapID()
    InitializeDatabases()
    local mapID = BoardSecrets:GetBestMapID()
    if not mapID then
        Print("No map ID available right now.")
        return
    end
    local zoneName = "Unknown Zone"
    if BoardSecrets.Data and BoardSecrets.Data.GetZoneName then
        zoneName = BoardSecrets.Data:GetZoneName(mapID) or zoneName
    end
    local _, x, y = BoardSecrets:GetPlayerPosition()
    local coordStr = (x and y) and string.format("  |cff9ecbff(%.1f, %.1f)|r", x * 100, y * 100) or
        "  |cffb0b0b0(position unavailable)|r"
    Print(string.format("uiMapID: |cffffd100%d|r  (%s)%s", mapID, zoneName, coordStr))
end

local function ListEntries()
    InitializeDatabases()
    local mapID = BoardSecrets:GetBestMapID()
    local zoneName = (BoardSecrets.Data and BoardSecrets.Data.GetZoneName and mapID)
        and BoardSecrets.Data:GetZoneName(mapID) or "Unknown Zone"
    local entries = (BoardSecrets.Data and BoardSecrets.Data.GetEntriesForMap and mapID)
        and BoardSecrets.Data:GetEntriesForMap(mapID) or {}
    if #entries == 0 then
        Print(string.format("No entries defined for this zone (map %s).", tostring(mapID)))
        return
    end
    Print(string.format("Entries for |cffffd100%s|r (map %d):", zoneName, mapID))
    local obtainedCount = 0
    for _, entry in ipairs(entries) do
        local obtained, reason = BoardSecrets:IsEntryObtained(mapID, entry)
        if obtained then obtainedCount = obtainedCount + 1 end
        local status = obtained
            and ("|cff80ff80obtained|r" .. (reason and (" (" .. reason .. ")") or ""))
            or "|cffffa040unobtained|r"
        print(string.format("  [|cff9ecbff%s|r] %s - %s (%.1f, %.1f) - %s",
            entry.category or "?", entry.name or "?", entry.subzone or "?",
            entry.x or 0, entry.y or 0, status))
    end
    Print(string.format("%d of %d obtained.", obtainedCount, #entries))
end

local function RestoreEntries(arg)
    InitializeDatabases()
    BoardSecretsCharDB.obtained = BoardSecretsCharDB.obtained or {}
    local obtained = BoardSecretsCharDB.obtained
    arg = strlower(strtrim(arg or ""))

    if arg == "all" then
        local count = 0
        for _ in pairs(obtained) do count = count + 1 end
        BoardSecretsCharDB.obtained = {}
        Print(string.format("Restored %d entr%s to the board (all zones).", count, count == 1 and "y" or "ies"))
        BoardSecrets:RequestApplyState()
        return
    end

    local mapID = BoardSecrets:GetBestMapID()
    local entries = (BoardSecrets.Data and BoardSecrets.Data.GetEntriesForMap and mapID)
        and BoardSecrets.Data:GetEntriesForMap(mapID) or {}
    local count = 0
    for _, entry in ipairs(entries) do
        local id = BoardSecrets:GetEntryID(mapID, entry)
        if obtained[id] then
            obtained[id] = nil
            count = count + 1
        end
    end
    Print(string.format("Restored %d manual mark%s for this zone.", count, count == 1 and "" or "s"))
    BoardSecrets:RequestApplyState()
end

local function HandleSlashCommand(msg)
    InitializeDatabases()
    msg = strlower(strtrim(msg or ""))
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")

    if cmd == "" or cmd == "toggle" then
        if BoardSecrets.ToggleBoard then BoardSecrets:ToggleBoard() end
    elseif cmd == "show" then
        if BoardSecrets.ShowBoard then BoardSecrets:ShowBoard() end
    elseif cmd == "hide" then
        if BoardSecrets.HideBoard then BoardSecrets:HideBoard() end
    elseif cmd == "reset" then
        if BoardSecrets.ResetFrameDefaults then BoardSecrets:ResetFrameDefaults() end
        Print("Board position, scale, collapsed and hidden state reset to defaults.")
    elseif cmd == "mapid" then
        PrintMapID()
    elseif cmd == "list" then
        ListEntries()
    elseif cmd == "minimap" then
        if BoardSecrets.ToggleMinimapButton then
            local hidden = BoardSecrets:ToggleMinimapButton()
            Print(hidden and "Minimap button hidden. |cffffd100/bs minimap|r brings it back."
                           or "Minimap button shown.")
        end
    elseif cmd == "restore" then
        RestoreEntries(rest)
    elseif cmd == "help" then
        PrintHelp()
    else
        Print("Unknown command '|cffffd100" .. cmd .. "|r'. Try |cffffd100/bs help|r.")
    end
end

SLASH_BOARDSECRETS1 = "/boardsecrets"
SLASH_BOARDSECRETS2 = "/bs"
SlashCmdList["BOARDSECRETS"] = HandleSlashCommand
