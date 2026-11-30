local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local ObjectivesMod = RoithiUI:GetModule("Objectives")
local L = LibStub("AceLocale-3.0"):GetLocale("RoithiUI")
local objState = ns.Objectives or {}
ns.Objectives = objState

local IsSecret = ns.Utils.IsSecret

local hookedSuppressedShow = setmetatable({}, { __mode = "k" })
local hookedSuppressedHeight = setmetatable({}, { __mode = "k" })
local blizzUpdateHooked = setmetatable({}, { __mode = "k" })
local rowPool = {}
local linePool = {}
local barPool = {}
local itemButtonPool = {}
local popupPool = {}

local activeRows = {}
local activePopups = {}
local activeItemQueue = {}
local itemMetaPool = {}
local activeItemCount = 0
local popupEntries = {}
local campaignEntries = {}
local regularEntries = {}
local watchedQuestScratch = {}
local activeRowByQuestID = {}

local renderCtx = {
    qt = nil,
    width = 235,
    offsetX = 4,
    remainingBudget = 850,
    yCursor = 0,
    usedRows = 0,
    usedLines = 0,
    usedBars = 0,
    renderedCount = 0,
    tFont = nil,
    oFont = nil,
    tSize = 14,
    objSize = 14,
    tOutline = "",
    oOutline = "",
    tShadow = true,
    oShadow = true,
    tc = nil,
    oc = nil,
    cc = nil,
    hoverMode = true,
    hideCompleted = true,
}

local rowMetaPool = {}
local rowMetaCount = 0
local objLineMetaPool = {}
local objLineMetaCount = 0

local customContextQuestID = nil
local menuActionHandlers = {}

local function WipeTable(tbl)
    if _G.wipe then
        _G.wipe(tbl)
    else
        for k in pairs(tbl) do
            tbl[k] = nil
        end
    end
    return tbl
end

local function ApplyTypographySafe(target, font, size, outline, shadow)
    if target and ns.Utils and ns.Utils.ApplyTypography then
        ns.Utils.ApplyTypography(target, font, size, outline, shadow)
    end
end

local function SafeInCombat()
    return (_G.InCombatLockdown and _G.InCombatLockdown()) == true
end

local function IsBlizzardQuestTrackerFrame(tracker)
    return tracker == _G.QuestObjectiveTracker or tracker == _G.CampaignQuestObjectiveTracker
end

local function SuppressSingleQuestTracker(mod, tracker)
    if not tracker then return end
    if mod and mod.db and mod.db.enabled == false then return end
    if mod and mod.IsEnabled and not mod:IsEnabled() then return end

    if tracker.SetAlpha then
        tracker:SetAlpha(0)
    end
    if SafeInCombat() then
        if mod then
            mod.pendingBlizzardQuestSuppress = true
        end
        return
    end
    if tracker.SetHeight then
        tracker:SetHeight(0.001)
    end
    if tracker.IsShown and tracker:IsShown() and tracker.Hide then
        tracker:Hide()
    elseif tracker.Hide then
        tracker:Hide()
    end
end

local function OnSuppressedTrackerShow(tracker)
    if ObjectivesMod and (not ObjectivesMod.IsEnabled or ObjectivesMod:IsEnabled()) and ObjectivesMod.db and ObjectivesMod.db.enabled ~= false then
        SuppressSingleQuestTracker(ObjectivesMod, tracker)
    end
end

function ObjectivesMod:SuppressBlizzardQuestTrackers()
    if self.db and self.db.enabled == false then return end
    local qot = _G.QuestObjectiveTracker
    local cqot = _G.CampaignQuestObjectiveTracker

    for i = 1, 2 do
        local tracker = (i == 1) and qot or cqot
        if tracker then
            if _G.hooksecurefunc then
                if tracker.Show and not hookedSuppressedShow[tracker] then
                    hookedSuppressedShow[tracker] = true
                    _G.hooksecurefunc(tracker, "Show", OnSuppressedTrackerShow)
                end
                if tracker.UpdateHeight and not hookedSuppressedHeight[tracker] then
                    hookedSuppressedHeight[tracker] = true
                    _G.hooksecurefunc(tracker, "UpdateHeight", OnSuppressedTrackerShow)
                end
            end
            SuppressSingleQuestTracker(self, tracker)
        end
    end
end

function ObjectivesMod:RestoreBlizzardQuestTrackers()
    if SafeInCombat() then
        self.pendingBlizzardQuestRestore = true
        return
    end
    self.pendingBlizzardQuestSuppress = nil
    self.pendingBlizzardQuestRestore = nil

    local qot = _G.QuestObjectiveTracker
    local cqot = _G.CampaignQuestObjectiveTracker
    for i = 1, 2 do
        local tracker = (i == 1) and qot or cqot
        if tracker then
            if tracker.SetAlpha then
                tracker:SetAlpha(1)
            end
            if tracker.HasContents then
                local hasContents = (tracker:HasContents() == true)
                if tracker.SetShown then
                    tracker:SetShown(hasContents)
                elseif hasContents and tracker.Show then
                    tracker:Show()
                elseif not hasContents and tracker.Hide then
                    tracker:Hide()
                end
            elseif tracker.Show then
                tracker:Show()
            end
            if tracker.UpdateHeight then
                ns.Utils.SafeCall(tracker.UpdateHeight, tracker)
            end
        end
    end
end

local function IsNonQuestTrackerShown(tracker)
    if not tracker or IsBlizzardQuestTrackerFrame(tracker) then return false end
    if tracker.IsShown and not tracker:IsShown() then return false end
    local h = tracker.GetHeight and tracker:GetHeight()
    if h and not IsSecret(h) and type(h) == "number" and h <= 0.5 then
        return false
    end
    return true
end

function ObjectivesMod:MeasureBlizzardNonQuestUsage()
    local otf = _G.ObjectiveTrackerFrame
    if not otf then
        return false, 0, nil, false
    end

    local isBlizzCollapsed = (otf.IsCollapsed and otf:IsCollapsed() == true) or false
    local lowestBottom = nil
    local lowestModule = nil
    local hasVisible = false

    local list = otf.modules
    if list then
        for i = 1, #list do
            local modFrame = list[i]
            if IsNonQuestTrackerShown(modFrame) then
                hasVisible = true
                local b = modFrame.GetBottom and modFrame:GetBottom()
                if b and not IsSecret(b) and type(b) == "number" then
                    if not lowestBottom or b < lowestBottom then
                        lowestBottom = b
                        lowestModule = modFrame
                    end
                elseif not lowestModule then
                    lowestModule = modFrame
                end
            end
        end
    end

    local subTrackers = objState.SUB_TRACKERS
    if subTrackers then
        for i = 1, #subTrackers do
            local modFrame = _G[subTrackers[i]]
            if IsNonQuestTrackerShown(modFrame) then
                hasVisible = true
                local b = modFrame.GetBottom and modFrame:GetBottom()
                if b and not IsSecret(b) and type(b) == "number" then
                    if not lowestBottom or b < lowestBottom then
                        lowestBottom = b
                        lowestModule = modFrame
                    end
                elseif not lowestModule then
                    lowestModule = modFrame
                end
            end
        end
    end

    local otfHeader = otf.Header
    local otfHeaderShown = otfHeader and otfHeader.IsShown and otfHeader:IsShown() and (not otfHeader.GetAlpha or otfHeader:GetAlpha() > 0.05)
    if not hasVisible and otfHeaderShown and (not self.db or self.db.hideMasterHeader ~= true) then
        hasVisible = true
        lowestModule = otfHeader
        lowestBottom = otfHeader.GetBottom and otfHeader:GetBottom()
    end

    if not hasVisible then
        return false, 0, nil, isBlizzCollapsed
    end

    local usedH = 0
    local top = otf.GetTop and otf:GetTop()
    if top and lowestBottom and not IsSecret(top) and not IsSecret(lowestBottom) and type(top) == "number" and type(lowestBottom) == "number" and top > lowestBottom then
        usedH = math.floor(top - lowestBottom + 8 + 0.5)
    elseif lowestModule == otfHeader and otfHeader.GetHeight then
        local hh = otfHeader:GetHeight()
        if hh and not IsSecret(hh) and type(hh) == "number" and hh > 0 then
            usedH = math.floor(hh + 6 + 0.5)
        end
    elseif lowestModule and lowestModule.GetHeight then
        local mh = lowestModule:GetHeight()
        if mh and not IsSecret(mh) and type(mh) == "number" and mh > 0 then
            usedH = math.floor(mh + 28 + 0.5)
        end
    end
    return true, math.max(0, usedH), lowestModule, isBlizzCollapsed
end

function ObjectivesMod:SyncCustomTrackerLayout(forceRender)
    if self.IsEnabled and not self:IsEnabled() then return end
    if not self.db or self.db.enabled == false then return end
    self:SuppressBlizzardQuestTrackers()
    if self.SkinNonQuestBlizzardTrackers then
        self:SkinNonQuestBlizzardTrackers()
    end
    local hasBlizz, usedByBlizzard, width, isBlizzCollapsed = self:LayoutCustomQuestTrackerPosition()
    if forceRender
        or hasBlizz ~= self.lastHasBlizz
        or usedByBlizzard ~= self.lastUsedByBlizzard
        or width ~= self.lastCustomWidth
        or isBlizzCollapsed ~= self.lastBlizzCollapsed
    then
        self:RenderCustomQuestTracker()
    end
end

local function SyncAfterBlizzardUpdate()
    ObjectivesMod.blizzardSyncPending = nil
    ObjectivesMod:SyncCustomTrackerLayout()
end

local function OnBlizzardTrackerUpdate()
    if not ObjectivesMod or ObjectivesMod.blizzardSyncPending then return end
    if ObjectivesMod.IsEnabled and not ObjectivesMod:IsEnabled() then return end
    if not ObjectivesMod.db or ObjectivesMod.db.enabled == false then return end
    ObjectivesMod.blizzardSyncPending = true
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(0, SyncAfterBlizzardUpdate)
    else
        SyncAfterBlizzardUpdate()
    end
end

function ObjectivesMod:HookBlizzardContainerLayout()
    local otf = _G.ObjectiveTrackerFrame
    if not otf then return end
    if not blizzUpdateHooked[otf] and _G.hooksecurefunc then
        blizzUpdateHooked[otf] = true
        if otf.Update then
            _G.hooksecurefunc(otf, "Update", OnBlizzardTrackerUpdate)
        end
        if otf.SetCollapsed then
            _G.hooksecurefunc(otf, "SetCollapsed", OnBlizzardTrackerUpdate)
        end
    end
end

local function OnCollapseDelayTimer()
    ObjectivesMod.customCollapseTimer = nil
    local pendingID = ObjectivesMod.pendingCollapseQuestID
    ObjectivesMod.pendingCollapseQuestID = nil
    if pendingID and ObjectivesMod.hoveredQuestID == pendingID then
        ObjectivesMod.hoveredQuestID = nil
    end
    if ObjectivesMod.IsEnabled and not ObjectivesMod:IsEnabled() then return end
    if ObjectivesMod.RenderCustomQuestTracker then
        ObjectivesMod:RenderCustomQuestTracker()
    end
end

function ObjectivesMod:CancelCustomCollapseTimer()
    if self.customCollapseTimer and self.customCollapseTimer.Cancel then
        self.customCollapseTimer:Cancel()
    end
    self.customCollapseTimer = nil
    self.pendingCollapseQuestID = nil
end

function ObjectivesMod:HandleCustomRowEnter(row)
    if not row or not row.questID then return end
    self:CancelCustomCollapseTimer()
    local prevHovered = self.hoveredQuestID
    self.hoveredQuestID = row.questID
    if row.Highlight and row.Highlight.Show then
        row.Highlight:Show()
    end
    if prevHovered ~= row.questID and self.db and self.db.hoverObjectiveText then
        self:RenderCustomQuestTracker()
    end
    if self.ShowQuestTooltip then
        ns.Utils.SafeCall(self.ShowQuestTooltip, self, row)
    end
end

function ObjectivesMod:HandleCustomRowLeave(row)
    if not row then return end
    if row.Highlight and row.Highlight.Hide then
        row.Highlight:Hide()
    end
    if self.HideQuestTooltip then
        ns.Utils.SafeCall(self.HideQuestTooltip, self, row)
    end
    local qID = row.questID
    if not qID or self.hoveredQuestID ~= qID then return end

    local delay = (self.db and self.db.collapseDelay) or 0.5
    if self.db and self.db.hoverObjectiveText and delay > 0 and _G.C_Timer and _G.C_Timer.NewTimer then
        self:CancelCustomCollapseTimer()
        self.pendingCollapseQuestID = qID
        self.customCollapseTimer = _G.C_Timer.NewTimer(delay, OnCollapseDelayTimer)
    else
        self.hoveredQuestID = nil
        if self.db and self.db.hoverObjectiveText then
            self:RenderCustomQuestTracker()
        end
    end
end

local function OnCustomRowEnter(row)
    ObjectivesMod:HandleCustomRowEnter(row)
end

local function OnCustomRowLeave(row)
    ObjectivesMod:HandleCustomRowLeave(row)
end

local function OpenQuestDetailsUI(questID)
    if not questID then return end
    if _G.QuestMapFrame_OpenToQuestDetails then
        ns.Utils.SafeCall(_G.QuestMapFrame_OpenToQuestDetails, questID)
        return
    end
    if _G.QuestUtil and _G.QuestUtil.OpenQuestDetails then
        ns.Utils.SafeCall(_G.QuestUtil.OpenQuestDetails, questID)
        return
    end
    local cql = _G.C_QuestLog
    local logIndex = cql and cql.GetLogIndexForQuestID and cql.GetLogIndexForQuestID(questID)
    if logIndex and logIndex > 0 and _G.SelectQuestLogEntry then
        _G.SelectQuestLogEntry(logIndex)
        if _G.QuestLogPopupDetailFrame_Show then
            ns.Utils.SafeCall(_G.QuestLogPopupDetailFrame_Show, logIndex)
        elseif _G.ToggleQuestLog then
            ns.Utils.SafeCall(_G.ToggleQuestLog)
        end
    end
end

local function UntrackQuestByID(questID)
    if not questID then return end
    if _G.C_QuestLog and _G.C_QuestLog.RemoveQuestWatch then
        ns.Utils.SafeCall(_G.C_QuestLog.RemoveQuestWatch, questID)
    elseif _G.GetQuestLogIndexByID and _G.RemoveQuestWatch then
        local idx = _G.GetQuestLogIndexByID(questID)
        if idx and idx > 0 then
            ns.Utils.SafeCall(_G.RemoveQuestWatch, idx)
        end
    end
    if ObjectivesMod.QueueQuestTrackerUpdate then
        ObjectivesMod:QueueQuestTrackerUpdate(true)
    end
end

local function AbandonQuestByID(questID)
    if not questID or SafeInCombat() then return end
    if _G.QuestMapQuestOptions_AbandonQuest then
        ns.Utils.SafeCall(_G.QuestMapQuestOptions_AbandonQuest, questID)
        return
    end
    local cql = _G.C_QuestLog
    if cql and cql.SetSelectedQuest and cql.SetAbandonQuest and _G.AbandonQuest then
        cql.SetSelectedQuest(questID)
        cql.SetAbandonQuest()
        if _G.StaticPopup_Show then
            _G.StaticPopup_Show("ABANDON_QUEST", cql.GetTitleForQuestID and cql.GetTitleForQuestID(questID) or "")
        end
    end
end

local function ShareQuestByID(questID)
    if not questID then return end
    if _G.QuestMapQuestOptions_ShareQuest then
        ns.Utils.SafeCall(_G.QuestMapQuestOptions_ShareQuest, questID)
    elseif _G.C_QuestLog and _G.C_QuestLog.GetLogIndexForQuestID and _G.QuestLogPushQuest then
        local idx = _G.C_QuestLog.GetLogIndexForQuestID(questID)
        if idx and idx > 0 then
            ns.Utils.SafeCall(_G.QuestLogPushQuest, idx)
        end
    end
end

local function MenuTrackClicked()
    if customContextQuestID then
        ObjectivesMod:ToggleSuperTrackQuest(customContextQuestID)
    end
end

local function MenuPinClicked()
    if customContextQuestID then
        ObjectivesMod:TogglePinQuest(customContextQuestID)
    end
end

local function MenuDetailsClicked()
    if customContextQuestID then
        OpenQuestDetailsUI(customContextQuestID)
    end
end

local function MenuUntrackClicked()
    if customContextQuestID then
        UntrackQuestByID(customContextQuestID)
    end
end

local function MenuShareClicked()
    if customContextQuestID then
        ShareQuestByID(customContextQuestID)
    end
end

local function MenuAbandonClicked()
    if customContextQuestID then
        AbandonQuestByID(customContextQuestID)
    end
end

menuActionHandlers.track = MenuTrackClicked
menuActionHandlers.pin = MenuPinClicked
menuActionHandlers.details = MenuDetailsClicked
menuActionHandlers.untrack = MenuUntrackClicked
menuActionHandlers.share = MenuShareClicked
menuActionHandlers.abandon = MenuAbandonClicked

local function CustomQuestMenuGenerator(_, rootDescription)
    if not rootDescription or not customContextQuestID then return end
    local qID = customContextQuestID
    local cql = _G.C_QuestLog
    local title = (cql and cql.GetTitleForQuestID and cql.GetTitleForQuestID(qID)) or (L["Quest"] or "Quest")
    rootDescription:CreateTitle(title)
    rootDescription:CreateButton(L["Super-Track Quest"] or "Super-Track Quest", menuActionHandlers.track)
    local isPinned = ObjectivesMod.IsQuestPinned and ObjectivesMod:IsQuestPinned(qID)
    rootDescription:CreateButton(isPinned and (L["Unpin Objectives"] or "Unpin Objectives") or (L["Pin Objectives"] or "Pin Objectives"), menuActionHandlers.pin)
    rootDescription:CreateButton(L["Open Quest Details"] or "Open Quest Details", menuActionHandlers.details)
    if cql and cql.IsPushableQuest and cql.IsPushableQuest(qID) and _G.IsInGroup and _G.IsInGroup() then
        rootDescription:CreateButton(L["Share Quest"] or "Share Quest", menuActionHandlers.share)
    end
    rootDescription:CreateButton(L["Stop Tracking"] or "Stop Tracking", menuActionHandlers.untrack)
    rootDescription:CreateButton(L["Abandon Quest"] or "Abandon Quest", menuActionHandlers.abandon)
end

local function OpenQuestContextMenu(row, questID)
    customContextQuestID = questID
    if _G.MenuUtil and _G.MenuUtil.CreateContextMenu then
        ns.Utils.SafeCall(_G.MenuUtil.CreateContextMenu, row, CustomQuestMenuGenerator)
        return
    end
    OpenQuestDetailsUI(questID)
end

local function OnCustomRowClick(row, mouseButton)
    if not row or not row.questID then return end
    local qID = row.questID
    if _G.IsControlKeyDown and _G.IsControlKeyDown() then
        ObjectivesMod:TogglePinQuest(qID)
        return
    end
    if (_G.IsAltKeyDown and _G.IsAltKeyDown()) or mouseButton == "MiddleButton" then
        ObjectivesMod:ToggleSuperTrackQuest(qID)
        return
    end
    if mouseButton == "LeftButton" and _G.IsShiftKeyDown and _G.IsShiftKeyDown() then
        UntrackQuestByID(qID)
        return
    end
    if mouseButton == "RightButton" then
        OpenQuestContextMenu(row, qID)
        return
    end
    if mouseButton == "LeftButton" then
        if row.isAutoComplete and _G.ShowQuestComplete then
            ns.Utils.SafeCall(_G.ShowQuestComplete, qID)
        else
            OpenQuestDetailsUI(qID)
        end
    end
end

local function OnPopupRowClick(row)
    if not row or not row.questID then return end
    if row.popUpType == "OFFER" and _G.ShowQuestOffer then
        ns.Utils.SafeCall(_G.ShowQuestOffer, row.questID)
    elseif _G.ShowQuestComplete then
        ns.Utils.SafeCall(_G.ShowQuestComplete, row.questID)
    else
        OpenQuestDetailsUI(row.questID)
    end
end

local function OnItemBtnEnter(btn)
    ObjectivesMod:CancelCustomCollapseTimer()
    local row = btn and btn.questID and activeRowByQuestID[btn.questID]
    if row and row.Highlight and row.Highlight.Show then
        row.Highlight:Show()
    end
    if btn and btn.logIndex and _G.GameTooltip and _G.GameTooltip.SetQuestLogSpecialItem then
        _G.GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
        ns.Utils.SafeCall(_G.GameTooltip.SetQuestLogSpecialItem, _G.GameTooltip, btn.logIndex)
        _G.GameTooltip:Show()
    end
end

local function OnItemBtnLeave(btn)
    if _G.GameTooltip then
        _G.GameTooltip:Hide()
    end
    local row = btn and btn.questID and activeRowByQuestID[btn.questID]
    if row and row.Highlight and row.Highlight.Hide then
        row.Highlight:Hide()
    end
    local hoveredRow = ObjectivesMod.hoveredQuestID and activeRowByQuestID[ObjectivesMod.hoveredQuestID]
    if hoveredRow then
        ObjectivesMod:HandleCustomRowLeave(hoveredRow)
    end
end

local function SetCollapseButtonSymbol(header, isCollapsed)
    if not header or not header.MinimizeButton then return end
    if header.MinimizeButton.Text and header.MinimizeButton.Text.SetText then
        header.MinimizeButton.Text:SetText(isCollapsed and "+" or "-")
    end
end

local function OnMasterHeaderClick()
    ObjectivesMod.customMasterCollapsed = not ObjectivesMod.customMasterCollapsed
    if ObjectivesMod.RenderCustomQuestTracker then
        ObjectivesMod:RenderCustomQuestTracker()
    end
end

local function OnCampaignHeaderClick()
    ObjectivesMod.customCampaignCollapsed = not ObjectivesMod.customCampaignCollapsed
    if ObjectivesMod.RenderCustomQuestTracker then
        ObjectivesMod:RenderCustomQuestTracker()
    end
end

local function OnRegularHeaderClick()
    ObjectivesMod.customRegularCollapsed = not ObjectivesMod.customRegularCollapsed
    if ObjectivesMod.RenderCustomQuestTracker then
        ObjectivesMod:RenderCustomQuestTracker()
    end
end

local function SafeWidgetCall(widget, methodName, ...)
    if widget and widget[methodName] then
        return widget[methodName](widget, ...)
    end
    return nil
end

local function CreateCustomHeader(parent, labelText, onClickFn)
    local header = CreateFrame("Button", nil, parent)
    SafeWidgetCall(header, "SetHeight", 22)
    SafeWidgetCall(header, "RegisterForClicks", "LeftButtonUp")
    SafeWidgetCall(header, "SetScript", "OnClick", onClickFn)

    local text = header.CreateFontString and header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if text then
        SafeWidgetCall(text, "SetPoint", "LEFT", header, "LEFT", 4, 0)
        SafeWidgetCall(text, "SetPoint", "RIGHT", header, "RIGHT", -20, 0)
        SafeWidgetCall(text, "SetJustifyH", "LEFT")
        SafeWidgetCall(text, "SetText", labelText or "")
    end
    header.Text = text

    local mb = CreateFrame("Button", nil, header)
    SafeWidgetCall(mb, "SetSize", 16, 16)
    SafeWidgetCall(mb, "SetPoint", "RIGHT", header, "RIGHT", -4, 0)
    SafeWidgetCall(mb, "SetScript", "OnClick", onClickFn)
    local mbText = mb.CreateFontString and mb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if mbText then
        SafeWidgetCall(mbText, "SetPoint", "CENTER", mb, "CENTER", 0, 0)
        SafeWidgetCall(mbText, "SetText", "-")
    end
    mb.Text = mbText
    header.MinimizeButton = mb

    return header
end

function ObjectivesMod:EnsureQuestTracker()
    if self.questTracker then
        return self.questTracker
    end

    local f = CreateFrame("Frame", "RoithiQuestTrackerFrame", _G.UIParent)
    SafeWidgetCall(f, "SetSize", 235, 100)
    SafeWidgetCall(f, "SetClampedToScreen", false)

    f.masterHeader = CreateCustomHeader(f, L["Objectives"] or "Objectives", OnMasterHeaderClick)
    f.campaignHeader = CreateCustomHeader(f, _G.TRACKER_HEADER_CAMPAIGN_QUESTS or "Campaign Quests", OnCampaignHeaderClick)
    f.questHeader = CreateCustomHeader(f, _G.TRACKER_HEADER_QUESTS or "Quests", OnRegularHeaderClick)
    f.rows = activeRows

    self.questTracker = f
    return f
end

function ObjectivesMod:GetCustomQuestRows()
    return activeRows
end

local function AcquirePopupRow(parent, idx)
    local btn = popupPool[idx]
    if not btn then
        btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
        SafeWidgetCall(btn, "RegisterForClicks", "LeftButtonUp")
        SafeWidgetCall(btn, "SetScript", "OnClick", OnPopupRowClick)
        SafeWidgetCall(btn, "SetHeight", 34)
        if btn.SetBackdrop then
            btn:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\Buttons\\WHITE8X8",
                edgeSize = 1,
                insets = { left = 1, right = 1, top = 1, bottom = 1 },
            })
            SafeWidgetCall(btn, "SetBackdropColor", 0.05, 0.05, 0.05, 0.85)
            SafeWidgetCall(btn, "SetBackdropBorderColor", 0.30, 0.70, 1.0, 0.9)
        end
        local title = btn.CreateFontString and btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        if title then
            SafeWidgetCall(title, "SetPoint", "TOPLEFT", btn, "TOPLEFT", 6, -4)
            SafeWidgetCall(title, "SetPoint", "RIGHT", btn, "RIGHT", -6, 0)
            SafeWidgetCall(title, "SetJustifyH", "LEFT")
        end
        btn.TitleText = title

        local sub = btn.CreateFontString and btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        if sub then
            SafeWidgetCall(sub, "SetPoint", "TOPLEFT", title, "BOTTOMLEFT", 0, -2)
            SafeWidgetCall(sub, "SetPoint", "RIGHT", btn, "RIGHT", -6, 0)
            SafeWidgetCall(sub, "SetJustifyH", "LEFT")
        end
        btn.SubText = sub

        popupPool[idx] = btn
    end
    SafeWidgetCall(btn, "SetParent", parent)
    return btn
end

local function AcquireQuestRow(parent, idx)
    local row = rowPool[idx]
    if not row then
        row = CreateFrame("Button", nil, parent)
        SafeWidgetCall(row, "RegisterForClicks", "LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
        SafeWidgetCall(row, "EnableMouse", true)
        SafeWidgetCall(row, "SetScript", "OnEnter", OnCustomRowEnter)
        SafeWidgetCall(row, "SetScript", "OnLeave", OnCustomRowLeave)
        SafeWidgetCall(row, "SetScript", "OnClick", OnCustomRowClick)

        local hl = row.CreateTexture and row:CreateTexture(nil, "BACKGROUND")
        if hl then
            SafeWidgetCall(hl, "SetAllPoints", row)
            SafeWidgetCall(hl, "SetColorTexture", 0.20, 0.60, 1.0, 0.12)
            SafeWidgetCall(hl, "Hide")
        end
        row.Highlight = hl

        local title = row.CreateFontString and row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        if title then
            SafeWidgetCall(title, "SetPoint", "TOPLEFT", row, "TOPLEFT", 0, 0)
            SafeWidgetCall(title, "SetPoint", "RIGHT", row, "RIGHT", 0, 0)
            SafeWidgetCall(title, "SetJustifyH", "LEFT")
            SafeWidgetCall(title, "SetWordWrap", true)
        end
        row.HeaderText = title
        row.lines = {}

        rowPool[idx] = row
    end
    SafeWidgetCall(row, "SetParent", parent)
    return row
end

local function AcquireLineFrame(row, lineIdx)
    local line = linePool[lineIdx]
    if not line then
        line = CreateFrame("Frame", nil, row)
        SafeWidgetCall(line, "SetHeight", 16)

        local dash = line.CreateFontString and line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        if dash then
            SafeWidgetCall(dash, "SetPoint", "TOPLEFT", line, "TOPLEFT", 0, 0)
            SafeWidgetCall(dash, "SetJustifyH", "LEFT")
        end
        line.Dash = dash

        local text = line.CreateFontString and line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        if text then
            SafeWidgetCall(text, "SetPoint", "TOPLEFT", line, "TOPLEFT", 12, 0)
            SafeWidgetCall(text, "SetPoint", "RIGHT", line, "RIGHT", 0, 0)
            SafeWidgetCall(text, "SetJustifyH", "LEFT")
            SafeWidgetCall(text, "SetWordWrap", true)
        end
        line.Text = text

        linePool[lineIdx] = line
    end
    SafeWidgetCall(line, "SetParent", row)
    return line
end

local function AcquireProgressBar(row, barIdx)
    local bar = barPool[barIdx]
    if not bar then
        bar = CreateFrame("Frame", nil, row)
        SafeWidgetCall(bar, "SetHeight", 14)

        local sb = CreateFrame("StatusBar", nil, bar)
        SafeWidgetCall(sb, "SetAllPoints", bar)
        SafeWidgetCall(sb, "SetStatusBarTexture", "Interface\\Buttons\\WHITE8X8")
        SafeWidgetCall(sb, "SetMinMaxValues", 0, 100)
        SafeWidgetCall(sb, "SetValue", 0)
        bar.Bar = sb

        local label = sb.CreateFontString and sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        if label then
            SafeWidgetCall(label, "SetPoint", "CENTER", sb, "CENTER", 0, 0)
        end
        sb.Label = label
        bar.Label = label

        barPool[barIdx] = bar
    end
    SafeWidgetCall(bar, "SetParent", row)
    return bar
end

local function AcquireItemButton(btnIdx)
    local btn = itemButtonPool[btnIdx]
    if not btn then
        btn = CreateFrame("Button", "RoithiQuestTrackerItemButton" .. tostring(btnIdx), _G.UIParent, "SecureActionButtonTemplate")
        SafeWidgetCall(btn, "SetSize", 24, 24)
        SafeWidgetCall(btn, "RegisterForClicks", "AnyUp", "AnyDown")
        SafeWidgetCall(btn, "SetFrameStrata", "HIGH")
        SafeWidgetCall(btn, "SetScript", "OnEnter", OnItemBtnEnter)
        SafeWidgetCall(btn, "SetScript", "OnLeave", OnItemBtnLeave)

        local icon = btn.CreateTexture and btn:CreateTexture(nil, "ARTWORK")
        if icon then
            SafeWidgetCall(icon, "SetAllPoints", btn)
        end
        btn.Icon = icon

        local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
        if cd then
            SafeWidgetCall(cd, "SetAllPoints", btn)
        end
        btn.Cooldown = cd

        local countOverlay = CreateFrame("Frame", nil, btn)
        if countOverlay then
            SafeWidgetCall(countOverlay, "SetAllPoints", btn)
            if countOverlay.EnableMouse then SafeWidgetCall(countOverlay, "EnableMouse", false) end
            if btn.GetFrameLevel and countOverlay.SetFrameLevel then
                SafeWidgetCall(countOverlay, "SetFrameLevel", (btn:GetFrameLevel() or 0) + 5)
            end
        end
        local countParent = countOverlay or btn
        local count = countParent.CreateFontString and countParent:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        if count then
            SafeWidgetCall(count, "SetPoint", "BOTTOMRIGHT", countParent, "BOTTOMRIGHT", -1, 1)
        end
        btn.Count = count

        itemButtonPool[btnIdx] = btn
    end
    return btn
end

local function NextRowMeta()
    rowMetaCount = rowMetaCount + 1
    local meta = rowMetaPool[rowMetaCount]
    if not meta then
        meta = { objectives = {} }
        rowMetaPool[rowMetaCount] = meta
    else
        WipeTable(meta.objectives)
    end
    meta.questID = nil
    meta.id = nil
    meta.title = nil
    meta.level = nil
    meta.isCampaign = false
    meta.isComplete = false
    meta.isAutoComplete = false
    meta.itemLink = nil
    meta.itemIcon = nil
    meta.itemCharges = nil
    meta.logIndex = nil
    meta.index = rowMetaCount
    return meta
end

local function NextObjLineMeta()
    objLineMetaCount = objLineMetaCount + 1
    local m = objLineMetaPool[objLineMetaCount]
    if not m then
        m = {}
        objLineMetaPool[objLineMetaCount] = m
    end
    m.text = nil
    m.finished = false
    m.type = nil
    m.percent = nil
    return m
end

local function ReadRetailObjectives(questID, outList)
    local ok, objs = ns.Utils.SafeCall(_G.C_QuestLog.GetQuestObjectives, questID)
    if not ok or type(objs) ~= "table" then return 0 end

    local count = 0
    for i = 1, #objs do
        local obj = objs[i]
        if obj then
            local m = NextObjLineMeta()
            m.text = obj.text
            m.finished = obj.finished == true
            m.type = obj.type
            if obj.type == "progressbar" and _G.GetQuestProgressBarPercent then
                local okPct, pct = ns.Utils.SafeCall(_G.GetQuestProgressBarPercent, questID)
                if okPct and type(pct) == "number" and not IsSecret(pct) then
                    m.percent = pct
                end
            end
            count = count + 1
            outList[count] = m
        end
    end
    return count
end

local function ReadClassicObjectives(logIndex, outList)
    if not logIndex or logIndex <= 0 or not _G.GetNumQuestLeaderBoards or not _G.GetQuestLogLeaderBoard then
        return 0
    end
    local count = 0
    local numLB = _G.GetNumQuestLeaderBoards(logIndex) or 0
    for i = 1, numLB do
        local desc, objType, isDone = _G.GetQuestLogLeaderBoard(i, logIndex)
        if desc then
            local m = NextObjLineMeta()
            m.text = desc
            m.finished = (isDone == true or isDone == 1)
            m.type = objType
            count = count + 1
            outList[count] = m
        end
    end
    return count
end

local function ReadQuestObjectives(questID, logIndex, outList)
    if _G.C_QuestLog and _G.C_QuestLog.GetQuestObjectives then
        return ReadRetailObjectives(questID, outList)
    end
    return ReadClassicObjectives(logIndex, outList)
end

local function PopulateQuestMeta(meta, questID, logIndex, watchIndex)
    meta.questID = questID
    meta.id = questID
    meta.index = watchIndex
    meta.logIndex = logIndex
    meta.isCampaign = (_G.C_CampaignInfo and _G.C_CampaignInfo.IsCampaignQuest and _G.C_CampaignInfo.IsCampaignQuest(questID) == true) or false
    meta.isComplete = ObjectivesMod:IsQuestComplete(questID)
    meta.level = objState.GetQuestLevel and objState.GetQuestLevel(questID) or 0

    local rawTitle = (_G.C_QuestLog and _G.C_QuestLog.GetTitleForQuestID and _G.C_QuestLog.GetTitleForQuestID(questID))
    if (not rawTitle or IsSecret(rawTitle) or rawTitle == "") and logIndex and logIndex > 0 and _G.GetQuestLogTitle then
        rawTitle = _G.GetQuestLogTitle(logIndex)
    end
    if rawTitle and IsSecret(rawTitle) then
        meta.secretTitle = rawTitle
        meta.title = ""
    else
        meta.secretTitle = nil
        meta.title = rawTitle or ""
    end

    meta.isAutoComplete = false
    if _G.C_QuestLog and _G.C_QuestLog.IsComplete and meta.isComplete and _G.GetQuestLogIsAutoComplete then
        local ac = logIndex and _G.GetQuestLogIsAutoComplete(logIndex)
        meta.isAutoComplete = (ac == true or ac == 1)
    end

    if logIndex and logIndex > 0 and _G.GetQuestLogSpecialItemInfo then
        local okItem, link, icon, charges, showWhenComplete = ns.Utils.SafeCall(_G.GetQuestLogSpecialItemInfo, logIndex)
        if okItem and link and (not meta.isComplete or showWhenComplete) then
            meta.itemLink = link
            meta.itemIcon = icon
            meta.itemCharges = charges
        end
    end

    ReadQuestObjectives(questID, logIndex, meta.objectives)
end

local function CollectCustomQuestData(self)
    WipeTable(popupEntries)
    WipeTable(campaignEntries)
    WipeTable(regularEntries)
    WipeTable(watchedQuestScratch)
    rowMetaCount = 0
    objLineMetaCount = 0

    if objState.UpdateQuestLogData then
        ns.Utils.SafeCall(objState.UpdateQuestLogData)
    end

    if _G.GetNumAutoQuestPopUps and _G.GetAutoQuestPopUp then
        local numPop = _G.GetNumAutoQuestPopUps() or 0
        for i = 1, numPop do
            local qID, popUpType = _G.GetAutoQuestPopUp(i)
            if qID and not IsSecret(qID) and type(qID) == "number" and qID > 0 then
                local m = NextRowMeta()
                m.questID = qID
                m.id = qID
                m.popUpType = popUpType or "COMPLETE"
                m.title = (_G.C_QuestLog and _G.C_QuestLog.GetTitleForQuestID and _G.C_QuestLog.GetTitleForQuestID(qID)) or (L["Quest"] or "Quest")
                popupEntries[#popupEntries + 1] = m
            end
        end
    end

    local turnedIn = objState.turnedInQuestIDs
    local cql = _G.C_QuestLog
    if cql and cql.GetNumQuestWatches and cql.GetQuestIDForQuestWatchIndex then
        local numWatches = cql.GetNumQuestWatches() or 0
        for i = 1, numWatches do
            local qID = cql.GetQuestIDForQuestWatchIndex(i)
            if qID and not IsSecret(qID) and type(qID) == "number" and qID > 0 and not watchedQuestScratch[qID] and not (turnedIn and turnedIn[qID]) then
                local isTask = cql.IsQuestTask and cql.IsQuestTask(qID)
                local isBounty = cql.IsQuestBounty and cql.IsQuestBounty(qID)
                if not isTask and not isBounty then
                    watchedQuestScratch[qID] = true
                    local logIdx = cql.GetLogIndexForQuestID and cql.GetLogIndexForQuestID(qID)
                    local meta = NextRowMeta()
                    PopulateQuestMeta(meta, qID, logIdx, i)
                    if meta.isCampaign then
                        campaignEntries[#campaignEntries + 1] = meta
                    else
                        regularEntries[#regularEntries + 1] = meta
                    end
                end
            end
        end
    elseif _G.GetNumQuestWatches and _G.GetQuestIndexForWatch and _G.GetQuestLogTitle then
        local numWatches = _G.GetNumQuestWatches() or 0
        for i = 1, numWatches do
            local logIdx = _G.GetQuestIndexForWatch(i)
            if logIdx and logIdx > 0 then
                local _, _, _, isHeader, _, _, _, qID = _G.GetQuestLogTitle(logIdx)
                if not isHeader and qID and not IsSecret(qID) and type(qID) == "number" and qID > 0 and not watchedQuestScratch[qID] and not (turnedIn and turnedIn[qID]) then
                    watchedQuestScratch[qID] = true
                    local meta = NextRowMeta()
                    PopulateQuestMeta(meta, qID, logIdx, i)
                    regularEntries[#regularEntries + 1] = meta
                end
            end
        end
    end

    local sortFn = (self.db and self.db.sortQuestsByZone ~= false) and (self.SortInfosByCurrentZone or objState.SortInfosByCurrentZone)
    if sortFn then
        if #campaignEntries > 1 then
            sortFn(campaignEntries)
        end
        if #regularEntries > 1 then
            sortFn(regularEntries)
        end
    end
end

local function BuildFormattedQuestTitle(self, entry)
    if entry.secretTitle then
        return entry.secretTitle
    end
    local qID = entry.questID
    local lvl = entry.level or 0
    local baseText = entry.title or ""
    if IsSecret(baseText) or type(baseText) ~= "string" then
        return baseText
    end
    if objState.GetCleanQuestTitle then
        local cleaned = objState.GetCleanQuestTitle(nil, qID, baseText)
        if cleaned and cleaned ~= "" then
            baseText = cleaned
        end
    end

    local colorCode = nil
    if objState.ResolveQuestDifficultyColor then
        local diff = objState.ResolveQuestDifficultyColor(qID, lvl)
        if diff then
            colorCode = string.format("|cff%02x%02x%02x", math.floor((diff.r or 1) * 255 + 0.5), math.floor((diff.g or 1) * 255 + 0.5), math.floor((diff.b or 1) * 255 + 0.5))
        end
    end

    local isRetail = ns.IsRetail or (_G.WOW_PROJECT_ID and _G.WOW_PROJECT_MAINLINE and _G.WOW_PROJECT_ID == _G.WOW_PROJECT_MAINLINE)
    local showInfinity = (not isRetail) and (self.db.showForeverQuestInfinity ~= false) and objState.IsForeverQuest and objState.IsForeverQuest(qID)
    local showLevel = (self.db.showQuestLevel ~= false) and lvl and lvl > 0

    local isSuperTracked = false
    if self.db.showFocusIndicator ~= false and _G.C_SuperTrack and _G.C_SuperTrack.GetSuperTrackedQuestID then
        isSuperTracked = (_G.C_SuperTrack.GetSuperTrackedQuestID() == qID)
    end
    local isPinned = self:IsQuestPinned(qID)
    local isComplete = (self.db.showCompletedQuestIndicator ~= false) and entry.isComplete

    local prefix = ""
    if isSuperTracked then
        prefix = prefix .. "|TInterface\\ChatFrame\\ChatFrameExpandArrow:10:10:0:0|t "
    end
    if isPinned then
        prefix = prefix .. "|cffffd200*|r "
    end
    if isComplete then
        prefix = prefix .. "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12:0:0|t "
    end

    local fc = self.db.foreverColor or (self.defaultSettings and self.defaultSettings.foreverColor) or { r = 0.30, g = 0.60, b = 1.0 }
    local infR = math.floor((fc.r or 0.30) * 255 + 0.5)
    local infG = math.floor((fc.g or 0.60) * 255 + 0.5)
    local infB = math.floor((fc.b or 1.0) * 255 + 0.5)
    local infinityStr = showInfinity and string.format("|TInterface\\AddOns\\%s\\Media\\Textures\\Infinity:12:12:0:0:64:64:0:64:0:64:%d:%d:%d|t", addonName or "RoithiUI", infR, infG, infB) or ""

    if colorCode then
        if showLevel and showInfinity then
            return string.format("%s%s %s[%d]|r %s%s|r", prefix, infinityStr, colorCode, lvl, colorCode, baseText)
        elseif showLevel then
            return string.format("%s%s[%d]|r %s%s|r", prefix, colorCode, lvl, colorCode, baseText)
        elseif showInfinity then
            return string.format("%s%s %s%s|r", prefix, infinityStr, colorCode, baseText)
        else
            return prefix .. colorCode .. baseText .. "|r"
        end
    end

    if showLevel and showInfinity then
        return string.format("%s%s [%d] %s", prefix, infinityStr, lvl, baseText)
    elseif showLevel then
        return string.format("%s[%d] %s", prefix, lvl, baseText)
    elseif showInfinity then
        return string.format("%s%s %s", prefix, infinityStr, baseText)
    end
    return prefix .. baseText
end

local function ApplySectionHeaderStyle(self, header, width, isCollapsed)
    if not header then return end
    if header.SetWidth then header:SetWidth(width) end
    SetCollapseButtonSymbol(header, isCollapsed)

    local hFont = self.GetFontPath and self:GetFontPath("headerFont") or "Interface\\AddOns\\RoithiUI\\Media\\Fonts\\Expressway.ttf"
    local hSize = (self.db and self.db.headerFontSize) or 16
    local hOutline = self.GetFontOutline and self:GetFontOutline("headerFontOutline") or ""
    local hShadow = self.GetFontShadow and self:GetFontShadow("headerFontShadow")
    local hc = (self.db and self.db.headerColor) or (self.defaultSettings and self.defaultSettings.headerColor) or { r = 0.20, g = 0.80, b = 1.0 }

    if header.Text then
        ApplyTypographySafe(header.Text, hFont, hSize, hOutline, hShadow)
        header.Text:SetTextColor(hc.r or 0.20, hc.g or 0.80, hc.b or 1.0, 1.0)
    end
    if header.MinimizeButton and header.MinimizeButton.Text then
        ApplyTypographySafe(header.MinimizeButton.Text, hFont, hSize, hOutline, hShadow)
        header.MinimizeButton.Text:SetTextColor(hc.r or 0.20, hc.g or 0.80, hc.b or 1.0, 1.0)
    end
    if self.EnsureAccentDivider then
        self:EnsureAccentDivider(header)
    end
end

function ObjectivesMod:UpdateCustomItemButtonsAlpha(alpha)
    local a = alpha or (self.trackerHiddenByAddon and 0 or 1)
    for i = 1, #itemButtonPool do
        local btn = itemButtonPool[i]
        if btn and btn.SetAlpha then
            btn:SetAlpha(a)
        end
    end
end

local function ResolveItemButtonCooldown(btn)
    if not btn then return nil end
    if btn.logIndex and _G.GetQuestLogSpecialItemCooldown then
        local ok, start, duration, enable = ns.Utils.SafeCall(_G.GetQuestLogSpecialItemCooldown, btn.logIndex)
        if ok and start ~= nil then
            return start, duration, enable
        end
    end
    local itemID = type(btn.itemLink) == "string" and tonumber(btn.itemLink:match("item:(%d+)"))
    if itemID then
        local getCD = (_G.C_Item and _G.C_Item.GetItemCooldown) or _G.GetItemCooldown
        if getCD then
            local ok, start, duration, enable = ns.Utils.SafeCall(getCD, itemID)
            if ok and start ~= nil then
                return start, duration, enable
            end
        end
    end
    return nil
end

local function UpdateSingleItemButtonCooldown(btn)
    if not btn or not btn.Cooldown then return end
    local start, duration, enable = ResolveItemButtonCooldown(btn)
    if IsSecret(start) or IsSecret(duration) or IsSecret(enable) or start == nil then
        return
    end
    duration = duration or 0
    if _G.CooldownFrame_Set then
        ns.Utils.SafeCall(_G.CooldownFrame_Set, btn.Cooldown, start, duration, enable)
    elseif type(start) == "number" and type(duration) == "number" and start > 0 and duration > 0 then
        if btn.Cooldown.SetCooldown then
            btn.Cooldown:SetCooldown(start, duration)
        end
    elseif btn.Cooldown.Clear then
        btn.Cooldown:Clear()
    end
    if btn.Icon and btn.Icon.SetVertexColor then
        if type(duration) == "number" and duration > 0 and enable == 0 then
            btn.Icon:SetVertexColor(0.4, 0.4, 0.4)
        else
            btn.Icon:SetVertexColor(1, 1, 1)
        end
    end
end

function ObjectivesMod:UpdateCustomQuestItemCooldowns()
    for i = 1, #itemButtonPool do
        local btn = itemButtonPool[i]
        if btn and (not btn.IsShown or btn:IsShown()) and (btn.logIndex or btn.itemLink) then
            UpdateSingleItemButtonCooldown(btn)
        end
    end
end

function ObjectivesMod:SyncCustomQuestItemButtons()
    if SafeInCombat() then
        self.pendingCustomItemUpdate = true
        self:UpdateCustomQuestItemCooldowns()
        return
    end
    self.pendingCustomItemUpdate = nil

    if not self.anchor and self.EnsureAnchor then
        self:EnsureAnchor()
    end
    local anchorRef = self.anchor or _G.ObjectiveTrackerFrame or _G.UIParent
    local otf = _G.ObjectiveTrackerFrame
    local topLift = 0
    if self.lastHasBlizz and self.db and self.db.attachedToMinimap ~= false and self.db.hideMasterHeader == true and otf and otf.topModulePadding then
        local pad = otf.topModulePadding
        if pad and not IsSecret(pad) and type(pad) == "number" and pad > 0 then
            topLift = pad
        end
    end
    local scale = (self.db and self.db.scale) or 1.0
    local usedByBlizz = self.lastUsedByBlizzard or 0
    local itemAlpha = self.trackerHiddenByAddon and 0 or 1

    for i = 1, activeItemCount do
        local info = activeItemQueue[i]
        local btn = AcquireItemButton(i)
        btn.questID = info.questID
        btn.logIndex = info.logIndex
        btn.itemLink = info.itemLink
        if btn.SetAttribute then
            btn:SetAttribute("type", "item")
            btn:SetAttribute("item", info.itemLink)
        end
        if btn.Icon and btn.Icon.SetTexture then
            btn.Icon:SetTexture(info.itemIcon or 134400)
        end
        if btn.Count and btn.Count.SetText then
            local charges = info.itemCharges
            local showCharges = charges and not IsSecret(charges) and type(charges) == "number" and charges > 1
            btn.Count:SetText(showCharges and tostring(charges) or "")
        end
        if btn.SetScale then
            btn:SetScale(scale)
        end
        if btn.SetAlpha then
            btn:SetAlpha(itemAlpha)
        end
        if btn.ClearAllPoints and btn.SetPoint then
            btn:ClearAllPoints()
            local row = info.questID and activeRowByQuestID[info.questID]
            local rowTop = row and row.GetTop and row:GetTop()
            local anchorTop = anchorRef and anchorRef.GetTop and anchorRef:GetTop()
            if rowTop and anchorTop and not IsSecret(rowTop) and not IsSecret(anchorTop) and type(rowTop) == "number" and type(anchorTop) == "number" then
                btn:SetPoint("TOPRIGHT", anchorRef, "TOPLEFT", -4, rowTop - anchorTop)
            elseif usedByBlizz == 0 and self.lastHasBlizz and self.lastLowestBlizzModule then
                btn:SetPoint("TOPRIGHT", self.lastLowestBlizzModule, "BOTTOMLEFT", -4, -8 - (info.yOffset or 0))
            else
                btn:SetPoint("TOPRIGHT", anchorRef, "TOPLEFT", -4, topLift - usedByBlizz - (info.yOffset or 0))
            end
        end
        UpdateSingleItemButtonCooldown(btn)
        if btn.Show then
            btn:Show()
        end
    end
    for i = activeItemCount + 1, #itemButtonPool do
        local btn = itemButtonPool[i]
        if btn then
            btn.questID = nil
            btn.logIndex = nil
            btn.itemLink = nil
            if btn.Cooldown and btn.Cooldown.Clear then
                btn.Cooldown:Clear()
            end
            if btn.Hide then
                btn:Hide()
            end
        end
    end
end

function ObjectivesMod:LayoutCustomQuestTrackerPosition()
    local qt = self.questTracker
    if not qt then return end
    local otf = _G.ObjectiveTrackerFrame
    local hasBlizz, usedByBlizzard, lowestModule, isBlizzCollapsed = self:MeasureBlizzardNonQuestUsage()

    local width = (otf and otf.GetWidth and otf:GetWidth())
    if not width or IsSecret(width) or type(width) ~= "number" or width <= 50 then
        width = (self.anchor and self.anchor.GetWidth and self.anchor:GetWidth()) or (self.db and self.db.detachedWidth) or 235
    end
    if qt.SetWidth then
        qt:SetWidth(width)
    end

    local scale = (self.db and self.db.scale) or 1.0
    if qt.SetScale then
        qt:SetScale(scale)
    end

    if qt.ClearAllPoints and qt.SetPoint then
        qt:ClearAllPoints()
        local ref = otf or self.anchor or _G.UIParent
        local topLift = 0
        if not hasBlizz and ref == otf and self.db and self.db.attachedToMinimap ~= false and self.db.hideMasterHeader == true and otf and otf.topModulePadding then
            local pad = otf.topModulePadding
            if pad and not IsSecret(pad) and type(pad) == "number" and pad > 0 then
                topLift = pad
            end
        end
        if hasBlizz and usedByBlizzard > 0 then
            qt:SetPoint("TOPRIGHT", ref, "TOPRIGHT", 0, -usedByBlizzard)
        elseif hasBlizz and lowestModule then
            qt:SetPoint("TOP", lowestModule, "BOTTOM", 0, -8)
            qt:SetPoint("RIGHT", ref, "RIGHT", 0, 0)
        elseif otf or self.anchor then
            qt:SetPoint("TOPRIGHT", ref, "TOPRIGHT", 0, -topLift)
        else
            qt:SetPoint("TOPRIGHT", _G.UIParent, "TOPRIGHT", -20, -200)
        end
    end
    return hasBlizz, usedByBlizzard, width, isBlizzCollapsed, lowestModule
end

local function QueueCustomItemInfo(yOffset, entry)
    activeItemCount = activeItemCount + 1
    local meta = itemMetaPool[activeItemCount]
    if not meta then
        meta = {}
        itemMetaPool[activeItemCount] = meta
    end
    meta.yOffset = yOffset
    meta.questID = entry.questID
    meta.itemLink = entry.itemLink
    meta.itemIcon = entry.itemIcon
    meta.itemCharges = entry.itemCharges
    meta.logIndex = entry.logIndex
    activeItemQueue[activeItemCount] = meta
end

local function RenderCustomSection(self, entries, headerFrame, isCollapsed)
    if #entries == 0 then
        if headerFrame then
            SafeWidgetCall(headerFrame, "Hide")
            local div = self.GetAccentDivider and self:GetAccentDivider(headerFrame)
            if div then SafeWidgetCall(div, "Hide") end
        end
        return
    end
    local qt = renderCtx.qt
    local width = renderCtx.width
    local offsetX = renderCtx.offsetX
    local remainingBudget = renderCtx.remainingBudget

    local startCursor = renderCtx.yCursor
    local startRendered = renderCtx.renderedCount
    local headerDivPad = (self.db and self.db.showAccentDivider ~= false) and ((self.db.dividerThickness or 2) + 2) or 0
    local sectionHeaderStep = 28 + headerDivPad
    if headerFrame then
        if (renderCtx.renderedCount > 0) and (renderCtx.yCursor + sectionHeaderStep > remainingBudget) then
            SafeWidgetCall(headerFrame, "Hide")
            local div = self.GetAccentDivider and self:GetAccentDivider(headerFrame)
            if div then SafeWidgetCall(div, "Hide") end
            return
        end
        SafeWidgetCall(headerFrame, "Show")
        SafeWidgetCall(headerFrame, "ClearAllPoints")
        SafeWidgetCall(headerFrame, "SetPoint", "TOPLEFT", qt, "TOPLEFT", 0, -renderCtx.yCursor)
        ApplySectionHeaderStyle(self, headerFrame, width, isCollapsed)
        renderCtx.yCursor = renderCtx.yCursor + sectionHeaderStep
    end
    if isCollapsed then
        return
    end

    local tc = renderCtx.tc
    local oc = renderCtx.oc
    local cc = renderCtx.cc
    local tSize = renderCtx.tSize
    local objSize = renderCtx.objSize
    local pbH = (self.db and self.db.progressBarHeight) or 14

    for i = 1, #entries do
        local entry = entries[i]
        local rowIdx = renderCtx.usedRows + 1
        local row = AcquireQuestRow(qt, rowIdx)
        local rowW = math.max(100, width - offsetX)
        SafeWidgetCall(row, "SetWidth", rowW)
        row.questID = entry.questID
        row.id = entry.questID
        row.isAutoComplete = entry.isAutoComplete

        if row.HeaderText then
            ApplyTypographySafe(row.HeaderText, renderCtx.tFont, tSize, renderCtx.tOutline, renderCtx.tShadow)
            SafeWidgetCall(row.HeaderText, "SetWidth", rowW)
            SafeWidgetCall(row.HeaderText, "SetText", BuildFormattedQuestTitle(self, entry))
            SafeWidgetCall(row.HeaderText, "SetTextColor", tc.r or 0.94, tc.g or 0.96, tc.b or 1.0, 1.0)
        end

        local titleH = (row.HeaderText and row.HeaderText.GetStringHeight and row.HeaderText:GetStringHeight()) or 0
        if IsSecret(titleH) or type(titleH) ~= "number" or titleH < tSize then
            titleH = tSize + 4
        end
        local rowH = math.ceil(titleH) + 2

        local isHovered = (self.hoveredQuestID == entry.questID)
        local isPinned = self:IsQuestPinned(entry.questID)
        local isPendingCollapse = (self.pendingCollapseQuestID == entry.questID)
        local showLines = (not renderCtx.hoverMode) or isHovered or isPinned or isPendingCollapse

        if row.Highlight then
            SafeWidgetCall(row.Highlight, isHovered and "Show" or "Hide")
        end

        local prevUsedLines = renderCtx.usedLines
        local prevUsedBars = renderCtx.usedBars

        local objs = entry.objectives
        if showLines and objs and #objs > 0 then
            for oIdx = 1, #objs do
                local obj = objs[oIdx]
                if not (renderCtx.hideCompleted and obj.finished) then
                    if obj.type == "progressbar" and obj.percent ~= nil then
                        renderCtx.usedBars = renderCtx.usedBars + 1
                        local pb = AcquireProgressBar(row, renderCtx.usedBars)
                        SafeWidgetCall(pb, "SetWidth", math.max(80, rowW - 16))
                        SafeWidgetCall(pb, "SetHeight", pbH)
                        SafeWidgetCall(pb, "ClearAllPoints")
                        SafeWidgetCall(pb, "SetPoint", "TOPLEFT", row, "TOPLEFT", 12, -rowH)
                        if pb.Bar then
                            SafeWidgetCall(pb.Bar, "SetMinMaxValues", 0, 100)
                            SafeWidgetCall(pb.Bar, "SetValue", obj.percent)
                            SafeWidgetCall(pb.Bar, "SetStatusBarColor", 0.20, 0.70, 1.0, 1.0)
                        end
                        if pb.Label then
                            SafeWidgetCall(pb.Label, "SetText", string.format("%d%%", math.floor(obj.percent + 0.5)))
                        end
                        if self.SkinProgressBar then
                            self:SkinProgressBar(pb, true)
                        end
                        SafeWidgetCall(pb, "Show")
                        rowH = rowH + math.max(pbH + 4, 18)
                    elseif obj.text and not IsSecret(obj.text) and obj.text ~= "" then
                        renderCtx.usedLines = renderCtx.usedLines + 1
                        local line = AcquireLineFrame(row, renderCtx.usedLines)
                        SafeWidgetCall(line, "SetWidth", math.max(80, rowW - 8))
                        SafeWidgetCall(line, "ClearAllPoints")
                        SafeWidgetCall(line, "SetPoint", "TOPLEFT", row, "TOPLEFT", 8, -rowH)

                        ApplyTypographySafe(line.Dash, renderCtx.oFont, objSize, renderCtx.oOutline, renderCtx.oShadow)
                        ApplyTypographySafe(line.Text, renderCtx.oFont, objSize, renderCtx.oOutline, renderCtx.oShadow)
                        SafeWidgetCall(line.Dash, "SetText", "-")
                        if line.Text then
                            SafeWidgetCall(line.Text, "SetWidth", math.max(60, rowW - 24))
                            SafeWidgetCall(line.Text, "SetText", obj.text)
                        end
                        if obj.finished then
                            SafeWidgetCall(line.Dash, "SetTextColor", cc.r or 0.20, cc.g or 0.90, cc.b or 0.60, 1.0)
                            SafeWidgetCall(line.Text, "SetTextColor", cc.r or 0.20, cc.g or 0.90, cc.b or 0.60, 1.0)
                        else
                            SafeWidgetCall(line.Dash, "SetTextColor", oc.r or 0.93, oc.g or 0.95, oc.b or 0.98, 1.0)
                            SafeWidgetCall(line.Text, "SetTextColor", oc.r or 0.93, oc.g or 0.95, oc.b or 0.98, 1.0)
                        end
                        local lh = (line.Text and line.Text.GetStringHeight and line.Text:GetStringHeight()) or 0
                        if IsSecret(lh) or type(lh) ~= "number" or lh < objSize then
                            lh = objSize + 3
                        end
                        local lineH = math.max(16, math.ceil(lh) + 2)
                        SafeWidgetCall(line, "SetHeight", lineH)
                        SafeWidgetCall(line, "Show")
                        rowH = rowH + lineH + 2
                    end
                end
            end
        end

        SafeWidgetCall(row, "SetHeight", rowH)
        if (renderCtx.renderedCount == 0) or (renderCtx.yCursor + rowH + 4 <= remainingBudget) then
            renderCtx.usedRows = rowIdx
            SafeWidgetCall(row, "ClearAllPoints")
            SafeWidgetCall(row, "SetPoint", "TOPLEFT", qt, "TOPLEFT", offsetX, -renderCtx.yCursor)
            SafeWidgetCall(row, "Show")
            activeRows[#activeRows + 1] = row
            activeRowByQuestID[entry.questID] = row
            if entry.itemLink then
                QueueCustomItemInfo(renderCtx.yCursor, entry)
            end
            renderCtx.yCursor = renderCtx.yCursor + rowH + 4
            renderCtx.renderedCount = renderCtx.renderedCount + 1
        else
            for rollbackL = prevUsedLines + 1, renderCtx.usedLines do
                SafeWidgetCall(linePool[rollbackL], "Hide")
            end
            for rollbackB = prevUsedBars + 1, renderCtx.usedBars do
                SafeWidgetCall(barPool[rollbackB], "Hide")
            end
            renderCtx.usedLines = prevUsedLines
            renderCtx.usedBars = prevUsedBars
            SafeWidgetCall(row, "Hide")
        end
    end
    if headerFrame and renderCtx.renderedCount == startRendered then
        SafeWidgetCall(headerFrame, "Hide")
        local div = self.GetAccentDivider and self:GetAccentDivider(headerFrame)
        if div then SafeWidgetCall(div, "Hide") end
        renderCtx.yCursor = startCursor
    end
end

function ObjectivesMod:RenderCustomQuestTracker()
    if self.IsEnabled and not self:IsEnabled() then return end
    if not self.db or self.db.enabled == false then return end

    local qt = self:EnsureQuestTracker()
    CollectCustomQuestData(self)
    WipeTable(activeRowByQuestID)
    WipeTable(activePopups)
    WipeTable(activeRows)

    local hasBlizz, usedByBlizzard, width, isBlizzCollapsed, lowestModule = self:LayoutCustomQuestTrackerPosition()
    self.lastHasBlizz = hasBlizz
    self.lastUsedByBlizzard = usedByBlizzard
    self.lastCustomWidth = width
    self.lastBlizzCollapsed = isBlizzCollapsed
    self.lastLowestBlizzModule = lowestModule

    local totalCount = #popupEntries + #campaignEntries + #regularEntries
    if totalCount == 0 then
        for i = 1, #rowPool do
            SafeWidgetCall(rowPool[i], "Hide")
        end
        for i = 1, #popupPool do
            SafeWidgetCall(popupPool[i], "Hide")
        end
        activeItemCount = 0
        WipeTable(activeItemQueue)
        self:SyncCustomQuestItemButtons()
        SafeWidgetCall(qt.masterHeader, "Hide")
        SafeWidgetCall(qt.campaignHeader, "Hide")
        SafeWidgetCall(qt.questHeader, "Hide")
        SafeWidgetCall(qt, "Hide")
        return
    end

    SafeWidgetCall(qt, "Show")
    SafeWidgetCall(qt, "SetAlpha", self.trackerHiddenByAddon and 0 or 1)

    local maxH = self.lastMaxHeight or self.db.maxHeight or 850
    local remainingBudget = math.max(80, maxH - (usedByBlizzard or 0))
    local yCursor = 0

    local showMasterHeader = (self.db.hideMasterHeader ~= true) and (not hasBlizz)
    if showMasterHeader then
        SafeWidgetCall(qt.masterHeader, "Show")
        SafeWidgetCall(qt.masterHeader, "ClearAllPoints")
        SafeWidgetCall(qt.masterHeader, "SetPoint", "TOPLEFT", qt, "TOPLEFT", 0, 0)
        ApplySectionHeaderStyle(self, qt.masterHeader, width, self.customMasterCollapsed == true)
        local divPad = (self.db.showAccentDivider ~= false) and (self.db.dividerThickness or 2) or 0
        yCursor = yCursor + 26 + divPad
    else
        SafeWidgetCall(qt.masterHeader, "Hide")
        local div = self.GetAccentDivider and self:GetAccentDivider(qt.masterHeader)
        if div then SafeWidgetCall(div, "Hide") end
    end

    if (showMasterHeader and self.customMasterCollapsed) or isBlizzCollapsed then
        for i = 1, #popupPool do
            SafeWidgetCall(popupPool[i], "Hide")
        end
        for i = 1, #rowPool do
            SafeWidgetCall(rowPool[i], "Hide")
        end
        SafeWidgetCall(qt.campaignHeader, "Hide")
        SafeWidgetCall(qt.questHeader, "Hide")
        activeItemCount = 0
        WipeTable(activeItemQueue)
        self:SyncCustomQuestItemButtons()
        SafeWidgetCall(qt, "SetHeight", math.max(1, yCursor))
        return
    end

    local tFont = self.GetFontPath and self:GetFontPath("titleFont") or "Interface\\AddOns\\RoithiUI\\Media\\Fonts\\Expressway.ttf"
    local oFont = self.GetFontPath and self:GetFontPath("objectiveFont") or tFont
    local tSize = self.db.titleFontSize or 14
    local objSize = self.db.objectiveFontSize or 14
    local tOutline = self.GetFontOutline and self:GetFontOutline("titleFontOutline") or ""
    local oOutline = self.GetFontOutline and self:GetFontOutline("objectiveFontOutline") or ""
    local tShadow = self.GetFontShadow and self:GetFontShadow("titleFontShadow")
    local oShadow = self.GetFontShadow and self:GetFontShadow("objectiveFontShadow")
    local tc = self.db.titleColor or (self.defaultSettings and self.defaultSettings.titleColor) or { r = 0.94, g = 0.96, b = 1.0 }
    local oc = self.db.objectiveColor or (self.defaultSettings and self.defaultSettings.objectiveColor) or { r = 0.93, g = 0.95, b = 0.98 }
    local cc = self.db.completedColor or (self.defaultSettings and self.defaultSettings.completedColor) or { r = 0.20, g = 0.90, b = 0.60 }
    local offsetX = self.db.blockOffsetX or 4

    WipeTable(activeItemQueue)
    activeItemCount = 0

    local usedPopups = 0
    local renderedCount = 0

    for i = 1, #popupEntries do
        local pe = popupEntries[i]
        if (renderedCount == 0) or (yCursor + 38 <= remainingBudget) then
            usedPopups = usedPopups + 1
            local pBtn = AcquirePopupRow(qt, usedPopups)
            pBtn.questID = pe.questID
            pBtn.popUpType = pe.popUpType
            SafeWidgetCall(pBtn, "SetWidth", math.max(100, width - offsetX))
            SafeWidgetCall(pBtn, "ClearAllPoints")
            SafeWidgetCall(pBtn, "SetPoint", "TOPLEFT", qt, "TOPLEFT", offsetX, -yCursor)
            ApplyTypographySafe(pBtn.TitleText, tFont, tSize, tOutline, tShadow)
            SafeWidgetCall(pBtn.TitleText, "SetText", pe.title or "")
            SafeWidgetCall(pBtn.TitleText, "SetTextColor", tc.r or 0.94, tc.g or 0.96, tc.b or 1.0, 1.0)
            ApplyTypographySafe(pBtn.SubText, oFont, math.max(10, objSize - 1), oOutline, oShadow)
            SafeWidgetCall(pBtn.SubText, "SetText", (pe.popUpType == "OFFER") and (L["Click to accept quest"] or "Click to accept quest") or (L["Quest complete - click to turn in"] or "Quest complete - click to turn in"))
            SafeWidgetCall(pBtn.SubText, "SetTextColor", 0.30, 0.80, 1.0, 1.0)
            SafeWidgetCall(pBtn, "Show")
            yCursor = yCursor + 38
            renderedCount = renderedCount + 1
        end
    end
    for i = usedPopups + 1, #popupPool do
        SafeWidgetCall(popupPool[i], "Hide")
    end

    renderCtx.qt = qt
    renderCtx.width = width
    renderCtx.offsetX = offsetX
    renderCtx.remainingBudget = remainingBudget
    renderCtx.yCursor = yCursor
    renderCtx.usedRows = 0
    renderCtx.usedLines = 0
    renderCtx.usedBars = 0
    renderCtx.renderedCount = renderedCount
    renderCtx.tFont = tFont
    renderCtx.oFont = oFont
    renderCtx.tSize = tSize
    renderCtx.objSize = objSize
    renderCtx.tOutline = tOutline
    renderCtx.oOutline = oOutline
    renderCtx.tShadow = tShadow
    renderCtx.oShadow = oShadow
    renderCtx.tc = tc
    renderCtx.oc = oc
    renderCtx.cc = cc
    renderCtx.hoverMode = (self.db.hoverObjectiveText == true)
    renderCtx.hideCompleted = (self.db.hideCompletedObjectives == true)

    RenderCustomSection(self, campaignEntries, qt.campaignHeader, self.customCampaignCollapsed == true)
    RenderCustomSection(self, regularEntries, qt.questHeader, self.customRegularCollapsed == true)

    for i = renderCtx.usedRows + 1, #rowPool do
        SafeWidgetCall(rowPool[i], "Hide")
    end
    for i = renderCtx.usedLines + 1, #linePool do
        SafeWidgetCall(linePool[i], "Hide")
    end
    for i = renderCtx.usedBars + 1, #barPool do
        SafeWidgetCall(barPool[i], "Hide")
    end

    SafeWidgetCall(qt, "SetHeight", math.max(24, renderCtx.yCursor))
    self:SyncCustomQuestItemButtons()
end

local function OnDebounceQuestTimer()
    ObjectivesMod.questUpdateDebouncePending = nil
    if ObjectivesMod.IsEnabled and not ObjectivesMod:IsEnabled() then return end
    if ObjectivesMod.db and ObjectivesMod.db.enabled ~= false and ObjectivesMod.RenderCustomQuestTracker then
        ObjectivesMod:RenderCustomQuestTracker()
    end
end

function ObjectivesMod:QueueQuestTrackerUpdate(immediate)
    if self.IsEnabled and not self:IsEnabled() then return end
    if not self.db or self.db.enabled == false then return end
    if immediate or not (_G.C_Timer and _G.C_Timer.After) then
        self.questUpdateDebouncePending = nil
        self:RenderCustomQuestTracker()
        return
    end
    if self.questUpdateDebouncePending then return end
    self.questUpdateDebouncePending = true
    _G.C_Timer.After(0.05, OnDebounceQuestTimer)
end

function ObjectivesMod:HideCustomQuestTracker()
    self:CancelCustomCollapseTimer()
    self.hoveredQuestID = nil
    activeItemCount = 0
    WipeTable(activeItemQueue)
    if SafeInCombat() then
        self.pendingCustomItemUpdate = true
    else
        for i = 1, #itemButtonPool do
            if itemButtonPool[i] and itemButtonPool[i].Hide then
                itemButtonPool[i]:Hide()
            end
        end
    end
    if self.questTracker and self.questTracker.Hide then
        self.questTracker:Hide()
    end
end
