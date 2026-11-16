local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local ObjectivesMod = RoithiUI:NewModule("Objectives", "AceEvent-3.0", "AceHook-3.0")
local L = LibStub("AceLocale-3.0"):GetLocale("RoithiUI")
local LEM = LibStub("LibEditMode-Roithi", true)

ObjectivesMod.displayName = L["Objectives"] or "Objectives"
ObjectivesMod.description = L["Modern restyling for the Blizzard Objective Tracker with clean typography and status bars."] or "Modern restyling for the Blizzard Objective Tracker with clean typography and status bars."
ObjectivesMod.order = 87
ObjectivesMod.dbKey = "Objectives"
ObjectivesMod.defaultSettings = ns.ObjectivesDefaults or (ns.Defaults and ns.Defaults.profile and ns.Defaults.profile.Objectives)

-- Shared module state registry
local objState = ns.Objectives or {}
ns.Objectives = objState

objState.skinnedBlocks = setmetatable({}, { __mode = "k" })
objState.skinnedBars = setmetatable({}, { __mode = "k" })
objState.hookedTrackers = setmetatable({}, { __mode = "k" })
objState.headerDividers = setmetatable({}, { __mode = "k" })
objState.titleFSCache = setmetatable({}, { __mode = "k" })
objState.barBackdrops = setmetatable({}, { __mode = "k" })
objState.blockBaseTitles = setmetatable({}, { __mode = "k" })
objState.blockQuestIDs = setmetatable({}, { __mode = "k" })
objState.selectionHooked = setmetatable({}, { __mode = "k" })
objState.overflowHiddenBlocks = setmetatable({}, { __mode = "k" })
objState.overflowHiddenHeaders = setmetatable({}, { __mode = "k" })
objState.staleHiddenBlocks = setmetatable({}, { __mode = "k" })
objState.turnedInQuestIDs = objState.turnedInQuestIDs or {}
objState.questZoneCache = objState.questZoneCache or {}
local barBackdrops = objState.barBackdrops
local selectionHooked = objState.selectionHooked
local overflowHiddenBlocks = objState.overflowHiddenBlocks
local staleHiddenBlocks = objState.staleHiddenBlocks
local turnedInQuestIDs = objState.turnedInQuestIDs

local function IsSecret(v)
    return ns.Utils and ns.Utils.IsSecret and ns.Utils.IsSecret(v) or false
end

-- Suppress Blizzard's XML OnSizeChanged script (ObjectiveTrackerContainerMixin:OnSizeChanged -> MarkDirty)
-- so RoithiUI's width/height sizing never taints otf.dirty or schedules dirtyCallback against forbidden FramePositionDelegate.
local function SuppressObjectiveTrackerOnSizeChanged(otf)
    if not otf then return end
    local curScript = otf.GetScript and otf:GetScript("OnSizeChanged")
    if curScript and not objState.origOtfOnSizeChanged then
        objState.origOtfOnSizeChanged = curScript
    end
    if otf.SetScript and (otf.GetScript == nil or curScript ~= nil) then
        otf:SetScript("OnSizeChanged", nil)
    end
end

local function SyncObjectiveTrackerWidth(otf, anchor, targetWidth)
    if not targetWidth or IsSecret(targetWidth) or type(targetWidth) ~= "number" or targetWidth <= 50 then
        return
    end
    if otf then
        SuppressObjectiveTrackerOnSizeChanged(otf)
        if otf.SetWidth then
            local curW = otf.GetWidth and otf:GetWidth()
            if not curW or IsSecret(curW) or type(curW) ~= "number" or math.abs(curW - targetWidth) > 0.5 then
                otf:SetWidth(targetWidth)
            end
        end
        local headerW = otf.Header and otf.Header.GetWidth and otf.Header:GetWidth() or 0
        if otf.Header and otf.Header.SetWidth and (IsSecret(headerW) or math.abs(headerW - targetWidth) > 1) then
            otf.Header:SetWidth(targetWidth)
        end
        if otf.HeaderMenu and otf.HeaderMenu.SetWidth then
            otf.HeaderMenu:SetWidth(targetWidth)
        end
    end
    if anchor and anchor.SetWidth then
        anchor:SetWidth(targetWidth)
    end
end

-- Exclude cached/turn-in/removing blocks so Blizzard animations can finish and clean up without creating gaps.
local function IsBlockCachedOrTurnIn(block)
    if not block then return true end
    if block.cached then return true end
    if block.activeAnim and (block.activeAnim == block.TurnInAnim or block.activeAnim == block.RemoveAnim) then
        return true
    end
    if block.TurnInAnim and block.TurnInAnim.IsPlaying and block.TurnInAnim:IsPlaying() then
        return true
    end
    if block.RemoveAnim and block.RemoveAnim.IsPlaying and block.RemoveAnim:IsPlaying() then
        return true
    end
    return false
end
objState.IsBlockCachedOrTurnIn = IsBlockCachedOrTurnIn

local function ResolveBlockQuestID(block)
    if not block then return nil end
    local qID = block.questID
    if not qID or IsSecret(qID) or type(qID) ~= "number" or qID <= 0 then
        local rawID = block.id
        if rawID and not IsSecret(rawID) and type(rawID) == "number" and rawID > 0 then
            qID = rawID
        elseif ObjectivesMod.GetBlockQuestID then
            qID = ObjectivesMod:GetBlockQuestID(block)
        elseif objState.blockQuestIDs then
            qID = objState.blockQuestIDs[block]
        else
            qID = nil
        end
    end
    if qID and not IsSecret(qID) and type(qID) == "number" and qID > 0 then
        return qID
    end
    return nil
end

local function IsStaleQuestBlock(block, tracker)
    if not block or IsBlockCachedOrTurnIn(block) then return false end
    if (block.popUpType ~= nil) or (type(block.id) == "string") or (block.template == "AutoQuestPopUpBlockTemplate") then
        return false
    end

    local parentMod = tracker or block.parentModule
    if parentMod and parentMod ~= _G.QuestObjectiveTracker and parentMod ~= _G.CampaignQuestObjectiveTracker then
        return false
    end

    local qID = ResolveBlockQuestID(block)
    if not qID then return false end

    if turnedInQuestIDs[qID] then return true end
    local cql = _G.C_QuestLog
    if cql and cql.IsQuestFlaggedCompleted and cql.IsQuestFlaggedCompleted(qID) == true then
        return true
    end

    if cql and cql.IsQuestTask and cql.IsQuestTask(qID) then return false end
    local ctq = _G.C_TaskQuest
    if ctq and ctq.IsActive and ctq.IsActive(qID) then return false end

    local zoneCache = objState.questZoneCache
    if zoneCache and zoneCache[qID] ~= nil then
        return false
    end

    local numEntries = (cql and cql.GetNumQuestLogEntries and cql.GetNumQuestLogEntries())
        or (_G.GetNumQuestLogEntries and _G.GetNumQuestLogEntries())
        or 0
    if numEntries > 0 or (zoneCache and next(zoneCache) ~= nil) then
        if cql and cql.GetLogIndexForQuestID then
            local idx = cql.GetLogIndexForQuestID(qID)
            if idx == nil or idx == 0 then
                if not cql.IsOnQuest or cql.IsOnQuest(qID) == false then
                    return true
                end
            end
        elseif cql and cql.IsOnQuest and cql.IsOnQuest(qID) == false then
            return true
        end
    end

    return false
end
objState.IsStaleQuestBlock = IsStaleQuestBlock

local function SuppressStaleBlock(block)
    if not block then return end
    overflowHiddenBlocks[block] = nil
    staleHiddenBlocks[block] = true
    if block.SetAlpha then block:SetAlpha(0) end
    if block.Hide then block:Hide() end
    if block.ClearAllPoints then block:ClearAllPoints() end
end
objState.SuppressStaleBlock = SuppressStaleBlock

local function RestoreStaleBlockIfActive(block)
    if not block or not staleHiddenBlocks[block] then return end
    staleHiddenBlocks[block] = nil
    if block.Show and not (block.IsShown and block:IsShown()) then
        block:Show()
    end
    if block.SetAlpha then block:SetAlpha(1) end
end
objState.RestoreStaleBlockIfActive = RestoreStaleBlockIfActive

local function ProcessBlockIfLive(block)
    if type(block) ~= "table" or block.used == false or IsBlockCachedOrTurnIn(block) then
        return false
    end
    if IsStaleQuestBlock(block, block.parentModule) then
        SuppressStaleBlock(block)
        return false
    end
    RestoreStaleBlockIfActive(block)
    if (block.IsShown and block:IsShown()) or overflowHiddenBlocks[block] then
        return true
    end
    return false
end

local seenPool = {}
local callbackStack = {}
local seenDepth = 0

local function DispatchTrackerBlock(b)
    if not b then return end
    local seen = seenPool[seenDepth]
    local cb = callbackStack[seenDepth]
    if seen and cb and not seen[b] then
        seen[b] = true
        cb(b)
    end
end

local function DispatchUsedBlockEntry(val)
    if type(val) ~= "table" then return end
    if val.IsObjectType or val.GetObjectType or val.SetPoint then
        DispatchTrackerBlock(val)
        return
    end
    for _, subBlock in pairs(val) do
        if type(subBlock) == "table" and (subBlock.IsObjectType or subBlock.GetObjectType or subBlock.SetPoint) then
            DispatchTrackerBlock(subBlock)
        end
    end
end

local function IterateTrackerBlocks(tracker)
    if tracker.EnumerateActiveBlocks then
        tracker:EnumerateActiveBlocks(DispatchTrackerBlock)
        return
    end
    if tracker.usedBlocks then
        for _, val in pairs(tracker.usedBlocks) do
            DispatchUsedBlockEntry(val)
        end
    end
    if tracker.blocks then
        for _, block in pairs(tracker.blocks) do
            if type(block) == "table" and (block.IsObjectType or block.GetObjectType or block.SetPoint) then
                DispatchTrackerBlock(block)
            end
        end
    end
end

local function ForEachTrackerBlock(tracker, callback)
    if not tracker or not callback then return end
    local depthBefore = seenDepth
    seenDepth = seenDepth + 1
    local seen = seenPool[seenDepth]
    if not seen then
        seen = setmetatable({}, { __mode = "k" })
        seenPool[seenDepth] = seen
    else
        for k in pairs(seen) do seen[k] = nil end
    end
    callbackStack[seenDepth] = callback

    ns.Utils.SafeCall(IterateTrackerBlocks, tracker)

    while seenDepth > depthBefore do
        local pool = seenPool[seenDepth]
        if pool then
            for k in pairs(pool) do pool[k] = nil end
        end
        callbackStack[seenDepth] = nil
        seenDepth = seenDepth - 1
    end
end
objState.ForEachTrackerBlock = ForEachTrackerBlock
ObjectivesMod.ForEachTrackerBlock = ForEachTrackerBlock

function ObjectivesMod:GetBarBackdrop(bar)
    return bar and barBackdrops[bar]
end

local SUB_TRACKERS = {
    "CampaignQuestObjectiveTracker",
    "QuestObjectiveTracker",
    "AdventureObjectiveTracker",
    "AchievementObjectiveTracker",
    "MonthlyActivitiesObjectiveTracker",
    "ProfessionsRecipeTracker",
    "BonusObjectiveTracker",
    "WorldQuestObjectiveTracker",
    "InitiativeTasksObjectiveTracker",
}
objState.SUB_TRACKERS = SUB_TRACKERS

-- Headless testing loader fallback (where XML includes are not evaluated by standalone Lua)
if _G.loadfile then
    if not ns.Utils then
        local uChunk = _G.loadfile("Core/Utils.lua")
        if uChunk then
            uChunk(addonName, ns)
        end
    end
    local basePath = "Modules/Objectives/"
    local subFiles = { "Defaults.lua", "Skinning.lua", "Quests.lua", "Scenario.lua" }
    for _, f in ipairs(subFiles) do
        local chunk = _G.loadfile(basePath .. f)
        if chunk then
            chunk(addonName, ns)
        end
    end
end

local hookedTrackers = objState.hookedTrackers
local skinnedBlocks = objState.skinnedBlocks
local skinnedBars = objState.skinnedBars
local titleFSCache = objState.titleFSCache

local function NormalizeFontFlags(flags)
    if ns.Utils and ns.Utils.NormalizeFontFlags then
        return ns.Utils.NormalizeFontFlags(flags)
    end
    if not flags or flags == "" or flags == "NONE" or flags == "None" or flags == "none" then
        return ""
    end
    return flags
end

function ObjectivesMod:GetFontOutline(tierKey)
    local val = (tierKey and self.db and self.db[tierKey])
    if not val or val == "" then
        val = (self.db and self.db.fontOutline) or "NONE"
    end
    return NormalizeFontFlags(val)
end

function ObjectivesMod:GetFontShadow(tierKey)
    if tierKey and self.db and self.db[tierKey] ~= nil then
        return self.db[tierKey] == true
    end
    return not (self.db and self.db.showFontShadow == false)
end

function ObjectivesMod:OnInitialize()
    self.db = RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.Objectives or self.defaultSettings
    if self.db then
        if self.db.autoCollapseCombat ~= nil then
            if self.db.autoCollapseCombat == true then
                self.db.hideInCombat = true
            end
            self.db.autoCollapseCombat = nil
        end
        if self.db.autoCollapseInstance ~= nil then
            if self.db.autoCollapseInstance == true then
                self.db.hideInInstance = true
            end
            self.db.autoCollapseInstance = nil
        end
    end
    if self.db and self.defaultSettings then
        for k, v in pairs(self.defaultSettings) do
            if self.db[k] == nil then
                self.db[k] = v
            end
        end
    end
    if self.db and self.db.font and (self.db.font:find("\\") or self.db.font:find("%.ttf$")) then
        self.db.font = "Expressway"
    end
    self:RegisterWithEditMode()
end

function ObjectivesMod:OnEnable()
    local otf = _G.ObjectiveTrackerFrame
    if otf and otf.init and not (otf.IsShown and otf:IsShown()) then
        otf:Show()
    end

    self:ApplyScaleAndHeight()
    self:ApplyPosition()
    self:HookAllTrackers()
    self:SkinAllExisting()

    self:RegisterEvent("PLAYER_REGEN_DISABLED", "UpdateTrackerVisibility")
    self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnRegenEnabled")
    self:RegisterEvent("ZONE_CHANGED", "OnZoneChanged")
    self:RegisterEvent("ZONE_CHANGED_NEW_AREA", "OnZoneChanged")
    self:RegisterEvent("ZONE_CHANGED_INDOORS", "OnZoneChanged")
    self:RegisterEvent("QUEST_LOG_UPDATE", "OnQuestLogUpdate")
    self:RegisterEvent("QUEST_WATCH_LIST_CHANGED", "OnQuestLogUpdate")
    self:RegisterEvent("QUEST_TURNED_IN", "OnQuestTurnedIn")
    self:RegisterEvent("QUEST_ACCEPTED", "OnQuestAccepted")
    self:RegisterEvent("SUPER_TRACKING_CHANGED", "OnSuperTrackingChanged")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnPlayerEnteringWorld")
    self:RegisterEvent("CHALLENGE_MODE_START", "OnChallengeModeChanged")
    self:RegisterEvent("CHALLENGE_MODE_COMPLETED", "OnChallengeModeChanged")
    self:RegisterEvent("SCENARIO_UPDATE", "OnScenarioUpdate")
    self:RegisterEvent("SCENARIO_CRITERIA_UPDATE", "OnScenarioUpdate")
    self:RegisterEvent("ACTIVE_DELVE_DATA_UPDATE", "OnScenarioUpdate")
    self:RegisterEvent("SCENARIO_CRITERIA_SHOW_STATE_UPDATE", "OnScenarioUpdate")
    self:RegisterEvent("UPDATE_UI_WIDGET", "OnScenarioUpdate")
    self:RegisterEvent("UPDATE_ALL_UI_WIDGETS", "OnScenarioUpdate")
    self:HookBelowMinimapWidget()
    self:UpdateTrackerVisibility()
end

function ObjectivesMod:OnScenarioUpdate()
    if self.IsEnabled and not self:IsEnabled() then return end

    if self.AlignScenarioElements and not (_G.InCombatLockdown and _G.InCombatLockdown()) then
        self:AlignScenarioElements()
    end

    if self.db and self.db.attachedToMinimap ~= false then
        if self.scenarioTimerPending then return end
        self.scenarioTimerPending = true
        if _G.C_Timer and _G.C_Timer.After then
            _G.C_Timer.After(0, function()
                self.scenarioTimerPending = false
                if _G.InCombatLockdown and _G.InCombatLockdown() then return end
                if not self.settingPosition and self.db and self.db.enabled ~= false and self.db.attachedToMinimap ~= false then
                    ns.Utils.SafeCall(self.ApplyPosition, self)
                    ns.Utils.SafeCall(self.ApplyScaleAndHeight, self)
                end
            end)
        elseif not (_G.InCombatLockdown and _G.InCombatLockdown()) then
            self.scenarioTimerPending = false
            ns.Utils.SafeCall(self.ApplyPosition, self)
            ns.Utils.SafeCall(self.ApplyScaleAndHeight, self)
        else
            self.scenarioTimerPending = false
        end
    end
end

function ObjectivesMod:OnRegenEnabled()
    if self.db and self.db.enabled ~= false then
        self:ApplyPosition()
        self:ApplyScaleAndHeight()
    end
    self:UpdateTrackerVisibility("PLAYER_REGEN_ENABLED")
    if self.pendingSuperTrackQuestID then
        local qid = self.pendingSuperTrackQuestID
        self.pendingSuperTrackQuestID = nil
        if _G.C_SuperTrack and _G.C_SuperTrack.SetSuperTrackedQuestID then
            _G.C_SuperTrack.SetSuperTrackedQuestID(qid)
        end
    end
    if self.pendingItemButtonSkins then
        for itemBtn, block in pairs(self.pendingItemButtonSkins) do
            if self.SkinQuestItemButton then
                self:SkinQuestItemButton(block, itemBtn)
            end
        end
        if _G.wipe then
            _G.wipe(self.pendingItemButtonSkins)
        else
            self.pendingItemButtonSkins = {}
        end
    end
    if (not self.IsEnabled or self:IsEnabled()) and self.RefreshTrackers then
        self:RefreshTrackers()
    end
end

function ObjectivesMod:OnSuperTrackingChanged()
    for block in pairs(skinnedBlocks) do
        if type(block) == "table" and block.used ~= false and (block.IsShown and block:IsShown()) then
            if self.ApplyQuestLevelToTitle then
                ns.Utils.SafeCall(self.ApplyQuestLevelToTitle, self, block)
            end
        end
    end
end

local function SweepPostTurnIn()
    ObjectivesMod.turnInSweepPending = nil
    if ObjectivesMod.IsEnabled and not ObjectivesMod:IsEnabled() then return end
    if ObjectivesMod.OnQuestLogUpdate then
        ObjectivesMod:OnQuestLogUpdate()
    end
end

function ObjectivesMod:OnQuestAccepted(_, questID)
    if questID and not IsSecret(questID) and type(questID) == "number" and questID > 0 then
        turnedInQuestIDs[questID] = nil
    end
end

function ObjectivesMod:OnQuestTurnedIn(_, questID)
    if questID and not IsSecret(questID) and type(questID) == "number" and questID > 0 then
        turnedInQuestIDs[questID] = true
    end
    if not self.turnInSweepPending and _G.C_Timer and _G.C_Timer.After then
        self.turnInSweepPending = true
        _G.C_Timer.After(0.85, SweepPostTurnIn)
    end
end

function ObjectivesMod:OnQuestLogUpdate()
    if self.UpdateQuestLogData then
        ns.Utils.SafeCall(self.UpdateQuestLogData, self)
    end
    for block in pairs(skinnedBlocks) do
        if ProcessBlockIfLive(block) then
            if self.ApplyQuestLevelToTitle then
                ns.Utils.SafeCall(self.ApplyQuestLevelToTitle, self, block)
            end
            if self.UpdateBlockHoverObjectives then
                local isHovered = (self.IsMouseOverBlock and self:IsMouseOverBlock(block)) or (block.IsMouseOver and block:IsMouseOver())
                ns.Utils.SafeCall(self.UpdateBlockHoverObjectives, self, block, isHovered or false)
            end
        end
    end
    if self.SortTrackerBlocks then
        local qot = _G.QuestObjectiveTracker
        if qot and qot.IsShown and qot:IsShown() then
            self:SortTrackerBlocks(qot)
            if self.TrimTrackerGap then self:TrimTrackerGap(qot) end
        end
        local cqot = _G.CampaignQuestObjectiveTracker
        if cqot and cqot.IsShown and cqot:IsShown() then
            self:SortTrackerBlocks(cqot)
            if self.TrimTrackerGap then self:TrimTrackerGap(cqot) end
        end
    end
end

local refreshedTrackerSet = {}

local function RefreshOneTracker(self, tracker)
    if tracker and tracker.IsShown and tracker:IsShown() then
        if self.SortTrackerBlocks then
            self:SortTrackerBlocks(tracker)
        end
        if self.TrimTrackerGap then
            self:TrimTrackerGap(tracker)
        end
    end
end

function ObjectivesMod:RefreshTrackers()
    local offsetX = (self.db and self.db.blockOffsetX) or 4
    for block in pairs(skinnedBlocks) do
        if ProcessBlockIfLive(block) then
            if block.SetPoint then
                local parent = (block.GetParent and block:GetParent())
                if parent then
                    block:SetPoint("LEFT", parent, "LEFT", offsetX, 0)
                else
                    block:SetPoint("LEFT", offsetX, 0)
                end
            end
            if self.ApplyQuestLevelToTitle then
                ns.Utils.SafeCall(self.ApplyQuestLevelToTitle, self, block)
            end
            local titleFS = self.GetBlockTitleFS and self:GetBlockTitleFS(block)
            if titleFS and ns.Utils and ns.Utils.ApplyTypography then
                ns.Utils.ApplyTypography(titleFS, self:GetFontPath("titleFont"), self.db.titleFontSize or 14, self:GetFontOutline("titleFontOutline"), self:GetFontShadow("titleFontShadow"))
            end
            if self.ForEachBlockLine then
                self.ForEachBlockLine(block, function(line)
                    self:StyleObjectiveLine(line)
                end)
            end
            local initHovered = (block.IsMouseOver and block:IsMouseOver()) or (block.HeaderButton and block.HeaderButton.IsMouseOver and block.HeaderButton:IsMouseOver())
            if self.UpdateBlockHoverObjectives then
                self:UpdateBlockHoverObjectives(block, initHovered or false)
            end
        end
    end

    for k in pairs(refreshedTrackerSet) do refreshedTrackerSet[k] = nil end
    local otf = _G.ObjectiveTrackerFrame
    if otf and otf.modules then
        for _, m in ipairs(otf.modules) do
            if m and m ~= _G.ScenarioObjectiveTracker and not (objState.SharesWidgetPool and objState.SharesWidgetPool(m)) then
                refreshedTrackerSet[m] = true
                RefreshOneTracker(self, m)
            end
        end
    end
    for _, trackerName in ipairs(SUB_TRACKERS) do
        local tracker = _G[trackerName]
        if tracker and not refreshedTrackerSet[tracker] then
            refreshedTrackerSet[tracker] = true
            RefreshOneTracker(self, tracker)
        end
    end
end

function ObjectivesMod:OnZoneChanged()
    if self.UpdateQuestLogData then
        self:UpdateQuestLogData()
    end
    self:UpdateTrackerVisibility()
    for block in pairs(skinnedBlocks) do
        if ProcessBlockIfLive(block) then
            if self.ApplyQuestLevelToTitle then
                ns.Utils.SafeCall(self.ApplyQuestLevelToTitle, self, block)
            end
            if self.UpdateBlockHoverObjectives then
                local isHovered = (self.IsMouseOverBlock and self:IsMouseOverBlock(block)) or (block.IsMouseOver and block:IsMouseOver())
                ns.Utils.SafeCall(self.UpdateBlockHoverObjectives, self, block, isHovered or false)
            end
        end
    end
    if self.SortTrackerBlocks then
        local qot = _G.QuestObjectiveTracker
        if qot and qot.IsShown and qot:IsShown() then
            self:SortTrackerBlocks(qot)
            if self.TrimTrackerGap then self:TrimTrackerGap(qot) end
        end
        local cqot = _G.CampaignQuestObjectiveTracker
        if cqot and cqot.IsShown and cqot:IsShown() then
            self:SortTrackerBlocks(cqot)
            if self.TrimTrackerGap then self:TrimTrackerGap(cqot) end
        end
    end
end

function ObjectivesMod:RestoreDefaultView()
    local headerDividers = objState.headerDividers
    if headerDividers then
        for _, divider in pairs(headerDividers) do
            if divider and divider.Hide then
                divider:Hide()
            end
        end
    end

    local otf = _G.ObjectiveTrackerFrame
    if otf then
        if objState.origOtfOnSizeChanged and otf.SetScript then
            otf:SetScript("OnSizeChanged", objState.origOtfOnSizeChanged)
        end
        objState.origOtfOnSizeChanged = nil
        if otf.Header then otf.Header:Show() end
        if otf.HeaderMenu then otf.HeaderMenu:Show() end
        if otf.SetScale then otf:SetScale(1.0) end
        if otf.SetHeight and self.lastMaxHeight then otf:SetHeight(self.lastMaxHeight) end
        if self.trackerHiddenByAddon and otf.SetAlpha then
            otf:SetAlpha(1)
            self.trackerHiddenByAddon = nil
        end
    end

    for block in pairs(overflowHiddenBlocks) do
        if type(block) == "table" and block.used ~= false and block.Show then
            block:Show()
        end
        overflowHiddenBlocks[block] = nil
    end

    for bar in pairs(skinnedBars) do
        local bg = barBackdrops[bar]
        if bg and bg.Hide then
            bg:Hide()
        end
    end

    for block in pairs(skinnedBlocks) do
        local fs = titleFSCache[block]
        if fs and fs.SetFontObject then
            ns.Utils.SafeCall(fs.SetFontObject, fs, "GameFontNormal")
            ns.Utils.SafeCall(fs.SetTextColor, fs, 1, 0.82, 0)
        end
    end

    local sot = _G.ScenarioObjectiveTracker
    if sot and sot.StageBlock then
        sot.StageBlock:Show()
        if sot.StageBlock.SetAlpha then sot.StageBlock:SetAlpha(1) end
        if sot.StageBlock.NormalBG and sot.StageBlock.NormalBG.SetAlpha then sot.StageBlock.NormalBG:SetAlpha(1) end
        if sot.StageBlock.FinalBG and sot.StageBlock.FinalBG.SetAlpha then sot.StageBlock.FinalBG:SetAlpha(1) end
        if sot.StageBlock.ThemeOverlay and sot.StageBlock.ThemeOverlay.SetAlpha then sot.StageBlock.ThemeOverlay:SetAlpha(1) end
    end
end

function ObjectivesMod:ResetHookGuards()
    for k in pairs(hookedTrackers) do hookedTrackers[k] = nil end
    if self.ResetSkinningHookGuards then
        self:ResetSkinningHookGuards()
    end
end

function ObjectivesMod:OnDisable()
    self:RestoreDefaultView()
    self:UnregisterAllEvents()
    self:UnhookAll()
    self:ResetHookGuards()
end

function ObjectivesMod:UpdateTrackerVisibility(event)
    if not self.db or self.db.enabled == false then return end
    local otf = _G.ObjectiveTrackerFrame
    if not otf or not otf.SetAlpha then return end

    local hideMPlus = self.db.hideInMythicPlus == true
    local hideCombat = self.db.hideInCombat == true
    local hideInstance = self.db.hideInInstance == true

    if not hideMPlus and not hideCombat and not hideInstance and not self.trackerHiddenByAddon then
        return
    end

    local isMPlusActive = hideMPlus and _G.C_ChallengeMode and _G.C_ChallengeMode.IsChallengeModeActive and _G.C_ChallengeMode.IsChallengeModeActive()
    local inCombat = hideCombat and ((ns.Utils and ns.Utils.IsPlayerInCombat and ns.Utils.IsPlayerInCombat(event)) or (_G.InCombatLockdown and _G.InCombatLockdown()))
    local inInstance = hideInstance and _G.IsInInstance and _G.IsInInstance()

    if isMPlusActive or inCombat or inInstance then
        otf:SetAlpha(0)
        self.trackerHiddenByAddon = true
    elseif self.trackerHiddenByAddon then
        otf:SetAlpha(1)
        self.trackerHiddenByAddon = nil
    end
end

function ObjectivesMod:CheckMythicPlusVisibility()
    return self:UpdateTrackerVisibility()
end

function ObjectivesMod:OnChallengeModeChanged()
    self:UpdateTrackerVisibility()
end

function ObjectivesMod:GetMinimapAnchorTarget()
    local mmMod = RoithiUI and RoithiUI.GetModule and RoithiUI:GetModule("Minimap", true)
    local anchorTarget = nil
    if mmMod and mmMod.dataTextBar and mmMod.dataTextBar:IsShown() and (mmMod.db and mmMod.db.showDataTextBar and mmMod.db.dataTextPosition == "OUTSIDE") then
        anchorTarget = mmMod.dataTextBar
    elseif mmMod and mmMod.container and mmMod.container:IsShown() then
        anchorTarget = mmMod.container
    end
    if not anchorTarget then
        anchorTarget = _G.RoithiMinimapDataTextBar or _G.RoithiMinimapContainer or _G.Minimap
    end
    return anchorTarget
end

local function RefreshWidgetAttachedTracker(self)
    if _G.InCombatLockdown and _G.InCombatLockdown() then return end
    if not self.settingPosition and self.db and self.db.enabled ~= false and self.db.attachedToMinimap ~= false then
        ns.Utils.SafeCall(self.ApplyPosition, self)
        ns.Utils.SafeCall(self.ApplyScaleAndHeight, self)
    end
end

function ObjectivesMod:HookBelowMinimapWidget()
    if self.belowMinimapHooked then return end
    local container = _G.UIWidgetBelowMinimapContainerFrame
    if not container then return end

    if container.HookScript then
        container:HookScript("OnShow", function() RefreshWidgetAttachedTracker(self) end)
        container:HookScript("OnHide", function() RefreshWidgetAttachedTracker(self) end)
        container:HookScript("OnSizeChanged", function() RefreshWidgetAttachedTracker(self) end)
    end

    self.belowMinimapHooked = true
end

local function IsBelowMinimapWidgetShowing(widgetContainer)
    if not widgetContainer or not widgetContainer.IsShown or not widgetContainer:IsShown() then
        return false
    end
    if widgetContainer.HasAnyWidgetsShowing then
        return widgetContainer:HasAnyWidgetsShowing() == true
    end
    if widgetContainer.GetNumWidgetsShowing then
        return (widgetContainer:GetNumWidgetsShowing() or 0) > 0
    end
    if widgetContainer.widgetFrames then
        for _, widget in pairs(widgetContainer.widgetFrames) do
            if widget and widget.IsShown and widget:IsShown() then
                return true
            end
        end
    end
    return false
end

function ObjectivesMod:GetBelowMinimapWidgetOffset(anchorTarget)
    local widgetContainer = _G.UIWidgetBelowMinimapContainerFrame
    if not IsBelowMinimapWidgetShowing(widgetContainer) then
        return 0
    end

    if anchorTarget and anchorTarget.GetBottom and widgetContainer.GetBottom then
        local targetBottom = anchorTarget:GetBottom()
        local widgetBottom = widgetContainer:GetBottom()
        if targetBottom and widgetBottom and not ns.Utils.IsSecret(targetBottom) and not ns.Utils.IsSecret(widgetBottom) and targetBottom > widgetBottom then
            return targetBottom - widgetBottom
        end
    end

    local widgetHeight = (widgetContainer.GetHeight and widgetContainer:GetHeight()) or 0
    if not ns.Utils.IsSecret(widgetHeight) and widgetHeight > 1 then
        return widgetHeight
    end

    return 0
end

local function GetMasterHeaderTopLift(self, otf)
    if not self.db or self.db.hideMasterHeader ~= true or not otf then
        return 0
    end
    local pad = otf.topModulePadding
    if pad and not ns.Utils.IsSecret(pad) and type(pad) == "number" and pad > 0 then
        return pad
    end
    return 0
end

local function OnObjectiveTrackerSetPoint(self, relativeTo)
    local em = _G.EditModeManagerFrame
    if (em and em.layoutApplyInProgress) or (self.isEditModeActive and em and em.editModeActive == false) then
        return
    end
    if not self.settingPosition and self.db and self.db.enabled ~= false then
        local expectedTarget = (self.db.attachedToMinimap ~= false) and self:GetMinimapAnchorTarget() or self.anchor
        if expectedTarget and relativeTo ~= expectedTarget then
            self:ApplyPosition()
        end
    end
end

local function SetDetachedOrAttachedPoints(frame, p, parent, rp, x, y)
    if frame.GetNumPoints and frame.GetPoint and frame:GetNumPoints() == 1 then
        local curP, curRel, curRp, curX, curY = frame:GetPoint(1)
        if curP == p and curRel == parent and curRp == rp
            and not IsSecret(curX) and not IsSecret(curY)
            and math.abs((curX or 0) - (x or 0)) <= 0.5
            and math.abs((curY or 0) - (y or 0)) <= 0.5 then
            return
        end
    end
    frame:ClearAllPoints()
    frame:SetPoint(p, parent, rp, x, y)
end

function ObjectivesMod:ApplyPosition()
    local otf = _G.ObjectiveTrackerFrame
    if not otf then return end
    local inCombat = _G.InCombatLockdown and _G.InCombatLockdown()
    if inCombat and otf.IsProtected and otf:IsProtected() then return end

    SuppressObjectiveTrackerOnSizeChanged(otf)
    if not inCombat then
        self:HookBelowMinimapWidget()
    end

    if not self.positionHooked and hooksecurefunc then
        hooksecurefunc(otf, "SetPoint", function(_, _, relativeTo)
            ns.Utils.SafeCall(OnObjectiveTrackerSetPoint, self, relativeTo)
        end)
        self.positionHooked = true
    end


    if _G.EventRegistry and _G.EventRegistry.RegisterCallback and not self.editModeEventsRegistered then
        _G.EventRegistry:RegisterCallback("EditMode.Enter", function()
            self.isEditModeActive = true
            if self.db and self.db.enabled ~= false then
                self:ApplyScaleAndHeight()
                self:ApplyPosition()
            end
        end, self)
        _G.EventRegistry:RegisterCallback("EditMode.Exit", function()
            self.isEditModeActive = false
            local function RefreshAfterExit()
                if self.db and self.db.enabled ~= false then
                    self:ApplyScaleAndHeight()
                    self:ApplyPosition()
                end
            end
            if _G.C_Timer and _G.C_Timer.After then
                _G.C_Timer.After(0, RefreshAfterExit)
            else
                RefreshAfterExit()
            end
        end, self)
        self.editModeEventsRegistered = true
    end

    if self.db.attachedToMinimap ~= false then
        if not inCombat and otf.SetClampedToScreen then otf:SetClampedToScreen(false) end
        local mmMod = RoithiUI and RoithiUI.GetModule and RoithiUI:GetModule("Minimap", true)
        local anchorTarget = self:GetMinimapAnchorTarget()

        if anchorTarget and otf.ClearAllPoints and otf.SetPoint then
            local extraY = self:GetBelowMinimapWidgetOffset(anchorTarget)
            local xOffset = self.db.offsetX or 0
            local yOffset = self.db.offsetY or -5
            local headerLift = GetMasterHeaderTopLift(self, otf)
            self.settingPosition = true
            ns.Utils.SafeCall(SetDetachedOrAttachedPoints, otf, "TOPRIGHT", anchorTarget, "BOTTOMRIGHT", xOffset, yOffset - extraY + headerLift)
            self.settingPosition = nil

            if not inCombat then
                local mmWidth = (mmMod and mmMod.container and mmMod.container:GetWidth()) or anchorTarget:GetWidth() or 200
                if mmMod and mmMod.addonBar and mmMod.addonBar:IsShown() and (mmMod.db and mmMod.db.showAddonBar ~= false and mmMod.db.addonBarPosition ~= "SEPARATE" and mmMod.db.addonBarAttached ~= false) then
                    local barWidth = (mmMod.GetAddonBarExpandedWidth and mmMod:GetAddonBarExpandedWidth())
                        or (mmMod.addonBar and mmMod.addonBar.expandedWidth)
                        or mmMod.addonBar:GetWidth()
                        or 30
                    mmWidth = mmWidth + barWidth
                end
                SyncObjectiveTrackerWidth(otf, self.anchor, mmWidth)
                if self.anchor and self.anchor.ClearAllPoints and self.anchor.SetPoint then
                    self.anchor:ClearAllPoints()
                    self.anchor:SetPoint("TOPRIGHT", anchorTarget, "BOTTOMRIGHT", xOffset, yOffset - extraY)
                end
            end
        end
    else
        local anchor = self.anchor or (not inCombat and self.EnsureAnchor and self:EnsureAnchor())
        local maxH = self.lastMaxHeight or self.db.maxHeight or 850
        local p = self.db.point or "TOPRIGHT"
        local rp = self.db.relativePoint or "TOPRIGHT"
        local x = self.db.detachedX or self.db.x or -20
        local y = self.db.detachedY or self.db.y or -200
        if not inCombat then
            if otf.SetClampedToScreen then otf:SetClampedToScreen(false) end
            if anchor and anchor.SetClampedToScreen then anchor:SetClampedToScreen(true) end
            if anchor and anchor.SetHeight then anchor:SetHeight(maxH) end

            local anchorParent = (anchor and anchor.GetParent and anchor:GetParent()) or _G.UIParent
            if anchor and anchorParent and anchor.ClearAllPoints and anchor.SetPoint then
                anchor:ClearAllPoints()
                anchor:SetPoint(p, anchorParent, rp, x, y)
            end
        end

        if otf.ClearAllPoints and otf.SetPoint then
            self.settingPosition = true
            if anchor then
                ns.Utils.SafeCall(SetDetachedOrAttachedPoints, otf, "TOPRIGHT", anchor, "TOPRIGHT", 0, 0)
            else
                local parent = otf:GetParent() or _G.UIParent
                if parent then
                    ns.Utils.SafeCall(SetDetachedOrAttachedPoints, otf, p, parent, rp, x, y)
                end
            end
            self.settingPosition = nil

            if not inCombat then
                SyncObjectiveTrackerWidth(otf, anchor, self.db.detachedWidth or 235)
            end
        end
    end
end

local function OnObjectiveTrackerUpdateHeight(self)
    local em = _G.EditModeManagerFrame
    if (em and em.layoutApplyInProgress) or (self.isEditModeActive and em and em.editModeActive == false) then
        return
    end
    if not self.settingHeight and self.db and self.db.enabled ~= false then
        self.settingHeight = true
        ns.Utils.SafeCall(self.ApplyScaleAndHeight, self)
        self.settingHeight = nil
    end
end

function ObjectivesMod:ApplyScaleAndHeight()
    if _G.InCombatLockdown and _G.InCombatLockdown() then return end
    local otf = _G.ObjectiveTrackerFrame
    if not otf or not self.db or not self.db.enabled then return end

    SuppressObjectiveTrackerOnSizeChanged(otf)

    if otf.UpdateHeight and not self.updateHeightHooked and hooksecurefunc then
        hooksecurefunc(otf, "UpdateHeight", function()
            ns.Utils.SafeCall(OnObjectiveTrackerUpdateHeight, self)
        end)
        self.updateHeightHooked = true
    end

    local scale = self.db.scale or 1.0
    if otf.SetScale then
        local curScale = otf.GetScale and otf:GetScale()
        if not curScale or IsSecret(curScale) or type(curScale) ~= "number" or math.abs(curScale - scale) > 0.001 then
            otf:SetScale(scale)
        end
    end
    if self.anchor and self.anchor.SetScale then
        self.anchor:SetScale(scale)
    end

    local maxH = self.db.maxHeight or 850
    if self.db.attachedToMinimap ~= false then
        local anchorTarget = self:GetMinimapAnchorTarget()
        if anchorTarget and anchorTarget.GetBottom then
            local bottomY = anchorTarget:GetBottom()
            if bottomY and not ns.Utils.IsSecret(bottomY) and bottomY > 50 then
                local bottomMargin = 20
                local extraY = self:GetBelowMinimapWidgetOffset(anchorTarget)
                local headerLift = GetMasterHeaderTopLift(self, otf)
                local availableH = math.floor(bottomY - extraY + headerLift - bottomMargin)
                if availableH > 100 then
                    maxH = math.min(maxH, availableH)
                end
            end
        end
    end
    -- Always keep Blizzard's container layout height >= 2500px (covers 40-quest limit in & out of Edit Mode)
    -- so Blizzard never truncates or skips modules; SortTrackerBlocks enforces maxH visually.
    local layoutH = math.max(maxH, 2500)
    local wantClamp = (self.db.attachedToMinimap == false)
    if otf.SetClampedToScreen then
        otf:SetClampedToScreen(false)
    end
    if self.anchor and self.anchor.SetClampedToScreen then
        self.anchor:SetClampedToScreen(wantClamp)
    end

    self.lastMaxHeight = maxH
    if otf.SetHeight then
        local curH = otf.GetHeight and otf:GetHeight()
        if not curH or ns.Utils.IsSecret(curH) or type(curH) ~= "number" or math.abs(curH - layoutH) > 0.5 then
            otf:SetHeight(layoutH)
        end
    end
    if self.anchor and self.anchor.SetHeight then
        self.anchor:SetHeight(maxH)
    end
end

function ObjectivesMod:OnPlayerEnteringWorld()
    C_Timer.After(0.3, function()
        self:HookBelowMinimapWidget()
        self:HookAllTrackers()
        self:SkinAllExisting()
        self:ApplyScaleAndHeight()
        self:ApplyPosition()
        self:UpdateTrackerVisibility()
        self:RefreshTrackers()
    end)
    -- Second pass: Blizzard re-lays out blocks from QUEST_LOG_UPDATE after our first pass.
    -- This deferred refresh ensures block heights are correct without requiring a hover.
    C_Timer.After(1.0, function()
        if self:IsEnabled() then
            self:RefreshTrackers()
        end
    end)
end

local function HideSelectionFrame(sel)
    if not sel then return end
    if not (_G.InCombatLockdown and _G.InCombatLockdown()) and sel.Hide then
        sel:Hide()
    elseif sel.SetAlpha then
        sel:SetAlpha(0)
    end
end

function ObjectivesMod:EnsureAnchor()
    if not self.anchor then
        local anchor = CreateFrame("Frame", "RoithiObjectiveTrackerAnchor", _G.UIParent)
        if anchor.SetSize then anchor:SetSize(235, 400) end
        if anchor.SetMovable then anchor:SetMovable(true) end
        if anchor.EnableMouse then anchor:EnableMouse(false) end
        anchor.editModeName = L["Objectives"] or "Objectives"
        self.anchor = anchor
    end

    local otf = _G.ObjectiveTrackerFrame
    if otf and otf.Selection then
        if not selectionHooked[otf.Selection] and hooksecurefunc then
            selectionHooked[otf.Selection] = true
            hooksecurefunc(otf.Selection, "Show", function(sel)
                ns.Utils.SafeCall(HideSelectionFrame, sel)
            end)
        end
        HideSelectionFrame(otf.Selection)
        if otf.Selection.EnableMouse then otf.Selection:EnableMouse(false) end
    end

    return self.anchor
end

function ObjectivesMod:RegisterWithEditMode()
    if not LEM or not self.db then return end
    local otf = _G.ObjectiveTrackerFrame
    if not otf then return end

    local anchor = self:EnsureAnchor()
    local detached = (self.db.attachedToMinimap == false)
    if otf.SetClampedToScreen then otf:SetClampedToScreen(false) end
    if anchor.SetClampedToScreen then anchor:SetClampedToScreen(detached) end

    local defaults = {
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = -20,
        y = -200,
    }

    local settings = self.GetLEMFrameSettings and self:GetLEMFrameSettings() or {}

    local buttons = {
        {
            text = L["Open Full Settings"] or "Open Full Settings",
            click = function()
                if RoithiUI and RoithiUI.OpenSettings then
                    RoithiUI:OpenSettings("objectives")
                end
            end,
            onClick = function()
                if RoithiUI and RoithiUI.OpenSettings then
                    RoithiUI:OpenSettings("objectives")
                end
            end,
        },
    }

    ns.Utils.SafeCall(function()
        LEM:AddFrame(anchor, function(f, _, newPoint, newX, newY)
            if self.db.attachedToMinimap == false then
                local point, _, relPoint, x, y = (f or anchor):GetPoint(1)
                self.db.point = point or newPoint or "TOPRIGHT"
                self.db.relativePoint = relPoint or newPoint or "TOPRIGHT"
                self.db.detachedX = x or newX or -20
                self.db.detachedY = y or newY or -200
                self:ApplyPosition()
            end
        end, defaults, L["Objectives"] or "Objectives")
        LEM:AddFrameSettings(anchor, settings)
        LEM:AddFrameSettingsButtons(anchor, buttons)
    end)
end

function ObjectivesMod:HookAllTrackers()
    local otf = _G.ObjectiveTrackerFrame
    if not otf or not self.db or not self.db.enabled then return end

    if otf.Header then
        self:SkinHeader(otf.Header)
    end
    if otf.HeaderMenu then
        self:SkinHeader(otf.HeaderMenu)
    end


    for _, trackerName in ipairs(SUB_TRACKERS) do
        local tracker = _G[trackerName]
        if tracker and not (objState.SharesWidgetPool and objState.SharesWidgetPool(tracker)) then
            self:HookTracker(tracker)
        end
    end

    local sot = _G.ScenarioObjectiveTracker
    if sot then
        if sot.Header then
            self:SkinHeader(sot.Header)
        end
    end

    self:ApplyMasterHeaderVisibility()
end

local function FormatTrackerLine(line, font, objSize, outline, useShadow)
    local applyTypo = ns.Utils and ns.Utils.ApplyTypography
    if line and applyTypo then
        if line.Dash then
            applyTypo(line.Dash, font, objSize, outline, useShadow)
        end
        if line.Text then
            applyTypo(line.Text, font, objSize, outline, useShadow)
        end
    end
end

local layoutCtxStack = {}
local layoutCtxDepth = 0

local function PushLayoutCtx(mod, font, objSize, outline, useShadow)
    layoutCtxDepth = layoutCtxDepth + 1
    local ctx = layoutCtxStack[layoutCtxDepth]
    if not ctx then
        ctx = {}
        layoutCtxStack[layoutCtxDepth] = ctx
    end
    ctx.mod = mod
    ctx.font = font
    ctx.objSize = objSize
    ctx.outline = outline
    ctx.useShadow = useShadow
    return ctx
end

local function PopLayoutCtx()
    if layoutCtxDepth > 0 then
        layoutCtxStack[layoutCtxDepth].mod = nil
        layoutCtxDepth = layoutCtxDepth - 1
    end
end

local function EndLayoutBlockVisitor(block)
    local ctx = layoutCtxStack[layoutCtxDepth]
    local mod = ctx and ctx.mod
    if not mod or not block or IsBlockCachedOrTurnIn(block) then return end
    if IsStaleQuestBlock(block, block.parentModule) then
        SuppressStaleBlock(block)
        return
    end
    RestoreStaleBlockIfActive(block)
    if mod.ApplyQuestLevelToTitle then
        ns.Utils.SafeCall(mod.ApplyQuestLevelToTitle, mod, block)
    end
    if mod.UpdateBlockHoverObjectives then
        local isHovered = (mod.IsMouseOverBlock and mod:IsMouseOverBlock(block)) or (block.IsMouseOver and block:IsMouseOver())
        ns.Utils.SafeCall(mod.UpdateBlockHoverObjectives, mod, block, isHovered or false)
    end
end

local function RunEndLayoutInner(mod, tracker)
    ForEachTrackerBlock(tracker, EndLayoutBlockVisitor)
    if mod.SortTrackerBlocks then
        mod:SortTrackerBlocks(tracker)
    end
    if mod.TrimTrackerGap then
        mod:TrimTrackerGap(tracker)
    end
end

local function RunTrackerEndLayout(mod, tracker)
    PushLayoutCtx(mod)
    ns.Utils.SafeCall(RunEndLayoutInner, mod, tracker)
    PopLayoutCtx()
end

local function LayoutLineVisitor(line)
    local ctx = layoutCtxStack[layoutCtxDepth]
    if ctx then
        FormatTrackerLine(line, ctx.font, ctx.objSize, ctx.outline, ctx.useShadow)
    end
end

local function LayoutBlockVisitor(block)
    local ctx = layoutCtxStack[layoutCtxDepth]
    local mod = ctx and ctx.mod
    if not mod then return end
    local itemBtn = block and (block.itemButton or block.ItemButton or (block.GetItemButton and block:GetItemButton()))
    if itemBtn and mod.SkinQuestItemButton then
        ns.Utils.SafeCall(mod.SkinQuestItemButton, mod, block, itemBtn)
    end
    if not skinnedBlocks[block] then
        ns.Utils.SafeCall(mod.SkinBlock, mod, block)
    else
        if mod.ApplyQuestLevelToTitle then
            ns.Utils.SafeCall(mod.ApplyQuestLevelToTitle, mod, block)
        end
        if mod.UpdateBlockHoverObjectives then
            local isHovered = (mod.IsMouseOverBlock and mod:IsMouseOverBlock(block)) or (block.IsMouseOver and block:IsMouseOver())
            ns.Utils.SafeCall(mod.UpdateBlockHoverObjectives, mod, block, isHovered or false)
        end
        if mod.ForEachBlockLine then
            mod.ForEachBlockLine(block, LayoutLineVisitor)
        elseif block.usedLines then
            for _, line in pairs(block.usedLines) do LayoutLineVisitor(line) end
        end
    end
end

local function RunLayoutContentsInner(mod, tracker)
    local font = mod:GetFontPath("objectiveFont")
    local objSize = mod.db.objectiveFontSize or 14
    local outline = mod:GetFontOutline("objectiveFontOutline")
    local useShadow = mod:GetFontShadow("objectiveFontShadow")
    PushLayoutCtx(mod, font, objSize, outline, useShadow)

    ForEachTrackerBlock(tracker, LayoutBlockVisitor)

    if tracker.usedProgressBars then
        for _, bar in pairs(tracker.usedProgressBars) do
            ns.Utils.SafeCall(mod.SkinProgressBar, mod, bar)
        end
    end
    if not tracker.EndLayout then
        if mod.SortTrackerBlocks then
            ns.Utils.SafeCall(mod.SortTrackerBlocks, mod, tracker)
        end
        if mod.TrimTrackerGap then
            ns.Utils.SafeCall(mod.TrimTrackerGap, mod, tracker)
        end
    end
    mod:UpdateAllDividers()
end

local function RunTrackerLayoutContents(mod, tracker)
    local depthBefore = layoutCtxDepth
    ns.Utils.SafeCall(RunLayoutContentsInner, mod, tracker)
    while layoutCtxDepth > depthBefore do
        PopLayoutCtx()
    end
end

local function OnTrackerAnchorBlock(mod, t, block)
    if block and block.SetPoint then
        local offsetX = (mod.db and mod.db.blockOffsetX) or 4
        local parent = (block.GetParent and block:GetParent()) or t
        block:SetPoint("LEFT", parent, "LEFT", offsetX, 0)
    end
end

local function OnTrackerGetProgressBar(mod, t, line)
    local bar = (t and t.usedProgressBars and t.usedProgressBars[line]) or (line and line.progressBar)
    if bar then
        mod:SkinProgressBar(bar)
    end
end

function ObjectivesMod:HookTracker(tracker)
    if not tracker or hookedTrackers[tracker] then return end
    hookedTrackers[tracker] = true

    if objState.SharesWidgetPool and objState.SharesWidgetPool(tracker) then
        return
    end

    if tracker.SetCollapsed and not self:IsHooked(tracker, "SetCollapsed") then
        self:SecureHook(tracker, "SetCollapsed", function()
            ns.Utils.SafeCall(self.UpdateAllDividers, self)
        end)
    end

    if tracker.EndLayout and not self:IsHooked(tracker, "EndLayout") then
        self:SecureHook(tracker, "EndLayout", function()
            if self.IsEnabled and not self:IsEnabled() then return end
            RunTrackerEndLayout(self, tracker)
        end)
    end

    if tracker.Header then
        self:SkinHeader(tracker.Header)
        if tracker.Header.SetCollapsed and not self:IsHooked(tracker.Header, "SetCollapsed") then
            self:SecureHook(tracker.Header, "SetCollapsed", function()
                ns.Utils.SafeCall(self.UpdateAllDividers, self)
            end)
        end
    end

    if tracker.AnchorBlock and not self:IsHooked(tracker, "AnchorBlock") then
        self:SecureHook(tracker, "AnchorBlock", function(t, block)
            ns.Utils.SafeCall(OnTrackerAnchorBlock, self, t, block)
        end)
    end

    if tracker.GetProgressBar and not self:IsHooked(tracker, "GetProgressBar") then
        self:SecureHook(tracker, "GetProgressBar", function(t, line, _)
            ns.Utils.SafeCall(OnTrackerGetProgressBar, self, t, line)
        end)
    end

    if tracker.AddBlock and not self:IsHooked(tracker, "AddBlock") then
        self:SecureHook(tracker, "AddBlock", function(_, block)
            if block then
                ns.Utils.SafeCall(self.SkinBlock, self, block)
            end
        end)
    end

    if tracker.LayoutContents and not self:IsHooked(tracker, "LayoutContents") then
        self:SecureHook(tracker, "LayoutContents", function()
            if self.IsEnabled and not self:IsEnabled() then return end
            RunTrackerLayoutContents(self, tracker)
        end)
    end
end

function ObjectivesMod:RefreshSettings()
    self.db = RoithiUI and RoithiUI.db and RoithiUI.db.profile and RoithiUI.db.profile.Objectives or self.db or self.defaultSettings
    if not self.db then return end
    self:ApplyScaleAndHeight()
    self:ApplyPosition()
    self:ApplyMasterHeaderVisibility()
    self:UpdateFonts()
    self:SkinAllExisting()
    self:UpdateTrackerVisibility()
    if LEM and LEM.RefreshFrameSettings and self.anchor then
        LEM:RefreshFrameSettings(self.anchor)
    end
end
ObjectivesMod.RefreshProfile = ObjectivesMod.RefreshSettings
