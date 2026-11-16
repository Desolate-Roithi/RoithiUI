local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local ObjectivesMod = RoithiUI:GetModule("Objectives")
local objState = ns.Objectives or {}
ns.Objectives = objState

local hookedWidgetContainers = setmetatable({}, { __mode = "k" })

local function SharesWidgetPool(tracker)
    if not tracker then return true end
    if tracker == _G.ScenarioObjectiveTracker or tracker == _G.UIWidgetObjectiveTracker then
        return true
    end
    local name = tracker.GetName and tracker:GetName()
    if name == "ScenarioObjectiveTracker" or name == "UIWidgetObjectiveTracker" then
        return true
    end
    if tracker.StageBlock or tracker.ChallengeModeBlock or tracker.ProvingGroundsBlock or tracker.isScenario then
        return true
    end
    if tracker.uiWidgetSet or tracker.widgetSetID then
        return true
    end
    return false
end
objState.SharesWidgetPool = SharesWidgetPool
ObjectivesMod.SharesWidgetPool = SharesWidgetPool

local IsSecret = ns.Utils.IsSecret

function ObjectivesMod:GetStageBlockWidgetHeight(stageBlock)
    if not stageBlock then return nil, false, nil, false end

    local wc = stageBlock.WidgetContainer
    local hasWidget = false

    if wc and not hookedWidgetContainers[wc] and wc.HookScript then
        hookedWidgetContainers[wc] = true
        wc:HookScript("OnSizeChanged", function()
            if self.AlignScenarioElements and not (_G.InCombatLockdown and _G.InCombatLockdown()) then
                ns.Utils.SafeCall(self.AlignScenarioElements, self)
            end
        end)
    end

    if wc and (wc.IsShown == nil or wc:IsShown()) then
        if (wc.HasAnyWidgetsShowing and wc:HasAnyWidgetsShowing())
            or (wc.GetNumWidgetsShowing and wc:GetNumWidgetsShowing() > 0)
        then
            hasWidget = true
        elseif wc.widgetFrames then
            for _, wf in pairs(wc.widgetFrames) do
                if wf and (wf.IsShown == nil or wf:IsShown()) then
                    hasWidget = true
                    break
                end
            end
        end
    end

    if not hasWidget and stageBlock.widgetSetID and type(stageBlock.widgetSetID) == "number" and stageBlock.widgetSetID > 0 then
        if not wc or (wc.IsShown == nil or wc:IsShown()) then
            hasWidget = true
        end
    end

    if not hasWidget then
        return nil, false, nil, false
    end

    local fallbackH = (self.db and self.db.scenarioStageWidgetHeight) or 83
    local measuredHeight = 0
    local measuredWidth = 0
    local sbTop = stageBlock.GetTop and stageBlock:GetTop()

    local lowestBottom = nil
    local hasFrameTexture = false

    if wc and wc.widgetFrames then
        for _, wf in pairs(wc.widgetFrames) do
            if wf and (wf.IsShown == nil or wf:IsShown()) then
                -- Check if this is a complex header widget with a frame texture (Visions / Delves)
                if wf.Frame and wf.Frame.GetHeight then
                    hasFrameTexture = true
                    local fh = wf.Frame:GetHeight() or 0
                    if not ns.Utils.IsSecret(fh) and type(fh) == "number" and fh > measuredHeight then measuredHeight = fh end
                end
                if wf.Frame and wf.Frame.GetWidth then
                    local fw = wf.Frame:GetWidth() or 0
                    if not ns.Utils.IsSecret(fw) and type(fw) == "number" and fw > measuredWidth then measuredWidth = fw end
                elseif wf.GetWidth then
                    local w = wf:GetWidth() or 0
                    if not ns.Utils.IsSecret(w) and type(w) == "number" and w > measuredWidth then measuredWidth = w end
                end

                local b = (wf.Text and wf.Text.IsShown and wf.Text:IsShown() and wf.Text.GetBottom and wf.Text:GetBottom())
                    or (wf.GetBottom and wf:GetBottom())
                if b and not ns.Utils.IsSecret(b) and type(b) == "number" and (not lowestBottom or b < lowestBottom) then
                    lowestBottom = b
                end

                if wf.CurrencyContainer and wf.CurrencyContainer.IsShown and wf.CurrencyContainer:IsShown() and wf.CurrencyContainer.GetBottom then
                    local cb = wf.CurrencyContainer:GetBottom()
                    if cb and not ns.Utils.IsSecret(cb) and type(cb) == "number" and (not lowestBottom or cb < lowestBottom) then
                        lowestBottom = cb
                    end
                end
            end
        end
    end

    if not lowestBottom and wc and wc.GetBottom then
        lowestBottom = wc:GetBottom()
    end

    if sbTop and lowestBottom and not ns.Utils.IsSecret(sbTop) and not ns.Utils.IsSecret(lowestBottom) and type(sbTop) == "number" and type(lowestBottom) == "number" and sbTop > lowestBottom then
        local screenExt = math.floor(sbTop - lowestBottom + 0.5)
        if hasFrameTexture then
            screenExt = screenExt + 4
        end
        if screenExt > measuredHeight then
            measuredHeight = screenExt
        end
    end

    local finalH = (measuredHeight and measuredHeight >= 12) and measuredHeight or fallbackH
    local finalW = (measuredWidth and measuredWidth > 0) and measuredWidth or nil
    return finalH, true, finalW, hasFrameTexture
end

function ObjectivesMod:AlignWidgetContainer(wc, parentBlock, topOffsetY)
    if not wc or not parentBlock then return end
    if not self:IsAwakeningTheMachine() then return end

    -- Pure centering only: center the widget container itself on its parent.
    -- Never mutate, scale, set height, or re-anchor individual pooled widget frames inside!
    if wc.ClearAllPoints and wc.SetPoint then
        wc:ClearAllPoints()
        wc:SetPoint("TOP", parentBlock, "TOP", 0, topOffsetY or 0)
    end
end

function ObjectivesMod:AlignEventTracker(tracker)
    if not tracker then return end
    local otf = _G.ObjectiveTrackerFrame
    local targetWidth = (otf and otf.GetWidth and otf:GetWidth())
    if targetWidth and not IsSecret(targetWidth) and targetWidth > 50 then
        local tw = tracker.GetWidth and tracker:GetWidth() or 0
        if tracker.SetWidth and not IsSecret(tw) and math.abs(tw - targetWidth) > 1 then
            tracker:SetWidth(targetWidth)
        end
        local hw = tracker.Header and tracker.Header.GetWidth and tracker.Header:GetWidth() or 0
        if tracker.Header and tracker.Header.SetWidth and not IsSecret(hw) and math.abs(hw - targetWidth) > 1 then
            tracker.Header:SetWidth(targetWidth)
        end
        if tracker.Block and tracker.Block.SetWidth then
            tracker.Block:SetWidth(math.max(100, targetWidth - 8))
        end
    end

    if tracker.Block then
        if _G.ObjectiveTrackerUIWidgetContainer and self:IsAwakeningTheMachine() then
            self:AlignWidgetContainer(_G.ObjectiveTrackerUIWidgetContainer, tracker.Block, 0)
        end
    end
    if tracker.Header and not self.settingHeaderPoint then
        self.settingHeaderPoint = true
        tracker.Header:ClearAllPoints()
        tracker.Header:SetPoint("TOPLEFT", tracker, "TOPLEFT", 0, 0)
        self.settingHeaderPoint = nil
    end
end

local function AlignScenarioElementsInner(self, sot)
    if sot.EndLayout and not self.hookedScenarioEndLayout then
        self.hookedScenarioEndLayout = true
        _G.hooksecurefunc(sot, "EndLayout", function()
            if not (_G.InCombatLockdown and _G.InCombatLockdown()) then
                ns.Utils.SafeCall(self.AlignScenarioElements, self)
            end
        end)
    end

    if sot.Header then
        self:SkinHeader(sot.Header)
    end

    local sb = sot.StageBlock
    local widgetH, hasWidget, widgetW, hasFrameTexture = nil, false, nil, false
    if sb and self.GetStageBlockWidgetHeight then
        widgetH, hasWidget, widgetW, hasFrameTexture = self:GetStageBlockWidgetHeight(sb)
    end
    local cmBlock = sot.ChallengeModeBlock
    local pgBlock = sot.ProvingGroundsBlock
    local hasDungeonHeader = (cmBlock and cmBlock.IsShown and cmBlock:IsShown())
        or (pgBlock and pgBlock.IsShown and pgBlock:IsShown())

    local isDelve = false
    if _G.C_Scenario and _G.C_Scenario.GetInfo then
        local scenarioInfo = { _G.C_Scenario.GetInfo() }
        local textureKit = scenarioInfo[12]
        if textureKit == "delves-scenario" then
            isDelve = true
        end
    end
    if not isDelve and sb and sb.widgetSetID == 842 then
        isDelve = true
    end
    if not isDelve and _G.C_ScenarioInfo and _G.C_ScenarioInfo.IsTieredEntranceScenario and _G.C_ScenarioInfo.IsTieredEntranceScenario() then
        isDelve = true
    end
    if not isDelve and hasFrameTexture then
        isDelve = true
    end

    local hasToast = not hasWidget and not isDelve and sb and sb.IsShown and sb:IsShown() and (
        (sb.NormalBG and sb.NormalBG.IsShown and sb.NormalBG:IsShown() and (sb.NormalBG:GetAlpha() or 1) > 0.1)
        or (sb.FinalBG and sb.FinalBG.IsShown and sb.FinalBG:IsShown() and (sb.FinalBG:GetAlpha() or 1) > 0.1)
    )

    local isTextOnly = (hasWidget and not hasFrameTexture and not isDelve) or (not hasWidget and not isDelve and not hasToast and not hasDungeonHeader)
    local isDelveWidget = (isDelve or (hasWidget and hasFrameTexture)) and not hasDungeonHeader

    -- Complete Non-Interference: If a standard scenario toast or dungeon header is present, NEVER touch, move, or style it!
    if hasToast or hasDungeonHeader then
        return
    end

    if sb and sb.IsShown and sb:IsShown() and not hasDungeonHeader then
        self:SkinStageBlock(sb)

        local otf = _G.ObjectiveTrackerFrame
        local trackerWidth = (otf and otf.GetWidth and otf:GetWidth()) or (self.db and self.db.detachedWidth) or 235
        if ns.Utils.IsSecret(trackerWidth) or trackerWidth < 100 then trackerWidth = 235 end

        local stageW = (isDelveWidget and (widgetW or 253)) or (isTextOnly and trackerWidth) or ((hasWidget and (widgetW or 253)) or 218)
        local xOffset
        if isDelveWidget then
            local delveXOff = (self.db and self.db.delveWidgetXOffset) or 0
            xOffset = math.floor((trackerWidth - stageW) / 2 + 0.5) + delveXOff
        else
            local stageXOff = (self.db and self.db.scenarioStageXOffset) or 0
            local textOnlyX = 4
            xOffset = textOnlyX + stageXOff
        end
        local defaultStageH = (self.db and self.db.scenarioStageHeight) or 63
        local defaultWidgetH = (self.db and self.db.scenarioStageWidgetHeight) or 83
        local desiredH = isTextOnly and 16 or (isDelveWidget and (widgetH or defaultWidgetH)) or (hasWidget and (widgetH or defaultWidgetH) or defaultStageH)
        local yOffset = -10

        local relTo = sot.Header and sot.Header:IsShown() and sot.Header or (sot.ContentsFrame or sot)
        local relPt = (relTo == (sot.ContentsFrame or sot)) and "TOPLEFT" or "BOTTOMLEFT"

        local isSbPositioned = false
        if sb.GetPoint then
            local p, rel, rp, x, y = sb:GetPoint(1)
            if p == "TOPLEFT" and rel == relTo and rp == relPt
                and not ns.Utils.IsSecret(x) and not ns.Utils.IsSecret(y)
                and math.abs((x or 0) - xOffset) < 0.5 and math.abs((y or 0) - yOffset) < 0.5 then
                isSbPositioned = true
            end
        end

        if not isSbPositioned and sb.ClearAllPoints and sb.SetPoint then
            sb:ClearAllPoints()
            sb:SetPoint("TOPLEFT", relTo, relPt, xOffset, yOffset)
        end
        local curW = sb.GetWidth and sb:GetWidth() or 0
        if sb.SetWidth and (ns.Utils.IsSecret(curW) or math.abs(curW - stageW) > 0.5) then
            sb:SetWidth(stageW)
        end
        local curH = sb.GetHeight and sb:GetHeight() or 0
        if sb.SetHeight and (ns.Utils.IsSecret(curH) or math.abs(curH - desiredH) > 0.5) then
            sb:SetHeight(desiredH)
        end

        if hasWidget and sb.WidgetContainer and self:IsAwakeningTheMachine() then
            self:AlignWidgetContainer(sb.WidgetContainer, sb, 0)
        end
    end

    local SCENARIO_LINE_INSET = 12
    local ob = sot.ObjectivesBlock
    if ob then
        local relTo = (sb and sb:IsShown() and sb)
            or (sot.Header and sot.Header:IsShown() and sot.Header)
            or (sot.ContentsFrame or sot)
        local relPt = (relTo == (sot.ContentsFrame or sot)) and "TOPLEFT" or "BOTTOMLEFT"
        local isUnderStageBlock = (relTo == sb)
        local stageBottomOffsetY = isUnderStageBlock and -4 or -2
        local parentFrame = sot.ContentsFrame or sot

        local isObPositioned = false
        if ob.GetPoint then
            local p, rel, rp, _, y = ob:GetPoint(1)
            if p == "TOP" and rel == relTo and rp == relPt
                and not ns.Utils.IsSecret(y) and math.abs((y or 0) - stageBottomOffsetY) < 0.5 then
                isObPositioned = true
            end
        end

        if not isObPositioned and ob.ClearAllPoints and ob.SetPoint then
            ob:ClearAllPoints()
            ob:SetPoint("RIGHT", parentFrame, "RIGHT", -4, 0)
            ob:SetPoint("LEFT", parentFrame, "LEFT", SCENARIO_LINE_INSET, 0)
            ob:SetPoint("TOP", relTo, relPt, 0, stageBottomOffsetY)
        end

        local forEach = self.ForEachBlockLine or objState.ForEachBlockLine
        if forEach and self:IsAwakeningTheMachine() then
            forEach(ob, function(line)
                if line and self.SkinScenarioLine then
                    self:SkinScenarioLine(line)
                end
            end)
        end

        if ob.usedProgressBars and self:IsAwakeningTheMachine() then
            for _, bar in pairs(ob.usedProgressBars) do
                self:SkinProgressBar(bar)
            end
        end
    end

    if sot.usedProgressBars and self:IsAwakeningTheMachine() then
        for _, bar in pairs(sot.usedProgressBars) do
            self:SkinProgressBar(bar)
        end
    end
end

function ObjectivesMod:AlignScenarioElements()
    if _G.InCombatLockdown and _G.InCombatLockdown() then return end
    if _G.C_ChallengeMode and _G.C_ChallengeMode.IsChallengeModeActive and _G.C_ChallengeMode.IsChallengeModeActive() then return end
    local sot = _G.ScenarioObjectiveTracker
    if not sot or not self.db or not self.db.enabled then return end
    if self.isAligningScenario then return end
    self.isAligningScenario = true
    ns.Utils.SafeCall(AlignScenarioElementsInner, self, sot)
    self.isAligningScenario = nil
end
