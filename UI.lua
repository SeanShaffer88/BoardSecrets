--============================================================================--
-- BoardSecrets :: UI.lua
--============================================================================--
-- The wooden-bordered / parchment bulletin board: draggable frame, header,
-- pooled 38x38 icon buttons laid out in a grid, dynamic height, empty-state
-- message, collapse toggle and a close button. All layout changes are routed
-- through combat-lockdown guards (deferred to PLAYER_REGEN_ENABLED by Core.lua).
--============================================================================--

BoardSecrets = BoardSecrets or {}

local BOARD_WIDTH    = 244
local PAD            = 12
local HEADER_H       = 50
local GAP            = 4
local FOOTER_H       = 18
local PAD_BOTTOM     = 12
local EMPTY_H        = 34
local CELL           = 38
local CELL_SPACING   = 6
local COLUMNS        = 5
local GRID_WIDTH     = COLUMNS * CELL + (COLUMNS - 1) * CELL_SPACING
local GRID_LEFT      = math.floor((BOARD_WIDTH - GRID_WIDTH) / 2)
local GRID_TOP       = PAD + HEADER_H + GAP
local SCALE_MIN      = 0.6
local SCALE_MAX      = 1.6
local FALLBACK_ICON  = "Interface\\Icons\\INV_Misc_QuestionMark"

-- Frame styling (stock UI art):
--   border : Interface\DialogFrame\UI-DialogBox-Border
--   parchment background : Interface\AchievementFrame\UI-Achievement-Parchment-Horizontal
--   slot border / highlight : Interface\Tooltips\UI-Tooltip-Border, ButtonHilight-Square
local BORDER_TEXTURE    = "Interface\\DialogFrame\\UI-DialogBox-Border"
local PARCHMENT_TEXTURE = "Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal"
local SLOT_BORDER       = "Interface\\Tooltips\\UI-Tooltip-Border"
local SLOT_BG           = "Interface\\Tooltips\\UI-Tooltip-Background"
local HIGHLIGHT_TEXTURE = "Interface\\Buttons\\ButtonHilight-Square"
local DIVIDER_TEXTURE   = "Interface\\AchievementFrame\\UI-Achievement-HorizontalDivider"

local mainFrame    = nil
local gridContainer = nil
local iconPool     = {}

-- Create a frame that mixes in BackdropTemplateMixin (falls back to the
-- BackdropTemplate virtual template on old clients).
local function NewBackdropFrame(name, parent, frameType)
    frameType = frameType or "Frame"
    if BackdropTemplateMixin then
        local f = CreateFrame(frameType, name, parent)
        Mixin(f, BackdropTemplateMixin)
        return f
    end
    return CreateFrame(frameType, name, parent, "BackdropTemplate")
end

local function SetBackdropSafe(f, info)
    if f and f.SetBackdrop then
        f:SetBackdrop(info)
    end
end

local function ClampScale(s)
    s = tonumber(s) or 1
    if s < SCALE_MIN then return SCALE_MIN end
    if s > SCALE_MAX then return SCALE_MAX end
    return s
end

local function GetDB()
    BoardSecretsDB = BoardSecretsDB or {}
    return BoardSecretsDB
end

--============================================================================--
-- Icon buttons (pooled)
--============================================================================--

local function CreateIconButton()
    local b = NewBackdropFrame(nil, gridContainer, "Button")
    b:SetSize(CELL, CELL)
    SetBackdropSafe(b, {
        bgFile   = SLOT_BG,
        edgeFile = SLOT_BORDER,
        edgeSize = 10,
        insets   = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    if b.SetBackdropColor then
        b:SetBackdropColor(0.10, 0.08, 0.06, 0.95)
    end
    if b.SetBackdropBorderColor then
        b:SetBackdropBorderColor(0.55, 0.46, 0.26, 0.9)
    end

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(CELL - 10, CELL - 10)
    b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.icon:SetTexture(FALLBACK_ICON)

    -- Hover highlight (Square ADD blend texture, toggled by the engine)
    local highlight = b:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetSize(CELL - 8, CELL - 8)
    highlight:SetPoint("CENTER", b, "CENTER", 0, 0)
    highlight:SetTexture(HIGHLIGHT_TEXTURE)
    highlight:SetBlendMode("ADD")
    highlight:SetVertexColor(1, 0.9, 0.55, 0.6)
    if b.SetHighlightTexture then
        b:SetHighlightTexture(highlight, "ADD")
    end

    b:SetScript("OnEnter", function(self)
        if self.SetBackdropBorderColor then
            self:SetBackdropBorderColor(1.0, 0.85, 0.35, 1.0)
        end
        local entry = self.entry
        if not entry then return end
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(entry.name or "Unknown", 1, 0.82, 0, 1)
            GameTooltip:AddLine(entry.category or "Discovery", 0.62, 0.78, 1, 0)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(entry.hint or "No description.", 0.93, 0.93, 0.88, true)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Subzone: " .. (entry.subzone or "Unknown"), 0.72, 0.72, 0.72)
            GameTooltip:AddLine(string.format("Coordinates: (%.1f, %.1f)", entry.x or 0, entry.y or 0), 0.5, 0.8, 1)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Left-click: set waypoint", 0.25, 1, 0.25)
            GameTooltip:AddLine("Shift-Left-click: mark obtained / unobtained", 0.25, 1, 0.25)
            GameTooltip:Show()
        end
        if BoardSecrets.MapPreview then
            BoardSecrets.MapPreview:Show(self.mapID, entry, GameTooltip)
        end
    end)

    b:SetScript("OnLeave", function(self)
        if self.SetBackdropBorderColor then
            self:SetBackdropBorderColor(0.55, 0.46, 0.26, 0.9)
        end
        if GameTooltip then
            GameTooltip:Hide()
        end
        if BoardSecrets.MapPreview then
            BoardSecrets.MapPreview:Hide()
        end
    end)

    b:SetScript("OnClick", function(self, button)
        if button ~= "LeftButton" then return end
        local entry = self.entry
        if not entry then return end
        if IsShiftKeyDown() then
            if BoardSecrets.ToggleObtained then
                BoardSecrets:ToggleObtained(self.mapID, entry)
            end
        else
            if BoardSecrets.SetWaypointForEntry then
                BoardSecrets:SetWaypointForEntry(self.mapID, entry)
            end
        end
    end)

    return b
end

--============================================================================--
-- Frame construction
--============================================================================--

local function BuildBoardFrame()
    local f = NewBackdropFrame("BoardSecretsFrame", UIParent)
    f:SetSize(BOARD_WIDTH, 200)
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    SetBackdropSafe(f, {
        bgFile   = PARCHMENT_TEXTURE,
        edgeFile = BORDER_TEXTURE,
        tile     = true,
        tileSize = 256,
        edgeSize = 32,
        insets   = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    if f.SetBackdropColor then
        f:SetBackdropColor(0.87, 0.76, 0.57, 1.0)   -- warm aged parchment
    end
    if f.SetBackdropBorderColor then
        f:SetBackdropBorderColor(1, 1, 1, 1)
    end

    -- Drag to move (blocked during combat lockdown)
    f:SetScript("OnDragStart", function(self)
        if InCombatLockdown() then
            BoardSecrets._pendingApply = true
            return
        end
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if BoardSecrets.SaveFramePosition then
            BoardSecrets:SaveFramePosition()
        end
    end)

    -- Mouse wheel resizes the board (saved to BoardSecretsDB.scale)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(self, delta)
        local db = GetDB()
        local newScale = ClampScale((db.scale or 1) + (delta > 0 and 0.05 or -0.05))
        db.scale = newScale
        self:SetScale(newScale)
    end)

    -- Divider under the header
    f.headerDivider = f:CreateTexture(nil, "ARTWORK")
    f.headerDivider:SetTexture(DIVIDER_TEXTURE)
    f.headerDivider:SetSize(BOARD_WIDTH - 2 * PAD - 8, 12)
    f.headerDivider:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 4, -(PAD + HEADER_H - 2))

    -- Title
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOP", f, "TOP", 0, -8)
    f.title:SetText("BoardSecrets")
    f.title:SetTextColor(0.24, 0.13, 0.05, 1)   -- dark walnut on parchment

    -- Subtitle: current zone + remaining count
    f.zoneText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.zoneText:SetPoint("TOP", f.title, "BOTTOM", 0, -2)
    f.zoneText:SetTextColor(0.38, 0.26, 0.12, 1)
    f.zoneText:SetText("...")

    -- Collapse / expand toggle (top-left)
    f.collapseButton = CreateFrame("Button", nil, f)
    f.collapseButton:SetSize(22, 22)
    f.collapseButton:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -10)
    f.collapseButton:SetNormalTexture("Interface\\Buttons\\UI-MinusButton-Up")
    f.collapseButton:SetPushedTexture("Interface\\Buttons\\UI-MinusButton-Down")
    f.collapseButton:SetHighlightTexture(HIGHLIGHT_TEXTURE, "ADD")
    f.collapseButton:SetScript("OnClick", function()
        if BoardSecrets.ToggleCollapsed then
            BoardSecrets:ToggleCollapsed()
        end
    end)
    f.collapseButton:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local db = GetDB()
        GameTooltip:AddLine(db.collapsed and "Expand board" or "Collapse board")
        GameTooltip:Show()
    end)
    f.collapseButton:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    -- Close / hide button (top-right)
    f.closeButton = CreateFrame("Button", nil, f)
    f.closeButton:SetSize(22, 22)
    f.closeButton:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -10)
    f.closeButton:SetNormalTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
    f.closeButton:SetPushedTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Down")
    f.closeButton:SetHighlightTexture(HIGHLIGHT_TEXTURE, "ADD")
    f.closeButton:SetScript("OnClick", function()
        if BoardSecrets.HideBoard then
            BoardSecrets:HideBoard()
        end
    end)
    f.closeButton:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Hide board (/bs show to bring back)")
        GameTooltip:Show()
    end)
    f.closeButton:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    -- Grid container
    gridContainer = CreateFrame("Frame", nil, f)
    gridContainer:SetPoint("TOPLEFT", f, "TOPLEFT", GRID_LEFT, -GRID_TOP)
    gridContainer:SetSize(GRID_WIDTH, CELL)
    f.grid = gridContainer

    -- Empty-state message
    f.emptyText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.emptyText:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 6, -GRID_TOP)
    f.emptyText:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD - 6, -GRID_TOP)
    f.emptyText:SetHeight(EMPTY_H)
    f.emptyText:SetJustifyH("CENTER")
    f.emptyText:SetJustifyV("MIDDLE")
    f.emptyText:SetTextColor(0.32, 0.22, 0.10, 1)
    f.emptyText:SetText("The board is clear...\nnothing left unobtained in this zone.")
    f.emptyText:Hide()

    -- Divider above the footer
    f.footerDivider = f:CreateTexture(nil, "ARTWORK")
    f.footerDivider:SetTexture(DIVIDER_TEXTURE)
    f.footerDivider:SetSize(BOARD_WIDTH - 2 * PAD - 8, 12)

    -- Footer hint line
    f.footerText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.footerText:SetHeight(FOOTER_H)
    f.footerText:SetJustifyH("CENTER")
    f.footerText:SetTextColor(0.40, 0.29, 0.15, 1)
    f.footerText:SetText("Click: waypoint   Shift-Click: mark   Wheel: resize")

    f:Hide()  -- visibility applied from saved state afterwards
    return f
end

--============================================================================--
-- State application / layout
--============================================================================--

local function ApplyChrome(f)
    local db        = GetDB()
    local count     = BoardSecrets._visibleCount or 0
    local rows      = BoardSecrets._visibleRows or 0
    local collapsed = db.collapsed and true or false
    local hasEntries = count > 0

    -- Header subtitle
    local zoneName = "Unknown Zone"
    if BoardSecrets.Data and BoardSecrets.Data.GetZoneName then
        zoneName = BoardSecrets.Data:GetZoneName(f.mapID) or zoneName
    end
    f.zoneText:SetText(string.format("%s  -  %d unobtained", zoneName, count))

    -- Content sizing
    local contentH
    if hasEntries then
        contentH = rows * CELL + (rows - 1) * CELL_SPACING
    else
        contentH = EMPTY_H
    end

    f.grid:SetSize(GRID_WIDTH, contentH)

    -- Footer position: directly under the content area
    local footerTop = GRID_TOP + contentH + GAP
    if f.footerDivider then
        f.footerDivider:ClearAllPoints()
        f.footerDivider:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 4, -(footerTop - 4))
    end
    if f.footerText then
        f.footerText:ClearAllPoints()
        f.footerText:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -footerTop)
        f.footerText:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -footerTop)
    end

    -- Visibility rules
    f.grid:SetShown(not collapsed and hasEntries)
    f.emptyText:SetShown(not collapsed and not hasEntries)
    f.footerText:SetShown(not collapsed)
    if f.footerDivider then
        f.footerDivider:SetShown(not collapsed)
    end
    if f.headerDivider then
        f.headerDivider:SetShown(true)
    end

    -- Collapse button artwork reflects current state
    if collapsed then
        f.collapseButton:SetNormalTexture("Interface\\Buttons\\UI-PlusButton-Up")
        f.collapseButton:SetPushedTexture("Interface\\Buttons\\UI-PlusButton-Down")
    else
        f.collapseButton:SetNormalTexture("Interface\\Buttons\\UI-MinusButton-Up")
        f.collapseButton:SetPushedTexture("Interface\\Buttons\\UI-MinusButton-Down")
    end

    -- Frame height
    local expandedH = GRID_TOP + contentH + GAP + FOOTER_H + PAD_BOTTOM
    local collapsedH = PAD + HEADER_H + PAD_BOTTOM
    f:SetHeight(collapsed and collapsedH or expandedH)
end

function BoardSecrets:RefreshGrid()
    local f = self:EnsureFrame()
    if not f then
        return
    end
    if InCombatLockdown() then
        self._pendingApply = true
        return
    end

    local mapID = nil
    if self.GetBestMapID then
        mapID = self:GetBestMapID()
    end
    f.mapID = mapID

    local zoneEntries = {}
    if self.Data and self.Data.GetEntriesForMap then
        zoneEntries = self.Data:GetEntriesForMap(mapID) or {}
    end

    -- Filter out obtained entries
    local entries = {}
    for _, entry in ipairs(zoneEntries) do
        local obtained = self.IsEntryObtained and self:IsEntryObtained(mapID, entry) or false
        if not obtained then
            entries[#entries + 1] = entry
        end
    end

    -- Refill pooled buttons
    for i = 1, #entries do
        local entry = entries[i]
        local b = iconPool[i]
        if not b then
            b = CreateIconButton()
            iconPool[i] = b
        end
        b.entry   = entry
        b.mapID   = mapID
        b.entryID = self.GetEntryID and self:GetEntryID(mapID, entry) or tostring(i)
        if b.icon then
            b.icon:SetTexture(entry.icon or FALLBACK_ICON)
        end
        local col = (i - 1) % COLUMNS
        local row = math.floor((i - 1) / COLUMNS)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", gridContainer, "TOPLEFT",
            col * (CELL + CELL_SPACING), -row * (CELL + CELL_SPACING))
        b:Show()
    end
    for i = #entries + 1, #iconPool do
        iconPool[i]:Hide()
    end

    self._visibleCount = #entries
    self._visibleRows  = math.ceil(#entries / COLUMNS)

    ApplyChrome(f)

    -- Never leave stale tooltip/preview over a refreshed grid
    if GameTooltip then
        GameTooltip:Hide()
    end
    if self.MapPreview then
        self.MapPreview:Hide()
    end
end

function BoardSecrets:EnsureFrame()
    if mainFrame then
        return mainFrame
    end
    if InCombatLockdown() then
        self._pendingApply = true
        return nil
    end
    mainFrame = BuildBoardFrame()

    -- Restore saved state
    local db = GetDB()
    local anchor = db.anchor or "CENTER"
    mainFrame:ClearAllPoints()
    mainFrame:SetPoint(anchor, UIParent, anchor, db.x or 0, db.y or 0)
    mainFrame:SetScale(ClampScale(db.scale or 1))
    mainFrame:SetShown(not db.hidden)

    return mainFrame
end

function BoardSecrets:ApplyBoardState()
    local f = self:EnsureFrame()
    if not f then
        return
    end
    local db = GetDB()
    local anchor = db.anchor or "CENTER"
    f:ClearAllPoints()
    f:SetPoint(anchor, UIParent, anchor, db.x or 0, db.y or 0)
    f:SetScale(ClampScale(db.scale or 1))
    f:SetShown(not db.hidden)
    self:RefreshGrid()
    if self.ApplyMinimapButton then
        self:ApplyMinimapButton()
    end
end

function BoardSecrets:SaveFramePosition()
    if not mainFrame then return end
    local db = GetDB()
    local point, _, _, x, y = mainFrame:GetPoint(1)
    db.anchor = point or "CENTER"
    db.x = x or 0
    db.y = y or 0
end

function BoardSecrets:ToggleCollapsed()
    local db = GetDB()
    db.collapsed = not db.collapsed
    if InCombatLockdown() then
        self._pendingApply = true
        return
    end
    self:RefreshGrid()
end

function BoardSecrets:ShowBoard()
    local db = GetDB()
    db.hidden = false
    local f = self:EnsureFrame()
    if not f then
        self._pendingApply = true
        return
    end
    f:Show()
    self:RefreshGrid()
    if SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN then
        PlaySound(SOUNDKIT.IG_MAINMENU_OPEN)
    end
end

function BoardSecrets:HideBoard()
    local db = GetDB()
    db.hidden = true
    if mainFrame then
        mainFrame:Hide()
    end
    if SOUNDKIT and SOUNDKIT.IG_MAINMENU_CLOSE then
        PlaySound(SOUNDKIT.IG_MAINMENU_CLOSE)
    end
end

function BoardSecrets:ToggleBoard()
    local db = GetDB()
    if db.hidden then
        self:ShowBoard()
    else
        self:HideBoard()
    end
end

function BoardSecrets:IsBoardShown()
    return mainFrame and mainFrame:IsShown() and not GetDB().hidden or false
end

function BoardSecrets:ResetFrameDefaults()
    local db = GetDB()
    db.anchor    = "CENTER"
    db.x         = 0
    db.y         = 0
    db.scale     = 1
    db.collapsed = false
    db.hidden    = false
    if InCombatLockdown() then
        self._pendingApply = true
        return
    end
    self:ApplyBoardState()
    if self.ResetMinimapButton then
        self:ResetMinimapButton()
    end
end
