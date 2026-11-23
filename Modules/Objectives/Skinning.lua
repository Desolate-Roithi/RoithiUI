local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local ObjectivesMod = RoithiUI:GetModule("Objectives")
local LibRoithi = LibStub("LibRoithi-1.0")
local LSM = LibStub("LibSharedMedia-3.0", true)

local objState = ns.Objectives or {}
ns.Objectives = objState

local skinnedBlocks = objState.skinnedBlocks
local skinnedBars = objState.skinnedBars
local headerDividers = objState.headerDividers
local titleFSCache = objState.titleFSCache
local SUB_TRACKERS = objState.SUB_TRACKERS
local barBackdrops = objState.barBackdrops or setmetatable({}, { __mode = "k" })
objState.barBackdrops = barBackdrops

function ObjectivesMod:ResetSkinningHookGuards()
    if skinnedBlocks then
        for k in pairs(skinnedBlocks) do skinnedBlocks[k] = nil end
    end
    if titleFSCache then
        for k in pairs(titleFSCache) do titleFSCache[k] = nil end
    end
end

local IsSecret = ns.Utils.IsSecret
objState.IsSecret = objState.IsSecret or IsSecret

local function ApplyTypographySafe(target, font, size, outline, shadow)
    if target and ns.Utils and ns.Utils.ApplyTypography then
        ns.Utils.ApplyTypography(target, font, size, outline, shadow)
    end
end

function ObjectivesMod:GetFontPath(fontKey)
    LSM = LSM or (LibStub and LibStub("LibSharedMedia-3.0", true))
    local f = (fontKey and self.db and self.db[fontKey])
        or (self.db and self.db.font)
        or (RoithiUI and RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.General and RoithiUI.db.profile.General.font)
        or "Expressway"
    if LSM and LSM.Fetch and LSM:Fetch("font", f, true) then
        return LSM:Fetch("font", f)
    end
    if LSM and LSM.Fetch and LSM:Fetch("font", "Expressway", true) then
        return LSM:Fetch("font", "Expressway")
    end
    if f and f ~= "Expressway" and not f:find("\\") then
        return f
    end
    return "Interface\\AddOns\\RoithiUI\\Media\\Fonts\\Expressway.ttf"
end

local function IsRegionType(reg, objType)
    return reg and ((reg.GetObjectType and reg:GetObjectType() == objType) or (reg.IsObjectType and reg:IsObjectType(objType)))
end

local function TintButtonRegions(mb, r, g, b, tintFn)
    local count = select("#", mb:GetRegions())
    for i = 1, count do
        local rg = select(i, mb:GetRegions())
        if IsRegionType(rg, "Texture") then
            tintFn(rg)
        end
    end
end

local function KeepButtonRegions(mb, keep)
    local count = select("#", mb:GetRegions())
    for i = 1, count do
        local reg = select(i, mb:GetRegions())
        if reg then
            keep[reg] = true
        end
    end
end

local function ClearHeaderTextureRegions(header, keep)
    local count = select("#", header:GetRegions())
    for i = 1, count do
        local region = select(i, header:GetRegions())
        if IsRegionType(region, "Texture") and not keep[region] and region.SetTexture then
            region:SetTexture("")
        end
    end
end

local function FindHeaderFontString(header)
    local count = select("#", header:GetRegions())
    for i = 1, count do
        local region = select(i, header:GetRegions())
        if IsRegionType(region, "FontString") then
            return region
        end
    end
    return nil
end

local headerKeepScratch = {}
local HEADER_DECOR_NAMES = { "Background", "Line", "LineSheen", "LineGlow", "Divider", "Sheen", "Glow", "Stripe" }
local BAR_DECOR_NAMES = { "Border", "BorderLeft", "BorderRight", "BorderMid", "BarFrame", "BarFrame2", "BarFrame3", "BarBG", "IconBG", "Sheen" }

function ObjectivesMod:SkinHeader(header)
    if not header then return end

    local otf = _G.ObjectiveTrackerFrame
    local parent = header:GetParent()
    local targetWidth = (otf and otf.GetWidth and otf:GetWidth())
    if not targetWidth or (not IsSecret(targetWidth) and targetWidth < 50) then
        targetWidth = (parent and parent.GetWidth and parent:GetWidth()) or 235
    end
    if targetWidth and not IsSecret(targetWidth) and targetWidth > 50 then
        if header.SetWidth then header:SetWidth(targetWidth) end
        local parentFrame = header:GetParent()
        local isShared = parentFrame and ((objState.SharesWidgetPool and objState.SharesWidgetPool(parentFrame)) or parentFrame == _G.ScenarioObjectiveTracker or parentFrame == _G.UIWidgetObjectiveTracker)
        if parentFrame and parentFrame ~= otf and not isShared and parentFrame.SetWidth then
            if not (_G.InCombatLockdown and _G.InCombatLockdown()) then
                parentFrame:SetWidth(targetWidth)
            end
        end
    end

    local mb = header.MinimizeButton
    if mb then
        -- Anti-taint: Preserve Blizzard's native Anchor to <Anchor point="RIGHT" x="-1"/>.
        -- Never call ClearAllPoints() on Blizzard's MinimizeButton to prevent poisoning OnClick.
        -- Reposition only if not already right-anchored (e.g. headless unit tests with mock CENTER default point).
        local hasRightAnchor = false
        if mb.GetNumPoints and mb:GetNumPoints() > 0 and mb.GetPoint then
            local pt, rel, relPt = mb:GetPoint(1)
            if (pt == "RIGHT" or relPt == "RIGHT") and (rel == header or not rel) then
                hasRightAnchor = true
            end
        end
        if not hasRightAnchor and mb.ClearAllPoints and mb.SetPoint then
            mb:ClearAllPoints()
            mb:SetPoint("RIGHT", header, "RIGHT", -4, 0)
        end
        if mb.Show then mb:Show() end

        local hc = self.db.headerColor or self.defaultSettings.headerColor
        local r, g, b = (hc and hc.r) or 0.20, (hc and hc.g) or 0.80, (hc and hc.b) or 1.0
        local function tint(tex)
            if not tex then return end
            if tex.SetDesaturated then tex:SetDesaturated(true) end
            if tex.SetVertexColor then tex:SetVertexColor(r, g, b) end
        end
        tint(mb.GetNormalTexture and mb:GetNormalTexture())
        tint(mb.GetPushedTexture and mb:GetPushedTexture())
        tint(mb.GetHighlightTexture and mb:GetHighlightTexture())
        tint(mb.GetDisabledTexture and mb:GetDisabledTexture())
        if mb.GetRegions then
            TintButtonRegions(mb, r, g, b, tint)
        end
    end

    for k in pairs(headerKeepScratch) do headerKeepScratch[k] = nil end
    if mb then
        headerKeepScratch[mb] = true
        if mb.GetNormalTexture and mb:GetNormalTexture() then headerKeepScratch[mb:GetNormalTexture()] = true end
        if mb.GetPushedTexture and mb:GetPushedTexture() then headerKeepScratch[mb:GetPushedTexture()] = true end
        if mb.GetHighlightTexture and mb:GetHighlightTexture() then headerKeepScratch[mb:GetHighlightTexture()] = true end
        if mb.GetDisabledTexture and mb:GetDisabledTexture() then headerKeepScratch[mb:GetDisabledTexture()] = true end
        if mb.GetRegions then
            KeepButtonRegions(mb, headerKeepScratch)
        end
    end
    if headerDividers[header] then
        headerKeepScratch[headerDividers[header]] = true
    end

    -- Strip decorative textures via SetTexture("") ONLY (anti-taint pattern from EllesmereUI)
    for _, k in ipairs(HEADER_DECOR_NAMES) do
        local tex = header[k]
        if tex and not headerKeepScratch[tex] and tex.SetTexture then
            tex:SetTexture("")
        end
    end

    if header.GetRegions then
        ClearHeaderTextureRegions(header, headerKeepScratch)
    end

    local text = header.Text or header.Title or header.Label or header.HeaderText
    if not text and header.GetRegions then
        text = FindHeaderFontString(header)
    end
    if text then
        local font = self:GetFontPath("headerFont")
        local size = self.db.headerFontSize or 16
        local outline = self:GetFontOutline("headerFontOutline")
        ApplyTypographySafe(text, font, size, outline, self:GetFontShadow("headerFontShadow"))

        local hc = self.db.headerColor or self.defaultSettings.headerColor
        text:SetTextColor(hc.r or 0.20, hc.g or 0.80, hc.b or 1.0, 1.0)

        text:ClearAllPoints()
        text:SetPoint("LEFT", header, "LEFT", 4, 0)
        text:SetPoint("RIGHT", header, "RIGHT", -20, 0)
    end

    self:EnsureAccentDivider(header)
end

function ObjectivesMod:UpdateAllDividers()
    for _, divider in pairs(headerDividers) do
        if divider then
            if not self.db.enabled or not self.db.showAccentDivider then
                divider:Hide()
            else
                divider:SetShown(true)
            end
        end
    end
end

function ObjectivesMod:GetAccentDivider(header)
    return header and headerDividers[header]
end

function ObjectivesMod:EnsureAccentDivider(header)
    if not header or not self.db.showAccentDivider then
        if headerDividers[header] then
            headerDividers[header]:Hide()
        end
        return
    end

    local divider = headerDividers[header]
    if not divider then
        divider = header:CreateTexture(nil, "OVERLAY")
        headerDividers[header] = divider
    end

    local otf = _G.ObjectiveTrackerFrame
    local parent = header:GetParent()
    local targetWidth = (otf and otf.GetWidth and otf:GetWidth())
    if not targetWidth or (not IsSecret(targetWidth) and targetWidth < 50) then
        targetWidth = (parent and parent.GetWidth and parent:GetWidth()) or 235
    end

    if targetWidth and not IsSecret(targetWidth) and targetWidth > 50 then
        divider:ClearAllPoints()
        divider:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, -2)
        divider:SetPoint("BOTTOMRIGHT", header, "BOTTOMLEFT", targetWidth, -2)
    else
        divider:ClearAllPoints()
        divider:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, -2)
        divider:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, -2)
    end

    local thickness = self.db.dividerThickness or 2
    divider:SetHeight(thickness)

    local hc = self.db.headerColor or self.defaultSettings.headerColor
    divider:SetColorTexture(hc.r or 0.20, hc.g or 0.80, hc.b or 1.0, 0.8)
    divider:SetShown(true)
end

function ObjectivesMod:ApplyMasterHeaderVisibility()
    local otf = _G.ObjectiveTrackerFrame
    if not otf then return end

    local hide = self.db.hideMasterHeader == true
    if otf.Header then
        if hide then
            otf.Header:Hide()
            if otf.Header.SetAlpha then otf.Header:SetAlpha(0) end
        else
            otf.Header:Show()
            if otf.Header.SetAlpha then otf.Header:SetAlpha(1) end
        end
    end
    if otf.HeaderMenu then
        if hide then
            otf.HeaderMenu:Hide()
            if otf.HeaderMenu.SetAlpha then otf.HeaderMenu:SetAlpha(0) end
        else
            otf.HeaderMenu:Show()
            if otf.HeaderMenu.SetAlpha then otf.HeaderMenu:SetAlpha(1) end
        end
    end
    if self.db and self.db.attachedToMinimap ~= false then
        if self.ApplyScaleAndHeight then self:ApplyScaleAndHeight() end
        if self.ApplyPosition then self:ApplyPosition() end
    end
    if self.RenderCustomQuestTracker then
        self:RenderCustomQuestTracker()
    end
end

function ObjectivesMod:ApplyQuestIconVisibility(block)
    if not block then return end
    if self.db and self.db.hideQuestIcon then
        if block.poiButton then
            block.poiButton:Hide()
            if block.poiButton.SetAlpha then block.poiButton:SetAlpha(0) end
        end
    end
end

function ObjectivesMod:SkinBlock(block)
    if not block or type(block) ~= "table" then return end
    if not (block.IsObjectType or block.GetObjectType or block.SetPoint) then return end
    local parentMod = block.parentModule
    if parentMod and (parentMod == _G.QuestObjectiveTracker or parentMod == _G.CampaignQuestObjectiveTracker or (objState.SharesWidgetPool and objState.SharesWidgetPool(parentMod))) then
        return
    end

    skinnedBlocks[block] = true

    local font = self:GetFontPath("titleFont")
    local tSize = self.db.titleFontSize or 14
    local outline = self:GetFontOutline("titleFontOutline")
    local tc = self.db.titleColor or self.defaultSettings.titleColor
    local titleShadow = self:GetFontShadow("titleFontShadow")

    local titleFS = self.GetBlockTitleFS and self:GetBlockTitleFS(block)
    if titleFS then
        titleFSCache[block] = titleFS
        ApplyTypographySafe(titleFS, font, tSize, outline, titleShadow)
        if titleFS.SetTextColor then
            titleFS:SetTextColor(tc.r or 0.94, tc.g or 0.96, tc.b or 1.0, 1.0)
        end
    end

    if block.lines then
        for _, line in pairs(block.lines) do
            self:StyleObjectiveLine(line)
        end
    end
    if block.usedLines then
        for _, line in pairs(block.usedLines) do
            self:StyleObjectiveLine(line)
        end
    end
end

function ObjectivesMod:StyleObjectiveLine(line)
    if not line then return end
    local font = self:GetFontPath("objectiveFont")
    local objSize = self.db.objectiveFontSize or 14
    local outline = self:GetFontOutline("objectiveFontOutline")
    local oc = self.db.objectiveColor or self.defaultSettings.objectiveColor
    local useShadow = self:GetFontShadow("objectiveFontShadow")

    if line.Dash and line.Dash.SetFont then
        ApplyTypographySafe(line.Dash, font, objSize, outline, useShadow)
        line.Dash:SetTextColor(oc.r or 0.93, oc.g or 0.95, oc.b or 0.98, 1.0)
    end

    if line.Text and line.Text.SetFont then
        ApplyTypographySafe(line.Text, font, objSize, outline, useShadow)
        line.Text:SetTextColor(oc.r or 0.93, oc.g or 0.95, oc.b or 0.98, 1.0)
    end

    if line.progressBar then
        self:SkinProgressBar(line.progressBar)
    end
end

function ObjectivesMod:SkinProgressBar(bar, forceRefresh)
    if not bar then return end
    if skinnedBars[bar] and not forceRefresh then return end
    skinnedBars[bar] = true

    local sb = bar.Bar or bar
    local skinBars = self.db and self.db.skinProgressBars == true
    local height = (self.db and self.db.progressBarHeight) or 8
    local bg = barBackdrops[bar]

    if skinBars then
        local barTex = LibRoithi:GetStatusBarTexture(self.db.progressBarTexture)
        if bar.Bar and bar.Bar ~= bar and bar.Bar.ClearAllPoints and bar.Bar.SetPoint then
            bar.Bar:ClearAllPoints()
            bar.Bar:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
            bar.Bar:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
        end

        if sb and sb.SetStatusBarTexture then
            sb:SetStatusBarTexture(barTex)
            if sb.SetHeight then sb:SetHeight(height) end
        end
        if bar.SetHeight then bar:SetHeight(height) end

        if not bg then
            bg = CreateFrame("Frame", nil, bar, "BackdropTemplate")
            bg:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
            bg:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
            bg:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\Buttons\\WHITE8X8",
                edgeSize = 1,
                insets = { left = 1, right = 1, top = 1, bottom = 1 },
            })
            bg:SetBackdropColor(0.05, 0.05, 0.05, 0.85)
            bg:SetBackdropBorderColor(0.20, 0.20, 0.20, 1.0)
            bg:SetFrameLevel(math.max(0, bar:GetFrameLevel() - 1))
            barBackdrops[bar] = bg
        end
        if bg then
            local isShown = bar.IsShown and bar:IsShown()
            bg:SetShown(isShown)
            bg:SetAlpha((bar.GetAlpha and bar:GetAlpha()) or 1)
        end

        if sb and sb.GetRegions then
            local activeBarTex = sb.GetStatusBarTexture and sb:GetStatusBarTexture()
            local numBarRegions = select("#", sb:GetRegions())
            for regionIdx = 1, numBarRegions do
                local region = select(regionIdx, sb:GetRegions())
                if region and region.IsObjectType and region:IsObjectType("Texture") and region ~= activeBarTex then
                    if region.SetAlpha then
                        region:SetAlpha(0)
                    end
                end
            end
        end

        for _, k in ipairs(BAR_DECOR_NAMES) do
            local tex = bar[k] or (sb and sb[k])
            if tex and tex.SetAlpha then
                tex:SetAlpha(0)
            end
        end
    elseif bg and bg.Hide then
        bg:Hide()
    end

    local label = (sb and sb.Label) or bar.Label
    if label and label.SetFont then
        local pbFont = self:GetFontPath("progressBarFont") or self:GetFontPath("objectiveFont")
        local pbSize = self.db.progressBarFontSize or self.db.objectiveFontSize or 10
        local pbOutline = self:GetFontOutline("progressBarFontOutline") or self:GetFontOutline("objectiveFontOutline")
        local pbShadow = self:GetFontShadow("progressBarFontShadow")
        ApplyTypographySafe(label, pbFont, pbSize, pbOutline, pbShadow)
        if label.SetDrawLayer then
            label:SetDrawLayer("OVERLAY", 7)
        end
    end
end

local function IsQuestOrWidgetModule(module)
    if not module then return true end
    if module == _G.QuestObjectiveTracker or module == _G.CampaignQuestObjectiveTracker then
        return true
    end
    return (objState.SharesWidgetPool and objState.SharesWidgetPool(module)) == true
end

local function SkinUnseenBlock(block)
    if not skinnedBlocks[block] then
        ObjectivesMod:SkinBlock(block)
    end
end

local function SkinBlizzardModuleVisitor(module)
    if module and module ~= _G.QuestObjectiveTracker and module ~= _G.CampaignQuestObjectiveTracker then
        if module.Header then
            ObjectivesMod:SkinHeader(module.Header)
        end
        if not IsQuestOrWidgetModule(module) then
            ObjectivesMod:SkinExistingBlocks(module)
        end
    end
end

function ObjectivesMod:SkinExistingBlocks(tracker)
    if not tracker or IsQuestOrWidgetModule(tracker) then return end

    local forEachBlock = objState.ForEachTrackerBlock or self.ForEachTrackerBlock
    if forEachBlock then
        forEachBlock(tracker, SkinUnseenBlock)
    end

    if tracker.usedProgressBars then
        for _, bar in pairs(tracker.usedProgressBars) do
            self:SkinProgressBar(bar)
        end
    end
end

function ObjectivesMod:SkinNonQuestBlizzardTrackers()
    local otf = _G.ObjectiveTrackerFrame
    if not otf or not self.db or not self.db.enabled then return end

    if otf.Header then
        self:SkinHeader(otf.Header)
    end
    if otf.HeaderMenu then
        self:SkinHeader(otf.HeaderMenu)
    end

    local sot = _G.ScenarioObjectiveTracker
    if sot and sot.Header then
        self:SkinHeader(sot.Header)
    end

    if otf.ForEachModule then
        otf:ForEachModule(SkinBlizzardModuleVisitor)
    elseif otf.modules then
        for _, module in ipairs(otf.modules) do
            SkinBlizzardModuleVisitor(module)
        end
    end
end

function ObjectivesMod:SkinAllExisting()
    local otf = _G.ObjectiveTrackerFrame
    if not otf or not self.db or not self.db.enabled then return end

    self:SkinNonQuestBlizzardTrackers()

    local titleFont = self:GetFontPath("titleFont")
    local objFont = self:GetFontPath("objectiveFont")
    local titleSize = self.db.titleFontSize or 14
    local objSize = self.db.objectiveFontSize or 14
    local titleOutline = self:GetFontOutline("titleFontOutline")
    local objOutline = self:GetFontOutline("objectiveFontOutline")
    local tc = self.db.titleColor or (self.defaultSettings and self.defaultSettings.titleColor) or { r = 0.94, g = 0.96, b = 1.0 }
    local oc = self.db.objectiveColor or (self.defaultSettings and self.defaultSettings.objectiveColor) or { r = 0.93, g = 0.95, b = 0.98 }
    local titleShadow = self:GetFontShadow("titleFontShadow")
    local objShadow = self:GetFontShadow("objectiveFontShadow")

    for block in pairs(skinnedBlocks) do
        if type(block) == "table" and block.used ~= false and (block.IsShown and block:IsShown()) then
            local titleFS = (self.GetBlockTitleFS and self:GetBlockTitleFS(block)) or titleFSCache[block]
            if titleFS and titleFS.SetFont then
                ApplyTypographySafe(titleFS, titleFont, titleSize, titleOutline, titleShadow)
                if titleFS.SetTextColor then
                    titleFS:SetTextColor(tc.r or 0.94, tc.g or 0.96, tc.b or 1.0, 1.0)
                end
            end

            if self.ForEachBlockLine then
                self:ForEachBlockLine(block, function(line)
                    if line.Text and line.Text.SetFont then
                        ApplyTypographySafe(line.Text, objFont, objSize, objOutline, objShadow)
                        if line.Text.SetTextColor then
                            line.Text:SetTextColor(oc.r or 0.93, oc.g or 0.95, oc.b or 0.98, 1.0)
                        end
                    end
                    if line.Dash and line.Dash.SetFont then
                        ApplyTypographySafe(line.Dash, objFont, objSize, objOutline, objShadow)
                        if line.Dash.SetTextColor then
                            line.Dash:SetTextColor(oc.r or 0.93, oc.g or 0.95, oc.b or 0.98, 1.0)
                        end
                    end
                end)
            end
        end
    end

    if self.RenderCustomQuestTracker then
        self:RenderCustomQuestTracker()
    end
end

function ObjectivesMod:UpdateFonts()
    if not self.db or not self.db.enabled then return end
    local hFont = self:GetFontPath("headerFont")
    local tFont = self:GetFontPath("titleFont")
    local oFont = self:GetFontPath("objectiveFont")
    local hSize = self.db.headerFontSize or 16
    local tSize = self.db.titleFontSize or 14
    local objSize = self.db.objectiveFontSize or 14
    local hOutline = self:GetFontOutline("headerFontOutline")
    local tOutline = self:GetFontOutline("titleFontOutline")
    local oOutline = self:GetFontOutline("objectiveFontOutline")
    local hShadow = self:GetFontShadow("headerFontShadow")
    local tShadow = self:GetFontShadow("titleFontShadow")
    local oShadow = self:GetFontShadow("objectiveFontShadow")

    if _G.ObjectiveTrackerHeaderFont and _G.ObjectiveTrackerHeaderFont.SetFont then
        ApplyTypographySafe(_G.ObjectiveTrackerHeaderFont, hFont, hSize, hOutline, hShadow)
    end
    if _G.ObjectiveTrackerLineFont and _G.ObjectiveTrackerLineFont.SetFont then
        ApplyTypographySafe(_G.ObjectiveTrackerLineFont, oFont, objSize, oOutline, oShadow)
    end

    local otf = _G.ObjectiveTrackerFrame
    if otf then
        local mh = otf.Header or otf.HeaderMenu
        if mh and mh.Text and mh.Text.SetFont then
            ApplyTypographySafe(mh.Text, hFont, hSize, hOutline, hShadow)
        end
    end

    for _, trackerName in ipairs(SUB_TRACKERS) do
        local tracker = _G[trackerName]
        if tracker and tracker.Header and tracker.Header.Text and tracker.Header.Text.SetFont then
            ApplyTypographySafe(tracker.Header.Text, hFont, hSize, hOutline, hShadow)
        end
    end

    local sot = _G.ScenarioObjectiveTracker
    if sot and sot.Header and sot.Header.Text and sot.Header.Text.SetFont then
        ApplyTypographySafe(sot.Header.Text, hFont, hSize, hOutline, hShadow)
    end

    local function formatLine(line)
        if line then
            if line.Dash and line.Dash.SetFont then
                ApplyTypographySafe(line.Dash, oFont, objSize, oOutline, oShadow)
            end
            if line.Text and line.Text.SetFont then
                ApplyTypographySafe(line.Text, oFont, objSize, oOutline, oShadow)
            end
        end
    end

    for block in pairs(skinnedBlocks) do
        local titleFS = titleFSCache[block] or (self.GetBlockTitleFS and self:GetBlockTitleFS(block))
        if titleFS and titleFS.SetFont then
            ApplyTypographySafe(titleFS, tFont, tSize, tOutline, tShadow)
        end

        if self.ForEachBlockLine then
            self:ForEachBlockLine(block, formatLine)
        elseif block.usedLines then
            for _, line in pairs(block.usedLines) do formatLine(line) end
        end
    end

    local pbFont = self:GetFontPath("progressBarFont") or oFont
    local pbSize = self.db.progressBarFontSize or 10
    local pbOutline = self:GetFontOutline("progressBarFontOutline") or oOutline
    local pbShadow = self:GetFontShadow("progressBarFontShadow")
    for bar in pairs(skinnedBars) do
        local sb = bar.Bar or bar
        local label = (sb and sb.Label) or bar.Label
        if label and label.SetFont then
            ApplyTypographySafe(label, pbFont, pbSize, pbOutline, pbShadow)
        end
    end

    self:UpdateAllDividers()
    if self.RenderCustomQuestTracker then
        self:RenderCustomQuestTracker()
    end
end

