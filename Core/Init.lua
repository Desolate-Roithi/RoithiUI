local addonName, ns = ...

-- [1] CONFLICT DETECTION (Top Level)
local isDev = string.match(addonName, "%-Dev$")
local prodName = "RoithiUI"
local otherName = isDev and prodName or "RoithiUI-Dev"

if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(otherName) then
    ns.skipLoad = true
    return
end

if isDev and C_AddOns and C_AddOns.GetAddOnEnableState then
    local state = C_AddOns.GetAddOnEnableState((UnitName("player") or "player"), prodName)
    if state and state > 0 then
        ns.skipLoad = true
        if C_Timer and C_Timer.After then
            C_Timer.After(5, function()
                print("|cffff0000[" .. addonName .. "]|r |cff00ccffAborted:|r Production version (" .. prodName .. ") is also enabled. Please disable one.")
            end)
        end
        return
    end
end

-- Initialize AceAddon
-- We mixin AceConsole-3.0 here in anticipation of Commands.lua using it via the main object
_G.RoithiUI = LibStub("AceAddon-3.0"):NewAddon(addonName, "AceConsole-3.0", "AceEvent-3.0")
local RoithiUI = _G.RoithiUI


-- Debug Flag
RoithiUI.debug = false

function RoithiUI:Log(...)
    if not self.db or not self.db.profile.General.debugMode then return end
    local prefix = "|cff00ccffRoithiUI:|r"
    print(prefix, ...)
end

-- Module Handling is now natively provided by AceAddon:
-- RoithiUI:NewModule(name, prototype, mixins)
-- RoithiUI:GetModule(name)
local issecretvalue = _G.issecretvalue

local function ProtectFontObjects(selection)
    local labels = { selection.Label, selection.HorizontalLabel, selection.VerticalLabel }
    for _, lbl in ipairs(labels) do
        if lbl and lbl.ApplyFontObjects then
            lbl.ApplyFontObjects = function(fontString)
                if not fontString or not fontString.fontObjectsToTry then return end
                for _, fontObj in ipairs(fontString.fontObjectsToTry) do
                    fontString:SetFontObject(fontObj)
                    local ok, isTrunc = ns.Utils.SafeCall(fontString.IsTruncated, fontString)
                    local isSec = (issecretvalue and issecretvalue(isTrunc)) or (type(isTrunc) == "userdata")
                    if not ok or isSec or not isTrunc then
                        break
                    end
                end
            end
        end
    end
end

local function ShowInstructionalTooltipInner(sel)
    local tooltip = _G.GetAppropriateTooltip and _G.GetAppropriateTooltip() or _G.GameTooltip
    tooltip:SetOwner(sel, "ANCHOR_CURSOR")
    if sel.system and sel.system.GetSystemName then
        tooltip:SetText(sel.system:GetSystemName())
    end
    tooltip:Show()
end

local function HideAppropriateTooltipInner()
    local tooltip = _G.GetAppropriateTooltip and _G.GetAppropriateTooltip() or _G.GameTooltip
    tooltip:Hide()
end

local function HideGameTooltipInner()
    _G.GameTooltip:Hide()
end

local function ProtectSelectionTooltip(selection)
    selection.CheckShowInstructionalTooltip = function(sel)
        if not sel:IsSelected() then
            local ok = ns.Utils.SafeCall(ShowInstructionalTooltipInner, sel)
            if not ok then
                ns.Utils.SafeCall(HideGameTooltipInner)
            end
        else
            ns.Utils.SafeCall(HideAppropriateTooltipInner)
        end
    end

    selection.HideInstructionalTooltip = function()
        ns.Utils.SafeCall(HideAppropriateTooltipInner)
    end
end

local securedGetPointFrames = setmetatable({}, { __mode = "k" })
local securedBoundsFrames = setmetatable({}, { __mode = "k" })

local function IsBlizzardSystemFrame(frameObj)
    if not frameObj then return false end
    if frameObj.system ~= nil then return true end
    if frameObj == _G.ObjectiveTrackerFrame or frameObj == _G.ChatFrame1 then return true end
    return false
end

local function ProtectGetPoint(frameObj, defaultObj)
    if not frameObj or not frameObj.GetPoint or securedGetPointFrames[frameObj] or IsBlizzardSystemFrame(frameObj) then return end
    securedGetPointFrames[frameObj] = true
    local origGetPoint = frameObj.GetPoint
    frameObj.GetPoint = function(s, idx)
        local p, relTo, relP, x, y = origGetPoint(s, idx or 1)
        local isSec = (issecretvalue and (issecretvalue(p) or issecretvalue(x) or issecretvalue(y)))
                   or (type(p) == "userdata" or type(x) == "userdata" or type(y) == "userdata")

        if isSec then
            local dbP = s.roithiSavedPoint or (defaultObj and defaultObj.point) or "CENTER"
            local dbRelP = s.roithiSavedRelPoint or dbP
            local dbX = s.roithiSavedX or (defaultObj and defaultObj.x) or 0
            local dbY = s.roithiSavedY or (defaultObj and defaultObj.y) or 0
            return dbP, _G.UIParent, dbRelP, dbX, dbY
        end

        return p, relTo, relP, x, y
    end
end

local function ProtectFrameBounds(frameObj)
    if not frameObj or securedBoundsFrames[frameObj] or IsBlizzardSystemFrame(frameObj) then return end
    securedBoundsFrames[frameObj] = true

    local methods = { "GetLeft", "GetTop", "GetRight", "GetBottom", "GetCenter", "GetRect" }
    for _, method in ipairs(methods) do
        if type(frameObj[method]) == "function" then
            local origMethod = frameObj[method]
            frameObj[method] = function(s, ...)
                local r1, r2, r3, r4 = origMethod(s, ...)
                local isSec = false
                if r1 ~= nil and ((issecretvalue and issecretvalue(r1)) or type(r1) == "userdata") then
                    isSec = true
                elseif r2 ~= nil and ((issecretvalue and issecretvalue(r2)) or type(r2) == "userdata") then
                    isSec = true
                elseif r3 ~= nil and ((issecretvalue and issecretvalue(r3)) or type(r3) == "userdata") then
                    isSec = true
                elseif r4 ~= nil and ((issecretvalue and issecretvalue(r4)) or type(r4) == "userdata") then
                    isSec = true
                end

                if isSec then
                    local sw, sh = _G.UIParent:GetSize()
                    local rawFw = type(s.GetWidth) == "function" and s:GetWidth()
                    local rawFh = type(s.GetHeight) == "function" and s:GetHeight()

                    local isFwSec = (issecretvalue and issecretvalue(rawFw)) or type(rawFw) == "userdata" or not rawFw
                    local isFhSec = (issecretvalue and issecretvalue(rawFh)) or type(rawFh) == "userdata" or not rawFh

                    local fw = not isFwSec and rawFw or (s.roithiCalcWidth or 100)
                    local fh = not isFhSec and rawFh or (s.roithiCalcHeight or 30)

                    local x = s.roithiSavedX or 0
                    local y = s.roithiSavedY or 0

                    local left = (sw / 2) + x - (fw / 2)
                    local right = left + fw
                    local bottom = (sh / 2) + y - (fh / 2)
                    local top = bottom + fh

                    if method == "GetLeft" then return left end
                    if method == "GetTop" then return top end
                    if method == "GetRight" then return right end
                    if method == "GetBottom" then return bottom end
                    if method == "GetCenter" then return (left + right) / 2, (top + bottom) / 2 end
                    if method == "GetRect" then return left, bottom, fw, fh end
                end

                return r1, r2, r3, r4
            end
        end
    end
end

function RoithiUI:OnInitialize()
    -- Global Initialized Flag (Last resort if somehow both start initializing)
    if _G.RoithiUI_Initialized then return end
    _G.RoithiUI_Initialized = true

    -- Initialize AceDB
    if self.ModuleManager and self.ModuleManager.CompileDefaults then
        self.ModuleManager:CompileDefaults(ns.Defaults)
    end
    self.db = LibStub("AceDB-3.0"):New("RoithiUIDB", ns.Defaults, true)
    if ns.Utils and ns.Utils.BindErrorLogDB and self.db and self.db.global then
        ns.Utils.BindErrorLogDB(self.db.global)
    end

    -- Create a hidden parent for Blizzard frames
    if not self.HiddenFrame then
        self.HiddenFrame = CreateFrame("Frame")
        self.HiddenFrame:Hide()
    end

    -- Register Profile Callbacks
    self.db.RegisterCallback(self, "OnProfileChanged", "RefreshProfile")
    self.db.RegisterCallback(self, "OnProfileCopied", "RefreshProfile")
    self.db.RegisterCallback(self, "OnProfileReset", "RefreshProfile")
    self.db.RegisterCallback(self, "OnNewProfile", "RefreshProfile")
    self.db.RegisterCallback(self, "OnProfileDeleted", "RefreshProfile")

    -- [MIGRATION:TEMPORARY:LegacyManualToAceDB] DB Migration Logic: Legacy Manual -> AceDB Profile
    if _G.RoithiUIDB and not _G.RoithiUIDB.profiles then
        local rawDB = _G.RoithiUIDB
        if rawDB.EnabledModules and not rawDB.profiles then
            for k, v in pairs(rawDB) do
                if k ~= "profiles" and k ~= "profileKeys" then
                    self.db.profile[k] = v
                    rawDB[k] = nil
                end
            end
            self:Print("Migrated legacy settings to 'Default' profile.")
        end
    end

    -- [MIGRATION:TEMPORARY:MidnightCastbarsDB] MidnightCastbars Migration (Keep this just in case)
    if _G.MidnightCastbarsDB then
        self.db.profile.Castbar = CopyTable(_G.MidnightCastbarsDB)
        _G.MidnightCastbarsDB = nil
        print("|cff00ccffRoithiUI:|r Migrated MidnightCastbarsDB settings to RoithiUIDB.")
    end

    -- [MIGRATION:TEMPORARY:Typography] Modern RoithiUI typography: upgrade legacy "Friz Quadrata TT" → "Roithi Thick" (runs ONCE on first load only)
    if self.db and self.db.profile and not self.db.profile.migratedTypography then
        local p = self.db.profile
        -- Global font fields
        if not p.font or p.font == "Friz Quadrata TT" then
            p.font = "Roithi Thick"
        end
        -- General sub-table
        if p.General then
            if not p.General.unitFrameFont or p.General.unitFrameFont == "Friz Quadrata TT" then
                p.General.unitFrameFont = "Roithi Thick"
            end
            if not p.General.font or p.General.font == "Friz Quadrata TT" then
                p.General.font = "Roithi Thick"
            end
            if not p.General.castbarFont or p.General.castbarFont == "Friz Quadrata TT" then
                p.General.castbarFont = "Roithi Thick"
            end
        end
        -- Actionbars sub-table
        if p.Actionbars then
            if not p.Actionbars.font or p.Actionbars.font == "Friz Quadrata TT" then
                p.Actionbars.font = "Roithi Thick"
            end
            if not p.Actionbars.fontOutline then
                p.Actionbars.fontOutline = "OUTLINE"
            end
        end
        -- CooldownManager sub-table
        if p.CooldownManager then
            if not p.CooldownManager.font or p.CooldownManager.font == "Friz Quadrata TT" then
                p.CooldownManager.font = "Roithi Thick"
            end
        end
        -- Mark as done — will never run again for this profile
        p.migratedTypography = true
    end

    -- [MIGRATION:TEMPORARY:ObsidianIce] Upgrade untouched legacy defaults to Obsidian & Ice
    if self.db and self.db.profile and ns.Migrations and ns.Migrations.ApplyObsidianIceMigration then
        ns.Migrations.ApplyObsidianIceMigration(self.db.profile)
    end

    -- Register Options Table (with DualSpec support if available)
    -- We can register basic profiles too
    LibStub("AceConfigRegistry-3.0"):RegisterOptionsTable("RoithiUI_Profiles",
        LibStub("AceDBOptions-3.0"):GetOptionsTable(self.db))
    -- Add to Blizzard Options
    -- LibStub("AceConfigDialog-3.0"):AddToBlizOptions("RoithiUI_Profiles", "Profiles", "RoithiUI") -- Requires main options registered first

    -- AceAddon calls OnInitialize on modules automatically.

    -- Protect LibEditMode selection labels against WoW 12.0.7 / 12.1.0 secret IsTruncated taint errors
    local LEM = LibStub("LibEditMode-Roithi", true)
    if LEM and LEM.AddFrame and not LEM.roithiFontSecured then
        LEM.roithiFontSecured = true
        local origAddFrame = LEM.AddFrame
        LEM.AddFrame = function(selfObj, frameObj, callbackObj, defaultObj, nameObj)
            origAddFrame(selfObj, frameObj, callbackObj, defaultObj, nameObj)
            local selection = selfObj.frameSelections and selfObj.frameSelections[frameObj]
            if selection then
                ProtectFontObjects(selection)
                ProtectSelectionTooltip(selection)

                -- Elevate selection overlay for Aura Movers so they are always clickable over overlapping unit frames (below popup dialogs)
                if frameObj.containerRef or frameObj.containerSuffix then
                    ns.Utils.SafeCall(function()
                        frameObj:SetFrameStrata("DIALOG")
                        frameObj:SetFrameLevel(200)
                        selection:SetFrameStrata("DIALOG")
                        selection:SetFrameLevel(500)
                    end)
                end

                -- FIX: If AddFrame is called while Edit Mode is ALREADY ACTIVE, show the selection frame!
                if selfObj.isEditing or (EditModeManagerFrame and EditModeManagerFrame:IsShown()) then
                    selection:Show()
                end
            end

            ProtectGetPoint(frameObj, defaultObj)
            ProtectFrameBounds(frameObj)
        end
    end

    -- Register Options
    if self.Config and self.Config.RegisterOptions then
        self.Config:RegisterOptions()
    end

    -- Disable modules that are configured as disabled
    if self.ModuleManager and self.ModuleManager.EnableModules then
        self.ModuleManager:EnableModules()
    end
end

local MODULE_REFRESH_ORDER = {
    "UnitFrames",
    "Castbar",
    "Minimap",
    "Objectives",
    "Menu",
    "Actionbars",
    "Bags",
    "Chat",
    "SwingTimer",
    "Totems",
    "CooldownManager",
    "EncounterBar",
}

local function RefreshModuleInstance(addon, mod, modName, refreshed, isFallback)
    if not mod or not mod:IsEnabled() or (refreshed and refreshed[mod]) then return end
    if refreshed then refreshed[mod] = true end
    local dbKey = mod.dbKey or modName
    if addon.db and addon.db.profile and addon.db.profile[dbKey] then
        mod.db = addon.db.profile[dbKey]
    end
    if mod.RefreshProfile then
        mod:RefreshProfile()
    elseif mod.RefreshSettings then
        mod:RefreshSettings()
    elseif isFallback and mod.UpdateLayout then
        mod:UpdateLayout()
    elseif mod.OnEnable then
        mod:OnEnable()
    end
end

function RoithiUI:RefreshProfile()
    -- [MIGRATION:TEMPORARY:ObsidianIce] Upgrade legacy defaults when switching, copying, or importing profiles
    if ns.Migrations and ns.Migrations.ApplyObsidianIceMigration and self.db and self.db.profile then
        ns.Migrations.ApplyObsidianIceMigration(self.db.profile)
    end

    -- 1. Sync module enable/disable states according to the new profile
    if self.ModuleManager and self.ModuleManager.EnableModules then
        self.ModuleManager:EnableModules()
    end

    -- 2. Sequenced Module Refresh
    local refreshed = {}
    for _, modName in ipairs(MODULE_REFRESH_ORDER) do
        local mod = self:GetModule(modName, true)
        RefreshModuleInstance(self, mod, modName, refreshed, false)
    end

    -- 4. Fallback for any other dynamically registered modules
    if self.IterateModules then
        for name, mod in self:IterateModules() do
            RefreshModuleInstance(self, mod, name, refreshed, true)
        end
    end

    -- Refresh AceConfigRegistry to match new DB
    local ACR = LibStub("AceConfigRegistry-3.0", true)
    if ACR then
        ACR:NotifyChange("RoithiUI")
        ACR:NotifyChange("RoithiUI_Profiles")
    end

    if self.Config and self.Config.OptionsRefresh then
        self.Config:OptionsRefresh()
    end
end

function RoithiUI:OnEnable()
    -- AceAddon calls OnEnable on modules automatically.

    -- Additional startup logic if needed
    -- For example checking module enablement from DB manually before Ace enables them?
    -- AceAddon enables all modules by default.
    -- If we want to support the "Enable/Disable" toggles from RoithiUIDB.EnabledModules,
    -- we might need to iterate modules here and Disable them if the DB says so.

    if self.ModuleManager and self.ModuleManager.EnableModules then
        self.ModuleManager:EnableModules()
    end
end
