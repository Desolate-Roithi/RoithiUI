local addonName, ns = ...
if ns.skipLoad then return end
local RoithiUI = _G.RoithiUI
local ObjectivesMod = RoithiUI:GetModule("Objectives")
local objState = ns.Objectives or {}
ns.Objectives = objState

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

local function AlignScenarioElementsInner(self, sot)
    -- Passive header-only isolation: never hook sot.EndLayout, WidgetContainer,
    -- or mutate pooled StageBlock / ObjectivesBlock / usedLines geometry.
    if sot.Header then
        self:SkinHeader(sot.Header)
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
