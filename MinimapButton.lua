--============================================================================--
-- BoardSecrets :: MinimapButton.lua
--============================================================================--
-- A classic draggable minimap button for BoardSecrets.
--   Left-click          : toggle the board (same as /bs toggle)
--   Left-drag           : slide the button around the minimap edge (angle saved)
--   /bs minimap         : show / hide the button entirely (saved)
--
-- Position and visibility live in BoardSecretsDB (account-wide):
--   BoardSecretsDB.minimapAngle   -- degrees, 0-360 (default 225)
--   BoardSecretsDB.minimapHidden  -- true to hide the button
--============================================================================--

BoardSecrets = BoardSecrets or {}

local BUTTON_SIZE   = 32
local RADIUS        = 84    -- distance from Minimap center when angle is applied
local DEFAULT_ANGLE = 225   -- degrees; bottom-left, out of the way of other buttons
local CLICK_SLOP    = 5     -- px of cursor travel that still counts as a "click"
local MASK_TEXTURE  = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local ICON_TEXTURE  = "Interface\\Icons\\INV_Misc_Note_01"
local BG_TEXTURE    = "Interface\\Minimap\\UI-Minimap-Background"
local BORDER_TEXTURE = "Interface\\Minimap\\UI-Minimap-Border"

local minimapButton = nil
local dragOrigin    = nil   -- { x = ..., y = ... } cursor position at mouse-down
local didDrag       = false

local function GetDB()
    BoardSecretsDB = BoardSecretsDB or {}
    local db = BoardSecretsDB
    if db.minimapAngle == nil then db.minimapAngle = DEFAULT_ANGLE end
    if db.minimapHidden == nil then db.minimapHidden = false end
    return db
end

local function PositionMinimapButton()
    if not minimapButton then return end
    local db = GetDB()
    local angle = tonumber(db.minimapAngle) or DEFAULT_ANGLE
    local radians = math.rad(angle)
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER",
        math.cos(radians) * RADIUS, math.sin(radians) * RADIUS)
end

local function GetCursorUnscaled()
    local x, y = GetCursorPosition()
    local scale = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
    if not scale or scale == 0 then scale = 1 end
    return (x or 0) / scale, (y or 0) / scale
end

local function UpdateAngleFromCursor()
    if not Minimap or not Minimap.GetCenter then return end
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorUnscaled()
    local dx, dy = px - mx, py - my
    if dx == 0 and dy == 0 then return end
    local db = GetDB()
    db.minimapAngle = math.deg(math.atan(dy, dx))
    PositionMinimapButton()
end

local function CreateMinimapButton()
    if minimapButton then return minimapButton end
    if InCombatLockdown() then
        BoardSecrets._pendingApply = true
        return nil
    end
    if not Minimap then return nil end   -- minimap disabled or unavailable

    local db = GetDB()

    local b = CreateFrame("Button", "BoardSecretsMinimapButton", Minimap)
    b:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    b:SetFrameStrata("MEDIUM")
    b:SetClampedToScreen(true)
    b:EnableMouse(true)

    -- Dark circular backdrop
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetTexture(BG_TEXTURE)
    b.bg:SetSize(28, 28)
    b.bg:SetPoint("CENTER", b, "CENTER", 0, 0)

    -- Rounded note icon
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexture(ICON_TEXTURE)
    b.icon:SetSize(20, 20)
    b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
    if b.icon.SetMask then
        pcall(b.icon.SetMask, b.icon, MASK_TEXTURE)
    end

    -- Classic minimap ring overlay
    b.border = b:CreateTexture(nil, "OVERLAY")
    b.border:SetTexture(BORDER_TEXTURE)
    b.border:SetSize(56, 56)
    b.border:SetPoint("CENTER", b, "CENTER", 11, -11)

    b.highlight = b:CreateTexture(nil, "HIGHLIGHT")
    b.highlight:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    b.highlight:SetBlendMode("ADD")
    b.highlight:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    b.highlight:SetPoint("CENTER", b, "CENTER", 0, 0)
    if b.SetHighlightTexture then
        pcall(b.SetHighlightTexture, b, b.highlight, "ADD")
    end

    b:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        local ox, oy = GetCursorUnscaled()
        dragOrigin = { ox, oy }
        didDrag = false
        self:SetScript("OnUpdate", function()
            if dragOrigin then
                local cx, cy = GetCursorUnscaled()
                local ox2, oy2 = dragOrigin[1], dragOrigin[2]
                if math.abs(cx - ox2) + math.abs(cy - oy2) > CLICK_SLOP then
                    didDrag = true
                end
            end
            UpdateAngleFromCursor()
        end)
    end)

    b:SetScript("OnMouseUp", function(self, button)
        self:SetScript("OnUpdate", nil)
        if button ~= "LeftButton" then return end
        local wasClick = not didDrag
        dragOrigin = nil
        didDrag = false
        if wasClick then
            if BoardSecrets.ToggleBoard then
                BoardSecrets:ToggleBoard()
            end
        else
            -- Persist the new angle
            if BoardSecretsDB then
                BoardSecretsDB.minimapAngle = (GetDB().minimapAngle)
            end
        end
    end)

    b:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("BoardSecrets", 1, 0.82, 0.35)
        GameTooltip:AddLine("|cff9ecbffLeft-click|r to toggle the board", 0.85, 0.85, 0.85)
        GameTooltip:AddLine("|cff9ecbffDrag|r to move around the minimap", 0.85, 0.85, 0.85)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    b:SetShown(not db.minimapHidden)
    PositionMinimapButton()

    minimapButton = b
    return b
end

-- Create (if needed), position and apply saved visibility. Safe to call from
-- combat: creation is skipped and deferred via BoardSecrets._pendingApply.
function BoardSecrets:ApplyMinimapButton()
    local b = CreateMinimapButton()
    if not b then return end
    local db = GetDB()
    PositionMinimapButton()
    b:SetShown(not db.minimapHidden)
end

-- /bs minimap toggle
function BoardSecrets:ToggleMinimapButton()
    local db = GetDB()
    db.minimapHidden = not db.minimapHidden
    self:ApplyMinimapButton()
    return db.minimapHidden
end

function BoardSecrets:ResetMinimapButton()
    local db = GetDB()
    db.minimapAngle = DEFAULT_ANGLE
    db.minimapHidden = false
    self:ApplyMinimapButton()
end
