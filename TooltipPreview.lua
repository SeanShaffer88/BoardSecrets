--============================================================================--
-- BoardSecrets :: TooltipPreview.lua
--============================================================================--
-- Miniature zone-map preview that piggybacks on the GameTooltip shown for a
-- board icon. It renders the current zone's map art layers returned by
-- C_Map.GetMapArtLayers() / C_Map.GetMapArtLayerTextures() and drops a pin
-- (Textures\pin.tga, shipped with the addon) at the entry's coordinates.
-- Falls back to a "no map art" panel when the API or the layers are missing.
--============================================================================--

BoardSecrets = BoardSecrets or {}

local PREVIEW_WIDTH      = 220   -- base preview width in pixels
local PREVIEW_MAX_HEIGHT = 176   -- clamp tall zones; width is recomputed
local TILE_POOL_LIMIT    = 64    -- never create more tile textures than this
local PIN_SIZE           = 22

BoardSecrets.MapPreview = BoardSecrets.MapPreview or {}
local previewFrame       = nil
local tilePool           = nil
local tilePoolCount      = 0

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then
        return nil
    end
    return a, b, c
end

local function NewBackdropFrame(name, parent)
    if BackdropTemplateMixin then
        local frame = CreateFrame("Frame", name, parent)
        Mixin(frame, BackdropTemplateMixin)
        return frame
    end
    return CreateFrame("Frame", name, parent, "BackdropTemplate")
end

local function BuildPreviewFrame()
    local f = NewBackdropFrame("BoardSecretsMapPreview", UIParent)
    f:SetFrameStrata("TOOLTIP")
    f:SetClampedToScreen(true)
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14,
            insets   = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        f:SetBackdropColor(0.06, 0.05, 0.04, 0.96)
        f:SetBackdropBorderColor(0.72, 0.62, 0.32, 1)
    end
    f:SetPoint("TOP", UIParent, "CENTER", 0, 0)
    f:Hide()

    -- Title line: zone name
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -8)
    f.title:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -8)
    f.title:SetJustifyH("LEFT")
    f.title:SetTextColor(1, 0.82, 0.35)
    f.title:SetText("Map Preview")

    -- Container that holds the map art tiles + pin
    f.container = NewBackdropFrame(nil, f)
    f.container:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -28)
    if f.container.SetBackdrop then
        f.container:SetBackdrop({
            bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12,
            insets   = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        f.container:SetBackdropColor(0.02, 0.02, 0.03, 1)
        f.container:SetBackdropBorderColor(0.45, 0.38, 0.22, 1)
    end

    -- Pin marker (faction-neutral, shipped in Textures\pin.tga)
    f.pin = f.container:CreateTexture(nil, "OVERLAY")
    f.pin:SetSize(PIN_SIZE, PIN_SIZE)
    f.pin:SetTexture("Interface\\AddOns\\BoardSecrets\\Textures\\pin")

    -- Shown when map art layers are unavailable
    f.fallback = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.fallback:SetPoint("TOPLEFT", f.container, "TOPLEFT", 10, -10)
    f.fallback:SetPoint("BOTTOMRIGHT", f.container, "BOTTOMRIGHT", -10, 10)
    f.fallback:SetJustifyH("CENTER")
    f.fallback:SetJustifyV("MIDDLE")
    f.fallback:SetTextColor(0.75, 0.72, 0.62, 1)
    f.fallback:SetText("Map art unavailable\nfor this zone.")
    f.fallback:Hide()

    -- Bottom line: coordinates + subzone
    f.coords = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.coords:SetPoint("TOPLEFT", f.container, "BOTTOMLEFT", 2, -4)
    f.coords:SetPoint("TOPRIGHT", f.container, "BOTTOMRIGHT", -2, -4)
    f.coords:SetJustifyH("CENTER")
    f.coords:SetTextColor(0.62, 0.78, 0.95, 1)

    tilePool = {}
    tilePoolCount = 0

    return f
end

local function GetTileTexture(index)
    local tex = tilePool and tilePool[index]
    if tex then
        return tex
    end
    if tilePoolCount >= TILE_POOL_LIMIT then
        return nil
    end
    tilePoolCount = tilePoolCount + 1
    tex = previewFrame.container:CreateTexture(nil, "ARTWORK")
    tilePool[index] = tex
    return tex
end

local function HideTilesFrom(index)
    if not tilePool then return end
    local i = index
    while tilePool[i] do
        tilePool[i]:Hide()
        i = i + 1
    end
end

-- Acquire or lazily create the preview frame. Frame creation is guarded
-- against combat lockdown; returns nil if it cannot be created right now.
function BoardSecrets.MapPreview:Ensure()
    if previewFrame then
        return previewFrame
    end
    if InCombatLockdown() then
        return nil
    end
    previewFrame = BuildPreviewFrame()
    return previewFrame
end

-- Render the map art + pin for mapID at entry.x / entry.y (0-100).
-- Returns true when the preview was shown.
function BoardSecrets.MapPreview:Show(mapID, entry, anchorFrame)
    local f = self:Ensure()
    if not f or not entry then
        return false
    end

    local zoneName = "Zone"
    if BoardSecrets.Data and BoardSecrets.Data.GetZoneName then
        zoneName = BoardSecrets.Data:GetZoneName(mapID) or zoneName
    end
    f.title:SetText(zoneName)

    local xPct = tonumber(entry.x) or 50
    local yPct = tonumber(entry.y) or 50
    f.coords:SetText(string.format("(%.1f, %.1f)  -  %s", xPct, yPct, entry.subzone or "Unknown"))

    local usedTiles = false
    local layerWidth, layerHeight

    local layers
    if C_Map and C_Map.GetMapArtLayers and mapID then
        layers = SafeCall(C_Map.GetMapArtLayers, mapID)
    end

    if layers and #layers > 0 then
        -- The widest layer (last) matches the zone overview art.
        local layerIndex = #layers
        local layer = layers[layerIndex]
        local textures
        if C_Map and C_Map.GetMapArtLayerTextures then
            textures = SafeCall(C_Map.GetMapArtLayerTextures, mapID, layerIndex)
        end

        if layer and textures and #textures > 0 then
            layerWidth  = tonumber(layer.layerWidth)  or 0
            layerHeight = tonumber(layer.layerHeight) or 0
            local tileW = tonumber(layer.tileWidth)  or 256
            local tileH = tonumber(layer.tileHeight) or 256
            if layerWidth > 0 and layerHeight > 0 and tileW > 0 and tileH > 0 then
                local columns = math.max(1, math.floor(layerWidth / tileW + 0.5))
                local rows    = math.max(1, math.ceil(#textures / columns))
                local scale   = PREVIEW_WIDTH / (columns * tileW)

                local scaledTileW = tileW * scale
                local scaledTileH = tileH * scale
                local containerW  = columns * scaledTileW
                local containerH  = math.min(rows * scaledTileH, PREVIEW_MAX_HEIGHT)

                -- If the clamped height would squash tiles, reduce the width instead.
                if containerH < rows * scaledTileH then
                    scale       = PREVIEW_MAX_HEIGHT / (rows * tileH)
                    scaledTileW = tileW * scale
                    scaledTileH = tileH * scale
                    containerW  = columns * scaledTileW
                    containerH  = rows * scaledTileH
                end

                f.container:SetSize(containerW, containerH)
                f.container:ClearAllPoints()
                f.container:SetPoint("TOPLEFT", f, "TOPLEFT",
                    10 + math.floor(math.max(0, PREVIEW_WIDTH - containerW) / 2), -28)

                local texIndex = 1
                for row = 0, rows - 1 do
                    for col = 0, columns - 1 do
                        local tex = GetTileTexture(texIndex)
                        if tex then
                            local path = textures[texIndex]
                            if path then
                                if not tostring(path):match("%.%w+$") then
                                    path = path .. ".blp"
                                end
                                tex:SetTexture(path)
                                tex:SetSize(scaledTileW + 0.5, scaledTileH + 0.5)  -- +0.5 avoids seams
                                tex:ClearAllPoints()
                                tex:SetPoint("TOPLEFT", f.container, "TOPLEFT",
                                    math.floor(col * scaledTileW + 0.5),
                                    -math.floor(row * scaledTileH + 0.5))
                                tex:SetTexCoord(0, 1, 0, 1)
                                tex:Show()
                                texIndex = texIndex + 1
                            end
                        end
                    end
                end
                HideTilesFrom(texIndex)
                usedTiles = true

                -- Pin at the entry's normalized position on the layer art.
                local artH = layerHeight * scale
                f.pin:ClearAllPoints()
                f.pin:SetPoint("CENTER", f.container, "TOPLEFT",
                    (xPct / 100) * containerW,
                    -(yPct / 100) * math.min(artH, containerH))
                f.pin:Show()

                f.fallback:Hide()
            end
        end
    end

    if not usedTiles then
        -- Graceful fallback: dark panel + note. Pin is hidden; coords line carries the info.
        HideTilesFrom(1)
        f.container:SetSize(PREVIEW_WIDTH, 120)
        f.container:ClearAllPoints()
        f.container:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -28)
        f.fallback:Show()
        f.pin:Hide()
    end

    -- Overall size: title + container + coords line + padding.
    local totalHeight = 28 + f.container:GetHeight() + 22 + 8
    f:SetSize(PREVIEW_WIDTH + 20, totalHeight)

    -- Anchor the preview directly under the GameTooltip when possible.
    f:ClearAllPoints()
    if anchorFrame then
        f:SetPoint("TOP", anchorFrame, "BOTTOM", 0, -6)
    elseif GameTooltip and GameTooltip:IsShown() then
        f:SetPoint("TOP", GameTooltip, "BOTTOM", 0, -6)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end

    f:Show()
    return true
end

function BoardSecrets.MapPreview:Hide()
    if previewFrame then
        previewFrame:Hide()
    end
end

-- Pre-create the preview frame at load time (out of combat) so OnEnter can
-- show it instantly, even if the first hover happens during combat.
function BoardSecrets.MapPreview:CreateAtLogin()
    self:Ensure()
end
