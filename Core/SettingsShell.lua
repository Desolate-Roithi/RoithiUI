local addonName, ns = ...
if ns.skipLoad then return end

-- ============================================================================
-- Scoped Obsidian & Ice Shell for Standalone AceConfigDialog ("RoithiUI")
-- Captures pre-skin state and restores on AceGUI:Release so shared widget
-- pools and third-party AceConfig dialogs remain untouched.
-- ============================================================================

local SettingsShell = {}
ns.SettingsShell = SettingsShell

local WHITE8X8 = "Interface\\Buttons\\WHITE8x8"
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
local L = (AceLocale and AceLocale:GetLocale("RoithiUI", true)) or {}

local hookedTargets = setmetatable({}, { __mode = "k" })
local shellChrome = setmetatable({}, { __mode = "k" })
local dropdownBoxes = setmetatable({}, { __mode = "k" })
local checkboxBoxes = setmetatable({}, { __mode = "k" })
local toggleLabels = setmetatable({}, { __mode = "k" })
local savedState = setmetatable({}, { __mode = "k" })
local hookedWidgets = setmetatable({}, { __mode = "k" })
local hookedClicks = setmetatable({}, { __mode = "k" })
local activeAcdRef = nil

local function GetTheme()
    return ns.Theme, ns.UI
end

local function SetColorRGBA(obj, method, c, alphaOverride)
    if not obj or not obj[method] or not c then return end
    obj[method](obj, c.r or c[1] or 0, c.g or c[2] or 0, c.b or c[3] or 0, alphaOverride or c.a or c[4] or 1)
end

local function SetDropdownBoxVisible(box, visible)
    if not box then return end
    local method = visible and "Show" or "Hide"
    for _, key in ipairs({ "bg", "top", "bottom", "left", "right", "arrow" }) do
        if box[key] and box[key][method] then box[key][method](box[key]) end
    end
end

local function SetDropdownBoxColors(box, bgColor, borderColor, arrowColor)
    if not box then return end
    if box.bg then SetColorRGBA(box.bg, "SetColorTexture", bgColor) end
    for _, edge in ipairs({ "top", "bottom", "left", "right" }) do
        if box[edge] then SetColorRGBA(box[edge], "SetColorTexture", borderColor) end
    end
    if box.arrow and arrowColor then SetColorRGBA(box.arrow, "SetVertexColor", arrowColor) end
end

local function IsOwnedByRoithiShell(frame, acdOverride)
    if not frame then return false end
    local dialog = acdOverride or activeAcdRef or (LibStub and LibStub("AceConfigDialog-3.0", true))
    local open = dialog and dialog.OpenFrames and dialog.OpenFrames["RoithiUI"]
    local rootFrame = open and open.frame
    if not rootFrame then return false end
    local cur = frame
    for _ = 1, 10 do
        if cur == rootFrame then return true end
        cur = cur.GetParent and cur:GetParent() or nil
        if not cur then break end
    end
    return false
end

local function EnsureSnap(widget)
    local snap = savedState[widget]
    if not snap then
        snap = { backdrops = {}, alphas = {}, texMods = {} }
        savedState[widget] = snap
    end
    return snap
end

local function SaveAndApplyBackdrop(widget, target, bgColor, borderColor, bgAlpha)
    local Theme = GetTheme()
    if not Theme or not target then return end
    local snap = EnsureSnap(widget)
    if not snap.backdrops[target] then
        snap.backdrops[target] = {
            hadBackdrop = target.SetBackdrop ~= nil,
            bd = target.GetBackdrop and target:GetBackdrop() or nil,
            bg = target.GetBackdropColor and { target:GetBackdropColor() } or nil,
            br = target.GetBackdropBorderColor and { target:GetBackdropBorderColor() } or nil,
        }
    end
    Theme.ApplyBackdrop(target, bgColor, borderColor, bgAlpha)
end

local function SaveAndHideRegion(widget, region)
    if not region or not region.SetAlpha then return end
    local snap = EnsureSnap(widget)
    if snap.alphas[region] == nil then
        snap.alphas[region] = region.GetAlpha and region:GetAlpha() or 1
    end
    region:SetAlpha(0)
end

local function RestoreBackdrops(snap)
    for target, info in pairs(snap.backdrops) do
        if target.SetBackdrop then
            target:SetBackdrop(info.bd)
            if info.bd then
                if info.bg and target.SetBackdropColor then target:SetBackdropColor(unpack(info.bg)) end
                if info.br and target.SetBackdropBorderColor then target:SetBackdropBorderColor(unpack(info.br)) end
            end
        end
    end
end

local function RestoreWidgetState(widget)
    local snap = savedState[widget]
    if not snap then return end
    RestoreBackdrops(snap)
    for region, alpha in pairs(snap.alphas) do
        if region.SetAlpha then region:SetAlpha(alpha) end
    end
    if snap.chromeFrame and shellChrome[snap.chromeFrame] then
        shellChrome[snap.chromeFrame].header:Hide()
    end
    if snap.contentAnchor and widget.content then
        widget.content:ClearAllPoints()
        widget.content:SetPoint("TOPLEFT", 17, -27)
        widget.content:SetPoint("BOTTOMRIGHT", -17, 40)
    end
    if snap.closeBtn then
        snap.closeBtn:ClearAllPoints()
        snap.closeBtn:SetPoint("BOTTOMRIGHT", -27, 17)
        snap.closeBtn:SetSize(100, 20)
    end
    if snap.statusBg then
        snap.statusBg:ClearAllPoints()
        snap.statusBg:SetPoint("BOTTOMLEFT", 15, 15)
        snap.statusBg:SetPoint("BOTTOMRIGHT", -132, 15)
        snap.statusBg:SetHeight(24)
    end
    if snap.titleDrag and snap.titleDrag.EnableMouse then
        snap.titleDrag:EnableMouse(snap.titleDragMouse == true)
    end
    if snap.box then
        SetDropdownBoxVisible(snap.box, false)
    end
    if snap.checkBox then
        SetDropdownBoxVisible(snap.checkBox, false)
        if widget.check and widget.checkbg then
            widget.check:ClearAllPoints()
            if widget.check.SetAllPoints then widget.check:SetAllPoints(widget.checkbg) end
            if widget.check.SetTexCoord then widget.check:SetTexCoord(0, 1, 0, 1) end
        end
    end
    if snap.toggleList then
        for _, lbl in ipairs(snap.toggleList) do lbl:Hide() end
    end
    if snap.treeTexts then
        for _, fs in ipairs(snap.treeTexts) do
            if fs.SetHeight then fs:SetHeight(14) end
        end
    end
    if snap.sliderThumb and snap.sliderThumb.SetSize then
        snap.sliderThumb:SetSize(snap.thumbW or 16, snap.thumbH or 16)
    end
    savedState[widget] = nil
end

local function StripButtonTextures(widget, btn)
    if not btn then return end
    local keys = { "Left", "Right", "Middle", "NormalTexture", "PushedTexture", "DisabledTexture", "HighlightTexture" }
    for _, key in ipairs(keys) do SaveAndHideRegion(widget, btn[key]) end
    local getters = { "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }
    for _, getter in ipairs(getters) do
        if btn[getter] then SaveAndHideRegion(widget, btn[getter](btn)) end
    end
end

local function RefreshFlatButtonStyle(widget, btn, fs)
    local Theme = GetTheme()
    if not Theme or not btn then return end
    StripButtonTextures(widget, btn)
    SaveAndApplyBackdrop(widget, btn, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)
    local textFs = fs or (btn.GetFontString and btn:GetFontString())
    if textFs then
        textFs:ClearAllPoints()
        textFs:SetPoint("LEFT", btn, "LEFT", 8, 0)
        textFs:SetPoint("RIGHT", btn, "RIGHT", -8, 0)
        if textFs.SetJustifyH then textFs:SetJustifyH("CENTER") end
        if textFs.SetJustifyV then textFs:SetJustifyV("MIDDLE") end
        local disabled = btn.IsEnabled and not btn:IsEnabled()
        local color = disabled and { r = 0.5, g = 0.5, b = 0.5, a = 1 } or Theme.Colors.CrispOffwhite
        Theme.ApplyFont(textFs, "Roithi Thick", 11, "NONE", true, color)
    end
end

local function StyleFlatPanelButton(widget, btn, fs)
    local Theme = GetTheme()
    if not Theme or not btn then return end
    RefreshFlatButtonStyle(widget, btn, fs)
    if hookedWidgets[btn] then return end
    hookedWidgets[btn] = true
    local textFs = fs or (btn.GetFontString and btn:GetFontString())
    if btn.HookScript then
        btn:HookScript("OnEnter", function()
            if IsOwnedByRoithiShell(btn) and (not btn.IsEnabled or btn:IsEnabled()) then
                Theme.SetBackdropColors(btn, { r = 0.14, g = 0.14, b = 0.14, a = 0.95 }, Theme.Colors.HighlightGold)
                Theme.ApplyFont(textFs, "Roithi Thick", 11, "NONE", true, Theme.Colors.IceTitle)
            end
        end)
        btn:HookScript("OnLeave", function()
            if IsOwnedByRoithiShell(btn) then RefreshFlatButtonStyle(widget, btn, textFs) end
        end)
        for _, ev in ipairs({ "OnShow", "OnEnable", "OnDisable" }) do
            btn:HookScript(ev, function()
                if IsOwnedByRoithiShell(btn) then RefreshFlatButtonStyle(widget, btn, textFs) end
            end)
        end
    end
end

local function StripAceDialogHeader(widget, frame)
    local snap = EnsureSnap(widget)
    if frame.GetRegions then
        for _, region in ipairs({ frame:GetRegions() }) do
            local tex = region.GetTexture and region:GetTexture()
            local isHeader = tex == 131080 or (type(tex) == "string" and tex:find("UI%-DialogBox%-Header"))
            if isHeader then SaveAndHideRegion(widget, region) end
        end
    end
    SaveAndHideRegion(widget, widget.titlebg)
    SaveAndHideRegion(widget, widget.titletext)
    local titleDrag = widget.titletext and widget.titletext.GetParent and widget.titletext:GetParent()
    if titleDrag and titleDrag ~= frame and titleDrag.EnableMouse and not snap.titleDrag then
        snap.titleDrag = titleDrag
        snap.titleDragMouse = titleDrag.IsMouseEnabled and titleDrag:IsMouseEnabled() or true
        titleDrag:EnableMouse(false)
    end
end

local function MakeHeaderDraggable(header, widget, frame)
    if not header or not frame then return end
    if frame.SetMovable then frame:SetMovable(true) end
    if header.EnableMouse then header:EnableMouse(true) end
    if hookedWidgets[header] then return end
    hookedWidgets[header] = true
    header:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" and frame.StartMoving then frame:StartMoving() end
    end)
    header:SetScript("OnMouseUp", function()
        if frame.StopMovingOrSizing then frame:StopMovingOrSizing() end
        local status = widget.status or widget.localstatus
        if status and frame.GetWidth and frame.GetTop then
            status.width = frame:GetWidth()
            status.height = frame:GetHeight()
            status.top = frame:GetTop()
            status.left = frame:GetLeft()
        end
    end)
end

local function SkinBottomCloseButtons(widget, frame, chromeCloseBtn)
    if not _G.CLOSE or not frame.GetChildren then return nil end
    for _, child in ipairs({ frame:GetChildren() }) do
        if child ~= chromeCloseBtn and child.GetText and child:GetText() == _G.CLOSE then
            StyleFlatPanelButton(widget, child)
            child:ClearAllPoints()
            child:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 12)
            child:SetSize(96, 22)
            EnsureSnap(widget).closeBtn = child
            return child
        end
    end
    return nil
end

local function SkinMainFrame(widget)
    local Theme, UI = GetTheme()
    if not Theme or not UI or not widget or not widget.frame then return end
    local frame = widget.frame
    local snap = EnsureSnap(widget)
    SaveAndApplyBackdrop(widget, frame, Theme.Colors.ObsidianSurface, Theme.Colors.SlateBorder)
    StripAceDialogHeader(widget, frame)

    local chrome = shellChrome[frame]
    if not chrome then
        chrome = UI.CreateWindowChrome(frame, "RoithiUI", L["Settings"] or "Settings", {
            onClose = function() if widget.Hide then widget:Hide() end end,
        })
        shellChrome[frame] = chrome
        MakeHeaderDraggable(chrome.header, widget, frame)
    elseif chrome.header and chrome.header.Show then
        chrome.header:Show()
    end
    snap.chromeFrame = frame
    local closeBtn = SkinBottomCloseButtons(widget, frame, chrome.closeBtn)

    if widget.statustext then
        local statusBg = widget.statustext.GetParent and widget.statustext:GetParent()
        if statusBg and statusBg ~= frame then
            SaveAndApplyBackdrop(widget, statusBg, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)
            if closeBtn then
                snap.statusBg = statusBg
                statusBg:ClearAllPoints()
                statusBg:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 12)
                statusBg:SetPoint("BOTTOMRIGHT", closeBtn, "BOTTOMLEFT", -8, 0)
                statusBg:SetHeight(22)
            end
        end
        Theme.ApplyFont(widget.statustext, "Roithi Thin", 10, "NONE", true, Theme.Colors.SilverText)
    end
    if widget.content then
        snap.contentAnchor = true
        widget.content:ClearAllPoints()
        widget.content:SetPoint("TOPLEFT", 16, -46)
        widget.content:SetPoint("BOTTOMRIGHT", -16, 42)
    end
end

local function SkinTreeToggle(widget, btn, Theme)
    local toggle = btn.toggle
    if not toggle then return end
    StripButtonTextures(widget, toggle)
    toggle:ClearAllPoints()
    toggle:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
    toggle:SetSize(14, 14)
    SaveAndApplyBackdrop(widget, toggle, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)
    local lbl = toggleLabels[toggle]
    if not lbl then
        lbl = toggle:CreateFontString(nil, "OVERLAY")
        lbl:SetPoint("CENTER", toggle, "CENTER", 0, 0)
        toggleLabels[toggle] = lbl
    end
    local groups = (widget.status or widget.localstatus or {}).groups or {}
    local isExpanded = btn.uniquevalue and groups[btn.uniquevalue] == true
    Theme.ApplyFont(lbl, "Roithi Thick", 11, "NONE", true, isExpanded and Theme.Colors.SilverText or Theme.Colors.IceCyan)
    lbl:SetText(isExpanded and "-" or "+")
    lbl:Show()
    local snap = EnsureSnap(widget)
    snap.toggleList = snap.toggleList or {}
    snap.toggleList[#snap.toggleList + 1] = lbl
end

local function SkinTreeButton(widget, btn)
    local Theme = GetTheme()
    if not Theme or not btn then return end
    local hl = btn.GetHighlightTexture and btn:GetHighlightTexture()
    if hl then SaveAndHideRegion(widget, hl) end
    SaveAndHideRegion(widget, btn.HighlightTexture)
    if btn.selected then
        SaveAndApplyBackdrop(widget, btn, Theme.Colors.CobaltDark, Theme.Colors.Cobalt)
    else
        SaveAndApplyBackdrop(widget, btn, { r = 0.04, g = 0.04, b = 0.04, a = 0 }, { r = 0, g = 0, b = 0, a = 0 })
    end
    if btn.text then
        local iconOff = (btn.icon and btn.icon.GetTexture and btn.icon:GetTexture()) and 16 or 0
        local leftOff = iconOff + ((btn.level or 1) == 1 and 8 or 8 * btn.level)
        if btn.text.SetHeight then btn.text:SetHeight(0) end
        if btn.text.SetWordWrap then btn.text:SetWordWrap(false) end
        btn.text:ClearAllPoints()
        btn.text:SetPoint("TOPLEFT", btn, "TOPLEFT", leftOff, -1)
        btn.text:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -24, -1)
        if btn.text.SetJustifyH then btn.text:SetJustifyH("LEFT") end
        if btn.text.SetJustifyV then btn.text:SetJustifyV("MIDDLE") end
        local color = btn.selected and Theme.Colors.IceTitle or Theme.Colors.SilverText
        Theme.ApplyFont(btn.text, btn.level == 1 and "Roithi Thick" or "Roithi Thin", 11, "NONE", true, color)
        local snap = EnsureSnap(widget)
        snap.treeTexts = snap.treeTexts or {}
        snap.treeTexts[#snap.treeTexts + 1] = btn.text
    end
    SkinTreeToggle(widget, btn, Theme)
end

local function RefreshTreeButtons(widget)
    if not widget or not widget.buttons then return end
    for _, btn in ipairs(widget.buttons) do
        SkinTreeButton(widget, btn)
    end
end

local function SkinTreeGroup(widget)
    local Theme, UI = GetTheme()
    if not Theme or not UI then return end
    if widget.treeframe then
        SaveAndApplyBackdrop(widget, widget.treeframe, Theme.Colors.ObsidianSidebar, Theme.Colors.SlateBorder)
    end
    if widget.border then
        SaveAndApplyBackdrop(widget, widget.border, Theme.Colors.ObsidianHUD, Theme.Colors.SlateBorder)
    end
    if widget.scrollbar then UI.StyleScrollBar({ ScrollBar = widget.scrollbar }) end
    RefreshTreeButtons(widget)
    if not hookedWidgets[widget] and _G.hooksecurefunc and widget.RefreshTree then
        hookedWidgets[widget] = true
        _G.hooksecurefunc(widget, "RefreshTree", function(selfWidget)
            if IsOwnedByRoithiShell(selfWidget.frame) then RefreshTreeButtons(selfWidget) end
        end)
    end
end

local function SkinTabButton(widget, tab)
    local Theme = GetTheme()
    if not Theme or not tab then return end
    local texKeys = { "Left", "Middle", "Right", "LeftDisabled", "MiddleDisabled", "RightDisabled", "HighlightTexture" }
    for _, key in ipairs(texKeys) do SaveAndHideRegion(widget, tab[key]) end
    local bg = tab.selected and Theme.Colors.CobaltDark or Theme.Colors.ObsidianMuted
    local br = tab.selected and Theme.Colors.Cobalt or Theme.Colors.SlateBorder
    SaveAndApplyBackdrop(widget, tab, bg, br)
    local fs = tab.Text or (tab.GetFontString and tab:GetFontString())
    Theme.ApplyFont(fs, "Roithi Thick", 11, "NONE", true, tab.selected and Theme.Colors.IceTitle or Theme.Colors.SilverText)
end

local function SkinTabOrInlineGroup(widget)
    local Theme = GetTheme()
    if not Theme then return end
    if widget.border then
        local bg = widget.type == "InlineGroup" and { r = 0.06, g = 0.06, b = 0.06, a = 0.75 } or Theme.Colors.ObsidianHUD
        SaveAndApplyBackdrop(widget, widget.border, bg, Theme.Colors.SlateBorder)
    end
    if widget.type == "InlineGroup" and widget.titletext then
        Theme.ApplyFont(widget.titletext, "Roithi Thick", 12, "NONE", true, Theme.Colors.IceCyan)
    end
    if not widget.tabs then return end
    for _, tab in ipairs(widget.tabs) do SkinTabButton(widget, tab) end
    if not hookedWidgets[widget] and _G.hooksecurefunc and widget.BuildTabs then
        hookedWidgets[widget] = true
        _G.hooksecurefunc(widget, "BuildTabs", function(selfWidget)
            if IsOwnedByRoithiShell(selfWidget.frame) and selfWidget.tabs then
                for _, tab in ipairs(selfWidget.tabs) do SkinTabButton(selfWidget, tab) end
            end
        end)
    end
end

local function GetOrCreateCheckBox(widget, frame, checkbg)
    if not frame or not checkbg or not frame.CreateTexture then return nil end
    local box = checkboxBoxes[frame]
    if not box then
        box = {
            bg = frame:CreateTexture(nil, "BACKGROUND"),
            top = frame:CreateTexture(nil, "BORDER"),
            bottom = frame:CreateTexture(nil, "BORDER"),
            left = frame:CreateTexture(nil, "BORDER"),
            right = frame:CreateTexture(nil, "BORDER"),
        }
        checkboxBoxes[frame] = box
    end
    box.bg:ClearAllPoints()
    box.bg:SetSize(15, 15)
    box.bg:SetPoint("CENTER", checkbg, "CENTER", 0, 0)
    box.top:ClearAllPoints()
    box.top:SetPoint("TOPLEFT", box.bg, "TOPLEFT", 0, 0)
    box.top:SetPoint("TOPRIGHT", box.bg, "TOPRIGHT", 0, 0)
    box.top:SetHeight(1)
    box.bottom:ClearAllPoints()
    box.bottom:SetPoint("BOTTOMLEFT", box.bg, "BOTTOMLEFT", 0, 0)
    box.bottom:SetPoint("BOTTOMRIGHT", box.bg, "BOTTOMRIGHT", 0, 0)
    box.bottom:SetHeight(1)
    box.left:ClearAllPoints()
    box.left:SetPoint("TOPLEFT", box.bg, "TOPLEFT", 0, 0)
    box.left:SetPoint("BOTTOMLEFT", box.bg, "BOTTOMLEFT", 0, 0)
    box.left:SetWidth(1)
    box.right:ClearAllPoints()
    box.right:SetPoint("TOPRIGHT", box.bg, "TOPRIGHT", 0, 0)
    box.right:SetPoint("BOTTOMRIGHT", box.bg, "BOTTOMRIGHT", 0, 0)
    box.right:SetWidth(1)
    EnsureSnap(widget).checkBox = box
    return box
end

local function ApplyCheckBoxColors(widget, Theme, hovered)
    SaveAndHideRegion(widget, widget.checkbg)
    SaveAndHideRegion(widget, widget.highlight)
    local box = GetOrCreateCheckBox(widget, widget.frame, widget.checkbg)
    if box then
        local bg = widget.checked and Theme.Colors.CobaltCheckFill or Theme.Colors.ObsidianMuted
        local br = hovered and Theme.Colors.HighlightGold or (widget.checked and Theme.Colors.Cobalt or Theme.Colors.SlateBorder)
        SetDropdownBoxColors(box, bg, br)
        SetDropdownBoxVisible(box, true)
    end
    if widget.check then
        if box and box.bg then
            widget.check:ClearAllPoints()
            widget.check:SetPoint("CENTER", box.bg, "CENTER", 0, 0)
            widget.check:SetSize(13, 13)
            if widget.check.SetTexCoord then widget.check:SetTexCoord(0.16, 0.84, 0.16, 0.84) end
        end
        if widget.check.SetDesaturated then widget.check:SetDesaturated(true) end
        SetColorRGBA(widget.check, "SetVertexColor", Theme.Colors.IceTitle)
    end
    Theme.ApplyFont(widget.text, "Roithi Thin", 11, "NONE", true, Theme.Colors.CrispOffwhite)
end

local function SkinCheckBoxWidget(widget, Theme)
    ApplyCheckBoxColors(widget, Theme, false)
    if widget.frame and widget.frame.HookScript and not hookedClicks[widget.frame] then
        hookedClicks[widget.frame] = true
        widget.frame:HookScript("OnEnter", function()
            if IsOwnedByRoithiShell(widget.frame) then ApplyCheckBoxColors(widget, Theme, true) end
        end)
        widget.frame:HookScript("OnLeave", function()
            if IsOwnedByRoithiShell(widget.frame) then ApplyCheckBoxColors(widget, Theme, false) end
        end)
    end
    if not hookedWidgets[widget] and _G.hooksecurefunc then
        hookedWidgets[widget] = true
        for _, method in ipairs({ "SetValue", "SetDisabled" }) do
            if widget[method] then
                _G.hooksecurefunc(widget, method, function(selfWidget)
                    if IsOwnedByRoithiShell(selfWidget.frame) then ApplyCheckBoxColors(selfWidget, Theme, false) end
                end)
            end
        end
    end
end

local function ApplySliderColors(widget, Theme)
    if widget.slider then
        SaveAndApplyBackdrop(widget, widget.slider, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)
        local thumb = widget.slider.GetThumbTexture and widget.slider:GetThumbTexture()
        if thumb then
            local snap = EnsureSnap(widget)
            if not snap.sliderThumb and thumb.GetSize then
                snap.sliderThumb = thumb
                snap.thumbW, snap.thumbH = thumb:GetSize()
            end
            if thumb.SetTexture then thumb:SetTexture(WHITE8X8) end
            if thumb.SetSize then thumb:SetSize(10, 16) end
            SetColorRGBA(thumb, "SetColorTexture", Theme.Colors.Cobalt)
        end
    end
    if widget.editbox then
        SaveAndApplyBackdrop(widget, widget.editbox, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)
        Theme.ApplyFont(widget.editbox, "Roithi Thick", 11, "NONE", true, Theme.Colors.IceCyan)
    end
    Theme.ApplyFont(widget.label, "Roithi Thin", 11, "NONE", true, Theme.Colors.SilverText)
end

local function SkinSliderWidget(widget, Theme)
    ApplySliderColors(widget, Theme)
    if widget.editbox and widget.editbox.HookScript and not hookedWidgets[widget.editbox] then
        hookedWidgets[widget.editbox] = true
        widget.editbox:HookScript("OnLeave", function()
            if IsOwnedByRoithiShell(widget.frame) then
                Theme.SetBackdropColors(widget.editbox, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)
            end
        end)
    end
    if not hookedWidgets[widget] and _G.hooksecurefunc and widget.SetDisabled then
        hookedWidgets[widget] = true
        _G.hooksecurefunc(widget, "SetDisabled", function(selfWidget)
            if IsOwnedByRoithiShell(selfWidget.frame) then ApplySliderColors(selfWidget, Theme) end
        end)
    end
end

local function SkinEditBoxWidget(widget, Theme)
    if widget.editbox then
        for _, key in ipairs({ "Left", "Middle", "Right" }) do SaveAndHideRegion(widget, widget.editbox[key]) end
        if widget.editbox.GetRegions then
            for _, region in ipairs({ widget.editbox:GetRegions() }) do
                if region.GetObjectType and region:GetObjectType() == "Texture" then SaveAndHideRegion(widget, region) end
            end
        end
        SaveAndApplyBackdrop(widget, widget.editbox, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)
    end
    Theme.ApplyFont(widget.label, "Roithi Thin", 11, "NONE", true, Theme.Colors.SilverText)
    StyleFlatPanelButton(widget, widget.button)
end

local function AnchorFlatDropdownBox(box, parentFrame, leftOffset)
    box.bg:ClearAllPoints()
    box.bg:SetPoint("BOTTOMLEFT", parentFrame, "BOTTOMLEFT", leftOffset or 0, 2)
    box.bg:SetPoint("BOTTOMRIGHT", parentFrame, "BOTTOMRIGHT", 0, 2)
    box.bg:SetHeight(22)
    box.top:ClearAllPoints()
    box.top:SetPoint("TOPLEFT", box.bg, "TOPLEFT", 0, 0)
    box.top:SetPoint("TOPRIGHT", box.bg, "TOPRIGHT", 0, 0)
    box.top:SetHeight(1)
    box.bottom:ClearAllPoints()
    box.bottom:SetPoint("BOTTOMLEFT", box.bg, "BOTTOMLEFT", 0, 0)
    box.bottom:SetPoint("BOTTOMRIGHT", box.bg, "BOTTOMRIGHT", 0, 0)
    box.bottom:SetHeight(1)
    box.left:ClearAllPoints()
    box.left:SetPoint("TOPLEFT", box.bg, "TOPLEFT", 0, 0)
    box.left:SetPoint("BOTTOMLEFT", box.bg, "BOTTOMLEFT", 0, 0)
    box.left:SetWidth(1)
    box.right:ClearAllPoints()
    box.right:SetPoint("TOPRIGHT", box.bg, "TOPRIGHT", 0, 0)
    box.right:SetPoint("BOTTOMRIGHT", box.bg, "BOTTOMRIGHT", 0, 0)
    box.right:SetWidth(1)
end

local function GetOrCreateDropdownBox(widget, parentFrame, arrowHost, leftOffset)
    local Theme = GetTheme()
    if not Theme or not parentFrame or not parentFrame.CreateTexture then return nil end
    local box = dropdownBoxes[parentFrame]
    if not box then
        box = {
            bg = parentFrame:CreateTexture(nil, "BACKGROUND"),
            top = parentFrame:CreateTexture(nil, "BORDER"),
            bottom = parentFrame:CreateTexture(nil, "BORDER"),
            left = parentFrame:CreateTexture(nil, "BORDER"),
            right = parentFrame:CreateTexture(nil, "BORDER"),
            arrow = (arrowHost or parentFrame):CreateTexture(nil, "OVERLAY"),
        }
        box.arrow:SetSize(12, 12)
        box.arrow:SetPoint("CENTER", arrowHost or box.bg, arrowHost and "CENTER" or "RIGHT", arrowHost and 0 or -10, 0)
        local atlasInfo = _G.C_Texture and _G.C_Texture.GetAtlasInfo and _G.C_Texture.GetAtlasInfo("minimal-scrollbar-arrow-bottom")
        if atlasInfo and box.arrow.SetAtlas then
            box.arrow:SetAtlas("minimal-scrollbar-arrow-bottom", false)
        elseif box.arrow.SetTexture then
            box.arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
        end
        if box.arrow.SetDesaturated then box.arrow:SetDesaturated(true) end
        dropdownBoxes[parentFrame] = box
    end
    AnchorFlatDropdownBox(box, parentFrame, leftOffset)
    SetDropdownBoxColors(box, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder, Theme.Colors.SilverText)
    SetDropdownBoxVisible(box, true)
    EnsureSnap(widget).box = box
    return box
end

local function HookDropdownHover(trigger, box, widget, Theme)
    if not trigger or not trigger.HookScript or hookedWidgets[trigger] then return end
    hookedWidgets[trigger] = true
    trigger:HookScript("OnEnter", function()
        if IsOwnedByRoithiShell(widget.frame) then
            SetDropdownBoxColors(box, Theme.Colors.ObsidianMuted, Theme.Colors.HighlightGold, Theme.Colors.HighlightGold)
        end
    end)
    trigger:HookScript("OnLeave", function()
        if IsOwnedByRoithiShell(widget.frame) then
            SetDropdownBoxColors(box, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder, Theme.Colors.SilverText)
        end
    end)
end

local function ApplyDropdownColors(widget, labelFs, textFs, Theme)
    local disabled = widget.disabled == true
    local lblColor = disabled and { r = 0.5, g = 0.5, b = 0.5, a = 1 } or Theme.Colors.SilverText
    local txtColor = disabled and { r = 0.5, g = 0.5, b = 0.5, a = 1 } or Theme.Colors.CrispOffwhite
    if labelFs then Theme.ApplyFont(labelFs, "Roithi Thin", 11, "NONE", true, lblColor) end
    if textFs and textFs.SetTextColor then SetColorRGBA(textFs, "SetTextColor", txtColor) end
end

local function SkinDropdownWidget(widget, Theme)
    local dd = widget.dropdown
    if dd and dd.GetName and dd:GetName() then
        local dName = dd:GetName()
        for _, suffix in ipairs({ "Left", "Middle", "Right" }) do SaveAndHideRegion(widget, _G[dName .. suffix]) end
    elseif dd then
        for _, key in ipairs({ "Left", "Middle", "Right" }) do SaveAndHideRegion(widget, dd[key]) end
    end
    StripButtonTextures(widget, widget.button)
    local box = GetOrCreateDropdownBox(widget, widget.frame, widget.button, 0)
    if box then
        HookDropdownHover(widget.button, box, widget, Theme)
        HookDropdownHover(widget.button_cover, box, widget, Theme)
    end
    ApplyDropdownColors(widget, widget.label, widget.text, Theme)
    if widget.pullout then
        if widget.pullout.frame then
            SaveAndApplyBackdrop(widget.pullout, widget.pullout.frame, Theme.Colors.ObsidianSurface, Theme.Colors.SlateBorder)
        end
        if widget.pullout.slider then
            SaveAndApplyBackdrop(widget.pullout, widget.pullout.slider, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)
        end
    end
    if not hookedWidgets[widget] and _G.hooksecurefunc then
        hookedWidgets[widget] = true
        for _, m in ipairs({ "SetDisabled", "SetLabel", "SetText", "SetValue" }) do
            if widget[m] then
                _G.hooksecurefunc(widget, m, function(selfWidget)
                    if IsOwnedByRoithiShell(selfWidget.frame) then
                        ApplyDropdownColors(selfWidget, selfWidget.label, selfWidget.text, Theme)
                    end
                end)
            end
        end
    end
end

local function SkinLsmDropdownWidget(widget, Theme)
    local frame = widget.frame
    if not frame then return end
    for _, key in ipairs({ "DLeft", "DMiddle", "DRight" }) do SaveAndHideRegion(widget, frame[key]) end
    StripButtonTextures(widget, frame.dropButton)
    if frame.displayButton then
        SaveAndApplyBackdrop(widget, frame.displayButton, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)
    end
    local box = GetOrCreateDropdownBox(widget, frame, frame.dropButton, frame.displayButton and 45 or 0)
    if box then HookDropdownHover(frame.dropButton, box, widget, Theme) end
    ApplyDropdownColors(widget, frame.label, frame.text, Theme)
    if frame.dropButton and frame.dropButton.HookScript and not hookedClicks[frame.dropButton] then
        hookedClicks[frame.dropButton] = true
        frame.dropButton:HookScript("OnClick", function()
            if IsOwnedByRoithiShell(frame) and widget.dropdown then
                SaveAndApplyBackdrop(widget, widget.dropdown, Theme.Colors.ObsidianSurface, Theme.Colors.SlateBorder)
                if widget.dropdown.slider then
                    SaveAndApplyBackdrop(widget, widget.dropdown.slider, Theme.Colors.ObsidianMuted, Theme.Colors.SlateBorder)
                end
            end
        end)
    end
    if not hookedWidgets[widget] and _G.hooksecurefunc and widget.SetDisabled then
        hookedWidgets[widget] = true
        _G.hooksecurefunc(widget, "SetDisabled", function(selfWidget)
            if IsOwnedByRoithiShell(selfWidget.frame) and selfWidget.frame then
                ApplyDropdownColors(selfWidget, selfWidget.frame.label, selfWidget.frame.text, Theme)
            end
        end)
    end
end

local function SkinInteractiveWidget(widget)
    local Theme = GetTheme()
    if not Theme then return end
    local wType = widget.type
    if wType == "Button" then
        StyleFlatPanelButton(widget, widget.frame, widget.text)
        if not hookedWidgets[widget] and _G.hooksecurefunc and widget.SetDisabled then
            hookedWidgets[widget] = true
            _G.hooksecurefunc(widget, "SetDisabled", function(selfWidget)
                if IsOwnedByRoithiShell(selfWidget.frame) then
                    RefreshFlatButtonStyle(selfWidget, selfWidget.frame, selfWidget.text)
                end
            end)
        end
    elseif wType == "EditBox" then
        SkinEditBoxWidget(widget, Theme)
    elseif wType == "Slider" then
        SkinSliderWidget(widget, Theme)
    elseif wType == "CheckBox" then
        SkinCheckBoxWidget(widget, Theme)
    elseif wType == "Dropdown" then
        SkinDropdownWidget(widget, Theme)
    elseif type(wType) == "string" and wType:find("^LSM30_") then
        SkinLsmDropdownWidget(widget, Theme)
    elseif wType == "Heading" then
        Theme.ApplyFont(widget.label, "Roithi Thick", 12, "NONE", true, Theme.Colors.IceCyan)
    elseif wType == "Label" then
        Theme.ApplyFont(widget.label, "Roithi Thin", 11, "NONE", true, Theme.Colors.CrispOffwhite)
    end
end

local function SkinWidgetTree(widget, depth)
    if not widget or (depth or 0) > 16 then return end
    local wType = widget.type
    if wType == "TreeGroup" then
        SkinTreeGroup(widget)
    elseif wType == "TabGroup" or wType == "InlineGroup" then
        SkinTabOrInlineGroup(widget)
    elseif wType == "ScrollFrame" and widget.scrollbar then
        local _, UI = GetTheme()
        if UI then UI.StyleScrollBar({ ScrollBar = widget.scrollbar }) end
    else
        SkinInteractiveWidget(widget)
    end
    if widget.children then
        for _, child in ipairs(widget.children) do SkinWidgetTree(child, (depth or 0) + 1) end
    end
end

--- Apply Obsidian & Ice chrome + widgets to the active standalone RoithiUI AceConfig frame.
function SettingsShell.SkinOpenFrame(acdOverride)
    local dialog = acdOverride or (LibStub and LibStub("AceConfigDialog-3.0", true))
    activeAcdRef = dialog
    local widget = dialog and dialog.OpenFrames and dialog.OpenFrames["RoithiUI"]
    if not widget then return false end
    SkinMainFrame(widget)
    SkinWidgetTree(widget, 0)
    return true
end

--- Idempotently hook AceConfigDialog & AceGUI:Release scoped strictly to RoithiUI.
function SettingsShell.HookAceConfig(acdOverride, guiOverride)
    local dialog = acdOverride or (LibStub and LibStub("AceConfigDialog-3.0", true))
    local gui = guiOverride or (LibStub and LibStub("AceGUI-3.0", true))
    if not dialog or hookedTargets[dialog] or not _G.hooksecurefunc then return false end
    hookedTargets[dialog] = true

    for _, methodName in ipairs({ "Open", "SelectGroup", "FeedGroup" }) do
        if dialog[methodName] then
            _G.hooksecurefunc(dialog, methodName, function(_, appName)
                if appName == "RoithiUI" then SettingsShell.SkinOpenFrame(dialog) end
            end)
        end
    end
    if gui and gui.Release and not hookedTargets[gui] then
        hookedTargets[gui] = true
        _G.hooksecurefunc(gui, "Release", function(_, releasedWidget)
            RestoreWidgetState(releasedWidget)
        end)
    end
    return true
end
