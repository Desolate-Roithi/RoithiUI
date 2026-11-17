local addonName, ns = ...
if ns.skipLoad then return end

-- ============================================================================
-- RoithiUI Design System Runtime Tokens & Widget Factory
-- Canonical visual specification: Documentation/DesignSystem.md
-- ============================================================================

local Theme = {}
ns.Theme = Theme

local UI = {}
ns.UI = UI

local WHITE8X8 = "Interface\\Buttons\\WHITE8x8"
local CHECK_TEX = "Interface\\Buttons\\UI-CheckBox-Check"
local FLAT_BACKDROP = {
    bgFile = WHITE8X8,
    edgeFile = WHITE8X8,
    edgeSize = 1,
    insets = { left = 0, right = 0, top = 0, bottom = 0 },
}

Theme.Colors = {
    ObsidianSurface = { r = 0.05, g = 0.05, b = 0.05, a = 0.95 }, -- #0d0d0d
    ObsidianHUD     = { r = 0.05, g = 0.05, b = 0.05, a = 0.85 }, -- #0d0d0d (85% HUD track)
    ObsidianSidebar = { r = 0.04, g = 0.04, b = 0.04, a = 0.96 }, -- #0a0a0a
    ObsidianMuted   = { r = 0.10, g = 0.10, b = 0.10, a = 0.80 }, -- #1a1a1a
    SlateBorder     = { r = 0.20, g = 0.20, b = 0.20, a = 1.00 }, -- #333333
    IceCyan         = { r = 0.20, g = 0.80, b = 1.00, a = 1.00 }, -- #33ccff
    Cobalt          = { r = 0.30, g = 0.60, b = 1.00, a = 1.00 }, -- #4d99ff
    CobaltDark      = { r = 0.15, g = 0.35, b = 0.60, a = 0.90 }, -- #265999
    CobaltCheckFill = { r = 0.15, g = 0.35, b = 0.60, a = 0.55 }, -- #265999 (55% checkbox fill)
    CobaltFill      = { r = 0.20, g = 0.60, b = 1.00, a = 1.00 }, -- #3399ff
    IceTitle        = { r = 0.94, g = 0.96, b = 1.00, a = 1.00 }, -- #f0f5ff
    CrispOffwhite   = { r = 0.93, g = 0.95, b = 0.98, a = 1.00 }, -- #eef3fa
    SilverText      = { r = 0.78, g = 0.82, b = 0.87, a = 1.00 }, -- #c7d1de
    CompleteMint    = { r = 0.20, g = 0.90, b = 0.60, a = 1.00 }, -- #33e699
    HighlightGold   = { r = 1.00, g = 0.82, b = 0.00, a = 1.00 }, -- #ffd100
    DangerRed       = { r = 0.80, g = 0.20, b = 0.20, a = 1.00 }, -- #cc3333
    DangerFill      = { r = 0.20, g = 0.06, b = 0.06, a = 0.90 }, -- #330f0f
    SectionStripBg  = { r = 0.07, g = 0.11, b = 0.15, a = 0.75 },
}

local BUTTON_VARIANTS = {
    Default = {
        bg = { 0.10, 0.10, 0.10, 0.85 },
        hoverBg = { 0.14, 0.14, 0.14, 0.95 },
        border = { 0.20, 0.20, 0.20, 1.00 },
        hoverBorder = { 1.00, 0.82, 0.00, 1.00 },
        text = { 0.93, 0.95, 0.98, 1.00 },
    },
    Primary = {
        bg = { 0.15, 0.35, 0.60, 0.90 },
        hoverBg = { 0.20, 0.44, 0.74, 0.95 },
        border = { 0.30, 0.60, 1.00, 1.00 },
        hoverBorder = { 1.00, 0.82, 0.00, 1.00 },
        text = { 0.94, 0.96, 1.00, 1.00 },
    },
    Destructive = {
        bg = { 0.20, 0.06, 0.06, 0.90 },
        hoverBg = { 0.30, 0.09, 0.09, 0.95 },
        border = { 0.80, 0.20, 0.20, 1.00 },
        hoverBorder = { 1.00, 0.40, 0.40, 1.00 },
        text = { 0.94, 0.96, 1.00, 1.00 },
    },
}

local widgetState = setmetatable({}, { __mode = "k" })

local function SetColorRGBA(texOrRegion, method, color, alphaOverride)
    if not texOrRegion or not texOrRegion[method] then return end
    local r = color.r or color[1] or 0
    local g = color.g or color[2] or 0
    local b = color.b or color[3] or 0
    local a = alphaOverride or color.a or color[4] or 1
    texOrRegion[method](texOrRegion, r, g, b, a)
end

--- Apply crisp 1px WHITE8X8 backdrop using Design System color tokens.
function Theme.ApplyBackdrop(frame, bgColor, borderColor, bgAlphaOverride, edgeSize)
    if not frame then return end
    if not frame.SetBackdrop and _G.Mixin and _G.BackdropTemplateMixin then
        _G.Mixin(frame, _G.BackdropTemplateMixin)
    end
    if not frame.SetBackdrop then return end

    if not edgeSize or edgeSize == 1 then
        frame:SetBackdrop(FLAT_BACKDROP)
    else
        frame:SetBackdrop({
            bgFile = WHITE8X8,
            edgeFile = WHITE8X8,
            edgeSize = edgeSize,
            insets = { left = 0, right = 0, top = 0, bottom = 0 },
        })
    end
    Theme.SetBackdropColors(frame, bgColor, borderColor, bgAlphaOverride)
end

--- Update backdrop fill/border colors without re-calling SetBackdrop (zero table alloc).
function Theme.SetBackdropColors(frame, bgColor, borderColor, bgAlphaOverride)
    if not frame then return end
    local bg = bgColor or Theme.Colors.ObsidianSurface
    local br = borderColor or Theme.Colors.SlateBorder
    SetColorRGBA(frame, "SetBackdropColor", bg, bgAlphaOverride)
    SetColorRGBA(frame, "SetBackdropBorderColor", br)
end

--- Route typography through ns.Utils.ApplyTypography and set token color.
function Theme.ApplyFont(fontString, fontName, size, outline, shadow, color)
    if not fontString then return end
    local utils = ns.Utils or (_G.RoithiUI and _G.RoithiUI.Utils)
    if utils and utils.ApplyTypography then
        utils.ApplyTypography(fontString, fontName or "Roithi Thick", size or 12, outline or "NONE", shadow == true, "Roithi Thick")
    end
    if color and fontString.SetTextColor then
        SetColorRGBA(fontString, "SetTextColor", color)
    end
end

local function StripBlizzardButtonTextures(btn)
    local regions = { "Left", "Right", "Middle", "NormalTexture", "PushedTexture", "DisabledTexture", "HighlightTexture" }
    for _, key in ipairs(regions) do
        local region = btn[key]
        if region and region.SetAlpha then region:SetAlpha(0) end
    end
    if btn.GetNormalTexture and btn:GetNormalTexture() then btn:GetNormalTexture():SetAlpha(0) end
    if btn.GetPushedTexture and btn:GetPushedTexture() then btn:GetPushedTexture():SetAlpha(0) end
    if btn.GetDisabledTexture and btn:GetDisabledTexture() then btn:GetDisabledTexture():SetAlpha(0) end
end

local function RefreshButtonVisual(btn)
    local st = widgetState[btn]
    if not st then return end
    local spec = BUTTON_VARIANTS[st.variant] or BUTTON_VARIANTS.Default
    local showHover = st.hovered and not st.disabled
    local bg = st.active and BUTTON_VARIANTS.Primary.bg or (showHover and spec.hoverBg or spec.bg)
    local br = showHover and spec.hoverBorder or (st.active and BUTTON_VARIANTS.Primary.border or spec.border)
    local tx = st.active and BUTTON_VARIANTS.Primary.text or spec.text
    Theme.SetBackdropColors(btn, bg, br)
    local fs = st.label or (btn.GetFontString and btn:GetFontString())
    if fs and fs.SetTextColor then
        local alpha = st.disabled and 0.45 or 1.0
        fs:SetTextColor(tx[1], tx[2], tx[3], alpha)
    end
end

--- Create a standardized Default, Primary, or Destructive button.
function UI.CreateButton(parent, width, height, text, variant, fontSize)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 100, height or 24)
    StripBlizzardButtonTextures(btn)
    Theme.ApplyBackdrop(btn, BUTTON_VARIANTS.Default.bg, BUTTON_VARIANTS.Default.border)

    local label = btn:CreateFontString(nil, "OVERLAY")
    label:SetPoint("LEFT", btn, "LEFT", 6, 0)
    label:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
    if label.SetJustifyH then label:SetJustifyH("CENTER") end
    if label.SetWordWrap then label:SetWordWrap(false) end
    Theme.ApplyFont(label, "Roithi Thick", fontSize or 11, "NONE", true, Theme.Colors.CrispOffwhite)
    label:SetText(text or "")

    widgetState[btn] = { variant = variant or "Default", active = false, hovered = false, disabled = false, label = label }
    btn.label = label
    RefreshButtonVisual(btn)

    btn.SetText = function(selfBtn, newText)
        label:SetText(newText or "")
    end
    btn.SetVariant = function(selfBtn, newVariant)
        local st = widgetState[selfBtn]
        if st then st.variant = newVariant or "Default" RefreshButtonVisual(selfBtn) end
    end
    btn.SetActive = function(selfBtn, isActive)
        local st = widgetState[selfBtn]
        if st then st.active = (isActive == true) RefreshButtonVisual(selfBtn) end
    end
    btn.SetButtonEnabled = function(selfBtn, enabled)
        local st = widgetState[selfBtn]
        if st then
            st.disabled = (enabled == false)
            if st.disabled then st.hovered = false end
            RefreshButtonVisual(selfBtn)
        end
        if selfBtn.Enable and selfBtn.Disable then
            if enabled == false then selfBtn:Disable() else selfBtn:Enable() end
        end
    end

    btn:SetScript("OnEnter", function(selfBtn)
        local st = widgetState[selfBtn]
        if st and not st.disabled then st.hovered = true RefreshButtonVisual(selfBtn) end
    end)
    btn:SetScript("OnLeave", function(selfBtn)
        local st = widgetState[selfBtn]
        if st then st.hovered = false RefreshButtonVisual(selfBtn) end
    end)
    return btn
end

--- Create a 22x22 [X] close button with DangerRed hover state.
function UI.CreateCloseButton(parent, onClose)
    local btn = UI.CreateButton(parent, 22, 22, "X", "Default", 11)
    if btn.SetPoint then btn:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -8, -8) end
    btn:SetScript("OnEnter", function(selfBtn)
        Theme.SetBackdropColors(selfBtn, Theme.Colors.DangerFill, Theme.Colors.DangerRed)
        if selfBtn.label and selfBtn.label.SetTextColor then
            SetColorRGBA(selfBtn.label, "SetTextColor", Theme.Colors.IceTitle)
        end
    end)
    btn:SetScript("OnLeave", function(selfBtn)
        Theme.SetBackdropColors(selfBtn, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)
        if selfBtn.label and selfBtn.label.SetTextColor then
            SetColorRGBA(selfBtn.label, "SetTextColor", Theme.Colors.SilverText)
        end
    end)
    btn:SetScript("OnClick", function()
        if onClose then onClose() elseif parent and parent.Hide then parent:Hide() end
    end)
    return btn
end

--- Apply canonical 38px header, 1px IceCyan divider, and close button to a modal/window.
function UI.CreateWindowChrome(frame, titleText, subtitleText, options)
    if not frame then return nil end
    options = options or {}
    Theme.ApplyBackdrop(frame, options.bgColor or Theme.Colors.ObsidianSurface, options.borderColor or Theme.Colors.SlateBorder)

    local header = CreateFrame("Frame", nil, frame)
    header:SetHeight(38)
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)

    local title = header:CreateFontString(nil, "OVERLAY")
    title:SetPoint("LEFT", header, "LEFT", 14, 0)
    Theme.ApplyFont(title, "Roithi Thick", options.titleSize or 15, "NONE", true, Theme.Colors.IceTitle)
    title:SetText(titleText or "RoithiUI")

    local subtitle = header:CreateFontString(nil, "OVERLAY")
    subtitle:SetPoint("LEFT", title, "RIGHT", 8, -1)
    Theme.ApplyFont(subtitle, "Roithi Thin", 11, "NONE", true, Theme.Colors.SilverText)
    subtitle:SetText(subtitleText or "")

    local divider = header:CreateTexture(nil, "ARTWORK")
    divider:SetHeight(1)
    divider:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 1, 0)
    divider:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -1, 0)
    if divider.SetColorTexture then
        SetColorRGBA(divider, "SetColorTexture", Theme.Colors.IceCyan, 0.45)
    end

    local closeBtn = nil
    if options.hideClose ~= true then
        closeBtn = UI.CreateCloseButton(header, options.onClose or function() frame:Hide() end)
    end

    return { header = header, title = title, subtitle = subtitle, divider = divider, closeBtn = closeBtn }
end

local function RefreshCheckboxVisual(btn)
    local st = widgetState[btn]
    if not st or not st.box then return end
    local bg = st.checked and Theme.Colors.CobaltCheckFill or Theme.Colors.ObsidianMuted
    local br = st.hovered and Theme.Colors.HighlightGold or (st.checked and Theme.Colors.Cobalt or Theme.Colors.SlateBorder)
    Theme.SetBackdropColors(st.box, bg, br)
    if st.check then st.check:SetShown(st.checked == true) end
end

--- Create a 15x15 Design System checkbox using desaturated UI-CheckBox-Check in IceTitle.
function UI.CreateCheckbox(parent, labelText, getVal, setVal, width)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width or 170, 20)

    local box = CreateFrame("Frame", nil, btn, "BackdropTemplate")
    box:SetSize(15, 15)
    box:SetPoint("LEFT", btn, "LEFT", 0, 0)
    Theme.ApplyBackdrop(box, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)

    local check = box:CreateTexture(nil, "OVERLAY")
    check:SetSize(13, 13)
    check:SetPoint("CENTER", box, "CENTER", 0, 0)
    if check.SetTexture then check:SetTexture(CHECK_TEX) end
    if check.SetTexCoord then check:SetTexCoord(0.16, 0.84, 0.16, 0.84) end
    if check.SetDesaturated then check:SetDesaturated(true) end
    if check.SetVertexColor then SetColorRGBA(check, "SetVertexColor", Theme.Colors.IceTitle) end

    local label = btn:CreateFontString(nil, "OVERLAY")
    label:SetPoint("LEFT", box, "RIGHT", 6, 0)
    label:SetPoint("RIGHT", btn, "RIGHT", -2, 0)
    if label.SetJustifyH then label:SetJustifyH("LEFT") end
    if label.SetWordWrap then label:SetWordWrap(false) end
    Theme.ApplyFont(label, "Roithi Thin", 11, "NONE", true, Theme.Colors.CrispOffwhite)
    label:SetText(labelText or "")

    local initial = getVal and (getVal() == true) or false
    widgetState[btn] = { box = box, check = check, label = label, checked = initial, hovered = false }
    RefreshCheckboxVisual(btn)

    btn.SetChecked = function(selfBtn, state)
        local st = widgetState[selfBtn]
        if st then st.checked = (state == true) RefreshCheckboxVisual(selfBtn) end
    end
    btn.GetChecked = function(selfBtn)
        local st = widgetState[selfBtn]
        return st and st.checked == true or false
    end
    btn:SetScript("OnEnter", function(selfBtn)
        local st = widgetState[selfBtn]
        if st then st.hovered = true RefreshCheckboxVisual(selfBtn) end
    end)
    btn:SetScript("OnLeave", function(selfBtn)
        local st = widgetState[selfBtn]
        if st then st.hovered = false RefreshCheckboxVisual(selfBtn) end
    end)
    btn:SetScript("OnClick", function(selfBtn)
        local nextVal = not selfBtn:GetChecked()
        selfBtn:SetChecked(nextVal)
        if setVal then setVal(nextVal) end
    end)
    btn.box = box
    btn.check = check
    btn.text = label
    return btn
end

local function SnapSliderValue(v, minVal, maxVal, step)
    if not step or step <= 0 then
        return math.min(maxVal, math.max(minVal, v))
    end
    local snapped = math.floor((v - minVal) / step + 0.5) * step + minVal
    return math.min(maxVal, math.max(minVal, snapped))
end

local function FormatSliderText(v, formatter)
    if formatter then return formatter(v) end
    if v == math.floor(v) then return tostring(v) end
    return string.format("%.1f", v)
end

--- Create a 14px flat slider with 10x16 Cobalt thumb, SilverText label, and IceCyan value.
function UI.CreateSlider(parent, labelText, minVal, maxVal, step, getVal, setVal, width, formatter)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(width or 165, 44)

    local label = container:CreateFontString(nil, "OVERLAY")
    label:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
    label:SetPoint("TOPRIGHT", container, "TOPRIGHT", -48, 0)
    if label.SetJustifyH then label:SetJustifyH("LEFT") end
    if label.SetWordWrap then label:SetWordWrap(false) end
    Theme.ApplyFont(label, "Roithi Thin", 10, "NONE", true, Theme.Colors.SilverText)
    label:SetText(labelText or "")

    local valueText = container:CreateFontString(nil, "OVERLAY")
    valueText:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, 0)
    if valueText.SetJustifyH then valueText:SetJustifyH("RIGHT") end
    Theme.ApplyFont(valueText, "Roithi Thick", 11, "NONE", true, Theme.Colors.IceCyan)

    local slider = CreateFrame("Slider", nil, container, "BackdropTemplate")
    slider:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -16)
    slider:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, -16)
    slider:SetHeight(14)
    if slider.SetOrientation then slider:SetOrientation("HORIZONTAL") end
    Theme.ApplyBackdrop(slider, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end

    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 16)
    if thumb.SetColorTexture then SetColorRGBA(thumb, "SetColorTexture", Theme.Colors.Cobalt) end
    if slider.SetThumbTexture then slider:SetThumbTexture(thumb) end

    local initial = SnapSliderValue((getVal and getVal()) or minVal, minVal, maxVal, step)
    slider:SetValue(initial)
    valueText:SetText(FormatSliderText(initial, formatter))

    slider:SetScript("OnValueChanged", function(_, rawVal)
        local v = SnapSliderValue(rawVal, minVal, maxVal, step)
        valueText:SetText(FormatSliderText(v, formatter))
        if setVal then setVal(v) end
    end)

    container.slider = slider
    container.label = label
    container.valueText = valueText
    return container
end

--- Create a 24px section header strip with 3px IceCyan left accent bar.
function UI.CreateSectionHeader(parent, titleText, rightHint, width)
    local strip = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    strip:SetSize(width or 300, 24)
    Theme.ApplyBackdrop(strip, Theme.Colors.SectionStripBg, Theme.Colors.SlateBorder)

    local bar = strip:CreateTexture(nil, "OVERLAY")
    bar:SetWidth(3)
    bar:SetPoint("TOPLEFT", strip, "TOPLEFT", 1, -1)
    bar:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", 1, 1)
    if bar.SetColorTexture then SetColorRGBA(bar, "SetColorTexture", Theme.Colors.IceCyan) end

    local title = strip:CreateFontString(nil, "OVERLAY")
    title:SetPoint("LEFT", bar, "RIGHT", 8, 0)
    Theme.ApplyFont(title, "Roithi Thick", 12, "NONE", true, Theme.Colors.IceCyan)
    title:SetText(titleText or "")

    if rightHint and rightHint ~= "" then
        local hint = strip:CreateFontString(nil, "OVERLAY")
        hint:SetPoint("RIGHT", strip, "RIGHT", -8, 0)
        Theme.ApplyFont(hint, "Roithi Thin", 10, "NONE", true, Theme.Colors.SilverText)
        hint:SetText(rightHint)
        strip.hint = hint
    end
    strip.title = title
    return strip
end

local function StyleArrowButton(btn, atlasName)
    if not btn then return end
    if btn.SetSize then btn:SetSize(8, 8) end
    local normalTex = btn.GetNormalTexture and btn:GetNormalTexture()
    if normalTex and normalTex.SetAtlas then
        normalTex:SetAtlas(atlasName, false)
        if normalTex.SetDesaturated then normalTex:SetDesaturated(true) end
        SetColorRGBA(normalTex, "SetVertexColor", Theme.Colors.SilverText)
        if btn.SetAlpha then btn:SetAlpha(1) end
    elseif btn.SetAlpha then
        btn:SetAlpha(0)
    end
end

--- Strip Blizzard gold textures from UIPanelScrollFrameTemplate and style 8px flat scrollbar.
function UI.StyleScrollBar(scrollFrame)
    if not scrollFrame then return end
    local sb = scrollFrame.ScrollBar or (scrollFrame.GetName and scrollFrame:GetName() and _G[scrollFrame:GetName() .. "ScrollBar"])
    if not sb then return end

    if sb.SetWidth then sb:SetWidth(8) end
    if sb.Track and sb.Track.SetAlpha then sb.Track:SetAlpha(0) end
    local upBtn = sb.ScrollUpButton or (sb.GetName and sb:GetName() and _G[sb:GetName() .. "ScrollUpButton"])
    local downBtn = sb.ScrollDownButton or (sb.GetName and sb:GetName() and _G[sb:GetName() .. "ScrollDownButton"])
    StyleArrowButton(upBtn, "minimal-scrollbar-arrow-top")
    StyleArrowButton(downBtn, "minimal-scrollbar-arrow-bottom")

    local thumb = sb.GetThumbTexture and sb:GetThumbTexture()
    if thumb then
        if thumb.SetTexture then thumb:SetTexture(WHITE8X8) end
        if thumb.SetColorTexture then SetColorRGBA(thumb, "SetColorTexture", Theme.Colors.Cobalt, 0.75) end
        if thumb.SetSize then thumb:SetSize(8, 28) end
    end
    Theme.ApplyBackdrop(sb, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)
end
